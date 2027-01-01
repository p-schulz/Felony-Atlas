// OsmTraffic: the traffic simulation for the scripts. OsmAgentView: fills the MultiMeshes with
// everything that moves.
#pragma once
#include "../view/agent_view.h"
#include <cstring>
#include "agents_gd.h"
#include "map_gd.h"
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/classes/multi_mesh.hpp>
#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/image_texture.hpp>

namespace osmcore {

class OsmTraffic : public godot::RefCounted {
	GDCLASS(OsmTraffic, godot::RefCounted)
public:
	godot::Ref<OsmMap> map;                     // keeps the graph alive
	std::unique_ptr<TrafficSim> sim;

	// options: motorcycles, scooters (shares, 0), bicycles (per km, 0), jams (off), parked (boxes), seed, vehicle_density, ped_density, jaywalk, warmup, focus_x, focus_y, focus_r, size
	bool setup(const godot::Ref<OsmMap> &m, const godot::Dictionary &options);
	// Several players (docs/multiplayer-plan.md). others: x, y, r, r_in of each; mirror: this is the host's
	// traffic, which arrives by take(); note: what the scripts take out, frighten or drive is written down for
	// orders(): [{ "do": ... }].
	void set_others(const godot::PackedFloat64Array &a);
	void set_mirror(bool on) { if (sim) { sim->set_mirror(on); prune(); } gone.clear(); noted.clear(); }
	bool is_mirror() const { return sim && sim->mirror; }
	bool take(const godot::PackedByteArray &b);
	void set_note(bool on) { note = on; noted.clear(); }
	godot::Array orders() { godot::Array a = noted; noted = godot::Array(); return a; }
	bool drop_agent(int id, bool man);           // without writing it down; false: not there
	godot::Ref<CarBody> vehicle_by_id(int id) { Vehicle *v = sim ? sim->find_vehicle(id) : nullptr; return v ? body(v) : godot::Ref<CarBody>(); }
	godot::Ref<PedBody> ped_by_id(int id) { Walker *w = sim ? sim->find_ped(id) : nullptr; return w ? person(w) : godot::Ref<PedBody>(); }
	int step(double dt) { for (auto it = gone.begin(); it != gone.end();) if ((it->second -= dt) <= 0) it = gone.erase(it); else ++it;
		 const int n = sim ? sim->step(dt) : 0; prune(); return n; }
	double alpha() const { return sim ? sim->alpha() : 1; }
	void set_focus(double x, double y, double r, double r_in) { if (sim && !sim->mirror) sim->set_focus(x, y, r, r_in); }
	// Shares of the usual traffic and people, by the hour; what is out of sight changes first.
	void set_density(double cars, double walkers) { if (sim) { sim->o.vehicle_density = cars; sim->o.ped_density = walkers; } }
	// Closes the block at (x, y) to traffic: { line, gates: [{ x, y, h, yaw }] }, or {} if that
	// would leave someone without a way.
	godot::Dictionary close_street(double x, double y, double least, double most);
	bool force_signals(double x, double y, double r, int state, double secs);
	godot::PackedFloat32Array junctions();
	void open_streets() { if (sim) sim->open_all(); }
	godot::Array jams(double least) const;                                       // [{ level, line }]
	void reseed() { if (sim && !sim->mirror) { sim->reseed(); prune(); } }
	void set_size(double k) { if (sim && k > 0) sim->set_size(k); }
	void close_seats(double x, double y, double r) { if (sim) sim->close_seats(x, y, r); }
	int vehicle_count() const { return sim ? int(sim->vehicles.size()) : 0; }
	int ped_count() const { return sim ? int(sim->peds.size()) : 0; }
	int rail_count() const { return sim && sim->rail ? int(sim->rail->cars.size()) : 0; }
	godot::TypedArray<CarBody> vehicles_near(double x, double y, double r);
	godot::TypedArray<CarBody> rail_near(double x, double y, double r);          // copies
	// The train a car of rail_near belongs to: { id, class, v, dwell, cars, derailed, struck, at_end },
	// empty when it is gone.
	godot::Dictionary train(int id);
	int train_of(double x, double y, double h, double reach) const;               // 0: none
	godot::PackedInt32Array crossings_shut() const;      // nodes of the rail graph
	void drive_train(int id, bool hand, double lever, int turn, bool glued);
	bool turn_train(int id) { if (told("turn", id)) return true; Train *T = sim && sim->rail ? sim->rail->find(id) : nullptr; return T && sim->rail->turn_round(*T); }
	void retire_train(int id) { if (told("retire", id)) return; if (Train *T = sim && sim->rail ? sim->rail->find(id) : nullptr) { T->hand = false; T->dying = true; T->fade = 12; } }
	godot::TypedArray<PedBody> peds_near(double x, double y, double r);
	void remove_vehicle(const godot::Ref<CarBody> &c) { if (sim && c.is_valid() && c->sim) { away("vehicle", c->sim->id); Vehicle *v = c->sim; c->agent_gone(); v->handle = nullptr; cars.erase(v->id); sim->remove_vehicle(v); } }
	void remove_ped(const godot::Ref<PedBody> &p) { if (sim && p.is_valid() && p->sim) { away("ped", p->sim->id); Walker *w = p->sim; p->agent_gone(); w->handle = nullptr; people.erase(w->id); sim->remove_ped(w); } }
	int scare(double x, double y, double r, double secs) {
		if (is_mirror() && note) { godot::Dictionary o; o["do"] = "scare"; o["x"] = x; o["y"] = y; o["r"] = r; o["secs"] = secs; noted.push_back(o); return 0; }
		return sim ? sim->scare(x, y, r, secs) : 0;
	}
	// What the traffic has to stop for besides itself.
	void set_external(const godot::Ref<CarBody> &player, const godot::Ref<CarSet> &standing, const godot::TypedArray<CarBody> &others);
	// People step aside for the player's vehicle (null: they come back to their way); returns
	// the ones it touches.
	// Who jumped out of the way since this was last asked.
	godot::TypedArray<PedBody> missed();
	godot::TypedArray<PedBody> dodge(double dt, const godot::Ref<CarBody> &car, double vx, double vy);
	godot::PackedVector2Array dots(double x, double y, double r, bool rail) const;     // for the minimap
	godot::Dictionary metrics() const;

protected:
	static void _bind_methods();

private:
	std::unordered_map<int, godot::Ref<CarBody>> cars;
	std::unordered_map<int, godot::Ref<PedBody>> people;
	godot::Ref<CarBody> body(Vehicle *v);
	godot::Ref<PedBody> person(Walker *w);
	void prune();
	bool note = false;
	godot::Array noted;
	std::unordered_map<int, double> gone;       // taken out here; the host may not know yet, s
	void away(const char *what, int id) { if (is_mirror()) gone[id] = 3; if (!note) return; godot::Dictionary o; o["do"] = what; o["id"] = id; noted.push_back(o); }
	bool told(const char *what, int id) { if (!is_mirror()) return false; if (note) { godot::Dictionary o; o["do"] = what; o["id"] = id; noted.push_back(o); } return true; }
};

class OsmAgentView : public godot::RefCounted {
	GDCLASS(OsmAgentView, godot::RefCounted)
public:
	AgentView v;
	static godot::PackedStringArray pool_names();
	void attach(const godot::String &pool, const godot::Ref<godot::MultiMesh> &mm);
	void set_cull(double x, double y, double r) { v.cull_x = x; v.cull_y = y; v.cull_r = r; }
	// people: the texture with everyone's bones (shaders/person.gdshaderinc), filled by update().
	void set_people(const godot::Ref<godot::ImageTexture> &t) { people = t; }
	void set_eye(const godot::Vector3 &at, double fine) { v.eye = { at.x, -at.z, at.y }; v.fine = fine; }
	// The planes of Camera3D.get_frustum() without the far one, or none: everything around is drawn. shade: how the
	// shadow of 1 m falls (axes of the engine); slack: m around the picture that are drawn as well.
	void set_frustum(const godot::TypedArray<godot::Plane> &planes, const godot::Vector3 &shade, double slack);
	void set_air(double celsius) { v.air = celsius; }
	void set_dress(int of, double reach, double evening) { v.dress_as = of; v.reach = reach; v.evening = evening; }
	// The player's right fist and where what it holds points to, from their feet, in the axes of the engine.
	godot::Array grip() const { godot::Array a; for (const V3 &q : v.grip) a.push_back(godot::Vector3(float(q.x), float(q.z), float(-q.y))); return a; }
	void set_rain(double k) { v.rain = k; }
	void set_held(bool on) { v.held = on; }
	void set_size(double k) { v.size = k > 0 ? k : 1; }
	void set_casters(int n) { v.casters = n; }       // whose shadows: 0 no vehicle's, 1 the player's, 2 all
	void set_costume(bool on) { v.costume = on ? C_SANTA : C_NONE; }
	void set_outfit(int c) { v.costume = c; }
	void set_steady(bool on) { v.steady = on; }      // sirens shine, they do not flash
	void set_jacket(int64_t rgb) { v.jacket = rgb; }
	void set_hover(double m, const godot::Color &light) { v.hover = m; v.under[0] = light.r; v.under[1] = light.g; v.under[2] = light.b; }
	// 0 the vehicles of today, 1 those of Nocturne: the meshes in the pools have to go with it (traffic_view.gd).
	void set_fleet(int n);
	// 1 or 0: vehicles painted for the country; lamps of the police, of the others (0 red and blue, 1 blue,
	// 2 red); then jacket, trousers, cap, band, badge of police, medics, fire fighters.
	void set_livery(const godot::PackedInt32Array &a);
	void set_cast(const godot::PackedInt32Array &a);
	static int people_row() { return AgentView::ROW; }
	void set_look(double night, double time, bool semantic) { v.night = night; v.time = time; v.semantic = semantic; }
	bool has_shades() const { return true; }
	void build_signals(const godot::Ref<OsmMap> &map);
	void update(const godot::Ref<OsmTraffic> &traffic, double alpha, const godot::Ref<CarSet> &standing, const godot::TypedArray<CarBody> &extra_cars, const godot::TypedArray<PedBody> &extra_peds);
	int count(const godot::String &pool) const;
	// The last seconds, to be looked at again: what was drawn near the player, 20 times a second.
	// watch() before update(); at: where the player is. replay() draws the moment `back` seconds
	// ago and returns where the player was.
	void watch(double now, const godot::Vector3 &at, bool on);
	double replay_length() const { return tape.size() < 2 ? 0 : tape.back().t - tape.front().t; }
	godot::Vector3 replay(double back);
	// How many vehicles get real lights, and which one is the player's (or null).
	void set_native(int most, const godot::Ref<CarBody> &own) { v.native = most; mine = own; v.own = own.is_valid() ? own->b : nullptr; }
	godot::PackedFloat32Array lights() const { godot::PackedFloat32Array a; a.resize(int64_t(v.lights.size())); if (!v.lights.empty()) std::memcpy(a.ptrw(), v.lights.data(), v.lights.size() * 4); return a; }

protected:
	static void _bind_methods();

private:
	godot::Ref<godot::MultiMesh> mesh[AgentView::POOLS];
	int cap[AgentView::POOLS] = {};
	godot::Ref<godot::MultiMesh> cast[AgentView::CASTERS];
	int cast_cap[AgentView::CASTERS] = {};
	godot::Ref<godot::MultiMesh> shade[2];        // "shade_person", "shade_person@1"
	int shade_cap[2] = {};
	godot::Ref<OsmMap> lights_of;                 // whose traffic lights are drawn
	godot::Ref<godot::MultiMesh> more[AgentView::LEVELS - 1][AgentView::POOLS];
	int more_cap[AgentView::LEVELS - 1][AgentView::POOLS] = {};
	static void give(const AgentView::Buffer &from, const godot::Ref<godot::MultiMesh> &to, int &room);
	struct Limp { Person p; Ragdoll r; };
	struct Shot { double t = 0; godot::Vector3 at; std::vector<Body> cars; std::vector<Person> people; std::vector<Limp> limp; };
	std::deque<Shot> tape;
	bool due = false;                           // this frame goes on the tape
	godot::Ref<CarBody> mine;
	void upload(int p);
	void upload_all();
	void upload_people();
	godot::Ref<godot::ImageTexture> people;
	int people_cap = 0;
};

} // namespace osmcore
