// Vehicle shapes and the layout of the painted vehicle atlas (port of
// web/src/traffic/shapes.js). A part is a rounded box, a wheel or a sculpted body, in the vehicle frame:
// x forward from the centre, y up from the road, z to the right. Its cells (sides, front,
// back, top) are atlas indices plus 128 * span; -1 leaves a face untextured.
#pragma once
#include "../traffic/agents.h"

namespace osmcore {

struct VehiclePart {
	enum Mat : uint8_t { Paint, Glass, Dark, Wheel, Tail, Head, Hoop, Alloy, Model } mat;   // Wheel: a steel one, Alloy: with spokes, Hoop: a bicycle's
	enum Slot : uint8_t { NoSlot, BodyColour, Cargo, SirenL, SirenR, Sign } slot;
	float x, y, z, sx, sy, sz;
	float cells[4];
	bool turret;
	float tilt = 0;                             // about z, nose up
	int model = -1;                             // a sculpted body (view/models.inc)
	enum Role : uint8_t { Still, Rolls, Steers } role = Still;
};

struct VehicleModel { const char *name; int layer; float L, W, front, back, wheel; };
extern const VehicleModel MODELS[];
const int MODEL_COUNT = 13;
// Which body a car has: the police a saloon, the others by their number.
int car_model(const Body &v);
void vehicle_shape(const Body &v, std::vector<VehiclePart> &out);

} // namespace osmcore
