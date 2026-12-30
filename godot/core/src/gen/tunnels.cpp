// Road and rail tunnels: walls and ceilings below, retaining walls beside the ramps, portals, and the cuts
// in the ground above what lies open. Groups that begin with "tunnel" are under a roof: the walk
// grid keeps them on a level of their own (world/walk_grid.h), the shader lights them by lamps.
#include "gen.h"

namespace osmcore::gen {
namespace {
constexpr double SHELL = 0.5, PARAPET = 0.95, THICK = 0.3, LAMP_EVERY = 10;

struct Quad { V2 p[4]; double floor[4], top; bool roofed, all = false, road = false; };       // convex, counter-clockwise

struct Work {
	Gen &g;
	std::vector<Quad> &cuts;
	const Net &net = g.net;
	MeshSet &ms = g.ms;

	double street(double x, double y) const { return g.ground.sample(x, y); }
	void quad(MeshBuf &b, const Pt &a, const Pt &c, double a0, double a1, double c0, double c1, double u0, double u1, bool left, int f) {
		// A wall piece from a to c, heights a0..a1 and c0..c1, seen from its left or right.
		const int k = b.v(a.x, a.y, a1, u0, a1);
		b.v(a.x, a.y, a0, u0, a0); b.v(c.x, c.y, c1, u1, c1); b.v(c.x, c.y, c0, u1, c0);
		if (left) { b.t(k + 1, k + 2, k + 3, f); b.t(k + 1, k, k + 2, f); } else { b.t(k + 1, k + 3, k + 2, f); b.t(k + 1, k + 2, k, f); }
	}
	void add_cut(const Pt &al, const Pt &ar, const Pt &br, const Pt &bl, double fa, double fb, bool roofed, double clear = TUNNEL_CLEAR, double all = 0) {
		Quad q;
		const Pt P[4] = { al, ar, br, bl };
		const double F[4] = { fa, fa, fb, fb };
		double area = 0;
		for (int i = 0; i < 4; i++) { const Pt &a = P[i], &b = P[(i + 1) % 4]; area += a.x * b.y - b.x * a.y; }
		if (std::fabs(area) < 1e-3) return;
		for (int i = 0; i < 4; i++) { const int k = area > 0 ? i : 3 - i; q.p[i] = { P[k].x, P[k].y }; q.floor[i] = F[k]; }
		q.top = jmax(fa, fb) + (roofed ? clear + SHELL + 0.3 : all > 0 ? all : 40); q.roofed = roofed; q.all = q.road = all > 0;
		cuts.push_back(q);
		if (roofed) return;
		// Under the road, for what it leaves open at its corners.
		MeshBuf &u = ms.get("ramp_base", "bridge");
		const int k = u.count();
		for (int i = 0; i < 4; i++) u.v(q.p[i].x, q.p[i].y, q.floor[i] - 0.12, q.p[i].x, q.p[i].y);
		u.t_up(k, k + 1, k + 2, 0); u.t_up(k, k + 2, k + 3, 0);
	}
	// Beside an open cut: concrete from the road up over the street, with a parapet once it is deep.
	void retaining(const Pts &edge, const std::vector<double> &sink, const std::vector<V2> &out, bool left, int f) {
		MeshBuf &b = ms.get("bridge");
		std::vector<float> bar;
		auto flush = [&] { if (bar.size() >= 4) g.out.lines.push_back({ bar, THICK, -1 }); bar.clear(); };
		double u = 0;
		for (size_t i = 0; i + 1 < edge.size(); i++) {
			const Pt &a = edge[i], &c = edge[i + 1];
			const double L = dist(a, c);
			if (jmax(sink[i], sink[i + 1]) < 0.12 || L < 1e-3) { flush(); u += L; continue; }
			const Pt ao = pt(a.x + out[i].x * THICK, a.y + out[i].y * THICK), co = pt(c.x + out[i + 1].x * THICK, c.y + out[i + 1].y * THICK);
			auto rim = [&](const Pt &q, const Pt &o, double s) { return jmax(q.h + s, street(o.x, o.y)) + PARAPET * jmin(1, jmax(0, s - 0.15) / 0.5) + 0.03; };
			const double ta = rim(a, ao, sink[i]), tc = rim(c, co, sink[i + 1]);
			quad(b, a, c, a.h - 0.1, ta, c.h - 0.1, tc, u, u + L, !left, f);
			quad(b, ao, co, jmin(ta, street(ao.x, ao.y)) - 0.3, ta, jmin(tc, street(co.x, co.y)) - 0.3, tc, u, u + L, left, f);
			const int k = b.v(a.x, a.y, ta, u, 0);
			b.v(ao.x, ao.y, ta, u, THICK); b.v(co.x, co.y, tc, u + L, THICK); b.v(c.x, c.y, tc, u + L, 0);
			b.t_up(k, k + 1, k + 2, f); b.t_up(k, k + 2, k + 3, f);
			u += L;
			if (jmin(sink[i], sink[i + 1]) < 0.35) { flush(); continue; }
			if (bar.empty()) { bar.push_back(float((a.x + ao.x) / 2)); bar.push_back(float((a.y + ao.y) / 2)); }
			bar.push_back(float((c.x + co.x) / 2)); bar.push_back(float((c.y + co.y) / 2));
		}
		flush();
	}
	// Inside: a wall with a row of lamps, and what shows of the shell where the ground is low.
	void inner(const Pts &edge, const std::vector<double> &along, const std::vector<V2> &out, bool left, int f, bool lamps, double clear = TUNNEL_CLEAR, const char *look = "bridge") {
		MeshBuf &b = ms.get("tunnel_wall", look);
		for (size_t i = 0; i + 1 < edge.size(); i++) {
			const Pt &a = edge[i], &c = edge[i + 1];
			const double L = dist(a, c);
			if (L < 1e-3) continue;
			quad(b, a, c, a.h - 0.1, a.h + clear, c.h - 0.1, c.h + clear, along[i], along[i + 1], !left, f);
			quad(ms.get("tunnel_skin", "bridge"), a, c, a.h - 0.1, a.h + clear + 0.05, c.h - 0.1, c.h + clear + 0.05, along[i], along[i + 1], left, f);
			const Pt ao = pt(a.x + out[i].x * SHELL, a.y + out[i].y * SHELL), co = pt(c.x + out[i + 1].x * SHELL, c.y + out[i + 1].y * SHELL);
			const double ra = a.h + clear + SHELL, rc = c.h + clear + SHELL, ga = street(ao.x, ao.y), gc = street(co.x, co.y);
			if (ra > ga || rc > gc) quad(ms.get("bridge"), ao, co, jmin(ga, ra) - 0.4, ra, jmin(gc, rc) - 0.4, rc, along[i], along[i + 1], left, f);
			if (!lamps) continue;
			const double s0 = jmin(along[i], along[i + 1]), s1 = jmax(along[i], along[i + 1]);
			for (double s = std::ceil((s0 - LAMP_EVERY / 2) / LAMP_EVERY) * LAMP_EVERY + LAMP_EVERY / 2; s < s1; s += LAMP_EVERY) {
				const double t = (s - along[i]) / (along[i + 1] - along[i]), dt = 0.6 / L;
				auto at = [&](double k) { Pt q = interp(a, c, jmax(0, jmin(1, k))); q.x -= out[i].x * 0.07; q.y -= out[i].y * 0.07; return q; };
				const Pt p = at(t - dt), q = at(t + dt);
				quad(ms.get("tunnel_wall", "lamp"), p, q, p.h + 2.55, p.h + 2.75, q.h + 2.55, q.h + 2.75, 0, 1, !left, f);
			}
		}
	}
	// Triangles of a junction, as its road surface has them.
	std::vector<std::array<Pt, 3>> triangles(const Pts &poly, const Pt &mid) const {
		MeshBuf m;
		m.polygon(poly, 0, &mid);
		std::vector<std::array<Pt, 3>> out;
		for (size_t t = 0; t < m.idx.size(); t += 3) { std::array<Pt, 3> q; for (int k = 0; k < 3; k++) { const double *p = &m.pos[m.idx[t + k] * 3]; q[k] = pt(p[0], -p[2], p[1]); } out.push_back(q); }
		return out;
	}
	// The face over the way in, from wall to wall. dir: out of the tunnel.
	void portal(const Pt &l, const Pt &r, V2 dir, int f) {
		MeshBuf &b = ms.get("bridge");
		const V2 a = norm(r.x - l.x, r.y - l.y);
		const Pt L = pt(l.x - a.x * SHELL, l.y - a.y * SHELL, l.h), R = pt(r.x + a.x * SHELL, r.y + a.y * SHELL, r.h);
		const double bot = l.h + TUNNEL_CLEAR, top = jmax(bot + SHELL, jmax(street(L.x - dir.x, L.y - dir.y), street(R.x - dir.x, R.y - dir.y))) + PARAPET, T = 0.6;
		auto at = [&](const Pt &q, double back) { return pt(q.x - dir.x * back, q.y - dir.y * back, q.h); };
		const Pt F[2] = { at(L, 0), at(R, 0) }, B[2] = { at(L, T), at(R, T) };
		b.face({ up(F[0], bot - L.h), up(F[1], bot - R.h), up(F[1], top - R.h), up(F[0], top - L.h) }, pt(dir.x, dir.y, 0), f);
		b.face({ up(B[0], bot - L.h), up(B[1], bot - R.h), up(B[1], top - R.h), up(B[0], top - L.h) }, pt(-dir.x, -dir.y, 0), f);
		b.face({ up(F[0], top - L.h), up(F[1], top - R.h), up(B[1], top - R.h), up(B[0], top - L.h) }, pt(0, 0, 1), f);
		b.face({ up(F[0], bot - L.h), up(F[1], bot - R.h), up(B[1], bot - R.h), up(B[0], bot - L.h) }, pt(0, 0, -1), f);
		for (int s : { 0, 1 }) {                    // its ends, down to the road: they close the gap to the ramp's walls
			const V2 o = s ? a : V2{ -a.x, -a.y };
			b.face({ up(F[s], -0.1), up(B[s], -0.1), up(B[s], top - F[s].h), up(F[s], top - F[s].h) }, pt(o.x, o.y, 0), f);
			const Pt in = s ? at(r, 0) : at(l, 0);
			b.face({ up(in, -0.1), up(F[s], -0.1), up(F[s], bot - F[s].h), up(in, bot - in.h) }, pt(dir.x, dir.y, 0), f);
		}
		const Pt p = at(L, 1.3), q = at(R, 1.3);
		g.out.lines.push_back({ { float(p.x), float(p.y), float(q.x), float(q.y) }, THICK, -1 });
	}

	void edge(const Edge &e) {
		const Trimmed &T = e.tp;
		const Profile &p = e.prof;
		const int n = int(T.P.size());
		bool low = p.tunnel;
		for (const Pt &q : T.P) low = low || q.sink > 0.01;
		if (!T.on || !low || n < 2) return;
		const int f = g.feat("bridge", p.tunnel ? "tunnel" : "ramp", e.way_ids[0]);
		std::vector<double> wl(n), wr(n), sink(n), along(n);
		for (int i = 0; i < n; i++) {
			wl[i] = T.bL[i] + (T.swL[i] && p.left.has ? p.left.width : 0) + (T.swL[i] && p.cycL.on && !p.cycL.lane ? p.cycL.width : 0);
			wr[i] = T.bR[i] + (T.swR[i] && p.right.has ? p.right.width : 0) + (T.swR[i] && p.cycR.on && !p.cycR.lane ? p.cycR.width : 0);
			sink[i] = T.P[i].sink; along[i] = T.tA + T.cum[i];
		}
		std::vector<double> nr(n);
		for (int i = 0; i < n; i++) nr[i] = -wr[i];
		const Pts Lp = offset_pts(T.P, T.fr, wl), Rp = offset_pts(T.P, T.fr, nr);
		for (bool left : { true, false }) {
			const Pts &side = left ? Lp : Rp;
			const std::vector<uint8_t> &ok = left ? T.swL : T.swR;
			for (int i = 0; i < n;) {
				if (!ok[i]) { i++; continue; }
				int j = i;
				while (j + 1 < n && ok[j + 1]) j++;
				if (j > i) {
					Pts q(side.begin() + i, side.begin() + j + 1);
					std::vector<double> s(sink.begin() + i, sink.begin() + j + 1), a(along.begin() + i, along.begin() + j + 1);
					std::vector<V2> out;
					for (int k = i; k <= j; k++) out.push_back(left ? V2{ T.fr[k].nx, T.fr[k].ny } : V2{ -T.fr[k].nx, -T.fr[k].ny });
					if (p.tunnel) inner(q, a, out, left, f, true); else retaining(q, s, out, left, f);
				}
				i = j + 1;
			}
		}
		for (int i = 0; i + 1 < n; i++) {
			const Pt &a = T.P[i], &b = T.P[i + 1];
			if (!p.tunnel) { if (jmax(a.sink, b.sink) > 0.005) add_cut(Lp[i], Rp[i], Rp[i + 1], Lp[i + 1], a.h, b.h, false); continue; }
			double lo = INF;
			for (const Pt &q : { Lp[i], Rp[i], Lp[i + 1], Rp[i + 1] }) lo = jmin(lo, street(q.x, q.y) - q.h);
			if (lo > TUNNEL_CLEAR + SHELL) continue;
			auto wide = [&](const Pts &P, int k, double s) { return pt(P[k].x + T.fr[k].nx * s, P[k].y + T.fr[k].ny * s, P[k].h); };
			const Pt al = wide(Lp, i, SHELL), ar = wide(Rp, i, -SHELL), bl = wide(Lp, i + 1, SHELL), br = wide(Rp, i + 1, -SHELL);
			add_cut(al, ar, br, bl, a.h, b.h, true);
			MeshBuf &roof = ms.get("sidewalk", "bridge");
			const int k = roof.count();
			for (const Pt &q : { al, ar, br, bl }) roof.v(q.x, q.y, q.h + TUNNEL_CLEAR + SHELL, q.x, q.y);
			roof.t_up(k, k + 1, k + 2, f); roof.t_up(k, k + 2, k + 3, f);
		}
		if (!p.tunnel) return;
		// Ceiling.
		Pts cl = Lp, cr = Rp;
		for (Pts *c : { &cl, &cr }) for (Pt &q : *c) q.h += TUNNEL_CLEAR;
		ms.get("tunnel_wall", "bridge").strip(cl, cr, f, [&](int i) { return Span(wl[i], along[i]); }, [&](int i) { return Span(-wr[i], along[i]); }, true);
		// Its outside, only there for the shadow: the ground casts none, so this keeps the sun out.
		ms.get("tunnel_skin", "bridge").strip(cl, cr, f, [&](int i) { return Span(wl[i], along[i]); }, [&](int i) { return Span(-wr[i], along[i]); });
		for (bool start : { true, false }) {
			const Junction *J = net.road.junctions.find(start ? e.a : e.b);
			if (!J || J->ends.size() < 2 || roofed(*J)) continue;
			const int k = start ? 0 : n - 1;
			portal(Lp[k], Rp[k], start ? V2{ -T.fr[k].tx, -T.fr[k].ty } : V2{ T.fr[k].tx, T.fr[k].ty }, f);
		}
	}
	void junction(const Junction &j) {
		if (!j.solved || j.ends.size() < 2) return;
		bool low = false;
		for (const End &x : j.ends) low = low || (x.cap.on && x.cap.sink > 0.01) || x.edge->prof.tunnel;
		if (!low) return;
		const bool in = roofed(j);
		const int f = g.feat("bridge", in ? "tunnel" : "ramp", j.ends[0].edge->way_ids[0]);
		Pts poly;
		for (const Corner &c : j.sol.corners) {
			const Cap &ci = j.ends[c.i].cap, &cj = j.ends[c.j].cap;
			if (!ci.on || !cj.on) continue;
			const bool walk = c.sidewalk && !c.outer.empty();
			const double wa = c.sidewalk || c.joint ? c.wa : 0, wb = c.sidewalk || c.joint ? c.wb : 0;
			Pts rim{ pt(ci.L.x + ci.nL.x * wa, ci.L.y + ci.nL.y * wa, ci.L.h) };
			for (const Pt &q : walk ? c.outer : c.arc) rim.push_back(q);
			rim.push_back(pt(cj.R.x - cj.nL.x * wb, cj.R.y - cj.nL.y * wb, cj.R.h));
			rim = dedupe(rim, 0.01);
			poly.insert(poly.end(), rim.begin(), rim.end());
			if (rim.size() < 2 || c.type == Corner::Median) continue;
			const Cum cum = cumulative(rim);
			std::vector<double> sink, along;
			std::vector<V2> out;
			for (size_t k = 0; k < rim.size(); k++) {
				const Pt &a = rim[k ? k - 1 : 0], &b = rim[std::min(rim.size() - 1, k + 1)];
				const V2 t = norm(b.x - a.x, b.y - a.y);
				V2 o{ -t.y, t.x };
				if (o.x * (rim[k].x - j.x) + o.y * (rim[k].y - j.y) < 0) o = { t.y, -t.x };
				out.push_back(o);
				sink.push_back(lerp(ci.sink, cj.sink, cum[k] / jmax(cum.back(), 1e-6))); along.push_back(cum[k]);
			}
			const Pt &a = rim.front(), &b = rim.back();
			const bool left = (b.x - a.x) * (rim[rim.size() / 2].y + out[rim.size() / 2].y * 5 - a.y) - (b.y - a.y) * (rim[rim.size() / 2].x + out[rim.size() / 2].x * 5 - a.x) > 0;
			if (in) inner(rim, along, out, left, f, false); else retaining(rim, sink, out, left, f);
		}
		poly = dedupe(poly, 0.01);
		if (poly.size() < 3) return;
		if (poly.size() > 3 && dist(poly.front(), poly.back()) < 0.01) poly.pop_back();
		double hm = 0;
		for (const Pt &q : poly) hm += q.h / double(poly.size());
		const auto tris = triangles(poly, pt(j.x, j.y, hm));
		if (in) {
			for (const bool down : { true, false }) {
				MeshBuf &b = ms.get(down ? "tunnel_wall" : "tunnel_skin", "bridge");
				for (const auto &T : tris) {
					const int k = b.count();
					for (const Pt &q : T) b.v(q.x, q.y, q.h + TUNNEL_CLEAR, q.x, q.y);
					b.t_up(k, k + 1, k + 2, f, down);
				}
			}
		}
		double lo = INF, sunk = 0;
		for (const Pt &q : poly) lo = jmin(lo, street(q.x, q.y) - q.h);
		for (const End &x : j.ends) sunk = jmax(sunk, x.cap.sink);
		if (in ? lo > TUNNEL_CLEAR + SHELL : sunk < 0.005) return;
		for (const auto &[a, b, c] : tris) {
			add_cut(a, b, c, c, jmin(a.h, b.h), c.h, in);
			if (!in) continue;
			MeshBuf &roof = ms.get("sidewalk", "bridge");
			const int k = roof.count();
			for (const Pt &q : { a, b, c }) roof.v(q.x, q.y, q.h + TUNNEL_CLEAR + SHELL, q.x, q.y);
			roof.t_up(k, k + 1, k + 2, f);
		}
	}
	// Sunk paths have no edge strips of their own to hold: just the cut and walls.
	void footpath(const Edge &e) {
		const Trimmed &T = e.tp;
		const int n = int(T.P.size());
		bool low = false;
		for (const Pt &q : T.P) low = low || q.sink > 0.05;
		if (!T.on || !low || n < 2) return;
		const int f = g.feat("bridge", "ramp", e.way_ids[0]);
		const double w = e.prof.width / 2 + 0.05;
		std::vector<double> sink;
		for (const Pt &q : T.P) sink.push_back(q.sink);
		const Pts Lp = offset_pts(T.P, T.fr, std::vector<double>(n, w)), Rp = offset_pts(T.P, T.fr, std::vector<double>(n, -w));
		for (bool left : { true, false }) {
			std::vector<V2> out;
			for (const Frame &r : T.fr) out.push_back(left ? V2{ r.nx, r.ny } : V2{ -r.nx, -r.ny });
			retaining(left ? Lp : Rp, sink, out, left, f);
		}
		for (int i = 0; i + 1 < n; i++) if (jmax(sink[i], sink[i + 1]) > 0.005) add_cut(Lp[i], Rp[i], Rp[i + 1], Lp[i + 1], T.P[i].h, T.P[i + 1].h, false);
	}

	// Tracks. Those side by side share one bore and one cut: between them the space is parted in the
	// middle, and only the outer ones have a wall.
	SegmentGrid<const Edge *> low{ 25 };
	static double half(const Profile &p) { return (p.tracks - 1) * 2.0 + 2.0; }
	static bool sunk(const Edge &e) { if (e.prof.tunnel) return true; for (const Pt &q : e.pts) if (q.sink > 0.01) return true; return false; }
	void collect() { for (const Edge &e : net.rail.edges) if (sunk(e)) for (size_t i = 0; i + 1 < e.pts.size(); i++) low.insert(e.pts[i], e.pts[i + 1], &e); }
	// A patch from a0-a1 to c0-c1, seen from where `to` points.
	static void patch(MeshBuf &b, const Pt &a0, const Pt &a1, const Pt &c0, const Pt &c1, double u0, double u1, double v0, double v1, const Pt &to, int f) {
		const double ux = c0.x - a0.x, uy = c0.y - a0.y, uh = c0.h - a0.h, wx = a1.x - a0.x, wy = a1.y - a0.y, wh = a1.h - a0.h;
		const double d = (uy * wh - uh * wy) * to.x + (uh * wx - ux * wh) * to.y + (ux * wy - uy * wx) * to.h;
		const int k = b.v(a0.x, a0.y, a0.h, u0, v0);
		b.v(a1.x, a1.y, a1.h, u0, v1); b.v(c0.x, c0.y, c0.h, u1, v0); b.v(c1.x, c1.y, c1.h, u1, v1);
		if (d > 0) { b.t(k, k + 2, k + 3, f); b.t(k, k + 3, k + 1, f); } else { b.t(k, k + 3, k + 2, f); b.t(k, k + 1, k + 3, f); }
	}
	static constexpr double RIB = 0.3, COPING = 0.28, BENCH = 0.8, BENCH_W = 0.38, RAILING = 0.95;
	// Dark steel along a line of points: two rails and a post every two metres.
	void railing(const Pts &q, int f) {
		MeshBuf &b = ms.get("guard_rail", "steel");
		auto bar = [&](const Pt &a, const Pt &c, double h, double r) {
			const V2 t = norm(c.x - a.x, c.y - a.y), n{ -t.y * r, t.x * r };
			auto p = [&](const Pt &o, double k, double z) { return pt(o.x + n.x * k, o.y + n.y * k, o.h + h + z); };
			patch(b, p(a, 1, r), p(a, -1, r), p(c, 1, r), p(c, -1, r), 0, 1, 0, 1, pt(0, 0, 1), f);
			for (int k : { 1, -1 }) patch(b, p(a, k, -r), p(a, k, r), p(c, k, -r), p(c, k, r), 0, 1, 0, 1, pt(n.x * k, n.y * k, 0), f);
		};
		const Cum cum = cumulative(q);
		for (size_t i = 0; i + 1 < q.size(); i++) if (cum[i + 1] - cum[i] > 1e-3) { bar(q[i], q[i + 1], RAILING, 0.035); bar(q[i], q[i + 1], RAILING * 0.5, 0.02); }
		const int n = std::max(1, int(std::round(cum.back() / 2)));
		for (int k = 0; k <= n; k++) {
			const PtS p = point_at(q, cum, cum.back() * k / n);
			b.box({ pt(p.x - 0.03, p.y - 0.03), pt(p.x + 0.03, p.y - 0.03), pt(p.x + 0.03, p.y + 0.03), pt(p.x - 0.03, p.y + 0.03) }, p.h, p.h + RAILING, f);
		}
	}
	// Beside a ramp of tracks: a smooth beam on top, a ribbed wall set back under it, a walkway at its
	// foot, a railing for those above. All of it fades where the ramp gets shallow.
	void trough(const Pts &edge, const std::vector<double> &sink, const std::vector<V2> &out, int f) {
		MeshBuf &wall = ms.get("bridge", "concrete_smooth"), &foot = ms.get("bridge", "concrete_foot");
		const Cum cum = cumulative(edge);
		struct Col { Pt p; V2 o; double top, cap, haunch, back, bench, u, deep; };
		std::vector<Col> C;
		const int n = std::max(1, int(std::round(cum.back() / (RIB * 4)))) * 4;
		size_t i = 0;
		for (int k = 0; k <= n; k++) {
			const double u = cum.back() * k / n;
			while (i + 2 < edge.size() && cum[i + 1] < u) i++;
			const double t = jmin(1, (u - cum[i]) / jmax(1e-6, cum[i + 1] - cum[i]));
			Col c;
			c.p = interp(edge[i], edge[i + 1], t); c.u = u;
			c.o = norm(lerp(out[i].x, out[i + 1].x, t), lerp(out[i].y, out[i + 1].y, t));
			const double s = lerp(sink[i], sink[i + 1], t), lies = street(c.p.x + c.o.x * THICK, c.p.y + c.o.y * THICK);
			c.top = jmax(c.p.h + s, lies) + COPING * jmin(1, s / 0.5) + 0.02;
			c.deep = c.top - c.p.h;
			auto step = [](double a, double b, double x) { const double q = jmax(0, jmin(1, (x - a) / (b - a))); return q * q * (3 - 2 * q); };
			c.cap = c.top - jmax(0.5, jmin(2.3, c.deep * 0.36));
			const double fold = k % 4 == 1 || k % 4 == 2 ? 0.13 : 0;
			c.back = (0.24 + fold) * step(2.2, 3.4, c.deep);
			c.haunch = c.cap - 0.5 * step(2.2, 3.4, c.deep) - 0.01;
			c.bench = BENCH * step(1.2, 2.4, c.deep);
			C.push_back(c);
		}
		auto at = [](const Col &c, double off, double h) { return pt(c.p.x + c.o.x * off, c.p.y + c.o.y * off, h); };
		const Pt UP = pt(0, 0, 1);
		std::vector<float> bar, ledge;
		Pts rail;
		auto flush = [&] {
			if (bar.size() >= 4) g.out.lines.push_back({ bar, THICK, -1 });
			if (ledge.size() >= 4) g.out.lines.push_back({ ledge, BENCH_W, BENCH });
			if (rail.size() > 1) railing(rail, f);
			bar.clear(); ledge.clear(); rail.clear();
		};
		for (int k = 0; k < n; k++) {
			const Col &a = C[size_t(k)], &c = C[size_t(k) + 1];
			if (jmax(a.deep, c.deep) < 0.15) continue;
			const Pt in = pt(-a.o.x, -a.o.y, 0);
			// The ribs, and the slope that brings them forward to the beam.
			patch(wall, at(a, a.back, a.p.h - 0.1), at(a, a.back, a.haunch), at(c, c.back, c.p.h - 0.1), at(c, c.back, c.haunch), a.u, c.u, a.p.h - 0.1, a.haunch, in, f);
			patch(wall, at(a, a.back, a.haunch), at(a, 0, a.cap), at(c, c.back, c.haunch), at(c, 0, c.cap), a.u, c.u, a.haunch, a.cap, pt(in.x, in.y, -1), f);
			if (k % 4) continue;
			const Col &d = C[size_t(k) + 4];
			patch(wall, at(a, 0, a.cap), at(a, 0, a.top), at(d, 0, d.cap), at(d, 0, d.top), a.u, d.u, a.cap, a.top, in, f);
			patch(wall, at(a, 0, a.top), at(a, THICK, a.top), at(d, 0, d.top), at(d, THICK, d.top), a.u, d.u, 0, THICK, UP, f);
			auto low = [&](const Col &q) { return jmin(q.top, street(q.p.x + q.o.x * THICK, q.p.y + q.o.y * THICK)) - 0.3; };
			patch(wall, at(a, THICK, low(a)), at(a, THICK, a.top), at(d, THICK, low(d)), at(d, THICK, d.top), a.u, d.u, low(a), a.top, pt(a.o.x, a.o.y, 0), f);
			if (jmax(a.bench, d.bench) > 0.03) {
				patch(foot, at(a, -BENCH_W, a.p.h - 0.1), at(a, -BENCH_W, a.p.h + a.bench), at(d, -BENCH_W, d.p.h - 0.1), at(d, -BENCH_W, d.p.h + d.bench), a.u, d.u, -0.1, a.bench, in, f);
				patch(wall, at(a, -BENCH_W, a.p.h + a.bench), at(a, 0.4, a.p.h + a.bench), at(d, -BENCH_W, d.p.h + d.bench), at(d, 0.4, d.p.h + d.bench), a.u, d.u, 0, BENCH_W + 0.4, UP, f);
			}
			if (jmin(a.deep, d.deep) < 0.7) { flush(); continue; }
			for (const Col *q : { &a, &d }) {
				if (q == &a && !bar.empty()) continue;
				const Pt m = at(*q, THICK / 2, q->top);
				bar.push_back(float(m.x)); bar.push_back(float(m.y)); rail.push_back(m);
				if (q->bench > 0.5) { const Pt l = at(*q, -BENCH_W / 2, 0); ledge.push_back(float(l.x)); ledge.push_back(float(l.y)); }
			}
		}
		flush();
	}
	// The same beam over the way in, with slanted corners below it.
	void gate(const Pt &l, const Pt &r, V2 dir, int f, bool wl, bool wr) {
		MeshBuf &b = ms.get("bridge", "concrete_smooth");
		const V2 a = norm(r.x - l.x, r.y - l.y);
		const double W = dist(l, r), T = 0.6, L = wl ? -SHELL : 0, R = W + (wr ? SHELL : 0), CUT = 0.55;
		auto at = [&](double s, double back, double h) { return pt(l.x + a.x * s - dir.x * back, l.y + a.y * s - dir.y * back, h); };
		const double bot = l.h + RAIL_CLEAR, up = jmax(street(at(L, 1, 0).x, at(L, 1, 0).y), street(at(R, 1, 0).x, at(R, 1, 0).y)), top = jmax(bot + SHELL, up) + COPING + 0.02;
		const Pt front = pt(dir.x, dir.y, 0), rear = pt(-dir.x, -dir.y, 0), UP = pt(0, 0, 1);
		// A little in front of the walls beside it; a groove parts the beam from the coping.
		const double mid = jmax(bot + 0.2, top - 0.55), D = -0.06;
		patch(b, at(L, D, bot), at(L, D, mid), at(R, D, bot), at(R, D, mid), 0, R - L, 0, mid - bot, front, f);
		patch(b, at(L, D, mid), at(L, D - 0.05, mid), at(R, D, mid), at(R, D - 0.05, mid), 0, R - L, 0, 0.05, pt(0, 0, -1), f);
		patch(b, at(L, D - 0.05, mid), at(L, D - 0.05, top), at(R, D - 0.05, mid), at(R, D - 0.05, top), 0, R - L, 0, top - mid, front, f);
		patch(b, at(L, D - 0.05, top), at(L, T, top), at(R, D - 0.05, top), at(R, T, top), 0, R - L, 0, T, UP, f);
		patch(b, at(L, T, jmin(up, bot) - 0.3), at(L, T, top), at(R, T, jmin(up, bot) - 0.3), at(R, T, top), 0, R - L, 0, 1, rear, f);
		patch(b, at(L, D, bot), at(L, T, bot), at(R, D, bot), at(R, T, bot), 0, R - L, 0, T, pt(0, 0, -1), f);
		for (int s : { 0, 1 }) if (s ? wr : wl) {
			const double in = s ? W : 0, k = s ? -1 : 1, o = s ? R : L;
			patch(b, at(o, D, l.h - 0.1), at(o, D, bot), at(in, D, l.h - 0.1), at(in, D, bot), 0, SHELL, 0, RAIL_CLEAR, front, f);
			patch(b, at(in, D, l.h - 0.1), at(in, D, bot), at(in, T, l.h - 0.1), at(in, T, bot), 0, T, 0, RAIL_CLEAR, pt(a.x * k, a.y * k, 0), f);
			const Pt p = at(in, D, bot - CUT), q = at(in, D, bot), w = at(in + k * CUT, D, bot), p1 = at(in, T, bot - CUT), w1 = at(in + k * CUT, T, bot);
			b.face({ p, q, w }, front, f);
			patch(b, p, w, p1, w1, 0, T, 0, CUT, pt(a.x * k, a.y * k, -1), f);
			b.face({ p1, at(in, T, bot), w1 }, rear, f);
		}
		railing({ at(L, 0.15, top), at(R, 0.15, top) }, f);
		const Pt p = at(L, 0.15, 0), q = at(R, 0.15, 0);
		g.out.lines.push_back({ { float(p.x), float(p.y), float(q.x), float(q.y) }, THICK, -1 });
	}
	void track(const Edge &e) {
		if (!sunk(e) || e.pts.size() < 2) return;
		const Profile &p = e.prof;
		const Pts &P = e.pts;
		const int n = int(P.size()), f = g.feat("bridge", p.tunnel ? "tunnel" : "ramp", e.way_ids[0]);
		const double H = half(p);
		Frames fr = frames(P);
		bool ends[2] = {}, mouth[2] = {}, stub[2] = {};
		for (int s : { 0, 1 }) {
			const Junction *J = net.rail.junctions.find(s ? e.b : e.a);
			const Pt &at = s ? P.back() : P.front();
			if (!J || J->ends.size() < 2) { stub[s] = p.tunnel && jmax(std::fabs(at.x), std::fabs(at.y)) < net.half - 1; ends[s] = true; continue; }
			for (const End &x : J->ends) mouth[s] = mouth[s] || (p.tunnel && !x.edge->prof.tunnel);
			ends[s] = J->ends.size() == 2;
			if (!ends[s]) continue;
			// Cut both at one angle, so that nothing gapes in a bend.
			for (const End &x : J->ends) {
				if (x.edge == &e && x.at_start == !s) continue;
				const Pts &Q = x.edge->pts;
				const V2 t = x.at_start ? norm(Q[1].x - Q[0].x, Q[1].y - Q[0].y) : norm(Q[Q.size() - 2].x - Q.back().x, Q[Q.size() - 2].y - Q.back().y);
				Frame &F = fr[s ? size_t(n) - 1 : 0];
				const double k = s ? 1 : -1;                       // along this one
				const V2 m = norm(F.tx + t.x * k, F.ty + t.y * k);
				if (m.x * F.tx + m.y * F.ty > 0.8) { F.tx = m.x; F.ty = m.y; F.nx = -m.y; F.ny = m.x; }
			}
		}
		std::vector<double> w[2] = { std::vector<double>(n, H), std::vector<double>(n, H) }, sink, along(n);
		std::vector<uint8_t> wall[2] = { std::vector<uint8_t>(n, 1), std::vector<uint8_t>(n, 1) };
		for (int i = 0; i < n; i++) { sink.push_back(P[i].sink); along[i] = i ? along[i - 1] + dist(P[i - 1], P[i]) : 0; }
		for (int i = 0; i < n; i++) for (int s : { 0, 1 }) {
			const V2 o = s ? V2{ -fr[i].nx, -fr[i].ny } : V2{ fr[i].nx, fr[i].ny };
			for (auto *it : low.query(P[i], 2 * H + 4)) {
				if (it->data == &e) continue;
				const double rx = it->b.x - it->a.x, ry = it->b.y - it->a.y, den = o.x * ry - o.y * rx;
				if (std::fabs(den) < 1e-6) continue;
				const double qx = it->a.x - P[i].x, qy = it->a.y - P[i].y, d = (qx * ry - qy * rx) / den, t = (qx * o.y - qy * o.x) / den, B = half(it->data->prof);
				if (t < -0.02 || t > 1.02 || d < -0.05 || d > H + B + 1 || std::fabs(it->a.h + (it->b.h - it->a.h) * t - P[i].h) > 1.5) continue;
				if (d < 0.15) { if (!((i == 0 && ends[0]) || (i == n - 1 && ends[1]))) wall[s][i] = 0; continue; }
				const double part = d * H / (H + B);
				if (wall[s][i] || part < w[s][i]) { w[s][i] = part; wall[s][i] = 0; }
			}
		}
		std::vector<double> nr(n);
		for (int i = 0; i < n; i++) nr[i] = -w[1][i];
		const Pts Lp = offset_pts(P, fr, w[0]), Rp = offset_pts(P, fr, nr);
		for (int s : { 0, 1 }) for (int i = 0; i + 1 < n;) {
			auto on = [&](int k) { return wall[s][k] || wall[s][k + 1]; };
			if (!on(i)) { i++; continue; }
			int j = i + 1;
			while (j + 1 < n && on(j)) j++;
			const Pts &side = s ? Rp : Lp;
			std::vector<V2> out;
			for (int k = i; k <= j; k++) out.push_back(s ? V2{ -fr[k].nx, -fr[k].ny } : V2{ fr[k].nx, fr[k].ny });
			const Pts q(side.begin() + i, side.begin() + j + 1);
			if (p.tunnel) inner(q, { along.begin() + i, along.begin() + j + 1 }, out, !s, f, true, RAIL_CLEAR, "concrete_smooth");
			else trough(q, { sink.begin() + i, sink.begin() + j + 1 }, out, f);
			if (p.tunnel) {                         // the walkway goes on inside
				MeshBuf &face = ms.get("tunnel_wall", "concrete_foot"), &walk = ms.get("tunnel_wall", "concrete_smooth");
				for (int k = i; k < j; k++) {
					const V2 a = out[size_t(k - i)], c = out[size_t(k - i) + 1];
					const Pt A = side[size_t(k)], B = side[size_t(k) + 1], Ai = pt(A.x - a.x * BENCH_W, A.y - a.y * BENCH_W, A.h), Bi = pt(B.x - c.x * BENCH_W, B.y - c.y * BENCH_W, B.h);
					patch(face, up(Ai, -0.1), up(Ai, BENCH), up(Bi, -0.1), up(Bi, BENCH), along[k], along[k + 1], -0.1, BENCH, pt(-a.x, -a.y, 0), f);
					patch(walk, up(Ai, BENCH), up(A, BENCH), up(Bi, BENCH), up(B, BENCH), along[k], along[k + 1], 0, BENCH_W, pt(0, 0, 1), f);
				}
			}
			i = j;
		}
		for (int i = 0; i + 1 < n; i++) {
			const Pt &a = P[i], &b = P[i + 1];
			if (!p.tunnel) { if (jmax(a.sink, b.sink) > 0.005) add_cut(Lp[i], Rp[i], Rp[i + 1], Lp[i + 1], a.h, b.h, false, RAIL_CLEAR, jmax(a.sink, b.sink) + 1.5); continue; }
			double lo = INF;
			for (const Pt &q : { Lp[i], Rp[i], Lp[i + 1], Rp[i + 1] }) lo = jmin(lo, street(q.x, q.y) - q.h);
			if (lo > RAIL_CLEAR + SHELL) continue;
			auto wide = [&](const Pts &S, int k, int s) { const double x = wall[s][k] ? (s ? -SHELL : SHELL) : 0; return pt(S[k].x + fr[k].nx * x, S[k].y + fr[k].ny * x, S[k].h); };
			const Pt al = wide(Lp, i, 0), ar = wide(Rp, i, 1), bl = wide(Lp, i + 1, 0), br = wide(Rp, i + 1, 1);
			add_cut(al, ar, br, bl, a.h, b.h, true, RAIL_CLEAR);
			MeshBuf &roof = ms.get("sidewalk", "bridge");
			const int k = roof.count();
			for (const Pt &q : { al, ar, br, bl }) roof.v(q.x, q.y, q.h + RAIL_CLEAR + SHELL, q.x, q.y);
			roof.t_up(k, k + 1, k + 2, f); roof.t_up(k, k + 2, k + 3, f);
		}
		if (!p.tunnel) return;
		const auto ul = [&](int i) { return Span(w[0][i], along[i]); };
		const auto ur = [&](int i) { return Span(-w[1][i], along[i]); };
		ms.get("tunnel", "bridge").strip(Lp, Rp, f, ul, ur);
		Pts cl = Lp, cr = Rp;
		for (Pts *c : { &cl, &cr }) for (Pt &q : *c) q.h += RAIL_CLEAR;
		ms.get("tunnel_wall", "concrete_smooth").strip(cl, cr, f, ul, ur, true);
		ms.get("tunnel_skin", "bridge").strip(cl, cr, f, ul, ur);
		for (int s : { 0, 1 }) {
			const int k = s ? n - 1 : 0;
			const V2 d = s ? V2{ fr[k].tx, fr[k].ty } : V2{ -fr[k].tx, -fr[k].ty };
			if (mouth[s]) gate(Lp[k], Rp[k], d, f, wall[0][k], wall[1][k]);
			// Nothing beyond: the bore is walled up, with a lamp over it.
			if (!stub[s]) continue;
			ms.get("tunnel_wall", "concrete_smooth").face({ up(Lp[k], -0.1), up(Rp[k], -0.1), up(Rp[k], RAIL_CLEAR), up(Lp[k], RAIL_CLEAR) }, pt(-d.x, -d.y, 0), f);
			const Pt m = pt(P[k].x - d.x * 0.08, P[k].y - d.y * 0.08, P[k].h);
			const V2 o{ -d.y, d.x };
			ms.get("tunnel_wall", "lamp").face({ pt(m.x - o.x * 0.6, m.y - o.y * 0.6, m.h + 3.2), pt(m.x + o.x * 0.6, m.y + o.y * 0.6, m.h + 3.2), pt(m.x + o.x * 0.6, m.y + o.y * 0.6, m.h + 3.4), pt(m.x - o.x * 0.6, m.y - o.y * 0.6, m.h + 3.4) }, pt(-d.x, -d.y, 0), f);
		}
	}
};

struct Vert { double x, y, h, u, w; };
} // namespace

bool roofed(const Junction &j) {
	for (const End &x : j.ends) if (!x.edge->prof.tunnel) return false;
	return true;
}

void emit_tunnels(Gen &g) {
	auto cuts = std::make_shared<std::vector<Quad>>();
	Work w{ g, *cuts };
	if (g.o.rail_tunnels) { w.collect(); for (const Edge &e : g.net.rail.edges) w.track(e); }
	if (!g.o.road_tunnels) { if (!cuts->empty()) g.open_cuts = cuts; return; }
	for (const Edge &e : g.net.road.edges) w.edge(e);
	for (const auto &[id, j] : g.net.road.junctions) w.junction(j);
	for (const Edge &e : g.net.path.edges) w.footpath(e);
	if (!cuts->empty()) g.open_cuts = cuts;
}
void add_open_cut(Gen &g, const Pts &quad, double floor) {
	if (!g.open_cuts) g.open_cuts = std::make_shared<std::vector<Quad>>();
	double area = 0;
	for (int i = 0; i < 4; i++) { const Pt &a = quad[i], &b = quad[(i + 1) % 4]; area += a.x * b.y - b.x * a.y; }
	Quad q;
	for (int i = 0; i < 4; i++) { const Pt &p = quad[area > 0 ? i : 3 - i]; q.p[i] = { p.x, p.y }; q.floor[i] = floor; }
	q.top = floor + 40; q.roofed = false; q.all = true;
	std::static_pointer_cast<std::vector<Quad>>(g.open_cuts)->push_back(q);
}

// Whether something set down here would hang over a ramp or an open stair.
bool over_pit(const Gen &g, double x, double y) {
	if (!g.open_cuts) return false;
	for (const Quad &q : *std::static_pointer_cast<std::vector<Quad>>(g.open_cuts)) {
		if (q.roofed || g.ground.sample(x, y) - jmin(jmin(q.floor[0], q.floor[1]), jmin(q.floor[2], q.floor[3])) < 0.3) continue;
		bool in = true;
		for (int i = 0; i < 4 && in; i++) { const V2 &a = q.p[i], &b = q.p[(i + 1) % 4]; in = (b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x) > -0.2 * jhypot(b.x - a.x, b.y - a.y); }
		if (in) return true;
	}
	return false;
}

// Takes what lies over the ramps out of the ground and all that is draped on it.
void carve_cuts(Gen &g) {
	if (!g.open_cuts) return;
	const std::vector<Quad> &cuts = *std::static_pointer_cast<std::vector<Quad>>(g.open_cuts);
	std::unordered_map<int64_t, std::vector<int>> cells;
	const double C = 12;
	auto key = [](int i, int j) { return int64_t(i) * 1000003 + j; };
	for (size_t k = 0; k < cuts.size(); k++) {
		double x0 = INF, y0 = INF, x1 = -INF, y1 = -INF;
		for (const V2 &p : cuts[k].p) { x0 = jmin(x0, p.x); x1 = jmax(x1, p.x); y0 = jmin(y0, p.y); y1 = jmax(y1, p.y); }
		for (int i = int(std::floor(x0 / C)); i <= int(std::floor(x1 / C)); i++) for (int j = int(std::floor(y0 / C)); j <= int(std::floor(y1 / C)); j++) cells[key(i, j)].push_back(int(k));
	}
	for (MeshBuf &m : g.ms.all) {
		const Str gr(m.group);
		const bool ground = gr.in({ "ground", "landcover", "landuse", "landuse_paved", "pedestrian_area", "parking_lot", "island" });
		const bool road = gr.in({ "road", "junction", "bus_lane", "parking" });
		if (!ground && !road && !gr.in({ "path", "sidewalk", "marking", "curb_shadow", "crossing", "cycleway" })) continue;
		std::vector<uint32_t> idx;
		std::vector<int> tri;
		const size_t count = m.idx.size();
		std::vector<int> hit;
		for (size_t t = 0; t < count; t += 3) {
			std::array<Vert, 3> T;
			double x0 = INF, y0 = INF, x1 = -INF, y1 = -INF;
			for (int q = 0; q < 3; q++) {
				const uint32_t v = m.idx[t + q];
				T[q] = { m.pos[v * 3], -m.pos[v * 3 + 2], m.pos[v * 3 + 1], m.uv[v * 2], m.uv[v * 2 + 1] };
				x0 = jmin(x0, T[q].x); x1 = jmax(x1, T[q].x); y0 = jmin(y0, T[q].y); y1 = jmax(y1, T[q].y);
			}
			hit.clear();
			for (int i = int(std::floor(x0 / C)); i <= int(std::floor(x1 / C)); i++) for (int j = int(std::floor(y0 / C)); j <= int(std::floor(y1 / C)); j++) if (auto it = cells.find(key(i, j)); it != cells.end()) hit.insert(hit.end(), it->second.begin(), it->second.end());
			std::sort(hit.begin(), hit.end());
			hit.erase(std::unique(hit.begin(), hit.end()), hit.end());
			using Poly = std::vector<Vert>;
			std::vector<Poly> parts{ { T[0], T[1], T[2] } };
			bool changed = false;
			for (int k : hit) {
				const Quad &Q = cuts[k];
				if (!ground && !(road ? Q.road : Q.all)) continue;
				const double lowest = std::min({ Q.floor[0], Q.floor[1], Q.floor[2], Q.floor[3] });
				std::vector<Poly> rest;
				for (Poly &p : parts) {
					// Split along each side: what is outside of one stays, the remainder is gone.
					std::vector<Poly> out;
					Poly in = p;
					for (int s = 0; s < 4 && in.size() >= 3; s++) {
						const V2 a = Q.p[s], b = Q.p[(s + 1) % 4];
						if (std::fabs(a.x - b.x) + std::fabs(a.y - b.y) < 1e-9) continue;
						auto side = [&](const Vert &v) { return (b.x - a.x) * (v.y - a.y) - (b.y - a.y) * (v.x - a.x); };
						Poly keep, off;
						for (size_t i = 0; i < in.size(); i++) {
							const Vert &u = in[i], &v = in[(i + 1) % in.size()];
							const double du = side(u), dv = side(v);
							if (du >= 0) keep.push_back(u);
							if (du <= 0) off.push_back(u);
							if ((du > 0 && dv < 0) || (du < 0 && dv > 0)) { const double r = du / (du - dv); const Vert c{ lerp(u.x, v.x, r), lerp(u.y, v.y, r), lerp(u.h, v.h, r), lerp(u.u, v.u, r), lerp(u.w, v.w, r) }; keep.push_back(c); off.push_back(c); }
						}
						auto size = [](const Poly &q) { double A = 0; for (size_t i = 0; i < q.size(); i++) { const Vert &u = q[i], &v = q[(i + 1) % q.size()]; A += u.x * v.y - v.x * u.y; } return std::fabs(A) / 2; };
						if (off.size() >= 3 && size(off) > 1e-5) out.push_back(std::move(off));
						if (keep.size() < 3 || size(keep) < 1e-5) in.clear(); else in = std::move(keep);
					}
					double h = INF;
					for (const Vert &v : in) h = jmin(h, v.h);
					if (in.size() < 3 || h > Q.top || h < lowest - 3) { rest.push_back(std::move(p)); continue; }
					changed = true;
					for (Poly &q : out) rest.push_back(std::move(q));
				}
				parts.swap(rest);
				if (parts.empty()) break;
			}
			if (!changed) { idx.insert(idx.end(), m.idx.begin() + t, m.idx.begin() + t + 3); tri.push_back(m.tri[t / 3]); continue; }
			for (const Poly &p : parts) {
				const int base = m.count();
				for (const Vert &v : p) m.v(v.x, v.y, v.h, v.u, v.w);
				for (size_t i = 1; i + 1 < p.size(); i++) { idx.insert(idx.end(), { uint32_t(base), uint32_t(base + i), uint32_t(base + i + 1) }); tri.push_back(m.tri[t / 3]); }
			}
		}
		m.idx.swap(idx); m.tri.swap(tri);
	}
}

} // namespace osmcore::gen
