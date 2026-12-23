// Instance buffers for everything that moves (port of web/src/traffic/view.js): one pool per
// mesh and material, in the layout of a Godot MultiMesh with 3D transforms, colours and custom
// data (12 + 4 + 4 floats per instance). World frame x east, y north, h up -> (x, h, -y).
#pragma once
#include "../traffic/traffic_sim.h"
#include "../world/ragdoll.h"
#include "shapes.h"

namespace osmcore {

struct Mat34 { float m[12]; };                  // row major, translation in the last column

class AgentView {
public:
	enum Pool { P_PAINT, P_CABIN, P_GLASS, P_DARK, P_WHEEL, P_TAIL, P_HEAD, P_HOOP, P_TORSO, P_THIGH, P_SHIN, P_FOOT, P_UPPER, P_FORE, P_SKIN, P_BALL,
		P_HAIR, P_HAIR_LONG, P_HAT, P_BAG, P_SKIRT, P_UMBRELLA, P_LAMP,
		P_BEAM, P_GLARE, P_GLOW, P_SHADOW, P_SIG_POLE, P_SIG_HEAD, POOLS };
	static const char *const POOL_NAMES[POOLS];
	static const int STRIDE = 20;
	struct Buffer { std::vector<float> data; int count() const { return int(data.size() / STRIDE); } };
	Buffer pools[POOLS];

	double cull_x = 0, cull_y = 0, cull_r = 0;  // r 0: draw everything
	double night = 0, time = 0, rain = 0;
	double size = 1;                            // of road vehicles: their L, W, H already have it, their details follow
	bool semantic = false;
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
	void signals(const TrafficGraph &T);        // poles and housings, once
	void finish();                              // after everyone: hands out the lights

	int64_t jacket = 0xff7a1a;                  // of the player
private:
	struct Lit { double d2; Mat34 beam, glow, siren; float glow_rgb[3], siren_rgb[3]; bool head, wail; float real[2][LIGHT_STRIDE], wailing[LIGHT_STRIDE]; };
	std::vector<Lit> lit;
	std::vector<VehiclePart> parts;
	void mounted(const Person &p, const Mat34 &base, double k);
	void dress(const Person &p, const V3 *at, const V3 *sole, const V3 &foot, bool umbrella);
	bool near(double x, double y, double pad) const;
	void push(Pool p, const Mat34 &m, const float *rgb, float a = 1, const float *custom = nullptr);
};

} // namespace osmcore
