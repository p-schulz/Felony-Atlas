// OsmFeed: turns traffic, or the police and others a player brings along, into packets for the other players.
// OsmGhosts: what others bring along, as they tell it.
#pragma once
#include "../traffic/net_feed.h"
#include "traffic_gd.h"
#include <godot_cpp/variant/packed_byte_array.hpp>

namespace osmcore {

class OsmFeed : public godot::RefCounted {
	GDCLASS(OsmFeed, godot::RefCounted)
public:
	// The traffic round someone, for the next message to them: everything near each time, the rest in turns.
	// Call it ten times a second.
	godot::Array traffic(const godot::Ref<OsmTraffic> &t, double x, double y, double h, double r);
	// Bodies of the scripts, for all.
	godot::Array bodies(const godot::TypedArray<CarBody> &cars, const godot::TypedArray<PedBody> &peds, double x, double y, double h);
	void forget() { told_v.clear(); told_p.clear(); }

protected:
	static void _bind_methods();

private:
	struct Told { int64_t full = -1000, seen = 0; double x = 0, y = 0; int64_t at = 0; double v = 0; };
	std::unordered_map<int, Told> told_v, told_p;
	int64_t turn = 0;
	bool due(std::unordered_map<int, Told> &m, int id, int every, bool &full);
	void prune();
};

class OsmGhosts : public godot::RefCounted {
	GDCLASS(OsmGhosts, godot::RefCounted)
public:
	bool take(int slot, const godot::PackedByteArray &b);
	void step(double dt);
	godot::TypedArray<CarBody> cars() const;
	godot::TypedArray<PedBody> peds() const;
	int owner(const godot::Ref<godot::RefCounted> &o) const;      // -1: nobody's
	void lose(int slot, int id, bool man) { all.erase(key(slot, man, id)); }
	void drop(int slot);                         // -1: all

protected:
	static void _bind_methods();

private:
	struct One { godot::Ref<CarBody> car; godot::Ref<PedBody> ped; Echo e; int slot = 0; };
	std::unordered_map<int64_t, One> all;
	static int64_t key(int slot, bool man, int id) { return int64_t(slot) << 40 | int64_t(man) << 36 | int64_t(uint32_t(id)); }
	size_t count(int slot) const { size_t n = 0; for (const auto &q : all) n += q.second.slot == slot; return n; }
};

} // namespace osmcore
