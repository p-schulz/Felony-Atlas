// The map generator as the game uses it: what to ask for, where a file lies, and map data in,
// the files of a map package out. No I/O in here.
#pragma once
#include <cstdint>
#include <functional>
#include <string>
#include <string_view>
#include <vector>

namespace osmcore {

struct MapSpec {
	double lat = 0, lon = 0, half = 300;
	std::string country, name, title;           // country: ISO code in lower case, or empty
	bool has_buildings = false;                 // asked for buildings, so none means "none here"
	double smooth_segment = -1;                 // overrides the option of that name if >= 0
};
struct MapFile { std::string name, data; };

// Overpass query and elevation tiles for a square; an error text if it is too large.
std::string map_plan(const MapSpec &m, std::string &query, std::vector<std::string> &tiles);
// Centre, half extent and country of a map file (OSM XML, Overpass JSON or a bundle).
std::string map_extent(std::string_view text, MapSpec &out);
// tile(url): 256 x 256 RGB or null; an empty function means flat ground. Returns an error
// text, or an empty string. cancel may be set from another thread.
std::string map_generate(const MapSpec &m, std::string_view text, const std::function<const uint8_t *(const std::string &)> &tile, std::vector<MapFile> &out, const volatile bool *cancel = nullptr);

} // namespace osmcore
