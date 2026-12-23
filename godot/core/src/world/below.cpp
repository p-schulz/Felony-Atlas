#include "below.h"
#include "../util/jsmath.h"
#include <algorithm>
#include <cmath>
#include <map>
#include <unordered_map>

namespace osmcore {

static double seg_d(const Below::Seg &s, double x, double y) {
	const double dx = s.bx - s.ax, dy = s.by - s.ay, l = dx * dx + dy * dy;
	const double t = l > 0 ? std::clamp(((x - s.ax) * dx + (y - s.ay) * dy) / l, 0.0, 1.0) : 0;
	return std::hypot(x - s.ax - dx * t, y - s.ay - dy * t);
}
void Below::build(double half_, const std::vector<Seg> &segs, const std::vector<double> &starts) {
	half = std::floor(half_); n = int(half * 2) + 1;
	f.assign(size_t(n) * n, -2.f);
	for (const Seg &s : segs) {
		const double m = s.r + 2;
		const int i0 = std::max(1, int(std::ceil(std::min(s.ax, s.bx) - m + half))), i1 = std::min(n - 2, int(std::max(s.ax, s.bx) + m + half));
		const int j0 = std::max(1, int(std::ceil(std::min(s.ay, s.by) - m + half))), j1 = std::min(n - 2, int(std::max(s.ay, s.by) + m + half));
		for (int j = j0; j <= j1; j++) for (int i = i0; i <= i1; i++) { float &q = f[size_t(j) * n + i]; q = std::max(q, float(s.r - seg_d(s, i - half, j - half))); }
	}
	// Flood from the entrances; the rest is rock.
	std::vector<uint8_t> seen(f.size(), 0);
	std::vector<int> todo;
	for (size_t i = 0; i + 1 < starts.size(); i += 2) {
		const int a = int(std::lround(starts[i] + half)), b = int(std::lround(starts[i + 1] + half));
		if (a > 0 && b > 0 && a < n - 1 && b < n - 1) if (const int k = b * n + a; f[k] > 0 && !seen[k]) { seen[k] = 1; todo.push_back(k); }
	}
	while (!todo.empty()) {
		const int k = todo.back();
		todo.pop_back();
		for (const int d : { 1, -1, n, -n }) if (f[k + d] > 0 && !seen[k + d]) { seen[k + d] = 1; todo.push_back(k + d); }
	}
	for (size_t k = 0; k < f.size(); k++) if (f[k] > 0 && !seen[k]) f[k] = -2.f;
	// Lamps under the ceiling, one every 13 m, some of them broken.
	lamps.clear();
	std::unordered_map<int64_t, std::vector<size_t>> near;
	auto key = [](double x, double y) { return int64_t(std::floor(x / 9)) * 1000003 + int64_t(std::floor(y / 9)); };
	for (const Seg &s : segs) {
		const double l = std::hypot(s.bx - s.ax, s.by - s.ay);
		for (double t = 0; t <= l; t += 1.5) {
			const double x = s.ax + (l > 0 ? (s.bx - s.ax) * t / l : 0), y = s.ay + (l > 0 ? (s.by - s.ay) * t / l : 0);
			if (wall(x, y) < 0.6) continue;
			bool free = true;
			for (int i = -2; i <= 2 && free; i++) for (int j = -2; j <= 2 && free; j++) if (auto it = near.find(key(x + i * 9, y + j * 9)); it != near.end())
				for (const size_t q : it->second) if (std::hypot(lamps[q] - x, lamps[q + 1] - y) < 13) { free = false; break; }
			if (!free) continue;
			near[key(x, y)].push_back(lamps.size());
			lamps.push_back(x); lamps.push_back(y);
		}
	}
}
double Below::wall(double x, double y) const {
	const double u = x + half, v = y + half;
	if (!n || !(u >= 0 && v >= 0 && u < n - 1 && v < n - 1)) return -2;
	const int i = int(u), j = int(v);
	const double a = u - i, b = v - j;
	const float *q = &f[size_t(j) * n + i];
	return (q[0] * (1 - a) + q[1] * a) * (1 - b) + (q[n] * (1 - a) + q[n + 1] * a) * b;
}
std::vector<BelowMesh> Below::mesh(const std::vector<std::vector<double>> &rails) const {
	std::map<int64_t, BelowMesh> parts;
	std::unordered_map<int64_t, std::vector<size_t>> near;
	auto cell = [](double v) { return int64_t(std::floor(v / 16)); };
	for (size_t i = 0; i + 1 < lamps.size(); i += 2) if ((i / 2 * 7919) % 7 != 3) near[cell(lamps[i]) * 1000003 + cell(lamps[i + 1])].push_back(i);
	auto light = [&](double x, double y, double z) {
		double s = 0.05;
		for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) if (auto it = near.find((cell(x) + i) * 1000003 + cell(y) + j); it != near.end())
			for (const size_t q : it->second) { const double dx = lamps[q] - x, dy = lamps[q + 1] - y, dz = HEIGHT - 0.4 - z, d = dx * dx + dy * dy + dz * dz; s += std::max(0.0, 1 - d / 256) * 5 / (4 + d); }
		return float(std::min(1.3, s));
	};
	// World (x, y, h) to the engine's (x, h, -y).
	auto put = [&](BelowMesh &m, double x, double y, double z, double nx, double ny, double nz, float kind, double edge) {
		m.pos.insert(m.pos.end(), { float(x), float(DEPTH + z), float(-y) });
		m.nrm.insert(m.nrm.end(), { float(nx), float(nz), float(-ny) });
		m.col.insert(m.col.end(), { light(x, y, z) / 1.3f, kind, float(std::clamp(edge / 8, 0.0, 1.0)), 1.f });
	};
	auto part = [&](double x, double y) -> BelowMesh & { return parts[int64_t(std::floor(x / CHUNK)) * 1000003 + int64_t(std::floor(y / CHUNK))]; };
	struct P { double x, y, w; };
	for (int j = 0; j < n - 1; j++) for (int i = 0; i < n - 1; i++) {
		const float *q = &f[size_t(j) * n + i];
		const double v[4] = { q[0], q[1], q[n + 1], q[n] };
		if (v[0] <= 0 && v[1] <= 0 && v[2] <= 0 && v[3] <= 0) continue;
		const double X = i - half, Y = j - half, cx[4] = { X, X + 1, X + 1, X }, cy[4] = { Y, Y, Y + 1, Y + 1 };
		BelowMesh &m = part(X, Y);
		P p[8];
		int c = 0, out = -1, in = -1;
		for (int k = 0; k < 4; k++) {
			const int e = (k + 1) % 4;
			if (v[k] > 0) p[c++] = { cx[k], cy[k], v[k] };
			if ((v[k] > 0) != (v[e] > 0)) { const double t = v[k] / (v[k] - v[e]); if (v[k] > 0) out = c; else in = c; p[c++] = { cx[k] + (cx[e] - cx[k]) * t, cy[k] + (cy[e] - cy[k]) * t, 0 }; }
		}
		// Clockwise seen from above is the front side here.
		for (int k = 1; k + 1 < c; k++) for (const P &a : { p[0], p[k + 1], p[k] }) put(m, a.x, a.y, 0, 0, 0, 1, 0, a.w);
		if (out < 0 || in < 0) continue;
		const P a = p[out], b = p[in];
		const double l = std::hypot(b.x - a.x, b.y - a.y);
		if (l < 1e-6) continue;
		const double nx = -(b.y - a.y) / l, ny = (b.x - a.x) / l;
		const double T[6][2] = { { 0, 0 }, { 1, 1 }, { 0, 1 }, { 0, 0 }, { 1, 0 }, { 1, 1 } };
		for (const auto &t : T) { const P &o = t[0] > 0 ? b : a; put(m, o.x, o.y, t[1] * HEIGHT, nx, ny, 0, 0.5f, 0); }
	}
	// Sleepers and two rails.
	auto box = [&](double x, double y, double dx, double dy, double l, double w, double z0, double z1, float kind) {
		BelowMesh &m = part(x, y);
		const double ax = dx * l / 2, ay = dy * l / 2, bx = -dy * w / 2, by = dx * w / 2;
		const double c[4][2] = { { x - ax - bx, y - ay - by }, { x + ax - bx, y + ay - by }, { x + ax + bx, y + ay + by }, { x - ax + bx, y - ay + by } };
		for (const int k : { 0, 2, 1, 0, 3, 2 }) put(m, c[k][0], c[k][1], z1, 0, 0, 1, kind, 1);
		for (const int k : { 0, 2 }) {
			const double *a = c[k], *b = c[k + 1], s = k ? 1 : -1;
			const double h[6][2] = { { 0, z0 }, { 0, z1 }, { 1, z1 }, { 0, z0 }, { 1, z1 }, { 1, z0 } };
			for (const auto &t : h) put(m, t[0] > 0 ? b[0] : a[0], t[0] > 0 ? b[1] : a[1], t[1], -dy * s, dx * s, 0, kind, 1);
		}
	};
	for (const auto &r : rails) for (size_t i = 0; i + 3 < r.size(); i += 2) {
		const double L = std::hypot(r[i + 2] - r[i], r[i + 3] - r[i + 1]);
		if (L < 0.05) continue;
		const double dx = (r[i + 2] - r[i]) / L, dy = (r[i + 3] - r[i + 1]) / L;
		const int k = std::max(1, int(std::lround(L / 4)));
		for (int a = 0; a < k; a++) {
			const double s = L * (a + 0.5) / k, x = r[i] + dx * s, y = r[i + 1] + dy * s;
			if (wall(x, y) < 0.8) continue;
			for (const double e : { -0.75, 0.75 }) box(x - dy * e, y + dx * e, dx, dy, L / k + 0.04, 0.09, 0.05, 0.2, 0.75f);
		}
		for (double s = 0.35; s < L; s += 0.7) if (const double x = r[i] + dx * s, y = r[i + 1] + dy * s; wall(x, y) > 0.8) box(x, y, -dy, dx, 2.4, 0.26, 0, 0.06, 1.f);
	}
	std::vector<BelowMesh> out;
	for (auto &[k, m] : parts) out.push_back(std::move(m));
	return out;
}

} // namespace osmcore
