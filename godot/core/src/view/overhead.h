// The overhead line of trams and trains: contact wire and carrying cable, masts with cantilevers,
// and cross wires between masts or house walls where the track lies in a street. Planned from the
// tracks and the finished map when a map loads.
#pragma once
#include "../world/map_data.h"
#include <map>
#include <string>
#include <utility>
#include <vector>

namespace osmcore {

// Height of the contact wire above the rails; 0: this kind of railway has none.
double wire_height(const std::string &cls);

struct OverheadBlock {
	struct Mesh { std::vector<float> pos, nrm, uv, col; std::vector<int> idx; } solid, wire;      // y up; wire: nrm is its direction, uv: side, radius
};
struct Overhead {
	std::map<std::pair<int, int>, OverheadBlock> blocks;       // by BLOCK m
	std::vector<double> masts;                                 // x, y, foot, radius (0: beside a bridge, out of the way)
	int arms = 0, spans = 0, walls = 0, bare = 0;
	double metres = 0;
	static constexpr double BLOCK = 128;
};
// keep: x, y, r of what masts have to stay away from.
Overhead plan_overhead(MapData &d, const std::vector<double> &keep);

} // namespace osmcore
