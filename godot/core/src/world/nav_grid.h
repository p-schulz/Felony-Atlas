// Coarse navigation grid for pursuers (port of web/src/play/nav.js): 2 m cells, free where the
// walk grid has a surface and nothing blocks it. Lanes are cheapest, other paved ground costs
// more and open ground most. A* with 8 neighbours and line-of-sight smoothing.
#pragma once
#include "../traffic/graph.h"
#include "walk_grid.h"

namespace osmcore {

struct ParkedBox { double x, y, yaw, L, W; };
struct NavPoint { double x, y; };

class NavGrid {
public:
	double cell = 2, half = 0;
	int n = 0;
	std::vector<uint8_t> cost;             // 0 blocked, 1 lane, 3 paved, 6 open ground

	std::vector<uint8_t> bare;             // the same without the parked cars
	void begin(const WalkGrid &world);
	void rows(const WalkGrid &world, int row0, int row1);             // threads may do different rows
	void lanes(const TrafficGraph *graph);
	void build(const WalkGrid &world, const TrafficGraph *graph) { begin(world); rows(world, 0, n); lanes(graph); }
	void park(const std::vector<ParkedBox> &parked);
	int cell_of(double x, double y) const {
		const double i = std::floor((x + half) / cell), j = std::floor((y + half) / cell);
		return !(i >= 0 && j >= 0 && i < n && j < n) ? -1 : int(j) * n + int(i);
	}
	NavPoint centre(int k) const { return { ((k % n) + 0.5) * cell - half, ((k / n) + 0.5) * cell - half }; }
	int snap(double x, double y, int r = 6) const;
	bool clear(double ax, double ay, double bx, double by, int max_cost = 255) const;
	// Smoothed waypoints (excluding the start); empty when there is no way.
	std::vector<NavPoint> path(double ax, double ay, double bx, double by, int max_nodes = 30000);

private:
	std::vector<float> g;
	std::vector<int> from;
	std::vector<uint32_t> seen;
	uint32_t stamp = 0;
};

} // namespace osmcore
