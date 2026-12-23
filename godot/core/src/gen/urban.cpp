// Built-up ground (urban.js): where the share of built surface in a 120 m window is high
// enough, the open ground between buildings is paved. The mask is contoured with marching
// squares on the smoothed density and simplified. Mapped land cover is draped on top.
#include "gen.h"

namespace osmcore::gen {
namespace {
constexpr double CELL = 10, WINDOW = 120, THRESHOLD = 0.16, THRESHOLD_IN_PLACE = 0.06, ROAD_WEIGHT = 0.6;
struct Field { int n; double x0; std::vector<float> v; };

Field density(const Gen &g, const std::vector<Region> &regions) {
	const Net &net = g.net;
	const double half = net.half, cs = CELL, x0 = -half - cs, sub = 2.5;
	const int n = int(std::ceil((2 * half) / cs)) + 2;         // one cell margin
	const size_t N = size_t(n) * n;
	std::vector<float> built(N);
	auto add_at = [&](double x, double y, double a) {
		const int i = int(std::floor((x - x0) / cs)), j = int(std::floor((y - x0) / cs));
		if (i >= 0 && j >= 0 && i < n && j < n) { float &b = built[j * n + i]; b = float(double(b) + a); }
	};
	if (!net.footprints.empty()) {
		for (const Footprint &fp : net.footprints) {
			if (fp.part) continue;
			const Bounds b = bounds(fp.outer);
			bool hit = false;
			for (double y = std::floor(b.y0 / sub) * sub + sub / 2; y < b.y1; y += sub) for (double x = std::floor(b.x0 / sub) * sub + sub / 2; x < b.x1; x += sub) if (point_in_ring(x, y, fp.outer)) { add_at(x, y, sub * sub); hit = true; }
			if (!hit) add_at((b.x0 + b.x1) / 2, (b.y0 + b.y1) / 2, std::fabs(polygon_area(fp.outer)));
		}
	} else for (const Pt &c : net.building_centres) add_at(c.x, c.y, 120);
	for (const Edge &e : net.road.edges) {
		if (e.prof.tunnel) continue;
		const double w = e.prof.hwL + e.prof.hwR + (e.prof.left.has ? e.prof.left.width : 0) + (e.prof.right.has ? e.prof.right.width : 0);
		for (size_t k = 0; k + 1 < e.pts.size(); k++) {
			const Pt &a = e.pts[k], &b = e.pts[k + 1];
			const double L = jhypot(b.x - a.x, b.y - a.y), m = jmax(1, mround(L / 2));
			for (int s = 0; s < m; s++) add_at(a.x + ((b.x - a.x) * (s + 0.5)) / m, a.y + ((b.y - a.y) * (s + 0.5)) / m, (w * L * ROAD_WEIGHT) / m);
		}
	}
	// Threshold per cell: lower inside urban place polygons.
	std::vector<float> thr(N, float(THRESHOLD));
	for (const Region &r : regions) {
		if (r.kind != "place" || !Str(r.place).in({ "borough", "suburb", "quarter", "neighbourhood", "city_block" })) continue;
		for (const auto &ring : r.rings) for (int j = 0; j < n; j++) for (int i = 0; i < n; i++) if (in_area(ring.outer, ring.holes, x0 + (i + 0.5) * cs, x0 + (j + 0.5) * cs)) thr[j * n + i] = float(THRESHOLD_IN_PLACE);
	}
	// The sea does not count as open ground, so waterfront blocks are as dense as inland ones.
	std::vector<float> land(N, 1);
	for (const Cover &c : g.covers) if (c.sea) for (int j = 0; j < n; j++) {
		const std::vector<double> xs = scan_row(c.outer, c.holes, x0 + (j + 0.5) * cs);
		for (size_t m = 0; m + 1 < xs.size(); m += 2) for (int i = int(jmax(0, std::ceil((xs[m] - x0) / cs - 0.5))); i <= jmin(n - 1, std::floor((xs[m + 1] - x0) / cs - 0.5)); i++) land[j * n + i] = 0;
	}
	// Box filter over the window (summed-area tables).
	const int M = n + 1;
	auto table = [&](const std::vector<float> &v) {
		std::vector<double> T(size_t(M) * M);
		for (int j = 0; j < n; j++) for (int i = 0; i < n; i++) T[(j + 1) * M + i + 1] = double(v[j * n + i]) + T[j * M + i + 1] + T[(j + 1) * M + i] - T[j * M + i];
		return T;
	};
	const std::vector<double> S = table(built), L = table(land);
	const int r = int(jmax(1, mround(WINDOW / cs / 2)));
	Field F{ n, x0, std::vector<float>(N) };
	for (int j = 0; j < n; j++) for (int i = 0; i < n; i++) {
		const int a = std::max(0, i - r), b = std::min(n, i + r + 1), c = std::max(0, j - r), d = std::min(n, j + r + 1);
		auto box = [&](const std::vector<double> &T) { return T[d * M + b] - T[c * M + b] - T[d * M + a] + T[c * M + a]; };
		const double cells = jmax(box(L), 0.3 * (b - a) * (d - c));
		F.v[j * n + i] = land[j * n + i] ? float(box(S) / (cells * cs * cs) - double(thr[j * n + i])) : -1.0f;
	}
	return F;
}

// Marching squares: closed loops with the positive side on the left.
Rings contours(const Field &D) {
	const int n = D.n, N = n + 2;
	const double cs = CELL, x0 = D.x0;
	std::vector<float> F(size_t(N) * N, -1);       // negative border, so that every contour closes
	for (int j = 0; j < n; j++) for (int i = 0; i < n; i++) F[(j + 1) * N + i + 1] = D.v[j * n + i];
	auto X = [&](int i) { return x0 + (i - 0.5) * cs; };
	auto v = [&](int i, int j) { return double(F[j * N + i]); };
	struct EdgeKey { int i, j; bool horiz; };
	auto point = [&](const EdgeKey &e) {
		const double a = v(e.i, e.j), b = e.horiz ? v(e.i + 1, e.j) : v(e.i, e.j + 1), t = a / (a - b);
		return e.horiz ? pt(X(e.i) + t * cs, X(e.j)) : pt(X(e.i), X(e.j) + t * cs);
	};
	auto key = [&](const EdgeKey &e) { return (e.j * N + e.i) * 2 + (e.horiz ? 0 : 1); };
	OrderedMap<int, int> next;
	std::unordered_map<int, Pt> P;
	for (int j = 0; j < N - 1; j++) for (int i = 0; i < N - 1; i++) {
		const bool c[4] = { v(i, j) > 0, v(i + 1, j) > 0, v(i + 1, j + 1) > 0, v(i, j + 1) > 0 };
		const int code = c[0] | c[1] << 1 | c[2] << 2 | c[3] << 3;
		if (code == 0 || code == 15) continue;
		const EdgeKey E[4] = { { i, j, true }, { i + 1, j, false }, { i, j + 1, true }, { i, j, false } };
		auto seg = [&](int a, int b) { const int ka = key(E[a]), kb = key(E[b]); next[ka] = kb; P[ka] = point(E[a]); P[kb] = point(E[b]); };
		if (code == 5 || code == 10) {
			const bool centre = (v(i, j) + v(i + 1, j) + v(i + 1, j + 1) + v(i, j + 1)) / 4 > 0;
			if (code == 5) { if (centre) { seg(0, 1); seg(2, 3); } else { seg(0, 3); seg(2, 1); } }
			else if (centre) { seg(3, 0); seg(1, 2); } else { seg(1, 0); seg(3, 2); }
		} else {
			int out = -1, in = -1;
			for (int e = 0; e < 4; e++) { if (c[e] && !c[(e + 1) % 4]) out = e; if (!c[e] && c[(e + 1) % 4]) in = e; }
			seg(out, in);
		}
	}
	Rings loops;
	std::unordered_set<int> done;
	for (auto &[start, _] : next) {
		if (done.count(start)) continue;
		Pts loop;
		int k = start;
		while (!done.count(k) && next.has(k)) { done.insert(k); loop.push_back(P[k]); k = *next.find(k); }
		if (loop.size() >= 3 && k == start) loops.push_back(std::move(loop));
	}
	return loops;
}

// Douglas-Peucker on a closed ring.
Pts simplify(const Pts &ring, double tol) {
	const int n = int(ring.size());
	if (n < 8) return ring;
	std::vector<uint8_t> keep(n);
	std::function<void(int, int)> rec = [&](int a, int b) {
		int best = -1;
		double bd = tol;
		const Pt &A = ring[a], &B = ring[b % n];
		const double dx = B.x - A.x, dy = B.y - A.y;
		double L = jhypot(dx, dy);
		if (L == 0) L = 1;
		for (int k = a + 1; k < b; k++) { const double d = std::fabs((ring[k].x - A.x) * dy - (ring[k].y - A.y) * dx) / L; if (d > bd) { bd = d; best = k; } }
		if (best >= 0) { keep[best] = 1; rec(a, best); rec(best, b); }
	};
	const int m = n >> 1;
	keep[0] = keep[m] = 1;
	rec(0, m); rec(m, n);
	Pts out;
	for (int k = 0; k < n; k++) if (keep[k]) out.push_back(ring[k]);
	return out;
}
} // namespace

std::vector<Cover> urban_areas(const Gen &g, const std::vector<Region> &regions) {
	struct Poly { Pts ring; double area; Rings holes; };
	std::vector<Poly> polys, holes;
	for (const Pts &c : contours(density(g, regions))) {
		Pts l = simplify(c, 1.2);
		if (l.size() < 3) continue;
		const double a = polygon_area(l);
		if (std::fabs(a) < 400) continue;           // specks
		(a > 0 ? polys : holes).push_back({ std::move(l), std::fabs(a), {} });
	}
	for (const Poly &h : holes) {
		Poly *best = nullptr;
		for (Poly &p : polys) if (p.area > h.area && point_in_ring(h.ring[0], p.ring) && (!best || p.area < best->area)) best = &p;
		if (best) best->holes.push_back(h.ring);
	}
	std::vector<Cover> out;
	for (const Poly &p : polys) {
		Cover c;
		c.cls = "urban";
		c.outer = clip_polygon(p.ring, g.net.half);
		if (c.outer.size() < 3) continue;
		double s = 0;
		for (const Pts &h : p.holes) { Pts q = clip_polygon(h, g.net.half); if (q.size() >= 3) { s += std::fabs(polygon_area(q)); c.holes.push_back(std::move(q)); } }
		c.area = std::fabs(polygon_area(c.outer)) - s;
		if (c.area > 400) out.push_back(std::move(c));
	}
	return out;
}

} // namespace osmcore::gen
