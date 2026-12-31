// What moves: the state shared by simulated vehicles, rail cars, and the game's own cars.
#pragma once
#include "../util/jsmath.h"
#include <cstdint>
#include <vector>

namespace osmcore {

enum class VType : uint8_t { Car, Van, Bus, Truck, Tank, Tram, Loco, Coach, Wagon, Heli, Speedboat, Rowboat, Trailer, Caravan, Motorcycle, Bicycle, Scooter };
const int VTYPES = 17;
inline bool two_wheeled(VType t) { return t >= VType::Motorcycle; }

struct Body {
	int id = 0;
	VType type = VType::Car;
	double L = 4.5, W = 1.8, H = 1.45;
	uint32_t color = 0xffffff;
	double x = 0, y = 0, h = 0, yaw = 0, pitch = 0;
	double px = 0, py = 0, ph = 0, pyaw = 0, ppitch = 0;    // previous tick, for interpolation
	double tx = 0, ty = 0, ptx = 0, pty = 0;                // how far it would get in one tick at the speed it has now, and had then
	bool curved = false;                                    // these are known: between two ticks it moves without a kink
	double v = 0, out = 0;                                  // speed; fading out 0..1.2
	int brake = 0;
	bool rail = false, lights_off = false, last = false, metro = false, electric = false;
	// Game vehicles only.
	bool police = false, ambulance = false, siren = false, wreck = false;
	double door = 0;                                        // the front door (buses, trams: the leaves) on the left (> 0) or right (< 0), how far open: 0 .. 1
	// What crashes did to it. dents: eight places round the body, two bits each: front left, front right, right
	// front, right rear, rear right, rear left, left rear, left front. glass: windscreen 0-3 (1 cracked, 2 gone),
	// 4 rear, 8 left, 16 right. torn: two bits (1 loose, 2 gone) for bonnet, left door, right door, boot, bumpers.
	int dents = 0, glass = 0, torn = 0;
	bool hazard = false;                                    // all its lamps are lit this moment, parked or not (scripts/game/alarms.gd)
	int only = 0;                                           // not a vehicle, but its panel only - 1 lying about
	bool flat = false;                                      // the tyres are gone
	int service = 0;                                        // 1 taxi, 2 fire engine
	double turret_yaw = 0, ox = 0, oy = 0, roll = 0;       // roll: leaning on its springs
	// Two-wheelers: who is on it (0 nobody, 1 someone, 2 the player), and how far it went (pedals).
	int rider = 0;
	double gait = 0;
	void settle() { px = x; py = y; ph = h; pyaw = yaw; ppitch = pitch; ptx = tx; pty = ty; }
	// After a tick of dt seconds.
	void course(double dt) {
		const double dx = x - px, dy = y - py, d = std::sqrt(dx * dx + dy * dy), a = std::atan2(dy, dx) + std::remainder(yaw - pyaw, 2 * PI) / 2;
		curved = d < 6;
		if (d < 1e-4 || !curved) { tx = ty = 0; if (!curved) ptx = pty = 0; return; }
		tx = std::cos(a) * v * dt; ty = std::sin(a) * v * dt;
	}
};

// Told when a simulated agent is about to be destroyed (the game may still hold on to it).
struct AgentHandle { virtual void agent_gone() = 0; protected: ~AgentHandle() = default; };

// Something the traffic has to stop for but does not move itself.
struct Obstacle {
	double x = 0, y = 0, h = 0, yaw = 0, L = 4, W = 2;
	bool has_h = true, rail = false, gate = false;
	double siren = 0;                                       // m/s of a vehicle that comes with one; 0: no siren, or it stands
};

// s: the time the pictures have, set by AgentView for each.
inline double clock_now = 0;
// Pedestrian states.
enum PState { P_WALK = 0, P_WAITING = 1, P_CROSS = 2, P_SIT = 3, P_STAND = 4, P_TO_SEAT = 5, P_FROM_SEAT = 6, P_KNEEL = 7 };

struct Person {
	int id = 0, state = P_WALK, shirt = 0;
	int64_t shirt_hex = -1;                                 // >= 0: a fixed shirt colour
	int aim = 0;                                            // holds something: 1 in one hand, 2 in both, 9 a bat on the shoulder, 3 carries a stretcher, 4 a phone at the ear, 5 films, 6 hands up, 7 waves, 8 beats the air, on fire, 10 shakes a fist, 11 talks, 12 points, 13 speaks through a megaphone
	int arm = 0;                                            // what that is (AgentView::P_ARM, from 1); the player's own is drawn by the scripts
	double rest_ahead = 0.24, rest_up = 0.01, rest_out = 0;  // aim 2: how far ahead of the right hand and above it the left one lies; how much further out the right one is
	double pace = 0;                                        // 0 walking .. 1 running
	int ride = 0;                                           // on a 1 motorcycle, 2 bicycle, 3 e-scooter; 4, 5 in a boat; 6 swims
	double course = 0;                                      // walks this way, seen from where it looks (left positive)
	int move = 0;                                           // 1 a punch with the right, 2 with the left, 3 swings a bat, 4 throws, 5 recoil, 6 pushes with both hands, 7 kicks (standing)
	double strike = 0;                                      // how far that is, 0 .. 1
	// Between the street and a vehicle. 1 sitting down in a seat, 2-4 getting on two wheels (as ride 1-3), 5 a hand on
	// the handle, 6 pulls someone out. into: how far, 0 .. 1. 1-4: negative when the vehicle is on their right.
	int act = 0;
	double into = 0;
	bool air = false;                                       // jumping or falling
	double vault = 0;                                       // a jump at a run: how far it is, 0 .. 1; negative when the right leg leads
	int motion = 0;                                         // 1 walks by formula, 2 after the clips, 0 as everyone (clip_motions)
	// Something they do once or for a while, after an animated clip (Clip in world/motions.h; 0: nothing). It began at
	// deed_at (of `clock_now`) and takes deed_for s; 0: until something else comes. Whoever walks does it with the arms alone.
	int deed = 0;
	double deed_at = 0, deed_for = 0;
	bool halt = false;                                      // stopped on the way: stands, whatever the state says
	double leap = 0, leap_x = 0, leap_y = 0;                // jumps aside: 1 .. 0 while it lasts; which way, seen from where they look
	double burnt = 0;                                       // charred, 0 .. 1
	double size = 1, gait = 0, scale = 1, fall = 0;
	double x = 0, y = 0, h = 0, yaw = 0, px = 0, py = 0, ph = 0, pyaw = 0;
};

// What is being celebrated (Seasons.ORDER in scripts/world/seasons.gd, counted from 1; 0: nothing), and who dresses up for it.
enum Feast { NO_FEAST, F_NEWYEAR, F_CARNIVAL, F_EASTER, F_MIDSUMMER, F_FAIR, F_HALLOWEEN, F_THANKS, F_XMAS };
enum Costume { C_NONE, C_SANTA, C_WITCH, C_SKELETON, C_GHOST, C_PUMPKIN, C_DEVIL, C_CLOWN, C_JESTER, C_BUNNY, C_EARS, C_PARTY, C_FLOWERS, C_TRACHT, C_PILGRIM, C_TURKEY };
inline int feast = NO_FEAST;
inline bool santa(const Person &p) { return feast == F_XMAS && p.id >= 0 && (!p.ride || p.ride == 3) && (uint32_t(p.id + 7) * 2654435761u >> 9) % 50 == 0; }
inline int costume_of(const Person &p) {
	if (!feast || p.id < 0 || p.ride == 1 || p.ride == 2) return C_NONE;
	if (feast == F_XMAS) return santa(p) ? C_SANTA : C_NONE;
	uint32_t h = uint32_t(p.id + 53) * 2246822519u;
	h = (h ^ (h >> 13)) * 3266489917u; h ^= h >> 16;
	const int d = int(h % 100), e = int((h >> 8) % 6);
	static const int SCARY[] = { C_WITCH, C_SKELETON, C_GHOST, C_PUMPKIN, C_DEVIL, C_SKELETON }, MERRY[] = { C_CLOWN, C_JESTER, C_CLOWN, C_BUNNY, C_WITCH, C_DEVIL };
	switch (feast) {
		case F_NEWYEAR: return d < 45 ? C_PARTY : C_NONE;
		case F_CARNIVAL: return d < 60 ? MERRY[e] : d < 75 ? C_PARTY : C_NONE;
		case F_EASTER: return d < 3 ? C_BUNNY : d < 18 ? C_EARS : C_NONE;
		case F_MIDSUMMER: return d < 45 ? C_FLOWERS : C_NONE;
		case F_FAIR: return d < 50 ? C_TRACHT : C_NONE;
		case F_HALLOWEEN: return d < 55 ? SCARY[e] : C_NONE;
		case F_THANKS: return d < 12 ? C_PILGRIM : d < 14 ? C_TURKEY : C_NONE;
	}
	return C_NONE;
}

// Half of the passers-by are women. What the scripts bring along: by id too, except for the player.
inline bool woman(const Person &p) { return (p.id >= 0 || p.id < -6000) && !santa(p) && (uint32_t(p.id + 7) * 2654435761u >> 16) & 1; }
// What passers-by are busy with, all day: 0 nothing, 1 on the phone, 2 smoking, 3 shopping bags, 4 a cup of coffee.
inline int errand(const Person &p) {
	if (p.id < 0 || p.ride || p.state == P_SIT || p.state == P_KNEEL || santa(p)) return 0;
	uint32_t h = uint32_t(p.id + 31) * 2246822519u;
	h = (h ^ (h >> 13)) * 3266489917u; h = (h ^ (h >> 16)) % 100;
	return h < 9 ? 1 : h < 15 ? 2 : h < 32 ? 3 : h < 37 ? 4 : 0;
}
// How fast the legs go round, radians per metre at size 1: long strides at a run.
// Runners after the clips take fewer and longer ones (tools/build-motions.py has the same lengths).
inline bool clip_motions = true;
inline bool clipped(int motion) { return motion ? motion == 2 : clip_motions; }
inline double stride_rate(double pace, int motion = 0) { return clipped(motion) ? 2 * 3.14159265358979 / (1.366 + 1.934 * pace) : 4.6 - 1.7 * pace; }

// Rental e-scooters come in a few colours.
inline uint32_t scooter_colour(int id) { static const uint32_t C[] = { 0x9be022, 0x19c7c1, 0xff5a1f }; return C[uint32_t(id) % 3]; }

const char *type_name(VType t);
VType type_from_name(const char *name);

} // namespace osmcore
