// What the scripts hold on to: vehicles and people. A CarBody or PedBody either belongs to the
// game (made with new()) or points at an agent of the simulation; when that agent leaves the
// simulation, the object keeps the last state and carries on by itself.
#pragma once
#include "../traffic/traffic_sim.h"
#include "../world/ragdoll.h"
#include <memory>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/typed_array.hpp>
#include <unordered_map>

namespace osmcore {

#define OC_PROP(type, name, field) \
	type get_##name() const { return type(field); } \
	void set_##name(type v) { field = v; }

class CarBody : public godot::RefCounted, public AgentHandle {
	GDCLASS(CarBody, godot::RefCounted)
public:
	Body own;
	Vehicle *sim = nullptr;                     // set while the simulation drives it
	Body *b = &own;

	~CarBody() { if (sim) sim->handle = nullptr; }
	void bind_to(Vehicle *v) { sim = v; b = v; v->handle = this; }
	void agent_gone() override { if (sim) { own = *b; sim = nullptr; b = &own; } }

	OC_PROP(int, id, b->id)
	OC_PROP(double, x, b->x) OC_PROP(double, y, b->y) OC_PROP(double, h, b->h) OC_PROP(double, yaw, b->yaw) OC_PROP(double, pitch, b->pitch)
	OC_PROP(double, L, b->L) OC_PROP(double, W, b->W) OC_PROP(double, H, b->H)
	OC_PROP(double, v, b->v) OC_PROP(double, out, b->out) OC_PROP(double, turret_yaw, b->turret_yaw) OC_PROP(double, roll, b->roll)
	OC_PROP(int, rider, b->rider) OC_PROP(double, gait, b->gait) OC_PROP(double, door, b->door) OC_PROP(int, dents, b->dents) OC_PROP(int, glass, b->glass) OC_PROP(int, torn, b->torn) OC_PROP(int, only, b->only) OC_PROP(bool, last, b->last)
	// How one gets in, in metres from its middle: the front door's x, the seat's x, how far it is from the middle,
	// its height, the sill, and 1 for a door on a hinge, 2 for leaves (then also the x of the second door), 0 for none.
	godot::PackedFloat64Array way_in() const;
	// Where a panel sits (0 bonnet, 1, 2 doors, 3 boot, 4, 5 bumpers): forward, to the left, up. Empty: it has none.
	godot::PackedFloat64Array panel(int i) const;
	bool is_two_wheeled() const { return two_wheeled(b->type); }
	OC_PROP(int, brake, b->brake) OC_PROP(int64_t, color, b->color)
	OC_PROP(bool, lights_off, b->lights_off) OC_PROP(bool, police, b->police) OC_PROP(bool, ambulance, b->ambulance) OC_PROP(bool, siren, b->siren) OC_PROP(bool, hazard, b->hazard) OC_PROP(bool, flat, b->flat) OC_PROP(int, service, b->service) OC_PROP(bool, wreck, b->wreck) OC_PROP(bool, rail, b->rail)
	godot::String get_type() const { return type_name(b->type); }
	void set_type(const godot::String &t) { b->type = type_from_name(t.utf8().get_data()); }
	bool is_simulated() const { return sim != nullptr; }
	void settle() { b->settle(); }
	void place(double x, double y, double h, double yaw, double pitch = 0) { b->x = x; b->y = y; b->h = h; b->yaw = yaw; b->pitch = pitch; b->settle(); }
	double distance_to_point(double x, double y) const;
	// Separating push of this outline against another: (push x, push y, normal x, normal y), or an
	// empty array when they are apart. Two more numbers: where they touch.
	static godot::PackedFloat64Array push_apart(double ax, double ay, double ayaw, double aL, double aW, const godot::Ref<CarBody> &o);

	// Game state (nothing here reads it).
	double hp = -1, burn = 0, smoke = 0, hit_at = -9, crime_at = -9, blood_m = 0, track_acc = 0;
	bool curb = false, loose = false, used = false, starter = false, job = false, solid_only = false;
	godot::String where;
	OC_PROP(double, hp, hp) OC_PROP(double, burn, burn) OC_PROP(double, smoke, smoke) OC_PROP(double, hit_at, hit_at) OC_PROP(double, crime_at, crime_at)
	OC_PROP(double, blood_m, blood_m) OC_PROP(double, track_acc, track_acc)
	OC_PROP(bool, curb, curb) OC_PROP(bool, loose, loose) OC_PROP(bool, used, used) OC_PROP(bool, starter, starter) OC_PROP(bool, job, job) OC_PROP(bool, solid_only, solid_only)
	OC_PROP(godot::String, where, where)

protected:
	static void _bind_methods();
};

class PedBody : public godot::RefCounted, public AgentHandle {
	GDCLASS(PedBody, godot::RefCounted)
public:
	Person own;
	Walker *sim = nullptr;
	Person *p = &own;
	double own_ox = 0, own_oy = 0;

	~PedBody() { if (sim) sim->handle = nullptr; }
	void bind_to(Walker *w) { sim = w; p = w; w->handle = this; }
	void agent_gone() override { if (sim) { own = *p; own.halt = false; own.leap = 0; own_ox = sim->ox; own_oy = sim->oy; sim = nullptr; p = &own; } }

	OC_PROP(int, id, p->id) OC_PROP(int, state, p->state) OC_PROP(int, shirt, p->shirt) OC_PROP(int64_t, shirt_hex, p->shirt_hex)
	OC_PROP(double, x, p->x) OC_PROP(double, y, p->y) OC_PROP(double, h, p->h) OC_PROP(double, yaw, p->yaw)
	OC_PROP(double, size, p->size) OC_PROP(double, gait, p->gait) OC_PROP(double, scale, p->scale) OC_PROP(double, burnt, p->burnt) OC_PROP(double, vault, p->vault) OC_PROP(int, motion, p->motion) OC_PROP(double, fall, p->fall) OC_PROP(int, aim, p->aim) OC_PROP(int, arm, p->arm) OC_PROP(double, rest_ahead, p->rest_ahead) OC_PROP(double, rest_up, p->rest_up) OC_PROP(double, rest_out, p->rest_out) OC_PROP(double, pace, p->pace) OC_PROP(double, course, p->course) OC_PROP(bool, air, p->air) OC_PROP(int, move, p->move) OC_PROP(double, strike, p->strike) OC_PROP(int, ride, p->ride) OC_PROP(int, act, p->act) OC_PROP(double, leap, p->leap) OC_PROP(double, into, p->into)
	// How it moves in the simulation, m/s.
	godot::Vector2 going() const { return godot::Vector2(float((p->x - p->px) / DT), float((p->y - p->py) / DT)); }
	double get_ox() const { return sim ? sim->ox : own_ox; }
	double get_oy() const { return sim ? sim->oy : own_oy; }
	void set_ox(double v) { (sim ? sim->ox : own_ox) = v; }
	void set_oy(double v) { (sim ? sim->oy : own_oy) = v; }
	// Limp: from then on a ragdoll moves the body. v: how it moved, push: the blow, hit_h: its height.
	std::unique_ptr<Ragdoll> rag;
	// feet: how long the legs still carry them, s (INF: they reel until they stand again or fall).
	void go_limp(const godot::Vector3 &v, const godot::Vector3 &push, double hit_h, double feet = 0);
	void hit(const godot::Vector3 &push, double hit_h, double feet = 0) { if (rag) rag->hit({ push.x, push.y, push.z }, hit_h, feet); }
	// Someone reeling: 0 still, 1 stands again (and is no longer limp), 2 fell, 3 gets up.
	int step_reel(double dt, const godot::Ref<class OsmMap> &map, const godot::TypedArray<CarBody> &cars);
	// Goes on as the ragdoll of someone else.
	void take(const godot::Ref<PedBody> &o) { if (o.is_valid()) rag = std::move(o->rag); }
	// Whoever fell and lies still begins to get up; goes on in step_reel. False: they do not lie still yet.
	bool rise(const godot::Ref<class OsmMap> &map);
	bool on_feet() const { return rag && rag->up; }
	// Held at a joint (Joint in world/ragdoll.h) and carried to a place; -1 lets go.
	void pull(int joint, const godot::Vector3 &to) { if (rag && joint < JOINTS) rag->pull(joint, { to.x, to.y, to.z }); }
	// The joints in the frame of the map; of someone who reels also their weight, where that would come to rest, and both feet.
	godot::PackedVector3Array bones() const;
	// gravity, muscle, balance (1: as usual), joints, weight: for every ragdoll. What is missing is as usual.
	static void tune(const godot::Dictionary &o);
	static void clips(bool on) { clip_motions = on; }      // people move after the clips, or by formula
	// Something after a clip (Deed, scripts/player/deeds.gd), for so many s; 0: until play(0) or something else. again: also
	// when they are at it already.
	void play(int deed, double secs = 0, bool again = true) { if (!again && playing() == deed) return; p->deed = deed; p->deed_at = clock_now; p->deed_for = secs; }
	int playing() const { return p->deed && (p->deed_for <= 0 || clock_now - p->deed_at < p->deed_for) ? p->deed : 0; }
	static double stride(double pace, int motion) { return stride_rate(pace, motion); }      // radians of gait per metre at size 1
	bool step_limp(double dt, const godot::Ref<class OsmMap> &map, const godot::TypedArray<CarBody> &cars);
	void shove(const godot::Vector3 &v, double x, double y, double h, double r) { if (rag) rag->shove({ v.x, v.y, v.z }, x, y, h, r); }
	bool is_limp() const { return rag != nullptr; }
	bool is_santa() const { return santa(*p); }
	int get_errand() const { return errand(*p); }
	// Someone of the traffic stops for so long, turns to yaw and does something with their hands (aim). False: not now.
	bool stop_for(double secs, int aim, double yaw);
	bool is_stopped() const { return p->halt; }
	static void set_christmas(bool on) { feast = on ? F_XMAS : NO_FEAST; }
	static void set_feast(int i) { feast = i; }
	int get_costume() const { return costume_of(*p); }
	bool is_simulated() const { return sim != nullptr; }
	void place(double x, double y, double h, double yaw) { p->x = p->px = x; p->y = p->py = y; p->h = p->ph = h; p->yaw = p->pyaw = yaw; }

protected:
	static void _bind_methods();
};

// The cars standing around: parked, abandoned, wrecked. Thousands at the curbs, so the queries
// by distance live here.
class CarSet : public godot::RefCounted {
	GDCLASS(CarSet, godot::RefCounted)
public:
	std::vector<godot::Ref<CarBody>> list;
	void add(const godot::Ref<CarBody> &c) { if (c.is_valid()) list.push_back(c); }
	bool has(const godot::Ref<CarBody> &c) const;
	bool erase(const godot::Ref<CarBody> &c);
	int size() const { return int(list.size()); }
	godot::Ref<CarBody> at(int i) const { return i >= 0 && i < int(list.size()) ? list[i] : godot::Ref<CarBody>(); }
	godot::TypedArray<CarBody> near(double x, double y, double r) const;
	godot::TypedArray<CarBody> of(const godot::PackedStringArray &types) const;
	godot::TypedArray<CarBody> wrecks() const;
	godot::TypedArray<CarBody> moved() const;    // the ones no longer at the curb

protected:
	static void _bind_methods();
};

} // namespace osmcore
