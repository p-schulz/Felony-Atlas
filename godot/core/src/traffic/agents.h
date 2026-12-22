// What moves: the state shared by simulated vehicles, rail cars, and the game's own cars.
#pragma once
#include "../util/jsmath.h"
#include <cstdint>
#include <vector>

namespace osmcore {

enum class VType : uint8_t { Car, Van, Bus, Truck, Tank, Tram, Loco, Coach, Wagon };

struct Body {
	int id = 0;
	VType type = VType::Car;
	double L = 4.5, W = 1.8, H = 1.45;
	uint32_t color = 0xffffff;
	double x = 0, y = 0, h = 0, yaw = 0, pitch = 0;
	double px = 0, py = 0, ph = 0, pyaw = 0, ppitch = 0;    // previous tick, for interpolation
	double v = 0, out = 0;                                  // speed; fading out 0..1.2
	int brake = 0;
	bool rail = false, lights_off = false, last = false, metro = false;
	// Game vehicles only.
	bool police = false, siren = false, wreck = false;
	double turret_yaw = 0, ox = 0, oy = 0, roll = 0;       // roll: leaning on its springs
	void settle() { px = x; py = y; ph = h; pyaw = yaw; ppitch = pitch; }
};

// Told when a simulated agent is about to be destroyed (the game may still hold on to it).
struct AgentHandle { virtual void agent_gone() = 0; protected: ~AgentHandle() = default; };

// Something the traffic has to stop for but does not move itself.
struct Obstacle {
	double x = 0, y = 0, h = 0, yaw = 0, L = 4, W = 2;
	bool has_h = true, rail = false, gate = false;
};

// Pedestrian states.
enum PState { P_WALK = 0, P_WAITING = 1, P_CROSS = 2, P_SIT = 3, P_STAND = 4, P_TO_SEAT = 5, P_FROM_SEAT = 6 };

struct Person {
	int id = 0, state = P_WALK, shirt = 0;
	int64_t shirt_hex = -1;                                 // >= 0: a fixed shirt colour
	int aim = 0;                                            // holds something: 1 in one hand, 2 in both
	double pace = 0;                                        // 0 walking .. 1 running
	double size = 1, gait = 0, scale = 1, fall = 0;
	double x = 0, y = 0, h = 0, yaw = 0, px = 0, py = 0, ph = 0, pyaw = 0;
};

const char *type_name(VType t);
VType type_from_name(const char *name);

} // namespace osmcore
