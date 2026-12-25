// OsmLoose: props that were hit. Takes them out of the city's meshes, breaks them up and moves
// the pieces (world/loose.h); the scripts draw one mesh per piece.
#pragma once
#include "../world/loose.h"
#include "traffic_gd.h"

namespace osmcore {

class OsmLoose : public godot::RefCounted {
	GDCLASS(OsmLoose, godot::RefCounted)
public:
	// An entry of OsmMap.take_fallen() of the kind "prop". blast: m/s it is thrown with.
	void take(const godot::Ref<OsmMap> &map, const godot::Dictionary &fallen);
	// cars: x, y, yaw, L, W, h, H, vx, vy, spin, mass per vehicle; returns dvx, dvy, dspin for
	// each. The simulated traffic pushes too, but nothing stops it.
	godot::PackedFloat64Array step(double dt, const godot::Ref<OsmMap> &map, const godot::Ref<OsmTraffic> &traffic, const godot::PackedFloat64Array &cars);
	// People who may fall over what lies there, for the next step.
	void people(const godot::TypedArray<PedBody> &list) { sim.people.clear(); for (int64_t i = 0; i < list.size(); i++) { const godot::Ref<PedBody> o = list[i]; if (o.is_valid() && o->rag) sim.people.push_back(o->rag.get()); } }
	// A wooden box: size along, across, up. The scripts draw it. Returns its id.
	int put_box(const godot::Vector3 &foot, double yaw, const godot::Vector3 &size, double mass);
	// Changes the speed at a point (map frame) by dv as far as `kilos` behind it can.
	void hit(int id, const godot::Vector3 &at, const godot::Vector3 &dv, double kilos);
	void pull(int id, const godot::Vector3 &to);              // carried there; call it every frame
	void blast(double x, double y, double h, double r, double speed) { sim.blast(x, y, h, r, speed); }
	// Pieces that appeared since the last call: [id, ArrayMesh, ...]; and ids of those that broke or were cleared.
	godot::Array take_new();
	godot::PackedInt32Array take_gone();
	godot::PackedInt32Array awake() const;
	godot::Transform3D transform(int id) const;
	// Blows since the last call: x, y, h, speed, sound, broke. Pieces faster than `speed`: x, y, h, vx, vy, mass.
	godot::PackedFloat64Array take_hits();
	godot::PackedFloat64Array flying(double speed) const;
	// Clears old pieces further than r from (x, y), and the oldest beyond `most`.
	void trim(double x, double y, double r, double age, int most);
	void clear();
	int count() const { return int(sim.bodies.size()); }

protected:
	static void _bind_methods();

private:
	LooseSim sim;
	std::unordered_map<int, Soup> soups;       // by body, in its own frame (x forward, y left, z up)
	std::vector<int> fresh;
	godot::PackedInt32Array gone;
	int next = 1;
	LooseBody *find(int id) { for (LooseBody &b : sim.bodies) if (b.id == id) return &b; return nullptr; }
	LooseBody &add(Soup &&s, int kind, double mass, const V3 &p, double yaw);
	void split(size_t index, bool units);
	void drop(size_t index);
};

} // namespace osmcore
