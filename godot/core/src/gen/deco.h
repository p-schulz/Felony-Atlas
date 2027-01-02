// What the houses, bridges and figures of Nocturne are put together from (deco.cpp, deco_bridges.cpp).
#pragma once
#include "kit.h"

namespace osmcore::gen {
namespace dark {
inline double dice(double id) {
	uint32_t x = uint32_t(toint32(std::fabs(double(toint32(id))) * 2654435761.0));
	x ^= x >> 15; x *= 0x9e3779b1u; x ^= x >> 13;
	return x / 4294967296.0;
}
enum { FLUTES, SUN, GLASS, STREAM, ARCHES, FOLD };         // which crown: steps, half suns, a blade, a barrel, organ pipes, fans
const char *const WALL = "era_wall", *const TRIM = "era_trim", *const DEEP = "era_deep", *const LIT = "era_lit", *const STONE = "era_stone", *const COPPER = "era_copper";
inline Pts rect_of(const Pt &c, V2 u, double L, double W) { return corners(c.x, c.y, u, L, W); }
inline Pts scaled(const Pts &r, double k) {
	Pt c;
	for (const Pt &q : r) { c.x += q.x / double(r.size()); c.y += q.y / double(r.size()); }
	Pts o;
	for (const Pt &q : r) o.push_back(pt(c.x + (q.x - c.x) * k, c.y + (q.y - c.y) * k));
	return o;
}
inline std::vector<Front> fronts(const Pts &r) {
	std::vector<Front> l;
	const bool ccw = polygon_area(r) > 0;
	for (size_t i = 0; i < r.size(); i++) {
		const Pt &p = r[ccw ? i : r.size() - 1 - i], &q = r[ccw ? (i + 1) % r.size() : (2 * r.size() - 2 - i) % r.size()];
		const double L = jhypot(q.x - p.x, q.y - p.y);
		if (L < 0.05) continue;
		const V2 t{ (q.x - p.x) / L, (q.y - p.y) / L };
		l.push_back({ p, q, t, { t.y, -t.x }, L });
	}
	return l;
}
using Shape = std::vector<Span>;             // s along the wall, z up
struct Mason {
	Gen &g;
	int f;
	MeshBuf &solid(const char *m) const { return g.ms.get("building", m); }
	MeshBuf &relief(const char *m) const { return g.ms.get("signage", m); }
	// A storey or many: walls and the lid. v goes on from `foot`, so that the windows of all steps line up.
	void block(const Pts &r, const char *wall, double z0, double z1, double foot, const char *lid = "roof_flat") const {
		for (const Front &w : fronts(r)) {
			const std::vector<Span> uv{ { 0, z0 - foot }, { w.L, z0 - foot }, { w.L, z1 - foot }, { 0, z1 - foot } };
			solid(wall).face({ pt(w.a.x, w.a.y, z0), pt(w.b.x, w.b.y, z0), pt(w.b.x, w.b.y, z1), pt(w.a.x, w.a.y, z1) }, pt(w.n.x, w.n.y, 0), f, &uv);
		}
		Pts top;
		std::vector<Span> uv;
		for (const Pt &q : r) { top.push_back(pt(q.x, q.y, z1)); uv.push_back({ q.x, q.y }); }
		solid(lid).face(top, pt(0, 0, 1), f, &uv);
	}
	void flat(const char *m, const Front &w, const Shape &s, double out, bool back = false) const {
		Pts p;
		for (const Span &q : s) { const Pt a = w.at(q.first, out); p.push_back(pt(a.x, a.y, q.second)); }
		relief(m).face(p, pt(w.n.x, w.n.y, 0), f);
		if (back) relief(m).face(p, pt(-w.n.x, -w.n.y, 0), f);
	}
	// A box on the wall. `free`: it stands above the wall and has a back.
	void bar(const char *m, const Front &w, double s0, double s1, double in, double out, double z0, double z1, bool free = false) const {
		MeshBuf &b = relief(m);
		const auto h = [&](double s, double o, double z) { const Pt q = w.at(s, o); return pt(q.x, q.y, z); };
		b.face({ h(s0, out, z0), h(s1, out, z0), h(s1, out, z1), h(s0, out, z1) }, pt(w.n.x, w.n.y, 0), f);
		b.face({ h(s0, out, z1), h(s1, out, z1), h(s1, in, z1), h(s0, in, z1) }, pt(0, 0, 1), f);
		b.face({ h(s0, out, z0), h(s0, in, z0), h(s0, in, z1), h(s0, out, z1) }, pt(-w.t.x, -w.t.y, 0), f);
		b.face({ h(s1, out, z0), h(s1, in, z0), h(s1, in, z1), h(s1, out, z1) }, pt(w.t.x, w.t.y, 0), f);
		if (free) b.face({ h(s0, in, z0), h(s1, in, z0), h(s1, in, z1), h(s0, in, z1) }, pt(-w.n.x, -w.n.y, 0), f);
		else b.face({ h(s0, out, z0), h(s1, out, z0), h(s1, in, z0), h(s0, in, z0) }, pt(0, 0, -1), f);
	}
	static Shape pointed(double s, double w, double z0, double z1) { const double k = jmin(w * 0.9, (z1 - z0) * 0.6); return { { s - w / 2, z0 }, { s + w / 2, z0 }, { s + w / 2, z1 - k }, { s, z1 }, { s - w / 2, z1 - k } }; }
	// Half a sun: a dark disc with a rim, its rays by turns lit and pale.
	void fan(const Front &w, double s, double z, double r, int rays, double out, bool back) const {
		auto P = [&](double q, double a) { return Span(s + q * fd::cos(a), z + q * fd::sin(a)); };
		Shape disc, core;
		for (int i = 0; i <= 14; i++) disc.push_back(P(r, PI * i / 14));
		for (int i = 0; i <= 6; i++) core.push_back(P(r * 0.24, PI * i / 6));
		flat(WALL, w, disc, out, back);
		for (int i = 0; i < rays; i++) {
			const double a = PI * (i + 0.16) / rays, b = PI * (i + 0.84) / rays, m = (a + b) / 2;
			flat(i % 2 ? TRIM : LIT, w, { P(r * 0.3, m - 0.02), P(r * 0.9, a), P(r * 0.9, b), P(r * 0.3, m + 0.02) }, out + 0.06);
		}
		for (int i = 0; i < 14; i++) flat(TRIM, w, { P(r * 0.94, PI * i / 14), P(r * 1.04, PI * i / 14), P(r * 1.04, PI * (i + 1) / 14), P(r * 0.94, PI * (i + 1) / 14) }, out + 0.1, back);
		flat(TRIM, w, core, out + 0.1);
	}
	void mast(const Pt &c, double z, double h, double r) const {
		const Kit K{ g.ms, "signage", f };
		K.tube(WALL, c.x, c.y, r, r * 0.6, z, z + h * 0.25, true, 6);
		K.tube(TRIM, c.x, c.y, r * 0.36, r * 0.05, z + h * 0.25, z + h, false, 5);
		for (double k : { 0.3, 0.42, 0.54 }) K.tube(TRIM, c.x, c.y, r * (1.3 - 1.5 * k), r * (1.3 - 1.5 * k), z + h * k, z + h * k + r * 0.25, true, 6);
	}
	void crown(int style, const Pts &q, V2 t, double z, double foot, const char *wall) const;
	void ribs(int style, const Pts &q, double z0, double z) const;
	void parapet(const Front &w, double top, bool tower, int style) const;
	void gate(const Front &w, double s, double z, double h, double wd, bool door) const;
};

// Figures and pillars of stone (deco_bridges.cpp). n: where they look.
void figure(const Mason &M, const Pt &c, V2 n, double z, double high);
void pylon(const Mason &M, const Pt &c, V2 n, double z, double wide, double high);
void emit_bridges(Gen &g, const HeightFn &ground_at);        // from tower to tower
// A road bridge between its free edges a and b (same number of points, h: the deck): arches, pillars, figures.
void deck_bridge(Gen &g, const Pts &a, const Pts &b, int f, bool arched);
} // namespace dark
} // namespace osmcore::gen
