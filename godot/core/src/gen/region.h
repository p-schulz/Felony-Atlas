// How houses look in a part of the world (regions/*.json, by way of Options::region): which walls, colours and
// roofs they get where the map does not say, and what stands on and before them. Empty: as ever.
#pragma once
#include "kit.h"

namespace osmcore::gen {
struct RegionStyle {
	enum Kind { Tower, Office, Block, Row, House, Shop, Works, KINDS };     // names: see region.cpp
	struct Pick { std::string what; double upto; };
	struct Look {
		std::vector<Pick> walls, roofs, trims;
		std::string roof;                       // "flat", "gabled", "hipped", "mixed"; empty: as it comes
		int lo = 0, hi = 0;                     // storeys where the map has none
		double cornice = 0, tank = 0, stoop = 0, bay = 0, porch = 0;       // the share of houses with such
	};
	Look look[KINDS];
	bool far_signals = false;                   // traffic lights hang beyond the junction
	double poles = 0;                           // of the streets between houses: with wires on wooden poles
	int taxi = 0xe9deb4;
	bool lawns = false;                         // loosely built quarters stand in grass, not on pavement
	std::string signs, cycle;                   // prefix of traffic signs (signs.cpp); material of cycle lanes
	bool name_signs = false;                    // the names of streets at their corners (road_boards.gd)
};
std::shared_ptr<RegionStyle> region_style(const std::string &json);
// storeys 0: the map does not say. attached: wall to wall with another house.
int region_kind(Str type, double storeys, double area, bool attached, bool part);
const std::string &region_pick(const std::vector<RegionStyle::Pick> &l, double dice);
void emit_region(Gen &g, const HeightFn &ground_at);
void emit_name_signs(Gen &g, const HeightFn &surface);
} // namespace osmcore::gen
