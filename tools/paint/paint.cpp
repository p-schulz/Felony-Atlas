// Paints the surfaces of the Godot game: colour in RGB (sRGB), height in A. Every layer repeats
// seamlessly. Run by tools/paint-textures.py, which packs the layers and writes the table.
//   paint <out dir>   writes <layer>.raw (RGBA8) and prints "name size r g b" (linear mean)
// Heights: 0 deep .. 1 proud. On facades the height also says what a pixel is, for the shader:
// below 0.12 glass, 0.45 to 0.75 wall (takes the tint of the building), the rest trim.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <functional>
#include <string>
#include <thread>
#include <vector>

struct V3 { float r = 0, g = 0, b = 0; };
static V3 operator*(V3 a, float k) { return { a.r * k, a.g * k, a.b * k }; }
static V3 operator+(V3 a, V3 b) { return { a.r + b.r, a.g + b.g, a.b + b.b }; }
static float clampf(float v, float a, float b) { return v < a ? a : v > b ? b : v; }
static float mix(float a, float b, float t) { return a + (b - a) * t; }
static V3 mix(V3 a, V3 b, float t) { return { mix(a.r, b.r, t), mix(a.g, b.g, t), mix(a.b, b.b, t) }; }
static float step(float a, float b, float x) { const float t = clampf((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }
static V3 hex(int c) { return { ((c >> 16) & 255) / 255.f, ((c >> 8) & 255) / 255.f, (c & 255) / 255.f }; }
static float hash(int x, int y, int s) {
	uint32_t h = uint32_t(x) * 374761393u + uint32_t(y) * 668265263u + uint32_t(s) * 2246822519u;
	h = (h ^ (h >> 13)) * 1274126177u; h ^= h >> 16; h *= 2654435761u;
	return float(h >> 8) / 16777216.f;
}
static int wrap(int i, int n) { i %= n; return i < 0 ? i + n : i; }

// Positions are 0..1 over the tile; G: cells per tile, so that everything repeats.
static float noise(float x, float y, int G, int s) {
	x *= G; y *= G;
	const int i = int(std::floor(x)), j = int(std::floor(y));
	float u = x - i, v = y - j; u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v);
	const int a = wrap(i, G), b = wrap(i + 1, G), c = wrap(j, G), d = wrap(j + 1, G);
	return mix(mix(hash(a, c, s), hash(b, c, s), u), mix(hash(a, d, s), hash(b, d, s), u), v);
}
static float fbm(float x, float y, int G, int oct, int s) { float n = 0, w = 0.5f, t = 0; for (int k = 0; k < oct; k++, G *= 2, w *= 0.5f) { n += noise(x, y, G, s + k) * w; t += w; } return n / t; }
struct Cell { float f1 = 9, f2 = 9, id = 0, e = 0, dx = 0, dy = 0; };       // e: distance to the border
static Cell cells(float x, float y, int Gx, int Gy, int s, float jitter = 1) {
	Cell c; x *= Gx; y *= Gy; float qx = 0, qy = 0;
	const int i = int(std::floor(x)), j = int(std::floor(y));
	for (int b = -1; b <= 1; b++) for (int a = -1; a <= 1; a++) {
		const int p = wrap(i + a, Gx), q = wrap(j + b, Gy);
		const float dx = i + a + 0.5f + (hash(p, q, s) - 0.5f) * jitter - x, dy = j + b + 0.5f + (hash(p, q, s + 1) - 0.5f) * jitter - y, d = std::sqrt(dx * dx + dy * dy);
		if (d < c.f1) { c.f2 = c.f1; qx = c.dx; qy = c.dy; c.f1 = d; c.dx = dx; c.dy = dy; c.id = hash(p, q, s + 2); } else if (d < c.f2) { c.f2 = d; qx = dx; qy = dy; }
	}
	c.e = (c.f2 * c.f2 - c.f1 * c.f1) / (2 * std::max(0.05f, std::hypot(qx - c.dx, qy - c.dy)));
	return c;
}
// Spots of random size, strength falling to the edge: 0..1. share: how many cells have one.
static float spots(float x, float y, int G, float share, int s) {
	float m = 0; x *= G; y *= G;
	const int i = int(std::floor(x)), j = int(std::floor(y));
	for (int b = -1; b <= 1; b++) for (int a = -1; a <= 1; a++) {
		const int p = wrap(i + a, G), q = wrap(j + b, G);
		if (hash(p, q, s) > share) continue;
		const float dx = i + a + hash(p, q, s + 1) - x, dy = j + b + hash(p, q, s + 2) - y, r = 0.25f + 0.6f * hash(p, q, s + 3);
		m = std::max(m, 1 - std::sqrt(dx * dx + dy * dy) / r);
	}
	return clampf(m, 0, 1);
}

// Small flat dots (chewing gum), about r of a cell wide.
static float dots(float x, float y, int G, float share, float r, int s) { const Cell c = cells(x, y, G, G, s, 0.8f); return hash(int(c.id * 9999), 1, s) < share ? step(r * (0.6f + c.id * 0.6f), r * (0.4f + c.id * 0.5f), c.f1) : 0; }

struct Px { V3 c; float h = 0.5f; };
using Fn = std::function<Px(float, float)>;
struct Layer { std::string name; int size; float tile; Fn at; };       // tile: metres; at takes metres
static std::vector<Layer> layers;
static void big(const std::string &n, float tile, Fn f) { layers.push_back({ n, 1024, tile, std::move(f) }); }
static void small(const std::string &n, float tile, Fn f) { layers.push_back({ n, 512, tile, std::move(f) }); }

// ---------- roads ----------
struct Asphalt { V3 base; float stone, wear, cracks, patches, tar, oil; int seed; };
static Px asphalt(float u, float v, float M, const Asphalt &a) {
	const int s = a.seed;
	const Cell g = cells(u, v, int(M * 34), int(M * 34), s);
	const float lo = fbm(u, v, 3, 5, s + 10), mid = fbm(u, v, 24, 3, s + 20);
	Px p;
	const float pebble = step(0.62f, 0.2f, g.f1) * (0.35f + 0.65f * g.id);
	p.c = a.base * (0.72f + 0.34f * lo + 0.16f * (mid - 0.5f)) + V3{ 1, 0.98f, 0.94f } * (a.stone * pebble * (g.id > 0.82f ? 1.5f : 0.6f));
	p.h = 0.48f + 0.34f * pebble + 0.24f * (mid - 0.5f) + 0.16f * (lo - 0.5f);
	// Polished by wheels, ravelled in places.
	const float worn = step(0.5f, 0.75f, fbm(u, v, 5, 3, s + 30)) * a.wear;
	p.c = p.c * (1 - 0.16f * worn) + a.base * (0.05f * worn); p.h -= worn * 0.18f * noise(u, v, int(M * 20), s + 31);
	if (a.patches > 0) for (int k = 0; k < 5; k++) {
		if (hash(k, 1, s) > a.patches) continue;
		const float cx = hash(k, 2, s), cy = hash(k, 3, s), w = 0.05f + 0.11f * hash(k, 4, s), l = 0.05f + 0.16f * hash(k, 5, s);
		float dx = std::fabs(u - cx), dy = std::fabs(v - cy); dx = std::min(dx, 1 - dx); dy = std::min(dy, 1 - dy);
		const float d = std::max(dx - w, dy - l) * M + 0.02f * (noise(u, v, 80, s + 40) - 0.5f);
		if (d < 0) { const float t = hash(k, 6, s) < 0.6f ? 0.78f : 1.14f; p.c = p.c * t; p.h += 0.1f; }
		if (std::fabs(d) < 0.035f) { p.c = mix(p.c, hex(0x17181b), 0.55f); p.h = 0.72f; }
	}
	// Cracks follow the borders of large, warped cells; crazing where the road gives way.
	const float wx = u + 0.03f * (fbm(u, v, 9, 3, s + 50) - 0.5f), wy = v + 0.03f * (fbm(u, v, 9, 3, s + 60) - 0.5f);
	if (a.cracks > 0) {
		const Cell c = cells(wx, wy, 5, 5, s + 70), f = cells(wx, wy, int(M * 5), int(M * 5), s + 80);
		const float where = step(0.62f - 0.3f * a.cracks, 0.72f - 0.3f * a.cracks, noise(u, v, 7, s + 90)), craze = step(0.8f - 0.14f * a.cracks, 0.86f - 0.14f * a.cracks, fbm(u, v, 6, 3, s + 95));
		const float k = std::max(where * step(0.011f, 0.003f, c.e), craze * step(0.05f, 0.015f, f.e));
		p.c = p.c * (1 - 0.58f * k); p.h -= 0.5f * k;
	}
	if (a.tar > 0) {
		const Cell c = cells(wx + 0.31f, wy + 0.17f, 3, 3, s + 100);
		const float k = step(0.012f, 0.008f, c.e) * step(0.5f, 0.55f, noise(u, v, 5, s + 110)) * a.tar;
		p.c = mix(p.c, hex(0x141518), 0.55f * k); p.h = mix(p.h, 0.8f, k);
	}
	const float oil = spots(u, v, 6, 0.25f * a.oil, s + 120) * (0.6f + 0.4f * mid);
	p.c = p.c * (1 - 0.26f * oil);
	p.c = p.c * (1 - 0.4f * dots(u, v, int(M * 5), 0.14f, 0.16f, s + 130));          // gum
	p.h = clampf(p.h, 0, 1);
	return p;
}

// ---------- paving ----------
// w x h m stones, n x m per tile; bond: 0 grid, 0.5 running, 2 herringbone.
struct Paving { V3 base; int nx, ny; float bond, joint, tone, moss, broken, stain; int seed; float hue = 0; };
static Px paving(float u, float v, float M, const Paving &a) {
	const int s = a.seed;
	const float jx = u + 0.0012f * (noise(u, v, 60, s) - 0.5f), jy = v + 0.0012f * (noise(u, v, 60, s + 1) - 0.5f);
	float ex, ey, w = 0, h = 0, fx = 0, fy = 0; int i, j;            // distance to the stone's edges in m
	if (a.bond == 2) {
		// Herringbone out of 1 x 2 stones on a square lattice of nx (a multiple of 4).
		const float X = jx * a.nx, Y = jy * a.nx; const int I = int(std::floor(X)), J = int(std::floor(Y)), k = wrap(I - J, 4);
		const float q = M / a.nx; fx = X - I; fy = Y - J;
		if (k < 2) { i = wrap(I - k, a.nx); j = wrap(J, a.nx); ex = std::min(fx + k, 2 - fx - k) * q; ey = std::min(fy, 1 - fy) * q; }
		else { i = wrap(I, a.nx) + 97; j = wrap(J - (3 - k), a.nx); ex = std::min(fx, 1 - fx) * q; ey = std::min(fy + (3 - k), 2 - fy - (3 - k)) * q; }
	} else {
		w = M / a.nx; h = M / a.ny;
		const float Y = jy * a.ny; const int J = int(std::floor(Y));
		const float X = jx * a.nx + (wrap(J, 2) ? a.bond : 0); const int I = int(std::floor(X));
		i = wrap(I, a.nx); j = wrap(J, a.ny); fx = X - I; fy = Y - J; ex = std::min(fx, 1 - fx) * w; ey = std::min(fy, 1 - fy) * h;
	}
	const float id = hash(i, j, s + 5), id2 = hash(i, j, s + 6), lo = fbm(u, v, 3, 4, s + 10), gr = noise(u, v, int(M * 60), s + 11), gm = fbm(u, v, int(M * 6), 3, s + 12);
	float d = std::min(ex, ey);
	// A chipped corner.
	if (id2 < a.broken && std::min(w, h) > 0.2f) { const float cd = (hash(i, j, s + 8) < 0.5f ? fx : 1 - fx) * w + (hash(i, j, s + 9) < 0.5f ? fy : 1 - fy) * h - (0.06f + 0.12f * hash(i, j, s + 7)); d = std::min(d, cd + 0.03f * (gm - 0.5f)); }
	Px p;
	const float tone = 1 + a.tone * (id - 0.5f);
	p.c = a.base * (tone * (0.8f + 0.24f * lo + 0.14f * (gm - 0.5f) + 0.1f * (gr - 0.5f)));
	p.c.r *= 1 + a.hue * (id2 - 0.5f); p.c.b *= 1 - a.hue * (id2 - 0.5f);
	// Broken grain with pits where a pebble came out; some stones have sunk.
	const Cell pit = cells(u, v, int(M * 42), int(M * 42), s + 40);
	const float grit = noise(u, v, int(M * 110), s + 41), hole = pit.id < 0.3f ? step(0.34f, 0.12f, pit.f1) : 0, stone = pit.id > 0.8f ? step(0.36f, 0.16f, pit.f1) : 0;
	p.h = 0.70f + 0.20f * (id2 - 0.5f) + 0.07f * (gr - 0.5f) + 0.09f * (grit - 0.5f) + 0.12f * (gm - 0.5f) - 0.13f * hole + 0.05f * stone;
	p.c = p.c * (1 - 0.20f * hole + 0.10f * stone * (id + 0.4f) + 0.12f * (grit - 0.5f));
	// Every stone lies a little askew, the large ones too.
	p.h += 0.20f * ((id - 0.5f) * (a.bond == 2 ? 0.5f : fx - 0.5f) + (hash(i, j, s + 13) - 0.5f) * (a.bond == 2 ? 0.5f : fy - 0.5f));
	// Small ones are worn pale along their edges.
	if (a.bond == 2 || std::min(w, h) < 0.4f) {
		p.h += 0.10f * ((id - 0.5f) * (fx - 0.5f) + (hash(i, j, s + 13) - 0.5f) * (fy - 0.5f)) * 2;
		p.c = p.c * (1 + 0.11f * step(a.joint * 3.2f, a.joint * 1.4f, d) * (0.4f + 0.8f * gm));
	}
	const float bevel = step(0, a.joint * 1.6f, d - a.joint * 0.5f), joint = step(a.joint * 0.75f, a.joint * 0.35f, d);
	p.h *= mix(0.62f, 1, bevel);
	p.c = p.c * mix(0.80f, 1, bevel);
	const float green = a.moss * step(0.35f, 0.65f, fbm(u, v, 6, 3, s + 20));
	V3 jc = mix(a.base * 0.34f, hex(0x4c5a2a) * (0.7f + 0.6f * gr), green);
	p.c = mix(p.c, jc, joint); p.h = mix(p.h, 0.06f + 0.34f * green * gr, joint);
	// Weeds spread out of the joints.
	const float weed = green * step(0.35f, 0.8f, green + 0.25f * gr) * step(a.joint * 0.5f + 0.05f * a.moss, 0, d) * step(0.45f, 0.6f, noise(u, v, int(M * 14), s + 21));
	p.c = mix(p.c, mix(hex(0x3f5424), hex(0x7b8b43), gr), weed * 0.9f); p.h = mix(p.h, 0.6f + 0.4f * gr, weed * 0.7f);
	if (id > 1 - a.broken * 0.5f && std::min(w, h) > 0.35f) { const Cell c = cells(u + 0.01f * gm, v, int(M * 1.7f), int(M * 1.7f), s + 25); const float k = step(0.014f, 0.004f, c.e); p.c = p.c * (1 - 0.6f * k); p.h -= 0.35f * k; }
	const float st = spots(u, v, 5, 0.35f * a.stain, s + 30) * (0.5f + 0.5f * gm); p.c = p.c * (1 - 0.13f * st);
	p.c = p.c * (1 - 0.4f * dots(u, v, int(M * 5), 0.16f * a.stain, 0.16f, s + 31));
	p.h = clampf(p.h, 0, 1);
	return p;
}

// ---------- green and loose ----------
static Px gravel(float u, float v, float M, V3 base, float per_m, float tone, int s) {
	const Cell a = cells(u, v, int(M * per_m), int(M * per_m), s), b = cells(u, v, int(M * per_m * 2.3f), int(M * per_m * 2.3f), s + 9);
	const bool top = a.f1 < 0.42f; const float id = top ? a.id : b.id, r = top ? 1 - a.f1 / 0.5f : 0.55f * (1 - b.f1);
	Px p; p.h = clampf(0.25f + 0.7f * r, 0, 1);
	p.c = base * ((1 + tone * (id - 0.5f)) * (0.5f + 0.6f * p.h) * (0.85f + 0.3f * fbm(u, v, 4, 4, s + 20)));
	p.c.r *= 1 + 0.12f * (id - 0.5f);
	return p;
}
// Blades as streaks in many directions, clumps, flowers, bare earth.
static Px grass(float u, float v, float M, V3 dark, V3 light, float bare, float bloom, float leaves, int s) {
	float best = 0, tone = 0;
	for (int k = 0; k < 5; k++) {
		const float a = noise(u, v, 9, s + k) * 6.283f + k * 1.3f; const int G = int(M * (k < 2 ? 14 : 26));
		const Cell c = cells(u + 0.0f, v, G, G, s + 20 + k);
		// Direction inside the cell, from its id.
		const float t = c.id * 6.283f + a, w = noise(u + 0.004f * std::cos(t), v + 0.004f * std::sin(t), int(M * 40), s + 40 + k);
		const float b = (1 - c.f1) * (0.55f + 0.45f * w) * (0.6f + 0.4f * hash(int(c.id * 9999), k, s));
		if (b > best) { best = b; tone = c.id; }
	}
	const float clump = 0.5f + 0.75f * (fbm(u, v, 14, 3, s + 60) - 0.5f), fine = noise(u, v, int(M * 60), s + 61);
	Px p; p.h = clampf(0.15f + 0.8f * best * (0.7f + 0.6f * clump), 0, 1);
	p.c = mix(dark, light, clampf(0.15f + best * 0.7f + 0.35f * (tone - 0.5f) + 0.5f * (clump - 0.5f) + 0.25f * (fine - 0.5f), 0, 1));
	const float dry = step(0.58f, 0.75f, fbm(u, v, 7, 3, s + 62)); p.c = mix(p.c, hex(0x8d8648) * (0.5f + 0.7f * best), 0.18f * dry);
	const float e = step(0.66f - 0.25f * bare, 0.74f - 0.25f * bare, fbm(u, v, 6, 5, s + 63) + 0.1f * (best - 0.5f)) * (bare > 0);
	if (e > 0) { const Px g = gravel(u, v, M, hex(0x6d5a41), 22, 0.5f, s + 70); p.c = mix(p.c, g.c, e); p.h = mix(p.h, g.h * 0.4f, e); }
	if (bloom > 0) { const Cell f = cells(u, v, int(M * 9), int(M * 9), s + 80); if (f.id < bloom && f.f1 < 0.13f) { p.c = f.id < bloom * 0.55f ? hex(0xf1efe2) : hex(0xe6c93c); p.h = 1; } }
	if (leaves > 0) { const Cell f = cells(u, v, int(M * 11), int(M * 11), s + 90); if (f.id < leaves && f.f1 < 0.36f) { p.c = mix(hex(0x6b4a25), hex(0x9a7434), hash(int(f.id * 9999), 3, s)) * (0.7f + 0.8f * (0.36f - f.f1)); p.h = 0.75f; } }
	return p;
}
// A canopy: clumps of leaves lit from above.
static Px leaves(float u, float v, float M, V3 dark, V3 light, int s, bool needles) {
	float h = 0, id = 0;
	for (int k = 0; k < 4; k++) {
		const int G = int(M * (needles ? 9 : 5) * (1 + k * 0.6f)); const Cell c = cells(u + 0.013f * k, v, G, needles ? G / 3 : G, s + k * 7);
		const float t = c.id * 6.283f * 7, a = c.dx * std::cos(t) + c.dy * std::sin(t), b = c.dy * std::cos(t) - c.dx * std::sin(t);
		const float r = needles ? c.f1 : std::sqrt(a * a * 0.8f + b * b * 3.2f) + 0.25f * std::fabs(a * b), rib = needles ? 1 : 0.88f + 0.12f * step(0.0f, 0.06f, std::fabs(b));
		const float e = (1 - r * 1.15f) * (1 - 0.13f * k) * (0.7f + 0.5f * c.id) * rib;
		if (e > h) { h = e; id = c.id; }
	}
	const float clump = fbm(u, v, 4, 3, s + 50); h = clampf(h * (0.55f + 0.8f * clump), 0, 1);
	Px p; p.h = h; p.c = mix(dark, light, clampf(h * 0.9f + 0.4f * (id - 0.5f), 0, 1)) * (0.45f + 0.7f * h);
	return p;
}

// ---------- walls ----------
static Px plaster(float x, float y, V3 c, float rough, int s) { const float u = x / 6, v = y / 6; Px p; const float f = noise(u, v, 520, s), m = fbm(u, v, 24, 3, s + 1); p.c = c * (0.93f + 0.08f * (m - 0.5f) + 0.05f * (f - 0.5f) + 0.05f); p.h = 0.6f + rough * (0.09f * (f - 0.5f) + 0.05f * (m - 0.5f)); return p; }
static Px bricks(float x, float y, V3 c, V3 mortar, float tone, int s, float bw = 0.25f, float bh = 0.075f) {
	const float Y = y / bh; const int J = int(std::floor(Y)); const float X = x / bw + (wrap(J, 2) ? 0.5f : 0); const int I = int(std::floor(X));
	// The same bricks in every bay: neighbours are chosen freely.
	const int i = wrap(I, int(std::lround(3 / bw))), j = wrap(J, int(std::lround(3 / bh)));
	const float d = std::min(std::min(X - I, 1 - X + I) * bw, std::min(Y - J, 1 - Y + J) * bh) + 0.003f * (noise(x / 6, y / 6, 260, s) - 0.5f), id = hash(i, j, s + 1), g = noise(x / 6, y / 6, 520, s + 2);
	const float m = step(0.0075f, 0.0035f, d);
	Px p; p.c = c * (1 + tone * (id - 0.5f) + 0.14f * (g - 0.5f)); if (id > 0.93f) p.c = p.c * 0.62f; if (id < 0.06f) p.c = mix(p.c, V3{ 0.8f, 0.72f, 0.62f }, 0.25f);
	p.c = mix(p.c, mortar * (0.9f + 0.2f * g), m); p.h = mix(0.66f + 0.05f * (id - 0.5f) + 0.04f * (g - 0.5f), 0.5f, m);
	return p;
}
static Px concrete(float x, float y, V3 c, float boards, int s) {
	const float u = x / 6, v = y / 6, f = noise(u, v, 400, s), lo = fbm(u, v, 12, 4, s + 1); Px p; p.c = c * (0.9f + 0.2f * (lo - 0.5f) + 0.07f * (f - 0.5f)); p.h = 0.62f + 0.05f * (lo - 0.5f);
	if (boards > 0) { const float X = x / boards; const int I = int(std::floor(X)); const float d = std::min(X - I, 1 - X + I) * boards; p.c = p.c * (1 + 0.07f * (hash(wrap(I, int(std::lround(3 / boards))), 0, s) - 0.5f)); if (d < 0.006f) { p.c = p.c * 0.8f; p.h -= 0.08f; } }
	const float pore = spots(u, v, 120, 0.2f, s + 2); if (pore > 0.55f) { p.c = p.c * 0.75f; p.h -= 0.08f; }
	return p;
}
static float inside(float x, float y, float x0, float y0, float x1, float y1) { return std::min(std::min(x - x0, x1 - x), std::min(y - y0, y1 - y)); }
// A window with its frame, what hangs behind the glass, sill and dirt below. y counts upwards.
struct Win { float x0, y0, x1, y1, frame = 0.06f; int nx = 2, ny = 1; V3 col = { 0.86f, 0.85f, 0.82f }; float top = 0; bool sill = true; };
static void window(Px &p, float x, float y, const Win &w, int s) {
	const float d = inside(x, y, w.x0, w.y0, w.x1, w.y1);
	if (w.sill) {
		const float e = inside(x, y, w.x0 - 0.06f, w.y0 - 0.09f, w.x1 + 0.06f, w.y0);
		if (e > 0) { p.c = V3{ 0.68f, 0.66f, 0.62f } * (0.95f + 0.1f * noise(x / 6, y / 6, 300, 5)); p.h = 0.92f; }
		else if (x > w.x0 - 0.05f && x < w.x1 + 0.05f && y < w.y0 - 0.09f && y > w.y0 - 0.9f) p.c = p.c * (1 - 0.3f * (1 - (w.y0 - y) / 0.9f) * step(0.4f, 0.75f, noise(x / 6, 0.3f, 90, s + 3)));
	}
	if (d <= 0) return;
	// The reveal in shade, then frame, bars, glass.
	const float W = (w.x1 - w.x0 - 2 * w.frame) / w.nx, H = (w.y1 - w.y0 - 2 * w.frame) / w.ny;
	const float gx = (x - w.x0 - w.frame) / W, gy = (y - w.y0 - w.frame) / H; const int i = int(std::floor(gx)), j = int(std::floor(gy));
	const float g = std::min(std::min(gx - i, 1 - gx + i) * W, std::min(gy - j, 1 - gy + j) * H);
	if (d < w.frame || g < w.frame * 0.45f) { p.c = w.col * (d < 0.02f ? 0.45f : 0.92f); p.h = d < 0.02f ? 0.3f : 0.38f; return; }
	p.h = 0.04f;
	const float t = (y - w.y0) / (w.y1 - w.y0), q = (x - w.x0) / (w.x1 - w.x0);
	p.c = mix(hex(0x141c24), hex(0x2c3d4d), t) * (0.9f + 0.25f * std::fabs(q - 0.4f));
	const float kind = hash(s, 1, 77), fold = 0.85f + 0.15f * std::sin(x * 46 + 3 * noise(x / 6, y / 6, 30, s));
	if (kind < 0.28f) { const float c = 0.2f + 0.12f * hash(s, 2, 77); if (q < c || q > 1 - c) p.c = mix(hex(0x8f8877), hex(0x5e6a78), hash(s, 3, 77)) * fold * 0.8f; }             // curtains
	else if (kind < 0.5f) { if (t > 1 - 0.75f * hash(s, 4, 77)) p.c = hex(0x8b8a82) * (0.7f + 0.3f * step(0.2f, 0.6f, std::fabs(std::fmod(y * 18, 1.f) - 0.5f) * 2)); }     // blinds
	else if (kind < 0.62f) { if (t < 0.5f) p.c = hex(0xa3a097) * fold * 0.75f; }                                                                                             // half net
	else if (kind < 0.72f) { const float k = spots(q * 0.5f, t * 0.5f, 7, 0.5f, s) * step(0.55f, 0.1f, t); p.c = mix(p.c, hex(0x35502a), step(0.1f, 0.4f, k)); }                 // plants
}
static void rail(Px &p, float x, float y, float x0, float x1, float y0, float y1, V3 c, float bars) {
	const float d = inside(x, y, x0, y0, x1, y1); if (d < 0) return;
	const float b = std::fabs(std::fmod(x / bars + 100, 1.f) - 0.5f) * bars;
	if (d < 0.035f || b < 0.012f) { p.c = c; p.h = 0.95f; } else p.c = p.c * 0.78f;
}
static void ledge(Px &p, float y, float y0, float y1, V3 c, float h) { if (y > y0 && y < y1) { p.c = c * (0.85f + 0.2f * (y - y0) / (y1 - y0)); p.h = h; } else if (y > y0 - 0.12f && y <= y0) p.c = p.c * (0.72f + 2.3f * (y0 - y)); }

// Facades: 2 x 2 bays of 3 x 3 m that fit next to each other in any order. x, y inside the bay,
// y upwards; n: which of the four.
using Bay = std::function<Px(float x, float y, float X, float Y, int n)>;
static void facade(const std::string &name, Bay b) {
	big(name, 6, [b](float u, float v) { const float X = u * 6, Y = (1 - v) * 6; const int i = X >= 3, j = Y >= 3; return b(X - 3 * i, Y - 3 * j, X, Y, i + 2 * j); });
}

static void define() {
	// Roads, 11 m: A as laid, B worn.
	const V3 as = hex(0x7a7c80);
	big("road_a", 11, [=](float u, float v) { return asphalt(u, v, 11, { as, 0.16f, 0.3f, 0, 0, 0, 0.6f, 100 }); });
	big("road_b", 11, [=](float u, float v) { return asphalt(u, v, 11, { as, 0.13f, 0.9f, 0.4f, 0.4f, 0.7f, 1.2f, 200 }); });
	big("road_old_a", 11, [=](float u, float v) { return asphalt(u, v, 11, { as, 0.24f, 0.6f, 0.15f, 0, 0.3f, 0.5f, 300 }); });
	big("road_old_b", 11, [=](float u, float v) { return asphalt(u, v, 11, { as, 0.26f, 1.0f, 0.9f, 0.4f, 0.8f, 1.0f, 400 }); });
	big("road_yard_a", 11, [=](float u, float v) {          // concrete lanes with joints
		Px p = paving(u, v, 11, { as * 1.02f, 3, 2, 0, 0.022f, 0.12f, 0.1f, 0.15f, 1.2f, 500 }); const Px q = asphalt(u, v, 11, { as, 0.1f, 0.5f, 0.1f, 0, 0, 2.0f, 510 }); p.c = mix(p.c, q.c, 0.5f); p.h = p.h * 0.8f + q.h * 0.2f; return p; });
	big("road_yard_b", 11, [=](float u, float v) {
		Px p = paving(u, v, 11, { as * 0.95f, 3, 2, 0, 0.03f, 0.25f, 0.6f, 0.6f, 2.0f, 500 }); const Px q = asphalt(u, v, 11, { as, 0.2f, 1.0f, 0.9f, 0.8f, 0.8f, 2.5f, 520 }); const float k = step(0.45f, 0.55f, fbm(u, v, 4, 3, 530)); p.c = mix(p.c, q.c, 0.4f + 0.6f * k); p.h = mix(p.h, q.h, 0.2f + 0.7f * k); return p; });
	// Pavements and lots: a new and a worn one of the same stones, blended over the city.
	struct Q { const char *n; float M; Paving p; };
	const Q list[] = {
		{ "walk_slab", 6, { hex(0xa3a19c), 12, 12, 0.5f, 0.008f, 0.16f, 0.1f, 0.03f, 0.8f, 1000 } },
		{ "walk_granite", 6, { hex(0xb9ab90), 8, 16, 0.5f, 0.006f, 0.2f, 0, 0.02f, 0.6f, 1100, 0.08f } },
		{ "walk_block", 6, { hex(0x868b78), 36, 36, 2, 0.009f, 0.2f, 0.25f, 0.02f, 0.5f, 1200, 0.1f } },
		{ "walk_plate", 6, { hex(0x8a8985), 6, 6, 0, 0.012f, 0.14f, 0.15f, 0.08f, 1.2f, 1300 } },
		{ "lot_slab", 8, { hex(0x7f7d77), 4, 4, 0, 0.022f, 0.2f, 0.35f, 0.12f, 1.0f, 1400 } },
		{ "lot_brick", 8, { hex(0x8d877c), 24, 48, 0.5f, 0.010f, 0.26f, 0.4f, 0.03f, 0.6f, 1500, 0.16f } },
		{ "lot_concrete", 8, { hex(0x74756a), 3, 3, 0, 0.026f, 0.16f, 0.5f, 0.2f, 1.0f, 1600 } },
		{ "lot_school", 8, { hex(0x918c81), 16, 16, 0, 0.01f, 0.28f, 0.3f, 0.04f, 0.5f, 1700, 0.08f } },
		{ "lot_ashlar", 8, { hex(0x989286), 10, 20, 0.5f, 0.009f, 0.24f, 0.15f, 0.03f, 0.5f, 1800, 0.1f } },
		{ "lot_clinker", 8, { hex(0xa09480), 48, 48, 2, 0.009f, 0.24f, 0.05f, 0.02f, 0.8f, 1900, 0.2f } },
		{ "lot_cobble", 8, { hex(0x9c9083), 48, 48, 0.5f, 0.014f, 0.32f, 0.1f, 0.05f, 0.7f, 2000, 0.12f } },
	};
	for (const Q &q : list) {
		big(std::string(q.n) + "_a", q.M, [q](float u, float v) { return paving(u, v, q.M, q.p); });
		Paving w = q.p; w.moss = std::min(0.75f, q.p.moss + 0.22f); w.broken = std::min(0.8f, q.p.broken * 5 + 0.05f); w.stain = q.p.stain * 2 + 0.4f; w.tone *= 1.5f; w.joint *= 1.25f;
		big(std::string(q.n) + "_b", q.M, [q, w](float u, float v) { return paving(u, v, q.M, w); });
	}
	big("lot_yard_b", 8, [](float u, float v) { Px p = asphalt(u, v, 8, { hex(0x73726d), 0.2f, 1, 0.9f, 0.9f, 0.8f, 2.4f, 2100 }); return p; });
	big("lot_yard_a", 8, [](float u, float v) { Px p = asphalt(u, v, 8, { hex(0x77766f), 0.18f, 0.7f, 0.25f, 0.5f, 0.3f, 1.6f, 2110 }); return p; });
	// Green.
	big("grass_a", 6, [](float u, float v) { return grass(u, v, 6, hex(0x35501f), hex(0x86a552), 0, 0.05f, 0, 3000); });
	big("grass_b", 6, [](float u, float v) { return grass(u, v, 6, hex(0x3c4f22), hex(0x97a35a), 0.22f, 0.1f, 0.05f, 3100); });
	big("forest", 6, [](float u, float v) { return grass(u, v, 6, hex(0x2f3318), hex(0x67713a), 0.9f, 0, 0.75f, 3200); });
	big("field", 6, [](float u, float v) {
		const float f = std::fabs(std::fmod(u * 12 + 0.12f * noise(u, v, 20, 3301), 1.f) - 0.5f) * 2; Px p = gravel(u, v, 6, hex(0x86724a), 16, 0.6f, 3300); p.h = clampf(p.h * 0.4f + 0.6f * f, 0, 1); p.c = p.c * (0.65f + 0.5f * f);
		if (f > 0.6f && noise(u, v, 130, 3302) > 0.6f) { p.c = mix(p.c, hex(0x8d9a4a), 0.8f); p.h = 1; } return p; });
	// Flat roofs, 8 m: felt, gravel, membrane, slabs, stonecrop, sheet metal.
	big("roof_felt", 8, [](float u, float v) {
		const float Y = v * 8; const int J = int(std::floor(Y)); const float y = Y - J, seam = y + 0.012f * noise(u, v, 60, 4001), X = u * 2 + hash(J, 0, 4002); const float dx = std::fabs(X - std::round(X)) * 4;
		const float g = noise(u, v, 700, 4003), lo = fbm(u, v, 3, 5, 4004); Px p; p.c = hex(0x4e4e50) * (0.72f + 0.4f * lo + 0.3f * (g - 0.5f)) * (1 + 0.14f * (hash(J, int(std::floor(X)) & 1, 4005) - 0.5f)); p.h = 0.5f + 0.2f * (g - 0.5f) + 0.16f * step(0.12f, 0.1f, seam);
		if (seam < 0.12f && seam > 0.095f) { p.c = p.c * 0.45f; } if (dx < 0.03f) p.c = p.c * 0.6f;
		const float pond = step(0.55f, 0.75f, fbm(u, v, 4, 3, 4006)); p.c = mix(p.c, hex(0x67655c), 0.35f * pond);
		const float patch = spots(u + 0.02f * noise(u, v, 12, 4008), v + 0.02f * noise(u, v, 12, 4009), 5, 0.2f, 4007); if (patch > 0.35f) { p.c = p.c * 0.7f; p.h += 0.12f; } p.h = clampf(p.h, 0, 1); return p; });
	big("roof_gravel", 8, [](float u, float v) { Px p = gravel(u, v, 8, hex(0x8b867c), 24, 0.9f, 4100); const float moss = step(0.55f, 0.72f, fbm(u, v, 5, 4, 4110)); p.c = mix(p.c, hex(0x59603a) * (0.5f + p.h * 0.6f), 0.6f * moss); return p; });
	big("roof_membrane", 8, [](float u, float v) {
		const float X = u * 4; const float dx = std::fabs(X - std::round(X)) * 2, lo = fbm(u, v, 4, 5, 4200), run = fbm(u, v * 0.25f, 24, 3, 4201); Px p; p.c = hex(0xa9aaa5) * (0.78f + 0.34f * lo); p.h = 0.5f + 0.04f * (noise(u, v, 200, 4202) - 0.5f);
		if (dx < 0.05f) { p.h = 0.62f; p.c = p.c * 0.9f; } if (dx < 0.055f && dx > 0.045f) p.c = p.c * 0.6f;
		const float dirt = step(0.5f, 0.8f, fbm(u, v, 5, 4, 4203)); p.c = mix(p.c, hex(0x5d5b50), 0.55f * dirt * (0.5f + run)); return p; });
	big("roof_slabs", 8, [](float u, float v) { return paving(u, v, 8, { hex(0x8d8b84), 16, 16, 0, 0.012f, 0.3f, 0.55f, 0.08f, 1.0f, 4300 }); });
	big("roof_green", 8, [](float u, float v) { Px p = grass(u, v, 8, hex(0x3b4322), hex(0x8b8a4d), 0, 0.12f, 0, 4400); const float red = step(0.5f, 0.68f, fbm(u, v, 7, 4, 4410)); p.c = mix(p.c, hex(0x8a4a37) * (0.45f + 0.8f * p.h), 0.35f * red); return p; });
	big("roof_sheet", 8, [](float u, float v) {
		const float X = u * 16; const int I = int(std::floor(X)); const float dx = std::min(X - I, 1 - X + I) * 0.5f, lo = fbm(u, v, 4, 5, 4500), run = noise(u, v, 200, 4501) * noise(u, v * 0.1f, 90, 4502); Px p; p.c = hex(0x868c8e) * (0.8f + 0.26f * lo + 0.06f * (hash(I, 0, 4503) - 0.5f)); p.h = 0.4f + 0.55f * step(0.045f, 0.02f, dx);
		const float Y = v * 2 + (I & 1) * 0.5f; if (std::fabs(Y - std::round(Y)) < 0.004f) p.c = p.c * 0.55f; const float rust = step(0.42f, 0.7f, run + 0.4f * step(0.5f, 0.8f, fbm(u, v, 9, 3, 4504))); p.c = mix(p.c, hex(0x7a4a2c), 0.55f * rust); return p; });
	big("bridge", 6, [](float u, float v) { const float x = u * 6, y = (1 - v) * 6; Px p = concrete(x, y, hex(0x8c8983), 0.3f, 4600); const float run = step(0.55f, 0.85f, noise(u, 0.2f, 40, 4601) * (0.6f + 0.6f * noise(u, v, 6, 4602))); p.c = mix(p.c, hex(0x5b4a3b), 0.5f * run); return p; });

	// ---------- facades ----------
	const V3 white{ 0.88f, 0.87f, 0.84f }, stone = hex(0xb7ae9d), steel = hex(0x3b4046);
	facade("res_plain", [=](float x, float y, float X, float Y, int n) { Px p = plaster(X, Y, hex(0xcfc7b8), 1, 5000); window(p, x, y, { 0.95f, 0.85f, 2.05f, 2.3f, 0.06f, 2, 1, white }, 10 + n);
		if (n == 3) { const float d = inside(x, y, 2.25f, 0.55f, 2.8f, 0.95f); if (d > 0) { p.c = hex(0xc9cac6) * (std::fmod(y * 30, 1.f) < 0.35f && d > 0.05f ? 0.5f : 1); p.h = 0.97f; } } return p; });
	facade("res_old", [=](float x, float y, float X, float Y, int n) { Px p = plaster(X, Y, hex(0xd3c9b2), 0.7f, 5100); ledge(p, y, 0.0f, 0.2f, stone, 0.95f); const float d = inside(x, y, 0.72f, 0.42f, 2.28f, 2.74f); if (d > 0) { p.c = stone * (0.94f + 0.1f * noise(X / 6, Y / 6, 200, 5101)); p.h = 0.84f; } ledge(p, y, 2.66f, 2.82f, x > 0.6f && x < 2.4f ? stone * 1.05f : p.c, x > 0.6f && x < 2.4f ? 1.f : p.h); window(p, x, y, { 0.92f, 0.55f, 2.08f, 2.56f, 0.07f, 2, 3, white }, 20 + n); return p; });
	facade("res_shutter", [=](float x, float y, float X, float Y, int n) { Px p = plaster(X, Y, hex(0xddd8cc), 1.3f, 5200); const V3 g = n == 1 ? hex(0x5c4630) : hex(0x3f5a44); const bool shut = n == 2;
		window(p, x, y, { 1.0f, 0.8f, 2.0f, 2.35f, 0.06f, 2, 2, white }, 30 + n);
		for (int k = 0; k < 2; k++) { const float x0 = shut ? 1 + 0.5f * k : k ? 2.02f : 0.48f, d = inside(x, y, x0, 0.8f, x0 + 0.5f, 2.35f); if (d > 0) { const float l = std::fmod(y * 16, 1.f); p.c = g * (d < 0.05f ? 1.f : 0.62f + 0.5f * l); p.h = d < 0.05f ? 0.95f : 0.8f + 0.12f * l; } } return p; });
	facade("res_balcony", [=](float x, float y, float X, float Y, int n) { Px p = plaster(X, Y, hex(0xc4c0b8), 0.8f, 5300); ledge(p, y, 0, 0.16f, hex(0xa29e96), 0.97f); window(p, x, y, { 0.35f, 1.0f, 1.55f, 2.35f, 0.06f, 1, 1, white }, 40 + n); window(p, x, y, { 1.6f, 0.2f, 2.5f, 2.35f, 0.07f, 1, 1, white, 0, false }, 50 + n);
		return p; });      // the balcony itself: godot/core/src/view/fronts.cpp
	const V3 red = hex(0x8f4a36), mortar = hex(0x9c9387);
	facade("brick_red", [=](float x, float y, float X, float Y, int n) { Px p = bricks(X, Y, red, mortar, 0.42f, 5400); if (inside(x, y, 0.8f, 2.3f, 2.2f, 2.5f) > 0) { p.c = stone; p.h = 0.9f; } window(p, x, y, { 0.92f, 0.8f, 2.08f, 2.3f, 0.06f, 2, 2, white }, 60 + n); return p; });
	facade("brick_yellow", [=](float x, float y, float X, float Y, int n) { Px p = bricks(X, Y, hex(0xb0905c), hex(0xa59c8c), 0.34f, 5500); if (y < 0.225f) { const Px q = bricks(X, Y, red * 0.8f, mortar, 0.3f, 5510); p = q; p.h = 0.88f; }
		const float dx = x - 1.5f, dy = y - 1.75f; const bool arch = dy > 0 ? std::sqrt(dx * dx + dy * dy * 1.6f) < 0.72f : std::fabs(dx) < 0.72f && y > 0.7f; const float r = std::sqrt(dx * dx + dy * dy * 1.6f);
		if (!arch && dy > 0 && r < 0.95f) { p = bricks(Y, X, red * 0.85f, mortar, 0.3f, 5520); p.h = 0.88f; } Px q = p; window(q, x, y, { 0.78f, 0.7f, 2.22f, 2.52f, 0.07f, 2, 3, hex(0x3c4a3e) }, 70 + n); if (arch || y < 0.7f) p = q; if (arch && dy > 0 && r > 0.66f) { p.c = hex(0x3c4a3e); p.h = 0.38f; } return p; });
	facade("dark_strip", [=](float x, float y, float X, float Y, int n) { Px p = bricks(X, Y, hex(0x5f4034), hex(0x5a544d), 0.4f, 5600); ledge(p, y, 1.55f, 1.66f, hex(0x77736b), 0.92f); window(p, x, y, { 0.2f, 1.7f, 2.8f, 2.55f, 0.06f, 4, 1, steel, 0, false }, 80 + n); return p; });
	facade("dark_loft", [=](float x, float y, float X, float Y, int n) { Px p = bricks(X, Y, hex(0x6b3f31), hex(0x6a6157), 0.46f, 5700); if (x < 0.25f || x > 2.75f) { p.h = 0.74f; p.c = p.c * 1.06f; } if (inside(x, y, 0.4f, 2.55f, 2.6f, 2.75f) > 0) { p.c = hex(0x55595c); p.h = 0.88f; } window(p, x, y, { 0.45f, 0.55f, 2.55f, 2.55f, 0.05f, 5, 4, steel }, 90 + n); return p; });
	facade("conc_ribbon", [=](float x, float y, float X, float Y, int n) { Px p = concrete(X, Y, hex(0x95938d), 0.15f, 5800); ledge(p, y, 0.86f, 0.95f, hex(0x8b8983), 0.9f); window(p, x, y, { 0.f, 0.95f, 3.f, 2.25f, 0.045f, 3, 1, hex(0x4a4d50), 0, false }, 100 + n); return p; });
	facade("conc_panel", [=](float x, float y, float X, float Y, int n) { Px p = concrete(X, Y, hex(0xa29d92), 0, 5900); const float g = noise(X / 6, Y / 6, 300, 5901); p.c = p.c * (0.9f + 0.2f * g); p.h += 0.05f * (g - 0.5f); const float e = std::min(std::min(x, 3 - x), std::min(y, 3 - y)); if (e < 0.02f) { p.c = hex(0x3a3936); p.h = 0.3f; } window(p, x, y, { 0.4f, 0.9f, 1.55f, 2.25f, 0.06f, 2, 1, white }, 110 + n); window(p, x, y, { 1.95f, 0.9f, 2.6f, 2.25f, 0.06f, 1, 1, white }, 120 + n); return p; });
	facade("office_glass", [=](float x, float y, float X, float, int n) { Px p; p.c = hex(0x50565c); p.h = 0.42f; window(p, x, y, { 0, 0.75f, 3, 3, 0.03f, 3, 1, hex(0x596066), 0, false }, 130 + n); if (y < 0.75f) { const float d = std::min(y, 0.75f - y); p.c = hex(0x33424c) * (0.95f + 0.1f * noise(X / 6, 0, 60, 3)); p.h = d < 0.03f ? 0.4f : 0.3f; } if (std::fabs(x - std::round(x)) < 0.025f) { p.c = hex(0x757b80); p.h = 0.95f; } return p; });
	facade("office_stone", [=](float x, float y, float X, float Y, int n) { Px p = paving(X / 6, Y / 6, 6, { hex(0xb3aa9a), 8, 12, 0.5f, 0.006f, 0.1f, 0, 0, 0.1f, 6000 }); p.h = p.h < 0.5f ? 0.5f : 0.64f; window(p, x, y, { 0.35f, 0.35f, 1.35f, 2.7f, 0.05f, 1, 2, steel, 0, false }, 140 + n); window(p, x, y, { 1.65f, 0.35f, 2.65f, 2.7f, 0.05f, 1, 2, steel, 0, false }, 150 + n); return p; });
	facade("office_metal", [=](float x, float y, float X, float Y, int n) { Px p; const float g = fbm(X / 6, Y / 6, 10, 3, 6100); p.c = hex(0x9aa0a4) * (0.92f + 0.14f * g); p.h = 0.6f; const float gx = std::fmod(x, 1.5f), e = std::min(std::min(gx, 1.5f - gx), std::min(y, std::fabs(y - 0.9f))); if (e < 0.012f) { p.c = hex(0x2c2f32); p.h = 0.3f; } window(p, x, y, { 0, 0.92f, 3, 2.5f, 0.04f, 2, 1, steel, 0, false }, 160 + n); return p; });
	facade("shed_sheet", [=](float x, float y, float X, float Y, int n) { Px p; const float w = 0.5f + 0.5f * std::sin(X * 6.2832f / 0.2f), run = noise(X / 6, 0.1f, 80, 6200) * noise(X / 6, Y / 6, 12, 6201); p.c = hex(0x98968f) * (0.74f + 0.24f * w + 0.12f * (fbm(X / 6, Y / 6, 8, 3, 6202) - 0.5f)); p.h = 0.48f + 0.26f * w; p.c = mix(p.c, hex(0x7a4b2e), 0.7f * step(0.4f, 0.7f, run)); if (y < 0.03f) { p.c = p.c * 0.6f; } if (n != 2) window(p, x, y, { 0.1f, 2.2f, 2.9f, 2.75f, 0.05f, 4, 1, steel, 0, false }, 170 + n); return p; });
	facade("shed_panel", [=](float x, float y, float X, float Y, int n) { Px p; p.c = hex(0xa9adae) * (0.92f + 0.14f * fbm(X / 6, Y / 6, 8, 4, 6300)); p.h = 0.6f; const float g = std::fmod(y, 1.f); if (g < 0.02f) { p.c = p.c * 0.45f; p.h = 0.46f; } if (std::min(x, 3 - x) < 0.02f) { p.c = hex(0x6a7074); p.h = 0.78f; } if (n & 1) window(p, x, y, { 0.6f, 1.1f, 2.4f, 1.95f, 0.06f, 3, 1, steel, 0, false }, 180 + n); return p; });
	// Ground floors. 0 to 3: what stands in the bay.
	facade("ground_house", [=](float x, float y, float X, float Y, int n) {
		Px p = paving(X / 6, Y / 6, 6, { hex(0xaaa293), 8, 12, 0.5f, 0.02f, 0.1f, 0, 0, 0.3f, 6400 }); p.h = p.h < 0.5f ? 0.47f : 0.7f; ledge(p, y, 2.8f, 3.f, stone, 0.97f);
		if (n == 0) { if (inside(x, y, 0.8f, 0, 2.2f, 2.5f) > 0) { p.c = stone; p.h = 0.86f; } const float d = inside(x, y, 0.95f, 0.15f, 2.05f, 2.35f); if (d > 0) { const float q = inside(std::fmod(x - 0.95f, 0.55f), std::fmod(y, 0.75f), 0.09f, 0.1f, 0.46f, 0.65f); p.c = hex(0x4d3323) * (q > 0 ? 0.8f : 1.1f); p.h = q > 0 ? 0.24f : 0.36f; if (y > 1.95f && d > 0.06f) { p.c = hex(0x1c262e); p.h = 0.04f; } } if (y < 0.15f && x > 0.7f && x < 2.3f) { p.c = hex(0x8f8b84); p.h = 1; } }
		else if (n == 1) { const float d = inside(x, y, 0.35f, 0, 2.65f, 2.45f); if (d > 0) { const float g = std::fmod(y, 0.35f); p.c = hex(0x6d747a) * (g < 0.02f ? 0.45f : 0.95f); p.h = g < 0.02f ? 0.2f : 0.34f; if (d < 0.05f) { p.c = hex(0x3b4046); p.h = 0.4f; } } }
		else window(p, x, y, { 0.9f, 0.95f, 2.1f, 2.4f, 0.06f, 2, 1, white }, 190 + n);
		return p; });
	for (int k = 0; k < 2; k++) facade(k ? "ground_shop_b" : "ground_shop_a", [=](float x, float y, float X, float Y, int n) {
		static const int A[2][4] = { { 0x7b2f2a, 0x2f4f6b, 0x37543c, 0x8a6a2a }, { 0x2c2e31, 0x5c5a55, 0x44302a, 0x33505a } };
		Px p; const float g = noise(X / 6, Y / 6, 300, 6500); const V3 c = hex(A[k][n]); p.c = hex(k ? 0x8f8a80 : 0xa79f90) * (0.94f + 0.1f * g); p.h = 0.6f;
		if (y > 2.35f && y < 2.85f) { p.c = c * (0.95f + 0.1f * g); p.h = 0.95f; if (y < 2.4f || y > 2.8f) p.c = p.c * 0.7f; }
		else if (inside(x, y, 0.12f, 0.35f, 2.88f, 2.35f) > 0) {
			const bool door = n == 1 || n == 2; window(p, x, y, { 0.12f, 0.35f, door ? 1.8f : 2.88f, 2.35f, 0.05f, door ? 1 : 2, 1, c * 0.8f, 0, false }, 400 + n);
			// Goods in the window.
			if (p.h < 0.1f) { const int i = int(x / 0.22f), j = int((y - 0.4f) / 0.45f); const float q = std::fmod(y - 0.4f, 0.45f), t = hash(i, j, 6600 + n * 7 + k); p.c = hex(0x3a3530); if (j >= 0 && j < 3 && q < 0.1f + 0.24f * t && std::fmod(x, 0.22f) > 0.03f) { const float a = hash(i, j, 6700 + n); p.c = mix(mix(hex(0xb5552f), hex(0xd8c25a), a), mix(hex(0x3f7a8c), hex(0xd9d5cc), a), hash(i, j, 6800 + k)) * 0.8f; } if (q < 0.02f) p.c = hex(0x8d8474); }
			if (door && x > 1.8f) { p.c = c * 0.75f; p.h = 0.38f; if (inside(x, y, 1.98f, 0.5f, 2.74f, 2.22f) > 0) { p.c = hex(0x202b33); p.h = 0.05f; if (std::fabs(x - 2.05f) < 0.015f && std::fabs(y - 1.2f) < 0.2f) { p.c = hex(0xb9b6ae); p.h = 0.5f; } } }
		} else if (y < 0.35f) { p.c = c * 0.6f; p.h = 0.8f; if ((n == 1 || n == 2) && x > 1.8f && x < 2.88f) { p.c = c * 0.7f; p.h = 0.38f; } }
		return p; });

	// What the map says about old and new walls (building:material, building:architecture, start_date).
	// The beams of a timbered house, from post to post of every bay, with crossed ones below some windows.
	facade("timber", [=](float x, float y, float X, float Y, int n) {
		Px p = plaster(X, Y, hex(0xd9d1bf), 1.2f, 7000);
		const auto beam = [&](float d, float w, float along, int s) {        // d: from its middle
			const float e = w - std::fabs(d + 0.012f * (noise(X / 6, Y / 6, 60, s) - 0.5f)); if (e < 0) { if (e > -0.015f) { p.c = p.c * 0.62f; } return; }
			const float grain = noise(along / 6, d * 3 + s * 0.13f, 300, s + 1), crack = step(0.80f, 0.92f, noise(along / 6, d * 2 + s * 0.31f, 90, s + 2));
			p.c = hex(0x4a3222) * (0.72f + 0.5f * grain) * (1 - 0.45f * crack); p.h = 0.92f - 0.10f * crack + 0.04f * grain; };
		const float low = 0.82f, high = 2.36f;
		if (y < low && y > 0.2f) {                                            // what braces the field below the window
			const float t = (y - 0.2f) / (low - 0.2f);
			if (n == 1) { beam((x - 1.0f - t * 1.0f) * 0.55f, 0.055f, y, 7110); beam((x - 2.0f + t * 1.0f) * 0.55f, 0.055f, y, 7120); }
			else if (n == 3) { const float dx = (x - 1.5f) / 0.46f, dy = (t - 0.5f) / 0.46f; beam((std::fabs(dx) + std::fabs(dy) - 1) * 0.2f, 0.05f, x + y, 7130); }
		}
		if (n == 0) { const float t = (y - 0.2f) / 2.6f; if (x < 1) beam((x - 0.12f - t * 0.75f) * 0.95f, 0.075f, y, 7140); }
		if (n == 2) { const float t = (y - 0.2f) / 2.6f; if (x > 2) beam((x - 2.88f + t * 0.75f) * 0.95f, 0.075f, y, 7150); }
		for (float q : { 1.0f, 2.0f }) beam(x - q, 0.075f, Y, 7160 + int(q));
		if (x > 1 && x < 2) { beam(y - low, 0.065f, X, 7170); beam(y - high, 0.065f, X, 7180); }
		else if (n != 0 && n != 2) beam(y - 1.55f, 0.06f, X, 7190);
		beam(std::min(x, 3 - x), 0.09f, Y, 7200 + n); beam(y - 0.1f, 0.10f, X, 7210); beam(y - 2.9f, 0.10f, X, 7220);
		window(p, x, y, { 1.08f, 0.89f, 1.92f, 2.29f, 0.055f, 2, 3, white, 0, false }, 210 + n); return p; });
	// Cut stone: every block with its own tone, a framed window under a keystone.
	facade("ashlar", [=](float x, float y, float X, float Y, int n) {
		Px p = paving(X / 6, Y / 6, 6, { hex(0xb9ad97), 8, 15, 0.5f, 0.011f, 0.22f, 0.10f, 0, 0.25f, 7300, 0.10f }); p.h = p.h < 0.5f ? 0.47f : 0.6f + 0.12f * (p.h - 0.6f);
		const float d = inside(x, y, 0.78f, 0.55f, 2.22f, 2.62f); if (d > 0) { p.c = hex(0xc4b9a4) * (0.92f + 0.14f * noise(X / 6, Y / 6, 220, 7310)); p.h = d < 0.02f ? 0.7f : 0.86f; }
		if (inside(x, y, 1.36f - 0.06f * (y - 2.3f), 2.3f, 1.64f + 0.06f * (y - 2.3f), 2.74f) > 0) { p.c = hex(0xcabfaa); p.h = 1; }
		window(p, x, y, { 0.95f, 0.72f, 2.05f, 2.4f, 0.065f, 2, 3, hex(0xd9d5ca) }, 220 + n); return p; });
	// Boards laid over each other, nailed to every stud.
	facade("boards", [=](float x, float y, float X, float Y, int n) {
		const float b = Y / 0.15f; const int J = int(std::floor(b)); const float t = b - J, g = noise(X / 6 * 0.35f, Y / 6, 420, 7400), id = hash(wrap(J, 20), n, 7401), long_ = fbm(X / 6, Y / 6, 9, 3, 7402);
		Px p; p.c = hex(0xb9ae98) * (0.86f + 0.16f * g + 0.10f * (id - 0.5f) + 0.14f * (long_ - 0.5f)) * (t < 0.09f ? 0.42f : t > 0.86f ? 0.8f : 1.f); p.h = 0.5f + 0.2f * (1 - t) + 0.03f * g; if (t < 0.09f) p.h = 0.46f;
		const float gx = std::fmod(X + 0.3f * (J % 2), 1.5f); if (gx < 0.012f) p.c = p.c * 0.6f;
		if (std::min(x, 3 - x) < 0.06f) { p.c = hex(0xd3cbb8); p.h = 0.84f; }
		if (inside(x, y, 0.84f, 0.76f, 2.16f, 2.44f) > 0) { p.c = hex(0xdfd9ca) * (0.95f + 0.06f * g); p.h = 0.86f; }
		window(p, x, y, { 0.95f, 0.87f, 2.05f, 2.33f, 0.06f, 2, 2, white }, 230 + n); return p; });
	// After 1990: smooth render, windows down to the floor, a field of grey beside some of them.
	facade("modern", [=](float x, float y, float X, float Y, int n) {
		Px p = plaster(X, Y, hex(0xdcdad4), 0.35f, 7500); const float left = n & 1 ? 0.35f : 0.75f;
		if (n > 1) { const float d = inside(x, y, left + 1.5f, 0.12f, left + 2.1f, 2.42f); if (d > 0) { const float l = std::fmod(y * 7, 1.f); p.c = hex(0x6d7174) * (0.86f + 0.2f * l); p.h = 0.82f; } }
		if (y < 0.018f) { p.c = p.c * 0.72f; p.h = 0.5f; }
		window(p, x, y, { left, 0.12f, left + 1.5f, 2.42f, 0.05f, 2, 1, hex(0x3f4447), 0, false }, 240 + n); return p; });
	// The town houses of the nineteenth century: a tall window in its frame, a small gable or arch above it.
	facade("stucco", [=](float x, float y, float X, float Y, int n) {
		Px p = plaster(X, Y, hex(0xd6cbb2), 0.45f, 7600); const V3 trim = hex(0xd9d3c4); const float g = noise(X / 6, Y / 6, 240, 7601), dx = std::fabs(x - 1.5f);
		if (inside(x, y, 0.74f, 0.32f, 2.26f, 2.58f) > 0) { p.c = trim * (0.93f + 0.1f * g); p.h = 0.88f; }
		if (y > 2.52f && y < 2.62f && dx < 0.92f) { p.c = trim * 1.02f; p.h = 1; }
		const bool gable = n == 0 || n == 3; const float rise = gable ? 0.27f * (1 - dx / 0.92f) : 0.25f * std::sqrt(std::max(0.f, 1 - dx * dx / 0.85f));
		if (y >= 2.62f && y < 2.62f + rise) { const float e = 2.62f + rise - y; p.c = trim * (e < 0.055f ? 1.03f : 0.84f); p.h = e < 0.055f ? 1.f : 0.84f; }
		if (y < 0.32f && y > 0.06f) for (int k = 0; k < 4; k++) if (std::fabs(x - 0.95f - k * 0.367f) < 0.075f) { const float w = 0.075f * (0.55f + 0.45f * std::cos((y - 0.06f) * 24)); if (std::fabs(x - 0.95f - k * 0.367f) < w) { p.c = trim; p.h = 0.93f; } }
		ledge(p, y, 0, 0.06f, trim, 0.95f);
		window(p, x, y, { 0.92f, 0.42f, 2.08f, 2.42f, 0.065f, 2, 3, white }, 250 + n); return p; });
	// Its ground floor: deep joints, arches; a gate, a door, a window.
	facade("ground_stone", [=](float x, float y, float X, float Y, int n) {
		const float row = y / 0.42f; const int J = int(std::floor(row)); const float t = std::min(row - J, 1 - row + J) * 0.42f, bx = X / 0.9f + 0.5f * (J & 1), sx = std::min(bx - std::floor(bx), 1 - bx + std::floor(bx)) * 0.9f;
		const float g = noise(X / 6, Y / 6, 260, 7701), m = fbm(X / 6, Y / 6, 16, 3, 7702), joint = step(0.05f, 0.015f, t), up = step(0.014f, 0.006f, sx);
		Px p; p.c = hex(0xbdb29c) * (0.88f + 0.12f * g + 0.16f * (m - 0.5f)) * (1 - 0.45f * joint) * (1 - 0.25f * up); p.h = 0.70f - 0.22f * joint - 0.05f * up;
		ledge(p, y, 2.78f, 3.f, stone, 1.f);
		const float cy = 1.72f, r0 = n == 0 ? 0.98f : 0.72f, dx = x - 1.5f, dy = y - cy, foot = n < 2 ? 0 : 0.75f; const float d = dy > 0 ? r0 - std::sqrt(dx * dx + dy * dy) : r0 - std::fabs(dx);
		if (d > -0.2f && d <= 0 && y > foot) { const float a = dy > 0 ? std::atan2(dy, dx) * 5.1f : row; const float q = std::fabs(a - std::round(a)); p.c = hex(0xc6bba6) * (0.95f + 0.1f * g) * (q < 0.06f ? 0.6f : 1.f); p.h = q < 0.06f ? 0.6f : 0.9f; }
		if (d > 0 && y > foot) {
			if (n < 2 && (y < 1.78f || n == 0)) {                             // planks and panels
				const float w = std::fmod(std::fabs(dx), r0 / 2), q = std::min(std::min(w, r0 / 2 - w), std::min(std::fmod(y, 0.72f), 0.72f - std::fmod(y, 0.72f)));
				p.c = (n ? hex(0x3f4a3c) : hex(0x4a3222)) * (q > 0.09f ? 0.78f : 1.05f) * (0.9f + 0.2f * g); p.h = q > 0.09f ? 0.24f : 0.36f; if (std::fabs(dx) < 0.012f) p.c = p.c * 0.4f; if (d < 0.05f) { p.h = 0.3f; p.c = p.c * 0.6f; }
			} else { Px q = p; window(q, x, y, { 1.5f - r0, foot, 1.5f + r0, cy + r0, 0.065f, 2, 3, white, 0, false }, 260 + n); p = q; if (d < 0.065f) { p.c = white * 0.9f; p.h = 0.38f; } }
		} else if (n > 1 && y > foot - 0.1f && y <= foot && std::fabs(dx) < r0 + 0.1f) { p.c = stone; p.h = 0.94f; }
		return p; });

	// ---------- small ----------
	auto tiles = [](V3 c, float nx, float ny, float round, float moss, int s) { return [=](float u, float v) {
		// Rows overlap downwards (v grows down the slope).
		const float Y = v * ny; const int J = int(std::floor(Y)); const float X = u * nx + (J & 1) * 0.5f; const int I = int(std::floor(X)); const float x = X - I, y = Y - J, id = hash(wrap(I, int(nx)), wrap(J, int(ny)), s), g = noise(u, v, 200, s + 1);
		const float edge = round > 0 ? 1 - round * (x - 0.5f) * (x - 0.5f) * 4 : 1; Px p; p.c = c * ((1 + 0.36f * (id - 0.5f)) * (0.86f + 0.2f * fbm(u, v, 3, 4, s + 2) + 0.12f * (g - 0.5f))); p.h = 0.25f + 0.65f * y;
		if (round < 0) p.h = 0.2f + 0.3f * y + 0.45f * (0.5f + 0.5f * std::cos((x - 0.35f) * 6.283f));                 // pantiles
		if (y > edge) { p.h = 0.22f; p.c = p.c * 0.4f; } if (std::min(x, 1 - x) < 0.03f) { p.h -= 0.15f; p.c = p.c * 0.65f; } if (y < 0.1f) p.c = p.c * (0.5f + 5 * y);
		const float m = moss * step(0.5f, 0.7f, fbm(u, v, 5, 4, s + 3)) * (0.4f + 0.6f * g); p.c = mix(p.c, hex(0x5b6335) * (0.6f + 0.6f * g), m); p.h = clampf(p.h + 0.1f * m, 0, 1); return p; }; };
	small("tiles_red", 3, tiles(hex(0x9a4d36), 14, 10, -1, 0.15f, 7000));
	small("tiles_brown", 3, tiles(hex(0x6d4a3a), 18, 20, 0.45f, 0.5f, 7100));
	small("tiles_slate", 3, tiles(hex(0x50565d), 12, 16, 0, 0.12f, 7200));
	small("tiles_grey", 3, tiles(hex(0x6a6864), 10, 8, -1, 0.35f, 7300));
	small("tiles_old", 3, tiles(hex(0xa9674a), 14, 10, -1, 0.7f, 7400));
	small("tiles_seam", 3, [](float u, float v) { const float X = u * 6; const int I = int(std::floor(X)); const float d = std::min(X - I, 1 - X + I) * 0.5f; Px p; p.c = hex(0x6f8a80) * (0.8f + 0.3f * fbm(u, v, 4, 5, 7500) + 0.1f * (hash(I, 0, 7501) - 0.5f)); p.h = 0.4f + 0.55f * step(0.04f, 0.02f, d); p.c = p.c * (1 + 0.15f * step(0.03f, 0.015f, d) - 0.3f * step(0.08f, 0.04f, d) * (d > 0.035f)); p.c = mix(p.c, hex(0x9ab8a8), 0.4f * step(0.5f, 0.8f, noise(u, v * 0.3f, 60, 7502))); return p; });
	small("sett", 2, [](float u, float v) { Px p = paving(u, v, 2, { hex(0x77716b), 16, 20, 0.5f, 0.016f, 0.55f, 0.25f, 0, 0.3f, 7600, 0.12f }); const float r = fbm(u, v, 30, 2, 7601); p.h = clampf(p.h + 0.2f * (r - 0.5f), 0, 1); return p; });
	small("gravel", 2, [](float u, float v) { return gravel(u, v, 2, hex(0xa39882), 26, 0.7f, 7700); });
	small("ballast", 2, [](float u, float v) { return gravel(u, v, 2, hex(0x857d73), 12, 0.9f, 7800); });
	small("sand", 3, [](float u, float v) { const float r = std::sin((v * 14 + 0.5f * fbm(u, v, 4, 3, 7900)) * 6.2832f) * 0.5f + 0.5f, g = noise(u, v, 256, 7901); Px p; p.h = 0.3f + 0.4f * r + 0.2f * g; p.c = hex(0xd8c79a) * (0.84f + 0.14f * r + 0.14f * (g - 0.5f)); return p; });
	small("granite", 2, [](float u, float v) { const Cell a = cells(u, v, 180, 180, 8000); const float lo = fbm(u, v, 4, 4, 8001); Px p; p.c = hex(0xb9b6b0) * (0.75f + 0.34f * a.id + 0.12f * (lo - 0.5f)); if (a.id < 0.12f) p.c = p.c * 0.5f; p.h = 0.6f + 0.15f * (a.id - 0.5f) + 0.15f * (lo - 0.5f); const float X = u * 2, d = std::fabs(X - std::round(X)); if (d < 0.006f) { p.c = p.c * 0.35f; p.h = 0.1f; } return p; });
	small("wood", 1, [](float u, float v) { const float g = fbm(u, v * 0.99f, 4, 2, 8100), r = noise(u * 1.f, v, 6, 8101), l = 0.5f + 0.5f * std::sin((v * 16 + 2 * r + g) * 6.2832f); Px p; p.c = hex(0x6e5a47) * (0.7f + 0.4f * l + 0.2f * (noise(u, v, 128, 8102) - 0.5f)); p.h = 0.3f + 0.5f * l; return p; });
	small("bark", 1, [](float u, float v) { const Cell c = cells(u + 0.04f * noise(u, v, 8, 8200), v, 16, 5, 8201); const float e = step(0.01f, 0.17f, c.e); Px p; p.h = 0.1f + 0.8f * e; p.c = hex(0x5f4a38) * (0.45f + 0.6f * e + 0.25f * (c.id - 0.5f)); p.c = mix(p.c, hex(0x5a6636), 0.3f * step(0.5f, 0.75f, fbm(u, v, 4, 3, 8202))); return p; });
	small("pavers", 3, [](float u, float v) { return paving(u, v, 3, { hex(0x9d928a), 10, 20, 0.5f, 0.009f, 0.3f, 0.25f, 0.04f, 0.6f, 8300, 0.14f }); });
	small("steps", 1, [](float u, float v) { const float Y = v * 3; const float y = Y - std::floor(Y), g = noise(u, v, 160, 8400); Px p; p.c = hex(0x8f8d88) * (0.86f + 0.16f * g + 0.1f * (fbm(u, v, 4, 3, 8401) - 0.5f)); p.h = 0.6f + 0.08f * g; if (y < 0.06f) { p.c = p.c * 0.35f; p.h = 0.15f; } else if (y < 0.16f) { p.c = p.c * 1.18f; p.h = 0.8f; } return p; });
	small("concrete", 3, [](float u, float v) { return concrete(u * 6, v * 6, hex(0x82807b), 0, 8500); });
	small("stonewall", 2, [](float u, float v) { const Cell c = cells(u + 0.02f * noise(u, v, 12, 8600), v, 7, 11, 8601, 0.8f); const float e = step(0.015f, 0.11f, c.e), g = fbm(u, v, 40, 3, 8602); Px p; p.h = 0.1f + 0.7f * e + 0.2f * (g - 0.5f); p.c = mix(hex(0x5f584d), hex(0xaaa191) * (0.8f + 0.5f * (c.id - 0.5f) + 0.4f * (g - 0.5f)), e); return p; });
	small("ribs", 2.4f, [](float u, float v) { const float w = std::fabs(std::fmod(u * 12, 1.f) - 0.5f) * 2, t = step(0.3f, 0.7f, w), run = noise(u, 0.4f, 60, 8700) * noise(u, v, 8, 8701); Px p; p.c = V3{ 0.75f, 0.75f, 0.75f } * (0.72f + 0.25f * t + 0.2f * (fbm(u, v, 5, 4, 8702) - 0.5f)); p.h = 0.2f + 0.6f * t; const float rust = std::max(step(0.45f, 0.65f, run), step(0.72f, 0.85f, spots(u, v, 9, 0.25f, 8703) + 0.25f * noise(u, v, 80, 8704))); p.c = mix(p.c, V3{ 0.62f, 0.34f, 0.2f }, 0.75f * rust); if (v < 0.03f || v > 0.97f) { p.h = 0.95f; p.c = p.c * 0.85f; } return p; });
	small("waves", 6, [](float u, float v) { float h = 0; const float w = fbm(u, v, 4, 3, 8800); for (int k = 0; k < 4; k++) { const int a[4][2] = { { 5, 9 }, { -7, 11 }, { 13, 6 }, { -4, -17 } }; h += std::sin((u * a[k][0] + v * a[k][1] + 1.4f * w) * 6.2832f) * (0.32f - 0.05f * k); } h = clampf(0.5f + 0.4f * h, 0, 1); Px p; p.h = h; p.c = V3{ 0.62f, 0.66f, 0.7f } * (0.86f + 0.28f * h * h); return p; });
	small("leaves_a", 3, [](float u, float v) { return leaves(u, v, 3, hex(0x24401a), hex(0x86ad4c), 8900, false); });
	small("leaves_b", 3, [](float u, float v) { return leaves(u, v, 3, hex(0x2c421c), hex(0x9aa84a), 9000, false); });
	small("leaves_c", 3, [](float u, float v) { return leaves(u, v, 3, hex(0x1f3d20), hex(0x6a9a52), 9100, false); });
	small("needles", 3, [](float u, float v) { return leaves(u, v, 3, hex(0x122a1a), hex(0x4f7d50), 9200, true); });
	small("hedge", 2, [](float u, float v) { return leaves(u, v, 2, hex(0x1f3516), hex(0x7a9c45), 9300, false); });
	// Kerb stones, 4 m of them, four rows that are all different. v: 0 the foot, 0.42 the edge, 1 the back.
	auto kerb = [](float u, float v, int per, float edge, V3 base, int s) {
		const float R = v * 4; const int row = wrap(int(std::floor(R)), 4); const float t = R - std::floor(R), X = u * per; const int I = int(std::floor(X)), i = wrap(I, per) + row * 31;
		const float w = 4.f / per, across = edge > 0 ? 0.28f : 0.09f, dx = std::min(X - I, 1 - X + I) * w, id = hash(i, row, s), id2 = hash(i, row, s + 1);
		const Cell g = cells(u, v, 300, 300, s + 2); const float lo = fbm(u, v, 10, 4, s + 3), dirt = fbm(u, v, 22, 3, s + 4);
		Px p; p.c = base * ((0.84f + 0.26f * (id - 0.5f)) * (0.8f + 0.26f * g.id + 0.2f * lo)); if (g.id < 0.13f) p.c = p.c * 0.62f; p.c.r *= 1 + 0.07f * (id2 - 0.5f); p.c.b *= 1 - 0.07f * (id2 - 0.5f);
		p.h = 0.66f + 0.05f * (g.id - 0.5f) + 0.14f * (id2 - 0.5f) * (X - I - 0.5f);
		if (edge > 0) {              // rounded and polished where wheels and soles touch it, chipped here and there
			const float e = std::fabs(t - edge) * across, chip = step(0.62f, 0.72f, noise(u, v, 60, s + 5)) * step(0.035f, 0.008f, e);
			p.c = p.c * (1 + 0.34f * step(0.03f, 0.0f, e)); p.c = p.c * (1 - 0.34f * chip); p.h -= 0.3f * chip;
			const float low = step(edge * 0.75f, 0.0f, t); p.c = mix(p.c, hex(0x3a352d), 0.6f * low * (0.5f + 0.7f * dirt));          // splashed from the road
			const float rub = step(0.6f, 0.75f, noise(u, 0.1f + row * 0.2f, 14, s + 6)) * step(0.12f, 0.02f, std::fabs(t - edge * 0.8f)) * dirt; p.c = p.c * (1 - 0.5f * rub);     // tyres
		}
		p.c = p.c * (1 - 0.32f * step(0.5f, 0.8f, dirt));
		const float back = (1 - t) * across, joint = std::max(step(0.011f, 0.005f, dx), step(0.012f, 0.004f, back)); const float green = step(0.5f, 0.66f, fbm(u, v, 12, 3, s + 7));
		p.c = p.c * mix(0.78f, 1, step(0.006f, 0.022f, dx)); p.c = mix(p.c, mix(hex(0x2c2a26), hex(0x4d5a2c), green), 0.9f * joint); p.h = clampf(mix(p.h, 0.12f, joint), 0, 1);
		return p; };
	small("kerb", 4, [=](float u, float v) { return kerb(u, v, 4, 0.42f, hex(0xc2beb6), 9500); });
	small("edging", 4, [=](float u, float v) { return kerb(u, v, 8, 0, hex(0xa5a29b), 9600); });
	// Small granite setts laid in arcs, side by side, as on old footpaths.
	small("arcs", 4, [](float u, float v) {
		const int s = 9650, cols = 3, rows = 29, n = 9; const float M = 4, W = M / cols, R = W * 1.25f, H = M / rows;
		const float x = u * M + 0.010f * (noise(u, v, 40, s) - 0.5f), y = v * M + 0.010f * (noise(u, v, 40, s + 1) - 0.5f);
		const int c = int(std::floor(x / W)); const float dx = x - (c + 0.5f) * W, t = std::asin(clampf(dx / R, -0.99f, 0.99f)), m = std::asin(0.5f * W / R);
		const float Y = (y - std::sqrt(std::max(0.0f, R * R - dx * dx))) / H; const int j = int(std::floor(Y)), J = wrap(j, rows);
		const float X = (t / m * 0.5f + 0.5f) * (n - 0.5f) + (J % 2 ? 0.5f : 0.0f) + 0.22f * (hash(wrap(c, cols), J, s + 2) - 0.5f); const int i = int(std::floor(X));
		const float fx = X - i, fy = Y - j, w = 2 * m * R / (n - 0.5f), h = H * std::cos(t);
		const int I = wrap(c, cols) * 32 + i + 2; const float id = hash(I, J, s + 5), id2 = hash(I, J, s + 6), id3 = hash(I, J, s + 7);
		const float ax = std::min(fx, 1 - fx) * w, ay = std::min(fy, 1 - fy) * h, side = std::max(0.0f, W * 0.5f - std::fabs(dx));
		const float r = 0.030f, qx = std::max(0.0f, r - ax), qy = std::max(0.0f, r - ay), d = std::min(std::min(ax, ay) < r ? r - std::sqrt(qx * qx + qy * qy) : r, side + 0.002f) + 0.010f * (noise(u, v, 90, s + 3) - 0.5f);
		const float lo = fbm(u, v, 3, 4, s + 10), gr = noise(u, v, 240, s + 11), gm = fbm(u, v, 24, 3, s + 12);
		Px p; p.c = mix(hex(0xa9a69e), id3 < 0.18f ? hex(0x908c87) : id3 > 0.88f ? hex(0xb5a792) : hex(0xa9a69e), 0.8f) * ((1 + 0.17f * (id - 0.5f)) * (0.82f + 0.22f * lo + 0.16f * (gr - 0.5f) + 0.12f * (gm - 0.5f)));
		const float dome = step(0.004f, 0.030f, d), joint = step(0.011f, 0.005f, d), green = step(0.62f, 0.74f, fbm(u, v, 7, 3, s + 13));
		p.c = p.c * mix(0.80f, 1.04f, dome); p.c = mix(p.c, mix(hex(0x4a453d), hex(0x55602f), green), 0.88f * joint);
		p.h = clampf(mix((0.66f + 0.16f * (id2 - 0.5f) + 0.10f * (gr - 0.5f)) * mix(0.7f, 1, dome), 0.14f, joint), 0, 1);
		return p; });
	// Not a surface: r large patches, g stains and spills, b fine grit, a where paint flakes off (tools/paint-textures.py evens them out).
	small("macro", 1, [](float u, float v) {
		const float wx = u + 0.09f * (fbm(u, v, 3, 4, 9700) - 0.5f), wy = v + 0.09f * (fbm(u, v, 3, 4, 9710) - 0.5f); Px p;
		p.c.r = 0.6f * fbm(wx, wy, 3, 7, 9720) + 0.4f * (1 - 2 * std::fabs(fbm(wx, wy, 5, 5, 9730) - 0.5f));
		const float s1 = spots(wx, wy, 7, 0.5f, 9740), s2 = spots(wx + 0.02f * noise(u, v, 40, 9741), wy, 19, 0.4f, 9742), run = noise(wx, v, 34, 9743) * noise(wx, v, 5, 9744);
		p.c.g = 0.5f * s1 * (0.6f + 0.8f * fbm(u, v, 24, 3, 9745)) + 0.35f * s2 + 0.3f * run + 0.25f * fbm(u, v, 9, 5, 9746);
		p.c.b = 0.55f * noise(u, v, 256, 9750) + 0.45f * fbm(u, v, 64, 3, 9751);
		const Cell c = cells(wx, wy, 26, 26, 9760), f = cells(u + 0.01f * noise(u, v, 60, 9761), v, 90, 90, 9762);
		p.h = 0.45f * fbm(wx, wy, 12, 5, 9763) + 0.25f * f.id + 0.3f * step(0.09f, 0.0f, c.e) * fbm(u, v, 8, 3, 9764) + 0.12f * noise(u, v, 200, 9765); return p; });
	small("turf", 5, [](float u, float v) { Px p = grass(u, v, 5, hex(0x375f28), hex(0x7bb055), 0, 0, 0, 9400); p.c = p.c * (0.92f + 0.13f * (u < 0.5f)); return p; });
}

int main(int c, char **a) {
	if (c < 2) return 1;
	define();
	for (const Layer &l : layers) {
		if (c > 2 && l.name.find(a[2]) == std::string::npos) continue;
		std::vector<uint8_t> out(size_t(l.size) * l.size * 4);
		const int N = int(std::max(1u, std::thread::hardware_concurrency()));
		std::vector<std::thread> th; std::vector<double> sum(size_t(N) * 3);
		for (int t = 0; t < N; t++) th.emplace_back([&, t] {
			for (int y = t; y < l.size; y += N) for (int x = 0; x < l.size; x++) {
				const Px p = l.at((x + 0.5f) / l.size, (y + 0.5f) / l.size);
				uint8_t *o = &out[(size_t(y) * l.size + x) * 4]; const float k[3] = { p.c.r, p.c.g, p.c.b };
				for (int q = 0; q < 3; q++) { const float s = clampf(k[q], 0, 1); o[q] = uint8_t(s * 255 + 0.5f); sum[size_t(t) * 3 + q] += s <= 0.04045f ? s / 12.92f : std::pow((s + 0.055f) / 1.055f, 2.4f); }
				o[3] = uint8_t(clampf(p.h, 0, 1) * 127 + 0.5f) * 2;
			}
		});
		for (auto &q : th) q.join();
		double m[3] = {}; for (int t = 0; t < N; t++) for (int q = 0; q < 3; q++) m[q] += sum[size_t(t) * 3 + q];
		FILE *f = fopen((std::string(a[1]) + "/" + l.name + ".raw").c_str(), "wb"); if (!f) return 2; fwrite(out.data(), 1, out.size(), f); fclose(f);
		const double n = double(l.size) * l.size; printf("%s %d %.5f %.5f %.5f %.3f\n", l.name.c_str(), l.size, m[0] / n, m[1] / n, m[2] / n, double(l.tile));
	}
}
