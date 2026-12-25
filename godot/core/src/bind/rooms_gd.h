// Builds the meshes of a plan of rooms (world/rooms.h) and hands the plan to the map's walk grid.
#pragma once
#include "../world/rooms.h"
#include "map_gd.h"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/typed_array.hpp>

namespace osmcore {

class OsmRooms : public godot::RefCounted {
	GDCLASS(OsmRooms, godot::RefCounted)
public:
	// slabs: { poly, line (PackedVector3Array of x, y, height), tall, ceil, storey, link, rail, pit, yaw, floor, wall, top, cap: materials, steps }
	// lamps: x, y, z, power, four each. Returns the meshes, one per piece of 24 m and storey: { arrays, storey }.
	godot::Array build(const godot::Array &slabs, const godot::PackedFloat64Array &lamps);
	void add_boxes(const godot::PackedFloat64Array &b);          // x, y, yaw, half length, half width, from, to
	void give(const godot::Ref<OsmMap> &map, int id) const;
	double floor_at(double x, double y, double h, double climb) const;
	bool inside(double x, double y, double h, double rad) const;       // free, and this far from the walls
	double light(const godot::PackedFloat64Array &lamps, double x, double y, double z) const;
protected:
	static void _bind_methods();
private:
	RoomPlan plan;
};

} // namespace osmcore
