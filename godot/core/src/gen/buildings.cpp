// Buildings: extruded footprints with roofs, doors, rooftop equipment and shop signs
// (buildings.js, neon.js). Heights come from the tags, else from the kind of building.
#include "kit.h"
#include "region.h"

namespace osmcore::gen {

// Where roof stairs may stand, and the roofs they lead to.
struct StairPlaces {
	struct Way { double n, w; };                // half width of the carriageway, and with the sidewalks
	struct Solid { Pts outer; double top; const Footprint *fp; bool raised = false; };
	struct Cand { Pts outer; double top, parapet; const Footprint *fp; int f; std::vector<Spot> units; bool scaffold = false; };
	double half = 0;
	Buckets<const Footprint *> footprints{ 25 };
	SegmentGrid<Way> ways{ 30 };
	Buckets<Pt> taken{ 4 };
	std::vector<Cand> cand;
	std::vector<FlatRoof> roofs;
	std::vector<Solid> solids;
	std::vector<FlatRoof> tall;                 // roofs for lifts (lifts.cpp)
	std::unordered_set<const Footprint *> reached;     // houses with stairs up to the roof

	bool in_other(const Pt &p, const Footprint *own) const {
		for (const Footprint *fp : footprints.at(p.x, p.y)) {
			if (fp == own) continue;
			if (inside_ring(p, fp->outer)) return true;
			for (size_t i = 0, j = fp->outer.size() - 1; i < fp->outer.size(); j = i++) { const Near c = closest_on_segment(p, fp->outer[j], fp->outer[i]); if (jhypot(c.x - p.x, c.y - p.y) < 0.8) return true; }
		}
		return false;
	}
	bool near_road(const Pt &p, bool wide) {
		for (auto *it : ways.query(p, 20)) { const Near c = closest_on_segment(p, it->a, it->b); if (jhypot(c.x - p.x, c.y - p.y) < (wide ? it->data.w : it->data.n)) return true; }
		return false;
	}
	bool near_stairs(const Pt &p) const { for (const Pt &q : taken.at(p.x, p.y)) if (jhypot(q.x - p.x, q.y - p.y) < 1.6) return true; return false; }
	void mark(const Pt &p) { for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) taken.put(p.x, p.y, p, i, j); }
};

// What an old apartment house has to know for its roof: its neighbours and its street.
struct OldTown {
	Buckets<const Footprint *> footprints{ 25 };
	mutable SegmentGrid<const Edge *> streets{ 30 };
	bool other(const Pt &p, const Footprint *own) const {
		for (const Footprint *fp : footprints.at(p.x, p.y)) if (fp != own && !fp->part && inside_ring(p, fp->outer)) return true;
		return false;
	}
};

namespace {
const double LEVEL_H = 3.0;
struct Levels { const char *type; int lo, hi; };
const Levels TYPE[] = {
	{ "house", 2, 2 }, { "detached", 2, 2 }, { "semidetached_house", 2, 2 }, { "terrace", 2, 3 }, { "bungalow", 1, 1 }, { "farm", 2, 2 }, { "cabin", 1, 1 },
	{ "residential", 3, 6 }, { "apartments", 4, 7 }, { "dormitory", 4, 6 }, { "commercial", 3, 5 }, { "retail", 1, 3 }, { "office", 4, 8 }, { "supermarket", 1, 1 }, { "hotel", 5, 8 },
	{ "industrial", 2, 2 }, { "warehouse", 2, 2 }, { "manufacture", 2, 2 }, { "hangar", 3, 3 }, { "school", 3, 3 }, { "university", 4, 4 }, { "college", 3, 3 }, { "kindergarten", 1, 2 },
	{ "hospital", 5, 5 }, { "public", 3, 4 }, { "civic", 3, 4 }, { "government", 4, 4 }, { "train_station", 2, 2 }, { "church", 5, 5 }, { "cathedral", 8, 8 }, { "chapel", 3, 3 }, { "mosque", 4, 4 },
	{ "temple", 3, 3 }, { "synagogue", 4, 4 }, { "garage", 1, 1 }, { "garages", 1, 1 }, { "carport", 1, 1 }, { "shed", 1, 1 }, { "hut", 1, 1 }, { "kiosk", 1, 1 }, { "service", 1, 1 },
	{ "container", 1, 1 }, { "toilets", 1, 1 }, { "parking", 3, 5 }, { "transformer_tower", 2, 2 }, { "roof", 1, 1 },
};
bool pitched(Str t) { return t.in({ "house", "detached", "semidetached_house", "terrace", "bungalow", "farm", "cabin", "church", "chapel", "barn", "farm_auxiliary" }); }
bool industrial(Str t) { return t.in({ "industrial", "warehouse", "manufacture", "factory", "logistics", "hangar", "garage", "garages", "shed", "service", "barn", "farm_auxiliary", "container", "transformer_tower" }); }
bool no_stairs(Str t) { return t.in({ "garage", "garages", "carport", "shed", "hut", "kiosk", "container", "toilets", "roof", "transformer_tower", "service", "cabin", "church", "cathedral", "chapel", "mosque", "temple", "synagogue" }); }
bool commercial(Str t) { return t.in({ "commercial", "retail", "office", "supermarket", "hotel", "school", "university", "college", "hospital", "public", "civic", "government", "train_station", "parking" }); }

double hash(double id) {
	uint32_t x = uint32_t(toint32(std::fabs(double(toint32(id))) * 2654435761.0));
	x ^= x >> 15;
	return x / 4294967296.0;
}
std::optional<double> num(Str v) {
	std::string s(v);
	const size_t k = s.find(',');
	if (k != s.npos) s[k] = '.';
	const double n = parse_float(s);
	return std::isfinite(n) ? std::optional<double>(n) : std::nullopt;
}

using OBB = HouseBox;
OBB obb(const Pts &pts) {
	const Pts hull = convex_hull(pts);
	OBB o;
	double area = INF, ux = 0, uy = 0, u0 = 0, u1 = 0, v0 = 0, v1 = 0;
	for (size_t i = 0; i < hull.size(); i++) {
		const Pt &a = hull[i], &b = hull[(i + 1) % hull.size()];
		const double l = jhypot(b.x - a.x, b.y - a.y);
		if (l < 1e-6) continue;
		const double x = (b.x - a.x) / l, y = (b.y - a.y) / l;
		Bounds q;
		for (const Pt &p : hull) q.add(p.x * x + p.y * y, -p.x * y + p.y * x);
		const double s = (q.x1 - q.x0) * (q.y1 - q.y0);
		if (!o.ok || s < area) { o.ok = true; area = s; ux = x; uy = y; u0 = q.x0; u1 = q.x1; v0 = q.y0; v1 = q.y1; }
	}
	if (!o.ok) return o;
	if (u1 - u0 < v1 - v0) { const double x = ux, a = u0, b = u1; ux = -uy; uy = x; u0 = v0; u1 = v1; v0 = -b; v1 = -a; }
	const double cu = (u0 + u1) / 2, cv = (v0 + v1) / 2;
	o.cx = cu * ux - cv * uy; o.cy = cu * uy + cv * ux; o.u = { ux, uy }; o.v = { -uy, ux }; o.A = (u1 - u0) / 2; o.B = (v1 - v0) / 2;
	return o;
}

// Roof as the minimum of planes z = a * du + b * dv + c in the box's own axes.
struct Plane { double a, b, c; };
std::vector<Plane> roof_planes(Str shape, const OBB &box, bool across) {
	const double A = across ? box.B : box.A, B = across ? box.A : box.B;
	if (shape == "gabled") return { { 0, -1 / B, 1 }, { 0, 1 / B, 1 } };
	if (shape == "hipped") return { { 0, -1 / B, 1 }, { 0, 1 / B, 1 }, { -1 / B, 0, A / B }, { 1 / B, 0, A / B } };
	if (shape == "pyramidal") return { { 0, -1 / B, 1 }, { 0, 1 / B, 1 }, { -1 / A, 0, 1 }, { 1 / A, 0, 1 } };
	if (shape == "skillion") return { { 0, -0.5 / B, 0.5 } };
	std::vector<Plane> p;
	auto sides = [&](double k, double c) { p.push_back({ 0, -k / B, c }); p.push_back({ 0, k / B, c }); };       // both slopes: c in the middle, falling k to the eaves
	auto ends = [&](double k, double at) { p.push_back({ -k / B, 0, at + k * A / B }); p.push_back({ k / B, 0, at + k * A / B }); };      // at: how high they begin
	if (shape == "mansard") { sides(2.8, 2.8); sides(0.4, 1); ends(2.8, 0); p.push_back({ -0.4 / B, 0, 0.6 + 0.4 * A / B }); p.push_back({ 0.4 / B, 0, 0.6 + 0.4 * A / B }); return p; }
	if (shape == "gambrel") { sides(1.75, 1.75); sides(0.5, 1); return p; }
	if (shape == "half_hipped") { sides(1, 1); ends(1.1, 0.5); return p; }
	if (shape == "side_hipped" || shape == "side_half_hipped") { sides(1, 1); ends(shape == "side_hipped" ? 1 : 1.1, shape == "side_hipped" ? 0 : 0.5); p.pop_back(); return p; }
	if (shape == "saltbox") return { { 0, -1 / (0.65 * B), 1 / 0.65 }, { 0, 1 / (1.35 * B), 1 / 1.35 } };
	if (shape == "double_saltbox" || shape == "quadruple_saltbox") { sides(2.2, 2.2); if (shape[0] == 'q') ends(2.2, 0); p.push_back({ 0, 0, 1 }); return p; }
	if (shape == "round") {                     // chords of an arch
		const int N = 5;
		for (int i = 0; i < N; i++) {
			const double q = PI / 2 * i / N, r = PI / 2 * (i + 1) / N, v0 = fd::sin(q), v1 = fd::sin(r), z0 = fd::cos(q), z1 = i + 1 == N ? 0 : fd::cos(r), k = (z0 - z1) / (v1 - v0);
			sides(k, z0 + k * v0);
		}
		return p;
	}
	return {};
}

struct Spec {
	bool sheet = false;                         // a hall of steel sheets
	std::string type, shape;
	double height, minH;
	std::optional<double> roofH, levels;
	bool includes_roof, canopy;
	bool raised = false;                        // grew in another time (era.cpp)
	bool deco = false;                          // a flat roof of Nocturne (deco.cpp)
	bool tent = false;                          // a pyramid roof nobody mapped
};
Spec building_spec(const Footprint &fp, bool works, bool tents, bool tags) {
	const Tags &t = *fp.tags;
	Spec s;
	const Str b = t["building"], bp = t["building:part"], lu(fp.landuse);
	s.type = std::string(b && b != "yes" ? b : bp && bp != "yes" ? bp : Str("yes"));
	if (s.type == "yes" && !fp.part) {
		if (lu.in({ "commercial", "retail", "industrial" })) s.type = fp.landuse;
		else if (lu == "railway") s.type = "industrial";
		else if (lu == "education") s.type = "school";
		else if (lu == "civic") s.type = "public";
	}
	const double area = std::fabs(polygon_area(fp.outer));
	double hall = 0;                            // m; how high the big ones are if the map does not say
	if (works && !fp.part) {
		const Str ae = t["aeroway"];
		if (ae == "terminal" && area > 250) { s.type = "terminal"; hall = area > 6000 ? 18 : area > 1500 ? 13 : 8; }
		else if (ae == "hangar" || s.type == "hangar") { s.type = "hangar"; hall = std::clamp(5 + std::sqrt(area) * 0.17, 6., 20.); }
		else if (s.type == "supermarket" || (area > 500 && t["shop"].in({ "supermarket", "wholesale", "doityourself", "hardware", "furniture", "garden_centre" }))) { s.type = "supermarket"; hall = area > 2500 ? 8 : 6.2; }
		else if (Str(s.type).in({ "industrial", "warehouse", "manufacture", "factory", "logistics" })) hall = area > 5000 ? 13 : area > 2000 ? 10.5 : 8.5;
	}
	s.sheet = hall > 0 && (s.type == "supermarket" || (Str(s.type).in({ "warehouse", "logistics", "industrial" }) && hash(double(fp.osm.id) * 23 + 11) < (s.type == "industrial" ? 0.35 : 0.7)));
	s.levels = num(t["building:levels"]);
	const auto roof_levels = num(t["roof:levels"]), min_level = num(t["building:min_level"]);
	Str sh = t["roof:shape"];
	std::string own;
	if (tags && sh) {
		own = lower(sh);
		for (char &c : own) if (c == '-') c = '_';
		if (own == "half_hipped" || own == "mansard" || own == "gambrel" || own == "saltbox" || own == "round" || own == "side_hipped" || own == "side_half_hipped" || own == "double_saltbox" || own == "quadruple_saltbox") { }
		else if (own == "round_pyramidal" || own == "geodesic_dome") own = own[0] == 'r' ? "cone" : "dome";
		else if (own == "cross_gabled" || own == "crosspitched" || own == "crosspitch") own = "gabled";
		else if (own == "sawtooth" || own == "many" || own == "other") own = "flat";
		sh = Str(own);
	}
	if (sh.in({ "half-hipped", "side_half-hipped" })) sh = Str("hipped");
	if (!tags) { if (sh.in({ "half_hipped", "mansard", "side_hipped" })) sh = Str("hipped"); else if (sh.in({ "gambrel", "saltbox", "round" })) sh = Str("gabled"); }
	if (sh.in({ "dome", "onion", "cone" })) sh = Str("pyramidal");
	if (!sh) sh = Str(pitched(s.type) && fp.outer.size() <= 8 && fp.holes.empty() ? "gabled" : "flat");
	if (!fp.holes.empty()) sh = Str("flat");
	s.shape = std::string(sh);
	if (tents && !t["roof:shape"] && fp.holes.empty() && fp.outer.size() >= 4 && fp.outer.size() <= 8 && area > 30 && area < 330) {
		// Square houses and towers may have a pyramid.
		const OBB q = obb(fp.outer);
		const bool square = q.ok && q.A < q.B * 1.28 && area > 0.8 * 4 * q.A * q.B;
		const double tall = parse_length(t["height"]).value_or(0), lv = num(t["building:levels"]).value_or(0);
		const bool tower = Str(s.type).in({ "tower", "gatehouse", "water_tower" }) || t["man_made"] == "tower" || t["historic"].in({ "tower", "city_gate" }) || t["tower:type"] == "defensive";
		const bool home = Str(s.type).in({ "house", "detached", "villa", "yes", "residential", "apartments", "pavilion", "summer_house" }) && lv <= 4 && tall < 14 && (s.type != "yes" || area < 200);
		if (square && (tower || (home && hash(double(fp.osm.id) * 31 + 17) < (s.type == "yes" ? 0.22 : 0.4)))) { s.shape = "pyramidal"; s.tent = true; if (tower) s.roofH = jmin(q.B * 1.7, tall > 0 ? tall * 0.4 : 12); }
	}
	auto height = parse_length(t["height"]);
	if (!height) height = parse_length(t["est_height"]);
	if (const auto r = parse_length(t["roof:height"])) s.roofH = r;
	if (!s.roofH && roof_levels) s.roofH = *roof_levels * LEVEL_H;
	s.minH = parse_length(t["min_height"]).value_or(min_level ? *min_level * LEVEL_H : 0);
	s.includes_roof = true;
	if (!height && hall > 0 && s.levels.value_or(0) * LEVEL_H + 1 < hall) height = hall;
	if (!height) {
		double lv;
		const double id = double(fp.osm.id);
		if (s.levels) lv = *s.levels;
		else {
			const Levels *r = nullptr;
			for (const Levels &l : TYPE) if (s.type == l.type) r = &l;
			lv = r ? r->lo + std::floor(hash(id) * (r->hi - r->lo + 1)) : area < 40 ? 1 : area < 160 ? 2 : area < 600 ? 3 + std::floor(hash(id) * 2) : 4 + std::floor(hash(id) * 3);
		}
		height = lv * (industrial(s.type) && !s.levels ? 4.0 : LEVEL_H) + roof_levels.value_or(0) * LEVEL_H + 0.5;
		s.includes_roof = roof_levels.has_value();
	}
	s.height = *height;
	s.canopy = s.type == "roof" || s.type == "carport";
	return s;
}
// A red ridged roof with chimneys, as on the old apartment houses of European towns. The ridge runs
// along the street the house belongs to. ok: this roof; box: along (u) and away from the street.
struct Ridge { bool ok = false; OBB box; bool hip[2] = { false, false }; };
OBB box_along(const Pts &outer, V2 u) {
	Bounds q;
	for (const Pt &p : outer) q.add(p.x * u.x + p.y * u.y, -p.x * u.y + p.y * u.x);
	const double cu = (q.x0 + q.x1) / 2, cv = (q.y0 + q.y1) / 2;
	OBB f;
	f.ok = true; f.cx = cu * u.x - cv * u.y; f.cy = cu * u.y + cv * u.x; f.u = u; f.v = { -u.y, u.x }; f.A = (q.x1 - q.x0) / 2; f.B = (q.y1 - q.y0) / 2;
	return f;
}
// The box of a house whose roof falls towards d: that is its v. Along the walls, if they are nearly so.
OBB fall_box(const Pts &outer, V2 d) {
	const OBB q = obb(outer);
	V2 v = d;
	if (q.ok) for (const V2 &w : { q.u, q.v, V2{ -q.u.x, -q.u.y }, V2{ -q.v.x, -q.v.y } }) if (w.x * d.x + w.y * d.y > 0.94) v = w;
	return box_along(outer, { v.y, -v.x });
}
// lot: 0 drawn by lot, 1 it has one if it can, -1 it has none.
Ridge old_roof(const Gen &g, const Footprint &fp, const Pts &outer, const Spec &spec, double area, int lot = 0) {
	Ridge R;
	const OldTown *T = g.old_town.get();
	const Tags &t = *fp.tags;
	if (lot < 0 || !T || fp.part || !fp.holes.empty() || spec.canopy || spec.minH > 0 || spec.tent) return R;
	if (!Str(g.o.country).in({ "", "de", "at", "ch", "li", "lu", "be", "nl", "dk", "fr", "mc", "it", "sm", "cz", "sk", "pl", "hu", "si", "hr", "ba", "rs", "ro", "bg", "es", "pt", "se", "no", "fi", "ee", "lv", "lt", "gb", "ie" })) return R;
	const bool mapped = bool(t["roof:shape"]);
	const Str type(spec.type), mat = t["roof:material"], col = t["roof:colour"];
	if (mapped && spec.shape != "gabled" && spec.shape != "hipped") return R;
	const bool tags = g.o.building_tags;
	if (tags ? mat.contains("glass") || mat.contains("grass") : mat && !mat.in({ "roof_tiles", "tile", "tiles" })) return R;
	if (!tags && col && !col.in({ "red", "maroon", "brown", "darkred", "firebrick", "indianred", "sienna" })) return R;
	const double id = double(fp.osm.id);
	double share = 1;
	if (!mapped) {
		const Str b = t["building"];
		const bool home = type.in({ "yes", "apartments", "residential", "house", "detached", "semidetached_house", "terrace", "hotel" });
		const bool mixed = b.in({ "yes", "retail", "commercial" }) && type.in({ "commercial", "retail", "public" });      // shops below, flats above
		if (lot > 0 ? area < 30 || area > 900 : !(home || mixed) || area < 60 || area > 650 || spec.levels.value_or(4) > (lot > 0 ? 7 : 6) || spec.height > 24) return R;
		if (tags) { if (year_of(t) > 1950) return R; }
		else if (const auto year = num(t["start_date"])) if (*year > 1950) return R;
		if (lot > 0 && type.in({ "supermarket", "industrial", "warehouse", "garage", "garages", "shed" })) return R;
		share = home ? 0.8 : 0.5;
	}
	// The front: a wall of its own towards its street, by address where there is one.
	const Str street = t["addr:street"];
	auto wrong_street = [&](const Edge *e) { return (street && !(e->way && e->way->tags["name"] == street) ? 40.0 : 0.0) + (e->prof.cls == "service" ? 15 : 0); };
	double best = INF;
	V2 u;
	bool front = false, party = false;
	for (size_t i = 0; i < outer.size(); i++) {
		const Pt &a = outer[i], &b = outer[(i + 1) % outer.size()];
		const double l = jhypot(b.x - a.x, b.y - a.y);
		if (l < 3) continue;
		const V2 d{ (b.x - a.x) / l, (b.y - a.y) / l }, n{ d.y, -d.x };
		const Pt m = pt((a.x + b.x) / 2, (a.y + b.y) / 2);
		if (T->other(pt(m.x + n.x * 0.6, m.y + n.y * 0.6), &fp)) { party = true; continue; }
		for (auto *it : T->streets.query(m.x, m.y, 40)) {
			const Near c = closest_on_segment(m, it->a, it->b);
			const double dx = c.x - m.x, dy = c.y - m.y, far = jhypot(dx, dy), sl = jhypot(it->b.x - it->a.x, it->b.y - it->a.y);
			if (far > 40 || sl < 0.01 || dx * n.x + dy * n.y < 0.5 * far) continue;
			const double along = std::fabs((it->b.x - it->a.x) * d.x + (it->b.y - it->a.y) * d.y) / sl;
			if (along < 0.8) continue;
			const double score = far + 25 * (1 - along) - 0.4 * jmin(l, 15) + wrong_street(it->data);
			if (score < best) { best = score; u = d; front = true; }
		}
	}
	if (!front) {
		// No wall looks at the street: the line of the walls that comes closest to its course.
		double cx = 0, cy = 0, turn = 0.85;
		for (const Pt &p : outer) { cx += p.x / double(outer.size()); cy += p.y / double(outer.size()); }
		V2 road;
		for (auto *it : T->streets.query(cx, cy, 45)) {
			const Near c = closest_on_segment(cx, cy, it->a, it->b);
			const double far = jhypot(c.x - cx, c.y - cy), sl = jhypot(it->b.x - it->a.x, it->b.y - it->a.y), score = far + wrong_street(it->data);
			if (far <= 45 && sl > 0.01 && score < best) { best = score; road = { (it->b.x - it->a.x) / sl, (it->b.y - it->a.y) / sl }; }
		}
		if (best < INF) for (size_t i = 0; i < outer.size(); i++) {
			const Pt &a = outer[i], &b = outer[(i + 1) % outer.size()];
			const double l = jhypot(b.x - a.x, b.y - a.y);
			if (l < 3) continue;
			const V2 d{ (b.x - a.x) / l, (b.y - a.y) / l };
			for (const V2 &w : { d, V2{ -d.y, d.x } }) { const double q = std::fabs(w.x * road.x + w.y * road.y); if (q > turn) { turn = q; u = w; front = true; } }
		}
	}
	if (V2 d; tags && (compass(t["roof:direction"], d) || compass(t["roof:orientation"], d))) {      // the map knows which way it falls
		if (!t["roof:direction"]) d = { d.y, -d.x };
		u = fall_box(outer, d).u; front = true;
	}
	if (!party) share -= 0.25;                  // rows of them more often than single ones
	if (!mapped && !lot && hash(id * 19 + 11) >= share) return R;
	OBB box = obb(outer);
	if (!box.ok) return R;
	if (front) {
		Bounds q;
		for (const Pt &p : outer) q.add(p.x * u.x + p.y * u.y, -p.x * u.y + p.y * u.x);
		const double cu = (q.x0 + q.x1) / 2, cv = (q.y0 + q.y1) / 2;
		OBB f;
		f.ok = true; f.cx = cu * u.x - cv * u.y; f.cy = cu * u.y + cv * u.x; f.u = u; f.v = { -u.y, u.x }; f.A = (q.x1 - q.x0) / 2; f.B = (q.y1 - q.y0) / 2;
		// Too deep for one ridge along the street: a mapped roof keeps its own length then.
		if (f.B <= 12 || !mapped) box = f;
	}
	if (box.B > 12 || box.B < 2.5 || (!mapped && area < 0.68 * 4 * box.A * box.B)) return R;
	R.ok = true; R.box = box;
	// Free ends may be hipped; between neighbours there are fire walls.
	for (int k = 0; k < 2; k++) {
		const double s = k ? 1 : -1;
		bool open = true;
		for (double w : { -0.5, 0.0, 0.5 }) open = open && !T->other(pt(box.cx + s * box.u.x * (box.A + 0.8) + box.v.x * box.B * w, box.cy + s * box.u.y * (box.A + 0.8) + box.v.y * box.B * w), &fp);
		R.hip[k] = open && box.A > box.B * 0.8 && (mapped ? spec.shape == "hipped" : hash(id * 5 + k) < 0.45);
	}
	return R;
}
Pts clip_half(const Pts &poly, double nx, double ny, double c) {
	Pts out;
	for (size_t i = 0; i < poly.size(); i++) {
		const Pt &a = poly[i], &b = poly[(i + 1) % poly.size()];
		const double da = nx * a.x + ny * a.y - c, db = nx * b.x + ny * b.y - c;
		if (da <= 0) out.push_back(a);
		if ((da < 0 && db > 0) || (da > 0 && db < 0)) { const double t = da / (da - db); out.push_back(pt(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)); }
	}
	return out;
}
const char *facade_for(const Spec &s, const Footprint &fp, bool old) {
	const double h = hash(double(fp.osm.id) * 7 + 3);
	if (s.tent && s.type == "tower") return "facade_brick";
	if (s.raised) return h < 0.55 ? "facade_commercial" : "facade_concrete";
	if (s.sheet) return h < 0.5 ? "hall_white" : h < 0.8 ? "hall_grey" : "hall_blue";
	if (old) return h < 0.75 ? "facade_residential" : "facade_brick";
	if (s.type == "terminal") return "concrete";
	if (s.type == "hangar") return "facade_industrial";
	if (industrial(s.type)) return h < 0.6 ? "facade_industrial" : "facade_brick_dark";
	if (commercial(s.type)) return h < 0.55 ? "facade_commercial" : h < 0.85 ? "facade_concrete" : "facade_brick";
	if (s.levels.value_or(s.height / LEVEL_H) >= 5) return h < 0.45 ? "facade_concrete" : h < 0.75 ? "facade_brick" : "facade_residential";
	return h < 0.45 ? "facade_brick" : "facade_residential";
}
void unit_box(MeshBuf &buf, const Pt &c, V2 u, double L, double W, double h0, double h1, int f) {
	const V2 v{ -u.y, u.x };
	auto P = [&](double a, double b) { return pt(c.x + u.x * a + v.x * b, c.y + u.y * a + v.y * b); };
	const Pt q[4] = { P(-L / 2, -W / 2), P(L / 2, -W / 2), P(L / 2, W / 2), P(-L / 2, W / 2) };
	int top[4];
	for (int i = 0; i < 4; i++) top[i] = buf.v(q[i].x, q[i].y, h1, i == 1 || i == 2, i > 1);
	buf.t_up(top[0], top[1], top[2], f); buf.t_up(top[0], top[2], top[3], f);
	for (int i = 0; i < 4; i++) {
		const Pt &a = q[i], &b = q[(i + 1) % 4];
		const int k = buf.v(a.x, a.y, h0, 0, 0);
		buf.v(b.x, b.y, h0, 1, 0); buf.v(b.x, b.y, h1, 1, 0.35); buf.v(a.x, a.y, h1, 0, 0.35);
		buf.t(k, k + 1, k + 2, f); buf.t(k, k + 2, k + 3, f);
	}
}
constexpr double PARAPET = 0.7;
// Three kinds of faces, taken from the rim's quads: outside, inside (and its ends), top.
void emit_parapet(Gen &g, int rim, double z, MeshBuf &walls, int f) {
	const Masonry &M = *g.masonry;
	const Solid &S = M.solids[size_t(rim)];
	MeshBuf &par = g.ms.get("building", "parapet");
	double s = 0;
	for (size_t i = 0; i < S.rim.size(); i++) {         // always four: outside, end, inside, start
		const auto &[a, b] = S.rim[i];
		const double l = dist(a, b);
		if (l < 1e-3) continue;
		const bool out = i % 4 == 0;
		// Between two pieces that follow each other there is no end.
		if (i % 4 == 1 || i % 4 == 3) {
			bool open = true;
			for (size_t k = i % 4 == 1 ? 3 : 1; k < S.rim.size() && open; k += 4) open = !(dist(S.rim[k].first, b) < 1e-6 && dist(S.rim[k].second, a) < 1e-6);
			if (!open) continue;
		}
		MeshBuf &buf = out ? walls : par;
		M.wall(rim, a, b, [&](double t0, double t1, double lo0, double lo1, double hi0, double hi1) {
			const int k = buf.v(lerp(a.x, b.x, t0), lerp(a.y, b.y, t0), lo0, s + l * t0, lo0);
			buf.v(lerp(a.x, b.x, t1), lerp(a.y, b.y, t1), lo1, s + l * t1, lo1); buf.v(lerp(a.x, b.x, t1), lerp(a.y, b.y, t1), hi1, s + l * t1, hi1); buf.v(lerp(a.x, b.x, t0), lerp(a.y, b.y, t0), hi0, s + l * t0, hi0);
			buf.t(k, k + 1, k + 2, f); buf.t(k, k + 2, k + 3, f);
		});
		if (out) s += l;
	}
	std::vector<Pts> cells;
	for (const auto &c : S.cells) cells.emplace_back(c.begin(), c.end());
	auto flat = [&](const Pts &p) { const int k = par.count(); for (const Pt &q : p) par.v(q.x, q.y, z, q.x, q.y); for (int i = 1; i + 1 < int(p.size()); i++) par.t_up(k, k + i, k + i + 1, f); };
	if (!M.cover(rim, cells, Lin{ 0, 0, z }, flat)) for (const Pts &p : cells) flat(p);
}
// Parapet around a flat roof and its equipment; returns the parapet's height.
double rooftop(Gen &g, const Footprint &fp, const Pts &outer, double top, double height, MeshBuf &walls, int f, std::vector<Spot> &placed, int body, int rim, bool bare = false) {
	MeshSet &ms = g.ms;
	const Masonry *M = g.masonry.get();
	const double area = std::fabs(polygon_area(outer));
	if (area < 40) return 0;
	Pts ring = outer;
	ring.push_back(outer[0]);
	const Pts inner = offset_pts(ring, frames(ring), 0.3), poly(inner.begin(), inner.end() - 1);
	const double inner_area = std::fabs(polygon_area(poly)), H = 0.7;
	double parapet = 0;
	auto flat = [&](double h) { return [h](int) { return h; }; };
	if (M) {
		if (rim >= 0) { parapet = H; emit_parapet(g, rim, top + H, walls, f); }
	} else if (inner_area > area * 0.5) {
		parapet = H;
		walls.wall_by(ring, flat(top + H), flat(top), -1, f);
		MeshBuf &par = ms.get("building", "parapet");
		par.wall_by(inner, flat(top + H), flat(top), 1, f);
		Pts a = ring, b = inner;
		for (Pts *l : { &a, &b }) for (Pt &q : *l) q.h = top + H;
		par.strip(a, b, f, [&](int i) { return Span(ring[i].x, ring[i].y); }, [&](int i) { return Span(inner[i].x, inner[i].y); });
	}
	if (bare) return parapet;
	auto inside = [&](const Pt &p, double margin) {
		bool c = false;
		for (size_t i = 0, j = poly.size() - 1; i < poly.size(); j = i++) {
			const Pt &a = poly[i], &b = poly[j];
			if ((a.y > p.y) != (b.y > p.y) && p.x < ((b.x - a.x) * (p.y - a.y)) / (b.y - a.y) + a.x) c = !c;
			const Near q = closest_on_segment(p, a, b);
			if (jhypot(q.x - p.x, q.y - p.y) < margin) return false;
		}
		return c;
	};
	const OBB box = obb(outer);
	if (!box.ok) return parapet;
	const double id = double(fp.osm.id);
	auto spot = [&](double r, int k0, Pt &p) {
		for (int k = 0; k < 30; k++) {
			const double a = (hash(id * 31 + k0 * 97 + k) * 2 - 1) * box.A, b = (hash(id * 17 + k0 * 89 + k * 3 + 1) * 2 - 1) * box.B;
			p = pt(box.cx + box.u.x * a + box.v.x * b, box.cy + box.u.y * a + box.v.y * b);
			bool ok = inside(p, r + 0.6) && !(M && M->hidden(body, p, r, top));
			for (const Spot &q : placed) ok = ok && jhypot(q.x - p.x, q.y - p.y) > q.r + r + 0.8;
			if (ok) { placed.push_back({ p.x, p.y, r }); return true; }
		}
		return false;
	};
	Pt p;
	if (height >= 35 && inner_area >= 450) {
		const Pt c = pt(box.cx, box.cy);
		const double r = jmin(7, std::sqrt(inner_area) / 3);
		if (inside(c, r) && !(M && M->hidden(body, c, r, top))) { disc(ms.get("building", "helipad"), c.x, c.y, top + 0.04, r, f, fd::atan2(box.u.y, box.u.x), 24); placed.push_back({ c.x, c.y, r }); }
	}
	if (inner_area > 300) for (int k = 0; k < jmin(3, std::floor(inner_area / 300)); k++) if (spot(1.6, 10 + k, p)) rect(ms.get("building", "skylight"), p.x, p.y, box.u, 2.6, 1.6, top + 0.12, f);
	for (int k = 0; k < jmin(6, std::floor(inner_area / 160) + 1); k++) if (spot(1.2, 20 + k, p)) unit_box(ms.get("building", "roof_hvac"), p, box.u, 1.9, 1.2, top, top + 1.1, f);
	for (int k = 0; k < jmin(4, std::floor(inner_area / 220)); k++) {
		if (!spot(0.8, 40 + k, p)) continue;
		Pts r;
		for (int i = 0; i < 8; i++) { const double a = (i / 8.0) * PI * 2; r.push_back(pt(p.x + fd::cos(a) * 0.75, p.y + fd::sin(a) * 0.75)); }
		r.push_back(r[0]);
		ms.get("building", "parapet").wall_by(r, flat(top + 0.45), flat(top), -1, f);
		disc(ms.get("building", "roof_fan"), p.x, p.y, top + 0.45, 0.75, f, 0, 8);
	}
	return parapet;
}
// Roller door on the wall facing the street.
void door(Gen &g, const Pts &outer, double wall_top, const HeightFn &ground_at, bool hazard, int f) {
	double best = 0, L = 0;
	Pt a, b, m;
	V2 out;
	for (size_t i = 0; i < outer.size(); i++) {
		const Pt &p = outer[i], &q = outer[(i + 1) % outer.size()];
		const double l = jhypot(q.x - p.x, q.y - p.y);
		if (l < 3.5) continue;
		const Pt c = pt((p.x + q.x) / 2, (p.y + q.y) / 2);
		const V2 n{ (q.y - p.y) / l, -(q.x - p.x) / l };
		V2 r;
		const double score = g.road_near(c.x, c.y, r) ? ((r.x - c.x) * n.x + (r.y - c.y) * n.y) / (jhypot(r.x - c.x, r.y - c.y) + 1e-6) : l / 100;
		if (L == 0 || score > best) { best = score; a = p; b = q; L = l; m = c; out = n; }
	}
	if (L == 0) return;
	const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L };
	const double W = jmin(hazard ? 4.5 : 2.6, L * 0.6), g0 = ground_at(m.x, m.y), Hd = jmin(hazard ? 4.2 : 2.3, wall_top - g0 - 0.4), off = 0.03;
	if (Hd < 1.8) return;
	MeshBuf &buf = g.ms.get("building", hazard ? "roller_door_hazard" : "roller_door");
	auto P = [&](double s, double z, double u, double v) { return buf.v(m.x + t.x * s + out.x * off, m.y + t.y * s + out.y * off, z, u, v); };
	const int k = P(-W / 2, g0, 1, 0);
	P(W / 2, g0, 0, 0); P(W / 2, g0 + Hd, 0, 1); P(-W / 2, g0 + Hd, 1, 1);
	buf.t(k, k + 1, k + 2, f); buf.t(k, k + 2, k + 3, f);
}

// The roof reaches over the walls: down where it slopes to them, to the side at a gable, not over the
// neighbour and not above the ridge. zf(p): the height over `top` of its planes, also beside the
// house. The edge is a board of the roof's own material whose v is metres from below, from -64: snow lies on
// it as a cushion (shaders/surface.gdshaderinc), so there is one, however thin, where nothing hangs over.
template <class Z, class ZF>
void overhang(Gen &g, const Footprint &fp, const Pts &outer, const std::vector<Pts> &creases, double top, double slope, const Z &roof_z, const ZF &zf, bool gables, bool any, const std::string &mat, int f) {
	const size_t n = outer.size();
	if (n < 3) return;
	const double BOARD = 0.2, down = jmin(0.7, 0.6 / jmax(slope, 0.1)), side = 0.55, turn = polygon_area(outer) > 0 ? 1 : -1;
	MeshBuf &roof = g.ms.get("building", mat);
	std::vector<V2> out(n);
	std::vector<double> far(n, 0.0);
	for (size_t i = 0; i < n; i++) {
		const Pt &a = outer[i], &b = outer[(i + 1) % n];
		const double l = jhypot(b.x - a.x, b.y - a.y);
		if (l < 1e-4) continue;
		out[i] = { turn * (b.y - a.y) / l, -turn * (b.x - a.x) / l };
		if (!any || l < (gables ? 0.8 : 1.7)) continue;        // over the buttresses of a church the edge runs straight
		const Pt m = pt((a.x + b.x) / 2, (a.y + b.y) / 2);
		const bool eave = roof_z(a) < 0.6 && roof_z(b) < 0.6 && roof_z(m) < 0.6;
		if (!eave && !gables) continue;
		const double o = eave ? down : side;
		bool free = true;
		for (double t : { 0.08, 0.3, 0.5, 0.7, 0.92 }) free = free && !g.old_town->other(pt(a.x + (b.x - a.x) * t + out[i].x * (o + 0.15), a.y + (b.y - a.y) * t + out[i].y * (o + 0.15)), &fp);
		if (free) far[i] = o;
	}
	// Where the two boards at a corner meet.
	std::vector<Pt> corner(n);
	for (size_t i = 0; i < n; i++) {
		const size_t h = (i + n - 1) % n;
		const V2 &p = out[h], &q = out[i];
		const double det = p.x * q.y - p.y * q.x;
		V2 d;
		if (std::fabs(det) < 0.15) { const double o = jmax(far[h], far[i]); d = { q.x * o, q.y * o }; }
		else d = { (far[h] * q.y - far[i] * p.y) / det, (far[i] * p.x - far[h] * q.x) / det };
		const double l = jhypot(d.x, d.y), most = 2.2 * jmax(far[h], far[i]);
		if (l > most && l > 0) { d.x *= most / l; d.y *= most / l; }
		corner[i] = pt(outer[i].x + d.x, outer[i].y + d.y);
	}
	MeshBuf &under = g.ms.get("building", "parapet");
	for (size_t i = 0; i < n; i++) {
		if (out[i].x == 0 && out[i].y == 0) continue;
		const size_t k = (i + 1) % n;
		Pts in{ outer[i] }, ex{ corner[i] };
		for (const Pt &c : creases[i]) { in.push_back(c); ex.push_back(pt(c.x + out[i].x * far[i], c.y + out[i].y * far[i])); }
		in.push_back(outer[k]); ex.push_back(corner[k]);
		for (Pt &q : in) q.h = top + roof_z(q);
		for (size_t j = 0; j < ex.size(); j++) ex[j].h = dist(in[j], ex[j]) < 0.02 ? in[j].h : top + zf(ex[j]);
		const Pt dir = pt(out[i].x, out[i].y, 0);
		double s = 0;
		for (size_t j = 0; j + 1 < in.size(); j++) {
			const Pt &a = in[j], &b = in[j + 1], &c = ex[j + 1], &d = ex[j];
			const double l = dist(d, c), h = far[i] > 0 ? BOARD : 0.02;
			if (l < 1e-3) continue;
			auto low = [&](const Pt &q) { return pt(q.x, q.y, q.h - h); };
			const std::vector<Span> edge{ { s, -64 }, { s + l, -64 }, { s + l, -64 + BOARD }, { s, -64 + BOARD } };
			roof.face({ low(d), low(c), c, d }, dir, f, &edge);
			s += l;
			if (dist(a, d) < 0.02 && dist(b, c) < 0.02) continue;
			const std::vector<Span> flat{ { a.x, a.y }, { b.x, b.y }, { c.x, c.y }, { d.x, d.y } };
			roof.face({ a, b, c, d }, pt(0, 0, 1), f, &flat);
			under.face({ low(a), low(b), low(c), low(d) }, pt(0, 0, -1), f);
			// Beside the neighbour's wall the end is open.
			if (j == 0 && far[(i + n - 1) % n] == 0) under.face({ a, d, low(d), low(a) }, pt(a.x - b.x, a.y - b.y, 0), f);
			if (j + 2 == in.size() && far[k] == 0) under.face({ b, c, low(c), low(b) }, pt(b.x - a.x, b.y - a.y, 0), f);
		}
	}
}
// Ridge tiles and chimneys.
template <class Z>
void trim_roof(Gen &g, const Footprint &fp, const Pts &outer, const OBB &box, const Ridge &R, double top, double roofH, const Z &roof_z, const std::string &mat, int f) {
	MeshBuf &roof = g.ms.get("building", mat);
	auto P = [&](double a, double b, double h = 0) { return pt(box.cx + box.u.x * a + box.v.x * b, box.cy + box.u.y * a + box.v.y * b, h); };
	// Where the ridge enters and leaves the house.
	double lo = INF, hi = -INF;
	for (size_t i = 0; i < outer.size(); i++) {
		const Pt &a = outer[i], &b = outer[(i + 1) % outer.size()];
		const double va = (a.x - box.cx) * box.v.x + (a.y - box.cy) * box.v.y, vb = (b.x - box.cx) * box.v.x + (b.y - box.cy) * box.v.y;
		if ((va > 0) == (vb > 0)) continue;
		const double t = va / (va - vb), s = (a.x + (b.x - a.x) * t - box.cx) * box.u.x + (a.y + (b.y - a.y) * t - box.cy) * box.u.y;
		lo = jmin(lo, s); hi = jmax(hi, s);
	}
	const double e = 0.75 * box.B;
	if (R.hip[0]) lo = jmax(lo, -box.A + e);
	if (R.hip[1]) hi = jmin(hi, box.A - e);
	const double z = top + roofH;
	if (hi - lo > 1) for (int s : { -1, 1 }) roof.face({ P(lo, 0, z + 0.1), P(hi, 0, z + 0.1), P(hi, s * 0.22, z - 0.04), P(lo, s * 0.22, z - 0.04) }, pt(box.v.x * s, box.v.y * s, 1), f);
	// Chimneys: at the fire walls and, in a long house, between them.
	const double id = double(fp.osm.id), L = hi - lo;
	if (L < 3) return;
	std::vector<double> at{ lo + 1.1 };
	if (L > 7) at.push_back(hi - 1.1);
	if (L > 15) at.push_back((lo + hi) / 2 + (hash(id * 3 + 1) - 0.5) * 4);
	if (L > 26) { at.push_back(lo + L * 0.27); at.push_back(lo + L * 0.75); }
	MeshBuf &brick = g.ms.get("building", "chimney"), &cap = g.ms.get("building", "parapet"), &soot = g.ms.get("building", "soot");
	auto block = [&](MeshBuf &buf, double s, double t, double hs, double ht, double h0, double h1) { buf.box({ P(s - hs, t - ht), P(s + hs, t - ht), P(s + hs, t + ht), P(s - hs, t + ht) }, h0, h1, f); };
	for (size_t k = 0; k < at.size(); k++) {
		const double r = hash(id * 23 + double(k) * 7 + 2), w = 0.45 + 0.45 * hash(id * 29 + double(k)), t = (r < 0.5 ? -1 : 1) * (0.55 + r * 0.9);
		bool in = true;
		double low = INF;
		for (double i : { -1.0, 1.0 }) for (double j : { -1.0, 1.0 }) { const Pt q = P(at[k] + i * 0.4, t + j * (w + 0.1)); in = in && inside_ring(q, outer); low = jmin(low, roof_z(q)); }
		if (!in || low < roofH * 0.3) continue;
		const double h = z + 0.7 + 0.5 * r;
		block(brick, at[k], t, 0.32, w, top + low - 0.2, h);
		block(cap, at[k], t, 0.4, w + 0.08, h, h + 0.1);
		const int pots = w > 0.7 ? 3 : 2;
		for (int j = 0; j < pots; j++) { const double y = t + (j - (pots - 1) / 2.0) * 2 * w / pots; block(brick, at[k], y, 0.15, 0.15, h + 0.1, h + 0.42); block(soot, at[k], y, 0.095, 0.095, h + 0.42, h + 0.43); }
	}
}

// The shape of a house, before anything is built.
struct House {
	const Footprint *fp = nullptr;
	const Tags *whole = nullptr;                // of the house that this is a part of
	bool column = false;
	double steep = 1;                           // at the eaves, compared with a plain gable
	Holy holy;                                  // a part of a church
	std::string loft;                           // a roof that is no planes (churches.cpp)
	bool ok = false, across = false, flat = true;
	Spec spec;
	Pts outer;
	Rings holes;
	double area = 0, gmin = INF, gmax = -INF, base = 0, top = 0, roofH = 0;
	Ridge ridge;
	OBB box;
	std::vector<Plane> planes;
	int body = -1, rim = -1;                    // in the masonry
	int deco = -1;                              // in g.deco
	int kind = -1;                              // RegionStyle::Kind
	int lot = 0;                                // old_roof()
	double pitch = 0;
	bool attic = false, turned = false;         // turned: its ridge runs across the street
	int64_t whole_id = 0;
	double plane_z(const Plane &pl, const Pt &q) const {
		const double dx = q.x - box.cx, dy = q.y - box.cy, du = dx * box.u.x + dy * box.u.y, dv = dx * box.v.x + dy * box.v.y;
		return across ? pl.a * dv + pl.b * -du + pl.c : pl.a * du + pl.b * dv + pl.c;
	}
	double roof_z(const Pt &q) const {
		if (flat) return 0.0;
		double z = INF;
		for (const Plane &pl : planes) z = jmin(z, plane_z(pl, q));
		return roofH * jmax(0, jmin(1, z));
	}
	Lin roof_plane(const Plane &pl) const {
		const Pt o = pt(box.cx, box.cy);
		const double c = plane_z(pl, o), a = plane_z(pl, pt(o.x + 1, o.y)) - c, b = plane_z(pl, pt(o.x, o.y + 1)) - c;
		return { roofH * a, roofH * b, top + roofH * (c - a * o.x - b * o.y) };
	}
};
House shape_house(Gen &g, const Footprint &fp, const HeightFn &ground_at, const Holy *holy = nullptr) {
	const Options &o = g.o;
	House H;
	H.fp = &fp;
	Spec &spec = H.spec = building_spec(fp, g.o.works, g.o.churches && g.o.ridged_roofs, g.o.building_tags);
	if (holy) {
		H.holy = *holy;
		if (!holy->shape.empty()) spec.shape = holy->shape;
		if (holy->roofH > 0) spec.roofH = holy->roofH;
		if (holy->eave > 0) { spec.height = holy->eave; spec.includes_roof = false; }
	}
	if (g.region && !holy && !spec.canopy && !spec.sheet && (!(*fp.tags)["historic"] || Str((*fp.tags)["historic"]).in({ "yes", "building", "house", "palace", "palazzo", "residential", "heritage", "mansion", "manor" }))) {
		const Tags &t = *fp.tags;
		const double area = std::fabs(polygon_area(fp.outer)), id = double(fp.osm.id);
		const bool tall = t["height"] || t["building:levels"] || t["est_height"];
		bool attached = false;
		if (g.old_town_other && !fp.part) {
			const bool ccw = polygon_area(fp.outer) >= 0;
			for (size_t i = 0; i < fp.outer.size() && !attached; i++) {
				const Pt &a = fp.outer[i], &b = fp.outer[(i + 1) % fp.outer.size()];
				const double l = dist(a, b);
				if (l < 4) continue;
				const V2 n{ (b.y - a.y) / l * (ccw ? 1 : -1), -(b.x - a.x) / l * (ccw ? 1 : -1) };
				attached = g.old_town_other(pt((a.x + b.x) / 2 + n.x * 0.9, (a.y + b.y) / 2 + n.y * 0.9), &fp);
			}
		}
		H.kind = region_kind(spec.type, tall ? spec.levels.value_or(spec.height / LEVEL_H) : 0, area, attached, fp.part);
		if (H.kind >= 0) {
			const RegionStyle::Look &l = g.region->look[H.kind];
			if (!tall && l.hi > 0) { const double lv = l.lo + std::floor(hash(id * 43 + 21) * (l.hi - l.lo + 1)); spec.height = lv * LEVEL_H + 0.5; spec.includes_roof = false; }
			if (!t["roof:shape"] && !l.roof.empty() && !fp.part) {
				const bool simple = fp.holes.empty() && fp.outer.size() <= 10 && area < 420;
				const double r = hash(id * 47 + 23);
				const std::string &want = region_pick(l.roof, hash(id * 53 + 7));
				H.attic = want == "attic" && fp.holes.empty() && (spec.height > 8 || l.lo > 2);
				H.lot = want == "ridge" ? 1 : want == "front" ? 2 : -1;
				H.pitch = l.pitch;
				spec.shape = H.attic ? "mansard" : !simple || want == "flat" || want == "attic" ? "flat" : want == "mixed" ? (r < 0.6 ? "gabled" : "hipped") : want == "ridge" ? "hipped" : want == "front" ? "gabled" : want;
				spec.tent = false;
				if (spec.shape == "flat" || H.attic) spec.roofH.reset();
				else if (spec.includes_roof && tall && H.lot < 0) spec.height = jmax(3.2, spec.height - 1.2);
			}
		}
	}
	if (o.raise > 0 && !holy && !fp.part && !spec.canopy && !(spec.minH > 0) && !(*fp.tags)["historic"]) {
		// Storeys on top, on every house that can carry them.
		const double id = double(fp.osm.id), area = std::fabs(polygon_area(fp.outer)), r = hash(id * 59 + 13);
		const double to = jmin(jmin(58, 5.5 * std::sqrt(area)), spec.height + o.raise_by * (0.2 + 0.8 * r * r));
		if (area > 70 && !no_stairs(spec.type) && hash(id * 53 + 19) < o.raise && to > spec.height + 5) { spec.raised = true; spec.height = to; spec.shape = "flat"; spec.roofH.reset(); spec.levels.reset(); spec.tent = spec.sheet = false; }
	}
	// Rings: outer counter-clockwise, holes clockwise.
	if (DecoPlan P; o.towers > 0 && !holy && !spec.canopy && !spec.sheet && !(spec.minH > 0) && !no_stairs(spec.type) && !industrial(spec.type) && plan_deco(g, fp, polygon_area(fp.outer) >= 0 ? fp.outer : Pts(fp.outer.rbegin(), fp.outer.rend()), std::fabs(polygon_area(fp.outer)), spec.height, P)) {
		const bool flat = spec.shape.empty() || spec.shape == "flat";
		if (!P.steps.empty()) { spec.height = P.block; spec.raised = true; spec.levels.reset(); } else if (!flat && !spec.includes_roof) spec.height += 2.5;
		spec.shape = "flat"; spec.roofH.reset(); spec.tent = false; spec.deco = true;
		H.deco = int(g.deco.size()); g.deco.push_back(std::move(P));
	}
	Pts &outer = H.outer = fp.outer;
	H.holes = fp.holes;
	if (!(polygon_area(outer) >= 0)) std::reverse(outer.begin(), outer.end());
	for (Pts &h : H.holes) if (!(polygon_area(h) < 0)) std::reverse(h.begin(), h.end());
	if (holy) for (size_t i = 0; i < outer.size() && outer.size() > 3;) {      // corners that are none would cut its walls into slices
		const Pt &a = outer[(i + outer.size() - 1) % outer.size()], &b = outer[(i + 1) % outer.size()];
		const Near q = closest_on_segment(outer[i], a, b);
		if (jhypot(q.x - outer[i].x, q.y - outer[i].y) < 0.12) outer.erase(outer.begin() + long(i)); else i++;
	}
	H.area = std::fabs(polygon_area(outer));
	bool barrel = false;
	if (o.building_tags && !holy && H.holes.empty()) {
		const Str shape = (*fp.tags)["building:shape"];
		barrel = shape == "cylinder" && !(*fp.tags)["roof:shape"];
		if (shape.in({ "cylinder", "dome", "sphere" }) && outer.size() < 10 && H.area > 0.5) {
			const OBB q = obb(outer);
			if (q.ok) outer = Kit::ring(q.cx, q.cy, std::sqrt(H.area / PI) * 1.06, 0, 20);
		}
		if (barrel) spec.shape = "flat";
		if (shape.in({ "dome", "sphere" })) { spec.shape = "dome"; spec.roofH = jmax(1, spec.height - spec.minH - 0.6); spec.includes_roof = true; }
		H.column = (*fp.tags)["building:part"] == "column" && H.area < 30;
	}
	if (outer.size() < 3 || H.area < (H.column ? 0.05 : 2)) return H;
	H.ok = true;
	for (const Pt &q : outer) { const double h = ground_at(q.x, q.y); H.gmin = jmin(H.gmin, h); H.gmax = jmax(H.gmax, h); }
	if (spec.canopy && o.earthworks) if (const double need = track_clearance(g.net, outer) + 0.3; need > H.gmax + spec.height) spec.height = need - H.gmax;
	H.base = spec.minH > 0 ? H.gmax + spec.minH : H.gmin - 0.3;
	H.ridge = holy || spec.raised || spec.deco || barrel || loft_shape(spec.shape) ? Ridge() : old_roof(g, fp, outer, spec, H.area, H.lot);
	if (H.lot == 2 && H.ridge.ok) {             // narrow ones turn their gable to the street
		const OBB q = box_along(outer, { -H.ridge.box.u.y, H.ridge.box.u.x });
		if (q.ok && q.B < 6.5 && q.A > q.B * 0.7) { H.ridge.box = q; H.ridge.hip[0] = H.ridge.hip[1] = false; H.turned = true; }
	}
	const Ridge &ridge = H.ridge;
	OBB &box = H.box = ridge.ok ? ridge.box : holy && holy->eave > 0 && holy->role != Tower ? box_along(outer, holy->u) : obb(outer);
	H.across = !ridge.ok && (*fp.tags)["roof:orientation"] == "across";
	if (V2 d; o.building_tags && !ridge.ok && !(holy && holy->eave > 0) && box.ok) {
		if (compass((*fp.tags)["roof:direction"], d)) { box = fall_box(outer, d); H.across = false; }
		else if (compass((*fp.tags)["roof:orientation"], d)) { box = fall_box(outer, { d.y, -d.x }); H.across = false; }
	}
	const std::string &rs = spec.shape;
	H.steep = ridge.ok ? 1 : rs == "mansard" ? 2.8 : rs == "gambrel" ? 1.75 : rs == "round" ? 6 : rs.find("le_saltbox") != rs.npos ? 2.2 : 1;
	std::vector<Plane> &planes = H.planes;
	if (ridge.ok) {
		const double e = 0.75 * box.B;          // the ends are a little steeper
		planes = { { 0, -1 / box.B, 1 }, { 0, 1 / box.B, 1 } };
		if (ridge.hip[1]) planes.push_back({ -1 / e, 0, box.A / e });
		if (ridge.hip[0]) planes.push_back({ 1 / e, 0, box.A / e });
	} else if (box.ok) planes = roof_planes(spec.shape, box, H.across);
	if (!planes.empty()) {
		const double B = H.across ? box.A : box.B;
		H.roofH = spec.roofH.value_or(jmin(8, H.pitch > 0 && rs != "skillion" ? B * H.pitch : ridge.ok ? B * 0.85 : spec.shape == "skillion" ? 2 * B * 0.21 : rs == "mansard" || rs == "gambrel" || rs == "round" ? B * 0.8 : B * 0.7));
		if (H.roofH < 0.3) planes.clear();
	}
	const bool low = !ridge.ok && H.lot > 0 && spec.shape == "flat" && H.pitch > 0 && H.pitch < 0.5 && H.holes.empty() && !spec.raised && !spec.deco;
	if ((H.attic || low) && !ridge.ok && box.ok) {
		const double back = low ? EAVES : ATTIC;
		planes = { { 0, 0, 1 } };
		for (size_t i : attic_walls(g, fp, outer, back)) {
			const Pt &a = outer[i], &b = outer[(i + 1) % outer.size()];
			const double l = dist(a, b);
			const V2 n{ -(b.y - a.y) / l, (b.x - a.x) / l };
			planes.push_back({ (n.x * box.u.x + n.y * box.u.y) / back, (n.x * box.v.x + n.y * box.v.y) / back, ((box.cx - a.x) * n.x + (box.cy - a.y) * n.y) / back });
		}
		H.roofH = low ? back * H.pitch : 2.9; H.across = false;
		if (planes.size() < 2) { planes.clear(); H.attic = false; spec.shape = "flat"; } else H.steep = box.B / back;
	}
	if (g.o.churches && !ridge.ok && !H.attic && !low && box.ok && H.holes.empty()) {
		const Str mapped = (*fp.tags)["roof:shape"];
		bool convex = true;
		for (size_t i = 0; i < outer.size() && convex; i++) { const Pt &a = outer[i], &b = outer[(i + 1) % outer.size()], &c = outer[(i + 2) % outer.size()]; convex = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x) > -0.02; }
		const std::string want = holy && !holy->shape.empty() ? holy->shape : mapped.in({ "dome", "onion", "cone" }) ? std::string(mapped) : o.building_tags && loft_shape(spec.shape) ? spec.shape : "";
		if (convex && loft_shape(want)) {
			H.loft = want; planes.clear();
			H.roofH = spec.roofH.value_or(jmin(box.B * (want == "onion" ? 3 : want == "cone" ? 2 : 1), jmax(2, spec.height * 0.6)));
			if (spec.includes_roof) spec.height = jmax(2, spec.height - H.roofH);
		} else if (loft_shape(want) && planes.empty()) { planes = roof_planes("pyramidal", box, false); H.roofH = spec.roofH.value_or(jmin(8, box.B * 0.9)); }
		else if (convex && spec.shape == "pyramidal" && outer.size() != 4 && outer.size() < 14 && !planes.empty()) {
			// As many sides as the house has, all meeting in one point.
			Pt c;
			for (const Pt &q : outer) { c.x += q.x / double(outer.size()); c.y += q.y / double(outer.size()); }
			std::vector<Plane> own;
			for (size_t i = 0; i < outer.size(); i++) {
				const Pt &a = outer[i], &b = outer[(i + 1) % outer.size()];
				const double l = dist(a, b);
				if (l < 0.3) continue;
				const V2 n{ -(b.y - a.y) / l, (b.x - a.x) / l };
				const double d = (c.x - a.x) * n.x + (c.y - a.y) * n.y;
				if (d < 0.3) continue;
				own.push_back({ (n.x * box.u.x + n.y * box.u.y) / d, (n.x * box.v.x + n.y * box.v.y) / d, ((box.cx - a.x) * n.x + (box.cy - a.y) * n.y) / d });
			}
			if (own.size() > 2) { planes = own; H.across = false; }
		}
		if (holy && holy->apse && planes.size() == 2) planes.push_back({ 1 / (0.8 * box.B), 0, box.A / (0.8 * box.B) });
	}
	H.flat = planes.empty();
	const double eave = H.gmax + spec.height - (spec.includes_roof && !H.flat ? H.roofH : 0);
	H.top = jmax(eave, H.base + 2);
	return H;
}
// The houses as solids; afterwards their parapets, which end where the roof goes on next door.
void lay_masonry(Gen &g, std::vector<House> &houses) {
	g.masonry = std::make_shared<Masonry>();
	Masonry &M = *g.masonry;
	for (size_t k = 0; k < houses.size(); k++) {
		House &H = houses[k];
		if (!H.ok || H.spec.canopy || H.column) continue;
		Solid S;
		S.owner = int(k); S.grounded = !(H.spec.minH > 0); S.part = H.fp->part; S.base = H.base;
		if (H.flat) S.top = { { 0, 0, H.top } };
		else for (const Plane &pl : H.planes) S.top.push_back(H.roof_plane(pl));
		S.outline(H.outer, H.holes);
		H.body = M.add(std::move(S));
	}
	std::vector<std::pair<House *, Solid>> rims;
	for (House &H : houses) {
		if (H.body < 0 || !H.flat || !H.loft.empty() || !g.o.decals || !H.holes.empty() || H.area < 40) continue;
		Pts ring = H.outer;
		ring.push_back(ring[0]);
		const Pts inner = offset_pts(ring, frames(ring), 0.3);
		if (std::fabs(polygon_area(Pts(inner.begin(), inner.end() - 1))) <= H.area * 0.5) continue;
		Solid S;
		S.owner = M.solids[size_t(H.body)].owner; S.grounded = false; S.part = H.fp->part; S.base = H.top; S.top = { { 0, 0, H.top + PARAPET } };
		// The corners of the closed ring belong together.
		for (size_t i = 0; i + 1 < ring.size(); i++) for (const Span &t : M.free_edge(H.body, ring[i], ring[i + 1], H.fp->part)) {
			const Pt a = interp(ring[i], ring[i + 1], t.first), b = interp(ring[i], ring[i + 1], t.second);
			const Pt c = t.second == 1 ? inner[(i + 1) % (ring.size() - 1)] : interp(inner[i], inner[i + 1], t.second), d = t.first == 0 ? inner[i] : interp(inner[i], inner[i + 1], t.first);
			if ((c.x - d.x) * (b.x - a.x) + (c.y - d.y) * (b.y - a.y) <= 0) continue;        // turned over at a small corner
			S.cell(a, b, c); S.cell(a, c, d);
			S.rim.insert(S.rim.end(), { { a, b }, { b, c }, { c, d }, { d, a } });
		}
		if (!S.cells.empty()) rims.emplace_back(&H, std::move(S));
	}
	for (auto &[H, S] : rims) H->rim = M.add(std::move(S));
}

void emit_one(Gen &g, const House &H, const HeightFn &ground_at, const std::vector<Covered> &covered) {
	if (!H.ok) return;
	if (H.column) {
		Pt c;
		for (const Pt &q : H.outer) { c.x += q.x / double(H.outer.size()); c.y += q.y / double(H.outer.size()); }
		const int f = g.feat("building", "column", H.fp->osm);
		const double r = std::sqrt(H.area / PI);
		column(Kit{ g.ms, "pole", f }, "church_trim", c.x, c.y, obb(H.outer).u, r * 0.9, H.base, H.top, r > 1.2);
		if (!(H.spec.minH > 1)) g.out.points.insert(g.out.points.end(), { c.x, c.y, r });
		return;
	}
	const Options &o = g.o;
	const Footprint &fp = *H.fp;
	const Spec &spec = H.spec;
	const Pts &outer = H.outer;
	const Rings &holes = H.holes;
	const double area = H.area, gmin = H.gmin, base = H.base, top = H.top, roofH = H.roofH;
	const Ridge &ridge = H.ridge;
	const OBB &box = H.box;
	const bool across = H.across, flat = H.flat;
	const std::vector<Plane> &planes = H.planes;
	const Masonry *M = g.masonry.get();
	auto plane_z = [&](const Plane &pl, const Pt &q) { return H.plane_z(pl, q); };
	auto roof_z = [&](const Pt &q) { return H.roof_z(q); };
	const int f = g.feat("building", spec.type, fp.osm);
	if (!spec.canopy && !(spec.minH > 0) && top - H.gmin > 3.4) g.walled.insert(&fp);
	if (spec.canopy || spec.minH > 0) { g.features[f].has_under = true; g.features[f].under = js_number(to_fixed(spec.canopy ? top - 0.3 : base, 2)); }
	const bool tags = o.building_tags && !H.holy.role && !spec.raised;
	std::string wall = H.holy.role ? H.holy.wall : facade_for(spec, fp, ridge.ok), over = spec.canopy && o.earthworks ? "canopy" : flat ? "roof_flat" : H.holy.role ? (H.holy.role == Tower ? H.holy.spire : H.holy.roof) : ridge.ok || (spec.tent && hash(double(fp.osm.id) * 3 + 8) < 0.6) ? "roof_red" : "roof_tiles";
	if (H.kind >= 0 && (!ridge.ok || H.lot > 0)) {
		const RegionStyle::Look &l = g.region->look[H.kind];
		const double id = double(H.whole_id ? H.whole_id : fp.osm.id);
		if (!l.walls.empty()) wall = region_pick(l.walls, hash(id * 61 + 29));
		if (!flat && H.loft.empty() && !l.roofs.empty()) over = region_pick(l.roofs, hash3(double(fp.osm.id), 977, 3));
		if (flat && H.loft.empty() && !l.flats.empty()) over = region_pick(l.flats, hash3(double(fp.osm.id), 977, 3));
	}
	if (tags) {
		wall = wall_of(g, *fp.tags, H.whole, spec.type, spec.levels.value_or((spec.height - spec.minH) / LEVEL_H), double(fp.osm.id), wall);
		if (const std::string r = roof_of(*fp.tags, flat && H.loft.empty(), !H.loft.empty()); !r.empty() && !(spec.canopy && plain(r) == "roof_flat")) over = r;
		if (listed(*fp.tags) || (H.whole && listed(*H.whole))) g.features[f].listed = true;
	}
	MeshBuf &walls = g.ms.get("building", wall), &roof = g.ms.get("building", over);
	auto cover = [&](const Pts &pts, const std::vector<int> &hole_at, auto height, bool down = false, const Lin *plane = nullptr) {
		std::vector<double> xy;
		for (const Pt &q : pts) { xy.push_back(q.x); xy.push_back(q.y); }
		const std::vector<int> idx = earcut(xy, hole_at);
		if (M && plane && H.body >= 0) {        // only what nothing else covers
			std::vector<Pts> tris;
			for (size_t t = 0; t + 2 < idx.size(); t += 3) tris.push_back({ pts[idx[t]], pts[idx[t + 1]], pts[idx[t + 2]] });
			if (M->cover(H.body, tris, *plane, [&](const Pts &p) {
				const int b = roof.count();
				for (const Pt &q : p) roof.v(q.x, q.y, height(q), q.x, q.y);
				for (int i = 1; i + 1 < int(p.size()); i++) roof.t_up(b, b + i, b + i + 1, f);
			})) return;
		}
		const int b = roof.count();
		for (const Pt &q : pts) roof.v(q.x, q.y, height(q), q.x, q.y);
		for (size_t t = 0; t < idx.size(); t += 3) roof.t_up(b + idx[t], b + idx[t + 1], b + idx[t + 2], f, down);
	};
	if (spec.canopy) {                          // a roof slab: top and underside only
		cover(outer, {}, [&](const Pt &) { return top; });
		cover(outer, {}, [&](const Pt &) { return top - 0.3; }, true);
		if (o.earthworks) { canopy_edge(g, outer, top, f); canopy_posts(g, outer, top - 0.3, ground_at, f); }
		return;
	}
	// Walls, with extra points where roof creases cross the outline, so gables are exact.
	std::vector<const Pts *> all{ &outer };
	for (const Pts &h : holes) all.push_back(&h);
	std::vector<WallBit> bits;
	std::vector<Opening> gaps;
	const bool hung = spec.minH > 0;
	if (tags && !covered.empty() && (!hung || (spec.minH > 2.3 && spec.minH < 9))) plan_openings(covered, all, hung, [&](const Pt &p, double room) {
		if (hung) return base;
		const double z = ground_at(p.x, p.y);
		for (int k = 1; k < 4; k++) { const double v = base + storey_line(f, top - base, k); if (v - z >= room) return v; }
		return top - z > room + 0.7 && top - z < 6 ? top - 0.6 : double(NAN);
	}, gaps);
	for (size_t nth = 0; nth < all.size(); nth++) {
		const Pts *ring = all[nth];
		Pts pts;
		std::vector<std::pair<int, double>> where;
		for (size_t i = 0; i < ring->size(); i++) {
			const Pt &a = (*ring)[i], &b = (*ring)[(i + 1) % ring->size()];
			const double al = dist(a, b);
			pts.push_back(a); where.push_back({ int(i), 0 });
			if (planes.size() < 2) continue;
			std::vector<double> ts;
			for (size_t k = 0; k < planes.size(); k++) for (size_t j = k + 1; j < planes.size(); j++) {
				const double fa = plane_z(planes[k], a) - plane_z(planes[j], a), fb = plane_z(planes[k], b) - plane_z(planes[j], b);
				if (fa * fb >= 0) continue;
				// Only where the two are the roof: elsewhere they would cut the wall for nothing, and a window with it.
				const double t = fa / (fa - fb);
				const Pt q = interp(a, b, t);
				bool top = !tags || plane_z(planes[k], q) < 1;
				if (tags) for (const Plane &pl : planes) top = top && plane_z(pl, q) > plane_z(planes[k], q) - 1e-6;
				if (top) ts.push_back(t);
			}
			std::sort(ts.begin(), ts.end());
			for (double t : ts) { pts.push_back(pt(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)); where.push_back({ int(i), t * al }); }
		}
		double s = 0;
		for (size_t i = 0; i < pts.size(); i++) {
			const Pt &a = pts[i], &b = pts[(i + 1) % pts.size()];
			const double l = jhypot(b.x - a.x, b.y - a.y);
			if (l < 1e-4) continue;
			if (M && H.body >= 0) {
				M->wall(H.body, a, b, [&](double t0, double t1, double lo0, double lo1, double hi0, double hi1) {
					auto piece = [&](double w0, double w1, double up) {        // from below, or above an opening
						const double k0 = (w0 - t0) / (t1 - t0), k1 = (w1 - t0) / (t1 - t0), l0 = jmax(up, lerp(lo0, lo1, k0)), l1 = jmax(up, lerp(lo0, lo1, k1)), h0 = lerp(hi0, hi1, k0), h1 = lerp(hi0, hi1, k1);
						if (h0 - l0 < 0.02 && h1 - l1 < 0.02) return;
						const Pt p = interp(a, b, w0), q = interp(a, b, w1);
						const int v = walls.v(p.x, p.y, l0, s + l * w0, l0 - base);
						walls.v(q.x, q.y, l1, s + l * w1, l1 - base); walls.v(q.x, q.y, h1, s + l * w1, h1 - base); walls.v(p.x, p.y, h0, s + l * w0, h0 - base);
						walls.t(v, v + 1, v + 2, f); walls.t(v, v + 2, v + 3, f);
					};
					std::vector<double> cut{ t0, t1 };
					if (!gaps.empty() && !hung) for (const Opening &o : gaps) if (size_t(o.ring) == nth && o.edge == where[i].first) for (double e : { (o.s0 - where[i].second) / l, (o.s1 - where[i].second) / l }) if (e > t0 + 1e-3 && e < t1 - 1e-3) cut.push_back(e);
					std::sort(cut.begin(), cut.end());
					for (size_t c = 0; c + 1 < cut.size(); c++) {
						const double m = where[i].second + l * (cut[c] + cut[c + 1]) / 2;
						double up = -INF;
						if (!hung) for (const Opening &o : gaps) if (size_t(o.ring) == nth && o.edge == where[i].first && m > o.s0 && m < o.s1) up = jmax(up, o.top);
						piece(cut[c], cut[c + 1], up);
					}
					if (H.holy.role && ring == &outer) bits.push_back({ where[i].first, where[i].second + l * t0, where[i].second + l * t1, lo0, lo1, hi0, hi1 });
				});
				s += l;
				continue;
			}
			const double ta = top + roof_z(a), tb = top + roof_z(b);
			const int v = walls.v(a.x, a.y, base, s, 0);
			walls.v(b.x, b.y, base, s + l, 0); walls.v(b.x, b.y, tb, s + l, tb - base); walls.v(a.x, a.y, ta, s, ta - base);
			walls.t(v, v + 1, v + 2, f); walls.t(v, v + 2, v + 3, f);
			if (H.holy.role && ring == &outer) bits.push_back({ where[i].first, where[i].second, where[i].second + l, base, base, ta, tb });
			s += l;
		}
	}
	const Str type(spec.type);
	if (tags && hung) {                         // whoever stands below looks at a ceiling, not at the sky
		std::vector<double> xy;
		std::vector<int> hole_at;
		MeshBuf &under = g.ms.get("building", "parapet");
		const int b = under.count();
		for (size_t k = 0; k < all.size(); k++) { if (k) hole_at.push_back(int(xy.size() / 2)); for (const Pt &q : *all[k]) { xy.push_back(q.x); xy.push_back(q.y); under.v(q.x, q.y, base, q.x, q.y); } }
		const std::vector<int> idx = earcut(xy, hole_at);
		for (size_t t = 0; t + 2 < idx.size(); t += 3) under.t_up(b + idx[t], b + idx[t + 1], b + idx[t + 2], f, true);
	}
	dress_openings(g, covered, gaps, all, hung, wall, ground_at, f);
	if (tags && !hung && wants_portico(*fp.tags, H.whole, type, area)) if (StairPlaces *S = g.stairs.get()) for (const Pt &q : portico(g, fp.osm, outer, top, ground_at, f, [&](const Pt &p) { return S->in_other(p, &fp); })) S->mark(q);
	if (o.decals && !fp.part && type.in({ "garage", "garages", "industrial", "warehouse", "manufacture", "hangar" })) door(g, outer, top, ground_at, !type.in({ "garage", "garages" }), f);
	std::vector<Spot> units;
	const bool hall = o.works && !fp.part && !(spec.minH > 0) && area > 180 && type.in({ "industrial", "warehouse", "manufacture", "factory", "logistics", "hangar", "terminal", "supermarket" });
	const bool saw = hall && flat && holes.empty() && area > 700 && type.in({ "industrial", "manufacture", "factory" }) && hash(double(fp.osm.id) * 41 + 9) < 0.55;
	if (hall) g.halls.push_back({ &fp, spec.type, outer, top, gmin, area, flat, f, saw });
	if (H.holy.role && o.decals) {
		Holy look = H.holy;
		if (look.role == Tower && (!H.loft.empty() || !flat)) look.roofH_done = roofH;
		dress_church(g, look, bits, outer, base, top, flat ? 0 : roofH, roof_z, box, ground_at, f);
	}
	const bool tower = H.deco >= 0 && !g.deco[size_t(H.deco)].steps.empty();
	const double parapet = flat && !saw && !H.holy.role && H.loft.empty() && o.decals && holes.empty() ? rooftop(g, fp, outer, top, top - gmin, walls, f, units, H.body, H.rim, tower) : 0;
	if (H.kind >= 0 && !(spec.minH > 0) && !fp.part && H.loft.empty() && !saw && holes.empty()) g.regional.push_back({ &fp, H.kind, f, double(fp.osm.id), top, base, flat, parapet > 0, outer, wall, over, units, H.attic ? roofH : 0, ridge.ok && !H.attic ? roofH / jmax(0.5, box.B) : 0, box.B, box.u, pt(box.cx, box.cy), H.turned });
	if (H.deco >= 0) { DecoPlan &P = g.deco[size_t(H.deco)]; P.f = f; P.top = top; P.base = base; P.outer = outer; P.wall = wall; P.parapet = parapet > 0; }
	if (StairPlaces *S = g.stairs.get()) {
		if (flat && !tower && !saw && holes.empty() && !fp.part && !no_stairs(type) && top - gmin <= 40 && area >= 40 && (g.o.more_stairs || area >= 1000 || hash(double(fp.osm.id) * 13 + 5) < 0.75)) S->cand.push_back({ outer, top, parapet, &fp, f, units });
		S->solids.push_back({ outer, flat && H.loft.empty() ? top : top + roofH, H.holy.of ? H.holy.of : &fp, spec.raised });
		if (flat && !tower && !saw && !H.holy.role && H.loft.empty() && !(spec.minH > 0) && top - gmin <= 60 && area >= 25) { FlatRoof r; r.outer = outer; r.holes = holes; r.top = top; r.parapet = parapet; r.fp = &fp; r.f = f; r.units = units; S->roofs.push_back(std::move(r)); }
		if (g.o.lifts && !tower && flat && !saw && !H.holy.role && H.loft.empty() && !(spec.minH > 0) && top - gmin >= 12 && area >= 60 && !no_stairs(type)) { FlatRoof r; r.outer = outer; r.holes = holes; r.top = top; r.parapet = parapet; r.fp = &fp; r.f = f; r.units = units; S->tall.push_back(std::move(r)); }
	}
	if (!H.loft.empty()) { emit_loft(g, H.loft, H.holy.role ? H.holy.spire : over == "roof_tiles" || over == "roof_red" || over == "roof_flat" ? "church_copper" : over.c_str(), outer, box, top, roofH, f); return; }
	if (flat) {
		Pts pts;
		std::vector<int> hole_at;
		for (size_t k = 0; k < all.size(); k++) { if (k) hole_at.push_back(int(pts.size())); pts.insert(pts.end(), all[k]->begin(), all[k]->end()); }
		const Lin z{ 0, 0, top };
		cover(pts, hole_at, [&](const Pt &) { return top; }, false, &z);
		return;
	}
	for (size_t k = 0; k < planes.size(); k++) {        // one piece per plane, where it is the lowest
		Pts piece = outer;
		for (size_t j = 0; j < planes.size() && piece.size() >= 3; j++) {
			if (j == k) continue;
			const double da = planes[k].a - planes[j].a, db = planes[k].b - planes[j].b, dc = planes[k].c - planes[j].c;
			double ax = box.u.x * da + box.v.x * db, ay = box.u.y * da + box.v.y * db;
			if (across) { ax = box.v.x * da - box.u.x * db; ay = box.v.y * da - box.u.y * db; }
			piece = clip_half(piece, ax, ay, ax * box.cx + ay * box.cy - dc);
		}
		const Lin z = H.roof_plane(planes[k]);
		if (piece.size() >= 3) cover(piece, {}, [&](const Pt &q) { return top + roof_z(q); }, false, &z);
	}
	if (const bool tiled = Str(plain(roof.material)).in({ "roof_red", "roof_tiles", "roof_pan", "roof_slate", "roof_metal" }); g.old_town && (tiled || H.holy.role)) {
		std::vector<Pts> creases(outer.size());
		for (size_t i = 0; i < outer.size(); i++) {
			const Pt &a = outer[i], &b = outer[(i + 1) % outer.size()];
			std::vector<double> ts;
			for (size_t k = 0; k < planes.size(); k++) for (size_t j = k + 1; j < planes.size(); j++) {
				const double fa = plane_z(planes[k], a) - plane_z(planes[j], a), fb = plane_z(planes[k], b) - plane_z(planes[j], b);
				if (fa * fb < 0) ts.push_back(fa / (fa - fb));
			}
			std::sort(ts.begin(), ts.end());
			for (double t : ts) creases[i].push_back(pt(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t));
		}
		auto beyond = [&](const Pt &q) { double z = 1; for (const Plane &pl : planes) z = jmin(z, plane_z(pl, q)); return roofH * jmax(z, -0.6 / jmax(roofH, 0.1)); };
		overhang(g, H.holy.of ? *H.holy.of : fp, outer, creases, top, H.steep * roofH / (across ? box.A : box.B), roof_z, beyond, !H.holy.role, H.holy.role != Tower, roof.material, f);
	}
	if (ridge.ok) trim_roof(g, fp, outer, box, ridge, top, roofH, roof_z, roof.material, f);
}
} // namespace
HouseBox house_box(const Pts &pts) { return obb(pts); }

void emit_buildings(Gen &g, const HeightFn &ground_at) {
	const Net &net = g.net;
	if (net.footprints.empty()) return;
	auto roads = std::make_shared<SegmentGrid<char>>(30);
	for (const Edge &e : net.road.edges) if (!e.prof.tunnel) for (size_t k = 0; k + 1 < e.pts.size(); k++) roads->insert(e.pts[k], e.pts[k + 1], 0);
	g.road_near = [roads](double x, double y, V2 &out) {
		double bd = 60;
		bool any = false;
		for (auto *it : roads->query(x, y, 60)) { const Near c = closest_on_segment(x, y, it->a, it->b); const double d = jhypot(c.x - x, c.y - y); if (d < bd) { bd = d; out = { c.x, c.y }; any = true; } }
		return any;
	};
	if (g.o.ridged_roofs) {
		g.old_town = std::make_shared<OldTown>();
		for (const Footprint &fp : net.footprints) g.old_town->footprints.add(bounds(fp.outer), &fp);
		auto add = [&](const Edge &e) { for (size_t k = 0; k + 1 < e.pts.size(); k++) g.old_town->streets.insert(e.pts[k], e.pts[k + 1], &e); };
		for (const Edge &e : net.road.edges) if (!e.prof.tunnel) add(e);
		for (const Edge &e : net.path.edges) if (e.prof.cls == "pedestrian") add(e);
		g.old_town_other = [T = g.old_town](const Pt &p, const Footprint *own) { return T->other(p, own); };
	}
	if (g.o.roof_stairs) {
		g.stairs = std::make_shared<StairPlaces>();
		StairPlaces &S = *g.stairs;
		S.half = net.half;
		for (const Footprint &fp : net.footprints) S.footprints.add(bounds(fp.outer), &fp);
		auto add = [&](const Edge &e, StairPlaces::Way w) { for (size_t k = 0; k + 1 < e.pts.size(); k++) S.ways.insert(e.pts[k], e.pts[k + 1], w); };
		for (const Edge &e : net.road.edges) if (!e.prof.tunnel) { const Profile &p = e.prof; add(e, { jmax(p.hwL, p.hwR) + 0.4, jmax(p.hwL + (p.left.has ? p.left.width : 0), p.hwR + (p.right.has ? p.right.width : 0)) + 0.4 }); }
		for (const Edge &e : net.path.edges) { const double n = jmax(e.prof.hwL, e.prof.hwR) + 0.4; add(e, { n, n }); }
	}
	// Outlines with parts inside are replaced by their parts.
	Pts parts;
	std::vector<double> part_area;
	for (const Footprint &fp : net.footprints) if (fp.part) { Pt c; for (const Pt &q : fp.outer) { c.x += q.x / double(fp.outer.size()); c.y += q.y / double(fp.outer.size()); } parts.push_back(c); part_area.push_back(parse_length((*fp.tags)["min_height"]).value_or(0) > 0 ? 0 : std::fabs(polygon_area(fp.outer))); }
	auto middle = [](const Footprint &fp) { Pt c; for (const Pt &q : fp.outer) { c.x += q.x / double(fp.outer.size()); c.y += q.y / double(fp.outer.size()); } return c; };
	std::vector<const Footprint *> shrines;     // churches whose parts are on the map
	if (g.o.churches && g.o.joined_buildings) for (const Footprint &fp : net.footprints) if (!fp.part && is_church(*fp.tags)) shrines.push_back(&fp);
	std::deque<HolyPart> holy;
	std::vector<House> houses;
	std::vector<const Footprint *> shells;
	for (const Footprint &fp : net.footprints) {
		bool replaced = false;
		Pts mapped;
		double covered = 0;
		// Some are outline and lowest part in one: those stay, or the upper parts hang in the air.
		const Str also = (*fp.tags)["building:part"];
		if (!fp.part && (!also || also == "no")) for (size_t i = 0; i < parts.size(); i++) if (inside_ring(parts[i], fp.outer)) { replaced = true; mapped.push_back(parts[i]); covered += part_area[i]; }
		// Often only the towers of a church are mapped: the rest of it is there all the same.
		if (replaced && covered < 0.6 * std::fabs(polygon_area(fp.outer)) && g.o.churches && g.o.joined_buildings && is_church(*fp.tags)) replaced = false;
		if (g.o.works && work_kind(*fp.tags)) replaced = true;      // works.cpp and airport.cpp put it up
		if (g.o.sites && is_shell(*fp.tags)) { if (!replaced) shells.push_back(&fp); replaced = true; }
		if (CarPark c; g.o.sites && !replaced && plan_car_park(g, fp, ground_at, c)) {
			emit_car_park(g, fp, c); replaced = true;
			if (g.stairs) g.stairs->solids.push_back({ fp.outer, c.H, &fp });
		}
		if (double x, y, L, W; g.o.sites && !replaced) if (V2 u; is_wash(fp, x, y, u, L, W)) { emit_wash(g, x, y, ground_at(x, y), u, L, W); replaced = true; }
		if (!replaced && g.o.churches && g.o.joined_buildings && !fp.part && is_church(*fp.tags)) {
			std::vector<HolyPart *> made;
			if (plan_church(g, fp, mapped, holy, made)) { for (const HolyPart *p : made) houses.push_back(shape_house(g, p->fp, ground_at, &p->look)); }
			else { Holy h = church_style(g, fp); h.role = Nave; h.of = &fp; h.mapped = h.portal = true; houses.push_back(shape_house(g, fp, ground_at, &h)); }
			replaced = true;
		}
		if (!replaced && fp.part && !shrines.empty()) {
			const Pt c = middle(fp);
			for (const Footprint *w : shrines) if (inside_ring(c, w->outer)) {
				auto num = [](const Footprint &q, const char *k) { return parse_length((*q.tags)[k]).value_or(0); };
				bool topped = false, under = false;
				const double H = num(fp, "height"), area = std::fabs(polygon_area(fp.outer));
				for (const Footprint &q : net.footprints) if (q.part && &q != &fp) {
					if (num(q, "min_height") > 0 && std::fabs(num(q, "min_height") - H) < 1.5 && inside_ring(middle(q), fp.outer)) topped = true;
					if (num(q, "height") > H + 0.5 && std::fabs(polygon_area(q.outer)) < area && inside_ring(middle(q), fp.outer)) under = true;
				}
				const Holy h = part_of_church(g, *w, fp, under, topped);
				houses.push_back(shape_house(g, fp, ground_at, &h)); replaced = true;
				break;
			}
		}
		if (!replaced) houses.push_back(shape_house(g, fp, ground_at));
		if (stopped()) return;
	}
	std::vector<Covered> covered;
	if (g.o.building_tags) {
		std::unordered_map<const Footprint *, const Tags *> whole;
		Buckets<const Footprint *> outlines(25);
		for (const Footprint &fp : net.footprints) if (!fp.part) outlines.add(bounds(fp.outer), &fp);
		for (House &H : houses) if (H.fp->part) { const Pt c = middle(*H.fp); for (const Footprint *w : outlines.at(c.x, c.y)) if (inside_ring(c, w->outer)) { H.whole = w->tags; H.whole_id = w->osm.id; break; } }
		find_covered(g, covered);
	}
	if (g.o.joined_buildings) lay_masonry(g, houses);
	for (const House &H : houses) { emit_one(g, H, ground_at, covered); if (stopped()) return; }
	if (g.o.building_tags) {
		std::vector<const Pts *> rings;
		for (const House &H : houses) if (H.ok && !H.spec.canopy && !H.column && !(H.spec.minH > 0) && !H.holy.role) { rings.push_back(&H.outer); for (const Pts &h : H.holes) rings.push_back(&h); }
		find_doors(g, rings, ground_at);
	}
	if (!g.o.sites) return;
	StairPlaces *S = g.stairs.get();
	if (S) {
		g.shells = plan_shells(g, [&](const Pt &p) { return S->in_other(p, nullptr) || S->near_road(p, true); });
		for (const Footprint &fp : g.shells) { S->footprints.add(bounds(fp.outer), &fp); g.work_footprints.push_back(fp.outer); shells.push_back(&fp); }
	}
	for (const Footprint *fp : shells) {
		if (fp->outer.size() < 3 || std::fabs(polygon_area(fp->outer)) < 20) continue;
		int f;
		const double top = emit_shell(g, *fp, ground_at, f);
		if (!S) continue;
		Pts outer = fp->outer;
		if (!(polygon_area(outer) >= 0)) std::reverse(outer.begin(), outer.end());
		S->solids.push_back({ outer, top, fp });
		if (fp->holes.empty()) S->cand.push_back({ outer, top, 0, fp, f, {}, true });
	}
}

std::vector<Block> blocks_of(const Gen &g) {
	std::vector<Block> l;
	if (g.stairs) for (const StairPlaces::Solid &s : g.stairs->solids) l.push_back({ &s.outer, s.top, s.fp, s.raised });
	return l;
}
bool stairs_at(const Gen &g, const Pt &p) { return g.stairs && g.stairs->near_stairs(p); }
// Billboards on the walls and the edges of flat roofs that look at a street, where no stairs are.
void emit_billboards(Gen &g, const HeightFn &ground_at) {
	StairPlaces *S = g.stairs.get();
	if (!S) return;
	for (const FlatRoof &r : S->roofs) {
		const Footprint &fp = *r.fp;
		const double id = double(fp.osm.id);
		const Str use(fp.landuse), type((*fp.tags)["building"]);
		const bool trade = use.in({ "commercial", "retail", "industrial" }) || type.in({ "commercial", "retail", "office", "industrial", "warehouse", "supermarket", "hotel" });
		if (type.in({ "church", "cathedral", "chapel", "mosque", "school", "kindergarten", "hospital", "garage", "garages" }) || (g.o.building_tags && listed(*fp.tags))) continue;
		const bool wall = hash(id * 17 + 3) < (trade ? 0.34 : 0.08), roof = hash(id * 29 + 7) < (trade ? 0.22 : 0.03);
		if (!wall && !roof) continue;
		Pts ring = r.outer;
		if (!(polygon_area(ring) >= 0)) std::reverse(ring.begin(), ring.end());
		int best = -1;
		double score = 0;
		bool climbed = r.links > 0;
		for (size_t i = 0; i < ring.size(); i++) {
			const Pt &a = ring[i], &b = ring[(i + 1) % ring.size()];
			const double L = jhypot(b.x - a.x, b.y - a.y);
			if (L < 0.5) continue;
			const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L }, n{ t.y, -t.x };
			bool clear = true;
			for (double s = 0.5; s < L; s += 1) {
				const Pt q = pt(a.x + t.x * s, a.y + t.y * s);
				if (S->near_stairs(q) || S->near_stairs(pt(q.x + n.x * 1.4, q.y + n.y * 1.4))) climbed = true;
				if (clear && S->in_other(pt(q.x + n.x * 1.5, q.y + n.y * 1.5), &fp)) clear = false;
			}
			const Pt m = pt((a.x + b.x) / 2, (a.y + b.y) / 2);
			V2 w;
			if (!clear || L < 6 || !g.road_near(m.x, m.y, w)) continue;
			const double d = jhypot(w.x - m.x, w.y - m.y), v = ((w.x - m.x) * n.x + (w.y - m.y) * n.y) / (d + 1e-6) * jmin(L, 14) / (6 + d);
			if (d < 28 && v > score) { score = v; best = int(i); }
		}
		if (best < 0 || climbed) continue;
		const Pt &a = ring[best], &b = ring[(best + 1) % ring.size()];
		const double L = jhypot(b.x - a.x, b.y - a.y), s = L * (0.42 + 0.16 * hash(id + 5));
		const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L }, n{ t.y, -t.x };
		const Pt m = pt(a.x + t.x * s, a.y + t.y * s);
		const double g0 = ground_at(m.x + n.x * 0.5, m.y + n.y * 0.5), W = jmin(6.4, L * 0.62);
		if (wall && r.top - g0 > 4.6 + W / 2 + 0.4) billboard(g, m.x, m.y, n, W, g0 + 4.4, g.feat("billboard", "", fp.osm));
		else if (roof && r.top - g0 > 5 && r.top - g0 < 32) {
			const Pt q = pt(m.x - n.x * 1.1, m.y - n.y * 1.1);
			bool fits = true;
			for (double k = -0.5; k <= 0.5; k += 0.125) for (double back : { 0.0, 1.2 }) {
				const Pt c = pt(q.x + t.x * W * k - n.x * back, q.y + t.y * W * k - n.y * back);
				if (!inside_ring(c, r.outer)) fits = false;
				for (const Rings::value_type &h : r.holes) if (inside_ring(c, h)) fits = false;
				for (const Spot &u : r.units) if (jhypot(u.x - c.x, u.y - c.y) < u.r + 0.3) fits = false;
			}
			if (!fits) continue;
			const int f = g.feat("billboard", "", fp.osm);
			billboard(g, q.x, q.y, n, W, r.top + 1.1, f);
			MeshBuf &steel = g.ms.get("signage", "pole_metal");
			for (double k : { -0.42, 0.0, 0.42 }) {
				const Pt c = pt(q.x + t.x * W * k, q.y + t.y * W * k);
				steel.box(corners(c.x, c.y, t, 0.1, 0.1), r.top, r.top + 1.0, f);
				// The strut behind it.
				const Pt p0 = pt(c.x - n.x * 1.1 - t.x * 0.05, c.y - n.y * 1.1 - t.y * 0.05, r.top), p1 = pt(p0.x + t.x * 0.1, p0.y + t.y * 0.1, r.top), p2 = pt(c.x + t.x * 0.05, c.y + t.y * 0.05, r.top + 1 + W * 0.35), p3 = pt(p2.x - t.x * 0.1, p2.y - t.y * 0.1, p2.h);
				steel.face({ p0, p1, p2, p3 }, pt(-n.x, -n.y, 1), f); steel.face({ p0, p1, p2, p3 }, pt(n.x, n.y, -1), f);
			}
		}
	}
}

namespace {
LiftAsk lift_ask(StairPlaces *S, const Gen &g, const FlatRoof &r, const HeightFn &ground_at) {
	LiftAsk a;
	a.ground = ground_at; a.road_near = g.road_near;
	a.free = [S, &g, fp = r.fp](const Pt &p, bool walk) {
		for (const ShopSign &q : g.out.shops) if (std::fabs(q.x - p.x) < 4.5 && std::fabs(q.y - p.y) < 4.5) return false;       // not before a shop's door
		return std::fabs(p.x) < S->half - 3 && std::fabs(p.y) < S->half - 3 && !S->in_other(p, fp) && !S->near_road(p, !walk) && !S->near_stairs(p);
	};
	a.mark = [S](const Pt &p) { S->mark(p); };
	return a;
}
} // namespace
// Lifts and hanging platforms on what is tall. Where stairs lead up already, a lift only pays from ten storeys on.
void emit_lifts(Gen &g, const HeightFn &ground_at) {
	StairPlaces *S = g.stairs.get();
	if (!S) return;
	for (const FlatRoof &r : S->roofs) if (r.links) S->reached.insert(r.fp);
	for (const FlatRoof &r : S->tall) {
		if (stopped()) return;
		const double id = double(r.fp->osm.id), up = r.top - ground_at(r.outer[0].x, r.outer[0].y);
		const bool lift = up >= 30 || (!S->reached.count(r.fp) && hash(id * 19 + 5) < (up >= 20 ? 0.9 : 0.35));
		if (lift && plan_lift(g, r, lift_ask(S, g, r, ground_at), false)) S->reached.insert(r.fp);
		if (up >= 14 && hash(id * 23 + 11) < (up >= 24 ? 0.5 : 0.16)) plan_cradle(g, r, lift_ask(S, g, r, ground_at));
	}
}
void emit_roof_stairs(Gen &g, const HeightFn &ground_at, const HeightFn &foot_at) {
	StairPlaces *S = g.stairs.get();
	if (!S) return;
	for (const Gen::OpenWall &o : g.open_walls) {      // nor in front of arches and gateways
		const double L = dist(o.a, o.b);
		if (L > 0.1) for (double u = 0; u <= L + 1; u += 1.5) for (double d : { -1.2, 1.2 }) S->mark(pt(o.a.x + (o.b.x - o.a.x) * jmin(u / L, 1) + (o.b.y - o.a.y) / L * d, o.a.y + (o.b.y - o.a.y) * jmin(u / L, 1) - (o.b.x - o.a.x) / L * d));
	}
	for (const auto &c : S->cand) {
		StairAsk ask;
		ask.ground = ground_at; ask.foot = foot_at; ask.road_near = g.road_near; ask.more = g.o.more_stairs;
		ask.in_own = [&](const Pt &p) { return inside_ring(p, c.outer); };
		ask.roof_free = [&](const Pt &p) { for (const Spot &u : c.units) if (jhypot(u.x - p.x, u.y - p.y) < u.r + 0.9) return false; return true; };
		ask.free = [&](const Pt &p) { return std::fabs(p.x) < S->half - 3 && std::fabs(p.y) < S->half - 3 && !S->in_other(p, c.fp) && !S->near_road(p, false) && !S->near_stairs(p); };
		StairPlan plan;
		// Away from the street where possible; else on any side, but off the sidewalks.
		if (!plan_stairs(c.outer, c.top, c.parapet, ask, plan)) {
			const auto free = ask.free;
			ask.any_side = true;
			ask.free = [&](const Pt &p) { return free(p) && !S->near_road(p, true); };
			if (!plan_stairs(c.outer, c.top, c.parapet, ask, plan)) continue;
		}
		emit_stairs(g.ms.get("stairs", "stair_steel"), plan, foot_at, c.f);
		// Shells always have a scaffold, one house in twelve is being painted.
		const bool scaffold = g.o.sites && (c.scaffold || (c.top - plan.base < 22 && hash(double(c.fp->osm.id) * 17 + 3) < 0.085));
		if (scaffold) dress_scaffold(g, plan, foot_at, c.f);
		const Pts path = stair_path(plan);
		for (size_t i = 0; i + 1 < path.size(); i++) for (double t = 0; t <= 1; t += 0.25) S->mark(pt(path[i].x + (path[i + 1].x - path[i].x) * t, path[i].y + (path[i + 1].y - path[i].y) * t));
		g.out.stairs.push_back({ scaffold ? "scaffold" : "", path, c.top });
		// Their outlines keep trees, props and parked cars away.
		for (const Flight &F : plan.flights) {
			const Pt &a = F.from, &b = F.to;
			const double nx = F.nrm.x * 0.85, ny = F.nrm.y * 0.85;
			g.stair_footprints.push_back({ pt(a.x + nx, a.y + ny), pt(b.x + nx, b.y + ny), pt(b.x - nx, b.y - ny), pt(a.x - nx, a.y - ny) });
		}
		for (const Landing &l : plan.landings) g.stair_footprints.push_back(landing_poly(l));
		S->reached.insert(c.fp);
		if (c.scaffold && g.o.lifts && c.top - plan.base > 8) {      // before the scaffold takes all the walls
			FlatRoof r;
			r.outer = c.outer; r.top = c.top; r.parapet = c.parapet; r.fp = c.fp; r.f = c.f; r.units = c.units;
			plan_lift(g, r, lift_ask(S, g, r, ground_at), true);
		}
		if (c.scaffold) wrap_scaffold(g, c.outer, c.top, foot_at, c.f, double(c.fp->osm.id), [&](const Pt &p) { return std::fabs(p.x) < S->half - 3 && std::fabs(p.y) < S->half - 3 && !S->in_other(p, c.fp) && !S->near_road(p, true) && !S->near_stairs(p); });
	}
	if (S->roofs.empty()) return;
	Buckets<const StairPlaces::Solid *> solids(20);
	for (const auto &b : S->solids) solids.add(bounds(b.outer), &b);
	LinkAsk ask;
	ask.ground = ground_at;
	ask.near_stairs = [S](const Pt &p) { return S->near_stairs(p); };
	ask.mark = [S](const Pt &p) { S->mark(p); };
	ask.solid_at = [&](const Pt &p, double h, const Footprint *a, const Footprint *b) {
		for (const auto *s : solids.at(p.x, p.y)) if (s->top > h - 3 && s->fp != a && s->fp != b && inside_ring(p, s->outer)) return true;
		return false;
	};
	const std::vector<StairPlan> plans = plan_roof_links(S->roofs, ask);
	MeshBuf &buf = g.ms.get("stairs", "stair_steel");
	for (const StairPlan &l : plans) {
		emit_stairs(buf, l, [&](double, double) { return l.base; }, S->roofs[l.lo].f);
		g.out.roof_links.push_back({ l.bridge ? "bridge" : "steps", stair_path(l) });
	}
}

// ---------- shop signs ----------
namespace {
using Word = std::pair<const char *, const char *>;
const Word AMENITY[] = { { "restaurant", "FOOD" }, { "fast_food", "FOOD" }, { "cafe", "CAFE" }, { "bar", "BAR" }, { "pub", "PUB" }, { "nightclub", "CLUB" }, { "cinema", "CINEMA" }, { "pharmacy", "+" }, { "bank", "BANK" },
	{ "fuel", "GAS" }, { "casino", "CASINO" }, { "ice_cream", "ICE" }, { "bureau_de_change", "EXCHANGE" }, { "theatre", "THEATRE" } };
const Word CUISINE[] = { { "pizza", "PIZZA" }, { "burger", "BURGER" }, { "sushi", "SUSHI" }, { "kebab", "KEBAB" }, { "chinese", "NOODLES" }, { "noodle", "NOODLES" }, { "chicken", "CHICKEN" } };
const Word SHOP[] = { { "supermarket", "MARKET" }, { "convenience", "24/7" }, { "bakery", "BAKERY" }, { "butcher", "MEAT" }, { "hairdresser", "HAIR" }, { "beauty", "BEAUTY" }, { "clothes", "FASHION" }, { "shoes", "SHOES" },
	{ "car_repair", "GARAGE" }, { "car", "CARS" }, { "electronics", "ELECTRO" }, { "mobile_phone", "PHONES" }, { "alcohol", "LIQUOR" }, { "tattoo", "TATTOO" }, { "optician", "OPTIC" }, { "florist", "FLOWERS" },
	{ "books", "BOOKS" }, { "jewelry", "GOLD" }, { "kiosk", "KIOSK" }, { "laundry", "LAUNDRY" }, { "pawnbroker", "PAWN" } };
const Word TOURISM[] = { { "hotel", "HOTEL" }, { "motel", "MOTEL" }, { "hostel", "HOSTEL" }, { "guest_house", "ROOMS" } };
template <size_t N>
const char *word(const Word (&list)[N], std::string_view k) { for (const Word &w : list) if (k == w.first) return w.second; return nullptr; }
const char *sign_word(const Tags &t) {
	const Str am = t["amenity"], shop = t["shop"];
	if (am == "restaurant" || am == "fast_food") for (auto c : split(t["cuisine"], ';')) if (const char *w = word(CUISINE, trim(c))) return w;
	if (const char *w = word(AMENITY, am)) return w;
	if (const char *w = word(TOURISM, t["tourism"])) return w;
	if (t["leisure"] == "fitness_centre") return "GYM";
	if (shop && shop != "no" && shop != "vacant") { const char *w = word(SHOP, shop); return w ? w : "SHOP"; }
	return nullptr;
}
} // namespace

std::string neon_key(const std::string &w, int colour) {
	std::string s = "neon_";
	const char *hex = "0123456789abcdef";
	for (unsigned char c : w) if ((c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z')) s += char(c); else { s += '~'; s += hex[c >> 4]; s += hex[c & 15]; }
	return s + "_" + std::to_string(colour);
}
void emit_neon(Gen &g, const HeightFn &ground_at, std::vector<double> &out) {
	const Net &net = g.net;
	struct Poi { Pt p; const char *word; const Footprint *fp; OsmRef osm; };
	std::vector<Poi> pois;
	for (auto &[id, n] : net.osm->nodes) if (const char *w = n.tags.v.empty() ? nullptr : sign_word(n.tags)) { const V2 p = net.proj.forward(n.lat, n.lon); pois.push_back({ pt(p.x, p.y), w, nullptr, { 'n', id, &n.tags } }); }
	for (const Footprint &fp : net.footprints) if (const char *w = sign_word(*fp.tags)) {
		Pt c;
		for (const Pt &q : fp.outer) { c.x += q.x / double(fp.outer.size()); c.y += q.y / double(fp.outer.size()); }
		pois.push_back({ c, w, &fp, { fp.osm.type, fp.osm.id, fp.tags } });
	}
	if (pois.empty()) return;
	Buckets<const Footprint *> grid(30);
	// A sign needs a wall: not the pillars of a roof, nor an outline that its parts replace.
	auto bare = [&](const Footprint *fp) { return g.o.adverts && !g.walled.count(fp); };
	for (const Footprint &fp : net.footprints) if (!bare(&fp)) grid.add(bounds(fp.outer), &fp);
	std::unordered_map<std::string, int> used;
	auto walled_in = [&](const Pt &p, const Footprint *own) { for (const Footprint *f : grid.at(p.x, p.y)) if (f != own && inside_ring(p, f->outer)) return true; return false; };
	for (const Poi &poi : pois) {
		const Footprint *fp = poi.fp;
		if (!fp || bare(fp)) {
			fp = nullptr;
			double bd = 12, edge = INF;
			for (int di = -1; di <= 1; di++) for (int dj = -1; dj <= 1; dj++) for (const Footprint *f : grid.at(poi.p.x, poi.p.y, di, dj)) {
				const bool inside = point_in_ring(poi.p, f->outer);
				for (size_t i = 0; i < f->outer.size(); i++) {
					const Near c = closest_on_segment(poi.p, f->outer[i], f->outer[(i + 1) % f->outer.size()]);
					const double de = jhypot(c.x - poi.p.x, c.y - poi.p.y), d = inside ? 0 : de;
					if (d < bd || (d == bd && de < edge)) { bd = d; fp = f; edge = de; }
				}
			}
			if (!fp) continue;
		}
		Pts ring = fp->outer;
		if (!(polygon_area(ring) >= 0)) std::reverse(ring.begin(), ring.end());
		// The wall closest to the shop node, or to the street for shops mapped on the building.
		Pt target = poi.p;
		V2 r;
		if (poi.fp && !bare(poi.fp) && g.road_near(poi.p.x, poi.p.y, r)) target = pt(r.x, r.y);
		int bi = -1;
		double L = 0, bd = 0;
		Near c{};
		for (size_t i = 0; i < ring.size(); i++) {
			const Pt &a = ring[i], &b = ring[(i + 1) % ring.size()];
			const double l = jhypot(b.x - a.x, b.y - a.y);
			if (l < 2.2) continue;
			if (g.o.joined_buildings && walled_in(pt((a.x + b.x) / 2 + (b.y - a.y) / l * 0.3, (a.y + b.y) / 2 - (b.x - a.x) / l * 0.3), fp)) continue;
			const Near q = closest_on_segment(target, a, b);
			const double d = jhypot(q.x - target.x, q.y - target.y);
			if (bi < 0 || d < bd) { bi = int(i); bd = d; L = l; c = q; }
		}
		if (bi < 0) continue;
		int &count = used[std::to_string(fp->osm.id) + ":" + std::to_string(bi)];
		const int n = count;
		if (n >= 2) continue;
		count++;
		const Pt &a = ring[bi], &b = ring[(bi + 1) % ring.size()];
		const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L }, no{ t.y, -t.x };
		const std::string w = poi.word;
		const double W = jmin(L * 0.8, 0.45 * double(w.size()) + 0.9), H = 0.75;
		double s = (c.x - a.x) * t.x + (c.y - a.y) * t.y + (n ? (n % 2 ? 1 : -1) * (W + 0.4) : 0);
		s = jmax(W / 2 + 0.2, jmin(L - W / 2 - 0.2, s));
		const Pt m = pt(a.x + t.x * s, a.y + t.y * s);
		const double g0 = ground_at(m.x, m.y), z0 = g0 + 3.1, off = 0.12;
		int64_t sum = 7;
		for (unsigned char ch : w) sum = sum * 31 + ch;
		const int colour = int(sum % 7), f = g.feat("shop_sign", "", poi.osm);
		auto P = [&](double u, double z, double d) { return pt(m.x + t.x * u + no.x * d, m.y + t.y * u + no.y * d, z); };
		MeshBuf &front = g.ms.get("signage", neon_key(w, colour));
		const Pt q[4] = { P(W / 2, z0, off), P(-W / 2, z0, off), P(-W / 2, z0 + H, off), P(W / 2, z0 + H, off) };
		int id[4];
		for (int i = 0; i < 4; i++) id[i] = front.v(q[i].x, q[i].y, q[i].h, i == 0 || i == 3, i > 1);
		auto tri = [&](int A, int B, int C) {
			const double *p = front.pos.data();
			const double ux = p[B * 3] - p[A * 3], uz = p[B * 3 + 2] - p[A * 3 + 2], uy = p[B * 3 + 1] - p[A * 3 + 1], vx = p[C * 3] - p[A * 3], vz = p[C * 3 + 2] - p[A * 3 + 2], vy = p[C * 3 + 1] - p[A * 3 + 1];
			if ((uy * vz - uz * vy) * no.x - (ux * vy - uy * vx) * no.y >= 0) front.t(A, B, C, f); else front.t(A, C, B, f);
		};
		tri(id[0], id[1], id[2]); tri(id[0], id[2], id[3]);
		MeshBuf &box = g.ms.get("signage", "sign_back");
		box.face({ P(-W / 2, z0 + H, off), P(W / 2, z0 + H, off), P(W / 2, z0 + H, 0.01), P(-W / 2, z0 + H, 0.01) }, pt(0, 0, 1), f);
		box.face({ P(-W / 2, z0, off), P(W / 2, z0, off), P(W / 2, z0, 0.01), P(-W / 2, z0, 0.01) }, pt(0, 0, -1), f);
		box.face({ P(W / 2, z0, off), P(W / 2, z0 + H, off), P(W / 2, z0 + H, 0.01), P(W / 2, z0, 0.01) }, pt(t.x, t.y, 0), f);
		box.face({ P(-W / 2, z0, off), P(-W / 2, z0 + H, off), P(-W / 2, z0 + H, 0.01), P(-W / 2, z0, 0.01) }, pt(-t.x, -t.y, 0), f);
		g.out.shops.push_back({ m.x + no.x * off, m.y + no.y * off, w, std::string(tag(poi.osm.tags, "name")), std::string(tag(poi.osm.tags, "opening_hours")), g.o.adverts ? 2 * jmin(s, L - s) - 0.3 : 0 });
		out.insert(out.end(), { m.x + no.x * 2.2, m.y + no.y * 2.2, g0, double(colour) });
	}
}

} // namespace osmcore::gen
