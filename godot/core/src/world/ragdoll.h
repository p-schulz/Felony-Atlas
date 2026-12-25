// A person who has lost control of their limbs: 13 points held together by sticks (Verlet
// integration), falling over the ground, walls and vehicles of the map.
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
struct Skeleton { V3 at[JOINTS], sole[2]; double look = 0, nod = 0; int key = 0; double curl[2] = { 0.35, 0.35 }, toe[2] = { 0, 0 }, twist[2] = { 0, 0 }; V3 tool{ 1, 0, 0 }; };
// Two bones from a to b, the joint between them bent toward `out`; b comes nearer if it is too far away.
V3 bend(const V3 &a, V3 &b, double l1, double l2, const V3 &out);
Skeleton pose_of(const Person &p, double pace, double time, bool umbrella = false);

class Ragdoll {
public:
	V3 at[JOINTS];
	bool rest = false;

	// Takes over the pose of a person moving at `v`, hit at `hit_h` metres above the ground with
	// the speed `push`; the nearer a joint is to that height, the more of it it gets.
	Ragdoll(const Person &p, double ox, double oy, V3 v, V3 push, double hit_h);
	// cars: what lies in the way. Returns whether anything still moves.
	bool step(double dt, WalkGrid &grid, const std::vector<const Body *> &cars);
	void shove(V3 v, double x, double y, double h, double r);   // a blast
	V3 centre() const { return (at[HIP_L] + at[HIP_R] + at[SHOULDER_L] + at[SHOULDER_R]) * 0.25; }

private:
	struct Stick { int a, b; double len; int kind; };           // 0 rigid, 1 at least, 2 at most
	std::vector<Stick> sticks;
	V3 old[JOINTS];
	double size, left = 0, still = 0, age = 0;
	void tick(double dt, WalkGrid &grid, const std::vector<const Body *> &cars);
};

} // namespace osmcore
