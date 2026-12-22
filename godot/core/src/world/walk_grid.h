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
struct FeatureInfo { double under = NAN; bool passage = false; };

// Lamp posts and sign posts a vehicle can run over.
struct Knock { double x, y, h, H; int feature, lamp; std::string kind; };
struct Fallen { int knock; double vx, vy, speed; };

struct Shape {
	double ax, ay, bx, by, r, h;           // h: top above the ground, NaN for posts
	int knock = -1;
	bool gone = false;
	uint32_t q = 0;
};

class WalkGrid {
public:
	double half = 0, cell = 1;
	int n = 0;
	std::vector<float> top, low, block, ov_low, ov_top, obj_top;
	std::vector<uint8_t> paved, foot_only;
	std::vector<Knock> knocks;
	std::vector<Fallen> fallen;            // knocked down since the game last looked

	void begin(double half);
	void add_mesh(const MeshPart &m, const std::vector<FeatureInfo> &features);
	void finish_meshes();
	void add_post(double x, double y, double r) { posts.push_back({ x, y, r }); }
	void add_barrier(const std::vector<double> &pts, double w, double h);      // h NaN: a wall
	void finish_objects();

	int idx(double x, double y) const {
		const double i = jround((x + half) / cell), j = jround((y + half) / cell);
		if (!(i >= 0 && j >= 0 && i < n && j < n)) return -1;
		return int(j) * n + int(i);
	}
	double height(double x, double y, double ref = 0, double climb = 1.2) const;
	double ground(double x, double y) const;
	bool blocked(double x, double y, double h, double head = 1.9, double step = 0.8, double rad = 0.25);
	bool blocked_car(double x, double y, double h, double H = 2.0, double rad = 0.1);
	// A vehicle body at height h. With `smash`, poles that can be knocked down do not block:
	// their shape indices are collected there instead.
	bool car_blocked(double x, double y, double yaw, double L, double W, double h, double H, std::vector<int> *smash = nullptr);
	bool knock_down(int shape, double vx, double vy, double speed);
	int knock_near(double x, double y, double r, double speed = 8);
	const std::vector<Shape> &shapes() const { return shp; }
	int footway(double x, double y) const { const int k = idx(x, y); return k >= 0 && foot_only[k]; }

private:
	struct Post { double x, y, r; };
	struct Barrier { std::vector<double> pts; double w, h; };
	std::vector<float> water;
	std::vector<uint8_t> pass;
	std::vector<float> st_sum;
	std::vector<uint16_t> st_cnt;
	std::vector<Post> posts;
	std::vector<Barrier> bars;
	std::vector<Shape> shp;
	std::unordered_map<int64_t, std::vector<int>> obs;
	uint32_t stamp = 0;
	std::vector<int> found;

	enum Mode { SOFT, PAVED, BUILDING, ROOF, WATER };
	void raster(const MeshPart &m, Mode mode, const std::vector<FeatureInfo> &F);
	void raster_stairs(const MeshPart &m);
	void finish_stairs();
	double cell_h(int k, double ref, double climb) const;
	void add_shape(double ax, double ay, double bx, double by, double r, double h);
	const std::vector<int> &shapes_in(double x0, double y0, double x1, double y1);
	bool stops(const Shape &s, double x, double y, double h, double clear) const;
	bool object_at(double x, double y, double h, double rad, double clear = 0.02);
	bool cell_blocked(double x, double y, double h, double head, double step) const;
	bool cell_blocked_car(double x, double y, double h, double H) const;
};

double seg_box_dist(double ax, double ay, double bx, double by, double l, double w);

} // namespace osmcore
