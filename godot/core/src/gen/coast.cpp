// Sea from coastlines (coast.js): ways with the water on their right are joined into chains,
// clipped to the square, and the water side is closed along its border.
#include "gen.h"

namespace osmcore::gen {
namespace {
double border_t(const Pt &p, double h) {        // along the border, clockwise from the top-left corner
	const double top = std::fabs(p.y - h), right = std::fabs(p.x - h), bottom = std::fabs(p.y + h), left = std::fabs(p.x + h), m = std::min({ top, right, bottom, left });
	if (m == top) return p.x + h;
	if (m == right) return 2 * h + (h - p.y);
	if (m == bottom) return 4 * h + (h - p.x);
	return 6 * h + (p.y + h);
}
bool clip_t(const Pt &a, const Pt &b, double h, double &t0, double &t1) {
	t0 = 0; t1 = 1;
	const double dx = b.x - a.x, dy = b.y - a.y, pq[4][2] = { { -dx, a.x + h }, { dx, h - a.x }, { -dy, a.y + h }, { dy, h - a.y } };
	for (auto &[p, q] : pq) {
		if (p == 0) { if (q < 0) return false; continue; }
		const double r = q / p;
		if (p < 0) { if (r > t1) return false; if (r > t0) t0 = r; }
		else { if (r < t0) return false; if (r < t1) t1 = r; }
	}
	return t1 - t0 > 1e-9;
}
struct Piece { Pts pts; double tA = 0, tB = 0; bool closed = false, used = false; };
void clip_polyline(const Pts &pts, double h, std::vector<Piece> &out) {
	Piece cur;
	bool open = false;
	auto done = [&] { if (cur.closed && cur.pts.size() >= 2) out.push_back(cur); open = false; };
	auto at = [](const Pt &a, const Pt &b, double t) { return pt(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t); };
	for (size_t k = 0; k + 1 < pts.size(); k++) {
		const Pt &a = pts[k], &b = pts[k + 1];
		double t0, t1;
		if (!clip_t(a, b, h, t0, t1)) { if (open) done(); continue; }
		if (!open) { const Pt e = at(a, b, t0); cur = Piece(); cur.pts = { e }; cur.tA = border_t(e, h); open = true; }
		if (t1 < 1) { const Pt x = at(a, b, t1); cur.pts.push_back(x); cur.tB = border_t(x, h); cur.closed = true; done(); }
		else cur.pts.push_back(pt(b.x, b.y));
	}
}
} // namespace

std::vector<Cover> sea_areas(const Net &net) {
	const Osm &osm = *net.osm;
	const double h = net.half;
	std::vector<Cover> out;
	std::vector<const Way *> ways;
	for (const Way &w : osm.ways) if (w.tags["natural"] == "coastline" && w.nodes.size() >= 2) ways.push_back(&w);
	if (ways.empty()) return out;
	std::unordered_map<int64_t, std::vector<const Way *>> by_start;
	for (const Way *w : ways) by_start[w->nodes[0]].push_back(w);
	std::unordered_set<const Way *> used;
	struct Chain { Pts pts; bool closed; };
	std::vector<Chain> chains;
	for (const Way *w0 : ways) {
		if (!used.insert(w0).second) continue;
		std::deque<int64_t> ids(w0->nodes.begin(), w0->nodes.end());
		for (int guard = 0; guard < 10000 && ids.front() != ids.back(); guard++) {
			const Way *nx = nullptr;
			auto it = by_start.find(ids.back());
			if (it != by_start.end()) for (const Way *w : it->second) if (!used.count(w)) { nx = w; break; }
			if (!nx) break;
			used.insert(nx);
			ids.insert(ids.end(), nx->nodes.begin() + 1, nx->nodes.end());
		}
		for (int guard = 0; guard < 10000 && ids.front() != ids.back(); guard++) {
			const Way *pv = nullptr;
			for (const Way *w : ways) if (!used.count(w) && w->nodes.back() == ids.front()) { pv = w; break; }
			if (!pv) break;
			used.insert(pv);
			ids.insert(ids.begin(), pv->nodes.begin(), pv->nodes.end() - 1);
		}
		Pts pts;
		for (int64_t id : ids) if (const Node *n = osm.nodes.find(id)) { const V2 q = net.proj.forward(n->lat, n->lon); pts.push_back(pt(q.x, q.y)); }
		if (pts.size() >= 2) chains.push_back({ std::move(pts), ids.front() == ids.back() });
	}
	auto inside = [&](const Pt &p) { return std::fabs(p.x) < h && std::fabs(p.y) < h; };
	Rings islands, lagoons;
	std::vector<Pts> polylines;
	bool box_is_sea = false;
	for (const Chain &c : chains) {
		if (c.closed) {
			const Pts ring(c.pts.begin(), c.pts.end() - 1);
			if (ring.size() < 3) continue;
			const bool ccw = polygon_area(ring) > 0;
			const auto k = std::find_if(ring.begin(), ring.end(), [&](const Pt &p) { return !inside(p); });
			if (k == ring.end()) { (ccw ? islands : lagoons).push_back(ring); continue; }
			// A ring that crosses the border is clipped like an open chain, starting outside.
			Pts pts(k, ring.end());
			pts.insert(pts.end(), ring.begin(), k);
			pts.push_back(*k);
			bool crosses = false;
			double t0, t1;
			for (size_t i = 0; i + 1 < pts.size() && !crosses; i++) crosses = clip_t(pts[i], pts[i + 1], h, t0, t1);
			if (!crosses) { if (!ccw && point_in_ring(0, 0, ring)) box_is_sea = true; continue; }
			polylines.push_back(std::move(pts));
			continue;
		}
		// Chain ends inside the extent: extended straight out of the square.
		Pts pts = c.pts;
		const double far = 4 * h;
		auto extend = [&](const Pt &a, const Pt &b) { double L = jhypot(a.x - b.x, a.y - b.y); if (L == 0) L = 1; return pt(a.x + ((a.x - b.x) / L) * far, a.y + ((a.y - b.y) / L) * far); };
		if (inside(pts.front())) pts.insert(pts.begin(), extend(pts[0], pts[1]));
		if (inside(pts.back())) pts.push_back(extend(pts.back(), pts[pts.size() - 2]));
		polylines.push_back(std::move(pts));
	}
	std::vector<Piece> pieces;
	for (const Pts &pl : polylines) clip_polyline(pl, h, pieces);
	const double T = 8 * h, corners[4][3] = { { 0, -h, h }, { 2 * h, h, h }, { 4 * h, h, -h }, { 6 * h, -h, -h } };
	auto ahead = [&](double t, double from) { return std::fmod(std::fmod(t - from, T) + T, T); };
	struct Water { Pts outer; Rings holes; };
	std::vector<Water> waters;
	if (!pieces.empty()) {
		for (int guard = 0; guard < 1000; guard++) {
			Piece *first = nullptr;
			for (Piece &p : pieces) if (!p.used) { first = &p; break; }
			if (!first) break;
			Pts ring;
			Piece *cur = first;
			bool ok = false;
			for (size_t step = 0; step < pieces.size() + 1; step++) {
				cur->used = true;
				ring.insert(ring.end(), cur->pts.begin(), cur->pts.end());
				Piece *best = nullptr;              // next entry clockwise from this exit
				double bd = INF;
				for (Piece &p : pieces) { const double d = ahead(p.tA, cur->tB); if (d < bd && (!p.used || &p == first)) { bd = d; best = &p; } }
				if (!best) break;
				std::vector<std::pair<double, Pt>> cs;
				for (auto &c : corners) { const double d = ahead(c[0], cur->tB); if (d > 1e-9 && d < bd) cs.push_back({ d, pt(c[1], c[2]) }); }
				std::stable_sort(cs.begin(), cs.end(), [](auto &a, auto &b) { return a.first < b.first; });
				for (auto &c : cs) ring.push_back(c.second);
				if (best == first) { ok = true; break; }
				cur = best;
			}
			if (ok && ring.size() >= 3) waters.push_back({ ring, {} });
		}
	} else if (!islands.empty() || box_is_sea) waters.push_back({ { pt(-h, h), pt(h, h), pt(h, -h), pt(-h, -h) }, {} });
	for (Pts &r : lagoons) waters.push_back({ r, {} });
	for (const Pts &isl : islands) for (Water &w : waters) if (point_in_ring(isl[0], w.outer)) { w.holes.push_back(isl); break; }
	for (Water &w : waters) {
		double cut = 0;
		for (const Pts &r : w.holes) cut += std::fabs(polygon_area(r));
		const double area = std::fabs(polygon_area(w.outer)) - cut;
		if (area <= 25) continue;
		Cover c;
		c.cls = "sea"; c.sea = true; c.outer = std::move(w.outer); c.holes = std::move(w.holes); c.area = area; c.osm = { 'w', ways[0]->id, nullptr };
		out.push_back(std::move(c));
	}
	return out;
}

} // namespace osmcore::gen
