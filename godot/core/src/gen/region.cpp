// The looks of houses by country, and what belongs to them: heavy cornices, steps up to the door, bay windows,
// porches, water tanks, wires on wooden poles. What the map says about a house always wins (walls.cpp).
#include "region.h"
#include "../util/json.h"
#include "deco.h"

namespace osmcore::gen {
namespace {
double roll(double id, double k) { return hash3(id, 977, k); }
const char *const NAMES[RegionStyle::KINDS] = { "tower", "office", "block", "row", "house", "shop", "works" };
std::vector<RegionStyle::Pick> picks(const Json &j) {
	std::vector<RegionStyle::Pick> l;
	double sum = 0;
	for (const auto &[k, v] : j.members) if (v.number() > 0) { sum += v.number(); l.push_back({ k, sum }); }
	for (auto &p : l) p.upto /= sum;
	return l;
}
// A flat prism over a ring that bends one way only.
void prism(MeshBuf &b, const Pts &ring, double z0, double z1, int f) {
	Pts top, under;
	Pt c;
	for (const Pt &q : ring) { top.push_back(pt(q.x, q.y, z1)); under.push_back(pt(q.x, q.y, z0)); c.x += q.x / double(ring.size()); c.y += q.y / double(ring.size()); }
	b.face(top, pt(0, 0, 1), f); b.face(under, pt(0, 0, -1), f);
	for (size_t i = 0; i < ring.size(); i++) { const size_t k = (i + 1) % ring.size(); b.face({ under[i], under[k], top[k], top[i] }, pt((ring[i].x + ring[k].x) / 2 - c.x, (ring[i].y + ring[k].y) / 2 - c.y, 0), f); }
}
} // namespace

const std::string &region_pick(const std::vector<RegionStyle::Pick> &l, double dice) {
	static const std::string none;
	for (const auto &p : l) if (dice < p.upto) return p.what;
	return l.empty() ? none : l.back().what;
}
std::shared_ptr<RegionStyle> region_style(const std::string &text) {
	bool ok = false;
	const Json j = Json::parse(text, &ok);
	if (text.empty() || !ok) return nullptr;
	auto r = std::make_shared<RegionStyle>();
	for (int k = 0; k < RegionStyle::KINDS; k++) {
		const Json &q = j["kinds"][NAMES[k]];
		RegionStyle::Look &l = r->look[k];
		l.walls = picks(q["walls"]); l.roofs = picks(q["roofs"]); l.trims = picks(q["trims"]); l.flats = picks(q["flats"]); l.pitch = q["pitch"].number();
		if (const Json &s = q["roof"]; !s.str.empty()) l.roof = { { s.str, 1 } }; else l.roof = picks(s);
		if (const std::vector<double> &s = q["storeys"].numbers(); s.size() == 2) { l.lo = int(s[0]); l.hi = int(s[1]); }
		l.cornice = q["cornice"].number(); l.tank = q["tank"].number(); l.stoop = q["stoop"].number(); l.bay = q["bay"].number(); l.porch = q["porch"].number(); l.low_bay = q["low_bay"].number(); l.door = q["door"].number();
	}
	if (const Json &q = j["arena"]; q.type == Json::Object) {
		ArenaStyle &a = r->arena;
		a.known = true; a.roof = q["roof"].str; a.cover = q["cover"].str; a.trim = q["trim"].str;
		a.walls = picks(q["walls"]); a.drum = picks(q["drum"]); a.stripes = int(q["stripes"].number());
		a.clear = q["clear"].truthy(); a.masts = q["masts"].truthy(); a.ribs = q["ribs"].truthy(); a.lights = q["lights"].truthy();
	}
	const Json &s = j["streets"];
	r->far_signals = s["far_signals"].truthy(); r->poles = s["poles"].number(); r->taxi = int(s["taxi"].number(0xe9deb4));
	r->lawns = s["lawns"].truthy(); r->signs = s["signs"].str; r->cycle = s["cycle"].str; r->name_signs = s["names"].truthy(); r->name_walls = s["on_walls"].truthy(); r->beacons = s["beacons"].truthy();
	return r;
}
std::vector<size_t> attic_walls(const Gen &g, const Footprint &fp, const Pts &outer, double back) {
	std::vector<size_t> l;
	for (size_t i = 0; i < outer.size(); i++) {
		const Pt &a = outer[i], &b = outer[(i + 1) % outer.size()];
		const double L = jhypot(b.x - a.x, b.y - a.y);
		if (L < 1.5) continue;
		const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L }, n{ t.y, -t.x };
		bool ok = true;
		double deep = 0;
		for (const Pt &q : outer) { const double d = -((q.x - a.x) * n.x + (q.y - a.y) * n.y); ok = ok && d > -0.3; deep = jmax(deep, d); }
		if (g.old_town_other) for (double k : { 0.2, 0.5, 0.8 }) ok = ok && !g.old_town_other(pt(a.x + (b.x - a.x) * k + n.x * 0.9, a.y + (b.y - a.y) * k + n.y * 0.9), &fp);
		if (ok && deep > 2.2 * back) l.push_back(i);
	}
	return l;
}
int region_kind(Str t, double storeys, double area, bool attached, bool part) {
	using R = RegionStyle;
	if (t.in({ "church", "cathedral", "chapel", "mosque", "temple", "synagogue", "shrine", "monastery", "roof", "carport", "garage", "garages", "shed", "hut", "kiosk", "container", "toilets", "transformer_tower", "service", "greenhouse", "tower", "ruins", "castle", "terminal", "stadium", "grandstand", "train_station", "column", "parking" })) return -1;
	if (t.in({ "industrial", "warehouse", "manufacture", "factory", "logistics", "hangar", "barn", "farm_auxiliary" })) return storeys > 9 ? R::Tower : R::Works;
	const bool home = t.in({ "house", "detached", "semidetached_house", "terrace", "bungalow", "farm", "cabin", "villa" });
	const bool trade = t.in({ "commercial", "retail", "office", "supermarket", "hotel", "school", "university", "college", "hospital", "public", "civic", "government" });
	if (storeys > 11) return R::Tower;
	if (part && storeys <= 0) return -1;
	if (trade) return storeys > 3 || (storeys <= 0 && area > 700) ? R::Office : R::Shop;
	if (home) return attached || t == "terrace" ? R::Row : R::House;
	if (t.in({ "apartments", "dormitory" })) return attached && storeys > 0 && storeys < 4.5 && area < 230 ? R::Row : R::Block;
	if (attached) return storeys >= 4.5 || area > 260 ? R::Block : R::Row;
	return storeys >= 3.8 || area > 330 ? R::Block : R::House;
}

namespace {
struct Site {                                   // what the things on and before a house have to know
	Gen &g;
	const HeightFn &ground_at;
	Buckets<const Block *> near{ 20 };
	SegmentGrid<double> ways{ 30 }, lanes{ 30 };             // half width with the pavements, without
	double rim = 0;
	bool house(const Pt &p, const Footprint *own, double h) const {
		for (const Block *b : near.at(p.x, p.y)) if (b->fp != own && b->top > h && inside_ring(p, *b->outer)) return true;
		return false;
	}
	bool way(const Pt &p, double pad = 0) { for (auto *it : ways.query(p, 25)) { const Near c = closest_on_segment(p, it->a, it->b); if (jhypot(c.x - p.x, c.y - p.y) < it->data + pad) return true; } return false; }
	bool open(const Footprint *own, const Front &w, double s, double z, double out) const {
		const Pt p = w.at(s, out);
		return std::fabs(p.x) < rim && std::fabs(p.y) < rim && !house(p, own, z) && !stairs_at(g, w.at(s, 0.4)) && !stairs_at(g, w.at(s, 1.2));
	}
	// Room before a door: no way, no house, nearly level. z: the ground at the wall.
	bool room(const Footprint *own, const Front &w, double s0, double s1, double deep, double &z) {
		double lo = INF, hi = -INF;
		for (double s = s0; s <= s1 + 0.01; s += jmax(0.4, (s1 - s0) / 4)) for (double d = 0.3; d <= deep + 0.01; d += 0.6) {
			const Pt p = w.at(s, d);
			if (!open(own, w, s, ground_at(p.x, p.y) + 0.5, d) || way(p)) return false;
			const double h = ground_at(p.x, p.y);
			lo = jmin(lo, h); hi = jmax(hi, h);
		}
		z = hi;
		return hi - lo < 0.5;
	}
};
void door(Gen &g, const Front &w, double s, double z, double wide) { const Pt p = w.at(s); g.out.doors.insert(g.out.doors.end(), { p.x, p.y, z, w.n.x, w.n.y, 1, wide }); }

// A cornice of sheet metal: a board, brackets, and what they carry, up to the edge of the roof.
void cornice(const dark::Mason &M, const char *mat, const Front &w, double top, bool left, bool right, double big) {
	const double s0 = left ? -0.55 * big : 0, s1 = w.L + (right ? 0.55 * big : 0), z = top + 0.3;
	M.bar(mat, w, 0, w.L, 0, 0.14, z - 1.05 * big, z - 0.12);
	M.bar(mat, w, s0, s1, 0, 0.55 * big, z - 0.12, z + 0.14);
	M.bar(mat, w, s0 - (left ? 0.1 : 0), s1 + (right ? 0.1 : 0), 0, 0.66 * big, z + 0.14, z + 0.3);
	M.bar(mat, w, 0, w.L, 0, 0.2, z - 1.15 * big, z - 1.0 * big);
	const int n = std::max(1, int(mround(w.L / (w.L > 30 ? 1.9 : 0.95))));
	for (int i = 0; i <= n; i++) { const double s = std::clamp(w.L * i / n, 0.12, w.L - 0.12), h = i == 0 || i == n ? 0.95 : 0.6; M.bar(mat, w, s - 0.09, s + 0.09, 0.1, 0.42 * big, z - h * big, z - 0.1); }
}
// Steps with iron rails up to a door half a storey high. false: no room for them.
bool stoop(Site &S, const Regional &R, const Front &w, double s, const char *mat) {
	for (int n : { 6, 4, 3 }) {
		const double deep = 1.0 + 0.3 * n, rise = 0.17 * n;
		double z;
		if (!S.room(R.fp, w, s - 0.9, s + 0.9, deep + 0.3, z)) continue;
		const Kit solid{ S.g.ms, "building", R.f }, thin{ S.g.ms, "pole", R.f };
		const V2 u = w.t;
		auto block = [&](double d0, double d1, double wd, double z0, double z1) { const Pt c = w.at(s, (d0 + d1) / 2); solid.box(mat, c.x, c.y, u, wd, d1 - d0, z0, z1); };
		block(0, 1.0, 1.7, z - 0.6, z + rise);
		for (int k = 1; k < n; k++) block(1.0 + 0.3 * (k - 1), 1.0 + 0.3 * k, 1.5, z - 0.6, z + rise - 0.17 * k);
		for (double e : { -0.78, 0.78 }) {
			auto at = [&](double d, double h) { const Pt p = w.at(s + e, d); return pt(p.x, p.y, h); };
			const double d1 = 1.0 + 0.3 * (n - 1);
			thin.rod("paint_black", at(0.1, z + rise + 0.95), at(1.0, z + rise + 0.95), 0.05);
			thin.rod("paint_black", at(1.0, z + rise + 0.95), at(d1, z + 0.17 + 0.95), 0.05);
			for (double d : { 0.1, 0.55, 1.0 }) thin.rod("paint_black", at(d, z + rise), at(d, z + rise + 0.95), 0.03, 3);
			for (int k = 1; k < n; k++) thin.rod("paint_black", at(1.0 + 0.3 * k - 0.12, z - 0.1), at(1.0 + 0.3 * k - 0.12, z + rise - 0.17 * k + 0.95), k == n - 1 ? 0.07 : 0.03, k == n - 1 ? 4 : 3);
		}
		door(S.g, w, s, z + rise, 1.3);
		return true;
	}
	return false;
}
// A bay window from the first floor to the roof.
void bay(const dark::Mason &M, const char *trim, const Regional &R, const Front &w, double s, double z0) {
	const double a = 1.1, b = 1.65, d = 0.85;
	const Pts ring{ w.at(s - b), w.at(s - a, d), w.at(s + a, d), w.at(s + b) };
	MeshBuf &m = M.solid(R.wall.c_str());
	for (int i = 0; i < 3; i++) {
		const Pt &p = ring[size_t(i)], &q = ring[size_t(i) + 1];
		const double l = dist(p, q);
		const std::vector<Span> uv{ { 0, z0 - R.base }, { l, z0 - R.base }, { l, R.top - R.base }, { 0, R.top - R.base } };
		m.face({ pt(p.x, p.y, z0), pt(q.x, q.y, z0), pt(q.x, q.y, R.top), pt(p.x, p.y, R.top) }, pt((q.y - p.y), -(q.x - p.x), 0), M.f, &uv);
	}
	auto slab = [&](double grow, double lo, double hi) {
		const Pts r{ w.at(s - b - grow, -0.1), w.at(s - b - grow, 0.02), w.at(s - a - grow, d + grow), w.at(s + a + grow, d + grow), w.at(s + b + grow, 0.02), w.at(s + b + grow, -0.1) };
		prism(M.solid(trim), r, lo, hi, M.f);
	};
	slab(0.1, z0 - 0.28, z0 + 0.06);
	slab(0.12, R.top - 0.25, R.top + 0.12); slab(0.3, R.top + 0.12, R.top + 0.32);
	for (int k = 2; k < 12; k++) { const double z = storey_line(M.f, R.top - R.base, k); if (std::isnan(z)) break; slab(0.07, R.base + z - 0.12, R.base + z + 0.03); }
}
// A bay on the ground, one or two storeys high, with a little lead on top: every second street in England.
bool low_bay(Site &S, const dark::Mason &M, const char *trim, const Regional &R, const Front &w, double s, int storeys) {
	const double a = 0.75, b = 1.2, d = 0.75, tall = R.top - R.base;
	double top = storey_line(R.f, tall, storeys), z;
	if (std::isnan(top)) top = storeys == 1 && tall < 6 ? tall - 0.35 : NAN;
	if (std::isnan(top) || !S.room(R.fp, w, s - b, s + b, d + 0.3, z)) return false;
	top += R.base - 0.1;
	if (top - z < 2) return false;
	const Pts ring{ w.at(s - b), w.at(s - a, d), w.at(s + a, d), w.at(s + b) };
	const Kit solid{ S.g.ms, "building", R.f };
	auto slab = [&](const char *m, double grow, double lo, double hi) {
		prism(solid.m(m), { w.at(s - b - grow, -0.1), w.at(s - b - grow, 0.02), w.at(s - a - grow, d + grow), w.at(s + a + grow, d + grow), w.at(s + b + grow, 0.02), w.at(s + b + grow, -0.1) }, lo, hi, R.f);
	};
	for (int k = 0; k < storeys; k++) {
		const double lo = k ? R.base + storey_line(R.f, tall, k) : z - 0.4, hi = k + 1 == storeys ? top : R.base + storey_line(R.f, tall, k + 1), sill = (k ? lo : z) + 0.85, head = hi - 0.4;
		slab(R.wall.c_str(), 0, lo, sill - 0.08); slab(trim, 0.05, sill - 0.08, sill); slab(trim, 0.03, head, hi);
		for (int i = 0; i < 3; i++) {           // the panes, with posts between
			const Pt &p = ring[size_t(i)], &q = ring[size_t(i) + 1];
			const V2 t = norm(q.x - p.x, q.y - p.y), n{ t.y, -t.x };
			solid.m("glass_dim").face({ pt(p.x, p.y, sill), pt(q.x, q.y, sill), pt(q.x, q.y, head), pt(p.x, p.y, head) }, pt(n.x, n.y, 0), R.f);
			for (const Pt &o : { p, q }) solid.box(trim, o.x - n.x * 0.03, o.y - n.y * 0.03, t, 0.13, 0.13, sill, head);
			const Pt m = pt((p.x + q.x) / 2, (p.y + q.y) / 2);
			if (i == 1) solid.box(trim, m.x, m.y, t, 0.07, 0.08, sill, head);
			solid.box(trim, m.x, m.y, t, dist(p, q), 0.07, sill + (head - sill) * 0.62, sill + (head - sill) * 0.62 + 0.06);
		}
	}
	slab("wall_plain@05", 0.12, top, top + 0.1); slab("wall_plain@05", -0.08, top + 0.1, top + 0.24);
	return true;
}
// The steep roof of Paris: a window over every other, and at the walls to the neighbours the rows of chimneys.
void attic(Site &S, const dark::Mason &M, const Regional &R, const char *trim) {
	const std::vector<size_t> free = attic_walls(S.g, *R.fp, R.outer);
	const double top = R.top, H = R.attic;
	const int look = int(roll(R.id, 61) * 3);
	for (size_t i = 0; i < R.outer.size(); i++) {
		const Pt &a = R.outer[i], &b = R.outer[(i + 1) % R.outer.size()];
		const double L = dist(a, b);
		if (L < 1.7) continue;
		const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L };
		const Front w{ a, b, t, { t.y, -t.x }, L };
		if (std::find(free.begin(), free.end(), i) != free.end()) {
			const int n = std::max(1, int(mround(L / 3)));
			// Where the wall goes straight on there is no corner to keep clear of.
			auto on = [&](size_t j) { const Pt &p = R.outer[j], &q = R.outer[(j + 1) % R.outer.size()]; const V2 u = norm(q.x - p.x, q.y - p.y); return u.x * t.x + u.y * t.y > 0.97 && std::find(free.begin(), free.end(), j) != free.end(); };
			const double c0 = on((i + R.outer.size() - 1) % R.outer.size()) ? 0.1 : ATTIC + 0.1, c1 = on((i + 1) % R.outer.size()) ? 0.1 : ATTIC + 0.1;
			for (int k = 0; k < n; k++) {
				const double s = L * (k + 0.5) / n, W = 0.62, z0 = top + 0.3, z1 = top + 1.95;
				if (s < c0 + W || s > L - c1 - W || S.house(w.at(s, -0.2), R.fp, top + 0.5)) continue;
				M.bar(trim, w, s - W - 0.13, s + W + 0.13, -ATTIC, -0.2, z0 - 0.3, z1 + 0.14);
				M.bar(trim, w, s - W - 0.22, s + W + 0.22, -ATTIC, -0.1, z1 + 0.14, z1 + 0.26);
				M.flat("glass_dim", w, { { s - W, z0 }, { s + W, z0 }, { s + W, z1 }, { s - W, z1 } }, -0.185);
				M.bar("paint_white", w, s - 0.035, s + 0.035, -0.2, -0.15, z0, z1);
				for (double e : { -W, W - 0.06 }) M.bar("paint_white", w, s + e, s + e + 0.06, -0.2, -0.15, z0, z1);
				M.bar("paint_white", w, s - W, s + W, -0.2, -0.15, z0 + 1.1, z0 + 1.15);
				if (look == 1 || (look == 2 && k % 2)) { M.flat(trim, w, { { s - W - 0.22, z1 + 0.26 }, { s + W + 0.22, z1 + 0.26 }, { s, z1 + 0.62 } }, -0.12, true); }
				else if (look == 2) { dark::Shape r; for (int q = 0; q <= 8; q++) r.push_back({ s + (W + 0.15) * fd::cos(PI * q / 8), z1 + 0.26 + 0.36 * fd::sin(PI * q / 8) }); M.flat(trim, w, r, -0.12, true); }
			}
		} else if (L > 5 && roll(R.id, 62 + double(i)) < 0.75) {
			const double wide = std::clamp(L * 0.3, 1.8, 4.5), s = std::clamp(L * (0.3 + 0.4 * roll(R.id, 80 + double(i))), wide / 2 + 1.4, L - wide / 2 - 1.4), z1 = top + H + 1.3 + roll(R.id, 90 + double(i));
			if (L < wide + 3) continue;
			const Kit k{ S.g.ms, "building", R.f };
			const Pt c = w.at(s, -0.35);
			if (S.house(c, R.fp, top + H)) continue;
			k.box(roll(R.id, 63) < 0.2 ? "chimney" : roll(R.id, 63) < 0.6 ? "wall_plain@13" : "wall_plain@17", c.x, c.y, t, wide, 0.5, top, z1);
			k.box("parapet", c.x, c.y, t, wide + 0.14, 0.64, z1, z1 + 0.12);
			for (double q = s - wide / 2 + 0.25; q < s + wide / 2 - 0.15; q += 0.42) { const Pt p = w.at(q, -0.35); k.tube("wall_plain@09", p.x, p.y, 0.14, 0.11, z1 + 0.12, z1 + 0.62 + 0.2 * (int(q * 7) % 3 == 0), true, 6); }
		}
	}
}
// Boards to sit on, posts, a roof, and the door in the middle.
bool porch(Site &S, const Regional &R, const Front &w, const char *trim, const char *roof) {
	const double L = jmin(w.L - 0.8, 7.5), s = w.L / 2, D = 2.1;
	double z;
	if (L < 3.5 || !S.room(R.fp, w, s - L / 2, s + L / 2, D + 1.1, z)) return false;
	const Kit solid{ S.g.ms, "building", R.f }, thin{ S.g.ms, "pole", R.f };
	const double deck = z + 0.34, H = deck + 2.45;
	auto box = [&](const Kit &k, const char *m, double s0, double s1, double d0, double d1, double z0, double z1) { const Pt c = w.at((s0 + s1) / 2, (d0 + d1) / 2); k.box(m, c.x, c.y, w.t, s1 - s0, d1 - d0, z0, z1); };
	box(solid, "wall_plain@15", s - L / 2, s + L / 2, 0, D, z - 0.5, deck);
	box(solid, "wall_plain@15", s - 0.8, s + 0.8, D, D + 0.35, z - 0.5, z + 0.17);
	const int n = std::max(2, int(mround(L / 2.4)) + 1);
	for (int i = 0; i < n; i++) {
		const double at = s - L / 2 + 0.12 + (L - 0.24) * i / (n - 1);
		box(thin, trim, at - 0.08, at + 0.08, D - 0.22, D - 0.06, deck, H);
		if (i + 1 < n) {                        // the rail, open at the steps
			const double to = s - L / 2 + 0.12 + (L - 0.24) * (i + 1) / (n - 1);
			if (at < s + 0.75 && to > s - 0.75) continue;
			box(thin, trim, at, to, D - 0.18, D - 0.1, deck + 0.78, deck + 0.86); box(thin, trim, at, to, D - 0.17, D - 0.11, deck + 0.12, deck + 0.17);
			for (double q = at + 0.25; q < to - 0.1; q += 0.25) box(thin, trim, q - 0.02, q + 0.02, D - 0.16, D - 0.12, deck + 0.17, deck + 0.78);
		}
	}
	box(thin, trim, s - L / 2, s + L / 2, D - 0.24, D - 0.04, H, H + 0.22);
	// A lean-to.
	MeshBuf &r = S.g.ms.get("building", roof), &t = S.g.ms.get("building", trim);
	auto at = [&](double q, double d, double h) { const Pt p = w.at(q, d); return pt(p.x, p.y, h); };
	const double l = s - L / 2 - 0.25, e = s + L / 2 + 0.25, lo = H + 0.22, hi = H + 0.85;
	r.face({ at(l, D + 0.25, lo + 0.05), at(e, D + 0.25, lo + 0.05), at(e, 0, hi), at(l, 0, hi) }, pt(w.n.x * 0.3, w.n.y * 0.3, 1), R.f);
	t.face({ at(l, D + 0.25, lo - 0.1), at(e, D + 0.25, lo - 0.1), at(e, 0, lo - 0.1), at(l, 0, lo - 0.1) }, pt(0, 0, -1), R.f);
	t.face({ at(l, D + 0.25, lo - 0.1), at(e, D + 0.25, lo - 0.1), at(e, D + 0.25, lo + 0.05), at(l, D + 0.25, lo + 0.05) }, pt(w.n.x, w.n.y, 0), R.f);
	for (double q : { l, e }) t.face({ at(q, D + 0.25, lo - 0.1), at(q, 0, lo - 0.1), at(q, 0, hi), at(q, D + 0.25, lo + 0.05) }, pt(q == l ? -w.t.x : w.t.x, q == l ? -w.t.y : w.t.y, 0), R.f);
	door(S.g, w, s, deck, 1.05);
	return true;
}
// A wooden barrel on iron legs.
void tank(Site &S, const Regional &R) {
	const HouseBox box = house_box(R.outer);
	if (!box.ok) return;
	const double r = 1.5 + 0.7 * roll(R.id, 31);
	for (int k = 0; k < 24; k++) {
		const double a = (roll(R.id, 40 + k) * 2 - 1) * box.A, b = (roll(R.id, 70 + k) * 2 - 1) * box.B;
		const Pt c = pt(box.cx + box.u.x * a + box.v.x * b, box.cy + box.u.y * a + box.v.y * b);
		if (!inside_ring(c, R.outer) || S.house(c, R.fp, R.top)) continue;
		bool ok = !stairs_at(S.g, c);
		for (size_t i = 0; i < R.outer.size() && ok; i++) { const Near q = closest_on_segment(c, R.outer[i], R.outer[(i + 1) % R.outer.size()]); ok = jhypot(q.x - c.x, q.y - c.y) > r + 1.1; }
		for (const Spot &q : R.units) ok = ok && jhypot(q.x - c.x, q.y - c.y) > q.r + r + 0.3;
		if (!ok) continue;
		const Kit solid{ S.g.ms, "building", R.f }, thin{ S.g.ms, "pole", R.f };
		const double z = R.top + 2.2 + 1.6 * roll(R.id, 32), h = r * 1.9;
		const char *wood = roll(R.id, 33) < 0.6 ? "wall_plain@06" : "wall_plain@05";
		for (int i = 0; i < 4; i++) {
			auto leg = [&](int q, double h) { const double w = PI / 4 + q * PI / 2; return pt(c.x + fd::cos(w) * r * 0.85, c.y + fd::sin(w) * r * 0.85, h); };
			thin.rod("steel", leg(i, R.top), leg(i, z), 0.16); thin.rod("steel", leg(i, R.top + 0.3), leg(i + 1, z - 0.2), 0.06, 3); thin.rod("steel", leg(i + 1, R.top + 0.3), leg(i, z - 0.2), 0.06, 3);
		}
		solid.box("steel", c.x, c.y, box.u, r * 1.9, r * 1.9, z, z + 0.15);
		solid.tube(wood, c.x, c.y, r, r * 0.97, z + 0.15, z + 0.15 + h, true, 14);
		for (double q : { 0.12, 0.36, 0.62, 0.88 }) solid.tube("steel", c.x, c.y, r + 0.03, r + 0.03, z + 0.15 + h * q, z + 0.21 + h * q, false, 14);
		solid.tube("wall_plain@03", c.x, c.y, r * 1.1, 0.05, z + 0.15 + h, z + 0.15 + h + r * 0.6, false, 14);
		thin.rod("steel", pt(c.x, c.y, R.top), pt(c.x, c.y, z), 0.2);
		return;
	}
}
// Wires from pole to pole, on one side of streets with small houses.
void wires(Site &S, double share) {
	Gen &g = S.g;
	Buckets<V2> homes(40);
	for (const Regional &R : g.regional) if (R.kind == RegionStyle::House || R.kind == RegionStyle::Row) homes.put(R.outer[0].x, R.outer[0].y, { R.outer[0].x, R.outer[0].y });
	for (const Edge &e : g.net.road.edges) {
		if (e.prof.tunnel || e.prof.bridge || !Str(e.prof.cls).in({ "residential", "unclassified", "tertiary", "secondary" }) || e.pts.size() < 2) continue;
		// One mind along a street: by its name.
		const Str name = e.way ? e.way->tags["name"] : Str();
		double id = double(e.way ? e.way->id : 0);
		if (name) { uint32_t h = 2166136261u; for (const char c : std::string(name)) h = (h ^ uint8_t(c)) * 16777619u; id = h & 0xffffff; }
		if (roll(id, 51) >= share) continue;
		const Cum cum = cumulative(e.pts);
		const double L = cum.back();
		if (L < 30) continue;
		const int n = std::max(1, int(mround((L - 12) / 38)));
		// North or east of the street, whichever way it is drawn.
		const V2 whole = norm(e.pts.back().x - e.pts[0].x, e.pts.back().y - e.pts[0].y);
		const double sg = (std::fabs(whole.x) > std::fabs(whole.y) ? whole.x : -whole.y) > 0 ? 1 : -1;
		const double off = jmax(e.prof.hwL, e.prof.hwR) + 0.55;
		struct Post { Pt at; V2 n; bool ok; };
		std::vector<Post> l;
		int houses = 0;
		for (int i = 0; i <= n; i++) {
			const PtS p = point_at(e.pts, cum, 6 + (L - 12) * i / n);
			const Pt &a = e.pts[size_t(p.seg)], &b = e.pts[size_t(p.seg) + 1];
			const V2 t = norm(b.x - a.x, b.y - a.y), nn{ -t.y * sg, t.x * sg };
			Post q{ pt(p.x + nn.x * off, p.y + nn.y * off), nn, true };
			bool lived = false;
			for (int di = -1; di < 2; di++) for (int dj = -1; dj < 2; dj++) for (const V2 &h : homes.at(p.x, p.y, di, dj)) lived = lived || jhypot(h.x - p.x, h.y - p.y) < 36;
			houses += lived;
			q.ok = std::fabs(q.at.x) < S.rim && std::fabs(q.at.y) < S.rim && !S.house(q.at, nullptr, -INF);
			for (auto *it : S.lanes.query(q.at, 25)) { const Near c = closest_on_segment(q.at, it->a, it->b); if (jhypot(c.x - q.at.x, c.y - q.at.y) < it->data + 0.3) q.ok = false; }
			q.at.h = S.ground_at(q.at.x, q.at.y);
			l.push_back(q);
		}
		if (houses * 2 <= n) continue;
		const int f = g.feat("pole", "utility");
		const Kit k{ g.ms, "pole", f };
		const double H = 9.2;
		for (size_t i = 0; i < l.size(); i++) {
			const Post &p = l[i];
			if (!p.ok) continue;
			k.tube("wall_plain@06", p.at.x, p.at.y, 0.17, 0.11, p.at.h - 0.2, p.at.h + H, true, 7);
			auto at = [&](const Post &q, double a, double z) { return pt(q.at.x - q.n.x * a, q.at.y - q.n.y * a, q.at.h + z); };
			for (double z : { H - 0.5, H - 1.5 }) k.rod("wall_plain@06", at(p, -1.1, z), at(p, 1.1, z), 0.12);
			for (double a : { -1.0, -0.45, 1.0 }) k.tube("wall_plain@07", at(p, a, 0).x, at(p, a, 0).y, 0.05, 0.03, p.at.h + H - 0.44, p.at.h + H - 0.26, true, 5);
			if (i % 3 == 1) k.tube("steel_light", at(p, 0.42, 0).x, at(p, 0.42, 0).y, 0.28, 0.28, p.at.h + H - 2.9, p.at.h + H - 1.8, true, 9);       // a transformer
			g.out.points.insert(g.out.points.end(), { p.at.x, p.at.y, 0.2 });
			if (i + 1 >= l.size() || !l[i + 1].ok) continue;
			const Post &q = l[i + 1];
			for (auto [a, z, w] : { std::tuple(-1.0, H - 0.25, 0.025), std::tuple(-0.45, H - 0.25, 0.025), std::tuple(1.0, H - 0.25, 0.025), std::tuple(0.12, H - 2.6, 0.06) }) {
				const Pt s = at(p, a, z), t = at(q, a, z);
				const double sag = dist(s, t) * 0.022;
				Pt last = s;
				for (int m = 1; m <= 5; m++) { const double v = m / 5.0; Pt c = pt(s.x + (t.x - s.x) * v, s.y + (t.y - s.y) * v, s.h + (t.h - s.h) * v - sag * 4 * v * (1 - v)); k.rod("paint_black", last, c, w, 3); last = c; }
			}
		}
	}
}
} // namespace

// Who crosses whom: plates with the names of the streets on a post at a corner, one above the other, each along
// its street and to be read from both sides.
void emit_name_signs(Gen &g, const HeightFn &surface) {
	const double rim = g.o.half - 3;
	// The walls they can be screwed to.
	struct Wall { Front w; const Footprint *fp; int f; };
	std::deque<Wall> walls;
	SegmentGrid<const Wall *> near{ 20 };
	if (g.region->name_walls) for (const Regional &R : g.regional) if (R.top - R.base > 4.4) for (const Front &w : dark::fronts(R.outer)) if (w.L > 2.2) { walls.push_back({ w, R.fp, R.f }); near.insert(w.a, w.b, &walls.back()); }
	SegmentGrid<char> shops{ 20 };
	for (const ShopSign &q : g.out.shops) shops.insert(pt(q.x - 0.1, q.y), pt(q.x + 0.1, q.y), 0);
	const std::vector<Block> blocks = walls.empty() ? std::vector<Block>() : blocks_of(g);
	Buckets<const Block *> houses{ 20 };
	for (const Block &b : blocks) houses.add(bounds(*b.outer), &b);
	auto plate = [&](const Pt &p, V2 out, double z, const std::string &name) {
		size_t n = 0;
		for (const char c : name) n += (c & 0xC0) != 0x80;
		std::string t = name;
		for (char &c : t) if (c == '|') c = '/';
		g.out.boards.push_back({ p.x, p.y, z, fd::atan2(out.y, out.x), std::clamp(0.24 + 0.075 * double(n), 0.6, 1.6), 0.36, "street||n:" + t });
	};
	auto on_walls = [&](double x, double y, V2 d, const std::string &name) {
		int done = 0;
		for (int side : { 1, -1 }) {            // on either side of this street the house at the corner
			double best = INF;
			Pt at;
			V2 out;
			for (auto *it : near.query(pt(x, y), 34)) {
				const Front &w = it->data->w;
				if (std::fabs(w.n.x * d.x + w.n.y * d.y) > 0.3) continue;
				const double q = (w.a.x - x) * d.x + (w.a.y - y) * d.y, r = (w.b.x - x) * d.x + (w.b.y - y) * d.y, off = (w.a.x - x) * -d.y + (w.a.y - y) * d.x;
				if (off * side < 2 || off * side > 17 || (w.n.x * -d.y + w.n.y * d.x) * side > -0.9) continue;      // it looks at the street
				const double s = q < r ? 1.1 : w.L - 1.1, along = jmin(q, r) + 1.1;
				if (along < 1 || along > 30 || along + std::fabs(off) >= best) continue;
				const Pt p = w.at(s), o = w.at(s, 0.6);
				bool ok = std::fabs(p.x) < rim && std::fabs(p.y) < rim && shops.query(p, 1.7).empty();
				for (const Block *b : houses.at(o.x, o.y)) ok = ok && !(b->fp != it->data->fp && inside_ring(o, *b->outer));
				if (ok) { best = along + std::fabs(off); at = w.at(s, 0.06); out = w.n; }
			}
			if (best == INF) continue;
			plate(at, out, surface(at.x + out.x * 0.5, at.y + out.y * 0.5) + 3.15, name); done++;
		}
		return done;
	};
	std::vector<Pt> done;
	for (const auto &[id, J] : g.net.road.junctions) {
		if (J.ends.size() < 3) continue;
		struct Arm { double a; V2 d; std::string name; };
		std::vector<Arm> arms;
		for (const End &e : J.ends) {
			if (e.edge->prof.tunnel || e.edge->prof.bridge) { arms.clear(); break; }
			const EdgeSeg &seg = e.at_start ? e.edge->segs.front() : e.edge->segs.back();
			const Pt &p = e.at_start ? e.edge->pts.front() : e.edge->pts.back();
			const PtS q = point_at(e.edge->pts, e.edge->cum, e.at_start ? jmin(18, e.edge->L) : jmax(0, e.edge->L - 18));
			const V2 d = norm(q.x - p.x, q.y - p.y);
			arms.push_back({ fd::atan2(d.y, d.x), d, std::string(seg.way->tags["name"]) });
		}
		std::sort(arms.begin(), arms.end(), [](const Arm &p, const Arm &q) { return p.a < q.a; });
		if (!walls.empty()) {
			bool any = false;
			std::vector<std::string> told;
			for (const Arm &a : arms) if (!a.name.empty() && std::count(told.begin(), told.end(), a.name) < 2 && on_walls(J.x, J.y, a.d, a.name)) { any = true; told.push_back(a.name); }
			if (any) continue;
		}
		int posts = 0;
		for (size_t i = 0; i < arms.size() && posts < 2; i++) {
			const Arm &a = arms[i], &b = arms[(i + 1) % arms.size()];
			double turn = b.a - a.a;
			if (turn < 0) turn += 2 * PI;
			if (a.name.empty() || b.name.empty() || a.name == b.name || turn < 0.7 || turn > 2.5) continue;
			const double m = a.a + turn / 2;
			for (double r = 4; r < 26; r += 0.5) {
				double x = J.x + fd::cos(m) * r, y = J.y + fd::sin(m) * r;
				const double x0 = x, y0 = y;
				if (std::fabs(x) > rim || std::fabs(y) > rim) break;
				if (g.to_curb && !g.to_curb(x, y, 0.7)) continue;
				if (x != x0 || y != y0) continue;
				bool near = false;
				for (const Pt &q : done) near = near || jhypot(q.x - x, q.y - y) < 14;
				if (near) break;
				done.push_back(pt(x, y)); posts++; i++;     // the next one across
				const int f = g.feat("traffic_sign", "street_name", { 'n', J.id, J.tags });
				const Kit k{ g.ms, "pole", f };
				const double z = surface(x, y);
				k.tube("steel_light", x, y, 0.035, 0.035, z - 0.1, z + 3.2, true, 6);
				g.out.points.insert(g.out.points.end(), { x, y, 0.1 });
				g.out.knock.push_back({ x, y, z, 3.2, "sign", f });
				double low = z + 2.65;
				for (const Arm *s : { &a, &b }) {
					size_t n = 0;
					for (const char c : s->name) n += (c & 0xC0) != 0x80;
					std::string t = s->name;
					for (char &c : t) if (c == '|') c = '/';
					const double w = std::clamp(0.2 + 0.085 * double(n), 0.7, 1.5);
					const V2 out{ -s->d.y, s->d.x };
					for (int q : { 1, -1 }) g.out.boards.push_back({ x + out.x * 0.02 * q, y + out.y * 0.02 * q, low, fd::atan2(out.y * q, out.x * q), w, 0.24, "street||n:" + t });
					low += 0.27;
				}
				break;
			}
		}
	}
}
void emit_region(Gen &g, const HeightFn &ground_at) {
	const RegionStyle &Z = *g.region;
	const std::vector<Block> blocks = blocks_of(g);
	Site S{ g, ground_at };
	S.rim = g.o.half - 4;
	for (const Block &b : blocks) S.near.add(bounds(*b.outer), &b);
	for (const Graph *q : { &g.net.road, &g.net.path }) for (const Edge &e : q->edges) if (!e.prof.tunnel) {
		const double w = jmax(e.prof.hwL + (e.prof.left.has ? e.prof.left.width : 0), e.prof.hwR + (e.prof.right.has ? e.prof.right.width : 0));
		for (size_t k = 0; k + 1 < e.pts.size(); k++) { S.ways.insert(e.pts[k], e.pts[k + 1], w); if (q == &g.net.road) S.lanes.insert(e.pts[k], e.pts[k + 1], jmax(e.prof.hwL, e.prof.hwR)); }
	}
	for (const Regional &R : g.regional) {
		const RegionStyle::Look &l = Z.look[R.kind];
		const dark::Mason M{ g, R.f };
		const std::string trim = l.trims.empty() ? "wall_plain@23" : region_pick(l.trims, roll(R.id, 5));
		std::vector<Front> walls = dark::fronts(R.outer);
		const double height = R.top - R.base;
		if (R.attic > 0) attic(S, M, R, l.trims.empty() ? "wall_plain@21" : trim.c_str());
		// The walls towards a street; the first is the one the door is in.
		std::vector<std::pair<double, size_t>> front;
		for (size_t i = 0; i < walls.size(); i++) {
			const Front &w = walls[i];
			V2 road;
			const Pt m = w.at(w.L / 2);
			if (w.L < 3.5 || !g.road_near(m.x, m.y, road)) continue;
			const double d = jhypot(road.x - m.x, road.y - m.y);
			if (d > 34 || (road.x - m.x) * w.n.x + (road.y - m.y) * w.n.y < 0.7 * d) continue;
			bool free = true;
			for (double k : { 0.1, 0.5, 0.9 }) free = free && S.open(R.fp, w, w.L * k, R.top - 0.6, 0.7);
			if (free) front.push_back({ d, i });
		}
		std::sort(front.begin(), front.end());
		const bool trims = R.flat && R.cornice && height > 5 && roll(R.id, 11) < l.cornice;
		if (trims) {
			const double big = std::clamp(0.75 + height * 0.022, 0.8, 1.7);
			for (const auto &[d, i] : front) {
				auto turns = [&](size_t j, double s) { const Front &o = walls[j]; return walls[i].t.x * o.t.y - walls[i].t.y * o.t.x != 0 && (walls[i].n.x * o.n.x + walls[i].n.y * o.n.y) < 0.3 && S.open(R.fp, walls[i], s, R.top - 0.6, 0.4); };
				const size_t n = walls.size();
				cornice(M, trim.c_str(), walls[i], R.top, turns((i + n - 1) % n, -0.5), turns((i + 1) % n, walls[i].L + 0.5), big);
			}
		}
		if (R.flat && height > 15 && height < 80 && std::fabs(polygon_area(R.outer)) > 110 && roll(R.id, 12) < l.tank) tank(S, R);
		if (front.empty()) continue;
		const Front &w = walls[front[0].second];
		bool shop = false;
		for (const ShopSign &q : g.out.shops) { const Near c = closest_on_segment(q.x, q.y, w.a, w.b); if (jhypot(c.x - q.x, c.y - q.y) < 1.5) { shop = true; break; } }
		const bool left = roll(R.id, 13) < 0.5;
		bool entered = false;                   // it has a door by now
		const double side = w.L < 5 ? w.L / 2 : left ? jmin(1.7, w.L * 0.25) : w.L - jmin(1.7, w.L * 0.25);
		if (!shop && roll(R.id, 14) < l.stoop) {
			const std::string mat = roll(R.id, 15) < 0.6 ? "wall_plain@06" : "wall_plain@13";
			for (double s = side, k = 0; s > 1 && s < w.L - 1 && k < 6; k++, s += (left ? 1 : -1) * 7.0) entered |= stoop(S, R, w, s, mat.c_str());
		}
		if (R.kind == RegionStyle::House && roll(R.id, 16) < l.porch) entered |= porch(S, R, w, trim.c_str(), l.roofs.empty() ? "roof_slate@05" : region_pick(l.roofs, roll(R.id, 3)).c_str());
		if (!shop && !entered && !g.features[size_t(R.f)].listed && roll(R.id, 18) < l.door) {
			bool mapped = false;
			for (size_t k = 0; k + 6 < g.out.doors.size(); k += 7) { const Near c = closest_on_segment(g.out.doors[k], g.out.doors[k + 1], w.a, w.b); if (jhypot(c.x - g.out.doors[k], c.y - g.out.doors[k + 1]) < 1) { mapped = true; break; } }
			const Pt q = w.at(side, 0.5);
			if (!mapped && S.open(R.fp, w, side, ground_at(q.x, q.y) + 0.5, 0.5)) { const Pt p = w.at(side); g.out.doors.insert(g.out.doors.end(), { p.x, p.y, ground_at(q.x, q.y), w.n.x, w.n.y, 0, 0.95 }); }
		}
		if (!shop && w.L > 4.2 && height > 4 && roll(R.id, 19) < l.low_bay) {
			const int n = R.kind == RegionStyle::House && w.L > 9 ? 2 : 1, tall = roll(R.id, 20) < 0.55 && height > 6.4 ? 2 : 1;
			const char *frame = roll(R.id, 21) < 0.8 ? "wall_plain@27" : "wall_plain@22";
			for (int k = 0; k < n; k++) low_bay(S, M, frame, R, w, n == 2 ? (k ? w.L - 2.2 : 2.2) : left ? w.L - jmin(1.9, w.L * 0.34) : jmin(1.9, w.L * 0.34), tall);
		}
		if (roll(R.id, 17) < l.bay && height > 5.5 && R.flat) for (const auto &[d, i] : front) {
			const Front &v = walls[i];
			const double z1 = storey_line(R.f, R.top - R.base, 1);
			if (v.L < 4.6 || std::isnan(z1)) continue;
			const double z0 = R.base + z1 + 0.15;
			const int n = std::max(1, int(v.L / 5.6));
			for (int k = 0; k < n; k++) {
				const double s = n == 1 ? (v.L < 6 ? v.L / 2 : left ? v.L - 2.4 : 2.4) : v.L * (k + 0.5) / n;
				bool ok = true;
				for (double e : { -1.7, 0.0, 1.7 }) for (double o : { 0.6, 1.4 }) ok = ok && S.open(R.fp, v, s + e, z0 + 0.5, o) && ground_at(v.at(s + e, o).x, v.at(s + e, o).y) < z0 - 2.3;
				if (ok) bay(M, trim.c_str(), R, v, s, z0);
			}
		}
	}
	if (Z.poles > 0) wires(S, Z.poles);
}
} // namespace osmcore::gen
