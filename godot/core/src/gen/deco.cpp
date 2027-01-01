// Nocturne (eras/nocturne.json, "towers"): on large plots a slim tower that steps back, with a crown; on the other
// houses a flat roof behind a stepped parapet. plan_deco() decides before the walls are built, emit_deco() builds
// what stands on them afterwards. What is historic, a church or has a name on the map stays as it is.
#include "kit.h"

namespace osmcore::gen {
namespace {
double dice(double id) {
	uint32_t x = uint32_t(toint32(std::fabs(double(toint32(id))) * 2654435761.0));
	x ^= x >> 15; x *= 0x9e3779b1u; x ^= x >> 13;
	return x / 4294967296.0;
}
enum { FLUTES, SUN, GLASS, STREAM, ARCHES, FOLD };         // which crown: steps, half suns, a blade, a barrel, organ pipes, fans
const char *const WALL = "era_wall", *const TRIM = "era_trim", *const DEEP = "era_deep", *const LIT = "era_lit";
Pts rect_of(const Pt &c, V2 u, double L, double W) { return corners(c.x, c.y, u, L, W); }
Pts scaled(const Pts &r, double k) {
	Pt c;
	for (const Pt &q : r) { c.x += q.x / double(r.size()); c.y += q.y / double(r.size()); }
	Pts o;
	for (const Pt &q : r) o.push_back(pt(c.x + (q.x - c.x) * k, c.y + (q.y - c.y) * k));
	return o;
}
std::vector<Front> fronts(const Pts &r) {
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
void Mason::crown(int style, const Pts &q, V2 t, double z, double foot, const char *wall) const {
	const double w = std::sqrt(std::fabs(polygon_area(q)));
	Pt c;
	for (const Pt &p : q) { c.x += p.x / double(q.size()); c.y += p.y / double(q.size()); }
	if (style == FLUTES) {                      // three steps, pointed lights, ribs that go on above the edge
		for (double k : { 0.84, 0.64, 0.44 }) {
			const double h = w * 0.30;
			const Pts s = scaled(q, k);
			block(s, WALL, z, z + h, foot);
			for (const Front &v : fronts(s)) {
				const int n = std::max(1, int(mround(v.L / 2.1)));
				const double b = v.L / n;
				for (int i = 0; i < n; i++) flat(LIT, v, pointed((i + 0.5) * b, b * 0.42, z + 0.5, z + h - 0.5), 0.1);
				for (int i = 0; i <= n; i++) { const double at = jmin(jmax(i * b, 0.16), v.L - 0.16); bar(TRIM, v, at - 0.16, at + 0.16, -0.1, 0.3, z, z + h + 0.9, true); }
			}
			z += h;
		}
		mast(c, z, w * 0.9, w * 0.06);
	} else if (style == SUN) {
		const Pts s = scaled(q, 0.9), core = scaled(q, 0.5);
		block(s, WALL, z, z + w * 0.2, foot);
		for (const Front &v : fronts(s)) if (v.L > 5) fan(v, v.L / 2, z + w * 0.14, v.L * 0.46, 13, 0.1, true);
		block(core, wall, z, z + w * 0.56, foot);
		for (const Front &v : fronts(core)) for (double e : { 0.0, 1.0 }) bar(TRIM, v, e * (v.L - 0.5), e * (v.L - 0.5) + 0.5, -0.1, 0.3, z + w * 0.2, z + w * 0.56 + 1.4, true);
		mast(c, z + w * 0.56, w, w * 0.07);
	} else if (style == GLASS) {                // a fin like a knife: one edge upright, the other falling
		const V2 n{ -t.y, t.x };
		const double r = w * 0.5, h = w * 1.55, th = w * 0.4;
		Shape p{ { -r, 0 }, { r, 0 } };
		for (int k = 1; k <= 9; k++) { const double x = k / 9.0; p.push_back({ r - 2 * r * x * 0.88, h * x * x }); }
		p.push_back({ -r, h * 0.97 });
		auto at = [&](const Span &a, double s) { return pt(c.x + t.x * a.first + n.x * s * th / 2, c.y + t.y * a.first + n.y * s * th / 2, z + a.second); };
		for (int s : { -1, 1 }) {
			Pts side;
			std::vector<Span> uv;
			for (const Span &a : p) { side.push_back(at(a, s)); uv.push_back({ r + a.first, z - foot + a.second }); }
			solid(WALL).face(side, pt(n.x * s, n.y * s, 0), f, &uv);
			const Front v{ at({ s < 0 ? -r : r, 0 }, s), {}, { -t.x * s, -t.y * s }, { n.x * s, n.y * s }, 2 * r };
			for (int k = 1; k < 8; k++) { const double x = k / 8.0, real = s < 0 ? x : 1 - x, top = h * sq(jmin(1, (1 - real) / 0.88)) * 0.97; if (top > 1) bar(k % 2 ? TRIM : LIT, v, x * 2 * r - 0.16, x * 2 * r + 0.16, 0, k % 2 ? 0.25 : 0.12, z, z + top); }
		}
		for (size_t i = 1; i < p.size(); i++) {
			const Span &a = p[i], &b = p[(i + 1) % p.size()];
			const double dx = b.second - a.second, dz = a.first - b.first;
			solid(TRIM).face({ at(a, -1), at(a, 1), at(b, 1), at(b, -1) }, pt(t.x * dx, t.y * dx, dz), f);
		}
	} else if (style == STREAM) {               // a barrel of seven hoops
		for (int k = 0; k < 7; k++) {
			const Pts s = scaled(q, fd::cos((k + 0.35) / 7.4 * PI / 2));
			const double z0 = z + fd::sin(k / 7.0 * PI / 2) * w * 0.5, z1 = z + fd::sin((k + 1) / 7.0 * PI / 2) * w * 0.5;
			block(s, WALL, z0, z1, foot, k % 2 ? WALL : TRIM);
			for (const Front &v : fronts(s)) if (v.L > 2) { const int n = std::max(1, int(mround(v.L / 2.8))); for (int i = 0; i < n; i++) bar(k == 2 || k == 4 ? LIT : TRIM, v, (i + 0.5) * v.L / n - 0.14, (i + 0.5) * v.L / n + 0.14, 0, 0.25, z0, z1); }
		}
		mast(c, z + w * 0.5, w, w * 0.07);
	} else if (style == ARCHES) {               // organ pipes, the tallest in the middle
		const V2 n{ -t.y, t.x };
		const Kit K{ g.ms, "building", f };
		block(rect_of(c, t, w * 0.95, w * 0.34), WALL, z, z + w * 0.5, foot);
		for (int s : { -1, 1 }) for (int j = -2; j < 3; j++) {
			const double a = j * w * 0.18, h = w * (1.25 - 0.2 * std::abs(j)), r = w * 0.085;
			const Pt p = pt(c.x + t.x * a + n.x * s * w * 0.17, c.y + t.y * a + n.y * s * w * 0.17);
			K.tube(TRIM, p.x, p.y, r, r, z, z + h - r, false, 10);
			K.tube(TRIM, p.x, p.y, r, r * 0.25, z + h - r, z + h + r * 0.5, true, 10);
			const Front v{ pt(p.x + n.x * s * r, p.y + n.y * s * r), {}, { -t.x * s, -t.y * s }, { n.x * s, n.y * s }, 1 };
			flat(LIT, v, pointed(0, r * 0.7, z + w * 0.12, z + h * 0.45), 0.1);
			flat(DEEP, v, pointed(0, r * 1.1, z + w * 0.08, z + h * 0.45 + r * 0.4), 0.05);
		}
	} else {                                    // tiers of pointed shields with slits of light
		for (int k = 0; k < 4; k++) {
			const Pts s = scaled(q, 0.92 - 0.2 * k);
			const double hh = w * 0.36;
			for (const Front &v : fronts(s)) {
				const double L = v.L;
				if (L < 2.5) continue;
				flat(TRIM, v, pointed(L / 2, L, z - 0.5, z + hh * 1.5), 0.05, true);
				flat(WALL, v, pointed(L / 2, L * 0.88, z - 0.5, z + hh * 1.5 - L * 0.12), 0.1);
				for (int e = -2; e < 3; e++) { const double x = L / 2 + e * L * 0.155; flat(LIT, v, { { x - L * 0.045, z + 0.3 }, { x + L * 0.045, z + 0.3 }, { x + e * L * 0.012, z + hh * (1.12 - 0.22 * std::abs(e)) } }, 0.15); }
			}
			block(s, WALL, z - 0.5, z + hh * 0.5, foot);
			z += hh * 0.72;
		}
		mast(c, z, w * 0.9, w * 0.05);
	}
}
// How many bays the picture on a wall has: as map_gd.cpp counts them, so that ribs stand between the windows.
int bays(int f, double L) { const uint32_t r = uint32_t(f + 1) * 2246822519u; return std::max(1, int(std::round(L / 3 * (0.84 + 0.42 * double(r >> 24) / 255)))); }
// Ribs from the foot of a step to above its edge. Whatever their length, they cost the same.
void Mason::ribs(int style, const Pts &q, double z0, double z) const {
	for (const Front &w : fronts(q)) {
		auto rib = [&](double s, double half, double high, double out) { s = jmin(jmax(s, half), w.L - half); bar(TRIM, w, s - half, s + half, -0.35, out, z0, z + high, true); };
		if (w.L < 4) { rib(w.L / 2, 0.2, 1.6, 0.35); continue; }
		const int n = bays(f, w.L);
		const double b = w.L / n;
		if (style == STREAM) { for (int e = -1; e < 2; e++) rib(mround(n / 2.0) * b + e * 0.45, 0.13, 3.4 - std::abs(e) * 1.5, 0.7); continue; }
		for (double s : { 0.0, w.L }) rib(s, 0.4, style == FOLD ? 2.2 : 1.3, 0.45);
		if (style == GLASS) continue;
		const int step = std::max(1, int(mround((style == ARCHES ? 6.5 : style == FOLD ? 9 : 4.5) / b)));
		const int from = (n % step) / 2;
		for (int i = from ? from : step; i < n; i += step) {
			const bool tall = (i - from) / step % 2 == 0;
			rib(i * b, 0.26, tall ? 2.6 : 1.3, 0.5);
			if (tall) bar(TRIM, w, i * b - 0.13, i * b + 0.13, -0.2, 0.35, z + 2.6, z + 4.2, true);
		}
	}
}
// The edge of a roof towards the street: a ledge, and three steps up in the middle. Zigzag on some.
void Mason::parapet(const Front &w, double top, bool tower, int style) const {
	const double edge = top + 0.7;
	bar(TRIM, w, 0, w.L, 0, 0.35, edge - 0.3, edge + 0.05); bar(TRIM, w, 0, w.L, 0, 0.22, top - 0.95, top - 0.6);
	if (tower ? style == SUN || style == FOLD : style % 3 == 1) {
		const int n = std::min(40, std::max(2, int(mround(w.L / 1.6))));
		const double d = w.L / n;
		for (int i = 0; i < n; i++) flat(i % 4 ? TRIM : LIT, w, { { i * d + d * 0.1, top - 0.55 }, { (i + 1) * d - d * 0.1, top - 0.55 }, { (i + 0.5) * d, top + 0.3 } }, 0.12);
	}
	if (w.L < 7) return;
	const double b = jmin(w.L * 0.5, 11);
	for (int k = 0; k < 3; k++) { const double x = b * (0.5 - 0.16 * k); bar(k == 1 ? WALL : TRIM, w, w.L / 2 - x, w.L / 2 + x, -0.3, 0.18 + 0.1 * k, k ? edge : top - 0.2, edge + 0.55 * (k + 1), true); }
}
// A way in: frames that step back, half a sun over the door, a torch on either side.
void Mason::gate(const Front &w, double s, double z, double h, double wd, bool door) const {
	for (int q = 0; q < 3; q++) {
		const double d = 0.8 - 0.25 * q, x = wd / 2 + 1.0 - q * 0.4, top = z + h + 1.4 - q * 0.6;
		for (int e : { -1, 1 }) bar(TRIM, w, s + e * x - 0.2, s + e * x + 0.2, 0, d, z - 0.3, top);
		bar(TRIM, w, s - x, s + x, 0, d, top - 0.45, top);
	}
	const double sill = z + jmax(h - wd * 0.5, 3.0);
	fan(w, s, sill, wd / 2 - 0.1, 9, 0.2, false);
	if (!door) { bar(DEEP, w, s - wd / 2 + 0.1, s + wd / 2 - 0.1, 0, 0.1, z - 0.2, sill); for (int e : { -3, -1, 1, 3 }) bar(TRIM, w, s + e * wd * 0.12 - 0.06, s + e * wd * 0.12 + 0.06, 0.1, 0.16, z, sill); }
	for (int e : { -1, 1 }) {
		const double x = s + e * (wd / 2 + 2.0);
		if (x < 0.6 || x > w.L - 0.6) continue;
		bar(DEEP, w, x - 0.25, x + 0.25, 0, 0.6, z + 2.8, z + 3.1);
		bar(LIT, w, x - 0.16, x + 0.16, 0.2, 0.5, z + 3.1, z + 4.3, true); bar(TRIM, w, x - 0.25, x + 0.25, 0.12, 0.58, z + 4.3, z + 4.42, true);
	}
}
double short_side(const Pts &r, V2 &u) {
	const HouseBox b = house_box(r);
	u = b.A >= b.B ? b.u : V2{ -b.u.y, b.u.x };
	return 2 * jmin(b.A, b.B);
}
} // namespace

int deco_style(double way) { return int(dice(way * 3 + 1) * 6) % 6; }

bool plan_deco(Gen &g, const Footprint &fp, const Pts &outer, double area, double height, DecoPlan &P) {
	const Options &o = g.o;
	const Tags &t = *fp.tags;
	if (fp.part || t["historic"] || t["name"] || t["heritage"] || listed(t) || area < 90 || height < 7.5) return false;
	const double id = double(fp.osm.id);
	P = DecoPlan(); P.fp = &fp;
	P.style = deco_style(id);
	if (area < 300 || !fp.holes.empty() || dice(id * 7 + 3) >= o.towers) return true;
	Pt c;
	for (const Pt &q : outer) { c.x += q.x / double(outer.size()); c.y += q.y / double(outer.size()); }
	// In the centre, and along the main roads.
	if (!g.main_roads) {
		g.main_roads = std::make_shared<SegmentGrid<char>>(30);
		for (const Edge &e : g.net.road.edges) if (const Str k(e.prof.cls); !e.prof.tunnel && k.in({ "motorway", "trunk", "primary", "secondary", "tertiary" })) for (size_t i = 0; i + 1 < e.pts.size(); i++) g.main_roads->insert(e.pts[i], e.pts[i + 1], 0);
	}
	bool here = jhypot(c.x, c.y) < 0.45 * o.half;
	if (!here) for (auto *it : g.main_roads->query(c.x, c.y, 48)) { const Near q = closest_on_segment(c.x, c.y, it->a, it->b); here = here || jhypot(q.x - c.x, q.y - c.y) < 48; }
	if (!here || std::fabs(c.x) > o.half - 12 || std::fabs(c.y) > o.half - 12) return true;
	V2 u;
	const double narrow = short_side(outer, u), r = dice(id * 11 + 4);
	double H = jmin(45 + (o.towers_to - 45) * r * std::sqrt(r) * jmin(1, std::sqrt(area) / 34), 3.9 * narrow);
	if (H < 48) return true;
	// The largest place for it, as far from the walls as the plot allows.
	const double most = 17 + 12 * dice(id * 13 + 5), margin = jmin(4, 1.5 + std::sqrt(area) * 0.06);
	const HouseBox box = house_box(outer);
	const V2 v{ -u.y, u.x };
	auto fits = [&](const Pt &m, double L, double W) {
		for (int i = 0; i < 12; i++) {
			const double a = i < 4 ? i / 3.0 - 0.5 : i < 8 ? (i - 4) / 3.0 - 0.5 : i < 10 ? -0.5 : 0.5, b = i < 4 ? -0.5 : i < 8 ? 0.5 : i % 2 ? 0.17 : -0.17;
			const Pt p = pt(m.x + u.x * a * L + v.x * b * W, m.y + u.y * a * L + v.y * b * W);
			if (!inside_ring(p, outer)) return false;
			for (size_t k = 0; k < outer.size(); k++) { const Near q = closest_on_segment(p, outer[k], outer[(k + 1) % outer.size()]); if (jhypot(q.x - p.x, q.y - p.y) < margin) return false; }
		}
		return true;
	};
	std::vector<Pt> places;
	for (double a = -box.A; a <= box.A; a += 2) for (double b = -box.B; b <= box.B; b += 2) { const Pt p = pt(box.cx + box.u.x * a + box.v.x * b, box.cy + box.u.y * a + box.v.y * b); if (inside_ring(p, outer)) places.push_back(p); }
	std::stable_sort(places.begin(), places.end(), [&](const Pt &p, const Pt &q) { return jhypot(p.x - c.x, p.y - c.y) < jhypot(q.x - c.x, q.y - c.y); });
	double L = 0, W = 0;
	Pt at;
	for (double s = jmin(most, narrow - 2 * margin); s >= 9 && W == 0; s -= 1) for (double k : { 1.4, 1.2, 1.0 }) {
		for (const Pt &p : places) if (fits(p, s * k, s)) { at = p; L = s * k; W = s; break; }
		if (W > 0) break;
	}
	if (W == 0) return true;
	H = jmin(H, 7.5 * W);
	if (H < 48) return true;
	P.H = H; P.block = jmin(34, H * (0.16 + 0.18 * dice(id * 17 + 6))); P.u = u;
	const int n = (int[]){ 1, 2, 2, 3 }[int(dice(id * 19 + 7) * 4) & 3];
	double z = P.block;
	for (int j = 0; j < n; j++) {
		const double z1 = P.block + (H - P.block) * std::sqrt((j + 1.0) / n) * std::sqrt(std::sqrt((j + 1.0) / n));
		Pts q = corners(at.x, at.y, u, L, W);
		if (P.style == STREAM || P.style == SUN) {           // corners cut off
			const double d = W * 0.16;
			Pts e;
			for (size_t i = 0; i < 4; i++) for (size_t k : { (i + 3) % 4, (i + 1) % 4 }) { const double l = dist(q[i], q[k]); e.push_back(interp(q[i], q[k], d / l)); }
			q = e;
		}
		P.steps.push_back({ q, z, z1 });
		z = z1;
		const double in = 2 * (1.2 + W * (0.07 + 0.06 * dice(id * 23 + 8 + j)));
		if (W - in < 7) break;
		L -= in; W -= in;
	}
	P.steps.back().z1 = P.H;
	return true;
}

void emit_deco(Gen &g, const HeightFn &ground_at, const std::function<bool(const Footprint *, const Front &, double s, double z, double out)> &open) {
	for (DecoPlan &P : g.deco) {
		if (P.f < 0) continue;
		const Footprint *fp = P.fp;
		const Mason M{ g, P.f };
		const bool tower = !P.steps.empty();
		const double rise = P.top - P.block;          // the plan starts at the ground
		for (const DecoPlan::Step &s : P.steps) {
			M.block(s.ring, P.wall.c_str(), s.z0 + rise, s.z1 + rise, P.base);
			M.ribs(P.style, s.ring, s.z0 + rise, s.z1 + rise);
		}
		if (tower) M.crown(P.style, P.steps.back().ring, P.u, P.steps.back().z1 + rise, P.base, P.wall.c_str());
		const std::vector<Front> walls = fronts(P.outer);
		const Front *best = nullptr;
		double near = 26;
		for (const Front &w : walls) {
			if (w.L < 3.5) continue;
			bool free = true;
			for (double k : { 0.1, 0.5, 0.9 }) free = free && open(fp, w, w.L * k, P.top - 1, 0.8);
			if (!free) continue;
			if (P.parapet) M.parapet(w, P.top, tower, P.style);
			V2 road;
			const Pt m = w.at(w.L / 2);
			if (w.L < (tower ? 11 : 8) || !g.road_near(m.x, m.y, road)) continue;
			const double d = jhypot(road.x - m.x, road.y - m.y);
			if (d < near && (road.x - m.x) * w.n.x + (road.y - m.y) * w.n.y > 0.6 * d) { near = d; best = &w; }
		}
		if (!best) continue;
		// The portal goes round a door that is there, or has a blind one between two shops.
		const double g0 = ground_at(best->at(best->L / 2, 0.6).x, best->at(best->L / 2, 0.6).y), wd = tower ? 5.5 : 3.6, h = tower ? 7.5 : 4.9, room = wd / 2 + 1.3;
		double s = best->L / 2;
		bool door = false;
		auto along = [&](double x, double y, double &at) { const Pt &a = best->a; at = (x - a.x) * best->t.x + (y - a.y) * best->t.y; return std::fabs((x - a.x) * best->n.x + (y - a.y) * best->n.y) < 0.6 && at > 0 && at < best->L; };
		for (size_t i = 0; i + 6 < g.out.doors.size(); i += 7) if (double at; along(g.out.doors[i], g.out.doors[i + 1], at) && at > room && at < best->L - room) { s = at; door = true; break; }
		bool ok = P.top - g0 > h + 2.5;
		for (const auto &q : g.out.shops) if (double at; along(q.x, q.y, at) && std::fabs(at - s) < room + 2) ok = false;
		for (double e : { -room, 0.0, room }) ok = ok && open(fp, *best, s + e, g0 + 2, 0.8);
		if (ok) M.gate(*best, s, g0, h, wd, door);
	}
}

} // namespace osmcore::gen
