// A loaded map package: walk grid, navigation grid, traffic graph and lane index.
#pragma once
#include "../traffic/graph.h"
#include "../util/json.h"
#include "glb.h"
#include "nav_grid.h"

namespace osmcore {

struct LaneSample { double x, y, h, yaw; int street; };

class MapData {
public:
	WalkGrid grid;
	NavGrid nav;
	TrafficGraph graph;
	bool has_traffic = false;
	std::vector<FeatureInfo> features;
	std::vector<LaneSample> lanes;              // every ~8 m along the lanes
	std::vector<std::string> streets;

	void begin(double half) { *this = MapData(); grid.begin(half); }
	void set_features(const Json &j);
	void finish(const Json &objects, const Json &traffic);     // after the last tile
	void build_nav(const std::vector<ParkedBox> &parked) { nav.build(grid, has_traffic ? &graph : nullptr, parked); }
	int near_lane(double x, double y, double r, bool named = false) const;

private:
	std::unordered_map<int64_t, std::vector<int>> lane_hash;
	void index_lanes(const Json &traffic);
};

} // namespace osmcore
