// A loaded map package: walk grid, navigation grid, traffic graph and lane index.
#pragma once
#include "../traffic/graph.h"
#include "../util/json.h"
#include "glb.h"
#include "nav_grid.h"
#include "streets.h"

namespace osmcore {

struct LaneSample { double x, y, h, yaw; int street; };

class MapData {
public:
	WalkGrid grid;
	NavGrid nav;
	TrafficGraph graph;
	Streets roads;
	bool has_traffic = false;
	std::vector<FeatureInfo> features;
	std::vector<LaneSample> lanes;              // every ~8 m along the lanes
	std::vector<std::string> streets;

	void begin(double half) { *this = MapData(); grid.begin(half); }
	void begin_meshes() { grid.begin_meshes(); surveyed = false; }
	bool surveyed = true;                       // false: finish() works out the ground from the meshes
	std::vector<Knock> loose;                   // props that can come loose, once they are worked out
	void set_features(const Json &j);
	void add_props(const MeshPart &p);                         // of every tile, for what can come loose
	void load_graph(const Json &traffic);                      // before finish(), which does it otherwise
	void finish(const Json &objects, const Json &traffic);     // after the last tile; then nav.rows and nav.lanes
	void build_nav(const std::vector<ParkedBox> &parked) { nav.park(parked); }                  // after nav.lanes
	int near_lane(double x, double y, double r, bool named = false) const;

private:
	struct Corners { int prop; bool shelter; std::vector<float> xy; double z0 = 1e9, z1 = -1e9; };
	std::unordered_map<int, std::vector<Corners>> props;      // by feature, until finish()
	void box_props();
	std::unordered_map<int64_t, std::vector<int>> lane_hash;
	void index_lanes(const Json &traffic);
};

} // namespace osmcore
