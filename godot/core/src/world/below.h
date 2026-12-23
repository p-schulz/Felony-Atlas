// What lies under the streets: tunnels as one flat level far below the map (h = DEPTH), so that
// the height alone tells who is down there. A field of distances to the wall, 1 m apart; walls
// follow its zero line. Only what can be reached from an entrance is kept.
#pragma once
#include <cstdint>
#include <vector>

namespace osmcore {

struct BelowMesh { std::vector<float> pos, nrm, col; };      // col: light, kind (see below.gdshader), distance to the wall, 1

class Below {
public:
	static constexpr double DEPTH = -60, HEIGHT = 3.7, EDGE = -40, CHUNK = 48;
	struct Seg { double ax, ay, bx, by, r; };
	int n = 0;
	double half = 0;
	void build(double half_, const std::vector<Seg> &segs, const std::vector<double> &starts);
	double wall(double x, double y) const;                     // > 0: inside, metres to the wall
	std::vector<BelowMesh> mesh(const std::vector<std::vector<double>> &rails) const;
	std::vector<double> lamps;                                 // x, y
private:
	std::vector<float> f;
};

} // namespace osmcore
