// Trees and shrubs: a trunk, branches that reach every part of the crown, and twigs with leaves
// (cards cut out by assets/textures/leaves.png). One mesh per kind and seed in its usual size; the
// city stands instances of it at the places the map package lists.
#pragma once
#include <vector>

namespace osmcore {

enum PlantKind { LINDEN, PLANE, BIRCH, POPLAR, OAK, CHERRY, SPRUCE, PINE, SHRUB, BLOOM, FERN, TUFT, WILD, PALM, PLANT_KINDS };
struct PlantMesh {
	std::vector<float> pos, nrm, uv, col;      // y up; col: number of the twig, how far out in the crown, cell of the sheet (wood: 1), sway
	std::vector<int> idx;
};
// Height and crown radius the mesh has.
void plant_size(int kind, double &H, double &R);
PlantMesh plant(int kind, int seed, bool far);

} // namespace osmcore
