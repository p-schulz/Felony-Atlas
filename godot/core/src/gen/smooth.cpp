// Smooths roads, tracks and paths. Not in the web edition.
//
// Mappers put nodes on the centreline and leave straight chords between them. Segments longer
// than Options::smooth_segment get extra points on a curve that runs through the mapped nodes,
// so nothing that refers to a node moves. Junction nodes keep their arms straight. The curve
// leaves the chord by about 1.5 m at most and only near its bent end: long straights stay
// straight. Where that curve would be tighter than the road is wide, a node that nothing else
// uses is replaced by an arc; if there is no room for one either, the corner stays as mapped.
#include <set>

#include "gen.h"

namespace osmcore::gen {
namespace {
constexpr double MAX_OFF = 1.0;                 // m off the chord, from one end
constexpr double PEAK = 4.0 / 27;               // maximum of v (1 - v)^2
constexpr double MIN_TURN = 0.6 * PI / 180, MAX_TURN = 110 * PI / 180, MAX_SHIFT = 3;

struct NodeAt { V2 p; int64_t nb[2] = { 0, 0 }; int deg = 0; double hw = 0; bool fixed = false, only = true; const void *group = nullptr; };
// What a node does to the ends of its segments: a slope against the chord, or an arc.
struct Bend { double slope[2] = { 0, 0 }; double r = 0, t = 0; V2 mid, centre; double a0 = 0, sweep = 0; };
} // namespace

void SmoothCurves::build(const std::vector<Item> &items, double min_seg) {
	for (auto &p : points) p.clear();
	moved.clear();
	if (!(min_seg > 0)) return;
	// Each group (roads, tracks, paths) bends by itself; a node in two groups may not move.
	std::unordered_map<int64_t, int> groups;
	for (int gr = 0; gr < 3; gr++) for (const Item &it : items) if (it.group == gr) for (int64_t id : it.nodes) groups[id] |= 1 << gr;
	for (int gr = 0; gr < 3; gr++) {
		OrderedMap<int64_t, NodeAt> nodes;
		std::vector<Key> segs;
		std::set<Key> known;
		for (const Item &it : items) if (it.group == gr) for (size_t i = 0; i < it.nodes.size(); i++) {
			const int64_t id = it.nodes[i];
			NodeAt &n = nodes[id];
			n.p = it.at[i];
			n.hw = jmax(n.hw, it.hw);
			n.fixed = n.fixed || it.tagged[i];
			if (i == 0) continue;
			const int64_t prev = it.nodes[i - 1];
			if (prev == id || !known.insert({ std::min(prev, id), std::max(prev, id) }).second) continue;
			segs.push_back({ std::min(prev, id), std::max(prev, id) });
			for (auto [a, b] : { std::pair(prev, id), std::pair(id, prev) }) { NodeAt &x = nodes[a]; if (x.deg < 2) x.nb[x.deg] = b; x.deg++; }
		}
		auto length = [&](int64_t a, int64_t b) { const V2 p = nodes[a].p, q = nodes[b].p; return jhypot(q.x - p.x, q.y - p.y); };
		std::unordered_map<int64_t, Bend> bends;
		for (auto &[id, n] : nodes) {
			if (n.deg != 2) continue;
			const V2 a = nodes[n.nb[0]].p, b = nodes[n.nb[1]].p, d0 = norm(n.p.x - a.x, n.p.y - a.y), d1 = norm(b.x - n.p.x, b.y - n.p.y);
			const double l0 = length(n.nb[0], id), l1 = length(id, n.nb[1]), turn = fd::atan2(d0.x * d1.y - d0.y * d1.x, d0.x * d1.x + d0.y * d1.y);
			const bool long0 = l0 > min_seg, long1 = l1 > min_seg;
			if (std::fabs(turn) < MIN_TURN || std::fabs(turn) > MAX_TURN || !(long0 || long1)) continue;
			// Direction at the node: that of the circle through the three points for similar
			// lengths; that of the longer segment where a straight runs into a bend.
			const double ratio = jmax(l0, l1) / jmin(l0, l1), k = jmax(0, jmin(1, (ratio - 1.5) / 1.5));
			const double part = (l0 / (l0 + l1)) * (1 - k) + (l0 > l1 ? 0 : 1) * k;      // of the turn, taken before the node
			const double t0 = turn * part, t1 = turn - t0;
			auto radius = [&](double t, double l) { const double m = std::fabs(fd::tan(t)); return m < 1e-6 ? INF : jmin(l, MAX_OFF / (PEAK * m)) / (4 * m); };
			Bend q;
			if (std::fabs(t0) < 1.2 && std::fabs(t1) < 1.2 && (!long0 || radius(t0, l0) > n.hw) && (!long1 || radius(t1, l1) > n.hw)) {
				// Slopes seen from the node towards each neighbour, left positive.
				q.slope[0] = long0 ? fd::tan(t0) : 0; q.slope[1] = long1 ? -fd::tan(t1) : 0;
			} else {
				const int g = groups[id];
				if (n.fixed || !long0 || !long1 || (g & (g - 1))) continue;
				const double h = std::fabs(turn) / 2, r = jmin(n.hw + 1.5, MAX_SHIFT / (1 / fd::cos(h) - 1)), t = r * fd::tan(h);
				if (r < n.hw + 0.5 || t > 0.45 * jmin(l0, l1)) continue;
				const double s = turn > 0 ? 1 : -1;
				const V2 s0{ n.p.x - d0.x * t, n.p.y - d0.y * t };
				q.r = r; q.t = t;
				q.centre = { s0.x - d0.y * r * s, s0.y + d0.x * r * s };
				q.a0 = fd::atan2(s0.y - q.centre.y, s0.x - q.centre.x);
				q.sweep = turn;
				q.mid = { q.centre.x + fd::cos(q.a0 + turn / 2) * r, q.centre.y + fd::sin(q.a0 + turn / 2) * r };
				moved[id] = q.mid;
			}
			bends[id] = q;
		}
		for (const Key &key : segs) {
			const double L = length(key.first, key.second);
			if (L <= min_seg) continue;
			const V2 A = nodes[key.first].p, B = nodes[key.second].p, d{ (B.x - A.x) / L, (B.y - A.y) / L };
			struct Side { double m = 0, H = 0, t = 0; const Bend *b = nullptr; int k = 0; } side[2];
			for (int e = 0; e < 2; e++) {
				const int64_t id = e ? key.second : key.first, other = e ? key.first : key.second;
				auto it = bends.find(id);
				if (it == bends.end()) continue;
				side[e].b = &it->second;
				side[e].k = nodes[id].nb[0] == other ? 0 : 1;
				side[e].m = it->second.slope[side[e].k];
				side[e].t = it->second.r > 0 ? it->second.t : 0;
			}
			std::vector<double> at;
			for (int e = 0; e < 2; e++) {
				Side &s = side[e];
				const double m = std::fabs(s.m);
				if (m < 1e-6) continue;
				s.H = jmin(L - side[1 - e].t, MAX_OFF / (PEAK * m));
				const double step = jmax(1.5, jmin(8, s.H / (4 * m) * 0.07));
				const int n = int(jmax(3, std::ceil(s.H / step)));
				for (int i = 1; i <= n; i++) at.push_back(e ? L - s.H * i / n : s.H * i / n);
			}
			std::sort(at.begin(), at.end());
			std::vector<V2> out;
			auto arc = [&](const Side &s, bool from_mid) {
				if (s.t <= 0) return;
				const Bend &b = *s.b;
				const int n = int(jmax(2, std::ceil(std::fabs(b.sweep) / 2 / (6 * PI / 180))));
				for (int i = 1; i <= n; i++) {
					const double u = double(from_mid ? i : n + 1 - i) / n;         // 0 at the middle (the node), 1 at the tangent point
					const double a = b.a0 + b.sweep * (s.k == 0 ? (1 - u) / 2 : (1 + u) / 2);
					out.push_back({ b.centre.x + fd::cos(a) * b.r, b.centre.y + fd::sin(a) * b.r });
				}
			};
			arc(side[0], true);
			double last = side[0].t;
			for (double s : at) {
				if (s - last < 1.2 || L - side[1].t - s < 1.2) continue;
				last = s;
				// Offsets to the left of A -> B. The slope of the far end is given from B, so
				// its left is this side's right.
				double y = 0;
				if (side[0].H > 0 && s < side[0].H) { const double v = s / side[0].H; y += side[0].m * side[0].H * v * (1 - v) * (1 - v); }
				if (side[1].H > 0 && L - s < side[1].H) { const double v = (L - s) / side[1].H; y -= side[1].m * side[1].H * v * (1 - v) * (1 - v); }
				out.push_back({ A.x + d.x * s - d.y * y, A.y + d.y * s + d.x * y });
			}
			arc(side[1], false);
			if (!out.empty()) points[gr][key] = std::move(out);
		}
	}
}

} // namespace osmcore::gen
