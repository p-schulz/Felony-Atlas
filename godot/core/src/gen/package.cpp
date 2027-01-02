// The files of a map package (tools/lib/package.mjs, glb.mjs): glTF tiles, and JSON for
// features, objects, traffic and districts.
#include "package.h"
#include "writer.h"

#include <cstring>
#include <map>

namespace osmcore::gen {
namespace {

// Compact JSON -> indented by one space, as JSON.stringify(…, null, 1).
std::string pretty(const std::string &c) {
	std::string o;
	int depth = 0;
	bool str = false;
	auto line = [&] { o += '\n'; o.append(size_t(depth), ' '); };
	for (size_t i = 0; i < c.size(); i++) {
		const char x = c[i];
		if (str) { o += x; if (x == '\\') o += c[++i]; else if (x == '"') str = false; continue; }
		if (x == '"') { str = true; o += x; }
		else if (x == '{' || x == '[') { o += x; if (c[i + 1] == '}' || c[i + 1] == ']') o += c[++i]; else { depth++; line(); } }
		else if (x == '}' || x == ']') { depth--; line(); o += x; }
		else if (x == ',') { o += x; line(); }
		else if (x == ':') o += ": ";
		else o += x;
	}
	return o;
}

// ---------- tiles ----------
// One mesh per group and material, in metres. Vertices hold POSITION (float), NORMAL (signed
// bytes), TEXCOORD_0 (float, metres) and _FEATURE_ID (float, one per vertex).
struct Part { const MeshBuf *m; std::vector<float> pos, uv, feat; std::vector<int8_t> nrm; std::vector<uint32_t> idx; };
struct Tile { int i, j; std::vector<Part> parts; };

// Area-weighted vertex normals over shared indices.
std::vector<float> normals(const std::vector<float> &P, const std::vector<uint32_t> &I) {
	std::vector<float> N(P.size());
	for (size_t t = 0; t < I.size(); t += 3) {
		const size_t a = I[t] * 3, b = I[t + 1] * 3, c = I[t + 2] * 3;
		double e[3], d[3];
		for (int q = 0; q < 3; q++) { e[q] = double(P[c + q]) - P[b + q]; d[q] = double(P[a + q]) - P[b + q]; }
		const double n[3] = { e[1] * d[2] - e[2] * d[1], e[2] * d[0] - e[0] * d[2], e[0] * d[1] - e[1] * d[0] };
		for (size_t v : { a, b, c }) for (int q = 0; q < 3; q++) N[v + q] = float(double(N[v + q]) + n[q]);
	}
	for (size_t i = 0; i < N.size(); i += 3) {
		double l = jhypot(N[i], N[i + 1], N[i + 2]);
		if (l == 0) l = 1;
		for (int q = 0; q < 3; q++) N[i + q] = float(double(N[i + q]) / l);
	}
	return N;
}
void split(const MeshBuf &m, const std::vector<float> &P, double half, double size, std::vector<Tile> &tiles, std::unordered_map<int, int> &at) {
	const int n = int(jmax(1, std::ceil((2 * half) / size)));
	const std::vector<float> N = normals(P, m.idx);
	struct Out { std::unordered_map<uint64_t, uint32_t> map; std::vector<uint32_t> v; std::vector<int> f; std::vector<uint32_t> idx; };
	OrderedMap<int, Out> per;
	auto cell = [&](double v) { return int(jmin(n - 1, jmax(0, std::floor((v + half) / size)))); };
	for (size_t t = 0; t < m.idx.size(); t += 3) {
		const size_t a = m.idx[t] * 3, b = m.idx[t + 1] * 3, c = m.idx[t + 2] * 3;
		Out &o = per[cell((double(P[a]) + P[b] + P[c]) / 3) * n + cell((double(P[a + 2]) + P[b + 2] + P[c + 2]) / 3)];
		const int f = m.tri[t / 3];
		for (int q = 0; q < 3; q++) {
			const uint32_t v = m.idx[t + q];
			auto [it, fresh] = o.map.try_emplace(uint64_t(v) << 32 | uint32_t(f), uint32_t(o.v.size()));
			if (fresh) { o.v.push_back(v); o.f.push_back(f); }
			o.idx.push_back(it->second);
		}
	}
	for (auto &[k, o] : per) {
		auto [it, fresh] = at.try_emplace(k, int(tiles.size()));
		if (fresh) tiles.push_back({ k / n, k % n, {} });
		Part p;
		p.m = &m;
		for (size_t w = 0; w < o.v.size(); w++) {
			const size_t v = o.v[w];
			for (int q = 0; q < 3; q++) { p.pos.push_back(P[v * 3 + q]); p.nrm.push_back(int8_t(mround(double(N[v * 3 + q]) * 127))); }
			p.nrm.push_back(0);
			p.uv.push_back(m.uv[v * 2]); p.uv.push_back(m.uv[v * 2 + 1]);
			p.feat.push_back(float(o.f[w]));
		}
		p.idx = std::move(o.idx);
		tiles[it->second].parts.push_back(std::move(p));
	}
}
std::string write_glb(const Tile &T, double (&lo)[3], double (&hi)[3]) {
	std::string bin;
	Writer views, acc, meshes, nodes, mats;
	int count = 0, mat_count = 0;
	std::unordered_map<std::string, int> mat;
	for (int q = 0; q < 3; q++) { lo[q] = INF; hi[q] = -INF; }
	auto add = [&](const void *data, size_t bytes, const char *type, int comp, int target, int stride, size_t n, const double *mn = nullptr, const double *mx = nullptr) {
		views.open('{').kn("buffer", 0).kn("byteOffset", double(bin.size())).kn("byteLength", double(bytes)).kn("target", target);
		if (stride) views.kn("byteStride", stride);
		views.close('}');
		bin.append(static_cast<const char *>(data), bytes);
		bin.append((4 - bytes % 4) % 4, '\0');
		acc.open('{').kn("bufferView", count).kn("componentType", comp).kt("type", type).kn("count", double(n));
		if (mn) { acc.key("min").open('['); for (int q = 0; q < 3; q++) acc.n(mn[q]); acc.close(']').key("max").open('['); for (int q = 0; q < 3; q++) acc.n(mx[q]); acc.close(']'); }
		if (comp == 5120) acc.kb("normalized", true);
		acc.close('}');
		return count++;
	};
	int m = 0;
	for (const Part &p : T.parts) {
		double a[3] = { INF, INF, INF }, b[3] = { -INF, -INF, -INF };
		const size_t n = p.feat.size();
		for (size_t i = 0; i < p.pos.size(); i++) { const int q = int(i % 3); const double v = p.pos[i]; if (v < a[q]) a[q] = v; if (v > b[q]) b[q] = v; }
		for (int q = 0; q < 3; q++) { lo[q] = jmin(lo[q], a[q]); hi[q] = jmax(hi[q], b[q]); }
		auto [it, fresh] = mat.try_emplace(p.m->material, mat_count);
		if (fresh) { mat_count++; mats.open('{').kt("name", p.m->material).close('}'); }
		const std::string name = p.m->group + "__" + p.m->material;
		const int at = add(p.pos.data(), p.pos.size() * 4, "VEC3", 5126, 34962, 0, n, a, b);
		add(p.nrm.data(), p.nrm.size(), "VEC3", 5120, 34962, 4, n);
		add(p.uv.data(), p.uv.size() * 4, "VEC2", 5126, 34962, 0, n);
		add(p.feat.data(), p.feat.size() * 4, "SCALAR", 5126, 34962, 0, n);
		if (n < 65536) { const std::vector<uint16_t> s(p.idx.begin(), p.idx.end()); add(s.data(), s.size() * 2, "SCALAR", 5123, 34963, 0, s.size()); }
		else add(p.idx.data(), p.idx.size() * 4, "SCALAR", 5125, 34963, 0, p.idx.size());
		nodes.open('{').kn("mesh", m++).kt("name", name).close('}');
		meshes.open('{').kt("name", name).key("primitives").open('[').open('{').key("attributes").open('{').kn("POSITION", at).kn("NORMAL", at + 1).kn("TEXCOORD_0", at + 2).kn("_FEATURE_ID", at + 3).close('}').kn("indices", at + 4).kn("material", it->second).close('}').close(']').close('}');
	}
	std::string J = "{\"asset\":{\"version\":\"2.0\",\"generator\":\"felony-atlas bake-map\",\"copyright\":\"Map data (c) OpenStreetMap contributors, ODbL 1.0\"},\"extensionsUsed\":[\"KHR_mesh_quantization\"],\"extensionsRequired\":[\"KHR_mesh_quantization\"],\"extras\":{\"tile\":[" +
		std::to_string(T.i) + "," + std::to_string(T.j) + "]},\"scene\":0,\"scenes\":[{\"nodes\":[";
	for (int i = 0; i < m; i++) J += (i ? "," : "") + std::to_string(i);
	J += "]}],\"nodes\":[" + nodes.s + "],\"meshes\":[" + meshes.s + "],\"materials\":[" + mats.s + "],\"accessors\":[" + acc.s + "],\"bufferViews\":[" + views.s + "],\"buffers\":[{\"byteLength\":" + std::to_string(bin.size()) + "}]}";
	J.append((4 - J.size() % 4) % 4, ' ');
	std::string out;
	auto u32 = [&](size_t v) { for (int i = 0; i < 4; i++) out += char(v >> (8 * i) & 255); };
	u32(0x46546c67); u32(2); u32(28 + J.size() + bin.size()); u32(J.size()); u32(0x4e4f534a);
	out += J;
	u32(bin.size()); u32(0x004e4942);
	return out + bin;
}

// ---------- JSON files ----------
std::string features_json(const Gen &g) {
	OrderedMap<std::string, int> kinds;
	std::vector<int> kind;
	for (const Feature &f : g.features) {
		const std::string c = f.cls.empty() ? f.kind : f.kind.empty() ? f.cls : f.kind + ":" + f.cls;
		if (!kinds.has(c)) { const int n = int(kinds.size()); kinds[c] = n; }
		kind.push_back(kinds[c]);
	}
	Writer w;
	w.open('{').key("kinds").open('[');
	for (auto &k : kinds) w.t(k.first);
	w.close(']').key("kind").nums(kind).key("way").open('[');
	for (const Feature &f : g.features) w.n(double(f.way));
	w.close(']').key("under").open('[');
	for (size_t i = 0; i < g.features.size(); i++) if (g.features[i].has_under) w.open('[').n(double(i)).n(g.features[i].under).close(']');
	w.close(']').key("passage").open('[');
	for (size_t i = 0; i < g.features.size(); i++) if (g.features[i].passage) w.n(double(i));
	w.close(']').key("listed").open('[');
	for (size_t i = 0; i < g.features.size(); i++) if (g.features[i].listed) w.n(double(i));
	return w.close(']').close('}').s;
}
void seats(Writer &w, const std::vector<Seat> &s) { w.open('['); for (const Seat &q : s) w.open('{').kn("x", q.x).kn("y", q.y).kn("h", q.h).kn("yaw", q.yaw).kt("kind", q.kind).kb("sit", q.sit).close('}'); w.close(']'); }
std::string objects_json(const Gen &g, const std::vector<std::vector<float>> &pos) {
	const Objects &O = g.out;
	// One candidate spot per 8 m cell of each area kind (where the tank may stand).
	std::vector<double> spots[4];
	std::unordered_set<int64_t> taken;
	size_t mi = 0;
	for (const MeshBuf &m : g.ms.all) {
		const std::vector<float> &P = pos[mi++];
		const int list = m.material == "lu_military" ? 0 : m.material == "lu_industrial" ? 1 : m.group == "parking_lot" ? 2 : m.group == "landuse_paved" || m.group == "landcover" ? 3 : -1;
		if (list < 0) continue;
		for (size_t t = 0; t < m.idx.size(); t += 3) {
			const size_t a = m.idx[t] * 3, b = m.idx[t + 1] * 3, c = m.idx[t + 2] * 3;
			const double x = (double(P[a]) + P[b] + P[c]) / 3, y = -(double(P[a + 2]) + P[b + 2] + P[c + 2]) / 3;
			if (taken.insert(int64_t(std::floor(x / 8)) * 1000003 + int64_t(std::floor(y / 8))).second) { spots[list].push_back(x); spots[list].push_back(y); }
		}
	}
	Writer w(1e3);
	w.open('{').key("points").floats(O.points).key("lines").open('[');
	for (const Barrier &l : O.lines) { w.open('{').key("pts").nums(l.pts).kn("w", l.w); if (l.h >= 0) w.kn("h", l.h); w.close('}'); }
	w.close(']').key("knock").open('[');
	for (const Knock &k : O.knock) { w.open('{').kn("x", k.x).kn("y", k.y).kn("h", k.h).kn("H", k.H).kt("kind", k.kind).kn("f", k.f); if (k.lamp >= 0) w.kn("lamp", k.lamp); w.close('}'); }
	w.close(']').key("lamps").floats(O.lamps).key("neon").floats(O.neon).key("trees").floats(O.trees).key("parked").open('[');
	for (const ParkedCar &c : O.parked) { w.open('{').kn("x", c.x).kn("y", c.y).kn("h", c.h).kn("yaw", c.yaw).kt("type", c.van ? "van" : "car").kn("L", c.L).kn("W", c.W).kn("H", c.H).kn("color", c.colour); if (!c.kind.empty()) w.kt("kind", c.kind); w.close('}'); }
	w.close(']').key("stairs").open('[');
	for (const RoofPath &s : O.stairs) { w.open('{'); if (!s.kind.empty()) w.kt("kind", s.kind); w.key("path").points(s.path).kn("top", s.top).close('}'); }
	w.close(']').key("roof_links").open('[');
	for (const RoofPath &s : O.roof_links) w.open('{').kt("kind", s.kind).key("path").points(s.path).close('}');
	w.close(']');
	// Only where there are any: without them the file is that of the web edition, byte for byte.
	if (!O.work_lights.empty()) w.key("work_lights").floats(O.work_lights);
	if (!O.stacks.empty()) w.key("stacks").floats(O.stacks);
	if (!O.statues.empty()) w.key("statues").floats(O.statues);
	if (!O.jets.empty()) w.key("jets").floats(O.jets);
	if (!O.movers.empty()) {
		w.key("movers").open('[');
		for (const Mover &m : O.movers) w.open('{').kt("kind", m.kind).kn("x", m.x).kn("y", m.y).kn("h", m.h).kn("yaw", m.yaw).kn("r", m.r).close('}');
		w.close(']');
	}
	if (!O.boards.empty()) {
		w.key("boards").open('[');
		for (const Board &b : O.boards) w.open('{').kn("x", b.x).kn("y", b.y).kn("h", b.h).kn("yaw", b.yaw).kn("w", b.w).kn("tall", b.tall).kt("text", b.text).close('}');
		w.close(']');
	}
	for (const auto &[key, list] : { std::pair{ "ranks", &O.ranks }, { "washes", &O.washes }, { "huts", &O.huts } }) if (!list->empty()) {
		w.key(key).open('[');
		for (const Objects::Stand &b : *list) { w.open('{').kn("x", b.x).kn("y", b.y).kn("h", b.h).kn("yaw", b.yaw); if (!b.kind.empty()) w.kt("kind", b.kind); w.close('}'); }
		w.close(']');
	}
	if (!O.lifts.empty()) {
		w.key("lifts").open('[');
		for (const Objects::Lift &b : O.lifts) w.open('{').kt("kind", b.kind).kn("x", b.x).kn("y", b.y).kn("h", b.h).kn("top", b.top).kn("yaw", b.yaw).kn("roof", b.roof).kn("in", b.in).close('}');
		w.close(']');
	}
	if (!O.doors.empty()) { std::vector<double> l; for (double v : O.doors) l.push_back(js_number(to_fixed(v, 3))); w.key("doors").nums(l); }
	if (!O.gates.empty()) {
		w.key("gates").open('[');
		for (const Objects::Gate &b : O.gates) { w.open('{').kn("x", b.x).kn("y", b.y).kn("h", b.h).kn("yaw", b.yaw).kn("len", b.len).key("nodes").open('['); for (int n : b.nodes) w.n(double(n)); w.close(']').close('}'); }
		w.close(']');
	}
	w.key("spots").open('{').key("military").nums(spots[0]).key("industrial").nums(spots[1]).key("lot").nums(spots[2]).key("open").nums(spots[3]);
	return w.close('}').close('}').s;
}
std::string traffic_json(const Gen &g, const Traffic &T) {
	Writer w(1e4);
	auto text_or_null = [&](const char *k, const std::string &v) { w.key(k); if (v.empty()) w.null(); else w.t(v); };
	int conns = 0, sources = 0;
	size_t conflicts = 0;
	w.open('{').kb("leftHand", g.style.left_hand).kn("half", g.net.half).key("paths").open('[');
	for (const TrafficPath &P : T.paths) {
		conns += P.conn; sources += P.source != 0; conflicts += P.conflicts.size();
		w.open('{').kn("id", P.id).kt("kind", P.conn ? "conn" : "lane");
		auto line = [&] { w.key("pts").flat(P.pts, true).key("cum").floats(P.cum).kn("len", P.len); };
		auto vc = [&] { w.key("vc"); if (P.vc.empty()) w.null(); else w.nums(P.vc); };
		if (P.conn) {
			w.kn("src", P.src).kn("dst", P.dst).kt("turn", std::string(1, P.turn)).kn("junction", double(P.junction)).kn("armIn", P.arm_in).kn("armOut", P.arm_out).kb("busOnly", P.bus);
			line();
			w.kn("vmax", P.vmax);
			vc();
		} else {
			w.kn("edge", P.edge).kb("toEnd", P.to_end).kn("idx", P.idx).kn("n", P.n).kn("u", P.u).kn("w", P.w).kn("from", double(P.from)).kn("to", double(P.to));
			line();
			w.kn("Lc", P.Lc).kt("cls", P.cls).kn("rank", P.rank).kn("vmax", P.vmax).kb("bus", P.bus).kb("roundabout", P.roundabout);
		}
		w.key("next").nums(P.next).key("prev").nums(P.prev).key("cws").open('[');
		for (const auto &c : P.cws) w.open('{').kn("cw", c.cw).kn("s", c.s).kn("w", c.w).kn("q", c.q).kn("hw", c.hw).close('}');
		w.close(']').key("stops").open('[');
		for (const auto &c : P.stops) w.open('{').kn("s", c.s).kn("c", c.c).kn("g", c.g).close('}');
		w.close(']').key("conflicts").open('[');
		for (const auto &c : P.conflicts) w.open('{').kn("p", c.p).kn("a0", c.a0).kn("a1", c.a1).kn("b0", c.b0).kn("b1", c.b1).kn("y", c.y).kn("sig", c.sig).close('}');
		w.close(']');
		if (P.conn) { w.kn("rank", P.rank).kt("cls", P.cls).kn("group", P.group); if (P.under) w.kn("under", 1); }
		else {
			if (P.has_cut) w.kn("cut0", P.cut0);
			if (P.controlled) { w.kn("stopS", P.stop_s); text_or_null("ctl", P.ctl); w.key("junction"); if (P.has_junction) w.n(double(P.junction)); else w.null(); }
			if (P.has_sig) w.key("sig").open('{').kn("c", P.sig.c).kn("g", P.sig.g).close('}');
			vc();
			if (P.under) w.kn("under", 1);
			if (P.source != 0) w.kn("source", P.source);
			if (P.sink) w.kn("sink", P.sink);
		}
		w.close('}');
	}
	w.close(']').key("ctrls").open('[');
	for (const Controller &c : T.ctrls) {
		w.open('{').kn("id", c.id).kt("kind", c.mid ? "mid" : "junction").kn("x", c.x).kn("y", c.y).key("phases").open('[');
		for (const Phase &p : c.phases) w.open('{').kn("d", p.d).key("v").nums(p.v).key("p").nums(p.p).close('}');
		w.close(']').kn("cycle", c.cycle).kn("offset", c.offset);
		if (!c.mid) w.key("junctions").nums(c.junctions);
		w.close('}');
	}
	w.close(']').key("heads").open('[');
	for (const SignalHead &h : T.heads) w.open('{').kn("x", h.x).kn("y", h.y).kn("h", h.h).kn("yaw", h.yaw).kn("c", h.c).kn("g", h.g).kn("ped", h.ped).kn("arm", h.arm).close('}');
	w.close(']').key("crosswalks").open('[');
	for (const Crosswalk &c : T.crosswalks) {
		w.open('{').kn("id", c.id).kt("kind", c.kind).kn("edge", c.edge).kn("sC", c.s).kn("w", c.w).kn("x", c.x).kn("y", c.y).kn("h", c.h).kn("latA", c.lat_a).kn("latB", c.lat_b).kn("len", c.lat_a + c.lat_b).key("ctl");
		if (c.has_ctl) w.open('{').kn("c", c.ctl.c).kn("g", c.ctl.g).close('}'); else w.null();
		w.key("paths").open('[');
		for (const auto &p : c.paths) w.open('{').kn("p", p.p).kn("s", p.s).kn("q", p.q).kn("hw", p.hw).close('}');
		w.close(']').key("node");
		if (c.has_node) w.n(double(c.node)); else w.null();
		w.kn("tx", c.tx).kn("ty", c.ty);
		if (c.link >= 0) w.kn("link", c.link);
		w.close('}');
	}
	w.close(']').key("ped").open('{').key("nodes").nums(T.nodes).key("links").open('[');
	for (const PedLink &l : T.links) w.open('{').kn("a", l.a).kn("b", l.b).key("pts").flat(l.pts, true).kn("len", l.len).kn("cw", l.cw).kn("kind", l.kind).close('}');
	auto adj = [&](const std::vector<std::vector<int>> &a) { w.key("adj").open('['); for (auto &v : a) w.nums(v); w.close(']'); };
	w.close(']');
	adj(T.adj);
	w.close('}').key("stats").open('{').kn("lanes", double(T.paths.size()) - conns).kn("connectors", conns).kn("conflicts", double(conflicts) / 2).kn("signals", double(T.ctrls.size())).kn("crosswalks", double(T.crosswalks.size())).kn("pedLinks", double(T.links.size())).kn("sources", sources).close('}').key("seats");
	seats(w, g.out.seats);
	w.key("streets").open('[');
	for (const Edge &e : g.net.road.edges) { const Str n = e.way->tags["name"].or_(e.way->tags["ref"]); w.t(n); }
	w.close(']');
	if (T.has_rail) {
		const RailGraph &R = T.rail;
		w.key("rail").open('{').key("links").open('[');
		for (const RailLink &l : R.links) { w.open('{').key("pts").nums(l.pts).key("cum").nums(l.cum).kn("len", l.len).kn("a", l.a).kn("b", l.b).kt("cls", l.cls).kb("embedded", l.embedded).key("offsets").nums(l.offsets).key("stops").nums(l.stops).kb("crossA", l.cross_a).kb("crossB", l.cross_b).kn("way", double(l.way)).kn("pref", l.pref); if (l.under) w.kn("under", 1); w.close('}'); }
		w.close(']');
		adj(R.adj);
		w.key("ends").open('[');
		for (const RailEnd &e : R.ends) w.open('{').kn("link", e.link).kb("atA", e.at_a).kb("border", e.border).close('}');
		w.close(']').key("crossings").open('[');
		for (const RailCrossing &c : R.crossings) w.open('{').kn("x", c.x).kn("y", c.y).kn("h", c.h).kn("yaw", c.yaw).kn("node", c.node).close('}');
		w.close(']').kn("half", g.net.half).close('}');
	}
	return w.close('}').s;
}
std::string districts_json(const Gen &g) {
	if (!g.o.districts) return "null";
	const Districts &D = g.districts;
	Writer w(1e2);
	w.open('{').kt("mode", D.mode).kn("cs", D.cs).kn("n", D.n).kn("half", D.half).key("grid").nums(D.grid).key("regions").open('[');
	for (const Region &r : D.regions) {
		w.open('{').kn("id", r.id).kt("name", r.name).kt("kind", r.kind).kn("level", r.level).key("place");
		if (r.place.empty()) w.null(); else w.t(r.place);
		w.key("adminLevel");
		if (r.admin_level < 0) w.null(); else w.n(r.admin_level);
		w.kn("area", mround(r.area)).kn("cells", r.cells).kn("parent", r.parent).key("label").open('{').kn("x", r.label.x).kn("y", r.label.y).kn("h", r.label.h).close('}');
		w.key("osm").open('{').kt("type", r.osm.type == 'w' ? "way" : r.osm.type == 'r' ? "relation" : "node").kn("id", double(r.osm.id)).close('}').kb("approximate", r.approximate).key("rings").open('[');
		for (const auto &q : r.rings) { w.open('{').key("outer").flat(q.outer, false).key("holes").open('['); for (const Pts &h : q.holes) w.flat(h, false); w.close(']').close('}'); }
		w.close(']').close('}');
	}
	w.close(']').key("lines").open('[');
	for (const auto &l : D.lines) w.open('{').kn("id", l.id).kn("level", l.level).key("pts").nums(l.pts).close('}');
	return w.close(']').close('}').s;
}
} // namespace

std::vector<MapFile> package_files(const Gen &g, const Traffic &T, const MapSpec &m, bool terrain) {
	const double SIZE = 160, half = m.half;
	std::vector<MapFile> files(1);
	std::vector<std::vector<float>> pos;
	std::vector<Tile> tiles;
	std::unordered_map<int, int> at;
	std::vector<std::string> mats;
	// The parked cars become vehicles in the game; they have no meshes here.
	for (const MeshBuf &b : g.ms.all) {
		pos.emplace_back(b.pos.begin(), b.pos.end());
		if (b.idx.empty() || stopped()) continue;
		split(b, pos.back(), half, SIZE, tiles, at);
		mats.push_back(b.material);
	}
	std::stable_sort(tiles.begin(), tiles.end(), [](const Tile &a, const Tile &b) { return a.j != b.j ? a.j < b.j : a.i < b.i; });
	std::sort(mats.begin(), mats.end());
	mats.erase(std::unique(mats.begin(), mats.end()), mats.end());
	Writer w;
	w.open('{').kn("format", 1).kt("name", m.name).kt("title", m.title).kn("lat", m.lat).kn("lon", m.lon).kn("half", half).key("country");
	if (m.country.empty()) w.null(); else w.t(m.country);
	if (!m.era.empty()) w.kt("era", m.era);
	if (g.o.ridged_roofs) w.kn("roofs", 1);        // they hang over and have an edge: snow may lie thick on them
	w.kb("left_hand", g.style.left_hand).kb("terrain", terrain).kn("tile_size", SIZE).kt("attribution", "© OpenStreetMap contributors").kt("license", "ODbL 1.0, https://www.openstreetmap.org/copyright").key("materials").open('[');
	for (const std::string &s : mats) w.t(s);
	w.close(']').key("tiles").open('[');
	for (const Tile &t : tiles) {
		double lo[3], hi[3];
		const std::string name = "tiles/t_" + std::to_string(t.i) + "_" + std::to_string(t.j) + ".glb";
		files.push_back({ name, write_glb(t, lo, hi) });
		w.open('{').kn("i", t.i).kn("j", t.j).kt("file", name).key("min").open('[').n(lo[0]).n(lo[1]).n(lo[2]).close(']').key("max").open('[').n(hi[0]).n(hi[1]).n(hi[2]).close(']').close('}');
	}
	files[0] = { "manifest.json", pretty(w.close(']').close('}').s) };
	files.push_back({ "features.json", features_json(g) });
	files.push_back({ "objects.json", objects_json(g, pos) });
	files.push_back({ "traffic.json", traffic_json(g, T) });
	files.push_back({ "districts.json", districts_json(g) });
	files.push_back({ "places.json", places_json(g) });
	return files;
}

} // namespace osmcore::gen
