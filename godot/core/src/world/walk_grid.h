// Walkable surface heights and blocking, rasterised from the map meshes (port of
// web/src/play/world.js).
//
// Two height layers per cell (lowest and highest walkable surface) keep bridges and the roads
// beneath them apart: a query picks the layer closest to the current height. Roofs are walkable
// from above, roof stairs on foot only. What has no ground floor (canopies, raised building
// parts, buildings over a passage) is overhead: it blocks only what reaches up into it.
// Posts, trunks and barriers are exact shapes in a hash, not raster cells.
#pragma once
#include "../util/jsmath.h"
#include "below.h"
#include "rooms.h"
#include <cstdint>
#include <string>
#include <unordered_map>
#include <vector>

namespace osmcore {

// One group and material of a map tile, in the file's coordinates (x east, y up, z south).
struct MeshPart {
	std::string group, material;
	std::vector<float> pos, nrm, uv;
	std::vector<uint32_t> idx, feat;       // feat: per vertex; a triangle's is its first vertex's
};
struct FeatureInfo { double under = NAN; bool passage = false; int prop = -1; uint8_t home = 0, green = 0; bool listed = false; int8_t deco = -1; };       // prop: index into PROP_KINDS; home: see Front, green: see Greens; deco: kind of wall and crown in Nocturne (gen/deco.cpp)

// What a vehicle can run over: lamp posts, sign posts, traffic lights, props. need: the speed it
// takes. Props also have their box (yaw along the length, half length and width) and may take
// further features with them (the bicycles in a rack).
struct Knock {
	double x, y, h, H;
	int feature, lamp;
	std::string kind;
	double need = 3;
	int prop = -1;
	double yaw = 0, hl = 0, hw = 0;
	std::vector<int> more;
};
struct Fallen { int knock; double vx, vy, speed; bool blast; };

struct Shape {
	double ax, ay, bx, by, r, h;           // h: top above the ground, NaN for posts
	int knock = -1;
	bool gone = false, soft = false;       // soft: stops nobody, but can be run over
	uint32_t q = 0;
};

// A layer where most cells say the same: runs of 16 cells, only those kept that say something.
class Sparse {
public:
	float none = 0;
	std::vector<uint32_t> at;              // per run: 0, or 1 + its place in the pool
	std::vector<float> pool;
	void begin(size_t cells, float v) { none = v; at.assign((cells + 15) / 16, 0); pool.clear(); }
	float operator[](size_t k) const { const uint32_t r = at[k >> 4]; return r ? pool[size_t(r - 1) * 16 + (k & 15)] : none; }
	void set(size_t k, float v) {
		uint32_t &r = at[k >> 4];
		if (!r) { if (v == none) return; pool.resize(pool.size() + 16, none); r = uint32_t(pool.size() / 16); }
		pool[size_t(r - 1) * 16 + (k & 15)] = v;
	}
	void take(std::vector<float> &all, float v) { begin(all.size(), v); for (size_t k = 0; k < all.size(); k++) if (all[k] != v) set(k, all[k]); all = {}; }
};

class WalkGrid {
public:
	double half = 0, cell = 1;
	Rooms rooms;                           // stations and the insides of buildings, and the stairwells in the street
	Below below;                           // answers for everything under Below::EDGE
	int n = 0;
	std::vector<float> top, low, block;
	std::vector<float> over_low, over_top; // the first two, while the meshes come in
	Sparse ov_low, ov_top, obj_top;        // what hangs over the ground, what stands on it
	Sparse bore_low, bore_top;             // floors of road tunnels, two at most; under all the above
	bool has_bore = false;
	static constexpr double BORE = 4.6;    // their clear height
	// The tunnel floor a body at height h is over (NaN: it is in none).
	double bore(double x, double y, double h) const {
		const int k = has_bore ? idx(x, y) : -1;
		if (k < 0) return NAN;
		// Close under a street its tunnel reaches up to the feet of who walks there: they are above it.
		for (const Sparse *q : { &bore_top, &bore_low }) if (const double b = (*q)[size_t(k)]; b < 1e6 && h > b - 1.2 && h < b + BORE) {
			bool above = false;
			for (const float s : { low[size_t(k)], top[size_t(k)] }) above = above || (s > b + 2.5 && h > s - 0.6);
			if (!above) return b;
		}
		return NAN;
	}
	std::vector<uint8_t> paved, foot_only;
	std::vector<uint8_t> wet;              // 1 open water, 2 water under a bridge
	double level = 0;                      // of the water
	std::vector<Knock> knocks;
	std::vector<Fallen> fallen;            // knocked down since the game last looked

	void begin(double half);               // then meshes, or layers that were kept
	void begin_meshes();
	// Only the rows row0 to row1 - 1: threads may fill different rows at the same time.
	void add_mesh(const MeshPart &m, const std::vector<FeatureInfo> &features, int row0 = 0, int row1 = 1 << 30);
	void finish_meshes();
	void add_post(double x, double y, double r) { posts.push_back({ x, y, r }); }
	void add_barrier(const std::vector<double> &pts, double w, double h);      // h NaN: a wall
	void finish_objects();
	void add_late_post(double x, double y, double r) { late.push_back(shp.size()); add_shape(x, y, x, y, r, NAN); }      // after finish_objects()
	void drop_late_posts() { for (size_t i : late) shp[i].gone = true; late.clear(); }
	void add_stairs(const std::vector<double> &pts);    // x, y, h of the middle of a steel flight, for its handrails
	void add_knock(const Knock &k, double reach);       // finds its shape within `reach`, or makes a soft one

	int idx(double x, double y) const {
		const double i = jround((x + half) / cell), j = jround((y + half) / cell);
		if (!(i >= 0 && j >= 0 && i < n && j < n)) return -1;
		return int(j) * n + int(i);
	}
	double height(double x, double y, double ref = 0, double climb = 1.2) const;
	double ground(double x, double y) const;
	bool blocked(double x, double y, double h, double head = 1.9, double step = 0.8, double rad = 0.25, bool over = false);       // over: water does not count
	bool blocked_car(double x, double y, double h, double H = 2.0, double rad = 0.1);
	// A vehicle body at height h. With `smash`, what gives way to a vehicle of the speed `force`
	// does not block: the shape indices are collected there instead.
	bool props_fixed = false;              // as in the web edition: only lamp and sign posts give way
	bool gives(const Shape &s, double force) const { const Knock &k = knocks[s.knock]; return force >= k.need && !(props_fixed && (k.prop >= 0 || k.kind == "signal")); }
	bool car_blocked(double x, double y, double yaw, double L, double W, double h, double H, std::vector<int> *smash = nullptr, double force = 1e9, bool over = false);
	int wet_at(double x, double y) const { const int k = idx(x, y); return k >= 0 ? wet[k] : 0; }
	bool afloat(double x, double y, double yaw, double L, double W, double H);      // does a boat fit there?
	bool sight(double ax, double ay, double bx, double by, double h);               // straight over ground and water
	// Bodies of water, and where one can step from the land into a boat: x, y of the land, heading
	// of the water. wide: m from the middle to the nearest shore.
	struct Lake { double area = 0, wide = 0; std::vector<double> shore; };
	std::vector<Lake> lakes(double least) const;
	bool knock_down(int shape, double vx, double vy, double speed, bool blast = false);
	// The top of the fence or low wall within rad; NaN: none, or something without an end, like a tree.
	double fence_top(double x, double y, double h, double rad);
	bool wall_at(double x, double y, double h) const { return cell_blocked(x, y, h, 0.5, 0.4); }
	int knock_near(double x, double y, double r, double speed = 8);
	const std::vector<Shape> &shapes() const { return shp; }
	// Rooms one drives into from the street (garages): a hole in a house while its door is open. x, y: the
	// middle of the doorway, (ux, uy) into the house; the room is `side` wider than the door to both sides.
	struct Hollow {
		static constexpr double APRON = 1.2, THICK = 0.35;       // the cells of a wall reach out that far; how thick it is
		double x, y, ux, uy, door, side, deep, h, tall;
		// How far in, -APRON to deep; NaN: not there.
		double in(double px, double py) const {
			const double t = (px - x) * ux + (py - y) * uy, s = std::fabs((py - y) * ux - (px - x) * uy);
			return t > -APRON && t < deep && s < door / 2 + (t > THICK ? side : 0) ? t : NAN;
		}
	};
	std::vector<Hollow> hollows;
	const Hollow *hollow(double px, double py, double h) const {
		for (const Hollow &q : hollows) if (h > q.h - 1.5 && h < q.h + q.tall && !std::isnan(q.in(px, py))) return &q;
		return nullptr;
	}
	int footway(double x, double y) const { const int k = idx(x, y); return k >= 0 && foot_only[k]; }

private:
	struct Post { double x, y, r; };
	struct Barrier { std::vector<double> pts; double w, h; };
	std::vector<float> water;
	struct Floor { int k; float h; bool open; };
	std::vector<std::vector<Floor>> floors;        // per row: tunnels, while the meshes come in
	std::vector<uint8_t> pass;
	std::vector<float> st_sum;
	std::vector<uint16_t> st_cnt;
	std::vector<Post> posts;
	std::vector<Barrier> bars;
	std::vector<Shape> shp;
	std::vector<size_t> late;
	std::unordered_map<int64_t, std::vector<int>> obs;
	struct Tread { double ax, ay, ah, bx, by, bh; };
	std::vector<Tread> treads;
	std::unordered_map<int64_t, std::vector<int>> tread_at;
	bool railing(double x, double y, double h, double rad) const;
	double foot(double x, double y) const;             // ground(), and beside a hole in it that of its edge
	uint32_t stamp = 0;
	std::vector<int> found;

	enum Mode { SOFT, PAVED, BUILDING, ROOF, WATER, TUNNEL, RAMP };
	void raster(const MeshPart &m, Mode mode, const std::vector<FeatureInfo> &F, int row0, int row1);
	void raster_stairs(const MeshPart &m, int row0, int row1);
	void finish_stairs();
	double cell_h(int k, double ref, double climb) const;
	bool cell_blocked_solid(int k, double h) const { return k >= 0 && block[size_t(k)] > h + 0.8; }
	void add_shape(double ax, double ay, double bx, double by, double r, double h);
	const std::vector<int> &shapes_in(double x0, double y0, double x1, double y1);
	bool stops(const Shape &s, double x, double y, double h, double clear) const;
	bool object_at(double x, double y, double h, double rad, double clear = 0.02);
	bool cell_blocked(double x, double y, double h, double head, double step, bool over = false) const;
	bool cell_blocked_car(double x, double y, double h, double H, bool over = false) const;
};

double seg_box_dist(double ax, double ay, double bx, double by, double l, double w);

} // namespace osmcore
