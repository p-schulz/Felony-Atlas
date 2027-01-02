// The traffic graph of a map package (traffic.json): lanes, connectors, signals, crosswalks,
// the walking graph and the railway. Built by web/src/traffic/graph.js, or by the C++ generator.
#pragma once
#include "../util/json.h"
#include <climits>
#include <cstdint>
#include <string>
#include <vector>

namespace osmcore {

struct GroupRef { int c = -1, g = 0; bool ok() const { return c >= 0; } };

struct Conflict { int p, y, sig, m = -1; double a0, a1, b0, b1; };
struct LaneStop { double s; GroupRef ref; };
struct LaneCrosswalk { int cw; double s, w, q, hw; };
struct Sibling { int id; double div; };

struct Path {
	enum Kind : uint8_t { Other, Lane, Conn } kind = Other;
	int id = 0;
	std::vector<float> pts, cum, vc;
	double len = 0, vmax = 10, stop_s = 0, source = 0, width = 3;
	bool outer = true;                          // the lane at the kerb
	std::vector<int> next, prev;
	std::vector<Conflict> conflicts;
	int src = -1, dst = -1, junction = INT_MIN, rank = 0, sink = 0;
	char turn = 'S';
	bool bus = false, bus_only = false, under = false;      // under: in a tunnel
	enum Ctl : uint8_t { None, Signal, Stop, Yield } ctl = None;
	GroupRef sig;
	std::vector<LaneStop> stops;
	std::vector<LaneCrosswalk> cws;
	// Derived.
	std::vector<int> zorder;
	std::vector<Sibling> sib;
	bool has_junction() const { return junction != INT_MIN; }
};

struct Crosswalk {
	enum Kind : uint8_t { Plain, PlainArm, Zebra, Signal, Jay } kind = Plain;
	double w = 3;
	GroupRef ctl;
	struct On { int p; double q, s, hw; };
	std::vector<On> paths;
};
struct Phase { double d; std::vector<int> v, p; };
struct Controller { double offset = 0, cycle = 1; std::vector<Phase> phases; };
struct SignalHead { double x, y, h, yaw; GroupRef ref; bool ped; bool down = false; float arm = 0; };
struct WalkLink { int a, b, cw; double len; std::vector<float> pts, cum; };
struct SeatSpot { enum Kind : uint8_t { Bench, Picnic, Stop, OtherSeat } kind; double x, y, h, yaw; bool sit; };

struct RailLink {
	std::vector<double> pts, cum, offsets, stops;
	double len = 0;
	int a = 0, b = 0, pref = 0;
	bool under = false;             // in a tunnel
	std::string cls;
};
struct RailEnd { int link; bool at_a, border; };
struct RailCrossing { double x, y, h, yaw; int node; };
struct RailGraph {
	std::vector<RailLink> links;
	std::vector<std::vector<int>> adj;
	std::vector<RailEnd> ends;
	std::vector<RailCrossing> crossings;
	double half = 0;
};

struct TrafficGraph {
	bool left_hand = false;
	double half = 0;
	std::vector<Path> paths;
	std::vector<Crosswalk> crosswalks;
	std::vector<Controller> ctrls;
	std::vector<SignalHead> heads;
	std::vector<float> ped_nodes;
	std::vector<WalkLink> ped_links;
	std::vector<std::vector<int>> ped_adj;
	std::vector<SeatSpot> seats;
	std::vector<std::string> streets;
	RailGraph rail;

	bool load(const Json &j);
	void derive();              // conflict mirrors, zone order, diverging siblings, link lengths
};

struct PathPoint { double x, y, h, tx, ty; };
// Point and tangent at arclength s of a packed polyline (x, y, h).
void pos_at(const std::vector<float> &pts, const std::vector<float> &cum, double s, PathPoint &out);

} // namespace osmcore
