// OsmMap: a map package in memory. The scripts feed it the package's files; it hands back
// render meshes and answers questions about the ground.
#pragma once
#include <atomic>
#include <utility>
#include <godot_cpp/classes/mutex.hpp>
#include "../world/map_data.h"
#include "../world/loose.h"
#include "../view/fronts.h"
#include "../view/aerials.h"
#include "../view/greens.h"
#include <memory>
#include <functional>
#include <godot_cpp/classes/array_mesh.hpp>
#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/typed_array.hpp>

namespace osmcore {

// Triangles cut out of the city: three vertices each, tag: render pass | BIKE.
struct Soup {
	enum { BIKE = 4 };
	std::vector<float> pos, nrm, uv;
	std::vector<uint8_t> custom, tag;
	size_t verts() const { return pos.size() / 3; }
	godot::Ref<godot::ArrayMesh> mesh() const;
};

class OsmMap : public godot::RefCounted {
	GDCLASS(OsmMap, godot::RefCounted)
public:
	MapData d;
	WalkGrid &walk() { return d.grid; }

	void begin(double half) { d.begin(half); pole_of.clear(); cuts.clear(); areas.clear(); want_areas = false; tiles.clear(); merged = 0; lock.instantiate(); shop_signs = godot::Array(); shrubs.clear(); planters.clear(); probes.clear(); }
	// The look table of assets/textures/materials.json: name -> { index, pass (0 solid, 1 cut,
	// 2 blend), su, sv (tiles per metre), unit, rect }, and the class index per group.
	void set_materials(const godot::Dictionary &materials, const godot::Dictionary &groups);
	bool set_features(const godot::PackedByteArray &json);
	bool deco = false;                          // a painted city
	void set_deco(bool on) { deco = on; }
	float front_escapes = 1, front_coolers = 1;
	void set_front_habits(double escapes, double coolers) { front_escapes = float(escapes); front_coolers = float(coolers); }       // region.gd
	// The ground of the whole city is known from the start, the meshes come and go with the player.
	// Loading: begin_tiles, load_json for the two tables, and the ground: unpack() of what pack() gave
	// the last time, or a survey: begin_survey, then band by band of the city, north to south: survey
	// for all tiles up to the last one the band touches, ground() and verges() for its strips,
	// release(). After that finish(), navigation() for all bands, navigation_lanes(). survey, ground,
	// verges, unpack and navigation may run on several threads; the result is always the same.
	void begin_tiles(int n) { tiles.clear(); tiles.resize(size_t(n)); merged = 0; }
	void begin_survey() { d.begin_meshes(); verge_n = int(std::ceil(d.grid.half * 2)); verge.assign(size_t(verge_n) * verge_n, 255); }
	void survey(int index, const godot::PackedByteArray &glb);
	int tiles_done() const { return merged; }
	bool load_json(const godot::PackedByteArray &json, bool traffic);
	void ground(double z0, double z1);
	// Forgets the triangles of the tiles that end north of z.
	void release(double z);
	godot::PackedByteArray pack(const godot::String &part) const;   // "ground", "over", "rest" (before the take_ functions), "verge"
	bool unpack(const godot::String &part, const godot::PackedByteArray &b);

	// Meshes: load_tile on any thread, take_tile in the game's own, drop_tile when it is far away.
	void load_tile(int index, const godot::PackedByteArray &glb);
	void drop_tile(int index);
	// How far every spot of grass is from where
	// the grass ends. take_verges(): one pixel per metre, north row first, 255 at VERGE metres.
	static constexpr float VERGE = 5;
	void verges(double z0, double z1);
	godot::Ref<godot::Image> take_verges();
	void finish();
	void navigation(int band, int of);
	void navigation_lanes() { d.nav.lanes(d.has_traffic ? &d.graph : nullptr); }
	// The meshes of a tile, once: { cast: ArrayMesh, flat: ArrayMesh, trees: ArrayMesh }, the ones that
	// have surfaces. All materials of a render pass share one surface named after it (solid,
	// cut, blend): CUSTOM0 holds the material (r, low bits of b) and class (g) index, flags for
	// facades (b) and a hash of the feature (a), UVs are in tiles.
	// What was run over while the tile was away is missing in it.
	godot::Dictionary take_tile(int index);
	// What stands out from the facades of a tile (view/fronts.h), for people of this size. Ask
	// fronts() for the walls in the game's own thread, build it on any: a mesh or null.
	int fronts(int index);
	godot::Ref<godot::ArrayMesh> build_fronts(int ticket, double size);
	// Aerials, dishes and masts on the roofs of a tile (view/aerials.h): a mesh or null.
	godot::Ref<godot::ArrayMesh> aerials(int index, const godot::PackedVector2Array &keep);      // keep: helicopters, x and y
	godot::PackedVector3Array masts() const;       // x, y, top
	godot::PackedInt32Array aerial_count() const { return { aerial.homes, aerial.dishes, aerial.cells, aerial.towers }; }
	// What grows on the grass of a tile (view/greens.h), once it is here: { kind, shape, at, count, buffer
	// for a MultiMesh } per block, and those near a place: tile, block, index, kind, x, y, h, H, R each.
	godot::Array greens(int index) const;
	godot::PackedFloat32Array plants_near(double x, double y, double r, bool bushes) const;
	double lawn(double x, double y) const { return Lawn{ verge, verge_n, d.grid.half, busy }.edge(x, y); }      // m to the end of the grass, at most 5
	int balconies() const { return balcony_count; }
	void build_nav(const godot::PackedFloat64Array &parked);        // x, y, yaw, L, W per car

	// Ground and collisions (world frame: x east, y north, h up).
	double height(double x, double y, double ref, double climb) const { return d.grid.height(x, y, ref, climb); }
	bool blocked(double x, double y, double h, double head, double step, double rad, bool over) { return d.grid.blocked(x, y, h, head, step, rad, over); }
	bool shot_blocked(double x, double y, double h) { return d.grid.blocked(x, y, h, 1.9, 0.8, 0.25, true); }
	bool covered(double x, double y, double h) const { return !std::isnan(d.grid.bore(x, y, h)); }      // in a road tunnel
	int wet(double x, double y) const { return d.grid.wet_at(x, y); }
	double water_level() const { return d.grid.level; }
	bool afloat(double x, double y, double yaw, double L, double W, double H) { hit.clear(); return d.grid.afloat(x, y, yaw, L, W, H); }
	void add_post(double x, double y, double r) { d.grid.add_late_post(x, y, r); }      // something round that stands there from now on
	// Can one walk from there to a street? Not over fences and walls. What was found out is kept.
	bool on_foot_to_street(double x, double y, double h);
	double fence_top(double x, double y, double h, double rad) { return d.grid.fence_top(x, y, h, rad); }
	// Garages that stand open, nine numbers each: see WalkGrid::Hollow.
	void set_hollows(const godot::PackedFloat64Array &q);
	// The walls of houses around a point where their tiles are loaded, eight numbers each: both lower corners, height,
	// how tall, and the way out of the wall; negative height of the piece: a shop window.
	godot::PackedFloat64Array walls_near(double x, double y, double r) const;
	void drop_posts() { d.grid.drop_late_posts(); }
	bool near_rail(double x, double y, double r) const;
	bool sight(double ax, double ay, double bx, double by, double h) { return d.grid.sight(ax, ay, bx, by, h); }
	godot::Array lakes(double least) const;
	// With force (m/s), what gives way at that speed does not block; take it with smashed().
	bool car_blocked(double x, double y, double yaw, double L, double W, double h, double H, double force, bool over);
	godot::PackedInt32Array smashed() const { return hit; }
	bool is_lamp(int shape) const;
	void fix_props(bool on) { d.grid.props_fixed = on; }
	double drag(int shape) const;                                   // what is left of the speed; props take theirs as they are pushed
	bool knock_down(int shape, double vx, double vy, double speed) { return d.grid.knock_down(shape, vx, vy, speed); }
	int knock_near(double x, double y, double r, double speed) { return d.grid.knock_near(x, y, r, speed); }
	godot::Array take_fallen();
	void erase_prop(int knock) { if (knock >= 0 && knock < int(d.grid.knocks.size())) cut_prop(d.grid.knocks[size_t(knock)]); }
	Soup cut_prop(const Knock &k);
	godot::Array props() const;                                     // what stands and can come loose
	godot::Dictionary signal(int head);                             // a traffic light that was run over: { yaw, ped }
	// Takes the triangles of a pole out of the tiles and returns them as a mesh around its foot.
	// (empty when there is nothing left of it).
	godot::Ref<godot::ArrayMesh> detach(int feature, double x, double y, double h, double r);

	// For drawing a minimap (world/map_painter.gd), points as (x, -y). Ask for the areas before the tiles.
	void collect_areas() { want_areas = true; }
	godot::Dictionary take_areas();                                 // material -> triangles
	godot::PackedByteArray block_mask() const;                      // n x n pixels (white, 255 where something stands), north row first
	godot::Array lines(int kind) const;                             // 0 lanes, 1 the other vehicle paths, 2 sidewalks, 3 crosswalks
	bool below_build(const godot::PackedFloat64Array &segs, const godot::PackedFloat64Array &starts);
	godot::Array below_mesh(const godot::Array &rails) const;
	double below_wall(double x, double y) const { return d.grid.below.wall(x, y); }
	godot::Array main_streets(int rank) const;

	godot::Ref<godot::Image> tracks(int side, double x, double y, double half) const;     // wheel paths (r) and footways (g) from above

	// Navigation.
	godot::PackedVector2Array nav_path(double ax, double ay, double bx, double by);
	godot::PackedVector2Array car_path(double ax, double ay, double bx, double by);
	bool car_clear(double ax, double ay, double bx, double by) { return d.nav.car_clear(ax, ay, bx, by); }
	bool car_joined(double ax, double ay, double bx, double by) { return d.nav.car_joined(ax, ay, bx, by); }
	bool nav_clear(double ax, double ay, double bx, double by) const { return d.nav.clear(ax, ay, bx, by); }
	bool nav_free(double x, double y) const { const int k = d.nav.cell_of(x, y); return k >= 0 && d.nav.cost[k] > 0; }

	// Shop signs, as the generator writes them on the walls: { word, x, y, h, nx, ny } per sign, on
	// the ground below it, with the way out of the wall.
	godot::Array signs() const { return shop_signs; }

	godot::PackedFloat32Array take_shrubs();
	// Trees on pavement stand in planters: number of the tree, h, half the width, yaw per planter.
	godot::PackedFloat32Array take_planters();
	// The overhead line: solid and wire (meshes per block), and counts: metres, masts, arms, spans, walls, bare.
	godot::Dictionary take_overhead() { godot::Dictionary r = overhead; overhead = godot::Dictionary(); return r; }

	// Streets.
	// Along the streets from one place to another, and where a driver will be in so many metres.
	double speed_limit(double x, double y, double h) const;                      // km/h of the lane here, 0: none
	// ah, bh: which level the ends are on, where a tunnel is one of them.
	godot::PackedVector2Array street_route(double ax, double ay, double bx, double by, bool walk, double ah, double bh) const;
	godot::Array tunnels() const;
	godot::Array rail_tunnels() const;
	godot::Dictionary street_ahead(double x, double y, double yaw, double dist) const;
	int lane_count() const { return int(d.lanes.size()); }
	int near_lane(double x, double y, double r, bool named) const { return d.near_lane(x, y, r, named); }
	godot::Dictionary lane(int i) const;
	godot::PackedFloat32Array walk_nodes() const;
	int head_count() const { return int(d.graph.heads.size()); }

protected:
	static void _bind_methods();

private:
	struct Look { int index = 0, pass = 0; float su = 1, sv = 1; bool unit = false; float rect[4] = { 0, 0, 1, 1 }; int layer[8] = { -1, -1, -1, -1, -1, -1, -1, 0 }; };
	std::unordered_map<std::string, Look> looks;
	std::unordered_map<std::string, int> groups;
	// Poles in the static meshes: a copy of their triangles, so they can be taken out.
	struct Pole : Soup { godot::Ref<godot::ArrayMesh> mesh; int surface = 0; std::vector<int> vertex; uint8_t tag = 0; };
	std::unordered_map<int, std::vector<std::pair<int, int>>> pole_of;      // feature -> tile and place there
	struct Cut { godot::Vector3 hole; std::function<bool(double, double)> take; };
	std::unordered_map<int, std::vector<Cut>> cuts;                  // all so far, for tiles that come later
	struct Tile { std::vector<MeshPart> parts; double south = 0; godot::Dictionary meshes; std::vector<Pole> poles; std::vector<int> pole_feature; std::shared_ptr<Fronts> fronts; Greens greens; bool ready = false, seen = false, here = false; };
	std::vector<Tile> tiles;
	std::unordered_map<int, std::pair<std::shared_ptr<Fronts>, std::vector<float>>> tickets;
	int next_ticket = 0;
	std::atomic<int> balcony_count{ 0 };
	AerialCount aerial;
	std::vector<uint8_t> reach;                    // per cell of the walk grid: 0 not asked yet, 1 yes, 2 no
	std::unordered_map<int, float> bare_roof;      // cells with a mast in them -> the roof there
	std::atomic<int> merged{ 0 };                                   // tiles 0 .. merged - 1 are in the map
	godot::Ref<godot::CoreBind::Mutex> lock;
	Json json_objects, json_traffic;
	Tile decode(const godot::PackedByteArray &glb) const;
	void merge(Tile &t);
	void find_shrubs(const MeshPart &p);
	std::vector<float> shrubs, planters;
	struct Probe { double x, y; float top = -1e9f; bool paved = false; };
	std::vector<Probe> probes;
	std::vector<std::vector<int>> probe_cells;
	int probe_col(double v) const { const int N = probe_n(); return std::clamp(int(std::floor((v + d.grid.half) / 4)) + 2, 2, N - 3); }
	int probe_n() const { return int(std::ceil(2 * d.grid.half / 4)) + 4; }
	void plan_probes();
	void probe(const Tile &t);
	std::vector<float> deep;                                        // the lower layer where it is one, until finish()
	void find_planters();
	void carve(int tile, int pole, const Cut &c, Soup &out);
	void find_overhead();
	godot::Dictionary overhead;
	void cut(int feature, const Cut &c, Soup &out);
	godot::Array shop_signs;
	int verge_n = 0;
	std::vector<uint8_t> verge;
	std::unordered_set<int64_t> busy;                               // see Lawn
	void find_busy();
	godot::PackedInt32Array hit;
	bool want_areas = false;
	std::unordered_map<std::string, std::vector<float>> areas;
};

} // namespace osmcore
