// Map data: Overpass JSON, OSM XML, the query and the extent of a file (osm.js, terrain.js).
#include "model.h"

namespace osmcore::gen {

const Way *Osm::way(int64_t id) const {
	if (by_id_.empty()) for (const Way &w : ways) by_id_[w.id] = &w;
	auto it = by_id_.find(id);
	return it == by_id_.end() ? nullptr : it->second;
}

namespace {

// ---------- Overpass JSON, one element at a time ----------
size_t skip_ws(std::string_view s, size_t i) { while (i < s.size() && (s[i] == ' ' || (s[i] >= '\t' && s[i] <= '\r'))) i++; return i; }
// End of the JSON value that starts at i (npos if it never ends).
size_t value_end(std::string_view s, size_t i) {
	int depth = 0;
	for (; i < s.size(); i++) {
		const char c = s[i];
		if (c == '"') {
			for (i++; i < s.size() && s[i] != '"'; i++) if (s[i] == '\\') i++;
			if (depth == 0) return i < s.size() ? i + 1 : std::string_view::npos;
		} else if (c == '{' || c == '[') depth++;
		else if (c == '}' || c == ']') { if (depth == 0) return i; if (--depth == 0) return i + 1; }
		else if (depth == 0 && (c == ',' || c == ' ' || c == '\n' || c == '\r' || c == '\t')) return i;
	}
	return depth == 0 ? s.size() : std::string_view::npos;
}
Tags tags_of(const Json &j) {
	Tags t;
	t.v.reserve(j.members.size());
	for (auto &m : j.members) t.v.emplace_back(m.first, m.second.type == Json::String ? m.second.str : num_str(m.second.number()));
	return t;
}
void element(const Json &e, Osm &o) {
	const std::string &type = e["type"].str;
	const int64_t id = int64_t(e["id"].number());
	if (type == "node") {
		Node &n = o.nodes[id];
		n.lat = e["lat"].number(); n.lon = e["lon"].number(); n.tags = tags_of(e["tags"]);
	} else if (type == "way") {
		if (e.has("nodes")) {
			Way w;
			w.id = id;
			for (double d : e["nodes"].numbers()) w.nodes.push_back(int64_t(d));
			w.tags = tags_of(e["tags"]);
			o.ways.push_back(std::move(w));
		} else if (e.has("center")) { o.buildings.push_back({ e["center"]["lat"].number(), e["center"]["lon"].number() }); o.has_buildings = true; }
	} else if (type == "relation") {
		Relation r;
		r.id = id;
		for (const Json &m : e["members"].items) r.members.push_back({ m["type"].str == "way", int64_t(m["ref"].number()), m["role"].str });
		r.tags = tags_of(e["tags"]);
		o.relations.push_back(std::move(r));
	}
}
void parse_json(std::string_view s, Osm &o) {
	size_t i = skip_ws(s, 0) + 1;
	const char *bad = "The map data is not valid JSON";
	for (;;) {
		i = skip_ws(s, i);
		if (i >= s.size()) { o.error = bad; return; }
		if (s[i] == '}') return;
		if (s[i] == ',') { i++; continue; }
		if (s[i] != '"') { o.error = bad; return; }
		const size_t k1 = value_end(s, i);
		if (k1 == std::string_view::npos) { o.error = bad; return; }
		const std::string_view key = s.substr(i + 1, k1 - i - 2);
		i = skip_ws(s, k1);
		if (i >= s.size() || s[i] != ':') { o.error = bad; return; }
		i = skip_ws(s, i + 1);
		if (key == "elements" && i < s.size() && s[i] == '[') {
			for (i++;;) {
				i = skip_ws(s, i);
				if (i < s.size() && s[i] == ',') { i++; continue; }
				if (i < s.size() && s[i] == ']') { i++; break; }
				const size_t e = i < s.size() ? value_end(s, i) : std::string_view::npos;
				bool ok = e != std::string_view::npos && e > i;
				const Json j = ok ? Json::parse(s.substr(i, e - i), &ok) : Json();
				if (!ok) { o.error = bad; return; }
				element(j, o);
				i = e;
			}
		} else {
			const size_t e = value_end(s, i);
			if (e == std::string_view::npos) { o.error = bad; return; }
			i = e;
		}
	}
}

// ---------- OSM XML ----------
bool wordc(char c) { return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_'; }
void put_utf8(std::string &o, uint32_t c) {
	if (c < 0x80) o += char(c);
	else if (c < 0x800) { o += char(0xc0 | (c >> 6)); o += char(0x80 | (c & 63)); }
	else if (c < 0x10000) { o += char(0xe0 | (c >> 12)); o += char(0x80 | ((c >> 6) & 63)); o += char(0x80 | (c & 63)); }
	else { o += char(0xf0 | (c >> 18)); o += char(0x80 | ((c >> 12) & 63)); o += char(0x80 | ((c >> 6) & 63)); o += char(0x80 | (c & 63)); }
}
std::string decode(std::string_view s) {
	if (s.find('&') == s.npos) return std::string(s);
	std::string o;
	for (size_t i = 0; i < s.size(); i++) {
		size_t e = i + 1;
		if (s[i] == '&') {
			if (e < s.size() && s[e] == '#') e++;
			while (e < s.size() && wordc(s[e])) e++;
			if (e < s.size() && s[e] == ';' && e > i + 1) {
				const std::string n(s.substr(i + 1, e - i - 1));
				uint32_t c = 0;
				if (n[0] == '#') c = uint32_t(n.size() > 1 && (n[1] | 32) == 'x' ? std::strtoul(n.c_str() + 2, nullptr, 16) : std::strtoul(n.c_str() + 1, nullptr, 10));
				else c = n == "amp" ? '&' : n == "lt" ? '<' : n == "gt" ? '>' : n == "quot" ? '"' : n == "apos" ? '\'' : 0;
				if (c) { put_utf8(o, c); i = e; continue; }
			}
		}
		o += s[i];
	}
	return o;
}
Tags attrs(std::string_view s) {
	Tags t;
	for (size_t i = 0; i < s.size();) {
		if (!wordc(s[i]) && s[i] != ':') { i++; continue; }
		const size_t k0 = i;
		while (i < s.size() && (wordc(s[i]) || s[i] == ':')) i++;
		const std::string_view key = s.substr(k0, i - k0);
		size_t j = skip_ws(s, i);
		if (j >= s.size() || s[j] != '=') continue;
		j = skip_ws(s, j + 1);
		if (j >= s.size() || (s[j] != '"' && s[j] != '\'')) continue;
		const size_t e = s.find(s[j], j + 1);
		if (e == s.npos) continue;
		t.set(std::string(key), decode(s.substr(j + 1, e - j - 1)));
		i = e + 1;
	}
	return t;
}
// Name of the tag that opens at i ('<' there), if it is one of `names`.
std::string_view tag_name(std::string_view s, size_t i, std::initializer_list<std::string_view> names) {
	for (auto n : names) if (s.substr(i + 1, n.size()) == n && (i + 1 + n.size() >= s.size() || !wordc(s[i + 1 + n.size()]))) return n;
	return {};
}
int64_t int_attr(const Tags &a, std::string_view k) { return std::strtoll(std::string(a[k]).c_str(), nullptr, 10); }
void parse_xml(std::string_view s, Osm &o) {
	for (size_t i = s.find('<'); i != s.npos; i = s.find('<', i)) {
		const std::string_view kind = tag_name(s, i, { "node", "way", "relation" });
		const size_t gt = kind.empty() ? s.npos : s.find('>', i);
		if (gt == s.npos) { i++; continue; }
		const bool closed = s[gt - 1] == '/';
		std::string_view body;
		size_t next = gt + 1;
		if (!closed) {
			const std::string end = "</" + std::string(kind) + ">";
			const size_t e = s.find(end, gt + 1);
			if (e == s.npos) { i++; continue; }
			body = s.substr(gt + 1, e - gt - 1);
			next = e + end.size();
		}
		const size_t a0 = i + 1 + kind.size();
		const Tags a = attrs(s.substr(a0, (closed ? gt - 1 : gt) - a0));
		i = next;
		if (a["action"] == "delete" || a["visible"] == "false") continue;
		Tags tags;
		std::vector<int64_t> nds;
		std::vector<Member> members;
		for (size_t c = body.find('<'); c != body.npos; c = body.find('<', c + 1)) {
			const std::string_view n = tag_name(body, c, { "tag", "nd", "member" });
			const size_t e = n.empty() ? body.npos : body.find('>', c);
			if (e == body.npos || body[e - 1] != '/') continue;
			const Tags ca = attrs(body.substr(c + 1 + n.size(), e - 1 - (c + 1 + n.size())));
			if (n == "tag") tags.set(std::string(ca["k"]), std::string(ca["v"]));
			else if (n == "nd") nds.push_back(int_attr(ca, "ref"));
			else members.push_back({ ca["type"] == "way", int_attr(ca, "ref"), std::string(ca["role"]) });
		}
		const int64_t id = int_attr(a, "id");
		if (kind == "node") { Node &n = o.nodes[id]; n.lat = js_number(a["lat"]); n.lon = js_number(a["lon"]); n.tags = std::move(tags); }
		else if (kind == "way") o.ways.push_back({ id, std::move(nds), std::move(tags) });
		else o.relations.push_back({ id, std::move(members), std::move(tags) });
	}
}

} // namespace

void parse_osm(std::string_view text, Osm &out) {
	if (text.substr(0, 3) == "\xef\xbb\xbf") text.remove_prefix(3);
	const size_t i = skip_ws(text, 0);
	if (i < text.size() && text[i] == '{') parse_json(text.substr(i), out);
	else if (i < text.size() && text[i] == '<') parse_xml(text.substr(i), out);
	else out.error = "Unrecognised file: expected OSM XML or Overpass JSON";
}

std::string overpass_query(const Box &b) {
	auto box = [](double s, double w, double n, double e) { return "(" + to_fixed(s, 7) + "," + to_fixed(w, 7) + "," + to_fixed(n, 7) + "," + to_fixed(e, 7) + ")"; };
	const std::string bb = box(b.south, b.west, b.north, b.east);
	const double dy = b.north - b.south, dx = b.east - b.west;
	const std::string bb3 = box(b.south - dy, b.west - dx, b.north + dy, b.east + dx);   // place nodes: three times the extent
	const char *PLACE = "^(city|town|village|hamlet|borough|suburb|quarter|neighbourhood|city_block)$";
	const char *MP = "rel[\"type\"=\"multipolygon\"]";
	std::string q = "[out:json][timeout:180];\n(";
	auto add = [&](const std::string &what, const std::string &where) { q += "\n  " + what + where + ";"; };
	const std::string mp = MP, place = PLACE;
	for (const std::string &w : std::initializer_list<std::string>{
		"way[\"highway\"]", "way[\"area:highway\"]", mp + "[\"highway\"]", mp + "[\"area:highway\"]",
		"way[\"railway\"~\"^(rail|light_rail|tram|subway|narrow_gauge|monorail|funicular|preserved)$\"]",
		"way[\"building\"]", "way[\"building:part\"]", mp + "[\"building\"]", mp + "[\"building:part\"]",
		"way[\"landuse\"]", mp + "[\"landuse\"]",
		"way[\"natural\"~\"^(wood|scrub|heath|grassland|wetland|water|beach|sand|tree_row)$\"]", mp + "[\"natural\"~\"^(wood|scrub|heath|grassland|wetland|water|beach|sand)$\"]",
		"way[\"leisure\"~\"^(park|garden|dog_park|common|pitch|track|playground|swimming_pool)$\"]", mp + "[\"leisure\"~\"^(park|garden|pitch|playground)$\"]",
		"way[\"waterway\"=\"riverbank\"]", "way[\"natural\"=\"coastline\"]",
		"way[\"amenity\"~\"^(parking|fountain|school|university|college|kindergarten|hospital|townhall|courthouse|police|fire_station)$\"]",
		mp + "[\"amenity\"~\"^(parking|school|university|college|hospital)$\"]", "node[\"traffic_sign\"]",
		"way[\"barrier\"~\"^(hedge|fence|wall|city_wall|retaining_wall|guard_rail|jersey_barrier)$\"]", "node[\"natural\"=\"tree\"]", "node[\"highway\"~\"^(street_lamp|bus_stop)$\"]",
		"node[\"amenity\"~\"^(bench|waste_basket|post_box|telephone|bicycle_parking|vending_machine|parcel_locker|recycling|grit_bin|clock|atm|drinking_water|fountain|bicycle_repair_station|ticket_validator)$\"]", "node[\"leisure\"=\"picnic_table\"]", "node[\"barrier\"=\"bollard\"]",
		"node[\"emergency\"=\"fire_hydrant\"]", "node[\"man_made\"~\"^(street_cabinet|flagpole|obelisk|column)$\"]", "nwr[\"tourism\"=\"artwork\"][\"artwork_type\"~\"^(statue|sculpture|bust|installation|obelisk|column|stele)$\"]", "nwr[\"memorial\"~\"^(statue|bust|sculpture|obelisk|column|stele|equestrian_statue)$\"]", "node[\"advertising\"~\"^(column|poster_box|billboard)$\"]", "node[\"information\"~\"^(guidepost|map|board)$\"]", "node[\"emergency\"=\"phone\"]", "node[\"barrier\"=\"block\"]", "node[\"shop\"]",
		"node[\"amenity\"~\"^(restaurant|fast_food|cafe|bar|pub|nightclub|cinema|pharmacy|bank|fuel|casino|ice_cream|theatre)$\"]",
		"node[\"tourism\"~\"^(hotel|motel|hostel|guest_house)$\"]", "node[\"leisure\"=\"fitness_centre\"]",
		"node[\"man_made\"=\"surveillance\"]", "node[\"highway\"=\"speed_camera\"]", "node[\"railway\"~\"^(station|halt|tram_stop|subway_entrance)$\"]", "nwr[\"leisure\"=\"stadium\"]",
		"node[\"amenity\"~\"^(police|hospital|clinic|fire_station|charging_station|marketplace)$\"]", "nwr[\"tourism\"~\"^(attraction|museum|viewpoint|gallery|artwork)$\"][\"name\"]",
		"nwr[\"historic\"~\"^(castle|monument|memorial|ruins|citywalls|city_gate|railway_station)$\"][\"name\"]",
		"rel[\"boundary\"=\"administrative\"][\"admin_level\"~\"^(7|8|9|10|11)$\"]", "way[\"place\"~\"" + place + "\"]", "rel[\"place\"~\"" + place + "\"]",
		"nwr[\"amenity\"~\"^(taxi|car_wash)$\"]", "way[\"tourism\"~\"^(camp_site|caravan_site)$\"]", "node[\"railway\"=\"level_crossing\"]", "way[\"aeroway\"]", "rel[\"aeroway\"~\"^(aerodrome|apron)$\"]", "node[\"aeroway\"~\"^(parking_position|holding_position|windsock|helipad|tower|control_tower)$\"]",
		"nwr[\"man_made\"~\"^(chimney|silo|storage_tank|gasometer|water_tower|cooling_tower|crane|tower|mast|communications_tower|antenna|pipeline|goods_conveyor|works|pier|quay)$\"]",
		"nwr[\"power\"~\"^(plant|substation)$\"]", "node[\"power\"=\"generator\"][\"generator:source\"=\"wind\"]", "node[\"highway\"=\"motorway_junction\"]" }) add(w, bb);
	add("node[\"place\"~\"^(city|town|village|hamlet|borough|suburb|quarter|neighbourhood)$\"]", bb3);
	return q + "\n);\n(._;>;);\nout body qt;";
}

Extent file_extent(std::string_view text) {
	Extent r;
	Box b{};
	bool have = false;
	const std::string_view head = text.substr(0, 16384);
	const size_t i = head.find("<bounds");
	const size_t e = i == head.npos ? i : head.find('>', i);
	if (e != head.npos) {
		const Tags a = attrs(head.substr(i + 7, e - i - 7));
		b = { parse_float(a["minlat"]), parse_float(a["minlon"]), parse_float(a["maxlat"]), parse_float(a["maxlon"]) };
		have = b.north > b.south && b.east > b.west;
	}
	if (!have) {
		// The box of street, rail and building nodes, trimmed by 0.5 % per side.
		Osm o;
		parse_osm(text, o);
		if (!o.error.empty()) { r.error = o.error; return r; }
		OrderedSet<int64_t> ids;
		for (const Way &w : o.ways) if (w.tags["highway"] || w.tags["railway"] || w.tags["building"]) for (int64_t id : w.nodes) ids.add(id);
		std::vector<double> lats, lons;
		for (int64_t id : ids.list) if (const Node *n = o.nodes.find(id)) { lats.push_back(n->lat); lons.push_back(n->lon); }
		if (lats.empty()) for (auto &n : o.nodes) { lats.push_back(n.second.lat); lons.push_back(n.second.lon); }
		if (lats.empty()) { r.error = "No nodes found"; return r; }
		std::sort(lats.begin(), lats.end()); std::sort(lons.begin(), lons.end());
		const size_t lo = size_t(std::floor(double(lats.size()) * 0.005)), hi = lats.size() - 1 - lo;
		b = { lats[lo], lons[lo], lats[hi], lons[hi] };
	}
	r.lat = (b.south + b.north) / 2; r.lon = (b.west + b.east) / 2;
	const Projection p(r.lat, r.lon);
	double need = 0;
	for (double la : { b.south, b.north }) for (double lo : { b.west, b.east }) { const V2 q = p.forward(la, lo); need = jmax(need, jmax(std::fabs(q.x), std::fabs(q.y))); }
	r.half = jmax(100, std::ceil(need / 10) * 10);
	return r;
}

// ---------- elevation tiles ----------
namespace {
constexpr int ZOOM = 15;
V2 tile_at(double lon, double lat) {
	const double n = 32768, s = fd::sin((lat * PI) / 180);
	return { ((lon + 180) / 360) * n, (0.5 - fd::log((1 + s) / (1 - s)) / (4 * PI)) * n };
}
std::string tile_url(int x, int y) { return "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/" + std::to_string(ZOOM) + "/" + std::to_string(x) + "/" + std::to_string(y) + ".png"; }
struct TileBox { int x0, x1, y0, y1; };
TileBox tile_box(const Projection &p, double half) {
	const double m = half + 60;
	double x0 = INF, x1 = -INF, y0 = INF, y1 = -INF;
	for (V2 q : { V2{ -m, -m }, V2{ m, -m }, V2{ m, m }, V2{ -m, m } }) {
		const auto g = p.inverse(q.x, q.y);
		const V2 t = tile_at(g.lon, g.lat);
		x0 = jmin(x0, t.x); x1 = jmax(x1, t.x); y0 = jmin(y0, t.y); y1 = jmax(y1, t.y);
	}
	return { int(std::floor(x0)), int(std::floor(x1)), int(std::floor(y0)), int(std::floor(y1)) };
}
} // namespace

std::vector<std::string> terrain_tiles(const Projection &p, double half, std::string *error) {
	const TileBox b = tile_box(p, half);
	std::vector<std::string> out;
	const int n = (b.x1 - b.x0 + 1) * (b.y1 - b.y0 + 1);
	if (n > 64) { if (error) *error = "Terrain area too large (" + std::to_string(n) + " tiles)"; return out; }
	for (int y = b.y0; y <= b.y1; y++) for (int x = b.x0; x <= b.x1; x++) out.push_back(tile_url(x, y));
	return out;
}
bool load_terrain(const Projection &p, double half, const std::function<const uint8_t *(const std::string &)> &tile, HeightGrid &out) {
	const TileBox b = tile_box(p, half);
	const int w = b.x1 - b.x0 + 1;
	std::vector<const uint8_t *> tiles;
	for (int y = b.y0; y <= b.y1; y++) for (int x = b.x0; x <= b.x1; x++) { const uint8_t *t = tile(tile_url(x, y)); if (!t) return false; tiles.push_back(t); }
	auto px = [&](int64_t gx, int64_t gy) {
		const int64_t tx = int64_t(std::floor(double(gx) / 256)), ty = int64_t(std::floor(double(gy) / 256));
		const uint8_t *t = tiles[size_t((std::min<int64_t>(std::max<int64_t>(ty, b.y0), b.y1) - b.y0) * w + std::min<int64_t>(std::max<int64_t>(tx, b.x0), b.x1) - b.x0)];
		const uint8_t *c = t + 3 * ((gy - ty * 256) * 256 + (gx - tx * 256));
		return double(float(c[0] * 256 + c[1] + c[2] / 256.0 - 32768));
	};
	auto sample = [&](double lat, double lon) {
		const V2 t = tile_at(lon, lat);
		const double gx = t.x * 256 - 0.5, gy = t.y * 256 - 0.5, i = std::floor(gx), j = std::floor(gy), u = gx - i, v = gy - j;
		const int64_t a = int64_t(i), c = int64_t(j);
		return (px(a, c) * (1 - u) + px(a + 1, c) * u) * (1 - v) + (px(a, c + 1) * (1 - u) + px(a + 1, c + 1) * u) * v;
	};
	const double res = jmin(4, jmax(1, (2 * half) / 400)), x0 = -half - 20;
	const int n = int(std::ceil((2 * (half + 20)) / res)) + 1;
	out.x0 = x0; out.step = res; out.n = n;
	out.data.resize(size_t(n) * size_t(n));
	for (int j = 0; j < n; j++) for (int i = 0; i < n; i++) { const auto g = p.inverse(x0 + i * res, x0 + j * res); out.data[size_t(j * n + i)] = float(sample(g.lat, g.lon)); }
	out.origin = sample(p.lat0, p.lon0);
	for (float &v : out.data) v = float(double(v) - out.origin);
	return true;
}

} // namespace osmcore::gen
