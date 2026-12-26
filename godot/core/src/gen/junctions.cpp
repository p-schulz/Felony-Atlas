// Junctions as one meets them, instead of one per mapped node (option merged_junctions, beyond the
// web edition). OpenStreetMap draws a carriageway each way and a node wherever two lines meet, so a
// crossing of two divided streets is four nodes, with slip lanes a dozen. Nodes with no street left
// between them become one junction here. Its arms keep the places where they were mapped; what lay
// between the nodes stays in the graph as `inner` edges: nobody draws or drives them, but they are
// still known to be street.
#include <set>

#include "gen.h"
#include "kit.h"

namespace osmcore::gen {
namespace {
constexpr double SPARE = 3;                     // m; less street than this between two junctions is none
constexpr double LONGEST = 28, WIDEST = 48;     // m: of a street that is absorbed; across the nodes of a junction
constexpr double NOSE = PI / 6, STRAIGHT = 160 * PI / 180;

V2 leaving(const Edge &e, bool at_start, double s0) {
	const double s = jmin(e.L * 0.5, s0);
	const Pt &J = at_start ? e.pts.front() : e.pts.back();
	const PtS q = point_at(e.pts, e.cum, at_start ? s : e.L - s);
	return norm(q.x - J.x, q.y - J.y);
}
bool rounded(const Edge &e) { return e.ring || e.way->tags["junction"].in({ "roundabout", "circular" }); }
bool minor(const Edge &e) { return Str(e.prof.cls).in({ "service", "track" }); }
} // namespace

EndDesc describe(const Edge &e, bool at_start, double aim) {
	const Profile &p = e.prof;
	const Extent2 z = zone_widths(p);
	EndDesc d;
	d.dir = leaving(e, at_start, aim);
	const Pt &q = at_start ? e.pts.front() : e.pts.back();
	d.at = { q.x, q.y };
	d.hwL = at_start ? p.hwL : p.hwR; d.hwR = at_start ? p.hwR : p.hwL;
	d.r = p.curb_radius;
	d.swL = at_start ? z.l : z.r; d.swR = at_start ? z.r : z.l;
	d.min_trim = 0.5; d.max_trim = 25;
	return d;
}

void merge_junctions(Graph &g) {
	for (Edge &e : g.edges) { e.cum = cumulative(e.pts); e.L = e.cum.back(); }
	// How much of each street its two junctions need, with corners that are no rounder than they must.
	std::unordered_map<const Edge *, double> taken;
	std::unordered_map<int64_t, bool> yard;     // only yards and drives join a street here
	for (auto &[id, j] : g.junctions) {
		if (j.ends.size() < 2) continue;
		std::vector<EndDesc> desc;
		int streets = 0;
		for (const End &x : j.ends) { desc.push_back(describe(*x.edge, x.at_start, 6)); desc.back().r = jmin(desc.back().r, 3); streets += !minor(*x.edge); }
		const Solution s = solve_junction(j.x, j.y, desc);
		for (size_t i = 0; i < j.ends.size(); i++) taken[j.ends[i].edge] += s.trims[i];
		yard[id] = streets <= 2;
	}
	OrderedMap<int64_t, int64_t> parent;
	struct Reach { double x0, y0, x1, y1; };
	std::unordered_map<int64_t, Reach> size;
	for (auto &[id, j] : g.junctions) { parent[id] = id; size[id] = { j.x, j.y, j.x, j.y }; }
	auto root = [&](int64_t x) { while (parent[x] != x) { parent[x] = parent[parent[x]]; x = parent[x]; } return x; };
	auto fits = [&](const Edge &e) {
		const Junction &a = *g.junctions.find(e.a), &b = *g.junctions.find(e.b);
		if (e.a == e.b || e.L > LONGEST || a.ends.size() < 2 || b.ends.size() < 2 || a.ends.size() + b.ends.size() < 5) return false;
		if (e.prof.tunnel || rounded(e) || Str(e.prof.cls).starts("motorway") || std::fabs(a.h - b.h) > 0.08 * e.L + 0.1) return false;
		for (const Junction *j : { &a, &b }) for (const End &x : j->ends) if (rounded(*x.edge) || x.edge->prof.tunnel) return false;
		for (const Pt &q : e.pts) if (q.bridge || q.lift > 0.3 || q.sink > 0.3) return false;
		if (e.L > 9) for (size_t k = 1; k + 1 < e.pts.size(); k++) if (tag(e.pts[k].tags, "highway") == "crossing" || tag(e.pts[k].tags, "crossing")) return false;
		const double left = e.L - taken[&e];
		return left < (yard[e.a] || yard[e.b] ? 0.5 : SPARE);
	};
	std::vector<Edge *> close;
	for (Edge &e : g.edges) if (fits(e)) close.push_back(&e);
	std::stable_sort(close.begin(), close.end(), [](const Edge *a, const Edge *b) { return a->L < b->L; });
	bool any = false;
	const std::set<const Edge *> absorbed(close.begin(), close.end());
	std::unordered_map<int64_t, std::vector<const Edge *>> arms;
	for (const Edge &e : g.edges) { arms[e.a].push_back(&e); arms[e.b].push_back(&e); }
	// An island that has a street on each side stays one.
	auto island = [&](int64_t a, int64_t b) {
		for (const Edge *x : arms[a]) { const int64_t p = root(x->a), q = root(x->b); if (((p == a && q == b) || (p == b && q == a)) && !absorbed.count(x) && x->L > 10) return true; }
		return false;
	};
	for (Edge *e : close) {
		const int64_t a = root(e->a), b = root(e->b);
		if (a != b) {
			const Reach p = size[a], q = size[b], r{ jmin(p.x0, q.x0), jmin(p.y0, q.y0), jmax(p.x1, q.x1), jmax(p.y1, q.y1) };
			if (jhypot(r.x1 - r.x0, r.y1 - r.y0) > WIDEST || island(a, b)) continue;
			parent[a] = b; size[b] = r;
			arms[b].insert(arms[b].end(), arms[a].begin(), arms[a].end());
		}
		e->inner = any = true;
	}
	// What is left inside once the rest has grown together: the sides of small islands.
	for (Edge &e : g.edges) if (!e.inner && e.L < 24 && e.a != e.b && root(e.a) == root(e.b) && !rounded(e) && !e.prof.tunnel && e.L - taken[&e] < 9) e.inner = true;
	if (!any) return;
	// Who can reach whom through the pieces in between, as they are signposted.
	std::unordered_map<int64_t, std::vector<int64_t>> onward;
	std::unordered_map<int64_t, const Tags *> signal;
	std::set<int64_t> grown;
	for (Edge &e : g.edges) if (e.inner) {
		if (e.prof.lanes_fwd > 0) onward[e.a].push_back(e.b);
		if (e.prof.lanes_bwd > 0) onward[e.b].push_back(e.a);
		for (const Pt &q : e.pts) if (tag(q.tags, "highway") == "traffic_signals") signal[root(e.a)] = q.tags;
		grown.insert(root(e.a));
		e.prof.left = e.prof.right = { false, 0, "junction" };
	}
	OrderedMap<int64_t, Junction> out;
	std::unordered_map<int64_t, std::vector<const Junction *>> members;
	for (auto &[id, j] : g.junctions) if (grown.count(root(id))) members[root(id)].push_back(&j);
	for (auto &[id, j] : g.junctions) {
		const int64_t r = root(id);
		if (!grown.count(r)) { out[id] = j; continue; }
		if (r != id) continue;
		Junction &n = out[id];
		n.id = id; n.merged = true;
		std::vector<int64_t> from;
		const double k = double(members[id].size());
		for (const Junction *m : members[id]) {
			n.x += m->x / k; n.y += m->y / k; n.h += m->h / k;
			if (!n.tags && signal.count(id)) n.tags = signal[id];
			for (const End &x : m->ends) if (!x.edge->inner) { n.ends.push_back(x); from.push_back(m->id); }
		}
		n.reach.assign(from.size() * from.size(), 0);
		for (size_t i = 0; i < from.size(); i++) {
			std::set<int64_t> seen{ from[i] };
			std::vector<int64_t> todo{ from[i] };
			while (!todo.empty()) { const int64_t x = todo.back(); todo.pop_back(); for (int64_t y : onward[x]) if (seen.insert(y).second) todo.push_back(y); }
			for (size_t m = 0; m < from.size(); m++) n.reach[i * from.size() + m] = seen.count(from[m]);
		}
	}
	for (Edge &e : g.edges) { e.a = root(e.a); e.b = root(e.b); }
	g.junctions = std::move(out);
}

// As solve_junction, for arms that do not start at one point.
Solution solve_merged(double jx, double jy, const std::vector<EndDesc> &ends) {
	const int n = int(ends.size());
	Solution s;
	// In the order in which they leave a circle around all of them.
	double R = 12;
	for (const EndDesc &e : ends) R = jmax(R, jhypot(e.at.x - jx, e.at.y - jy) + 8);
	std::vector<double> ang;
	for (int i = 0; i < n; i++) {
		const EndDesc &e = ends[i];
		const double x = e.at.x - jx, y = e.at.y - jy, b = x * e.dir.x + y * e.dir.y, t = jmin(e.len * 0.6, -b + std::sqrt(jmax(0, b * b - x * x - y * y + R * R)));
		ang.push_back(fd::atan2(y + e.dir.y * t, x + e.dir.x * t));
		s.order.push_back(i); s.trims.push_back(e.min_trim);
	}
	std::stable_sort(s.order.begin(), s.order.end(), [&](int p, int q) { return ang[p] < ang[q]; });
	if (n < 2) return s;
	auto need = [&](int i, double v) { s.trims[i] = jmax(s.trims[i], jmin(v, ends[i].max_trim)); };
	std::vector<std::pair<int, int>> noses;
	for (int k = 0; k < n; k++) {
		const int i = s.order[k], j = s.order[(k + 1) % n];
		const EndDesc &ei = ends[i], &ej = ends[j];
		const V2 di = ei.dir, dj = ej.dir, ni{ -di.y, di.x }, nj{ -dj.y, dj.x };
		double phi = fd::atan2(di.x * dj.y - di.y * dj.x, di.x * dj.x + di.y * dj.y);
		if (phi < (n == 2 ? 0 : -NOSE * 1.5)) phi += 2 * PI;
		s.corners.push_back({ i, j, phi });
		Corner &c = s.corners.back();
		const V2 A{ ei.at.x + ni.x * ei.hwL, ei.at.y + ni.y * ei.hwL }, B{ ej.at.x - nj.x * ej.hwR, ej.at.y - nj.y * ej.hwR };
		c.curve = true;
		if (phi < NOSE) {
			const double gap = (B.x - A.x) * ni.x + (B.y - A.y) * ni.y;
			if (gap < 0.4) { c.type = Corner::Median; c.curve = false; need(i, 3); need(j, 3); }
			else c.nose = true;
			noses.push_back({ i, j });
			continue;
		}
		if (ei.swL > 0 && ej.swR > 0) { c.joint = true; c.wa = ei.swL; c.wb = ej.swR; }
		if (phi > STRAIGHT) continue;
		// A + di a = B + dj b
		auto meet = [&](V2 p, V2 q, double &a, double &b) { const double den = di.x * dj.y - di.y * dj.x, x = q.x - p.x, y = q.y - p.y; a = (x * dj.y - y * dj.x) / den; b = (x * di.y - y * di.x) / den; };
		double a, b;
		meet(A, B, a, b);
		if (a > ei.max_trim || b > ej.max_trim) { need(i, 3); need(j, 3); continue; }
		const double tan = fd::tan(phi / 2), r = jmin(jmin(ei.r, ej.r), jmax(0, jmin(ei.max_trim - a, ej.max_trim - b)) * tan), t = r / tan;
		need(i, a + t); need(j, b + t);
		if (a < -3 || b < -3) continue;         // too far back: a curve from cut to cut
		c.curve = false;
		c.type = Corner::Fillet;
		c.r = r;
		corner_arc({ A.x + di.x * a, A.y + di.y * a }, di, dj, phi, r, c.arc);
		if (!(ei.swL > 0 || ej.swR > 0)) continue;
		const double wa = ei.swL > 0 ? ei.swL : ej.swR, wb = ej.swR > 0 ? ej.swR : ei.swL, ro = jmax(0, r - (wa + wb) / 2), to = ro / tan;
		double u, v;
		meet({ A.x + ni.x * wa, A.y + ni.y * wa }, { B.x - nj.x * wb, B.y - nj.y * wb }, u, v);
		if (u + to > ei.max_trim || v + to > ej.max_trim) continue;
		corner_arc({ A.x + ni.x * wa + di.x * u, A.y + ni.y * wa + di.y * u }, di, dj, phi, ro, c.outer);
		c.has_outer = c.sidewalk = true; c.joint = false;
		c.wa = wa; c.wb = wb;
		need(i, u + to); need(j, v + to);
	}
	// Two carriageways of one street end side by side.
	for (int round = 0; round < 3; round++) for (auto [i, j] : noses) {
		const EndDesc &a = ends[i], &b = ends[j];
		const V2 d = norm(a.dir.x + b.dir.x, a.dir.y + b.dir.y);
		const double off = (b.at.x - a.at.x) * d.x + (b.at.y - a.at.y) * d.y, both = jmax(s.trims[i], s.trims[j] + off);
		need(i, both); need(j, both - off);
	}
	return s;
}

} // namespace osmcore::gen
