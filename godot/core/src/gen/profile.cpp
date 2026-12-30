// OSM tag interpretation: way classes and cross-sections (profile.js). Widths in metres;
// left and right refer to the direction of the OSM way.
#include "model.h"

namespace osmcore::gen {
namespace {
//                          lanes2/1 laneW curbR infer edges dash gap rank link noMarkings
const RoadClass ROADS[] = {
	{ "motorway", 4, 2, 3.75, 12, false, true, 6, 12, 10, false, false },
	{ "trunk", 4, 2, 3.5, 10, false, true, 6, 12, 9, false, false },
	{ "primary", 2, 2, 3.5, 8, true, true, 3, 6, 8, false, false },
	{ "secondary", 2, 1, 3.25, 7, true, true, 3, 6, 7, false, false },
	{ "tertiary", 2, 1, 3.0, 6, true, false, 3, 6, 6, false, false },
	{ "motorway_link", 2, 1, 3.75, 10, false, true, 6, 12, 5, true, false },
	{ "trunk_link", 2, 1, 3.5, 8, false, true, 3, 6, 5, true, false },
	{ "primary_link", 2, 1, 3.5, 7, false, true, 3, 6, 5, true, false },
	{ "secondary_link", 2, 1, 3.25, 6, false, false, 3, 6, 5, true, false },
	{ "tertiary_link", 2, 1, 3.0, 6, false, false, 3, 6, 5, true, false },
	{ "unclassified", 2, 1, 2.75, 5, false, false, 3, 6, 4, false, true },
	{ "residential", 2, 1, 2.75, 5, true, false, 3, 6, 4, false, true },
	{ "living_street", 1, 1, 4.5, 3, false, false, 3, 6, 3, false, true },
	{ "road", 2, 1, 2.75, 4, false, false, 3, 6, 3, false, true },
	{ "busway", 2, 1, 3.25, 5, false, false, 3, 6, 3, false, true },
	{ "service", 1, 1, 3.5, 3, false, false, 3, 6, 2, false, true },
	{ "track", 1, 1, 2.75, 2, false, false, 3, 6, 1, false, true },
};
struct PathClass { const char *name; double width, raise; const char *material; };
const PathClass PATHS[] = {
	{ "footway", 2.0, 0.03, "path_paved" }, { "pedestrian", 5.0, 0.03, "path_paved" }, { "path", 1.5, 0.03, "path_unpaved" },
	{ "cycleway", 2.0, 0.03, "cycleway" }, { "bridleway", 2.0, 0.03, "path_unpaved" }, { "steps", 1.8, 0.03, "steps" },
};
struct RailClass { const char *name; int gauge; bool bed; };
const RailClass RAILS[] = {
	{ "rail", 1435, true }, { "light_rail", 1435, true }, { "subway", 1435, true }, { "narrow_gauge", 1000, true }, { "preserved", 1435, true }, { "funicular", 1000, true }, { "tram", 1435, true }, { "monorail", 700, false },
};
template <class T, size_t N> const T *by_name(const T (&list)[N], std::string_view n) { for (const T &c : list) if (n == c.name) return &c; return nullptr; }

bool unpaved(Str s) { return s.in({ "unpaved", "gravel", "fine_gravel", "dirt", "earth", "ground", "grass", "mud", "sand", "compacted", "pebblestone", "woodchips", "rock" }); }
bool sett(Str s) { return s.in({ "sett", "cobblestone", "unhewn_cobblestone", "paving_stones", "bricks", "grass_paver" }); }
bool paved(Str s) { return s.in({ "paved", "asphalt", "concrete", "concrete:plates", "concrete:lanes", "paving_stones", "sett", "cobblestone", "bricks", "metal", "wood" }); }

int int_tag(Str v) {                            // 0 = none
	if (!v.has()) return 0;
	const double n = parse_int(split(v, ';')[0]);
	return n > 0 && n < 20 ? int(n) : 0;
}
int layer_of(const Tags &t) { const double l = parse_int(t["layer"]); return std::isnan(l) ? 0 : int(l); }
std::string material_of(const Tags &t, const std::string &fallback) {
	const Str s = t["surface"];
	const bool road = fallback.compare(0, 4, "road") == 0;
	if (!s) return fallback;
	if (unpaved(s)) return road ? "road_unpaved" : "path_unpaved";
	if (sett(s)) return road ? "road_sett" : "path_paved";
	if (paved(s) && fallback == "path_unpaved") return "path_paved";
	return fallback;
}
double park_width(std::string_view o) { return o == "parallel" ? 2.0 : o == "diagonal" ? 4.5 : o == "perpendicular" ? 5.0 : 0; }

// kind of a cycleway value: 0 tag absent, 1 lane, 2 track, 3 anything else
int cycle_kind(Str v) { return !v.has() ? 0 : v.in({ "lane", "opposite_lane" }) ? 1 : v.in({ "track", "opposite_track" }) ? 2 : 3; }
void cycle_sides(const Tags &t, bool oneway, bool reverse, Cyc &left, Cyc &right) {
	int side[2] = { 3, 3 };
	const int base = cycle_kind(t["cycleway"]);
	if (base == 1 || base == 2) {
		if (t["cycleway"].starts("opposite")) side[reverse ? 1 : 0] = base;
		else if (oneway) side[reverse ? 0 : 1] = base;
		else side[0] = side[1] = base;
	}
	if (const int both = cycle_kind(t["cycleway:both"])) side[0] = side[1] = both;
	for (int s = 0; s < 2; s++) {
		const std::string k = s ? "cycleway:right" : "cycleway:left";
		if (const int v = cycle_kind(t[k])) side[s] = v;
	}
	for (int s = 0; s < 2; s++) {
		Cyc &c = s ? right : left;
		if (side[s] == 3) continue;
		const std::string k = s ? "cycleway:right" : "cycleway:left";
		c.on = true; c.lane = side[s] == 1; c.width = c.lane ? 1.5 : 1.6;
		for (Str v : { t[k + ":width"], t["cycleway:both:width"], t["cycleway:width"] }) if (auto w = parse_length(v)) { c.width = *w; break; }
		const Str ln = t[k + ":lane"].or_(t["cycleway:both:lane"]).or_(t["cycleway:lane"]);
		c.advisory = ln == "advisory" || ln == "pictogram";
	}
}
void bus_lanes(const Tags &t, bool oneway, bool reverse, int lf, int lb, BusDir &fwd, BusDir &bwd) {
	auto designated = [](Str v, int n, BusDir &d) {
		if (!v) return;
		const auto parts = split(v, '|');
		if (int(parts.size()) != n) return;
		for (int i = 0; i < n; i++) if (parts[size_t(i)].find("designated") != std::string_view::npos) d.idx.push_back(i);
	};
	const Str own = oneway ? t["bus:lanes"].or_(t["psv:lanes"]) : Str();
	designated(t["bus:lanes:forward"].or_(t["psv:lanes:forward"]).or_(reverse ? Str() : own), lf, fwd);
	designated(t["bus:lanes:backward"].or_(t["psv:lanes:backward"]).or_(reverse ? own : Str()), lb, bwd);
	const int all = std::max(int_tag(t["lanes:bus"]), int_tag(t["lanes:psv"]));
	fwd.outer = std::max({ int_tag(t["lanes:bus:forward"]), int_tag(t["lanes:psv:forward"]), !reverse && oneway ? all : 0 });
	bwd.outer = std::max({ int_tag(t["lanes:bus:backward"]), int_tag(t["lanes:psv:backward"]), reverse && oneway ? all : 0 });
	auto lane = [](Str v) { return v.in({ "lane", "opposite_lane" }); };
	auto one = [](BusDir &d) { if (!d.outer) d.outer = 1; };
	if (lane(t["busway"])) { if (!oneway) { one(fwd); one(bwd); } else one(reverse ? bwd : fwd); }
	if (lane(t["busway:both"])) { one(fwd); one(bwd); }
	if (lane(t["busway:right"])) one(reverse ? bwd : fwd);
	if (lane(t["busway:left"])) one(reverse ? fwd : bwd);
	for (auto [d, n] : { std::pair<BusDir *, int>(&fwd, lf), std::pair<BusDir *, int>(&bwd, lb) }) { d->outer = std::min(d->outer, std::max(0, n - 1)); if (int(d->idx.size()) >= n) d->idx.clear(); }
}
// Parking on one side, from parking:* or the older parking:lane:*.
Park parking_side(const Tags &t, const std::string &side) {
	Park p;
	auto k = [&](const std::string &x) { return t["parking:" + side + x].or_(t["parking:both" + x]); };
	if (const Str v = k("")) {
		if (!v.in({ "lane", "street_side", "half_on_kerb", "shoulder" })) return p;
		const Str o = k(":orientation");
		p.on = true;
		p.orientation = park_width(o) > 0 ? std::string(o) : "parallel";
		p.width = parse_length(k(":width")).value_or(park_width(p.orientation));
		if (v == "half_on_kerb") p.width /= 2;
		p.marked = k(":markings") == "yes";
		p.on_street = v != "street_side";
		return p;
	}
	auto kl = [&](const std::string &x) { return t["parking:lane:" + side + x].or_(t["parking:lane:both" + x]); };
	const Str o = kl("");
	if (!o || !(park_width(o) > 0 || o == "marked")) return p;
	p.orientation = o == "marked" ? "parallel" : std::string(o);
	const Str pos = kl(":" + p.orientation).or_(Str("on_street"));
	if (pos.in({ "on_kerb", "painted_area_only", "shoulder" })) return p;
	p.on = true;
	p.width = park_width(p.orientation);
	if (pos == "half_on_kerb") p.width /= 2;
	p.marked = o == "marked" || p.orientation != "parallel";
	p.on_street = pos != "street_side" && pos != "lay_by";
	return p;
}
std::string urban_hint(const Tags &t) {
	for (const char *k : { "zone:traffic", "zone:maxspeed", "source:maxspeed", "maxspeed:type" }) {
		const Str v = t[k];
		if (!v) continue;
		if (icontains(v, "urban") || icontains(v, "living_street") || icontains(v, "zone")) return "urban";
		if (icontains(v, "rural") || icontains(v, "motorway") || icontains(v, "trunk")) return "rural";
	}
	std::string_view s = t["maxspeed"];
	size_t i = 0;
	while (i < s.size() && s[i] >= '0' && s[i] <= '9') i++;
	if (i) {
		size_t j = i;
		while (j < s.size() && s[j] == ' ') j++;
		const bool mph = s.substr(j) == "mph";
		if (mph || j == s.size()) {
			const double kmh = js_number(s.substr(0, i)) * (mph ? 1.609 : 1);
			if (kmh >= 70) return "rural";
			if (kmh <= 50) return "urban";
		}
	}
	return "";
}
// "" = not tagged
std::string walk_value(Str v) { return !v.has() ? "" : v.in({ "no", "none", "false" }) ? "no" : v == "separate" ? "separate" : "yes"; }
} // namespace

const RoadClass *road_class(std::string_view cls) { return by_name(ROADS, cls); }
bool left_hand_country(std::string_view cc) {
	static const std::string all = " ag ai au bb bd bm bn bs bt bw cy dm fj fk gb gd gg gy hk id ie im in je jm jp ke ki kn ky lc lk ls mo ms mt mu mv mw my mz na np nr nz pg pk pn sb sc sg sh sr sz tc th tl to tt tv tz ug vc vg vi ws za zm zw ";
	return cc.size() == 2 && all.find(" " + std::string(cc) + " ") != std::string::npos;
}

// "3.5", "3,5 m", "12 ft", "5'6\"", "250 cm"
std::optional<double> parse_length(Str v) {
	if (!v.has()) return {};
	std::string s = lower(trim(v));
	const size_t c = s.find(',');
	if (c != s.npos) s[c] = '.';
	size_t i = 0;
	auto number = [&](double &out) {
		const size_t i0 = i;
		while (i < s.size() && s[i] >= '0' && s[i] <= '9') i++;
		if (i == i0) return false;
		if (i + 1 < s.size() && s[i] == '.' && s[i + 1] >= '0' && s[i + 1] <= '9') { i++; while (i < s.size() && s[i] >= '0' && s[i] <= '9') i++; }
		out = js_number(std::string_view(s).substr(i0, i - i0));
		return true;
	};
	auto ws = [&] { while (i < s.size() && (s[i] == ' ' || s[i] == '\t')) i++; };
	double a = 0, b = 0;
	if (!number(a)) return {};
	ws();
	const std::string_view unit = std::string_view(s).substr(i);
	if (unit.empty() || unit == "m" || unit == "meter" || unit == "meters" || unit == "metre" || unit == "metres") return a;
	if (unit == "cm") return a / 100;
	for (std::string_view u : { "ft", "feet", "'" }) {
		if (unit.substr(0, u.size()) != u) continue;
		i += u.size(); ws();
		if (i == s.size()) return a * 0.3048;
		if (!number(b)) return {};
		ws();
		const std::string_view r = std::string_view(s).substr(i);
		if (r == "\"" || r == "in") return a * 0.3048 + b * 0.0254;
		return {};
	}
	return {};
}
bool is_bridge(const Tags &t) { return t["bridge"] && t["bridge"] != "no"; }
bool is_tunnel(const Tags &t) { return t["tunnel"] && t["tunnel"] != "no" && t["tunnel"] != "building_passage"; }

std::string crossing_style(const Tags &t) {
	if (const Str mk = t["crossing:markings"]) {
		if (mk == "no") return "none";
		if (mk.contains("zebra") || mk.contains("yes") || mk.contains("ladder")) return "zebra";
		if (mk.contains("lines") || mk.contains("dashes") || mk.contains("dots")) return "lines";
	}
	const Str c = t["crossing"];
	if (t["crossing_ref"] == "zebra" || c.in({ "zebra", "marked", "uncontrolled" })) return "zebra";
	if (c == "traffic_signals") return "lines";
	if (c.in({ "unmarked", "no", "informal" })) return "none";
	return "zebra";
}
WayKind area_kind(const Tags &t) {
	if (const Str ah = t["area:highway"]) {
		if (ah == "traffic_island") return { WayKind::Area, "traffic_island", "sidewalk", "", true };
		if (ah.in({ "pedestrian", "footway", "path", "steps", "platform", "living_street" })) return { WayKind::Area, std::string(ah), "path_paved", "", false };
		if (ah == "cycleway") return { WayKind::Area, std::string(ah), "cycleway", "", false };
		return {};
	}
	const Str hw = t["highway"];
	if (hw.in({ "pedestrian", "footway", "path", "living_street" })) return { WayKind::Area, std::string(hw), "path_paved", "", false };
	if (hw == "service") return { WayKind::Area, std::string(hw), "road", "", false };
	return {};
}
WayKind classify_way(const Way &w) {
	const Tags &t = w.tags;
	const Str hw = t["highway"];
	const bool closed = w.nodes.size() > 3 && w.nodes.front() == w.nodes.back();
	if (t["area:highway"]) return closed ? area_kind(t) : WayKind();
	if (!hw) {
		if (by_name(RAILS, t["railway"]) && t["area"] != "yes") return { WayKind::Rail, std::string(t["railway"]), "", "", false };
		return {};
	}
	if (closed && t["area"] == "yes") return area_kind(t);
	if (road_class(hw)) return { WayKind::Road, std::string(hw), "", "", false };
	if (by_name(PATHS, hw)) {
		const bool x = t["footway"] == "crossing" || t["cycleway"] == "crossing" || t["path"] == "crossing" || (hw != "pedestrian" && t["crossing"] && t["crossing"] != "no" && !t["footway"]);
		if (x) return { WayKind::Crossing, std::string(hw), "", crossing_style(t), false };
		return { WayKind::Path, std::string(hw), "", "", false };
	}
	return {};
}
std::vector<std::string_view> turn_lanes(const Tags &t, bool forward, int lanes) {
	const Str ow = t["oneway"];
	Str v = forward ? t["turn:lanes:forward"] : t["turn:lanes:backward"];
	if (!v && t["turn:lanes"] && (forward ? ow.in({ "yes", "1", "true" }) || t["junction"] == "roundabout" : ow == "-1")) v = t["turn:lanes"];
	if (!v) return {};
	auto parts = split(v, '|');
	for (auto &p : parts) p = trim(p);
	return int(parts.size()) == lanes ? parts : std::vector<std::string_view>();
}

Profile road_profile(const Way &way, const std::string &cls, const Options &o) {
	const Tags &t = way.tags;
	const RoadClass &c = *road_class(cls);
	const Str ow = t["oneway"];
	Profile p;
	p.cls = cls;
	p.oneway = ow.in({ "yes", "true", "1", "-1" }) || t["junction"].in({ "roundabout", "circular" }) || (cls == "motorway" && ow != "no");
	const bool reverse = ow == "-1";
	int lanes = int_tag(t["lanes"]), lf = int_tag(t["lanes:forward"]), lb = int_tag(t["lanes:backward"]);
	p.lanes_tagged = lanes > 0;
	if (!lanes) lanes = p.oneway ? c.lanes1 : lf && lb ? lf + lb : c.lanes2;
	auto width = parse_length(t["width"]);
	if (!width) width = parse_length(t["width:carriageway"]);
	const auto tagged_width = width;
	if (!width) width = parse_length(t["est_width"]);
	if (width && (*width < 2 || *width > 50)) width.reset();
	if (o.parking) { p.parkL = parking_side(t, "left"); p.parkR = parking_side(t, "right"); }
	// Inferred street parking: residential streets without any parking:* tag.
	bool any_parking = false;
	for (auto &kv : t.v) any_parking |= kv.first.compare(0, 7, "parking") == 0;
	if (o.infer_parking && o.parking && cls == "residential" && !any_parking && t["area"] != "yes") {
		const int ln = int_tag(t["lanes"]) ? int_tag(t["lanes"]) : p.oneway ? c.lanes1 : c.lanes2;
		if (!tagged_width || *tagged_width >= ln * 2.6 + 4) { p.parkL.on = true; p.parkL.width = 2.0; p.parkL.orientation = "parallel"; p.parkL.marked = false; p.parkL.on_street = p.parkL.inferred = true; p.parkR = p.parkL; }
	}
	const double pL = p.parkL.on ? p.parkL.width : 0, pR = p.parkR.on ? p.parkR.width : 0;
	cycle_sides(t, p.oneway, reverse, p.cycL, p.cycR);
	const double cL = p.cycL.on && p.cycL.lane ? p.cycL.width : 0, cR = p.cycR.on && p.cycR.lane ? p.cycR.width : 0;
	if (width) {
		const double inside = (p.parkL.on && p.parkL.on_street ? pL : 0) + (p.parkR.on && p.parkR.on_street ? pR : 0) + cL + cR;
		p.travel = *width - inside >= lanes * 2.4 ? *width - inside : *width;
	} else p.travel = jmax(lanes * c.lane_w, cls == "track" ? 2.5 : 3);
	if (p.oneway) { lf = reverse ? 0 : lanes; lb = reverse ? lanes : 0; }
	else if (!(lf && lb && lf + lb == lanes)) {
		if (lf) lb = std::max(0, lanes - lf);
		else if (lb) lf = std::max(0, lanes - lb);
		else { lf = (lanes + 1) / 2; lb = lanes - lf; }
	}
	// Sidewalks
	std::string wl, wr;
	const Str sw = t["sidewalk"].or_(t["footway"]);           // footway=both|left|right is an old synonym
	if (sw.in({ "both", "yes" })) wl = wr = "yes";
	else if (sw == "left") { wl = "yes"; wr = "no"; }
	else if (sw == "right") { wl = "no"; wr = "yes"; }
	else if (sw.in({ "no", "none", "false" })) wl = wr = "no";
	else if (sw == "separate") wl = wr = "separate";
	const std::string both = walk_value(t["sidewalk:both"]), vl = walk_value(t["sidewalk:left"]), vr = walk_value(t["sidewalk:right"]);
	if (!both.empty()) wl = wr = both;
	if (!vl.empty()) wl = vl;
	if (!vr.empty()) wr = vr;
	auto all = parse_length(t["sidewalk:width"]);
	if (!all) all = parse_length(t["sidewalk:both:width"]);
	auto side = [&](const std::string &v, std::optional<double> w) {
		if (!w) w = all;
		if (v == "yes") return Walk{ true, w.value_or(o.sidewalk_width), "tag" };
		if (v.empty() && c.infer && o.infer_sidewalks && t["area"] != "yes") return Walk{ true, o.sidewalk_width, "inferred" };
		return Walk{ false, 0, v.empty() ? "none" : v };
	};
	p.left = side(wl, parse_length(t["sidewalk:left:width"]));
	p.right = side(wr, parse_length(t["sidewalk:right:width"]));
	p.hwL = p.travel / 2 + cL + pL;
	p.hwR = p.travel / 2 + cR + pR;
	p.width = p.travel + cL + cR + pL + pR;
	if (o.highways && cls == "motorway" && p.oneway && !is_tunnel(t)) {
		const bool left = (o.driving_side == "left" || (o.driving_side == "auto" && left_hand_country(o.country))) != reverse;
		(left ? p.shoulderL : p.shoulderR) = 2.75; (left ? p.shoulderR : p.shoulderL) = 0.5;
		p.hwL += p.shoulderL; p.hwR += p.shoulderR; p.width += p.shoulderL + p.shoulderR;
	}
	bus_lanes(t, p.oneway, reverse, lf, lb, p.bus_fwd, p.bus_bwd);
	p.urban = urban_hint(t);
	p.lanes = lanes; p.lanes_fwd = lf; p.lanes_bwd = lb;
	p.markings = !c.no_markings || p.lanes_tagged;
	p.curb_radius = c.curb_r;
	p.material = material_of(t, "road");
	p.layer = layer_of(t);
	p.bridge = is_bridge(t);
	return p;
}
Profile path_profile(const Way &way, const std::string &cls, const Options &o) {
	const Tags &t = way.tags;
	const PathClass &c = *by_name(PATHS, cls);
	Profile p;
	p.cls = cls;
	auto width = parse_length(t["width"]);
	if (!width) width = parse_length(t["est_width"]);
	if (width && (*width < 0.5 || *width > 30)) width.reset();
	p.sidewalk = t["footway"] == "sidewalk" || t["path"] == "sidewalk" || t["cycleway"] == "sidewalk";
	std::string m = material_of(t, c.material);
	if (cls == "cycleway" && t["surface"] && unpaved(t["surface"])) m = "path_unpaved";
	if (cls == "path" && t["bicycle"] == "designated" && !t["surface"]) m = "cycleway";
	p.width = width.value_or(p.sidewalk ? 2.0 : c.width);
	p.hwL = p.hwR = p.width / 2;
	p.raise = p.sidewalk ? o.curb_height : c.raise;
	p.group = p.sidewalk ? "sidewalk" : m == "cycleway" ? "cycleway" : "path";
	p.material = p.sidewalk && m == "path_paved" ? "sidewalk" : m;
	p.layer = layer_of(t);
	p.bridge = is_bridge(t);
	return p;
}
Profile rail_profile(const Way &way) {
	const Tags &t = way.tags;
	const RailClass &c = *by_name(RAILS, t["railway"]);
	const double g = parse_int(split(t["gauge"], ';')[0]), n = parse_int(t["tracks"]);
	Profile p;
	p.cls = std::string(t["railway"]);
	p.tracks = int(jmin(jmax(std::isnan(n) || n == 0 ? 1 : n, 1), 6));
	p.gauge = (g > 300 && g < 2000 ? g : c.gauge) / 1000;
	p.bed = c.bed;
	const Str e = t["embedded"];
	p.embedded = e.in({ "yes", "partial" }) ? 1 : e == "no" ? 0 : -1;
	p.service = std::string(t["service"]);
	p.layer = layer_of(t);
	p.bridge = is_bridge(t);
	p.hwL = p.hwR = (p.tracks - 1) * 2.0 + 2.3;
	p.width = (p.tracks - 1) * 4.0 + 4.6;
	return p;
}
Profile flip_profile(const Profile &p) {
	Profile q = p;
	std::swap(q.left, q.right); std::swap(q.lanes_fwd, q.lanes_bwd); std::swap(q.hwL, q.hwR);
	std::swap(q.parkL, q.parkR); std::swap(q.cycL, q.cycR); std::swap(q.bus_fwd, q.bus_bwd);
	return q;
}
std::string road_key(const Profile &p) {
	std::string k;
	auto add = [&](const std::string &s) { k += s; k += '|'; };
	auto park = [&](const Park &q) { add(q.on ? to_fixed(q.width, 2) + q.orientation[0] + (q.marked ? "m" : "") : "0"); };
	auto cyc = [&](const Cyc &q) { add(q.on ? (q.lane ? "l" : "t") + to_fixed(q.width, 2) + (q.advisory ? "a" : "") : "0"); };
	auto bus = [&](const BusDir &b) { std::string s; for (int i : b.idx) s += std::to_string(i) + ","; add(s + "/" + std::to_string(b.outer)); };
	auto walk = [&](const Walk &w) { add(w.has ? to_fixed(w.width, 2) + w.src : "0"); };
	add(p.cls); add(to_fixed(p.travel, 2)); add(to_fixed(p.hwL, 2)); add(to_fixed(p.hwR, 2));
	park(p.parkL); park(p.parkR); cyc(p.cycL); cyc(p.cycR); bus(p.bus_fwd); bus(p.bus_bwd);
	add(std::to_string(p.lanes_fwd)); add(std::to_string(p.lanes_bwd)); add(p.material); add(std::to_string(p.layer)); add(p.bridge ? "1" : "0");
	walk(p.left); walk(p.right);
	if (p.tunnel) add("under");
	return k;
}
std::string path_key(const Profile &p) { return p.cls + "|" + to_fixed(p.width, 2) + "|" + p.material + "|" + num_str(p.raise) + "|" + std::to_string(p.layer) + (p.bridge ? "|1|" : "|0|") + p.group; }
std::string rail_key(const Profile &p) { return p.cls + "|" + num_str(p.gauge) + "|" + std::to_string(p.tracks) + "|" + std::to_string(p.embedded) + "|" + std::to_string(p.layer) + (p.bridge ? "|1" : "|0") + (p.tunnel ? "|under" : ""); }

// ---------- options ----------
void Options::apply(const Json &s) {
	auto b = [&](const char *k, bool &v) { if (s.has(k)) v = s[k].truthy(); };
	auto d = [&](const char *k, double &v) { if (s.has(k)) v = s[k].number(); };
	auto t = [&](const char *k, std::string &v) { if (s.has(k)) v = s[k].str; };
	b("inferSidewalks", infer_sidewalks); b("builtUpOnly", built_up_only); b("includePaths", include_paths); b("includeAreas", include_areas); b("includeTunnels", include_tunnels);
	b("elevateBridges", elevate_bridges); b("markings", markings); b("parking", parking); b("inferParking", infer_parking); b("controls", controls); b("crossings", crossings);
	b("ground", ground); b("railways", railways); b("railDetail", rail_detail); b("bridgeStructures", bridge_structures); b("buildings", buildings); b("roofStairs", roof_stairs); b("moreStairs", more_stairs); b("earthworks", earthworks); b("joinedBuildings", joined_buildings); b("curbstones", curbstones); b("adverts", adverts); b("hydrants", hydrants); b("streetObjects", street_objects); b("scenery", scenery); b("works", works); b("sites", sites); b("roadBoards", road_boards); b("guardRails", guard_rails); b("turnLanes", turn_lanes); b("highways", highways); b("subways", subways); b("mergedJunctions", merged_junctions); b("cleanStreets", clean_streets); b("lifts", lifts); b("ridgedRoofs", ridged_roofs); b("roadTunnels", road_tunnels); b("railTunnels", rail_tunnels);
	b("landcover", landcover); b("trees", trees); b("furniture", furniture); b("inferLamps", infer_lamps); b("landuse", landuse); b("signs", signs); b("decals", decals);
	b("shopSigns", shop_signs); b("urbanGround", urban_ground); b("props", props); b("parkedVehicles", parked_vehicles); b("districts", districts);
	d("sidewalkWidth", sidewalk_width); d("curbHeight", curb_height); d("bridgeHeight", bridge_height); d("rampGrade", ramp_grade); d("railRampGrade", rail_ramp_grade);
	d("crossingWidth", crossing_width); d("propDensity", prop_density); d("maxTrees", max_trees); d("gradeSmoothing", grade_smoothing); d("maxGrade", max_grade);
	d("maxRailGrade", max_rail_grade); d("densifyStep", densify_step); d("builtUpDensity", built_up_density); d("groundCells", ground_cells); d("groundFalloff", ground_falloff);
	d("smoothSegment", smooth_segment);
	t("markingStyle", marking_style); t("drivingSide", driving_side);
}

} // namespace osmcore::gen
