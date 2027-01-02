// Bridges, pillars and figures of Nocturne (eras/nocturne.json): closed bridges of copper and open ones on chains
// between tall houses, arches of concrete over the road bridges there are, and guardians of stone at both ends.
#include "deco.h"
#include <unordered_map>

namespace osmcore::gen::dark {
namespace {
constexpr double CLEAR = 18, REACH = 75, HALL = 9.6, FOOT = 5;      // m: free above the street; from wall to wall at most; what a bridge needs above and below its floor
// A solid from cross sections, one above the other: half width, half depth, how far forward, height. Flat sides, sharp edges.
struct Cut { double w, d, o, z; };
void loft(MeshBuf &b, const Pt &c, V2 n, const std::vector<Cut> &cuts, int sides, int f, double flute = 0) {
	const V2 t{ -n.y, n.x };
	auto ring = [&](const Cut &q) {
		Pts p;
		for (int k = 0; k < sides; k++) { const double a = PI * 2 * (k + 0.5) / sides, r = k % 2 ? 1 - flute : 1, x = fd::cos(a) * q.w * r, y = fd::sin(a) * q.d * r + q.o; p.push_back(pt(c.x + t.x * x + n.x * y, c.y + t.y * x + n.y * y, q.z)); }
		return p;
	};
	Pts lo = ring(cuts[0]);
	for (size_t i = 1; i < cuts.size(); i++) {
		const Pts hi = ring(cuts[i]);
		for (int k = 0; k < sides; k++) {
			const int j = (k + 1) % sides;
			const double ex = lo[j].x - lo[k].x, ey = lo[j].y - lo[k].y;
			for (const Pts &q : { Pts{ lo[k], lo[j], hi[j] }, Pts{ lo[k], hi[j], hi[k] } }) b.face(q, pt(-ey, ex, 0.01), f);
		}
		lo = hi;
	}
	b.face(lo, pt(0, 0, 1), f);
}
} // namespace

// A guardian: a pleated robe, folded wings in steps, a helmet with a crest, and a lamp held in both hands.
void figure(const Mason &M, const Pt &c, V2 n, double z, double s) {
	const V2 t{ -n.y, n.x };
	const Kit K{ M.g.ms, "signage", M.f };
	MeshBuf &stone = M.relief(STONE), &pale = M.relief(TRIM);
	auto at = [&](double x, double y, double h) { return pt(c.x + t.x * x * s + n.x * y * s, c.y + t.y * x * s + n.y * y * s, z + h * s); };
	auto cuts = [&](std::vector<Cut> l) { for (Cut &q : l) { q.w *= s; q.d *= s; q.o *= s; q.z = z + q.z * s; } return l; };
	loft(stone, c, n, cuts({ { 0.19, 0.14, 0, 0 }, { 0.15, 0.11, 0, 0.3 }, { 0.125, 0.09, 0, 0.56 } }), 20, M.f, 0.14);
	loft(stone, c, n, cuts({ { 0.13, 0.09, 0, 0.56 }, { 0.17, 0.11, 0.01, 0.68 }, { 0.235, 0.115, 0, 0.78 }, { 0.215, 0.09, 0, 0.815 }, { 0.07, 0.06, 0, 0.845 } }), 8, M.f);
	loft(stone, c, n, cuts({ { 0.045, 0.045, 0, 0.84 }, { 0.042, 0.045, 0.01, 0.872 }, { 0.05, 0.062, 0.016, 0.885 }, { 0.068, 0.075, 0.012, 0.925 }, { 0.07, 0.078, 0.005, 0.95 } }), 8, M.f);
	loft(pale, c, n, cuts({ { 0.082, 0.09, 0, 0.945 }, { 0.085, 0.094, 0, 0.965 }, { 0.07, 0.078, -0.005, 0.995 }, { 0.035, 0.05, -0.01, 1.015 } }), 8, M.f);
	// The crest, the brow and the nose; a stole down the front.
	auto slab = [&](MeshBuf &b, double x0, double x1, double y0, double y1, double h0, double h1) { b.box({ at(x0, y0, 0), at(x1, y0, 0), at(x1, y1, 0), at(x0, y1, 0) }, z + h0 * s, z + h1 * s, M.f); };
	slab(pale, -0.012, 0.012, -0.10, 0.075, 0.96, 1.045); slab(pale, -0.012, 0.012, -0.12, 0.02, 1.0, 1.085);
	slab(stone, -0.011, 0.011, 0.07, 0.104, 0.905, 0.95);
	slab(pale, -0.045, 0.045, 0.09, 0.145, 0.0, 0.5);
	for (int k = 0; k < 5; k++) { const double h = 0.06 + k * 0.09; M.relief(DEEP).face({ at(-0.035, 0.147, h), at(0, 0.147, h + 0.03), at(0.035, 0.147, h), at(0.035, 0.147, h + 0.018), at(0, 0.147, h + 0.048), at(-0.035, 0.147, h + 0.018) }, pt(n.x, n.y, 0), M.f); }
	for (int e : { -1, 1 }) {
		K.rod(STONE, at(e * 0.215, 0, 0.785), at(e * 0.245, 0.04, 0.6), 0.085 * s, 6);
		K.rod(STONE, at(e * 0.245, 0.03, 0.615), at(e * 0.05, 0.19, 0.6), 0.07 * s, 6);
		for (int k = 0; k < 5; k++) slab(k % 2 ? pale : stone, e * (0.14 + 0.05 * k), e * (0.192 + 0.05 * k), -0.16 + 0.012 * k, -0.085, 0.22 + 0.1 * k, 1.0 - 0.055 * k * k * 0.5 - 0.02 * k);
	}
	const Pt lamp = at(0, 0.2, 0);
	K.tube(TRIM, lamp.x, lamp.y, 0.05 * s, 0.05 * s, z + 0.555 * s, z + 0.575 * s, true, 8);
	K.tube(LIT, lamp.x, lamp.y, 0.036 * s, 0.045 * s, z + 0.575 * s, z + 0.66 * s, false, 8);
	K.tube(TRIM, lamp.x, lamp.y, 0.06 * s, 0.01 * s, z + 0.66 * s, z + 0.71 * s, true, 8);
}

// A pillar: a plinth in two steps, a shaft with ribs that gets slimmer, a pointed cap with a pin.
void pylon(const Mason &M, const Pt &c, V2 n, double z, double w, double h) {
	const Kit K{ M.g.ms, "signage", M.f };
	const V2 t{ -n.y, n.x };
	K.box(STONE, c.x, c.y, t, w * 1.35, w * 1.35, z - 1, z + h * 0.1); K.box(TRIM, c.x, c.y, t, w * 1.2, w * 1.2, z + h * 0.1, z + h * 0.14);
	auto shaft = [&](const char *m, double w0, double w1, double z0, double z1) {
		const Pts lo = corners(c.x, c.y, t, w0, w0), hi = corners(c.x, c.y, t, w1, w1);
		for (int k = 0; k < 4; k++) { const Pt &a = lo[k], &b = lo[(k + 1) % 4], &p = hi[k], &q = hi[(k + 1) % 4]; M.relief(m).face({ pt(a.x, a.y, z0), pt(b.x, b.y, z0), pt(q.x, q.y, z1), pt(p.x, p.y, z1) }, pt(a.x + b.x - 2 * c.x, a.y + b.y - 2 * c.y, 0), M.f); }
		Pts lid;
		for (const Pt &p : hi) lid.push_back(pt(p.x, p.y, z1));
		M.relief(m).face(lid, pt(0, 0, 1), M.f);
	};
	shaft(STONE, w, w * 0.82, z + h * 0.14, z + h * 0.74);
	shaft(STONE, w * 0.72, w * 0.64, z + h * 0.74, z + h * 0.83);
	for (const V2 v : { n, V2{ -n.x, -n.y }, t, V2{ -t.x, -t.y } }) for (int k : { -1, 0, 1 }) {
		const double x = k * w * 0.24, top = h * (k ? 0.72 : 0.79);
		K.rod(TRIM, pt(c.x + v.x * w * 0.5 - v.y * x, c.y + v.y * w * 0.5 + v.x * x, z + h * 0.15), pt(c.x + v.x * w * 0.4 - v.y * x * 0.85, c.y + v.y * w * 0.4 + v.x * x * 0.85, z + top), w * 0.1);
	}
	K.lathe(TRIM, c.x, c.y, { { w * 0.27, z + h * 0.83 }, { w * 0.34, z + h * 0.86 }, { w * 0.28, z + h * 0.91 }, { w * 0.1, z + h * 0.96 }, { w * 0.03, z + h * 0.965 }, { w * 0.02, z + h } }, 8);
}

namespace {
// Closed: two storeys of windows in groups between copper piers that end above the roof, a gable in the middle,
// a dark girder below it, ribs across its underside and a bracket like a quarter circle at each end.
// w: the middle of the floor at the first wall, n towards the other one.
void hall_bridge(const Mason &M, const Front &w, double far, double more, double W, double z, double id) {
	constexpr double GIRDER = 1.5, LOW = 7.0, TOP = 8.6;
	const double L = far + 2 * more;
	const Front sides[2] = { { w.at(W / 2, -more), {}, w.n, w.t, L }, { w.at(-W / 2, far + more), {}, { -w.n.x, -w.n.y }, { -w.t.x, -w.t.y }, L } };
	auto flat = [&](const Pt &a, const Pt &b, double z0, double z1) { return std::vector<Pt>{ pt(a.x, a.y, z0), pt(b.x, b.y, z0), pt(b.x, b.y, z1), pt(a.x, a.y, z1) }; };
	const int n = std::max(3, int(mround((far - 1) / 5.2))) | 1;          // groups of windows; odd, so that one is in the middle
	const double bay = far / n;
	for (const Front &v : sides) {
		const int s0 = int(&v - sides) * 300;
		const Pt a = v.at(0), b = v.at(L);
		M.solid(WALL).face(flat(a, b, z, z + TOP), pt(v.n.x, v.n.y, 0), M.f);
		M.solid(DEEP).face(flat(v.at(0, 0.18), v.at(L, 0.18), z - GIRDER, z), pt(v.n.x, v.n.y, 0), M.f);
		M.bar(TRIM, v, 0, L, 0, 0.42, z - 0.12, z + 0.14); M.bar(DEEP, v, 0, L, 0, 0.34, z - GIRDER, z - GIRDER + 0.25);
		const int plates = std::max(4, int(L / 1.7));
		for (int k = 0; k <= plates; k++) { const double s = jmin(L - 0.1, jmax(0.1, L * k / plates)); M.bar(COPPER, v, s - 0.06, s + 0.06, 0.18, 0.28, z - GIRDER + 0.25, z - 0.12); }
		for (int i = 0; i <= n; i++) {             // the piers
			const double s = more + i * bay;
			M.bar(COPPER, v, s - 0.42, s + 0.42, 0, 0.38, z + 0.14, z + LOW); M.bar(TRIM, v, s - 0.14, s + 0.14, 0.38, 0.5, z + 0.5, z + LOW - 0.5);
			M.bar(COPPER, v, s - 0.3, s + 0.3, -0.25, 0.3, z + LOW, z + TOP + 0.75, true); M.bar(TRIM, v, s - 0.17, s + 0.17, -0.15, 0.2, z + TOP + 0.75, z + TOP + 1.15, true);
		}
		for (int i = 0; i < n; i++) {
			const double s = more + i * bay, in = 0.55, room = (bay - 2 * in) / 3;
			for (int k = 0; k < 3; k++) for (int q = 0; q < 2; q++) {
				const double a0 = s + in + k * room + 0.12, a1 = s + in + (k + 1) * room - 0.12, h = z + (q ? 3.7 : 0.7);
				M.flat(dice(id + s0 + i * 7 + k * 3 + q) < 0.72 ? LIT : DEEP, v, { { a0, h }, { a1, h }, { a1, h + 2.4 }, { a0, h + 2.4 } }, 0.06);
				M.flat(DEEP, v, { { (a0 + a1) / 2 - 0.04, h }, { (a0 + a1) / 2 + 0.04, h }, { (a0 + a1) / 2 + 0.04, h + 2.4 }, { (a0 + a1) / 2 - 0.04, h + 2.4 } }, 0.1);
				if (k) M.bar(COPPER, v, s + in + k * room - 0.09, s + in + k * room + 0.09, 0, 0.22, z + 0.5, z + 6.2);
			}
			M.bar(COPPER, v, s + 0.42, s + bay - 0.42, 0, 0.16, z + 3.15, z + 3.6);
			M.bar(COPPER, v, s + 0.42, s + bay - 0.42, 0, 0.28, z + 6.15, z + LOW);       // the frieze, with a small window band above it
			for (int k = 0; k < 4; k++) { const double c = s + 0.42 + (bay - 0.84) * (k + 0.5) / 4; M.flat(TRIM, v, { { c - 0.3, z + 6.55 }, { c, z + 6.3 }, { c + 0.3, z + 6.55 }, { c, z + 6.8 } }, 0.32); M.flat(dice(id + s0 + i * 11 + k + 90) < 0.5 ? LIT : DEEP, v, { { c - 0.38, z + LOW + 0.3 }, { c + 0.38, z + LOW + 0.3 }, { c + 0.38, z + TOP - 0.25 }, { c - 0.38, z + TOP - 0.25 } }, 0.06); }
		}
		const double c = more + far / 2, half = bay / 2 - 0.1;       // the gable, in steps
		M.bar(COPPER, v, c - half, c + half, 0, 0.5, z + 6.15, z + 8.1); M.bar(COPPER, v, c - half * 0.7, c + half * 0.7, -0.2, 0.5, z + 8.1, z + TOP + 0.35, true); M.bar(TRIM, v, c - half * 0.36, c + half * 0.36, -0.2, 0.55, z + TOP + 0.35, z + TOP + 0.8, true);
		M.fan(v, c, z + 6.45, jmin(1.5, half * 0.8), 9, 0.56, false);
		M.bar(TRIM, v, 0, L, -0.3, 0.2, z + TOP - 0.05, z + TOP + 0.2, true);
		// The brackets: a quarter circle, hollow below.
		for (int e : { 0, 1 }) {
			const double r = jmin(3.4, far * 0.16);
			auto q = [&](double k, double x) { const double A = PI / 2 * k, out = r * (1 - fd::sin(A)), dn = r * (1 - fd::cos(A)); const double s = more + x + out; return Span(e ? L - s : s, z - GIRDER - dn); };
			for (int k = 0; k < 7; k++) {
				const Span a0 = q(k / 7.0, 0), a1 = q((k + 1) / 7.0, 0), w0{ e ? L - more : more, a0.second }, w1{ w0.first, a1.second };
				M.flat(COPPER, v, { w0, a0, a1, w1 }, 0.3);
				M.flat(TRIM, v, { a0, a1, { a1.first, a1.second - 0.01 }, { a0.first + (e ? 0.22 : -0.22), a0.second } }, 0.34);
				if (!s0) { const Pt p0 = w.at(W / 2, 0), p1 = w.at(-W / 2, 0); const double d0 = (e ? L - a0.first : a0.first) - more, d1 = (e ? L - a1.first : a1.first) - more, x0 = e ? far - d0 : d0, x1 = e ? far - d1 : d1;
					M.solid(DEEP).face({ pt(p0.x + w.n.x * x0, p0.y + w.n.y * x0, a0.second), pt(p0.x + w.n.x * x1, p0.y + w.n.y * x1, a1.second), pt(p1.x + w.n.x * x1, p1.y + w.n.y * x1, a1.second), pt(p1.x + w.n.x * x0, p1.y + w.n.y * x0, a0.second) }, pt(w.n.x * (e ? -1 : 1), w.n.y * (e ? -1 : 1), -1), M.f); }
			}
		}
	}
	const Pt a = w.at(W / 2, -more), b = w.at(W / 2, far + more), c = w.at(-W / 2, far + more), d = w.at(-W / 2, -more);
	M.solid("roof_flat").face({ pt(a.x, a.y, z + TOP), pt(b.x, b.y, z + TOP), pt(c.x, c.y, z + TOP), pt(d.x, d.y, z + TOP) }, pt(0, 0, 1), M.f);
	M.solid(DEEP).face({ pt(a.x, a.y, z - GIRDER + 0.5), pt(b.x, b.y, z - GIRDER + 0.5), pt(c.x, c.y, z - GIRDER + 0.5), pt(d.x, d.y, z - GIRDER + 0.5) }, pt(0, 0, -1), M.f);
	const Kit K{ M.g.ms, "signage", M.f };
	const int ribs = std::max(3, int(far / 3.2));
	for (int k = 1; k < ribs; k++) { const Pt p = w.at(0, far * k / ribs); K.rod(COPPER, pt(p.x + w.t.x * W / 2, p.y + w.t.y * W / 2, z - GIRDER + 0.3), pt(p.x - w.t.x * W / 2, p.y - w.t.y * W / 2, z - GIRDER + 0.3), 0.4); }
	for (int e : { -1, 1 }) { const Pt p = w.at(e * W / 6, 0), q = w.at(e * W / 6, far); K.rod(COPPER, pt(p.x, p.y, z - GIRDER + 0.32), pt(q.x, q.y, z - GIRDER + 0.32), 0.3); }
}

// Open: a slim deck with a balustrade and lamps, hung from two chains that come out of the walls.
void chain_bridge(const Mason &M, const Front &w, double far, double more, double W, double z) {
	const Kit K{ M.g.ms, "signage", M.f }, S{ M.g.ms, "building", M.f };
	const Pt c = w.at(0, far / 2);
	const double L = far + 2 * more, H = jmin(HALL - 1.5, jmax(4.5, far * 0.16));
	S.box(STONE, c.x, c.y, w.n, L, W, z - 1.0, z); K.box(TRIM, c.x, c.y, w.n, L, W + 0.5, z - 0.35, z - 0.05);
	M.solid(DEEP).face({ up(w.at(W / 2, -more), z - 1), up(w.at(W / 2, far + more), z - 1), up(w.at(-W / 2, far + more), z - 1), up(w.at(-W / 2, -more), z - 1) }, pt(0, 0, -1), M.f);
	const int n = std::max(8, int(mround(far / 2.6)) / 2 * 2);
	for (int e : { -1, 1 }) {
		const double x = e * (W / 2 - 0.05);
		auto cable = [&](int k) { const double u = 2.0 * k / n - 1; return up(w.at(x, far * k / n), z + 1.7 + H * u * u); };
		for (int k = 0; k < n; k++) {
			K.rod(TRIM, cable(k), cable(k + 1), 0.3, 6);
			const Pt a = w.at(x, far * k / n), b = w.at(x, far * (k + 1) / n);
			K.rod(STONE, up(a, z + 1.05), up(b, z + 1.05), 0.24); K.rod(STONE, up(a, z + 0.25), up(b, z + 0.25), 0.2);
			for (double q : { 0.25, 0.5, 0.75 }) { const Pt p = w.at(x, far * (k + q) / n); K.rod(STONE, up(p, z + 0.25), up(p, z + 1), 0.14); }
			if (!k) continue;
			K.rod(TRIM, up(a, z), cable(k), 0.1, 3);
			if (k % 2 == 0) { K.box(STONE, a.x, a.y, w.n, 0.4, 0.4, z, z + 1.3); if (k % 4 == 0) { K.tube(LIT, a.x, a.y, 0.2, 0.26, z + 1.3, z + 1.8, false, 6); K.tube(TRIM, a.x, a.y, 0.34, 0.05, z + 1.8, z + 2.1, true, 6); } }
		}
		// Where the chains come from: a pier on each wall, with a pin.
		for (double at : { 0.0, far }) { const Pt p = w.at(x, at + (at > 0 ? -0.3 : 0.3)); K.box(STONE, p.x, p.y, w.n, 1.1, 1.0, z - 2.6, z + H + 2.1); K.box(TRIM, p.x, p.y, w.n, 1.3, 1.2, z + H + 2.1, z + H + 2.5); K.tube(TRIM, p.x, p.y, 0.4, 0.04, z + H + 2.5, z + H + 4.3, true, 4); }
	}
}
// What a bridge can lean on: a house up to its eaves, or one step of a tower.
struct Mass { Pts ring; double z0, z1; const Footprint *fp; Bounds box; };

} // namespace

// Bridges between tall houses, high above the street.
void emit_bridges(Gen &g, const HeightFn &ground_at) {
	const double rim = g.o.half - 6;
	const std::vector<Block> blocks = blocks_of(g);
	std::deque<Mass> masses;
	std::unordered_map<const Footprint *, const DecoPlan *> plans;
	for (const DecoPlan &P : g.deco) if (P.f >= 0) plans[P.fp] = &P;
	for (const Block &b : blocks) {
		const double g0 = ground_at((*b.outer)[0].x, (*b.outer)[0].y);
		masses.push_back({ *b.outer, g0, b.top, b.fp, bounds(*b.outer) });
		if (const auto it = plans.find(b.fp); it != plans.end()) for (const DecoPlan::Step &s : it->second->steps) { const double rise = it->second->top - it->second->block; masses.push_back({ s.ring, s.z0 + rise, s.z1 + rise, b.fp, bounds(s.ring) }); }
	}
	Buckets<const Mass *> near(20);
	for (const Mass &m : masses) near.add(m.box, &m);
	auto in = [&](const Pt &p, double lo, double hi) {
		for (const Mass *m : near.at(p.x, p.y)) if (m->z0 < hi && m->z1 > lo && inside_ring(p, m->ring)) return true;
		return false;
	};
	SegmentGrid<char> roads(30);
	for (const Edge &e : g.net.road.edges) if (!e.prof.tunnel) for (size_t i = 0; i + 1 < e.pts.size(); i++) roads.insert(e.pts[i], e.pts[i + 1], 0);
	auto side = [](const Pt &a, const Pt &b, const Pt &p) { return (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x); };
	struct Plan { const Footprint *a, *b; V2 n; Pt at; double W, far, more, street, z, rank; bool chains; };       // from `at` along n; `more`: how far it goes into the walls
	std::vector<Plan> plan;
	auto never = [](const Footprint *f) { return (*f->tags)["building"].in({ "church", "cathedral", "chapel", "mosque", "synagogue", "temple", "roof", "garage", "garages", "shed" }); };
	struct Wall { const Mass *m; Front w; double id, g0; };
	std::vector<Wall> walls;
	SegmentGrid<int> places(40);
	for (const Mass &m : masses) {
		const double g0 = ground_at(m.ring[0].x, m.ring[0].y);
		if (m.z1 - g0 < CLEAR + HALL + 3 || never(m.fp)) continue;
		int i = 0;
		for (const Front &w : fronts(m.ring)) {
			if (w.L < 6.5) { i++; continue; }
			const Pt p = w.at(w.L / 2);
			places.insert(p, p, int(walls.size()));
			walls.push_back({ &m, w, double(m.fp->osm.id) * 29 + double(i++) * 37 + m.z0, g0 });
		}
	}
	// From wall to wall where they are closest to facing each other: what is lower in between lies below the bridge.
	auto opposite = [](const Front &w, const Pt &p) { return w.at(jmin(jmax((p.x - w.a.x) * w.t.x + (p.y - w.a.y) * w.t.y, 3.2), w.L - 3.2)); };
	for (size_t i = 0; i < walls.size(); i++) {
		const Wall &A = walls[i];
		for (auto *it : places.query(A.w.at(A.w.L / 2), REACH + 30)) {
			const Wall &B = walls[size_t(it->data)];
			const Pt b = opposite(B.w, A.w.at(A.w.L / 2)), a = opposite(A.w, b);
			const double d = jhypot(b.x - a.x, b.y - a.y);
			if (size_t(it->data) <= i || A.m->fp == B.m->fp || d < 9 || d > REACH) continue;
			const V2 u{ (b.x - a.x) / d, (b.y - a.y) / d };
			const double ca = u.x * A.w.n.x + u.y * A.w.n.y, cb = -(u.x * B.w.n.x + u.y * B.w.n.y), least = jmin(ca, cb), k = A.id + B.id;
			if (least < 0.78 || dice(k + 1) >= g.o.bridges) continue;
			Plan P{ A.m->fp, B.m->fp, u, a, jmin(6.5, 0.7 * jmin(A.w.L, B.w.L)), d };
			P.more = 1 + std::sqrt(1 - jmin(1, least * least)) / least * P.W / 2;
			bool over = jmin(A.m->z1, B.m->z1) - A.g0 > 42;       // towers also across lower roofs
			for (auto *e : over ? std::vector<SegmentGrid<char>::Item *>() : roads.query((a.x + b.x) / 2, (a.y + b.y) / 2, d / 2 + 2)) over = over || (side(a, b, e->a) * side(a, b, e->b) < 0 && side(e->a, e->b, a) * side(e->a, e->b, b) < 0);
			if (!over) continue;
			const Front w{ a, b, { -u.y, u.x }, u, 1 };
			P.street = -INF;
			for (double s = 1; s < d; s += 2) P.street = jmax(P.street, ground_at(w.at(0, s).x, w.at(0, s).y));
			const double low = jmax(jmax(A.m->z0, B.m->z0) + 0.6, P.street + CLEAR), lo = low + FOOT, hi = jmin(jmin(A.m->z1, B.m->z1), 120 + P.street) - HALL - 1.5;
			if (hi < lo) continue;
			P.z = lo + (hi - lo) * (0.4 + 0.6 * dice(k + 2));
			bool ok = true;
			for (double e : { -0.5, 0.0, 0.5 }) {
				if (!inside_ring(w.at(e * P.W, d + P.more), B.m->ring) || !inside_ring(w.at(e * P.W, -P.more), A.m->ring)) ok = false;
				for (double s = P.more; s < d - P.more && ok; s += 1) { const Pt p = w.at(e * P.W, s); if (std::fabs(p.x) > rim || std::fabs(p.y) > rim || in(p, P.z - FOOT, P.z + HALL + 1)) ok = false; }
			}
			P.chains = dice(k + 4) < 0.45;
			P.rank = (P.z - P.street) * (0.7 + 0.6 * dice(k + 3));
			if (ok) plan.push_back(P);
		}
	}
	// The high ones first, and each needs air around it.
	std::stable_sort(plan.begin(), plan.end(), [](const Plan &a, const Plan &b) { return a.rank > b.rank; });
	std::vector<const Plan *> built;
	std::unordered_map<const Footprint *, int> count;
	for (const Plan &P : plan) {
		auto mid = [](const Plan &q) { return pt(q.at.x + q.n.x * q.far / 2, q.at.y + q.n.y * q.far / 2); };
		bool ok = count[P.a] < 2 && count[P.b] < 2;
		for (const Plan *q : built) { const Pt a = mid(P), b = mid(*q); const double d = jhypot(a.x - b.x, a.y - b.y); ok = ok && (d > 70 || (std::fabs(P.z - q->z) > 22 && (d > 30 || std::fabs(P.n.x * q->n.x + P.n.y * q->n.y) > 0.9)) || (d > 45 && P.z - P.street > 35)); }
		if (!ok) continue;
		built.push_back(&P); count[P.a]++; count[P.b]++;

		const double id = double(P.a->osm.id) * 41 + P.at.x;
		const int f = g.feat("building", "roof", P.a->osm);
		g.features[f].has_under = true; g.features[f].under = js_number(to_fixed(P.z - 2, 2));
		if (P.chains) chain_bridge({ g, f }, { P.at, {}, { -P.n.y, P.n.x }, P.n, 1 }, P.far, P.more, P.W, P.z);
		else hall_bridge({ g, f }, { P.at, {}, { -P.n.y, P.n.x }, P.n, 1 }, P.far, P.more, P.W, P.z, id);
	}
}

// From what the road bridges of the map are made there: two arches as ribs with hangers, tied above the traffic where
// it is high enough, posts on the parapets, pillars at the four corners and, on the large ones, guardians beside them.
void deck_bridge(Gen &g, const Pts &a, const Pts &b, int f, bool arched) {
	const Mason M{ g, f };
	const Kit K{ g.ms, "signage", f };
	const int last = int(a.size()) - 1;
	const Cum cum = cumulative(a);
	const double L = cum.back(), W = dist(a[size_t(last / 2)], b[size_t(last / 2)]);
	auto outside = [&](const Pt &p, const Pt &q, double d, double h) { const V2 o = norm(p.x - q.x, p.y - q.y); return pt(p.x + o.x * d, p.y + o.y * d, h); };
	for (int k = 0; k <= last; k++) if (k % 2 == 0) for (bool left : { true, false }) { const Pt p = left ? outside(a[k], b[k], 0, 0) : outside(b[k], a[k], 0, 0), &q = a[size_t(std::min(k, last - 1))], &r = a[size_t(std::min(k, last - 1)) + 1]; const V2 t = norm(r.x - q.x, r.y - q.y); const double h = (left ? a : b)[k].h; K.box(STONE, p.x, p.y, t, 0.55, 0.62, h - 0.9, h + 1.25); K.box(TRIM, p.x, p.y, t, 0.7, 0.76, h + 1.25, h + 1.37); }
	const double high = std::clamp(W * 0.75, 6.5, 13.0), wide = high * 0.15;
	for (bool start : { true, false }) for (bool left : { true, false }) {
		const int i = start ? 0 : last;
		const Pt &p = left ? a[i] : b[i], &q = left ? b[i] : a[i], &m = a[size_t(start ? 1 : last - 1)];
		const V2 out = norm(a[i].x - m.x, a[i].y - m.y);
		const Pt c = outside(p, q, wide * 0.75 + 0.35, 0);
		pylon(M, c, out, p.h - 0.4, wide, high);
		if (arched && W > 11) { const Pt e = pt(c.x - out.x * wide * 2.2, c.y - out.y * wide * 2.2); K.box(STONE, e.x, e.y, out, wide * 1.7, wide * 1.3, p.h - 1.4, p.h + 1.5); K.box(TRIM, e.x, e.y, out, wide * 1.85, wide * 1.45, p.h + 1.5, p.h + 1.7); figure(M, e, out, p.h + 1.7, high * 0.5); }
	}
	if (!arched) return;
	const double skip = W > 11 ? wide * 3.6 : wide * 1.4, room = L - 2 * skip;
	const int spans = std::max(1, int(mround(room / 70)));
	const double S = room / spans, H = std::clamp(S * 0.24, 7.5, 15.0);
	const Cum cb = cumulative(b);
	auto on = [&](bool left, double s) {           // the same place on both edges, a little outside
		const PtS p = point_at(a, cum, s);
		const double u = (s - cum[size_t(p.seg)]) / jmax(1e-6, cum[size_t(p.seg) + 1] - cum[size_t(p.seg)]);
		const Pt q = interp(b[size_t(p.seg)], b[size_t(p.seg) + 1], u);
		return left ? outside(p, q, 0.45, p.h) : outside(q, p, 0.45, q.h);
	};
	for (int i = 0; i < spans; i++) {
		const double s0 = skip + i * S;
		const int n = std::max(10, int(S / 3.4) / 2 * 2);
		auto rise = [&](double u) { return H * (1 - sq(2 * u - 1)); };
		Pt old[2];
		bool tied = false;
		for (int k = 0; k <= n; k++) {
			const double u = double(k) / n, y = rise(u);
			Pt here[2] = { on(true, s0 + u * S), on(false, s0 + u * S) };
			for (int e : { 0, 1 }) {
				const Pt p = here[e], o = outside(p, here[1 - e], 0.5, 0), q = outside(p, here[1 - e], -0.5, 0);
				if (k) {                           // one piece of the rib: thick at its feet
					const double v = double(k - 1) / n, th0 = 0.9 + 1.1 * sq(2 * v - 1), th1 = 0.9 + 1.1 * sq(2 * u - 1), y0 = rise(v) - 0.6, y1 = y - 0.6;
					const Pt o0 = outside(old[e], old[1 - e], 0.5, 0), q0 = outside(old[e], old[1 - e], -0.5, 0);
					const V2 d{ o.x - q.x, o.y - q.y }, t = norm(p.x - old[e].x, p.y - old[e].y);
					const double h0 = old[e].h, h1 = p.h, sl = (y1 - y0) / jmax(0.1, dist(p, old[e]));
					MeshBuf &m = M.relief(STONE);
					m.face({ up(o0, h0 + y0), up(o, h1 + y1), up(o, h1 + y1 + th1), up(o0, h0 + y0 + th0) }, pt(d.x, d.y, 0), f);
					m.face({ up(q0, h0 + y0), up(q, h1 + y1), up(q, h1 + y1 + th1), up(q0, h0 + y0 + th0) }, pt(-d.x, -d.y, 0), f);
					M.relief(TRIM).face({ up(o0, h0 + y0 + th0), up(o, h1 + y1 + th1), up(q, h1 + y1 + th1), up(q0, h0 + y0 + th0) }, pt(-t.x * sl, -t.y * sl, 1), f);
					m.face({ up(o0, h0 + y0), up(o, h1 + y1), up(q, h1 + y1), up(q0, h0 + y0) }, pt(t.x * sl, t.y * sl, -1), f);
					// A joint line across it, like the edge of a block.
					M.relief(DEEP).face({ up(outside(p, here[1 - e], 0.52, 0), h1 + y1 + 0.1), up(outside(pt(p.x - t.x * 0.12, p.y - t.y * 0.12), pt(here[1 - e].x - t.x * 0.12, here[1 - e].y - t.y * 0.12), 0.52, 0), h1 + y1 + 0.1), up(outside(pt(p.x - t.x * 0.12, p.y - t.y * 0.12), pt(here[1 - e].x - t.x * 0.12, here[1 - e].y - t.y * 0.12), 0.52, 0), h1 + y1 + th1 - 0.1), up(outside(p, here[1 - e], 0.52, 0), h1 + y1 + th1 - 0.1) }, pt(d.x, d.y, 0), f);
				}
				if (k && k < n && y > 2.2) K.box(STONE, p.x, p.y, norm(p.x - here[1 - e].x, p.y - here[1 - e].y), 0.45, 0.36, p.h - 0.3, p.h + y - 0.5);
			}
			const bool tie = y > 6.9 && W < 34;
			if (tie) {
				const double za = here[0].h + y, zb = here[1].h + y;
				const bool gate = !tied || (k < n && rise(double(k + 1) / n) <= 6.9);
				if (gate || k % 2 == 0) K.rod(STONE, up(here[0], za - here[0].h), up(here[1], zb - here[1].h), gate ? 1.0 : 0.55);
				if (gate) {                        // a shield with half a sun in the middle of the first and the last tie
					const V2 along = norm(here[1].x - here[0].x, here[1].y - here[0].y);
					const Pt mid = pt((here[0].x + here[1].x) / 2, (here[0].y + here[1].y) / 2);
					for (int e : { -1, 1 }) { const V2 t{ along.x * e, along.y * e }; const Front v{ pt(mid.x - t.x * 2, mid.y - t.y * 2), {}, t, { t.y, -t.x }, 4 }; M.fan(v, 2, (za + zb) / 2 - 0.5, 1.5, 9, 0.55, false); }
				}
				if (tied) { const double zo = rise(double(k - 1) / n); K.rod(STONE, up(old[k % 2], zo), up(here[1 - k % 2], y), 0.4); K.rod(STONE, up(old[1 - k % 2], zo), up(here[k % 2], y), 0.4); }
			}
			tied = tie;
			old[0] = here[0]; old[1] = here[1];
		}
	}
}
} // namespace osmcore::gen::dark
