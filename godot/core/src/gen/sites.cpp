// Construction sites (option sites; the web edition has none of it): shells of concrete with a
// scaffold one can climb, cranes, diggers and what lies around. Mapped ones (landuse=construction,
// building=construction), and here and there a house that is being done up.
#include "kit.h"

namespace osmcore::gen {
namespace {
const double STOREY = 3.1, SLAB = 0.26, LIFT = 2.0;       // LIFT: from one deck of a scaffold to the next
V2 longest(const Pts &ring) {
	V2 u{ 1, 0 };
	double best = 0;
	for (size_t i = 0; i < ring.size(); i++) { const Pt &a = ring[i], &b = ring[(i + 1) % ring.size()]; const double l = jhypot(b.x - a.x, b.y - a.y); if (l > best) { best = l; u = { (b.x - a.x) / l, (b.y - a.y) / l }; } }
	return u;
}
Pt mix(const Pt &a, const Pt &b, double t) { return pt(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.h + (b.h - a.h) * t); }

// A strip of scaffold from a to b, n away from the wall, wide. Below under(t) it has decks, above
// only tubes: nobody who walks there disappears behind them. foot: the ground.
void bays(const Kit &k, const Pt &a, const Pt &b, V2 n, double wide, const HeightFn &foot, const std::function<double(double)> &under, const std::function<double(double)> &over, bool net) {
	const double L = jhypot(b.x - a.x, b.y - a.y);
	if (L < 1) return;
	const int m = std::max(1, int(mround(L / 2.4)));
	auto at = [&](double t, double side, double h) { const Pt p = mix(a, b, t); return pt(p.x + n.x * side * wide / 2, p.y + n.y * side * wide / 2, h); };
	double base = INF;
	for (int i = 0; i <= m; i++) { const Pt p = mix(a, b, double(i) / m); base = jmin(base, foot(p.x, p.y)); }
	for (int i = 0; i <= m; i++) {
		const double t = double(i) / m;
		for (int s : { -1, 1 }) { const Pt p = at(t, s, 0); const double h = foot(p.x, p.y); k.rod("steel_light", at_h(p, h - 0.05), at_h(p, over(t)), 0.06, 4); k.box("bench_wood", p.x, p.y, n, 0.24, 0.24, h - 0.02, h + 0.05); }
	}
	for (int i = 0; i < m; i++) {
		const double t0 = double(i) / m, t1 = double(i + 1) / m, lim = jmin(under(t0), under(t1)), top = jmin(over(t0), over(t1));
		int j = 0;
		for (double z = base + LIFT; z < top - 0.3; z += LIFT, j++) {
			k.rod("steel_light", at(t0, 1, z + 0.02), at(t1, 1, z + 0.02), 0.05, 3); k.rod("steel_light", at(t0, 1, z + 1.0), at(t1, 1, z + 1.0), 0.05, 3);
			k.rod("steel_light", at(t0, -1, z + 0.02), at(t1, -1, z + 0.02), 0.05, 3);
			if (z < lim) {
				const Pt c = at((t0 + t1) / 2, 0, 0);
				const double l = L / m;
				k.box("bench_wood", c.x, c.y, { (b.x - a.x) / L, (b.y - a.y) / L }, l - 0.03, wide - 0.1, z, z + 0.05); k.box("paint_yellow", at(0.5 * (t0 + t1), 0.96, 0).x, at(0.5 * (t0 + t1), 0.96, 0).y, { (b.x - a.x) / L, (b.y - a.y) / L }, l - 0.03, 0.03, z + 0.05, z + 0.2);
			}
			if ((i + j) % 3 == 0) k.rod("steel_light", at(t0, 1, z - LIFT + 0.1), at(t1, 1, z), 0.045, 3);
		}
		if (net && (i * 7 + m) % 5 < 3 && lim > base + LIFT) {       // dust sheets, green, not everywhere
			const Pt p = at(t0, 1.04, base + 1.2), q = at(t1, 1.04, base + 1.2);
			const double h1 = jmin(lim, top - 0.4);
			k.sheet("scaffold_net", n.x * (q.y - p.y) - n.y * (q.x - p.x) > 0 ? p : q, n.x * (q.y - p.y) - n.y * (q.x - p.x) > 0 ? q : p, 0, base + 1.2, h1);
		}
	}
}
} // namespace

// The scaffold that belongs to a flight of stairs: they are its way up.
void dress_scaffold(Gen &g, const StairPlan &plan, const HeightFn &foot, int f) {
	const Kit k{ g.ms, "pole", f };
	for (const Flight &F : plan.flights) if (!F.bridge)
		bays(k, F.from, F.to, F.nrm, 1.62, foot, [&](double t) { return F.h0 + (F.h1 - F.h0) * t - 0.7; }, [&](double t) { return std::ceil((F.h0 + (F.h1 - F.h0) * t - plan.base + 1.1) / LIFT) * LIFT + plan.base; }, true);
	for (const Landing &l : plan.landings) if (!l.corner) bays(k, l.from, l.to, l.nrm, 1.62, foot, [&](double) { return l.h - 0.3; }, [&](double) { return std::ceil((l.h - plan.base + 1.1) / LIFT) * LIFT + plan.base; }, false);
}

// What the stairs leave of a wall gets a scaffold too, though only to look at.
void wrap_scaffold(Gen &g, const Pts &ring, double top, const HeightFn &foot, int f, double id, const std::function<bool(const Pt &)> &free) {
	const Kit k{ g.ms, "pole", f };
	for (size_t i = 0; i < ring.size(); i++) {
		const Pt &a = ring[i], &b = ring[(i + 1) % ring.size()];
		const double L = jhypot(b.x - a.x, b.y - a.y);
		if (L < 4 || hash2(id, double(i) + 41) < 0.2) continue;
		const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L }, n{ t.y, -t.x };
		auto on = [&](double s) { return pt(a.x + t.x * s + n.x * 0.85, a.y + t.y * s + n.y * 0.85); };
		const int m = std::max(1, int(mround(L / 2.4)));
		int from = -1;
		for (int j = 0; j <= m; j++) {
			bool ok = j < m;
			for (double q : { 0.0, 0.5, 1.0 }) for (double o : { -0.2, 0.75 }) if (ok) { const Pt p = on(L * (j + q) / m); ok = free(pt(p.x + n.x * o, p.y + n.y * o)); }
			if (ok && from < 0) from = j;
			if (ok || from < 0) continue;
			if (j - from > 1) {
				const Pt p = on(L * from / m), q = on(L * j / m);
				bays(k, p, q, n, 0.95, foot, [](double) { return INF; }, [&](double) { return top + 1.0; }, true);
				g.stair_footprints.push_back({ pt(p.x + n.x * 0.6, p.y + n.y * 0.6), pt(q.x + n.x * 0.6, q.y + n.y * 0.6), pt(q.x - n.x * 0.6, q.y - n.y * 0.6), pt(p.x - n.x * 0.6, p.y - n.y * 0.6) });
			}
			from = -1;
		}
	}
}

bool is_shell(const Tags &t) { return t["building"] == "construction"; }

// Areas under construction where the map has no house yet get one.
std::deque<Footprint> plan_shells(const Gen &g, const std::function<bool(const Pt &)> &taken) {
	std::deque<Footprint> out;
	for (const Cover &c : g.covers) {
		if (!c.osm.tags || (*c.osm.tags)["landuse"] != "construction" || c.area < 500) continue;
		bool has = false;
		for (const Footprint &fp : g.net.footprints) has = has || in_area(c, fp.outer[0].x, fp.outer[0].y);
		if (has) continue;
		const double id = double(c.osm.id);
		const V2 u = longest(c.outer);
		Bounds b;
		for (const Pt &q : c.outer) b.add(q.x * u.x + q.y * u.y, -q.x * u.y + q.y * u.x);
		// Between houses of the usual size: some room is left for the crane and the mess.
		for (double k : { 1.0, 0.8, 0.62, 0.48 }) {
			const double L = jmin((b.x1 - b.x0) * 0.55, 30 + 8 * hash2(id, 3)) * k, W = jmin((b.y1 - b.y0) * 0.5, 15 + 5 * hash2(id, 4)) * k;
			if (L < 9 || W < 8) break;
			bool done = false;
			for (auto [a, o] : { std::pair{ 0.5, 0.5 }, { 0.4, 0.55 }, { 0.6, 0.45 }, { 0.42, 0.42 }, { 0.58, 0.58 }, { 0.35, 0.5 }, { 0.65, 0.5 } }) {
				const double s = b.x0 + (b.x1 - b.x0) * a, t = b.y0 + (b.y1 - b.y0) * o, x = u.x * s - u.y * t, y = u.y * s + u.x * t;
				bool ok = true;
				for (const Pt &q : corners(x, y, u, L + 5, W + 5)) for (double m : { 1.0, 0.5 }) { const Pt p = pt(x + (q.x - x) * m, y + (q.y - y) * m); ok = ok && in_area(c, p.x, p.y) && !taken(p); }
				if (!ok) continue;
				out.push_back({ corners(x, y, u, L, W), {}, c.osm.tags, c.osm, false, "" });
				done = true;
				break;
			}
			if (done) break;
		}
	}
	return out;
}

// Slabs on columns, walls where they have got to, a core that is ahead of the rest. Returns its height.
double emit_shell(Gen &g, const Footprint &fp, const HeightFn &ground, int &f) {
	Pts ring = fp.outer;
	if (!(polygon_area(ring) >= 0)) std::reverse(ring.begin(), ring.end());
	const double id = double(fp.osm.id), area = std::fabs(polygon_area(ring));
	double lo = INF, hi = -INF;
	for (const Pt &q : ring) { const double h = ground(q.x, q.y); lo = jmin(lo, h); hi = jmax(hi, h); }
	const double tagged = parse_float((*fp.tags)["building:levels"]);
	const int n = tagged > 0 ? std::clamp(int(tagged), 1, 9) : 2 + int(hash2(id, 5) * 3.4);
	const double top = hi + n * STOREY;
	f = g.feat("building", "construction", fp.osm);
	const Kit k{ g.ms, "building", f };
	Stream r(id, 8);
	auto slab = [&](double z, double thick, const char *mat) {
		Pts p = ring;
		for (Pt &q : p) q.h = z;
		k.m(mat).face(p, pt(0, 0, 1), f);
		for (size_t i = 0; i < ring.size(); i++) k.sheet("concrete", ring[i], ring[(i + 1) % ring.size()], 0, z - thick, z);
	};
	for (int i = 0; i <= n; i++) slab(hi + 0.02 + i * STOREY, i ? SLAB : hi - lo + 0.4, "concrete");
	const V2 u = longest(ring);
	const Bounds b = bounds(ring);
	const double cx = (b.x0 + b.x1) / 2, cy = (b.y0 + b.y1) / 2;
	for (size_t i = 0; i < ring.size(); i++) {
		const Pt &p = ring[i], &q = ring[(i + 1) % ring.size()];
		const double L = jhypot(q.x - p.x, q.y - p.y);
		if (L < 0.5) continue;
		const V2 t{ (q.x - p.x) / L, (q.y - p.y) / L }, in{ -t.y, t.x };
		const int m = std::max(1, int(mround(L / 4.6)));
		for (int j = 0; j < m; j++) {
			const double s = L * j / m;
			const Pt c = pt(p.x + t.x * (s + 0.3) + in.x * 0.3, p.y + t.y * (s + 0.3) + in.y * 0.3);
			k.box("concrete", c.x, c.y, t, 0.34, 0.34, hi, top - SLAB);
			// Steel looks out of what comes next.
			for (int a : { -1, 1 }) for (int o : { -1, 1 }) k.rod("barrel_rust", pt(c.x + t.x * a * 0.1 + in.x * o * 0.1, c.y + t.y * a * 0.1 + in.y * o * 0.1, top), pt(c.x + t.x * a * 0.1 + in.x * o * 0.1, c.y + t.y * a * 0.1 + in.y * o * 0.1, top + 0.9 + 0.2 * r()), 0.03, 3);
			for (int z = 0; z < n; z++) {
				const double dice = r(), z0 = hi + z * STOREY, z1 = z0 + STOREY - SLAB, w = L / m;
				const Pt A = pt(p.x + t.x * s, p.y + t.y * s), B = pt(p.x + t.x * (s + w), p.y + t.y * (s + w));
				const double done = z == 0 ? 0.95 : 0.8 - 0.75 * z / n;       // further down more of it is finished
				if (dice < done * 0.55) { k.sheet("chimney", A, B, -0.06, z0, z1); k.sheet("chimney", B, A, 0.3, z0, z1); }
				else if (dice < done) { k.sheet("chimney", A, B, -0.06, z0, z0 + 1.0); k.sheet("chimney", B, A, 0.3, z0, z0 + 1.0); k.sheet("chimney", A, B, -0.06, z1 - 0.35, z1); }
				else if (z) k.rod("paint_red", pt(A.x + in.x * 0.1, A.y + in.y * 0.1, z0 + 1), pt(B.x + in.x * 0.1, B.y + in.y * 0.1, z0 + 1), 0.05, 3);
			}
		}
	}
	// What one sees inside: props under the next slab, and darkness.
	const Pts core = corners(cx, cy, u, 4.6, 3.4);
	bool in = true;
	for (const Pt &q : core) in = in && in_area(ring, fp.holes, q.x, q.y);
	if (in && area > 90) { k.m("concrete").box(core, hi, top + 2.7, f); k.sheet("soot", core[2], core[3], 0.03, top + 0.05, top + 2.1); }
	if (area > 160) for (double s = -0.32; s < 0.4; s += 0.32) for (double o : { -0.28, 0.28 }) {
		const Pt c = pt(cx + (u.x * s * 2 - u.y * o) * std::sqrt(area) * 0.9, cy + (u.y * s * 2 + u.x * o) * std::sqrt(area) * 0.9);
		if (in_area(ring, fp.holes, c.x, c.y)) k.box("concrete", c.x, c.y, u, 0.4, 0.4, hi, top - SLAB);
	}
	return top + 0.02;
}

namespace {
void digger(Gen &g, double x, double y, double h, double yaw, int f, double id) {
	const Kit k{ g.ms, "building", f }, p{ g.ms, "pole", f };
	const V2 u{ fd::cos(yaw), fd::sin(yaw) }, v{ -u.y, u.x };
	auto at = [&](double a, double b, double z) { return pt(x + u.x * a + v.x * b, y + u.y * a + v.y * b, h + z); };
	const char *c = hash2(id, 6) < 0.6 ? "paint_yellow" : "paint_orange";
	for (double s : { -1.05, 1.05 }) { const Pt q = at(0, s, 0); k.box("rubber", q.x, q.y, u, 3.5, 0.55, h - 0.05, h + 0.75); k.box("steel", q.x, q.y, u, 2.7, 0.57, h + 0.2, h + 0.6); }
	const double turn = yaw + (hash2(id, 7) - 0.5) * 1.6;
	const V2 a{ fd::cos(turn), fd::sin(turn) }, o{ -a.y, a.x };
	auto up = [&](double s, double t, double z) { return pt(x + a.x * s + o.x * t, y + a.y * s + o.y * t, h + z); };
	k.box("steel", x, y, a, 1.3, 1.3, h + 0.7, h + 0.95);
	Pt q = up(-0.55, 0, 0); k.box(c, q.x, q.y, a, 2.9, 2.35, h + 0.95, h + 1.75);
	q = up(-1.6, 0, 0); k.box("paint_black", q.x, q.y, a, 0.8, 2.3, h + 1.0, h + 2.0);
	q = up(0.45, 0.68, 0); k.box("glass_dark", q.x, q.y, a, 1.35, 0.9, h + 1.75, h + 2.65); k.box(c, q.x, q.y, a, 1.5, 1.0, h + 2.65, h + 2.75);
	for (double s : { -0.62, 0.62 }) for (double t : { -0.42, 0.42 }) { const Pt e = up(0.45 + s, 0.68 + t, 0); p.rod(c, at_h(e, h + 1.7), at_h(e, h + 2.7), 0.09); }
	p.rod(c, up(0.8, -0.3, 1.5), up(2.7, -0.3, 3.6), 0.42); p.rod(c, up(2.7, -0.3, 3.6), up(4.3, -0.3, 3.1), 0.36); p.rod(c, up(4.4, -0.3, 3.3), up(4.9, -0.3, 0.9), 0.28);
	p.rod("steel_light", up(1.4, -0.3, 1.5), up(2.6, -0.3, 3.1), 0.13, 6); p.rod("steel_light", up(3.0, -0.3, 3.9), up(4.4, -0.3, 3.6), 0.11, 6);
	q = up(4.75, -0.3, 0); p.box("steel", q.x, q.y, a, 0.9, 1.0, h + 0.1, h + 0.85);
	g.work_footprints.push_back(corners(x, y, u, 3.8, 3.0));
}
} // namespace

void emit_sites(Gen &g, Places &pl, const HeightFn &surface) {
	std::vector<Thing> things;
	int cranes = 14;
	auto inside = [&](double x, double y, double r) { return std::fabs(x) < g.net.half - r && std::fabs(y) < g.net.half - r; };
	auto free = [&](double x, double y, double r) { return inside(x, y, r + 1) && !pl.near_way(x, y, r + 0.5) && !pl.in_building(x, y, r + 0.3) && !pl.on_bare(x, y); };
	auto keep = [&](Pts p) { g.work_footprints.push_back(std::move(p)); pl.buildings.add(bounds(g.work_footprints.back()), &g.work_footprints.back()); };
	auto crane_by = [&](const Cover *c, const Pts &house, double id) {
		if (cranes <= 0) return;
		const Bounds b = bounds(house);
		const double cx = (b.x0 + b.x1) / 2, cy = (b.y0 + b.y1) / 2;
		for (double d = 6; d < 34; d += 3) for (int i = 0; i < 12; i++) {
			const double a = (i + hash2(id, 11)) * PI / 6, x = cx + fd::cos(a) * d, y = cy + fd::sin(a) * d;
			if ((c && !in_area(*c, x, y)) || !free(x, y, 3)) continue;
			const double w = hash2(id, 12) * PI * 2;
			tower_crane(g, pl, surface, x, y, surface(x, y), 26 + 12 * hash2(id, 13), { fd::cos(w), fd::sin(w) }, g.feat("pole", "crane"));
			keep(corners(x, y, { 1, 0 }, 5, 5));
			cranes--;
			return;
		}
	};
	for (const Cover &c : g.covers) {
		if (stopped()) return;
		if (!c.osm.tags || (*c.osm.tags)["landuse"] != "construction" || c.area < 150) continue;
		const double id = double(c.osm.id);
		Stream r(id, 31);
		const V2 u = longest(c.outer);
		const int f = g.feat("building", "building_site", c.osm);
		// The gate looks at the nearest street.
		Pts line = c.outer;
		line.push_back(line[0]);
		// Sites are often drawn to the middle of the street. The fence steps back to the kerb.
		{
			{ Pts fine; for (size_t i = 0; i + 1 < line.size(); i++) { const int k = jmax(1, int(std::ceil(dist(line[i], line[i + 1]) / 2.5))); for (int j = 0; j < k; j++) { Pt q = line[i]; q.x += (line[i + 1].x - q.x) * j / k; q.y += (line[i + 1].y - q.y) * j / k; fine.push_back(q); } } fine.push_back(fine[0]); line = fine; }
			double area = 0;
			for (size_t i = 0; i + 1 < line.size(); i++) area += line[i].x * line[i + 1].y - line[i + 1].x * line[i].y;
			const Pts was = line;
			for (size_t i = 0; i + 1 < was.size(); i++) {
				Places::Hit hit;
				const Pt &a = was[i ? i - 1 : was.size() - 2], &b = was[i + 1];
				const double L = jmax(1e-6, jhypot(b.x - a.x, b.y - a.y)), k = area > 0 ? 1 : -1, nx = -(b.y - a.y) / L * k, ny = (b.x - a.x) / L * k;
				for (double d = 0; d <= 8; d += 0.5) if (const Pt q = pt(was[i].x + nx * d, was[i].y + ny * d); !pl.carriageway(q.x, q.y, hit)) { if (d > 0) { line[i].x = q.x + nx * 0.3; line[i].y = q.y + ny * 0.3; } break; }
			}
			line.back() = line[0];
		}
		const Cum cum = cumulative(line);
		double gate = 0, best = INF;
		for (double s = 0; s < cum.back(); s += 2) { const AlongPt q = along(line, cum, s, 0); V2 w; if (inside(q.x, q.y, 6) && g.road_near && g.road_near(q.x, q.y, w)) { const double d = jhypot(w.x - q.x, w.y - q.y); if (d < best) { best = d; gate = s; } } }
		std::vector<V2> gates;
		for (double s = -3; s <= 3; s += 1) { const double e = std::fmod(gate + s + cum.back(), cum.back()); const AlongPt q = along(line, cum, e, 0); gates.push_back({ q.x, q.y }); }
		Tags t;
		t.set("fence_type", "site"); t.set("height", "2");
		Pts pieces;
		// Where a street runs through the site there is no fence on it, nor over the stairs of a station.
		if (g.o.scenery) {
			Pts run;
			auto flush = [&] { if (run.size() >= 2) emit_fence(g, pl, surface, run, t, id, gates); run.clear(); };
			for (size_t i = 0; i + 1 < line.size(); i++) {
				bool street = false;
				for (int k = 0; k <= 5 && !street; k++) { Places::Hit hit; street = by_well(g, line[i].x + (line[i + 1].x - line[i].x) * k / 5, line[i].y + (line[i + 1].y - line[i].y) * k / 5, 0.4) || pl.carriageway(line[i].x + (line[i + 1].x - line[i].x) * k / 5, line[i].y + (line[i + 1].y - line[i].y) * k / 5, hit); }
				if (street) { flush(); continue; }
				if (run.empty()) run.push_back(line[i]);
				run.push_back(line[i + 1]);
			}
			flush();
		}
		const AlongPt G = along(line, cum, gate, 0);
		std::vector<const Pts *> shells;
		for (const Footprint &fp : g.net.footprints) if (is_shell(*fp.tags) && in_area(c, fp.outer[0].x, fp.outer[0].y)) shells.push_back(&fp.outer);
		for (const Footprint &fp : g.shells) if (fp.osm.id == c.osm.id) shells.push_back(&fp.outer);
		if (!shells.empty() && c.area > 700) crane_by(&c, *shells[0], id);
		else if (shells.empty() && c.area > 700) crane_by(&c, c.outer, id);
		// Offices in containers, two high, near the gate; a digger; heaps.
		auto spot = [&](double L, double W, double from, double to, double &x, double &y, V2 &w) {
			const Bounds b = bounds(c.outer);
			double near = INF;
			for (int i = 0; i < 160; i++) {
				const double px = b.x0 + (b.x1 - b.x0) * r(), py = b.y0 + (b.y1 - b.y0) * r(), d = jhypot(px - G.x, py - G.y);
				const V2 q = r() < 0.5 ? u : V2{ -u.y, u.x };
				if (d < from || d > to || d >= near) continue;
				bool ok = true;
				for (const Pt &e : corners(px, py, q, L, W)) ok = ok && in_area(c, e.x, e.y) && free(e.x, e.y, 0.3);
				if (ok && free(px, py, jmin(L, W) / 2)) { near = d; x = px; y = py; w = q; }
			}
			return near < INF;
		};
		double x, y;
		V2 w;
		if (spot(7, 6, 5, 45, x, y, w)) {
			const double h = surface(x, y) - 0.03;
			for (int s : { -1, 1 }) for (int z = 0; z < (c.area > 1200 ? 2 : 1); z++) site_container(g, x - w.y * s * 1.26, y + w.x * s * 1.26, w, 6.06, h + z * 2.6, f, hash2(id, s * 3 + z));
			keep(corners(x, y, w, 6.4, 5.4));
		}
		for (int i = 0; i < (c.area > 2500 ? 2 : 1); i++) if (spot(8, 5, 6, 200, x, y, w)) { digger(g, x, y, surface(x, y), fd::atan2(w.y, w.x) + (r() - 0.5), f, id + i); pl.buildings.add(bounds(g.work_footprints.back()), &g.work_footprints.back()); }
		const int heaps = std::clamp(int(c.area / 450), 1, 9);
		for (int i = 0; i < heaps; i++) if (const double R = 1.6 + r() * 1.7; spot(R * 2, R * 2, 7, 300, x, y, w)) {
			const Kit k{ g.ms, "building", f };
			const double h = surface(x, y), H = R * 0.55;
			k.lathe(r() < 0.5 ? "heap_sand" : "heap_earth", x, y, { { R, h - 0.1 }, { R * 0.72, h + H * 0.45 }, { R * 0.3, h + H * 0.92 }, { 0.05, h + H } }, 10);
			keep(Kit::ring(x, y, R, 0, 8));
		}
		static const char *const KIND[] = { "pallets", "planks", "barrels", "cones", "gas_bottles", "cable_drum", "skip", "pallets", "planks", "crates", "bricks", "mixer", "bricks", "toilet" };
		const int n = std::clamp(int(c.area / 55), 6, 60);
		for (int i = 0; i < n; i++) { const Bounds b = bounds(c.outer); const double px = b.x0 + (b.x1 - b.x0) * r(), py = b.y0 + (b.y1 - b.y0) * r(), a = r() * PI, k = r(); if (in_area(c, px, py) && jhypot(px - G.x, py - G.y) > 4) things.push_back({ KIND[i < 14 ? i : int(k * 13.9)], px, py, a }); }
		// Amber lamps where the fence ends, one that lights the yard.
		for (int s : { -1, 1 }) { const AlongPt q = along(line, cum, std::fmod(gate + s * 4.2 + cum.back(), cum.back()), 0); if (inside(q.x, q.y, 1)) g.out.work_lights.insert(g.out.work_lights.end(), { q.x, q.y, surface(q.x, q.y) + 2.15, 7. }); }
	}
	// Mapped shells without a yard: things around them.
	for (const Footprint &fp : g.net.footprints) if (is_shell(*fp.tags) && !fp.part) {
		bool yard = false;
		for (const Cover &c : g.covers) yard = yard || (c.osm.tags && (*c.osm.tags)["landuse"] == "construction" && in_area(c, fp.outer[0].x, fp.outer[0].y));
		if (yard) continue;
		const double id = double(fp.osm.id);
		Stream r(id, 32);
		if (std::fabs(polygon_area(fp.outer)) > 260) crane_by(nullptr, fp.outer, id);
		const Bounds b = bounds(fp.outer);
		static const char *const KIND[] = { "planks", "bricks", "cones", "pallets", "mixer", "skip", "bricks", "toilet" };
		for (int i = 0; i < 16; i++) { const double px = b.x0 - 6 + (b.x1 - b.x0 + 12) * r(), py = b.y0 - 6 + (b.y1 - b.y0 + 12) * r(), a = r() * PI; things.push_back({ KIND[i % 8], px, py, a }); }
	}
	put_things(g, pl, things);
}

// ---------- level crossings ----------
// Half barriers on the side one drives on, with a cross and a red light. The arms move
// (scripts/game/crossings.gd), the rest stands. Tracks side by side have one pair of them.
void emit_gates(Gen &g) {
	const std::vector<RailCrossing> &C = g.traffic->rail.crossings;
	std::vector<char> done(C.size());
	for (size_t i = 0; i < C.size(); i++) {
		const RoadInfo *R = g.net.road_info.find(C[i].id);
		if (done[i] || C[i].tram || !R) continue;
		const V2 t{ R->tx, R->ty };
		double lo = 0, hi = 0;
		std::vector<int> nodes{ C[i].node };
		done[i] = 1;
		for (bool more = true; more;) {
			more = false;
			for (size_t j = 0; j < C.size(); j++) {
				const double dx = C[j].x - C[i].x, dy = C[j].y - C[i].y, s = dx * t.x + dy * t.y;
				if (done[j] || C[j].tram || std::fabs(dx * t.y - dy * t.x) > 5 || s < lo - 13 || s > hi + 13) continue;
				lo = jmin(lo, s); hi = jmax(hi, s); nodes.push_back(C[j].node); done[j] = 1; more = true;
			}
		}
		const Node *q = g.net.osm->nodes.find(C[i].id);
		const Str kind = q ? q->tags["crossing:barrier"] : Str();
		const double skew = jmax(0.45, std::fabs(t.x * fd::sin(C[i].yaw) - t.y * fd::cos(C[i].yaw))), away = 4.4 / skew, hw = R->hw;
		for (int s : { -1, 1 }) {
			const double along = (s > 0 ? hi : lo) + s * away;
			// Looking at the tracks, the right hand side (or the left, where one drives there).
			V2 r{ -t.y * s, t.x * s };
			if (g.style.left_hand) r = { -r.x, -r.y };
			const double x = C[i].x + t.x * along + r.x * (hw + 0.75), y = C[i].y + t.y * along + r.y * (hw + 0.75), h = R->h;
			if (std::fabs(x) > g.net.half - 2 || std::fabs(y) > g.net.half - 2) continue;
			const int f = g.feat("pole", "level_crossing", C[i].id);
			const Kit k{ g.ms, "pole", f };
			const V2 face{ t.x * s, t.y * s };          // toward whoever comes
			k.box("concrete", x, y, t, 0.6, 0.6, h - 0.3, h + 0.1); k.box("steel_light", x, y, t, 0.4, 0.34, h + 0.1, h + 1.15);
			const double px = x + r.x * 0.55, py = y + r.y * 0.55;
			k.tube("steel_light", px, py, 0.06, 0.06, h - 0.1, h + 3.1, true, 6);
			auto on = [&](double a, double z, double d) { return pt(px + r.x * a + face.x * d, py + r.y * a + face.y * d, h + z); };
			for (int m : { -1, 1 }) {               // the cross, red at its ends
				k.rod("paint_white", on(-0.42, 2.7 - m * 0.3, 0.1), on(0.42, 2.7 + m * 0.3, 0.1), 0.15);
				for (int e : { -1, 1 }) k.rod("paint_red", on(e * 0.42, 2.7 + m * e * 0.3, 0.1), on(e * 0.6, 2.7 + m * e * 0.43, 0.1), 0.152);
			}
			const Pt b = on(0, 0, 0.08);
			k.box("paint_black", b.x, b.y, r, 0.36, 0.16, h + 1.65, h + 2.25);
			g.out.points.insert(g.out.points.end(), { x, y, 0.35 });
			if (!kind.in({ "no", "none" })) g.out.gates.push_back({ x, y, h, fd::atan2(-r.y, -r.x), kind == "full" || hw < 2.4 ? hw * 2 + 0.9 : hw + 0.6, nodes });
			// Where to wait.
			rect(g.ms.get("marking", "marking_white"), C[i].x + t.x * (along + s * 1.3) + r.x * hw / 2, C[i].y + t.y * (along + s * 1.3) + r.y * hw / 2, t, 0.4, hw - 0.3, h + MARK_DH, f);
		}
	}
}
} // namespace osmcore::gen
