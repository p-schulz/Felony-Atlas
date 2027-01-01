// What keeps cars on a motorway (option guard_rails): steel rails on posts beside it, along bends and
// slopes of other fast roads; between the carriageways a wall of concrete where it is narrow, a rail
// for each side where it is wide; marker posts every 50 m. Everything in pieces: each holds up to a
// certain speed (src/world/loose.cpp) and is torn away beyond it.
#include "kit.h"

namespace osmcore::gen {
namespace {
constexpr double OFF = 0.42, TOP = 0.75;         // m from the edge of the road, height of the rail
struct Profile2 { double out, z; };
// Half waves of the rail, seen from the end; out: towards the road.
const Profile2 WAVE[] = { { 0, 0.75 }, { 0.08, 0.68 }, { 0.08, 0.63 }, { 0.01, 0.6 }, { 0.08, 0.57 }, { 0.08, 0.52 }, { 0, 0.44 } };
const Profile2 WALL[] = { { 0.33, -0.1 }, { 0.33, 0.08 }, { 0.19, 0.33 }, { 0.1, 0.95 } };                 // half of it

struct Guard {
	Gen &g;
	Places &pl;
	const HeightFn &surface;
	SegmentGrid<const Edge *> roads{ 30 };
	SegmentGrid<int> fences{ 20 };

	Guard(Gen &g, Places &p, const HeightFn &s, bool whole = true) : g(g), pl(p), surface(s) {
		if (!whole) return;
		for (const Edge &e : g.net.road.edges) if (!e.prof.tunnel) for (size_t k = 0; k + 1 < e.pts.size(); k++) roads.insert(e.pts[k], e.pts[k + 1], &e);
		for (const Barrier &b : g.out.lines) for (size_t i = 0; i + 3 < b.pts.size(); i += 2) fences.insert(pt(b.pts[i], b.pts[i + 1]), pt(b.pts[i + 2], b.pts[i + 3]), 0);
	}
	static bool motor(const Profile &p) { return p.cls.rfind("motorway", 0) == 0; }
	static bool link(const Profile &p) { return p.cls.size() > 5 && p.cls.compare(p.cls.size() - 5, 5, "_link") == 0; }
	static bool fast(const Profile &p) { return motor(p) || (p.urban == "rural" && (p.cls.rfind("trunk", 0) == 0 || p.cls == "primary" || p.cls == "secondary")); }
	bool on_road(double x, double y, double h, double pad) {
		for (auto *it : roads.query(x, y, 22)) {
			const Near c = closest_on_segment(x, y, it->a, it->b);
			const double w = (it->b.x - it->a.x) * (y - it->a.y) - (it->b.y - it->a.y) * (x - it->a.x) > 0 ? it->data->prof.hwL : it->data->prof.hwR;
			if (jhypot(c.x - x, c.y - y) < w + pad && std::fabs(it->a.h + (it->b.h - it->a.h) * c.t - h) < 4) return true;
		}
		return false;
	}
	bool taken(double x, double y) { for (auto *it : fences.query(x, y, 2)) { const Near c = closest_on_segment(x, y, it->a, it->b); if (jhypot(c.x - x, c.y - y) < 1.2) return true; } return false; }
	// Room for a post or a rail there; h: the road beside it.
	bool room(const Pt &p, double h) {
		if (std::fabs(p.x) > g.net.half - 1 || std::fabs(p.y) > g.net.half - 1 || std::fabs(p.h - h) > 1.3) return false;
		return !on_road(p.x, p.y, h, 0.2) && !pl.in_building(p.x, p.y, 0.3) && !taken(p.x, p.y);
	}
	bool inside(const Pt &p) const { return std::fabs(p.x) < g.net.half - 1 && std::fabs(p.y) < g.net.half - 1; }
	// A strip between two cross sections, seen from one side.
	static void side(MeshBuf &m, const Pt &a, const Pt &b, V2 na, V2 nb, const Profile2 &p, const Profile2 &q, double da, double db, bool back, int f) {
		auto on = [](const Pt &c, V2 n, const Profile2 &k, double drop) { return pt(c.x + n.x * k.out, c.y + n.y * k.out, c.h + k.z - drop); };
		const double s = back ? -1 : 1, up = (p.out - q.out) * (p.z > q.z ? -1 : 1);
		m.face({ on(a, na, p, da), on(b, nb, p, db), on(b, nb, q, db), on(a, na, q, da) }, pt(na.x * s, na.y * s, up * s * 1.2), f);
	}
	// The rail from a to b; n: towards the road. da, db: how far its ends are lowered.
	void rail(const Pt &a, const Pt &b, V2 na, V2 nb, double da, double db) {
		const int f = g.feat("furniture", "guard_rail");
		MeshBuf &m = g.ms.get("furniture", "zinc");
		for (size_t i = 0; i + 1 < std::size(WAVE); i++) { side(m, a, b, na, nb, WAVE[i], WAVE[i + 1], da, db, false, f); }
		side(m, a, b, na, nb, WAVE[0], WAVE[3], da, db, true, f); side(m, a, b, na, nb, WAVE[3], WAVE[6], da, db, true, f);
		const Kit k{ g.ms, "furniture", f };
		const V2 u = norm(b.x - a.x, b.y - a.y);
		for (double t : { 0.02, 0.5 }) {
			const double drop = da + (db - da) * t, x = a.x + (b.x - a.x) * t - na.x * 0.36, y = a.y + (b.y - a.y) * t - na.y * 0.36, h = a.h + (b.h - a.h) * t;
			if (drop > 0.45) continue;
			k.box("steel", x, y, u, 0.055, 0.1, h - 0.15, h + TOP - 0.05 - drop);
			k.box("steel", x + na.x * 0.17, y + na.y * 0.17, na, 0.36, 0.055, h + TOP - 0.17 - drop, h + TOP - 0.05 - drop);         // the arm that holds the rail off its post
		}
		g.out.lines.push_back({ { float(a.x), float(a.y), float(b.x), float(b.y) }, 0.3, TOP });
	}
	void wall(const Pt &a, const Pt &b, V2 na, V2 nb, bool first, bool last) {
		const int f = g.feat("furniture", "concrete_wall");
		MeshBuf &m = g.ms.get("furniture", "concrete_wall");
		const V2 u = norm(b.x - a.x, b.y - a.y), ma{ -na.x, -na.y }, mb{ -nb.x, -nb.y };
		for (size_t i = 0; i + 1 < std::size(WALL); i++) { side(m, a, b, na, nb, WALL[i], WALL[i + 1], 0, 0, false, f); side(m, a, b, ma, mb, WALL[i], WALL[i + 1], 0, 0, false, f); }
		auto on = [](const Pt &c, V2 n, const Profile2 &k, double s) { return pt(c.x + n.x * k.out * s, c.y + n.y * k.out * s, c.h + k.z); };
		m.face({ on(a, na, WALL[3], 1), on(b, nb, WALL[3], 1), on(b, nb, WALL[3], -1), on(a, na, WALL[3], -1) }, pt(0, 0, 1), f);
		for (int e = 0; e < 2; e++) {
			if (!(e ? last : first)) continue;
			const Pt &c = e ? b : a; const V2 n = e ? nb : na;
			Pts end;
			for (int i = 0; i < 4; i++) end.push_back(on(c, n, WALL[i], 1));
			for (int i = 3; i >= 0; i--) end.push_back(on(c, n, WALL[i], -1));
			m.face(end, pt(e ? u.x : -u.x, e ? u.y : -u.y, 0), f);
		}
		g.out.lines.push_back({ { float(a.x), float(a.y), float(b.x), float(b.y) }, 0.6, 0.95 });
	}
	// White, a slanted dark cap, a reflector towards both directions.
	void marker(const Pt &p, V2 u) {
		const int f = g.feat("furniture", "marker_post");
		const Kit k{ g.ms, "furniture", f };
		const V2 n{ -u.y, u.x };
		const bool red = Str(g.o.country).in({ "fr", "be", "es" });
		k.box("paint_white", p.x, p.y, n, 0.12, 0.1, p.h - 0.1, p.h + 0.72);
		k.box(red ? "paint_red" : "paint_black", p.x, p.y, n, 0.122, 0.102, p.h + 0.72, p.h + 0.94);
		k.box("paint_white", p.x, p.y, n, 0.12, 0.1, p.h + 0.94, p.h + 1.02);
		k.box("reflector", p.x, p.y, n, 0.055, 0.112, p.h + 0.75, p.h + 0.91);
		g.out.points.insert(g.out.points.end(), { p.x, p.y, 0.08 });
	}
	// A field of a noise barrier: posts, a plinth, ribbed sheet, here and there a pane; n: towards the road.
	void noise(const Pt &a, const Pt &b, V2 n, int k, bool last) {
		const int f = g.feat("furniture", "noise_barrier");
		const Kit q{ g.ms, "furniture", f };
		const V2 u = norm(b.x - a.x, b.y - a.y);
		const double L = jhypot(b.x - a.x, b.y - a.y), x = (a.x + b.x) / 2, y = (a.y + b.y) / 2, lo = jmin(a.h, b.h), hi = jmax(a.h, b.h), H = 3.7;
		q.box("steel", a.x, a.y, u, 0.18, 0.24, a.h - 0.3, hi + H + 0.06);
		if (last) q.box("steel", b.x, b.y, u, 0.18, 0.24, b.h - 0.3, hi + H + 0.06);
		q.box("concrete_wall", x, y, u, L - 0.1, 0.16, lo - 0.3, hi + 0.55);
		const bool pane = k % 9 >= 6;
		const char *sheet = k / 9 % 3 == 1 ? "zinc" : "scaffold_plate";
		const double z0 = hi + 0.55, top = pane ? hi + 1.5 : hi + H;
		q.box(sheet, x, y, u, L - 0.1, 0.1, z0, top);
		for (double z = z0 + 0.16; z < top - 0.05; z += 0.32) q.box(sheet, x, y, u, L - 0.14, 0.15, z, z + 0.14);
		if (pane) { q.box("glass_dark", x, y, u, L - 0.1, 0.05, top, hi + H); q.box("steel", x, y, u, L - 0.1, 0.09, hi + H - 0.06, hi + H); }
		g.out.lines.push_back({ { float(a.x), float(a.y), float(b.x), float(b.y) }, 0.25, H });
	}
	// Somebody lives there, on the side the way points to.
	bool lived(const Pt &c, V2 out) {
		int n = 0;
		for (double d : { 24.0, 34.0, 45.0, 56.0, 68.0, 80.0 }) for (double s : { -14.0, 0.0, 14.0 }) n += pl.in_building(c.x + out.x * d - out.y * s, c.y + out.y * d + out.x * s);
		const std::string use = land_use(g.uses, c.x + out.x * 40, c.y + out.y * 40);
		return n >= 2 && use != "industrial" && use != "railway" && use != "military";
	}
	struct Step { Pt c, p; V2 n; bool rail = false, wall = false; };           // the edge, the place of the rail, n: towards the road

	static int way(const Profile &p) { return p.oneway && !p.lanes_fwd && p.lanes_bwd ? -1 : 1; }           // edges may be stored against the traffic
	// The other way: how much ground lies between the edges, and whose it is.
	const Edge *opposite(const Edge &e, const Pt &c, V2 t, V2 out, double &gap) {
		const Edge *best = nullptr;
		gap = 1e9;
		for (auto *it : roads.query(c.x, c.y, 30)) {
			const Edge *o = it->data;
			if (o == &e || !o->prof.oneway || link(o->prof)) continue;
			const V2 d = norm(it->b.x - it->a.x, it->b.y - it->a.y);
			if ((d.x * t.x + d.y * t.y) * way(e.prof) * way(o->prof) > -0.9) continue;
			const Near q = closest_on_segment(c.x, c.y, it->a, it->b);
			const double x = (q.x - c.x) * out.x + (q.y - c.y) * out.y, w = x - (g.style.left_hand == (way(o->prof) > 0) ? o->prof.hwR : o->prof.hwL);
			if (x > 0 && w < gap && w < 20) { gap = w; best = o; }
		}
		return best;
	}
	void along_side(const Edge &e, int s) {                   // s 1: left of its direction
		const Profile &p = e.prof;
		const double hw = s > 0 ? p.hwL : p.hwR;
		const bool median = p.oneway && !link(p) && (s * way(p) > 0) != g.style.left_hand, main = motor(p);           // the slip roads, too
		const int n = int(jmax(1, mround(e.L / 4)));
		std::vector<Step> v(size_t(n) + 1);
		auto dir = [&](double at) { const PtS a = point_at(e.pts, e.cum, jmax(0, at - 2)), b = point_at(e.pts, e.cum, jmin(e.L, at + 2)); return norm(b.x - a.x, b.y - a.y); };
		auto place = [&](const Pt &c, V2 out, double d) { Pt q = pt(c.x + out.x * d, c.y + out.y * d); q.h = surface(q.x, q.y); return q; };
		for (int i = 0; i <= n; i++) {
			const double at = e.L * i / n;
			const PtS c = point_at(e.pts, e.cum, at);
			const V2 t = dir(at), out{ -t.y * s, t.x * s };
			Step &q = v[size_t(i)];
			q.c = pt(c.x + out.x * hw, c.y + out.y * hw, c.h); q.n = { -out.x, -out.y };
			q.p = place(q.c, out, OFF);
			if (median) {
				double gap;
				const Edge *o = opposite(e, q.c, t, out, gap);
				if (o && gap < -0.8) continue;
				if (o && gap < 3.2) {
					if (o->index < e.index) continue;            // the other one draws it
					q.p = place(q.c, out, gap / 2); q.wall = std::fabs(q.p.x) < g.net.half - 1 && std::fabs(q.p.y) < g.net.half - 1 && std::fabs(q.p.h - c.h) < 1.3 && !on_road(q.p.x, q.p.y, c.h, -0.9) && !taken(q.p.x, q.p.y); continue;
				}
				q.rail = room(q.p, c.h);
				continue;
			}
			bool need = main;
			if (!need) {
				// A slope behind the edge, or the outside of a bend.
				const double fall = c.h - surface(q.c.x + out.x * 6, q.c.y + out.y * 6);
				const V2 a = dir(jmax(0, at - 18)), b = dir(jmin(e.L, at + 18));
				const double turn = (a.x * b.y - a.y * b.x) * s;        // to this side positive
				need = fall > 1.1 || turn < -0.17;
			}
			q.rail = need && room(q.p, c.h);
		}
		// Not for a few metres only.
		auto runs = [&](bool Step::*what, int least, const std::function<void(int, int)> &fn) {
			for (int i = 0; i <= n;) {
				if (!(v[size_t(i)].*what)) { i++; continue; }
				int j = i;
				while (j < n && v[size_t(j) + 1].*what) { const Step &a = v[size_t(j)], &b = v[size_t(j) + 1]; if (jhypot(a.p.x - b.p.x, a.p.y - b.p.y) > 7 || on_road((a.p.x + b.p.x) / 2, (a.p.y + b.p.y) / 2, a.c.h, what == &Step::wall ? -0.9 : 0.1)) break; j++; }
				if (j - i >= least || i == 0 || j == n) { if (j > i) fn(i, j); }
				i = j + 1;
			}
		};
		std::vector<uint8_t> held(size_t(n) + 1, 0);
		runs(&Step::rail, 4, [&](int a, int b) {
			for (int i = a; i <= b; i++) held[size_t(i)] = 1;
			for (int i = a; i < b; i++) { const Step &q = v[size_t(i)], &r = v[size_t(i) + 1]; rail(q.p, r.p, q.n, r.n, i == a && a > 0 ? 0.68 : 0, i + 1 == b && b < n ? 0.68 : 0); }
		});
		runs(&Step::wall, 2, [&](int a, int b) {
			for (int i = a; i <= b; i++) held[size_t(i)] = 1;
			for (int i = a; i < b; i++) { const Step &q = v[size_t(i)], &r = v[size_t(i) + 1]; wall(q.p, r.p, q.n, r.n, i == a, i + 1 == b); }
		});
		if (median) return;
		if (g.o.sites && motor(p)) {
			std::vector<Pt> w(size_t(n) + 1);
			std::vector<uint8_t> on(size_t(n) + 1, 0), home(size_t(n) + 1, 0);
			for (int i = 0; i <= n; i += 2) if (lived(v[size_t(i)].c, { -v[size_t(i)].n.x, -v[size_t(i)].n.y })) for (int j = std::max(0, i - 6); j <= std::min(n, i + 6); j++) home[size_t(j)] = 1;
			for (int i = 0; i <= n; i++) {
				const Step &q = v[size_t(i)];
				const V2 out{ -q.n.x, -q.n.y };
				w[size_t(i)] = place(q.c, out, OFF + 2.1);
				on[size_t(i)] = home[size_t(i)] && std::fabs(w[size_t(i)].h - q.c.h) < 3 && inside(w[size_t(i)]) && !on_road(w[size_t(i)].x, w[size_t(i)].y, q.c.h, 1.2) && !pl.near_way(w[size_t(i)].x, w[size_t(i)].y, 0.4) && !pl.in_building(w[size_t(i)].x, w[size_t(i)].y, 1) && !pl.on_bare(w[size_t(i)].x, w[size_t(i)].y) && !taken(w[size_t(i)].x, w[size_t(i)].y);
			}
			for (int i = 0; i <= n;) {
				if (!on[size_t(i)]) { i++; continue; }
				int j = i;
				while (j < n && on[size_t(j) + 1]) j++;
				if (j - i >= 8) for (int k = i; k < j; k++) noise(w[size_t(k)], w[size_t(k) + 1], v[size_t(k)].n, k, k + 1 == j);
				i = j + 1;
			}
		}
		for (double at = 12; at < e.L - 6; at += 50) {
			const PtS c = point_at(e.pts, e.cum, at);
			const V2 t = dir(at), out{ -t.y * s, t.x * s };
			const Step &q = v[size_t(std::clamp(int(mround(at / e.L * n)), 0, n))];
			const Pt m = place(pt(c.x + out.x * hw, c.y + out.y * hw), out, held[size_t(&q - v.data())] ? OFF + 0.35 : 0.5);
			if (!room(m, c.h)) continue;
			bool free = true;
			for (size_t i = 0; i < g.out.points.size() && free; i += 3) free = jhypot(g.out.points[i] - m.x, g.out.points[i + 1] - m.y) > g.out.points[i + 2] + 0.3;
			if (free) marker(m, t);
		}
	}
	void run() {
		for (const Edge &e : g.net.road.edges) {
			const Profile &p = e.prof;
			if (!fast(p) || p.bridge || p.tunnel || p.layer < 0 || e.L < 8) continue;
			for (int s : { 1, -1 }) if (!(s > 0 ? p.left : p.right).has) along_side(e, s);
		}
	}
};
} // namespace

// A rail somebody mapped, its posts on the side away from the road.
void emit_mapped_rail(Gen &g, Places &pl, const HeightFn &surface, const Pts &line) {
	Pts D;
	for (size_t i = 0; i + 1 < line.size(); i++) {
		const Pt &a = line[i], &b = line[i + 1];
		const int n = int(jmax(1, mround(jhypot(b.x - a.x, b.y - a.y) / 4)));
		for (int j = i ? 1 : 0; j <= n; j++) D.push_back(pt(a.x + (b.x - a.x) * j / n, a.y + (b.y - a.y) * j / n));
	}
	if (D.size() < 2) return;
	Guard k(g, pl, surface, false);
	V2 r{ 0, 0 };
	const Pt &m = D[D.size() / 2];
	const V2 u = norm(D.back().x - D[0].x, D.back().y - D[0].y);
	const bool left = !g.road_near || !g.road_near(m.x, m.y, r) || (r.x - m.x) * -u.y + (r.y - m.y) * u.x > 0;
	std::vector<V2> n;
	for (size_t i = 0; i < D.size(); i++) { const V2 t = norm(D[std::min(i + 1, D.size() - 1)].x - D[i ? i - 1 : 0].x, D[std::min(i + 1, D.size() - 1)].y - D[i ? i - 1 : 0].y); n.push_back(left ? V2{ -t.y, t.x } : V2{ t.y, -t.x }); }
	for (size_t i = 0; i + 1 < D.size(); i++) { Pt a = D[i], b = D[i + 1]; a.h = surface(a.x, a.y); b.h = surface(b.x, b.y); k.rail(a, b, n[i], n[i + 1], i ? 0 : 0.68, i + 2 < D.size() ? 0 : 0.68); }
}
void emit_mapped_noise(Gen &g, Places &pl, const HeightFn &surface, const Pts &line) {
	Guard k(g, pl, surface, false);
	int m = 0;
	for (size_t i = 0; i + 1 < line.size(); i++) {
		const Pt &a = line[i], &b = line[i + 1];
		const int n = int(jmax(1, mround(jhypot(b.x - a.x, b.y - a.y) / 4)));
		const V2 u = norm(b.x - a.x, b.y - a.y);
		auto at = [&](int j) { Pt q = pt(a.x + (b.x - a.x) * j / n, a.y + (b.y - a.y) * j / n); q.h = surface(q.x, q.y); return q; };
		for (int j = 0; j < n; j++, m++) k.noise(at(j), at(j + 1), { -u.y, u.x }, m, i + 2 == line.size() && j + 1 == n);
	}
}
bool guarded(const Profile &p) { return Guard::fast(p); }
void emit_guard_rails(Gen &g, Places &pl, const HeightFn &surface) { Guard(g, pl, surface).run(); }
} // namespace osmcore::gen
