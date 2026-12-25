// Street furniture and props that came loose: rigid bodies that vehicles push, topple and break.
// The ground is the walk grid's; contacts are the outermost corners of the mesh.
#pragma once
#include "ragdoll.h"

namespace osmcore {

// What can come loose, by the class of its feature in the map.
struct PropKind {
	const char *name;
	double mass;                               // kg, of one piece where it is several
	double need;                               // m/s: slower vehicles are stopped by it
	double burst;                              // m/s: a harder blow breaks it, 0 never
	int style;                                 // see below
	int sound;                                 // 0 wood, 1 light metal, 2 heavy metal, 3 glass, 4 plastic
};
enum PropStyle { PROP_PLAIN = 0, PROP_UNITS = 1, PROP_BOARDS = 2, PROP_GLASS = 4 };       // stands as several pieces; breaks to boards; to shards
extern const PropKind PROP_KINDS[];
int prop_kind(const std::string &feature);     // "prop:bench" -> index, -1 for what stays put

struct LooseBody {
	int id = 0, kind = 0;
	V3 p, v, w;                                // centre (x east, y north, z up), velocity, spin
	double q[4] = { 1, 0, 0, 0 };              // w, x, y, z
	double mass = 10, burst = 0;
	V3 half, inv;                              // half extents, inverse inertia in its own frame
	std::vector<V3> pts;                       // contact points in its own frame
	double age = 0, still = 0, pin = 0, floor = 0;
	bool rest = false, broke = false;
	bool stacks = false, on = false;           // a box that others can lie on; lies on one
	void axes(V3 (&a)[3]) const;
	void set_yaw(double yaw);
	void set_box(const V3 &half, double mass);
	void kick(const V3 &j, const V3 &r);       // impulse at r from the centre
	V3 spin_of(const V3 &torque) const;        // inverse inertia x torque
};

// A vehicle that pushes. dv, dspin: what it gets back.
struct Pusher {
	double x = 0, y = 0, yaw = 0, L = 4, W = 2, h = 0, H = 1.5, vx = 0, vy = 0, spin = 0;
	double mass = 0;                           // 0: nothing stops it (the simulated traffic)
	double dvx = 0, dvy = 0, dspin = 0;
};
struct Knocked { double x, y, h, speed; int kind; bool broke; };

class LooseSim {
public:
	std::vector<LooseBody> bodies;
	std::vector<Knocked> hits;                 // blows since the game last looked
	std::vector<Ragdoll *> people;             // whoever may fall over something, for the next step

	void step(double dt, WalkGrid &grid, std::vector<Pusher> &cars);
	void blast(double x, double y, double h, double r, double speed);
	double random() { seed = seed * 1664525u + 1013904223u; return (seed >> 8) / 16777216.0; }

private:
	uint32_t seed = 12345;
	void push(Pusher &c, LooseBody &b);
	void tick(LooseBody &b, double dt, WalkGrid &grid);
	void meet(LooseBody &a, LooseBody &b);
	void trip(LooseBody &b, Ragdoll &r);
};

} // namespace osmcore
