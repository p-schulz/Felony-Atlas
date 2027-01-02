// The map generator as the game uses it: what to ask for, where a file lies, and map data in,
// the files of a map package out. No I/O in here.
#pragma once
#include <cstdint>
#include <functional>
#include <memory>
#include <string>
#include <string_view>
#include <vector>

namespace osmcore {

struct MapSpec {
	double lat = 0, lon = 0, half = 300;
	std::string region;                        // regions/*.json for this place
	std::string country, name, title;           // country: ISO code in lower case, or empty
	bool has_buildings = false;                 // asked for buildings, so none means "none here"
	double smooth_segment = -1;                 // overrides the option of that name if >= 0
	int more_stairs = -1;                       // likewise: 0 as the web edition, 1 more of them
	int earthworks = -1;                        // likewise: 1 slopes beside ramps, stairs up to bridges as steep as stairs, and roofs clear of the trains below
	int ridged_roofs = -1;                      // likewise: 0 only where mapped, 1 on old apartment houses
	int joined_buildings = -1;                  // likewise: 1 buildings are united where they touch or overlap, 0 each stands for itself
	int curbstones = -1, adverts = -1, hydrants = -1, street_objects = -1, scenery = -1, works = -1, sites = -1, road_boards = -1, guard_rails = -1, turn_lanes = -1, highways = -1, subways = -1, churches = -1, merged_junctions = -1, clean_streets = -1, lifts = -1, building_tags = -1;          // likewise: kerb stones and edgings, posters and billboards, hydrants along the streets, street_objects.cpp, scenery.cpp
	std::string era;                            // written into the package; empty: today
	double twin_lamps = 0, kiosks = 0;
	double raise = 0, raise_by = 0, pipes = 0, screens = 0, strips = 0, skyways = 0, towers = 0, towers_to = 200, bridges = 0;      // see Options
	int rail_tunnels = -1;                      // likewise: 1 tracks go on underground, 0 they end at the portal
	int core_houses = -1;                       // likewise: 1 a place with too few houses gets the ones the game needs
	int road_tunnels = -1;                      // likewise: 1 roads go on underground, 0 they end at the portal
};
struct MapFile { std::string name, data; };

// Overpass query and elevation tiles for a square; an error text if it is too large.
std::string map_plan(const MapSpec &m, std::string &query, std::vector<std::string> &tiles);
// Centre, half extent and country of a map file (OSM XML, Overpass JSON or a bundle).
std::string map_extent(std::string_view text, MapSpec &out);

// One run of the generator, in steps so that a caller without threads can draw in between.
// The text has to outlive the job. tile(url): 256 x 256 RGB or null; an empty function means
// flat ground. A step takes from milliseconds to a second or two.
class MapJob {
public:
	using Tile = std::function<const uint8_t *(const std::string &)>;
	MapJob(const MapSpec &m, std::string_view text, Tile tile, const volatile bool *cancel = nullptr);
	~MapJob();
	bool step();                                // false when finished: see error, then files
	const char *stage() const;                  // what the next step does
	std::string error;
	std::vector<MapFile> files;

private:
	struct Work;
	std::unique_ptr<Work> w;
};

} // namespace osmcore
