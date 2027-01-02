// What the web edition has only as an outline or not at all (option scenery): fences one can look
// through, in panels; pitches with the goals, hoops, nets and lines of their sport; concrete
// barriers and troughs between carriageways. Each panel, goal and trough is a feature of its
// own, so that a vehicle can take it along (src/world/loose.cpp).
#include "gen.h"
#include "../world/ragdoll.h"
#include <tuple>

namespace osmcore::gen {
namespace {

struct Scene {
	Gen &g;
	Places &pl;
	const HeightFn &surface;
	int f = -1;
	void box(const char *group, const char *mat, double x, double y, V2 u, double len, double wid, double z0, double z1) { g.ms.get(group, mat).box(corners(x, y, u, len, wid), z0, z1, f); }
	// A straight bar between two points in the air.
	void bar(const char *group, const char *mat, const Pt &a, const Pt &b, double w) {
		const V3 d{ b.x - a.x, b.y - a.y, b.h - a.h };
		const V3 s = (std::fabs(d.z) > d.len() * 0.9 ? V3{ 1, 0, 0 } : V3{ 0, 0, 1 }).cross(d).unit() * (w / 2), t = d.cross(s).unit() * (w / 2);
		MeshBuf &buf = g.ms.get(group, mat);
		const V3 c[4] = { s + t, s * -1 + t, s * -1 + t * -1, s + t * -1 };
		auto at = [](const Pt &p, const V3 &o) { return pt(p.x + o.x, p.y + o.y, p.h + o.z); };
		for (int i = 0; i < 4; i++) { const V3 &p = c[i], &q = c[(i + 1) % 4], n = p + q; buf.face({ at(a, p), at(a, q), at(b, q), at(b, p) }, pt(n.x, n.y, n.z), f); }
	}
	// A sheet of wire, net or bars: what one sees through it is the shader's business (shaders/surface.gdshaderinc, NET).
	void sheet(const char *mat, const Pt &a, const Pt &b, const Pt &c, const Pt &d, double u0 = 0) {
		MeshBuf &buf = g.ms.get("fence", mat);
		const double L = jhypot(b.x - a.x, b.y - a.y, b.h - a.h), M = jhypot(d.x - a.x, d.y - a.y, d.h - a.h);
		const int i = buf.v(a.x, a.y, a.h, u0, 0);
		buf.v(b.x, b.y, b.h, u0 + L, 0); buf.v(c.x, c.y, c.h, u0 + L, M); buf.v(d.x, d.y, d.h, u0, M);
		buf.t(i, i + 1, i + 2, f); buf.t(i, i + 2, i + 3, f);
	}
	Pt up(const Pt &p, double h) const { return pt(p.x, p.y, p.h + h); }
	// It stops walkers and slow cars from a to b until somebody drives through.
	void solid(const Pt &a, const Pt &b, double w, double h = -1) { g.out.lines.push_back({ { float(a.x), float(a.y), float(b.x), float(b.y) }, w, h }); }

	// ---------- fences ----------
	enum Kind { Chain, Rods, Railing, Planks };
	void panel(Kind k, const Pt &a, const Pt &b, double H, bool last) {
		static const char *const MAT[] = { "chain_link", "rod_mesh", "railing", "fence" }, *const POST[] = { "pole_metal", "fence_dark", "fence_black", "fence" };
		const V2 u = norm(b.x - a.x, b.y - a.y);
		f = g.feat("furniture", H > 3 ? "tall_fence" : "fence_panel");
		const double w = k == Planks ? 0.09 : 0.06;
		box("fence", POST[k], a.x, a.y, u, w, w, a.h - 0.1, a.h + H + 0.05);
		if (last) box("fence", POST[k], b.x, b.y, u, w, w, b.h - 0.1, b.h + H + 0.05);
		if (k == Planks) for (double z : { 0.25, 0.6, 0.95, 1.3, 1.65, 2.0 }) { if (z < H) bar("fence", POST[k], up(a, z), up(b, z), 0.16); }
		else {
			for (double z : { 0.08, H }) if (k != Rods) bar("fence", POST[k], up(a, z), up(b, z), 0.045);
			if (H > 3) bar("fence", POST[k], up(a, H / 2), up(b, H / 2), 0.045);
			sheet(MAT[k], up(a, 0.05), up(b, 0.05), up(b, H), up(a, H));
		}
		solid(a, b, 0.3, H > 3 ? -1 : H);
	}
	// Panels of about 2.5 m; `open` says where none may stand.
	void fence(const Pts &line, Kind k, double H, const std::function<bool(const Pt &)> &open) {
		for (size_t i = 0; i + 1 < line.size(); i++) {
			const Pt &a = line[i], &b = line[i + 1];
			const double L = jhypot(b.x - a.x, b.y - a.y);
			if (L < 0.3) continue;
			const int n = int(jmax(1, mround(L / 2.5)));
			auto at = [&](int j) { const double t = double(j) / n; Pt p = pt(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t); p.h = surface(p.x, p.y); return p; };
			for (int j = 0; j < n; j++) {
				const Pt p = at(j), q = at(j + 1), m = pt((p.x + q.x) / 2, (p.y + q.y) / 2, (p.h + q.h) / 2);
				if (std::fabs(p.h - q.h) > 1.5 || open(m)) continue;
				panel(k, p, q, H, j == n - 1 && i + 2 == line.size());
			}
		}
	}
};

// ---------- pitches ----------
struct Court { double x, y; V2 u, n; double L, W, fill; };      // the smallest box round it, L along u
Court court_of(const Cover &c) {
	Court best{};
	double ba = INF;
	for (size_t i = 0; i < c.outer.size(); i++) {
		const Pt &a = c.outer[i], &b = c.outer[(i + 1) % c.outer.size()];
		if (jhypot(b.x - a.x, b.y - a.y) < 1) continue;
		const V2 u = norm(b.x - a.x, b.y - a.y), n{ -u.y, u.x };
		double p0 = INF, p1 = -INF, q0 = INF, q1 = -INF;
		for (const Pt &o : c.outer) { const double p = o.x * u.x + o.y * u.y, q = o.x * n.x + o.y * n.y; p0 = jmin(p0, p); p1 = jmax(p1, p); q0 = jmin(q0, q); q1 = jmax(q1, q); }
		const double A = (p1 - p0) * (q1 - q0);
		if (!(A < ba - 1e-6)) continue;
		ba = A;
		const double p = (p0 + p1) / 2, q = (q0 + q1) / 2;
		best = { p * u.x + q * n.x, p * u.y + q * n.y, u, n, p1 - p0, q1 - q0, A > 0 ? std::fabs(polygon_area(c.outer)) / A : 0 };
	}
	if (best.L < best.W) { std::swap(best.L, best.W); best.u = best.n; best.n = { -best.u.y, best.u.x }; }
	return best;
}
struct Pitch : Scene {
	Court c{};
	double lift = 0;
	int lines = -1;
	Pt at(double a, double b, double z = 0) const { const double x = c.x + c.u.x * a + c.n.x * b, y = c.y + c.u.y * a + c.n.y * b; return pt(x, y, surface(x, y) + z); }
	void line(double a0, double b0, double a1, double b1, double w = 0.1) {
		const double L = jhypot(a1 - a0, b1 - b0), da = (a1 - a0) / L, db = (b1 - b0) / L;
		const int n = int(jmax(1, std::ceil(L / 4)));
		Pts A, B;
		for (int i = 0; i <= n; i++) {
			const double s = L * i / n;
			A.push_back(at(a0 + da * s - db * w / 2, b0 + db * s + da * w / 2, lift)); B.push_back(at(a0 + da * s + db * w / 2, b0 + db * s - da * w / 2, lift));
		}
		g.ms.get("landcover", "marking_white").strip(A, B, lines, [&](int i) { return Span(A[i].x, A[i].y); }, [&](int i) { return Span(B[i].x, B[i].y); });
	}
	void rect(double a0, double b0, double a1, double b1) { line(a0, b0, a1, b0); line(a1, b0, a1, b1); line(a1, b1, a0, b1); line(a0, b1, a0, b0); }
	void arc(double a, double b, double r, double from, double to) {
		const int n = int(jmax(6, std::ceil(std::fabs(to - from) * r / 1.2)));
		for (int i = 0; i < n; i++) { const double p = from + (to - from) * i / n, q = from + (to - from) * (i + 1) / n; line(a + r * fd::cos(p), b + r * fd::sin(p), a + r * fd::cos(q), b + r * fd::sin(q)); }
	}
	void spot(double a, double b) { line(a - 0.12, b, a + 0.12, b, 0.24); }

	void goal(double a, int s, double w, double h) {       // its line at a, the net towards s
		const double d = jmin(2, h * 0.7);
		f = g.feat("furniture", "goal");
		const Pt l = at(a, -w / 2), r = at(a, w / 2), L = at(a + s * d, -w / 2), R = at(a + s * d, w / 2);
		const double z = jmax(l.h, r.h), k = 0.1;
		auto top = [&](const Pt &p, double e) { return pt(p.x, p.y, z + e); };
		for (const Pt *p : { &l, &r }) bar("furniture", "sign", pt(p->x, p->y, p->h - 0.05), top(*p, h), k);
		bar("furniture", "sign", top(l, h), top(r, h), k);
		const Pt lb = pt(l.x + (L.x - l.x) * 0.4, l.y + (L.y - l.y) * 0.4), rb = pt(r.x + (R.x - r.x) * 0.4, r.y + (R.y - r.y) * 0.4);
		for (auto [p, q, o] : { std::tuple(&l, &lb, &L), std::tuple(&r, &rb, &R) }) { bar("furniture", "pole_metal", top(*p, h), top(*q, h), 0.05); bar("furniture", "pole_metal", top(*q, h), top(*o, 0.03), 0.05); bar("furniture", "pole_metal", top(*p, 0.03), top(*o, 0.03), 0.05); }
		bar("furniture", "pole_metal", top(L, 0.03), top(R, 0.03), 0.05);
		sheet("net", top(L, 0.03), top(R, 0.03), top(rb, h), top(lb, h));
		sheet("net", top(l, h), top(r, h), top(rb, h), top(lb, h));
		sheet("net", top(l, 0.03), top(L, 0.03), top(lb, h), top(l, h)); sheet("net", top(r, 0.03), top(R, 0.03), top(rb, h), top(r, h));
		solid(at(a + s * d / 2, -w / 2), at(a + s * d / 2, w / 2), d);
	}
	void hoop(double a, double b, int s) {                 // the post at a, the basket away from s
		f = g.feat("furniture", "hoop");
		const Pt p = at(a, b);
		const double z = p.h, d = -s;
		auto on = [&](double o, double q, double h) { const Pt e = at(a + d * o, b + q); return pt(e.x, e.y, z + h); };
		box("furniture", "curb", p.x, p.y, c.u, 0.5, 0.5, z - 0.05, z + 0.06);
		bar("furniture", "fence_dark", on(0, 0, 0), on(0, 0, 2.9), 0.14);
		bar("furniture", "fence_dark", on(0, 0, 2.85), on(1.15, 0, 3.3), 0.1);
		const Pt m = on(1.2, 0, 0);
		box("furniture", "sign", m.x, m.y, c.n, 1.8, 0.04, z + 2.9, z + 3.95);
		const Pt q = on(1.225, 0, 0);
		for (auto [w, h0, h1] : { std::tuple(0.62, 3.05, 3.1), std::tuple(0.62, 3.5, 3.55) }) box("furniture", "container_orange", q.x, q.y, c.n, w, 0.03, z + h0, z + h1);
		for (int e : { -1, 1 }) { const Pt v = at(a + d * 1.225, b + e * 0.29); box("furniture", "container_orange", v.x, v.y, c.n, 0.05, 0.03, z + 3.05, z + 3.55); }
		const int K = 10;
		for (int i = 0; i < K; i++) {
			const double t = PI * 2 * i / K, t1 = PI * 2 * (i + 1) / K, r = 0.24;
			auto ring = [&](double x, double R, double h) { return on(1.52 + R * fd::cos(x), R * fd::sin(x), h); };
			bar("furniture", "container_orange", ring(t, r, 3.05), ring(t1, r, 3.05), 0.03);
			sheet("net", ring(t, r * 0.6, 2.62), ring(t1, r * 0.6, 2.62), ring(t1, r, 3.04), ring(t, r, 3.04), i * 0.15);
		}
		g.out.points.insert(g.out.points.end(), { p.x, p.y, 0.25 });
	}
	void court_net(double w, double z0, double h) {        // across the middle
		f = g.feat("furniture", "court_net");
		const Pt l = at(0, -w / 2), r = at(0, w / 2);
		for (const Pt *p : { &l, &r }) bar("furniture", "fence_dark", *p, up(*p, h + 0.05), 0.09);
		bar("furniture", "sign", up(l, h), up(r, h), 0.06);
		sheet("net", up(l, z0), up(r, z0), up(r, h), up(l, h));
		if (z0 < 0.5) solid(l, r, 0.3, h);
		else for (const Pt *p : { &l, &r }) g.out.points.insert(g.out.points.end(), { p->x, p->y, 0.15 });
	}
	void ping_pong(double a, double b, V2 u) {
		f = g.feat("furniture", "ping_pong");
		const Pt p = at(a, b);
		const V2 n{ -u.y, u.x };
		for (int s : { -1, 1 }) box("furniture", "parapet", p.x + u.x * s * 0.8, p.y + u.y * s * 0.8, u, 0.2, 0.9, p.h - 0.05, p.h + 0.68);
		box("furniture", "awning_green", p.x, p.y, u, 2.74, 1.52, p.h + 0.68, p.h + 0.76);
		box("furniture", "sign", p.x, p.y, u, 2.74, 0.03, p.h + 0.76, p.h + 0.765);
		box("furniture", "pole_metal", p.x, p.y, n, 1.6, 0.03, p.h + 0.76, p.h + 0.9);
		const Pt q0 = pt(p.x - u.x, p.y - u.y), q1 = pt(p.x + u.x, p.y + u.y);
		solid(q0, q1, 1.5);
	}
	void soccer(double L, double W) {
		const double k = jmin(1, L / 100), a = L / 2, b = W / 2;
		rect(-a, -b, a, b); line(0, -b, 0, b); spot(0, 0);
		const double gw = L > 75 ? 7.32 : L > 38 ? 5 : 3, gh = L > 75 ? 2.44 : 2, r = jmin(9.15 * k, W * 0.25);
		arc(0, 0, r, 0, 2 * PI);
		for (int s : { -1, 1 }) {
			const double pd = 16.5 * k, pw = jmin(gw / 2 + 16.5 * k, b * 0.85);
			line(s * a, -pw, s * (a - pd), -pw); line(s * (a - pd), -pw, s * (a - pd), pw); line(s * (a - pd), pw, s * a, pw);
			if (L > 60) { const double q = 5.5 * k, w = gw / 2 + q; line(s * a, -w, s * (a - q), -w); line(s * (a - q), -w, s * (a - q), w); line(s * (a - q), w, s * a, w); spot(s * (a - 11 * k), 0); }
			goal(s * a, s, gw, gh);
		}
	}
	void basketball(double L, double W, bool nets) {
		const double a = L / 2, b = W / 2, k = jmin(1, L / 28);
		const bool one = L < 16;                 // half a court has one basket
		rect(-a, -b, a, b);
		if (!one) { line(0, -b, 0, b); arc(0, 0, 1.8 * k, 0, 2 * PI); }
		for (int s : { -1, 1 }) {
			if (one && s < 0) continue;
			const double d = jmin(5.8, a * 0.9), w = jmin(2.45, b * 0.6), in = a - 1.575, r = jmin(6.75, jmin(b - 0.6, one ? 9 : in - 2.4 * k));
			line(s * a, -w, s * (a - d), -w); line(s * (a - d), -w, s * (a - d), w); line(s * (a - d), w, s * a, w);
			arc(s * (a - d), 0, 1.8 * jmin(1, w / 2.45), PI / 2, s > 0 ? 1.5 * PI : -PI / 2);
			line(s * a, -r, s * in, -r); line(s * a, r, s * in, r);
			arc(s * in, 0, r, PI / 2, s > 0 ? 1.5 * PI : -PI / 2);
			hoop(s * (a + (nets ? 0.9 : 0.3)), 0, s);
		}
	}
};
// The sports of a pitch as far as they leave a mark; false: nothing known.
Pt centroid_of(const Pts &p) { Pt c; for (const Pt &q : p) { c.x += q.x / double(p.size()); c.y += q.y / double(p.size()); } return c; }
bool pitch(Scene &s, const Cover &cover, const std::vector<const Barrier *> &fences) {
	Gen &g = s.g;
	const Str sport = cover.osm.tags ? (*cover.osm.tags)["sport"] : Str(), kind = cover.osm.tags ? (*cover.osm.tags)["leisure"] : Str();
	if (cover.outer.size() < 3 || kind == "track") return false;
	auto has = [&](const char *k) { return sport.contains(k); };
	Pitch p{ s };
	p.c = court_of(cover);
	const Court &c = p.c;
	const double A = cover.area;
	if (c.L < 3) return false;
	p.lift = g.ground.lift(cover_z("pitch")) + (g.ground.flat ? 0.0012 : 0.01);
	p.lines = g.feat("landcover", "pitch", cover.osm);
	if (has("table_tennis")) {
		const int n = int(std::clamp(std::floor(c.L / 6), 1., 4.));
		for (int i = 0; i < n; i++) { const Pt q = p.at((i - (n - 1) / 2.0) * c.L / n, 0); if (in_area(cover, q.x, q.y)) p.ping_pong((i - (n - 1) / 2.0) * c.L / n, 0, c.u); }
		return true;
	}
	if (has("baseball") || has("softball")) {       // a diamond in the corner that is nearest to a right angle and furthest out
		const Pts &P = cover.outer;
		const size_t n = P.size();
		Pt home;
		V2 way{ 1, 0 };
		double best = -INF;
		const Pts H = convex_hull(P);
		// Where the map draws sand, home is there. The smallest: the mound; the largest may be the track along the fence.
		const Cover *dirt = nullptr;
		for (const Cover &o : g.covers) if (&o != &cover && o.outer.size() > 2 && o.osm.tags && (*o.osm.tags)["natural"] == "sand" && o.area > 8 && (!dirt || o.area < dirt->area)) { const Pt m = centroid_of(o.outer); if (point_in_ring(m.x, m.y, H)) dirt = &o; }
		Pt there; if (dirt) there = centroid_of(dirt->outer);
		for (size_t i = 0; i < H.size(); i++) {
			// Corners may be rounded: what the sides five metres away say.
			const Pt &b = H[i];
			const Pt *l = nullptr, *r = nullptr;
			for (size_t k = 1; k < H.size() && !r; k++) if (dist(H[(i + k) % H.size()], b) > 25) r = &H[(i + k) % H.size()];
			for (size_t k = 1; k < H.size() && !l; k++) if (dist(H[(i + H.size() - k) % H.size()], b) > 25) l = &H[(i + H.size() - k) % H.size()];
			if (!l || !r) continue;
			const V2 s = norm(l->x - b.x, l->y - b.y), t = norm(r->x - b.x, r->y - b.y);
			const double square = 1 - std::fabs(s.x * t.x + s.y * t.y), q = square * 100 + dist(b, pt(c.x, c.y)) * 0.6 - (dirt ? dist(b, there) * 4 : 0);
			if (q > best) { best = q; way = norm(s.x + t.x, s.y + t.y); home = pt(b.x + way.x * 16, b.y + way.y * 16); }
		}
		if (best == -INF || n < 3) return false;
		const double k = A > 6000 ? 1 : 0.67, B = 27.43 * k;
		p.c = { home.x, home.y, way, { -way.y, way.x }, 2, 2, 1 };
		auto spread = [&](const Pts &q, const char *m, double up) { MeshBuf &b = g.ms.get("landcover", m); Pts o; std::vector<Span> uv; for (const Pt &e : q) { Pt z = e; z.h = s.surface(e.x, e.y) + p.lift + 0.035 + up; o.push_back(z); uv.push_back({ e.x, e.y }); } b.face(o, pt(0, 0, 1), p.lines, &uv); };
		auto fan = [&](double a, double b, double r, double from, double to, const char *m, double up) {       // in small pieces, as the ground is not flat
			const int rings = std::max(1, int(r / 4));
			for (int j = 0; j < rings; j++) for (int i = 0; i < 20; i++) {
				const double w = from + (to - from) * i / 20, v = from + (to - from) * (i + 1) / 20, r0 = r * j / rings, r1 = r * (j + 1) / rings;
				if (j) spread({ p.at(a + fd::cos(w) * r0, b + fd::sin(w) * r0), p.at(a + fd::cos(w) * r1, b + fd::sin(w) * r1), p.at(a + fd::cos(v) * r1, b + fd::sin(v) * r1), p.at(a + fd::cos(v) * r0, b + fd::sin(v) * r0) }, m, up);
				else spread({ p.at(a, b), p.at(a + fd::cos(w) * r1, b + fd::sin(w) * r1), p.at(a + fd::cos(v) * r1, b + fd::sin(v) * r1) }, m, up);
			}
		};
		const double D = B * 0.7071, e = PI / 4;
		fan(0, 0, B * 1.42, -e, e, "sand", 0); fan(0, 0, 4 * k, 0, 2 * PI, "sand", 0.02);
		for (int i = 0; i < 6; i++) for (int j = 0; j < 6; j++) {
			auto in = [&](int a, int b) { const double u = a / 6. * D * 0.82, v = b / 6. * D * 0.82; return p.at(D * 0.18 + u + v, v - u); };
			spread({ in(i, j), in(i + 1, j), in(i + 1, j + 1), in(i, j + 1) }, "pitch", 0.012);
		}
		fan(18.4 * k, 0, 2.7 * k, 0, 2 * PI, "sand", 0.02);
		const double foul = jmax(40, c.L * 0.62);
		for (int i : { -1, 1 }) for (int j = 0; j < 12; j++) { Pt a = p.at(foul * 0.7071 * j / 12, i * foul * 0.7071 * j / 12), b = p.at(foul * 0.7071 * (j + 1) / 12, i * foul * 0.7071 * (j + 1) / 12); const V2 t = norm(b.x - a.x, b.y - a.y); Pts q{ pt(a.x - t.y * 0.06, a.y + t.x * 0.06), pt(a.x + t.y * 0.06, a.y - t.x * 0.06), pt(b.x + t.y * 0.06, b.y - t.x * 0.06), pt(b.x - t.y * 0.06, b.y + t.x * 0.06) }; spread(q, "marking_white", 0.03); }
		const Pt at[] = { p.at(0, 0), p.at(D, -D), p.at(2 * D, 0), p.at(D, D) };
		for (const Pt &q : at) s.g.ms.get("landcover", "marking_white").face({ pt(q.x - way.x * 0.4, q.y - way.y * 0.4, q.h + p.lift + 0.08), pt(q.x + way.y * 0.4, q.y - way.x * 0.4, q.h + p.lift + 0.08), pt(q.x + way.x * 0.4, q.y + way.y * 0.4, q.h + p.lift + 0.08), pt(q.x - way.y * 0.4, q.y + way.x * 0.4, q.h + p.lift + 0.08) }, pt(0, 0, 1), p.lines);
		return true;
	}
	if (c.fill < 0.8 || c.L > 135 || c.L < 9 || c.W < 6) return false;
	const double L = c.L - 1.6, W = c.W - 1.6;
	bool cage = false;
	if (has("tennis")) {
		// As many courts as fit side by side.
		const int n = int(std::clamp(std::floor(c.L / (c.L / c.W > 1.5 && c.W > 30 ? 16. : 1e9)), 1., 8.));
		if (n > 1) {
			Pitch q = p;
			for (int i = 0; i < n; i++) { const Pt m = p.at((i - (n - 1) / 2.0) * c.L / n, 0); q.c = { m.x, m.y, c.n, { -c.n.y, c.n.x }, c.W, c.L / n, 1 }; q.rect(-11.885, -5.485, 11.885, 5.485); q.rect(-11.885, -4.115, 11.885, 4.115); q.line(-6.4, 0, 6.4, 0); for (int e : { -1, 1 }) q.line(e * 6.4, -4.115, e * 6.4, 4.115); q.court_net(12.8, 0.05, 1.0); }
		} else {
			const double k = jmin(1, jmin(L / 23.77, W / 10.97));
			p.rect(-11.885 * k, -5.485 * k, 11.885 * k, 5.485 * k); p.rect(-11.885 * k, -4.115 * k, 11.885 * k, 4.115 * k); p.line(-6.4 * k, 0, 6.4 * k, 0);
			for (int e : { -1, 1 }) p.line(e * 6.4 * k, -4.115 * k, e * 6.4 * k, 4.115 * k);
			p.court_net(12.8 * k, 0.05, 1.0);
		}
		cage = true;
	} else if (has("american_football") || has("canadian_football") || has("gridiron")) {
		const double k = jmin(1, jmin(L / 109.7, W / 48.8)), a = 54.86 * k, b = 24.4 * k, z = a - 9.14 * k;
		p.rect(-a, -b, a, b);
		for (int i = -10; i <= 10; i++) p.line(z * i / 10, -b, z * i / 10, b, i % 10 ? 0.1 : 0.2);
		for (int i = -49; i <= 49; i++) if (i % 5) for (double e : { -b + 0.3, -3.0 * k, 3.0 * k, b - 0.9 }) p.line(z * i / 50, e, z * i / 50, e + 0.6, 0.1);
		for (int e : { -1, 1 }) {               // the fork
			p.f = g.feat("furniture", "goal");
			const Pt q = p.at(e * (a + 1.6), 0), m = p.at(e * (a + 0.2), 0, 3.05), l = p.at(e * (a + 0.2), -2.82, 3.05), r = p.at(e * (a + 0.2), 2.82, 3.05);
			p.bar("furniture", "paint_yellow", q, up(q, 2.6), 0.2); p.bar("furniture", "paint_yellow", up(q, 2.6), m, 0.16); p.bar("furniture", "paint_yellow", l, r, 0.13);
			for (const Pt *o : { &l, &r }) p.bar("furniture", "paint_yellow", *o, up(*o, 7), 0.1);
			g.out.points.insert(g.out.points.end(), { q.x, q.y, 0.25 });
		}
	} else if (has("volleyball") || has("badminton")) {
		const double k = jmin(1, jmin(L / 18, W / 9));
		p.rect(-9 * k, -4.5 * k, 9 * k, 4.5 * k); p.court_net(9.6 * k, 1.4, 2.4);
	} else if (has("basketball") || has("streetball")) { p.basketball(L - 1, W, has("soccer") || has("football") || has("multi")); if (has("soccer") || has("football")) for (int e : { -1, 1 }) p.goal(e * (L / 2 - 0.4), e, 3, 2); cage = true; }
	else if (has("multi") && A < 1400) { p.basketball(L - 1.4, W, true); for (int e : { -1, 1 }) p.goal(e * (L / 2 - 0.7), e, 3, 2); cage = true; }
	else if (has("soccer") || has("football") || has("handball") || has("hockey") || (!sport && A > 180 && c.L / c.W < 2.4)) { p.soccer(L - (A < 1500 ? 2.4 : 5), W - (A < 1500 ? 0 : 2)); cage = A < 1800; }
	else return false;
	if (!cage) return true;
	// A tall fence round it, open where a way comes near and at two corners.
	Pts ring = cover.outer;
	const double out = polygon_area(ring) > 0 ? -0.35 : 0.35;
	ring.push_back(ring[0]);
	const Pts line = offset_pts(ring, frames(ring), out);
	int count = 0;
	const int gate = 2 + int(hash2(double(cover.osm.id), 3) * 5);
	s.fence(line, Scene::Chain, 4, [&](const Pt &m) {
		if (++count == gate || count == gate + 1 || count == gate + 11) return true;
		for (const Barrier *b : fences) for (size_t i = 0; i + 3 < b->pts.size(); i += 2) { const Near n = closest_on_segment(m.x, m.y, pt(b->pts[i], b->pts[i + 1]), pt(b->pts[i + 2], b->pts[i + 3])); if (jhypot(n.x - m.x, n.y - m.y) < 1.5) return true; }
		return s.pl.near_way(m.x, m.y, 0.3) || s.pl.in_building(m.x, m.y, 0.4);
	});
	return true;
}

// ---------- between carriageways ----------
void jersey(Scene &s, double x, double y, V2 u, double L) {
	s.f = s.g.feat("furniture", "jersey");
	const double h = s.surface(x, y);
	MeshBuf &buf = s.g.ms.get("furniture", "parapet");
	const V2 n{ -u.y, u.x };
	static const double P[][2] = { { 0.3, -0.05 }, { 0.3, 0.08 }, { 0.16, 0.33 }, { 0.09, 0.81 } };     // half its profile
	auto at = [&](double a, double b, double z) { return pt(x + u.x * a + n.x * b, y + u.y * a + n.y * b, h + z); };
	for (int e : { -1, 1 }) {
		for (int i = 0; i < 3; i++) buf.face({ at(-L / 2, e * P[i][0], P[i][1]), at(L / 2, e * P[i][0], P[i][1]), at(L / 2, e * P[i + 1][0], P[i + 1][1]), at(-L / 2, e * P[i + 1][0], P[i + 1][1]) }, pt(n.x * e, n.y * e, 0.3), s.f);
		Pts end;
		for (int i = 0; i < 4; i++) end.push_back(at(e * L / 2, P[i][0], P[i][1]));
		for (int i = 3; i >= 0; i--) end.push_back(at(e * L / 2, -P[i][0], P[i][1]));
		buf.face(end, pt(u.x * e, u.y * e, 0), s.f);
	}
	buf.face({ at(-L / 2, -0.09, 0.81), at(L / 2, -0.09, 0.81), at(L / 2, 0.09, 0.81), at(-L / 2, 0.09, 0.81) }, pt(0, 0, 1), s.f);
	s.solid(at(-L / 2, 0, 0), at(L / 2, 0, 0), 0.5, 0.81);
}
void trough(Scene &s, double x, double y, V2 u, double id) {
	s.f = s.g.feat("furniture", "trough");
	const double h = s.surface(x, y), top = 0.35 + 0.3 * hash2(id, 9);
	s.box("furniture", "parapet", x, y, u, 2.4, 0.8, h - 0.05, h + 0.55);
	s.box("furniture", "curb", x, y, u, 2.46, 0.86, h + 0.47, h + 0.56);
	s.box("vegetation", "hedge", x, y, u, 2.2, 0.62, h + 0.5, h + 0.56 + top);
	s.solid(pt(x - u.x, y - u.y), pt(x + u.x, y + u.y), 0.8);
}
void reservations(Scene &s) {
	Gen &g = s.g;
	const double half = g.net.half;
	for (const Edge &e : g.net.road.edges) {
		const Profile &p = e.prof;
		const Str cls(p.cls);
		if (!p.oneway || !e.tp.on || p.bridge || p.tunnel || p.layer < 0 || !(cls.starts("trunk") || cls.starts("primary") || cls.starts("secondary") || cls.starts("tertiary") || cls.starts("motorway"))) continue;
		if (cls.contains("_link") || (g.o.guard_rails && guarded(p))) continue;
		const int side = g.style.left_hand ? -1 : 1;           // where the other way lies
		const double hw = side > 0 ? p.hwL : p.hwR, total = e.tp.cum.back();
		for (double sl = 5; sl < total - 5; sl += 3.1) {
			const AlongPt c = along(e.tp.P, e.tp.cum, sl, side * hw);
			if (std::fabs(c.x) > half - 3 || std::fabs(c.y) > half - 3) continue;
			const V2 t{ c.tx, c.ty }, n{ -c.ty * side, c.tx * side };
			double gap = 9;
			const Edge *other = nullptr;
			for (auto *it : s.pl.ways.query(c.x, c.y, 24)) {
				const Edge *o = it->data.road;
				if (!o || o == &e) continue;
				const V2 d = norm(it->b.x - it->a.x, it->b.y - it->a.y);
				if (d.x * t.x + d.y * t.y > -0.94 || !o->prof.oneway) continue;
				const Near q = closest_on_segment(c.x, c.y, it->a, it->b);
				if (q.t <= 0 || q.t >= 1) continue;
				const double w = (q.x - c.x) * n.x + (q.y - c.y) * n.y - (side > 0 ? o->prof.hwL : o->prof.hwR);
				if (w > 0.7 && w < gap) { gap = w; other = o; }
			}
			if (!other || other->index < e.index) continue;      // once for each pair
			const double x = c.x + n.x * gap / 2, y = c.y + n.y * gap / 2;
			if (s.pl.near_way(x + t.x * 1.6, y + t.y * 1.6, 0.34) || s.pl.near_way(x - t.x * 1.6, y - t.y * 1.6, 0.34) || s.pl.in_building(x, y, 0.5)) continue;
			bool free = true;
			for (const CrossingNode &q : g.net.crossing_nodes) free = free && jhypot(q.x - x, q.y - y) > 5;
			for (const Crossing &k : g.net.crossings) for (const Pt &q : k.pts) free = free && jhypot(q.x - x, q.y - y) > 4;
			for (size_t i = 0; i < g.out.points.size() && free; i += 3) free = jhypot(g.out.points[i] - x, g.out.points[i + 1] - y) > g.out.points[i + 2] + 1.7;
			if (!free) continue;
			if (gap < 2) jersey(s, x, y, t, 3);
			else if (int(sl / 3.1) % 2) trough(s, x, y, t, sl + double(e.way_ids[0]));
		}
	}
}
} // namespace

// Panels in place of the wall of the web edition.
void emit_fence(Gen &g, Places &pl, const HeightFn &surface, const Pts &line, const Tags &t, double id, const std::vector<V2> &gates) {
	Scene s{ g, pl, surface };
	const Str k = t["fence_type"], m = t["material"];
	const int dice = int(hash2(id, 21) * 100);
	const Scene::Kind kind = k == "site" ? Scene::Rods : k.in({ "chain_link", "wire", "electric", "barbed_wire" }) ? Scene::Chain : k.in({ "railing", "metal", "pole", "bars", "handrail" }) || m == "metal" ? Scene::Railing :
		k.in({ "wood", "split_rail", "slatted", "plastic" }) || m == "wood" ? Scene::Planks : dice < 45 ? Scene::Rods : dice < 75 ? Scene::Chain : Scene::Railing;
	const double H = parse_length(t["height"]).value_or(kind == Scene::Railing ? 1.2 : kind == Scene::Planks ? 1.4 : dice % 2 ? 1.6 : 2.0);
	s.fence(line, kind, std::clamp(H, 0.7, 5.), [&](const Pt &q) { for (const V2 &o : gates) if (jhypot(o.x - q.x, o.y - q.y) < 1.4) return true; return false; });
}
void emit_jersey(Gen &g, Places &pl, const HeightFn &surface, const Pts &line) {
	Scene s{ g, pl, surface };
	for (size_t i = 0; i + 1 < line.size(); i++) {
		const double L = jhypot(line[i + 1].x - line[i].x, line[i + 1].y - line[i].y);
		const int n = int(jmax(1, mround(L / 3)));
		const V2 u = norm(line[i + 1].x - line[i].x, line[i + 1].y - line[i].y);
		if (L > 1) for (int j = 0; j < n; j++) jersey(s, line[i].x + u.x * L * (j + 0.5) / n, line[i].y + u.y * L * (j + 0.5) / n, u, L / n - 0.05);
	}
}
bool has_sport(const Cover &c) {               // gets lines of its own
	const Str s = c.osm.tags ? (*c.osm.tags)["sport"] : Str();
	const Court q = court_of(c);
	return !s.contains("table") && q.fill >= 0.8 && q.L <= 135 && q.L >= 9 && q.W >= 6 && (s.contains("tennis") || s.contains("ball") || s.contains("soccer") || s.contains("badminton") || (s.contains("multi") && c.area < 1400) || (!s && c.area > 180 && q.L / q.W < 2.4));
}
void emit_scenery(Gen &g, Places &pl, const HeightFn &surface) {
	Scene s{ g, pl, surface };
	const std::vector<Barrier> old = g.out.lines;
	std::vector<const Barrier *> fences;
	for (const Barrier &b : old) fences.push_back(&b);
	for (const Cover &c : g.covers) if (c.cls == "pitch" && c.area > 8) pitch(s, c, fences);
	reservations(s);
	// Works and depots keep people out, as far as a street or a house does not.
	for (const Cover &c : g.uses) {
		if (!Str(c.cls).in({ "industrial", "military" }) || c.area < 400 || c.area > 60000 || c.outer.size() < 3) continue;
		Pts ring = c.outer;
		const double in = polygon_area(ring) > 0 ? 1.2 : -1.2;
		ring.push_back(ring[0]);
		s.fence(offset_pts(ring, frames(ring), in), Scene::Chain, 2.2, [&](const Pt &m) {
			if (std::fabs(m.x) > g.net.half - 4 || std::fabs(m.y) > g.net.half - 4) return true;
			for (const Barrier *b : fences) for (size_t i = 0; i + 3 < b->pts.size(); i += 2) { const Near n = closest_on_segment(m.x, m.y, pt(b->pts[i], b->pts[i + 1]), pt(b->pts[i + 2], b->pts[i + 3])); if (jhypot(n.x - m.x, n.y - m.y) < 2) return true; }
			return pl.near_way(m.x, m.y, 1.6) || pl.in_building(m.x, m.y, 1) || pl.on_bare(m.x, m.y);
		});
	}
}

} // namespace osmcore::gen
