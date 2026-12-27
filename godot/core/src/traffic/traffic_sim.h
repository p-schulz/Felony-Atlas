// Microscopic traffic and pedestrian simulation (port of web/src/traffic/sim.js).
//
// Vehicles: IDM car-following, fixed-time signals with an amber dilemma rule, gap acceptance at
// conflict zones of junction connectors (claims keep crossing paths exclusive), no blocking of
// the junction box, yielding at crosswalks. Pedestrians: random walks on the walking graph,
// crossing rules per crosswalk kind, seats, fright. Deterministic for a seed; the order of the
// random draws is part of the contract with the reference (see tests/parity_sim.cpp).
#pragma once
#include "agents.h"
#include "graph.h"
#include "rail_sim.h"
#include <functional>
#include <memory>
#include <string>

namespace osmcore {

constexpr double DT = 0.1;

struct VehicleType { double L0, L1, W, H, a, b, T, s0; };
extern const VehicleType VEHICLE_TYPES[6];
inline const VehicleType &vehicle_type(VType t) { return VEHICLE_TYPES[t == VType::Motorcycle ? 4 : t == VType::Bicycle ? 5 : int(t)]; }
extern const uint32_t CAR_COLOURS[10];

// Where the host of a session last saw someone: the mirror moves them there (net_feed.h).
struct Echo { double x = 0, y = 0, h = 0, yaw = 0, pitch = 0, roll = 0, v = 0, age = 0; };

struct Vehicle : Body {
	const VehicleType *ty = nullptr;
	double f = 1, s = 0, a = 0, odo = 0, wait = 0, gap_lead = INF, age = 0, rerouted = -99;
	int link = 0, stopped = -1, reroute = -1;
	bool turned_in = false, forced = false;
	struct Claim { int p, ci; double start, end; int seq; };
	struct Entry { int c, k; };
	std::vector<int> route, back, commit;
	std::vector<Claim> held;
	std::vector<Entry> ent;
	const char *why = "";
	double gave = 0;                            // s it has stood aside for a siren
	double lat = 0, lat_to = 0;                 // to the right of the lane's middle: cyclists, and who passes them
	Echo echo;
	AgentHandle *handle = nullptr;
	Vehicle() = default;
	Vehicle(const Vehicle &) = delete;
	~Vehicle() { if (handle) handle->agent_gone(); }
	bool committed(int key) const { for (int k : commit) if (k == key) return true; return false; }
	Entry *entry(int c) { for (Entry &e : ent) if (e.c == c) return &e; return nullptr; }
};

struct Walker;
struct Seat : SeatSpot { Walker *occ = nullptr; int node = -1; bool band = false, broken = false; };
struct Walker : Person {
	int link = -1, dir = 1, last_cw = -1;
	double q = 0, v = 1.3, off = 0, wait = 0, life = INF, age = 0, out = 0, last_cw_t = -99, stay = 0, fear = 0, fx = 0, fy = 0;
	double hold = 0;                            // s for which they stay where they are (reeling: the game moves them)
	double face = 0, back = 0;                  // halted: where they turn to, where they looked before
	bool jay = false, missed = false;           // missed: just jumped out of the way of the player
	Seat *seat = nullptr;
	double ox = 0, oy = 0;                      // stepping aside for the player's vehicle (set by the game)
	Echo echo;
	AgentHandle *handle = nullptr;
	Walker() = default;
	Walker(const Walker &) = delete;
	~Walker() { if (handle) handle->agent_gone(); }
};

struct SimOptions {
	int seed = 1;
	double vehicle_density = 1, ped_density = 1, warmup = 30;
	bool jaywalk = true, vehicles = true, peds = true;
	int max_vehicles = 1200, max_peds = 1500;
	double focus_x = 0, focus_y = 0, focus_r = 0;
	// Not in the reference, which has neither: the share of motorcycles among the cars and of
	// e-scooters among the walkers.
	double motorcycles = 0, scooters = 0;
	double bicycles = 0;                        // cyclists per km of road side
	bool jams = false;                          // jams spread and drivers avoid them
	bool barriers = false;                      // half barriers at level crossings, and trains that do not brake for the road
	double size = 1;                            // of road vehicles and people; what runs on rails keeps its own
};

class TrafficSim {
public:
	struct Metrics {
		int spawned = 0, exited = 0, parked = 0, red_entries = 0, ped_red_starts = 0, ped_crossings = 0;
		int blocked_overlaps = 0, forced = 0, seat_arrivals = 0, seat_leaves = 0;
	} metrics;
	const TrafficGraph &T;
	SimOptions o;
	double t = 0;
	std::vector<Vehicle *> vehicles;
	std::vector<Walker *> peds;
	std::vector<Obstacle> external;             // set by the game: the player, parked and police cars
	std::unique_ptr<RailSim> rail;
	std::vector<Vehicle *> bikes;               // those of the vehicles that are not in the lanes' queues
	// Is this ground a cyclist can use at the level h of the road? Set by the game.
	std::function<bool(double x, double y, double h)> rideable;

	TrafficSim(const TrafficGraph &graph, const SimOptions &opts, std::function<bool(double, double, double)> ground = {});
	~TrafficSim();
	void reset();
	int step(double dt_real);                   // advances in 0.1 s ticks; returns how many
	void tick();
	double alpha() const { return std::min(1.0, acc / DT); }
	void set_focus(double x, double y, double r, double r_in = 0);
	// More discs, round the other players of a session: { x, y, r, r_in }. A new one is filled at once.
	struct Focus { double x, y, r, r_in; };
	void set_others(const std::vector<Focus> &list);
	// Someone else's simulation: what is here is where they say it is, and nothing decides for itself.
	bool mirror = false;
	void set_mirror(bool on);
	Vehicle *mirror_vehicle(int id);             // the one with that number, a new one if there is none
	Walker *mirror_ped(int id);
	void close_seats(double x, double y, double r);        // a bench is gone: whoever sat there leaves
	void set_size(double k);                    // resizes who is there and who comes
	void reseed();                              // fill the network again (after the focus is lifted)
	// Somebody else has the lights of the junction next to (x, y) for a while: 0 all red, 2 every road green and nobody may walk.
	bool force_signals(double x, double y, double r, int state, double secs);
	int head_state(const SignalHead &h) const { return h.ped ? p_state(h.ref) : v_state(h.ref); }
	void remove_vehicle(Vehicle *v);
	void remove_ped(Walker *p);
	Vehicle *find_vehicle(int id) const;
	Walker *find_ped(int id) const;
	int scare(double x, double y, double r = 35, double secs = 10);
	// How jammed each lane is (0..1). A jam starts where vehicles stand longer than a red light
	// and grows backwards; drivers turn off before it.
	std::vector<float> jam;
	// Lanes nobody turns into. close_block: the block at (x, y) with its opposite lanes, if every
	// way into it has another way out. Returns the lanes, the longest first.
	std::vector<char> shut;
	std::vector<int> close_block(double x, double y, double least, double most);
	void open_all() { shut.assign(P.size(), 0); }
	const std::vector<Path> &paths() const { return P; }

private:
	struct LaneSamples { std::vector<float> pts; double cx = 0, cy = 0, rad = 0, step = 0; bool ready = false; };
	struct WalkSpan { int li; std::vector<double> qs; };
	struct FocusWalk { std::vector<Focus> of; std::vector<WalkSpan> disc, band; size_t disc_n = 0, band_n = 0; double len = 0, band_len = 0; bool ready = false; };
	struct Decision { bool ok; double wait_s; const char *why; };

	const std::vector<Path> &P;
	Mulberry32 rng;
	double acc = 0, walk_len = 0, jam_acc = 0;
	void update_jams();
	bool avoid_lane(int id) const { return shut[id] || jam[id] > 0.6f; }
	int next_id = 1, seq = 0, idle = 0;
	bool desperate = false, refocus = false, built = false, has_focus = false;
	const char *zwhy = "";
	std::vector<int> sources;
	std::vector<std::unique_ptr<Vehicle>> veh_store;
	std::vector<std::unique_ptr<Walker>> ped_store;
	std::vector<std::unique_ptr<Vehicle>> dead_v;
	std::vector<std::unique_ptr<Walker>> dead_p;
	std::vector<std::vector<Vehicle *>> occ;
	std::vector<std::vector<std::vector<Vehicle *>>> claims;
	std::vector<std::vector<Walker *>> ped_on, ped_wait;
	struct CtrlState { int ph = 0; double into = 0; };
	struct Forced { int state = 0; double until = -1; };
	std::vector<Forced> forced;                 // empty as long as nobody does
	bool taken(GroupRef r) const { return !forced.empty() && forced[size_t(r.c)].until > t; }
	std::vector<CtrlState> ctrl;
	std::vector<Seat> seats;
	std::vector<Obstacle> ext_all;
	Focus F{};
	std::vector<Focus> more;
	int lone = -1;                              // only this one of them is being filled
	double focus_acc = 0;
	void step_mirror();
	template <class Fn> bool any_focus(Fn f) const { if (lone >= 0) return f(more[size_t(lone)]); if (f(F)) return true; for (const Focus &q : more) if (f(q)) return true; return false; }
	FocusWalk walk;
	std::vector<LaneSamples> lane_smp, ped_smp;

	// signals
	void update_signals();
	int v_state(GroupRef r) const { if (taken(r)) return forced[size_t(r.c)].state; const auto &v = T.ctrls[r.c].phases[ctrl[r.c].ph].v; return r.g < int(v.size()) ? v[r.g] : 0; }
	int p_state(GroupRef r) const { if (taken(r)) return 0; const auto &v = T.ctrls[r.c].phases[ctrl[r.c].ph].p; return r.g < int(v.size()) ? v[r.g] : 0; }
	double p_green_left(GroupRef r) const;
	// focus
	bool in_focus(double x, double y, bool band = false) const;
	const LaneSamples &lane_samples(const Path &L);
	bool lane_near(const Path &L);
	const FocusWalk &focus_walk();
	void focus_step();
	void refill_peds();
	void refill_vehicles();
	void drop_far(double margin);
	// vehicles
	VType pick_type(const Path &L);
	Vehicle *make_vehicle(VType type, int link, double s);
	void seed_vehicles();
	double lane_density(const Path &L) const;
	void spawn_vehicles();
	void lane_rear(int id, double off, int depth, double &rear, Vehicle *&lead) const;
	void plan(Vehicle *v, int avoid = -1);
	double eta(const Vehicle *v, double d) const;
	double clear_time(const Vehicle *u, const Path &D, double b1) const;
	bool held_by_signal(const Vehicle *u, const Path &S) const;
	bool zone_free(Vehicle *v, const Path &C, int ci, double dz, bool relaxed);
	bool lane_zone_free(Vehicle *v, const Conflict &cf, const Path &D, double t_clear, bool relaxed);
	bool claimed_by(int p, int ci, const Vehicle *v) const;
	void claim(Vehicle *v, const Path &C, int ci, double odo_start);
	void unclaim(const Vehicle::Claim &h, Vehicle *v);
	double external_gap(const Vehicle *v, double look) const;
	double occupied(const Vehicle *v, double look) const;
	double hold_back(const Vehicle *v) const;
	Decision try_enter(Vehicle *v, const Path &C, double d_start);
	bool is_desperate(const Vehicle *v) const { return v->wait > 60 + (v->id % 13) * 3; }
	double exit_space(const Vehicle *v, const Path &C) const;
	bool sig_stop(Vehicle *v, GroupRef r, double d, int key);
	bool cw_blocked(const Vehicle *v, const LaneCrosswalk &c, double d, bool turned_in) const;
	std::vector<Obstacle> alarms;               // of the external ones, those with a siren on their way
	double give_way(Vehicle *v, double &stop);
	void decide(Vehicle *v);
	void move(Vehicle *v);
	void pose(Vehicle *v);
	double path_gap(const Vehicle *v, const Obstacle &b, double look, double side, double reach, std::vector<double> &pts) const;
	// cyclists
	std::vector<std::vector<float>> kerb;       // per path, every 3 m: how far right they ride
	double bike_acc = 0;
	double bike_lat(const Vehicle *v, double ahead);
	void refill_bikes(bool seeding);
	Vehicle *make_bike(int link, double s);
	void decide_bike(Vehicle *v);
	void pass_bikes(Vehicle *v, double look, double &gap, double &vl);
	// pedestrians
	void seed_peds();
	Walker *new_walker();
	void spawn_idler(Seat &s, bool initial);
	void step_idler(Walker *p);
	void idler_joins(Walker *p);
	int ped_target();
	Walker *spawn_ped(bool initial);
	void drop_from(std::vector<std::vector<Walker *>> &lists, Walker *p);
	int away_link(Walker *p, int node, const std::vector<int> &cand);
	void step_peds();
	int choose_ped_link(Walker *p, int node, int from);
	void link_dir(const WalkLink &l, int node, bool arriving, double &x, double &y) const;
	bool ped_may_cross(const Walker *p, const WalkLink &l) const;
	void ped_pose(Walker *p);
	std::vector<int> walking_links(int node) const;
};

} // namespace osmcore
