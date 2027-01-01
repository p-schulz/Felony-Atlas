// Vehicle shapes and the layout of the painted vehicle atlas (port of
// web/src/traffic/shapes.js). A part is a rounded box, a wheel or a sculpted body, in the vehicle frame:
// x forward from the centre, y up from the road, z to the right. Its cells (sides, front,
// back, top) are atlas indices plus 128 * span; -1 leaves a face untextured.
#pragma once
#include "../traffic/agents.h"

namespace osmcore {

struct VehiclePart {
	enum Mat : uint8_t { Paint, Glass, Dark, Wheel, Tail, Head, Hoop, Alloy, Model, TankHull, TankTurret } mat;   // Wheel: a steel one, Alloy: with spokes, Hoop: a bicycle's
	enum Slot : uint8_t { NoSlot, BodyColour, Cargo, SirenL, SirenR, Sign } slot;
	float x, y, z, sx, sy, sz;
	float cells[4];
	bool turret;
	float tilt = 0;                             // about z, nose up
	int model = -1;                             // a sculpted body (view/models.inc)
	enum Role : uint8_t { Still, Rolls, Steers } role = Still;
};

struct VehicleModel { const char *name; int layer; float L, W, front, back, wheel; };
// Which vehicles drive here: 0 those of today, 1 those of Nocturne (tools/build-deco-cars.py). The same pools of meshes
// hold other bodies then, so every table of measures has a second half.
extern int fleet;
const VehicleModel &model_of(int i);
// The front door of a body, by layer, in its own metres (x forward, y up): from x0 to x1, y0 to y1; above the belt
// its front edge leans back with the windscreen. leaves: two that slide apart, round x0 and x1, half: their half
// width. shaders/body.gdshader has the same numbers. seat: where the driver sits, half way across.
struct DoorShape { float x0, x1, y0, y1, belt, rake; float seat[3]; float half; };
const DoorShape &door_of(int layer);
// What can come off: 0 bonnet, 1, 2 doors, 3 boot or tailgate, 4, 5 bumpers. Where it is, and where it hangs.
struct Panel { float mid[3], hinge[3]; bool gate; };
bool panel_of(int layer, int i, Panel &p);
const int MODEL_COUNT = 13;
// Which body a car has: the police a saloon, the others by their number. What Nocturne keeps in the pools of other names:
enum { D_TAXI = 2, D_LOAD = 3, D_TRAM_MIDDLE = 9, D_BIKE = 10, D_POLICE = 12 };
int car_model(const Body &v);
void vehicle_shape(const Body &v, std::vector<VehiclePart> &out);

} // namespace osmcore
