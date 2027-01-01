// Instance buffers for everything that moves (port of web/src/traffic/view.js): one pool per
// mesh and material, in the layout of a Godot MultiMesh with 3D transforms, colours and custom
// data (12 + 4 + 4 floats per instance). World frame x east, y north, h up -> (x, h, -y).
#pragma once
#include "../traffic/traffic_sim.h"
#include "../world/ragdoll.h"
#include "../world/walk_grid.h"
#include "shapes.h"
#include <array>
#include <unordered_map>

namespace osmcore {

struct Mat34 { float m[12]; };                  // row major, translation in the last column

class AgentView {
public:
	enum Pool { P_PAINT, P_GLASS, P_DARK, P_WHEEL, P_TAIL, P_HEAD, P_HOOP, P_ALLOY, P_BODY, P_TANK_HULL = P_BODY + MODEL_COUNT, P_TANK_TURRET, P_PERSON, P_PERSON_HERO, P_PERSON_MID, P_PERSON_FAR, P_SKIRT, P_COAT,
		P_HAIR_CROP, P_HAIR_PARTED, P_HAIR_LONG, P_HAIR_BOB, P_HAIR_BUN, P_HAIR_TAIL, P_HAIR_CURLS, P_HAIR_SWEPT, P_HAIR_SLICK, P_HAIR_AFRO, P_HAIR_BANGS, P_HAIR_RIM, P_BEARD, P_BEARD_LONG, P_MOUSTACHE, P_GLASSES, P_PHONES, P_HAT_BEANIE, P_HAT_CAP, P_HAT_FELT, P_HAT_PEAKED, P_HELMET, P_HAT_FLAT, P_HAT_HARD, P_HAT_WRAP, P_HOOD, P_COLLAR, P_BACKPACK, P_BALL, P_BAG, P_UMBRELLA, P_LAMP,
		P_BEAM, P_GLARE, P_GLOW, P_SHADOW, P_SIG_POLE, P_SIG_HEAD, P_CARRIER,
		// What people hold (Person.arm counts from 1 here), from tools/build-props.py; the last four without being told.
		P_ARM, P_MEGAPHONE = P_ARM + 13, P_BOTTLE = P_ARM + 17, P_PHONE_ = P_ARM + 21, P_CUP, P_HANDBAG, P_BROLLY, POOLS };
	static const char *const POOL_NAMES[POOLS];
	// Somebody who looks the same every time (the story): what is below 0 is left to their number. Colours 0xrrggbb.
	enum { EX_BEARD = 1, EX_LONG = 2, EX_MOUSTACHE = 4, EX_GLASSES = 8, EX_PHONES = 16, EX_HOOD = 32, EX_BACKPACK = 64 };
	struct Look { int face = -1, cut = -1, hair = -1, skin = -1, iris = -1, top = -1, legs = -1, trousers = -1, cap = -1, cap_c = 0x202020, extras = 0, extras_c = 0x17181a, under = -1, neck = 0, fat = -1, skull = -1, skull_n = 0, skull2 = 0, skull2_n = 0; };      // skull: a Skull and per cent of it
	enum Skull { S_NARROW, S_BROAD, S_ROUND, S_LONG, S_SOFT, S_OLD };        // tools/shape-heads.py
	static const int LOOK_NUMBERS = 19;
	std::unordered_map<int, Look> known;
	static const int STRIDE = 20;
	struct Buffer { std::vector<float> data; int count() const { return int(data.size() / STRIDE); } };
	Buffer pools[POOLS];
	// Simpler meshes for the distance, as many levels per pool as the scripts attached ("<pool>@<level>").
	static const int LEVELS = 4;
	Buffer more[LEVELS - 1][POOLS];
	int levels[POOLS] = {};
	// The player's vehicle once more, for its shadow alone, when no other vehicle casts one.
	static const int CASTERS = P_PERSON;
	Buffer cast[CASTERS];
	// People throw their shadows with a plain body: near the camera, and further away.
	Buffer plain[2];
	int casters = 2;                            // vehicles that throw shadows: 0 none, 1 the player's, 2 all

	double cull_x = 0, cull_y = 0, cull_r = 0;  // r 0: draw everything
	double night = 0, time = 0, rain = 0;
	bool held = false;              // the ink look in films: people keep a pose for a moment
	double size = 1;                            // of road vehicles: their L, W, H already have it, their details follow
	int costume = 0;                            // what the player is dressed up as (Costume)
	bool steady = false;                        // sirens shine instead of flashing
	bool semantic = false;
	// People: a row of texels each, 22 bones of three and then what they look like (shaders/person.gdshaderinc).
	static const int LOOKS_AT = 93, ROW = 108;
	std::vector<float> rows;
	V3 eye;                                     // where the camera is
	double fine = 9;                            // m: up to here everything has all its triangles, then level by level fewer (level_at)
	// What the camera sees: five planes that point outward (nx, ny, nz, d in the axes of the engine) or none.
	// shade: where the shadow of something 1 m tall ends, from its top; slack: m around the picture.
	std::vector<std::array<double, 4>> frustum;
	V3 shade;
	double slack = 0;
	double air = 18;                            // degrees C: what people put on when they come into view (dress)
	// How people of another time dress (eras/*.json, "people": dress): 0 as today, 1 Nocturne. Towards the centre of the
	// city, `reach` metres wide, and in the evening they have more to put on.
	int dress_as = 0;
	double reach = 400, evening = 0;
	V3 grip[2];                                 // the player's right fist and where it points, from the feet
	const WalkGrid *ground = nullptr;           // what feet stand on; none: it is level
	bool crew = true;                           // somebody sits at the wheel of what comes next
	// Headlights, tail lights and sirens of the nearest `native` vehicles become real lights of the
	// engine (LIGHT_STRIDE floats each: kind, x, y, h, yaw, half width, range, own); the others
	// throw painted light on the ground.
	enum LightKind { L_HEAD, L_TAIL, L_BRAKE, L_RED, L_BLUE };
	static const int LIGHT_STRIDE = 8;
	int native = 0;
	const Body *own = nullptr;                  // the player's: always the first
	std::vector<float> lights;

	void begin();
	void vehicle(const Body &v, double alpha);
	void person(const Person &p, double alpha, double ox, double oy);
	void limp(const Person &p, const Ragdoll &r);
	void lamps(const TrafficSim &sim);
	void signals(const TrafficGraph &T);        // poles and housings of those in the picture
	void finish();                              // after everyone: hands out the lights

	int64_t jacket = 0xff7a1a;                  // of the player
	// What the services of the country look like (scripts/game/livery.gd). The jackets that the
	// scripts give their people only say who they are; band and badge 0: none.
	struct Outfit { uint32_t top, legs, cap, band, badge; };
	Outfit police{ 0x22345e, 0x1b2233, 0x22345e, 0, 0 }, medic{ 0xe0561f, 0x34405a, 0, 0, 0 }, fire{ 0x2a2c33, 0x24262c, 0xd8dc3a, 0xe6e04a, 0 };
	double hover = 0;                           // m; cars of another time have no wheels and float this high when they are used
	float under[3] = { 0.12f, 0.68f, 1.f };       // the light below them
	bool painted = false;                       // vehicles take the sheet of the country
	enum Tone { RedBlue, Blue, Red };
	int tone_police = RedBlue, tone_others = Blue;      // lamps on the roof
private:
	struct Lit { double d2; Mat34 beam, glow, siren; float glow_rgb[3], siren_rgb[3]; bool head, wail; float real[2][LIGHT_STRIDE], wailing[LIGHT_STRIDE]; };
	std::vector<Lit> lit;
	// What the pictures of a vehicle or a person have to remember from one frame to the next.
	struct Motion { double x, y, yaw, t; double rise = 0.12, risen = 0, spin = 0, v = 0, acc = 0, rate = 0, steer = 0, dive = 0, dive_v = 0, lean = 0, lean_v = 0, blink = 0; int blinks = 0; uint32_t seen = 0; };
	struct Posture { double x, y, t, since = 9; int key = -1; bool slow = false; Skeleton shown, from; double vx = 0, vy = 0, ax = 0, ay = 0, yaw = 0, rate = 0, land = 0, lift[2] = { 0, 0 }, tilt[2][2] = {}, drop = 0; bool air = false; uint32_t seen = 0; };
	std::unordered_map<const Body *, Motion> motions;
	std::unordered_map<const Person *, Posture> postures;
	struct Felt { double air; uint32_t seen; double rich = -1, late = 0; };
	struct Hat { V3 at, v; double turn, tip, t; bool rest; uint32_t seen; };
	std::unordered_map<int, Hat> hats;          // that have come off: they lie where they fell
	bool down = false;                          // who comes next hangs in no pose of their own (limp)
	std::unordered_map<int, Felt> felt;         // per person: nobody changes in front of us
	uint32_t frame = 0;
	const Motion &follow(const Body &v, double x, double y, double yaw, double base);
	void blend(const Person &p, double x, double y, double yaw, Skeleton &s);
	void plant(const Person &p, const V3 &o, double yaw, double k, double dt, Skeleton &s);
	std::vector<VehiclePart> parts;
	bool casting = false;                       // what comes next goes to `cast` too
	void mounted(const Person &p, const Mat34 &base, double k);
	void bay(const Body &v, const DoorShape &D, int layer, int i, const Mat34 &frame);      // and what is under a bonnet that is not there
	void inside(const Body &v, const DoorShape &D, const Mat34 &frame, int side);      // what an open door shows
	void dress(const Person &p, const V3 *at, const V3 *sole, const V3 &foot, bool umbrella, const Skeleton &q);
	bool near(double x, double y, double pad) const;
	bool seen(double x, double y, double h, double tall, double pad) const;
	int level_at(double x, double y, double h) const;
	int level = 0;                              // of what comes next
	void push(Pool p, const Mat34 &m, const float *rgb, float a = 1, const float *custom = nullptr);
};

} // namespace osmcore
