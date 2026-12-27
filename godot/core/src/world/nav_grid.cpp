#include "nav_grid.h"

#include <functional>
#include <queue>

namespace osmcore {

void NavGrid::begin(const WalkGrid &w) {
	half = w.half;
	n = int(std::ceil((2 * half) / cell));
	cost.assign(size_t(n) * n, 0);
	g.clear(); wide.clear();
}
void NavGrid::rows(const WalkGrid &w, int row0, int row1) {
	static const double D[5][2] = { { 0, 0 }, { -0.6, -0.6 }, { 0.6, -0.6 }, { -0.6, 0.6 }, { 0.6, 0.6 } };
	for (int j = row0; j < row1; j++) for (int i = 0; i < n; i++) {
		const double x = (i + 0.5) * cell - half, y = (j + 0.5) * cell - half;
		int free = 0, paved = 0;
		for (auto &d : D) {
			const int k = w.idx(x + d[0] * cell, y + d[1] * cell);
			if (k < 0 || (w.foot_only[k] && double(w.top[k]) - w.low[k] < 4.5)) continue;     // stairs; high catwalks are no obstacle
			const double h = w.top[k];
			if (std::isnan(h)) continue;
			const double gr = std::min(h, double(w.low[k]));
			if (w.block[k] > gr + 0.6 || w.obj_top[k] > gr || (w.ov_top[k] > gr + 0.6 && w.ov_low[k] < gr + 2.2)) continue;
			free++;
			if (w.paved[k]) paved++;
		}
		cost[size_t(j) * n + i] = free >= 4 ? (paved >= 3 ? 3 : 6) : 0;
	}
}
void NavGrid::lanes(const TrafficGraph *graph) {
	// Lanes (cells within 1.6 m of a lane centreline).
	static const double N[5][2] = { { 0, 0 }, { 1.6, 0 }, { -1.6, 0 }, { 0, 1.6 }, { 0, -1.6 } };
	if (graph) for (const Path &P : graph->paths) {
		const auto &q = P.pts;
		for (size_t k = 0; k + 5 < q.size(); k += 3) {
			const double ax = q[k], ay = q[k + 1], bx = q[k + 3], by = q[k + 4];
			const int m = int(std::max(1.0, std::ceil(jhypot(bx - ax, by - ay) / (cell * 0.5))));
			for (int s = 0; s <= m; s++) {
				const double x = ax + ((bx - ax) * s) / m, y = ay + ((by - ay) * s) / m;
				for (auto &d : N) { const int c = cell_of(x + d[0], y + d[1]); if (c >= 0 && cost[c]) cost[c] = 1; }
			}
		}
	}
	bare = cost;
}
void NavGrid::park(const std::vector<ParkedBox> &parked) {
	cost = bare;
	g.clear(); wide.clear();
	// Cars parked at the curb block their cells.
	for (const ParkedBox &v : parked) {
		const double c = std::cos(v.yaw), s = std::sin(v.yaw);
		for (double a = -v.L / 2; a <= v.L / 2 + 1e-6; a += v.L / 4) for (double b : { -v.W / 2 + 0.2, 0.0, v.W / 2 - 0.2 }) {
			const int k = cell_of(v.x + a * c - b * s, v.y + a * s + b * c);
			if (k >= 0 && cost[k] != 1) cost[k] = 0;
		}
	}
	widen();
}

// Nearest free cell within r cells.
int NavGrid::snap(double x, double y, int r) const {
	const int k0 = cell_of(x, y);
	if (k0 >= 0 && cost[k0]) return k0;
	const int i0 = int(std::floor((x + half) / cell)), j0 = int(std::floor((y + half) / cell));
	for (int d = 1; d <= r; d++) for (int dj = -d; dj <= d; dj++) for (int di = -d; di <= d; di++) {
		if (std::max(std::abs(di), std::abs(dj)) != d) continue;
		const int i = i0 + di, j = j0 + dj;
		if (i < 0 || j < 0 || i >= n || j >= n) continue;
		if (cost[size_t(j) * n + i]) return j * n + i;
	}
	return -1;
}
// Straight line between two points stays on free cells at most max_cost expensive.
bool NavGrid::clear(double ax, double ay, double bx, double by, int max_cost) const {
	const int m = int(std::ceil(jhypot(bx - ax, by - ay) / (cell * 0.5)));
	for (int s = 1; s < m; s++) {
		const int k = cell_of(ax + ((bx - ax) * s) / m, ay + ((by - ay) * s) / m);
		if (k < 0 || !cost[k] || cost[k] > max_cost) return false;
	}
	return true;
}

std::vector<NavPoint> NavGrid::path(double ax, double ay, double bx, double by, int max_nodes) {
	const int s = snap(ax, ay), t = snap(bx, by);
	if (s < 0 || t < 0) return {};
	if (s == t || clear(ax, ay, bx, by, cost[s])) return { { bx, by } };
	if (g.empty()) { g.assign(cost.size(), 0); from.assign(cost.size(), 0); seen.assign(cost.size(), 0); stamp = 0; }
	const uint32_t st = ++stamp;
	const int ti = t % n, tj = t / n;
	auto hfun = [&](int k) { const int di = std::abs(k % n - ti), dj = std::abs(k / n - tj); return std::max(di, dj) + 0.414 * std::min(di, dj); };
	// Binary heap of (f, cell), with the reference's tie-breaking.
	std::vector<std::pair<double, int>> heap;
	auto push = [&](double f, int k) {
		heap.emplace_back(f, k);
		size_t i = heap.size() - 1;
		while (i > 0) { const size_t p = (i - 1) >> 1; if (heap[p].first <= heap[i].first) break; std::swap(heap[p], heap[i]); i = p; }
	};
	auto pop = [&]() {
		const auto top = heap[0], last = heap.back();
		heap.pop_back();
		if (!heap.empty()) {
			heap[0] = last;
			for (size_t i = 0;;) {
				const size_t l = 2 * i + 1, r = l + 1;
				size_t m = i;
				if (l < heap.size() && heap[l].first < heap[m].first) m = l;
				if (r < heap.size() && heap[r].first < heap[m].first) m = r;
				if (m == i) break;
				std::swap(heap[m], heap[i]); i = m;
			}
		}
		return top;
	};
	g[s] = 0; from[s] = -1; seen[s] = st;
	push(hfun(s), s);
	bool found = false;
	int count = 0;
	while (!heap.empty() && count++ < max_nodes) {
		const int k = pop().second;
		if (k == t) { found = true; break; }
		const int i = k % n, j = k / n;
		for (int dj = -1; dj <= 1; dj++) for (int di = -1; di <= 1; di++) {
			if (!di && !dj) continue;
			const int ii = i + di, jj = j + dj;
			if (ii < 0 || jj < 0 || ii >= n || jj >= n) continue;
			const int q = jj * n + ii, c = cost[q];
			if (!c) continue;
			if (di && dj && (!cost[j * n + ii] || !cost[jj * n + i])) continue;      // no corner cutting
			const double ng = g[k] + c * (di && dj ? 1.414 : 1);
			if (seen[q] == st && ng >= g[q]) continue;
			seen[q] = st; g[q] = float(ng); from[q] = k;
			push(ng + hfun(q), q);
		}
	}
	if (!found) return {};
	std::vector<int> cells;
	for (int k = t; k >= 0; k = from[k]) cells.push_back(k);
	std::reverse(cells.begin(), cells.end());
	// Smoothing: skip ahead to the farthest cell still in clear sight.
	std::vector<NavPoint> out;
	NavPoint cur{ ax, ay };
	size_t i = 0;
	while (i + 1 < cells.size()) {
		size_t j = std::min(cells.size() - 1, i + 40);
		while (j > i + 1) { const NavPoint c = centre(cells[j]); if (clear(cur.x, cur.y, c.x, c.y, std::max(cost[cells[i]], cost[cells[j]]))) break; j--; }
		cur = centre(cells[j]);
		out.push_back(cur);
		i = j;
	}
	out.push_back({ bx, by });
	return out;
}

// ---------- cars ----------
void NavGrid::widen() {
	if (wide.size() == cost.size()) return;
	wide.assign(cost.size(), 0); part.assign(cost.size(), -1); big = -1;
	auto shut = [&](int i, int j) { return i < 0 || j < 0 || i >= n || j >= n || !cost[size_t(j) * n + i]; };
	for (int j = 0; j < n; j++) for (int i = 0; i < n; i++) {
		const int k = j * n + i, c = cost[k];
		if (!c) continue;
		const bool w = shut(i - 1, j), e = shut(i + 1, j), a = shut(i, j - 1), b = shut(i, j + 1);
		if (((w && e) || (a && b)) && c != 1) continue;          // a gap of one cell is for people
		// Beside a post it is slow going: rather a longer way than a slalom between trees.
		const int by = (w || e || a || b ? 2 : shut(i - 1, j - 1) || shut(i + 1, j - 1) || shut(i - 1, j + 1) || shut(i + 1, j + 1) ? 1 : 0);
		wide[k] = uint8_t(c + by * (c == 1 ? 1 : 5));
	}
	std::vector<int> todo;
	size_t most = 0;
	int parts = 0;
	for (int s = 0; s < int(wide.size()); s++) {
		if (!wide[s] || part[s] >= 0) continue;
		size_t size = 0;
		part[s] = parts; todo.assign(1, s);
		while (!todo.empty()) {
			const int k = todo.back(), i = k % n;
			todo.pop_back(); size++;
			// Diagonal steps need both cells beside them, so four neighbours are all there is to it.
			for (const int q : { i > 0 ? k - 1 : -1, i < n - 1 ? k + 1 : -1, k - n, k + n }) if (q >= 0 && q < int(wide.size()) && wide[q] && part[q] < 0) { part[q] = parts; todo.push_back(q); }
		}
		if (size > most) { most = size; big = parts; }
		parts++;
	}
}
// Nearest cell with room for a car within r cells; in: only in that area, -1 any.
int NavGrid::car_snap(double x, double y, int r, int in) const {
	const int i0 = int(std::floor((x + half) / cell)), j0 = int(std::floor((y + half) / cell));
	int best = -1;
	double least = 1e18;
	for (int d = 0; d <= r && double(d - 1) * (d - 1) <= least; d++) for (int dj = -d; dj <= d; dj++) for (int di = -d; di <= d; di += std::abs(dj) == d ? 1 : std::max(1, 2 * d)) {
		const int i = i0 + di, j = j0 + dj;
		if (i < 0 || j < 0 || i >= n || j >= n) continue;
		const int k = j * n + i;
		if (!wide[k] || (in >= 0 && part[k] != in) || di * di + dj * dj >= least) continue;
		best = k; least = di * di + dj * dj;
	}
	return best;
}
bool NavGrid::car_clear(double ax, double ay, double bx, double by, int max_cost) {
	widen();
	const double L = jhypot(bx - ax, by - ay);
	if (L < 1e-6) return true;
	const double nx = -(by - ay) / L * 1.2, ny = (bx - ax) / L * 1.2;
	const int m = int(std::ceil(L / (cell * 0.5)));
	for (int s = 1; s < m; s++) for (int w = -1; w <= 1; w++) {
		const int k = cell_of(ax + ((bx - ax) * s) / m + nx * w, ay + ((by - ay) * s) / m + ny * w);
		if (k < 0 || !cost[k] || (!w && (!wide[k] || cost[k] > max_cost))) return false;
	}
	return true;
}
bool NavGrid::car_joined(double ax, double ay, double bx, double by) {
	widen();
	const int s = car_snap(ax, ay, 2, big);
	return s >= 0 && car_snap(bx, by, 8, big) >= 0;
}
std::vector<NavPoint> NavGrid::car_path(double ax, double ay, double bx, double by) {
	widen();
	int s = car_snap(ax, ay, 4, big);
	if (s < 0) s = car_snap(ax, ay, 6, -1);
	const int t = s < 0 ? -1 : car_snap(bx, by, 60, part[s]);
	if (t < 0) return {};
	const bool there = t == cell_of(bx, by);
	const NavPoint end = there ? NavPoint{ bx, by } : centre(t);
	if (s == t || car_clear(ax, ay, end.x, end.y, cost[s])) return { end };
	if (g.empty()) { g.assign(cost.size(), 0); from.assign(cost.size(), 0); seen.assign(cost.size(), 0); stamp = 0; }
	const uint32_t st = ++stamp;
	const int ti = t % n, tj = t / n;
	// A little greedy: a way that is a few metres longer, found in a fraction of the time.
	auto hfun = [&](int k) { const int di = std::abs(k % n - ti), dj = std::abs(k / n - tj); return float(2.0 * (std::max(di, dj) + 0.414 * std::min(di, dj))); };
	typedef std::pair<float, int> Open;
	std::priority_queue<Open, std::vector<Open>, std::greater<Open>> heap;
	g[s] = 0; from[s] = -1; seen[s] = st;
	heap.push({ hfun(s), s });
	while (!heap.empty()) {
		const Open o = heap.top(); heap.pop();
		const int k = o.second, i = k % n, j = k / n;
		if (k == t) break;
		if (o.first > g[k] + hfun(k) + 1e-3f) continue;               // an older, longer way here
		for (int dj = -1; dj <= 1; dj++) for (int di = -1; di <= 1; di++) {
			const int ii = i + di, jj = j + dj;
			if ((!di && !dj) || ii < 0 || jj < 0 || ii >= n || jj >= n) continue;
			const int q = jj * n + ii;
			if (!wide[q] || (di && dj && (!wide[j * n + ii] || !wide[jj * n + i]))) continue;
			const float ng = g[k] + wide[q] * (di && dj ? 1.414f : 1.f);
			if (seen[q] == st && ng >= g[q]) continue;
			seen[q] = st; g[q] = ng; from[q] = k;
			heap.push({ ng + hfun(q), q });
		}
	}
	if (seen[t] != st) return {};
	std::vector<int> cells;
	for (int k = t; k >= 0; k = from[k]) cells.push_back(k);
	std::reverse(cells.begin(), cells.end());
	std::vector<NavPoint> out;
	NavPoint cur{ ax, ay };
	for (size_t i = 0; i + 1 < cells.size();) {
		size_t j = std::min(cells.size() - 1, i + 30);
		for (; j > i + 1; j--) { const NavPoint c = centre(cells[j]); if (car_clear(cur.x, cur.y, c.x, c.y, std::max(cost[cells[i]], cost[cells[j]]))) break; }
		cur = centre(cells[j]); out.push_back(cur); i = j;
	}
	if (there) out.push_back(end);
	return out;
}

} // namespace osmcore
