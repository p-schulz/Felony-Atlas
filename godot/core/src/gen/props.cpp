// Procedural props and ground detail for open spaces (props.js): nothing here comes from the
// map; things are chosen by context (plaza, park, industrial, ...) and keep clear of roads,
// buildings, water, trees and each other. The same data gives the same city.
#include "kit.h"

namespace osmcore::gen {
namespace {

enum Ctx { None = -1, Industrial, Commercial, Urban, Residential, Civic, Plaza, Park, Rural, CTX };
struct Pick { const char *name; double w; };
using Table = std::vector<Pick>;
const char *weighted(Stream &r, const Table &t) {
	double s = 0;
	for (const Pick &p : t) s += p.w;
	double x = r() * s;
	for (const Pick &p : t) { x -= p.w; if (x <= 0) return p.name; }
	return t.back().name;
}
template <size_t N>
const char *pick(Stream &r, const char *const (&list)[N]) { return list[int(std::floor(r() * double(N))) % int(N)]; }

const char *const STAND_WORDS[] = { "FOOD", "HOT DOGS", "KEBAB", "COFFEE", "ICE CREAM", "NOODLES", "TACOS", "CREPES", "FRIES", "BURGERS", "PIZZA", "WAFFLES" };
const char *const STAND_COL[] = { "stand_white", "stand_yellow", "stand_teal" }, *const AWNING[] = { "awning_red", "awning_green", "awning_blue" };
const char *const WHEELIE[] = { "wheelie_grey", "wheelie_grey", "wheelie_green", "wheelie_blue", "wheelie_brown" }, *const DUMPSTER[] = { "dumpster_green", "dumpster_blue", "dumpster_grey" };
const char *const CONTAINER[] = { "container_red", "container_blue", "container_green", "container_orange", "container_grey" }, *const CONTAINER_TOP[] = { "container_red", "container_blue", "container_grey" };
const char *const BARREL[] = { "barrel_blue", "barrel_red", "barrel_rust", "barrel_black" };

struct C2 { double x, y; };
C2 at(C2 c, V2 u, double s) { return { c.x + u.x * s, c.y + u.y * s }; }

struct Maker {
	Gen &g;
	int f = -1;
	void box(const char *group, const char *mat, C2 c, V2 u, double len, double wid, double z0, double z1) { g.ms.get(group, mat).box(corners(c.x, c.y, u, len, wid), z0, z1, f); }
	void cyl(const char *group, const char *mat, C2 c, double r, double z0, double z1, int sides = 10, double r1 = -1) {
		if (r1 < 0) r1 = r;
		MeshBuf &buf = g.ms.get(group, mat);
		auto ring = [&](int k) { const double a = (double(k) / sides) * PI * 2; return V2{ fd::cos(a), fd::sin(a) }; };
		for (int k = 0; k < sides; k++) {
			const V2 a = ring(k), b = ring(k + 1);
			buf.face({ pt(c.x + a.x * r, c.y + a.y * r, z0), pt(c.x + b.x * r, c.y + b.y * r, z0), pt(c.x + b.x * r1, c.y + b.y * r1, z1), pt(c.x + a.x * r1, c.y + a.y * r1, z1) },
				pt((a.x + b.x) / 2, (a.y + b.y) / 2, (r - r1) / jmax(0.01, z1 - z0)), f);
		}
		if (r1 > 0.005) { Pts top; for (int k = 0; k < sides; k++) { const V2 q = ring(k); top.push_back(pt(c.x + q.x * r1, c.y + q.y * r1, z1)); } buf.face(top, pt(0, 0, 1), f); }
	}
	// Front panel on the face of a box: centre c of the face, facing n.
	void panel(const char *group, const std::string &mat, C2 c, V2 n, double W, double z0, double z1) {
		const double rx = -n.y, ry = n.x;
		MeshBuf &buf = g.ms.get(group, mat);
		const Pt P[4] = { pt(c.x - rx * W / 2, c.y - ry * W / 2, z0), pt(c.x + rx * W / 2, c.y + ry * W / 2, z0), pt(c.x + rx * W / 2, c.y + ry * W / 2, z1), pt(c.x - rx * W / 2, c.y - ry * W / 2, z1) };
		int id[4];
		for (int i = 0; i < 4; i++) id[i] = buf.v(P[i].x, P[i].y, P[i].h, i == 1 || i == 2, i > 1);
		const double ux = P[1].x - P[0].x, uy = P[1].y - P[0].y, uh = P[1].h - P[0].h, vx = P[2].x - P[0].x, vy = P[2].y - P[0].y, vh = P[2].h - P[0].h;
		const double cx = uy * vh - uh * vy, cy = uh * vx - ux * vh;
		if (cx * n.x + cy * n.y >= 0) { buf.t(id[0], id[1], id[2], f); buf.t(id[0], id[2], id[3], f); }
		else { buf.t(id[0], id[2], id[1], f); buf.t(id[0], id[3], id[2], f); }
	}
};

// u: along the length, n: the side the item faces.
struct Item {
	const char *kind;
	double len, wid;
	std::function<void(Maker &, C2, V2, V2, double)> build;
	std::function<void(C2, V2, V2, double, std::vector<Seat> &)> seats;
	int colour = 0;
};

Item bench() {
	return { "bench", 1.8, 0.6, [](Maker &m, C2 c, V2 u, V2 n, double h) {
		m.box("furniture", "bench_wood", c, u, 1.8, 0.45, h + 0.42, h + 0.48);
		m.box("furniture", "bench_wood", at(c, n, -0.22), u, 1.8, 0.05, h + 0.5, h + 0.9);
		for (double s : { -0.75, 0.75 }) m.box("furniture", "pole_metal", at(c, u, s), u, 0.06, 0.45, h - 0.05, h + 0.42);
	}, [](C2 c, V2 u, V2 n, double h, std::vector<Seat> &out) {
		for (double s : { -0.45, 0.45 }) { const C2 q = at(at(c, u, s), n, 0.05); out.push_back({ q.x, q.y, h, fd::atan2(n.y, n.x), "bench", true }); }
	} };
}
Item bin() { return { "bin", 0.5, 0.5, [](Maker &m, C2 c, V2, V2, double h) { m.cyl("furniture", "bin", c, 0.25, h - 0.05, h + 0.9, 8); }, {} }; }
Item picnic() {
	return { "picnic_table", 1.9, 1.6, [](Maker &m, C2 c, V2 u, V2 n, double h) {
		m.box("furniture", "bench_wood", c, u, 1.8, 0.75, h + 0.72, h + 0.77);
		for (double s : { -0.62, 0.62 }) m.box("furniture", "bench_wood", at(c, n, s), u, 1.8, 0.26, h + 0.42, h + 0.46);
		for (double s : { -0.7, 0.7 }) m.box("furniture", "bench_wood", at(c, u, s), u, 0.08, 1.5, h - 0.03, h + 0.42);
		for (double s : { -0.7, 0.7 }) m.box("furniture", "bench_wood", at(c, u, s), u, 0.08, 0.5, h + 0.42, h + 0.72);
	}, [](C2 c, V2 u, V2 n, double h, std::vector<Seat> &out) {
		for (auto [o, d] : { std::pair<double, int>(-0.62, 1), std::pair<double, int>(0.62, -1) }) for (double s : { -0.45, 0.45 }) { const C2 q = at(at(c, u, s), n, o * 0.85); out.push_back({ q.x, q.y, h, fd::atan2(n.y * d, n.x * d), "picnic", true }); }
	} };
}
Item wheelies(Stream &r) {
	const int k = 2 + r.below(3);
	std::vector<const char *> cols;
	for (int i = 0; i < k; i++) cols.push_back(pick(r, WHEELIE));
	return { "wheelie_bins", k * 0.7, 0.78, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		for (int i = 0; i < k; i++) {
			const C2 p = at(c, u, (i - (k - 1) / 2.0) * 0.7);
			m.box("furniture", cols[i], p, u, 0.58, 0.72, h - 0.03, h + 1.0);
			m.box("furniture", cols[i], at(p, n, -0.02), u, 0.62, 0.78, h + 1.0, h + 1.05);
		}
	}, {} };
}
Item dumpster(Stream &r) {
	const char *col = pick(r, DUMPSTER);
	const int bags = r() < 0.5 ? 1 + r.below(3) : 0;
	const double seed = std::floor(r() * 1e6);
	return { "dumpster", 1.95 + (bags ? 1.1 : 0), 1.2, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		const C2 d = at(c, u, bags ? -0.55 : 0);
		m.box("prop", col, d, u, 1.9, 1.1, h - 0.05, h + 1.15);
		m.box("prop", col, at(d, n, 0.03), u, 1.96, 1.18, h + 1.15, h + 1.22);
		Stream q(seed);
		for (int i = 0; i < bags; i++) {
			const C2 p0 = at(d, u, 1.35 + q() * 0.35), p = at(p0, n, (q() - 0.5) * 0.6);
			const double a = q() * PI, len = 0.5 + q() * 0.2, wid = 0.4 + q() * 0.15;
			m.box("prop", "trash_bag", p, { fd::cos(a), fd::sin(a) }, len, wid, h - 0.03, h + 0.35 + q() * 0.2);
		}
	}, {} };
}
Item container(Stream &r) {
	const char *col = pick(r, CONTAINER), *top = r() < 0.3 ? pick(r, CONTAINER_TOP) : nullptr;
	return { "container", 6.1, 2.5, [=](Maker &m, C2 c, V2 u, V2, double h) {
		m.box("prop", col, c, u, 6.06, 2.44, h - 0.05, h + 2.59);
		if (top) m.box("prop", top, c, u, 6.06, 2.44, h + 2.59, h + 5.18);
	}, {} };
}
Item pallets(Stream &r) {
	const int stacks = 1 + r.below(3);
	std::vector<int> hs;
	for (int i = 0; i < stacks; i++) hs.push_back(1 + r.below(8));
	return { "pallets", stacks * 1.3, 0.9, [=](Maker &m, C2 c, V2 u, V2, double h) {
		for (int i = 0; i < stacks; i++) m.box("prop", "pallet", at(c, u, (i - (stacks - 1) / 2.0) * 1.3), u, 1.2, 0.8, h - 0.02, h + 0.144 * hs[i]);
	}, {} };
}
Item crates(Stream &r) {
	const int k = 1 + r.below(3);
	std::vector<double> s;
	double len = 0, wid = 0;
	for (int i = 0; i < k; i++) { s.push_back(0.55 + r() * 0.35); len = len + s[i] + 0.1; wid = jmax(wid, s[i]); }
	return { "crates", len, wid, [=](Maker &m, C2 c, V2 u, V2, double h) {
		double off = -len / 2;
		for (int i = 0; i < k; i++) {
			const double z = s[i];
			off += z / 2;
			m.box("prop", "crate", at(c, u, off), u, z, z, h - 0.02, h + z);
			if (i == 0 && k > 1 && z > 0.7) m.box("prop", "crate", at(c, u, off), u, z * 0.7, z * 0.7, h + z, h + z * 1.7);
			off += z / 2 + 0.1;
		}
	}, {} };
}
Item barrels(Stream &r) {
	const int k = 2 + r.below(4), cols = (k + 1) / 2;
	const char *col = pick(r, BARREL);
	return { "barrels", cols * 0.64, k > 1 ? 1.28 : 0.64, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		for (int i = 0; i < k; i++) m.cyl("prop", i == k - 1 && k > 3 ? "barrel_rust" : col, at(at(c, u, (i / 2 - (cols - 1) / 2.0) * 0.64), n, i % 2 ? 0.32 : -0.32), 0.29, h - 0.02, h + 0.88, 10);
	}, {} };
}
Item cones(Stream &r) {
	const int k = 3 + r.below(4);
	return { "cones", 2.4, 2.4, [=](Maker &m, C2 c, V2 u, V2, double h) {
		for (int i = 0; i < k; i++) {
			const double a = (double(i) / k) * PI * 2;
			const C2 p{ c.x + fd::cos(a) * 1.0, c.y + fd::sin(a) * 1.0 };
			m.box("prop", "cone", p, u, 0.36, 0.36, h - 0.02, h + 0.03);
			m.cyl("prop", "cone", p, 0.15, h + 0.03, h + 0.72, 8, 0.02);
		}
	}, {} };
}
Item planter(Stream &r) {
	const bool round = r() < 0.4;
	return { "planter", round ? 1.2 : 1.7, round ? 1.2 : 0.9, [=](Maker &m, C2 c, V2 u, V2, double h) {
		if (round) { m.cyl("furniture", "parapet", c, 0.6, h - 0.05, h + 0.55, 12); m.cyl("vegetation", "hedge", c, 0.5, h + 0.55, h + 0.95, 10, 0.35); }
		else { m.box("furniture", "parapet", c, u, 1.6, 0.8, h - 0.05, h + 0.55); m.box("vegetation", "hedge", c, u, 1.45, 0.65, h + 0.55, h + 0.85); }
	}, {} };
}
Item bike_rack(Stream &r, bool with_bikes) {
	const int k = 3 + r.below(3);
	struct Bike { int colour; bool back; };
	std::vector<Bike> bikes;                    // through about half of the hoops
	bool any = false;
	for (int i = 0; i < k; i++) {
		Bike b{ -1, false };
		if (with_bikes && r() < 0.55) { b.colour = r.below(BIKE_COLOURS); b.back = r() < 0.5; any = true; }
		bikes.push_back(b);
	}
	return { "bike_rack", k * 0.8, any ? 1.9 : 0.8, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		for (int i = 0; i < k; i++) {
			const C2 p = at(c, u, (i - (k - 1) / 2.0) * 0.8);
			for (double s : { -0.3, 0.3 }) m.box("furniture", "pole_metal", at(p, n, s), u, 0.05, 0.05, h - 0.05, h + 0.8);
			m.box("furniture", "pole_metal", p, n, 0.65, 0.05, h + 0.75, h + 0.8);
			if (bikes[i].colour < 0) continue;
			const C2 q = at(p, u, 0.1);
			bike_mesh(m.g.ms, q.x, q.y, fd::atan2(n.y, n.x) + (bikes[i].back ? PI : 0), h, bikes[i].colour, m.g.feat("bicycle"));
		}
	}, {} };
}
Item vending(Stream &r) {
	const int k = r() < 0.4 ? 2 : 1;
	return { "vending_machine", k * 1.0, 0.85, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		for (int i = 0; i < k; i++) {
			const C2 p = at(c, u, (i - (k - 1) / 2.0) * 1.0);
			m.box("furniture", "vending_body", p, u, 0.95, 0.8, h - 0.05, h + 1.85);
			m.panel("furniture", "vending_front", at(p, n, 0.405), n, 0.95, h, h + 1.85);
		}
	}, {} };
}
Item stand(Stream &r) {
	const char *word = pick(r, STAND_WORDS), *body = pick(r, STAND_COL), *aw = pick(r, AWNING);
	const int colour = r.below(NEON_COLOURS);
	return { "food_stand", 2.9, 3.1, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		const C2 b = at(c, n, -0.55);           // set back so that the awning stays inside the footprint
		m.box("prop", body, b, u, 2.6, 1.9, h - 0.05, h + 2.2);
		m.panel("prop", "stand_front", at(b, n, 0.951), n, 2.6, h, h + 2.2);
		const C2 e0 = at(b, n, 0.95), e1 = at(b, n, 2.05), q[4] = { at(e0, u, -1.4), at(e0, u, 1.4), at(e1, u, 1.4), at(e1, u, -1.4) };
		Pts P;
		for (int i = 0; i < 4; i++) P.push_back(pt(q[i].x, q[i].y, h + (i < 2 ? 2.15 : 1.8)));
		MeshBuf &buf = m.g.ms.get("prop", aw);
		buf.face(P, pt(n.x * 0.3, n.y * 0.3, 1), m.f);
		buf.face(P, pt(-n.x * 0.3, -n.y * 0.3, -1), m.f);
		m.box("signage", "sign_back", at(b, n, 0.8), u, 2.3, 0.12, h + 2.2, h + 2.8);
		m.panel("signage", neon_key(word, colour), at(b, n, 0.865), n, 2.2, h + 2.25, h + 2.75);
	}, {}, colour };
}
// The same in Nocturne: a black drum in steps with ribs, a lit ring below the roof, papers under the counter.
Item kiosk(Stream &r) {
	const char *word = pick(r, STAND_WORDS);
	const int colour = r.below(3) ? 6 : 4;        // red, now and then amber
	return { "food_stand", 2.9, 3.1, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		const C2 b = at(c, n, -0.15);
		m.cyl("prop", "era_trim", b, 1.28, h - 0.05, h + 0.18, 8);
		m.cyl("prop", "era_deep", b, 1.18, h + 0.18, h + 2.12, 8);
		for (int k = 0; k < 8; k++) {
			const double a = (k / 8.0) * PI * 2, x = fd::cos(a), y = fd::sin(a);
			if (x * n.x + y * n.y > 0.72) continue;
			m.box("prop", "era_trim", { b.x + x * 1.19, b.y + y * 1.19 }, { -y, x }, 0.14, 0.1, h + 0.18, h + 2.12);
		}
		m.box("prop", "era_trim", at(b, n, 1.05), u, 1.5, 0.5, h + 0.92, h + 1.0);
		m.panel("prop", "era_lit", at(b, n, 1.19), n, 1.05, h + 1.06, h + 1.95);
		m.cyl("prop", "era_lit", b, 1.22, h + 2.12, h + 2.24, 8);
		for (int k = 0; k < 3; k++) { const double R = 1.45 - 0.38 * k; m.cyl("prop", k == 1 ? "era_trim" : "era_deep", b, R, h + 2.24 + 0.2 * k, h + 2.44 + 0.2 * k, 8); }
		m.cyl("prop", "era_trim", b, 0.1, h + 2.84, h + 3.5, 6, 0.02);
		m.box("signage", "sign_back", at(b, n, 1.3), u, 1.9, 0.1, h + 2.26, h + 2.76);
		m.panel("signage", neon_key(word, colour), at(b, n, 1.355), n, 1.8, h + 2.29, h + 2.73);
	}, {}, colour };
}
// A lit poster case on two sides.
Item city_light() {
	return { "city_light", 1.5, 0.5, [](Maker &m, C2 c, V2 u, V2 n, double h) {
		for (double s : { -0.45, 0.45 }) m.box("furniture", "shelter_frame", at(c, u, s), u, 0.12, 0.2, h - 0.05, h + 0.45);
		m.box("furniture", "shelter_frame", c, u, 1.44, 0.26, h + 0.45, h + 2.5);
		for (int s : { -1, 1 }) { const V2 d{ n.x * s, n.y * s }; const C2 q = at(c, d, 0.135); poster(m.g.ms, "furniture", "ad_poster", q.x, q.y, d, 1.2, h + 0.58, h + 2.38, m.f, s > 0); }
	}, {} };
}
Item cart(Stream &r) {
	const char *body = pick(r, STAND_COL), *aw = pick(r, AWNING);
	return { "food_cart", 2.4, 2.4, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		m.box("prop", body, c, u, 1.7, 0.9, h + 0.35, h + 1.05);
		for (double s : { -0.55, 0.55 }) m.box("prop", "trash_bag", at(at(c, u, s), n, -0.46), u, 0.45, 0.06, h - 0.02, h + 0.45);
		m.cyl("prop", "pole_metal", c, 0.03, h + 1.05, h + 2.25, 6);
		MeshBuf &buf = m.g.ms.get("prop", aw);
		for (int k = 0; k < 10; k++) {
			const double a = (k / 10.0) * PI * 2, b = ((k + 1) / 10.0) * PI * 2, R = 1.15;
			const Pts T{ pt(c.x + fd::cos(a) * R, c.y + fd::sin(a) * R, h + 1.95), pt(c.x + fd::cos(b) * R, c.y + fd::sin(b) * R, h + 1.95), pt(c.x, c.y, h + 2.4) };
			buf.face(T, pt(fd::cos((a + b) / 2), fd::sin((a + b) / 2), 2), m.f);
			buf.face(T, pt(-fd::cos((a + b) / 2), -fd::sin((a + b) / 2), -2), m.f);
		}
	}, {} };
}

// ---------- what piles up in yards (option scenery) ----------
Item tyres(Stream &r) {
	const int k = 1 + r.below(3);
	std::vector<int> n;
	for (int i = 0; i < k; i++) n.push_back(2 + r.below(5));
	return { "tyres", k * 0.72, 0.7, [=](Maker &m, C2 c, V2 u, V2 n2, double h) {
		for (int i = 0; i < k; i++) for (int j = 0; j < n[i]; j++) {
			const C2 p = at(at(c, u, (i - (k - 1) / 2.0) * 0.72 + 0.03 * ((j * 7) % 3 - 1)), n2, 0.03 * ((j * 5) % 3 - 1));
			m.cyl("prop", "tyre", p, 0.28, h + j * 0.2, h + j * 0.2 + 0.05, 10, 0.33); m.cyl("prop", "tyre", p, 0.33, h + j * 0.2 + 0.05, h + j * 0.2 + 0.19, 10, 0.27);
			if (j == n[i] - 1) m.cyl("prop", "soot", p, 0.17, h + j * 0.2 + 0.1, h + j * 0.2 + 0.194, 10);
		}
	}, {} };
}
Item cable_drum(Stream &r) {
	const double R = 0.5 + 0.35 * r();
	return { "cable_drum", 1.8, 1.8, [=](Maker &m, C2 c, V2, V2, double h) {     // lies on its side, as a table
		m.cyl("prop", "crate", c, R, h, h + 0.07, 14); m.cyl("prop", "pallet", c, R * 0.55, h + 0.07, h + 0.62, 12); m.cyl("prop", "crate", c, R, h + 0.62, h + 0.69, 14);
	}, {} };
}
Item skip(Stream &r) {
	const char *col = r() < 0.5 ? "container_orange" : r() < 0.5 ? "container_blue" : "barrel_rust";
	const double seed = std::floor(r() * 1e6);
	return { "skip", 3.6, 1.8, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		// Sloping ends, and in it what somebody tore down.
		MeshBuf &buf = m.g.ms.get("prop", col);
		auto P = [&](double a, double b, double z) { const C2 q = at(at(c, u, a), n, b); return pt(q.x, q.y, h + z); };
		for (int s : { -1, 1 }) {
			buf.face({ P(-1.1, s * 0.85, 0.05), P(1.1, s * 0.85, 0.05), P(1.75, s * 0.85, 1.3), P(-1.75, s * 0.85, 1.3) }, pt(n.x * s, n.y * s, 0), m.f);
			buf.face({ P(-1.1, s * 0.8, 0.05), P(1.1, s * 0.8, 0.05), P(1.75, s * 0.8, 1.3), P(-1.75, s * 0.8, 1.3) }, pt(-n.x * s, -n.y * s, 0), m.f);
			buf.face({ P(s * 1.1, -0.85, 0.05), P(s * 1.1, 0.85, 0.05), P(s * 1.75, 0.85, 1.3), P(s * 1.75, -0.85, 1.3) }, pt(u.x * s, u.y * s, -0.4), m.f);
			buf.face({ P(s * 1.05, -0.85, 0.05), P(s * 1.05, 0.85, 0.05), P(s * 1.7, 0.85, 1.3), P(s * 1.7, -0.85, 1.3) }, pt(-u.x * s, -u.y * s, 0.4), m.f);
			m.box("prop", col, at(c, n, s * 0.86), u, 3.54, 0.08, h + 1.24, h + 1.33);
		}
		buf.face({ P(-1.35, -0.8, 0.85), P(1.35, -0.8, 0.85), P(1.35, 0.8, 0.85), P(-1.35, 0.8, 0.85) }, pt(0, 0, 1), m.f);
		Stream q(seed);
		static const char *const BITS[] = { "crate", "chimney", "parapet", "pallet", "sign", "trash_bag" };
		for (int i = 0; i < 9; i++) { const double a = q() * PI; m.box("prop", BITS[q.below(6)], at(at(c, u, (q() - 0.5) * 2.2), n, (q() - 0.5) * 0.9), { fd::cos(a), fd::sin(a) }, 0.3 + q() * 0.6, 0.12 + q() * 0.4, h + 0.8, h + 1.0 + q() * 0.45); }
	}, {} };
}
Item junk(Stream &r) {                          // a sofa, a mattress, a cupboard: put out for collection
	const double seed = std::floor(r() * 1e6);
	return { "junk", 2.8, 1.2, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		Stream q(seed);
		static const char *const CLOTH[] = { "awning_green", "wheelie_brown", "awning_red", "cabinet" };
		const char *cloth = CLOTH[q.below(4)];
		const C2 s = at(c, u, -0.35);
		m.box("prop", cloth, s, u, 1.9, 0.8, h, h + 0.42); m.box("prop", cloth, at(s, n, -0.33), u, 1.9, 0.2, h + 0.42, h + 0.85);
		for (int e : { -1, 1 }) m.box("prop", cloth, at(s, u, e * 0.88), u, 0.2, 0.82, h + 0.42, h + 0.62);
		m.box("prop", "sign", at(at(c, u, 0.95), n, -0.3), u, 0.85, 0.18, h, h + 1.6);       // the mattress stands
		m.box("prop", "crate", at(at(c, u, 1.0), n, 0.25), u, 0.5, 0.4, h, h + 0.4 + 0.4 * q());
	}, {} };
}
Item gas_bottles(Stream &r) {
	const int k = 2 + r.below(4);
	return { "gas_bottles", k * 0.34, 0.5, [=](Maker &m, C2 c, V2 u, V2, double h) {
		for (int i = 0; i < k; i++) {
			const C2 p = at(c, u, (i - (k - 1) / 2.0) * 0.34);
			const char *col = i % 3 == 2 ? "barrel_red" : "barrel_blue";
			m.cyl("prop", col, p, 0.13, h, h + 1.3, 8); m.cyl("prop", col, p, 0.13, h + 1.3, h + 1.42, 8, 0.05); m.cyl("prop", "pole_metal", p, 0.045, h + 1.42, h + 1.56, 6);
		}
	}, {} };
}
Item planks(Stream &r) {
	const int k = 3 + r.below(5);
	return { "planks", 3.2, 0.9, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		for (double a : { -1.1, 1.1 }) m.box("prop", "crate", at(c, u, a), n, 0.8, 0.1, h, h + 0.1);
		for (int i = 0; i < k; i++) m.box("prop", i % 2 ? "pallet" : "bench_wood", at(at(c, u, 0.06 * ((i * 5) % 3 - 1)), n, 0.03 * ((i * 7) % 3 - 1)), u, 3.0, 0.7, h + 0.1 + i * 0.07, h + 0.165 + i * 0.07);
	}, {} };
}
Item bricks(Stream &r) {
	const int k = 2 + r.below(3);
	return { "bricks", 1.2, 0.95, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		m.box("prop", "pallet", c, u, 1.2, 0.8, h, h + 0.14);
		for (int i = 0; i < k; i++) m.box("prop", "chimney", at(at(c, u, i % 2 * 0.02), n, i % 2 * -0.02), u, 1.06 - 0.02 * i, 0.72, h + 0.14 + i * 0.24, h + 0.375 + i * 0.24);
	}, {} };
}
Item mixer(Stream &r) {                         // for concrete, orange, on two wheels
	const char *col = r() < 0.6 ? "paint_orange" : "paint_yellow";
	return { "mixer", 1.3, 0.9, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		for (int s : { -1, 1 }) { m.box("prop", "steel", at(at(c, u, 0.1), n, s * 0.36), u, 1.0, 0.05, h + 0.25, h + 0.31); m.box("prop", "steel", at(at(c, u, 0.1), n, s * 0.36), u, 0.06, 0.06, h + 0.05, h + 0.95); m.box("prop", "rubber", at(at(c, u, -0.35), n, s * 0.42), u, 0.42, 0.09, h, h + 0.42); m.box("prop", "steel", at(at(c, u, 0.55), n, s * 0.3), u, 0.05, 0.05, h, h + 0.3); }
		m.cyl("prop", col, at(c, u, 0.1), 0.2, h + 0.42, h + 0.66, 10, 0.4); m.cyl("prop", col, at(c, u, 0.1), 0.4, h + 0.66, h + 0.98, 10); m.cyl("prop", col, at(c, u, 0.1), 0.4, h + 0.98, h + 1.3, 10, 0.22);
		m.cyl("prop", "soot", at(c, u, 0.1), 0.19, h + 1.27, h + 1.305, 10); m.box("prop", "steel_blue", at(c, u, -0.42), u, 0.3, 0.4, h + 0.45, h + 0.85);
	}, {} };
}
Item toilet(Stream &r) {
	const char *col = r() < 0.6 ? "paint_blue" : "paint_green";
	return { "toilet", 1.15, 1.15, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		m.box("prop", "steel", c, u, 1.12, 1.12, h, h + 0.12); m.box("prop", col, c, u, 1.06, 1.06, h + 0.12, h + 2.1); m.box("prop", "steel_white", c, u, 1.14, 1.14, h + 2.1, h + 2.2);
		m.box("prop", "steel_white", at(c, n, 0.53), u, 0.72, 0.04, h + 0.18, h + 1.98); m.box("prop", col, at(c, n, 0.555), u, 0.6, 0.03, h + 0.3, h + 1.7); m.box("prop", "paint_red", at(at(c, n, 0.565), u, 0.24), u, 0.08, 0.04, h + 1.0, h + 1.08);
	}, {} };
}
// ---------- town.cpp: terraces, camps, pools ----------
const char *const CLOTH[] = { "awning_red", "awning_green", "awning_blue", "paint_white", "paint_orange", "paint_yellow" };
Item cafe_table(int tone) {
	return { "cafe_table", 0.72, 0.72, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		m.cyl("prop", "steel", c, 0.22, h, h + 0.03, 8); m.cyl("prop", "steel", c, 0.035, h + 0.03, h + 0.71, 5);
		m.cyl("prop", tone % 3 == 0 ? "steel_white" : tone % 3 == 1 ? "bench_wood" : "steel_light", c, 0.36, h + 0.71, h + 0.745, 12);
		m.cyl("prop", "paint_white", at(at(c, u, 0.17), n, 0.06), 0.04, h + 0.745, h + 0.83, 6); m.cyl("prop", "paint_white", at(at(c, u, -0.15), n, -0.09), 0.04, h + 0.745, h + 0.83, 6);
		m.box("prop", "sign", at(c, n, 0.18), u, 0.1, 0.05, h + 0.745, h + 0.9);
	}, {} };
}
Item cafe_chair(int tone) {
	return { "cafe_chair", 0.5, 0.5, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		const char *seat = tone % 3 == 0 ? CLOTH[tone % 6] : "bench_wood";
		m.box("prop", seat, c, u, 0.44, 0.42, h + 0.43, h + 0.47); m.box("prop", seat, at(c, n, -0.21), u, 0.42, 0.035, h + 0.56, h + 0.86);
		for (int a : { -1, 1 }) { m.box("prop", "steel", at(at(c, u, a * 0.2), n, 0.18), u, 0.035, 0.035, h, h + 0.43); m.box("prop", "steel", at(at(c, u, a * 0.2), n, -0.2), u, 0.035, 0.035, h, h + 0.86); }
	}, [](C2 c, V2, V2 n, double h, std::vector<Seat> &out) { const C2 q = at(c, n, 0.04); out.push_back({ q.x, q.y, h, fd::atan2(n.y, n.x), "bench", true }); } };
}
Item parasol(int tone) {
	return { "parasol", 0.5, 0.5, [=](Maker &m, C2 c, V2 u, V2, double h) {
		const char *a = CLOTH[tone % 6], *b = tone % 2 ? a : "paint_white";
		m.box("prop", "parapet", c, u, 0.48, 0.48, h, h + 0.1); m.cyl("prop", "bench_wood", c, 0.03, h + 0.1, h + 2.6, 5);
		// Eight fields, and what one sees from below.
		const double R = 1.45;
		for (int k = 0; k < 8; k++) {
			const double s = PI / 4 * k + 0.3, e = s + PI / 4;
			const Pt p = pt(c.x + fd::cos(s) * R, c.y + fd::sin(s) * R, h + 2.08), q = pt(c.x + fd::cos(e) * R, c.y + fd::sin(e) * R, h + 2.08), t = pt(c.x, c.y, h + 2.58);
			const V2 d{ fd::cos((s + e) / 2), fd::sin((s + e) / 2) };
			MeshBuf &f = m.g.ms.get("prop", k % 2 ? a : b);
			f.face({ p, q, t }, pt(d.x, d.y, 2), m.f); f.face({ p, q, t }, pt(-d.x, -d.y, -2), m.f);
			f.face({ pt(p.x, p.y, p.h - 0.16), pt(q.x, q.y, q.h - 0.16), q, p }, pt(d.x, d.y, 0), m.f);
		}
	}, {} };
}
Item menu_board(int) {
	return { "menu_board", 0.62, 0.5, [](Maker &m, C2 c, V2 u, V2 n, double h) {
		for (int s : { -1, 1 }) { m.box("prop", "bench_wood", at(c, n, s * 0.14), u, 0.6, 0.04, h, h + 1.0); m.box("prop", "paint_black", at(c, n, s * 0.165), u, 0.5, 0.012, h + 0.12, h + 0.92);
			for (int i = 0; i < 4; i++) m.box("prop", "paint_white", at(at(c, n, s * 0.172), u, (i % 2 ? 0.03 : -0.04)), u, i ? 0.3 : 0.38, 0.008, h + 0.76 - i * 0.14, h + (i ? 0.785 : 0.81) - i * 0.14); }
	}, {} };
}
Item tent(int tone) {
	return { "tent", 2.6, 1.9, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		static const char *const SKIN[] = { "paint_orange", "paint_green", "paint_blue", "heap_sand", "paint_red" };
		const char *a = SKIN[tone % 5];
		const double L = 1.3, W = 0.95, H = 1.35;
		auto P = [&](double x, double y, double z) { return pt(c.x + u.x * x + n.x * y, c.y + u.y * x + n.y * y, h + z); };
		MeshBuf &f = m.g.ms.get("prop", a);
		for (int s : { -1, 1 }) f.face({ P(-L, s * W, 0), P(L, s * W, 0), P(L * 0.92, 0, H), P(-L * 0.8, 0, H * 0.86) }, pt(n.x * s, n.y * s, 0.7), m.f);
		f.face({ P(-L, -W, 0), P(-L, W, 0), P(-L * 0.8, 0, H * 0.86) }, pt(-u.x, -u.y, 0.2), m.f);
		f.face({ P(L, -W, 0), P(L, W, 0), P(L * 0.92, 0, H) }, pt(u.x, u.y, 0.1), m.f);
		m.g.ms.get("prop", "paint_black").face({ P(L + 0.02, -0.34, 0.02), P(L + 0.02, 0.34, 0.02), P(L * 0.94 + 0.02, 0, H * 0.86) }, pt(u.x, u.y, 0.1), m.f);
		const Kit k{ m.g.ms, "prop", m.f };
		k.rod("steel_light", P(L * 0.92, 0, H), P(L + 0.75, 0, 0), 0.02, 3); k.rod("steel_light", P(-L * 0.8, 0, H * 0.86), P(-L - 0.6, 0, 0), 0.02, 3);
	}, {} };
}
Item caravan(int tone) {
	return { "caravan", 4.6, 2.1, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		static const char *const BAND[] = { "paint_orange", "paint_blue", "bench_wood", "paint_green" };
		const double L = 2.15, W = 1.03;
		auto P = [&](double x, double y, double z) { return pt(c.x + u.x * x + n.x * y, c.y + u.y * x + n.y * y, h + z); };
		// Its side, back to front; swept across.
		const double X[] = { -L, -L, -L + 0.25, L - 0.6, L - 0.12, L, L - 0.1 }, Z[] = { 0.42, 1.95, 2.42, 2.42, 1.75, 1.05, 0.42 };
		MeshBuf &f = m.g.ms.get("prop", "steel_white");
		Pts a, b;
		for (int i = 0; i < 7; i++) { a.push_back(P(X[i], W, Z[i])); b.push_back(P(X[i], -W, Z[i])); }
		f.face(a, pt(n.x, n.y, 0), m.f); f.face(b, pt(-n.x, -n.y, 0), m.f);
		for (int i = 0; i < 6; i++) { const double dx = X[i + 1] - X[i], dz = Z[i + 1] - Z[i]; f.face({ a[size_t(i)], a[size_t(i) + 1], b[size_t(i) + 1], b[size_t(i)] }, pt(-u.x * dz, -u.y * dz, dx), m.f); }
		for (int s : { -1, 1 }) {
			m.box("prop", BAND[tone % 4], at(c, n, s * (W + 0.005)), u, L * 2 - 0.06, 0.02, h + 0.86, h + 1.02);
			for (double x : { -1.35, 0.95 }) if (s < 0 || x < 0) { m.box("prop", "steel", at(at(c, u, x), n, s * (W + 0.01)), u, 0.98, 0.03, h + 1.2, h + 1.84); m.box("prop", "glass_dark", at(at(c, u, x), n, s * (W + 0.02)), u, 0.88, 0.03, h + 1.25, h + 1.79); }
			for (int i = 0; i < 10; i++) { const double t = PI / 5 * i, e = t + PI / 5; m.g.ms.get("prop", "rubber").face({ P(-0.15, s * (W + 0.03), 0.31), P(-0.15 + fd::cos(t) * 0.31, s * (W + 0.03), 0.31 + fd::sin(t) * 0.31), P(-0.15 + fd::cos(e) * 0.31, s * (W + 0.03), 0.31 + fd::sin(e) * 0.31) }, pt(n.x * s, n.y * s, 0), m.f); }
			m.box("prop", "steel_light", at(at(c, u, -0.15), n, s * (W + 0.04)), u, 0.22, 0.03, h + 0.2, h + 0.42);
		}
		m.box("prop", "steel", at(at(c, u, 0.75), n, W + 0.01), u, 0.68, 0.03, h + 0.46, h + 2.1); m.box("prop", "steel_light", at(at(c, u, 0.75), n, W + 0.02), u, 0.6, 0.03, h + 0.5, h + 2.06);
		m.box("prop", "rubber", at(c, u, -0.15), u, 0.6, W * 1.9, h + 0.12, h + 0.42); m.box("prop", "steel", at(c, u, L + 0.45), u, 1.1, 0.09, h + 0.4, h + 0.49); m.box("prop", "steel", at(c, u, L + 0.8), u, 0.09, 0.09, h, h + 0.4);
	}, {} };
}
Item lounger(int tone) {
	return { "lounger", 1.9, 0.68, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		m.box("prop", "steel_white", at(c, u, -0.25), u, 1.35, 0.62, h + 0.26, h + 0.3); m.box("prop", CLOTH[tone % 6], at(c, u, -0.25), u, 1.33, 0.5, h + 0.3, h + 0.345);
		const Kit k{ m.g.ms, "prop", m.f };
		for (int s : { -1, 1 }) { const C2 a = at(at(c, u, 0.42), n, s * 0.26), b = at(at(c, u, 0.92), n, s * 0.26); k.rod("steel_white", pt(a.x, a.y, h + 0.28), pt(b.x, b.y, h + 0.72), 0.05, 4); for (double e : { -0.85, 0.35 }) m.box("prop", "steel_white", at(at(c, u, e), n, s * 0.27), u, 0.05, 0.05, h, h + 0.28); }
		const C2 a = at(c, u, 0.42), b = at(c, u, 0.92);
		const Pts q{ pt(a.x - n.x * 0.25, a.y - n.y * 0.25, h + 0.33), pt(a.x + n.x * 0.25, a.y + n.y * 0.25, h + 0.33), pt(b.x + n.x * 0.25, b.y + n.y * 0.25, h + 0.76), pt(b.x - n.x * 0.25, b.y - n.y * 0.25, h + 0.76) };
		for (int s : { -1, 1 }) m.g.ms.get("prop", CLOTH[tone % 6]).face(q, pt(-u.x * s, -u.y * s, s), m.f);
	}, {} };
}
Item taxi_sign() {
	return { "taxi_sign", 0.4, 0.4, [](Maker &m, C2 c, V2 u, V2 n, double h) {
		m.cyl("prop", "steel_light", c, 0.045, h - 0.1, h + 2.3, 6); m.box("prop", "paint_yellow", c, u, 1.0, 0.16, h + 2.3, h + 2.72);
		const Kit k{ m.g.ms, "prop", m.f };
		for (int s : { -1, 1 }) {
			const V2 r{ u.x * -s, u.y * -s };          // the reader's right
			auto line = [&](double a, double b, double d, double e) { auto P = [&](double x, double z) { return pt(c.x + n.x * s * 0.085 + r.x * -x, c.y + n.y * s * 0.085 + r.y * -x, h + 2.38 + z); }; k.rod("paint_black", P(a, b), P(d, e), 0.045, 4); };
			line(-0.42, 0.26, -0.22, 0.26); line(-0.32, 0, -0.32, 0.26);
			line(-0.16, 0, -0.07, 0.26); line(-0.07, 0.26, 0.02, 0); line(-0.12, 0.09, -0.02, 0.09);
			line(0.08, 0, 0.26, 0.26); line(0.08, 0.26, 0.26, 0);
			line(0.38, 0, 0.38, 0.26);
		}
	}, {} };
}
Item wreck(Stream &r) {                         // a car that goes nowhere: on blocks, without wheels and glass
	const char *col = r() < 0.5 ? "barrel_rust" : r() < 0.5 ? "car_paint_2" : "car_paint_5";
	return { "wreck", 4.3, 1.8, [=](Maker &m, C2 c, V2 u, V2 n, double h) {
		MeshBuf &buf = m.g.ms.get("prop", col);
		auto P = [&](double a, double b, double z) { const C2 q = at(at(c, u, a), n, b); return pt(q.x, q.y, h + z); };
		for (int a : { -1, 1 }) for (int b : { -1, 1 }) m.box("prop", "parapet", at(at(c, u, a * 1.2), n, b * 0.6), u, 0.4, 0.25, h, h + 0.22);
		m.box("prop", col, c, u, 4.1, 1.66, h + 0.32, h + 0.78); m.box("prop", "soot", c, u, 3.0, 1.5, h + 0.2, h + 0.33);
		for (int a : { -1, 1 }) for (int b : { -1, 1 }) m.box("prop", "soot", at(at(c, u, a * 1.3), n, b * 0.80), u, 0.66, 0.08, h + 0.28, h + 0.62);
		// The cabin: posts, roof, and dark where the glass was.
		static const double A[] = { -1.3, -0.75, 0.35, 1.05 };
		for (int s : { -1, 1 }) {
			m.g.ms.get("prop", "soot").face({ P(A[0], s * 0.76, 0.78), P(A[3], s * 0.76, 0.78), P(A[2], s * 0.62, 1.3), P(A[1], s * 0.62, 1.3) }, pt(n.x * s, n.y * s, 0.2), m.f);
			buf.face({ P(-0.25, s * 0.775, 0.78), P(-0.1, s * 0.775, 0.78), P(-0.1, s * 0.64, 1.3), P(-0.25, s * 0.64, 1.3) }, pt(n.x * s, n.y * s, 0.2), m.f);
		}
		m.g.ms.get("prop", "soot").face({ P(A[0], -0.76, 0.78), P(A[0], 0.76, 0.78), P(A[1], 0.62, 1.3), P(A[1], -0.62, 1.3) }, pt(-u.x, -u.y, 0.5), m.f);
		m.g.ms.get("prop", "soot").face({ P(A[3], -0.76, 0.78), P(A[3], 0.76, 0.78), P(A[2], 0.62, 1.3), P(A[2], -0.62, 1.3) }, pt(u.x, u.y, 0.5), m.f);
		m.box("prop", col, at(c, u, (A[1] + A[2]) / 2), u, A[2] - A[1] + 0.1, 1.3, h + 1.28, h + 1.35);
	}, {} };
}

// What stands where: by anchor and context, in the order of Ctx.
const Table WALL[CTX] = {
	{ { "dumpster", 3 }, { "pallets", 3 }, { "barrels", 2 }, { "crates", 2 }, { "container", 1.5 } }, { { "dumpster", 4 }, { "wheelies", 2 }, { "crates", 1.5 }, { "pallets", 1 } },
	{ { "dumpster", 3 }, { "wheelies", 3 }, { "crates", 1 }, { "pallets", 1 }, { "barrels", 0.5 } }, { { "wheelies", 6 }, { "bike_rack", 1.5 }, { "bench", 1 } },
	{ { "bike_rack", 3 }, { "bin", 2 }, { "wheelies", 1 } }, { { "bin", 2 }, { "bike_rack", 1 } }, { { "bin", 1 } }, { { "pallets", 1 }, { "barrels", 1 }, { "wheelies", 1 } },
};
const double WALL_P[CTX] = { 0.5, 0.4, 0.35, 0.3, 0.25, 0.15, 0.04, 0.06 };
const Table CURB[CTX] = {
	{}, { { "stand", 3 }, { "vending", 2 }, { "bike_rack", 2 }, { "planter", 2 }, { "bin", 2 } }, { { "stand", 2 }, { "vending", 2 }, { "bin", 2 }, { "bike_rack", 1 }, { "planter", 1 } },
	{ { "bin", 2 }, { "bench", 1 }, { "planter", 1 } }, { { "bike_rack", 3 }, { "bin", 2 }, { "bench", 2 } }, { { "stand", 3 }, { "planter", 2 }, { "bin", 1 } }, {}, {},
};
const double CURB_P[CTX] = { 0, 0.45, 0.3, 0.12, 0.3, 0.4, 0, 0 };
const Table LOT[CTX] = {
	{ { "container", 3 }, { "pallets", 3 }, { "barrels", 2 }, { "crates", 1.5 }, { "cones", 1 } }, { { "planter", 2 }, { "bench", 1 }, { "bin", 1 }, { "stand", 0.6 }, { "vending", 0.4 } },
	{ { "dumpster", 1 }, { "cones", 1 }, { "pallets", 1 }, { "crates", 0.5 }, { "planter", 1 }, { "bench", 1 }, { "stand", 0.3 } }, { { "picnic", 1 }, { "wheelies", 1 }, { "bench", 1 }, { "planter", 1 }, { "bike_rack", 0.5 } },
	{ { "bench", 2 }, { "bike_rack", 2 }, { "planter", 1 } }, { { "planter", 3 }, { "bench", 2 }, { "bin", 1.5 }, { "stand", 0.8 }, { "bike_rack", 0.8 }, { "cart", 0.6 } },
	{ { "picnic", 2 }, { "bench", 2 }, { "bin", 1 } }, { { "pallets", 1 }, { "barrels", 1 } },
};
const double LOT_P[CTX] = { 0.3, 0.08, 0.08, 0.04, 0.08, 0.25, 0.08, 0.004 };
const Table DECALS[CTX] = {
	{ { "oil", 4 }, { "tyre", 3 }, { "crack", 2 }, { "weeds", 2 }, { "litter", 1 }, { "drain", 0.5 } }, { { "litter", 3 }, { "crack", 2 }, { "oil", 1.5 }, { "drain", 1.5 }, { "weeds", 0.5 } },
	{ { "oil", 2.5 }, { "crack", 2.5 }, { "weeds", 2 }, { "litter", 2 }, { "tyre", 1 }, { "drain", 1 } }, { { "weeds", 3 }, { "crack", 2 }, { "dirt", 2 }, { "oil", 1 }, { "flowers", 1 }, { "litter", 0.5 } },
	{ { "crack", 2 }, { "weeds", 2 }, { "litter", 1 }, { "drain", 1 } }, { { "litter", 3 }, { "crack", 1 }, { "drain", 1.5 }, { "weeds", 0.5 } },
	{ { "dirt", 4 }, { "flowers", 3 }, { "leaves", 3 } }, { { "dirt", 3 }, { "flowers", 1 }, { "leaves", 1 } },
};
const double DECAL_P[CTX] = { 0.4, 0.3, 0.35, 0.25, 0.22, 0.3, 0.2, 0.08 };
struct DecalSize { const char *name; double lo, hi; };
const DecalSize DECAL_SIZE[] = { { "oil", 1.2, 3 }, { "tyre", 1, 4 }, { "crack", 1.2, 3 }, { "weeds", 0.7, 1.6 }, { "litter", 0.6, 1.3 }, { "drain", 0.6, 0.9 }, { "dirt", 1.5, 3.5 }, { "flowers", 1, 2.4 }, { "leaves", 1.5, 3 } };

struct Props {
	Gen &g;
	Places &pl;
	const double half = g.net.half, dens = jmax(0, g.o.prop_density);
	const int max_props = int(mround(6000 * jmin(2, dens))), max_decals = int(mround(9000 * jmin(2, dens)));
	int props = 0, decals = 0;
	Buckets<const Cover *> covers{ 50 }, uses{ 50 }, urban{ 50 };
	Buckets<const Tri *> plaza{ 25 };
	Buckets<Spot> occ{ 4 };

	Props(Gen &g, Places &pl) : g(g), pl(pl) {
		for (const Cover &c : g.covers) if (c.area > 1) covers.add(bounds(c.outer), &c);
		for (const Cover &c : g.uses) if (c.area > 1) uses.add(bounds(c.outer), &c);
		for (const Cover &c : g.urban) urban.add(bounds(c.outer), &c);
		for (const Tri &t : g.plaza) { Bounds b; for (const Pt *q : { &t.a, &t.b, &t.c }) b.add(q->x, q->y); plaza.add(b, &t); }
		const std::vector<double> &P = g.out.points;
		for (size_t k = 0; k < P.size(); k += 3) occ.put(P[k], P[k + 1], { P[k], P[k + 1], P[k + 2] + 0.4 });
	}
	static const Cover *smallest(const std::vector<const Cover *> &list, C2 p) {
		const Cover *best = nullptr;
		for (const Cover *c : list) if ((!best || c->area < best->area) && in_area(*c, p.x, p.y)) best = c;
		return best;
	}
	const Cover *cover_at(C2 p) const { return smallest(covers.at(p.x, p.y), p); }
	const Cover *use_at(C2 p) const { return smallest(uses.at(p.x, p.y), p); }
	bool in_urban(C2 p) const { for (const Cover *c : urban.at(p.x, p.y)) if (in_area(*c, p.x, p.y)) return true; return false; }
	bool plaza_at(C2 p, double &h) const {
		for (const Tri *t : plaza.at(p.x, p.y)) {
			const Pt &A = t->a, &B = t->b, &D = t->c;
			const double den = (B.y - D.y) * (A.x - D.x) + (D.x - B.x) * (A.y - D.y);
			if (std::fabs(den) < 1e-9) continue;
			const double l1 = ((B.y - D.y) * (p.x - D.x) + (D.x - B.x) * (p.y - D.y)) / den, l2 = ((D.y - A.y) * (p.x - D.x) + (A.x - D.x) * (p.y - D.y)) / den, l3 = 1 - l1 - l2;
			if (l1 >= 0 && l2 >= 0 && l3 >= 0) { h = A.h * l1 + B.h * l2 + D.h * l3 + 0.02; return true; }
		}
		return false;
	}
	Ctx ctx_at(C2 p) const {
		double h;
		if (plaza_at(p, h)) return Plaza;
		if (const Cover *c = cover_at(p)) return c->cls == "park" || c->cls == "grass" ? Park : None;
		const Cover *use = use_at(p);
		const Str u = use ? Str(use->cls) : Str();
		if (u.in({ "industrial", "railway", "military" })) return Industrial;
		if (u.in({ "commercial", "retail" })) return Commercial;
		if (u == "residential") return Residential;
		if (u.in({ "education", "civic" })) return Civic;
		return in_urban(p) ? Urban : Rural;
	}
	double height_at(double x, double y) const { double h; return plaza_at({ x, y }, h) ? h : g.ground.sample(x, y); }
	bool occupied(double x, double y, double r) const {
		const int R = int(std::ceil((r + 4) / 4));
		for (int i = -R; i <= R; i++) for (int j = -R; j <= R; j++) for (const Spot &c : occ.at(x, y, i, j)) if (jhypot(c.x - x, c.y - y) < r + c.r) return true;
		return false;
	}
	Item make(const char *name, Stream &r) const {
		const std::string_view n(name);
		if (n == "bench") return bench();
		if (n == "bin") return bin();
		if (n == "city_light") return city_light();
		if (n == "wheelies") return wheelies(r);
		if (n == "dumpster") return dumpster(r);
		if (n == "container") return container(r);
		if (n == "pallets") return pallets(r);
		if (n == "crates") return crates(r);
		if (n == "barrels") return barrels(r);
		if (n == "cones") return cones(r);
		if (n == "planter") return planter(r);
		if (n == "bike_rack") return bike_rack(r, g.o.parked_vehicles);
		if (n == "picnic") return picnic();
		if (n == "vending") return vending(r);
		if (n == "stand") return g.o.kiosks > 0 ? kiosk(r) : stand(r);
		return cart(r);
	}
	// clear: distance to keep from ways, negative for the default.
	bool place(const Item &item, C2 c, V2 u, V2 n, double clear = -1) {
		if (props >= max_props) return false;
		const int m = int(jmax(1, std::ceil(item.len / item.wid)));      // circles covering the rectangle
		const double step = item.len / m, r = jhypot(step, item.wid) / 2;
		std::vector<Spot> cs;
		for (int i = 0; i < m; i++) { const C2 q = at(c, u, (i - (m - 1) / 2.0) * step); cs.push_back({ q.x, q.y, r }); }
		const bool tight = clear <= -100;                // chairs at a table
		for (const Spot &q : cs) {
			if (std::fabs(q.x) > half - q.r - 1 || std::fabs(q.y) > half - q.r - 1) return false;
			if (pl.in_building(q.x, q.y, q.r + 0.2) || pl.near_way(q.x, q.y, clear < 0 ? q.r + 0.4 : clear) || pl.on_bare(q.x, q.y) || occupied(q.x, q.y, tight ? item.wid * 0.4 : q.r)) return false;
		}
		for (int a : { -1, 1 }) for (int b : { -1, 1 }) { const C2 q = at(at(c, u, a * item.len / 2), n, b * item.wid / 2); if (pl.near_way(q.x, q.y, clear < 0 ? 0.4 : clear)) return false; }
		// Flat enough, and all on the same kind of surface.
		double lo = height_at(c.x, c.y), hi = lo;
		for (const Pt &q : corners(c.x, c.y, u, item.len, item.wid)) { const double h = height_at(q.x, q.y); lo = jmin(lo, h); hi = jmax(hi, h); }
		if (hi - lo > 0.25 + 0.06 * jmax(item.len, item.wid)) return false;
		Maker mk{ g, g.feat("prop", item.kind) };
		item.build(mk, c, u, n, lo);
		if (item.seats) item.seats(c, u, n, lo, g.out.seats);
		for (Spot q : cs) { if (tight) q.r = item.wid * 0.45; occ.put(q.x, q.y, q); }
		if (item.len > 1.25 * item.wid) {       // a capsule along the long side; round things a circle
			const C2 a = at(c, u, -item.len / 2 + item.wid / 2), b = at(c, u, item.len / 2 - item.wid / 2);
			g.out.lines.push_back({ { float(a.x), float(a.y), float(b.x), float(b.y) }, item.wid, -1 });
		} else g.out.points.insert(g.out.points.end(), { c.x, c.y, jmax(item.len, item.wid) / 2 });
		if (item.kind == std::string_view("food_stand")) g.out.neon.insert(g.out.neon.end(), { c.x + n.x * 2.4, c.y + n.y * 2.4, lo, double(item.colour) });
		props++;
		return true;
	}

	void walls() {
		for (const Footprint &fp : g.net.footprints) {
			if (fp.part || fp.outer.size() < 3) continue;
			Pts ring = fp.outer;
			if (!(polygon_area(ring) >= 0)) std::reverse(ring.begin(), ring.end());
			for (size_t i = 0; i < ring.size(); i++) {
				const Pt &a = ring[i], &b = ring[(i + 1) % ring.size()];
				const double L = jhypot(b.x - a.x, b.y - a.y);
				if (L < 4) continue;
				Stream r(double(fp.osm.id), double(i), 11);
				const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L }, out{ t.y, -t.x };
				const C2 m = at(C2{ a.x, a.y }, t, L * (0.2 + 0.6 * r())), probe = at(m, out, 1.6);
				if (pl.near_way(probe.x, probe.y, 4)) continue;          // the street front stays clear
				const Ctx c = ctx_at(probe);
				if (c == None || r() > WALL_P[c] * dens * jmin(1.5, L / 12)) continue;
				const Item item = make(weighted(r, WALL[c]), r);
				if (item.len > L - 0.5) continue;
				place(item, at(m, out, item.wid / 2 + 0.15), t, out);
			}
		}
	}
	void paths() {
		for (const Edge &e : g.net.path.edges) {
			if (e.prof.sidewalk || e.prof.cls == "steps" || e.pts.size() < 2) continue;
			Stream r(double(e.way_ids[0]), double(e.pts.size()), 23);
			double acc = 0, next = 6 + r() * 14;
			int side = r() < 0.5 ? 1 : -1;
			for (size_t k = 0; k + 1 < e.pts.size(); k++) {
				const Pt &a = e.pts[k], &b = e.pts[k + 1];
				const double L = jhypot(b.x - a.x, b.y - a.y);
				if (L < 1e-6) continue;
				const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L };
				while (next <= acc + L) {
					const C2 p = at(C2{ a.x, a.y }, t, next - acc);
					side = -side;
					const V2 n{ -t.y * side, t.x * side }, in{ -n.x, -n.y };          // away from the path
					const double off = e.prof.width / 2 + 0.75;
					const Ctx c = ctx_at(at(p, n, off + 1));
					const double P = c == Park ? 0.75 : c == Plaza ? 0.6 : c == Civic || c == Commercial ? 0.45 : c == Urban ? 0.4 : c == Residential ? 0.35 : 0;
					if (r() < P * dens) {
						const Item b = bench();
						const C2 q = at(p, n, off + b.wid / 2);
						if (place(b, q, t, in, 0.3) && r() < 0.5) place(bin(), at(q, t, 1.4), t, n, 0.3);
						if (c == Park && r() < 0.15) place(picnic(), at(p, n, off + 4.5), t, n);
						if ((c == Plaza || c == Commercial || c == Urban) && r() < 0.08) place(cart(r), at(p, n, off + 1.6), t, in, 0.3);
					}
					next += c == Park ? 24 : c == Plaza ? 18 : 32;
				}
				acc += L;
			}
		}
	}
	void curbs() {
		for (const Edge &e : g.net.road.edges) for (int side : { 1, -1 }) {
			const Walk &sw = side > 0 ? e.prof.left : e.prof.right;
			const double hw = side > 0 ? e.prof.hwL : e.prof.hwR;
			if (!sw.has || e.pts.size() < 2) continue;
			Stream r(double(e.way_ids[0]), side + 2, 37);
			double acc = 0, next = 10 + r() * 30;
			for (size_t k = 0; k + 1 < e.pts.size(); k++) {
				const Pt &a = e.pts[k], &b = e.pts[k + 1];
				const double L = jhypot(b.x - a.x, b.y - a.y);
				if (L < 1e-6) continue;
				const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L }, n{ -t.y * side, t.x * side };
				while (next <= acc + L) {
					const C2 p = at(C2{ a.x, a.y }, t, next - acc);
					next += 40;
					const double edge = hw + sw.width + 0.35;
					const Ctx c = ctx_at(at(p, n, edge + 2));
					if (c == None || CURB[c].empty() || r() > CURB_P[c] * dens) continue;
					Table list = CURB[c];
					if (g.o.adverts && (c == Commercial || c == Urban || c == Plaza)) list.push_back({ "city_light", 3.5 });
					const Item item = make(weighted(r, list), r);
					place(item, at(p, n, edge + item.wid / 2), t, { -n.x, -n.y }, 0.2);
				}
				acc += L;
			}
		}
	}
	// Hydrants, now on this side of the street, now on that.
	void hydrants() {
		for (const Edge &e : g.net.road.edges) {
			if (e.pts.size() < 2) continue;
			Stream r(double(e.way_ids[0]), 5, 43);
			double acc = 0, next = 12 + r() * 50;
			int side = r() < 0.5 ? 1 : -1;
			for (size_t k = 0; k + 1 < e.pts.size(); k++) {
				const Pt &a = e.pts[k], &b = e.pts[k + 1];
				const double L = jhypot(b.x - a.x, b.y - a.y);
				if (L < 1e-6) continue;
				const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L };
				while (next <= acc + L) {
					const Walk &sw = side > 0 ? e.prof.left : e.prof.right;
					const V2 n{ -t.y * side, t.x * side };
					if (sw.has) place({ "fire_hydrant", 0.5, 0.5, [](Maker &m, C2 c, V2, V2, double h) { hydrant(m.g.ms, "furniture", c.x, c.y, h, m.f); }, {} }, at(at(C2{ a.x, a.y }, t, next - acc), n, (side > 0 ? e.prof.hwL : e.prof.hwR) + sw.width + 0.6), t, { -n.x, -n.y }, 0.2);
					next += 60 + 30 * r(); side = -side;
				}
				acc += L;
			}
		}
	}
	// Cabinets of the power and telephone companies: hardly anyone maps them, every street has them.
	void cabinets() {
		for (const Edge &e : g.net.road.edges) {
			if (e.pts.size() < 2) continue;
			Stream r(double(e.way_ids[0]), 7, 47);
			double acc = 0, next = 25 + r() * 90;
			for (size_t k = 0; k + 1 < e.pts.size(); k++) {
				const Pt &a = e.pts[k], &b = e.pts[k + 1];
				const double L = jhypot(b.x - a.x, b.y - a.y);
				if (L < 1e-6) continue;
				const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L };
				while (next <= acc + L) {
					const int side = r() < 0.5 ? 1 : -1;
					const double id = std::floor(r() * 1e6);
					const Walk &sw = side > 0 ? e.prof.left : e.prof.right;
					const V2 n{ -t.y * side, t.x * side };
					if (sw.has) place({ "street_cabinet", 1.4, 0.5, [=](Maker &m, C2 c, V2 u, V2 n, double h) { Barrier row; street_object(m.g, "street_cabinet", c.x, c.y, h, u, n, Tags(), m.f, id, row); }, {} }, at(at(C2{ a.x, a.y }, t, next - acc), n, (side > 0 ? e.prof.hwL : e.prof.hwR) + sw.width + 0.45), t, { -n.x, -n.y }, 0.1);
					next += 90 + 80 * r();
				}
				acc += L;
			}
		}
	}
	// Behind the houses, wall by wall, more than one thing at a time.
	void yards() {
		static const Table YARD[CTX] = {
			{ { "tyres", 3 }, { "cable_drum", 2 }, { "skip", 2 }, { "gas_bottles", 2 }, { "planks", 2 }, { "wreck", 1.6 }, { "pallets", 2 }, { "barrels", 2 } },
			{ { "skip", 1.5 }, { "junk", 1 }, { "pallets", 2 }, { "crates", 3 }, { "gas_bottles", 1.5 }, { "wheelies", 2 } }, { { "junk", 2 }, { "crates", 2 }, { "wheelies", 2 }, { "skip", 1 }, { "gas_bottles", 1 }, { "planks", 1 }, { "tyres", 0.7 } },
			{ { "junk", 2 }, { "planks", 1 }, { "wheelies", 2 }, { "tyres", 0.6 }, { "cable_drum", 0.6 }, { "skip", 0.4 }, { "wreck", 0.15 } }, {}, {}, {}, { { "planks", 2 }, { "tyres", 1 }, { "wreck", 0.4 }, { "cable_drum", 1 } },
		};
		static const double YARD_P[CTX] = { 0.75, 0.45, 0.4, 0.22, 0, 0, 0, 0.12 };
		for (const Footprint &fp : g.net.footprints) {
			if (fp.part || fp.outer.size() < 3) continue;
			Pts ring = fp.outer;
			if (!(polygon_area(ring) >= 0)) std::reverse(ring.begin(), ring.end());
			for (size_t i = 0; i < ring.size(); i++) {
				const Pt &a = ring[i], &b = ring[(i + 1) % ring.size()];
				const double L = jhypot(b.x - a.x, b.y - a.y);
				if (L < 6) continue;
				Stream r(double(fp.osm.id), double(i), 61);
				const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L }, out{ t.y, -t.x };
				for (double s = 1 + r() * 3; s < L - 2 && !stopped();) {
					const double left = s;
					s += 7 + r() * 9;
					const C2 m = at(C2{ a.x, a.y }, t, left + 1), probe = at(m, out, 1.6);
					const double gate = r(), jut = r();
					if (pl.near_way(probe.x, probe.y, 3)) continue;
					const Ctx c = ctx_at(probe);
					if (c == None || YARD[c].empty() || gate > YARD_P[c] * dens) continue;
					const char *kind = weighted(r, YARD[c]);
					const std::string_view k(kind);
					const Item item = k == "tyres" ? tyres(r) : k == "cable_drum" ? cable_drum(r) : k == "skip" ? skip(r) : k == "junk" ? junk(r) : k == "gas_bottles" ? gas_bottles(r) : k == "planks" ? planks(r) : k == "wreck" ? wreck(r) : make(kind, r);
					if (left + item.len > L) continue;
					place(item, at(at(C2{ a.x, a.y }, t, left + item.len / 2), out, item.wid / 2 + 0.15 + 0.5 * jut * jut), t, out);
				}
			}
		}
	}
	void lots() {
		const double cell = jmax(12, half / 80);
		for (double gx = -half; gx < half && !stopped(); gx += cell) for (double gy = -half; gy < half; gy += cell) {
			Stream r(mround(gx * 10), mround(gy * 10), 41);
			const double gate = r();
			if (gate > 0.32 * dens) continue;     // cheap reject before the context
			const double x = gx + cell * (0.15 + 0.7 * r()), y = gy + cell * (0.15 + 0.7 * r());
			const Ctx c = ctx_at({ x, y });
			if (c == None || gate > LOT_P[c] * dens) continue;
			double yaw = 0, bd = 40;
			bool dir = false;
			for (auto *it : pl.ways.query(x, y, 40)) {
				const double dx = it->b.x - it->a.x, dy = it->b.y - it->a.y, l2 = dx * dx + dy * dy;
				if (l2 < 1e-9) continue;
				const double s = jmax(0, jmin(1, ((x - it->a.x) * dx + (y - it->a.y) * dy) / l2)), d = jhypot(it->a.x + dx * s - x, it->a.y + dy * s - y);
				if (d < bd) { bd = d; yaw = fd::atan2(dy, dx); dir = true; }
			}
			if (!dir) yaw = r() * PI;
			const V2 u{ fd::cos(yaw), fd::sin(yaw) }, n{ -u.y, u.x };
			const char *kind = weighted(r, LOT[c]);
			if (kind == std::string_view("container")) {
				const int k = 2 + r.below(3);
				for (int i = 0; i < k; i++) place(container(r), at(C2{ x, y }, n, i * 2.7), u, n);
			} else {
				const Item item = make(kind, r);
				place(item, { x, y }, u, r() < 0.5 ? n : V2{ -n.x, -n.y });
			}
		}
	}
	void ground_decals() {
		const double cell = jmax(5, half / 110);
		for (double gx = -half; gx < half && !stopped(); gx += cell) for (double gy = -half; gy < half; gy += cell) {
			if (decals >= max_decals) return;
			Stream r(mround(gx * 10), mround(gy * 10), 53);
			const double gate = r();
			if (gate > 0.4 * dens) continue;
			const double x = gx + cell * r(), y = gy + cell * r();
			const Ctx c = ctx_at({ x, y });
			if (c == None || gate > DECAL_P[c] * dens) continue;
			const std::string_view kind = weighted(r, DECALS[c]);
			const DecalSize *sz = DECAL_SIZE;
			while (kind != sz->name) sz++;
			const double size = sz->lo + (sz->hi - sz->lo) * r(), L = kind == "tyre" ? size * 2.4 : size, W = size, R = jhypot(L, W) / 2;
			if (std::fabs(x) > half - R || std::fabs(y) > half - R) continue;
			if (pl.in_building(x, y, R) || pl.near_way(x, y, R + 0.2) || pl.on_bare(x, y) || occupied(x, y, 0.1)) continue;
			const double a = r() * PI * 2;
			double ph = 0;
			const bool plz = plaza_at({ x, y }, ph);
			// Just above the topmost draped layer here.
			const Cover *cv = cover_at({ x, y }), *us = use_at({ x, y });
			const double lift = g.ground.lift(std::max({ 0.2, cv ? cover_z(cv->cls) : 0, us ? use_z(us->cls) : 0 }) + 0.4);
			const bool grass = kind == "dirt" || kind == "flowers" || kind == "leaves";
			MeshBuf &buf = g.ms.get(grass ? "landcover" : "landuse_paved", "decal_" + std::string(kind));
			const int f = g.feat("decal", std::string(kind));
			const Pts cs = corners(x, y, { fd::cos(a), fd::sin(a) }, L, W);
			int v[4];
			for (int i = 0; i < 4; i++) v[i] = buf.v(cs[i].x, cs[i].y, plz ? ph + 0.012 : g.ground.sample(cs[i].x, cs[i].y) + lift, i == 0 || i == 3, i < 2);
			buf.t_up(v[0], v[1], v[2], f); buf.t_up(v[0], v[2], v[3], f);
			decals++;
		}
	}
};

} // namespace

void put_things(Gen &g, Places &pl, const std::vector<Thing> &list) {
	if (list.empty() || !g.o.props) return;
	Props p(g, pl);
	for (const Thing &t : list) {
		Stream r(mround(t.x * 10), mround(t.y * 10), 71);
		const std::string_view k(t.kind);
		const V2 u{ fd::cos(t.yaw), fd::sin(t.yaw) };
		const int tone = t.tone < 0 ? r.below(1000) : t.tone;
		const Item item = k == "cafe_table" ? cafe_table(tone) : k == "cafe_chair" ? cafe_chair(tone) : k == "parasol" ? parasol(tone) : k == "menu_board" ? menu_board(tone) : k == "caravan" ? caravan(tone) : k == "tent" ? tent(tone) : k == "lounger" ? lounger(tone) : k == "taxi_sign" ? taxi_sign() : k == "picnic" ? picnic() :
			k == "cable_drum" ? cable_drum(r) : k == "skip" ? skip(r) : k == "gas_bottles" ? gas_bottles(r) : k == "planks" ? planks(r) : k == "bricks" ? bricks(r) : k == "mixer" ? mixer(r) : k == "toilet" ? toilet(r) : p.make(t.kind, r);
		p.place(item, { t.x, t.y }, u, { -u.y, u.x }, t.clear);
	}
}

void emit_props(Gen &g, Places &places) {
	Props p(g, places);
	if (p.dens == 0) return;
	p.walls();
	p.paths();
	p.curbs();
	if (g.o.hydrants) p.hydrants();
	if (g.o.street_objects) p.cabinets();
	p.lots();
	if (g.o.scenery) p.yards();
	p.ground_decals();
}

} // namespace osmcore::gen
