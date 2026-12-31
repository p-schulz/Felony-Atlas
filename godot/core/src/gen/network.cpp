// Builds the road, path and rail networks from map data (network.js): classify, project,
// clip, densify, set heights, split into edges between junctions.
#include <queue>
#include <set>

#include "model.h"

namespace osmcore::gen {
namespace {

struct Piece {
	std::vector<int> at;                        // indices into the point pool
	const Way *way = nullptr;
	Profile prof, prof_rev;
	std::string key, key_rev, style;
	bool bridge = false, rail = false, tunnel = false;
	int layer = 0;
	double width = 0;
	std::vector<uint8_t> visited;
	std::vector<int> n;                         // point numbers while heights are computed
};
using Pool = std::deque<Pt>;

bool touches(const Pt &a, const Pt &b, const Pt &c, const Pt &d) {
	const double rx = b.x - a.x, ry = b.y - a.y, sx = d.x - c.x, sy = d.y - c.y, den = rx * sy - ry * sx;
	if (std::fabs(den) < 1e-12) return false;
	const double qx = c.x - a.x, qy = c.y - a.y, t = (qx * sy - qy * sx) / den, u = (qx * ry - qy * rx) / den;
	return t >= -1e-9 && t <= 1 + 1e-9 && u >= -1e-9 && u <= 1 + 1e-9;
}

struct Link { int j; double L; bool r; double grade; };       // grade: of a ramp there
const double STAIRS = 0.5, FOOTPATH = 0.12;    // how steep stairs and footpaths may be on their way up to a bridge

// What rail tunnels need to know before anything gets its height.
struct RailPlan {
	std::unordered_map<int, double> grade;      // by point: the portals that open, how steep the track comes up to them
	std::unordered_set<int> held;               // points of open track that stay level with the street
};

// Which rail tunnels there are, and where they come up. A ramp needs its length before the first
// thing that crosses the track; without that room the tunnel goes on in the dark and the track in the
// open ends in front of it. What never comes to daylight on the map is left out.
void plan_rail_tunnels(std::vector<Piece> &rails, const std::vector<std::vector<Piece> *> &ways, Pool &pool, const std::function<int(double, double)> &make, RailPlan &plan) {
	std::unordered_set<int> below, open, shared;
	for (const Piece &p : rails) (p.tunnel ? below : open).insert(p.at.begin(), p.at.end());
	if (below.empty()) return;
	SegmentGrid<const Piece *> grid(25);
	for (const auto *l : ways) for (const Piece &p : *l) if (!p.tunnel && !p.bridge) {
		shared.insert(p.at.begin(), p.at.end());
		for (size_t i = 0; i + 1 < p.at.size(); i++) grid.insert(pool[p.at[i]], pool[p.at[i + 1]], &p);
	}
	struct Arm { int j; double L; };
	std::unordered_map<int, std::vector<Arm>> arms;
	for (const Piece &p : rails) if (!p.tunnel) for (size_t i = 0; i < p.at.size(); i++) {
		const int b = p.at[i];
		if (p.bridge || shared.count(b)) plan.held.insert(b);
		if (!i) continue;
		const int a = p.at[i - 1];
		const Pt &A = pool[a], &B = pool[b];
		const double L = dist(A, B);
		arms[a].push_back({ b, L }); arms[b].push_back({ a, L });
		for (auto *it : grid.query((A.x + B.x) / 2, (A.y + B.y) / 2, L / 2 + 10)) {
			const Piece &w = *it->data;
			if (touches(A, B, it->a, it->b)) { plan.held.insert(a); plan.held.insert(b); break; }
			const double reach = w.prof.width <= 0 ? 0 : &w >= ways[0]->data() && &w < ways[0]->data() + ways[0]->size() ? jmin(w.prof.hwL, w.prof.hwR) - 0.3 : w.prof.width / 2 + 1.2;
			for (int k : { a, b }) { const Near c = closest_on_segment(pool[k].x, pool[k].y, it->a, it->b); if (jhypot(c.x - pool[k].x, c.y - pool[k].y) < reach) plan.held.insert(k); }
		}
	}
	using Q = std::pair<double, int>;
	std::vector<int> portals, shut;
	for (int s : below) if (open.count(s)) portals.push_back(s);
	std::sort(portals.begin(), portals.end());
	for (int s : portals) {
		std::unordered_map<int, double> d{ { s, 0.0 } };
		std::priority_queue<Q, std::vector<Q>, std::greater<Q>> q;
		q.push({ 0, s });
		double room = INF;
		while (!q.empty()) {
			const auto [v, i] = q.top(); q.pop();
			if (v > d[i]) continue;
			if (plan.held.count(i)) { room = v; break; }
			for (const Arm &l : arms[i]) { if (v + l.L > 400) continue; auto it = d.find(l.j); if (it == d.end() || v + l.L < it->second) { d[l.j] = v + l.L; q.push({ v + l.L, l.j }); } }
		}
		if (room < RAIL_COVER / RAIL_STEEP + 6) shut.push_back(s);
		else plan.grade[s] = jmax(0.04, RAIL_COVER / (room - 6));
	}
	std::unordered_map<int, int> parent;
	auto root = [&](int i) { while (parent[i] != i) i = parent[i] = parent[parent[i]]; return i; };
	for (int i : below) parent[i] = i;
	for (const Piece &p : rails) if (p.tunnel) for (int i : p.at) parent[root(i)] = root(p.at[0]);
	std::unordered_set<int> lit;
	for (const auto &kv : plan.grade) lit.insert(root(kv.first));
	std::unordered_map<int, int> twin;          // the closed ones: below there is another point
	for (int s : shut) twin[s] = make(pool[s].x, pool[s].y);
	rails.erase(std::remove_if(rails.begin(), rails.end(), [&](const Piece &p) { return p.tunnel && !lit.count(root(p.at[0])); }), rails.end());
	for (Piece &p : rails) if (p.tunnel) for (int &i : p.at) if (auto it = twin.find(i); it != twin.end()) i = it->second;
}

// How far tunnels lie below the street level: at least a storey and a slab under the ground and
// the streets above them, one more where they pass below another tunnel. Outside their portals the
// connected streets come up on ramps. A tunnel into a hill needs none.
void sink_tunnels(const std::vector<Piece *> &pieces, const Pool &pool, const HeightGrid *terrain, const Options &o, const std::vector<int> &pts, const std::vector<int> &first, const std::vector<Link> &adj,
	const std::vector<double> &base, const std::vector<double> &lift, const std::vector<uint8_t> &off, const std::vector<uint8_t> &under, const RailPlan &plan, std::vector<double> &sink) {
	const int n = int(pts.size());
	// Rail tunnels: their points, those of open track a ramp may use, those it has to be up again.
	std::vector<uint8_t> tube(n), own(n), held(n);
	for (const Piece *p : pieces) if (p->rail) for (size_t i = 0; i < p->n.size(); i++) { (p->tunnel ? tube : own)[p->n[i]] = 1; if (plan.held.count(p->at[i])) held[p->n[i]] = 1; }
	for (int i = 0; i < n; i++) if (held[i]) own[i] = 0;
	auto rides = [&](int i) { return tube[i] || own[i]; };
	const double IN = 6, MOST = 14, DEEP = 26;             // m behind the portal from where it is covered; deepest cut
	using Q = std::pair<double, int>;
	// Inside, how far it is to daylight.
	std::vector<double> far(n, INF), roof(n, INF);
	{
		std::priority_queue<Q, std::vector<Q>, std::greater<Q>> q;
		for (int i = 0; i < n; i++) if (under[i] && off[i]) { far[i] = 0; q.push({ 0, i }); }
		while (!q.empty()) {
			const auto [d, i] = q.top(); q.pop();
			if (d > far[i]) continue;
			for (int k = first[i]; k < first[i + 1]; k++) { const Link &l = adj[k]; if (under[l.j] && (!l.r || (tube[i] && tube[l.j])) && d + l.L < far[l.j]) { far[l.j] = d + l.L; q.push({ d + l.L, l.j }); } }
		}
	}
	// What is above: the ground, and the streets that cross.
	struct Ref { const Piece *p; int i; };
	SegmentGrid<Ref> grid(30);
	for (const Piece *p : pieces) if (!p->bridge) for (size_t i = 0; i + 1 < p->at.size(); i++) grid.insert(pool[p->at[i]], pool[p->at[i + 1]], { p, int(i) });
	struct Pair { int a0, a1, b0, b1; };        // the upper tunnel, the lower one
	std::vector<Pair> stacked;
	for (const Piece *p : pieces) {
		if (!p->tunnel) continue;
		for (size_t i = 0; i < p->at.size(); i++) { const Pt &q = pool[p->at[i]]; roof[p->n[i]] = jmin(roof[p->n[i]], terrain ? terrain->sample(q.x, q.y) : 0); }
		for (size_t i = 0; i + 1 < p->at.size(); i++) {
			const Pt &a = pool[p->at[i]], &b = pool[p->at[i + 1]];
			for (auto *it : grid.query((a.x + b.x) / 2, (a.y + b.y) / 2, dist(a, b) / 2 + 1)) {
				const Piece &other = *it->data.p;
				if (it->a.id == a.id || it->a.id == b.id || it->b.id == a.id || it->b.id == b.id || !touches(a, b, it->a, it->b)) continue;
				const int c = other.n[it->data.i], d = other.n[it->data.i + 1];
				if (p->rail && !other.tunnel) stacked.push_back({ c, d, p->n[i], p->n[i + 1] });         // its street may have a ramp there
				if (!other.tunnel) for (int k : { p->n[i], p->n[i + 1] }) roof[k] = jmin(roof[k], jmin(base[c], base[d]));
				else if (other.layer > p->layer || (p->rail && other.layer == p->layer && (!other.rail || other.way->id < p->way->id))) stacked.push_back({ c, d, p->n[i], p->n[i + 1] });
			}
		}
	}
	// Ramps outside are steeper where the next junction is near: it should not sink with them.
	std::vector<double> grade(n, o.ramp_grade * 1.35);
	for (int s = 0; s < n; s++) {
		if (!under[s] || !off[s]) continue;
		if (tube[s]) { if (auto it = plan.grade.find(pts[s]); it != plan.grade.end()) grade[s] = it->second; continue; }
		std::unordered_map<int, double> d{ { s, 0.0 } };
		std::priority_queue<Q, std::vector<Q>, std::greater<Q>> q;
		q.push({ 0, s });
		double near = INF;
		while (!q.empty() && near == INF) {
			const auto [v, i] = q.top(); q.pop();
			if (v > d[i]) continue;
			int arms = 0;
			for (int k = first[i]; k < first[i + 1]; k++) arms += !adj[k].r && off[adj[k].j];
			if (i != s && arms > 2) { near = v; break; }
			for (int k = first[i]; k < first[i + 1]; k++) { const Link &l = adj[k]; if (l.r || under[l.j] || v + l.L > 90) continue; auto it = d.find(l.j); if (it == d.end() || v + l.L < it->second) { d[l.j] = v + l.L; q.push({ v + l.L, l.j }); } }
		}
		grade[s] = jmin(0.14, jmax(grade[s], TUNNEL_COVER / near));
	}
	std::priority_queue<Q> heap;
	auto need = [&](int i, double v) { v = jmin(v, tube[i] ? DEEP : MOST); if (v > sink[i] + 0.01) { sink[i] = v; heap.push({ v, i }); } };
	auto spread = [&] {
		while (!heap.empty()) {
			const auto [v, i] = heap.top(); heap.pop();
			if (v < sink[i]) continue;
			for (int k = first[i]; k < first[i + 1]; k++) {
				const Link &l = adj[k];
				if (l.r ? !rides(i) || !rides(l.j) : lift[l.j] > 0.3) continue;
				const bool inside = under[i] && under[l.j];
				const double c = v - (inside ? TUNNEL_GRADE : grade[i]) * l.L;
				if (!(c > 0.02 && c > sink[l.j])) continue;
				if (!inside && !under[l.j]) grade[l.j] = grade[i];
				sink[l.j] = c; heap.push({ c, l.j });
			}
		}
	};
	for (int i = 0; i < n; i++) if (under[i] && !(far[i] < IN)) need(i, base[i] + (tube[i] ? RAIL_COVER : TUNNEL_COVER) - roof[i]);
	// Too short for a middle of its own.
	for (const Piece *p : pieces) if (p->tunnel) { bool any = false; for (int i : p->n) any = any || !(far[i] < IN); if (!any) for (int i : p->n) need(i, base[i] + (p->rail ? RAIL_COVER : TUNNEL_COVER) - roof[i]); }
	spread();
	for (int round = 0; round < 4; round++) {
		for (const Pair &p : stacked) {
			const double h = jmin(base[p.a0] - sink[p.a0], base[p.a1] - sink[p.a1]);
			for (int k : { p.b0, p.b1 }) need(k, base[k] + (tube[k] ? RAIL_COVER : TUNNEL_COVER) - h);
		}
		if (heap.empty()) break;
		spread();
	}
	// Back up in time, however deep it went.
	std::vector<double> back(n, INF);
	std::priority_queue<Q, std::vector<Q>, std::greater<Q>> q;
	for (int i = 0; i < n; i++) if (held[i]) { back[i] = 0; q.push({ 0, i }); }
	while (!q.empty()) {
		const auto [d, i] = q.top(); q.pop();
		if (d > back[i]) continue;
		if (rides(i)) sink[i] = jmin(sink[i], d * RAIL_STEEP * 1.15);
		for (int k = first[i]; k < first[i + 1]; k++) { const Link &l = adj[k]; if (l.r && rides(l.j) && d + l.L < back[l.j] && d < 400) { back[l.j] = d + l.L; q.push({ d + l.L, l.j }); } }
	}
}

// Heights of all points:
//  base = terrain smoothed along the network, bridge decks interpolated between abutments, tunnels
//         between their portals;
//  lift = bridges that cross another way, with ramps on the connected ways;
//  sink = tunnels lie deep enough for what is above them, with ramps likewise.
void compute_heights(const std::vector<Piece *> &pieces, Pool &pool, const HeightGrid *terrain, const Options &o, const RailPlan &plan) {
	std::vector<int> number(pool.size(), -1), pts;
	std::vector<std::vector<Link>> links;
	std::vector<uint8_t> on, off, under;        // points used by a bridge, by a street, by a tunnel
	std::vector<double> road;                   // how far on foot to the next carriageway, as far as that matters
	for (Piece *pc : pieces) {
		pc->n.clear();
		for (int p : pc->at) {
			int &i = number[p];
			if (i < 0) { i = int(pts.size()); pts.push_back(p); links.emplace_back(); on.push_back(0); off.push_back(0); under.push_back(0); road.push_back(1e9); }
			pc->n.push_back(i);
		}
		for (size_t i = 0; i < pc->n.size(); i++) {
			(pc->tunnel ? under : pc->bridge ? on : off)[pc->n[i]] = 1;
			if (!pc->rail && !pc->bridge && !pc->way->tags["highway"].in({ "footway", "path", "pedestrian", "bridleway", "track", "steps", "cycleway" })) road[pc->n[i]] = 0;
			if (!i) continue;
			const int a = pc->n[i - 1], b = pc->n[i];
			const double L = dist(pool[pc->at[i - 1]], pool[pc->at[i]]);
			// Beside a street a way has to stay level with it. All others come down soon: a park full of causeways is hard to walk in.
			const Tags &t = pc->way->tags;
			const bool own = o.earthworks && !pc->bridge && !pc->rail && !pc->prof.sidewalk;
			const double grade = pc->rail ? o.rail_ramp_grade : own && t["highway"] == "steps" ? STAIRS : own && t["highway"].in({ "footway", "path", "pedestrian", "bridleway", "track" }) ? FOOTPATH : o.ramp_grade;
			links[a].push_back({ b, L, pc->rail, grade }); links[b].push_back({ a, L, pc->rail, grade });
		}
	}
	const int n = int(pts.size());
	// The two carriageways of a street are only tied together by what crosses it on foot: there the
	// ramps stay as steep as the street's, or one side would come down before the other.
	constexpr double CROSSING = 12;
	std::vector<int> near_road;
	for (int i = 0; i < n; i++) if (road[i] == 0) near_road.push_back(i);
	for (size_t k = 0; k < near_road.size(); k++) for (const Link &l : links[near_road[k]]) {
		const double d = road[near_road[k]] + l.L;
		if (d < CROSSING && d < road[l.j]) { road[l.j] = d; near_road.push_back(l.j); }
	}
	for (int i = 0; i < n; i++) for (Link &l : links[i]) if (l.grade == FOOTPATH && road[i] < CROSSING && road[l.j] < CROSSING) l.grade = o.ramp_grade;
	std::vector<int> first(size_t(n) + 1, 0);
	std::vector<Link> adj;
	for (int i = 0; i < n; i++) { adj.insert(adj.end(), links[i].begin(), links[i].end()); first[i + 1] = int(adj.size()); }
	links.clear();
	std::vector<double> base(n, 0.0);
	std::vector<uint8_t> free(n);               // points only bridges use have no ground
	for (int i = 0; i < n; i++) free[i] = (on[i] || under[i]) && !off[i];

	if (terrain) {
		std::vector<double> d(n), cur, next(n);
		for (int i = 0; i < n; i++) d[i] = terrain->sample(pool[pts[i]].x, pool[pts[i]].y);
		cur = d;
		const double K = o.grade_smoothing, KR = 60;
		for (int it = 0; it < 80 && !stopped(); it++) {
			for (int i = 0; i < n; i++) {
				if (free[i]) { next[i] = cur[i]; continue; }
				double num = d[i], den = 1;
				for (int k = first[i]; k < first[i + 1]; k++) {
					const Link &l = adj[k];
					if (free[l.j]) continue;
					const double c = (l.r ? KR : K) / jmax(l.L, 2);
					num += c * cur[l.j]; den += c;
				}
				next[i] = num / den;
			}
			std::swap(cur, next);
		}
		// Grade limiter: artefacts of the elevation model must not become walls.
		for (int it = 0; it < 300; it++) {
			bool moved = false;
			for (int i = 0; i < n; i++) {
				if (free[i]) continue;
				for (int k = first[i]; k < first[i + 1]; k++) {
					const Link &l = adj[k];
					if (l.j < i || free[l.j]) continue;
					const double dh = cur[l.j] - cur[i], lim = (l.r ? o.max_rail_grade : o.max_grade) * jmax(l.L, 0.5);
					if (std::fabs(dh) <= lim) continue;
					const double corr = (std::fabs(dh) - lim) / 2 * sgn(dh);
					cur[i] += corr; cur[l.j] -= corr; moved = true;
				}
			}
			if (!moved) break;
		}
		base = cur;
	}

	// Bridge-only points: inverse-distance interpolation from the abutments.
	std::vector<uint8_t> seen(n);
	std::vector<int> comp_of(n, -1);
	for (int s = 0; s < n; s++) {
		if (!free[s] || seen[s]) continue;
		std::vector<int> comp, stack{ s };
		OrderedSet<int> anchors;
		seen[s] = 1;
		while (!stack.empty()) {
			const int i = stack.back(); stack.pop_back();
			comp.push_back(i); comp_of[i] = s;
			for (int k = first[i]; k < first[i + 1]; k++) {
				const int j = adj[k].j;
				if (free[j]) { if (!seen[j]) { seen[j] = 1; stack.push_back(j); } } else anchors.add(j);
			}
		}
		if (!anchors.size()) {
			double m = 0;
			for (int i : comp) m += base[i];
			for (int i : comp) base[i] = m / double(comp.size());
			continue;
		}
		std::unordered_map<int, std::pair<double, double>> sum;
		for (int a : anchors.list) {
			std::unordered_map<int, double> dd{ { a, 0.0 } };
			using Q = std::pair<double, int>;
			std::priority_queue<Q, std::vector<Q>, std::greater<Q>> q;
			q.push({ 0, a });
			while (!q.empty()) {
				const auto [dv, i] = q.top(); q.pop();
				if (dv > dd[i]) continue;
				for (int k = first[i]; k < first[i + 1]; k++) {
					const Link &l = adj[k];
					if (comp_of[l.j] != s) continue;
					const double nd = dv + l.L;
					auto it = dd.find(l.j);
					if (it == dd.end() || nd < it->second) { dd[l.j] = nd; q.push({ nd, l.j }); }
				}
			}
			for (int i : comp) {
				auto it = dd.find(i);
				if (it == dd.end()) continue;
				const double w = 1 / jmax(it->second, 0.5);
				sum[i].first += w; sum[i].second += w * base[a];
			}
		}
		for (int i : comp) { auto it = sum.find(i); if (it != sum.end() && it->second.first > 0) base[i] = it->second.second / it->second.first; }
	}

	std::vector<double> lift(n, 0.0);
	if (o.elevate_bridges) {
		struct Ref { int k, i; };
		SegmentGrid<Ref> grid(30);
		for (size_t k = 0; k < pieces.size(); k++) for (size_t i = 0; i + 1 < pieces[k]->at.size(); i++) grid.insert(pool[pieces[k]->at[i]], pool[pieces[k]->at[i + 1]], { int(k), int(i) });
		std::unordered_set<int64_t> crossing;
		for (const Piece *pc : pieces) {
			if (!pc->bridge || crossing.count(pc->way->id)) continue;
			for (size_t i = 0; i + 1 < pc->at.size() && !crossing.count(pc->way->id); i++) {
				const Pt &a = pool[pc->at[i]], &b = pool[pc->at[i + 1]];
				for (auto *it : grid.query((a.x + b.x) / 2, (a.y + b.y) / 2, dist(a, b) / 2 + 1)) {
					const Piece &other = *pieces[it->data.k];
					if (other.way->id == pc->way->id || (other.bridge && other.layer >= pc->layer)) continue;
					if (it->a.id == a.id || it->a.id == b.id || it->b.id == a.id || it->b.id == b.id) continue;
					if (touches(a, b, it->a, it->b)) { crossing.insert(pc->way->id); break; }
				}
			}
		}
		// Deck heights are lower bounds; everything ramps down from the highest deck.
		std::priority_queue<std::pair<double, int>> heap;
		for (const Piece *pc : pieces) {
			if (!pc->bridge || !crossing.count(pc->way->id)) continue;
			const double H = o.bridge_height * std::max(1, pc->layer);
			for (int i : pc->n) if (H > lift[i]) lift[i] = H;
		}
		for (int i = 0; i < n; i++) if (lift[i] > 0) heap.push({ lift[i], i });
		while (!heap.empty()) {
			const auto [v, i] = heap.top(); heap.pop();
			if (v < lift[i]) continue;
			for (int k = first[i]; k < first[i + 1]; k++) {
				const Link &l = adj[k];
				const double c = v - l.grade * l.L;
				if (c > 0.02 && c > lift[l.j]) { lift[l.j] = c; heap.push({ c, l.j }); }
			}
		}
	}
	std::vector<double> sink(n, 0.0);
	bool deep = false;
	for (const Piece *pc : pieces) deep = deep || pc->tunnel;
	if (deep) sink_tunnels(pieces, pool, terrain, o, pts, first, adj, base, lift, off, under, plan, sink);
	for (int i = 0; i < n; i++) { Pt &p = pool[pts[i]]; p.h = base[i] + lift[i] - sink[i]; p.lift = lift[i]; p.bridge = on[i] ? 1 : 0; p.sink = sink[i]; }
}

// Splits pieces into edges between junction nodes.
void build_graph(std::vector<Piece> &pieces, const Pool &pool, const std::function<bool(int64_t)> &force, Graph &g) {
	struct Half { int p, seg, dir; };
	OrderedMap<int64_t, std::vector<Half>> inc;
	for (size_t pi = 0; pi < pieces.size(); pi++) {
		Piece &p = pieces[pi];
		p.visited.assign(p.at.size() - 1, 0);
		for (size_t i = 0; i + 1 < p.at.size(); i++) {
			inc[pool[p.at[i]].id].push_back({ int(pi), int(i), 1 });
			inc[pool[p.at[i + 1]].id].push_back({ int(pi), int(i), -1 });
		}
	}
	auto key = [&](int p, int dir) -> const std::string & { return dir > 0 ? pieces[p].key : pieces[p].key_rev; };
	OrderedSet<int64_t> jset;
	for (auto &[id, hs] : inc) if (hs.size() != 2 || force(id) || key(hs[0].p, -hs[0].dir) != key(hs[1].p, hs[1].dir)) jset.add(id);
	auto point = [&](const Half &h, bool end) -> const Pt & { return pool[pieces[h.p].at[end == (h.dir > 0) ? h.seg + 1 : h.seg]]; };
	auto walk = [&](int64_t start, const Half h0) {
		const Piece &first = pieces[h0.p];
		Edge e;
		e.pts.push_back(point(h0, false));
		OrderedSet<int64_t> ways;
		ways.add(first.way->id);
		Half he = h0;
		int64_t end;
		for (;;) {
			pieces[he.p].visited[he.seg] = 1;
			const Pt &q = point(he, true);
			if (dist(q, e.pts.back()) > 0.01) { e.pts.push_back(q); e.segs.push_back({ pieces[he.p].way, he.dir > 0 }); }
			else e.pts.back() = q;
			end = q.id;
			ways.add(pieces[he.p].way->id);
			if (jset.has(end)) break;
			const Half *other = nullptr;
			for (const Half &x : *inc.find(end)) if (!(x.p == he.p && x.seg == he.seg && x.dir == -he.dir)) { other = &x; break; }
			if (!other || pieces[other->p].visited[other->seg]) { jset.add(end); break; }
			he = *other;
		}
		if (e.pts.size() < 2) return;
		e.pts[0] = point(h0, false);
		e.prof = h0.dir > 0 ? first.prof : first.prof_rev;
		e.way = first.way;
		e.way_ids = std::move(ways.list);
		e.a = start; e.b = end;
		g.edges.push_back(std::move(e));
	};
	const std::vector<int64_t> starts = jset.list;
	for (int64_t id : starts) for (const Half &h : *inc.find(id)) if (!pieces[h.p].visited[h.seg]) walk(id, h);
	// Closed loops without any junction.
	for (size_t pi = 0; pi < pieces.size(); pi++) for (size_t i = 0; i < pieces[pi].visited.size(); i++) {
		if (pieces[pi].visited[i]) continue;
		const int64_t id = pool[pieces[pi].at[i]].id;
		jset.add(id);
		walk(id, { int(pi), int(i), 1 });
	}
	auto junction = [&](int64_t id, const Pt &p) -> Junction & {
		Junction *j = g.junctions.find(id);
		if (j) return *j;
		Junction &n = g.junctions[id];
		n.id = id; n.x = p.x; n.y = p.y; n.h = p.h; n.lift = p.lift; n.sink = p.sink; n.tags = p.tags;
		return n;
	};
	for (size_t i = 0; i < g.edges.size(); i++) {
		Edge &e = g.edges[i];
		e.index = int(i);
		junction(e.a, e.pts.front()).ends.push_back({ &e, true });
		junction(e.b, e.pts.back()).ends.push_back({ &e, false });
	}
}

// Trams without an `embedded` tag run in the street when most of their length lies inside
// a carriageway.
void mark_embedded(Graph &rail, Graph &road) {
	SegmentGrid<const Edge *> grid(25);
	for (const Edge &e : road.edges) if (!e.prof.tunnel) for (size_t i = 0; i + 1 < e.pts.size(); i++) grid.insert(e.pts[i], e.pts[i + 1], &e);
	for (Edge &e : rail.edges) {
		bool low = e.prof.tunnel;
		for (const Pt &q : e.pts) low = low || q.sink > 0.01;
		if (low) { e.prof.embedded = 0; continue; }
		if (e.prof.embedded >= 0) continue;
		if (e.prof.cls != "tram" && e.prof.cls != "light_rail") { e.prof.embedded = 0; continue; }
		const Cum cum = cumulative(e.pts);
		const double L = cum.back();
		int inside = 0, n = 0;
		for (double s = jmin(2, L / 2); s < L; s += 6) {
			n++;
			const PtS p = point_at(e.pts, cum, s);
			for (auto *it : grid.query(p, 15)) {
				const Near q = closest_on_segment(p, it->a, it->b);
				if (jhypot(q.x - p.x, q.y - p.y) < jmin(it->data->prof.hwL, it->data->prof.hwR) - 0.5) { inside++; break; }
			}
		}
		e.prof.embedded = n > 0 && double(inside) / n >= 0.6;
	}
}

// Inferred sidewalks go outside built-up areas, where a mapped footway runs parallel, and
// where a parallel carriageway leaves no room.
// Roundabouts nobody tagged: closed loops of one-way streets that are as good as round, without a
// corner and without a street through the middle.
struct OneWay { int64_t a, b; V2 p, q; };
std::vector<std::vector<int64_t>> untagged_rings(const std::vector<OneWay> &one, const std::vector<std::pair<V2, V2>> &all) {
	const double LONGEST = 330, SMALLEST = 150, ROUND = 0.85, CORNER = 60 * PI / 180;      // m, m2, circle = 1
	std::unordered_map<int64_t, std::vector<const OneWay *>> from;
	for (const OneWay &s : one) from[s.a].push_back(&s);
	std::vector<std::vector<int64_t>> out;
	std::set<std::vector<int64_t>> known;
	for (const OneWay &first : one) for (int side : { 1, -1 }) {        // right-hand traffic goes round to the left
		std::vector<int64_t> ids{ first.a };
		Pts at{ pt(first.p.x, first.p.y) };
		const OneWay *s = &first;
		double L = 0;
		while (true) {
			L += jhypot(s->q.x - s->p.x, s->q.y - s->p.y);
			if (s->b == first.a || L > LONGEST || ids.size() > 200) break;
			ids.push_back(s->b); at.push_back(pt(s->q.x, s->q.y));
			const OneWay *next = nullptr;
			double best = -CORNER;
			for (const OneWay *n : from[s->b]) {
				const V2 d{ s->q.x - s->p.x, s->q.y - s->p.y }, e{ n->q.x - n->p.x, n->q.y - n->p.y };
				const double turn = side * fd::atan2(d.x * e.y - d.y * e.x, d.x * e.x + d.y * e.y);
				if (turn > best && turn < CORNER) { best = turn; next = n; }
			}
			if (!next) break;
			s = next;
		}
		if (s->b != first.a || L > LONGEST || ids.size() < 6) continue;
		const double A = polygon_area(at) * side;
		if (std::fabs(A) < SMALLEST || 4 * PI * std::fabs(A) < ROUND * L * L) continue;
		std::vector<int64_t> key = ids;
		std::sort(key.begin(), key.end());
		if (std::adjacent_find(key.begin(), key.end()) != key.end() || !known.insert(key).second) continue;
		double x = 0, y = 0;
		for (const Pt &q : at) { x += q.x / double(at.size()); y += q.y / double(at.size()); }
		Pts inner = at;
		for (Pt &q : inner) { q.x = x + (q.x - x) * 0.8; q.y = y + (q.y - y) * 0.8; }
		bool through = false;
		for (auto &[p, q] : all) for (double t : { 0.0, 0.5, 1.0 }) through = through || (std::fabs(p.x - x) < LONGEST && std::fabs(p.y - y) < LONGEST && point_in_ring(p.x + (q.x - p.x) * t, p.y + (q.y - p.y) * t, inner));
		if (through) continue;
		ids.push_back(ids.front());
		out.push_back(std::move(ids));
	}
	return out;
}

// Guessed pavements at a roundabout: all around it or not at all, none in the middle or on the islands
// between the way in and the way out.
void ring_pavements(Net &net, const Options &o) {
	if (net.ring.empty()) return;
	struct Arm { Edge *e; V2 mid; };
	std::map<std::pair<double, double>, std::vector<Arm>> rings;
	std::map<std::pair<int64_t, std::pair<double, double>>, std::vector<Arm>> arms;
	auto left_of = [](const Edge &e, V2 q) {
		double best = INF, side = 0;
		for (size_t i = 0; i + 1 < e.pts.size(); i++) { const Near c = closest_on_segment(q.x, q.y, e.pts[i], e.pts[i + 1]); const double d = jhypot(c.x - q.x, c.y - q.y); if (d < best) { best = d; side = (e.pts[i + 1].x - e.pts[i].x) * (q.y - e.pts[i].y) - (e.pts[i + 1].y - e.pts[i].y) * (q.x - e.pts[i].x); } }
		return side > 0;
	};
	auto guessed = [](const Walk &w) { return w.src != "tag"; };
	for (Edge &e : net.road.edges) {
		if (e.prof.tunnel) continue;
		const Cum cum = cumulative(e.pts);
		const PtS m = point_at(e.pts, cum, cum.back() / 2);
		auto a = net.ring.find(e.a), b = net.ring.find(e.b);
		if (e.ring) { if (auto r = a != net.ring.end() ? a : b; r != net.ring.end()) rings[{ r->second.x, r->second.y }].push_back({ &e, { m.x, m.y } }); continue; }
		if ((a == net.ring.end()) == (b == net.ring.end()) || !e.prof.oneway || cum.back() > 45) continue;
		const V2 c = (a != net.ring.end() ? a : b)->second;
		arms[{ a != net.ring.end() ? e.b : e.a, { c.x, c.y } }].push_back({ &e, { m.x, m.y } });
	}
	for (auto &[c, l] : rings) {
		int yes = 0, no = 0;
		for (Arm &r : l) { const Walk &w = left_of(*r.e, { c.first, c.second }) ? r.e->prof.right : r.e->prof.left; (w.has ? yes : no)++; }
		for (Arm &r : l) {
			const bool left = left_of(*r.e, { c.first, c.second });
			Walk &in = left ? r.e->prof.left : r.e->prof.right, &out = left ? r.e->prof.right : r.e->prof.left;
			if (guessed(in)) in = { false, 0, "ring" };
			if (guessed(out) && out.has != (yes >= no)) out = yes >= no ? Walk{ true, o.sidewalk_width, "ring" } : Walk{ false, 0, "ring" };
		}
	}
	for (auto &[k, l] : arms) if (l.size() == 2) {
		// The bit of the ring that closes the island.
		auto on_ring = [&](const Edge &e) { return e.a == k.first ? e.b : e.a; };
		const int64_t p = on_ring(*l[0].e), q = on_ring(*l[1].e);
		for (Arm &r : rings[k.second]) if ((r.e->a == p && r.e->b == q) || (r.e->a == q && r.e->b == p)) { Walk &w = left_of(*r.e, { k.second.first, k.second.second }) ? r.e->prof.right : r.e->prof.left; if (guessed(w)) w = { false, 0, "ring" }; }
	}
	for (auto &[k, l] : arms) if (l.size() == 2) for (int i = 0; i < 2; i++) { Walk &w = left_of(*l[size_t(i)].e, l[size_t(1 - i)].mid) ? l[size_t(i)].e->prof.left : l[size_t(i)].e->prof.right; if (guessed(w)) w = { false, 0, "ring" }; }
}

// Pavements drawn beside a street that is wider here than on the map step aside instead of lying on it.
void step_aside(const std::vector<Piece> &roads, const std::vector<Piece> &paths, const std::vector<Piece> &rails, Pool &pool, const Net &net) {
	const double MOST = 3;
	struct Ref { const Piece *p; };
	SegmentGrid<Ref> grid(20);
	for (const Piece &p : roads) if (!p.tunnel && !p.bridge) for (size_t i = 0; i + 1 < p.at.size(); i++) grid.insert(pool[p.at[i]], pool[p.at[i + 1]], { &p });
	std::unordered_set<int> held;
	for (const Piece &p : rails) held.insert(p.at.begin(), p.at.end());
	std::unordered_map<int, V2> move;
	for (const Piece &p : paths) {
		if (p.tunnel || p.bridge || p.prof.cls == "steps") continue;
		for (size_t i = 0; i < p.at.size(); i++) {
			const Pt &q = pool[p.at[i]], &a = pool[p.at[i ? i - 1 : 0]], &b = pool[p.at[std::min(i + 1, p.at.size() - 1)]];
			if (net.road_info.has(q.id) || held.count(p.at[i])) continue;
			const V2 t = norm(b.x - a.x, b.y - a.y);
			V2 best{ 0, 0 };
			bool torn = false;
			for (auto *it : grid.query(q, 16)) {
				const Piece &r = *it->data.p;
				if (r.layer != p.layer) continue;
				const Near c = closest_on_segment(q, it->a, it->b);
				const V2 d = norm(it->b.x - it->a.x, it->b.y - it->a.y), n{ q.x - c.x, q.y - c.y };
				const double away = jhypot(n.x, n.y), hw = d.x * n.y - d.y * n.x > 0 ? r.prof.hwL : r.prof.hwR, want = hw + p.prof.width / 2;
				if (std::fabs(d.x * t.x + d.y * t.y) < 0.9 || c.t < 1e-6 || c.t > 1 - 1e-6 || away < hw * 0.5 || away > want - 0.05) continue;
				const double s = jmin(MOST, want - away) / away;
				const V2 m{ n.x * s, n.y * s };
				if (m.x * best.x + m.y * best.y < 0) torn = true;
				if (jhypot(m.x, m.y) > jhypot(best.x, best.y)) best = m;
			}
			if (torn || (best.x == 0 && best.y == 0)) continue;
			V2 &m = move[p.at[i]];
			if (jhypot(best.x, best.y) > jhypot(m.x, m.y)) m = best;
		}
	}
	for (auto &[i, m] : move) { pool[i].x += m.x; pool[i].y += m.y; }
}

void resolve_sidewalks(Graph &road, const Graph &rail, const std::vector<Piece> &paths, const Pool &pool, const std::vector<Pt> *buildings, const Options &o) {
	SegmentGrid<const Edge *> grid(25), road_grid(25);
	for (const Piece &p : paths) {
		if (!(p.prof.sidewalk || Str(p.prof.cls).in({ "footway", "path", "cycleway", "pedestrian" }))) continue;
		if (p.way->tags["footway"] == "crossing") continue;
		for (size_t i = 0; i + 1 < p.at.size(); i++) grid.insert(pool[p.at[i]], pool[p.at[i + 1]], nullptr);
	}
	for (const Edge &e : road.edges) if (!e.prof.tunnel) for (size_t i = 0; i + 1 < e.pts.size(); i++) road_grid.insert(e.pts[i], e.pts[i + 1], &e);
	const double BC = 40;
	std::unordered_map<int64_t, std::vector<int>> cells;
	auto cell = [](double gx, double gy) { return int64_t(gx) * 1000003 + int64_t(gy); };
	if (buildings) for (size_t i = 0; i < buildings->size(); i++) cells[cell(std::floor((*buildings)[i].x / BC), std::floor((*buildings)[i].y / BC))].push_back(int(i));
	std::vector<int> stamp(buildings ? buildings->size() : 0, -1);
	auto buildings_near = [&](const Edge &e, const Cum &cum, double L, double R) {
		int found = 0;
		for (double s = 0; s <= L; s += 10) {
			const PtS p = point_at(e.pts, cum, s);
			for (double gx = std::floor((p.x - R) / BC); gx <= std::floor((p.x + R) / BC); gx++) for (double gy = std::floor((p.y - R) / BC); gy <= std::floor((p.y + R) / BC); gy++) {
				auto it = cells.find(cell(gx, gy));
				if (it != cells.end()) for (int i : it->second) if (stamp[i] != e.index && dist((*buildings)[i], p) <= R) { stamp[i] = e.index; found++; }
			}
		}
		return found;
	};
	const double ws = o.sidewalk_width;
	SegmentGrid<int> pits(25);
	for (const Edge &e : rail.edges) if (!e.prof.tunnel) for (size_t i = 0; i + 1 < e.pts.size(); i++) if (jmax(e.pts[i].sink, e.pts[i + 1].sink) > 0.05) pits.insert(e.pts[i], e.pts[i + 1], 0);
	for (Edge &e : road.edges) {
		Profile &prof = e.prof;
		if (o.road_tunnels) {                   // nor beside a ramp
			int low = 0;
			for (const Pt &q : e.pts) low += q.sink > 1;
			if (low * 3 > int(e.pts.size())) for (Walk *w : { &prof.left, &prof.right }) if (w->src == "inferred") *w = { false, 0, "ramp" };
		}
		struct Side { Walk *w; int s; double hw; };
		std::vector<Side> sides;
		if (prof.left.src == "inferred") sides.push_back({ &prof.left, 1, prof.hwL });
		if (prof.right.src == "inferred") sides.push_back({ &prof.right, -1, prof.hwR });
		const bool inf_park = (prof.parkL.on && prof.parkL.inferred) || (prof.parkR.on && prof.parkR.inferred);
		if (sides.empty() && !inf_park) continue;
		const Cum cum = cumulative(e.pts);
		const double L = cum.back();
		bool built_up = true;
		if (!o.built_up_only) built_up = true;
		else if (prof.urban == "rural") built_up = false;
		else if (prof.urban != "urban" && buildings) built_up = (buildings_near(e, cum, L, 60) * 100) / jmax(L, 40) >= o.built_up_density;
		if (!built_up) {
			for (Side &s : sides) *s.w = { false, 0, "not-built-up" };
			for (auto [pk, hw] : { std::pair<Park *, double *>(&prof.parkL, &prof.hwL), std::pair<Park *, double *>(&prof.parkR, &prof.hwR) }) {
				if (!pk->on || !pk->inferred) continue;
				*hw -= pk->width; prof.width -= pk->width; *pk = Park();
			}
			continue;
		}
		std::vector<double> samples;
		const int ns = std::max(1, int(std::floor((L * 0.7) / 5)));
		for (int k = 0; k < ns; k++) samples.push_back(L * (0.15 + (0.7 * (k + 0.5)) / ns));
		for (Side &sd : sides) {
			const double hw = sd.hw;
			const int s = sd.s;
			auto near = [&](SegmentGrid<const Edge *> &g, const Pt &p, V2 t, double R) {
				const double nx = -t.y * s, ny = t.x * s;
				for (auto *it : g.query(p, R)) {
					if (it->data == &e) continue;
					const Near q = closest_on_segment(p, it->a, it->b);
					const double lat = (q.x - p.x) * nx + (q.y - p.y) * ny;
					const double accept = it->data ? hw + jmax(it->data->prof.hwL, it->data->prof.hwR) + 2 * ws + 1.5 : hw + ws + 7;
					if (lat < hw * 0.6 || lat > accept) continue;
					const V2 d = norm(it->b.x - it->a.x, it->b.y - it->a.y);
					if (std::fabs(d.x * t.x + d.y * t.y) < 0.87) continue;
					return true;
				}
				return false;
			};
			int path_hits = 0, road_hits = 0;
			for (double sl : samples) {
				const PtS p = point_at(e.pts, cum, sl);
				const Pt &a = e.pts[p.seg], &b = e.pts[p.seg + 1];
				const V2 t = norm(b.x - a.x, b.y - a.y);
				if (near(grid, p, t, hw + ws + 7)) path_hits++;
				else if (near(road_grid, p, t, hw + 2 * ws + 16)) road_hits++;
			}
			const double n = double(samples.size());
			// Nor where a track goes down beside the street.
			bool pit = false;
			if (!pits.empty()) for (double sl = 0; sl <= L && !pit; sl += 5) {
				const PtS p = point_at(e.pts, cum, sl);
				const V2 t = norm(e.pts[p.seg + 1].x - e.pts[p.seg].x, e.pts[p.seg + 1].y - e.pts[p.seg].y);
				for (auto *it : pits.query(p, hw + ws + 2.5)) {
					const Near q = closest_on_segment(p, it->a, it->b);
					const double lat = (q.x - p.x) * -t.y * s + (q.y - p.y) * t.x * s;
					if (lat > 0 && jhypot(q.x - p.x, q.y - p.y) < hw + ws + 2.3) { pit = true; break; }
				}
			}
			if (pit) { *sd.w = { false, 0, "ramp" }; continue; }
			if (path_hits / n >= 0.35) *sd.w = { false, 0, "separate-detected" };
			else if ((path_hits + road_hits) / n >= 0.5) *sd.w = { false, 0, "parallel-road" };
		}
	}
}

} // namespace

// Joins member ways into closed rings (node ids without the closing duplicate).
std::vector<std::vector<int64_t>> assemble_ids(const std::vector<std::vector<int64_t>> &ways) {
	std::deque<std::vector<int64_t>> pool;
	for (auto &w : ways) if (w.size() >= 2) pool.push_back(w);
	std::vector<std::vector<int64_t>> rings;
	while (!pool.empty()) {
		std::vector<int64_t> ring = std::move(pool.front());
		pool.pop_front();
		for (int guard = 0; ring.front() != ring.back() && guard < 10000; guard++) {
			const int64_t end = ring.back();
			auto it = std::find_if(pool.begin(), pool.end(), [&](auto &w) { return w.front() == end || w.back() == end; });
			if (it == pool.end()) break;
			std::vector<int64_t> w = std::move(*it);
			pool.erase(it);
			if (w.front() != end) std::reverse(w.begin(), w.end());
			ring.insert(ring.end(), w.begin() + 1, w.end());
		}
		if (ring.size() >= 4 && ring.front() == ring.back()) { ring.pop_back(); rings.push_back(std::move(ring)); }
	}
	return rings;
}
Rings assemble_rings(const std::vector<std::vector<int64_t>> &ways, const std::function<Pts(const std::vector<int64_t> &)> &points) {
	Rings out;
	for (auto &r : assemble_ids(ways)) out.push_back(points(r));
	return out;
}

void build_network(const Osm &osm, const Options &o, const HeightGrid *terrain, Net &net) {
	net.osm = &osm;
	net.proj = Projection(o.lat, o.lon);
	net.half = o.half;
	net.terrain = terrain;
	const double half = o.half;

	Pool pool;
	std::unordered_map<int64_t, int> projected;
	auto P = [&](int64_t id) {
		auto [it, fresh] = projected.try_emplace(id, int(pool.size()));
		if (fresh) {
			const Node *n = osm.nodes.find(id);
			const V2 q = net.proj.forward(n->lat, n->lon);
			Pt p;
			p.x = q.x; p.y = q.y; p.id = id; p.tags = n->tags.v.empty() ? nullptr : &n->tags;
			pool.push_back(p);
		}
		return it->second;
	};
	int64_t synth = -1;
	auto make = [&](double x, double y) { Pt p; p.x = x; p.y = y; p.id = synth--; pool.push_back(p); return int(pool.size()) - 1; };

	// Underground structures would stand on the ground above them.
	auto underground = [](const Tags &t) {
		if (t["location"].in({ "underground", "underwater" }) || t["tunnel"].in({ "yes", "culvert" })) return true;
		std::string lv(t["level"]);
		for (char &c : lv) if (c == ',') c = ';';
		double top = -INF;
		for (auto s : split(lv, ';')) { const double v = js_number(s); if (std::isfinite(v)) top = jmax(top, v); }
		if (top < 0 && std::isfinite(top)) return true;
		return js_number(t["layer"]) < 0 && t["location"] != "surface" && !t["height"].has() && !t["building:levels"].has();
	};
	for (auto &b : osm.buildings) { const V2 p = net.proj.forward(b.lat, b.lon); if (std::fabs(p.x) < half + 100 && std::fabs(p.y) < half + 100) net.building_centres.push_back(pt(p.x, p.y)); }

	auto ring2d = [&](const std::vector<int64_t> &ids) { Pts r; r.reserve(ids.size()); for (int64_t id : ids) { const Pt &q = pool[P(id)]; r.push_back(pt(q.x, q.y)); } return r; };
	std::vector<std::pair<const Way *, WayKind>> classified;
	const std::vector<V2> below = o.subways ? tracks_below(net) : std::vector<V2>();
	for (const Way &w0 : osm.ways) {
		const Way *w = &w0;
		size_t known = 0;
		for (int64_t id : w0.nodes) known += osm.nodes.has(id);
		if (known < 2) continue;
		if (known != w0.nodes.size()) {
			Way c{ w0.id, {}, w0.tags };
			for (int64_t id : w0.nodes) if (osm.nodes.has(id)) c.nodes.push_back(id);
			net.cut_ways.push_back(std::move(c));
			w = &net.cut_ways.back();
		}
		const Tags &t = w->tags;
		if ((t["building"] || t["building:part"]) && !t["highway"]) {
			double x = 0, y = 0;
			for (int64_t id : w->nodes) { const Pt &q = pool[P(id)]; x += q.x; y += q.y; }
			const Pt c = pt(x / double(w->nodes.size()), y / double(w->nodes.size()));
			if (t["building"]) net.building_centres.push_back(c);
			const bool closed = w->nodes.size() >= 4 && w->nodes.front() == w->nodes.back();
			if (closed && std::fabs(c.x) <= half && std::fabs(c.y) <= half && !underground(t))
				net.footprints.push_back({ ring2d({ w->nodes.begin(), w->nodes.end() - 1 }), {}, &t, { 'w', w->id, &t }, !t["building"], "" });
			continue;
		}
		WayKind c = classify_way(*w);
		if (c.kind == WayKind::None) continue;
		if (!below.empty() && (c.kind == WayKind::Path || c.kind == WayKind::Area) && of_station(net, *w, below)) continue;
		if (t["indoor"] == "yes" || (t["area"] == "yes" && c.kind != WayKind::Area)) continue;
		const bool under = is_tunnel(t) && o.road_tunnels && c.kind == WayKind::Road && t["highway"] != "service", rail_under = is_tunnel(t) && o.rail_tunnels && c.kind == WayKind::Rail;
		if (!o.include_tunnels && !under && !rail_under && is_tunnel(t)) continue;
		if ((c.kind == WayKind::Path && !o.include_paths) || (c.kind == WayKind::Area && !o.include_areas) || (c.kind == WayKind::Rail && !o.railways)) continue;
		classified.emplace_back(w, std::move(c));
	}
	const bool has_buildings = osm.has_buildings || !net.building_centres.empty();
	const double step = terrain ? o.densify_step : 0;

	// Road tunnels stay when they lead somewhere: two ways out, to a street or out of the map.
	std::unordered_set<const Way *> tunnels;
	Pts portals;
	if (o.road_tunnels) {
		std::unordered_map<int64_t, int64_t> parent;
		std::unordered_map<int64_t, int> outs;
		auto root = [&](int64_t i) { while (parent[i] != i) i = parent[i] = parent[parent[i]]; return i; };
		std::unordered_set<int64_t> street;
		for (auto &[w, c] : classified) {
			if (c.kind != WayKind::Road) continue;
			if (!is_tunnel(w->tags)) { street.insert(w->nodes.begin(), w->nodes.end()); continue; }
			tunnels.insert(w);
			for (int64_t id : w->nodes) if (!parent.count(id)) parent[id] = id;
			for (size_t i = 1; i < w->nodes.size(); i++) parent[root(w->nodes[i])] = root(w->nodes[0]);
		}
		auto inside = [&](int64_t id) { const Pt &q = pool[P(id)]; return std::fabs(q.x) < half && std::fabs(q.y) < half; };
		for (const Way *w : tunnels) for (size_t i = 0; i < w->nodes.size(); i++) if (i && inside(w->nodes[i]) != inside(w->nodes[i - 1])) outs[root(w->nodes[i])]++;
		for (auto &kv : parent) if (street.count(kv.first) && inside(kv.first)) outs[root(kv.first)]++;
		for (auto it = tunnels.begin(); it != tunnels.end();) if (outs[root((*it)->nodes[0])] < 2) it = tunnels.erase(it); else ++it;
		classified.erase(std::remove_if(classified.begin(), classified.end(), [&](const auto &q) { return q.second.kind == WayKind::Road && is_tunnel(q.first->tags) && !tunnels.count(q.first); }), classified.end());
		for (const Way *w : tunnels) for (int64_t id : w->nodes) if (street.count(id)) portals.push_back(pool[P(id)]);
	}
	Pts mouths;                                 // of rail tunnels
	if (o.rail_tunnels) {
		std::unordered_set<int64_t> track;
		for (auto &[w, c] : classified) if (c.kind == WayKind::Rail && !is_tunnel(w->tags)) track.insert(w->nodes.begin(), w->nodes.end());
		for (auto &[w, c] : classified) if (c.kind == WayKind::Rail && is_tunnel(w->tags)) for (int64_t id : w->nodes) if (track.count(id)) mouths.push_back(pool[P(id)]);
	}
	// On flat ground only ramps need points in between.
	auto step_of = [&](const Way &w) {
		if (step > 0 || (portals.empty() && mouths.empty())) return step;
		if (!mouths.empty() && w.tags["railway"] && !w.tags["highway"]) {
			if (is_tunnel(w.tags)) return o.densify_step;
			for (size_t i = 0; i + 1 < w.nodes.size(); i++) for (const Pt &p : mouths) { const Near c = closest_on_segment(p.x, p.y, pool[P(w.nodes[i])], pool[P(w.nodes[i + 1])]); if (jhypot(c.x - p.x, c.y - p.y) < 260) return o.densify_step; }
		}
		if (tunnels.count(&w)) return o.densify_step;
		for (int64_t id : w.nodes) { const Pt &q = pool[P(id)]; for (const Pt &p : portals) if (dist(p, q) < 160) return o.densify_step; }
		return 0.0;
	};
	// Down there nobody walks and nobody parks.
	Options bare = o;
	bare.infer_sidewalks = bare.parking = false;
	auto profile_of = [&](const Way &w, const std::string &cls) {
		if (!tunnels.count(&w)) return road_profile(w, cls, o);
		Profile p = road_profile(w, cls, bare);
		p.left = p.right = { false, 0, "tunnel" };
		p.tunnel = true;
		p.hwL += 0.8; p.hwR += 0.8; p.width += 1.6;      // room beside the lanes
		return p;
	};

	// Curves between the mapped nodes. Stairs and crossings stay straight.
	SmoothCurves curves;
	auto group_of = [](const Way &w, const WayKind &c) { return c.kind == WayKind::Road ? 0 : c.kind == WayKind::Rail ? 1 : c.kind == WayKind::Path && w.tags["highway"] != "steps" ? 2 : -1; };
	if (o.smooth_segment > 0) {
		std::vector<SmoothCurves::Item> items;
		std::unordered_set<int64_t> held;       // nodes of anything else: crossings, squares
		for (auto &[w, c] : classified) if (group_of(*w, c) < 0) held.insert(w->nodes.begin(), w->nodes.end());
		for (auto &[w, c] : classified) {
			const int gr = group_of(*w, c);
			if (gr < 0) continue;
			const Profile p = gr == 0 ? profile_of(*w, c.cls) : gr == 1 ? rail_profile(*w) : path_profile(*w, c.cls, o);
			SmoothCurves::Item it{ gr, jmax(p.hwL, p.hwR) + (gr == 0 && (p.left.has || p.right.has) ? o.sidewalk_width : 0), w->nodes, {}, {} };
			for (int64_t id : w->nodes) { const Pt &q = pool[P(id)]; it.at.push_back({ q.x, q.y }); it.tagged.push_back(q.tags || held.count(id)); }
			items.push_back(std::move(it));
		}
		curves.build(items, o.smooth_segment);
		// Roundabouts are round, not as many-sided as they were drawn.
		if (o.clean_streets) {
			std::vector<std::vector<int64_t>> parts;
			for (const Way &w : osm.ways) if (w.tags["highway"] && w.tags["junction"].in({ "roundabout", "circular" }) && !is_tunnel(w.tags)) parts.push_back(w.nodes);
			std::vector<std::vector<int64_t>> rings = assemble_ids(parts);
			std::vector<OneWay> one;
			std::vector<std::pair<V2, V2>> all;
			for (auto &[w, c] : classified) if (c.kind == WayKind::Road && !is_tunnel(w->tags)) {
				const Str ow = w->tags["oneway"];
				const bool along = ow.in({ "yes", "true", "1" }), round = w->tags["junction"].in({ "roundabout", "circular" });
				for (size_t i = 1; i < w->nodes.size(); i++) {
					const int64_t a = w->nodes[i - 1], b = w->nodes[i];
					const V2 p{ pool[P(a)].x, pool[P(a)].y }, q{ pool[P(b)].x, pool[P(b)].y };
					all.push_back({ p, q });
					if (a == b || round || c.cls == "service") continue;
					if (along) one.push_back({ a, b, p, q });
					else if (ow == "-1") one.push_back({ b, a, q, p });
				}
			}
			for (std::vector<int64_t> &r : untagged_rings(one, all)) rings.push_back(std::move(r));
			for (const std::vector<int64_t> &ids : rings) {
				std::vector<std::pair<int64_t, V2>> q;
				for (int64_t id : ids) if (osm.nodes.find(id) && (q.empty() || q.back().first != id)) { const Pt &p = pool[P(id)]; q.push_back({ id, V2{ p.x, p.y } }); }
				if (q.size() > 1 && q.front().first == q.back().first) q.pop_back();
				if (q.size() < 4) continue;
				double A = 0, x = 0, y = 0;
				for (size_t i = 0; i < q.size(); i++) { const V2 &a = q[i].second, &b = q[(i + 1) % q.size()].second; const double k = a.x * b.y - b.x * a.y; A += k; x += (a.x + b.x) * k; y += (a.y + b.y) * k; }
				if (std::fabs(A) < 40) continue;
				const V2 C{ x / (3 * A), y / (3 * A) };
				for (size_t i = 0; i < q.size(); i++) {
					net.ring[q[i].first] = C;
					const auto *a = &q[i], *b = &q[(i + 1) % q.size()];
					if (a->first > b->first) std::swap(a, b);
					const double a0 = fd::atan2(a->second.y - C.y, a->second.x - C.x), r0 = jhypot(a->second.x - C.x, a->second.y - C.y), r1 = jhypot(b->second.x - C.x, b->second.y - C.y);
					double turn = fd::atan2(b->second.y - C.y, b->second.x - C.x) - a0;
					while (turn > PI) turn -= 2 * PI;
					while (turn < -PI) turn += 2 * PI;
					const int n = int(jmin(std::fabs(turn) * 180 / PI / 8, std::fabs(turn) * jmin(r0, r1) / 1.5));
					if (std::fabs(turn) > 2.2 || n < 2) continue;
					std::vector<V2> &out = curves.points[0][{ a->first, b->first }];
					out.clear();
					for (int k = 1; k < n; k++) { const double t = double(k) / n, w = a0 + turn * t, r = r0 + (r1 - r0) * t; out.push_back({ C.x + fd::cos(w) * r, C.y + fd::sin(w) * r }); }
				}
			}
		}
		for (auto &[id, at] : curves.moved) { Pt &q = pool[P(id)]; q.x = at.x; q.y = at.y; }
	}

	std::vector<Piece> roads, paths, rails, crossings;
	for (auto &[w, c] : classified) {
		if (c.kind == WayKind::Area) {
			Pts poly = clip_polygon(ring2d({ w->nodes.begin(), w->nodes.end() - 1 }), half);
			if (poly.size() >= 3) net.areas.push_back({ std::move(poly), {}, { 'w', w->id, &w->tags }, c.cls, c.material, c.island });
			continue;
		}
		// Clip to the square; a cut gets a point of its own.
		std::vector<std::vector<int>> parts;
		std::vector<int> cur;
		std::vector<int> line;
		const int gr = group_of(*w, c);
		for (size_t i = 0; i < w->nodes.size(); i++) {
			const int64_t id = w->nodes[i];
			if (gr >= 0 && i > 0) {
				const int64_t prev = w->nodes[i - 1];
				auto it = curves.points[gr].find({ std::min(prev, id), std::max(prev, id) });
				if (it != curves.points[gr].end()) {
					const std::vector<V2> &q = it->second;
					for (size_t k = 0; k < q.size(); k++) { const V2 v = q[prev < id ? k : q.size() - 1 - k]; line.push_back(make(v.x, v.y)); }
				}
			}
			line.push_back(P(id));
		}
		for (size_t i = 0; i + 1 < line.size(); i++) {
			const int ia = line[i], ib = line[i + 1];
			const Pt a = pool[ia], b = pool[ib];
			double t0, t1;
			if (!clip_segment(a, b, half, t0, t1)) { if (!cur.empty()) { parts.push_back(cur); cur.clear(); } continue; }
			auto at = [&](double t) { return make(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t); };
			if (cur.empty()) cur = { t0 > 1e-9 ? at(t0) : ia };
			else if (t0 > 1e-9) { parts.push_back(cur); cur = { at(t0) }; }
			if (t1 < 1 - 1e-9) { cur.push_back(at(t1)); parts.push_back(cur); cur.clear(); }
			else cur.push_back(ib);
		}
		if (!cur.empty()) parts.push_back(cur);
		for (auto &part : parts) {
			if (part.size() < 2) continue;
			Piece pc;
			const double step = step_of(*w);
			if (step > 0) {                     // no segment longer than `step`
				pc.at.push_back(part[0]);
				for (size_t i = 0; i + 1 < part.size(); i++) {
					const Pt a = pool[part[i]], b = pool[part[i + 1]];
					const int n = int(std::ceil(dist(a, b) / step));
					for (int k = 1; k < n; k++) pc.at.push_back(make(a.x + ((b.x - a.x) * k) / n, a.y + ((b.y - a.y) * k) / n));
					pc.at.push_back(part[i + 1]);
				}
			} else pc.at = part;
			pc.way = w;
			pc.bridge = is_bridge(w->tags);
			pc.tunnel = tunnels.count(w);
			const double ly = parse_int(w->tags["layer"]);
			pc.layer = std::isnan(ly) ? 0 : int(ly);
			switch (c.kind) {
				case WayKind::Road: pc.prof = profile_of(*w, c.cls); pc.prof_rev = flip_profile(pc.prof); pc.key = road_key(pc.prof); pc.key_rev = road_key(pc.prof_rev); roads.push_back(std::move(pc)); break;
				case WayKind::Path: pc.prof = pc.prof_rev = path_profile(*w, c.cls, o); pc.key = pc.key_rev = path_key(pc.prof); paths.push_back(std::move(pc)); break;
				case WayKind::Rail: pc.prof = pc.prof_rev = rail_profile(*w); pc.tunnel = pc.prof.tunnel = pc.prof_rev.tunnel = is_tunnel(w->tags) && o.rail_tunnels; pc.key = pc.key_rev = rail_key(pc.prof); pc.rail = true; rails.push_back(std::move(pc)); break;
				default: pc.style = c.style; pc.width = parse_length(w->tags["width"]).value_or(o.crossing_width); crossings.push_back(std::move(pc));
			}
		}
	}

	// Multipolygons: squares with holes, area:highway relations, buildings.
	for (const Relation &r : osm.relations) {
		if (r.tags["type"] != "multipolygon") continue;
		const bool part = !r.tags["building"] && o.building_tags && r.tags["building:part"], house = r.tags["building"] || part;
		const WayKind c = house ? WayKind() : area_kind(r.tags);
		if (!house && (c.kind == WayKind::None || !o.include_areas)) continue;
		std::vector<std::vector<int64_t>> outer, inner;
		for (const Member &m : r.members) {
			const Way *w = m.way ? osm.way(m.ref) : nullptr;
			if (!w) continue;
			auto &to = m.role == "inner" ? inner : outer;
			to.emplace_back();
			for (int64_t id : w->nodes) if (osm.nodes.has(id)) to.back().push_back(id);
		}
		const Rings outers = assemble_rings(outer, ring2d), inners = assemble_rings(inner, ring2d);
		for (const Pts &q : outers) {
			Rings holes;
			for (const Pts &h : inners) if (point_in_ring(h[0], q)) holes.push_back(h);
			if (house) {
				Pt m;
				for (const Pt &p : q) { m.x += p.x / double(q.size()); m.y += p.y / double(q.size()); }
				if (!part) net.building_centres.push_back(m);
				if (std::fabs(m.x) > half || std::fabs(m.y) > half || underground(r.tags)) continue;
				net.footprints.push_back({ q, std::move(holes), &r.tags, { 'r', r.id, &r.tags }, part, "" });
				continue;
			}
			Rings cut;
			for (const Pts &h : holes) { Pts x = clip_polygon(h, half); if (x.size() >= 3) cut.push_back(std::move(x)); }
			Pts poly = clip_polygon(q, half);
			if (poly.size() >= 3) net.areas.push_back({ std::move(poly), std::move(cut), { 'r', r.id, &r.tags }, c.cls, c.material, c.island });
		}
	}

	if (o.joined_buildings) weld_outlines(net.footprints);

	// Drives that end before they have crossed the pavement would only cut it in pieces.
	if (o.merged_junctions) {
		struct Use { int roads = 0, others = 0; double wide = 0; };
		std::unordered_map<int, Use> use;
		for (const Piece &p : roads) for (size_t i = 0; i < p.at.size(); i++) { Use &u = use[p.at[i]]; u.roads += i && i + 1 < p.at.size() ? 2 : 1; u.wide = jmax(u.wide, jmax(p.prof.hwL, p.prof.hwR)); }
		for (auto *l : { &paths, &crossings }) for (const Piece &p : *l) for (int i : p.at) use[i].others++;
		roads.erase(std::remove_if(roads.begin(), roads.end(), [&](const Piece &p) {
			if (p.prof.cls != "service" || p.at.size() > 12) return false;
			double L = 0;
			for (size_t i = 0; i + 1 < p.at.size(); i++) { L += dist(pool[p.at[i]], pool[p.at[i + 1]]); if (i && use[p.at[i]].roads > 2) return false; }
			for (auto [a, b] : { std::pair(p.at.front(), p.at.back()), std::pair(p.at.back(), p.at.front()) }) {
				const Pt &q = pool[b];
				if (use[a].roads > 2 && use[b].roads == 1 && !use[b].others && jmax(std::fabs(q.x), std::fabs(q.y)) < half - 1 && L < use[a].wide + o.sidewalk_width + 5) return true;
			}
			return false;
		}), roads.end());
	}

	RailPlan plan;
	if (!mouths.empty()) plan_rail_tunnels(rails, { &roads, &paths, &crossings }, pool, make, plan);
	else if (o.rail_tunnels) rails.erase(std::remove_if(rails.begin(), rails.end(), [](const Piece &p) { return p.tunnel; }), rails.end());

	std::vector<Piece *> all;
	for (auto *l : { &roads, &paths, &rails, &crossings }) for (Piece &p : *l) all.push_back(&p);
	compute_heights(all, pool, terrain, o, plan);
	// Ramps of tracks are edges of their own: beside them is a wall, and no street around them.
	if (!plan.grade.empty()) {
		std::vector<Piece> parts;
		for (Piece &p : rails) {
			auto low = [&](size_t i) { return pool[p.at[i]].sink > 0.01 || pool[p.at[i + 1]].sink > 0.01; };
			if (p.tunnel) { parts.push_back(std::move(p)); continue; }
			for (size_t i = 0; i + 1 < p.at.size();) {
				size_t j = i + 1;
				while (j + 1 < p.at.size() && low(j) == low(i)) j++;
				Piece q = p;
				q.at.assign(p.at.begin() + long(i), p.at.begin() + long(j) + 1);
				if (low(i)) { q.key += "|ramp"; q.key_rev = q.key; }
				parts.push_back(std::move(q));
				i = j;
			}
		}
		rails.swap(parts);
	}

	// Per road node: widest half-width and local direction (for paths and crossings there).
	for (const Piece &rp : roads) {
		if (rp.tunnel) continue;
		const double hw = jmax(rp.prof.hwL, rp.prof.hwR);
		const int n = int(rp.at.size());
		for (int i = 0; i < n; i++) {
			const Pt &p = pool[rp.at[i]], &a = pool[rp.at[std::max(0, i - 1)]], &b = pool[rp.at[std::min(n - 1, i + 1)]];
			const V2 t = norm(b.x - a.x, b.y - a.y);
			if (RoadInfo *cur = net.road_info.find(p.id)) { cur->count++; if (hw > cur->hw) { cur->hw = hw; cur->tx = t.x; cur->ty = t.y; } }
			else net.road_info[p.id] = { hw, t.x, t.y, p.h, 1, i > 0 && i < n - 1 };
		}
	}
	auto on_road = [&](int64_t id) { return net.road_info.has(id); };
	build_graph(roads, pool, [](int64_t) { return false; }, net.road);
	if (o.clean_streets) step_aside(roads, paths, rails, pool, net);
	build_graph(paths, pool, on_road, net.path);
	build_graph(rails, pool, on_road, net.rail);
	mark_embedded(net.rail, net.road);
	resolve_sidewalks(net.road, net.rail, paths, pool, has_buildings ? &net.building_centres : nullptr, o);
	if (o.clean_streets) {
		for (Edge &e : net.road.edges) {
			auto a = net.ring.find(e.a), b = net.ring.find(e.b);
			e.ring = e.way->tags["junction"].in({ "roundabout", "circular" });
			if (e.ring || a == net.ring.end() || b == net.ring.end() || a->second.x != b->second.x || a->second.y != b->second.y || !e.prof.oneway) continue;
			const Cum cum = cumulative(e.pts);
			const PtS m = point_at(e.pts, cum, cum.back() / 2);
			const V2 C = a->second;
			const double r0 = jhypot(e.pts.front().x - C.x, e.pts.front().y - C.y), r1 = jhypot(e.pts.back().x - C.x, e.pts.back().y - C.y), r = jhypot(m.x - C.x, m.y - C.y);
			e.ring = r > 0.75 * jmin(r0, r1) && r < 1.35 * jmax(r0, r1);
		}
		ring_pavements(net, o);
	}
	if (o.merged_junctions) merge_junctions(net.road);

	for (const Piece &c : crossings) {
		Crossing x{ {}, c.way, c.style, c.width, c.bridge, c.layer };
		for (int i : c.at) { x.pts.push_back(pool[i]); net.crossing_way_nodes.insert(pool[i].id); }
		net.crossings.push_back(std::move(x));
	}
	// Crossings mapped only as nodes on roads.
	if (o.crossings) for (auto &[id, info] : net.road_info) {
		if (id < 0 || net.crossing_way_nodes.count(id)) continue;
		const Node *n = osm.nodes.find(id);
		if (!n || n->tags["highway"] != "crossing") continue;
		const Junction *j = net.road.junctions.find(id);
		if (j && j->ends.size() != 2) continue;
		std::string style = crossing_style(n->tags);
		if (style == "none") continue;
		const Pt &p = pool[P(id)];
		net.crossing_nodes.push_back({ id, p.x, p.y, info.h, info.hw, info.tx, info.ty, style, &n->tags });
	}
}

// ---------- junctions (junction.js) ----------
namespace {
constexpr double ANG_STRAIGHT = (165 * PI) / 180, ACUTE = (30 * PI) / 180, MEDIAN_TRIM = 3;
double arc_points(const Pt &C, V2 di, V2 dj, double phi, double r, Pts &out) {
	const double half = phi / 2, t = r / fd::tan(half);
	if (r < 0.15) { out = { pt(C.x, C.y) }; return 0; }
	const Pt T1 = pt(C.x + di.x * t, C.y + di.y * t), T2 = pt(C.x + dj.x * t, C.y + dj.y * t);
	double bx = di.x + dj.x, by = di.y + dj.y;
	const double bl = jhypot(bx, by);
	bx /= bl; by /= bl;
	const double oc = r / fd::sin(half), ox = C.x + bx * oc, oy = C.y + by * oc, a1 = fd::atan2(T1.y - oy, T1.x - ox), sweep = PI - phi;
	const int n = int(jmax(2, std::ceil(sweep / (PI / 14))));
	out.clear();
	for (int k = 0; k <= n; k++) { const double a = a1 - (sweep * k) / n; out.push_back(pt(ox + fd::cos(a) * r, oy + fd::sin(a) * r)); }
	out[0] = T1; out[n] = T2;
	return t;
}
} // namespace

double corner_arc(V2 c, V2 di, V2 dj, double phi, double r, Pts &out) { return arc_points(pt(c.x, c.y), di, dj, phi, r, out); }
Solution solve_junction(double jx, double jy, const std::vector<EndDesc> &ends) {
	const int n = int(ends.size());
	Solution s;
	std::vector<double> ang;
	for (int i = 0; i < n; i++) { ang.push_back(fd::atan2(ends[i].dir.y, ends[i].dir.x)); s.order.push_back(i); s.trims.push_back(ends[i].min_trim); }
	std::stable_sort(s.order.begin(), s.order.end(), [&](int p, int q) { return ang[p] < ang[q]; });
	if (n < 2) return s;
	auto &trims = s.trims;
	for (int k = 0; k < n; k++) {
		const int i = s.order[k], j = s.order[(k + 1) % n];
		const EndDesc &ei = ends[i], &ej = ends[j];
		double phi = ang[j] - ang[i];
		if (k == n - 1) phi += 2 * PI;
		const V2 di = ei.dir, dj = ej.dir, ni{ -di.y, di.x };
		s.corners.push_back({ i, j, phi });
		Corner &c = s.corners.back();
		auto median = [&] {
			c.type = Corner::Median;
			trims[i] = jmax(trims[i], jmin(MEDIAN_TRIM, ei.max_trim));
			trims[j] = jmax(trims[j], jmin(MEDIAN_TRIM, ej.max_trim));
		};
		if (phi < ACUTE) { median(); continue; }
		if (phi < ANG_STRAIGHT) {
			const double sn = fd::sin(phi), cs = fd::cos(phi);
			auto meet = [&](double wi, double wj) { return V2{ (wj + wi * cs) / sn, (wi + wj * cs) / sn }; };
			const V2 m = meet(ei.hwL, ej.hwR);
			const double a = m.x, b = m.y;
			if (a >= 0 && b >= 0 && a <= ei.max_trim && b <= ej.max_trim) {
				const Pt C = pt(jx + di.x * a + ni.x * ei.hwL, jy + di.y * a + ni.y * ei.hwL);
				const double tan = fd::tan(phi / 2), t_max = jmin(ei.max_trim - a, ej.max_trim - b), r = jmin(jmin(ei.r, ej.r), jmax(0, t_max) * tan);
				const double at = arc_points(C, di, dj, phi, r, c.arc);
				c.type = Corner::Fillet;
				c.r = r;
				trims[i] = jmax(trims[i], a + at);
				trims[j] = jmax(trims[j], b + at);
				if (ei.swL > 0 || ej.swR > 0) {
					const double wa = ei.swL != 0 ? ei.swL : ej.swR, wb = ej.swR != 0 ? ej.swR : ei.swL;
					const V2 q = meet(ei.hwL + wa, ej.hwR + wb);
					const double ro = jmax(0, r - (wa + wb) / 2), to = ro / tan;
					if (q.x >= 0 && q.y >= 0 && q.x + to <= ei.max_trim && q.y + to <= ej.max_trim) {
						arc_points(pt(jx + di.x * q.x + ni.x * (ei.hwL + wa), jy + di.y * q.x + ni.y * (ei.hwL + wa)), di, dj, phi, ro, c.outer);
						c.has_outer = c.sidewalk = true;
						c.wa = wa; c.wb = wb;
						trims[i] = jmax(trims[i], q.x + to);
						trims[j] = jmax(trims[j], q.y + to);
					}
				}
				continue;
			}
			if (a > ei.max_trim || b > ej.max_trim) { median(); continue; }
		}
		if (ei.swL > 0 && ej.swR > 0) { c.joint = true; c.wa = ei.swL; c.wb = ej.swR; }
	}
	for (int i = 0; i < n; i++) trims[i] = jmin(trims[i], ends[i].max_trim);
	return s;
}

} // namespace osmcore::gen
