// Traffic graph from the generated network (traffic/graph.js): lanes, junction connectors
// with conflict zones and priorities, signal controllers, crosswalks, the walking graph, and
// the railway graph (traffic/rail.js).
#include "region.h"

namespace osmcore::gen {
namespace {
constexpr double ARM_OFF = 2.0, ARM_WIDTH = 3.0;      // unmarked crossing at a junction arm
constexpr double CONTROL_RANGE = 45, ZONE_W = 2.4;    // connectors closer than ZONE_W conflict
constexpr double SIG_Y = 3, SIG_AR = 2, SIG_RY = 1, SIG_PED_CLEAR = 5;

bool no_peds(Str cls) { return cls.in({ "motorway", "trunk", "motorway_link", "trunk_link" }); }
double track_w(const Cyc &q) { return q.on && !q.lane ? q.width : 0; }
bool roundabout(const Tags &t) { return t["junction"].in({ "roundabout", "circular" }); }
double hash(double n) {
	int32_t h = toint32(n) ^ int32_t(0x9e3779b9);
	h = imul(h ^ shr(h, 16), int32_t(0x85ebca6b));
	h = imul(h ^ shr(h, 13), int32_t(0xc2b2ae35));
	return double(uint32_t(h ^ shr(h, 16))) / 4294967296.0;
}
std::string base_class(const std::string &cls) { std::string s = cls; const size_t k = s.find("_link"); if (k != s.npos) s.erase(k, 5); return s; }
bool is_link(const std::string &cls) { return cls.size() >= 5 && cls.compare(cls.size() - 5, 5, "_link") == 0; }

// Speed limit in m/s from maxspeed or class defaults.
double speed_limit(const Tags &tags, const std::string &cls, const std::string &urban) {
	const std::string v = lower(trim(tags["maxspeed"]));
	size_t i = 0;
	auto digits = [&](size_t &p) { const size_t a = p; while (p < v.size() && v[p] >= '0' && v[p] <= '9') p++; return p > a; };
	if (digits(i)) {
		if (i < v.size() && v[i] == '.') { size_t j = i + 1; if (digits(j)) i = j; }
		const std::string_view unit = trim(std::string_view(v).substr(i));
		if (unit.empty() || unit == "mph" || unit == "km/h" || unit == "kmh") return (js_number(std::string_view(v).substr(0, i)) * (unit == "mph" ? 1.609 : 1)) / 3.6;
	}
	for (size_t p = v.find("zone"); p != v.npos; p = v.find("zone", p + 1)) {
		size_t a = p + 4;
		if (a < v.size() && v[a] == ':') a++;
		size_t b = a;
		if (digits(b)) return js_number(std::string_view(v).substr(a, b - a)) / 3.6;
	}
	auto has = [&](const char *s) { return v.find(s) != v.npos; };
	if (has("urban")) return 50 / 3.6;
	if (has("rural")) return 100 / 3.6;
	if (has("walk") || has("living_street")) return 7 / 3.6;
	if (tags["maxspeed"].has() && trim(tags["maxspeed"]) == "none") return 140 / 3.6;
	struct Row { const char *cls; double urban, rural; };
	static const Row T[] = { { "motorway", 120, 130 }, { "trunk", 80, 100 }, { "primary", 50, 100 }, { "secondary", 50, 90 }, { "tertiary", 50, 80 }, { "unclassified", 50, 70 }, { "residential", 30, 50 },
		{ "living_street", 7, 7 }, { "road", 30, 50 }, { "busway", 50, 60 }, { "service", 15, 20 }, { "track", 15, 25 } };
	const std::string b = base_class(cls);
	double k = 50;
	for (const Row &r : T) if (b == r.cls) k = urban == "rural" ? r.rural : r.urban;
	return (k * (is_link(cls) ? 0.8 : 1)) / 3.6;
}

// ---------- polylines ----------
Pts dedupe_keep(const Pts &p, double eps = 0.02) {
	Pts out{ p[0] };
	for (size_t i = 1; i < p.size(); i++) if (dist(p[i], out.back()) > eps) out.push_back(p[i]);
	if (out.size() == 1) { out.push_back(p.back()); out.back().x += 0.01; }
	return out;
}
// Piecewise-linear map between two monotone arclength arrays.
double map_s(const Cum &src, const Cum &dst, double s) {
	const size_t n = src.size();
	if (s <= src[0]) return dst[0] + (s - src[0]);
	if (s >= src[n - 1]) return dst[n - 1] + (s - src[n - 1]);
	size_t lo = 0, hi = n - 1;
	while (hi - lo > 1) { const size_t m = (lo + hi) >> 1; if (src[m] <= s) lo = m; else hi = m; }
	return dst[lo] + (dst[hi] - dst[lo]) * ((s - src[lo]) / jmax(src[hi] - src[lo], 1e-9));
}
Pts slice_range(const Pts &p, const Cum &cum, double s0, double s1) {
	const PtS a = point_at(p, cum, s0), b = point_at(p, cum, s1);
	Pts out{ pt(a.x, a.y, a.h) };
	for (int i = a.seg + 1; i <= b.seg; i++) if (cum[i] > s0 + 1e-3 && cum[i] < s1 - 1e-3) out.push_back(pt(p[i].x, p[i].y, p[i].h));
	out.push_back(pt(b.x, b.y, b.h));
	return out;
}
V2 heading(const Pt &a, const Pt &b) { return norm(b.x - a.x, b.y - a.y); }
double signed_angle(V2 a, V2 b) { return fd::atan2(a.x * b.y - a.y * b.x, a.x * b.x + a.y * b.y); }
// Speed limit per vertex from the lateral acceleration; empty if it never binds.
std::vector<float> curve_speeds(const Pts &p, double vmax) {
	std::vector<float> vc(p.size(), float(vmax));
	bool binding = false;
	for (size_t i = 1; i + 1 < p.size(); i++) {
		const double ang = std::fabs(signed_angle(heading(p[i - 1], p[i]), heading(p[i], p[i + 1]))), l = (dist(p[i - 1], p[i]) + dist(p[i], p[i + 1])) / 2;
		if (ang < 1e-4 || l < 1e-3) continue;
		const double v = jmax(2.5, std::sqrt(2.0 / (ang / l)));
		if (v < vmax) { vc[i] = float(v); binding = true; }
	}
	if (!binding) vc.clear();
	return vc;
}
}  // namespace
Pts bezier(const Pt &p0, V2 t0, const Pt &p1, V2 t1, double early) {
	const double c = dist(p0, p1), ang = std::fabs(signed_angle(t0, t1));
	double h0 = c / 3, h1 = c / 3;
	if (ang > 0.15) {
		const double den = t0.x * t1.y - t0.y * t1.x;
		if (std::fabs(den) > 1e-6) {
			const double dx = p1.x - p0.x, dy = p1.y - p0.y, a = (dx * t1.y - dy * t1.x) / den, b = (dx * t0.y - dy * t0.x) / den;
			if (a > 0.05 && b > 0.05 && a < 3 * c + 5 && b < 3 * c + 5) { const double k = (4.0 / 3) * fd::tan(ang / 4) / fd::tan(ang / 2); h0 = a * k; h1 = b * k; }
		}
	}
	if (ang < 0.6) { h0 = std::min(h0, early); h1 = std::min(h1, early); }
	const V2 c0{ p0.x + t0.x * h0, p0.y + t0.y * h0 }, c1{ p1.x - t1.x * h1, p1.y - t1.y * h1 };
	const int n = int(jmax(3, jmin(24, std::ceil(c / 1.2))));
	Pts out;
	for (int i = 0; i <= n; i++) {
		const double t = double(i) / n, u = 1 - t, b0 = u * u * u, b1 = 3 * u * u * t, b2 = 3 * u * t * t, b3 = t * t * t;
		out.push_back(pt(b0 * p0.x + b1 * c0.x + b2 * c1.x + b3 * p1.x, b0 * p0.y + b1 * c0.y + b2 * c1.y + b3 * p1.y, p0.h + (p1.h - p0.h) * t));
	}
	return out;
}
namespace {
// Arclength intervals where two polylines come closer than ZONE_W.
struct Zone { double a0 = INF, a1 = -INF, b0 = INF, b1 = -INF; };
bool zones(const Pts &A, const Cum &cA, const Pts &B, const Cum &cB, Zone &z) {
	struct S { double x, y, s; };
	auto sample = [](const Pts &P, const Cum &cum) {
		const double L = cum.back();
		const int n = int(jmax(2, std::ceil(L / 0.5)));
		std::vector<S> out;
		for (int i = 0; i <= n; i++) { const double s = (L * i) / n; const PtS q = point_at(P, cum, s); out.push_back({ q.x, q.y, s }); }
		return out;
	};
	const std::vector<S> sa = sample(A, cA), sb = sample(B, cB);
	z = Zone();
	for (const S &p : sa) for (const S &q : sb) if ((p.x - q.x) * (p.x - q.x) + (p.y - q.y) * (p.y - q.y) < ZONE_W * ZONE_W) { z.a0 = jmin(z.a0, p.s); z.a1 = jmax(z.a1, p.s); z.b0 = jmin(z.b0, q.s); z.b1 = jmax(z.b1, q.s); }
	return z.a0 != INF;
}
using Path = TrafficPath;
// Arclength along A where it gets more than 2.6 m away from B (both start at one point).
double separation(const Path &A, const Path &B) {
	for (double s = 0; s <= A.len; s += 0.5) {
		const PtS a = point_at(A.pts, A.cum, s);
		double best = INF;
		for (double t = jmax(0, s - 6); t <= jmin(B.len, s + 6); t += 0.5) { const PtS b = point_at(B.pts, B.cum, t); best = jmin(best, jhypot(a.x - b.x, a.y - b.y)); }
		if (best > 2.6) return s;
	}
	return A.len;
}

// Fixed-time plan with two vehicle groups (axes) and two pedestrian groups. States: 0 red,
// 1 red-amber, 2 green, 3 amber.
std::vector<Phase> junction_phases(const double (&G)[2]) {
	std::vector<Phase> ph;
	for (int g = 0; g < 2; g++) {
		auto v = [&](int s) { return g == 0 ? std::vector<int>{ s, 0 } : std::vector<int>{ 0, s }; };
		const double pg = jmax(5, G[g] - 6);
		ph.push_back({ pg, v(2), v(2) });
		ph.push_back({ G[g] - pg, v(2), { 0, 0 } });
		ph.push_back({ SIG_Y, v(3), { 0, 0 } });
		ph.push_back({ SIG_AR - SIG_RY, { 0, 0 }, { 0, 0 } });
		ph.push_back({ SIG_RY, g == 1 ? std::vector<int>{ 1, 0 } : std::vector<int>{ 0, 1 }, { 0, 0 } });
	}
	return ph;
}
std::vector<Phase> midblock_phases(double vG = 24, double pG = 9) {
	return { { vG, { 2 }, { 0 } }, { SIG_Y, { 3 }, { 0 } }, { SIG_AR, { 0 }, { 0 } }, { pG, { 0 }, { 2 } }, { SIG_PED_CLEAR - SIG_RY, { 0 }, { 0 } }, { SIG_RY, { 1 }, { 0 } } };
}
double cycle_of(const std::vector<Phase> &p) { double s = 0; for (const Phase &x : p) s += x.d; return s; }

struct Chain {                                  // a sidewalk side or a path centreline
	struct Att { double s = 0; int node = -1; Pt at; };
	Pts pts;
	Cum cum, cs;
	double len = 0, lat = 0, s0 = 0, s1 = 0;
	bool sidewalk = false;
	std::vector<Att *> att;
};
using Att = Chain::Att;

struct Builder {
	Gen &g;
	Traffic &out;
	Net &net = g.net;
	Graph &road = net.road, &path = net.path;
	const Options &o = g.o;
	const bool lh = g.style.left_hand;
	const double hc = o.curb_height, half = net.half;
	std::deque<Path> all;                       // every path made; the folded ones stay for reference
	std::vector<Path *> paths;                  // the ones that remain
	struct Rec { bool on = false; std::vector<int> fwd, bwd; };
	std::vector<Rec> lanes_of;

	// ---------- lanes ----------
	void lanes() {
		for (const Edge &e : road.edges) {
			if (!e.tp.on) continue;
			const Profile &p = e.prof;
			const double Lc = e.tp.cum.back();
			if (Lc < 0.3) continue;
			// Lanes run in the full-width window; squeezed ends belong to the junction.
			double w0 = e.tp.w0, w1 = e.tp.w1;
			if (w1 - w0 < 1) { w0 = 0; w1 = Lc; }
			const bool cut = w0 > 0.01 || w1 < Lc - 0.01;
			const Pts P = cut ? slice(e.tp.P, e.tp.cum, w0, w1) : e.tp.P;
			const Frames fr = cut ? frames(P) : e.tp.fr;
			Cum cum = cumulative(P);
			for (double &v : cum) v += w0;
			const double lw = p.travel / p.lanes, vmax = speed_limit(e.way->tags, p.cls, p.urban);
			Rec &rec = lanes_of[e.index];
			rec.on = true;
			for (bool to_end : { true, false }) {
				Span iv;
				if (!lane_interval(p, to_end, lh, iv)) continue;
				const int k = to_end ? p.lanes_fwd : p.lanes_bwd;
				const BusDir &bus = to_end ? p.bus_fwd : p.bus_bwd;
				for (int i = 0; i < k; i++) {
					all.emplace_back();
					Path &L = all.back();
					L.u = to_end ? iv.second - (i + 0.5) * lw : iv.first + (i + 0.5) * lw;
					Pts raw = offset_pts(P, fr, L.u);
					for (size_t j = 0; j < raw.size(); j++) raw[j] = pt(raw[j].x, raw[j].y, P[j].h);
					// cs: centreline arclength in travel direction; ls: the lane's own.
					L.ls = cumulative(raw); L.cs = cum;
					if (!to_end) {
						const double Lr = L.ls.back();
						std::reverse(raw.begin(), raw.end()); std::reverse(L.ls.begin(), L.ls.end()); std::reverse(L.cs.begin(), L.cs.end());
						for (double &v : L.ls) v = Lr - v;
						for (double &v : L.cs) v = Lc - v;
					}
					L.pts = dedupe_keep(raw);
					L.cum = cumulative(L.pts);
					L.len = L.cum.back();
					L.id = int(all.size()) - 1;
					L.edge = e.index; L.to_end = to_end; L.idx = i; L.n = k; L.w = lw; L.Lc = Lc;
					L.from = to_end ? e.a : e.b; L.to = to_end ? e.b : e.a;
					L.under = p.tunnel; L.cls = p.cls; L.rank = road_rank(p.cls); L.vmax = vmax; L.roundabout = roundabout(e.way->tags);
					L.bus = std::find(bus.idx.begin(), bus.idx.end(), i) != bus.idx.end() || (bus.outer > 0 && (lh ? i < bus.outer : i >= k - bus.outer));
					(to_end ? rec.fwd : rec.bwd).push_back(L.id);
				}
			}
		}
	}
	// Lane ends that run into other carriageways are cut back: the overlap then lies on
	// connectors, where conflict zones separate the vehicles.
	void trim_overlaps() {
		SegmentGrid<Path *> grid(12);
		for (Path &L : all) for (size_t k = 0; k + 1 < L.pts.size(); k++) grid.insert(L.pts[k], L.pts[k + 1], &L);
		auto deg = [&](int64_t id) { const Junction *j = road.junctions.find(id); return j ? j->ends.size() : 0; };
		auto clash = [&](const Path &L, double s, bool at_end) {
			const PtS q = point_at(L.pts, L.cum, s);
			for (auto *it : grid.query(q, 2.4)) {
				const Path &M = *it->data;
				if (&M == &L || M.edge == L.edge) continue;
				if (at_end ? M.from == L.to && deg(L.to) == 2 : M.to == L.from && deg(L.from) == 2) continue;
				const Near c = closest_on_segment(q, it->a, it->b);
				if (jhypot(c.x - q.x, c.y - q.y) > 2.3) continue;
				if (std::fabs(it->a.h + (it->b.h - it->a.h) * c.t - q.h) < 2.5) return true;
			}
			return false;
		};
		std::vector<std::pair<Path *, Span>> cuts;
		for (Path &L : all) {
			const double W = jmin(40, L.len / 2 - 0.5);
			if (W <= 0) continue;
			double c0 = 0, c1 = L.len;
			for (double s = 0; s <= W; s += 1) if (clash(L, s, false)) c0 = s + 1.0;
			for (double s = L.len; s >= L.len - W; s -= 1) if (clash(L, s, true)) c1 = jmin(c1, s - 1.0);
			// Long overlaps are parallel carriageways mapped too close together: keep.
			if (c0 > 25) c0 = 0;
			if (L.len - c1 > 25) c1 = L.len;
			if (c0 == 0 && c1 == L.len) continue;
			if (c1 - c0 < 1) { const double m = (c0 + c1) / 2; c0 = jmax(0, m - 0.5); c1 = jmin(L.len, m + 0.5); }
			cuts.push_back({ &L, { c0, c1 } });
		}
		for (auto &[L, c] : cuts) { L->pts = dedupe_keep(slice_range(L->pts, L->cum, c.first, c.second)); L->cum = cumulative(L->pts); L->len = L->cum.back(); L->cut0 = c.first; L->has_cut = true; }
	}
	// Lane arclength at a trimmed centreline arclength.
	double lane_s(const Path &L, double s) const { return jmax(0, jmin(L.len, map_s(L.cs, L.ls, L.to_end ? s : L.Lc - s) - L.cut0)); }

	// ---------- junctions ----------
	struct Arm { int k; const End *end; const Edge *e; std::vector<int> arr, dep; V2 dir; int rank; bool roundabout; };
	struct Info { const Junction *j; std::vector<Arm> arms; };
	std::vector<Info> infos;
	std::unordered_map<int64_t, int> info_at;
	struct Ctrl { int c; double theta; };
	std::unordered_map<int64_t, Ctrl> ctrl_of;
	struct Ctx { bool sig, has_major; std::vector<int> major; const std::vector<Arm> *arms; };
	std::vector<Ctx> ctxs;

	static int group_of(double theta, V2 d) {
		double x = std::fmod(std::fabs(fd::atan2(d.y, d.x) - theta), PI);
		if (x > PI / 2) x = PI - x;
		return x < PI / 4 ? 0 : 1;
	}
	// Stop line of a lane at its downstream end.
	const ControlLine *line_of(const Path &L) const {
		const Edge &e = road.edges[L.edge];
		const ControlLine *best = nullptr;
		for (const ControlLine &l : e.ctl.lines) if (l.to_end == L.to_end && (L.to_end ? e.L - l.s : l.s) <= CONTROL_RANGE && (!best || (L.to_end ? l.s > best->s : l.s < best->s))) best = &l;
		return best;
	}
	void analyse() {
		for (auto &[id, j] : road.junctions) {
			Info in{ &j, {} };
			for (size_t k = 0; k < j.ends.size(); k++) {
				const End &end = j.ends[k];
				const Rec &rec = lanes_of[end.edge->index];
				if (rec.on) in.arms.push_back({ int(k), &end, end.edge, end.at_start ? rec.bwd : rec.fwd, end.at_start ? rec.fwd : rec.bwd, end.dir, road_rank(end.edge->prof.cls), roundabout(end.edge->way->tags) });
			}
			info_at[id] = int(infos.size());
			infos.push_back(std::move(in));
		}
		// Signalised junctions; those joined by short edges share one controller.
		OrderedMap<int64_t, int64_t> parent;
		for (const Info &in : infos) {
			if (in.arms.size() < 3) continue;
			bool sig = tag(in.j->tags, "highway") == "traffic_signals";
			for (const Arm &a : in.arms) for (int id : a.arr) { const ControlLine *l = line_of(all[id]); sig = sig || (l && l->src == "traffic_signals"); }
			if (sig) parent[in.j->id] = in.j->id;
		}
		auto find = [&](int64_t x) { while (parent[x] != x) { parent[x] = parent[parent[x]]; x = parent[x]; } return x; };
		for (const Edge &e : road.edges) if (e.a != e.b && e.L < 45 && parent.has(e.a) && parent.has(e.b)) { const int64_t a = find(e.a), b = find(e.b); parent[a] = b; }
		OrderedMap<int64_t, std::vector<int64_t>> clusters;
		for (auto &p : parent) clusters[find(p.first)].push_back(p.first);
		for (auto &[root, ids] : clusters) {
			// Dominant axis: the highest-ranked external arm.
			double best = -INF, cx = 0, cy = 0;
			V2 dir;
			for (int64_t id : ids) {
				const Info &in = infos[info_at[id]];
				cx += in.j->x / double(ids.size()); cy += in.j->y / double(ids.size());
				for (const Arm &a : in.arms) {
					const int64_t other = a.end->at_start ? a.e->b : a.e->a;
					const bool internal = std::find(ids.begin(), ids.end(), other) != ids.end() && a.e->L < 45;
					const double score = a.rank * 1000 + (internal ? 0 : 500) + jmin(a.e->L, 499);
					if (score > best) { best = score; dir = a.dir; }
				}
			}
			const double theta = fd::atan2(dir.y, dir.x);
			// Green times by the busiest arm of each group.
			double rk[2] = { 0, 0 };
			for (int64_t id : ids) for (const Arm &a : infos[info_at[id]].arms) { double &r = rk[group_of(theta, a.dir)]; r = jmax(r, a.rank); }
			for (double &r : rk) r = jmax(12, jmin(22, 10 + (r - 3) * 1.5));
			Controller c{ int(out.ctrls.size()), false, cx, cy, junction_phases(rk), 0, 0, ids };
			c.cycle = cycle_of(c.phases);
			c.offset = hash(double(root)) * c.cycle;
			for (int64_t id : ids) ctrl_of[id] = { c.id, theta };
			out.ctrls.push_back(std::move(c));
		}
	}
	// Major road at unsignalised junctions: stop and give-way approaches are minor; otherwise
	// the straightest pair of highest-ranked arms. Equal low ranks: none (right before left).
	bool major_arms(const Info &in, std::vector<int> &set) const {
		const std::vector<Arm> &arms = in.arms;
		std::vector<int> minor;
		for (const Arm &a : arms) for (int id : a.arr) { const ControlLine *l = line_of(all[id]); if (l && (l->src == "stop" || l->src == "give_way")) { minor.push_back(a.k); break; } }
		if (tag(in.j->tags, "stop") == "all") return false;
		if (!minor.empty() && minor.size() < arms.size()) { for (const Arm &a : arms) if (std::find(minor.begin(), minor.end(), a.k) == minor.end()) set.push_back(a.k); return true; }
		int hi = -1, lo = 1 << 30;
		bool rb = false;
		for (const Arm &a : arms) { hi = std::max(hi, a.rank); lo = std::min(lo, a.rank); rb = rb || a.roundabout; }
		if (hi == lo && hi <= 4 && !rb) return false;
		double best = -INF;
		for (size_t x = 0; x < arms.size(); x++) for (size_t y = x + 1; y < arms.size(); y++) {
			const Arm &A = arms[x], &B = arms[y];
			const double dev = PI - std::fabs(signed_angle(A.dir, B.dir));
			if (dev > (50 * PI) / 180) continue;
			int other = -1;
			for (size_t i = 0; i < arms.size(); i++) if (i != x && i != y) other = std::max(other, arms[i].rank);
			if (std::min(A.rank, B.rank) < other - 1) continue;
			const double score = A.rank + B.rank - dev;
			if (score > best) { best = score; set = { A.k, B.k }; }
		}
		if (best > -INF) return true;
		std::vector<const Arm *> s;
		for (const Arm &a : arms) s.push_back(&a);
		std::stable_sort(s.begin(), s.end(), [](const Arm *a, const Arm *b) { return a->rank > b->rank; });
		set = { s[0]->k, s[1]->k };
		return true;
	}

	// ---------- connectors ----------
	int make_conn(int in, int to, char turn, const Arm &A, const Arm &B, bool bus_only, int ctx) {
		all.emplace_back();
		Path &C = all.back(), &I = all[in], &T = all[to];
		const Pt p0 = I.pts.back(), p1 = T.pts[0];
		const V2 t0 = heading(I.pts[I.pts.size() - 2], p0), t1 = heading(p1, T.pts[1]);
		C.pts = dedupe_keep(dist(p0, p1) < 0.05 ? Pts{ p0, pt(p0.x + t0.x * 0.05, p0.y + t0.y * 0.05, p0.h) } : bezier(p0, t0, p1, t1, I.under && T.under ? TUNNEL_TURN : INF), 0.005);
		C.cum = cumulative(C.pts);
		C.len = C.cum.back();
		C.conn = true; C.id = int(all.size()) - 1; C.src = in; C.dst = to; C.turn = turn; C.arm_in = A.k; C.arm_out = B.k; C.bus = bus_only; C.roundabout = I.roundabout; C.ctx = ctx;
		C.junction = A.end->at_start ? A.e->a : A.e->b;
		C.vmax = jmin(I.vmax, T.vmax);
		C.vc = curve_speeds(C.pts, C.vmax);
		C.rank = I.rank; C.cls = I.cls; C.under = I.under && T.under;
		C.shift = (p1.x - p0.x) * -t0.y + (p1.y - p0.y) * t0.x;
		auto it = ctrl_of.find(C.junction);
		C.group = it == ctrl_of.end() ? 0 : group_of(it->second.theta, A.dir);
		C.next = { to }; C.prev = { in };
		I.next.push_back(C.id); T.prev.push_back(C.id);
		return C.id;
	}
	void connectors() {
		ctxs.reserve(infos.size());
		for (const Info &in : infos) {
			const std::vector<Arm> &arms = in.arms;
			if (arms.size() < 2) continue;
			const bool real = arms.size() >= 3;
			auto it = ctrl_of.find(in.j->id);
			const Ctrl *sig = it == ctrl_of.end() ? nullptr : &it->second;
			Ctx ctx{ sig != nullptr, false, {}, &arms };
			if (real && !sig) ctx.has_major = major_arms(in, ctx.major);
			const int cx = int(ctxs.size());
			ctxs.push_back(std::move(ctx));
			for (const Arm &A : arms) {
				if (A.arr.empty()) continue;
				struct Move { const Arm *B; char kind; };
				std::vector<Move> moves;
				bool has_s = false;
				for (const Arm &B : arms) {
					if (&B == &A || B.dep.empty() || (in.j->merged && !in.j->reach[size_t(A.k) * in.j->ends.size() + size_t(B.k)])) continue;
					const double delta = signed_angle({ -A.dir.x, -A.dir.y }, B.dir);
					char kind = 'S';
					if (real) { if (std::fabs(delta) > (155 * PI) / 180) continue; kind = delta > (40 * PI) / 180 ? 'L' : delta < (-40 * PI) / 180 ? 'R' : 'S'; }
					moves.push_back({ &B, kind });
					has_s = has_s || kind == 'S';
				}
				const int n = int(A.arr.size());
				const EdgeSeg &seg = A.end->at_start ? A.e->segs.front() : A.e->segs.back();
				std::vector<std::string_view> tl;
				if (real) tl = turn_lanes(seg.way->tags, A.end->at_start ? !seg.fwd : seg.fwd, n);
				auto allowed = [&](int i, char kind) {
					if (!tl.empty()) { const std::vector<std::string> ks = turn_kinds(tl[i]); if (!ks.empty()) return std::find(ks.begin(), ks.end(), kind == 'S' ? "through" : kind == 'L' ? "left" : "right") != ks.end(); }
					if (n == 1 || kind == 'S') return true;
					if (!has_s) return kind == 'L' ? i <= (n + 1) / 2 - 1 : i >= n / 2;
					return kind == 'L' ? i == 0 : i == n - 1;
				};
				for (const Move &m : moves) {
					std::vector<int> src, D, buses;
					for (int i = 0; i < n; i++) if (allowed(i, m.kind)) src.push_back(A.arr[i]);
					if (src.empty()) src = m.kind == 'L' ? std::vector<int>{ A.arr[0] } : m.kind == 'R' ? std::vector<int>{ A.arr[n - 1] } : A.arr;
					for (int id : m.B->dep) (all[id].bus ? buses : D).push_back(id);
					const bool mixed = !D.empty() && !buses.empty();
					if (D.empty()) D = m.B->dep;
					const int a = int(src.size()), d = int(D.size());
					for (int i = 0; i < a; i++) {
						int t;
						if (m.kind == 'L') t = std::min(i, d - 1);
						else if (m.kind == 'R') t = std::max(0, d - a + i);
						else if (a <= d) t = lh ? i : d - a + i;
						else t = std::min(d - 1, std::max(0, int(mround(((i + 0.5) * d) / a - 0.5))));
						make_conn(src[i], D[t], m.kind, A, *m.B, false, cx);
					}
					// Bus-only connector into bus lanes from the outermost source lane.
					if (mixed) for (int t : buses) make_conn(lh ? src.front() : src.back(), t, m.kind, A, *m.B, true, cx);
				}
			}
			for (const Arm &A : arms) for (int id : A.arr) {
				Path &L = all[id];
				const ControlLine *l = line_of(L);
				double stop = real ? L.len - 0.5 : L.len;
				if (l && real) stop = jmin(stop, lane_s(L, l->s - road.edges[L.edge].tp.tA));
				L.stop_s = jmax(jmin(0.3, L.len), stop);
				L.controlled = true;
				L.ctl = !real ? "" : sig ? "signal" : l && (l->src == "stop" || l->src == "give_way") ? l->src : "";
				L.has_junction = real; L.junction = in.j->id;
				if (sig) { L.has_sig = true; L.sig = { sig->c, group_of(sig->theta, A.dir) }; }
			}
			// Signal heads: one per approach at the outer curb, at the stop line.
			if (sig) for (const Arm &A : arms) {
				if (A.arr.empty()) continue;
				const Path &L = all[A.arr[lh ? 0 : A.arr.size() - 1]];
				const Profile &p = A.e->prof;
				const PtS q = point_at(L.pts, L.cum, L.stop_s);
				const V2 t = heading(L.pts[std::max(0, q.seg)], L.pts[std::min(int(L.pts.size()) - 1, q.seg + 1)]), side = lh ? V2{ -t.y, t.x } : V2{ t.y, -t.x };
				const int outer = L.to_end != lh ? -1 : 1;
				const double off = std::fabs((outer < 0 ? p.hwR : p.hwL) * outer - L.u) + 0.6;
				SignalHead hd{ q.x + side.x * off, q.y + side.y * off, q.h + hc, fd::atan2(-t.y, -t.x), sig->c, L.sig.g, 0 };
				if (g.region && g.region->far_signals) beyond(hd, { q.x, q.y }, t, side, V2{ in.j->x, in.j->y }, off - 0.6);
				out.heads.push_back(hd);
			}
		}
		for (Path &P : all) if (!P.conn) P.vc = curve_speeds(P.pts, P.vmax);
	}
	// Traffic lights as in America: on the other side of the junction, on an arm over the lanes they are for.
	std::unique_ptr<SegmentGrid<double>> lanes_;
	void beyond(SignalHead &h, V2 stop, V2 t, V2 side, V2 middle, double lane) {
		if (!lanes_) {
			lanes_ = std::make_unique<SegmentGrid<double>>(30);
			for (const Edge &e : g.net.road.edges) if (!e.prof.tunnel) for (size_t k = 0; k + 1 < e.pts.size(); k++) lanes_->insert(e.pts[k], e.pts[k + 1], jmax(e.prof.hwL, e.prof.hwR));
		}
		auto street = [&](double x, double y) { for (auto *it : lanes_->query(x, y, 25)) { const Near c = closest_on_segment(x, y, it->a, it->b); if (jhypot(c.x - x, c.y - y) < it->data + 0.45) return true; } return false; };
		const double D = (middle.x - stop.x) * t.x + (middle.y - stop.y) * t.y;
		if (D < 2 || D > 26) return;
		for (double d = 2 * D; d < 2 * D + 7; d += 1.5) for (double off = lane + 0.6; off < lane + 6.5; off += 0.5) {
			const double x = stop.x + t.x * d + side.x * off, y = stop.y + t.y * d + side.y * off;
			if (street(x, y)) continue;
			h.x = x; h.y = y;
			h.arm = (lh ? -1 : 1) * jmin(9.0, off + 0.2);
			return;
		}
	}
	// Which of two connectors at the same junction yields (true: C yields to D).
	bool yields(const Path &C, const Path &D) const {
		const Ctx &ctx = ctxs[C.ctx];
		auto priority = [&](const Path &X) {
			if (ctx.sig) return 0;
			if (X.roundabout) return 3;
			return ctx.has_major && std::find(ctx.major.begin(), ctx.major.end(), X.arm_in) != ctx.major.end() ? 2 : 0;
		};
		const int pc = priority(C), pd = priority(D);
		if (pc != pd) return pc < pd;
		if (C.arm_in == D.arm_in) {
			// Lane drop or merge from the same approach: the straighter path keeps priority.
			const double sc = std::fabs(C.shift), sd = std::fabs(D.shift);
			return sc > sd || (sc == sd && C.src > D.src);
		}
		const char cross = lh ? 'R' : 'L';          // the turn across oncoming traffic
		if ((C.turn == cross) != (D.turn == cross)) return C.turn == cross;
		// Right before left (left before right in left-hand traffic); ties by arm index.
		auto arm = [&](int k) -> const Arm & { for (const Arm &a : *ctx.arms) if (a.k == k) return a; return ctx.arms->front(); };
		const Arm &a = arm(C.arm_in), &b = arm(D.arm_in);
		auto side = [&](const Arm &A, const Arm &B) { const double s = -A.dir.x * B.dir.y + A.dir.y * B.dir.x; return lh ? s > 0 : s < 0; };
		const bool d_right = side(a, b), c_right = side(b, a);
		return d_right != c_right ? d_right : C.arm_in < D.arm_in;
	}
	void sources() {
		static const std::pair<const char *, double> RATE[] = { { "motorway", 0.35 }, { "trunk", 0.25 }, { "primary", 0.17 }, { "secondary", 0.12 }, { "tertiary", 0.08 }, { "unclassified", 0.04 }, { "residential", 0.03 },
			{ "living_street", 0.008 }, { "road", 0.02 }, { "busway", 0.015 }, { "service", 0.01 }, { "track", 0.004 } };
		auto boundary = [&](const Junction *j) { return j && jmax(std::fabs(j->x), std::fabs(j->y)) > half - 4; };
		for (Path &L : all) {
			if (L.conn) continue;
			const Junction *jf = road.junctions.find(L.from), *jt = road.junctions.find(L.to);
			double base = 0.03;
			for (auto &r : RATE) if (base_class(L.cls) == r.first) base = r.second;
			if (jf && jf->ends.size() == 1) L.source = (boundary(jf) ? 1 : 0.12) * base * (is_link(L.cls) ? 0.5 : 1);
			if (L.next.empty()) L.sink = boundary(jt) || !jt || jt->ends.size() > 1 ? 1 : 2;   // 2: dead end inside (park)
		}
	}

	// ---------- fold tiny lanes into connectors ----------
	// Lanes shorter than a car between closely spaced junction nodes become part of combined
	// connectors, so a junction cluster is crossed in one decision with one set of zones.
	void fold() {
		std::unordered_set<int> dead;
		struct Ref { int cw; Crosswalk::Path e; };
		std::unordered_map<int, std::vector<Ref>> refs;
		for (const Crosswalk &cw : out.crosswalks) for (const auto &e : cw.paths) refs[e.p].push_back({ cw.id, e });
		auto combine = [&](int a, int t, int b) {
			const Path &A = all[a], &T = all[t], &B = all[b];
			const double delta = signed_angle(heading(A.pts[0], A.pts[1]), heading(B.pts[B.pts.size() - 2], B.pts.back()));
			if (std::fabs(delta) > (150 * PI) / 180) return;        // no U-turns through junction clusters
			Path C = A;
			for (const Path *X : { &T, &B }) for (const Pt &q : X->pts) if (dist(q, C.pts.back()) > 0.01) C.pts.push_back(q);
			C.pts = dedupe_keep(C.pts, 0.005);
			C.cum = cumulative(C.pts);
			C.len = C.cum.back();
			C.id = int(all.size());
			C.dst = B.dst;
			C.turn = delta > (40 * PI) / 180 ? 'L' : delta < (-40 * PI) / 180 ? 'R' : 'S';
			C.vmax = jmin(jmin(A.vmax, T.vmax), B.vmax);
			C.vc = curve_speeds(C.pts, C.vmax);
			C.bus = A.bus || B.bus;
			C.next = { B.dst }; C.prev = { A.src };
			C.conflicts.clear(); C.parts.clear();
			const double off_t = A.len, off_b = A.len + T.len;
			auto part = [&](const Path &X, double off) {
				if (X.parts.empty()) C.parts.push_back({ X.id, -1, 0 + off, X.len });
				else for (Path::Part q : X.parts) { q.off += off; C.parts.push_back(q); }
			};
			part(A, 0); C.parts.push_back({ -1, T.id, off_t, T.len }); part(B, off_b);
			for (auto [X, off] : { std::pair(&T, off_t), std::pair(&B, off_b) }) {
				for (Path::Cross c : X->cws) { c.s += off; C.cws.push_back(c); }
				for (Path::Stop c : X->stops) { c.s += off; C.stops.push_back(c); }
			}
			all[A.src].next.push_back(C.id); all[B.dst].prev.push_back(C.id);
			for (auto [id, off] : { std::pair(a, 0.0), std::pair(t, off_t), std::pair(b, off_b) }) {
				auto it = refs.find(id);
				if (it == refs.end()) continue;
				const std::vector<Ref> list = it->second;
				for (Ref r : list) { r.e.p = C.id; r.e.s += off; out.crosswalks[r.cw].paths.push_back(r.e); refs[C.id].push_back(r); }
			}
			all.push_back(std::move(C));
		};
		auto alive = [&](const std::vector<int> &v) { std::vector<int> r; for (int id : v) if (!dead.count(id)) r.push_back(id); return r; };
		auto drop = [](std::vector<int> &v, int id) { v.erase(std::remove(v.begin(), v.end(), id), v.end()); };
		for (int pass = 0; pass < 6; pass++) {
			bool changed = false;
			for (size_t i = 0; i < all.size(); i++) {
				const Path &T = all[i];
				const int t = int(i);
				if (T.conn || dead.count(t) || T.len >= 6 || T.prev.empty() || T.next.empty()) continue;
				const std::vector<int> As = alive(T.prev), Bs = alive(T.next);
				if (As.empty() || Bs.empty()) continue;
				bool big = false;
				for (int a : As) big = big || all[a].len > 120 || all[a].parts.size() > 9;
				if (big) continue;
				for (int a : As) for (int b : Bs) if (all[a].src != t && all[b].dst != t && all[a].src != all[b].dst) combine(a, t, b);     // no loops
				for (int a : As) { drop(all[all[a].src].next, a); dead.insert(a); }
				for (int b : Bs) { drop(all[all[b].dst].prev, b); dead.insert(b); }
				dead.insert(t);
				changed = true;
			}
			if (!changed) break;
		}
		// Reindex without the folded paths.
		std::vector<int> remap(all.size(), -1);
		for (Path &P : all) if (!dead.count(P.id)) { remap[P.id] = int(paths.size()); paths.push_back(&P); }
		auto move = [&](std::vector<int> &v) { std::vector<int> r; for (int id : v) if (remap[id] >= 0) r.push_back(remap[id]); v = std::move(r); };
		for (Path *P : paths) { move(P->next); move(P->prev); if (P->conn) { P->src = remap[P->src]; P->dst = remap[P->dst]; } }
		for (Crosswalk &cw : out.crosswalks) { std::vector<Crosswalk::Path> r; for (auto e : cw.paths) if (remap[e.p] >= 0) { e.p = remap[e.p]; r.push_back(e); } cw.paths = std::move(r); }
		for (size_t i = 0; i < paths.size(); i++) paths[i]->id = int(i);
		// Lanes that lost every continuation (only U-turns ahead) end the trip there.
		for (Path *L : paths) if (!L->conn && L->next.empty() && !L->sink) L->sink = 1;
	}

	// ---------- conflict zones ----------
	void conflicts() {
		OrderedMap<int64_t, std::vector<Path *>> grid;
		std::vector<Path *> conns;
		const double cell = 25;
		for (Path *C : paths) {
			if (!C->conn) continue;
			conns.push_back(C);
			const Bounds b = C->bb = bounds(C->pts);
			for (int i = int(std::floor((b.x0 - ZONE_W) / cell)); i <= std::floor((b.x1 + ZONE_W) / cell); i++) for (int j = int(std::floor((b.y0 - ZONE_W) / cell)); j <= std::floor((b.y1 + ZONE_W) / cell); j++) grid[int64_t(i) * 100003 + j].push_back(C);
		}
		auto piece = [&](const Path &C, double s) -> const Path * {
			if (C.parts.empty()) return &C;
			for (const auto &q : C.parts) if (s >= q.off - 1e-6 && s <= q.off + q.len + 1e-6) return q.conn >= 0 ? &all[q.conn] : nullptr;
			return nullptr;
		};
		std::unordered_set<int64_t> done;
		for (auto &[_, list] : grid) for (size_t x = 0; x < list.size(); x++) for (size_t y = x + 1; y < list.size(); y++) {
			Path *C = list[x], *D = list[y];
			if (C->id > D->id) std::swap(C, D);
			if (!done.insert(int64_t(C->id) << 32 | D->id).second) continue;
			const Bounds &a = C->bb, &b = D->bb;
			if (!(a.x0 - ZONE_W <= b.x1 && b.x0 - ZONE_W <= a.x1 && a.y0 - ZONE_W <= b.y1 && b.y0 - ZONE_W <= a.y1)) continue;
			if (std::fabs(C->pts[0].h - D->pts[0].h) > 3 && std::fabs(C->pts.back().h - D->pts.back().h) > 3) continue;
			Zone z;
			if (C->src == D->src) {
				// Same start: only where they meet again after separating.
				const double dc = separation(*C, *D), dd = separation(*D, *C);
				if (dc >= C->len - 1 || dd >= D->len - 1) continue;
				const Pts tc = slice_range(C->pts, C->cum, dc + 1, C->len), td = slice_range(D->pts, D->cum, dd + 1, D->len);
				if (!zones(tc, cumulative(tc), td, cumulative(td), z)) continue;
				z = { z.a0 + dc + 1, z.a1 + dc + 1, z.b0 + dd + 1, z.b1 + dd + 1 };
			} else if (!zones(C->pts, C->cum, D->pts, D->cum, z)) continue;
			const Path &sc = *paths[C->src], &sd = *paths[D->src];
			const bool sig = sc.has_sig && sd.has_sig && sc.sig.c == sd.sig.c && sc.sig.g != sd.sig.g;
			bool cy = false;
			if (!sig) {
				const Path *pc = piece(*C, (z.a0 + z.a1) / 2), *pd = piece(*D, (z.b0 + z.b1) / 2);
				if (pc && pd && pc->ctx == pd->ctx && pc != pd) cy = yields(*pc, *pd);
				else if (C->rank != D->rank) cy = C->rank < D->rank;
				else { const double fc = z.a0 / C->len, fd_ = z.b0 / D->len; cy = fc < fd_ || (fc == fd_ && C->id < D->id); }   // the one deeper inside keeps going
			}
			C->conflicts.push_back({ D->id, z.a0, z.a1, z.b0, z.b1, !sig && cy, sig });
			D->conflicts.push_back({ C->id, z.b0, z.b1, z.a0, z.a1, !sig && !cy, sig });
		}
		// Connectors that sweep over other lanes yield to them.
		SegmentGrid<Path *> lgrid(12);
		for (Path *L : paths) if (!L->conn) for (size_t k = 0; k + 1 < L->pts.size(); k++) lgrid.insert(L->pts[k], L->pts[k + 1], L);
		for (Path *C : conns) {
			OrderedSet<Path *> near;
			for (const Pt &q : C->pts) for (auto *it : lgrid.query(q, ZONE_W)) near.add(it->data);
			const Path *S = paths[C->src], *T = paths[C->dst];
			for (Path *L : near.list) {
				if (L->edge == S->edge || L->edge == T->edge) continue;
				const Bounds &b = C->bb;
				const double m = ZONE_W + 0.5;
				double s0 = INF, s1 = -INF;
				for (size_t k = 0; k + 1 < L->pts.size(); k++) {
					const Pt &p = L->pts[k], &q = L->pts[k + 1];
					if (jmax(p.x, q.x) < b.x0 - m || jmin(p.x, q.x) > b.x1 + m || jmax(p.y, q.y) < b.y0 - m || jmin(p.y, q.y) > b.y1 + m) continue;
					s0 = jmin(s0, L->cum[k]); s1 = jmax(s1, L->cum[k + 1]);
				}
				if (!(s1 > s0)) continue;
				const Pts part = slice_range(L->pts, L->cum, s0, s1);
				const Cum cum = cumulative(part);
				Zone z;
				if (!zones(C->pts, C->cum, part, cum, z) || std::fabs(point_at(C->pts, C->cum, z.a0).h - point_at(part, cum, z.b0).h) > 2.5) continue;
				C->conflicts.push_back({ L->id, z.a0, z.a1, z.b0 + s0, z.b1 + s0, 1, 0 });
				L->conflicts.push_back({ C->id, z.b0 + s0, z.b1 + s0, z.a0, z.a1, 0, 0 });
			}
		}
	}

	// ---------- pedestrian graph ----------
	// Chains get nodes at their ends and at every attachment point; crosswalks, corner links
	// and snaps join them.
	struct ChainAt { Chain *ch; int k; };
	std::deque<Chain> chains;
	std::vector<std::vector<Chain *>> side_chains;          // edge * 2 + side (0 left, 1 right)
	std::vector<Chain *> path_chains;
	SegmentGrid<ChainAt> grid{ 20 };
	std::deque<Att> atts;
	std::vector<Att *> free_nodes;
	struct Extra { Att *a, *b; Pts pts; int cw; };
	std::vector<Extra> extra;
	struct Side { Att *a, *b; };
	std::vector<Side> cw_ends;
	std::unordered_map<std::string, int> cw_at;
	std::vector<std::vector<int>> edge_cw;
	std::unordered_map<int64_t, int> mid_ctrl;
	struct OnRoad { const Edge *e; double s; };
	std::unordered_map<int64_t, std::vector<OnRoad>> node_on_road;

	Chain *add_chain(const Pts &p, const Cum *cs) {
		// Points that coincide are dropped, with their centreline arclengths.
		Chain c;
		c.pts.push_back(p[0]);
		if (cs) c.cs.push_back((*cs)[0]);
		for (size_t i = 1; i < p.size(); i++) if (dist(p[i], c.pts.back()) > 0.02) { c.pts.push_back(p[i]); if (cs) c.cs.push_back((*cs)[i]); }
		if (c.pts.size() < 2) return nullptr;
		c.cum = cumulative(c.pts);
		c.len = c.cum.back();
		chains.push_back(std::move(c));
		Chain *ch = &chains.back();
		for (size_t k = 0; k + 1 < ch->pts.size(); k++) grid.insert(ch->pts[k], ch->pts[k + 1], { ch, int(k) });
		return ch;
	}
	Att *attach(Chain *ch, double s) { atts.push_back({ jmax(0, jmin(ch->len, s)), -1, {} }); ch->att.push_back(&atts.back()); return &atts.back(); }
	Att *free_node(const Pt &q) { atts.push_back({ 0, -1, q }); free_nodes.push_back(&atts.back()); return &atts.back(); }
	void link(Att *a, Att *b, Pts pts = {}, int cw = -1) { extra.push_back({ a, b, std::move(pts), cw }); }
	Chain *side_chain(int edge, int side, double s) { for (Chain *c : side_chains[edge * 2 + side]) if (s >= c->s0 - 0.5 && s <= c->s1 + 0.5) return c; return nullptr; }
	template <class F>
	Att *snap(const Pt &q, double r, F skip) {
		Chain *best = nullptr;
		double bd = r, bs = 0;
		for (auto *it : grid.query(q, r)) {
			Chain *ch = it->data.ch;
			if (skip(*ch)) continue;
			const Near c = closest_on_segment(q, it->a, it->b);
			const double d = jhypot(c.x - q.x, c.y - q.y);
			if (d < bd) { bd = d; best = ch; const int k = it->data.k; bs = ch->cum[k] + c.t * (ch->cum[k + 1] - ch->cum[k]); }
		}
		return best ? attach(best, bs) : nullptr;
	}
	const OnRoad *road_spot(int64_t id) const {
		auto it = node_on_road.find(id);
		if (it == node_on_road.end()) return nullptr;
		for (const OnRoad &x : it->second) if (x.s > 0.31 && x.s < x.e->tp.cum.back() - 0.31) return &x;
		return &it->second[0];
	}
	Controller &mid_controller(double x, double y, std::vector<Phase> ph, double seed) {
		out.ctrls.push_back({ int(out.ctrls.size()), true, x, y, std::move(ph), 0, 0, {} });
		out.ctrls.back().cycle = cycle_of(out.ctrls.back().phases);
		out.ctrls.back().offset = hash(seed) * 40;
		return out.ctrls.back();
	}
	bool cw_near(int edge, double s, double r) const { for (int i : edge_cw[edge]) if (std::fabs(out.crosswalks[i].s - s) < r) return true; return false; }

	// Crosswalk across road edge e at trimmed centreline arclength s; node 0: none.
	int crosswalk(const Edge &e, double s, std::string kind, double w, int64_t node) {
		const std::string key = std::to_string(e.index) + ":" + num_str(mround(s));
		auto known = cw_at.find(key);
		if (known != cw_at.end()) return known->second;
		const Profile &p = e.prof;
		const Pts &P = e.tp.P;
		const Cum &cum = e.tp.cum;
		const PtS q = point_at(P, cum, s);
		const V2 t = heading(P[q.seg], P[std::min(q.seg + 1, int(P.size()) - 1)]);
		const double nx = -t.y, ny = t.x;
		struct Kerb { Att *a; double lat; };
		auto side_node = [&](int side) {
			Chain *ch = (side ? p.right : p.left).has ? side_chain(e.index, side, s) : nullptr;
			if (ch) return Kerb{ attach(ch, jmax(0, jmin(ch->len, map_s(ch->cs, ch->cum, s)))), std::fabs(ch->lat) };
			const int sgn = side ? -1 : 1;
			const double lat = (side ? p.hwR : p.hwL) + 1.0;
			const Pt pos = pt(q.x + nx * sgn * lat, q.y + ny * sgn * lat, q.h + hc);
			Att *a = free_node(pos), *nb = snap(pos, 4, [](const Chain &) { return false; });
			if (nb) link(a, nb);
			return Kerb{ a, lat };
		};
		const Kerb A = side_node(0), B = side_node(1);
		auto at = [&](double lat, double h) { return pt(q.x + nx * lat, q.y + ny * lat, h); };
		Crosswalk cw;
		cw.id = int(out.crosswalks.size()); cw.kind = kind; cw.edge = e.index; cw.s = s; cw.w = w; cw.x = q.x; cw.y = q.y; cw.h = q.h; cw.lat_a = A.lat; cw.lat_b = B.lat; cw.has_node = node != 0; cw.node = node; cw.tx = t.x; cw.ty = t.y;
		const Rec &rec = lanes_of[e.index];
		for (auto *list : { &rec.fwd, &rec.bwd }) for (int id : *list) {
			Path &L = all[id];
			const double ls = lane_s(L, s);
			L.cws.push_back({ cw.id, ls, w, A.lat - L.u, L.w / 2 });
			cw.paths.push_back({ id, ls, A.lat - L.u, L.w / 2 });
		}
		// Signal control: a signalised junction within range, or its own.
		const Ctrl *sj = nullptr;
		V2 sdir;
		bool aimed = false;
		if (kind == "signal" || !ctrl_of.empty()) for (bool at_start : { true, false }) {
			const int64_t jid = at_start ? e.a : e.b;
			auto it = ctrl_of.find(jid);
			if (it == ctrl_of.end() || !((at_start ? s : cum.back() - s) < CONTROL_RANGE)) continue;
			sj = &it->second;
			for (const End &x : road.junctions.find(jid)->ends) if (x.edge == &e && x.at_start == at_start) { sdir = x.dir; aimed = x.solved; break; }
			break;
		}
		if (sj && aimed && (kind == "signal" || kind == "arm")) { cw.has_ctl = true; cw.ctl = { sj->c, 1 - group_of(sj->theta, sdir) }; cw.kind = "signal"; }
		else if (kind == "signal") {
			const int c = mid_controller(q.x, q.y, midblock_phases(), node ? double(node) : double(out.ctrls.size())).id;
			if (node) mid_ctrl[node] = c;
			cw.has_ctl = true; cw.ctl = { c, 0 };
			for (const auto &pr : cw.paths) all[pr.p].stops.push_back({ jmax(0.2, pr.s - w / 2 - 1.2), c, 0 });
			// Vehicle heads per direction at the outer curb.
			for (bool to_end : { true, false }) {
				if ((to_end ? rec.fwd : rec.bwd).empty()) continue;
				const int outer = to_end == lh ? 1 : -1;
				const PtS b = point_at(P, cum, jmax(0, jmin(cum.back(), s + (to_end ? -(w / 2 + 1.2) : (w / 2 + 1.2)))));
				const double lat = outer * ((outer > 0 ? p.hwL : p.hwR) + 0.6);
				const V2 d = to_end ? t : V2{ -t.x, -t.y };
				out.heads.push_back({ b.x + nx * lat, b.y + ny * lat, b.h + hc, fd::atan2(-d.y, -d.x), c, 0, 0 });
			}
		}
		if (cw.has_ctl) for (auto [lat, sgn] : { std::pair(A.lat, 1), std::pair(-B.lat, -1) }) {
			const Pt k = at(lat, 0);
			out.heads.push_back({ k.x + t.x * (w / 2 + 0.3), k.y + t.y * (w / 2 + 0.3), q.h + hc, fd::atan2(-ny * sgn, -nx * sgn), cw.ctl.c, cw.ctl.g, 1 });
		}
		link(A.a, B.a, { at(p.hwL + 0.15, q.h + hc), at(p.hwL - 0.15, q.h), at(-p.hwR + 0.15, q.h), at(-p.hwR - 0.15, q.h + hc) }, cw.id);
		cw_at[key] = cw.id;
		edge_cw[e.index].push_back(cw.id);
		cw_ends.push_back({ A.a, B.a });
		out.crosswalks.push_back(std::move(cw));
		return int(out.crosswalks.size()) - 1;
	}
	static const char *kind_of(const Tags *tags) {
		if (!tags) return "plain";
		const Tags &t = *tags;
		const Str c = t["crossing"], hw = t["highway"];
		if (hw != "crossing" && t["footway"] != "crossing" && t["cycleway"] != "crossing" && !c) return "plain";
		if (c == "traffic_signals" || t["crossing:signals"] == "yes" || hw == "traffic_signals" || t["crossing_ref"].in({ "pelican", "toucan", "puffin" })) return "signal";
		return c.in({ "unmarked", "informal", "no" }) || crossing_style(t) == "none" ? "plain" : "zebra";
	}

	void pedestrians() {
		side_chains.resize(road.edges.size() * 2);
		path_chains.resize(path.edges.size());
		edge_cw.resize(road.edges.size());
		for (const Edge &e : road.edges) {
			const Profile &p = e.prof;
			if (!e.tp.on || no_peds(p.cls)) continue;
			const Trimmed &T = e.tp;
			for (int side : { 0, 1 }) {
				const Walk &sw = side ? p.right : p.left;
				if (!sw.has) continue;
				const std::vector<uint8_t> &ok = side ? T.swR : T.swL;
				const double lat = (side ? -1 : 1) * ((side ? p.hwR : p.hwL) + track_w(side ? p.cycR : p.cycL) + sw.width / 2);
				Pts O = offset_pts(T.P, T.fr, lat);
				const int n = int(T.P.size());
				if (!(side ? e.flareR : e.flareL).empty()) {
					std::vector<double> v;
					for (int i = 0; i < n; i++) v.push_back(lat + (side ? -1 : 1) * jmax(0, (side ? T.bR : T.bL)[i] - (side ? p.hwR : p.hwL)));
					O = offset_pts(T.P, T.fr, v);
				}
				for (int i = 0; i < n; i++) O[i] = pt(O[i].x, O[i].y, T.P[i].h + hc);
				for (int i = 0, i0 = -1; i <= n; i++) {         // runs where the sidewalk exists
					if (i < n && ok[i]) { if (i0 < 0) i0 = i; continue; }
					if (i0 >= 0 && i - 1 > i0) {
						const Cum cs(T.cum.begin() + i0, T.cum.begin() + i);
						if (Chain *c = add_chain(Pts(O.begin() + i0, O.begin() + i), &cs)) { c->sidewalk = true; c->lat = lat; c->s0 = cs.front(); c->s1 = cs.back(); side_chains[e.index * 2 + side].push_back(c); }
					}
					i0 = -1;
				}
			}
		}
		for (const Edge &e : path.edges) if (e.tp.on) { Pts P; for (const Pt &q : e.tp.P) P.push_back(pt(q.x, q.y, q.h)); path_chains[e.index] = add_chain(P, nullptr); }

		// Corner links around road junctions.
		for (auto &[id, j] : road.junctions) if (j.solved) for (const Corner &c : j.sol.corners) {
			if (!c.sidewalk && !c.joint) continue;
			const End &ei = j.ends[c.i], &ej = j.ends[c.j];
			if (!ei.edge->tp.on || !ej.edge->tp.on || !ei.cap.on || !ej.cap.on) continue;
			const double Li = ei.edge->tp.cum.back(), Lj = ej.edge->tp.cum.back();
			Chain *ci = side_chain(ei.edge->index, ei.at_start ? 0 : 1, ei.at_start ? 0 : Li), *cj = side_chain(ej.edge->index, ej.at_start ? 1 : 0, ej.at_start ? 0 : Lj);
			if (!ci || !cj || (ei.at_start ? ci->s0 : Li - ci->s1) > 0.6 || (ej.at_start ? cj->s0 : Lj - cj->s1) > 0.6) continue;
			Att *a = attach(ci, ei.at_start ? 0 : ci->len), *b = attach(cj, ej.at_start ? 0 : cj->len);
			Pts mid;
			if (c.sidewalk && !c.arc.empty() && !c.outer.empty()) { const Pt &m = c.arc[c.arc.size() / 2], &n = c.outer[c.outer.size() / 2]; mid.push_back(pt((m.x + n.x) / 2, (m.y + n.y) / 2, (m.h + n.h) / 2 + hc)); }
			link(a, b, std::move(mid));
		}
		// Path ends: path junctions, road nodes (snap to sidewalks), dead ends.
		std::unordered_map<int64_t, Att *> centre;
		struct PathEnd { Att *a; Pt q; };
		OrderedMap<int64_t, std::vector<PathEnd>> at_road;
		for (const Edge &e : path.edges) {
			Chain *ch = path_chains[e.index];
			if (!ch) continue;
			for (bool at_start : { true, false }) {
				const int64_t id = at_start ? e.a : e.b;
				Att *a = attach(ch, at_start ? 0 : ch->len);
				const Pt q = at_start ? ch->pts.front() : ch->pts.back();
				if (net.road_info.has(id)) {
					at_road[id].push_back({ a, q });
					if (Att *nb = snap(q, 4.5, [&](const Chain &c) { return &c == ch || !c.sidewalk; })) link(a, nb);
					continue;
				}
				const Junction *J = path.junctions.find(id);
				if (J && J->ends.size() >= 2) { Att *&n = centre[id]; if (!n) n = free_node(pt(J->x, J->y, q.h)); link(a, n); }
				else if (Att *nb = snap(q, 6, [&](const Chain &c) { return &c == ch; })) link(a, nb);
			}
		}

		// ---------- crosswalks ----------
		for (const Edge &e : road.edges) {
			if (!e.tp.on) continue;
			const double Lt = e.tp.cum.back();
			for (size_t k = 0; k < e.pts.size(); k++) {
				const double s = e.cum[k] - e.tp.tA;
				if (e.pts[k].id > 0 && !(s < -0.01 || s > Lt + 0.01)) node_on_road[e.pts[k].id].push_back({ &e, jmax(0.3, jmin(Lt - 0.3, s)) });
			}
		}
		struct OnPath { Chain *ch; double s; };
		std::unordered_map<int64_t, OnPath> path_node;
		for (const Edge &e : path.edges) if (Chain *ch = path_chains[e.index]) for (size_t k = 0; k < e.pts.size(); k++) if (e.pts[k].id > 0) path_node[e.pts[k].id] = { ch, e.cum[k] - e.tp.tA };
		auto start_side = [&](int i, const Pt &q) { const Crosswalk &c = out.crosswalks[i]; return (q.x - c.x) * -c.ty + (q.y - c.y) * c.tx > 0; };
		// Mapped crossing ways.
		for (const Crossing &c : net.crossings) {
			struct At { int k; const OnRoad *sp; };
			std::vector<At> spots;
			for (size_t k = 0; k < c.pts.size(); k++) if (net.road_info.has(c.pts[k].id)) if (const OnRoad *sp = road_spot(c.pts[k].id)) spots.push_back({ int(k), sp });
			if (spots.empty() && !o.merged_junctions) continue;
			auto endpoint = [&](const Pt &q) -> Att * { auto it = path_node.find(q.id); return it == path_node.end() ? nullptr : attach(it->second.ch, it->second.s); };
			Att *first = endpoint(c.pts.front()), *last = endpoint(c.pts.back()), *prev = nullptr;
			// All of it within a junction: across, when there is a gap.
			if (spots.empty()) { if (first && last) link(first, last); continue; }
			for (size_t i = 0; i < spots.size(); i++) {
				if (no_peds(spots[i].sp->e->prof.cls)) continue;
				const int cw = crosswalk(*spots[i].sp->e, spots[i].sp->s, kind_of(&c.way->tags), c.width, c.pts[spots[i].k].id);
				// Which end faces the start of the crossing way?
				const bool a = start_side(cw, c.pts[std::max(0, spots[i].k - 1)]);
				Att *entry = a ? cw_ends[cw].a : cw_ends[cw].b, *exit = a ? cw_ends[cw].b : cw_ends[cw].a;
				if (i == 0) { if (first) link(first, entry); } else if (prev) link(prev, entry);
				prev = exit;
			}
			if (prev && last) link(prev, last);
		}
		// Crossing nodes on roads (without crossing ways).
		for (const Edge &e : road.edges) {
			if (!e.tp.on || e.prof.tunnel || no_peds(e.prof.cls)) continue;
			for (size_t k = 1; k + 1 < e.pts.size(); k++) {
				const Pt &q = e.pts[k];
				if (tag(q.tags, "highway") != "crossing" || net.crossing_way_nodes.count(q.id)) continue;
				const OnRoad *sp = road_spot(q.id);
				if (sp && sp->e == &e) crosswalk(e, sp->s, kind_of(q.tags), o.crossing_width, q.id);
			}
		}
		// Paths cut by a road at a shared node: a crossing joins the path ends.
		for (auto &[id, ends] : at_road) {
			const OnRoad *sp = road_spot(id);
			if (!sp || no_peds(sp->e->prof.cls) || ends.size() < 2) continue;
			const Tags *tags = nullptr;
			for (const Pt &q : sp->e->pts) if (q.id == id) { tags = q.tags; break; }
			const int cw = crosswalk(*sp->e, sp->s, kind_of(tags), o.crossing_width, id);
			for (const PathEnd &x : ends) link(x.a, start_side(cw, x.q) ? cw_ends[cw].a : cw_ends[cw].b);
		}
		// Signal nodes on edges that are not junction approaches: mid-block signals.
		for (const Edge &e : road.edges) if (e.tp.on) for (const ControlLine &l : e.ctl.lines) {
			if (l.src != "traffic_signals") continue;
			const Junction *J = road.junctions.find(l.to_end ? e.b : e.a);
			if ((l.to_end ? e.L - l.s : l.s) <= CONTROL_RANGE && J && J->ends.size() >= 3) continue;
			size_t nk = 0;
			while (nk < e.pts.size() && e.pts[nk].id != l.node) nk++;
			if (nk == e.pts.size()) continue;
			const Pt &q = e.pts[nk];
			const double sn = e.cum[nk] - e.tp.tA;
			auto mid = mid_ctrl.find(l.node);
			// The signal node is itself a crossing.
			const Str cr = tag(q.tags, "crossing");
			if (cr && cr != "no" && mid == mid_ctrl.end() && !cw_near(e.index, sn, 15)) { crosswalk(e, jmax(0.3, jmin(e.tp.cum.back() - 0.3, sn)), "signal", o.crossing_width, l.node); continue; }
			bool own = false;
			if (mid != mid_ctrl.end()) for (int i : edge_cw[e.index]) own = own || (out.crosswalks[i].has_node && out.crosswalks[i].node == l.node);
			if (own) continue;
			// A crosswalk within 15 m takes the signal; else a plain signal stop.
			Crosswalk *near = nullptr;
			for (int i : edge_cw[e.index]) if (std::fabs(out.crosswalks[i].s - sn) < 15) { near = &out.crosswalks[i]; break; }
			if (near) {
				if (near->has_ctl) continue;
				const int c = mid_controller(near->x, near->y, midblock_phases(), double(l.node)).id;
				near->has_ctl = true; near->ctl = { c, 0 }; near->kind = "signal";
				for (const auto &pr : near->paths) all[pr.p].stops.push_back({ jmax(0.2, pr.s - near->w / 2 - 1.2), c, 0 });
				continue;
			}
			const int c = mid != mid_ctrl.end() ? mid->second : (mid_ctrl[l.node] = mid_controller(q.x, q.y, midblock_phases(30, 8), double(l.node)).id);
			const Rec &rec = lanes_of[e.index];
			for (int id : l.to_end ? rec.fwd : rec.bwd) all[id].stops.push_back({ lane_s(all[id], l.s - e.tp.tA), c, 0 });
		}
		// Unmarked crossings at junction arms and occasional links across quiet blocks.
		for (const Edge &e : road.edges) {
			if (!e.tp.on || e.prof.tunnel || no_peds(e.prof.cls)) continue;
			const double Lt = e.tp.cum.back();
			for (bool at_start : { true, false }) {
				const Junction *J = road.junctions.find(at_start ? e.a : e.b);
				double s;
				if (J) for (const End &x : J->ends) if (x.edge == &e && x.at_start == at_start) {
					if (arm_crosswalk(net, e, x, !at_start, s) && !cw_near(e.index, s - e.tp.tA, 8)) crosswalk(e, s - e.tp.tA, "arm", ARM_WIDTH, 0);
					break;
				}
			}
			if (Str(e.prof.cls).in({ "residential", "unclassified", "tertiary", "secondary", "living_street", "service", "road" }) && e.prof.left.has && e.prof.right.has && Lt > 45)
				for (double s = 18; s < Lt - 18; s += 26) if (!cw_near(e.index, s, 12)) crosswalk(e, s, "jay", 2.0, 0);
		}
		for (Crosswalk &cw : out.crosswalks) if (cw.kind == "arm" && !cw.has_ctl) cw.kind = "plain_arm";

		// ---------- nodes and links ----------
		Pts nodes;
		auto add_node = [&](const Pt &q) { nodes.push_back(pt(q.x, q.y, q.h)); return int(nodes.size()) - 1; };
		auto add_link = [&](int a, int b, const Pts &pts, int cw, int kind) { Pts P = dedupe_keep(pts, 0.01); const double L = jmax(cumulative(P).back(), 0.05); out.links.push_back({ a, b, std::move(P), L, cw, kind }); };
		for (Chain &ch : chains) {
			std::vector<double> ss{ 0, ch.len }, uniq;
			for (Att *a : ch.att) ss.push_back(a->s);
			std::sort(ss.begin(), ss.end());
			for (double s : ss) if (uniq.empty() || s - uniq.back() > 0.4) uniq.push_back(s); else if (s == ch.len) uniq.back() = s;
			if (uniq.size() < 2 || ch.len < 0.8) uniq = { 0, ch.len };
			std::vector<int> ids;
			for (double s : uniq) ids.push_back(add_node(point_at(ch.pts, ch.cum, s)));
			for (size_t i = 0; i + 1 < uniq.size(); i++) add_link(ids[i], ids[i + 1], slice_range(ch.pts, ch.cum, uniq[i], uniq[i + 1]), -1, ch.sidewalk ? 1 : 2);
			for (Att *a : ch.att) {
				size_t best = 0;
				for (size_t i = 1; i < uniq.size(); i++) if (std::fabs(uniq[i] - a->s) < std::fabs(uniq[best] - a->s)) best = i;
				a->node = ids[best];
			}
		}
		for (Att *f : free_nodes) f->node = add_node(f->at);
		for (const Extra &l : extra) {
			const int a = l.a->node, b = l.b->node;
			if (a < 0 || b < 0 || a == b) continue;
			Pts pts{ nodes[a] };
			pts.insert(pts.end(), l.pts.begin(), l.pts.end());
			pts.push_back(nodes[b]);
			if (l.cw >= 0) out.crosswalks[l.cw].link = int(out.links.size());
			add_link(a, b, pts, l.cw, l.cw >= 0 ? 3 : 0);
		}
		out.adj.resize(nodes.size());
		for (size_t i = 0; i < out.links.size(); i++) { out.adj[out.links[i].a].push_back(int(i)); out.adj[out.links[i].b].push_back(int(i)); }
		for (const Pt &q : nodes) out.nodes.insert(out.nodes.end(), { float(q.x), float(q.y), float(q.h) });
	}
	void run() {
		lanes_of.resize(road.edges.size());
		lanes();
		trim_overlaps();
		analyse();
		connectors();
		sources();
		if (stopped()) return;
		pedestrians();
		fold();
		if (stopped()) return;
		conflicts();
		for (Path *P : paths) out.paths.push_back(std::move(*P));
	}
};

// ---------- railway ----------
bool is_stop(const Tags &t, Str cls) {
	const bool pos = t["public_transport"] == "stop_position";
	if (cls == "tram") return t["railway"] == "tram_stop" || (pos && t["tram"] == "yes");
	return t["railway"].in({ "stop", "halt", "station", "tram_stop" }) || (pos && (t["train"] == "yes" || t["light_rail"] == "yes" || t["subway"] == "yes"));
}
double sign(double v) { return v > 0 ? 1 : v < 0 ? -1 : 0; }
// Direction of the road lanes a street track lies in: +1 with the link, -1 against it, 0 in
// the centre of the road or without a clear majority.
int lane_pref(const RailLink &l, const Graph &road, bool lh) {
	double vote = 0;
	int n = 0;
	for (double s = 2; s < l.len - 1; s += 5) {
		size_t i = 1;
		while (i < l.cum.size() - 1 && l.cum[i] < s) i++;
		double span = l.cum[i] - l.cum[i - 1];
		if (span == 0) span = 1;
		const double *p = l.pts.data() + (i - 1) * 3, t = (s - l.cum[i - 1]) / span, gx = p[3] - p[0], gy = p[4] - p[1];
		double gl = jhypot(gx, gy);
		if (gl == 0) gl = 1;
		const double x = p[0] + gx * t, y = p[1] + gy * t, tx = gx / gl, ty = gy / gl;
		const Edge *best = nullptr;
		double bd = 8, ux = 0, uy = 0, lat = 0;
		for (const Edge &e : road.edges) if (!e.prof.tunnel) for (size_t k = 0; k + 1 < e.pts.size(); k++) {
			const Pt &a = e.pts[k], &b = e.pts[k + 1];
			if (jmin(a.x, b.x) > x + bd || jmax(a.x, b.x) < x - bd || jmin(a.y, b.y) > y + bd || jmax(a.y, b.y) < y - bd) continue;
			const double dx = b.x - a.x, dy = b.y - a.y;
			double l2 = dx * dx + dy * dy;
			if (l2 == 0) l2 = 1e-9;
			const double u = jmax(0, jmin(1, ((x - a.x) * dx + (y - a.y) * dy) / l2)), qx = a.x + dx * u, qy = a.y + dy * u, d = jhypot(x - qx, y - qy);
			if (d < bd) { bd = d; const double L = std::sqrt(l2); best = &e; ux = dx / L; uy = dy / L; lat = (dx * (y - qy) - dy * (x - qx)) / L; }
		}
		if (!best) continue;
		n++;
		const Profile &p2 = best->prof;
		const double tw = p2.travel, lw = tw / std::max(1, p2.lanes);
		auto in = [&](int lanes, bool right) { if (!lanes) return false; const double a = right ? -tw / 2 : tw / 2 - lanes * lw, b = right ? -tw / 2 + lanes * lw : tw / 2; return lat > a + 0.4 && lat < b - 0.4; };
		const bool fwd = in(p2.lanes_fwd, !lh), bwd = in(p2.lanes_bwd, lh);
		const double along = sign(ux * tx + uy * ty);
		if (fwd && !bwd) vote += along; else if (bwd && !fwd) vote -= along;
	}
	return n && std::fabs(vote) >= 0.6 * n ? int(sign(vote)) : 0;
}
} // namespace

bool arm_crosswalk(const Net &net, const Edge &e, const End &end, bool at_end, double &out) {
	if (e.prof.tunnel || (at_end ? e.pts.back() : e.pts.front()).sink > 1) return false;
	const Profile &p = e.prof;
	if (!p.left.has || !p.right.has || no_peds(p.cls)) return false;
	const Junction *J = net.road.junctions.find(at_end ? e.b : e.a), *K = net.road.junctions.find(at_end ? e.a : e.b);
	if (!J || J->ends.size() < 3 || !(end.contL || end.contR)) return false;
	double other = 0;
	if (K) for (const End &x : K->ends) if (x.edge == &e && x.at_start == at_end) { other = x.trim; break; }
	const double tA = at_end ? other : end.trim, tB = at_end ? end.trim : other;
	if (e.L - tA - tB < 2 * (ARM_OFF + ARM_WIDTH) + 4) return false;
	const double cap = at_end ? e.L - tB : tA;
	for (size_t k = 1; k + 1 < e.pts.size(); k++) if ((tag(e.pts[k].tags, "highway") == "crossing" || net.crossing_way_nodes.count(e.pts[k].id)) && std::fabs(e.cum[k] - cap) < 20) return false;
	out = at_end ? cap - ARM_OFF : cap + ARM_OFF;
	return true;
}

void build_traffic(Gen &g, Traffic &out) { Builder{ g, out }.run(); }

void build_rail_graph(const Net &net, bool lh, RailGraph &R) {
	OrderedMap<int64_t, int> nodes;
	std::vector<std::pair<int64_t, int64_t>> ends;
	auto node = [&](int64_t id) { if (!nodes.has(id)) { const int n = int(nodes.size()); nodes[id] = n; } return nodes[id]; };
	for (const Edge &e : net.rail.edges) {
		const Str cls(e.prof.cls);
		if (!cls.in({ "tram", "light_rail", "rail", "subway", "narrow_gauge", "preserved", "funicular", "monorail" }) || e.run.size() < 2) continue;
		RailLink l{};
		for (size_t i = 0; i < e.run.size(); i++) {
			const Pt &q = e.run[i];
			l.pts.insert(l.pts.end(), { q.x, q.y, q.h });
			l.cum.push_back(i ? l.cum[i - 1] + jhypot(q.x - e.run[i - 1].x, q.y - e.run[i - 1].y) : 0);
		}
		l.len = l.cum.back();
		if (l.len < 1) continue;
		for (const Pt &q : e.pts) {             // mapped stops, as distances along the running line
			const Node *k = net.osm->nodes.find(q.id);
			if (!k || e.prof.tunnel || !is_stop(k->tags, cls)) continue;       // no platforms down there
			double best = 0, bd = INF;
			for (size_t i = 0; i < e.run.size(); i++) { const double d = jhypot(e.run[i].x - q.x, e.run[i].y - q.y); if (d < bd) { bd = d; best = l.cum[i]; } }
			if (bd < 6) l.stops.push_back(best);
		}
		const Str pd = e.way ? e.way->tags["railway:preferred_direction"] : Str();
		l.a = node(e.a); l.b = node(e.b);
		l.cls = e.prof.cls; l.under = e.prof.tunnel; l.embedded = e.prof.embedded == 1; l.offsets = e.track_offsets.empty() ? std::vector<double>{ 0 } : e.track_offsets; l.way = e.way_ids[0];
		l.cross_a = net.road_info.has(e.a) && !l.embedded && !l.under; l.cross_b = net.road_info.has(e.b) && !l.embedded && !l.under;
		// Street track with one running line: run with the road lane it lies in.
		if (pd == "forward" || pd == "backward") l.pref = (pd == "forward") == e.segs[0].fwd ? 1 : -1;
		else l.pref = pd != "both" && l.embedded && l.offsets.size() == 1 ? lane_pref(l, net.road, lh) : 0;
		R.links.push_back(std::move(l)); ends.push_back({ e.a, e.b });
	}
	R.adj.resize(nodes.size());
	for (size_t i = 0; i < R.links.size(); i++) { const RailLink &l = R.links[i]; R.adj[l.a].push_back(int(i)); if (l.b != l.a) R.adj[l.b].push_back(int(i)); }
	std::unordered_set<int> seen;
	for (size_t i = 0; i < R.links.size(); i++) {
		const RailLink &l = R.links[i];
		for (bool at_a : { true, false }) {
			const double *p = l.pts.data() + (at_a ? 0 : l.pts.size() - 3), *q = at_a ? p + 3 : p - 3;
			const int n = at_a ? l.a : l.b;
			// Dead ends: entries at the border, buffer stops inside.
			if (R.adj[n].size() == 1) R.ends.push_back({ int(i), at_a, jmax(std::fabs(p[0]), std::fabs(p[1])) > net.half - 12 });
			if ((at_a ? l.cross_a : l.cross_b) && seen.insert(n).second) R.crossings.push_back({ p[0], p[1], p[2], fd::atan2(q[1] - p[1], q[0] - p[0]), n, at_a ? ends[i].first : ends[i].second, l.cls == "tram" || l.cls == "subway" });
		}
	}
}

} // namespace osmcore::gen
