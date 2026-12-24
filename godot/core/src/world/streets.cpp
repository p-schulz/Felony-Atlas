#include "streets.h"
#include <algorithm>
#include <queue>

namespace osmcore {

Streets::On Streets::project(const Path &p, double x, double y) {
	On o{ -1, 0, 1e18, x, y };
	double at = 0;
	for (size_t i = 0; i + 5 < p.pts.size(); i += 3) {
		const double ax = p.pts[i], ay = p.pts[i + 1], dx = p.pts[i + 3] - ax, dy = p.pts[i + 4] - ay, l2 = dx * dx + dy * dy, l = std::sqrt(l2);
		const double t = l2 > 0 ? std::min(1.0, std::max(0.0, ((x - ax) * dx + (y - ay) * dy) / l2)) : 0;
		const double qx = ax + dx * t, qy = ay + dy * t, d = jhypot(qx - x, qy - y);
		if (d < o.d) o = { 0, at + l * t, d, qx, qy };
		at += l;
	}
	return o;
}
// The lanes one could start or end on: all directions of the nearest street.
std::vector<Streets::On> Streets::around(const TrafficGraph &g, double x, double y, double slack, size_t most, bool under) const {
	std::vector<On> all;
	double best = 1e18;
	for (size_t i = 0; i < g.paths.size(); i++) {
		const Path &p = g.paths[i];
		if (!road(p) || p.kind != Path::Lane || p.under != under) continue;
		// Too far away to be worth a look at every bend.
		if (jhypot(p.pts[0] - x, p.pts[1] - y) > p.len + best + slack + 3) continue;
		On o = project(p, x, y);
		o.path = int(i);
		if (o.d > best + slack) continue;
		best = std::min(best, o.d);
		all.push_back(o);
	}
	all.erase(std::remove_if(all.begin(), all.end(), [&](const On &o) { return o.d > best + slack; }), all.end());
	std::sort(all.begin(), all.end(), [](const On &a, const On &b) { return a.d < b.d; });
	if (all.size() > most) all.resize(most);
	return all;
}

std::vector<NavPoint> Streets::route(const TrafficGraph &g, double ax, double ay, double bx, double by, bool au, bool bu) const {
	// A cul-de-sac may have no way out for cars: then from the next street that has one.
	auto way = route(g, ax, ay, bx, by, au, bu, 9, 8);
	if (way.empty()) way = route(g, ax, ay, bx, by, au, bu, 220, 400);
	return way;
}
std::vector<NavPoint> Streets::route(const TrafficGraph &g, double ax, double ay, double bx, double by, bool au, bool bu, double slack, size_t most) const {
	const auto from = around(g, ax, ay, slack, most, au), to = around(g, bx, by, slack, most, bu);
	if (from.empty() || to.empty()) return {};
	const int n = int(g.paths.size());
	const double BACK = 4;
	auto pace = [&](int p) { return 1 / std::min(16.0, std::max(4.0, g.paths[p].vmax)); };
	// Nodes: 2p the start of a path, 2p + 1 its end. via: where the way came from, -1 - k: start k.
	std::vector<double> cost(size_t(n) * 2, 1e18);
	std::vector<int> via(size_t(n) * 2, INT_MIN);
	using Item = std::pair<double, int>;
	std::priority_queue<Item, std::vector<Item>, std::greater<Item>> heap;
	auto reach = [&](int node, double c, int by_) { if (c < cost[node]) { cost[node] = c; via[node] = by_; heap.push({ c, node }); } };
	double best = 1e18;
	int last = INT_MIN, at_end = -1;
	for (size_t k = 0; k < from.size(); k++) {
		const On &f = from[k];
		const double u = pace(f.path), off = f.d * 0.35;
		reach(f.path * 2 + 1, off + (g.paths[f.path].len - f.s) * u, -1 - int(k));
		reach(f.path * 2, off + f.s * u * BACK, -1 - int(k));
		// Both on the same lane.
		for (size_t e = 0; e < to.size(); e++) if (to[e].path == f.path) {
			const double c = off + std::fabs(to[e].s - f.s) * u * (to[e].s >= f.s ? 1 : BACK) + to[e].d * 0.35;
			if (c < best) { best = c; last = -1 - int(k); at_end = int(e); }
		}
	}
	while (!heap.empty()) {
		const auto [c, node] = heap.top();
		heap.pop();
		if (c > cost[node]) continue;
		if (c >= best) break;
		const int p = node / 2;
		const bool end = node & 1;
		const Path &P = g.paths[p];
		const double u = pace(p);
		for (size_t e = 0; e < to.size(); e++) if (to[e].path == p) {
			const double w = c + (end ? (P.len - to[e].s) * u * BACK : to[e].s * u) + to[e].d * 0.35;
			if (w < best) { best = w; last = node; at_end = int(e); }
		}
		reach(end ? node - 1 : node + 1, c + P.len * u * (end ? BACK : 1), node);
		for (int q : end ? P.next : P.prev) if (q >= 0 && q < n && road(g.paths[q])) reach(end ? q * 2 : q * 2 + 1, c, node);
	}
	if (at_end < 0) return {};
	// Backwards along the nodes, then the pieces of the paths between them.
	std::vector<int> nodes;
	int k = last;
	while (k >= 0) { nodes.push_back(k); k = via[k]; }
	const On &f = from[size_t(-1 - k)], &t = to[size_t(at_end)];
	std::reverse(nodes.begin(), nodes.end());
	std::vector<NavPoint> out;
	auto put = [&](double x, double y) { if (out.empty() || jhypot(out.back().x - x, out.back().y - y) > 0.4) out.push_back({ x, y }); };
	auto piece = [&](int p, double s0, double s1) {
		const Path &P = g.paths[p];
		PathPoint q;
		pos_at(P.pts, P.cum, s0, q); put(q.x, q.y);
		if (s1 >= s0) { for (size_t i = 0; i < P.cum.size(); i++) if (P.cum[i] > s0 && P.cum[i] < s1) put(P.pts[i * 3], P.pts[i * 3 + 1]); }
		else for (size_t i = P.cum.size(); i-- > 0;) if (P.cum[i] < s0 && P.cum[i] > s1) put(P.pts[i * 3], P.pts[i * 3 + 1]);
		pos_at(P.pts, P.cum, s1, q); put(q.x, q.y);
	};
	auto s_of = [&](int node) { return node & 1 ? g.paths[node / 2].len : 0.0; };
	if (nodes.empty()) piece(f.path, f.s, t.s);
	else {
		piece(f.path, f.s, s_of(nodes[0]));
		for (size_t i = 0; i + 1 < nodes.size(); i++) if (nodes[i] / 2 == nodes[i + 1] / 2) piece(nodes[i] / 2, s_of(nodes[i]), s_of(nodes[i + 1]));
		piece(t.path, s_of(nodes.back()), t.s);
	}
	return out;
}

std::vector<NavPoint> Streets::walk(const TrafficGraph &g, double ax, double ay, double bx, double by) const {
	int n = 0;
	for (const WalkLink &l : g.ped_links) n = std::max(n, std::max(l.a, l.b) + 1);
	if (!n) return {};
	std::vector<std::vector<int>> at(n);
	std::vector<NavPoint> spot(n);
	for (size_t i = 0; i < g.ped_links.size(); i++) {
		const WalkLink &l = g.ped_links[i];
		if (l.pts.size() < 6) continue;
		at[l.a].push_back(int(i)); at[l.b].push_back(int(i));
		spot[l.a] = { l.pts[0], l.pts[1] }; spot[l.b] = { l.pts[l.pts.size() - 3], l.pts[l.pts.size() - 2] };
	}
	// From the nodes around the start to one around the target; the last metres are across the open.
	auto away = [&](int i, double x, double y) { return jhypot(spot[i].x - x, spot[i].y - y); };
	double na = 1e18, nb = 1e18;
	for (int i = 0; i < n; i++) if (!at[i].empty()) { na = std::min(na, away(i, ax, ay)); nb = std::min(nb, away(i, bx, by)); }
	if (na > 200 || nb > 200) return {};
	std::vector<double> cost(n, 1e18);
	std::vector<int> via(n, -1);
	using Item = std::pair<double, int>;
	std::priority_queue<Item, std::vector<Item>, std::greater<Item>> heap;
	for (int i = 0; i < n; i++) if (!at[i].empty() && away(i, ax, ay) <= na + 30) { cost[i] = away(i, ax, ay) * 1.3; heap.push({ cost[i], i }); }
	double best = 1e18;
	int last = -1;
	while (!heap.empty()) {
		const auto [c, i] = heap.top();
		heap.pop();
		if (c > cost[i]) continue;
		if (c >= best) break;
		const double e = away(i, bx, by);
		if (e <= nb + 30 && c + e * 1.3 < best) { best = c + e * 1.3; last = i; }
		for (int k : at[i]) {
			const WalkLink &l = g.ped_links[k];
			const int o = l.a == i ? l.b : l.a;
			if (c + l.len < cost[o]) { cost[o] = c + l.len; via[o] = k; heap.push({ cost[o], o }); }
		}
	}
	std::vector<NavPoint> out;
	for (int i = last; i >= 0;) {
		const int k = via[i];
		if (k < 0) { out.push_back(spot[i]); break; }
		const WalkLink &l = g.ped_links[k];
		const size_t m = l.pts.size() / 3;
		for (size_t j = 0; j + 1 < m; j++) { const size_t q = (l.b == i ? m - 1 - j : j) * 3; out.push_back({ l.pts[q], l.pts[q + 1] }); }
		i = l.a == i ? l.b : l.a;
	}
	std::reverse(out.begin(), out.end());
	return out;
}

Streets::Spot Streets::ahead(const TrafficGraph &g, double x, double y, double yaw, double dist) const {
	Spot r;
	int p = -1;
	double s = 0, best = 12;
	PathPoint q;
	for (size_t i = 0; i < g.paths.size(); i++) {
		const Path &P = g.paths[i];
		if (!road(P) || jhypot(P.pts[0] - x, P.pts[1] - y) > P.len + 12) continue;
		const On o = project(P, x, y);
		if (o.d >= best) continue;
		pos_at(P.pts, P.cum, o.s, q);
		if (q.tx * std::cos(yaw) + q.ty * std::sin(yaw) < 0.5) continue;
		best = o.d; p = int(i); s = o.s + dist;
	}
	if (p < 0) return r;
	for (int guard = 0; s > g.paths[p].len && guard < 200; guard++) {
		const Path &P = g.paths[p];
		pos_at(P.pts, P.cum, P.len, q);
		const double hx = q.tx, hy = q.ty;
		int to = -1;
		double turn = -2;
		for (int k : P.next) {
			if (k < 0 || !road(g.paths[k])) continue;
			PathPoint e;
			pos_at(g.paths[k].pts, g.paths[k].cum, g.paths[k].len, e);
			const double c = e.tx * hx + e.ty * hy;
			if (c > turn) { turn = c; to = k; }
		}
		if (to < 0) return r;
		s -= P.len; p = to;
	}
	if (g.paths[p].under) return r;
	pos_at(g.paths[p].pts, g.paths[p].cum, s, q);
	r.x = q.x; r.y = q.y; r.h = q.h; r.yaw = std::atan2(q.ty, q.tx); r.ok = true;
	return r;
}

} // namespace osmcore
