// Works, ports, power stations and big shops (option works; the web edition has none of it):
// chimneys, silos, tanks, cooling towers, masts, cranes and wind turbines from the map, and what
// belongs to the halls: docks with trailers, saw-tooth roofs, vents, silos, entrances, containers.
#include "kit.h"

namespace osmcore::gen {
namespace {
enum Light { White, Blue, Green, Red, Warning, Strobe, Beacon, Amber };     // works.gd knows them
bool on_ground(const Tags &t) { return t["location"] != "underground" && t["location"] != "indoor" && t["location"] != "roof" && !(parse_float(t["layer"].or_("0")) < 0); }

struct Site {
	Gen &g;
	Places &pl;
	const HeightFn &surface;
	std::vector<V2> stacks;

	bool inside(double x, double y, double r = 0) const { return std::fabs(x) < g.net.half - 1 - r && std::fabs(y) < g.net.half - 1 - r; }
	void lamp(double x, double y, double h, Light k) { g.out.work_lights.insert(g.out.work_lights.end(), { x, y, h, double(k) }); }
	void keep(Pts p) { g.work_footprints.push_back(std::move(p)); pl.buildings.add(bounds(g.work_footprints.back()), &g.work_footprints.back()); }
	void post(double x, double y, double r) { g.out.points.insert(g.out.points.end(), { x, y, r }); }
	// Nothing there within r?
	bool free(double x, double y, double r) { return inside(x, y, r) && !pl.near_way(x, y, r + 0.6) && !pl.in_building(x, y, r + 0.4) && !pl.on_bare(x, y); }
	bool free_box(double x, double y, V2 u, double L, double W) {
		for (double a = -0.5; a <= 0.51; a += 0.25) for (double b = -0.5; b <= 0.51; b += 0.5) if (!free(x + u.x * a * L - u.y * b * W, y + u.y * a * L + u.x * b * W, 0.4)) return false;
		return true;
	}
	void plume(double x, double y, double top, double r, bool steam) { g.out.stacks.insert(g.out.stacks.end(), { x, y, top, r, steam ? 1. : 0. }); }

	void chimney(double x, double y, double h, double H, double r, int f, double id) {
		const Kit k{ g.ms, "building", f };
		const bool brick = H < 45 && hash2(id, 5) < 0.55;
		const double r1 = r * (brick ? 0.62 : 0.72);
		auto R = [&](double z) { return r + (r1 - r) * z / H; };
		const char *body = brick ? "chimney" : "concrete";
		if (H >= 45) {                          // red and white, for those who fly
			const double band = H * 0.055, from = H - band * 5;
			k.tube(body, x, y, r, R(from), h - 0.3, h + from, false);
			for (int i = 0; i < 5; i++) k.tube(i % 2 ? "paint_white" : "paint_red", x, y, R(from + band * i), R(from + band * (i + 1)), h + from + band * i, h + from + band * (i + 1), false);
			for (double z : { H * 0.5, H * 0.985 }) for (int s = 0; s < 4; s++) { const double a = PI / 2 * s + 0.4; lamp(x + fd::cos(a) * (R(z) + 0.25), y + fd::sin(a) * (R(z) + 0.25), h + z, Warning); }
			for (double z : { H * 0.5, H - 1.6 }) { const Kit p{ g.ms, "pole", f }; p.tube("steel", x, y, R(z) + 0.1, R(z) + 1.0, h + z - 0.5, h + z - 0.4, true); }
		} else {
			k.tube(body, x, y, r, r1, h - 0.3, h + H, false);
			if (brick) { k.tube("chimney", x, y, r1 + 0.05, r1 + 0.22, h + H - 1.3, h + H - 0.9, false); k.tube("chimney", x, y, r1 + 0.22, r1 + 0.18, h + H - 0.9, h + H, false); }
			for (double z = 6; z < H - 2; z += 7) k.tube("steel", x, y, R(z) + 0.04, R(z) + 0.04, h + z, h + z + 0.16, false);
		}
		k.tube("soot", x, y, r1 * 1.01, r1 * 1.01, h + H - 0.5, h + H, false);
		k.m("soot").face(Kit::ring(x, y, r1 * 0.98, h + H - 0.05, Kit::sides(r1)), pt(0, 0, 1), f);
		// A ladder in its cage.
		const Kit p{ g.ms, "pole", f };
		p.rod("steel", pt(x + r + 0.12, y - 0.22, h + 2.5), pt(x + r1 + 0.12, y - 0.22, h + H), 0.05, 3); p.rod("steel", pt(x + r + 0.12, y + 0.22, h + 2.5), pt(x + r1 + 0.12, y + 0.22, h + H), 0.05, 3);
		plume(x, y, h + H, r1, false);
		stacks.push_back({ x, y });
		keep(Kit::ring(x, y, r + 0.3, 0, 8));
	}
	void cooling(double x, double y, double h, double H, double r, int f) {
		const Kit k{ g.ms, "building", f };
		std::vector<Span> P;
		const double leg = jmin(6, H * 0.08);
		for (int i = 0; i <= 14; i++) { const double t = i / 14.0, z = leg + (H - leg) * t, q = (t - 0.78) / 0.62; P.push_back({ r * 0.58 * std::sqrt(1 + q * q * 1.35), h + z }); }
		k.lathe("concrete", x, y, P, 28);
		k.m("soot").face(Kit::ring(x, y, P.back().first * 0.97, h + H - 0.1, 28), pt(0, 0, 1), f);
		k.tube("soot", x, y, P[0].first * 0.95, P[0].first * 0.95, h - 0.2, h + leg, false, 28);
		for (int i = 0; i < 28; i++) { const double a = PI * 2 * i / 28, b = a + PI / 28, q = P[0].first; for (double s : { b, a - PI / 28 }) k.rod("concrete", pt(x + fd::cos(a) * (q + 0.6), y + fd::sin(a) * (q + 0.6), h - 0.2), pt(x + fd::cos(s) * q, y + fd::sin(s) * q, h + leg + 0.2), 0.5); }
		for (int s = 0; s < 6; s++) lamp(x + fd::cos(s) * P.back().first, y + fd::sin(s) * P.back().first, h + H + 0.4, Warning);
		plume(x, y, h + H - 2, P.back().first * 0.8, true);
		keep(Kit::ring(x, y, P[0].first + 1, 0, 16));
	}
	void silo(double x, double y, double h, double H, double r, int f, const char *mat = "steel_light") {
		const Kit k{ g.ms, "building", f };
		k.tube(mat, x, y, r, r, h - 0.2, h + H, false); k.tube("steel", x, y, r + 0.05, 0.4, h + H, h + H + r * 0.45);
		for (double z = 2.5; z < H; z += 3.2) k.tube("steel", x, y, r + 0.04, r + 0.04, h + z, h + z + 0.12, false);
		const Kit p{ g.ms, "pole", f };
		p.rod("steel", pt(x + r + 0.1, y, h + H * 0.02), pt(x + r + 0.1, y, h + H + r * 0.2), 0.12, 6);
		keep(Kit::ring(x, y, r + 0.3, 0, 8));
	}
	void tank(double x, double y, double h, double H, double r, int f, double id) {
		const Kit k{ g.ms, "building", f }, p{ g.ms, "pole", f };
		const char *c = hash2(id, 9) < 0.7 ? "steel_white" : "steel_light";
		k.tube("concrete", x, y, r + 0.5, r + 0.5, h - 0.2, h + 0.25); k.tube(c, x, y, r, r, h + 0.2, h + H, false); k.tube(c, x, y, r, 0.3, h + H, h + H + r * 0.13);
		k.tube("steel", x, y, r + 0.05, r + 0.05, h + H - 0.25, h + H, false);
		// The stairs wind around it.
		const int n = std::max(6, int(H / 0.8));
		Pt last;
		for (int i = 0; i <= n; i++) {
			const double a = i * jmin(0.35, 1.1 / r), q = r + 0.55;
			const Pt s = pt(x + fd::cos(a) * q, y + fd::sin(a) * q, h + 0.2 + H * i / n);
			if (i) { p.rod("stair_steel", last, s, 0.45); p.rod("steel", pt(last.x, last.y, last.h + 1), pt(s.x, s.y, s.h + 1), 0.05, 3); }
			last = s;
		}
		for (int i = 0; i < 20; i++) { const double a = PI * 2 * i / 20, b = PI * 2 * (i + 1) / 20; p.rod("steel", pt(x + fd::cos(a) * r, y + fd::sin(a) * r, h + H + 1), pt(x + fd::cos(b) * r, y + fd::sin(b) * r, h + H + 1), 0.05, 3); p.rod("steel", pt(x + fd::cos(a) * r, y + fd::sin(a) * r, h + H), pt(x + fd::cos(a) * r, y + fd::sin(a) * r, h + H + 1), 0.05, 3); }
		keep(Kit::ring(x, y, r + 0.6, 0, 12));
	}
	void gasometer(double x, double y, double h, double H, double r, int f) {
		const Kit k{ g.ms, "building", f }, p{ g.ms, "pole", f };
		const double fill = H * 0.62;
		k.tube("steel_blue", x, y, r - 0.8, r - 0.8, h - 0.2, h + fill, false, 24); k.tube("steel_blue", x, y, r - 0.8, 0.5, h + fill, h + fill + r * 0.12, true, 24);
		const int n = 16;
		for (int i = 0; i < n; i++) {
			const double a = PI * 2 * i / n, b = PI * 2 * (i + 1) / n;
			const Pt A = pt(x + fd::cos(a) * r, y + fd::sin(a) * r), B = pt(x + fd::cos(b) * r, y + fd::sin(b) * r);
			p.rod("steel", at_h(A, h - 0.2), at_h(A, h + H), 0.45);
			for (double z : { 0.34, 0.67, 1.0 }) p.rod("steel", at_h(A, h + H * z), at_h(B, h + H * z), 0.3);
			p.rod("steel", at_h(A, h + H * 0.67), at_h(B, h + H), 0.12, 3); p.rod("steel", at_h(B, h + H * 0.67), at_h(A, h + H), 0.12, 3);
		}
		keep(Kit::ring(x, y, r + 0.5, 0, 16));
	}
	void water_tower(double x, double y, double h, double H, double r, int f, double id) {
		const Kit k{ g.ms, "building", f };
		if (hash2(id, 3) < 0.5) {               // a mushroom of concrete
			k.lathe("concrete", x, y, { { r * 0.5, h - 0.2 }, { r * 0.32, h + H * 0.2 }, { r * 0.32, h + H * 0.6 }, { r, h + H * 0.82 }, { r, h + H * 0.95 }, { r * 0.2, h + H } });
		} else {                                // a drum on brick
			k.tube("chimney", x, y, r * 0.72, r * 0.62, h - 0.2, h + H * 0.66, false); k.tube("concrete", x, y, r * 0.62, r, h + H * 0.66, h + H * 0.7, false);
			k.tube("steel_light", x, y, r, r, h + H * 0.7, h + H * 0.9, false); k.tube("roof_sheet", x, y, r + 0.3, 0.3, h + H * 0.9, h + H);
		}
		keep(Kit::ring(x, y, r * 0.75, 0, 10));
	}
	void mast(double x, double y, double h, double H, int f, double id) {
		const Kit p{ g.ms, "pole", f };
		const double w = std::clamp(H * 0.05, 0.7, 4.0);
		if (H < 16) p.tube("steel", x, y, 0.22, 0.12, h - 0.2, h + H);
		else p.lattice("paint_red", "paint_white", x, y, { 1, 0 }, w * 2, w * 0.6, h - 0.2, h + H, jmax(3, H / 9), jmax(0.1, w * 0.09));
		p.tube("steel", x, y, 0.06, 0.04, h + H, h + H + jmin(6, H * 0.12));
		for (int i = 0; i < (H > 25 ? 5 : 3); i++) {       // dishes and panels
			const double a = hash2(id, i + 20) * PI * 2, z = H * (0.62 + 0.09 * i), o = w * (1 - z / H) + w * 0.5 + 0.3;
			if (i % 2) { const V2 d{ fd::cos(a), fd::sin(a) }; const Pt c = pt(x + d.x * o, y + d.y * o, h + z); p.rod("steel_white", c, pt(c.x + d.x * 0.35, c.y + d.y * 0.35, c.h), jmin(1.8, 0.5 + w * 0.4), 10); p.m("steel_white").face(dish(pt(c.x + d.x * 0.35, c.y + d.y * 0.35, c.h), d, jmin(0.9, 0.25 + w * 0.2)), pt(d.x, d.y, 0), f); }
			else for (int s = 0; s < 3; s++) { const double b = a + s * PI * 2 / 3; p.box("steel_white", x + fd::cos(b) * o, y + fd::sin(b) * o, { fd::cos(b), fd::sin(b) }, 0.14, 0.32, h + z - 1, h + z + 1); }
		}
		if (H > 30) { lamp(x, y, h + H + 1, Warning); lamp(x, y, h + H * 0.5, Warning); }
		post(x, y, H < 16 ? 0.3 : w);
	}
	// Floodlights: a pole with a crown of lamps.
	void floodlight(double x, double y, double h, double H, int f) {
		const Kit p{ g.ms, "pole", f };
		p.tube("steel_light", x, y, 0.28, 0.14, h - 0.1, h + H, true, 8); p.box("steel", x, y, { 1, 0 }, 2.2, 0.16, h + H - 0.5, h + H - 0.3); p.box("steel", x, y, { 0, 1 }, 2.2, 0.16, h + H - 0.5, h + H - 0.3);
		for (int i = 0; i < 4; i++) { const V2 d{ fd::cos(i * PI / 2), fd::sin(i * PI / 2) }; p.box("glass_lit", x + d.x * 1.1, y + d.y * 1.1, d, 0.25, 0.8, h + H - 0.75, h + H - 0.15); }
		g.out.lamps.insert(g.out.lamps.end(), { x, y, h, jmin(H, 20) });
		post(x, y, 0.35);
	}
	static Pts dish(const Pt &c, V2 d, double r) { Pts p; for (int i = 0; i < 10; i++) { const double a = PI * 2 * i / 10; p.push_back(pt(c.x - d.y * fd::cos(a) * r, c.y + d.x * fd::cos(a) * r, c.h + fd::sin(a) * r)); } return p; }

	// ---------- cranes ----------
	void tower_crane(double x, double y, double h, double H, V2 u, int f) {
		const Kit p{ g.ms, "pole", f };
		p.box("concrete", x, y, u, 4, 4, h - 0.2, h + 0.7);
		p.lattice("paint_yellow", nullptr, x, y, u, 1.8, 1.8, h + 0.6, h + H, 3, 0.16);
		const double L = H * 1.1, B = H * 0.34;
		auto at = [&](double s, double z, double o = 0) { return pt(x + u.x * s - u.y * o, y + u.y * s + u.x * o, h + H + z); };
		for (double o : { -0.6, 0.6 }) p.rod("paint_yellow", at(-B, 0.3, o), at(L, 0.3, o), 0.14);
		p.rod("paint_yellow", at(-B, 1.6), at(L, 1.3), 0.14); p.rod("steel", at(0, 6), at(L * 0.65, 1.4), 0.07, 3); p.rod("steel", at(0, 6), at(-B, 1.6), 0.07, 3);
		for (double s = -B; s < L - 1; s += 2.6) for (double o : { -0.6, 0.6 }) p.rod("paint_yellow", at(s, 0.3, o), at(s + 1.3, 1.5), 0.08, 3);
		p.lattice("paint_yellow", nullptr, x, y, u, 1.8, 0.4, h + H, h + H + 6, 3, 0.14);
		p.box("concrete", x - u.x * B, y - u.y * B, u, 2.4, 1.4, h + H - 1.6, h + H + 0.3); p.box("steel_white", x - u.y * 1.6, y + u.x * 1.6, u, 1.8, 1.4, h + H - 1.8, h + H + 0.4);
		p.rod("steel", at(L * 0.6, 0.3), at(L * 0.6, -H * 0.45), 0.06, 3); p.box("paint_yellow", x + u.x * L * 0.6, y + u.y * L * 0.6, u, 0.5, 0.5, h + H * 0.52, h + H * 0.55);
		lamp(x, y, h + H + 6.3, Warning); lamp(x + u.x * L, y + u.y * L, h + H + 1.6, Warning);
		post(x, y, 2.2);
	}
	// Along the quay: u runs with the rails, n over the water. The boom reaches out for the ships.
	void quay_crane(double x, double y, double h, V2 u, V2 n, int f, double id) {
		const Kit p{ g.ms, "pole", f };
		const char *c = hash2(id, 4) < 0.5 ? "paint_blue" : "paint_red";
		const double H = 24, half = 8, deep = 7;
		auto at = [&](double a, double b, double z) { return pt(x + u.x * a + n.x * b, y + u.y * a + n.y * b, h + z); };
		for (double a : { -half, half }) {
			for (double b : { -deep, deep }) { p.rod(c, at(a, b, 0), at(a, b, H), 1.0); const Pt q = at(a, b, 0); post(q.x, q.y, 0.9); p.box("steel", q.x, q.y, u, 3.4, 0.9, h, h + 1.1); }
			p.rod(c, at(a, -deep, 9), at(a, deep, 9), 0.8); p.rod(c, at(a, -deep, 9), at(a, deep, H), 0.45); p.rod(c, at(a, -deep, H), at(a, deep, H), 0.8);
		}
		for (double b : { -deep, deep }) for (double z : { 9.0, H }) p.rod(c, at(-half, b, z), at(half, b, z), 0.7);
		for (double a : { -2.2, 2.2 }) { p.rod(c, at(a, -deep - 13, H + 1), at(a, deep + 30, H + 1), 0.9); p.rod(c, at(a, 0, H), at(a * 0.4, 2, H + 14), 0.6); p.rod("steel", at(a * 0.4, 2, H + 14), at(a, deep + 26, H + 1.4), 0.16, 3); p.rod("steel", at(a * 0.4, 2, H + 14), at(a, -deep - 12, H + 1.4), 0.16, 3); }
		for (double b = -deep - 12; b < deep + 30; b += 5) p.rod(c, at(-2.2, b, H + 1), at(2.2, b, H + 1), 0.3);
		const double t = deep + 6 + hash2(id, 8) * 14;
		const Pt q = at(0, t, 0), w = at(0, -deep - 6, 0);
		p.box("steel_white", w.x, w.y, u, 6, 9, h + H + 1.4, h + H + 5); p.box("steel_white", q.x, q.y, u, 2.2, 2.2, h + H - 2.4, h + H + 0.4);
		for (double a : { -1.5, 1.5 }) p.rod("steel", at(a, t, H), at(a, t, 11), 0.08, 3);
		p.box("paint_yellow", q.x, q.y, u, 6.1, 2.4, h + 10.5, h + 11);
		p.box(hash2(id, 6) < 0.5 ? "container_blue" : "container_orange", q.x, q.y, u, 6.06, 2.44, h + 7.9, h + 10.5);
		lamp(at(0, 2, 0).x, at(0, 2, 0).y, h + H + 14.4, Warning); lamp(at(0, deep + 30, 0).x, at(0, deep + 30, 0).y, h + H + 1.8, Warning);
		g.out.lamps.insert(g.out.lamps.end(), { x, y, h, 18.0 });
	}
	void turbine(double x, double y, double h, double H, double R, int f, double id) {
		const Kit k{ g.ms, "building", f };
		k.tube("steel_white", x, y, H * 0.022 + 0.6, H * 0.012 + 0.4, h - 0.3, h + H, true, 14);
		const double a = hash2(17, 4) * PI * 2;       // the wind is the same for all
		g.out.movers.push_back({ "turbine", x, y, h + H + 1.2, a, R });
		k.box("steel_white", x, y, { fd::cos(a), fd::sin(a) }, H * 0.09 + 2, H * 0.03 + 1.2, h + H - 0.2, h + H + 2.6);
		lamp(x, y, h + H + 3.2, Warning);
		keep(Kit::ring(x, y, H * 0.022 + 1.4, 0, 8));
		(void)id;
	}

	// ---------- things in rows ----------
	void container(double x, double y, V2 u, double L, double z0, int f, double dice) {
		static const char *const C[] = { "container_red", "container_blue", "container_green", "container_orange", "container_grey" };
		const Kit k{ g.ms, "building", f };
		const char *c = C[int(dice * 4.999)];
		k.box(c, x, y, u, L, 2.44, z0, z0 + 2.55);
		// The doors with their bars, and the corner posts.
		const Pt e = pt(x + u.x * (L / 2 + 0.02), y + u.y * (L / 2 + 0.02));
		for (double s : { -0.95, -0.35, 0.35, 0.95 }) k.box("steel_light", e.x - u.y * s, e.y + u.x * s, u, 0.05, 0.06, z0 + 0.1, z0 + 2.45);
	}
	void container_yard(const Cover &c, int &left) {
		const int f = g.feat("building", "container", c.osm);
		const V2 u = axis(c.outer), v{ -u.y, u.x };
		Bounds b;
		for (const Pt &q : c.outer) b.add(q.x * u.x + q.y * u.y, q.x * v.x + q.y * v.y);
		const double id = double(c.osm.id);
		int col = 0;
		for (double s = b.x0 + 10; s < b.x1 - 6 && left > 0; s += 12.4 + (++col % 4 == 0 ? 11 : 0.5)) {
			int row = 0;
			for (double t = b.y0 + 5; t < b.y1 - 3 && left > 0; t += 2.6 + (++row % 5 == 0 ? 13 : 0)) {
				const double x = u.x * s + v.x * t, y = u.y * s + v.y * t, block = hash3(id, std::floor(s / 26), std::floor(t / 14));
				if (block < 0.3 || !in_area(c, x, y) || !free_box(x, y, u, 12.2, 2.5)) continue;
				const int n = int(1 + hash3(col, row, id) * 2.2 + block * 2);
				const double h = surface(x, y) - 0.05;
				for (int i = 0; i < n; i++) {
					if (hash3(col, row, i) < 0.4) for (double o : { -3.05, 3.05 }) container(x + u.x * o, y + u.y * o, u, 6.02, h + i * 2.6, f, hash3(col * 3 + (o > 0), row, i + 7));
					else container(x, y, u, 12.15, h + i * 2.6, f, hash3(col, row, i + 7));
				}
				left--;
				rows.push_back(corners(x, y, u, 12.4, 2.7));
			}
		}
		for (Pts &p : rows) keep(std::move(p));
		rows.clear();
	}
	std::vector<Pts> rows;                      // registered afterwards: they stand side by side
	static V2 axis(const Pts &ring) {           // along the longest edge
		V2 u{ 1, 0 };
		double best = 0;
		for (size_t i = 0; i < ring.size(); i++) { const Pt &a = ring[i], &b = ring[(i + 1) % ring.size()]; const double l = jhypot(b.x - a.x, b.y - a.y); if (l > best) { best = l; u = { (b.x - a.x) / l, (b.y - a.y) / l }; } }
		return u;
	}
	bool water(double x, double y) const { for (const Cover &c : g.covers) if (c.area > 2500 && Str(c.cls).in({ "water", "sea" }) && in_area(c, x, y)) return true; return false; }
	void quay(const Cover &c, int &cranes, int &ships) {
		const int f = g.feat("building", "port", c.osm);
		for (size_t i = 0; i < c.outer.size(); i++) {
			const Pt &a = c.outer[i], &b = c.outer[(i + 1) % c.outer.size()];
			const double L = jhypot(b.x - a.x, b.y - a.y);
			if (L < 40) continue;
			const V2 u{ (b.x - a.x) / L, (b.y - a.y) / L };
			for (double side : { 1.0, -1.0 }) {
				const V2 n{ -u.y * side, u.x * side };
				if (in_area(c, (a.x + b.x) / 2 + n.x, (a.y + b.y) / 2 + n.y)) continue;
				// How far is the water? The area may end short of the edge, or go beyond.
				for (double s = 25; s < L - 15; s += 85) {
					const double x = a.x + u.x * s, y = a.y + u.y * s;
					double e = NAN;
					for (double d = -14; d < 26; d += 1) if (water(x + n.x * d, y + n.y * d)) { e = d; break; }
					if (std::isnan(e) || !water(x + n.x * (e + 14), y + n.y * (e + 14))) continue;
					const double cx = x + n.x * (e - 10), cy = y + n.y * (e - 10);
					bool ok = cranes > 0;
					for (double p : { -9.0, 0.0, 9.0 }) for (double q : { -7.5, 7.5 }) ok = ok && inside(cx + u.x * p + n.x * q, cy + u.y * p + n.y * q, 1) && !pl.in_building(cx + u.x * p + n.x * q, cy + u.y * p + n.y * q, 1) && !pl.near_way(cx + u.x * p + n.x * q, cy + u.y * p + n.y * q, 1);
					if (ok) { quay_crane(cx, cy, surface(cx, cy), u, n, f, double(c.osm.id) + s); keep(corners(cx, cy, u, 21, 17)); cranes--; }
					const double sx = x + n.x * (e + 7.5), sy = y + n.y * (e + 7.5);
					bool wet = ships > 0;
					for (double p = -34; p <= 34; p += 8.5) for (double q : { -5.5, 5.5 }) wet = wet && inside(sx + u.x * p, sy + u.y * p, 8) && water(sx + u.x * p + n.x * q, sy + u.y * p + n.y * q);
					if (wet) { barge(sx, sy, u, f, double(c.osm.id) + s); ships--; }
				}
			}
		}
	}
	// A freighter for rivers with containers on it.
	void barge(double x, double y, V2 u, int f, double id) {
		const Kit k{ g.ms, "building", f };
		const double w = g.ground.sample(x, y) + g.ground.lift(7), L = 66, W = 9.5;
		auto at = [&](double a, double b, double z) { return pt(x + u.x * a - u.y * b, y + u.y * a + u.x * b, w + z); };
		auto hull = [&](const char *mat, double z0, double z1, double g0) {
			const std::vector<V2> P{ { -L / 2, -W * 0.4 }, { -L / 2 + 5, -W / 2 }, { L / 2 - 9, -W / 2 }, { L / 2 - 3, -W * 0.3 }, { L / 2, 0 }, { L / 2 - 3, W * 0.3 }, { L / 2 - 9, W / 2 }, { -L / 2 + 5, W / 2 }, { -L / 2, W * 0.4 } };
			Pts top;
			for (size_t i = 0; i < P.size(); i++) { const V2 &p = P[i], &q = P[(i + 1) % P.size()]; const Pt o = at((p.x + q.x) / 2, (p.y + q.y) / 2, 0); k.m(mat).face({ at(p.x * g0, p.y * g0, z0), at(q.x * g0, q.y * g0, z0), at(q.x, q.y, z1), at(p.x, p.y, z1) }, pt(o.x - x, o.y - y, 0), f); top.push_back(at(p.x, p.y, z1)); }
			k.m("paint_red").face(top, pt(0, 0, 1), f);
		};
		hull("paint_red", -0.3, 0.5, 0.97); hull("paint_black", 0.5, 1.9, 1);
		const Pt c = at(-L / 2 + 8, 0, 0);
		k.box("steel_white", c.x, c.y, u, 8, 7.4, w + 1.9, w + 4.4); k.box("steel_white", c.x, c.y, u, 4.5, 5, w + 4.4, w + 6.9); k.box("glass_dark", c.x, c.y, u, 4.6, 5.1, w + 5.4, w + 6.4);
		for (int i = 0; i < 6; i++) for (int j = 0; j < 3; j++) { const int n = 1 + int(hash3(id, i, j) * 2.4); const Pt q = at(-L / 2 + 18 + i * 6.3, (j - 1) * 2.55, 0); for (int z = 0; z < n; z++) container(q.x, q.y, u, 6.06, w + 1.9 + z * 2.6, f, hash3(id + i, j, z)); }
		const Pt m = at(L / 2 - 6, 0, 0);
		const Kit p{ g.ms, "pole", f };
		p.rod("steel_white", at_h(m, w + 1.9), at_h(m, w + 7), 0.14); lamp(m.x, m.y, w + 7.2, White);
	}
	// Pipes and conveyors on trestles.
	void line_above(const Way &w, bool belt, double id) {
		Pts pts;
		for (int64_t n : w.nodes) if (const Node *q = g.net.osm->nodes.find(n)) { const V2 v = g.net.proj.forward(q->lat, q->lon); pts.push_back(pt(v.x, v.y)); }
		const int f = g.feat("pole", belt ? "conveyor" : "pipeline", w.id, &w.tags);
		const Kit p{ g.ms, "pole", f };
		const double H = belt ? 7 : 5.4;
		for (size_t i = 0; i + 1 < pts.size(); i++) {
			const Pt &a = pts[i], &b = pts[i + 1];
			const double L = jhypot(b.x - a.x, b.y - a.y);
			if (L < 1 || !inside(a.x, a.y) || !inside(b.x, b.y)) continue;
			const V2 u{ (b.x - a.x) / L, (b.y - a.y) / L }, v{ -u.y, u.x };
			const double ha = surface(a.x, a.y) + H, hb = surface(b.x, b.y) + H;
			if (belt) { p.rod("container_grey", at_h(a, ha + 1.2), at_h(b, hb + 1.2), 2.4); p.rod("steel", at_h(a, ha), at_h(b, hb), 1.4); }
			else for (int k = 0; k < 3; k++) { const double o = (k - 1) * 0.8, r = k == 1 ? 0.6 : 0.4; p.rod(k == 2 ? "steel_white" : "steel_light", pt(a.x + v.x * o, a.y + v.y * o, ha + r / 2), pt(b.x + v.x * o, b.y + v.y * o, hb + r / 2), r, 8); }
			for (double s = 4; s < L; s += 12) {
				const double x = a.x + u.x * s, y = a.y + u.y * s, h = surface(x, y);
				if (pl.near_way(x, y, 1) || pl.in_building(x, y)) continue;
				for (double o : { -1.1, 1.1 }) { p.rod("steel", pt(x + v.x * o * 1.3, y + v.y * o * 1.3, h - 0.1), pt(x + v.x * o, y + v.y * o, h + H - 0.1), 0.24); post(x + v.x * o * 1.3, y + v.y * o * 1.3, 0.2); }
				p.rod("steel", pt(x - v.x * 1.4, y - v.y * 1.4, h + H - 0.1), pt(x + v.x * 1.4, y + v.y * 1.4, h + H - 0.1), 0.22);
			}
		}
		(void)id;
	}
	void substation(const Pts &ring, const Tags &t, int f, double id) {
		if (t["building"] || t["location"].in({ "indoor", "kiosk", "underground" }) || std::fabs(polygon_area(ring)) < 250) return;
		const V2 u = axis(ring), v{ -u.y, u.x };
		Bounds b;
		for (const Pt &q : ring) b.add(q.x * u.x + q.y * u.y, q.x * v.x + q.y * v.y);
		const Kit k{ g.ms, "building", f }, p{ g.ms, "pole", f };
		int n = 0;
		for (double s = b.x0 + 7; s < b.x1 - 5; s += 11) for (double r = b.y0 + 6; r < b.y1 - 5 && n < 30; r += 12) {
			const double x = u.x * s + v.x * r, y = u.y * s + v.y * r;
			if (!point_in_ring(x, y, ring) || !free(x, y, 2.6)) continue;
			const double h = surface(x, y);
			if (n++ % 3 == 0) {                 // a transformer with its ribs and three bushings
				k.box("steel_light", x, y, u, 4.2, 2.2, h, h + 2.7); for (double o : { -1.45, 1.45 }) for (int i = 0; i < 6; i++) k.box("steel", x + u.x * (i - 2.5) * 0.6 + v.x * o, y + u.y * (i - 2.5) * 0.6 + v.y * o, u, 0.12, 0.7, h + 0.4, h + 2.4);
				p.rod("steel_light", pt(x - u.x * 1.6 + v.x * 0.9, y - u.y * 1.6 + v.y * 0.9, h + 3.3), pt(x + u.x * 1.6 + v.x * 0.9, y + u.y * 1.6 + v.y * 0.9, h + 3.3), 0.6, 8);
				for (int i = -1; i <= 1; i++) for (int z = 0; z < 4; z++) p.tube("chimney", x + u.x * i * 1.1 - v.x * 0.5, y + u.y * i * 1.1 - v.y * 0.5, 0.17, 0.09, h + 2.7 + z * 0.35, h + 3.05 + z * 0.35, true, 8);
				keep(corners(x, y, u, 4.6, 4));
			} else {                            // a gantry with wires
				for (double o : { -4.0, 4.0 }) { const Pt q = pt(x + v.x * o, y + v.y * o); p.lattice("steel_light", nullptr, q.x, q.y, u, 0.7, 0.4, h, h + 8, 2, 0.07); post(q.x, q.y, 0.4); }
				p.rod("steel_light", pt(x - v.x * 4, y - v.y * 4, h + 8), pt(x + v.x * 4, y + v.y * 4, h + 8), 0.4);
				for (double o : { -2.4, 0.0, 2.4 }) { p.tube("chimney", x + v.x * o, y + v.y * o, 0.08, 0.14, h + 6.8, h + 7.8, true, 6); p.rod("steel", pt(x + v.x * o, y + v.y * o, h + 6.8), pt(x + v.x * o + u.x * 11, y + v.y * o + u.y * 11, h + 6.4), 0.04, 3); }
			}
		}
		(void)id;
	}

	// ---------- the halls ----------
	std::vector<Front> fronts(const Hall &H) {  // walls with room in front of them, longest first
		std::vector<Front> out;
		for (size_t i = 0; i < H.outer.size(); i++) {
			Front w;
			w.a = H.outer[i]; w.b = H.outer[(i + 1) % H.outer.size()];
			w.L = jhypot(w.b.x - w.a.x, w.b.y - w.a.y);
			if (w.L < 5) continue;
			w.t = { (w.b.x - w.a.x) / w.L, (w.b.y - w.a.y) / w.L }; w.n = { w.t.y, -w.t.x };
			out.push_back(w);
		}
		std::sort(out.begin(), out.end(), [](const Front &a, const Front &b) { return a.L > b.L; });
		return out;
	}
	double road(const Front &w) {               // 0 .. 1: how much it looks at a street
		const Pt m = w.at(w.L / 2);
		V2 r;
		if (!g.road_near(m.x, m.y, r)) return 0;
		const double d = jhypot(r.x - m.x, r.y - m.y);
		return jmax(0, ((r.x - m.x) * w.n.x + (r.y - m.y) * w.n.y) / (d + 1e-6)) * 30 / (30 + d);
	}
	// Stairs or another house in the way, along 4 m of wall?
	bool clash(const Front &w, double s) { for (double a : { -1.9, 0., 1.9 }) for (double o : { 0.5, 1.2, 2.4 }) { const Pt q = w.at(s + a, o); if (pl.in_building(q.x, q.y)) return true; } return false; }
	int docks(const Hall &H, const Front &w, int most) {
		const Kit k{ g.ms, "building", H.f };
		const double id = double(H.fp->osm.id);
		int n = 0;
		for (double s = 4; s < w.L - 3 && n < most; s += 4.4) {
			const Pt o = w.at(s, 5);
			if (!inside(o.x, o.y, 2) || pl.in_building(o.x, o.y, 1) || clash(w, s)) continue;
			const double h = surface(w.at(s, 1).x, w.at(s, 1).y);
			if (H.top - h < 4.6) return n;
			const Pt a = w.at(s - 1.75), b = w.at(s + 1.75), c = w.at(s - 1.3), d = w.at(s + 1.3);
			k.sheet("rubber", a, b, 0.05, h + 0.9, h + 4.2); k.sheet("roller_door", c, d, 0.08, h + 1.15, h + 3.8, true);
			const Pt l = w.at(s - 1.5, 0.22), r = w.at(s + 1.5, 0.22), t = w.at(s, 0.22), e = w.at(s, 0.14);
			k.box("rubber", l.x, l.y, w.t, 0.45, 0.4, h + 1.15, h + 4.1); k.box("rubber", r.x, r.y, w.t, 0.45, 0.4, h + 1.15, h + 4.1); k.box("rubber", t.x, t.y, w.t, 3.45, 0.4, h + 3.75, h + 4.25);
			k.box("concrete", e.x, e.y, w.t, 3.6, 0.28, h - 0.2, h + 1.1); k.box("paint_yellow", w.at(s - 1.1, 0.33).x, w.at(s - 1.1, 0.33).y, w.t, 0.25, 0.14, h + 0.7, h + 1.05); k.box("paint_yellow", w.at(s + 1.1, 0.33).x, w.at(s + 1.1, 0.33).y, w.t, 0.25, 0.14, h + 0.7, h + 1.05);
			const Pt c1 = w.at(s, 1.3);
			const Kit p{ g.ms, "pole", H.f };
			if (H.top - h > 6.4) { p.box("steel", c1.x, c1.y, w.t, 4.4, 2.6, h + 4.7, h + 4.95); p.rod("steel", at_h(w.at(s - 2.2, 0.05), h + 6.1), at_h(w.at(s - 2.2, 2.5), h + 4.9), 0.08, 3); }
			// Some have a trailer at them.
			if (hash3(id, s, 1) < 0.6) {
				const Pt m = w.at(s, 7.4);
				if (const Pt e = w.at(s, 8.4); free_box(e.x, e.y, w.n, 12.4, 2.4)) trailer(m.x, m.y, { -w.n.x, -w.n.y }, surface(m.x, m.y), H.f, hash3(id, s, 2));
			}
			n++;
		}
		return n;
	}
	// The back of a lorry, its rear at the dock (u looks there).
	void trailer(double x, double y, V2 u, double h, int f, double dice) {
		static const char *const C[] = { "steel_white", "steel_white", "container_blue", "container_green", "container_red", "container_grey" };
		const Kit k{ g.ms, "building", f };
		k.box(C[int(dice * 5.999)], x, y, u, 13.4, 2.5, h + 1.15, h + 3.95); k.box("steel", x, y, u, 13, 1.1, h + 0.85, h + 1.15);
		const Kit p{ g.ms, "pole", f };
		for (double s : { 5.4, 4.1, 2.8 }) for (double o : { -1.05, 1.05 }) { const Pt c = pt(x + u.x * s - u.y * o, y + u.y * s + u.x * o, h + 0.52); p.rod("tyre", pt(c.x + u.y * 0.17, c.y - u.x * 0.17, c.h), pt(c.x - u.y * 0.17, c.y + u.x * 0.17, c.h), 1.04, 10); p.m("tyre").face(Site::dish(pt(c.x - u.y * 0.17 * (o > 0 ? 1 : -1), c.y + u.x * 0.17 * (o > 0 ? 1 : -1), c.h), { -u.y * (o > 0 ? 1. : -1.), u.x * (o > 0 ? 1. : -1.) }, 0.5), pt(-u.y * o, u.x * o, 0), f); }
		for (double o : { -0.8, 0.8 }) p.rod("steel", pt(x - u.x * 4.6 - u.y * o, y - u.y * 4.6 + u.x * o, h), pt(x - u.x * 4.6 - u.y * o, y - u.y * 4.6 + u.x * o, h + 0.9), 0.14);
		keep(corners(x, y, u, 13.6, 2.7));
	}
	// Bands of coloured sheet along the walls.
	void bands(const Hall &H, const char *mat) {
		const Kit k{ g.ms, "building", H.f };
		for (const Front &w : fronts(H)) {
			for (double s = 0; s < w.L - 0.1; s += 3) {
				const double e = jmin(w.L, s + 3);
				if (pl.in_building(w.at((s + e) / 2, 0.6).x, w.at((s + e) / 2, 0.6).y)) continue;
				k.sheet(mat, w.at(s), w.at(e), 0.045, H.top - 1.25, H.top - 0.1); k.sheet("concrete", w.at(s), w.at(e), 0.04, H.gmin - 0.2, H.gmin + 0.55);
			}
		}
	}
	// Walls of glass from the ground to the roof.
	void curtain(const Hall &H) {
		const Kit k{ g.ms, "building", H.f };
		for (const Front &w : fronts(H)) {
			const int n = std::max(1, int(mround(w.L / 3)));
			for (int i = 0; i < n; i++) {
				const double a = w.L * i / n, b = w.L * (i + 1) / n, h = surface(w.at((a + b) / 2, 1).x, w.at((a + b) / 2, 1).y);
				if (pl.in_building(w.at((a + b) / 2, 0.8).x, w.at((a + b) / 2, 0.8).y)) continue;
				const int m = std::max(1, int(mround((H.top - h - 1.6) / 3.6)));
				const double step = (H.top - h - 1.6) / m;
				for (int j = 0; j < m; j++) { const double lit = 0.6 * hash3(double(H.fp->osm.id), std::floor(i / 5.0) + j * 97, w.L) + 0.4 * hash3(i, j, w.L); k.sheet(lit < 0.3 ? "glass_lit" : lit < 0.75 ? "glass_dim" : "glass_dark", w.at(a + 0.06), w.at(b - 0.06), 0.05, h + 0.5 + step * j + 0.12, h + 0.5 + step * (j + 1) - 0.12); }
				if (i % 3 == 0) { const Pt q = w.at(a, 0.16); k.box("steel_white", q.x, q.y, w.t, 0.22, 0.32, h - 0.1, H.top - 0.4); }
			}
			k.sheet("steel_white", w.at(0), w.at(w.L), 0.34, H.top - 1.0, H.top + 0.2);
		}
	}
	// An entrance of glass under a roof; the wide one of a shop, or that of a terminal.
	void entrance(const Hall &H, const Front &w, double W, double high, const char *mat, bool carts) {
		const Kit k{ g.ms, "building", H.f }, p{ g.ms, "pole", H.f };
		const double c = w.L / 2, h = surface(w.at(c, 1).x, w.at(c, 1).y);
		W = jmin(W, w.L - 2); high = jmin(high, H.top - h - 0.2);
		if (W < 4 || high < 2.6 || pl.in_building(w.at(c, 2).x, w.at(c, 2).y)) return;
		k.sheet("glass_lit", w.at(c - W / 2), w.at(c + W / 2), 0.06, h + 0.1, h + high - 0.5);
		for (double s = -W / 2; s <= W / 2 + 0.01; s += W / jmax(2, mround(W / 2.2))) { const Pt q = w.at(c + s, 0.1); k.box("steel", q.x, q.y, w.t, 0.1, 0.14, h, h + high - 0.45); }
		k.sheet("steel", w.at(c - W / 2), w.at(c + W / 2), 0.09, h + 2.35, h + 2.47);
		const Pt q = w.at(c, 1.7);
		p.box(mat, q.x, q.y, w.t, W + 1.4, 3.5, h + high - 0.45, h + high + 0.1);
		for (double s : { -W / 2 - 0.4, W / 2 + 0.4 }) { const Pt o = w.at(c + s, 3.2); if (!pl.near_way(o.x, o.y, 0.2)) { p.tube("steel", o.x, o.y, 0.13, 0.13, h - 0.1, h + high - 0.4, false, 8); post(o.x, o.y, 0.2); } }
		if (!carts) return;
		// Trolleys in their shelter.
		for (double s : { c + W / 2 + 5.0, c - W / 2 - 5.0 }) {
			const Pt o = w.at(s, 4.5);
			if (s < -6 || s > w.L + 6 || !free(o.x, o.y, 2.4)) continue;
			const double z = surface(o.x, o.y);
			for (double a : { -2.0, 2.0 }) for (double b : { -1.0, 1.0 }) { const Pt e = pt(o.x + w.t.x * a + w.n.x * b, o.y + w.t.y * a + w.n.y * b); p.rod("steel", at_h(e, z), at_h(e, z + 2.3), 0.07); }
			p.box("shelter_glass", o.x, o.y, w.t, 4.4, 2.4, z + 2.3, z + 2.36);
			for (int i = 0; i < 9; i++) for (double b : { -0.5, 0.5 }) { const Pt e = pt(o.x + w.t.x * (i * 0.34 - 1.6) + w.n.x * b, o.y + w.t.y * (i * 0.34 - 1.6) + w.n.y * b); p.box("steel_light", e.x, e.y, w.t, 0.06, 0.55, z + 0.55, z + 0.95); p.box("steel_light", e.x + w.t.x * 0.15, e.y + w.t.y * 0.15, w.t, 0.34, 0.5, z + 0.5, z + 0.54); p.rod(mat, pt(e.x - w.n.x * 0.27, e.y - w.n.y * 0.27, z + 1.0), pt(e.x + w.n.x * 0.27, e.y + w.n.y * 0.27, z + 1.0), 0.05, 4); }
			keep(corners(o.x, o.y, w.t, 4.4, 2.4));
			break;
		}
	}
	// The tall sign of a shop beside the street.
	void pylon(const Front &w, const char *mat, int f) {
		for (double d : { 14.0, 20.0, 9.0 }) for (double s : { 0.12, 0.88, 0.5 }) {
			const Pt o = w.at(w.L * s, d);
			if (!free(o.x, o.y, 0.9)) continue;
			const Kit k{ g.ms, "building", f };
			const double h = surface(o.x, o.y);
			k.box("steel", o.x, o.y, w.t, 0.35, 1.3, h - 0.2, h + 6); k.box(mat, o.x, o.y, w.t, 0.42, 2.4, h + 4.6, h + 8); k.box("glass_lit", o.x, o.y, w.t, 0.46, 2.0, h + 5.0, h + 6.2);
			keep(corners(o.x, o.y, w.t, 0.6, 2.4));
			return;
		}
	}
	void hall(const Hall &H) {
		static const char *const C[] = { "container_blue", "container_red", "container_green", "container_grey", "container_orange" };
		const Str t(H.type);
		const double id = double(H.fp->osm.id), dice = hash2(id, 77);
		const std::vector<Front> W = fronts(H);
		if (W.empty()) return;
		const char *colour = C[int(hash2(id, 31) * 4.999)];
		const bool shop = t == "supermarket", terminal = t == "terminal", hangar = t == "hangar", store = t == "warehouse" || t == "logistics";
		size_t face = 0, back = 0;              // the wall at the street, and the one away from it
		double best = -1, worst = 1e9;
		for (size_t i = 0; i < W.size(); i++) {
			if (W[i].L < W[0].L * 0.3) continue;
			const double r = road(W[i]) * (0.6 + 0.4 * W[i].L / W[0].L), b = road(W[i]) - 0.6 * W[i].L / W[0].L;
			if (r > best) { best = r; face = i; }
			if (b < worst) { worst = b; back = i; }
		}
		if (shop) { bands(H, colour); entrance(H, W[face], jmin(14, W[face].L * 0.4), 4.2, colour, true); pylon(W[face], colour, H.f); if (back != face) docks(H, W[back], 2); return; }
		if (terminal) {
			curtain(H);
			entrance(H, W[face], jmin(90, W[face].L * 0.7), 5.5, "steel_white", false);
			return;
		}
		if (hangar) { gates(H, W); return; }
		if (H.saw) teeth(H);
		if (H.area > 350 && dice < 0.8) bands(H, colour);
		int n = 0;
		if (H.area > 700) n = docks(H, W[back], store ? 14 : 5);
		if (!n && H.area > 1500 && face != back) docks(H, W[face], store ? 10 : 4);
		if (store) return;
		// Steel stacks and ducts on the roof, silos and a tank beside the works.
		const Kit k{ g.ms, "building", H.f }, p{ g.ms, "pole", H.f };
		if (H.flat && !H.saw && H.area > 500) for (int i = 0; i < 1 + int(dice * 3.5); i++) {
			const Front &w = W[size_t(i) % std::min<size_t>(W.size(), 2)];
			const Pt q = w.at(w.L * (0.15 + 0.7 * hash2(id, i + 40)), -1.7);
			if (!point_in_ring(q.x, q.y, H.outer) || hidden(H, q)) continue;
			const double r = 0.3 + 0.35 * hash2(id, i + 50), z = 3 + 6 * hash2(id, i + 60);
			k.tube("steel_light", q.x, q.y, r, r, H.top, H.top + z); k.tube("steel", q.x, q.y, r * 1.5, 0.05, H.top + z + 0.25, H.top + z + 0.7);
			for (int s = 0; s < 3; s++) p.rod("steel", pt(q.x, q.y, H.top + z * 0.75), pt(q.x + fd::cos(s * 2.1) * 1.5, q.y + fd::sin(s * 2.1) * 1.5, H.top), 0.03, 3);
			if (i == 0 && dice > 0.35) plume(q.x, q.y, H.top + z + 0.6, r, dice > 0.7);
		}
		if (H.area > 900 && dice < 0.6) for (const Front &w : W) {
			const double r = 1.5 + 1.1 * hash2(id, 70), high = jmin(18, H.top - H.gmin + 3 + 4 * hash2(id, 71));
			const int m = 2 + int(hash2(id, 72) * 3);
			const double s0 = w.L * 0.5 - (m - 1) * (r + 0.35);
			bool ok = s0 > 0;
			for (int i = 0; i < m; i++) { const Pt q = w.at(s0 + i * (2 * r + 0.7), r + 1.5); ok = ok && inside(q.x, q.y, r) && !pl.near_way(q.x, q.y, r + 1) && !pl.in_building(q.x, q.y, r + 0.5) && !pl.on_bare(q.x, q.y); }
			if (!ok || &w == &W[back]) continue;
			for (int i = 0; i < m; i++) { const Pt q = w.at(s0 + i * (2 * r + 0.7), r + 1.5); silo(q.x, q.y, surface(q.x, q.y), high, r, H.f, dice < 0.3 ? "steel_white" : "steel_light"); }
			const Pt a = w.at(s0, r + 1.5), b = w.at(s0 + (m - 1) * (2 * r + 0.7), r + 1.5), c = w.at(s0, 0);
			const double z = surface(a.x, a.y) + high + r * 0.5;
			p.rod("steel", at_h(a, z), at_h(b, z), 0.4, 6); p.rod("steel_light", at_h(a, z), at_h(c, H.top + 0.4), 0.45, 6);
			break;
		}
	}
	// Rows of glass that look one way, sheets that fall the other.
	void teeth(const Hall &H) {
		V2 u = axis(H.outer);
		if (u.y > 0.01 || (std::fabs(u.y) <= 0.01 && u.x < 0)) u = { -u.x, -u.y };
		const V2 v{ -u.y, u.x };
		Bounds b;
		for (const Pt &q : H.outer) b.add(q.x * u.x + q.y * u.y, q.x * v.x + q.y * v.y);
		const Kit k{ g.ms, "building", H.f };
		const int n = std::max(1, int(mround((b.x1 - b.x0 - 1) / 7)));
		const double w = (b.x1 - b.x0 - 1) / n, z = H.top, tall = 3.0;
		auto P = [&](double s, double t, double h) { return pt(u.x * s + v.x * t, u.y * s + v.y * t, h); };
		auto in = [&](double s, double t) { const Pt q = P(s, t, 0); return point_in_ring(q.x, q.y, H.outer) && !hidden(H, q); };
		for (int i = 0; i < n; i++) {
			const double s0 = b.x0 + 0.5 + w * i, s1 = s0 + w;
			double from = NAN;
			for (double t = b.y0 + 0.5; t <= b.y1 + 1; t += 1) {
				const bool ok = t < b.y1 - 0.3 && in(s0 + 0.1, t) && in(s1 - 0.1, t) && in((s0 + s1) / 2, t);
				if (ok && std::isnan(from)) from = t;
				if (ok || std::isnan(from)) continue;
				const double a = from, c = t - 1;
				from = NAN;
				if (c - a < 3) continue;
				k.m("canopy").face({ P(s0, a, z + tall), P(s0, c, z + tall), P(s1, c, z + 0.1), P(s1, a, z + 0.1) }, pt(0, 0, 1), H.f);
				k.m("steel_light").face({ P(s0, a, z), P(s0, c, z), P(s0, c, z + tall), P(s0, a, z + tall) }, pt(-u.x, -u.y, 0), H.f);
				for (double e : { a, c }) k.m("concrete").face({ P(s0, e, z), P(s1, e, z), P(s1, e, z + 0.1), P(s0, e, z + tall) }, pt(v.x * (e == a ? -1 : 1), v.y * (e == a ? -1 : 1), 0), H.f);
				const int m = std::max(1, int((c - a) / 2.6));
				for (int j = 0; j < m; j++) { const double y0 = a + (c - a) * j / m + 0.12, y1 = a + (c - a) * (j + 1) / m - 0.12; k.m(hash3(i, j, double(H.fp->osm.id)) < 0.7 ? "glass_dim" : "glass_dark").face({ P(s0 - 0.04, y0, z + 0.7), P(s0 - 0.04, y1, z + 0.7), P(s0 - 0.04, y1, z + tall - 0.25), P(s0 - 0.04, y0, z + tall - 0.25) }, pt(-u.x, -u.y, 0), H.f); }
			}
		}
	}
	bool hidden(const Hall &H, const Pt &q) { for (const Pts *r : pl.buildings.at(q.x, q.y)) if (r != &H.fp->outer && point_in_ring(q.x, q.y, *r)) return true; return false; }
	// The doors of a hangar, on the side with the most room.
	void gates(const Hall &H, const std::vector<Front> &W) {
		int best = -1;
		double score = -1;
		for (size_t i = 0; i < W.size(); i++) {
			double s = W[i].L / W[0].L;
			const Pt q = W[i].at(W[i].L / 2, 12), r = W[i].at(W[i].L / 2, 4);
			if (pl.in_building(r.x, r.y)) continue;
			if (pl.on_bare(q.x, q.y)) s += 2;
			if (s > score) { score = s; best = int(i); }
		}
		if (best < 0) return;
		const Kit k{ g.ms, "building", H.f };
		const Front &w = W[size_t(best)];
		const double h = surface(w.at(w.L / 2, 1).x, w.at(w.L / 2, 1).y), high = jmin(H.top - h - 0.6, 14), wide = w.L * 0.86;
		const int n = std::max(2, int(mround(wide / 5)));
		if (high < 2.5) return;
		for (int i = 0; i < n; i++) {
			const double a = w.L / 2 - wide / 2 + wide * i / n, b = a + wide / n, d = i % 2 ? 0.08 : 0.16;
			k.sheet(i % 2 ? "steel_light" : "steel_white", w.at(a), w.at(b), d, h, h + high); k.sheet("glass_lit", w.at(a + 0.5), w.at(b - 0.5), d + 0.02, h + high * 0.62, h + high * 0.74);
			const Pt q = w.at(b, 0.12);
			k.box("steel", q.x, q.y, w.t, 0.12, 0.2, h, h + high);
		}
		k.sheet("paint_yellow", w.at(w.L / 2 - wide / 2), w.at(w.L / 2 + wide / 2), 0.2, h + high, h + high + 0.35);
	}
};

struct Shape { double x = 0, y = 0, r = 0; bool ok = false; Pts ring; };
Shape shape_of(const Net &net, const Way &w) {
	Shape s;
	for (int64_t id : w.nodes) if (const Node *n = net.osm->nodes.find(id)) { const V2 v = net.proj.forward(n->lat, n->lon); s.ring.push_back(pt(v.x, v.y)); }
	if (s.ring.size() > 1 && w.nodes.front() == w.nodes.back()) s.ring.pop_back();
	if (s.ring.size() < 3) return s;
	const Bounds b = bounds(s.ring);
	s.x = (b.x0 + b.x1) / 2; s.y = (b.y0 + b.y1) / 2; s.r = std::sqrt(std::fabs(polygon_area(s.ring)) / PI); s.ok = s.r > 0.2;
	return s;
}
} // namespace

// What a thing is that is no house, though the map may call it one. Null: something else.
const char *work_kind(const Tags &t) {
	const Str mm = t["man_made"], b = t["building"], tt = t["tower:type"], ae = t["aeroway"];
	if (!on_ground(t)) return nullptr;
	if (tt.in({ "aircraft_control", "control" }) || t["service"] == "aircraft_control" || mm == "control_tower" || ae.in({ "control_tower", "tower" })) return "control";
	if (t["building:part"]) return nullptr;
	auto is = [&](const char *k) { return mm == k || b == k; };
	if (is("chimney") || tt == "chimney") return "chimney";
	if (is("silo") || mm == "grain_silo") return "silo";
	if (is("storage_tank") || b == "tank" || b == "oil_tank") return "tank";
	if (is("gasometer")) return "gasometer";
	if (is("water_tower")) return "water_tower";
	if (is("cooling_tower") || tt == "cooling") return "cooling";
	if (b == "control_tower") return "control";
	if (tt == "radar" || is("radar") || (ae == "navigationaid" && (t["navigationaid"].contains("radar") || t["navigationaid"] == "ssr"))) return "radar";
	if (mm == "crane") return "crane";
	if (t["power"] == "generator" && (t["generator:source"] == "wind" || t["generator:method"] == "wind_turbine")) return "turbine";
	if (!b && (mm == "mast" || mm == "communications_tower" || (mm == "tower" && tt.in({ "communication", "radio", "lighting", "monitoring" })) || mm == "antenna")) return "mast";
	return nullptr;
}

void emit_works(Gen &g, Places &pl, const HeightFn &surface) {
	Site s{ g, pl, surface };
	const Net &net = g.net;
	struct Plant { Shape s; const Way *w; bool burns; double tall; };
	std::vector<Plant> plants;
	for (const Way &w : net.osm->ways) if (w.tags["power"] == "plant") {
		Shape q = shape_of(net, w);
		const Str src = w.tags["plant:source"];
		if (q.ok) plants.push_back({ q, &w, !src.in({ "solar", "wind", "hydro", "battery", "nuclear", "geothermal", "tidal" }), src.contains("waste") || src.contains("bio") ? 70. : 130. });
	}
	auto plant_at = [&](double x, double y) -> const Plant * { for (const Plant &p : plants) if (point_in_ring(x, y, p.s.ring)) return &p; return nullptr; };
	auto put = [&](const char *kind, double x, double y, double r, const Tags &t, double id, const OsmRef &ref) {
		if (!s.inside(x, y, 2)) return;
		if (r <= 0 && (pl.in_building(x, y) && Str(kind) != "chimney" && Str(kind) != "mast")) return;
		if (r <= 0 && !pl.to_curb(x, y, 1.2)) return;
		const Str k(kind);
		const double h = surface(x, y) , dice = hash2(id, 2);
		double H = parse_length(t["height"]).value_or(parse_length(t["est_height"]).value_or(0));
		const double wide = r > 0 ? r : parse_length(t["diameter"]).value_or(0) / 2;
		auto tall = [&](double d) { return std::clamp(H > 0 ? H : d, 2.0, 320.0); };
		const int f = g.feat(k == "mast" || k == "crane" ? "pole" : "building", kind, ref);
		if (k == "chimney") { const Plant *p = plant_at(x, y); const double T = tall(p ? p->tall : 24 + dice * 30); s.chimney(x, y, h, T, std::clamp(wide > 0 ? wide : T * 0.033 + 0.5, 0.4, 14.0), f, id); }
		else if (k == "silo") { const double R = std::clamp(wide > 0 ? wide : 2.2, 0.8, 14.0); s.silo(x, y, h, tall(jmax(7, R * 4)), R, f, dice < 0.4 ? "concrete" : "steel_light"); }
		else if (k == "tank") { const double R = std::clamp(wide > 0 ? wide : 4., 0.8, 45.0); s.tank(x, y, h, tall(std::clamp(R * 1.1, 4., 14.)), R, f, id); }
		else if (k == "gasometer") { const double R = std::clamp(wide > 0 ? wide : 16., 5., 45.); s.gasometer(x, y, h, tall(R * 1.4), R, f); }
		else if (k == "water_tower") s.water_tower(x, y, h, tall(26 + dice * 10), std::clamp(wide > 0 ? wide : 5., 2.5, 14.), f, id);
		else if (k == "cooling") { const double R = std::clamp(wide > 0 ? wide : 24., 3., 70.); if (R < 8) { s.silo(x, y, h, tall(9), R, f, "concrete"); s.plume(x, y, h + tall(9), R * 0.6, true); } else s.cooling(x, y, h, tall(R * 2.5), R, f); }
		else if (k == "mast" && !t["tower:type"].in({ "communication", "radio", "monitoring" }) && t["man_made"] == "mast") s.floodlight(x, y, h, std::clamp(H > 0 ? H : 16., 6., 40.), f);
		else if (k == "mast") s.mast(x, y, h, jmin(tall(28 + dice * 16), 200), f, id);
		else if (k == "crane") {
			V2 u{ fd::cos(dice * 6.28), fd::sin(dice * 6.28) };
			const Str c = t["crane:type"];
			if (c.contains("portal") || c.contains("gantry") || c.contains("quay") || c.contains("ship")) {
				V2 n = u;                       // to the water, if there is any
				for (double d = 10; d < 70 && n.x == u.x; d += 10) for (int i = 0; i < 16; i++) { const double a = PI * i / 8; if (s.water(x + fd::cos(a) * d, y + fd::sin(a) * d)) { n = { fd::cos(a), fd::sin(a) }; break; } }
				s.quay_crane(x, y, h, { -n.y, n.x }, n, f, id);
			} else s.tower_crane(x, y, h, tall(34 + dice * 14), u, f);
		} else if (k == "turbine") { const double T = tall(parse_length(t["height:hub"]).value_or(90)); s.turbine(x, y, h, T, parse_length(t["rotor:diameter"]).value_or(T * 0.9) / 2, f, id); }
		else if (k == "control") control_tower(g, pl, x, y, h, std::clamp(H > 0 ? H : 34., 12., 90.), std::clamp(wide, 0., 7.), f);
		else if (k == "radar") radar(g, pl, x, y, h, std::clamp(H > 0 ? H : 16., 6., 40.), f);
	};
	for (const Way &w : net.osm->ways) {
		if (w.tags.v.empty()) continue;
		if (const char *k = work_kind(w.tags)) { const Shape q = shape_of(net, w); if (q.ok) put(k, q.x, q.y, q.r, w.tags, double(w.id), { 'w', w.id, &w.tags }); continue; }
		const Str mm = w.tags["man_made"];
		if ((mm == "pipeline" && w.tags["location"].in({ "overground", "overhead" })) || mm == "goods_conveyor") { s.line_above(w, mm == "goods_conveyor", double(w.id)); continue; }
		if (w.tags["power"] == "substation") { const Shape q = shape_of(net, w); if (q.ok) s.substation(q.ring, w.tags, g.feat("building", "substation", w.id, &w.tags), double(w.id)); }
	}
	for (auto &[id, n] : net.osm->nodes) {
		if (n.tags.v.empty()) continue;
		const char *k = work_kind(n.tags);
		if (!k) continue;
		const V2 p = net.proj.forward(n.lat, n.lon);
		// The same thing may be there as an area too.
		bool twice = false;
		for (const V2 &q : s.stacks) twice = twice || jhypot(q.x - p.x, q.y - p.y) < 6;
		if (!twice) put(k, p.x, p.y, 0, n.tags, double(id), { 'n', int64_t(id), &n.tags });
	}
	// A power station burns something: without a chimney on the map it gets one, next to its largest house.
	for (const Plant &p : plants) {
		if (!p.burns || p.s.r < 25) continue;
		bool has = false;
		for (const V2 &q : s.stacks) has = has || point_in_ring(q.x, q.y, p.s.ring);
		const Hall *big = nullptr;
		for (const Hall &H : g.halls) if (point_in_ring(H.outer[0].x, H.outer[0].y, p.s.ring) && (!big || H.area > big->area)) big = &H;
		if (has || !big) continue;
		const double T = std::clamp(p.s.r * 1.1, 45., p.tall), r = T * 0.033 + 0.6;
		for (const Front &w : s.fronts(*big)) {
			const Pt q = w.at(w.L * 0.3, r + 4);
			if (!point_in_ring(q.x, q.y, p.s.ring) || !s.free(q.x, q.y, r + 0.8)) continue;
			s.chimney(q.x, q.y, surface(q.x, q.y), T, r, g.feat("building", "chimney", p.w->id, &p.w->tags), double(p.w->id));
			const Kit k{ g.ms, "pole", big->f };
			k.rod("steel_light", at_h(w.at(w.L * 0.3, 0), jmin(big->top - 1, surface(q.x, q.y) + 9)), at_h(q, jmin(big->top - 1, surface(q.x, q.y) + 9)), jmin(2.2, r));
			break;
		}
	}
	// Ports: cranes at the quay first, containers where there is still room.
	int cranes = 8, ships = 3, stacks = 420;
	std::vector<const Cover *> yards;
	for (const Cover &c : g.uses) {
		if (!(c.area > 1500) || !c.osm.tags || c.cls != "industrial") continue;
		const Tags &t = *c.osm.tags;
		const std::string name = lower(std::string_view(t["name"]));
		const bool port = t["landuse"].in({ "port", "harbour" }) || t["industrial"].in({ "port", "harbour", "shipyard", "container_terminal", "quay" }) || t["port"] || t["harbour"] || name.find("hafen") != name.npos || name.find("harbour") != name.npos || name.find("port of") != name.npos;
		if (port) s.quay(c, cranes, ships);
		if (port || t["industrial"].in({ "intermodal_freight_terminal", "freight_terminal", "container", "depot", "logistics" }) || name.find("container") != name.npos) yards.push_back(&c);
	}
	for (const Hall &H : g.halls) { s.hall(H); if (stopped()) return; }
	for (const Cover *c : yards) s.container_yard(*c, stacks);
}

void tower_crane(Gen &g, Places &pl, const HeightFn &surface, double x, double y, double h, double H, V2 u, int f) { Site{ g, pl, surface }.tower_crane(x, y, h, H, u, f); }
void site_container(Gen &g, double x, double y, V2 u, double L, double z0, int f, double dice) {
	const Kit k{ g.ms, "building", f }, p{ g.ms, "pole", f };
	const char *c = dice < 0.5 ? "steel_white" : dice < 0.75 ? "container_blue" : "container_grey";
	k.box(c, x, y, u, L, 2.44, z0, z0 + 2.55);
	const V2 n{ -u.y, u.x };
	for (int s : { -1, 1 }) {                       // windows and a door
		auto on = [&](double a) { return pt(x + u.x * a + n.x * s * 1.24, y + u.y * a + n.y * s * 1.24); };
		p.box("glass_dim", on(-1.4).x, on(-1.4).y, u, 1.3, 0.06, z0 + 1.0, z0 + 2.0); p.box("steel", on(1.6).x, on(1.6).y, u, 0.95, 0.06, z0 + 0.1, z0 + 2.15);
	}
}
} // namespace osmcore::gen
