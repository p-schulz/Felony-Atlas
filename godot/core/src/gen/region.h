// How houses look in a part of the world (regions/*.json, by way of Options::region): which walls, colours and
// roofs they get where the map does not say, and what stands on and before them. Empty: as ever.
#pragma once
#include "kit.h"

namespace osmcore::gen {
// Stadiums (arenas.cpp; regions/*.json, "arena").
struct ArenaStyle {
	struct Pick { std::string what; double upto; };
	bool known = false;
	std::string roof, cover, trim;              // all, main: over the main stand, gable: on posts with a deep edge, shell: a curved one, none
	std::vector<Pick> walls, drum;              // outside of stands; of halls
	int stripes = 0;                            // seats: 0 blocks here and there in the second colour, 1 in rings, 2 block by block
	bool clear = false, masts = false, ribs = false, lights = false;      // glass at the edge of the roof; masts that carry it; fins outside; floodlights at the corners
};
struct RegionStyle {
	ArenaStyle arena;
	enum Kind { Tower, Office, Block, Row, House, Shop, Works, KINDS };     // names: see region.cpp
	using Pick = ArenaStyle::Pick;
	struct Look {
		std::vector<Pick> walls, roofs, trims, flats;      // flats: of roofs that are flat
		// "flat", "gabled", "hipped", "mixed"; "ridge": along its street; "front": across it, the gable looks at the street; "attic": steep behind every free wall, flat above
		// (Paris); none: as it comes.
		std::vector<Pick> roof;
		double pitch = 0;                       // how high a sloping roof is, by half the depth of the house; 0: as ever
		int lo = 0, hi = 0;                     // storeys where the map has none
		double cornice = 0, tank = 0, stoop = 0, bay = 0, low_bay = 0, porch = 0, door = 0;        // the share of houses with such
		double dormer = 0, turret = 0, boards = 0;          // windows in the roof; a small tower at the corner of two streets; white boards at the corners of wooden walls
		std::vector<Pick> gables, spires;       // gables above the front: "plain", "step", "bell", "none"; roofs of turrets: material, with "dome:" before it a dome
	};
	Look look[KINDS];
	bool far_signals = false;                   // traffic lights hang beyond the junction
	double poles = 0;                           // of the streets between houses: with wires on wooden poles
	int taxi = 0xe9deb4;
	bool lawns = false;                         // loosely built quarters stand in grass, not on pavement
	std::string signs, cycle;                   // prefixes of traffic signs, the first that has it counts (signs.cpp); material of cycle lanes
	bool beacons = false;                       // zebras: globes on striped poles instead of signs
	bool name_signs = false, name_walls = false;            // the names of streets at their corners (road_boards.gd); on the houses, where there are any
};
std::shared_ptr<RegionStyle> region_style(const std::string &json);
// storeys 0: the map does not say. attached: wall to wall with another house.
int region_kind(Str type, double storeys, double area, bool attached, bool part);
const std::string &region_pick(const std::vector<RegionStyle::Pick> &l, double dice);
// The walls a steep attic roof rises from: free ones that the whole house lies behind.
// Also of low roofs of tiles on houses too crooked for a ridge (EAVES).
constexpr double ATTIC = 1.25, EAVES = 4;       // how far it leans back, m
std::vector<size_t> attic_walls(const Gen &g, const Footprint &fp, const Pts &outer, double back = ATTIC);
void emit_region(Gen &g, const HeightFn &ground_at);
void emit_name_signs(Gen &g, const HeightFn &surface);
} // namespace osmcore::gen
