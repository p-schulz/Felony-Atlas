// OsmMap: a map package in memory. The scripts feed it the package's files; it hands back
// render meshes and answers questions about the ground.
#pragma once
#include "../world/map_data.h"
#include <godot_cpp/classes/array_mesh.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/typed_array.hpp>

namespace osmcore {

class OsmMap : public godot::RefCounted {
	GDCLASS(OsmMap, godot::RefCounted)
public:
	MapData d;

	void begin(double half) { d.begin(half); pieces.clear(); }
	bool set_features(const godot::PackedByteArray &json);
	// One tile: returns { cast: ArrayMesh, flat: ArrayMesh, trees: ArrayMesh }, the ones that
	// have surfaces. Surfaces are named group__material.
	godot::Dictionary add_tile(const godot::PackedByteArray &glb);
	bool finish(const godot::PackedByteArray &objects, const godot::PackedByteArray &traffic);
	void build_nav(const godot::PackedFloat64Array &parked);        // x, y, yaw, L, W per car

	// Ground and collisions (world frame: x east, y north, h up).
	double height(double x, double y, double ref, double climb) const { return d.grid.height(x, y, ref, climb); }
	bool blocked(double x, double y, double h, double head, double step, double rad) { return d.grid.blocked(x, y, h, head, step, rad); }
	// 0 free, 1 blocked. With smash, poles that give way do not block; take them with smashed().
	bool car_blocked(double x, double y, double yaw, double L, double W, double h, double H, bool smash);
	godot::PackedInt32Array smashed() const { return hit; }
	bool is_lamp(int shape) const;
	bool knock_down(int shape, double vx, double vy, double speed) { return d.grid.knock_down(shape, vx, vy, speed); }
	int knock_near(double x, double y, double r, double speed) { return d.grid.knock_near(x, y, r, speed); }
	godot::Array take_fallen();
	// Takes the triangles of a pole out of the tiles and returns them as a mesh around its foot.
	godot::Ref<godot::ArrayMesh> detach(int feature, double x, double y, double h, double r);

	// Navigation.
	godot::PackedVector2Array nav_path(double ax, double ay, double bx, double by);
	bool nav_clear(double ax, double ay, double bx, double by) const { return d.nav.clear(ax, ay, bx, by); }
	bool nav_free(double x, double y) const { const int k = d.nav.cell_of(x, y); return k >= 0 && d.nav.cost[k] > 0; }

	// Streets.
	int lane_count() const { return int(d.lanes.size()); }
	int near_lane(double x, double y, double r, bool named) const { return d.near_lane(x, y, r, named); }
	godot::Dictionary lane(int i) const;
	godot::PackedFloat32Array walk_nodes() const;
	int head_count() const { return int(d.graph.heads.size()); }

protected:
	static void _bind_methods();

private:
	// Poles in the static meshes: where their triangles are, so they can be taken out.
	struct Piece { int feature; godot::Ref<godot::ArrayMesh> mesh; int surface; std::vector<uint32_t> tri; };
	std::vector<Piece> pieces;
	std::unordered_map<int, std::vector<int>> piece_of;
	std::vector<std::vector<float>> piece_pos;       // positions per surface with poles
	godot::PackedInt32Array hit;
};

} // namespace osmcore
