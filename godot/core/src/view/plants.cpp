#include "plants.h"
#include "../world/ragdoll.h"
#include <algorithm>
#include <cmath>
#include <cstdint>

namespace osmcore {
namespace {

// base: where the crown begins (part of H), fork: where the trunk ends, limbs that leave the
// trunk, tufts of leaves in the crown, cards per tuft, m per card, how far twigs hang.
struct Kind { double H, R, base, fork, trunk; int limbs, tufts, cards; double card, hang; };
const Kind KINDS[PLANT_KINDS] = {
	{ 11, 3.3, 0.24, 0.80, 0.24, 9, 34, 6, 1.55, 0.10 },    // linden: a dense egg
	{ 13, 4.6, 0.26, 0.45, 0.34, 7, 42, 6, 1.85, 0.00 },    // plane: forks low, wide
	{ 12, 2.7, 0.22, 0.92, 0.15, 12, 36, 5, 1.35, 0.55 },   // birch: airy, twigs hang
	{ 16, 1.7, 0.10, 0.94, 0.22, 14, 34, 5, 1.30, -0.55 },  // poplar: a column, everything points up
	{ 12, 5.0, 0.24, 0.38, 0.42, 7, 46, 6, 1.80, 0.00 },    // oak: wider than tall, thick limbs
	{ 6.5, 2.7, 0.28, 0.42, 0.16, 6, 24, 6, 1.25, 0.10 },   // cherry
	{ 16, 3.0, 0.08, 1.00, 0.22, 0, 0, 0, 0, 0 },           // spruce: tiers of branches
	{ 15, 3.4, 0.55, 0.84, 0.24, 8, 22, 6, 1.60, 0.00 },    // pine: a bare stem and flat clouds
	{ 1.7, 1.5, 0.00, 0.10, 0.03, 5, 18, 5, 0.72, 0.00 },   // shrub
	{ 1.5, 1.4, 0.00, 0.10, 0.03, 5, 18, 5, 0.66, 0.00 },   // a bush in bloom
	{ 0.7, 0.8, 0, 0, 0, 0, 0, 0, 0, 0 },                   // fern
	{ 0.6, 0.45, 0, 0, 0, 0, 0, 0, 0, 0 },                  // tall grass
	{ 0.5, 0.4, 0, 0, 0, 0, 0, 0, 0, 0 },                   // wild flowers
	{ 13, 2.3, 0.84, 0.9, 0.2, 0, 0, 0, 0, 0 },              // palm: a mast and a mop
};
struct Random { uint32_t s; double operator()() { s ^= s << 13; s ^= s >> 17; s ^= s << 5; return (s >> 8) / 16777216.0; } double in(double a, double b) { return a + (b - a) * (*this)(); } };

struct Builder {
	PlantMesh m;
	double H;
	int put(V3 p, V3 n, double u, double v, double r, double g, double b) {
		const int i = int(m.pos.size() / 3);
		m.pos.insert(m.pos.end(), { float(p.x), float(p.z), float(-p.y) }); m.nrm.insert(m.nrm.end(), { float(n.x), float(n.z), float(-n.y) });
		m.uv.insert(m.uv.end(), { float(u), float(v) });
		const double s = std::clamp(p.z / H, 0.0, 1.0);
		m.col.insert(m.col.end(), { float(r), float(g), float(b), float(s * s) });
		return i;
	}
	// Wood: a tapered tube along points; q.w is its radius there.
	struct Knot { V3 p; double r; };
	void tube(const std::vector<Knot> &k, int sides) {
		double along = 0;
		int before = -1;
		const double round_ = std::max(1.0, std::round(k[0].r * 12));      // units of u once round it; the shader needs to know (COLOR.r)
		for (size_t i = 0; i < k.size(); i++) {
			const V3 t = (k[std::min(i + 1, k.size() - 1)].p - k[i ? i - 1 : 0].p).unit();
			const V3 a = t.cross(std::fabs(t.z) > 0.9 ? V3{ 1, 0, 0 } : V3{ 0, 0, 1 }).unit(), b = t.cross(a);
			if (i) along += (k[i].p - k[i - 1].p).len();
			const int first = int(m.pos.size() / 3);
			for (int s = 0; s <= sides; s++) { const double w = s * 6.283185 / sides; const V3 n = a * std::cos(w) + b * std::sin(w); put(k[i].p + n * k[i].r, n, double(s) / sides * round_, along, round_ / 32, 1, 1); }
			if (before >= 0) for (int s = 0; s < sides; s++) m.idx.insert(m.idx.end(), { before + s, first + s, before + s + 1, before + s + 1, first + s, first + s + 1 });
			before = first;
		}
	}
	// A twig: a card from its root along `up`, `side` across; n: how the light sees it.
	void card(V3 root, V3 up, V3 side, V3 n, int cell, double id, double out, double tip = 1) {
		const double u = (cell % 4) / 4.0, v = (cell / 4) / 3.0;
		const int a = put(root - side, n, u + 0.004, v + 0.330, id, out, cell / 16.0); put(root + side, n, u + 0.246, v + 0.330, id, out, cell / 16.0);
		put(root + up + side * tip, n, u + 0.246, v + 0.004, id, out, cell / 16.0); put(root + up - side * tip, n, u + 0.004, v + 0.004, id, out, cell / 16.0);
		m.idx.insert(m.idx.end(), { a, a + 1, a + 2, a, a + 2, a + 3 });
	}
};
// Radius of the crown at t (0 its bottom, 1 the top), as a part of R.
double shape(int kind, double t) {
	switch (kind) {
		case LINDEN: return std::pow(std::sin(3.14159 * std::pow(t * 0.94 + 0.04, 0.72)), 0.7);
		case BIRCH: return 0.95 * std::pow(std::sin(3.14159 * std::pow(t * 0.94 + 0.05, 0.62)), 0.8);
		case POPLAR: return std::pow(std::sin(3.14159 * std::pow(t * 0.94 + 0.04, 0.6)), 0.6);
		case PINE: case SHRUB: case BLOOM: return std::sqrt(std::max(0.02, 1 - t * t * 0.95));
		case PLANE: case OAK: return std::pow(std::sin(3.14159 * (t * 0.9 + 0.08)), 0.5);
		default: return std::pow(std::sin(3.14159 * (t * 0.9 + 0.07)), 0.6);
	}
}

void spruce(Builder &B, const Kind &k, Random &rnd, bool far) {
	const double lean = rnd.in(-0.15, 0.15);
	auto stem = [&](double t) { return V3{ lean * t * t, 0, k.H * t }; };
	std::vector<Builder::Knot> trunk;
	for (int i = 0; i <= 4; i++) trunk.push_back({ stem(i / 4.0 * 0.97), k.trunk * (1 - i / 4.0) + 0.02 });
	B.tube(trunk, far ? 4 : 6);
	const int tiers = far ? 8 : 17;
	for (int i = 0; i < tiers; i++) {
		const double t = k.base + (0.97 - k.base) * (1 - std::pow(1 - (i + 0.3) / tiers, 1.45)), len = k.R * std::pow(1.03 - t, 0.8) * 1.05 + 0.25;
		const int n = far ? 5 : t > 0.8 ? 5 : 8;
		const double turn = rnd() * 6.283;
		for (int j = 0; j < n; j++) {
			const double a = turn + (j + rnd.in(-0.25, 0.25)) * 6.283 / n, l = len * rnd.in(0.82, 1.1), drop = l * (0.42 - 0.6 * std::max(0.0, t - 0.75) * 4) * rnd.in(0.8, 1.2);
			const V3 out{ std::cos(a), std::sin(a), 0 }, side{ -out.y, out.x, 0 }, root = stem(t), up = out * l + V3{ 0, 0, -drop };
			const V3 n0 = (V3{ 0, 0, 1 } + out * 0.75).unit();
			const double w = std::max(0.5, l * (far ? 0.62 : 0.44)), id = rnd();
			B.card(root, up, side * w + V3{ 0, 0, rnd.in(-0.15, 0.15) * w }, n0, 5, id, 0.75);
			if (!far && i % 3 == 0 && l > 1) B.tube({ { root, 0.045 }, { root + up * 0.7 - V3{ 0, 0, 0.03 }, 0.012 } }, 3);
		}
	}
	for (int j = 0; j < 2; j++) { const V3 s{ j ? 0.0 : 0.42, j ? 0.42 : 0.0, 0 }; B.card(stem(0.9), V3{ 0, 0, k.H * 0.12 }, s, V3{ s.x, s.y, 1 }.unit(), 5, rnd(), 1); }
}

// What has no wood: fronds that bend over, or cards that lean apart, since one looks from above.
void herb(Builder &B, int kind, const Kind &k, Random &rnd, bool far) {
	const int n = kind == FERN ? (far ? 5 : 9) : kind == TUFT ? (far ? 2 : 5) : far ? 2 : 4, cell = kind == FERN ? 9 : kind == TUFT ? 10 : 11;
	const double turn = rnd() * 6.283, u = (cell % 4) / 4.0, v = (cell / 4) / 3.0;
	for (int i = 0; i < n; i++) {
		const double a = turn + (i + rnd.in(-0.2, 0.2)) * 6.283 / n, id = rnd();
		const V3 out{ std::cos(a), std::sin(a), 0 }, side{ -out.y, out.x, 0 };
		if (kind != FERN) {
			const double l = k.H * rnd.in(0.95, 1.2), lean = rnd.in(0.45, 0.8);
			B.card(out * (0.05 * k.R), (V3{ 0, 0, 1 } + out * lean) * (l / std::hypot(1.0, lean * 0.6)), side * (k.R * (far ? 0.9 : 0.62)), (V3{ 0, 0, 1 } + out * 0.4).unit(), cell, id, 0.8, 1.15);
			continue;
		}
		const double w = k.R * 0.27 * (far ? 1.6 : 1), l = rnd.in(0.85, 1.1);
		const V3 at[4] = { { 0, 0, 0 }, out * (k.R * 0.36 * l) + V3{ 0, 0, k.H * 0.78 }, out * (k.R * 0.74 * l) + V3{ 0, 0, k.H * 0.95 }, out * (k.R * 1.05 * l) + V3{ 0, 0, k.H * 0.62 } };
		int before = -1;
		for (int j = 0; j < 4; j++) {
			const V3 nrm = (V3{ 0, 0, 1 } + out * (0.5 * j - 0.4)).unit();
			const double t = v + 0.330 - 0.326 * j / 3.0;
			const int q = B.put(at[j] - side * w, nrm, u + 0.004, t, id, 0.3 + 0.25 * j, cell / 16.0);
			B.put(at[j] + side * w, nrm, u + 0.246, t, id, 0.3 + 0.25 * j, cell / 16.0);
			if (before >= 0) B.m.idx.insert(B.m.idx.end(), { before, before + 1, q + 1, before, q + 1, q });
			before = q;
		}
	}
}

// Fronds of two halves that hang from the middle, the lowest old and along the trunk.
void palm(Builder &B, const Kind &k, Random &rnd, bool far) {
	const double lean = rnd.in(0.2, 0.9), turn = rnd() * 6.283, top = k.H * 0.9;
	auto stem = [&](double t) { return V3{ std::cos(turn) * lean * t * t, std::sin(turn) * lean * t * t, top * t }; };
	std::vector<Builder::Knot> trunk;
	for (int i = 0; i <= 7; i++) { const double t = i / 7.0; trunk.push_back({ stem(t), k.trunk * (i == 0 ? 1.5 : i == 7 ? 1.15 : 1 - 0.35 * t) }); }
	B.tube(trunk, far ? 5 : 8);
	const V3 heart = stem(1);
	const int n = far ? 13 : 30, parts = far ? 2 : 4, cell = 9;
	const double u = (cell % 4) / 4.0, v = (cell / 4) / 3.0;
	for (int i = 0; i < n; i++) {
		const double q = (i + 0.5) / n, a = i * 2.399963 + rnd.in(-0.2, 0.2), rise = 1.25 - 2.3 * q + rnd.in(-0.12, 0.12), len = k.R * rnd.in(1.0, 1.25) * (q > 0.85 ? 0.75 : 1), w = k.R * (far ? 0.30 : 0.21), id = rnd();
		const V3 out{ std::cos(a), std::sin(a), 0 }, side{ -out.y, out.x, 0 };
		int before = -1;
		for (int j = 0; j <= parts; j++) {
			const double t = double(j) / parts, far_ = std::sin(std::min(1.0, t * 0.9) * 1.5708) * len * std::max(0.35, 1 - 0.3 * std::fabs(rise));
			const V3 p = heart + out * (far_ + 0.08) + V3{ 0, 0, len * (rise * t * 0.75 - 0.72 * t * t) };
			const double wide = w * (j == 0 ? 0.55 : j == parts ? 0.5 : 1.0), y = v + 0.330 - 0.326 * t, sag = wide * 0.55;
			const V3 nrm = (V3{ 0, 0, 1 } + out * (0.9 * t - 0.2)).unit();
			const int e = B.put(p - side * wide - V3{ 0, 0, sag }, (nrm - side * 0.5).unit(), u + 0.004, y, id, 0.45 + 0.5 * t, cell / 16.0);
			B.put(p, nrm, u + 0.125, y, id, 0.45 + 0.5 * t, cell / 16.0);
			B.put(p + side * wide - V3{ 0, 0, sag }, (nrm + side * 0.5).unit(), u + 0.246, y, id, 0.45 + 0.5 * t, cell / 16.0);
			if (before >= 0) for (int s : { 0, 1 }) B.m.idx.insert(B.m.idx.end(), { before + s, before + s + 1, e + s + 1, before + s, e + s + 1, e + s });
			before = e;
		}
	}
}

} // namespace

void plant_size(int kind, double &H, double &R) { H = KINDS[kind].H; R = KINDS[kind].R; }

PlantMesh plant(int kind, int seed, bool far) {
	const Kind &k = KINDS[kind];
	Random rnd{ uint32_t(kind * 7919 + seed * 104729 + 12345) };
	for (int i = 0; i < 5; i++) rnd();
	Builder B;
	B.H = k.H;
	if (kind == SPRUCE) { spruce(B, k, rnd, far); return std::move(B.m); }
	if (kind == PALM) { palm(B, k, rnd, far); return std::move(B.m); }
	if (kind >= FERN) { herb(B, kind, k, rnd, far); return std::move(B.m); }
	const bool bush = kind == SHRUB || kind == BLOOM;
	static const int CELL[PLANT_KINDS] = { 0, 1, 2, 2, 3, 4, 5, 6, 7, 8 };
	const double z0 = k.H * k.base, tall = k.H - z0, gnarl = kind == OAK ? 0.5 : kind == POPLAR ? 0.08 : 0.25;
	// The trunk, a little crooked.
	std::vector<Builder::Knot> trunk;
	const double bend = rnd() * 6.283, zf = k.H * k.fork;
	const int parts = bush ? 1 : 5;
	for (int i = 0; i <= parts; i++) {
		const double t = double(i) / parts, off = std::sin(t * 3.6) * gnarl;
		trunk.push_back({ { std::cos(bend) * off, std::sin(bend) * off, zf * t }, k.trunk * (i == 0 && !bush ? 1.35 : 1 - 0.62 * t) });
	}
	if (!bush) B.tube(trunk, far ? 4 : 7);
	auto stem = [&](double z) { const double q = std::clamp(z / zf, 0.0, 1.0) * parts; const int i = std::min(int(q), parts - 1); return Builder::Knot{ trunk[i].p + (trunk[i + 1].p - trunk[i].p) * (q - i), trunk[i].r + (trunk[i + 1].r - trunk[i].r) * (q - i) }; };
	// Tufts of leaves on a spiral through the crown.
	struct Tuft { V3 p; double out; };
	std::vector<Tuft> tufts;
	const double turn = rnd() * 6.283;
	for (int i = 0; i < k.tufts; i++) {
		const double t = (i + 0.5) / k.tufts, r = k.R * shape(kind, t) - 0.3 * k.card, in = i % 5 == 4 ? rnd.in(0.25, 0.5) : rnd.in(0.72, 1.0), a = turn + i * 2.399963;
		tufts.push_back({ { std::cos(a) * r * in, std::sin(a) * r * in, z0 + (tall - 0.35 * k.card) * t }, in });
	}
	// Limbs to some of them, and from the nearest limb a branch to each other.
	std::vector<Builder::Knot> nodes;
	auto grow = [&](Builder::Knot from, V3 to, double r1, int n, int sides, bool keep) {
		const V3 d = to - from.p;
		const double l = d.len(), rise = kind == PINE ? 0.02 : kind == BIRCH ? 0.2 : 0.12;
		std::vector<Builder::Knot> q;
		for (int i = 0; i <= n; i++) {
			const double t = double(i) / n, b = std::sin(3.14159 * t) * l;
			V3 p = from.p + d * t + V3{ 0, 0, b * rise * (kind == OAK || kind == PLANE ? -1 : 1) };
			if (i && i < n) p = p + V3{ rnd.in(-1, 1), rnd.in(-1, 1), rnd.in(-0.6, 0.6) } * (gnarl * 0.22 * l / n);
			q.push_back({ p, from.r + (r1 - from.r) * t });
			if (keep && i) nodes.push_back(q.back());
		}
		B.tube(q, sides);
	};
	const int every = std::max(1, k.tufts / k.limbs);
	std::vector<char> is_limb(tufts.size(), 0);
	for (int i = 0, n = 0; i < k.tufts && n < k.limbs; i += every, n++) is_limb[i] = tufts[i].out > 0.6;
	for (size_t i = 0; i < tufts.size(); i++) if (is_limb[i]) {
		const V3 to = tufts[i].p;
		const double side = std::hypot(to.x, to.y), z = bush ? 0 : std::clamp(to.z - side * (kind == POPLAR ? 1.6 : kind == PINE ? 0.25 : 0.75), zf * (kind == PINE ? 0.6 : 0.42), zf);
		Builder::Knot from = stem(z);
		from.r *= z > zf * 0.97 ? 0.8 : 0.5;
		grow(from, to, 0.02, far ? 2 : 4, far ? 3 : 5, true);
	}
	if (!far) for (size_t i = 0; i < tufts.size(); i++) if (!is_limb[i]) {
		const V3 to = tufts[i].p;
		Builder::Knot best = stem(std::clamp(to.z - 0.8, 0.3 * zf, zf));
		double d0 = (to - best.p).len() * 1.15;
		best.r *= 0.35;
		for (const auto &q : nodes) if (const double d = (to - q.p).len() + std::max(0.0, q.p.z - to.z) * 0.8; d < d0 && d > 0.2) { d0 = d; best = { q.p, q.r * 0.7 }; }
		best.r = std::max(best.r, 0.015);
		grow(best, to, 0.012, 2, 3, false);
	}
	// Twigs. The light sees the crown as one round thing, a bit uneven, not each card.
	const V3 heart{ 0, 0, z0 + tall * (kind == PINE || bush ? 0.0 : 0.4) };
	const int cards = far ? 2 : k.cards;
	const double size = k.card * (far ? 1.75 : 1);
	for (size_t i = 0; i < tufts.size(); i++) {
		if (far && i % 5 == 4) continue;
		const Tuft &q = tufts[i];
		const V3 away = (q.p - heart).unit();
		for (int c = 0; c < cards; c++) {
			// They fan out from the end of the branch, mostly flat: one looks at them from above.
			const double a = (c + rnd()) * 6.283 / cards, s = size * rnd.in(0.85, 1.2);
			V3 up = V3{ std::cos(a), std::sin(a), rnd.in(-0.35, 0.65) } + away * 0.5 - V3{ 0, 0, k.hang * 1.6 };
			up = up.unit();
			V3 face = V3{ rnd.in(-0.6, 0.6), rnd.in(-0.6, 0.6), 1 };
			const V3 side = up.cross(face).unit();
			const V3 n = (away + V3{ 0, 0, 0.35 } + side.cross(up) * (side.cross(up).z < 0 ? -0.3 : 0.3)).unit();
			const double out = std::clamp(0.25 + 0.75 * q.out * (0.6 + 0.4 * std::clamp((q.p.z - z0) / tall * 1.6, 0.0, 1.0)), 0.0, 1.0);
			B.card(q.p - up * (s * 0.22), up * s, side * (s * 0.5), n, CELL[kind], rnd(), out);
		}
	}
	return std::move(B.m);
}

} // namespace osmcore
