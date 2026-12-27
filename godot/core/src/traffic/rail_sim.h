// Trams and trains on the railway network (port of web/src/traffic/rail.js).
//
// Consists of cars follow the head along a trail, so every car stays on the track through
// curves. A train keeps its distance, dwells at mapped stops, stops for anything standing on
// the track and reserves the sections ahead (block working). For road traffic the cars are
// obstacles, and a level crossing closes while a train is within about 10 s of it.
#pragma once
#include "agents.h"
#include "graph.h"
#include <deque>
#include <memory>
#include <set>
#include <string>

namespace osmcore {

struct RailKind {
	const char *name;
	std::vector<double> cars;
	double W, H, vmax, a, b, dwell, per;
	std::vector<VType> types;
	std::vector<uint32_t> colours;
};

struct RailCar : Body { int train = 0; double age = 0, ex = 0, ey = 0, eh = 0, eyaw = 0; };

struct RailStep { int link, dir; double c = 0; };
struct RailHist { int link, dir; double d0; };
struct TrailPoint { double x, y, h, d; };

struct Train {
	int id = 0;
	const RailKind *K = nullptr;
	std::string cls;
	std::vector<RailCar> cars;
	double total = 0, s = 0, v = 0, d = 0, dwell = 0, fade = 0, exit_at = 0, stuck = 0;
	int link = -1, dir = 1;
	bool exiting = false, dying = false;
	std::deque<TrailPoint> trail;
	std::deque<RailStep> route;
	std::set<std::string> served;
	std::vector<RailHist> hist;
	const char *why = "";
	// At the player's hand: what the lever says (-1 .. 1), which way at the next switch (1 left,
	// -1 right), and what came of it.
	bool hand = false, glued = false, derailed = false, at_end = false;
	double lever = 0, struck = 0;               // struck: m/s at which it ran into another train
	int turn = 0;
};

class RailSim {
public:
	struct Metrics { int spawned = 0, exited = 0, stops = 0, crossing_closures = 0; } metrics;
	std::vector<std::unique_ptr<Train>> trains;
	std::vector<const RailCar *> cars;            // visible cars, for rendering and collisions
	std::vector<Obstacle> obstacles;              // for road traffic: cars and closed gates

	RailSim(const RailGraph &R, int seed, double density, bool barriers = false);
	void step(double dt, const std::vector<Obstacle> &road);
	const std::set<int> &shut() const { return closed; }      // crossings
	void update_cars();
	Train *find(int id) { for (auto &T : trains) if (T->id == id) return T.get(); return nullptr; }
	// Someone else's trains (TrafficSim::mirror).
	void set_mirror(bool on) { trains.clear(); cars.clear(); obstacles.clear(); closed.clear(); mirror = on; if (!on) { for (auto &q : target) for (int i = 0; i < q.second; i++) seed(q.first); update_cars(); } }
	void step_mirror();
	RailCar *mirror_car(int train, int index, const std::string &cls);
	void set_shut(std::set<int> nodes) { closed = std::move(nodes); }
	bool turn_round(Train &T);                  // the driver walks to the other end

private:
	struct LinePoint { double x, y, h, tx, ty, d; };
	struct Line { std::vector<LinePoint> pts; double end = 0; bool has_end = false, held = false; };
	struct StopAt { double at; std::string key; };

	const RailGraph &R;
	Mulberry32 rng;
	const bool barriers;                          // see SimOptions
	double t = 0;
	bool mirror = false;
	int next_id = 1;
	std::set<int> closed;
	std::vector<std::pair<std::string, int>> target;
	std::vector<int8_t> locks;                    // per link: reserved direction, 0 free

	int count(const std::string &cls) const;
	std::unique_ptr<Train> make_train(const std::string &cls);
	void seed(const std::string &cls);
	bool spawn(const std::string &cls, const std::vector<Obstacle> &road);
	LinePoint pos_on(int li, int dir, double s) const;
	void trail_push(Train &T, double x, double y, double h);
	bool blocked(const Train &T, double r) const;
	void drive(Train &T, double dt);
	bool next_of(int li, int dir, RailStep &out, const Train *hand = nullptr);
	bool against(int li, int dir) const { return locks[li] && locks[li] != dir; }
	Line ahead(Train &T, double dist, bool reserve, std::vector<StopAt> *stops);
	double first_hit(const Line &line, const std::vector<Obstacle> &obs, double w, double w_on) const;
	bool border_ahead(const Train &T) const;
	void advance(Train &T, double ds);
	void prune(Train &T);
	bool trail_at(const Train &T, double d, TrailPoint &out) const;
	void update_gates();
};

} // namespace osmcore
