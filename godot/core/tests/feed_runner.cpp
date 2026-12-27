// The packets between the players of a session: a town told to a mirror, then broken bytes for the reader.
// Usage: feed_runner traffic.json [seconds]. Best built with -fsanitize=address,undefined.
#include "../src/traffic/net_feed.h"
#include <cstdio>
#include <fstream>
#include <map>
#include <random>
#include <sstream>

using namespace osmcore;

int main(int argc, char **argv) {
	std::ifstream in(argv[1], std::ios::binary);
	std::stringstream ss; ss << in.rdbuf();
	bool ok = false;
	const Json j = Json::parse(ss.str(), &ok);
	TrafficGraph G;
	if (!ok || !G.load(j)) return 2;
	SimOptions o;
	o.focus_r = 200;
	TrafficSim A(G, o), B(G, o);
	const size_t one = A.peds.size();
	A.set_others({ { 350, 0, 200, 100 } });
	size_t second = 0;
	for (const Walker *p : A.peds) second += jhypot(p->x - 350, p->y) <= 200;
	const size_t two = A.peds.size();
	B.set_mirror(true);
	const int ticks = (argc > 2 ? atoi(argv[2]) : 20) * 10;
	std::vector<std::vector<uint8_t>> kept;
	size_t bytes = 0;
	int bad = 0;
	double worst = 0, sum = 0; size_t n = 0;
	for (int k = 0; k < ticks; k++) {
		A.set_focus(0, 0, 200, 60); A.tick();
		NetWriter w(0, 0, 0, A.t);
		for (const Vehicle *v : A.vehicles) { NetVehicle q; q.b = *v; q.full = true; w.vehicle(q); }
		for (const Walker *p : A.peds) { NetPerson q; q.p = *p; q.v = jhypot(p->x - p->px, p->y - p->py) / DT; q.full = true; w.person(q); }
		NetSink s;
		s.vehicle = [&](const NetVehicle &v) { Vehicle *q = B.mirror_vehicle(v.b.id); net_dress(*q, v); q->echo = { v.b.x, v.b.y, v.b.h, v.b.yaw, v.b.pitch, v.b.roll, v.b.v, 0 }; };
		s.person = [&](const NetPerson &v) { Walker *q = B.mirror_ped(v.p.id); net_dress(static_cast<Person &>(*q), v); q->echo = { v.p.x, v.p.y, v.p.h, v.p.yaw, 0, 0, v.v, 0 }; };
		for (auto &p : w.packets) { bytes += p.size(); if (!net_read(p.data(), p.size(), s)) bad++; if (k % 20 == 0) kept.push_back(p); }
		B.tick();
		if (k > 20) for (const Vehicle *v : A.vehicles) if (const Vehicle *q = B.find_vehicle(v->id)) { const double d = jhypot(v->x - q->x, v->y - q->y); worst = std::max(worst, d); sum += d; n++; }
	}
	printf("one disc %zu people, two %zu, of them %zu in the second; mirror %zu/%zu vehicles %zu/%zu people; apart %.2f m, at most %.2f; %d unread\n", one, two, second, B.vehicles.size(), A.vehicles.size(), B.peds.size(), A.peds.size(), sum / double(std::max<size_t>(1, n)), worst, bad);
	std::mt19937 rng(7);
	size_t took = 0;
	NetSink s;
	s.vehicle = [&](const NetVehicle &v) { took += v.b.id != 0; }; s.person = [&](const NetPerson &v) { took += v.p.id != 0; }; s.shut = [&](const std::vector<int> &l) { took += l.size(); };
	for (int i = 0; i < 200000; i++) {
		std::vector<uint8_t> p = kept[rng() % kept.size()];
		p.resize(std::min<size_t>(p.size(), 1 + rng() % 200));
		for (int m = int(rng() % 12); m > 0; m--) p[rng() % p.size()] = uint8_t(rng());
		p.shrink_to_fit();
		net_read(p.data(), p.size(), s);
	}
	printf("broken packets survived (%zu records)\n", took);
	return bad || B.vehicles.empty() || second < one / 4 || worst > 15;
}
