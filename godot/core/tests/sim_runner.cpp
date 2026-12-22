// Runs the traffic simulation natively on a traffic.json and prints one JSON line per sample:
// counts, metrics and the exact pose of every agent (as a hash and as sums). tools/parity-sim.mjs
// runs the JavaScript original on the same file and compares line by line.
// Usage: sim_runner traffic.json seconds density seed [focus_x focus_y focus_r]
#include "../src/traffic/traffic_sim.h"
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <sstream>

using namespace osmcore;

int main(int argc, char **argv) {
	if (argc < 5) { fprintf(stderr, "usage: %s traffic.json seconds density seed [fx fy fr]\n", argv[0]); return 2; }
	std::ifstream in(argv[1], std::ios::binary);
	std::stringstream ss; ss << in.rdbuf();
	bool ok = false;
	const Json j = Json::parse(ss.str(), &ok);
	TrafficGraph G;
	if (!ok || !G.load(j)) { fprintf(stderr, "cannot read %s\n", argv[1]); return 1; }
	SimOptions o;
	o.vehicle_density = o.ped_density = atof(argv[3]);
	o.seed = atoi(argv[4]);
	if (argc > 7) { o.focus_x = atof(argv[5]); o.focus_y = atof(argv[6]); o.focus_r = atof(argv[7]); }
	const auto t0 = std::chrono::steady_clock::now();
	TrafficSim S(G, o);
	const int ticks = int(atof(argv[2]) * 10);
	auto sample = [&](int k) {
		double vx = 0, vy = 0, px = 0, py = 0, rx = 0;
		for (const Vehicle *v : S.vehicles) { vx += v->x; vy += v->y; }
		for (const Walker *p : S.peds) { px += p->x; py += p->y; }
		if (S.rail) for (const RailCar *c : S.rail->cars) rx += c->x + c->y;
		const auto &m = S.metrics;
		printf("{\"k\":%d,\"veh\":%zu,\"peds\":%zu,\"cars\":%zu,\"vx\":%.9f,\"vy\":%.9f,\"px\":%.9f,\"py\":%.9f,\"rx\":%.9f,"
			   "\"spawned\":%d,\"exited\":%d,\"parked\":%d,\"red\":%d,\"pedRed\":%d,\"cross\":%d,\"over\":%d,\"forced\":%d,\"arr\":%d,\"lv\":%d,\"stops\":%d,\"gates\":%d}\n",
			k, S.vehicles.size(), S.peds.size(), S.rail ? S.rail->cars.size() : 0, vx, vy, px, py, rx,
			m.spawned, m.exited, m.parked, m.red_entries, m.ped_red_starts, m.ped_crossings, m.blocked_overlaps, m.forced, m.seat_arrivals, m.seat_leaves,
			S.rail ? S.rail->metrics.stops : 0, S.rail ? S.rail->metrics.crossing_closures : 0);
	};
	sample(0);
	for (int k = 1; k <= ticks; k++) {
		if (k == ticks / 2) printf("{\"scared\":%d}\n", S.scare(0, 0, 60, 10));
		if (argc > 7) S.set_focus(o.focus_x + k * 0.5, o.focus_y, o.focus_r, 60);
		S.tick();
		if (k % 50 == 0) sample(k);
	}
	fprintf(stderr, "native %.2f s\n", std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count());
}
