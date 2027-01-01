#include "walk_grid.h"
#include <algorithm>
#include <cstring>

namespace osmcore {
namespace {

const float SOLID = 1e6f;       // block height of obstacles that stop everything
const double OB = 4;            // bucket size of the exact obstacle hash (m)
const double POST_TOP = 6;      // posts stop what is less than this above their ground
const double CAR_CLEAR = 0.3;   // vehicles roll over barriers lower than this (kerbs)
const float FNAN = std::numeric_limits<float>::quiet_NaN(), FINF = std::numeric_limits<float>::infinity();

// Parameter of the point on segment a-b nearest p, 0..1.
double seg_t(double ax, double ay, double bx, double by, double px, double py) {
	const double dx = bx - ax, dy = by - ay, L2 = dx * dx + dy * dy;
	return L2 > 1e-12 ? std::max(0.0, std::min(1.0, ((px - ax) * dx + (py - ay) * dy) / L2)) : 0;
}
double seg_dist(double ax, double ay, double bx, double by, double px, double py) {
	const double t = seg_t(ax, ay, bx, by, px, py);
	return jhypot(ax + (bx - ax) * t - px, ay + (by - ay) * t - py);
}
bool is_one_of(const std::string &s, std::initializer_list<const char *> l) { for (const char *c : l) if (s == c) return true; return false; }

} // namespace

// Distance from segment a-b to the rectangle [-l, l] x [-w, w] (0 when they touch).
double seg_box_dist(double ax, double ay, double bx, double by, double l, double w) {
	// Liang-Barsky clip: does the segment enter the rectangle?
	double t0 = 0, t1 = 1;
	const double dx = bx - ax, dy = by - ay;
	auto clip = [&](double p, double q) {
		if (std::fabs(p) < 1e-12) return q >= 0;
		const double r = q / p;
		if (p < 0) { if (r > t1) return false; if (r > t0) t0 = r; } else { if (r < t0) return false; if (r < t1) t1 = r; }
		return true;
	};
	if (clip(-dx, ax + l) && clip(dx, l - ax) && clip(-dy, ay + w) && clip(dy, w - ay)) return 0;
	auto to_box = [&](double x, double y) { return jhypot(std::max(std::fabs(x) - l, 0.0), std::max(std::fabs(y) - w, 0.0)); };
	double d = std::min(to_box(ax, ay), to_box(bx, by));
	for (int i = 0; i < 4; i++) d = std::min(d, seg_dist(ax, ay, bx, by, i < 2 ? l : -l, i % 2 ? -w : w));
	return d;
}

void WalkGrid::begin(double h) {
	*this = WalkGrid();
	half = h;
	cell = std::max(1.0, half / 2048);        // 1 m cells up to 4 x 4 km
	n = int(std::ceil((2 * half) / cell)) + 1;
	obj_top.begin(size_t(n) * n, -FINF);      // coarse, for the police navigation grid only
}
void WalkGrid::begin_meshes() {
	const size_t N = size_t(n) * n;
	top.assign(N, FNAN); low.assign(N, FNAN); block.assign(N, -FINF);
	over_low.assign(N, FINF); over_top.assign(N, -FINF);
	st_sum.assign(N, 0); st_cnt.assign(N, 0); floors.assign(size_t(n), {});
	pass.assign(N, 0); water.assign(N, FNAN); paved.assign(N, 0); foot_only.assign(N, 0);
}

void WalkGrid::add_mesh(const MeshPart &m, const std::vector<FeatureInfo> &F, int row0, int row1) {
	const std::string &g = m.group;
	if (is_one_of(g, { "ground", "landcover", "landuse", "landuse_paved" })) raster(m, SOFT, F, row0, row1);
	else if (is_one_of(g, { "road", "junction", "parking", "sidewalk", "path", "cycleway", "bus_lane", "pedestrian_area", "island", "crossing", "parking_lot" })) raster(m, PAVED, F, row0, row1);
	else if (g == "stairs") raster_stairs(m, row0, row1);
	else if (g == "building") { raster(m, BUILDING, F, row0, row1); raster(m, ROOF, F, row0, row1); }
	else if (g == "water") raster(m, WATER, F, row0, row1);
	else if (g == "tunnel") raster(m, TUNNEL, F, row0, row1);
	else if (g == "ramp_base") { raster(m, PAVED, F, row0, row1); raster(m, RAMP, F, row0, row1); }
}

// Upward-facing triangles.
void WalkGrid::raster(const MeshPart &m, Mode mode, const std::vector<FeatureInfo> &F, int row0, int row1) {
	row1 = std::min(row1, n);
	const float *P = m.pos.data();
	const double c = cell, h0 = half;
	const bool walk = mode == SOFT || mode == PAVED || mode == ROOF;
	for (size_t t = 0; t + 2 < m.idx.size(); t += 3) {
		const FeatureInfo *f = m.feat.empty() || F.empty() ? nullptr : &F[m.feat[m.idx[t]]];
		const double under = mode == BUILDING && f ? f->under : NAN;
		const bool passage = walk && f && f->passage;
		const float *A = P + m.idx[t] * 3, *B = P + m.idx[t + 1] * 3, *D = P + m.idx[t + 2] * 3;
		const double ax = A[0], ay = -double(A[2]), ah = A[1], bx = B[0], by = -double(B[2]), bh = B[1], cx = D[0], cy = -double(D[2]), ch = D[1];
		const int j0 = std::max(row0, int(std::max(0.0, std::ceil((std::min(ay, std::min(by, cy)) + h0) / c)))), j1 = std::min(row1 - 1, int(std::min(n - 1.0, std::floor((std::max(ay, std::max(by, cy)) + h0) / c))));
		if (j0 > j1) continue;
		const double area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay);
		if (std::fabs(area) < 1e-6) continue;
		const double ex = bx - ax, ez = double(B[2]) - A[2], fx = cx - ax, fz = double(D[2]) - A[2];
		const double ny = ez * fx - ex * fz;
		const double len = jhypot(ny, (bh - ah) * fz - ez * (ch - ah), ex * (ch - ah) - (bh - ah) * fx);
		if (ny < 0.35 * len) continue;
		const int i0 = int(std::max(0.0, std::ceil((std::min(ax, std::min(bx, cx)) + h0) / c))), i1 = int(std::min(n - 1.0, std::floor((std::max(ax, std::max(bx, cx)) + h0) / c)));
		for (int j = j0; j <= j1; j++) {
			const double y = j * c - h0;
			for (int i = i0; i <= i1; i++) {
				const double x = i * c - h0;
				const double w1 = ((bx - x) * (cy - y) - (cx - x) * (by - y)) / area;
				const double w2 = ((cx - x) * (ay - y) - (ax - x) * (cy - y)) / area;
				const double w3 = 1 - w1 - w2;
				if (w1 < -1e-6 || w2 < -1e-6 || w3 < -1e-6) continue;
				const double h = w1 * ah + w2 * bh + w3 * ch;
				const size_t k = size_t(j) * n + i;
				if (mode == TUNNEL || mode == RAMP) floors[size_t(j)].push_back({ int(k), float(mode == RAMP ? h + 0.12 : h), mode == RAMP });
				else if (mode == WATER) { if (!(h <= water[k])) water[k] = float(h); }
				else if (walk) {
					if (mode == PAVED) paved[k] = 1;
					if (passage) pass[k] = 1;
					if (!(h <= top[k])) top[k] = float(h);
					if (!(h >= low[k])) low[k] = float(h);
				} else if (under == under) {
					if (h > over_top[k]) over_top[k] = float(h);
					if (under < over_low[k]) over_low[k] = float(under);
				} else if (h > block[k]) block[k] = float(h);
			}
		}
	}
}

// Stairs are narrow and steep: sample their treads every 0.25 m and give each touched cell the
// mean height of its samples (no cell beside or under a flight is missed).
void WalkGrid::raster_stairs(const MeshPart &m, int row0, int row1) {
	const float *P = m.pos.data();
	for (size_t t = 0; t + 2 < m.idx.size(); t += 3) {
		const float *A = P + m.idx[t] * 3, *B = P + m.idx[t + 1] * 3, *D = P + m.idx[t + 2] * 3;
		const double ax = A[0], ay = -double(A[2]), ah = A[1], bx = B[0], by = -double(B[2]), bh = B[1], cx = D[0], cy = -double(D[2]), ch = D[1];
		const double area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay);
		if (std::fabs(area) < 1e-6) continue;
		const double ex = bx - ax, ez = double(B[2]) - A[2], fx = cx - ax, fz = double(D[2]) - A[2];
		const double ny = ez * fx - ex * fz, len = jhypot(ny, (bh - ah) * fz - ez * (ch - ah), ex * (ch - ah) - (bh - ah) * fx);
		if (ny < 0.35 * len) continue;
		// A fixed lattice (cell centres of 0.25 m), so abutting treads share the samples.
		const double X0 = std::floor(std::min(ax, std::min(bx, cx)) / 0.25) * 0.25 + 0.125, Y0 = std::floor(std::min(ay, std::min(by, cy)) / 0.25) * 0.25 + 0.125;
		const double X1 = std::max(ax, std::max(bx, cx)), Y1 = std::max(ay, std::max(by, cy));
		for (double y = Y0; y <= Y1; y += 0.25) for (double x = X0; x <= X1; x += 0.25) {
			const double w1 = ((bx - x) * (cy - y) - (cx - x) * (by - y)) / area, w2 = ((cx - x) * (ay - y) - (ax - x) * (cy - y)) / area, w3 = 1 - w1 - w2;
			if (w1 < -1e-6 || w2 < -1e-6 || w3 < -1e-6) continue;
			const int k = idx(x, y);
			if (k < 0 || k / n < row0 || k / n >= row1) continue;
			st_sum[k] = float(st_sum[k] + (w1 * ah + w2 * bh + w3 * ch)); st_cnt[k]++;
		}
	}
}
void WalkGrid::finish_stairs() {
	for (size_t k = 0; k < st_cnt.size(); k++) {
		if (!st_cnt[k]) continue;
		const double h = double(st_sum[k]) / st_cnt[k];
		foot_only[k] = 1;
		// Two layers per cell: stairs over a roof would push the roof out between them and the
		// ground. Inside a building the ground is out of reach, so the roof stays as the lower
		// layer there.
		const double T = top[k], L = low[k];
		if (!(h <= T) && T - L > 2 && block[k] > -FINF && block[k] < SOLID) low[k] = float(T);
		if (!(h <= top[k])) top[k] = float(h);
		if (!(h >= low[k])) low[k] = float(h);
	}
	st_sum = {}; st_cnt = {};
}

void WalkGrid::finish_meshes() {
	finish_stairs();
	const size_t N = top.size();
	// Buildings over a passage way: overhead with about 3 m of clearance above the way.
	for (size_t k = 0; k < N; k++) {
		if (!pass[k] || !(block[k] > -FINF) || block[k] >= SOLID) continue;
		const double g = std::isnan(low[k]) ? top[k] : low[k];
		if (std::isnan(g)) continue;
		over_top[k] = std::max(over_top[k], block[k]);
		over_low[k] = float(std::min(double(over_low[k]), g + 3));
		block[k] = -FINF;
	}
	// Water without a deck above it (bridges keep their surface) is out of bounds.
	wet.assign(N, 0);
	bool any = false;
	for (size_t k = 0; k < N; k++) {
		if (std::isnan(water[k])) continue;
		level = any ? std::min(level, double(water[k])) : double(water[k]); any = true;
		const bool open = !paved[k] && !foot_only[k] && !(top[k] > double(water[k]) + 0.5);
		if (!(block[k] > -FINF)) wet[k] = open ? 1 : 2;
		if (open) block[k] = SOLID;
	}
	pass = {}; water = {};
	ov_low.take(over_low, FINF); ov_top.take(over_top, -FINF);
	bore_low.begin(N, FINF); bore_top.begin(N, FINF);
	for (const auto &row : floors) for (const Floor &f : row) {
		// A ramp that is under a house already belongs to the tunnel.
		if (f.open && !(block[size_t(f.k)] < SOLID && block[size_t(f.k)] > f.h + 5)) continue;
		has_bore = true;
		// One cell more to each side: lanes may touch the edge.
		const int i = f.k % n, j = f.k / n;
		for (const auto &[di, dj] : { std::pair{ 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) {
			if (i + di < 0 || j + dj < 0 || i + di >= n || j + dj >= n) continue;
			const size_t k = size_t(j + dj) * n + (i + di);
			if (di || dj) { if (bore_low[k] < FINF || low[k] < f.h + 3) continue; }
			if (!(bore_low[k] < FINF)) { bore_low.set(k, f.h); bore_top.set(k, f.h); }
			else { bore_low.set(k, std::min(bore_low[k], f.h)); bore_top.set(k, std::max(bore_top[k], f.h)); }
		}
	}
	floors = {};
}

void WalkGrid::add_barrier(const std::vector<double> &pts, double w, double h) { bars.push_back({ pts, w, h }); }

void WalkGrid::finish_objects() {
	for (const Post &p : posts) add_shape(p.x, p.y, p.x, p.y, p.r, NAN);
	for (const Barrier &l : bars) for (size_t i = 0; i + 3 < l.pts.size(); i += 2) add_shape(l.pts[i], l.pts[i + 1], l.pts[i + 2], l.pts[i + 3], l.w / 2, l.h);
	// Lamp posts and sign posts a vehicle can run over: their circles carry the pole.
	for (size_t q = 0; q < knocks.size(); q++) {
		const Knock &k = knocks[q];
		for (int i : shapes_in(k.x - 0.05, k.y - 0.05, k.x + 0.05, k.y + 0.05)) {
			Shape &s = shp[i];
			if (s.ax == s.bx && s.ay == s.by && std::fabs(s.ax - k.x) < 0.02 && std::fabs(s.ay - k.y) < 0.02 && s.r <= 0.25) { s.knock = int(q); break; }
		}
	}
	const double c = cell;
	auto mark = [&](double x, double y, double r, double h) {
		const double Rr = std::max(r, c * 0.45);
		for (double yy = y - Rr; yy <= y + Rr + 1e-6; yy += c * 0.5) for (double xx = x - Rr; xx <= x + Rr + 1e-6; xx += c * 0.5) {
			if (jhypot(xx - x, yy - y) > Rr) continue;
			const int k = idx(xx, yy);
			if (k < 0 || foot_only[k]) continue;                   // roof stairs stay passable
			const double g = std::isnan(low[k]) ? top[k] : low[k];
			obj_top.set(size_t(k), std::isnan(h) || std::isnan(g) ? SOLID : float(std::max(double(obj_top[k]), g + h)));
		}
	};
	for (const Post &p : posts) mark(p.x, p.y, p.r, NAN);
	for (const Barrier &l : bars) for (size_t i = 0; i + 3 < l.pts.size(); i += 2) {
		const double ax = l.pts[i], ay = l.pts[i + 1], bx = l.pts[i + 2], by = l.pts[i + 3];
		const int m = int(std::max(1.0, std::ceil(jhypot(bx - ax, by - ay) / (c * 0.5))));
		for (int s = 0; s <= m; s++) mark(ax + ((bx - ax) * s) / m, ay + ((by - ay) * s) / m, l.w / 2, l.h);
	}
	posts = {}; bars = {};
}

void WalkGrid::add_knock(const Knock &k, double reach) {
	int best = -1;
	double bd = reach;
	if (reach > 0) for (int i : shapes_in(k.x - reach, k.y - reach, k.x + reach, k.y + reach)) {
		const Shape &s = shp[i];
		const double d = jhypot((s.ax + s.bx) / 2 - k.x, (s.ay + s.by) / 2 - k.y);
		if (s.knock >= 0 || (!std::isnan(s.h) && d > 0.15)) continue;             // a panel one can climb over is hit in the middle
		if (d < bd) { bd = d; best = i; }
	}
	if (best < 0) {
		const double e = std::max(0.0, k.hl - k.hw), c = std::cos(k.yaw) * e, s = std::sin(k.yaw) * e;
		best = int(shp.size());
		add_shape(k.x - c, k.y - s, k.x + c, k.y + s, std::max(0.1, k.hw), NAN);
		shp[best].soft = true;
	}
	shp[best].knock = int(knocks.size());
	knocks.push_back(k);
}

// Layer of one cell nearest to the reference height (stepping up at most `climb`).
double WalkGrid::cell_h(int k, double ref, double climb) const {
	const double t = top[k], l = low[k];
	if (has_bore) {
		// Down in a tunnel its floor is nearer than the street above, or all that is in reach.
		double b = NAN;
		for (const Sparse *q : { &bore_top, &bore_low }) if (const double h = (*q)[size_t(k)]; h <= ref + climb && !(std::fabs(b - ref) <= std::fabs(h - ref))) b = h;
		if (!std::isnan(b)) {
			const double s = l <= ref + climb && !(t <= ref + climb && std::fabs(t - ref) < std::fabs(l - ref)) ? l : t;
			if (std::isnan(t) || s > ref + climb || std::fabs(b - ref) < std::fabs(s - ref)) return b;
		}
	}
	if (std::isnan(t)) return NAN;
	if (t - l < 2) return t;
	const bool okT = t <= ref + climb, okL = l <= ref + climb;
	if (okT && okL) return std::fabs(t - ref) < std::fabs(l - ref) ? t : l;
	return okL ? l : t;
}

// Interpolated surface height near ref; NaN where nothing walkable was rasterised. Only
// neighbours on the same level as the nearest cell take part, so narrow stairs and roof edges
// keep their height instead of blending with the ground beside them.
double WalkGrid::height(double x, double y, double ref, double climb) const {
	if (ref < Below::EDGE) { const double r = rooms.height(x, y, ref, climb); return !std::isnan(r) ? r : below.wall(x, y) > 0 ? Below::DEPTH : NAN; }
	if (rooms.pits) if (const double p = rooms.pit(x, y); !std::isnan(p)) return p;
	if (!hollows.empty()) if (const Hollow *q = hollow(x, y, ref)) if (q->in(x, y) > -0.3 || cell_blocked_solid(idx(x, y), q->h)) return q->h;
	const double fx = (x + half) / cell, fy = (y + half) / cell;
	const double fi = std::floor(fx), fj = std::floor(fy), u = fx - fi, v = fy - fj;
	// Stairs rise about 0.8 m per cell: between stair cells the surface is interpolated across
	// larger steps, so it reads as the ramp it is.
	const int k0 = idx(x, y);
	const bool f0 = k0 >= 0 && foot_only[k0];
	const double h0 = k0 >= 0 ? cell_h(k0, ref, f0 ? climb + 0.9 : climb) : NAN;
	double s = 0, w = 0;
	for (int q = 0; q < 4; q++) {
		const int di = q & 1, dj = q >> 1;
		const double ww = (di ? u : 1 - u) * (dj ? v : 1 - v);
		const double ii = fi + di, jj = fj + dj;
		if (!(ii >= 0 && jj >= 0 && ii < n && jj < n) || ww <= 0) continue;
		const int k = int(jj) * n + int(ii);
		const bool fk = foot_only[k];
		const double h = cell_h(k, ref, fk || f0 ? climb + 0.9 : climb);
		if (std::isnan(h) || (!std::isnan(h0) && std::fabs(h - h0) > (fk && f0 ? 1.7 : 0.8))) continue;
		s += h * ww; w += ww;
	}
	return w > 0 ? s / w : h0;
}

void WalkGrid::add_shape(double ax, double ay, double bx, double by, double r, double h) {
	const int id = int(shp.size());
	Shape s; s.ax = ax; s.ay = ay; s.bx = bx; s.by = by; s.r = r; s.h = h;
	shp.push_back(s);
	const int i0 = int(std::floor((std::min(ax, bx) - r) / OB)), i1 = int(std::floor((std::max(ax, bx) + r) / OB));
	const int j0 = int(std::floor((std::min(ay, by) - r) / OB)), j1 = int(std::floor((std::max(ay, by) + r) / OB));
	for (int i = i0; i <= i1; i++) for (int j = j0; j <= j1; j++) obs[int64_t(i) * 65536 + j].push_back(id);
}
// Shapes whose buckets meet the box, each once per call. The list is reused by the next call.
const std::vector<int> &WalkGrid::shapes_in(double x0, double y0, double x1, double y1) {
	found.clear();
	stamp++;
	for (int i = int(std::floor(x0 / OB)); i <= int(std::floor(x1 / OB)); i++) for (int j = int(std::floor(y0 / OB)); j <= int(std::floor(y1 / OB)); j++) {
		const auto it = obs.find(int64_t(i) * 65536 + j);
		if (it == obs.end()) continue;
		for (int s : it->second) if (shp[s].q != stamp) { shp[s].q = stamp; found.push_back(s); }
	}
	return found;
}
// Ground at (x, y): the lower layer (objects stand on the ground, not on bridges).
double WalkGrid::ground(double x, double y) const {
	const int k = idx(x, y);
	if (k < 0) return NAN;
	return std::isnan(low[k]) ? top[k] : low[k];
}
double WalkGrid::foot(double x, double y) const {
	double g = ground(x, y);
	for (int r = 1; r <= 2 && std::isnan(g); r++) for (int j = -r; j <= r; j++) for (int i = -r; i <= r; i++) if (const double q = ground(x + i * cell, y + j * cell); !std::isnan(q) && !(q >= g)) g = q;
	return g;
}
// ---------- handrails ----------
// The grid knows steel stairs only as cells of a metre. Their rails follow the line they were
// planned along (gen/stairs.cpp: 1.3 m wide): nobody gets over the edge where it goes down behind it.
namespace { constexpr double EDGE = 0.65, DROP = 0.9; }
void WalkGrid::add_stairs(const std::vector<double> &p) {
	for (size_t i = 0; i + 5 < p.size(); i += 3) {
		const int id = int(treads.size());
		treads.push_back({ p[i], p[i + 1], p[i + 2], p[i + 3], p[i + 4], p[i + 5] });
		const double r = EDGE + 1;
		for (int a = int(std::floor((std::min(p[i], p[i + 3]) - r) / OB)); a <= int(std::floor((std::max(p[i], p[i + 3]) + r) / OB)); a++)
			for (int b = int(std::floor((std::min(p[i + 1], p[i + 4]) - r) / OB)); b <= int(std::floor((std::max(p[i + 1], p[i + 4]) + r) / OB)); b++) tread_at[int64_t(a) * 65536 + b].push_back(id);
	}
}
bool WalkGrid::railing(double x, double y, double h, double rad) const {
	const auto it = tread_at.find(int64_t(std::floor(x / OB)) * 65536 + int64_t(std::floor(y / OB)));
	if (it == tread_at.end()) return false;
	double best = INFINITY, z = 0, nx = 0, ny = 0;
	for (const int i : it->second) {
		const Tread &q = treads[size_t(i)];
		const double t = seg_t(q.ax, q.ay, q.bx, q.by, x, y), w = q.ah + (q.bh - q.ah) * t, dx = x - q.ax - (q.bx - q.ax) * t, dy = y - q.ay - (q.by - q.ay) * t, d = jhypot(dx, dy);
		if (d < best && h > w - 0.8 && h < w + 1.1) { best = d; z = w; nx = dx; ny = dy; }
	}
	if (best <= EDGE - 0.6 * rad || best > EDGE + 0.4) return false;
	// Where it goes on level behind the edge (the roof, the street) there is no rail.
	for (const double r : { 0.8, 1.5 }) {
		const double px = x + nx / best * r, py = y + ny / best * r;
		const int k = idx(px, py);
		if (k < 0) continue;
		if (block[k] > z - DROP && block[k] < z + 0.7) return false;
		if (foot_only[k]) { if (std::fabs(top[k] - z) < 0.5 && r > 1) return false; continue; }
		for (const double g : { double(top[k]), double(low[k]) }) if (g > z - DROP && g < z + 0.7) return false;
	}
	return true;
}
// Does a shape stop something at height h touching it at (x, y)?
bool WalkGrid::stops(const Shape &s, double x, double y, double h, double clear) const {
	const double g = foot(x, y);
	if (std::isnan(g)) return true;
	return std::isnan(s.h) ? h < g + POST_TOP : g + s.h > h + clear;
}
double WalkGrid::fence_top(double x, double y, double h, double rad) {
	if (h < Below::EDGE || !std::isnan(bore(x, y, h))) return NAN;
	double top = NAN;
	for (int i : shapes_in(x - rad, y - rad, x + rad, y + rad)) {
		const Shape &s = shp[i];
		if (s.gone || s.soft || seg_dist(s.ax, s.ay, s.bx, s.by, x, y) >= s.r + rad || !stops(s, x, y, h, 0)) continue;
		if (std::isnan(s.h)) return NAN;
		if (const double t = foot(x, y) + s.h; std::isnan(top) || t > top) top = t;
	}
	return top;
}
bool WalkGrid::object_at(double x, double y, double h, double rad, double clear) {
	const int k = idx(x, y);
	if (!std::isnan(bore(x, y, h))) return false;                           // it stands up in the street
	if (k >= 0 && foot_only[k] && h > ground(x, y) + 1) return false;       // on roof stairs: passable
	for (int i : shapes_in(x - rad, y - rad, x + rad, y + rad)) {
		const Shape &s = shp[i];
		if (s.gone || s.soft || seg_dist(s.ax, s.ay, s.bx, s.by, x, y) >= s.r + rad || !stops(s, x, y, h, clear)) continue;
		if (has_bore) { const double t = seg_t(s.ax, s.ay, s.bx, s.by, x, y); if (!std::isnan(bore(s.ax + (s.bx - s.ax) * t, s.ay + (s.by - s.ay) * t, h))) continue; }
		return true;
	}
	return false;
}

// Inside a building or against a wall, or within rad of an object. head: the height the body
// reaches above h; step: what can be stepped over on foot.
bool WalkGrid::blocked(double x, double y, double h, double head, double step, double rad, bool over) {
	if (h < Below::EDGE) { const int r = rooms.blocked(x, y, h, head, step, rad); return r >= 0 ? r > 0 : below.wall(x, y) < rad; }
	if (rooms.pits) {
		// In a stairwell its own walls count, and the edge of the street above.
		bool in = !std::isnan(rooms.pit(x, y));
		for (int k = 0; k < 4 && !in; k++) in = !std::isnan(rooms.pit(x + (k == 0 ? rad : k == 1 ? -rad : 0), y + (k == 2 ? rad : k == 3 ? -rad : 0)));
		if (in) {
			for (int k = 0; k < 9; k++) {
				const double a = k * 0.785398163, r = k == 8 ? 0 : rad, px = x + std::cos(a) * r, py = y + std::sin(a) * r, p = rooms.pit(px, py);
				if (!std::isnan(p)) { if (p > h + step) return true; continue; }
				if (cell_blocked(px, py, h, head, step, over)) return true;
				if (const double g = height(px, py, h + 6, 0); g > h + step) return true;
			}
			return object_at(x, y, h, rad);
		}
	}
	return cell_blocked(x, y, h, head, step, over) || object_at(x, y, h, rad) || (!treads.empty() && railing(x, y, h, rad));
}
bool WalkGrid::cell_blocked(double x, double y, double h, double head, double step, bool over) const {
	if (std::fabs(x) > half - 0.5 || std::fabs(y) > half - 0.5) return true;
	if (!hollows.empty()) if (const Hollow *q = hollow(x, y, h)) return h + head > q->h + q->tall + 0.3;
	const int k = idx(x, y);
	if (has_bore && k >= 0) {                                  // under ground: free in a tunnel, else earth
		if (const double b = bore(x, y, h); !std::isnan(b)) return h + head > b + BORE + 1.2;
		if (h < ground(x, y) - 2.5) return true;
	}
	return k >= 0 && ((block[k] > h + step && !(over && wet[k] == 1)) || (ov_top[k] > h + step && ov_low[k] < h + head));
}
bool WalkGrid::blocked_car(double x, double y, double h, double H, double rad) {
	return cell_blocked_car(x, y, h, H) || object_at(x, y, h, rad, CAR_CLEAR);
}
bool WalkGrid::cell_blocked_car(double x, double y, double h, double H, bool over) const {
	if (rooms.pits && h > Below::EDGE) if (const double b = rooms.brink(x, y); h < b + 1.2) return true;      // its parapet is a metre high
	if (cell_blocked(x, y, h, H + 0.2, 0.8, over)) return true;
	const int k = idx(x, y);
	// Stairs and catwalks block between the wheels' top and the roof (high catwalks span over).
	return k >= 0 && foot_only[k] && std::isnan(bore(x, y, h)) && top[k] > h + 0.4 && top[k] < h + H + 0.6;
}
// Buildings, stairs and water along the outline (every metre or less), objects against the
// exact rectangle.
bool WalkGrid::car_blocked(double x, double y, double yaw, double L, double W, double h, double H, std::vector<int> *smash, double force, bool over) {
	const double cx = std::cos(yaw), cy = std::sin(yaw), l = L / 2, w = W / 2;
	const int nl = std::max(2, int(std::ceil(L / 0.9))), nw = std::max(2, int(std::ceil(W / 0.9)));
	auto at = [&](double a, double b) { return cell_blocked_car(x + a * cx - b * cy, y + a * cy + b * cx, h, H, over); };
	for (int i = 0; i <= nl; i++) { const double a = -l + (L * i) / nl; if (at(a, w) || at(a, -w)) return true; }
	for (int i = 1; i < nw; i++) { const double b = -w + (W * i) / nw; if (at(l, b) || at(-l, b)) return true; }
	if (!std::isnan(bore(x, y, h))) return false;
	const double Rr = jhypot(l, w);
	for (int i : shapes_in(x - Rr, y - Rr, x + Rr, y + Rr)) {
		const Shape &s = shp[i];
		if (s.gone || (s.soft && (!smash || !gives(s, force)))) continue;
		// The shape in the body's frame, then its distance to the rectangle.
		const double ax = (s.ax - x) * cx + (s.ay - y) * cy, ay = -(s.ax - x) * cy + (s.ay - y) * cx;
		const double bx = (s.bx - x) * cx + (s.by - y) * cy, by = -(s.bx - x) * cy + (s.by - y) * cx;
		if (seg_box_dist(ax, ay, bx, by, l, w) >= s.r) continue;
		// Where it touches: the point of the shape nearest the body's centre.
		const double t = seg_t(s.ax, s.ay, s.bx, s.by, x, y), px = s.ax + (s.bx - s.ax) * t, py = s.ay + (s.by - s.ay) * t;
		const int k = idx(px, py);
		if (!std::isnan(bore(px, py, h))) continue;              // on top of a portal
		if (k >= 0 && foot_only[k] && h > ground(px, py) + 1) continue;
		if (!stops(s, px, py, h, CAR_CLEAR)) continue;
		if (smash && s.knock >= 0 && gives(s, force)) { smash->push_back(i); continue; }
		return true;
	}
	return false;
}
// The whole outline over water, bridges high enough, nothing standing in it.
bool WalkGrid::afloat(double x, double y, double yaw, double L, double W, double H) {
	const double cx = std::cos(yaw), cy = std::sin(yaw), l = L / 2, w = W / 2, edge = half - 2;
	const int nl = std::max(2, int(std::ceil(L / 0.7))), nw = std::max(2, int(std::ceil(W / 0.7)));
	for (int i = 0; i <= nl; i++) for (int j = 0; j <= nw; j++) {
		if (i && i < nl && j && j < nw) continue;
		const double a = -l + (L * i) / nl, b = -w + (W * j) / nw, px = x + a * cx - b * cy, py = y + a * cy + b * cx;
		if (std::fabs(px) > edge || std::fabs(py) > edge) return false;
		const int k = idx(px, py);
		if (k < 0 || !wet[k] || (wet[k] == 2 && !(low[k] > level + H + 0.3)) || ov_low[k] < level + H) return false;
	}
	const double R = jhypot(l, w);
	for (int i : shapes_in(x - R, y - R, x + R, y + R)) {
		const Shape &s = shp[i];
		if (s.gone || s.soft) continue;
		const double t = seg_t(s.ax, s.ay, s.bx, s.by, x, y), g = ground(s.ax + (s.bx - s.ax) * t, s.ay + (s.by - s.ay) * t);
		if (g > level + H) continue;                           // it stands on the bridge above
		const double ax = (s.ax - x) * cx + (s.ay - y) * cy, ay = -(s.ax - x) * cy + (s.ay - y) * cx;
		const double bx = (s.bx - x) * cx + (s.by - y) * cy, by = -(s.bx - x) * cy + (s.by - y) * cx;
		if (seg_box_dist(ax, ay, bx, by, l, w) < s.r) return false;
	}
	return true;
}
bool WalkGrid::sight(double ax, double ay, double bx, double by, double h) {
	const int m = int(std::ceil(jhypot(bx - ax, by - ay) / 0.7));
	for (int s = 1; s < m; s++) if (blocked(ax + ((bx - ax) * s) / m, ay + ((by - ay) * s) / m, h, 0.4, 0.3, 0.05, true)) return false;
	return true;
}
std::vector<WalkGrid::Lake> WalkGrid::lakes(double least) const {
	std::vector<Lake> out;
	std::vector<uint8_t> seen(wet.size(), 0);
	std::vector<int> all, ring, next;
	static const int D[4][2] = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } };
	auto step = [&](int k, int q) { const int i = k % n + D[q][0], j = k / n + D[q][1]; return i < 0 || j < 0 || i >= n || j >= n ? -1 : j * n + i; };
	for (size_t s = 0; s < wet.size(); s++) {
		if (!wet[s] || seen[s]) continue;
		all.assign(1, int(s)); seen[s] = 1;
		for (size_t a = 0; a < all.size(); a++) for (int q = 0; q < 4; q++) { const int k = step(all[a], q); if (k >= 0 && wet[k] && !seen[k]) { seen[k] = 1; all.push_back(k); } }
		Lake o;
		o.area = double(all.size()) * cell * cell;
		if (o.area < least) continue;
		ring.clear();
		for (int k : all) for (int q = 0; q < 4; q++) {
			const int e = step(k, q);
			if (e < 0 || wet[e]) continue;
			if (seen[k] == 1) { seen[k] = 2; ring.push_back(k); }
			const double g = std::isnan(low[e]) ? top[e] : low[e];
			if (wet[k] != 1 || std::isnan(g) || std::fabs(g - level) > 0.6 || block[e] > g + 0.6 || obj_top[e] > g) continue;
			double nx = 0, ny = 0;
			for (int dj = -4; dj <= 4; dj++) for (int di = -4; di <= 4; di++) {
				const int i = k % n + di, j = k / n + dj;
				if (i >= 0 && j >= 0 && i < n && j < n && wet[size_t(j) * n + i]) { nx += di; ny += dj; }
			}
			o.shore.insert(o.shore.end(), { (e % n) * cell - half, (e / n) * cell - half, std::atan2(ny, nx) });
		}
		while (!ring.empty()) {
			o.wide += cell;
			next.clear();
			for (int k : ring) for (int q = 0; q < 4; q++) { const int e = step(k, q); if (e >= 0 && wet[e] && seen[e] == 1) { seen[e] = 2; next.push_back(e); } }
			ring.swap(next);
		}
		out.push_back(std::move(o));
	}
	std::sort(out.begin(), out.end(), [](const Lake &a, const Lake &b) { return a.area > b.area; });
	return out;
}
// A pole run over (or blown away): it stops blocking, and the game draws it falling along
// (vx, vy). False when it was already down.
bool WalkGrid::knock_down(int i, double vx, double vy, double speed, bool blast) {
	Shape &s = shp[i];
	if (s.gone || s.knock < 0) return false;
	s.gone = true;
	fallen.push_back({ s.knock, vx, vy, speed, blast });
	return true;
}
// Poles within r of (x, y) (a blast), pushed away from the centre.
int WalkGrid::knock_near(double x, double y, double r, double speed) {
	int cnt = 0;
	// By its shapes or by its place: the middle of a group of cones is on none of them.
	const double R = r + 2;
	for (int i : std::vector<int>(shapes_in(x - R, y - R, x + R, y + R))) {
		const Shape &s = shp[i];
		if (s.knock < 0 || s.gone) continue;
		const Knock &k = knocks[s.knock];
		const double t = seg_t(s.ax, s.ay, s.bx, s.by, x, y), dx = s.ax + (s.bx - s.ax) * t - x, dy = s.ay + (s.by - s.ay) * t - y, d = jhypot(dx, dy), q = d == 0 ? 1 : d;
		if ((d < r || jhypot(k.x - x, k.y - y) < r) && knock_down(i, dx / q, dy / q, speed, true)) cnt++;
	}
	return cnt;
}

} // namespace osmcore
