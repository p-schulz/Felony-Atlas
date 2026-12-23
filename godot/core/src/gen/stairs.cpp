// Exterior steel stairs to flat roofs, and links between neighbouring roofs (stairs.js).
#include "gen.h"

namespace osmcore::gen {
namespace {
const double RISE = 0.2, TAN = 0.8, W = 1.3, GAP = 0.35, LAND = 1.4, OFF = GAP + W / 2;
const double WELL = 1.5, OFF2 = OFF + W + WELL;     // flights side by side: apart by more than a cell of the walking grid is wide
const double BEYOND = 5;                            // m a flight may reach past the end of its wall
V2 sub(const Pt &a, const Pt &b) { return { a.x - b.x, a.y - b.y }; }
Pt add(const Pt &a, V2 b, double k = 1) { return pt(a.x + b.x * k, a.y + b.y * k); }
double len(V2 v) { return jhypot(v.x, v.y); }
V2 unit(V2 v) { double l = len(v); if (l == 0) l = 1; return { v.x / l, v.y / l }; }
double dot(V2 a, V2 b) { return a.x * b.x + a.y * b.y; }
struct Strip { Pt p0, p1; };
Strip strip(const Wall &e, double s0, double s1, double off = OFF) { return { add(add(e.a, e.u, s0), e.n, off), add(add(e.a, e.u, s1), e.n, off) }; }
} // namespace

bool inside_ring(const Pt &p, const Pts &r) {
	bool c = false;
	for (size_t i = 0, j = r.size() - 1; i < r.size(); j = i++) {
		const Pt &a = r[i], &b = r[j];
		if ((a.y > p.y) != (b.y > p.y) && p.x < ((b.x - a.x) * (p.y - a.y)) / (b.y - a.y) + a.x) c = !c;
	}
	return c;
}

bool plan_stairs(const Pts &outer, double top, double parapet, const StairAsk &ask, StairPlan &out) {
	const int n = int(outer.size());
	Pt c;
	for (const Pt &q : outer) { c.x += q.x / n; c.y += q.y / n; }
	V2 road, away;
	const bool has_road = ask.road_near(c.x, c.y, road);
	if (has_road) away = unit({ c.x - road.x, c.y - road.y });
	const double H = top + parapet + 0.02;
	// Walls with their outward normal and how much they face away from the street.
	std::vector<Wall> E(n);
	std::vector<const Wall *> order;
	for (int i = 0; i < n; i++) {
		const Pt &a = outer[i], &b = outer[(i + 1) % n];
		const V2 d = sub(b, a);
		const double L = len(d);
		if (L < 2) continue;
		const V2 u = unit(d), nn{ u.y, -u.x };
		E[i] = { i, a, b, u, nn, L, has_road ? nn.x * away.x + nn.y * away.y : 0 };
		order.push_back(&E[i]);
	}
	std::stable_sort(order.begin(), order.end(), [](const Wall *p, const Wall *q) { return p->back != q->back ? p->back > q->back : p->L > q->L; });
	auto clear = [&](const Pt &P, const Pt &Q, V2 nrm, double h0, double h1) {
		const int m = int(jmax(2, std::ceil(len(sub(Q, P)) / 0.7)));
		for (int k = 0; k <= m; k++) {
			const double t = double(k) / m, h = h0 + (h1 - h0) * t;
			const Pt p = pt(P.x + (Q.x - P.x) * t, P.y + (Q.y - P.y) * t);
			for (double o : { -W / 2 + 0.05, 0.0, W / 2 + 0.15 }) {
				const Pt q = add(p, nrm, o);
				if (!ask.free(q) || ask.in_own(q)) return false;
				if (ask.ground(q.x, q.y) > h + 0.02 && k > 0) return false;
			}
		}
		return true;
	};
	auto approach = [&](const Pt &foot, V2 dir) { for (double d : { 0.6, 1.4 }) { const Pt q = add(foot, dir, -d); if (!ask.free(q) || ask.in_own(q)) return false; } return true; };
	// The roof next to the top landing is clear of rooftop equipment.
	auto arrive = [&](const Strip &l, V2 nrm) {
		if (ask.more) {                         // one way past it is enough
			for (double t : { 0.5, 0.2, 0.8 }) { const Pt p = pt(l.p0.x + (l.p1.x - l.p0.x) * t, l.p0.y + (l.p1.y - l.p0.y) * t); if (ask.roof_free(add(p, nrm, -(OFF + 1.0))) && ask.roof_free(add(p, nrm, -(OFF + 2.2)))) return true; }
			return false;
		}
		for (double t : { 0.2, 0.5, 0.8 }) for (double d : { 1.0, 2.2 }) if (!ask.roof_free(add(pt(l.p0.x + (l.p1.x - l.p0.x) * t, l.p0.y + (l.p1.y - l.p0.y) * t), nrm, -(OFF + d)))) return false;
		return true;
	};
	for (const Wall *ep : order) {
		const Wall &e = *ep;
		if (e.back < -0.2 && !ask.any_side) break;
		// Straight: the flight runs up toward one end of the wall, the landing after it.
		for (int up : { 1, -1 }) {
			const Pt q = up > 0 ? add(add(e.a, e.u, 0.3), e.n, OFF) : add(add(e.b, e.u, -0.3), e.n, OFF);
			const double g0 = ask.foot(q.x, q.y), run = (H - g0) / TAN;
			if (H - g0 < 2.5 || run + LAND + 0.6 > e.L) continue;
			const double s0 = up > 0 ? 0.3 : e.L - 0.3, s1 = s0 + up * run, s2 = s1 + up * LAND;
			const Strip F = strip(e, s0, s1), l = strip(e, s1, s2);
			if (!approach(F.p0, { e.u.x * up, e.u.y * up }) || !arrive(l, e.n)) continue;
			if (!clear(F.p0, F.p1, e.n, g0, H) || !clear(l.p0, l.p1, e.n, H, H)) continue;
			out = StairPlan();
			out.flights.push_back({ F.p0, F.p1, e.n, g0, H });
			out.landings.push_back({ l.p0, l.p1, e.n, H, true });
			out.top = H;
			return true;
		}
		// Around an outside corner: up along one wall to a corner landing, then along the next.
		for (auto [p1, p2] : { std::pair(&e, (const Wall *)&E[(e.i + 1) % n]), std::pair((const Wall *)&E[(e.i - 1 + n) % n], &e) }) {
			if (!(p1->L > 0) || !(p2->L > 0)) continue;
			const Wall &e1 = *p1, &e2 = *p2;
			if (e1.u.x * e2.u.y - e1.u.y * e2.u.x < 0.5) continue;
			const double avail1 = e1.L - 0.3, avail2 = e2.L - LAND - 0.3;
			const Pt mid = add(add(e1.a, e1.u, e1.L / 2), e1.n, OFF);
			double g0 = ask.foot(mid.x, mid.y), run = 0, r1 = 0, r2 = 0;
			for (int pass = 0; pass < 2; pass++) {      // foot height and run depend on each other
				run = (H - g0) / TAN;
				r1 = jmin(avail1, run * avail1 / (avail1 + avail2) + 0.5); r2 = run - r1;
				const Pt foot = add(add(e1.a, e1.u, jmax(0, e1.L - r1)), e1.n, OFF);
				if (pass == 0) g0 = ask.foot(foot.x, foot.y);
			}
			if (H - g0 < 2.5 || avail1 + avail2 < run || avail1 < 2 || avail2 < 2) continue;
			if (r2 < 1 || r2 > avail2 || r1 > avail1) continue;
			const double hc = g0 + r1 * TAN;
			const Strip F1 = strip(e1, e1.L - r1, e1.L), F2 = strip(e2, 0, r2), l = strip(e2, r2, r2 + LAND);
			const Pt corner = add(add(e1.b, e1.n, OFF), e2.n, OFF);
			if (!approach(F1.p0, e1.u) || !arrive(l, e2.n)) continue;
			Landing cl{ add(corner, e1.u, -W / 2), add(corner, e1.u, W / 2), e1.n, hc, false, true };
			if (!clear(F1.p0, F1.p1, e1.n, g0, hc) || !clear(cl.from, cl.to, e1.n, hc, hc) || !clear(F2.p0, F2.p1, e2.n, hc, H) || !clear(l.p0, l.p1, e2.n, H, H)) continue;
			cl.poly = convex_hull({ add(F1.p1, e1.n, -W / 2), add(F1.p1, e1.n, W / 2), add(F2.p0, e2.n, -W / 2), add(F2.p0, e2.n, W / 2), add(corner, e1.u, -W / 2), add(corner, e1.u, W / 2),
				add(add(corner, e1.u, W / 2), e1.n, W / 2), add(add(corner, e1.u, -W / 2), e1.n, W / 2) });
			out = StairPlan();
			out.flights = { { F1.p0, F1.p1, e1.n, g0, hc }, { F2.p0, F2.p1, e2.n, hc, H } };
			out.landings = { cl, { l.p0, l.p1, e2.n, H, true } };
			out.top = H;
			return true;
		}
		if (!ask.more || e.L < LAND + 0.6) continue;
		// Straight again, with the landing anywhere along the wall; the flight may begin beyond its end.
		for (int up : { 1, -1 }) for (double s = 0.3; s + LAND + 0.3 <= e.L; s += 1.5) {
			const double s2 = up > 0 ? e.L - s : s, s1 = s2 - up * LAND;      // the landing ends at s2
			const Strip l = strip(e, s1, s2);
			if (!arrive(l, e.n)) continue;
			double g0 = ask.foot(l.p0.x, l.p0.y), s0 = s1;
			for (int pass = 0; pass < 2; pass++) { s0 = s1 - up * (H - g0) / TAN; const Pt q = strip(e, s0, s0).p0; g0 = ask.foot(q.x, q.y); }
			s0 = s1 - up * (H - g0) / TAN;
			if (H - g0 < 2.5 || (up > 0 ? -s0 : s0 - e.L) > BEYOND) continue;
			const Strip F = strip(e, s0, s1);
			if (!approach(F.p0, { e.u.x * up, e.u.y * up }) || !clear(F.p0, F.p1, e.n, g0, H) || !clear(l.p0, l.p1, e.n, H, H)) continue;
			out = StairPlan();
			out.flights.push_back({ F.p0, F.p1, e.n, g0, H });
			out.landings.push_back({ l.p0, l.p1, e.n, H, true });
			out.top = H;
			return true;
		}
		// Turning back: away from the roof landing in an outer lane, a landing across, back up along the wall.
		for (int up : { 1, -1 }) for (double s = 0.3; s + LAND + 0.3 <= e.L; s += 1.5) {
			const double s2 = up > 0 ? e.L - s : s, s1 = s2 - up * LAND;
			const Strip l = strip(e, s1, s2);
			if (!arrive(l, e.n)) continue;
			const Pt at = strip(e, s1, s1, OFF2).p0;
			double g0 = ask.foot(at.x, at.y);
			const double half = (H - g0) / TAN / 2, m0 = s1 - up * half, m1 = m0 - up * LAND;       // the landing between lies from m0 to m1
			if (H - g0 < 5 || (up > 0 ? -m1 : m1 - e.L) > BEYOND) continue;
			const double hc = g0 + half * TAN;
			const Strip F1 = strip(e, s1, m0, OFF2), F2 = strip(e, m0, s1), a = strip(e, m0, m1, OFF2), b = strip(e, m0, m1), c0 = strip(e, m0, m1, (OFF + OFF2) / 2);
			if (!approach(F1.p0, { -e.u.x * up, -e.u.y * up })) continue;
			if (!clear(F1.p0, F1.p1, e.n, g0, hc) || !clear(a.p0, a.p1, e.n, hc, hc) || !clear(c0.p0, c0.p1, e.n, hc, hc) || !clear(b.p0, b.p1, e.n, hc, hc) || !clear(F2.p0, F2.p1, e.n, hc, H) || !clear(l.p0, l.p1, e.n, H, H)) continue;
			Landing cl{ strip(e, (m0 + m1) / 2, 0, OFF2).p0, strip(e, (m0 + m1) / 2, 0).p0, e.n, hc, false, true };
			cl.poly = { add(b.p0, e.n, -W / 2), add(b.p1, e.n, -W / 2), add(a.p1, e.n, W / 2), add(a.p0, e.n, W / 2) };
			out = StairPlan();
			out.flights = { { F1.p0, F1.p1, e.n, g0, hc }, { F2.p0, F2.p1, e.n, hc, H } };
			out.landings = { cl, { l.p0, l.p1, e.n, H, true } };
			out.top = H;
			return true;
		}
	}
	return false;
}

Pts landing_poly(const Landing &l) {
	if (!l.poly.empty()) return l.poly;
	Pts P{ add(l.from, l.nrm, -W / 2), add(l.to, l.nrm, -W / 2), add(l.to, l.nrm, W / 2), add(l.from, l.nrm, W / 2) };
	if (l.wall) { P[0] = add(P[0], l.nrm, -(GAP + 0.6)); P[1] = add(P[1], l.nrm, -(GAP + 0.6)); }
	return P;
}
Pts stair_path(const StairPlan &plan) {
	Pts out;
	for (size_t i = 0; i < plan.flights.size(); i++) {
		const Flight &F = plan.flights[i];
		out.push_back(at_h(F.from, F.h0)); out.push_back(at_h(F.to, F.h1));
		if (i < plan.landings.size()) { const Landing &l = plan.landings[i]; out.push_back(pt((l.from.x + l.to.x) / 2, (l.from.y + l.to.y) / 2, l.h)); }
	}
	return out;
}
void emit_stairs(MeshBuf &buf, const StairPlan &plan, const HeightFn &ground, int f) {
	auto quad = [&](const Pts &p, double nx, double ny, double nh) { buf.face(p, pt(nx, ny, nh), f); };
	auto post = [&](const Pt &p, double h0, double h1, double s) {
		if (h1 - h0 < 0.05) return;
		const double r = s / 2;
		const Pt C[4] = { pt(p.x + r, p.y + r), pt(p.x + -r, p.y + r), pt(p.x + -r, p.y + -r), pt(p.x + r, p.y + -r) };
		for (int i = 0; i < 4; i++) { const Pt &a = C[i], &b = C[(i + 1) % 4]; quad({ at_h(a, h0), at_h(b, h0), at_h(b, h1), at_h(a, h1) }, (a.x + b.x) / 2 - p.x, (a.y + b.y) / 2 - p.y, 0); }
	};
	for (const Flight &F : plan.flights) {
		const V2 d = sub(F.to, F.from), u = unit(d), nr = F.nrm;
		const double L = len(d), steps = jmax(1, mround((F.h1 - F.h0) / RISE)), run = L / steps, rise = (F.h1 - F.h0) / steps;
		for (int i = 0; i < steps; i++) {           // treads, open risers
			const Pt a = add(F.from, u, i * run), b = add(F.from, u, (i + 1) * run);
			const double h0 = F.h0 + i * rise, h1 = h0 + rise;
			quad({ at_h(add(a, nr, -W / 2), h1), at_h(add(b, nr, -W / 2), h1), at_h(add(b, nr, W / 2), h1), at_h(add(a, nr, W / 2), h1) }, 0, 0, 1);
		}
		auto band = [&](double k, double lo, double hi) {
			const Pt A = add(F.from, nr, k), B = add(F.to, nr, k);
			for (int s : { 1, -1 }) quad({ at_h(A, F.h0 + lo), at_h(B, F.h1 + lo), at_h(B, F.h1 + hi), at_h(A, F.h0 + hi) }, nr.x * s, nr.y * s, 0);
		};
		for (double k : { -W / 2 - 0.02, W / 2 + 0.02 }) band(k, -0.28, 0.06);
		for (double k : { W / 2 + 0.02, -W / 2 - 0.02 }) {
			if (k < 0 && !F.bridge) continue;       // a catwalk has a handrail on both sides
			band(k, 0.86, 0.95);
			const Pt A = add(F.from, nr, k);
			for (double s = 0; s <= L + 1e-6; s += jmax(1.2, L / std::ceil(L / 3))) {
				const double h = F.h0 + (jmin(s, L) / L) * (F.h1 - F.h0);
				post(add(A, u, jmin(s, L)), h + 0.02, h + 0.9, 0.05);
			}
		}
		if (!F.bridge) for (double t : { 0.4, 0.8 }) {
			if (F.h0 + (F.h1 - F.h0) * t < 1.2) continue;
			const Pt p = add(add(F.from, u, L * t), nr, W / 2 - 0.1);
			post(p, ground(p.x, p.y) - 0.1, F.h0 + (F.h1 - F.h0) * t - 0.28, 0.12);
		}
	}
	for (const Landing &l : plan.landings) {
		const V2 d = sub(l.to, l.from), u = unit(d), nr = l.nrm;
		Pts P = landing_poly(l);
		for (Pt &p : P) p.h = l.h;
		quad(P, 0, 0, 1);
		double cx = 0, cy = 0;
		for (const Pt &q : P) { cx += q.x / double(P.size()); cy += q.y / double(P.size()); }
		for (size_t i = 0; i < P.size(); i++) {
			const Pt &a = P[i], &b = P[(i + 1) % P.size()];
			quad({ at_h(a, l.h - 0.14), at_h(b, l.h - 0.14), at_h(b, l.h), at_h(a, l.h) }, (a.x + b.x) / 2 - cx, (a.y + b.y) / 2 - cy, 0);
		}
		if (l.corner) { post(pt(cx, cy), ground(cx, cy) - 0.1, l.h - 0.14, 0.12); continue; }
		const Pt A = add(l.from, nr, W / 2 + 0.02), B = add(l.to, nr, W / 2 + 0.02);
		for (int s : { 1, -1 }) quad({ at_h(A, l.h + 0.86), at_h(B, l.h + 0.86), at_h(B, l.h + 0.95), at_h(A, l.h + 0.95) }, nr.x * s, nr.y * s, 0);
		post(A, l.h, l.h + 0.9, 0.05); post(B, l.h, l.h + 0.9, 0.05);
		if (!l.wall || l.h > 1.5) { const Pt p = add(add(l.from, u, len(d) / 2), nr, W / 2 - 0.1); post(p, ground(p.x, p.y) - 0.1, l.h - 0.14, 0.12); }
	}
}

// ---------- links between roofs ----------
std::vector<StairPlan> plan_roof_links(std::vector<FlatRoof> &roofs, const LinkAsk &ask) {
	const double STEP_MIN = 1.2, BRIDGE_MIN = 1.2, BRIDGE_MAX = 8.5;
	const int MAX_LINKS = 4;
	auto edges_of = [](FlatRoof &R) -> const std::vector<Wall> & {
		if (!R.have_edges) for (size_t i = 0; i < R.outer.size(); i++) {
			const Pt &a = R.outer[i], &b = R.outer[(i + 1) % R.outer.size()];
			const V2 d = sub(b, a), u = unit(d);
			if (!(len(d) < 2)) R.edges.push_back({ int(i), a, b, u, { u.y, -u.x }, len(d) });
		}
		R.have_edges = true;
		return R.edges;
	};
	// On the roof, at least m inside its outline and clear of its holes and equipment.
	auto on_roof = [](const FlatRoof &R, const Pt &p, double m) {
		if (!inside_ring(p, R.outer)) return false;
		for (const Pts &h : R.holes) if (inside_ring(p, h)) return false;
		for (size_t i = 0; i < R.outer.size(); i++) {
			const Pt &a = R.outer[i], &b = R.outer[(i + 1) % R.outer.size()];
			const V2 ab = sub(b, a);
			double q = dot(ab, ab);
			if (q == 0) q = 1;
			if (len(sub(p, add(a, ab, jmax(0, jmin(1, dot(sub(p, a), ab) / q))))) < m) return false;
		}
		for (const Spot &u : R.units) if (jhypot(u.x - p.x, u.y - p.y) < u.r + 0.5) return false;
		return true;
	};
	auto line = [](const Pt &P, const Pt &Q, double step) {
		const V2 d = sub(Q, P);
		const int m = int(jmax(1, std::ceil(len(d) / step)));
		Pts out;
		for (int k = 0; k <= m; k++) out.push_back(add(P, d, double(k) / m));
		return out;
	};
	// Stairs on the lower roof along a wall of the higher one, within [s0, s1] of it.
	auto steps = [&](int hi_, int lo_, const Wall &e, double s0, double s1, StairPlan &out) {
		const FlatRoof &hi = roofs[hi_], &lo = roofs[lo_];
		const double H = hi.top + hi.parapet + 0.02, rise = H - lo.top, run = rise / TAN;
		if (rise < STEP_MIN || rise > 24 || s1 - s0 < run + LAND + 0.9) return false;
		for (int up : { 1, -1 }) {
			const double a = up > 0 ? s0 + 0.3 : s1 - 0.3, b = a + up * run, c = b + up * LAND;
			const Strip F = strip(e, a, b), l = strip(e, b, c);
			const V2 dir{ e.u.x * up, e.u.y * up };
			Pts pts;
			for (const Strip *s : { &F, &l }) for (const Pt &p : line(s->p0, s->p1, 0.5)) { pts.push_back(add(p, e.n, -W / 2 + 0.05)); pts.push_back(add(p, e.n, W / 2 + 0.15)); }
			pts.push_back(add(F.p0, dir, -0.7)); pts.push_back(add(F.p0, dir, -1.4));
			bool ok = true;
			for (const Pt &p : pts) ok = ok && on_roof(lo, p, 0.3) && !ask.solid_at(p, lo.top, lo.fp, hi.fp) && !ask.near_stairs(p);
			for (double t : { 0.2, 0.5, 0.8 }) for (double d : { 1.0, 2.0 }) ok = ok && on_roof(hi, add(add(l.p0, sub(l.p1, l.p0), t), e.n, -(OFF + d)), 0.2);
			if (!ok) continue;
			out = StairPlan();
			out.flights.push_back({ F.p0, F.p1, e.n, lo.top, H });
			out.landings.push_back({ l.p0, l.p1, e.n, H, true });
			out.base = lo.top; out.top = H; out.lo = lo_; out.hi = hi_;
			return true;
		}
		return false;
	};
	// A catwalk from roof A across the gap d in front of its wall to roof B.
	auto bridge = [&](int a_, int b_, const Wall &ea, double d, double s0, double s1, StairPlan &out) {
		const FlatRoof &A = roofs[a_], &B = roofs[b_];
		if (s1 - s0 < W + 1.2) return false;
		const Pt pE = add(ea.a, ea.u, (s0 + s1) / 2), pA = add(pE, ea.n, -0.95), pB = add(pE, ea.n, d + 0.95);
		const double HA = A.top + A.parapet + 0.02, HB = B.top + B.parapet + 0.02, total = d + 1.9;
		if (std::fabs(HA - HB) > (total - 0.8) * TAN) return false;
		auto side = [&](const Pt &q) { return Pts{ add(q, ea.u, -W / 2), q, add(q, ea.u, W / 2) }; };
		for (const Pt &p : side(pA)) if (!on_roof(A, p, 0.2)) return false;
		for (const Pt &p : side(pB)) if (!on_roof(B, p, 0.2)) return false;
		for (double k : { 1.0, 2.0 }) if (!on_roof(A, add(pA, ea.n, -k), 0.3) || !on_roof(B, add(pB, ea.n, k), 0.3)) return false;
		const bool flat = std::fabs(HA - HB) < 0.25;
		const double h = jmax(HA, HB), low = jmin(HA, HB);
		for (const Pt &q : line(pA, pB, 0.5)) for (const Pt &p : side(q)) {
			if (ask.solid_at(p, low, A.fp, B.fp) || ask.near_stairs(p)) return false;
			if (!inside_ring(p, A.outer) && !inside_ring(p, B.outer) && ask.ground(p.x, p.y) > low - 2.4) return false;   // headroom below
		}
		// Upward from the lower end; the first tread is level with the parapet there.
		const bool ab = flat || HA < HB;
		out = StairPlan();
		out.flights.push_back({ ab ? pA : pB, ab ? pB : pA, ea.u, flat ? h : ab ? HA - RISE : HB - RISE, flat ? h : ab ? HB : HA, true });
		out.top = out.flights[0].h1; out.bridge = true; out.lo = a_; out.hi = b_;
		return true;
	};

	Buckets<int> near_by(20);
	for (size_t i = 0; i < roofs.size(); i++) {
		FlatRoof &R = roofs[i];
		R.box = bounds(R.outer);
		Bounds b{ R.box.x0 - BRIDGE_MAX, R.box.y0 - BRIDGE_MAX, R.box.x1 + BRIDGE_MAX, R.box.y1 + BRIDGE_MAX };
		near_by.add(b, int(i));
	}
	std::vector<StairPlan> plans;
	auto cell = [](double v) { return int(std::floor(v / 20)); };
	for (int ai = 0; ai < int(roofs.size()); ai++) {
		FlatRoof &A = roofs[ai];
		OrderedSet<int> near;
		for (int i = cell(A.box.x0); i <= cell(A.box.x1); i++) for (int j = cell(A.box.y0); j <= cell(A.box.y1); j++) for (int b : near_by.at(i * 20 + 10, j * 20 + 10)) if (b > ai) near.add(b);
		for (int bi : near.list) {
			FlatRoof &B = roofs[bi];
			if (A.links >= MAX_LINKS) break;
			if (B.links >= MAX_LINKS) continue;
			if (B.box.x0 > A.box.x1 + BRIDGE_MAX || A.box.x0 > B.box.x1 + BRIDGE_MAX || B.box.y0 > A.box.y1 + BRIDGE_MAX || A.box.y0 > B.box.y1 + BRIDGE_MAX) continue;
			// Facing walls, their gap along A's normal and their overlap along A's wall.
			struct Cand { const Wall *ea, *eb; double d, s0, s1; bool touch; };
			std::vector<Cand> cands;
			for (const Wall &ea : edges_of(A)) for (const Wall &eb : edges_of(B)) {
				if (dot(ea.u, eb.u) > -0.97) continue;
				const double da = dot(sub(eb.a, ea.a), ea.n), db = dot(sub(eb.b, ea.a), ea.n), d = (da + db) / 2;
				if (std::fabs(da - db) > 0.6 || d < -0.6 || d > BRIDGE_MAX) continue;
				const double t1 = dot(sub(eb.a, ea.a), ea.u), t2 = dot(sub(eb.b, ea.a), ea.u), s0 = jmax(0, jmin(t1, t2)), s1 = jmin(ea.L, jmax(t1, t2));
				if (s1 - s0 < 2.5) continue;
				cands.push_back({ &ea, &eb, d, s0, s1, d < 0.6 });
			}
			std::stable_sort(cands.begin(), cands.end(), [](const Cand &p, const Cand &q) { return p.touch != q.touch ? p.touch : p.s1 - p.s0 > q.s1 - q.s0; });
			for (const Cand &c : cands) {
				StairPlan plan;
				bool ok = false;
				if (c.touch) {
					// On B's wall the same overlap, in B's own coordinates.
					const double u1 = dot(sub(add(c.ea->a, c.ea->u, c.s0), c.eb->a), c.eb->u), u2 = dot(sub(add(c.ea->a, c.ea->u, c.s1), c.eb->a), c.eb->u);
					ok = A.top >= B.top ? steps(ai, bi, *c.ea, c.s0, c.s1, plan) : steps(bi, ai, *c.eb, jmin(u1, u2), jmax(u1, u2), plan);
				} else if (c.d >= BRIDGE_MIN) ok = bridge(ai, bi, *c.ea, c.d, c.s0, c.s1, plan);
				if (!ok) continue;
				A.links++; B.links++;
				for (const Flight &F : plan.flights) for (const Pt &p : line(F.from, F.to, 1)) ask.mark(p);
				for (const Landing &l : plan.landings) ask.mark(add(l.from, sub(l.to, l.from), 0.5));
				plans.push_back(std::move(plan));
				break;
			}
		}
	}
	return plans;
}

} // namespace osmcore::gen
