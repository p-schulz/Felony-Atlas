// Multi-storey car parks one can drive up (option sites): the lane climbs along the inside of the
// outer walls, open to the sky, and ends on the top deck. The storeys below are only to look at.
#include "../traffic/traffic_sim.h"
#include "kit.h"

namespace osmcore::gen {
namespace {
const double FLOOR_H = 2.9, GRADE = 0.135, RAIL = 0.95;
struct Box2 { V2 u, v; double cx, cy, A, B; };
Box2 box_of(const Pts &ring) {
	Box2 o{};
	double area = INF;
	for (size_t i = 0; i < ring.size(); i++) {
		const Pt &a = ring[i], &b = ring[(i + 1) % ring.size()];
		const double l = jhypot(b.x - a.x, b.y - a.y);
		if (l < 1) continue;
		const V2 u{ (b.x - a.x) / l, (b.y - a.y) / l };
		Bounds q;
		for (const Pt &p : ring) q.add(p.x * u.x + p.y * u.y, -p.x * u.y + p.y * u.x);
		const double L = q.x1 - q.x0, W = q.y1 - q.y0, cu = (q.x0 + q.x1) / 2, cv = (q.y0 + q.y1) / 2;
		if (L * W >= area) continue;
		area = L * W;
		o = { u, { -u.y, u.x }, cu * u.x - cv * u.y, cu * u.y + cv * u.x, L / 2, W / 2 };
	}
	if (o.A < o.B) { std::swap(o.A, o.B); const V2 t = o.u; o.u = o.v; o.v = { -t.x, -t.y }; }
	return o;
}
} // namespace

// From the outline to a place to drive: false if it is too small, too crooked or out of reach of a road.
bool plan_car_park(const Gen &g, const Footprint &fp, const HeightFn &ground, CarPark &c) {
	const Tags &t = *fp.tags;
	if (fp.part || !fp.holes.empty() || fp.outer.size() < 4) return false;
	if (t["building"] != "parking" && !(t["amenity"] == "parking" && t["parking"].contains("multi-storey"))) return false;
	const Box2 b = box_of(fp.outer);
	if (b.B < 8 || b.A < 13 || std::fabs(polygon_area(fp.outer)) < 0.86 * 4 * b.A * b.B) return false;
	c.w = std::clamp((2 * b.B - 6) / 2, 5.0, 6.0);
	double best = 26;
	for (int k = 0; k < 8; k++) {
		const double s = k & 1 ? 1 : -1, r = k & 2 ? 1 : -1;
		const bool side = k & 4;
		const V2 e1 = side ? V2{ b.v.x * s, b.v.y * s } : V2{ b.u.x * s, b.u.y * s }, e2 = side ? V2{ b.u.x * r, b.u.y * r } : V2{ b.v.x * r, b.v.y * r };
		const double L1 = 2 * (side ? b.B : b.A), L2 = 2 * (side ? b.A : b.B);
		const Pt o = pt(b.cx - e1.x * L1 / 2 - e2.x * L2 / 2, b.cy - e1.y * L1 / 2 - e2.y * L2 / 2);
		const Pt p = pt(o.x + e2.x * c.w / 2 - e1.x * 4, o.y + e2.y * c.w / 2 - e1.y * 4);
		if (std::fabs(p.x) > g.net.half - 4 || std::fabs(p.y) > g.net.half - 4) continue;
		bool shut = false;
		for (const Footprint &q : g.net.footprints) if (&q != &fp && (inside_ring(p, q.outer) || inside_ring(pt(p.x + e1.x * 3, p.y + e1.y * 3), q.outer))) { shut = true; break; }
		if (shut) continue;
		double d = INF;
		for (const Edge &e : g.net.road.edges) if (!e.prof.tunnel) for (size_t i = 0; i + 1 < e.pts.size(); i++) { const Near n = closest_on_segment(p, e.pts[i], e.pts[i + 1]); d = jmin(d, jhypot(n.x - p.x, n.y - p.y)); }
		d += side ? 5 : 0;
		if (d < best) { best = d; c.o = o; c.e1 = e1; c.e2 = e2; c.L1 = L1; c.L2 = L2; }
	}
	if (best >= 26) return false;
	const Pt in = pt(c.o.x + c.e2.x * c.w / 2, c.o.y + c.e2.y * c.w / 2);
	c.z0 = ground(in.x, in.y) + 0.03;
	c.lo = INF;
	for (const Pt &q : fp.outer) c.lo = jmin(c.lo, ground(q.x, q.y));
	const double lv = parse_float(t["building:levels"].or_(t["parking:levels"])), ht = parse_float(t["height"]);
	int n = lv > 0 ? int(lv) : ht > 0 ? int(mround(ht / FLOOR_H)) : 3;
	const double way = 2 * (c.L1 - 2 * c.w) + 2 * (c.L2 - 2 * c.w) - 5;
	n = std::min(std::clamp(n, 1, 6), int(way * GRADE / FLOOR_H));
	if (n < 1) return false;
	c.H = c.z0 + n * FLOOR_H;
	return true;
}

void emit_car_park(Gen &g, const Footprint &fp, const CarPark &c) {
	const int f = g.feat("building", "parking", fp.osm);
	const Kit k{ g.ms, "building", f }, r{ g.ms, "pole", f };
	const double w = c.w, id = double(fp.osm.id);
	auto at = [&](double a, double b, double z) { return pt(c.o.x + c.e1.x * a + c.e2.x * b, c.o.y + c.e1.y * a + c.e2.y * b, z); };
	auto flat = [&](const char *mat, double a0, double b0, double a1, double b1, double z0, double z1, bool along_a) {      // z0 at the first edge, z1 at the last
		Pts q = along_a ? Pts{ at(a0, b0, z0), at(a1, b0, z1), at(a1, b1, z1), at(a0, b1, z0) } : Pts{ at(a0, b0, z0), at(a1, b0, z0), at(a1, b1, z1), at(a0, b1, z1) };
		std::vector<Span> uv;
		for (const Pt &p : q) uv.push_back({ p.x, p.y });
		if (!(polygon_area(q) >= 0)) { std::reverse(q.begin(), q.end()); std::reverse(uv.begin(), uv.end()); }
		k.m(mat).face(q, pt(0, 0, 1), f, &uv);
	};
	auto bar = [&](const Pt &a, const Pt &b, double h) { Barrier l; for (const Pt &p : { a, b }) { l.pts.push_back(float(p.x)); l.pts.push_back(float(p.y)); } l.w = 0.3; l.h = h; g.out.lines.push_back(std::move(l)); };
	// A wall from a to b that people look at from side n; its top runs from z0 to z1. Openings where a storey fits.
	auto wall = [&](const Pt &a, const Pt &b, V2 n, double z0, double z1, double foot, double sill, bool rail) {
		const double L = jhypot(b.x - a.x, b.y - a.y);
		if (L < 0.05) return;
		const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L };
		const double up = rail ? RAIL : 0;
		const std::vector<Span> uv{ { 0, foot }, { L, foot }, { L, z1 + up }, { 0, z0 + up } };
		const Pt no = pt(n.x, n.y, 0);
		k.m("concrete").face({ at_h(a, foot), at_h(b, foot), at_h(b, z1 + up), at_h(a, z0 + up) }, no, f, &uv);
		if (rail) {
			// The parapet from inside, and its top.
			auto in = [&](const Pt &p, double z) { return pt(p.x - n.x * 0.22, p.y - n.y * 0.22, z); };
			r.m("concrete").face({ in(a, z0), in(b, z1), in(b, z1 + up), in(a, z0 + up) }, pt(-n.x, -n.y, 0), f);
			r.m("concrete").face({ at_h(a, z0 + up), at_h(b, z1 + up), in(b, z1 + up), in(a, z0 + up) }, pt(0, 0, 1), f);
			r.rod("steel_light", pt(a.x - n.x * 0.11, a.y - n.y * 0.11, z0 + up + 0.14), pt(b.x - n.x * 0.11, b.y - n.y * 0.11, z1 + up + 0.14), 0.07);
		}
		if (L < 2) return;
		for (double z = c.z0; z + FLOOR_H - 0.3 < jmin(z0, z1) + 0.05; z += FLOOR_H) {
			if (z + 1.0 < sill) continue;
			const Pt p = pt(a.x + t.x * 0.3, a.y + t.y * 0.3), q = pt(b.x - t.x * 0.3, b.y - t.y * 0.3);
			// sheet() faces to the right of its line.
			const bool right = t.y * n.x - t.x * n.y > 0;
			k.sheet("steel", right ? p : q, right ? q : p, 0.03, z + 1.0, z + FLOOR_H - 0.42);
			if (hash2(id + z * 7, p.x + p.y) < 0.75) k.sheet("glass_lit", right ? pt(p.x + t.x * L * 0.3, p.y + t.y * L * 0.3) : pt(q.x - t.x * L * 0.3, q.y - t.y * L * 0.3), right ? pt(p.x + t.x * L * 0.55, p.y + t.y * L * 0.55) : pt(q.x - t.x * L * 0.55, q.y - t.y * L * 0.55), 0.05, z + FLOOR_H - 0.62, z + FLOOR_H - 0.54);
		}
	};
	const V2 e1 = c.e1, e2 = c.e2, m1{ -e1.x, -e1.y }, m2{ -e2.x, -e2.y };
	// The four legs: outer line from .. to, inner line, which way is out.
	struct Leg { double a0, b0, a1, b1, ia0, ib0, ia1, ib1; V2 out; bool along; double len; };
	const double L1 = c.L1, L2 = c.L2;
	const Leg legs[4] = {
		{ w, 0, L1 - w, 0, w, w, L1 - w, w, m2, true, L1 - 2 * w }, { L1, w, L1, L2 - w, L1 - w, w, L1 - w, L2 - w, e1, false, L2 - 2 * w },
		{ L1 - w, L2, w, L2, L1 - w, L2 - w, w, L2 - w, e2, true, L1 - 2 * w }, { 0, L2 - w, 0, w, w, L2 - w, w, w, m1, false, L2 - 2 * w },
	};
	double z = c.z0;
	flat("concrete", 0, 0, w, w, z, z, true);
	flat("concrete", w, w, L1 - w, L2 - w, c.H, c.H, true);
	auto edge = [&](const Pt &a, const Pt &b, V2 n, double z0, double z1, double sill) { wall(a, b, n, z0, z1, c.lo - 0.3, sill, true); bar(a, b, jmax(z0, z1) - c.lo + RAIL); };
	// The corner of the way in: closed towards leg 1's outside; the deck ends above it.
	edge(at(0, 0, 0), at(w, 0, 0), m2, z, z, INF);
	for (int i = 0; i < 4; i++) {
		const Leg &q = legs[i];
		auto on = [&](double s, bool inner) { const double t = s / q.len; return inner ? at(q.ia0 + (q.ia1 - q.ia0) * t, q.ib0 + (q.ib1 - q.ib0) * t, 0) : at(q.a0 + (q.a1 - q.a0) * t, q.b0 + (q.b1 - q.b0) * t, 0); };
		const double climb = jmin(q.len, jmax(0.0, c.H - z) / GRADE);
		std::vector<double> cut{ 0 };
		const int n = climb > 0.1 ? std::max(1, int(mround(climb / 5))) : 0, m = q.len - climb > 0.1 ? std::max(1, int(mround((q.len - climb) / 5))) : 0;
		for (int j = 1; j <= n; j++) cut.push_back(climb * j / n);
		for (int j = 1; j <= m; j++) cut.push_back(climb + (q.len - climb) * j / m);
		for (size_t j = 0; j + 1 < cut.size(); j++) {
			const double s0 = cut[j], s1 = cut[j + 1], z0 = jmin(c.H, z + s0 * GRADE), z1 = jmin(c.H, z + s1 * GRADE);
			const Pt o0 = on(s0, false), o1 = on(s1, false), i0 = on(s0, true), i1 = on(s1, true);
			Pts p{ at_h(o0, z0), at_h(o1, z1), at_h(i1, z1), at_h(i0, z0) };
			if (!(polygon_area(p) >= 0)) std::reverse(p.begin(), p.end());
			std::vector<Span> uv;
			for (const Pt &v : p) uv.push_back({ v.x, v.y });
			k.m("concrete").face(p, pt(0, 0, 1), f, &uv);
			edge(o0, o1, q.out, z0, z1, -INF);
			if (z1 < c.H - 0.05) {
				const bool rail = z1 < c.H - 0.75;
				wall(i0, i1, q.out, c.H, c.H, z0 - 0.1, z1 + 0.1, rail);
				if (rail) bar(i0, i1, c.H - c.lo + RAIL);
			}
			// Arrows, and a kerb line on both sides.
			if (j % 2 == 0 && s1 - s0 > 2.5) {
				const double t = (s0 + s1) / 2, zz = (z0 + z1) / 2 + 0.03;
				const Pt a = on(t - 1.1, false), b = on(t + 1.1, false);
				const double l = jhypot(b.x - a.x, b.y - a.y), off = -w / 2, dz = z1 > z0 ? GRADE * 1.1 : 0;
				const V2 d{ (b.x - a.x) / l, (b.y - a.y) / l }, sd{ q.out.x, q.out.y };
				auto M = [&](double x, double y) { return pt((a.x + b.x) / 2 + d.x * x + sd.x * (off + y), (a.y + b.y) / 2 + d.y * x + sd.y * (off + y), zz + dz * x / 1.1); };
				Pts shaft{ M(-1.1, -0.09), M(0.4, -0.09), M(0.4, 0.09), M(-1.1, 0.09) }, tip{ M(0.4, -0.36), M(1.2, 0), M(0.4, 0.36) };
				for (Pts *h : { &shaft, &tip }) { if (!(polygon_area(*h) >= 0)) std::reverse(h->begin(), h->end()); g.ms.get("marking", "marking_white").face(*h, pt(0, 0, 1), f); }
			}
		}
		z = jmin(c.H, z + q.len * GRADE);
		if (i == 3) break;
		// The corner after it, level; two outer sides.
		const double ca = i == 2 ? 0 : L1 - w, cb = i == 0 ? 0 : L2 - w;
		flat("concrete", ca, cb, ca + w, cb + w, z, z, true);
		if (i == 0) { edge(at(L1 - w, 0, 0), at(L1, 0, 0), m2, z, z, -INF); edge(at(L1, 0, 0), at(L1, w, 0), e1, z, z, -INF); }
		if (i == 1) { edge(at(L1, L2 - w, 0), at(L1, L2, 0), e1, z, z, -INF); edge(at(L1, L2, 0), at(L1 - w, L2, 0), e2, z, z, -INF); }
		if (i == 2) { edge(at(w, L2, 0), at(0, L2, 0), e2, z, z, -INF); edge(at(0, L2, 0), at(0, L2 - w, 0), m1, z, z, -INF); }
	}
	// Leg 4 ends above the way in.
	edge(at(0, w, 0), at(w, w, 0), m2, z, z, INF);
	// The way in: a frame with a blue P, asphalt in front of it.
	for (double b : { 0.0, w }) { const Pt p = at(-0.1, b, 0); r.box("paint_yellow", p.x, p.y, e1, 0.3, 0.3, c.lo - 0.2, c.z0 + 3.0); }
	r.rod("paint_yellow", at(-0.1, 0, c.z0 + 3.0), at(-0.1, w, c.z0 + 3.0), 0.3);
	const V2 left = -e1.x * e2.y + e1.y * e2.x > 0 ? V2{ -e2.x, -e2.y } : e2;       // towards the reader's right hand
	const Pt s = at(-0.16, w / 2, c.z0 + 3.2);
	r.box("paint_blue", s.x + e1.x * 0.12, s.y + e1.y * 0.12, e1, 0.14, 1.5, s.h, s.h + 1.5);
	auto on = [&](double a, double b) { return pt(s.x + left.x * a, s.y + left.y * a, s.h + b); };
	for (const auto &[a0, b0, a1, b1] : { std::array<double, 4>{ -0.3, 0.2, -0.3, 1.3 }, { -0.36, 1.23, 0.22, 1.23 }, { -0.3, 0.72, 0.22, 0.72 }, { 0.26, 0.74, 0.26, 1.21 } }) r.rod("paint_white", on(a0, b0), on(a1, b1), 0.15);
	// Bays on the deck, about half of them taken.
	const bool turn = L2 > L1;                  // rows run along the longer side
	const double wide = jmin(L1, L2) - 2 * w, long_ = jmax(L1, L2) - 2 * w, mid = jmin(L1, L2) / 2;
	const V2 e3 = turn ? e1 : e2;
	auto on2 = [&](double a, double b) { return turn ? at(b, a, c.H) : at(a, b, c.H); };
	Stream R(id, 11);
	auto row = [&](double b0, int face) {
		const int n = int((long_ - 11) / 2.6);
		for (int j = 0; j <= n; j++) {
			const double a = w + 5.5 + (long_ - 11 - n * 2.6) / 2 + j * 2.6;
			const Pt p = on2(a, b0 + 2.4);
			rect(g.ms.get("marking", "marking_white"), p.x, p.y, e3, 4.8, 0.12, c.H + 0.03, f);
			if (j == n) break;
			const double roll = R(), len = R();
			const int col = R.below(10);
			if (roll > 0.55) continue;
			const VehicleType &T = VEHICLE_TYPES[0];
			const Pt q = on2(a + 1.3, b0 + 2.4);
			g.out.parked.push_back({ q.x, q.y, c.H, fd::atan2(e3.y * face, e3.x * face), false, jmin(4.6, T.L0 + (T.L1 - T.L0) * len), T.W, T.H, CAR_COLOURS[col] });
		}
	};
	if (long_ > 16 && wide > 21) { row(mid - 4.8, 1); row(mid, -1); }
	else if (long_ > 16 && wide > 10) row(w + 0.5, 1);
}
} // namespace osmcore::gen
