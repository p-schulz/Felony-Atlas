#include "aerials.h"
#include <algorithm>
#include <cmath>

namespace osmcore {
namespace {

constexpr float PI_F = 3.14159265f;
const uint32_t ZINC = 0x9a9fa3, DARK = 0x3c4146, WHITE = 0xe4e4de, RED = 0xb3221c, GREY = 0xb9bcba, CABINET = 0xc6c8c2;
constexpr Stuff LAMP = Stuff(9);           // front.gdshader

struct P { float x, y, z; };
P operator+(P a, P b) { return { a.x + b.x, a.y + b.y, a.z + b.z }; }
P operator-(P a, P b) { return { a.x - b.x, a.y - b.y, a.z - b.z }; }
P operator*(P a, float k) { return { a.x * k, a.y * k, a.z * k }; }
P cross(P a, P b) { return { a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x }; }
float dot(P a, P b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
P unit(P a) { const float l = std::sqrt(dot(a, a)); return l > 0 ? a * (1 / l) : P{ 0, 1, 0 }; }

struct Maker {
	FrontMesh &o;
	void face(const P (&c)[4], P n, uint32_t rgb, Stuff s, float w = 1, float h = 1) {
		const int32_t v = int32_t(o.pos.size() / 3);
		const float uv[4][2] = { { 0, 0 }, { w, 0 }, { w, h }, { 0, h } };
		for (int k = 0; k < 4; k++) {
			o.pos.insert(o.pos.end(), { c[k].x, c[k].y, c[k].z }); o.nrm.insert(o.nrm.end(), { n.x, n.y, n.z }); o.uv.insert(o.uv.end(), uv[k], uv[k] + 2);
			o.col.insert(o.col.end(), { uint8_t(rgb >> 16), uint8_t(rgb >> 8), uint8_t(rgb), uint8_t(int(s) * 17) });
		}
		// Front faces wind clockwise.
		if (dot(cross(c[1] - c[0], c[2] - c[0]), n) < 0) o.idx.insert(o.idx.end(), { v, v + 1, v + 2, v, v + 2, v + 3 }); else o.idx.insert(o.idx.end(), { v, v + 2, v + 1, v, v + 3, v + 2 });
	}
	// A box: u, v, w from its middle to its sides.
	void box(P c, P u, P v, P w, uint32_t rgb, Stuff s = METAL) {
		const P a[3] = { u, v, w };
		for (int k = 0; k < 3; k++) for (float e : { -1.f, 1.f }) {
			const P n = a[k] * e, p = a[(k + 1) % 3], q = a[(k + 2) % 3], m = c + n;
			face({ m - p - q, m + p - q, m + p + q, m - p + q }, unit(n), rgb, s, 2 * std::sqrt(dot(p, p)), 2 * std::sqrt(dot(q, q)));
		}
	}
	// Four sides from a to b; as thin as they are, nobody misses the ends.
	void rod(P a, P b, float r, uint32_t rgb, Stuff s = METAL) {
		const P d = unit(b - a), u = unit(cross(d, std::fabs(d.y) < 0.9f ? P{ 0, 1, 0 } : P{ 1, 0, 0 })) * r, v = unit(cross(d, u)) * r;
		const P q[4] = { u, v, u * -1, v * -1 };
		for (int k = 0; k < 4; k++) face({ a + q[k], a + q[(k + 1) % 4], b + q[(k + 1) % 4], b + q[k] }, unit(q[k] + q[(k + 1) % 4]), rgb, s, 2 * r, 1);
	}
	// A dish that looks along d, with its receiver on an arm.
	void dish(P c, P d, float r, uint32_t rgb) {
		const P u = unit(cross(P{ 0, 1, 0 }, d)), v = cross(d, u), hollow = c - d * (r * 0.28f);
		for (int k = 0; k < 10; k++) {
			const float a = k * PI_F / 5, b = (k + 1) * PI_F / 5;
			const P p = c + u * (std::cos(a) * r) + v * (std::sin(a) * r), q = c + u * (std::cos(b) * r) + v * (std::sin(b) * r);
			face({ hollow, p, q, q }, unit(d - (p + q - c * 2) * (0.3f / r)), rgb, METAL);
			face({ hollow - d * 0.02f, p, q, q }, unit(d * -1 + (p + q - c * 2) * (0.3f / r)), rgb, METAL);
		}
		const P eye = c + d * (r * 0.75f);
		rod(c - v * (r * 0.95f), eye, 0.012f, DARK); box(eye, u * 0.035f, v * 0.035f, d * 0.06f, DARK);
	}
	// A drum of a radio link.
	void drum(P c, P d, float r) {
		const P u = unit(cross(P{ 0, 1, 0 }, d)), v = cross(d, u), e = c + d * (r * 0.7f);
		for (int k = 0; k < 10; k++) {
			const float a = k * PI_F / 5, b = (k + 1) * PI_F / 5;
			const P p = u * (std::cos(a) * r) + v * (std::sin(a) * r), q = u * (std::cos(b) * r) + v * (std::sin(b) * r);
			face({ c + p, c + q, e + q, e + p }, unit(p + q), WHITE, METAL);
			face({ e, e + p, e + q, e + q }, d, GREY, METAL); face({ c, c + p, c + q, c + q }, d * -1, GREY, METAL);
		}
	}
	// Panels to three sides, on arms round a pole.
	void sectors(P at, float turn, float out, bool two) {
		for (int k = 0; k < 3; k++) {
			const float a = turn + k * 2 * PI_F / 3;
			const P d{ std::cos(a), 0, std::sin(a) }, u{ -d.z, 0, d.x }, up{ 0, 1, 0 };
			for (float h : { -0.55f, 0.55f }) rod(at + up * h, at + d * out + up * h, 0.025f, ZINC);
			for (float s : { -1.f, 1.f }) {
				if (!two && s > 0) break;
				const P c = at + d * (out + 0.1f) + u * (two ? s * 0.28f : 0.f);
				const P lean = unit(up + d * 0.07f);
				box(c, u * 0.14f, lean * 0.95f, d * 0.065f, WHITE);
				rod(c - d * 0.1f - up * 1.05f, c - d * 0.1f + up * 1.05f, 0.022f, ZINC);
			}
		}
	}
	// Aerial of the time before cable: a boom with rods across.
	void yagi(P c, float a, float len, int rods, bool upright) {
		const P d{ std::cos(a), 0, std::sin(a) }, u = upright ? P{ 0, 1, 0 } : P{ -d.z, 0, d.x };
		rod(c - d * (len * 0.4f), c + d * (len * 0.6f), 0.013f, ZINC);
		for (int k = 0; k < rods; k++) {
			const float t = float(k) / (rods - 1), l = (0.46f - 0.2f * t) * (upright ? 0.7f : 1.f);
			const P m = c + d * (len * (t - 0.4f));
			rod(m - u * l, m + u * l, 0.008f, ZINC);
		}
	}
	void tower(P at, float T, uint32_t dice) {
		const int n = std::max(5, int(T / 1.5f));
		const P up{ 0, 1, 0 };
		const float turn = (dice & 7) * 0.2f;
		auto corner = [&](int i, int k) {
			const float r = 1.05f - 0.75f * i / n, a = turn + k * PI_F / 2;
			return at + P{ std::cos(a) * r, T * i / n, std::sin(a) * r };
		};
		for (int i = 0; i < n; i++) for (int k = 0; k < 4; k++) {
			const uint32_t c = (i / 2) % 2 ? WHITE : RED;
			rod(corner(i, k), corner(i + 1, k), 0.045f, c);
			rod(corner(i + 1, k), corner(i + 1, k + 1), 0.022f, c);
			rod(corner(i, k), corner(i + 1, k + 1), 0.018f, c); rod(corner(i, k + 1), corner(i + 1, k), 0.018f, c);
		}
		for (int k = 0; k < 4; k++) box(corner(0, k), P{ 0.22f, 0, 0 }, up * 0.12f, P{ 0, 0, 0.22f }, 0x8a8a84, PLAIN_STUFF);
		const P top = at + up * T;
		rod(top, top + up * 2.6f, 0.035f, WHITE); rod(top + P{ 0.25f, 0, 0 }, top + P{ 0.25f, 1.7f, 0 }, 0.02f, WHITE);
		box(top + up * 2.68f, P{ 0.11f, 0, 0 }, up * 0.12f, P{ 0, 0, 0.11f }, 0xff2010, LAMP);
		sectors(top - up * 1.2f, turn + 0.4f, 0.75f, true);
		for (int k = 0; k < 3 + int(dice >> 5 & 1); k++) {
			const float a = turn + 1.1f + k * 1.9f, h = T * (0.42f + 0.11f * k), r = 1.05f - 0.75f * h / T;
			const P d{ std::cos(a), 0, std::sin(a) };
			drum(at + d * (r * 0.8f) + up * h, d, k % 2 ? 0.34f : 0.5f);
		}
		cabinet(at + P{ std::cos(turn + 0.8f) * 1.7f, 0, std::sin(turn + 0.8f) * 1.7f }, turn + 0.8f);
	}
	void cabinet(P at, float a) {
		const P d{ std::cos(a), 0, std::sin(a) }, u{ -d.z, 0, d.x };
		box(at + P{ 0, 0.08f, 0 }, d * 0.45f, P{ 0, 0.08f, 0 }, u * 0.8f, 0x8a8a84, PLAIN_STUFF);
		for (float s : { -1.f, 1.f }) box(at + u * (s * 0.38f) + P{ 0, 0.9f + s * 0.1f, 0 }, d * 0.34f, P{ 0, 0.75f + s * 0.1f, 0 }, u * 0.34f, CABINET, SLATS);
	}
};

} // namespace

void build_aerials(const Fronts &walls, const std::function<double(double, double)> &roof, const std::function<double(double, double)> &ground, const std::vector<float> &keep, FrontMesh &out, AerialCount &n) {
	Maker M{ out };
	struct Used { float x, z, r; };
	std::vector<Used> used;
	auto near = [&](float x, float z, float r) { for (size_t k = 0; k + 1 < keep.size(); k += 2) if (std::hypot(keep[k] - x, keep[k + 1] - z) < 15) return true; for (const Used &q : used) if (std::hypot(q.x - x, q.z - z) < std::max(q.r, r)) return true; return false; };
	// m up to a flat roof with r cells of it to every side, else NaN.
	auto flat = [&](float x, float z, int r) {
		const double h = roof(x, z);
		for (int i = -r; i <= r; i++) for (int j = -r; j <= r; j++) if (!(std::fabs(roof(x + i, z + j) - h) < 0.04)) return double(NAN);
		return h;
	};
	struct Best { float x = 0, z = 0; double h = 0, rise = 15; uint32_t dice = 0; } best;
	std::vector<Best> plain;
	for (const Front &f : walls.list) {
		const float x = (f.a[0] + f.b[0]) / 2, z = (f.a[2] + f.b[2]) / 2, w = std::hypot(f.b[0] - f.a[0], f.b[2] - f.a[2]);
		if (w < 5) continue;
		uint32_t dice = uint32_t(int32_t(std::floor(x * 2))) * 73856093u ^ uint32_t(int32_t(std::floor(z * 2))) * 19349663u;
		dice = (dice ^ dice >> 15) * 2246822519u; dice ^= dice >> 13; dice *= 3266489917u; dice ^= dice >> 16;
		const double low = ground(x + f.n[0] * 2.5f, z + f.n[1] * 2.5f);
		if (std::isnan(low)) continue;
		// Up the slope to the ridge, or in from the edge of a flat roof.
		double H[13];
		int top = 1;
		for (int d = 1; d < 13; d++) { H[d] = roof(x - f.n[0] * d, z - f.n[1] * d); if (std::isnan(H[d])) { for (; d < 13; d++) H[d] = NAN; break; } if (H[d] > H[top] + 0.05) top = d; }
		if (std::isnan(H[1]) || H[top] - low < 5.5 || H[top] - low > 90) continue;
		if (f.home && top > 2 && top < 11 && H[top] > H[1] + 1.2 && H[top + 1] < H[top] - 0.2 && H[top - 1] < H[top] - 0.2) {
			const float px = x - f.n[0] * top, pz = z - f.n[1] * top;
			if (dice % 100 >= 46 || near(px, pz, 9)) continue;
			used.push_back({ px, pz, 9 });
			const P at{ px, float(H[top]) - 0.7f, pz }, up{ 0, 1, 0 };
			const float tall = 2.5f + (dice >> 8 & 3) * 0.35f, turn = 0.6f + (dice >> 12 & 1) * 1.1f;      // the transmitters are where they are
			M.rod(at, at + up * tall, 0.024f, ZINC);
			M.yagi(at + up * (tall - 0.12f), turn, 1.35f, 9, false);
			if (dice >> 14 & 1) M.yagi(at + up * (tall - 0.6f), turn + 0.5f, 0.9f, 5, true);
			if ((dice >> 16) % 100 < 60) { M.dish(at + P{ 0.1f, 1.35f, 0.22f }, unit(P{ -0.25f, 0.6f, 1 }), 0.4f, dice >> 20 & 1 ? WHITE : 0x6f7377); n.dishes++; }
			n.homes++;
			continue;
		}
		for (int d = 2; d < 8; d++) {
			const float px = x - f.n[0] * d, pz = z - f.n[1] * d;
			const double h = flat(px, pz, 1);
			if (std::isnan(h)) continue;
			plain.push_back({ px, pz, h, h - low, dice });
			if (h - low > best.rise) for (int e = d; e < 11; e++) {
				const float qx = x - f.n[0] * e, qz = z - f.n[1] * e;
				if (const double t = flat(qx, qz, 2); !std::isnan(t)) { best = { qx, qz, t, h - low, dice }; break; }
			}
			break;
		}
	}
	// One tower in a tile at most, on its highest roof; not in every tile.
	if (best.h > 0 && (best.dice >> 4) % 100 < 42 && !near(best.x, best.z, 0)) {
		const float T = 8.5f + (best.dice >> 11 & 7);
		M.tower({ best.x, float(best.h), best.z }, T, best.dice);
		for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) if (!i || !j) n.solid.insert(n.solid.end(), { best.x + i, best.z + j, float(best.h) + T });
		used.push_back({ best.x, best.z, 45 }); n.towers++;
	}
	for (const Best &q : plain) {
		const uint32_t dice = q.dice;
		const P at{ q.x, float(q.h), q.z }, up{ 0, 1, 0 };
		const float turn = (dice >> 9 & 63) * 0.1f;
		if (q.rise > 11 && dice % 100 < 16) {
			if (near(q.x, q.z, 45)) continue;
			used.push_back({ q.x, q.z, 45 }); n.cells++;
			const float tall = 3.6f + (dice >> 17 & 3) * 0.5f;
			n.solid.insert(n.solid.end(), { q.x, q.z, float(q.h) + tall });
			M.box(at + up * 0.1f, P{ 0.5f, 0, 0 }, up * 0.1f, P{ 0, 0, 0.5f }, 0x8a8a84, PLAIN_STUFF);
			M.rod(at, at + up * tall, 0.06f, ZINC);
			for (int k = 0; k < 3; k++) { const float a = turn + 1 + k * 2 * PI_F / 3; M.rod(at + P{ std::cos(a) * 0.95f, 0.02f, std::sin(a) * 0.95f }, at + up * (tall * 0.55f), 0.025f, ZINC); }
			M.sectors(at + up * (tall - 0.9f), turn, 0.55f, dice >> 21 & 1);
			if (dice >> 22 & 1) M.drum(at + up * (tall * 0.6f), P{ std::cos(turn + 1), 0, std::sin(turn + 1) }, 0.3f);
			M.rod(at + up * tall, at + up * (tall + 1.3f), 0.015f, WHITE);
			M.cabinet(at + P{ std::cos(turn) * 1.5f, 0, std::sin(turn) * 1.5f }, turn);
		} else if (dice % 100 < 34) {
			if (near(q.x, q.z, 14)) continue;
			used.push_back({ q.x, q.z, 14 }); n.dishes++;
			const int many = 1 + (dice >> 18 & 1);
			for (int k = 0; k < many; k++) {
				const float r = 0.45f + (dice >> (20 + k) & 1) * 0.3f;
				const P c = at + P{ k * 1.3f - 0.4f, 0, 0 };
				M.box(c + up * 0.06f, P{ 0.35f, 0, 0 }, up * 0.06f, P{ 0, 0, 0.35f }, 0x8a8a84, PLAIN_STUFF);
				M.rod(c, c + up * (r + 0.6f), 0.035f, ZINC); M.dish(c + up * (r + 0.65f) + P{ 0, 0, 0.12f }, unit(P{ -0.25f + k * 0.4f, 0.6f, 1 }), r, WHITE);
			}
		} else if (dice % 100 < 46) {
			if (near(q.x, q.z, 14)) continue;
			used.push_back({ q.x, q.z, 14 });
			for (int k = 0; k < 2 + int(dice >> 18 & 1); k++) { const P c = at + P{ (k - 1) * 0.55f, 0, (k & 1) * 0.4f }; M.rod(c, c + up * (3.0f + k * 0.9f), 0.02f, k & 1 ? WHITE : ZINC); }
			M.box(at + up * 0.3f, P{ 0.75f, 0, 0 }, up * 0.05f, P{ 0, 0, 0.3f }, ZINC);
		}
	}
}

} // namespace osmcore
