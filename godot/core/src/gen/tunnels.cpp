// Road tunnels: walls and ceilings below, retaining walls beside the ramps, portals, and the cuts
// in the ground above what lies open. Groups that begin with "tunnel" are under a roof: the walk
// grid keeps them on a level of their own (world/walk_grid.h), the shader lights them by lamps.
#include "gen.h"

namespace osmcore::gen {
namespace {
constexpr double SHELL = 0.5, PARAPET = 0.95, THICK = 0.3, LAMP_EVERY = 10;

struct Quad { V2 p[4]; double floor[4], top; bool roofed, all = false; };       // convex, counter-clockwise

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
	void add_cut(const Pt &al, const Pt &ar, const Pt &br, const Pt &bl, double fa, double fb, bool roofed) {
		Quad q;
		const Pt P[4] = { al, ar, br, bl };
		const double F[4] = { fa, fa, fb, fb };
		double area = 0;
		for (int i = 0; i < 4; i++) { const Pt &a = P[i], &b = P[(i + 1) % 4]; area += a.x * b.y - b.x * a.y; }
		if (std::fabs(area) < 1e-3) return;
		for (int i = 0; i < 4; i++) { const int k = area > 0 ? i : 3 - i; q.p[i] = { P[k].x, P[k].y }; q.floor[i] = F[k]; }
		q.top = jmax(fa, fb) + (roofed ? TUNNEL_CLEAR + SHELL + 0.3 : 40); q.roofed = roofed;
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
	void inner(const Pts &edge, const std::vector<double> &along, const std::vector<V2> &out, bool left, int f, bool lamps) {
		MeshBuf &b = ms.get("tunnel_wall", "bridge");
		for (size_t i = 0; i + 1 < edge.size(); i++) {
			const Pt &a = edge[i], &c = edge[i + 1];
			const double L = dist(a, c);
			if (L < 1e-3) continue;
			quad(b, a, c, a.h - 0.1, a.h + TUNNEL_CLEAR, c.h - 0.1, c.h + TUNNEL_CLEAR, along[i], along[i + 1], !left, f);
			quad(ms.get("tunnel_skin", "bridge"), a, c, a.h - 0.1, a.h + TUNNEL_CLEAR + 0.05, c.h - 0.1, c.h + TUNNEL_CLEAR + 0.05, along[i], along[i + 1], left, f);
			const Pt ao = pt(a.x + out[i].x * SHELL, a.y + out[i].y * SHELL), co = pt(c.x + out[i + 1].x * SHELL, c.y + out[i + 1].y * SHELL);
			const double ra = a.h + TUNNEL_CLEAR + SHELL, rc = c.h + TUNNEL_CLEAR + SHELL, ga = street(ao.x, ao.y), gc = street(co.x, co.y);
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
		if (!ground && !gr.in({ "path", "sidewalk", "marking", "curb_shadow", "crossing", "cycleway" })) continue;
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
				if (!ground && !Q.all) continue;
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
