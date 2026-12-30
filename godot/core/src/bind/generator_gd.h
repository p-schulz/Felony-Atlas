// OsmGenerator: makes map packages out of OpenStreetMap data (gen/).
#pragma once
#include "../gen/mapmaker.h"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>

namespace osmcore {

class OsmGenerator : public godot::RefCounted {
	GDCLASS(OsmGenerator, godot::RefCounted)
public:
	// Places are dictionaries: lat, lon, half, country (code or null), name, title,
	// has_buildings, smooth (m; longer road segments are curved, 0: none),
	// more_stairs (0: as many roof stairs as in the web edition), ridged_roofs (0: only where mapped), earthworks (0: walls beside ramps),
	// road_tunnels (0: roads end at the portal), rail_tunnels (the same for tracks), joined_buildings (0: every building keeps all its walls),
	// curbstones (0: plain kerbs), adverts (0: no posters), hydrants (0: only those on the map),
	// street_objects (0: no post boxes, machines, cabinets ... beyond the plain ones).
	// Overpass query and elevation tiles for a place: { query, tiles } or { error }.
	godot::Dictionary plan(const godot::Dictionary &place) const;
	// Where a map file lies: { lat, lon, half, country } or { error }.
	godot::Dictionary extent(const godot::PackedByteArray &text) const;
	// begin, then step until it returns false, then take. Steps may run on any one thread;
	// stage and cancel may be called meanwhile. tiles: { url: PackedByteArray of 256 x 256 RGB }.
	void begin(const godot::Dictionary &place, const godot::PackedByteArray &text, const godot::Dictionary &tiles);
	bool step();
	godot::String stage() const { return name; }
	godot::Dictionary take();                   // { files: { name: bytes } } or { error }
	void cancel() { stop = true; }

protected:
	static void _bind_methods();

private:
	volatile bool stop = false;
	const char *volatile name = "";
	godot::PackedByteArray data;
	std::vector<std::pair<std::string, godot::PackedByteArray>> images;
	std::unique_ptr<MapJob> job;
};

} // namespace osmcore
