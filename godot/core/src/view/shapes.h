// Vehicle shapes and the layout of the painted vehicle atlas (port of
// web/src/traffic/shapes.js). A part is a box, or the sloped car cabin, in the vehicle frame:
// x forward from the centre, y up from the road, z to the right. Its cells (sides, front,
// back, top) are atlas indices plus 128 * span; -1 leaves a face untextured.
#pragma once
#include "../traffic/agents.h"

namespace osmcore {

struct VehiclePart {
	enum Mat : uint8_t { Paint, Cabin, Glass, Dark, Wheel, Tail, Head, Hoop } mat;   // Hoop: a ring, for spoked wheels
	enum Slot : uint8_t { NoSlot, BodyColour, Cargo, SirenL, SirenR } slot;
	float x, y, z, sx, sy, sz;
	float cells[4];
	bool turret;
	float tilt = 0;                             // about z, nose up
};

void vehicle_shape(const Body &v, std::vector<VehiclePart> &out);

} // namespace osmcore
