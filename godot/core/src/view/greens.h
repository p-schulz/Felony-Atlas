// What grows on the grass of parks, meadows and woods, besides the trees of the map: bushes in groups
// along the edges, ferns, tall grass, wild flowers. Worked out from the ground meshes of a tile, so
// the map package need not know about it; the same place always grows the same.
#pragma once
#include "../world/glb.h"
#include <cstdint>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace osmcore {

enum Green : uint8_t { NO_GREEN, PARK, MEADOW, WOOD, SCRUB };
struct Sprout { float x, y, h, H, R, yaw, n; uint8_t kind, shape; int block, index; };      // x east, y north; n: a number of its own, its sixth is that of the group
struct Greens {
	static constexpr float BLOCK = 48;
	std::vector<Sprout> list;
	struct Block { int kind, shape, count; float x, y; };
	std::vector<Block> blocks;
	std::unordered_map<int64_t, std::vector<int>> cells;       // 2 m
	void sort();                                               // into blocks, once all are there
	static int64_t cell(double x, double y);
};
struct Lawn {
	const std::vector<uint8_t> &verge;     // see OsmMap::verges
	int n; double half;
	const std::unordered_set<int64_t> &busy;                   // metres where something stands or people walk
	float edge(double x, double y) const { const int u = int(x + half), v = int(half - y); return u < 0 || v < 0 || u >= n || v >= n ? 0 : verge[size_t(v) * n + u] / 255.f * 5; }
	static int64_t metre(double x, double y);
	bool clear(double x, double y, int r) const;
};
// seen: places that had their turn, for ground that lies twice.
void sprout(const MeshPart &p, uint32_t tri, Green g, const Lawn &lawn, std::unordered_set<int64_t> &seen, Greens &out);

} // namespace osmcore
