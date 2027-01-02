#include "map_gd.h"
#include "../view/overhead.h"
#include "../view/plants.h"
#include <godot_cpp/classes/importer_mesh.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <array>
#include <algorithm>
#include <cstring>
#include <map>
#include <unordered_set>

using namespace godot;

namespace osmcore {
namespace {

Json parse(const PackedByteArray &b, bool &ok) { return Json::parse(std::string_view(reinterpret_cast<const char *>(b.ptr()), size_t(b.size())), &ok); }
bool one_of(const std::string &s, std::initializer_list<const char *> l) { for (const char *c : l) if (s == c) return true; return false; }

} // namespace

bool OsmMap::set_features(const PackedByteArray &json) { bool ok; const Json j = parse(json, ok); if (ok) d.set_features(j); return ok; }

void OsmMap::set_materials(const Dictionary &m, const Dictionary &g) {
	looks.clear(); groups.clear();
	const Array mk = m.keys(), gk = g.keys();
	for (int64_t i = 0; i < mk.size(); i++) {
		const Dictionary e = m[mk[i]];
		Look l;
		l.index = int(e["index"]); l.pass = int(e["pass"]); l.su = float(e["su"]); l.sv = float(e["sv"]); l.unit = bool(e["unit"]);
		if (e.has("rect")) { const Array r = e["rect"]; for (int k = 0; k < 4; k++) l.rect[k] = float(r[k]); }
		if (e.has("layers")) { const Array r = e["layers"]; for (int k = 0; k < 8 && k < int(r.size()); k++) l.layer[k] = int(r[k]); }
		looks[String(mk[i]).utf8().get_data()] = l;
	}
	for (int64_t i = 0; i < gk.size(); i++) groups[String(gk[i]).utf8().get_data()] = int(g[gk[i]]);
}

// Flags in CUSTOM0.b above the two high bits of the material index (shaders/surface.gdshaderinc).
static constexpr uint8_t RAISED = 4, SHOP = 8, BAND = 16, COVERED = 32, SKIN = 64;      // in a tunnel; only there to cast a shadow
static constexpr uint8_t TREAD = 4;                  // the same bit for steel stairs

// The generator draws plain trees; the city grows better ones in their places (OsmPlants).
static bool plain_tree(const MeshPart &p) { return p.group == "vegetation" && (p.material == "trunk" || p.material == "foliage" || p.material == "foliage_conifer"); }
// Trees are listed in the package, shrubs are not: each has one point at its bottom where the
// faces of the lowest ring meet, exactly above its place.
void OsmMap::find_shrubs(const MeshPart &p) {
	std::map<std::array<int, 3>, std::array<double, 3>> found;      // faces, height of the ring, its radius
	for (size_t t = 0; t + 2 < p.idx.size(); t += 3) {
		const float *q[3];
		for (int k = 0; k < 3; k++) q[k] = &p.pos[p.idx[t + k] * 3];
		std::sort(q, q + 3, [](const float *a, const float *b) { return a[1] < b[1]; });
		if (q[1][1] - q[0][1] < 0.05f || q[2][1] - q[1][1] > 0.02f) continue;
		auto &f = found[{ int(std::lround(q[0][0] * 100)), int(std::lround(q[0][1] * 100)), int(std::lround(q[0][2] * 100)) }];
		f[0] += 1; f[1] = q[1][1]; f[2] += std::hypot(q[1][0] - q[0][0], q[1][2] - q[0][2]);
	}
	for (const auto &[at, f] : found) if (f[0] >= 3) {
		// (see tree() in gen/landscape.cpp: the ring is at 0.45 H, 0.92 R)
		const double low = at[1] / 100.0, H = (f[1] - low + 0.1) / 0.45, R = f[2] / f[0] / 0.92;
		if (H < 2.6) shrubs.insert(shrubs.end(), { float(at[0] / 100.0), float(-at[2] / 100.0), float(low - 0.1), float(H), float(R) });
	}
}
// x, y, h, H, R per shrub.
PackedFloat32Array OsmMap::take_shrubs() { PackedFloat32Array r; for (const float v : shrubs) r.push_back(v); shrubs = {}; return r; }

// What a tile leaves in the map as a whole; in the order of the tiles.
void OsmMap::merge(Tile &T) {
	for (const MeshPart &p : T.parts) {
		d.add_props(p);
		if (p.material == "foliage") find_shrubs(p);
		if (p.material.compare(0, 5, "neon_") == 0) {
			// neon_WORD_colour, with ~xx for what is no letter or digit.
			std::string word;
			for (size_t i = 5, e = p.material.rfind('_'); i < e; i++) if (p.material[i] == '~' && i + 2 < e) { word += char(std::stoi(p.material.substr(i + 1, 2), nullptr, 16)); i += 2; } else word += p.material[i];
			for (size_t v = 0; v + 11 < p.pos.size(); v += 12) {
				const float *q = p.pos.data() + v;             // four corners: x, up, -y
				const double x = (q[0] + q[3] + q[6] + q[9]) / 4, y = -(q[2] + q[5] + q[8] + q[11]) / 4;
				// From the lower right corner to the left one, seen from the wall.
				const double tx = q[0] - q[3], ty = -(q[2] - q[5]), l = std::hypot(tx, ty);
				if (l < 0.1) continue;
				Dictionary s;
				const size_t f = v / 3 < p.feat.size() ? p.feat[v / 3] : size_t(-1);
				s["w"] = l; s["stand"] = f < d.features.size() && d.features[f].prop >= 0;       // on a food stand, not on a house
				s["word"] = String(word.c_str()); s["x"] = x; s["y"] = y; s["h"] = std::min(q[1], q[7]) - 3.1; s["nx"] = ty / l; s["ny"] = -tx / l;
				shop_signs.push_back(s);
			}
		}
		if (want_areas && one_of(p.group, { "landuse", "landuse_paved", "landcover", "parking_lot", "water" })) {
			std::vector<float> &A = areas[p.material];
			for (const uint32_t v : p.idx) { A.push_back(p.pos[v * 3]); A.push_back(p.pos[v * 3 + 2]); }
		}
	}
}
void OsmMap::survey(int i, const PackedByteArray &glb) {
	ERR_FAIL_INDEX(i, int(tiles.size()));
	std::vector<MeshPart> parts;
	std::string err;
	if (!read_glb(glb.ptr(), size_t(glb.size()), parts, &err)) { parts.clear(); ERR_PRINT(String("Map tile: ") + err.c_str()); }
	double south = -INFINITY;
	for (const MeshPart &p : parts) for (size_t k = 2; k < p.pos.size(); k += 3) south = std::max(south, double(p.pos[k]));
	lock->lock();
	Tile &t = tiles[size_t(i)];
	t.parts = std::move(parts); t.south = south; t.seen = true;
	// Whoever closes the gap merges what waited for it.
	while (merged < int(tiles.size()) && tiles[size_t(merged)].seen) merge(tiles[size_t(merged++)]);
	lock->unlock();
}
void OsmMap::release(double z) {
	if (probe_cells.empty()) plan_probes();
	for (Tile &t : tiles) if (!t.parts.empty() && t.south < z) { probe(t); t.parts = {}; }
}
void OsmMap::load_tile(int i, const PackedByteArray &glb) {
	ERR_FAIL_INDEX(i, int(tiles.size()));
	Tile t = decode(glb);
	lock->lock();
	Tile &o = tiles[size_t(i)];
	o.meshes = t.meshes; o.poles = std::move(t.poles); o.pole_feature = std::move(t.pole_feature); o.fronts = std::move(t.fronts); o.greens = std::move(t.greens); o.ready = true;
	lock->unlock();
}
Dictionary OsmMap::take_tile(int i) {
	ERR_FAIL_INDEX_V(i, int(tiles.size()), Dictionary());
	Tile &t = tiles[size_t(i)];
	if (!t.ready || t.here) return Dictionary();
	t.here = true;
	for (size_t k = 0; k < t.poles.size(); k++) {
		pole_of[t.pole_feature[k]].push_back({ i, int(k) });
		if (const auto c = cuts.find(t.pole_feature[k]); c != cuts.end()) for (const Cut &q : c->second) { Soup gone; carve(i, int(k), q, gone); }
	}
	return std::exchange(t.meshes, Dictionary());
}
void OsmMap::drop_tile(int i) {
	ERR_FAIL_INDEX(i, int(tiles.size()));
	Tile &t = tiles[size_t(i)];
	if (t.here) for (const int f : t.pole_feature) {
		const auto it = pole_of.find(f);
		if (it == pole_of.end()) continue;
		auto &l = it->second;
		l.erase(std::remove_if(l.begin(), l.end(), [i](const std::pair<int, int> &q) { return q.first == i; }), l.end());
		if (l.empty()) pole_of.erase(it);
	}
	t.meshes = Dictionary(); t.poles = {}; t.pole_feature = {}; t.ready = t.here = false;
}

// ---------- the ground, kept for the next time ----------
// Heights as steps of 1/512 m from cell to cell, one plane per byte, so that they pack well.
namespace {
constexpr float FINE = 512, WALL = 1e6f;
void put_heights(std::vector<float> &v) { for (float &h : v) if (std::fabs(h) < 8000) h = std::round(h * FINE) / FINE; }
void write_heights(const std::vector<float> &v, uint8_t *o) {
	const size_t N = v.size();
	int last = 0;
	for (size_t k = 0; k < N; k++) {
		const float h = v[k];
		if (!(std::fabs(h) < 8000)) { o[k] = std::isnan(h) ? 1 : h == WALL ? 4 : h < 0 ? 2 : 3; continue; }
		const int q = int(std::lround(h * FINE)), e = q - last;
		const uint32_t z = (uint32_t(e) << 1) ^ uint32_t(e >> 31);
		o[k] = 0; o[N + k] = uint8_t(z); o[2 * N + k] = uint8_t(z >> 8); o[3 * N + k] = uint8_t(z >> 16);
		last = q;
	}
}
void read_heights(std::vector<float> &v, size_t N, const uint8_t *o) {
	static const float SAY[5] = { 0, NAN, -INFINITY, INFINITY, WALL };
	v.resize(N);
	int last = 0;
	for (size_t k = 0; k < N; k++) {
		if (o[k]) { v[k] = SAY[o[k] < 5 ? o[k] : 1]; continue; }
		const uint32_t z = uint32_t(o[N + k]) | uint32_t(o[2 * N + k]) << 8 | uint32_t(o[3 * N + k]) << 16;
		last += int(z >> 1) ^ -int(z & 1);
		v[k] = float(last) / FINE;
	}
}
struct Out {
	std::string b;
	void raw(const void *p, size_t n) { b.append(static_cast<const char *>(p), n); }
	void num(double v) { raw(&v, 8); }
	template <class T> void list(const std::vector<T> &v) { num(double(v.size())); raw(v.data(), v.size() * sizeof(T)); }
	PackedByteArray take() const { PackedByteArray r; r.resize(int64_t(b.size())); if (!b.empty()) std::memcpy(r.ptrw(), b.data(), b.size()); return r; }
};
struct In {
	const uint8_t *p; size_t n, at = 0; bool ok = true;
	explicit In(const PackedByteArray &b) : p(b.ptr()), n(size_t(b.size())) {}
	bool raw(void *o, size_t k) { if (!ok || k > n - at) return ok = false; if (k) std::memcpy(o, p + at, k); at += k; return true; }
	double num() { double v = 0; raw(&v, 8); return v; }
	template <class T> void list(std::vector<T> &v) { const double c = num(); if (!ok || !(c >= 0) || c > double((n - at) / sizeof(T))) { ok = false; return; } v.resize(size_t(c)); raw(v.data(), v.size() * sizeof(T)); }
};
} // namespace

PackedByteArray OsmMap::pack(const String &part) const {
	const WalkGrid &g = d.grid;
	const size_t N = size_t(g.n) * g.n;
	Out o;
	if (part == "ground") {
		PackedByteArray r;
		r.resize(int64_t(N * 9));
		uint8_t *w = r.ptrw();
		std::memset(w, 0, N * 9);
		write_heights(g.top, w); write_heights(g.block, w + 4 * N);
		// The lower layer is mostly the upper one: only where it is not does it need a place of its own.
		for (size_t k = 0; k < N; k++) w[8 * N + k] = uint8_t(g.paved[k] | g.foot_only[k] << 1 | g.wet[k] << 2 | (g.low[k] == g.top[k] || std::isnan(g.low[k]) ? 0 : 16));
		return r;
	}
	if (part == "over") {
		std::vector<float> low;
		for (size_t k = 0; k < N; k++) if (!(g.low[k] == g.top[k] || std::isnan(g.low[k]))) low.push_back(g.low[k]);
		o.num(g.level); o.list(low);
		for (const Sparse *q : { &g.ov_low, &g.ov_top, &g.bore_low, &g.bore_top }) { o.list(q->at); o.list(q->pool); }
	} else if (part == "rest") {
		o.list(shrubs); o.list(planters);
		o.num(double(d.loose.size()));
		for (const Knock &k : d.loose) { for (const double v : { k.x, k.y, k.h, k.H, k.need, k.yaw, k.hl, k.hw, double(k.feature), double(k.prop) }) o.num(v); o.list(k.more); }
		o.num(double(shop_signs.size()));
		for (int64_t i = 0; i < shop_signs.size(); i++) {
			const Dictionary s = shop_signs[i];
			for (const char *n : { "x", "y", "h", "nx", "ny", "w", "stand" }) o.num(double(s[n]));
			const CharString w = String(s["word"]).utf8();
			o.list(std::vector<char>(w.get_data(), w.get_data() + w.length()));
		}
	} else if (part == "verge") o.list(verge);
	return o.take();
}
bool OsmMap::unpack(const String &part, const PackedByteArray &b) {
	WalkGrid &g = d.grid;
	const size_t N = size_t(g.n) * g.n;
	if (part == "ground") {
		if (size_t(b.size()) != N * 9) return false;
		const uint8_t *w = b.ptr();
		read_heights(g.top, N, w); read_heights(g.block, N, w + 4 * N);
		g.paved.resize(N); g.foot_only.resize(N); g.wet.resize(N); g.low = g.top;
		for (size_t k = 0; k < N; k++) { const uint8_t f = w[8 * N + k]; g.paved[k] = f & 1; g.foot_only[k] = f >> 1 & 1; g.wet[k] = f >> 2 & 3; if (f & 16) g.low[k] = INFINITY; }
		return true;
	}
	In i(b);
	if (part == "over") {
		g.level = i.num(); i.list(deep);
		int at = 0;
		for (Sparse *q : { &g.ov_low, &g.ov_top, &g.bore_low, &g.bore_top }) {
			i.list(q->at); i.list(q->pool); q->none = at++ == 1 ? -INFINITY : INFINITY;
			if (q->at.size() != (N + 15) / 16) return false;
			for (const uint32_t r : q->at) if (size_t(r) * 16 > q->pool.size()) return false;
		}
		g.has_bore = !g.bore_low.pool.empty();
	} else if (part == "rest") {
		i.list(shrubs); i.list(planters);
		const double n = i.num();
		for (double k = 0; i.ok && k < n; k++) {
			double v[10];
			for (double &q : v) q = i.num();
			Knock o{ v[0], v[1], v[2], v[3], int(v[8]), -1, "prop" };
			o.need = v[4]; o.yaw = v[5]; o.hl = v[6]; o.hw = v[7]; o.prop = int(v[9]);
			i.list(o.more);
			d.loose.push_back(std::move(o));
		}
		const double m = i.num();
		for (double k = 0; i.ok && k < m; k++) {
			Dictionary s;
			for (const char *q : { "x", "y", "h", "nx", "ny", "w" }) s[q] = i.num();
			s["stand"] = i.num() > 0.5;
			std::vector<char> w;
			i.list(w);
			s["word"] = String::utf8(w.data(), int64_t(w.size()));
			shop_signs.push_back(s);
		}
	} else if (part == "verge") { verge_n = int(std::ceil(g.half * 2)); i.list(verge); if (verge.size() != size_t(verge_n) * verge_n) return false; }
	return i.ok;
}
bool OsmMap::load_json(const PackedByteArray &json, bool traffic) { bool ok; Json j = parse(json, ok); (traffic ? json_traffic : json_objects) = std::move(j); if (traffic) d.load_graph(json_traffic); return ok; }
void OsmMap::ground(double z0, double z1) {
	const auto row = [&](double z) { return std::clamp(int(std::floor((d.grid.half - z) / d.grid.cell)) + 1, 0, d.grid.n); };
	const int j0 = z1 >= d.grid.half ? 0 : row(z1), j1 = z0 <= -d.grid.half ? d.grid.n : row(z0);
	for (const Tile &t : tiles) if (t.south >= z0 - 1) for (const MeshPart &p : t.parts) d.grid.add_mesh(p, d.features, j0, j1);
}
// How far it is to the border of the green, seen from above: whatever lies or stands on the grass
// makes one. Drawn at 0.5 m, kept as means of 1 m. The bands overlap by the reach.
void OsmMap::verges(double z0, double z1) {
	constexpr float M = 0.5f, REACH = VERGE;
	const int n = verge_n, r0 = std::clamp(int(std::floor(z0 + d.grid.half)), 0, n), r1 = z1 >= d.grid.half ? n : std::clamp(int(std::floor(z1 + d.grid.half)), 0, n), pad = int(REACH / M) + 2;
	const int W = n * 2, y0 = r0 * 2 - pad, H = (r1 - r0) * 2 + 2 * pad;
	const float half = float(d.grid.half);
	std::vector<float> top(size_t(W) * H, -1e9f);
	std::vector<uint8_t> green(size_t(W) * H, 0);
	for (const Tile &t : tiles) for (const MeshPart &p : t.parts) {
		if (one_of(p.group, { "vegetation", "marking", "curb_shadow", "bridge", "signage", "pole", "traffic_sign", "street_light", "furniture", "fence", "guard_rail", "car", "bicycle", "prop" }) || p.material.compare(0, 6, "decal_") == 0) continue;
		const bool g = p.material == "grass" || p.material == "ground" || p.material == "forest_floor";
		for (size_t k = 0; k + 2 < p.idx.size(); k += 3) {
			const float *a = &p.pos[p.idx[k] * 3], *b = &p.pos[p.idx[k + 1] * 3], *c = &p.pos[p.idx[k + 2] * 3];
			const float ax = (a[0] + half) / M - 0.5f, ay = (a[2] + half) / M - 0.5f - y0, bx = (b[0] + half) / M - 0.5f, by = (b[2] + half) / M - 0.5f - y0, cx = (c[0] + half) / M - 0.5f, cy = (c[2] + half) / M - 0.5f - y0;
			const float area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
			if (std::fabs(area) < 1e-6f) continue;
			const int v0 = std::max(0, int(std::ceil(std::min({ ay, by, cy })))), v1 = std::min(H - 1, int(std::floor(std::max({ ay, by, cy }))));
			for (int v = v0; v <= v1; v++) {
				// The stretch of this row inside the triangle.
				float lo = 1e9f, hi = -1e9f;
				const float P[3][2] = { { ax, ay }, { bx, by }, { cx, cy } };
				for (int e = 0; e < 3; e++) {
					const float *q = P[e], *w = P[(e + 1) % 3];
					if ((q[1] <= v) == (w[1] <= v) && q[1] != v && w[1] != v) continue;
					if (q[1] == w[1]) { lo = std::min({ lo, q[0], w[0] }); hi = std::max({ hi, q[0], w[0] }); continue; }
					const float x = q[0] + (w[0] - q[0]) * (v - q[1]) / (w[1] - q[1]);
					lo = std::min(lo, x); hi = std::max(hi, x);
				}
				for (int u = std::max(0, int(std::ceil(lo))), u1 = std::min(W - 1, int(std::floor(hi))); u <= u1; u++) {
					const float l1 = ((u - ax) * (cy - ay) - (v - ay) * (cx - ax)) / area, l2 = ((bx - ax) * (v - ay) - (by - ay) * (u - ax)) / area;
					const float h = a[1] + l1 * (b[1] - a[1]) + l2 * (c[1] - a[1]);
					const size_t i = size_t(v) * W + u;
					if (h > top[i]) { top[i] = h; green[i] = g; }
				}
			}
		}
	}
	// Distances in two sweeps; beyond the map nothing ends.
	std::vector<float> dist(size_t(W) * H);
	for (size_t i = 0; i < dist.size(); i++) dist[i] = green[i] || top[i] < -1e8f ? REACH / M : 0;
	auto at = [&](int u, int v) { return u < 0 || v < 0 || u >= W || v >= H ? REACH / M : dist[size_t(v) * W + u]; };
	constexpr float D = 1.4142f, K = 2.2361f;
	for (int v = 0; v < H; v++) for (int u = 0; u < W; u++) { float &q = dist[size_t(v) * W + u]; if (q > 0) q = std::min({ q, at(u - 1, v) + 1, at(u, v - 1) + 1, at(u - 1, v - 1) + D, at(u + 1, v - 1) + D, at(u - 2, v - 1) + K, at(u + 2, v - 1) + K, at(u - 1, v - 2) + K, at(u + 1, v - 2) + K }); }
	for (int v = H - 1; v >= 0; v--) for (int u = W - 1; u >= 0; u--) { float &q = dist[size_t(v) * W + u]; if (q > 0) q = std::min({ q, at(u + 1, v) + 1, at(u, v + 1) + 1, at(u + 1, v + 1) + D, at(u - 1, v + 1) + D, at(u + 2, v + 1) + K, at(u - 2, v + 1) + K, at(u + 1, v + 2) + K, at(u - 1, v + 2) + K }); }
	for (int y = r0; y < r1; y++) for (int x = 0; x < n; x++) {
		const int u = x * 2, v = y * 2 - y0;
		verge[size_t(y) * n + x] = uint8_t(std::lround(255 * std::min(1.f, (at(u, v) + at(u + 1, v) + at(u, v + 1) + at(u + 1, v + 1)) * 0.25f * M / REACH)));
	}
}
Ref<Image> OsmMap::take_verges() {
	PackedByteArray b;
	b.resize(int64_t(verge.size()));
	if (verge.empty()) return Ref<Image>();
	std::memcpy(b.ptrw(), verge.data(), verge.size());
	return Image::create_from_data(verge_n, verge_n, false, Image::FORMAT_L8, b);
}
// A planter wants level paving all around the trunk, and room: footpaths, parked cars, stairs,
// props and seats keep their distance, or it gets smaller, or there is none.
void OsmMap::plan_probes() {
	constexpr double RIM = 0.8;
	const auto &T = json_objects["trees"].numbers();
	// Cells of 4 m over the whole map, two spare on each side.
	const int N = probe_n();
	probe_cells.assign(size_t(N) * N, {});
	for (size_t i = 0; i + 6 < T.size(); i += 7) for (int k = 0; k < 9; k++) {
		const double a = k * 0.785398, r = k ? RIM : 0, x = T[i] + std::cos(a) * r, y = T[i + 1] + std::sin(a) * r;
		probe_cells[size_t(probe_col(y)) * N + probe_col(x)].push_back(int(probes.size()));
		probes.push_back({ x, y });
	}
}
void OsmMap::probe(const Tile &t) {
	const int N = probe_n();
	for (const MeshPart &p : t.parts) {
		if (one_of(p.group, { "vegetation", "marking", "curb_shadow", "bridge", "signage", "pole", "traffic_sign", "street_light", "furniture", "fence", "guard_rail", "car", "bicycle", "prop" }) || p.material.compare(0, 6, "decal_") == 0) continue;
		const bool paved = one_of(p.group, { "sidewalk", "pedestrian_area", "landuse_paved", "island", "parking_lot" }) || p.material == "path_paved";
		for (size_t k = 0; k + 2 < p.idx.size(); k += 3) {
			const float *a = &p.pos[p.idx[k] * 3], *b = &p.pos[p.idx[k + 1] * 3], *c = &p.pos[p.idx[k + 2] * 3];
			const double ax = a[0], ay = -a[2], bx = b[0], by = -b[2], cx = c[0], cy = -c[2], area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
			if (std::fabs(area) < 1e-6) continue;
			const double x0 = std::min({ ax, bx, cx }), x1 = std::max({ ax, bx, cx }), y0 = std::min({ ay, by, cy }), y1 = std::max({ ay, by, cy });
			for (int v = probe_col(y0), v1 = probe_col(y1), u0 = probe_col(x0), u1 = probe_col(x1); v <= v1; v++) for (int u = u0; u <= u1; u++) {
				for (const int i : probe_cells[size_t(v) * N + u]) {
					Probe &q = probes[size_t(i)];
					const double l1 = ((q.x - ax) * (cy - ay) - (q.y - ay) * (cx - ax)) / area, l2 = ((bx - ax) * (q.y - ay) - (by - ay) * (q.x - ax)) / area;
					if (l1 < -1e-6 || l2 < -1e-6 || l1 + l2 > 1 + 1e-6) continue;
					const float h = float(a[1] + l1 * (b[1] - a[1]) + l2 * (c[1] - a[1]));
					if (h > q.top) { q.top = h; q.paved = paved; }
				}
			}
		}
	}
}
void OsmMap::find_planters() {
	constexpr double LEAST = 0.45, MOST = 0.75;
	const auto &T = json_objects["trees"].numbers();
	if (d.surveyed) {
		for (size_t k = 0; k + 3 < planters.size(); k += 4) if (const size_t i = size_t(planters[k]) * 7; i + 1 < T.size()) d.grid.add_barrier({ T[i], T[i + 1], T[i], T[i + 1] }, double(planters[k + 2]) * 2.1, NAN);
		return;
	}
	const int N = probe_n();
	const auto col = [&](double v) { return probe_col(v); };
	const auto key = [&](double x, double y) { return size_t(col(y)) * N + col(x); };
	// What needs room: points with the distance they want from the edge of a planter (footpaths: and where they lead).
	struct Need { double x, y, r, yaw; };
	std::vector<std::vector<Need>> needs(size_t(N) * N);
	const auto need = [&](double x, double y, double r, double yaw = NAN) { needs[key(x, y)].push_back({ x, y, r, yaw }); };
	const auto line = [&](double ax, double ay, double bx, double by, double r, bool path = false) { const double l = std::hypot(bx - ax, by - ay); const int n = std::max(1, int(l / 0.4)); for (int i = 0; i <= n; i++) need(ax + (bx - ax) * i / n, ay + (by - ay) * i / n, r, path ? std::atan2(by - ay, bx - ax) : NAN); };
	for (const Json &c : json_objects["parked"].items) { const double x = c["x"].number(), y = c["y"].number(), w = c["yaw"].number(), l = c["L"].number() / 2 - 0.5; line(x - std::cos(w) * l, y - std::sin(w) * l, x + std::cos(w) * l, y + std::sin(w) * l, c["W"].number() / 2 + 0.25); }
	for (const Json &s : json_objects["stairs"].items) { const auto &p = s["path"].items; for (size_t i = 0; i + 1 < p.size(); i++) line(p[i]["x"].number(), p[i]["y"].number(), p[i + 1]["x"].number(), p[i + 1]["y"].number(), 1.3); }
	for (const Json &k : json_objects["knock"].items) need(k["x"].number(), k["y"].number(), 0.25);
	for (const SeatSpot &s : d.graph.seats) need(s.x, s.y, 0.9);
	for (const WalkLink &w : d.graph.ped_links) for (size_t i = 0; i + 5 < w.pts.size(); i += 3) line(w.pts[i], w.pts[i + 1], w.pts[i + 3], w.pts[i + 4], 0.35, true);
	for (size_t i = 0; i + 6 < T.size(); i += 7) {
		const Probe *q = &probes[i / 7 * 9];
		bool good = true;
		for (int k = 0; k < 9; k++) good = good && q[k].paved && std::fabs(q[k].top - q[0].top) < 0.12f;
		if (!good) continue;
		const double x = T[i], y = T[i + 1], trunk = 0.2 + 0.018 * T[i + 3];
		double half = std::clamp(trunk + 0.3, LEAST, MOST);
		for (int u = -1; u <= 1; u++) for (int v = -1; v <= 1; v++) for (const Need &n : needs[size_t(col(y) + v) * N + col(x) + u]) half = std::min(half, std::hypot(n.x - x, n.y - y) - n.r);
		if (half < std::max(LEAST, trunk + 0.1)) continue;
		// In line with the footpath beside it.
		double yaw = 0, best = INFINITY;
		for (int u = -2; u <= 2; u++) for (int v = -2; v <= 2; v++) for (const Need &n : needs[size_t(col(y) + v) * N + col(x) + u])
			if (const double far = std::hypot(n.x - x, n.y - y); !std::isnan(n.yaw) && far < best) { best = far; yaw = n.yaw; }
		planters.insert(planters.end(), { float(i / 7), q[0].top, float(half), float(yaw) });
		d.grid.add_barrier({ x, y, x, y }, half * 2.1, NAN);
	}
	probes = {}; probe_cells = {};
}
PackedFloat32Array OsmMap::take_planters() { PackedFloat32Array r; for (const float v : planters) r.push_back(v); planters = {}; return r; }
// The overhead line of trains and trams, once it is known what else stands in the city.
void OsmMap::find_overhead() {
	std::vector<double> keep;
	const auto line = [&](double ax, double ay, double bx, double by, double r) { const int n = std::max(1, int(std::hypot(bx - ax, by - ay) / 1.0)); for (int i = 0; i <= n; i++) keep.insert(keep.end(), { ax + (bx - ax) * i / n, ay + (by - ay) * i / n, r }); };
	for (const Json &c : json_objects["parked"].items) { const double x = c["x"].number(), y = c["y"].number(), w = c["yaw"].number(), l = c["L"].number() / 2 - 0.5; line(x - std::cos(w) * l, y - std::sin(w) * l, x + std::cos(w) * l, y + std::sin(w) * l, c["W"].number() / 2 + 0.3); }
	for (const Json &s : json_objects["stairs"].items) { const auto &p = s["path"].items; for (size_t i = 0; i + 1 < p.size(); i++) line(p[i]["x"].number(), p[i]["y"].number(), p[i + 1]["x"].number(), p[i + 1]["y"].number(), 1.2); }
	for (const Json &k : json_objects["knock"].items) keep.insert(keep.end(), { k["x"].number(), k["y"].number(), 0.5 });
	for (const SeatSpot &s : d.graph.seats) keep.insert(keep.end(), { s.x, s.y, 0.9 });
	for (const WalkLink &w : d.graph.ped_links) for (size_t i = 0; i + 5 < w.pts.size(); i += 3) line(w.pts[i], w.pts[i + 1], w.pts[i + 3], w.pts[i + 4], 0.5);
	const Overhead O = plan_overhead(d, keep);
	for (size_t i = 0; i + 3 < O.masts.size(); i += 4) if (O.masts[i + 3] > 0) d.grid.add_late_post(O.masts[i], O.masts[i + 1], O.masts[i + 3]);
	const auto mesh = [](const OverheadBlock::Mesh &m) {
		Ref<ArrayMesh> r;
		if (m.idx.empty()) return r;
		const int64_t n = int64_t(m.pos.size() / 3);
		PackedVector3Array v, nrm; PackedVector2Array uv; PackedColorArray c; PackedInt32Array idx;
		v.resize(n); nrm.resize(n); uv.resize(n); c.resize(n); idx.resize(int64_t(m.idx.size()));
		for (int64_t i = 0; i < n; i++) {
			v[i] = Vector3(m.pos[i * 3], m.pos[i * 3 + 1], m.pos[i * 3 + 2]); nrm[i] = Vector3(m.nrm[i * 3], m.nrm[i * 3 + 1], m.nrm[i * 3 + 2]);
			uv[i] = Vector2(m.uv[i * 2], m.uv[i * 2 + 1]); c[i] = Color(m.col[i * 4], m.col[i * 4 + 1], m.col[i * 4 + 2]);
		}
		std::memcpy(idx.ptrw(), m.idx.data(), m.idx.size() * sizeof(int));
		Array a;
		a.resize(Mesh::ARRAY_MAX);
		a[Mesh::ARRAY_VERTEX] = v; a[Mesh::ARRAY_NORMAL] = nrm; a[Mesh::ARRAY_TEX_UV] = uv; a[Mesh::ARRAY_COLOR] = c; a[Mesh::ARRAY_INDEX] = idx;
		r.instantiate();
		r->add_surface_from_arrays(Mesh::PRIMITIVE_TRIANGLES, a);
		return r;
	};
	Array solid, wire;
	for (const auto &[at, b] : O.blocks) { if (const auto m = mesh(b.solid); m.is_valid()) solid.push_back(m); if (const auto m = mesh(b.wire); m.is_valid()) wire.push_back(m); }
	overhead = Dictionary();
	overhead["solid"] = solid; overhead["wire"] = wire; overhead["metres"] = O.metres;
	overhead["masts"] = int64_t(O.masts.size() / 4); overhead["arms"] = O.arms; overhead["spans"] = O.spans; overhead["walls"] = O.walls; overhead["bare"] = O.bare;
}
// Where no bush can stand: things, seats, trees, and the lines people walk along.
void OsmMap::find_busy() {
	busy.clear();
	const auto put = [&](double x, double y) { busy.insert(Lawn::metre(x, y)); };
	const auto line = [&](double ax, double ay, double bx, double by) { const int n = std::max(1, int(std::hypot(bx - ax, by - ay) / 0.7)); for (int i = 0; i <= n; i++) put(ax + (bx - ax) * i / n, ay + (by - ay) * i / n); };
	const auto &T = json_objects["trees"].numbers();
	for (size_t i = 0; i + 6 < T.size(); i += 7) put(T[i], T[i + 1]);
	for (const Json &k : json_objects["knock"].items) put(k["x"].number(), k["y"].number());
	const std::vector<double> &o = json_objects["points"].numbers();        // the larger ones cover more than a metre: statues, basins
	for (size_t i = 0; i + 2 < o.size(); i += 3) for (double r = 0.7; r < o[i + 2]; r += 0.7) for (int a = 0; a < 16; a++) put(o[i] + r * std::cos(a * 0.3927), o[i + 1] + r * std::sin(a * 0.3927));
	for (const Json &s : json_objects["stairs"].items) { const auto &p = s["path"].items; for (size_t i = 0; i + 1 < p.size(); i++) line(p[i]["x"].number(), p[i]["y"].number(), p[i + 1]["x"].number(), p[i + 1]["y"].number()); }
	for (const SeatSpot &s : d.graph.seats) put(s.x, s.y);
	for (const WalkLink &w : d.graph.ped_links) for (size_t i = 0; i + 5 < w.pts.size(); i += 3) line(w.pts[i], w.pts[i + 1], w.pts[i + 3], w.pts[i + 4]);
}
void OsmMap::finish() {
	if (!d.surveyed) { release(INFINITY); for (std::vector<float> *l : { &d.grid.top, &d.grid.low, &d.grid.block, &d.grid.over_low, &d.grid.over_top }) put_heights(*l); }
	else { size_t k = 0; for (float &l : d.grid.low) if (l == INFINITY) l = k < deep.size() ? deep[k++] : 0; deep = {}; }
	find_planters();
	d.finish(json_objects, json_traffic);
	find_busy();
	find_overhead(); json_objects = Json(); json_traffic = Json();
}
void OsmMap::navigation(int band, int of) { const int n = d.nav.n; d.nav.rows(d.grid, int(int64_t(n) * band / of), int(int64_t(n) * (band + 1) / of)); }

// A rectangle of a facade, as the shader will see it. U: texture coordinates of the part.
template <class L> static void add_front(Fronts &out, const MeshPart &p, const uint32_t *q, const L &l, const float *U, uint8_t flags, uint8_t hash, uint8_t home, bool listed) {
	const uint32_t c[4] = { q[0], q[1], q[2], q[5] };
	int at[2][2] = { { -1, -1 }, { -1, -1 } };
	float u0 = INFINITY, u1 = -INFINITY, v0 = INFINITY, v1 = -INFINITY;
	for (uint32_t k : c) { u0 = std::min(u0, p.uv[k * 2]); u1 = std::max(u1, p.uv[k * 2]); v0 = std::min(v0, p.uv[k * 2 + 1]); v1 = std::max(v1, p.uv[k * 2 + 1]); }
	for (uint32_t k : c) {
		const float u = p.uv[k * 2], v = p.uv[k * 2 + 1];
		if (std::min(u - u0, u1 - u) > 0.02f || std::min(v - v0, v1 - v) > 0.02f) return;
		at[v - v0 > v1 - v][u - u0 > u1 - u] = int(k);
	}
	for (auto &r : at) for (int k : r) if (k < 0) return;
	const float *a = p.pos.data() + at[0][0] * 3, *b = p.pos.data() + at[0][1] * 3, *t = p.pos.data() + at[1][0] * 3, *n = p.nrm.data() + at[0][0] * 3;
	if (std::fabs(n[1]) > 0.1f || p.nrm.size() != p.pos.size()) return;
	Front f;
	for (int k = 0; k < 3; k++) { f.a[k] = a[k]; f.b[k] = b[k]; }
	f.tall = t[1] - a[1]; f.n[0] = n[0]; f.n[1] = n[2];
	const float x = U[at[0][1] * 2], lo = -U[at[0][0] * 2 + 1], hi = -U[at[1][0] * 2 + 1];
	f.many_u = int(std::floor((x + 0.5f) / 64)); f.many_v = int(std::floor((hi + 0.5f) / 64));
	f.U = x - 64 * f.many_u; f.V0 = lo - 64 * f.many_v; f.V1 = hi - 64 * f.many_v;
	for (int k = 0; k < 7; k++) f.layer[k] = int8_t(l.layer[k]);
	f.wall = uint8_t(l.layer[7]); f.hash = hash; f.home = home; f.raised = flags & RAISED; f.shop = flags & SHOP; f.listed = listed;
	if (f.tall > 1) out.list.push_back(f);
}
bool OsmMap::on_foot_to_street(double x, double y, double h) {
	WalkGrid &w = d.grid;
	const NavGrid &nav = d.nav;
	if (reach.size() != w.block.size()) reach.assign(w.block.size(), 0);
	const int k0 = w.idx(x, y);
	if (k0 < 0) return false;
	if (reach[size_t(k0)]) return reach[size_t(k0)] == 1;
	std::vector<std::pair<int, float>> q{ { k0, float(h) } };
	reach[size_t(k0)] = 3;
	// So large an area is a part of the town, whatever its streets are called.
	bool yes = false;
	for (size_t i = 0; i < q.size() && !yes; i++) {
		const int k = q[i].first;
		const double px = (k % w.n) * w.cell - w.half, py = (k / w.n) * w.cell - w.half;
		if (const int c = nav.cell_of(px, py); c >= 0 && nav.cost[size_t(c)] == 1 && std::fabs(w.ground(px, py) - q[i].second) < 1.5) { yes = true; break; }
		if (i > 60000) { yes = true; break; }
		for (int s = 0; s < 4; s++) {
			const double nx = px + (s == 0 ? w.cell : s == 1 ? -w.cell : 0), ny = py + (s == 2 ? w.cell : s == 3 ? -w.cell : 0);
			const int m = w.idx(nx, ny);
			if (m < 0 || reach[size_t(m)] >= 2) continue;
			const double g = w.height(nx, ny, q[i].second, 1.0);
			if (std::isnan(g) || std::fabs(g - q[i].second) > 1.0 || w.blocked(nx, ny, g)) continue;
			if (reach[size_t(m)] == 1) { yes = true; break; }
			reach[size_t(m)] = 3;
			q.emplace_back(m, float(g));
		}
	}
	for (const auto &c : q) reach[size_t(c.first)] = yes ? 1 : 2;
	return yes;
}
void OsmMap::set_hollows(const PackedFloat64Array &q) {
	d.grid.hollows.clear();
	for (int64_t k = 0; k + 8 < q.size(); k += 9) d.grid.hollows.push_back({ q[k], q[k + 1], q[k + 2], q[k + 3], q[k + 4], q[k + 5], q[k + 6], q[k + 7], q[k + 8] });
}
PackedFloat64Array OsmMap::walls_near(double x, double y, double r) const {
	PackedFloat64Array out;
	for (const Tile &t : tiles) {
		if (!t.ready || !t.fronts) continue;
		for (const Front &f : t.fronts->list) {
			const double ax = f.a[0], ay = -f.a[2], bx = f.b[0], by = -f.b[2], l = (bx - ax) * (bx - ax) + (by - ay) * (by - ay);
			const double s = l > 0 ? std::min(1.0, std::max(0.0, ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / l)) : 0;
			if (std::hypot(ax + (bx - ax) * s - x, ay + (by - ay) * s - y) > r) continue;
			for (double v : { ax, ay, bx, by, double(f.a[1]), double(f.shop ? -f.tall : f.tall), double(f.n[0]), double(-f.n[1]) }) out.push_back(v);
		}
	}
	return out;
}
int OsmMap::fronts(int i) {
	ERR_FAIL_INDEX_V(i, int(tiles.size()), -1);
	const Tile &t = tiles[size_t(i)];
	if (!t.ready || !t.fronts || (t.fronts->list.empty() && t.fronts->doors.empty())) return -1;
	std::vector<float> at;
	for (int64_t k = 0; k < shop_signs.size(); k++) { const Dictionary s = shop_signs[k]; at.push_back(float(double(s["x"]))); at.push_back(-float(double(s["y"]))); }
	lock->lock(); tickets[next_ticket] = { t.fronts, std::move(at) }; lock->unlock();
	return next_ticket++;
}
Array OsmMap::greens(int i) const {
	Array a;
	ERR_FAIL_INDEX_V(i, int(tiles.size()), a);
	const Greens &g = tiles[size_t(i)].greens;
	size_t at = 0;
	for (const Greens::Block &b : g.blocks) {
		double H, R;
		plant_size(b.kind, H, R);
		PackedFloat32Array buf;
		buf.resize(int64_t(b.count) * 20);
		float *q = buf.ptrw();
		for (int k = 0; k < b.count; k++, q += 20) {
			const Sprout &s = g.list[at++];
			const float r = s.R / float(R), t = s.H / float(H), c = std::cos(s.yaw), n = std::sin(s.yaw);
			const float v[20] = { c * r, 0, n * r, s.x - b.x, 0, t, 0, s.h, -n * r, 0, c * r, b.y - s.y, 1, 1, 1, 1, s.n, b.kind / 16.f, 0, 0 };
			std::copy(v, v + 20, q);
		}
		Dictionary o;
		o["kind"] = b.kind; o["shape"] = b.shape; o["count"] = b.count; o["at"] = Vector3(b.x, 0, -b.y); o["buffer"] = buf;
		a.push_back(o);
	}
	return a;
}
PackedFloat32Array OsmMap::plants_near(double x, double y, double r, bool bushes) const {
	PackedFloat32Array out;
	for (size_t t = 0; t < tiles.size(); t++) {
		const Greens &g = tiles[t].greens;
		if (g.list.empty()) continue;
		for (double u = std::floor((x - r) / 2) * 2; u <= x + r; u += 2) for (double v = std::floor((y - r) / 2) * 2; v <= y + r; v += 2) {
			const auto it = g.cells.find(Greens::cell(u + 0.5, v + 0.5));
			if (it == g.cells.end()) continue;
			for (int k : it->second) {
				const Sprout &s = g.list[size_t(k)];
				if (bushes && s.kind > BLOOM || std::hypot(s.x - x, s.y - y) > r) continue;
				for (float q : { float(t), float(s.block), float(s.index), float(s.kind), s.x, s.y, s.h, s.H, s.R }) out.push_back(q);
			}
		}
	}
	return out;
}
static Ref<ArrayMesh> mesh_of(const FrontMesh &m) {
	if (m.idx.empty()) return Ref<ArrayMesh>();
	const size_t n = m.pos.size() / 3;
	PackedVector3Array p, nr; PackedVector2Array u; PackedColorArray c; PackedInt32Array I;
	p.resize(n); nr.resize(n); u.resize(n); c.resize(n); I.resize(m.idx.size());
	std::memcpy(p.ptrw(), m.pos.data(), n * 12); std::memcpy(nr.ptrw(), m.nrm.data(), n * 12); std::memcpy(u.ptrw(), m.uv.data(), n * 8); std::memcpy(I.ptrw(), m.idx.data(), m.idx.size() * 4);
	Color *C = c.ptrw();
	for (size_t k = 0; k < n; k++) C[k] = Color(m.col[k * 4] / 255.f, m.col[k * 4 + 1] / 255.f, m.col[k * 4 + 2] / 255.f, m.col[k * 4 + 3] / 255.f);
	Array a;
	a.resize(Mesh::ARRAY_MAX);
	a[Mesh::ARRAY_VERTEX] = p; a[Mesh::ARRAY_NORMAL] = nr; a[Mesh::ARRAY_TEX_UV] = u; a[Mesh::ARRAY_COLOR] = c; a[Mesh::ARRAY_INDEX] = I;
	Ref<ArrayMesh> mesh;
	mesh.instantiate();
	mesh->add_surface_from_arrays(Mesh::PRIMITIVE_TRIANGLES, a);
	return mesh;
}
Ref<ArrayMesh> OsmMap::build_fronts(int ticket, double size) {
	lock->lock();
	std::pair<std::shared_ptr<Fronts>, std::vector<float>> f;
	if (const auto it = tickets.find(ticket); it != tickets.end()) { f = std::move(it->second); tickets.erase(it); }
	lock->unlock();
	FrontMesh m, small;
	if (f.first) osmcore::build_fronts(*f.first, f.second, float(size), m, small);
	balcony_count += m.balconies;
	Ref<ArrayMesh> big = mesh_of(m);
	const Ref<ArrayMesh> bits = mesh_of(small);
	if (bits.is_null()) return big;
	if (big.is_null()) big.instantiate();
	big->set_meta("small", bits);
	return big;
}

Ref<ArrayMesh> OsmMap::aerials(int i, const PackedVector2Array &keep) {
	ERR_FAIL_INDEX_V(i, int(tiles.size()), Ref<ArrayMesh>());
	const Tile &t = tiles[size_t(i)];
	if (!t.ready || !t.fronts || t.fronts->list.empty()) return Ref<ArrayMesh>();
	WalkGrid &g = d.grid;
	FrontMesh m;
	std::vector<float> K;
	for (const Vector2 &q : keep) { K.push_back(q.x); K.push_back(-q.y); }
	const size_t before = aerial.solid.size();
	osmcore::build_aerials(*t.fronts,
		[&](double x, double z) { const int k = g.idx(x, -z); if (const auto it = bare_roof.find(k); it != bare_roof.end()) return double(it->second); return k >= 0 && std::isfinite(g.block[size_t(k)]) && g.block[size_t(k)] < 1e5 ? double(g.block[size_t(k)]) : double(NAN); },
		[&](double x, double z) { return g.ground(x, -z); }, K, m, aerial);
	size_t end = before;
	for (size_t q = before; q + 2 < aerial.solid.size(); q += 3) {
		const int k = g.idx(aerial.solid[q], -aerial.solid[q + 1]);
		if (k < 0 || !bare_roof.emplace(k, g.block[size_t(k)]).second) continue;      // the tile was here before
		g.block[size_t(k)] = aerial.solid[q + 2];
		for (int e = 0; e < 3; e++) aerial.solid[end++] = aerial.solid[q + size_t(e)];
	}
	aerial.solid.resize(end);
	return mesh_of(m);
}
PackedVector3Array OsmMap::masts() const {
	PackedVector3Array o;
	for (size_t q = 0; q + 2 < aerial.solid.size(); q += 3) o.push_back(Vector3(aerial.solid[q], -aerial.solid[q + 1], aerial.solid[q + 2]));
	return o;
}

// Trim is made of loose faces, which do not get simpler: from afar those are left out that are narrower than two or three pixels.
static Dictionary thin_out(const float *V, size_t verts, const PackedInt32Array &idx) {
	std::vector<int32_t> root(verts);
	for (size_t k = 0; k < verts; k++) root[k] = int32_t(k);
	auto find = [&](int32_t k) { while (root[size_t(k)] != k) k = root[size_t(k)] = root[size_t(root[size_t(k)])]; return k; };
	const int32_t *I = idx.ptr();
	const size_t n = size_t(idx.size());
	for (size_t t = 0; t + 2 < n; t += 3) for (int k = 1; k < 3; k++) root[size_t(find(I[t + k]))] = find(I[t]);
	std::vector<std::array<float, 6>> box(verts, { INFINITY, INFINITY, INFINITY, -INFINITY, -INFINITY, -INFINITY });
	for (size_t t = 0; t < n; t++) { auto &b = box[size_t(find(I[t]))]; const float *v = V + size_t(I[t]) * 3; for (int k = 0; k < 3; k++) { b[k] = std::min(b[k], v[k]); b[3 + k] = std::max(b[3 + k], v[k]); } }
	Dictionary out;
	size_t before = n;
	for (const float off : { 0.12f, 0.25f, 0.5f, 1.f, 2.f }) {
		PackedInt32Array keep;
		for (size_t t = 0; t + 2 < n; t += 3) {
			const auto &b = box[size_t(find(I[t]))];
			float d[3] = { b[3] - b[0], b[4] - b[1], b[5] - b[2] };
			std::sort(d, d + 3);
			if (d[1] >= off) for (int k = 0; k < 3; k++) keep.push_back(I[t + k]);
		}
		if (keep.is_empty()) { keep.push_back(I[0]); keep.push_back(I[0]); keep.push_back(I[0]); }
		if (size_t(keep.size()) * 10 < before * 9) { before = size_t(keep.size()); out[off * 0.5f] = keep; }
	}
	return out;
}

// Reads a tile and makes its meshes. Changes nothing in the map: several threads may do this.
OsmMap::Tile OsmMap::decode(const PackedByteArray &glb) const {
	Tile T;
	std::vector<MeshPart> parts;
	std::vector<Pole> &poles = T.poles;
	std::string err;
	Dictionary &out = T.meshes;
	ERR_FAIL_COND_V_MSG(!read_glb(glb.ptr(), size_t(glb.size()), parts, &err), T, String("Map tile: ") + err.c_str());
	std::vector<std::array<float, 2>> signs;
	for (MeshPart &p : parts) if (p.material.compare(0, 5, "neon_") == 0 || p.material == "sign_back") {
		if (p.material != "sign_back") for (size_t v = 0; v + 11 < p.pos.size(); v += 12) signs.push_back({ (p.pos[v] + p.pos[v + 3]) / 2, (p.pos[v + 2] + p.pos[v + 5]) / 2 });
		// The signs of shops are drawn by the game (scripts/world/shop_signs.gd); those of food stands stay.
		std::vector<uint32_t> keep;
		if (p.feat.size() * 3 == p.pos.size()) for (size_t t = 0; t + 2 < p.idx.size(); t += 3) { const uint32_t f = p.feat[p.idx[t]]; if (f < d.features.size() && d.features[f].prop >= 0) keep.insert(keep.end(), { p.idx[t], p.idx[t + 1], p.idx[t + 2] }); }
		p.idx = std::move(keep);
	}
	struct Batch { std::vector<const MeshPart *> parts; size_t verts = 0, idx = 0; } batch[5][3];
	for (const MeshPart &p : parts) {
		if (plain_tree(p) || p.idx.empty()) continue;
		// Things in the streets are a mesh of their own: not there from far away, and with fewer triangles on the way.
		// What sits on the houses has most of their triangles, and little of it can be seen from afar.
		const bool trim = (p.group == "building" && one_of(p.material, { "parapet", "chimney", "soot", "roof_hvac", "roof_fan" })) || p.material == "stair_steel" || p.group == "fence";
		const int cls = trim ? 4 : p.group == "vegetation" ? 2 : one_of(p.group, { "pole", "furniture", "street_light", "traffic_sign", "traffic_light", "bicycle", "prop", "guard_rail" }) ? 3 : one_of(p.group, { "building", "stairs", "bridge", "tunnel_wall", "tunnel_skin", "wall", "fence", "guard_rail", "pole", "street_light", "traffic_sign", "furniture", "signage", "car", "bicycle", "prop" }) ? 0 : 1;
		const auto it = looks.find(p.material);
		Batch &b = batch[cls][it == looks.end() ? 0 : it->second.pass];
		b.parts.push_back(&p); b.verts += p.pos.size() / 3; b.idx += p.idx.size();
	}
	// Buildings with a shop sign on a wall get shop windows on the ground floor.
	std::unordered_set<uint32_t> shops;
	if (!signs.empty()) for (const MeshPart &p : parts) if (p.material.compare(0, 7, "facade_") == 0 && p.feat.size() * 3 == p.pos.size()) for (size_t t = 0; t + 2 < p.idx.size(); t += 3) {
		const float *a = p.pos.data() + p.idx[t] * 3, *b = p.pos.data() + p.idx[t + 1] * 3, dx = b[0] - a[0], dz = b[2] - a[2], q = dx * dx + dz * dz;
		if (q < 1) continue;
		for (const auto &s : signs) {
			const float k = ((s[0] - a[0]) * dx + (s[1] - a[2]) * dz) / q;
			if (k > 0 && k < 1 && std::hypot(a[0] + dx * k - s[0], a[2] + dz * k - s[1]) < 0.8f) { shops.insert(p.feat[p.idx[t]]); break; }
		}
	}
	if (!verge.empty()) {
		const Lawn lawn{ verge, verge_n, d.grid.half, busy };
		std::unordered_set<int64_t> seen;
		for (const MeshPart &p : parts) if (p.group == "landcover" && p.feat.size() * 3 == p.pos.size()) for (uint32_t t = 0; t + 2 < p.idx.size(); t += 3) {
			const uint32_t f = p.feat[p.idx[t]];
			if (f < d.features.size() && d.features[f].green) sprout(p, t, Green(d.features[f].green), lawn, seen, T.greens);
		}
		T.greens.sort();
	}
	T.fronts = std::make_shared<Fronts>();
	T.fronts->habits = front_habits;
	// Doors belong to the part of the town whose wall they are in.
	if (const std::vector<double> &D = json_objects["doors"].numbers(); D.size() >= 7) {
		std::vector<char> done(D.size() / 7);
		for (const MeshPart &p : parts) if (p.group == "building" && (p.material.compare(0, 7, "facade_") == 0 || p.material.compare(0, 5, "wall_") == 0 || p.material.compare(0, 5, "hall_") == 0 || p.material == "concrete") && p.nrm.size() == p.pos.size()) for (size_t t = 0; t + 2 < p.idx.size(); t += 3) {
			const float *n = p.nrm.data() + p.idx[t] * 3;
			if (std::fabs(n[1]) > 0.1f) continue;
			float x0 = INFINITY, x1 = -INFINITY, y0 = INFINITY, y1 = -INFINITY;
			const float *a = p.pos.data() + p.idx[t] * 3, tx = -n[2], tz = n[0];
			for (int k = 0; k < 3; k++) { const float *v = p.pos.data() + p.idx[t + k] * 3, x = v[0] * tx + v[2] * tz; x0 = std::min(x0, x); x1 = std::max(x1, x); y0 = std::min(y0, v[1]); y1 = std::max(y1, v[1]); }
			for (size_t i = 0; i < done.size(); i++) {
				const double *q = D.data() + i * 7;
				const float x = float(q[0]), z = float(-q[1]), s = x * tx + z * tz;
				if (done[i] || s < x0 || s > x1 || std::fabs((x - a[0]) * n[0] + (z - a[2]) * n[2]) > 0.2f || q[2] + 1 < y0 || q[2] + 2 > y1 || q[3] * n[0] - q[4] * n[2] < 0.9) continue;
				done[i] = 1;
				T.fronts->doors.push_back({ x, float(q[2]), z, float(q[3]), float(-q[4]), uint8_t(q[5]), float(q[6]), uint8_t(((p.feat.size() * 3 == p.pos.size() ? p.feat[p.idx[t]] : 0) * 2654435761u + uint32_t(i) * 40503u) >> 24) });
			}
		}
	}
	// What is in the way of balconies.
	for (const Json &q : json_objects["lifts"].items) {
		const double yaw = q["yaw"].number(), nx = std::cos(yaw), ny = std::sin(yaw), half = q["kind"].str == "cradle" ? 2.3 : 2.1;
		for (double s = -half; s <= half; s += 0.35) for (double o = -1.1; o < 1; o += 0.35) T.fronts->block(float(q["x"].number() + nx * o - ny * s), float(-(q["y"].number() + ny * o + nx * s)), float(q["h"].number() + 0.5), float(q["top"].number() + 1));
	}
	for (const MeshPart &p : parts) {
		const bool wall = p.material.compare(0, 7, "facade_") == 0;
		if (!wall && !one_of(p.group, { "stairs", "bridge", "signage" })) continue;
		for (size_t t = 0; t + 2 < p.idx.size(); t += 3) {
			const float *v[3] = { p.pos.data() + p.idx[t] * 3, p.pos.data() + p.idx[t + 1] * 3, p.pos.data() + p.idx[t + 2] * 3 };
			const float lo = std::min({ v[0][1], v[1][1], v[2][1] }), hi = std::max({ v[0][1], v[1][1], v[2][1] });
			for (int e = 0; e < 3; e++) {
				const float *a = v[e], *b = v[(e + 1) % 3], L = std::hypot(b[0] - a[0], b[2] - a[2]);
				const int n = std::min(400, int(L * 2.5f) + 1);
				// Billboards hang closer to the wall than a balcony looks: they keep the space around them.
				const float *N = p.group == "signage" && p.nrm.size() == p.pos.size() ? p.nrm.data() + p.idx[t] * 3 : nullptr;
				for (int k = 0; k <= n; k++) for (int o = 0; o < (N ? 4 : 1); o++) {
					const float s = float(k) / n, y = a[1] + (b[1] - a[1]) * s, d = o * 0.45f;
					T.fronts->block(a[0] + (b[0] - a[0]) * s + (N ? N[0] * d : 0), a[2] + (b[2] - a[2]) * s + (N ? N[2] * d : 0), wall ? lo : N ? lo - 0.2f : y - 0.3f, wall ? hi : N ? hi + 0.2f : y + 2.2f);
				}
			}
		}
	}
	static const char *const MESH[5] = { "cast", "flat", "trees", "things", "trim" }, *const PASS[3] = { "solid", "cut", "blend" };
	for (int c = 0; c < 5; c++) {
		Ref<ArrayMesh> mesh;
		for (int s = 0; s < 3; s++) {
			const Batch &b = batch[c][s];
			if (!b.verts) continue;
			if (mesh.is_null()) mesh.instantiate();
			const int surface = mesh->get_surface_count();
			PackedVector3Array pos, nrm;
			PackedVector2Array uv;
			PackedByteArray custom;
			PackedInt32Array idx;
			pos.resize(b.verts); nrm.resize(b.verts); uv.resize(b.verts); custom.resize(b.verts * 4); idx.resize(b.idx);
			float *V = reinterpret_cast<float *>(pos.ptrw()), *N = reinterpret_cast<float *>(nrm.ptrw()), *U = reinterpret_cast<float *>(uv.ptrw());
			uint8_t *C = custom.ptrw();
			int32_t *I = idx.ptrw();
			size_t v0 = 0, i0 = 0;
			for (const MeshPart *pp : b.parts) {
				const MeshPart &p = *pp;
				const size_t n = p.pos.size() / 3;
				Look l;
				// A path across a square of the same pavers would not be seen: it has setts of its own.
				auto li = looks.find(p.group == "path" && p.material == "path_paved" ? "footpath" : p.material);
				if (li == looks.end()) li = looks.find("road");
				if (li != looks.end()) l = li->second;
				const auto gi = groups.find(p.group);
				const uint8_t code[4] = { uint8_t(l.index & 255), uint8_t(gi == groups.end() ? 0 : gi->second), uint8_t(l.index >> 8), 255 };
				std::memcpy(V + v0 * 3, p.pos.data(), n * 12);
				if (p.nrm.size() == n * 3) std::memcpy(N + v0 * 3, p.nrm.data(), n * 12);
				else for (size_t k = 0; k < n; k++) { N[(v0 + k) * 3] = 0; N[(v0 + k) * 3 + 1] = 1; N[(v0 + k) * 3 + 2] = 0; }
				for (size_t k = 0; k < n; k++) {
					const float pu = p.uv.size() == n * 2 ? p.uv[k * 2] : 0, pv = p.uv.size() == n * 2 ? p.uv[k * 2 + 1] : 0;
					// The files count v upward, Godot downward.
					U[(v0 + k) * 2] = l.unit ? l.rect[0] + pu * l.rect[2] : pu * l.su;
					U[(v0 + k) * 2 + 1] = l.unit ? l.rect[1] + (1 - pv) * l.rect[3] : -pv * l.sv;
					std::memcpy(C + (v0 + k) * 4, code, 4);
				}
				// The treads of steel stairs get coordinates of their own, in metres from the front edge, so that it can be marked.
				if (p.material == "stair_steel") for (size_t t = 0; t + 2 < p.idx.size(); t += 3) {
					const uint32_t *q = p.idx.data() + t;
					const float *a = p.pos.data() + q[0] * 3, *b = p.pos.data() + q[1] * 3, *c = p.pos.data() + q[2] * 3;
					if (std::fabs(a[1] - b[1]) + std::fabs(a[1] - c[1]) > 0.002f) continue;
					// Its shortest side runs up the stairs, a face starts at the front (stairs.cpp).
					const float *e[3][2] = { { a, b }, { b, c }, { c, a } };
					float dx = 0, dz = 0, best = 1e9f, most = 0;
					for (auto &w : e) { const float x = w[1][0] - w[0][0], z = w[1][2] - w[0][2], l = std::hypot(x, z); most = std::max(most, l); if (l < best) { best = l; dx = x; dz = z; } }
					if (best < 0.1f || best > 0.4f || most < 1.1f || most > 1.6f) continue;
					dx /= best; dz /= best;
					for (int k = 0; k < 3; k++) {
						const float *v = p.pos.data() + q[k] * 3, x = v[0] - a[0], z = v[2] - a[2];
						U[(v0 + q[k]) * 2] = std::fabs(x * dx + z * dz) * l.su; U[(v0 + q[k]) * 2 + 1] = (x * -dz + z * dx) * l.sv;
						C[(v0 + q[k]) * 4 + 2] |= TREAD;
					}
				}
				// Every building, tree and so on looks a little different: a hash of its number (a);
				// the upper bits of b say what a facade may show.
				if (p.group.compare(0, 6, "tunnel") == 0) for (size_t k = 0; k < n; k++) C[(v0 + k) * 4 + 2] |= p.group == "tunnel_skin" ? COVERED | SKIN : COVERED;
				const bool feats = p.feat.size() == n, facade = p.material.compare(0, 7, "facade_") == 0;
				if (feats) for (size_t k = 0; k < n; k++) {
					uint8_t *c = C + (v0 + k) * 4;
					const uint32_t f = p.feat[k];
					c[3] = uint8_t(((f + 1) * 2654435761u) >> 24);
					// In a painted city the rest by six says which kind of wall it has (painting() in surface.gdshaderinc).
					if (deco && f < d.features.size() && d.features[f].deco >= 0) c[3] = uint8_t(c[3] % 42 * 6 + d.features[f].deco);
					if (!facade) continue;
					if (f < d.features.size() && !std::isnan(d.features[f].under)) c[2] |= RAISED;
					if (shops.count(f)) c[2] |= SHOP;
				}
				if (facade && p.uv.size() == n * 2) for (size_t t = 0; t + 2 < p.idx.size(); t += 3) {
					// Whole bays between the corners of a wall, so that no window is cut in half.
					// Pieces too short for one show the wall between two bays.
					const uint32_t *q = p.idx.data() + t;
					float u0 = INFINITY, u1 = -INFINITY, y0 = INFINITY, y1 = -INFINITY;
					for (int k = 0; k < 3; k++) { u0 = std::min(u0, p.uv[q[k] * 2]); u1 = std::max(u1, p.uv[q[k] * 2]); y0 = std::min(y0, p.pos[q[k] * 3 + 1]); y1 = std::max(y1, p.pos[q[k] * 3 + 1]); }
					const float w = u1 - u0;
					// Every building has its own width of a bay and height of a storey. How many of them there
					// are goes along in steps of 64: for smaller people the shader fits in more, but whole ones.
					const uint32_t r = feats ? (p.feat[q[0]] + 1) * 2246822519u : 0;
					const float su = l.su * (0.84f + 0.42f * float(r >> 24) / 255), sv = l.sv * (0.9f + 0.2f * float(r >> 16 & 255) / 255);
					for (int k = 0; k < 3; k++) {
						float &u = U[(v0 + q[k]) * 2];
						u = w < 1e-3f ? 0 : w < 2 ? (p.uv[q[k] * 2] - u0 - w / 2) * su : (p.uv[q[k] * 2] - u0) / w * std::max(1.f, std::round(w * su));
						if (w >= 2) { const float n = std::max(1.f, std::round(w * su)); if (n < 64) u += 64 * n; }
						if (y1 - y0 < 1.2f) C[(v0 + q[k]) * 4 + 2] |= BAND;
					}
					// Whole storeys too, where the wall ends level: 0.3 m stand in the ground, 0.5 m are the edge of the roof.
					if (t + 5 < p.idx.size() && q[3] == q[0] && q[4] == q[2]) {
						const float top = p.uv[q[2] * 2 + 1], side = p.uv[q[5] * 2 + 1];
						const float low = p.uv[q[0] * 2 + 1];
						if (low >= 0 && std::fabs(p.uv[q[1] * 2 + 1] - low) < 0.01f && std::fabs(top - side) < 0.01f && top > 1.2f && top - low > 0.1f) {
							const float n = std::max(1.f, std::round((top - 0.8f) * sv)), more = n < 64 ? 64 * n : 0;
							// Over an arcade or a neighbour's roof: the storeys of the whole wall (storey_line() of gen/walls.cpp).
							if (low > 0) for (const uint32_t v : { q[0], q[1] }) U[(v0 + v) * 2 + 1] = -low * (0.1f + n) / top;
							for (const uint32_t v : { q[2], q[5] }) U[(v0 + v) * 2 + 1] = -(0.1f + n + more);
							for (const uint32_t v : { q[0], q[1] }) U[(v0 + v) * 2 + 1] -= more;
						}
					}
					if (w >= 2 && y1 - y0 >= 1.2f && l.layer[0] >= 0 && t + 5 < p.idx.size() && q[3] == q[0] && q[4] == q[2]) add_front(*T.fronts, p, q, l, U + v0 * 2, C[(v0 + q[0]) * 4 + 2], C[(v0 + q[0]) * 4 + 3], feats && p.feat[q[0]] < d.features.size() ? d.features[p.feat[q[0]]].home : uint8_t(0), feats && p.feat[q[0]] < d.features.size() && d.features[p.feat[q[0]]].listed);
				}
				// Godot's front faces wind the other way round.
				for (size_t t = 0; t + 2 < p.idx.size(); t += 3) { I[i0 + t] = int32_t(v0 + p.idx[t]); I[i0 + t + 1] = int32_t(v0 + p.idx[t + 2]); I[i0 + t + 2] = int32_t(v0 + p.idx[t + 1]); }
				const bool post = one_of(p.group, { "pole", "street_light", "traffic_sign" });
				if (p.feat.size() == n) {
					std::unordered_map<uint32_t, int> at;
					for (size_t t = 0; t + 2 < p.idx.size(); t += 3) {
						const uint32_t f = p.feat[p.idx[t]];
						if (!post && !(f < d.features.size() && d.features[f].prop >= 0)) continue;
						auto it = at.find(f);
						if (it == at.end()) { it = at.emplace(f, int(poles.size())).first; poles.emplace_back(); poles.back().mesh = mesh; poles.back().surface = surface; poles.back().tag = uint8_t(s | (p.group == "bicycle" ? Soup::BIKE : 0)); T.pole_feature.push_back(int(f)); }
						Pole &q = poles[it->second];
						for (int k = 0; k < 3; k++) {
							const int32_t v = I[i0 + t + k];
							q.vertex.push_back(v);
							q.pos.insert(q.pos.end(), V + v * 3, V + v * 3 + 3); q.nrm.insert(q.nrm.end(), N + v * 3, N + v * 3 + 3); q.uv.insert(q.uv.end(), U + v * 2, U + v * 2 + 2);
							q.custom.insert(q.custom.end(), C + v * 4, C + v * 4 + 4);
						}
					}
				}
				v0 += n; i0 += p.idx.size();
			}
			Array a;
			a.resize(Mesh::ARRAY_MAX);
			a[Mesh::ARRAY_VERTEX] = pos; a[Mesh::ARRAY_NORMAL] = nrm; a[Mesh::ARRAY_TEX_UV] = uv; a[Mesh::ARRAY_CUSTOM0] = custom; a[Mesh::ARRAY_INDEX] = idx;
			Dictionary less;
			if (c == 4) less = thin_out(V, b.verts, idx);
			else if (c == 3 && b.idx > 1500) {
				Ref<ImporterMesh> im;
				im.instantiate();
				im->add_surface(Mesh::PRIMITIVE_TRIANGLES, a);
				im->generate_lods(180, 60, Array());
				// Not further than to where a post would fall apart.
				for (int l = 0; l < im->get_surface_lod_count(0); l++) if (const float off = im->get_surface_lod_size(0, l); off < 0.25f) less[off] = im->get_surface_lod_indices(0, l);
			}
			mesh->add_surface_from_arrays(Mesh::PRIMITIVE_TRIANGLES, a, TypedArray<Array>(), less, BitField<Mesh::ArrayFormat>(int64_t(Mesh::ARRAY_CUSTOM_RGBA8_UNORM) << Mesh::ARRAY_FORMAT_CUSTOM0_SHIFT));
			mesh->surface_set_name(surface, PASS[s]);
		}
		if (mesh.is_valid()) out[MESH[c]] = mesh;
	}
	return T;
}

// Takes triangles of a feature out of the tiles, those whose middle `take` wants.
void OsmMap::cut(int feature, const Cut &c, Soup &out) {
	cuts[feature].push_back(c);
	const auto it = pole_of.find(feature);
	if (it != pole_of.end()) for (const auto &[tile, pole] : it->second) carve(tile, pole, c, out);
}
void OsmMap::carve(int tile, int pole, const Cut &c, Soup &out) {
	// Their vertices move into one point under the ground: nothing is drawn there any more.
	const float at[3] = { float(c.hole.x), float(c.hole.y - 50), float(c.hole.z) };
	PackedByteArray zero;
	zero.resize(12);
	std::memcpy(zero.ptrw(), at, 12);
	Pole &p = tiles[size_t(tile)].poles[size_t(pole)], keep;
	for (size_t t = 0; t + 2 < p.vertex.size(); t += 3) {
		const float *q = &p.pos[t * 3];
		const bool yes = c.take((q[0] + q[3] + q[6]) / 3, -(q[2] + q[5] + q[8]) / 3);
		if (yes) out.tag.push_back(p.tag);
		for (size_t k = t; k < t + 3; k++) {
			Soup &o = yes ? out : keep;
			o.pos.insert(o.pos.end(), &p.pos[k * 3], &p.pos[k * 3] + 3); o.nrm.insert(o.nrm.end(), &p.nrm[k * 3], &p.nrm[k * 3] + 3);
			o.uv.insert(o.uv.end(), &p.uv[k * 2], &p.uv[k * 2] + 2); o.custom.insert(o.custom.end(), &p.custom[k * 4], &p.custom[k * 4] + 4);
			if (yes) p.mesh->surface_update_vertex_region(p.surface, p.vertex[k] * 12, zero); else keep.vertex.push_back(p.vertex[k]);
		}
	}
	keep.mesh = p.mesh; keep.surface = p.surface; keep.tag = p.tag;
	p = std::move(keep);
}
Ref<ArrayMesh> OsmMap::detach(int feature, double x, double y, double h, double r) {
	Soup s;
	cut(feature, { Vector3(real_t(x), real_t(h), real_t(-y)), [=](double px, double py) { return jhypot(px - x, py - y) <= r; } }, s);
	if (s.tag.empty()) return Ref<ArrayMesh>();
	for (size_t v = 0; v < s.verts(); v++) { s.pos[v * 3] -= float(x); s.pos[v * 3 + 1] -= float(h); s.pos[v * 3 + 2] += float(y); }
	return s.mesh();
}
// A prop in its own frame: x along the length, y left, z up; the origin at its middle, height 0.
Soup OsmMap::cut_prop(const Knock &k) {
	Soup s;
	const double c = std::cos(k.yaw), n = std::sin(k.yaw);
	const Vector3 hole(real_t(k.x), real_t(k.h), real_t(-k.y));
	cut(k.feature, { hole, [c, n, x = k.x, y = k.y, hl = k.hl, hw = k.hw](double px, double py) { const double dx = px - x, dy = py - y; return std::fabs(dx * c + dy * n) < hl + 0.05 && std::fabs(-dx * n + dy * c) < hw + 0.05; } }, s);
	for (int f : k.more) cut(f, { hole, [](double, double) { return true; } }, s);
	for (std::vector<float> *l : { &s.pos, &s.nrm }) for (size_t v = 0; v < s.verts(); v++) {
		float *p = &(*l)[v * 3];
		const double x = p[0] - (l == &s.pos ? k.x : 0), y = -p[2] - (l == &s.pos ? k.y : 0), z = p[1];
		p[0] = float(x * c + y * n); p[1] = float(-x * n + y * c); p[2] = float(z);
	}
	return s;
}
Ref<ArrayMesh> Soup::mesh() const {
	static const char *const PASS[3] = { "solid", "cut", "blend" };
	Ref<ArrayMesh> out;
	for (int pass = 0; pass < 3; pass++) {
		PackedVector3Array p, n;
		PackedVector2Array u;
		PackedByteArray c;
		for (size_t t = 0; t < tag.size(); t++) {
			if ((tag[t] & 3) != pass) continue;
			for (size_t v = t * 3; v < t * 3 + 3; v++) {
				p.push_back(Vector3(pos[v * 3], pos[v * 3 + 1], pos[v * 3 + 2])); n.push_back(Vector3(nrm[v * 3], nrm[v * 3 + 1], nrm[v * 3 + 2]));
				u.push_back(Vector2(uv[v * 2], uv[v * 2 + 1]));
				for (int k = 0; k < 4; k++) c.push_back(custom[v * 4 + k]);
			}
		}
		if (p.is_empty()) continue;
		if (out.is_null()) out.instantiate();
		Array a;
		a.resize(Mesh::ARRAY_MAX);
		a[Mesh::ARRAY_VERTEX] = p; a[Mesh::ARRAY_NORMAL] = n; a[Mesh::ARRAY_TEX_UV] = u; a[Mesh::ARRAY_CUSTOM0] = c;
		out->add_surface_from_arrays(Mesh::PRIMITIVE_TRIANGLES, a, TypedArray<Array>(), Dictionary(), BitField<Mesh::ArrayFormat>(int64_t(Mesh::ARRAY_CUSTOM_RGBA8_UNORM) << Mesh::ARRAY_FORMAT_CUSTOM0_SHIFT));
		out->surface_set_name(out->get_surface_count() - 1, PASS[pass]);
	}
	return out;
}

void OsmMap::build_nav(const PackedFloat64Array &p) {
	std::vector<ParkedBox> v;
	for (int64_t i = 0; i + 4 < p.size(); i += 5) v.push_back({ p[i], p[i + 1], p[i + 2], p[i + 3], p[i + 4] });
	d.build_nav(v);
}

bool OsmMap::car_blocked(double x, double y, double yaw, double L, double W, double h, double H, double force, bool over) {
	std::vector<int> s;
	const bool r = d.grid.car_blocked(x, y, yaw, L, W, h, H, force >= 0 ? &s : nullptr, force, over);
	hit.clear();
	for (int i : s) hit.push_back(i);
	return r;
}
Array OsmMap::lakes(double least) const {
	Array a;
	for (const WalkGrid::Lake &l : d.grid.lakes(least)) {
		PackedVector3Array p;
		for (size_t i = 0; i + 2 < l.shore.size(); i += 3) p.push_back(Vector3(real_t(l.shore[i]), real_t(l.shore[i + 1]), real_t(l.shore[i + 2])));
		Dictionary o;
		o["area"] = l.area; o["wide"] = l.wide; o["shore"] = p;
		a.push_back(o);
	}
	return a;
}
bool OsmMap::is_lamp(int i) const {
	const auto &s = d.grid.shapes();
	return i >= 0 && i < int(s.size()) && s[i].knock >= 0 && d.grid.knocks[s[i].knock].kind == "lamp";
}
double OsmMap::drag(int i) const {
	const auto &s = d.grid.shapes();
	if (i < 0 || i >= int(s.size()) || s[size_t(i)].knock < 0) return 1;
	const Knock &k = d.grid.knocks[size_t(s[size_t(i)].knock)];
	return k.kind == "lamp" ? 0.78 : k.kind == "prop" ? 1 : k.kind == "signal" ? 0.85 : 0.92;
}
Array OsmMap::take_fallen() {
	Array a;
	for (const Fallen &f : d.grid.fallen) {
		const Knock &k = d.grid.knocks[f.knock];
		Dictionary o;
		o["x"] = k.x; o["y"] = k.y; o["h"] = k.h; o["H"] = k.H; o["feature"] = k.feature; o["lamp"] = k.lamp; o["kind"] = String(k.kind.c_str()); o["what"] = k.prop < 0 ? String() : String(PROP_KINDS[k.prop].name);
		o["knock"] = f.knock; o["blast"] = f.blast ? f.speed : 0.0; o["r"] = jhypot(k.hl, k.hw);
		o["vx"] = f.vx; o["vy"] = f.vy; o["speed"] = f.speed;
		a.push_back(o);
	}
	d.grid.fallen.clear();
	return a;
}

Array OsmMap::props() const {
	Array a;
	for (const Shape &s : d.grid.shapes()) {
		if (s.knock < 0 || s.gone) continue;
		const Knock &k = d.grid.knocks[size_t(s.knock)];
		if (k.prop < 0) continue;
		Dictionary o;
		o["kind"] = String(PROP_KINDS[k.prop].name); o["x"] = k.x; o["y"] = k.y; o["h"] = k.h; o["yaw"] = k.yaw; o["hl"] = k.hl; o["hw"] = k.hw; o["soft"] = s.soft;
		a.push_back(o);
	}
	return a;
}
Dictionary OsmMap::signal(int i) {
	Dictionary o;
	if (i < 0 || i >= int(d.graph.heads.size())) return o;
	SignalHead &h = d.graph.heads[size_t(i)];
	h.down = true;
	o["yaw"] = h.yaw; o["ped"] = h.ped;
	return o;
}

PackedVector2Array OsmMap::nav_path(double ax, double ay, double bx, double by) {
	PackedVector2Array o;
	for (const NavPoint &p : d.nav.path(ax, ay, bx, by)) o.push_back(Vector2(real_t(p.x), real_t(p.y)));
	return o;
}
PackedVector2Array OsmMap::car_path(double ax, double ay, double bx, double by) {
	PackedVector2Array o;
	for (const NavPoint &p : d.nav.car_path(ax, ay, bx, by)) o.push_back(Vector2(real_t(p.x), real_t(p.y)));
	return o;
}
bool OsmMap::near_rail(double x, double y, double r) const {
	for (const RailLink &l : d.graph.rail.links) if (!l.under) for (size_t i = 0; i + 5 < l.pts.size(); i += 3) {
		const double ax = l.pts[i], ay = l.pts[i + 1], dx = l.pts[i + 3] - ax, dy = l.pts[i + 4] - ay, L = dx * dx + dy * dy;
		const double t = L > 0 ? std::min(1.0, std::max(0.0, ((x - ax) * dx + (y - ay) * dy) / L)) : 0;
		if (jhypot(ax + dx * t - x, ay + dy * t - y) < r) return true;
	}
	return false;
}
Dictionary OsmMap::lane(int i) const {
	Dictionary o;
	if (i < 0 || i >= int(d.lanes.size())) return o;
	const LaneSample &s = d.lanes[i];
	o["x"] = s.x; o["y"] = s.y; o["h"] = s.h; o["yaw"] = s.yaw; o["name"] = s.street >= 0 ? String::utf8(d.streets[s.street].c_str()) : String();
	return o;
}
double OsmMap::speed_limit(double x, double y, double h) const {
	double best = 5, v = 0;
	if (d.has_traffic) for (const Path &p : d.graph.paths) {
		if (p.kind == Path::Other || p.pts.size() < 6 || p.under != (std::fabs(p.pts[2] - h) < 3 && !std::isnan(d.grid.bore(x, y, h))) || jhypot(p.pts[0] - x, p.pts[1] - y) > p.len + best) continue;
		for (size_t i = 0; i + 5 < p.pts.size(); i += 3) {
			const double dx = p.pts[i + 3] - p.pts[i], dy = p.pts[i + 4] - p.pts[i + 1], l2 = dx * dx + dy * dy;
			const double t = l2 > 0 ? std::min(1.0, std::max(0.0, ((x - p.pts[i]) * dx + (y - p.pts[i + 1]) * dy) / l2)) : 0;
			const double e = jhypot(p.pts[i] + dx * t - x, p.pts[i + 1] + dy * t - y);
			// Bends inside a junction are slower than the street they belong to.
			if (e < best - (p.kind == Path::Conn ? 1.5 : 0)) { best = e; v = p.vmax; }
		}
	}
	return v * 3.6;
}
PackedVector2Array OsmMap::street_route(double ax, double ay, double bx, double by, bool walk, double ah, double bh) const {
	PackedVector2Array o;
	if (!d.has_traffic) return o;
	auto way = walk ? d.roads.walk(d.graph, ax, ay, bx, by) : std::vector<NavPoint>();
	if (way.empty()) way = d.roads.route(d.graph, ax, ay, bx, by, covered(ax, ay, ah), covered(bx, by, bh));
	for (const NavPoint &p : way) o.push_back(Vector2(float(p.x), float(p.y)));
	return o;
}
Dictionary OsmMap::street_ahead(double x, double y, double yaw, double dist) const {
	Dictionary o;
	const Streets::Spot s = d.has_traffic ? d.roads.ahead(d.graph, x, y, yaw, dist) : Streets::Spot();
	if (s.ok) { o["x"] = s.x; o["y"] = s.y; o["h"] = s.h; o["yaw"] = s.yaw; }
	return o;
}
PackedFloat32Array OsmMap::walk_nodes() const {
	PackedFloat32Array o;
	const auto &n = d.graph.ped_nodes;
	o.resize(n.size());
	if (n.size()) std::memcpy(o.ptrw(), n.data(), n.size() * 4);
	return o;
}

Dictionary OsmMap::take_areas() {
	Dictionary out;
	for (const auto &a : areas) {
		PackedVector2Array t;
		t.resize(int64_t(a.second.size() / 2));
		Vector2 *w = t.ptrw();
		for (size_t i = 0; i * 2 < a.second.size(); i++) w[i] = Vector2(a.second[i * 2], a.second[i * 2 + 1]);
		out[String(a.first.c_str())] = t;
	}
	areas.clear();
	return out;
}
PackedByteArray OsmMap::block_mask() const {
	const WalkGrid &g = d.grid;
	PackedByteArray out;
	out.resize(int64_t(g.n) * g.n * 2);
	uint8_t *w = out.ptrw();
	for (int j = 0; j < g.n; j++) for (int i = 0; i < g.n; i++) {
		const size_t k = size_t(j) * g.n + i;
		uint8_t *q = w + (size_t(g.n - 1 - j) * g.n + i) * 2;
		q[0] = 255; q[1] = g.block[k] > -INFINITY || g.ov_top[k] > -INFINITY || g.obj_top[k] > -INFINITY ? 255 : 0;
	}
	return out;
}
// Under the streets. segs: ax, ay, bx, by, half the width; starts: x, y of the entrances.
bool OsmMap::below_build(const PackedFloat64Array &segs, const PackedFloat64Array &starts) {
	std::vector<Below::Seg> s;
	for (int i = 0; i + 4 < segs.size(); i += 5) s.push_back({ segs[i], segs[i + 1], segs[i + 2], segs[i + 3], segs[i + 4] });
	d.grid.below.build(d.grid.half, s, std::vector<double>(starts.ptr(), starts.ptr() + starts.size()));
	return !d.grid.below.lamps.empty();
}
Array OsmMap::below_mesh(const Array &rails) const {
	std::vector<std::vector<double>> r;
	for (int i = 0; i < rails.size(); i++) { const PackedVector2Array l = rails[i]; r.emplace_back(); for (const Vector2 &p : l) { r.back().push_back(p.x); r.back().push_back(p.y); } }
	Array out;
	for (const BelowMesh &m : d.grid.below.mesh(r)) {
		PackedVector3Array p, n;
		PackedColorArray c;
		const int k = int(m.pos.size() / 3);
		p.resize(k); n.resize(k); c.resize(k);
		for (int i = 0; i < k; i++) { p[i] = Vector3(m.pos[i * 3], m.pos[i * 3 + 1], m.pos[i * 3 + 2]); n[i] = Vector3(m.nrm[i * 3], m.nrm[i * 3 + 1], m.nrm[i * 3 + 2]); c[i] = Color(m.col[i * 4], m.col[i * 4 + 1], m.col[i * 4 + 2], 1); }
		Array a;
		a.resize(Mesh::ARRAY_MAX);
		a[Mesh::ARRAY_VERTEX] = p; a[Mesh::ARRAY_NORMAL] = n; a[Mesh::ARRAY_COLOR] = c;
		out.push_back(a);
	}
	return out;
}
// The main streets, for sewers under them where there are no tunnels.
Array OsmMap::main_streets(int rank) const {
	Array out;
	for (const Path &p : d.graph.paths) if (p.kind != Path::Other && p.rank >= rank && !p.under) {
		PackedVector2Array l;
		for (size_t i = 0; i + 2 < p.pts.size(); i += 3) l.push_back(Vector2(p.pts[i], -p.pts[i + 1]));
		if (l.size() > 1) out.push_back(l);
	}
	return out;
}
// Lanes in tunnels, for the maps.
Array OsmMap::tunnels() const {
	Array out;
	for (const Path &p : d.graph.paths) if (p.under) {
		PackedVector2Array l;
		for (size_t i = 0; i + 2 < p.pts.size(); i += 3) l.push_back(Vector2(p.pts[i], -p.pts[i + 1]));
		if (l.size() > 1) out.push_back(l);
	}
	return out;
}
Array OsmMap::rail_tunnels() const {
	Array out;
	for (const RailLink &r : d.graph.rail.links) if (r.under) {
		PackedVector2Array l;
		for (size_t i = 0; i + 2 < r.pts.size(); i += 3) l.push_back(Vector2(r.pts[i], -r.pts[i + 1]));
		if (l.size() > 1) out.push_back(l);
	}
	return out;
}
Array OsmMap::lines(int kind) const {
	Array out;
	const auto add = [&](const std::vector<float> &p) {
		PackedVector2Array l;
		for (size_t i = 0; i + 2 < p.size(); i += 3) l.push_back(Vector2(p[i], -p[i + 1]));
		if (l.size() > 1) out.push_back(l);
	};
	if (kind < 2) { for (const Path &p : d.graph.paths) if ((p.kind == Path::Other) == (kind == 1) && !p.under) add(p.pts); }
	else for (const WalkLink &l : d.graph.ped_links) if ((l.cw >= 0) == (kind == 3)) add(l.pts);
	return out;
}

// Where wheels run and people walk, for the shaders. Red falls from 1 in the middle of a lane to 0
// at 1.6 m, so that they find the two wheels in it; green is 1 on footways. North row first.
Ref<Image> OsmMap::tracks(int side, double cx, double cy, double half) const {
	ERR_FAIL_COND_V(side < 2, Ref<Image>());
	PackedByteArray b;
	b.resize(int64_t(side) * side * 2);
	b.fill(0);
	uint8_t *q = b.ptrw();
	const double m = 2 * half / side;
	const auto draw = [&](const std::vector<float> &p, int ch, double reach, double sharp) {
		for (size_t i = 0; i + 5 < p.size(); i += 3) {
			const double ax = p[i] - cx, ay = cy - p[i + 1], dx = p[i + 3] - p[i], dy = p[i + 1] - p[i + 4], len = dx * dx + dy * dy;
			const int u0 = std::max(0, int((std::min(ax, ax + dx) - reach + half) / m)), u1 = std::min(side - 1, int((std::max(ax, ax + dx) + reach + half) / m));
			const int v0 = std::max(0, int((std::min(ay, ay + dy) - reach + half) / m)), v1 = std::min(side - 1, int((std::max(ay, ay + dy) + reach + half) / m));
			for (int v = v0; v <= v1; v++) for (int u = u0; u <= u1; u++) {
				const double x = (u + 0.5) * m - half - ax, y = (v + 0.5) * m - half - ay, t = len > 0 ? std::clamp((x * dx + y * dy) / len, 0.0, 1.0) : 0;
				const double k = std::clamp((1 - std::hypot(x - t * dx, y - t * dy) / reach) * sharp, 0.0, 1.0);
				uint8_t &o = q[(size_t(v) * side + u) * 2 + ch];
				o = std::max(o, uint8_t(std::lround(k * 255)));
			}
		}
	};
	for (const Path &p : d.graph.paths) if (p.kind != Path::Other && !p.under) draw(p.pts, 0, 1.6, 1);
	for (const WalkLink &l : d.graph.ped_links) if (l.cw < 0) draw(l.pts, 1, 1.3, 2);
	// Beyond the picture the last pixel goes on: nothing there.
	for (int i = 0; i < side; i++) for (const size_t k : { size_t(i), size_t(side - 1) * side + i, size_t(i) * side, size_t(i) * side + side - 1 }) q[k * 2] = q[k * 2 + 1] = 0;
	return Image::create_from_data(side, side, false, Image::FORMAT_RG8, b);
}

void OsmMap::set_front_habits(const Dictionary &d) {
	front_habits = Fronts::Habits();
	for (auto [name, to] : { std::pair("escapes", &front_habits.escapes), std::pair("coolers", &front_habits.coolers), std::pair("galleries", &front_habits.galleries), std::pair("rails", &front_habits.rails),
			std::pair("balconettes", &front_habits.balconettes), std::pair("shutters", &front_habits.shutters), std::pair("washing", &front_habits.washing), std::pair("sunshades", &front_habits.sunshades) })
		if (d.has(name)) *to = float(double(d[name]));
}
void OsmMap::_bind_methods() {
	ClassDB::bind_method(D_METHOD("collect_areas"), &OsmMap::collect_areas);
	ClassDB::bind_method(D_METHOD("take_areas"), &OsmMap::take_areas);
	ClassDB::bind_method(D_METHOD("block_mask"), &OsmMap::block_mask);
	ClassDB::bind_method(D_METHOD("lines", "kind"), &OsmMap::lines);
	ClassDB::bind_method(D_METHOD("below_build", "segs", "starts"), &OsmMap::below_build);
	ClassDB::bind_method(D_METHOD("below_mesh", "rails"), &OsmMap::below_mesh);
	ClassDB::bind_method(D_METHOD("below_wall", "x", "y"), &OsmMap::below_wall);
	ClassDB::bind_method(D_METHOD("main_streets", "rank"), &OsmMap::main_streets);
	ClassDB::bind_method(D_METHOD("tracks", "side", "x", "y", "half"), &OsmMap::tracks);
	ClassDB::bind_method(D_METHOD("begin", "half"), &OsmMap::begin);
	ClassDB::bind_method(D_METHOD("set_materials", "materials", "groups"), &OsmMap::set_materials);
	ClassDB::bind_method(D_METHOD("set_features", "json"), &OsmMap::set_features);
	ClassDB::bind_method(D_METHOD("set_deco", "on"), &OsmMap::set_deco);
	ClassDB::bind_method(D_METHOD("set_front_habits", "habits"), &OsmMap::set_front_habits);
	ClassDB::bind_method(D_METHOD("begin_tiles", "count"), &OsmMap::begin_tiles);
	ClassDB::bind_method(D_METHOD("load_tile", "index", "glb"), &OsmMap::load_tile);
	ClassDB::bind_method(D_METHOD("drop_tile", "index"), &OsmMap::drop_tile);
	ClassDB::bind_method(D_METHOD("begin_survey"), &OsmMap::begin_survey);
	ClassDB::bind_method(D_METHOD("survey", "index", "glb"), &OsmMap::survey);
	ClassDB::bind_method(D_METHOD("ground", "z0", "z1"), &OsmMap::ground);
	ClassDB::bind_method(D_METHOD("verges", "z0", "z1"), &OsmMap::verges);
	ClassDB::bind_method(D_METHOD("release", "z"), &OsmMap::release);
	ClassDB::bind_method(D_METHOD("pack", "part"), &OsmMap::pack);
	ClassDB::bind_method(D_METHOD("unpack", "part", "bytes"), &OsmMap::unpack);
	ClassDB::bind_method(D_METHOD("take_verges"), &OsmMap::take_verges);
	ClassDB::bind_method(D_METHOD("navigation", "band", "of"), &OsmMap::navigation);
	ClassDB::bind_method(D_METHOD("navigation_lanes"), &OsmMap::navigation_lanes);
	ClassDB::bind_method(D_METHOD("tiles_done"), &OsmMap::tiles_done);
	ClassDB::bind_method(D_METHOD("take_tile", "index"), &OsmMap::take_tile);
	ClassDB::bind_method(D_METHOD("fronts", "index"), &OsmMap::fronts);
	ClassDB::bind_method(D_METHOD("build_fronts", "ticket", "size"), &OsmMap::build_fronts);
	ClassDB::bind_method(D_METHOD("aerials", "index", "keep"), &OsmMap::aerials);
	ClassDB::bind_method(D_METHOD("masts"), &OsmMap::masts);
	ClassDB::bind_method(D_METHOD("aerial_count"), &OsmMap::aerial_count);
	ClassDB::bind_method(D_METHOD("greens", "index"), &OsmMap::greens);
	ClassDB::bind_method(D_METHOD("plants_near", "x", "y", "r", "bushes"), &OsmMap::plants_near);
	ClassDB::bind_method(D_METHOD("lawn", "x", "y"), &OsmMap::lawn);
	ClassDB::bind_method(D_METHOD("balconies"), &OsmMap::balconies);
	ClassDB::bind_method(D_METHOD("load_json", "json", "traffic"), &OsmMap::load_json);
	ClassDB::bind_method(D_METHOD("finish"), &OsmMap::finish);
	ClassDB::bind_method(D_METHOD("build_nav", "parked"), &OsmMap::build_nav);
	ClassDB::bind_method(D_METHOD("height", "x", "y", "ref", "climb"), &OsmMap::height, DEFVAL(0.0), DEFVAL(1.2));
	ClassDB::bind_method(D_METHOD("blocked", "x", "y", "h", "head", "step", "rad", "over_water"), &OsmMap::blocked, DEFVAL(1.9), DEFVAL(0.8), DEFVAL(0.25), DEFVAL(false));
	ClassDB::bind_method(D_METHOD("shot_blocked", "x", "y", "h"), &OsmMap::shot_blocked);
	ClassDB::bind_method(D_METHOD("wet", "x", "y"), &OsmMap::wet);
	ClassDB::bind_method(D_METHOD("water_level"), &OsmMap::water_level);
	ClassDB::bind_method(D_METHOD("afloat", "x", "y", "yaw", "length", "width", "height"), &OsmMap::afloat);
	ClassDB::bind_method(D_METHOD("sight", "ax", "ay", "bx", "by", "h"), &OsmMap::sight);
	ClassDB::bind_method(D_METHOD("on_foot_to_street", "x", "y", "h"), &OsmMap::on_foot_to_street);
	ClassDB::bind_method(D_METHOD("fence_top", "x", "y", "h", "rad"), &OsmMap::fence_top);
	ClassDB::bind_method(D_METHOD("set_hollows", "list"), &OsmMap::set_hollows);
	ClassDB::bind_method(D_METHOD("walls_near", "x", "y", "r"), &OsmMap::walls_near);
	ClassDB::bind_method(D_METHOD("drop_posts"), &OsmMap::drop_posts);
	ClassDB::bind_method(D_METHOD("add_post", "x", "y", "r"), &OsmMap::add_post);
	ClassDB::bind_method(D_METHOD("near_rail", "x", "y", "r"), &OsmMap::near_rail);
	ClassDB::bind_method(D_METHOD("lakes", "least"), &OsmMap::lakes);
	ClassDB::bind_method(D_METHOD("car_blocked", "x", "y", "yaw", "length", "width", "h", "height", "force", "over_water"), &OsmMap::car_blocked, DEFVAL(-1.0), DEFVAL(false));
	ClassDB::bind_method(D_METHOD("smashed"), &OsmMap::smashed);
	ClassDB::bind_method(D_METHOD("is_lamp", "shape"), &OsmMap::is_lamp);
	ClassDB::bind_method(D_METHOD("fix_props", "on"), &OsmMap::fix_props);
	ClassDB::bind_method(D_METHOD("drag", "shape"), &OsmMap::drag);
	ClassDB::bind_method(D_METHOD("erase_prop", "knock"), &OsmMap::erase_prop);
	ClassDB::bind_method(D_METHOD("props"), &OsmMap::props);
	ClassDB::bind_method(D_METHOD("signal", "head"), &OsmMap::signal);
	ClassDB::bind_method(D_METHOD("knock_down", "shape", "vx", "vy", "speed"), &OsmMap::knock_down);
	ClassDB::bind_method(D_METHOD("knock_near", "x", "y", "r", "speed"), &OsmMap::knock_near, DEFVAL(8.0));
	ClassDB::bind_method(D_METHOD("take_fallen"), &OsmMap::take_fallen);
	ClassDB::bind_method(D_METHOD("detach", "feature", "x", "y", "h", "r"), &OsmMap::detach);
	ClassDB::bind_method(D_METHOD("nav_path", "ax", "ay", "bx", "by"), &OsmMap::nav_path);
	ClassDB::bind_method(D_METHOD("nav_clear", "ax", "ay", "bx", "by"), &OsmMap::nav_clear);
	ClassDB::bind_method(D_METHOD("car_path", "ax", "ay", "bx", "by"), &OsmMap::car_path);
	ClassDB::bind_method(D_METHOD("car_clear", "ax", "ay", "bx", "by"), &OsmMap::car_clear);
	ClassDB::bind_method(D_METHOD("car_joined", "ax", "ay", "bx", "by"), &OsmMap::car_joined);
	ClassDB::bind_method(D_METHOD("nav_free", "x", "y"), &OsmMap::nav_free);
	ClassDB::bind_method(D_METHOD("lane_count"), &OsmMap::lane_count);
	ClassDB::bind_method(D_METHOD("near_lane", "x", "y", "r", "named"), &OsmMap::near_lane, DEFVAL(false));
	ClassDB::bind_method(D_METHOD("street_route", "ax", "ay", "bx", "by", "walk", "ah", "bh"), &OsmMap::street_route, DEFVAL(false), DEFVAL(0.0), DEFVAL(0.0));
	ClassDB::bind_method(D_METHOD("street_ahead", "x", "y", "yaw", "dist"), &OsmMap::street_ahead);
	ClassDB::bind_method(D_METHOD("lane", "index"), &OsmMap::lane);
	ClassDB::bind_method(D_METHOD("speed_limit", "x", "y", "h"), &OsmMap::speed_limit, DEFVAL(0.0));
	ClassDB::bind_method(D_METHOD("covered", "x", "y", "h"), &OsmMap::covered);
	ClassDB::bind_method(D_METHOD("tunnels"), &OsmMap::tunnels);
	ClassDB::bind_method(D_METHOD("rail_tunnels"), &OsmMap::rail_tunnels);
	ClassDB::bind_method(D_METHOD("signs"), &OsmMap::signs);
	ClassDB::bind_method(D_METHOD("take_shrubs"), &OsmMap::take_shrubs);
	ClassDB::bind_method(D_METHOD("take_planters"), &OsmMap::take_planters);
	ClassDB::bind_method(D_METHOD("take_overhead"), &OsmMap::take_overhead);
	ClassDB::bind_method(D_METHOD("walk_nodes"), &OsmMap::walk_nodes);
	ClassDB::bind_method(D_METHOD("head_count"), &OsmMap::head_count);
}

} // namespace osmcore
