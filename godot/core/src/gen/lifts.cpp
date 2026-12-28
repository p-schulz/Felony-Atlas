// Up tall buildings (option lifts, beyond what the web edition does): service lifts, a mast with a cabin
// outside on the wall, and work platforms that hang on ropes from the roof. What moves on them is
// scripts/game/lifts.gd; here is all that stands still.
#include "kit.h"

namespace osmcore::gen {
namespace {
const double OUT = 1.05, MAST = 1.3;            // m from the wall to the middle of the cabin, from there along the wall to the mast

// The walls of a roof with room for something from lo to hi along them, best first: away from the street, near the middle.
struct Berth { Front w; double s, ground, score, face; };       // face: 1 toward the street, -1 away from it
std::vector<Berth> berths(const FlatRoof &r, const LiftAsk &ask, double lo, double hi, const std::vector<double> &outs, bool walk, double back) {
	std::vector<Berth> all;
	Pt c;
	for (const Pt &q : r.outer) { c.x += q.x / double(r.outer.size()); c.y += q.y / double(r.outer.size()); }
	V2 road, away{ 0, 0 };
	if (ask.road_near && ask.road_near(c.x, c.y, road)) { const double d = jhypot(c.x - road.x, c.y - road.y) + 1e-6; away = { (c.x - road.x) / d, (c.y - road.y) / d }; }
	for (size_t i = 0; i < r.outer.size(); i++) {
		Front w{ r.outer[i], r.outer[(i + 1) % r.outer.size()], {}, {} };
		w.L = jhypot(w.b.x - w.a.x, w.b.y - w.a.y);
		if (w.L < hi - lo + 0.8) continue;
		w.t = { (w.b.x - w.a.x) / w.L, (w.b.y - w.a.y) / w.L }; w.n = { w.t.y, -w.t.x };
		for (double s = 0.4 - lo; s + hi + 0.4 <= w.L; s += 1.1)
			all.push_back({ w, s, 0, (w.n.x * away.x + w.n.y * away.y) * back + jmin(w.L, 14) / 20 - std::fabs(s - w.L / 2) / w.L, -(w.n.x * away.x + w.n.y * away.y) });
	}
	std::stable_sort(all.begin(), all.end(), [](const Berth &a, const Berth &b) { return a.score > b.score; });
	std::vector<Berth> good;
	for (Berth &p : all) {
		if (good.size() > 11) break;
		bool ok = true;
		const Pt m = p.w.at(p.s, OUT);
		p.ground = ask.ground(m.x, m.y);
		const int n = int(std::ceil((hi - lo) / 0.8));
		for (int k = 0; ok && k <= n; k++) for (double o : outs) {
			const Pt q = p.w.at(p.s + lo + (hi - lo) * k / n, o);
			if (!ask.free(q, walk) || inside_ring(q, r.outer) || std::fabs(ask.ground(q.x, q.y) - p.ground) > 0.45) { ok = false; break; }
		}
		if (ok) good.push_back(p);
	}
	return good;
}
bool on_roof(const FlatRoof &r, const Pt &p, double room) {
	if (!inside_ring(p, r.outer)) return false;
	for (const Pts &h : r.holes) if (inside_ring(p, h)) return false;
	for (const Spot &u : r.units) if (jhypot(u.x - p.x, u.y - p.y) < u.r + room) return false;
	return true;
}
void claim(Gen &g, const LiftAsk &ask, const Front &w, double s0, double s1, double out) {
	for (double s = s0; s <= s1; s += 0.8) for (double o : { 0.2, out }) ask.mark(w.at(s, o));
	g.stair_footprints.push_back({ w.at(s0, 0.1), w.at(s1, 0.1), w.at(s1, out), w.at(s0, out) });
}
} // namespace

bool plan_lift(Gen &g, const FlatRoof &r, const LiftAsk &ask, bool site) {
	const double H = r.top + r.parapet + 0.02;
	for (bool walk : { false, true }) for (int side : { 1, -1 }) {
		const double lo = side > 0 ? -1.0 : -1.75, hi = side > 0 ? 1.75 : 1.0;
		for (const Berth &p : berths(r, ask, lo, hi, { 0.9, 1.7, 2.7 }, walk, 1.5)) {
			const Front &w = p.w;
			if (p.face > 0.5 && !site && H - p.ground < 34) continue;
			double in = 0;                      // how far behind the wall there is room to stand
			for (double d : { 1.3, 1.8, 2.4 }) if (!in && on_roof(r, w.at(p.s, -d), 0.55) && on_roof(r, w.at(p.s, -d - 0.8), 0.45) && on_roof(r, w.at(p.s, -0.7), 0.35)) in = d;
			if (!in || H - p.ground < 6) continue;
			const int f = g.feat("pole", "lift", r.fp->osm);
			const Kit k{ g.ms, "pole", f };
			const char *steel = site ? "paint_yellow" : "steel_light", *frame = site ? "paint_red" : "steel";
			const double g0 = p.ground + 0.06, m = p.s + side * MAST;
			const Pt M = w.at(m, OUT), C = w.at(p.s, OUT), mid = w.at((p.s + m) / 2, OUT);
			k.box("concrete", mid.x, mid.y, w.t, 3.0, 1.9, p.ground - 0.4, g0);
			// The mast: four posts, a ring and four braces per field.
			auto post = [&](int i, double z) { static const double A[4] = { -0.3, 0.3, 0.3, -0.3 }, O[4] = { -0.3, -0.3, 0.3, 0.3 }; return at_h(w.at(m + A[i & 3], OUT + O[i & 3]), z); };
			const int fields = std::max(3, int(mround((H + 2.9 - g0) / jmax(1.9, (H - g0) / 24))));
			for (int i = 0; i < 4; i++) k.rod(steel, post(i, g0), post(i, H + 2.9), 0.085);
			for (int j = 0; j < fields; j++) for (int i = 0; i < 4; i++) {
				const double z0 = g0 + (H + 2.9 - g0) * j / fields, z1 = g0 + (H + 2.9 - g0) * (j + 1) / fields;
				k.rod(steel, post(i, z1), post(i + 1, z1), 0.055, 3); k.rod(steel, post(i + (j & 1), z0), post(i + 1 - (j & 1), z1), 0.05, 3);
			}
			k.box(frame, M.x, M.y, w.t, 0.8, 0.8, H + 2.9, H + 3.05);
			// The rack the cabin climbs on, and the ties to the wall.
			const Pt rack = w.at(m - side * 0.36, OUT);
			k.box("steel_light", rack.x, rack.y, w.t, 0.07, 0.12, g0, H + 2.7);
			for (double z = g0 + 4; z < H - 0.6; z += 6) for (double e : { -0.31, 0.31 }) k.rod(frame, at_h(w.at(m + e, OUT - 0.3), z), at_h(w.at(m + e * 2.2, -0.02), z), 0.07, 3);
			// A cage around the foot, open to the front.
			const double a = p.s - side * 0.95;
			for (double o : { 0.2, 1.05, 1.92 }) k.rod(steel, at_h(w.at(a, o), g0), at_h(w.at(a, o), g0 + 2.1), 0.06, 4);
			for (double z : { 0.1, 1.1, 2.1 }) k.rod(steel, at_h(w.at(a, 0.2), g0 + z), at_h(w.at(a, 1.92), g0 + z), 0.05, 3);
			for (int s : { -1, 1 }) k.sheet("scaffold_net", s > 0 ? w.at(a, 0.2) : w.at(a, 1.92), s > 0 ? w.at(a, 1.92) : w.at(a, 0.2), 0.01, g0 + 0.1, g0 + 2.1);
			// Above, a sill across the edge of the roof, with rails left and right.
			MeshBuf &buf = g.ms.get("stairs", "stair_steel");
			const double S = 0.82;
			const Pts deck{ at_h(w.at(p.s - S, -0.75), H), at_h(w.at(p.s + S, -0.75), H), at_h(w.at(p.s + S, 0.3), H), at_h(w.at(p.s - S, 0.3), H) };
			buf.face(deck, pt(0, 0, 1), f);
			for (int i = 0; i < 4; i++) { const Pt &x = deck[i], &y = deck[(i + 1) % 4]; const Pt q = w.at(p.s, -0.22); buf.face({ at_h(x, H - 0.12), at_h(y, H - 0.12), y, x }, pt((x.x + y.x) / 2 - q.x, (x.y + y.y) / 2 - q.y, 0), f); }
			for (double e : { -S, S }) {
				for (double o : { -0.72, 0.27 }) k.rod(steel, at_h(w.at(p.s + e, o), H), at_h(w.at(p.s + e, o), H + 1.05), 0.055, 4);
				for (double z : { 0.55, 1.05 }) k.rod(steel, at_h(w.at(p.s + e, -0.72), H + z), at_h(w.at(p.s + e, 0.27), H + z), 0.05, 3);
			}
			g.out.work_lights.insert(g.out.work_lights.end(), { M.x, M.y, H + 3.25, H - g0 > 32 ? 4. : 7. });
			const Pt R = w.at(p.s, -in);
			g.out.lifts.push_back({ site ? "hoist" : "lift", C.x, C.y, g0, H, fd::atan2(w.n.y, w.n.x), r.top, in + OUT });
			g.out.stairs.push_back({ "lift", { at_h(w.at(p.s, 2.4), p.ground), at_h(C, H), at_h(R, r.top) }, r.top });
			claim(g, ask, w, p.s + lo, p.s + hi, 2.2);
			return true;
		}
	}
	return false;
}

bool plan_cradle(Gen &g, const FlatRoof &r, const LiftAsk &ask) {
	const double H = r.top + r.parapet + 0.02, HALF = 1.75;
	for (const Berth &p : berths(r, ask, -2.0, 2.0, { 0.9, 1.6 }, true, -0.4)) {
		const Front &w = p.w;
		bool ok = H - p.ground > 8;
		for (double s : { -1.35, 0.0, 1.35 }) for (double d : { 0.6, 1.4, 2.4, 2.9 }) ok = ok && on_roof(r, w.at(p.s + s, -d), 0.35);
		if (!ok) continue;
		const int f = g.feat("pole", "cradle", r.fp->osm);
		const Kit k{ g.ms, "pole", f };
		const double g0 = p.ground, beam = H + 1.15;
		for (double s : { -1.35, 1.35 }) {
			k.rod("paint_yellow", at_h(w.at(p.s + s, -2.6), beam), at_h(w.at(p.s + s, 0.85), beam), 0.12);
			for (double d : { -0.55, -2.3 }) { k.rod("steel_light", at_h(w.at(p.s + s - 0.3, d), r.top), at_h(w.at(p.s + s, d), beam), 0.07, 3); k.rod("steel_light", at_h(w.at(p.s + s + 0.3, d), r.top), at_h(w.at(p.s + s, d), beam), 0.07, 3); }
			const Pt q = w.at(p.s + s, -2.45);
			k.box("concrete", q.x, q.y, w.t, 0.62, 0.62, r.top, r.top + 0.55);
			k.rod("steel", at_h(w.at(p.s + s, 0.78), beam), at_h(w.at(p.s + s, 0.78), g0 + 0.4), 0.022, 3);
			const Pt o = w.at(p.s + s, 0.78);
			k.box("steel", o.x, o.y, w.t, 0.2, 0.2, g0 + 0.3, g0 + 0.5);
		}
		k.rod("steel_light", at_h(w.at(p.s - 1.35, -2.3), beam), at_h(w.at(p.s + 1.35, -2.3), beam), 0.06, 3);
		const Pt C = w.at(p.s, 0.78);
		g.out.lifts.push_back({ "cradle", C.x, C.y, g0 + 0.12, H - 0.3, fd::atan2(w.n.y, w.n.x), r.top, 0.78 + 1.3 });
		claim(g, ask, w, p.s - HALF - 0.2, p.s + HALF + 0.2, 1.4);
		return true;
	}
	return false;
}

} // namespace osmcore::gen
