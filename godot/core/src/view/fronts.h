// What stands out from the facades: sills, ledges, balconies, air conditioners, awnings, pipes.
// The windows themselves are painted (tools/paint/paint.cpp) and placed by the shader; this works out
// the same bays and storeys and puts solid things where the pictures have them, for any size of people.
#pragma once
#include <cstdint>
#include <unordered_map>
#include <vector>

namespace osmcore {

struct Front {                             // a rectangular piece of wall, x and z as in Godot
	float a[3], b[3];                      // its lower corners, bays count from a to b
	float tall;                            // m
	float n[2];                            // out of the wall
	float U, V0, V1;                       // bays; storeys at the lower and upper edge, as the shader counts
	int many_u, many_v;                    // whole bays and storeys, 0: does not matter
	int8_t layer[7];                       // pictures: four for the storeys, three for the ground floor (Pic)
	uint8_t wall, hash, home;              // kind of wall; as in CUSTOM0; 0 nobody lives here, 1 a flat or two, 2 flats
	bool raised, shop, listed = false;     // listed: nobody screws anything onto it
};
enum Pic { RES_PLAIN, RES_OLD, RES_SHUTTER, RES_BALCONY, BRICK_RED, BRICK_YELLOW, DARK_STRIP, DARK_LOFT, CONC_RIBBON, CONC_PANEL, OFFICE_GLASS, OFFICE_STONE, OFFICE_METAL, SHED_SHEET, SHED_PANEL, GROUND_HOUSE, GROUND_SHOP_A, GROUND_SHOP_B,
	TIMBER, ASHLAR, CLAPBOARD, MODERN, STUCCO, GROUND_STONE };
// A door the map knows of. kind: 0 of a flat house, 1 the main one, 2 for staff, 3 of a garage, 4 of glass.
struct Door { float x, y, z, nx, nz; uint8_t kind; float wide; uint8_t hash; };

struct Fronts {
	std::vector<Front> list;
	std::vector<Door> doors;
	// What is in the way of a balcony: walls, stairs, bridges, billboards. Half metres -> from, to.
	std::unordered_map<int64_t, std::pair<float, float>> solid;
	// What is usual in the country (regions/*.json, "fronts"): how many more or fewer fire escapes and coolers;
	// then the share of houses with balconies along the whole second and last floor, with rails before the
	// windows, with a small balcony at every window, with shutters, with washing out, with awnings on balconies.
	struct Habits { float escapes = 1, coolers = 1, galleries = 0, rails = 0, balconettes = 0, shutters = 0, washing = 0, sunshades = 0; } habits;
	void block(float x, float z, float lo, float hi);
	bool free(float x, float z, float lo, float hi) const;
};

struct FrontMesh {
	// COLOR: as painted (not linear); a: Stuff / 15.
	std::vector<float> pos, nrm, uv;
	std::vector<uint8_t> col;
	std::vector<int32_t> idx;
	int balconies = 0, boxes = 0, escapes = 0, gates = 0;
};
enum Stuff { PLAIN_STUFF, BARS, GLASS, SLATS, FAN, CLOTH, PLANTS, BOARDS, METAL };

// signs: x, z of every shop sign nearby; no awnings there.
// small: what nobody sees from afar (sills, pipes, pots, steps), so that it can be left out there.
void build_fronts(const Fronts &f, const std::vector<float> &signs, float size, FrontMesh &out, FrontMesh &small);

} // namespace osmcore
