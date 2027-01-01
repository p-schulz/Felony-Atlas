// What another time puts on the houses: pipes, light strips, screens and bridges between them. Which and
// how much: eras/*.json, by way of Options. Nothing here runs for a city of today.
#include "kit.h"

namespace osmcore::gen {
namespace {
double dice(double id) {
	uint32_t x = uint32_t(toint32(std::fabs(double(toint32(id))) * 2654435761.0));
	x ^= x >> 15; x *= 0x9e3779b1u; x ^= x >> 13;
	return x / 4294967296.0;
}
const char *const GLOW[] = { "era_cyan", "era_pink", "era_amber", "era_violet" };
// What hangs on a wall has no back: the camera may be in the house, and looks out through its walls.
void slab(MeshBuf &b, const Front &w, double s0, double s1, double out, double z0, double z1, int f) {
	const Pt a = w.at(s0), c = w.at(s1), p = w.at(s0, out), q = w.at(s1, out);
	const auto h = [](const Pt &o, double z) { return pt(o.x, o.y, z); };
	b.face({ h(p, z0), h(q, z0), h(q, z1), h(p, z1) }, pt(w.n.x, w.n.y, 0), f);
	b.face({ h(p, z1), h(q, z1), h(c, z1), h(a, z1) }, pt(0, 0, 1), f);
	b.face({ h(p, z0), h(q, z0), h(c, z0), h(a, z0) }, pt(0, 0, -1), f);
	b.face({ h(p, z0), h(a, z0), h(a, z1), h(p, z1) }, pt(-w.t.x, -w.t.y, 0), f);
	b.face({ h(q, z0), h(c, z0), h(c, z1), h(q, z1) }, pt(w.t.x, w.t.y, 0), f);
}
void pipe(MeshBuf &b, const Front &w, double s, double out, double r, double z0, double z1, int f) {
	const Pts lo = Kit::ring(0, 0, r, 0, 8);
	const auto at = [&](const Pt &o, double z) { const Pt p = w.at(s + o.x, out + o.y); return pt(p.x, p.y, z); };
	for (int k = 0; k < 8; k++) {
		const Pt &p = lo[k], &q = lo[(k + 1) % 8];
		if (p.y + q.y < -r * 0.5) continue;
		b.face({ at(p, z0), at(q, z0), at(q, z1), at(p, z1) }, pt((w.t.x * (p.x + q.x) + w.n.x * (p.y + q.y)), (w.t.y * (p.x + q.x) + w.n.y * (p.y + q.y)), 0), f);
	}
	Pts lid;
	for (const Pt &p : lo) lid.push_back(at(p, z1));
	b.face(lid, pt(0, 0, 1), f);
}
constexpr double UNDER = 12;                    // m; nothing crosses a street below this
} // namespace

void emit_era(Gen &g, const HeightFn &ground_at) {
	const Options &o = g.o;
	const std::vector<Block> blocks = blocks_of(g);
	Buckets<const Block *> near(20);
	for (const Block &b : blocks) near.add(bounds(*b.outer), &b);
	// Is p in a house other than this one that is higher than h? Which?
	auto hit = [&](const Pt &p, const Footprint *own, double h) -> const Block * {
		for (const Block *b : near.at(p.x, p.y)) if (b->fp != own && b->top > h && inside_ring(p, *b->outer)) return b;
		return nullptr;
	};
	const double rim = o.half - 6;
	if (!g.deco.empty()) emit_deco(g, ground_at, [&](const Footprint *own, const Front &w, double s, double z, double out) {
		const Pt p = w.at(s, out);
		return std::fabs(p.x) < rim && std::fabs(p.y) < rim && !hit(p, own, z) && !stairs_at(g, w.at(s, 0.4)) && !stairs_at(g, w.at(s, 1.2));
	});
	SegmentGrid<char> spans(30);                // the bridges there are
	for (const Block &b : blocks) {
		const Pts &ring = *b.outer;
		const double id = double(b.fp->osm.id), area = std::fabs(polygon_area(ring));
		if (area < 60 || (*b.fp->tags)["building"].in({ "church", "cathedral", "chapel", "mosque", "synagogue", "temple", "roof", "garage", "garages", "shed" })) continue;
		std::vector<Front> walls;
		for (size_t i = 0; i < ring.size(); i++) {
			const Pt &p = ring[i], &q = ring[(i + 1) % ring.size()];
			const double L = jhypot(q.x - p.x, q.y - p.y);
			if (L < 2.5) continue;
			const V2 t{ (q.x - p.x) / L, (q.y - p.y) / L }, n{ t.y, -t.x };
			walls.push_back({ p, q, t, n, L });
		}
		const char *tint = GLOW[int(dice(id * 3 + 1) * 4) & 3], *other = GLOW[int(dice(id * 5 + 2) * 4) & 3];
		int f = -1;
		auto feat = [&] { if (f < 0) f = g.feat("signage", "", b.fp->osm); return f; };
		auto open = [&](const Front &w, double s, double z, double out = 0.6) { const Pt p = w.at(s, out); return std::fabs(p.x) < rim && std::fabs(p.y) < rim && !hit(p, b.fp, z) && !stairs_at(g, w.at(s, 0.4)) && !stairs_at(g, w.at(s, 1.4)); };
		const bool high = b.raised || b.top - ground_at(ring[0].x, ring[0].y) > 18;
		const bool lit = high && dice(id * 7 + 3) < o.strips, piped = dice(id * 11 + 4) < o.pipes;
		int screens = high && dice(id * 13 + 5) < o.screens ? 1 + int(dice(id * 13 + 6) * 2) : 0;
		for (size_t i = 0; i < walls.size(); i++) {
			const Front &w = walls[i];
			const double k = id * 17 + double(i) * 31, mid = w.L / 2, g0 = ground_at(w.at(mid, 0.6).x, w.at(mid, 0.6).y);
			const double tall = b.top - g0;
			if (tall < 6 || !open(w, mid, b.top - 1)) continue;
			// Bars of light: along the top, and up the corners of some.
			if (lit) {
				MeshBuf &bar = g.ms.get("signage", tint);
				slab(bar, w, 0, w.L, 0.15, b.top - 0.95, b.top - 0.62, feat());
				if (tall > 24 && dice(id + 71) < 0.5) slab(bar, w, 0, w.L, 0.15, b.top - 0.4 * tall, b.top - 0.4 * tall + 0.26, feat());
				if (dice(k + 1) < 0.45) slab(g.ms.get("signage", other), w, 0.22, 0.48, 0.15, g0 + 5, b.top - 1.1, feat());
			}
			// Screens where a street can see them.
			V2 road;
			const Pt m = w.at(mid);
			if (screens && w.L > 6 && tall > 15 && g.road_near && g.road_near(m.x, m.y, road)) {
				const double d = jhypot(road.x - m.x, road.y - m.y);
				if (d < 30 && ((road.x - m.x) * w.n.x + (road.y - m.y) * w.n.y) > 0.5 * d && open(w, mid - 2, 6) && open(w, mid + 2, 6)) {
					const double W = jmin(13, w.L * 0.8), H = W / 2, z = g0 + 6 + (tall - H - 8) * dice(k + 2) * 0.7;
					if (z > g0 + 5 && z + H < b.top - 1.2) {
						const int fb = g.feat("billboard", "", b.fp->osm);
						const Pt c = w.at(mid, 0.205);
						slab(g.ms.get("signage", "shelter_frame"), w, mid - W / 2 - 0.12, mid + W / 2 + 0.12, 0.2, z - 0.12, z + H + 0.12, fb);
						poster(g.ms, "signage", "ad_board", c.x, c.y, w.n, W, z, z + H, fb, int(dice(k + 3) * 4) & 3);
						for (double e : { z - 0.34, z + H + 0.14 }) slab(g.ms.get("signage", other), w, mid - W / 2 - 0.15, mid + W / 2 + 0.15, 0.24, e, e + 0.2, feat());
						screens--;
						continue;
					}
				}
			}
			// Pipes: some up the wall, and a bundle along it above the shop windows.
			if (piped && w.L > 4 && dice(k + 4) < 0.7) {
				const int n = 1 + int(dice(k + 5) * 3);
				double s = 0.8 + (w.L - 2.6) * dice(k + 6);
				for (int j = 0; j < n && s < w.L - 0.4; j++) {
					const double r = 0.1 + 0.16 * dice(k + 7 + j), lo = g0 + 4.2 + j * 0.45, hi = b.top - 1.3 - 2.5 * dice(k + 10 + j);
					MeshBuf &steel = g.ms.get("signage", j % 2 ? "era_pipe_2" : "era_pipe");
					if (hi - lo > 3) {
						pipe(steel, w, s, r + 0.12, r, lo, hi, feat());
						for (double z = lo + 1.5; z < hi; z += 11) pipe(g.ms.get("signage", "era_deck"), w, s, r + 0.12, r + 0.05, z, z + 0.16, feat());
						// Its foot goes sideways and into the wall.
						slab(steel, w, j % 2 ? s - r : jmax(0.3, s - 2.5), j % 2 ? jmin(w.L - 0.3, s + 2.5) : s + r, 2 * r + 0.12, lo - r, lo + r, feat());
					}
					s += 0.55 + r;
				}
			}
			// A bridge to the house across the street, seen from the lower number so that it is built once.
			if (o.skyways > 0 && tall > UNDER + 6 && w.L > 5 && dice(k + 20) < o.skyways) {
				const double s = w.L * (0.3 + 0.4 * dice(k + 21)), z = g0 + UNDER + 1 + jmax(0, jmin(tall - UNDER - 6, 18)) * dice(k + 22), W = jmin(3.4, w.L * 0.5), H = 3.1;
				const Block *to = nullptr;
				double far = 0;
				for (double d = 2; d <= 38 && !to; d += 0.5) { to = hit(w.at(s, d), b.fp, g0 + 2); far = d; }
				if (!to || far < 5 || to->top < z + H + 1.2) continue;
				// Both edges have to end in the same house, nothing in between, nothing below it higher than the street.
				bool ok = true;
				double most = -INF;
				for (double e : { -0.5, 0.0, 0.5 }) {
					const Pt at = w.at(s + e * W, far + 1.6);
					if (!inside_ring(at, *to->outer)) ok = false;
					for (double d = 1; d < far - 0.6 && ok; d += 1) { const Pt p = w.at(s + e * W, d); if (hit(p, b.fp, g0 + 2) || std::fabs(p.x) > rim || std::fabs(p.y) > rim || stairs_at(g, p)) ok = false; most = jmax(most, ground_at(p.x, p.y)); }
				}
				if (!ok || z - most < UNDER) continue;
				const Pt a = w.at(s, -0.3), c = w.at(s, far + 0.9), half = w.at(s, (far + 0.6) / 2);
				for (auto *it : spans.query(half, 30)) if (jhypot((it->a.x + it->b.x) / 2 - half.x, (it->a.y + it->b.y) / 2 - half.y) < 14) ok = false;
				if (!ok) continue;
				spans.insert(a, c, 0);
				const int fb = g.feat("building", "roof", b.fp->osm);
				g.features[fb].has_under = true; g.features[fb].under = js_number(to_fixed(z, 2));
				const Kit K{ g.ms, "building", fb };
				const double L = far + 1.2;
				K.box("era_deck", half.x, half.y, w.n, L, W, z, z + 0.45);
				K.box("era_glass", half.x, half.y, w.n, L, W - 0.3, z + 0.45, z + H - 0.3);
				K.box("era_deck", half.x, half.y, w.n, L, W, z + H - 0.3, z + H);
				const int ribs = std::max(2, int(L / 3.5));
				for (int j = 0; j <= ribs; j++) { const Pt p = w.at(s, 0.2 + (far + 0.2) * j / ribs); K.box("era_deck", p.x, p.y, w.n, 0.22, W + 0.06, z + 0.4, z + H - 0.2); }
				for (int e : { -1, 1 }) { const Pt p = pt(half.x + w.t.x * e * (W / 2 + 0.04), half.y + w.t.y * e * (W / 2 + 0.04)); K.box(tint, p.x, p.y, w.n, L - 1.2, 0.1, z + 0.12, z + 0.28); }
			}
		}
	}
}

} // namespace osmcore::gen
