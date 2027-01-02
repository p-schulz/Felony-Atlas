#include "fronts.h"
#include <algorithm>
#include <cmath>

namespace osmcore {
namespace {

int64_t key(float x, float z) { return (int64_t(std::floor(x * 2)) << 32) ^ uint32_t(int32_t(std::floor(z * 2))); }

struct Dice { uint32_t x, y, z; double u() const { return (x >> 8) / 16777216.0; } double v() const { return (y >> 8) / 16777216.0; } double w() const { return (z >> 8) / 16777216.0; } };
// dice() of shaders/rooms.gdshaderinc.
Dice dice(int cx, int cy, int cz) {
	uint32_t v[3] = { uint32_t(cx + 4096), uint32_t(cy + 4096), uint32_t(cz + 4096) };
	for (uint32_t &q : v) q = q * 1664525u + 1013904223u;
	v[0] += v[1] * v[2]; v[1] += v[2] * v[0]; v[2] += v[0] * v[1];
	for (uint32_t &q : v) q ^= q >> 16;
	v[0] += v[1] * v[2]; v[1] += v[2] * v[0]; v[2] += v[0] * v[1];
	return { v[0], v[1], v[2] };
}

const uint32_t STONE = 0xb4ac9c, ZINC = 0x8b9196, WHITE = 0xe6e3da, STEEL = 0x3b4046, CONCRETE = 0xa39f96;

struct Window { float x0, y0, x1, y1; };
// Where the pictures have their windows, m in a bay of 3 x 3.
int windows(int pic, int n, Window (&w)[2]) {
	switch (pic) {
		case RES_PLAIN: w[0] = { 0.95f, 0.85f, 2.05f, 2.3f }; return 1;
		case RES_OLD: w[0] = { 0.92f, 0.55f, 2.08f, 2.56f }; return 1;
		case RES_SHUTTER: w[0] = { 1.0f, 0.8f, 2.0f, 2.35f }; return 1;
		case RES_BALCONY: w[0] = { 0.35f, 1.0f, 1.55f, 2.35f }; return 1;
		case BRICK_RED: w[0] = { 0.92f, 0.8f, 2.08f, 2.3f }; return 1;
		case BRICK_YELLOW: w[0] = { 0.78f, 0.7f, 2.22f, 2.52f }; return 1;
		case DARK_LOFT: w[0] = { 0.45f, 0.55f, 2.55f, 2.55f }; return 1;
		case CONC_PANEL: w[0] = { 0.4f, 0.9f, 1.55f, 2.25f }; w[1] = { 1.95f, 0.9f, 2.6f, 2.25f }; return 2;
		case OFFICE_STONE: w[0] = { 0.35f, 0.35f, 1.35f, 2.7f }; w[1] = { 1.65f, 0.35f, 2.65f, 2.7f }; return 2;
		case TIMBER: w[0] = { 1.08f, 0.89f, 1.92f, 2.29f }; return 1;
		case ASHLAR: w[0] = { 0.95f, 0.72f, 2.05f, 2.4f }; return 1;
		case CLAPBOARD: w[0] = { 0.95f, 0.87f, 2.05f, 2.33f }; return 1;
		case MODERN: w[0] = { n & 1 ? 0.35f : 0.75f, 0.12f, n & 1 ? 1.85f : 2.25f, 2.42f }; return 1;
		case STUCCO: w[0] = { 0.92f, 0.42f, 2.08f, 2.42f }; return 1;
	}
	return 0;
}

struct Builder {
	const Fronts &f;
	const std::vector<float> &signs;
	FrontMesh &o, &little;
	float size;
	bool tiny = false;                     // goes into `little`
	// The wall at hand: a point is at + t * x + n * z, y up; one unit is a metre of the picture.
	float ax = 0, ay = 0, az = 0, tx = 0, tz = 0, nx = 0, nz = 0, slope = 0, sx = 1, sy = 1, sz = 1, x_ = 0, y_ = 0;
	bool turn = false, mirror = false;

	void at(float x, float y, float z, float *p) const {
		const float d = x_ + (mirror ? 3 - x : x) * sx, out = z * sz;
		p[0] = ax + tx * d + nx * out; p[1] = ay + slope * d + y_ + y * sy; p[2] = az + tz * d + nz * out;
	}
	// Four corners in a row around the face; m: which way it looks (along, up, out).
	void quad(const float (&c)[4][3], const float (&m)[3], uint32_t rgb, Stuff s, const float (&uv)[4][2]) {
		FrontMesh &o = tiny ? little : this->o;
		const int32_t v = int32_t(o.pos.size() / 3);
		const float mx = mirror ? -m[0] : m[0], N[3] = { tx * mx + nx * m[2], m[1], tz * mx + nz * m[2] };
		float p[4][3];
		for (int k = 0; k < 4; k++) {
			at(c[k][0], c[k][1], c[k][2], p[k]);
			o.pos.insert(o.pos.end(), p[k], p[k] + 3); o.nrm.insert(o.nrm.end(), N, N + 3); o.uv.insert(o.uv.end(), uv[k], uv[k] + 2);
			const uint8_t q[4] = { uint8_t(rgb >> 16), uint8_t(rgb >> 8), uint8_t(rgb), uint8_t(int(s) * 17) };
			o.col.insert(o.col.end(), q, q + 4);
		}
		float a[3], b[3];
		for (int k = 0; k < 3; k++) { a[k] = p[1][k] - p[0][k]; b[k] = p[2][k] - p[0][k]; }
		const float side = (a[1] * b[2] - a[2] * b[1]) * N[0] + (a[2] * b[0] - a[0] * b[2]) * N[1] + (a[0] * b[1] - a[1] * b[0]) * N[2];
		// Front faces wind clockwise.
		if (side < 0) o.idx.insert(o.idx.end(), { v, v + 1, v + 2, v, v + 2, v + 3 }); else o.idx.insert(o.idx.end(), { v, v + 2, v + 1, v, v + 3, v + 2 });
	}
	void upright(float x0, float x1, float y0, float y1, float z, float dir, uint32_t rgb, Stuff s) {
		quad({ { x0, y0, z }, { x1, y0, z }, { x1, y1, z }, { x0, y1, z } }, { 0, 0, dir }, rgb, s, { { x0, y0 }, { x1, y0 }, { x1, y1 }, { x0, y1 } });
	}
	void cheek(float x, float y0, float y1, float z0, float z1, float dir, uint32_t rgb, Stuff s) {
		quad({ { x, y0, z0 }, { x, y0, z1 }, { x, y1, z1 }, { x, y1, z0 } }, { dir, 0, 0 }, rgb, s, { { z0, y0 }, { z1, y0 }, { z1, y1 }, { z0, y1 } });
	}
	void level(float x0, float x1, float y, float z0, float z1, float dir, uint32_t rgb, Stuff s) {
		quad({ { x0, y, z0 }, { x1, y, z0 }, { x1, y, z1 }, { x0, y, z1 } }, { 0, dir, 0 }, rgb, s, { { x0, z0 }, { x1, z0 }, { x1, z1 }, { x0, z1 } });
	}
	// Against the wall: no back, and no ends where they never show.
	void box(float x0, float x1, float y0, float y1, float z0, float z1, uint32_t rgb, Stuff s = PLAIN_STUFF, bool under = true, bool ends = true) {
		upright(x0, x1, y0, y1, z1, 1, rgb, s);
		level(x0, x1, y1, z0, z1, 1, rgb, PLAIN_STUFF);
		if (under) level(x0, x1, y0, z0, z1, -1, rgb, PLAIN_STUFF);
		if (ends) { cheek(x0, y0, y1, z0, z1, -1, rgb, PLAIN_STUFF); cheek(x1, y0, y1, z0, z1, 1, rgb, PLAIN_STUFF); }
	}
	void bit(float x0, float x1, float y0, float y1, float z0, float z1, uint32_t rgb, Stuff s = PLAIN_STUFF, bool under = true, bool ends = true) {
		const bool was = tiny;
		tiny = true; box(x0, x1, y0, y1, z0, z1, rgb, s, under, ends); tiny = was;
	}
	bool open(float x0, float x1, float y0, float y1, float z0, float z1) const {
		float p[3], q[3];
		for (float z = z0; z <= z1 + 0.01f; z += 0.45f) for (int k = 0; k < 5; k++) {
			at(x0 + (x1 - x0) * k / 4, y0, z, p); at(x0, y1, z, q);
			if (!f.free(p[0], p[2], p[1], p[1] + (y1 - y0) * sy)) return false;
		}
		return true;
	}

	bool signed_here() const {
		float p[3];
		at(1.5f, 2.5f, 0, p);
		for (size_t k = 0; k + 1 < signs.size(); k += 2) if (std::hypot(signs[k] - p[0], signs[k + 1] - p[2]) < 1.7f + 1.5f * sx) return true;
		return false;
	}

	void flowers(float x0, float x1, float y, float z0, float z1, double r) {
		bit(x0, x1, y, y + 0.16f, z0, z1, r < 0.5 ? 0x8a4a34 : 0x5a5d58);
		const uint32_t c = r < 0.25 ? 0xb8475a : r < 0.5 ? 0xc9a13a : r < 0.75 ? 0x4f7a34 : 0x9a6fb0;
		bit(x0 + 0.03f, x1 - 0.03f, y + 0.16f, y + 0.34f, z0 - 0.02f, z1 + 0.04f, c, PLANTS, false);
	}
	// style: 0 bars, 1 boards, 2 glass, 3 a wall around it.
	void balcony(float x0, float x1, int style, uint32_t rgb, const Dice &d, bool old, float deep = 0) {
		const float D = deep > 0 ? deep : old ? 1.0f : 1.25f, top = 1.12f;
		o.balconies++;
		box(x0, x1, 0, 0.16f, 0, D, old ? STONE : CONCRETE);
		if (old) for (float x : { x0 + 0.15f, x1 - 0.3f }) bit(x, x + 0.15f, -0.28f, 0, 0, 0.55f, STONE);      // corbels
		if (style == 3) {
			box(x0, x1, 0.16f, top, D - 0.12f, D, rgb, PLAIN_STUFF, false); upright(x0 + 0.1f, x1 - 0.1f, 0.16f, top, D - 0.12f, -1, rgb, PLAIN_STUFF);
			for (float x : { x0, x1 - 0.1f }) { cheek(x, 0.16f, top, 0, D, -1, rgb, PLAIN_STUFF); cheek(x + 0.1f, 0.16f, top, 0, D, 1, rgb, PLAIN_STUFF); level(x, x + 0.1f, top, 0, D, 1, rgb, PLAIN_STUFF); }
		} else {
			const Stuff s = style == 0 ? BARS : style == 1 ? BOARDS : GLASS;
			const float z = D - 0.05f, l = x0 + 0.05f, r = x1 - 0.05f;
			for (float dir : { 1.f, -1.f }) { upright(l, r, 0.16f, top, z, dir, rgb, s); cheek(l, 0.16f, top, 0, z, dir, rgb, s); cheek(r, 0.16f, top, 0, z, dir, rgb, s); }
			const uint32_t rail = style == 2 ? ZINC : style == 1 ? 0x6b6f70 : rgb;
			box(l - 0.03f, r + 0.03f, top, top + 0.05f, z - 0.03f, z + 0.03f, rail, METAL);
			for (float x : { l, r }) { level(x - 0.03f, x + 0.03f, top + 0.05f, 0, z, 1, rail, METAL); cheek(x - 0.03f, top, top + 0.05f, 0, z, -1, rail, METAL); cheek(x + 0.03f, top, top + 0.05f, 0, z, 1, rail, METAL); }
		}
		if (deep > 0) { if (d.v() < 0.22) flowers(x0 + 0.1f, x1 - 0.1f, top - 0.2f, D, D + 0.18f, d.u()); return; }
		// What people keep there.
		if (d.v() < 0.3) { const float m = x0 + (x1 - x0) * (0.3f + 0.4f * float(d.w())); flowers(m - 0.45f, m + 0.45f, top - 0.16f, D, D + 0.2f, d.u()); }
		if (d.w() > 0.62) {
			const float x = x0 + 0.35f; const uint32_t c = d.u() < 0.4 ? 0xd8d5cc : 0x7a5a3a;
			bit(x, x + 0.5f, 0.82f, 0.87f, 0.45f, 0.95f, c); bit(x + 0.22f, x + 0.28f, 0.16f, 0.82f, 0.67f, 0.73f, STEEL, METAL, false);
			bit(x + 0.62f, x + 1.02f, 0.58f, 0.63f, 0.45f, 0.85f, c); bit(x + 0.98f, x + 1.02f, 0.63f, 1.0f, 0.45f, 0.85f, c);
		} else if (d.w() < 0.14) bit(x1 - 0.75f, x1 - 0.2f, 0.16f, 0.95f, 0.05f, 0.4f, 0x8f7a58, BOARDS);        // a cupboard
	}
	void cooler(float x, float y, float W) {
		if (!open(x, x + W, y, y + 0.5f, 0.75f, 0.75f)) return;
		o.boxes++;
		box(x, x + W, y, y + 0.5f, 0.06f, 0.4f, 0xd5d6d1, FAN);
		for (float q : { x + 0.08f, x + W - 0.13f }) bit(q, q + 0.05f, y - 0.05f, y, 0, 0.36f, STEEL, METAL);
	}
	void awning(uint32_t rgb, double r) {
		const float D = 1.05f + 0.3f * float(r), y1 = 2.62f, y0 = 2.22f;
		const float s = 1 / std::hypot(y1 - y0, D);
		for (float dir : { 1.f, -1.f }) quad({ { 0, y1, 0.04f }, { 3, y1, 0.04f }, { 3, y0, D }, { 0, y0, D } }, { 0, D * s * dir, (y1 - y0) * s * dir }, rgb, CLOTH, { { 0, 0 }, { 3, 0 }, { 3, 1 }, { 0, 1 } });
		for (float dir : { 1.f, -1.f }) quad({ { 0, y0, D }, { 3, y0, D }, { 3, y0 - 0.2f, D }, { 0, y0 - 0.2f, D } }, { 0, 0, dir }, rgb, CLOTH, { { 0, 1 }, { 3, 1 }, { 3, 1.2f }, { 0, 1.2f } });
	}

	// A balcony along the whole front, as they run through Paris.
	void gallery(float W) {
		o.balconies++;
		const float D = 0.8f, z = D - 0.05f, top = 1.08f;
		const uint32_t iron = 0x23272b;
		box(0, W, 0, 0.17f, 0, D, 0xcabfaa);
		for (float x = 0.5f; x < W - 0.2f; x += 1.5f) bit(x - 0.09f, x + 0.09f, -0.32f, 0, 0, 0.5f, 0xcabfaa);
		for (float dir : { 1.f, -1.f }) { upright(0.03f, W - 0.03f, 0.17f, top, z, dir, iron, BARS); cheek(0.03f, 0.17f, top, 0, z, dir, iron, BARS); cheek(W - 0.03f, 0.17f, top, 0, z, dir, iron, BARS); }
		box(0, W, top, top + 0.05f, z - 0.03f, z + 0.03f, iron, METAL);
		box(0, W, 0.62f, 0.65f, z - 0.015f, z + 0.015f, iron, METAL);
	}
	// Two leaves beside a window, or before it when somebody sleeps in.
	void shutters(const Window &v, uint32_t rgb, double d) {
		const float w = (v.x1 - v.x0) / 2;
		const auto leaf = [&](float a, float b, float z) { bit(a, b, v.y0, v.y1, z, z + 0.05f, rgb, SLATS, false); };
		if (d < 0.14) { leaf(v.x0, v.x0 + w - 0.01f, 0.09f); leaf(v.x0 + w + 0.01f, v.x1, 0.09f); return; }
		if (d < 0.24) leaf(v.x0, v.x0 + w, 0.09f); else leaf(v.x0 - w - 0.03f, v.x0 - 0.03f, 0.09f);
		leaf(v.x1 + 0.03f, v.x1 + w + 0.03f, 0.09f);
	}
	// On a line under the window.
	void washing(const Dice &d) {
		if (!open(0.3f, 2.7f, -0.7f, 0.4f, 0.5f, 0.5f)) return;
		static const uint32_t C[8] = { 0xe9e7de, 0xd9dfe6, 0xa63b3b, 0x49688c, 0xe9e7de, 0xd0b26a, 0x6d8f6a, 0x2f3340 };
		for (float x : { 0.3f, 2.66f }) bit(x, x + 0.04f, 0.5f, 0.54f, 0, 0.6f, STEEL, METAL);
		bit(0.3f, 2.7f, 0.515f, 0.525f, 0.5f, 0.51f, 0xd8d8d0, PLAIN_STUFF, false, false);
		float x = 0.42f;
		for (int i = 0; x < 2.3f && i < 6; i++) {
			const float w = 0.26f + 0.36f * float(std::fmod(d.u() * (7 + i * 5), 1.0)), h = 0.35f + 0.5f * float(std::fmod(d.v() * (5 + i * 7), 1.0));
			const uint32_t c = C[int(std::fmod(d.w() * (11 + i * 3), 1.0) * 8)];
			const bool was = tiny;
			tiny = true; for (float dir : { 1.f, -1.f }) upright(x, std::min(x + w, 2.6f), 0.52f - h, 0.52f, 0.505f, dir, c, PLAIN_STUFF); tiny = was;
			x += w + 0.06f;
		}
	}
	// Cloth from over the window down to the rail of the balcony.
	void sunshade(float x0, float x1, float D, uint32_t rgb, double d) {
		const float y1 = 2.62f, y0 = 1.45f + 0.5f * float(d), z = D + 0.12f, s = 1 / std::hypot(y1 - y0, z);
		for (float dir : { 1.f, -1.f }) quad({ { x0, y1, 0.05f }, { x1, y1, 0.05f }, { x1, y0, z }, { x0, y0, z } }, { 0, z * s * dir, (y1 - y0) * s * dir }, rgb, CLOTH, { { x0, 0 }, { x1, 0 }, { x1, 1 }, { x0, 1 } });
		for (float dir : { 1.f, -1.f }) quad({ { x0, y0, z }, { x1, y0, z }, { x1, y0 - 0.18f, z }, { x0, y0 - 0.18f, z } }, { 0, 0, dir }, rgb, CLOTH, { { x0, 1 }, { x1, 1 }, { x1, 1.2f }, { x0, 1.2f } });
	}

	// Iron stairs down the front, one bay wide, from the first floor up; a ladder that nobody ever lowers.
	void escape(float base, float storey, int column, int to, uint32_t rgb) {
		x_ = column * sx * 3; mirror = false; y_ = base + storey;
		if (!open(0.05f, 2.95f, 0, 3.f * (to - 1) - 0.5f, 0.9f, 0.9f)) return;
		o.escapes++;
		for (int y = 1; y < to; y++) {
			y_ = base + y * storey; mirror = y & 1;
			box(0.05f, 2.95f, -0.07f, 0, 0, 0.95f, rgb, METAL);
			for (float dir : { 1.f, -1.f }) { upright(0.05f, 2.95f, 0, 1.05f, 0.93f, dir, rgb, BARS); cheek(0.07f, 0, 1.05f, 0, 0.93f, dir, rgb, BARS); cheek(2.93f, 0, 1.05f, 0, 0.93f, dir, rgb, BARS); }
			box(0.03f, 2.97f, 1.05f, 1.1f, 0.9f, 0.96f, rgb, METAL);
			for (float x : { 0.1f, 2.8f }) bit(x, x + 0.08f, -0.55f, -0.07f, 0, 0.12f, rgb, METAL);
			if (y + 1 == to) continue;
			for (int k = 1; k < 11; k++) { const float x = 0.45f + 0.19f * k; bit(x, x + 0.21f, k * 0.27f, k * 0.27f + 0.03f, 0.42f, 0.86f, rgb, METAL); }
			for (float z : { 0.42f, 0.86f }) for (float dir : { 1.f, -1.f }) {
				quad({ { 0.45f, 0, z }, { 2.55f, 2.93f, z }, { 2.55f, 3.12f, z }, { 0.45f, 0.19f, z } }, { 0, 0, dir }, rgb, METAL, { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } });
				if (z > 0.5f) quad({ { 0.45f, 0.95f, z }, { 2.55f, 3.88f, z }, { 2.55f, 3.94f, z }, { 0.45f, 1.01f, z } }, { 0, 0, dir }, rgb, METAL, { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } });
			}
		}
		y_ = base + storey; mirror = false;
		for (float x : { 0.3f, 0.72f }) bit(x, x + 0.05f, -1.0f, 0.9f, 0.84f, 0.89f, rgb, METAL);
		for (int k = 0; k < 6; k++) bit(0.35f, 0.72f, -0.92f + k * 0.3f, -0.88f + k * 0.3f, 0.85f, 0.88f, rgb, METAL, false, false);
	}
	// A shed's gate: frame, slats, posts someone has already driven into, a lamp over it.
	void gate(uint32_t rgb, const Dice &d) {
		o.gates++;
		box(0.25f, 2.75f, 0.12f, 2.55f, 0, 0.05f, rgb, SLATS, false);
		for (float x : { 0.13f, 2.75f }) box(x, x + 0.12f, 0, 2.7f, 0, 0.14f, STEEL, METAL, false);
		box(0.13f, 2.87f, 2.55f, 2.82f, 0, 0.3f, 0x6f7376, SLATS);
		for (float x : { 0.02f, 2.84f }) { box(x, x + 0.14f, 0, 0.5f, 0.35f, 0.49f, 0xd6a31c); box(x, x + 0.14f, 0.5f, 0.75f, 0.35f, 0.49f, 0x1c1c1c); box(x, x + 0.14f, 0.75f, 1.0f, 0.35f, 0.49f, 0xd6a31c); }
		if (d.u() < 0.5) box(0.2f, 2.8f, -0.1f, 0.12f, 0, 0.9f, CONCRETE);
		box(1.35f, 1.65f, 2.95f, 3.03f, 0, 0.42f, 0xc9ccc4, METAL);
	}

	// Two slopes and a front: the gable over a window or a door.
	void gable(float x0, float x1, float y, float rise, float z, uint32_t rgb) {
		const float m = (x0 + x1) / 2, w = (x1 - x0) / 2, l = std::hypot(rise, w);
		quad({ { x0, y, z }, { x1, y, z }, { m, y + rise, z }, { m, y + rise, z } }, { 0, 0, 1 }, rgb, PLAIN_STUFF, { { x0, y }, { x1, y }, { m, y + rise }, { m, y + rise } });
		for (int s : { 0, 1 }) { const float e = s ? x1 : x0; quad({ { e, y, 0 }, { e, y, z }, { m, y + rise, z }, { m, y + rise, 0 } }, { (s ? rise : -rise) / l, w / l, 0 }, rgb, PLAIN_STUFF, { { 0, 0 }, { z, 0 }, { z, l }, { 0, l } }); }
	}
	void door(const Door &q) {
		tx = -q.nz; tz = q.nx; nx = q.nx; nz = q.nz; slope = 0; sx = sy = sz = std::max(0.5f, size); mirror = false;
		ax = q.x; ay = q.y; az = q.z; x_ = y_ = 0;
		const Dice d = dice(q.hash, 91, q.kind);
		const float W = q.wide / 2, H = q.kind == 3 ? 2.35f : q.kind == 1 ? 2.45f : 2.12f, F = 0.1f;
		const uint32_t PANE = 0x1f2b34;
		static const uint32_t LEAF[8] = { 0x5a3a26, 0x3f4a3c, 0x6f2f2a, 0x2f4258, 0x7a5a3a, 0x3b3f42, 0xd9d5ca, 0x55626a };
		const uint32_t leaf = q.kind == 2 ? 0x7d8588 : q.kind == 3 ? 0xb8b6ae : LEAF[int(d.u() * 8)], frame = q.kind == 4 ? 0x3b4046 : q.kind == 2 ? 0x5f6669 : d.v() < 0.5 ? STONE : 0xd9d5ca;
		// Around it: what is painted on the wall there must not look out from behind.
		for (float s : { -1.f, 1.f }) box(s < 0 ? -W - F : W, s < 0 ? -W : W + F, -0.3f, H + F, 0, 0.16f, frame, PLAIN_STUFF, false);
		box(-W, W, H, H + F, 0, 0.16f, frame, PLAIN_STUFF, true, false);
		if (q.kind == 3) upright(-W, W, 0, H, 0.06f, 1, leaf, SLATS);
		else {
			const int leaves = q.wide > 1.35f ? 2 : 1;
			const float w = 2 * W / leaves;
			for (int i = 0; i < leaves; i++) {
				const float a = -W + w * i + 0.015f, b = a + w - 0.03f, grip = leaves == 2 ? (i ? a + 0.09f : b - 0.09f) : b - 0.1f;
				if (q.kind == 4) {
					upright(a, b, 0, H, 0.05f, 1, frame, METAL); upright(a + 0.07f, b - 0.07f, 0.1f, H - 0.08f, 0.065f, 1, PANE, PLAIN_STUFF);
				} else {
					upright(a, b, 0, H, 0.05f, 1, leaf, PLAIN_STUFF);
					if (q.kind != 2) {
						const bool glazed = q.kind == 1 || d.w() < 0.55;
						bit(a + 0.13f, b - 0.13f, 0.18f, 0.85f, 0.05f, 0.075f, leaf);
						if (glazed) { bit(a + 0.1f, b - 0.1f, 1.02f, H - 0.12f, 0.05f, 0.07f, leaf); upright(a + 0.15f, b - 0.15f, 1.08f, H - 0.18f, 0.08f, 1, PANE, PLAIN_STUFF); }
						else bit(a + 0.13f, b - 0.13f, 1.05f, H - 0.16f, 0.05f, 0.075f, leaf);
					} else upright(a + 0.2f, b - 0.2f, 1.45f, 1.75f, 0.055f, 1, PANE, PLAIN_STUFF);
				}
				if (q.kind == 2) bit(grip - 0.1f, grip, 1.0f, 1.05f, 0.05f, 0.12f, 0xc9ccc4, METAL); else bit(grip - 0.02f, grip + 0.02f, 0.85f, q.kind == 0 ? 1.02f : 1.35f, 0.05f, 0.13f, q.kind == 4 ? 0xc9ccc4 : 0xb99a52, METAL);
			}
		}
		if (q.kind != 3) box(-W - F, W + F, -0.3f, 0.03f, 0, q.kind == 1 ? 0.75f : 0.32f, 0x9a968c, PLAIN_STUFF, false);
		if (q.kind == 1) {
			if (d.w() < 0.5) { box(-W - 0.35f, W + 0.35f, H + 0.18f, H + 0.32f, 0, 0.34f, frame); gable(-W - 0.35f, W + 0.35f, H + 0.32f, 0.42f, 0.34f, frame); }
			else { box(-W - 0.4f, W + 0.4f, H + 0.22f, H + 0.32f, 0, 1.05f, 0x6b6f70, METAL); for (float x : { -W - 0.3f, W + 0.24f }) bit(x, x + 0.06f, H + 0.02f, H + 0.22f, 0, 0.7f, STEEL, METAL); }
			for (float x : { -W - 0.42f, W + 0.26f }) bit(x, x + 0.16f, 1.75f, 2.05f, 0, 0.16f, 0xe8dcb8);
		} else if (q.kind == 0 && d.v() < 0.4) { box(-W - 0.2f, W + 0.2f, H + 0.2f, H + 0.27f, 0, 0.8f, d.w() < 0.5 ? ZINC : 0x6b5a48); }
		if (q.kind < 2) { bit(W + 0.2f, W + 0.34f, 1.2f, 1.48f, 0, 0.03f, 0xb9bcbc, METAL); }                 // bells
		if (q.kind == 0) bit(-0.09f, 0.09f, H + 0.13f, H + 0.19f, 0.1f, 0.2f, 0xe8dcb8);
		if (q.kind == 2) bit(-0.14f, 0.14f, H + 0.16f, H + 0.3f, 0, 0.14f, 0xd9d9c8);
	}

	void wall(const Front &q);
	static bool own_rail(int hash) { return hash % 5 < 2; }
	void bay(const Front &q, int pic, int cx, int cy, int cz, int per, int off, int style, uint32_t rgb, bool top);
	// Of the house at hand, by the habits of the country.
	struct Own { bool galleries = false, rails = false, small = false, shades = false, washing = false; uint32_t shutter = 0, shade = 0; } own_;
};

void Builder::wall(const Front &q) {
	const float dx = q.b[0] - q.a[0], dz = q.b[2] - q.a[2], w = std::hypot(dx, dz);
	if (w < 2 || q.V1 - q.V0 < 0.5f) return;
	const float fu = q.many_u ? std::max(1.f, std::round(q.many_u / size)) / q.many_u : 1 / size, fv = q.many_v ? std::max(1.f, std::round(q.many_v / size)) / q.many_v : 1 / size;
	const float bays = q.U * fu, storey = q.tall / (q.V1 - q.V0) / fv;
	ax = q.a[0]; ay = q.a[1]; az = q.a[2]; tx = dx / w; tz = dz / w; nx = q.n[0]; nz = q.n[1]; slope = (q.b[1] - q.a[1]) / w;
	sx = w / bays / 3; sy = storey / 3; sz = std::min(sx, sy);
	const float base = q.tall * (0.1f - q.V0) / (q.V1 - q.V0);
	const int from = int(std::ceil((q.V0 - 0.1f) * fv - 0.02f)), to = int(std::floor((q.V1 - 0.1f) * fv + 0.02f)), wide = int(std::floor(bays + 0.02f));
	const float along = (ax + dx / 2) * nx + (az + dz / 2) * nz;
	const int cz = int(q.hash) + 256 * int(std::floor(nx * 3 + 3.5f) + 7 * std::floor(nz * 3 + 3.5f) + 49 * (200 + std::floor(along / 1.7f + 0.37f)));
	const int h = int((uint32_t(q.hash) * 2654435761u) >> 29);
	const int pic = q.layer[h & 3], ground = q.raised || q.wall == 2 ? pic : q.shop ? q.layer[(h & 4) ? 5 : 6] : q.layer[4];

	// Which columns of an apartment house have balconies; every house is of one mind about their looks.
	const Dice own = dice(q.hash, 77, 5), mine = dice(q.hash, 78, cz);
	const bool stately = pic == STUCCO || pic == ASHLAR, old = pic == RES_OLD || pic == BRICK_YELLOW || stately;
	const double p = q.listed || pic == TIMBER || pic == CLAPBOARD ? 0 : q.home == 2 ? 0.85 : q.home == 1 ? 0.45 : 0;
	int per = 0, off = 0;
	if (pic == RES_BALCONY) per = 1;
	else if (to >= 3 && wide >= 2 && pic != CONC_PANEL && (pic < DARK_STRIP || pic == MODERN || pic == STUCCO) && mine.u() < (stately ? p * 0.35 : p)) { per = wide < 4 ? 2 : 2 + int(mine.v() * 2); off = int(mine.w() * per); }
	int style = old ? 0 : int(own.u() * 4);
	own_ = Own();
	if (const Fronts::Habits &h = f.habits; !q.raised && q.wall != 2 && pic != TIMBER) {
		const Dice a = dice(q.hash, 83, 5), b = dice(q.hash, 84, 5);
		const bool painted = old || pic == RES_PLAIN || pic == RES_SHUTTER || pic == BRICK_RED || pic == CLAPBOARD;
		own_.galleries = old && to >= 4 && a.u() < h.galleries;
		own_.rails = old && to >= 3 && (own_.galleries || a.v() < h.rails);
		own_.small = (old || pic == RES_PLAIN || pic == BRICK_RED) && to >= 3 && !own_.galleries && a.w() < h.balconettes;
		if (own_.galleries || own_.rails) per = 0;
		if (own_.small) { per = 1; off = 0; style = 0; }
		static const uint32_t LEAF[8] = { 0x35523f, 0x4a5f4a, 0x5a3d28, 0x6b4a30, 0x35523f, 0x6f7f74, 0x8a8f8a, 0x4a6478 }, CLOTH_[6] = { 0x2f6b46, 0x2f6b46, 0xb07a2c, 0x35608a, 0x8e322c, 0xb9a06a };
		if (painted && b.u() < h.shutters) own_.shutter = LEAF[int(b.v() * 8)];
		own_.shades = b.w() < h.sunshades; own_.shade = CLOTH_[int(a.v() * 6)];
		own_.washing = q.home && !q.listed && a.w() > 1 - h.washing;
	}
	static const uint32_t BOARD[5] = { 0x8b9a9c, 0xa8743c, 0xb9b4a6, 0x5f7f8a, 0x9c5a45 };
	const uint32_t rgb = style == 0 ? (old || own.v() < 0.6 ? 0x2c3034 : 0xb9bcbc) : style == 1 ? BOARD[int(own.v() * 5)] : style == 2 ? 0x9fb8bd : own.v() < 0.5 ? 0xcfc9bb : 0xb1aca2;

	for (int y = std::max(from, 0); y < to; y++) {
		const int now = y == 0 ? ground : pic;
		y_ = base + y * storey;
		// What runs along the whole wall.
		x_ = 0; mirror = false;
		const float W = w / sx;
		const auto band = [&](float y0, float y1, float d, uint32_t c) { box(0, W, y0, y1, 0, d, c); };
		if (now == RES_OLD) band(0, 0.2f, 0.1f, STONE);
		else if (now == DARK_STRIP) band(1.55f, 1.66f, 0.13f, 0x77736b);
		else if (now == CONC_RIBBON) band(0.84f, 0.95f, 0.16f, 0x8b8983);
		else if (now == OFFICE_METAL) { band(0.84f, 0.92f, 0.12f, ZINC); if (own.w() < 0.5) box(0, W, 2.52f, 2.58f, 0, 0.65f, 0xa9aeb1, SLATS); }
		else if (now == OFFICE_GLASS && own.w() < 0.5) band(0.02f, 0.1f, 0.3f, 0x757b80);
		else if (now == TIMBER) box(0, W, 2.78f, 3.02f, 0, 0.09f, 0x4a3222, BOARDS);
		else if (now == STUCCO) band(0, 0.1f, 0.13f, 0xd2cab8);
		else if (now == ASHLAR && y < 2) band(0, 0.16f, 0.12f, 0xc4b9a4);
		else if (now == GROUND_STONE) band(2.8f, 3.0f, 0.2f, 0xc4baa6);
		else if (now == GROUND_HOUSE) band(2.8f, 3.0f, 0.12f, STONE);
		else if (now == GROUND_SHOP_A || now == GROUND_SHOP_B) band(2.84f, 2.94f, 0.16f, 0x55534e);
		if (own_.galleries && y > 0 && (y == 2 || y + 1 == to)) {
			for (int x = 0, a = 0; x <= wide; x++) {        // as far as nothing is in the way
				x_ = x * sx * 3;
				if (x < wide && open(0.3f, 2.7f, -0.1f, 1.1f, 0.5f, 0.9f)) continue;
				if (x - a > 1) { x_ = a * sx * 3; gallery((x - a) * 3.f); }
				a = x + 1;
			}
			x_ = 0;
		}
		if (now == BRICK_RED && y + 1 == to || now == BRICK_YELLOW && y == 1) band(y + 1 == to ? 2.72f : 0.02f, y + 1 == to ? 2.92f : 0.2f, 0.12f, STONE);
		for (int x = 0; x < wide; x++) {
			x_ = x * sx * 3;
			bay(q, now, x, y, cz, y == 0 && !q.raised ? 0 : per, off, style, rgb, y + 1 == to);
		}
	}
	const Dice iron = dice(q.hash, 79, cz);
	if ((!q.shop || f.habits.escapes > 1) && !q.raised && q.many_v && per == 0 && to >= 3 && wide >= 3 && (pic == BRICK_RED || pic == DARK_LOFT || pic == RES_PLAIN || pic == CONC_PANEL || pic == DARK_STRIP) && iron.u() < (q.home ? 0.18 : 0.45) * f.habits.escapes && (f.habits.escapes <= 1 || to < 9))
		escape(base, storey, 1 + int(iron.v() * (wide - 2)), to, iron.w() < 0.5 ? 0x33302e : 0x5a3a2c);
	mirror = false; y_ = 0; x_ = 0;
	const float W = w / sx, H = q.tall / sy;
	// A cornice under the eaves of old houses.
	if (stately && q.many_v && to >= 2) {
		const uint32_t c = 0xd2cab8;
		box(0, W, H - 1.0f, H - 0.9f, 0, 0.1f, c); box(0, W, H - 0.52f, H - 0.38f, 0, 0.42f, c); box(0, W, H - 0.38f, H - 0.24f, 0, 0.55f, c);
		if (W < 80) for (float x = 0.1f; x + 0.2f < W; x += 0.45f) bit(x, x + 0.2f, H - 0.72f, H - 0.52f, 0, 0.32f, c);
		// Pilasters at the ends of a wide front.
		if (pic == STUCCO && wide >= 3) for (float m : { 0.24f, W - 0.24f }) {
			const float lo = base / sy + 3 * std::max(from, 1);
			if (H - 1 - lo < 2) break;
			box(m - 0.2f, m + 0.2f, lo, H - 1.0f, 0, 0.1f, c, PLAIN_STUFF, false); bit(m - 0.24f, m + 0.24f, H - 1.3f, H - 1.0f, 0, 0.17f, c); bit(m - 0.24f, m + 0.24f, lo, lo + 0.25f, 0, 0.16f, c);
		}
	} else if (old && q.many_v && to >= 2) { box(0, W, H - 0.62f, H - 0.5f, 0, 0.16f, STONE); box(0, W, H - 0.5f, H - 0.36f, 0, 0.32f, STONE); }
	// Piers between the big windows, and the bars of glass fronts.
	const float lift = base / sy + std::max(from, pic == DARK_LOFT || q.raised ? 0 : 1) * 3;
	if (H - lift > 2 && to > 0) {
		if (pic == DARK_LOFT || (pic == BRICK_RED && !q.home && to >= 2)) for (int x = 0; x <= wide; x++) { const float m = std::clamp(x * 3.f, 0.2f, W - 0.2f); box(m - 0.2f, m + 0.2f, lift, H - 0.2f, 0, 0.14f, 0x6d4436, PLAIN_STUFF, false); }
		else if (pic == OFFICE_GLASS) for (int x = 0; x <= wide * 3; x += own.w() < 0.5 ? 3 : 1) { const float m = std::clamp(float(x), 0.03f, W - 0.03f); box(m - 0.03f, m + 0.03f, lift, H - 0.15f, 0, 0.12f, 0x757b80, METAL, false); }
	}
	// Sheds: a plinth of concrete, steel columns, a gutter.
	if (q.wall == 2 && !q.raised && H > 2.5f) {
		box(0, W, 0, 0.45f, 0, 0.09f, CONCRETE);
		for (int x = 0; x <= wide; x += 2) { const float m = std::clamp(x * 3.f, 0.1f, W - 0.1f); box(m - 0.09f, m + 0.09f, 0.45f, H - 0.15f, 0, 0.12f, 0x6d7376, METAL, false); }
		box(0, W, H - 0.2f, H - 0.04f, 0, 0.2f, ZINC, METAL);
	}
	// Rain pipes, where two bays meet.
	if (q.many_v && w > 6 && q.wall < 2 && pic != CONC_RIBBON && pic != RES_BALCONY && to >= 2) for (int x = wide > 7 ? 1 : 0; x <= wide; x += 7) {
		const float m = std::clamp(x * 3.f, 0.12f, W - 0.12f);
		bit(m - 0.055f, m + 0.055f, 0, H - 0.4f, 0.03f, 0.14f, ZINC, METAL, false);
	}
}

void Builder::bay(const Front &q, int pic, int cx, int cy, int cz, int per, int off, int style, uint32_t rgb, bool top) {
	const Dice r = dice(cx, cy, cz), s = dice(cx + 13 * 131, cy + 13 * 17, cz);
	const bool shop = cy == 0 && q.shop;
	if (q.wall == 2) {
		mirror = false;
		static const uint32_t DOOR[5] = { 0x5d7f95, 0x8a8f8d, 0x9a4a33, 0x4f6a52, 0xb59a52 };
		if (cy == 0 && !q.raised && s.u() < 0.24 && open(0, 3, 0.2f, 2.4f, 0.9f, 1.8f)) gate(DOOR[int(s.v() * 5)], r);
		else if (s.w() < 0.12) bit(1.0f, 2.0f, 1.9f, 2.5f, 0, 0.12f, 0x9aa0a2, SLATS);
		return;
	}
	const int n = (r.u() >= 0.5) + 2 * (r.v() >= 0.5);
	mirror = r.w() < 0.5 && !shop;
	const bool old = pic == RES_OLD || pic == BRICK_YELLOW || pic == STUCCO || pic == ASHLAR;
	Window w[2];
	const int k = windows(pic, n, w);
	bool out = per > 0 && cx % per == off % per && !(old && top && !own_.small), below = false;
	if (pic == RES_BALCONY && cy == 0) out = false;
	const float x0 = pic == RES_BALCONY ? 0.08f : 0.3f, x1 = 3 - x0;
	if (out) {
		if (own_.small ? open(0.55f, 2.45f, -0.2f, 1.2f, 0.7f, 0.9f) : open(x0, x1, -0.2f, 1.2f, 0.9f, 1.8f)) {
			if (own_.small) balcony(0.55f, 2.45f, style, rgb, s, old, 0.6f); else balcony(x0, x1, style, rgb, s, old);
			below = true;
			if (own_.shades && s.w() < 0.5) sunshade(own_.small ? 0.6f : x0 + 0.05f, own_.small ? 2.4f : x1 - 0.05f, own_.small ? 0.6f : old ? 1.0f : 1.25f, own_.shade, r.u());
			// The lower half of the door that the painted window becomes.
			if (pic != RES_BALCONY) { bit(w[0].x0, w[0].x1, 0.16f, w[0].y0, 0, 0.03f, WHITE); bit((w[0].x0 + w[0].x1) / 2 - 0.02f, (w[0].x0 + w[0].x1) / 2 + 0.02f, 0.2f, w[0].y0, 0, 0.05f, 0xbdb9ae, PLAIN_STUFF, false); }
		} else if (pic == RES_BALCONY) {       // no room: a rail across the door
			for (float dir : { 1.f, -1.f }) upright(1.5f, 2.6f, 0.2f, 1.1f, 0.12f, dir, 0x2c3034, BARS);
			box(1.5f, 2.6f, 1.1f, 1.15f, 0, 0.14f, 0x2c3034, METAL);
		}
	}
	if (k == 1 && cy > 0 && pic != RES_BALCONY && pic != MODERN) {
		if (own_.shutter) shutters(w[0], own_.shutter, r.u());
		if (own_.rails && !(own_.galleries && (cy == 2 || top))) {
			const float y = std::max(w[0].y0, 0.3f);
			for (float dir : { 1.f, -1.f }) upright(w[0].x0 - 0.02f, w[0].x1 + 0.02f, y, y + 0.62f, 0.2f, dir, 0x23272b, BARS);
			bit(w[0].x0 - 0.04f, w[0].x1 + 0.04f, y + 0.62f, y + 0.66f, 0, 0.22f, 0x23272b, METAL);
		}
		if (own_.washing && !below && s.v() < 0.4) washing(s);
	}
	for (int i = 0; i < k; i++) {
		const Window &v = w[i];
		if (pic == MODERN) break;
		if (below && pic != RES_BALCONY) continue;
		const uint32_t c = old || pic == BRICK_RED ? STONE : pic == DARK_LOFT ? 0x55595c : pic == CONC_PANEL ? 0x8f8b82 : 0xc9c5ba;
		bit(v.x0 - 0.08f, v.x1 + 0.08f, v.y0 - 0.08f, v.y0, 0, old ? 0.22f : 0.17f, c);
		if (q.home && i == 0 && s.u() < 0.1 && pic != RES_BALCONY) flowers(v.x0 + 0.05f, v.x1 - 0.05f, v.y0, 0.02f, 0.19f, s.v());
	}
	if (pic == RES_OLD) { bit(0.62f, 2.38f, 2.66f, 2.82f, 0, 0.24f, STONE); bit(0.72f, 0.88f, 0.55f, 2.66f, 0, 0.08f, STONE, PLAIN_STUFF, false); bit(2.12f, 2.28f, 0.55f, 2.66f, 0, 0.08f, STONE, PLAIN_STUFF, false); }
	else if (pic == STUCCO) {
		bit(0.56f, 2.44f, 2.52f, 2.62f, 0, 0.26f, 0xd9d3c4);
		if (n == 0 || n == 3) gable(0.56f, 2.44f, 2.62f, 0.27f, 0.2f, 0xd2cab8);
		for (float x : { 0.74f, 2.1f }) bit(x, x + 0.16f, 0.42f, 2.52f, 0, 0.07f, 0xd9d3c4, PLAIN_STUFF, false);
	} else if (pic == ASHLAR) { bit(0.78f, 2.22f, 2.44f, 2.6f, 0, 0.12f, 0xc4b9a4); bit(1.36f, 1.64f, 2.32f, 2.76f, 0, 0.18f, 0xcabfaa); }
	else if (pic == CLAPBOARD) { bit(0.8f, 2.2f, 2.4f, 2.5f, 0, 0.14f, 0xdfd9ca); }
	else if (pic == MODERN && cy > 0 && !below) {
		for (float dir : { 1.f, -1.f }) upright(w[0].x0 - 0.05f, w[0].x1 + 0.05f, 0.14f, 1.02f, 0.1f, dir, own_rail(q.hash) ? 0x9fb8bd : 0x3b4046, own_rail(q.hash) ? GLASS : BARS);
		bit(w[0].x0 - 0.05f, w[0].x1 + 0.05f, 1.02f, 1.07f, 0.07f, 0.13f, 0x3b4046, METAL);
	} else if (pic == GROUND_STONE) { if (n < 2) bit(n ? 0.7f : 0.45f, n ? 2.3f : 2.55f, -0.1f, 0.12f, 0, 0.38f, 0x9a968c, PLAIN_STUFF, false); }
	else if (pic == BRICK_RED) bit(0.8f, 2.2f, 2.3f, 2.5f, 0, 0.08f, STONE);
	else if (pic == DARK_LOFT) bit(0.4f, 2.6f, 2.55f, 2.75f, 0, 0.12f, 0x55595c);
	else if (pic == RES_SHUTTER && n != 2 && !own_.shutter) for (float x : { 0.48f, 2.02f }) bit(x, x + 0.5f, 0.8f, 2.35f, 0.01f, 0.07f, n == 1 ? 0x5c4630 : 0x3f5a44, SLATS);
	else if (pic == GROUND_HOUSE) {
		if (n == 0) { box(0.65f, 2.35f, 2.52f, 2.62f, 0, 0.85f, q.hash & 1 ? ZINC : 0x6b5a48); bit(0.75f, 2.25f, -0.1f, 0.14f, 0, 0.4f, 0x8f8b84, PLAIN_STUFF, false); }
		else if (n > 1) bit(0.82f, 2.18f, 0.87f, 0.95f, 0, 0.17f, STONE);
	} else if (pic == GROUND_SHOP_A || pic == GROUND_SHOP_B) {
		static const uint32_t A[2][4] = { { 0x8e322c, 0x35608a, 0x3f6846, 0xa27c2e }, { 0x3a3d42, 0x8d867a, 0x7a4a36, 0x3c6670 } };
		if (s.u() < 0.42 && !signed_here() && open(0, 3, 2.0f, 2.6f, 0.9f, 1.4f)) awning(A[pic == GROUND_SHOP_B][n], s.v());
		else if (s.u() > 0.6) box(0.12f, 2.88f, 2.5f, 2.74f, 0, 0.2f, 0x74797b, SLATS);       // the box of a roller shutter
	}
	// The painted air conditioner of plain houses, and others under the windows here and there.
	if (pic == RES_PLAIN && n == 3 && !below && !(per && (cx % per + 1) % per == off % per && per < 3)) cooler(2.22f, 0.48f, 0.66f);
	else if (!below && !q.listed && pic != STUCCO && pic != ASHLAR && pic != TIMBER && cy > 0 && k > 0 && w[0].y0 >= 0.7f && s.w() < (q.home == 2 ? 0.1 : q.home ? 0.06 : 0.04) * f.habits.coolers) cooler((w[0].x0 + w[0].x1) / 2 - 0.36f, 0.12f, 0.72f);
	// Meters, and the pipe up to whoever pays.
	if (cy == 0 && !shop && !q.raised && s.v() < 0.09) { bit(0.12f, 0.5f, 0.9f, 1.5f, 0, 0.16f, 0x8d918c, METAL); bit(0.28f, 0.33f, 1.5f, 3.6f, 0, 0.05f, 0x6b6f70, METAL, false); }
	mirror = false;
}

} // namespace

void Fronts::block(float x, float z, float lo, float hi) {
	auto [it, fresh] = solid.try_emplace(key(x, z), lo, hi);
	if (!fresh) { it->second.first = std::min(it->second.first, lo); it->second.second = std::max(it->second.second, hi); }
}
bool Fronts::free(float x, float z, float lo, float hi) const {
	const auto it = solid.find(key(x, z));
	return it == solid.end() || it->second.first > hi || it->second.second < lo;
}

void build_fronts(const Fronts &f, const std::vector<float> &signs, float size, FrontMesh &out, FrontMesh &small) {
	Builder b{ f, signs, out, small, size };
	for (const Front &q : f.list) b.wall(q);
	for (const Door &q : f.doors) b.door(q);
}

} // namespace osmcore
