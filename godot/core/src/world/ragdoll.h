// A person who has lost control of their limbs: 13 points, each as heavy as the part of the body
// around it, held together by sticks and joint limits (Verlet integration), falling over the ground,
// walls and vehicles of the map. Before that they may still be on their feet: muscles pull the points
// toward a pose that keeps its balance, one step after the other, until it is found or lost.
#pragma once
#include "../traffic/agents.h"
#include "walk_grid.h"

namespace osmcore {

struct V3 {
	double x = 0, y = 0, z = 0;                 // east, north, up
	V3 operator+(const V3 &o) const { return { x + o.x, y + o.y, z + o.z }; }
	V3 operator-(const V3 &o) const { return { x - o.x, y - o.y, z - o.z }; }
	V3 operator*(double k) const { return { x * k, y * k, z * k }; }
	double dot(const V3 &o) const { return x * o.x + y * o.y + z * o.z; }
	V3 cross(const V3 &o) const { return { y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x }; }
	double len() const { return std::sqrt(dot(*this)); }
	V3 unit() const { const double l = len(); return l > 1e-9 ? *this * (1 / l) : V3{ 0, 0, 1 }; }
};

// Left before right.
enum Joint { HEAD, SHOULDER_L, SHOULDER_R, HIP_L, HIP_R, ELBOW_L, ELBOW_R, HAND_L, HAND_R, KNEE_L, KNEE_R, FOOT_L, FOOT_R, JOINTS };
// Where the joints of a person of size 1 are, in x forward, y left, z up from the ground: walking
// or running (gait, pace), waiting, sitting, aiming. sole: which way the feet's upper sides face.
// look: how far the head is turned to the left, nod: down. key: which posture this is (a change is blended).
// curl: how far the fingers are bent, toe: how far the toes are (up from the sole), twist: the palm turned inward;
// tool: where something in the right hand points to.
// point: the index finger stretched out, trigger: bent round one. jaw: how far the mouth is open, smile: corners up or down,
// brow: up (surprised) or down (angry); all about -1 .. 1.
struct Skeleton { V3 at[JOINTS], sole[2]; double look = 0, nod = 0; int key = 0; double curl[2] = { 0.35, 0.35 }, toe[2] = { 0, 0 }, twist[2] = { 0, 0 }, point[2] = { 0, 0 }, trigger[2] = { 0, 0 }, jaw = 0, smile = 0, brow = 0; V3 tool{ 1, 0, 0 }; V3 palm[2]{}; };
// palm: which way the palms face, in place of twist; as long as that counts (0 .. 1).
// Two bones from a to b, the joint between them bent toward `out`; b comes nearer if it is too far away.
V3 bend(const V3 &a, V3 &b, double l1, double l2, const V3 &out);
// Person::aim, only for pictures (tests/art.gd, scene=glance).
enum { LOOKS_BACK = 20, HOLDS_HAND, PASSES_BY };
Skeleton pose_of(const Person &p, double pace, double time, bool umbrella = false);

// For playing around with (the test site): the same for everyone.
struct Tuning { double gravity = 1, muscle = 1, balance = 1; bool joints = true, weight = true; };

class Ragdoll {
public:
	static inline Tuning tune;
	V3 at[JOINTS];
	bool rest = false;
	bool up = false;                            // reeling, still on their feet
	int steps = 0;                              // taken to keep the balance

	// Takes over the pose of a person moving at `v`, hit at `hit_h` metres above the ground with
	// the speed `push`; the nearer a joint is to that height, the more of it it gets.
	// feet: for how many seconds the legs still carry them (0: not at all, INFINITY: until they fall).
	Ragdoll(const Person &p, double ox, double oy, V3 v, V3 push, double hit_h, double feet = 0);
	// Hit once more.
	void hit(V3 push, double hit_h, double feet = 0);
	// cars: what lies in the way. Returns whether anything still moves.
	bool step(double dt, WalkGrid &grid, const std::vector<const Body *> &cars);
	void shove(V3 v, double x, double y, double h, double r);   // a blast
	V3 centre() const { return (at[HIP_L] + at[HIP_R] + at[SHOULDER_L] + at[SHOULDER_R]) * 0.25; }
	bool steady() const { return up && found > 0.15; }          // the balance is back
	V3 stands() const { return up ? V3{ mass.x, mass.y, (plant[0].z + plant[1].z) * 0.5 - 0.075 * size } : rising ? spot : centre(); }
	// Whoever lies still gets up again: onto hands and knees or by sitting up, whichever way they
	// lie. look: where they face in the end (NAN: wherever that leaves them). False: not lying still.
	bool rise(double look, WalkGrid &grid);
	bool rising = false;
	double facing = 0;
	bool risen() const { return rising && rose >= 1; }
	V3 speed(int i) const { return (at[i] - old[i]) * 180; }
	static double kilos(int joint);             // of someone who weighs 75 kg
	// Something hard at a joint: moved by `by`, its speed changed by `dv`.
	void bump(int i, V3 by, V3 dv) { at[i] = at[i] + by; old[i] = old[i] + by - dv * (1.0 / 180); if (rest) { rest = false; still = age = 0; } }
	double girth(int joint) const;              // how thick the body is there
	// Someone holds a point and carries it to `to`; the rest hangs on it (-1: lets go).
	void pull(int joint, V3 to) { if (joint >= 0 && held < 0) grip = at[joint]; held = joint; goal = to; if (joint >= 0) { up = rest = rising = false; still = age = 0; } }
	V3 weight() const { return mass; }
	V3 stops() const { return mass + vel * std::sqrt(0.95 * size / (9.81 * std::max(0.05, tune.gravity))); }       // where the balance would come to rest
	V3 foot(int k) const { return plant[k]; }
	V3 sole(int k) const;                       // where the upper side of a foot faces

private:
	struct Stick { int a, b; double len; int kind; };           // 0 rigid, 1 at least, 2 at most
	std::vector<Stick> sticks;
	V3 old[JOINTS];
	double size, yaw, left = 0, still = 0, age = 0;
	int id;
	// On their feet: the centre of mass as a pendulum over the supporting foot.
	V3 mass, vel, plant[2], from, to, lean, tip, aims[JOINTS];
	double legs = 0, feet_t = 0, swing = 0, flail = 0, tall = 0, found = 0, hurt[JOINTS] = {};
	int held = -1;
	V3 grip, goal;
	int moves = -1, last = -1;                  // which foot is in the air, which was
	bool aimed = false;
	// Getting up.
	V3 spot, lay[JOINTS];
	double rose = 0, turn = 0;
	bool prone = false;
	void get_up(double dt, WalkGrid &grid);
	void muscles(const V3 *aim, const V3 &drift, double dt, double soft);
	void tick(double dt, WalkGrid &grid, const std::vector<const Body *> &cars);
	void balance(double dt, WalkGrid &grid);
	void blow(V3 push, double hit_h, double ground);
	void limits();
	double limit(int kind, int k) const;
};

} // namespace osmcore
