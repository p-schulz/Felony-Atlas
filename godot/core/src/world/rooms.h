// Rooms: whatever has a floor, walls and a height, seen from above without its ceiling. A plan is a
// list of slabs; one that comes later in the same storey is painted over the earlier ones. Where a
// slab meets nothing there is a wall up to its ceiling, where it meets another there is an opening
// as high as both have in common. Stations, shops, offices and halls are made of this
// (scripts/world/rooms.gd); the geometry is in bind/rooms_gd.cpp, this part answers who can walk where.
#pragma once
#include <cmath>
#include <cstdint>
#include <unordered_map>
#include <vector>

namespace osmcore {

struct RoomSlab {
	struct P3 { double x, y, z; };
	std::vector<P3> poly;                   // counter-clockwise; z unused
	std::vector<P3> line;                   // its floor: one point: level; two: a ramp from the first to the second; more: that of the nearest point of this line
	double tall = 3;                        // from the floor to the ceiling (level: of the higher end of a ramp)
	double ceil = NAN;                      // or its height
	int storey = 0;
	bool link = false;                      // stairs: open to other storeys
	bool rail = false;                      // nobody steps off its sides
	bool pit = false;                       // cut into the street
	double x0 = 0, y0 = 0, x1 = 0, y1 = 0;

	double floor(double x, double y) const {
		if (line.size() == 1) return line[0].z;
		double best = 1e300, z = 0;
		for (size_t i = 0; i + 1 < line.size(); i++) {
			const P3 &a = line[i], &b = line[i + 1];
			const double dx = b.x - a.x, dy = b.y - a.y, l = dx * dx + dy * dy;
			const double t = l > 0 ? std::fmax(0, std::fmin(1, ((x - a.x) * dx + (y - a.y) * dy) / l)) : 0;
			const double ex = a.x + dx * t - x, ey = a.y + dy * t - y, d = ex * ex + ey * ey;
			if (d < best) { best = d; z = a.z + (b.z - a.z) * t; }
		}
		return z;
	}
	double top(double x, double y) const { return std::isnan(ceil) ? floor(x, y) + tall : ceil; }
	bool has(double x, double y) const {
		if (x < x0 || x > x1 || y < y0 || y > y1) return false;
		bool in = false;
		for (size_t i = 0, j = poly.size() - 1; i < poly.size(); j = i++) if ((poly[i].y > y) != (poly[j].y > y) && x < (poly[j].x - poly[i].x) * (y - poly[i].y) / (poly[j].y - poly[i].y) + poly[i].x) in = !in;
		return in;
	}
	void bounds() { x0 = y0 = 1e300; x1 = y1 = -1e300; for (const P3 &p : poly) { x0 = std::fmin(x0, p.x); x1 = std::fmax(x1, p.x); y0 = std::fmin(y0, p.y); y1 = std::fmax(y1, p.y); } }
	bool open_to(const RoomSlab &o) const { return storey == o.storey || link || o.link; }
};
struct RoomBox { double x, y, yaw, hl, hw, z0, z1; };

// One plan with an index of what is where.
struct RoomPlan {
	static constexpr double C = 4;
	std::vector<RoomSlab> slabs;
	std::vector<RoomBox> boxes;
	std::unordered_map<int64_t, std::vector<int>> at, box_at;
	static int64_t key(double x, double y) { return int64_t(std::floor(x / C)) * 1000003 + int64_t(std::floor(y / C)); }
	void index();
	// The slab of every storey at a point, uppermost painted ones only.
	void owners(double x, double y, std::vector<int> &out) const;
	int under(double x, double y, double h, double climb) const;       // the slab one stands on, -1: none
	bool solid(double x, double y, double h, double head, double rad) const;
};

class Rooms {
public:
	std::unordered_map<int, RoomPlan> plans;
	bool pits = false;
	void put(int id, RoomPlan &&p) { p.index(); plans[id] = std::move(p); count(); }
	void drop(int id) { plans.erase(id); count(); }
	double height(double x, double y, double ref, double climb) const;          // NaN: no room there
	// 1 blocked, 0 free, -1: no room there
	int blocked(double x, double y, double h, double head, double step, double rad) const;
	double brink(double x, double y) const;                                     // the street around it, NaN likewise
	double pit(double x, double y) const;                                       // the floor of a stairwell in the street, else NaN
private:
	void count() { pits = false; for (auto &[k, p] : plans) for (const RoomSlab &s : p.slabs) pits = pits || s.pit; }
};

} // namespace osmcore
