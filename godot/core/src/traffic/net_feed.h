// What moves, as bytes: how the players of a session show each other their traffic and whoever is after
// them (docs/multiplayer-plan.md). Small packets, each complete by itself, so that a lost one costs a tenth
// of a second of a few. The reader takes them from anyone: every length and every number is checked.
#pragma once
#include "traffic_sim.h"
#include <cstdint>
#include <functional>
#include <unordered_map>
#include <vector>

namespace osmcore {

struct NetVehicle { Body b; int train = 0, index = 0, rail_class = 0; bool full = false, dwells = false, leaves = false; };
struct NetPerson { Person p; double v = 0; bool full = false; };

// Writes records round a middle; starts another packet when one is full.
class NetWriter {
public:
	std::vector<std::vector<uint8_t>> packets;
	NetWriter(double x, double y, double h, double t) : cx(x), cy(y), ch(h), when(t) {}
	void vehicle(const NetVehicle &v);
	void person(const NetPerson &p);
	void shut(const std::vector<int> &nodes);

private:
	static constexpr size_t ROOM = 1100;         // bytes: fits into one datagram
	double cx, cy, ch, when;
	std::vector<uint8_t> *open(size_t need);
};
struct NetSink {
	std::function<void(double t)> time;
	std::function<void(const NetVehicle &)> vehicle;
	std::function<void(const NetPerson &)> person;
	std::function<void(const std::vector<int> &)> shut;
};
// False: not one of these, or cut off; what came before that has been handed out.
bool net_read(const uint8_t *data, size_t n, const NetSink &to);

int rail_class_id(const std::string &name);
const char *rail_class_name(int id);
// Takes over what a record says (without the place): all of it if it is a full one.
void net_dress(Body &to, const NetVehicle &from);
void net_dress(Person &to, const NetPerson &from);

} // namespace osmcore
