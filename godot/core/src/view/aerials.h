// What stands on the roofs near the view: television aerials and dishes on homes, masts with panels of
// the telephone companies on higher flat roofs, now and then a lattice tower with drums and a red light.
#pragma once
#include "fronts.h"
#include <functional>

namespace osmcore {

struct AerialCount { int homes = 0, dishes = 0, cells = 0, towers = 0; std::vector<float> solid; };      // solid: x, z, top of what one cannot walk through
// keep: x, z of what needs room around it (helicopters). walls: of one tile. roof(x, z): m up to the roof there, NaN: no house. ground(x, z): of the street.
void build_aerials(const Fronts &walls, const std::function<double(double, double)> &roof, const std::function<double(double, double)> &ground, const std::vector<float> &keep, FrontMesh &out, AerialCount &n);

} // namespace osmcore
