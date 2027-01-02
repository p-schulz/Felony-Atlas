#include "mapmaker.h"

#include <cstring>

#include "package.h"

namespace osmcore {
using namespace gen;
namespace {
bool is_bundle(std::string_view t) {
	const std::string_view head = t.substr(0, 200), s = trim(head);
	return !s.empty() && s[0] == '{' && head.find("osm-mesh-bundle") != head.npos;
}
std::string base64(std::string_view s) {
	int8_t code[256];
	std::memset(code, -1, sizeof code);
	const char *abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
	for (int i = 0; i < 64; i++) code[(unsigned char)abc[i]] = int8_t(i);
	std::string out;
	uint32_t v = 0;
	int bits = 0;
	for (unsigned char c : s) {
		if (code[c] < 0) continue;
		v = v << 6 | uint32_t(code[c]);
		if ((bits += 6) >= 8) out += char(v >> (bits -= 8) & 255);
	}
	return out;
}
// The long loops of this thread ask the flag; it is taken away again at the end.
struct Cancel {
	explicit Cancel(const volatile bool *f) { g_cancel = f; }
	~Cancel() { g_cancel = nullptr; }
};
} // namespace

std::string map_plan(const MapSpec &m, std::string &query, std::vector<std::string> &tiles) {
	const Projection p(m.lat, m.lon);
	std::string error;
	query = overpass_query(bbox_around(p, m.half));
	tiles = terrain_tiles(p, m.half, &error);
	return error;
}

std::string map_extent(std::string_view text, MapSpec &out) {
	if (is_bundle(text)) {
		bool ok = false;
		const Json d = Json::parse(text, &ok);
		if (!ok) return "Broken map file";
		out.lat = d["origin"]["lat"].number(); out.lon = d["origin"]["lon"].number(); out.half = d["half"].number(); out.country = d["countryCode"].str;
		return "";
	}
	const Extent e = file_extent(text);
	out.lat = e.lat; out.lon = e.lon; out.half = e.half;
	return e.error;
}

struct MapJob::Work {
	MapSpec m;
	std::string_view text;
	Tile tile;
	const volatile bool *cancel;
	Options o;
	Osm osm;
	Json bundle;
	HeightGrid grid;
	Net net;
	Traffic traffic;
	std::unique_ptr<Gen> g;
	bool terrain = false;
	int at = 0;

	std::string load() {
		bool buildings = m.has_buildings;
		if (is_bundle(text)) {
			bool ok = false;
			bundle = Json::parse(text, &ok);
			if (!ok) return "Broken map file";
			o.apply(bundle["settings"]);
			buildings = bundle["hasBuildings"].truthy();
			parse_osm(bundle["osm"]["text"].str, osm);
			const Json &t = bundle["terrain"];
			if (!t.is_null()) {
				const std::string b = base64(t["data"].str);
				grid.x0 = t["x0"].number(); grid.step = t["step"].number(1); grid.n = t["n"].integer(); grid.origin = t["originElevation"].number();
				if (grid.n < 2 || grid.n > 20000 || b.size() / 4 < size_t(grid.n) * grid.n) return "Broken map file";
				grid.data.resize(b.size() / 4);
				std::memcpy(grid.data.data(), b.data(), grid.data.size() * 4);
				terrain = true;
			}
		} else parse_osm(text, osm);
		if (!osm.error.empty()) return osm.error;
		if (!osm.nodes.size()) return "No map data here";
		if (buildings) osm.has_buildings = true;
		o.lat = m.lat; o.lon = m.lon; o.half = m.half; o.country = m.country;
		if (m.smooth_segment >= 0) o.smooth_segment = m.smooth_segment;
		o.region = m.region;
		o.twin_lamps = m.twin_lamps; o.kiosks = m.kiosks;
		o.raise = m.raise; o.raise_by = m.raise_by; o.pipes = m.pipes; o.screens = m.screens; o.strips = m.strips; o.skyways = m.skyways; o.towers = m.towers; o.bridges = m.bridges; o.towers_to = m.towers_to;
		if (m.more_stairs >= 0) o.more_stairs = m.more_stairs > 0;
		if (m.earthworks >= 0) o.earthworks = m.earthworks > 0;
		if (m.ridged_roofs >= 0) o.ridged_roofs = m.ridged_roofs > 0;
		if (m.joined_buildings >= 0) o.joined_buildings = m.joined_buildings > 0;
		if (m.curbstones >= 0) o.curbstones = m.curbstones > 0;
		if (m.adverts >= 0) o.adverts = m.adverts > 0;
		if (m.hydrants >= 0) o.hydrants = m.hydrants > 0;
		if (m.street_objects >= 0) o.street_objects = m.street_objects > 0;
		if (m.scenery >= 0) o.scenery = m.scenery > 0;
		if (m.works >= 0) o.works = m.works > 0;
		if (m.sites >= 0) o.sites = m.sites > 0;
		if (m.road_boards >= 0) o.road_boards = m.road_boards > 0;
		if (m.guard_rails >= 0) o.guard_rails = m.guard_rails > 0;
		if (m.subways >= 0) o.subways = m.subways > 0;
		if (m.churches >= 0) o.churches = m.churches > 0;
		if (m.merged_junctions >= 0) o.merged_junctions = m.merged_junctions > 0;
		if (m.clean_streets >= 0) o.clean_streets = m.clean_streets > 0;
		if (m.lifts >= 0) o.lifts = m.lifts > 0;
		if (m.building_tags >= 0) o.building_tags = m.building_tags > 0;
		if (m.highways >= 0) o.highways = m.highways > 0;
		if (m.turn_lanes >= 0) o.turn_lanes = m.turn_lanes > 0;
		if (m.core_houses >= 0) o.core_houses = m.core_houses > 0;
		if (m.rail_tunnels >= 0) o.rail_tunnels = m.rail_tunnels > 0;
		if (m.road_tunnels >= 0) o.road_tunnels = m.road_tunnels > 0;
		if (tile && !terrain) terrain = load_terrain(Projection(m.lat, m.lon), m.half, tile, grid);
		return "";
	}
};
MapJob::MapJob(const MapSpec &m, std::string_view text, Tile tile, const volatile bool *cancel) : w(new Work{ m, text, std::move(tile), cancel }) {}
MapJob::~MapJob() = default;

const char *MapJob::stage() const {
	static const char *NAMES[] = { "Reading the map", "Laying out the streets", "Paving", "Paths and tracks", "Houses", "Ground and districts", "Trees and furniture", "Signs", "Traffic", "Packing" };
	return NAMES[std::min(w->at, 9)];
}
bool MapJob::step() {
	const Cancel guard(w->cancel);
	const int at = w->at++;
	if (at == 0) error = w->load();
	else if (at == 1) {
		build_network(w->osm, w->o, w->terrain ? &w->grid : nullptr, w->net);
		// Once more, with pavements for them. Only places with few houses come here, so it is quick.
		if (w->o.core_houses && w->o.buildings && w->osm.has_buildings && add_core_houses(w->net, w->osm)) { w->net = Net(); build_network(w->osm, w->o, w->terrain ? &w->grid : nullptr, w->net); }
		w->g.reset(new Gen(w->net, w->o));
		w->g->traffic = &w->traffic;
	} else if (at < 9) w->g->step(at - 2);
	else if (w->traffic.paths.empty()) error = "No streets here";
	else files = package_files(*w->g, w->traffic, w->m, w->terrain);
	if (stopped()) error = "cancelled";
	if (!error.empty()) files.clear();
	return error.empty() && at < 9;
}

} // namespace osmcore
