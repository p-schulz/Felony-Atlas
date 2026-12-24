#include "greens.h"
#include "plants.h"
#include <algorithm>
#include <cmath>
#include <tuple>

namespace osmcore {
namespace {

int64_t pack(int a, int b, int layer = 0) { return (int64_t(a) << 34) ^ (int64_t(uint32_t(b)) << 2) ^ layer; }
double dice(int a, int b, int s) {
	uint32_t h = uint32_t(a) * 374761393u + uint32_t(b) * 668265263u + uint32_t(s) * 2246822519u;
	h = (h ^ (h >> 13)) * 1274126177u; h ^= h >> 16; h *= 2654435761u;
	return (h >> 8) / 16777216.0;
}
double noise(double x, double y, double size, int s) {
	x /= size; y /= size;
	const int i = int(std::floor(x)), j = int(std::floor(y));
	double u = x - i, v = y - j;
	u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v);
	return (dice(i, j, s) * (1 - u) + dice(i + 1, j, s) * u) * (1 - v) + (dice(i, j + 1, s) * (1 - u) + dice(i + 1, j + 1, s) * u) * v;
}
double ramp(double a, double b, double x) { x = std::clamp((x - a) / (b - a), 0.0, 1.0); return x * x * (3 - 2 * x); }

} // namespace

int64_t Greens::cell(double x, double y) { return pack(int(std::floor(x / 2)), int(std::floor(y / 2))); }
int64_t Lawn::metre(double x, double y) { return pack(int(std::floor(x)), int(std::floor(y))); }
bool Lawn::clear(double x, double y, int r) const {
	for (int i = -r; i <= r; i++) for (int j = -r; j <= r; j++) if (busy.count(metre(x + i, y + j))) return false;
	return true;
}

void sprout(const MeshPart &p, uint32_t tri, Green g, const Lawn &lawn, std::unordered_set<int64_t> &seen, Greens &out) {
	const float *a = &p.pos[p.idx[tri] * 3], *b = &p.pos[p.idx[tri + 1] * 3], *c = &p.pos[p.idx[tri + 2] * 3];
	const double ax = a[0], ay = -a[2], bx = b[0], by = -b[2], cx = c[0], cy = -c[2], area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
	if (std::fabs(area) < 1e-3) return;
	// Bushes, undergrowth, flowers: each on its own jittered grid.
	static constexpr double STEP[3] = { 1.9, 1.15, 0.8 };
	for (int layer = 0; layer < 3; layer++) {
		const double s = STEP[layer];
		const int i0 = int(std::floor(std::min({ ax, bx, cx }) / s)), i1 = int(std::floor(std::max({ ax, bx, cx }) / s)), j0 = int(std::floor(std::min({ ay, by, cy }) / s)), j1 = int(std::floor(std::max({ ay, by, cy }) / s));
		for (int i = i0; i <= i1; i++) for (int j = j0; j <= j1; j++) {
			const double x = (i + 0.1 + 0.8 * dice(i, j, layer)) * s, y = (j + 0.1 + 0.8 * dice(i, j, layer + 10)) * s;
			const double l1 = ((x - ax) * (cy - ay) - (y - ay) * (cx - ax)) / area, l2 = ((bx - ax) * (y - ay) - (by - ay) * (x - ax)) / area;
			if (l1 < 0 || l2 < 0 || l1 + l2 > 1) continue;
			const double e = lawn.edge(x, y), r = dice(i, j, layer + 20), q = dice(i, j, layer + 30);
			double P = 0;
			int kind = SHRUB;
			float H = 1, R = 1;
			if (layer == 0) {
				if (e < 1.1) continue;
				// Groups along the edges, fewer in the open.
				const double rim = ramp(0.48, 0.66, noise(x, y, 11, 1)), open = ramp(0.64, 0.80, noise(x, y, 15, 2)), at_rim = 1 - ramp(2.6, 4.2, e);
				P = g == PARK ? 0.8 * rim * at_rim + 0.75 * open * (1 - at_rim) : g == MEADOW ? 0.5 * rim * at_rim + 0.3 * open * (1 - at_rim) : g == WOOD ? 0.10 + 0.35 * open : 0.25 + 0.4 * open;
				// One group, mostly one kind.
				const double sort = 0.75 * noise(x, y, 9, 3) + 0.25 * q;
				kind = (g == PARK ? sort > 0.52 : g == MEADOW ? sort > 0.6 : sort > 0.75) ? BLOOM : SHRUB;
				R = float(0.75 + 0.6 * q); H = float((kind == BLOOM ? 0.9 : 1.1) + 0.8 * dice(i, j, 41) * (g == WOOD ? 1.2 : 1));
				if (e < R * 0.8 + 0.2) R = float(std::max(0.6, (e - 0.2) / 0.8));
			} else if (layer == 1) {
				const double patch = noise(x, y, 7, 4);
				if (e < 0.4) continue;
				kind = TUFT; H = float(0.35 + 0.35 * q); R = float(0.3 + 0.2 * q);
				P = g == PARK ? 0.05 + 0.35 * ramp(0.6, 0.85, patch) : g == MEADOW ? 0.12 + 0.6 * ramp(0.45, 0.8, patch) : 0.16;
				if (g == WOOD || g == SCRUB) {
					const double fern = (g == WOOD ? 0.5 : 0.2) * ramp(0.35, 0.65, noise(x, y, 8, 5));
					if (r < fern && e > 0.8) { kind = FERN; H = float(0.45 + 0.4 * q); R = float(0.5 + 0.4 * q); P = 1; } else P += fern;
				}
			} else {
				if (e < 0.6 || g == SCRUB) continue;
				kind = WILD; H = float(0.3 + 0.25 * q); R = float(0.25 + 0.15 * q);
				P = (g == WOOD ? 0.25 : 0.6) * ramp(0.68, 0.8, noise(x, y, 6, 6));
			}
			if (r >= P || !seen.insert(pack(i, j, layer)).second || !lawn.clear(x, y, layer == 0 ? 1 : 0)) continue;
			const double n = dice(i, j, layer + 50);
			out.list.push_back({ float(x), float(y), float(a[1] + l1 * (b[1] - a[1]) + l2 * (c[1] - a[1])), H, R, float(n * 40), float((std::floor(dice(int(std::floor((x + 3 * noise(x, y, 5, 7)) / 13)), int(std::floor((y + 3 * noise(x, y, 5, 8)) / 13)), 60) * 5.999) + n * 0.999) / 6), uint8_t(kind), uint8_t(int(n * 97) % 3), 0, 0 });
		}
	}
}

void Greens::sort() {
	const auto key = [](const Sprout &s) { return std::tuple(int(std::floor(s.x / BLOCK)), int(std::floor(s.y / BLOCK)), int(s.kind), int(s.shape)); };
	// In a block in no order, so that the first half of them is a thinner version of the whole.
	std::sort(list.begin(), list.end(), [&](const Sprout &a, const Sprout &b) { const auto p = key(a), q = key(b); return p != q ? p < q : std::tie(a.yaw, a.x, a.y) < std::tie(b.yaw, b.x, b.y); });
	for (size_t i = 0; i < list.size(); i++) {
		Sprout &s = list[i];
		if (!i || key(list[i - 1]) != key(s)) blocks.push_back({ s.kind, s.shape, 0, (std::floor(s.x / BLOCK) + 0.5f) * BLOCK, (std::floor(s.y / BLOCK) + 0.5f) * BLOCK });
		s.block = int(blocks.size()) - 1; s.index = blocks.back().count++;
		cells[cell(s.x, s.y)].push_back(int(i));
	}
}

} // namespace osmcore
