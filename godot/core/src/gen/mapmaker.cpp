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

std::string map_generate(const MapSpec &m, std::string_view text, const std::function<const uint8_t *(const std::string &)> &tile, std::vector<MapFile> &out, const volatile bool *cancel) {
	const Cancel guard(cancel);
	Options o;
	Osm osm;
	HeightGrid grid;
	bool terrain = false, buildings = m.has_buildings;
	if (is_bundle(text)) {
		bool ok = false;
		const Json d = Json::parse(text, &ok);
		if (!ok) return "Broken map file";
		o.apply(d["settings"]);
		buildings = d["hasBuildings"].truthy();
		parse_osm(d["osm"]["text"].str, osm);
		const Json &t = d["terrain"];
		if (!t.is_null()) {
			const std::string b = base64(t["data"].str);
			grid.x0 = t["x0"].number(); grid.step = t["step"].number(1); grid.n = t["n"].integer(); grid.origin = t["originElevation"].number();
			grid.data.resize(b.size() / 4);
			std::memcpy(grid.data.data(), b.data(), grid.data.size() * 4);
			if (grid.n < 2 || grid.data.size() < size_t(grid.n) * grid.n) return "Broken map file";
			terrain = true;
		}
	} else parse_osm(text, osm);
	if (!osm.error.empty()) return osm.error;
	if (!osm.nodes.size()) return "No map data here";
	if (buildings) osm.has_buildings = true;
	o.lat = m.lat; o.lon = m.lon; o.half = m.half; o.country = m.country;
	if (m.smooth_segment >= 0) o.smooth_segment = m.smooth_segment;
	if (tile && !terrain) terrain = load_terrain(Projection(m.lat, m.lon), m.half, tile, grid);
	Net net;
	build_network(osm, o, terrain ? &grid : nullptr, net);
	if (stopped()) return "cancelled";
	Traffic traffic;
	Gen g(net, o);
	g.traffic = &traffic;
	g.run();
	if (stopped()) return "cancelled";
	if (traffic.paths.empty()) return "No streets here";
	out = package_files(g, traffic, m, terrain);
	return stopped() ? "cancelled" : "";
}

} // namespace osmcore
