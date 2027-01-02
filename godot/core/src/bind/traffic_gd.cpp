#include "traffic_gd.h"
#include "../traffic/net_feed.h"
#include <godot_cpp/core/class_db.hpp>
#include <cstring>

using namespace godot;

namespace osmcore {

bool OsmTraffic::setup(const Ref<OsmMap> &m, const Dictionary &op) {
	cars.clear(); people.clear(); sim.reset();
	map = m;
	if (m.is_null() || !m->d.has_traffic) return false;
	SimOptions o;
	o.seed = int(op.get("seed", 1));
	o.vehicle_density = op.get("vehicle_density", 1.0);
	o.ped_density = op.get("ped_density", 1.0);
	o.jaywalk = op.get("jaywalk", true);
	o.warmup = op.get("warmup", 20.0);
	o.focus_x = op.get("focus_x", 0.0); o.focus_y = op.get("focus_y", 0.0); o.focus_r = op.get("focus_r", 0.0);
	o.size = op.get("size", 1.0);
	o.taxi = uint32_t(int(op.get("taxi", 0xe9deb4)));
	for (int c : PackedInt32Array(op.get("colours", PackedInt32Array()))) o.colours.push_back(uint32_t(c));
	o.motorcycles = op.get("motorcycles", 0.0); o.scooters = op.get("scooters", 0.0);
	o.bicycles = op.get("bicycles", 0.0);
	o.jams = op.get("jams", false);
	o.barriers = op.get("barriers", true);
	if (!(o.size > 0)) o.size = 1;
	// parked: x, y, yaw, L, W of what stands beside the lanes.
	std::unordered_map<int64_t, std::vector<ParkedBox>> stands;
	const PackedFloat64Array q = op.get("parked", PackedFloat64Array());
	auto cell = [](double x, double y) { return int64_t(std::floor(x / 8)) * 100003 + int64_t(std::floor(y / 8)); };
	for (int64_t i = 0; i + 4 < q.size(); i += 5) stands[cell(q[i], q[i + 1])].push_back({ q[i], q[i + 1], q[i + 2], q[i + 3], q[i + 4] });
	MapData *d = &m->d;
	sim = std::make_unique<TrafficSim>(d->graph, o, [d, stands, cell](double x, double y, double h) {
		const double g = d->grid.height(x, y, h, 0.5);
		if (std::isnan(g) || std::fabs(g - h) > 0.05 || d->grid.blocked(x, y, g, 1.9, 0.8, 0.25)) return false;
		for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) {
			const auto it = stands.find(cell(x + i * 8, y + j * 8));
			if (it == stands.end()) continue;
			for (const ParkedBox &b : it->second) {
				const double c = std::cos(b.yaw), s = std::sin(b.yaw), dx = x - b.x, dy = y - b.y;
				if (std::fabs(dx * c + dy * s) < b.L / 2 + 0.3 && std::fabs(-dx * s + dy * c) < b.W / 2 + 0.3) return false;
			}
		}
		return true;
	});
	return true;
}
Ref<CarBody> OsmTraffic::body(Vehicle *v) {
	Ref<CarBody> &r = cars[v->id];
	if (r.is_null() || r->sim != v) { r.instantiate(); r->bind_to(v); }
	return r;
}
Ref<PedBody> OsmTraffic::person(Walker *w) {
	Ref<PedBody> &r = people[w->id];
	if (r.is_null() || r->sim != w) { r.instantiate(); r->bind_to(w); }
	return r;
}
void OsmTraffic::prune() {
	for (auto it = cars.begin(); it != cars.end();) if (!it->second->sim) it = cars.erase(it); else ++it;
	for (auto it = people.begin(); it != people.end();) if (!it->second->sim) it = people.erase(it); else ++it;
}
TypedArray<CarBody> OsmTraffic::vehicles_near(double x, double y, double r) {
	TypedArray<CarBody> a;
	if (sim) for (Vehicle *v : sim->vehicles) if (std::fabs(v->x - x) < r && std::fabs(v->y - y) < r) a.push_back(body(v));
	return a;
}
TypedArray<CarBody> OsmTraffic::rail_near(double x, double y, double r) {
	TypedArray<CarBody> a;
	if (sim && sim->rail) for (const RailCar *c : sim->rail->cars) if (std::fabs(c->x - x) < r && std::fabs(c->y - y) < r) { Ref<CarBody> b; b.instantiate(); b->own = *c; a.push_back(b); }
	return a;
}
int OsmTraffic::train_of(double x, double y, double h, double reach) const {
	int best = 0;
	if (sim && sim->rail) for (const RailCar *c : sim->rail->cars) {
		if (std::fabs(c->x - x) > 30 || std::fabs(c->y - y) > 30 || std::fabs(c->h - h) > 2.5) continue;
		const double k = std::cos(c->yaw), s = std::sin(c->yaw), a = std::fabs((x - c->x) * k + (y - c->y) * s) - c->L / 2, b = std::fabs((y - c->y) * k - (x - c->x) * s) - c->W / 2;
		const double d = jhypot(std::max(0.0, a), std::max(0.0, b));
		if (d < reach) { reach = d; best = c->train; }
	}
	return best;
}
Dictionary OsmTraffic::train(int id) {
	Dictionary o;
	Train *T = sim && sim->rail ? sim->rail->find(id) : nullptr;
	if (!T) return o;
	TypedArray<CarBody> a;
	for (const RailCar &c : T->cars) { Ref<CarBody> b; b.instantiate(); b->own = c; a.push_back(b); }
	o["id"] = id; o["class"] = String(T->cls.c_str()); o["v"] = T->v; o["dwell"] = T->dwell; o["cars"] = a; o["derailed"] = T->derailed; o["struck"] = T->struck; o["at_end"] = T->at_end; o["leaving"] = T->exiting || T->dying;
	T->struck = 0;
	return o;
}
PackedInt32Array OsmTraffic::crossings_shut() const { PackedInt32Array a; if (sim && sim->rail) for (int n : sim->rail->shut()) a.push_back(n); return a; }
void OsmTraffic::set_others(const PackedFloat64Array &a) {
	if (!sim || sim->mirror) return;
	std::vector<TrafficSim::Focus> l;
	for (int64_t i = 0; i + 3 < a.size() && l.size() < 16; i += 4) l.push_back({ a[i], a[i + 1], a[i + 2], a[i + 3] });
	sim->set_others(l);
}
bool OsmTraffic::take(const PackedByteArray &b) {
	if (!is_mirror()) return false;
	NetSink s;
	s.time = [&](double t) { const double d = t - sim->t; if (std::fabs(d) > 0.6) sim->t = t; else sim->t += d * 0.05; };
	s.vehicle = [&](const NetVehicle &v) {
		if (v.b.rail) {
			RailCar *c = sim->rail && sim->rail->trains.size() < 200 && v.full ? sim->rail->mirror_car(v.train, v.index, rail_class_name(v.rail_class)) : nullptr;
			if (!c) return;
			const bool fresh = c->age > 2;
			net_dress(*c, v);
			c->id = v.b.id; c->v = v.b.v; c->ex = v.b.x; c->ey = v.b.y; c->eh = v.b.h; c->eyaw = v.b.yaw; c->pitch = v.b.pitch; c->age = 0;
			if (fresh) { c->x = v.b.x; c->y = v.b.y; c->h = v.b.h; c->yaw = v.b.yaw; c->settle(); }
			if (Train *T = sim->rail->find(v.train)) { T->v = v.b.v; T->dwell = v.dwells ? 1 : 0; T->exiting = v.leaves; }
			return;
		}
		if (gone.count(v.b.id)) return;
		Vehicle *q = sim->find_vehicle(v.b.id);
		const bool fresh = !q;
		if (fresh) { if (!v.full || sim->vehicles.size() >= 1500) return; q = sim->mirror_vehicle(v.b.id); }
		net_dress(*q, v);
		q->echo = { v.b.x, v.b.y, v.b.h, v.b.yaw, v.b.pitch, v.b.roll, v.b.v, 0 };
		if (fresh) { q->x = v.b.x; q->y = v.b.y; q->h = v.b.h; q->yaw = v.b.yaw; q->pitch = v.b.pitch; q->v = v.b.v; q->settle(); }
	};
	s.person = [&](const NetPerson &v) {
		if (gone.count(v.p.id)) return;
		Walker *q = sim->find_ped(v.p.id);
		const bool fresh = !q;
		if (fresh) { if (!v.full || sim->peds.size() >= 3000) return; q = sim->mirror_ped(v.p.id); }
		// Whoever reels here does so until they stand again.
		const double size = q->size;
		net_dress(static_cast<Person &>(*q), v);
		if (!v.full) q->size = size;
		q->echo = { v.p.x, v.p.y, v.p.h, v.p.yaw, 0, 0, v.v, 0 };
		if (fresh) { q->x = q->px = v.p.x; q->y = q->py = v.p.y; q->h = q->ph = v.p.h; q->yaw = q->pyaw = v.p.yaw; }
	};
	s.shut = [&](const std::vector<int> &l) { if (sim->rail) sim->rail->set_shut({ l.begin(), l.end() }); };
	return net_read(b.ptr(), size_t(b.size()), s);
}
bool OsmTraffic::drop_agent(int id, bool man) {
	const bool was = note;
	note = false;
	bool there = false;
	if (man) { if (Walker *w = sim ? sim->find_ped(id) : nullptr) { there = true; remove_ped(person(w)); } }
	else if (Vehicle *v = sim ? sim->find_vehicle(id) : nullptr) { there = true; remove_vehicle(body(v)); }
	if (is_mirror()) gone[id] = 3;
	note = was;
	return there;
}
void OsmTraffic::drive_train(int id, bool hand, double lever, int turn, bool glued) {
	if (is_mirror()) { if (note) { Dictionary o; o["do"] = "lever"; o["id"] = id; o["hand"] = hand; o["lever"] = lever; o["turn"] = turn; noted.push_back(o); } return; }
	if (Train *T = sim && sim->rail ? sim->rail->find(id) : nullptr) { if (T->hand != hand) T->route.clear(); T->hand = hand; T->lever = lever; T->turn = turn; T->glued = glued; }
}
TypedArray<PedBody> OsmTraffic::peds_near(double x, double y, double r) {
	TypedArray<PedBody> a;
	if (sim) for (Walker *w : sim->peds) if (std::fabs(w->x - x) < r && std::fabs(w->y - y) < r) a.push_back(person(w));
	return a;
}
void OsmTraffic::set_external(const Ref<CarBody> &player, const Ref<CarSet> &standing, const TypedArray<CarBody> &others) {
	if (!sim) return;
	sim->external.clear();
	auto add = [&](const Body &b) { Obstacle o; o.x = b.x; o.y = b.y; o.h = b.h; o.yaw = b.yaw; o.L = b.L; o.W = b.W; if (b.siren && !b.wreck && std::fabs(b.v) > 1.5) o.siren = std::fabs(b.v); sim->external.push_back(o); };
	if (player.is_valid()) add(*player->b);
	if (standing.is_valid()) for (const auto &c : standing->list) if (!c->curb) add(*c->b);
	for (int64_t i = 0; i < others.size(); i++) { const Ref<CarBody> c = others[i]; if (c.is_valid()) add(*c->b); }
}
// The ragdoll of someone in the traffic who is trying to keep their balance.
static const Ragdoll *reeling(const Walker *w) { return w->handle ? static_cast<const PedBody *>(w->handle)->rag.get() : nullptr; }
TypedArray<PedBody> OsmTraffic::missed() {
	TypedArray<PedBody> a;
	if (sim) for (Walker *w : sim->peds) if (w->missed) { w->missed = false; a.push_back(person(w)); }
	return a;
}
TypedArray<PedBody> OsmTraffic::dodge(double dt, const Ref<CarBody> &car, double vx, double vy) {
	TypedArray<PedBody> touched;
	if (!sim) return touched;
	const Body *c = car.is_valid() ? car->b : nullptr;
	const double sp = jhypot(vx, vy);
	for (Walker *q : sim->peds) {
		if (q->leap > 0) { q->leap = std::max(0.0, q->leap - dt / 0.6); if (q->leap == 0) q->missed = true; }
		if (q->seat && (q->state == P_SIT || q->state == P_STAND)) continue;       // sitting or waiting at a stop
		double tx = 0, ty = 0;
		if (c && std::fabs(q->h - c->h) < 3 && std::fabs(q->x - c->x) < 16 && std::fabs(q->y - c->y) < 16) {
			const double rx = q->x + q->ox - c->x, ry = q->y + q->oy - c->y;
			// Below ~25 km/h everyone steps aside; a faster car catches about 60 % frozen in place.
			const bool frozen = sp > 7 && (uint32_t(q->id) * 2654435761u) % 100 < 60;
			if (sp > 1 && !frozen) {
				const double ux = vx / sp, uy = vy / sp, along = rx * ux + ry * uy, side = -rx * uy + ry * ux, clear = c->W / 2 + 1.1;
				if (along > -c->L / 2 && along < sp * 1.3 + c->L && std::fabs(side) < clear) {
					const double s = side >= 0 ? 1 : -1, push = clear - std::fabs(side) + 0.2;
					tx = q->ox - uy * s * push; ty = q->oy + ux * s * push;
					// At speed, close and late: that is a jump.
					if (sp > 5 && q->leap == 0 && !q->ride && push > 0.5 && along < sp * 0.9 + c->L) {
						const double a = std::cos(q->yaw), b = std::sin(q->yaw), wx = -uy * s, wy = ux * s;
						q->leap = 1; q->leap_x = wx * a + wy * b; q->leap_y = wy * a - wx * b;
						q->halt = false; q->aim = 0; q->hold = 0;
					}
				}
			}
			if (car->distance_to_point(q->x + q->ox, q->y + q->oy) < 0.25) touched.push_back(person(q));
		}
		if (reeling(q)) continue;                 // they move by themselves
		const double k = std::min(1.0, dt * (q->leap > 0 ? 9 : tx != 0 || ty != 0 ? 6 : q->halt ? 0 : 1.2));
		q->ox += (tx - q->ox) * k;
		q->oy += (ty - q->oy) * k;
	}
	return touched;
}
PackedVector2Array OsmTraffic::dots(double x, double y, double r, bool rail) const {
	PackedVector2Array a;
	if (!sim) return a;
	auto add = [&](const Body &b) { if (std::fabs(b.x - x) < r && std::fabs(b.y - y) < r) a.push_back(Vector2(real_t(b.x), real_t(b.y))); };
	if (!rail) for (const Vehicle *v : sim->vehicles) add(*v);
	else if (sim->rail) for (const RailCar *c : sim->rail->cars) add(*c);
	return a;
}
static PackedVector2Array lane_line(const Path &L) {
	PackedVector2Array a;
	for (size_t i = 0; i + 2 < L.pts.size(); i += 3) a.push_back(Vector2(L.pts[i], L.pts[i + 1]));
	return a;
}
// x, y, h of every junction with lights: the middle of its heads.
PackedFloat32Array OsmTraffic::junctions() {
	PackedFloat32Array o;
	if (!sim) return o;
	std::vector<std::array<double, 4>> mid(sim->T.ctrls.size(), std::array<double, 4>{});
	for (const SignalHead &h : sim->T.heads) if (h.ref.ok()) { auto &m = mid[size_t(h.ref.c)]; m[0] += h.x; m[1] += h.y; m[2] += h.h; m[3] += 1; }
	for (const auto &m : mid) if (m[3] > 0) for (int k = 0; k < 3; k++) o.push_back(float(m[size_t(k)] / m[3]));
	return o;
}
bool OsmTraffic::force_signals(double x, double y, double r, int state, double secs) { return sim && sim->force_signals(x, y, r, state, secs); }
Dictionary OsmTraffic::close_street(double x, double y, double least, double most) {
	Dictionary o;
	if (!sim) return o;
	const std::vector<int> ids = sim->close_block(x, y, least, most);
	if (ids.empty()) return o;
	const auto &P = sim->paths();
	Array gates;
	for (int id : ids) {
		const Path &L = P[id];
		if (L.len < 8) continue;
		// Where one would turn in.
		double s = 0;
		for (size_t i = 0; i + 5 < L.pts.size(); i += 3) {
			const double dx = L.pts[i + 3] - L.pts[i], dy = L.pts[i + 4] - L.pts[i + 1], l = std::hypot(dx, dy);
			if (s + l < 3 || l <= 0) { s += l; continue; }
			const double k = (3 - s) / l;
			Dictionary q;
			q["x"] = L.pts[i] + dx * k; q["y"] = L.pts[i + 1] + dy * k; q["h"] = L.pts[i + 2]; q["yaw"] = std::atan2(dy, dx);
			gates.push_back(q);
			break;
		}
	}
	// The middle of the street rather than of one lane.
	PackedVector2Array line = lane_line(P[ids[0]]);
	if (ids.size() > 1) {
		double best = -2;
		int across = -1;
		const Path &M = P[ids[0]];
		for (size_t i = 1; i < ids.size(); i++) {
			const Path &L = P[ids[i]];
			const size_t e = L.pts.size() - 3, f = M.pts.size() - 3;
			const double c = -((L.pts[e] - L.pts[0]) * (M.pts[f] - M.pts[0]) + (L.pts[e + 1] - L.pts[1]) * (M.pts[f + 1] - M.pts[1]));
			if (c > best) { best = c; across = ids[i]; }
		}
		if (best > 0) for (int64_t i = 0; i < line.size(); i++) {
			const Path &L = P[across];
			const Vector2 q = line[i];
			double d = 1e9; Vector2 n = q;
			for (size_t j = 0; j + 5 < L.pts.size(); j += 3) {
				const Vector2 a(L.pts[j], L.pts[j + 1]), b(L.pts[j + 3], L.pts[j + 4]), v = b - a;
				const double k = v.length_squared() > 0 ? std::min(1.0, std::max(0.0, double((q - a).dot(v) / v.length_squared()))) : 0;
				const Vector2 r = a + v * real_t(k);
				if (r.distance_to(q) < d) { d = r.distance_to(q); n = r; }
			}
			if (d < 9) line[i] = (q + n) / 2;
		}
	}
	o["line"] = line; o["gates"] = gates;
	return o;
}
Array OsmTraffic::jams(double least) const {
	Array a;
	if (!sim) return a;
	for (const Path &L : sim->paths()) if (L.kind == Path::Lane && sim->jam[L.id] >= least) { Dictionary q; q["level"] = sim->jam[L.id]; q["line"] = lane_line(L); a.push_back(q); }
	return a;
}
Dictionary OsmTraffic::metrics() const {
	Dictionary o;
	if (!sim) return o;
	const auto &m = sim->metrics;
	o["time"] = sim->t; o["vehicles"] = vehicle_count(); o["peds"] = ped_count(); o["rail"] = rail_count();
	o["bicycles"] = int(sim->bikes.size());
	o["spawned"] = m.spawned; o["exited"] = m.exited; o["parked"] = m.parked; o["red_entries"] = m.red_entries; o["ped_crossings"] = m.ped_crossings; o["overlaps"] = m.blocked_overlaps; o["forced"] = m.forced;
	return o;
}
void OsmTraffic::_bind_methods() {
	ClassDB::bind_method(D_METHOD("setup", "map", "options"), &OsmTraffic::setup, DEFVAL(Dictionary()));
	ClassDB::bind_method(D_METHOD("step", "dt"), &OsmTraffic::step);
	ClassDB::bind_method(D_METHOD("alpha"), &OsmTraffic::alpha);
	ClassDB::bind_method(D_METHOD("set_others", "numbers"), &OsmTraffic::set_others);
	ClassDB::bind_method(D_METHOD("set_mirror", "on"), &OsmTraffic::set_mirror);
	ClassDB::bind_method(D_METHOD("is_mirror"), &OsmTraffic::is_mirror);
	ClassDB::bind_method(D_METHOD("take", "bytes"), &OsmTraffic::take);
	ClassDB::bind_method(D_METHOD("set_note", "on"), &OsmTraffic::set_note);
	ClassDB::bind_method(D_METHOD("orders"), &OsmTraffic::orders);
	ClassDB::bind_method(D_METHOD("drop_agent", "id", "man"), &OsmTraffic::drop_agent);
	ClassDB::bind_method(D_METHOD("vehicle_by_id", "id"), &OsmTraffic::vehicle_by_id);
	ClassDB::bind_method(D_METHOD("ped_by_id", "id"), &OsmTraffic::ped_by_id);
	ClassDB::bind_method(D_METHOD("set_focus", "x", "y", "r", "r_in"), &OsmTraffic::set_focus, DEFVAL(0.0));
	ClassDB::bind_method(D_METHOD("set_density", "cars", "walkers"), &OsmTraffic::set_density);
	ClassDB::bind_method(D_METHOD("close_street", "x", "y", "least", "most"), &OsmTraffic::close_street);
	ClassDB::bind_method(D_METHOD("open_streets"), &OsmTraffic::open_streets);
	ClassDB::bind_method(D_METHOD("junctions"), &OsmTraffic::junctions);
	ClassDB::bind_method(D_METHOD("force_signals", "x", "y", "r", "state", "secs"), &OsmTraffic::force_signals);
	ClassDB::bind_method(D_METHOD("jams", "least"), &OsmTraffic::jams);
	ClassDB::bind_method(D_METHOD("reseed"), &OsmTraffic::reseed);
	ClassDB::bind_method(D_METHOD("set_size", "size"), &OsmTraffic::set_size);
	ClassDB::bind_method(D_METHOD("close_seats", "x", "y", "r"), &OsmTraffic::close_seats);
	ClassDB::bind_method(D_METHOD("vehicle_count"), &OsmTraffic::vehicle_count);
	ClassDB::bind_method(D_METHOD("ped_count"), &OsmTraffic::ped_count);
	ClassDB::bind_method(D_METHOD("rail_count"), &OsmTraffic::rail_count);
	ClassDB::bind_method(D_METHOD("vehicles_near", "x", "y", "r"), &OsmTraffic::vehicles_near);
	ClassDB::bind_method(D_METHOD("rail_near", "x", "y", "r"), &OsmTraffic::rail_near);
	ClassDB::bind_method(D_METHOD("train", "id"), &OsmTraffic::train);
	ClassDB::bind_method(D_METHOD("train_of", "x", "y", "h", "reach"), &OsmTraffic::train_of);
	ClassDB::bind_method(D_METHOD("drive_train", "id", "hand", "lever", "turn", "glued"), &OsmTraffic::drive_train);
	ClassDB::bind_method(D_METHOD("turn_train", "id"), &OsmTraffic::turn_train);
	ClassDB::bind_method(D_METHOD("retire_train", "id"), &OsmTraffic::retire_train);
	ClassDB::bind_method(D_METHOD("peds_near", "x", "y", "r"), &OsmTraffic::peds_near);
	ClassDB::bind_method(D_METHOD("remove_vehicle", "car"), &OsmTraffic::remove_vehicle);
	ClassDB::bind_method(D_METHOD("remove_ped", "ped"), &OsmTraffic::remove_ped);
	ClassDB::bind_method(D_METHOD("scare", "x", "y", "r", "secs"), &OsmTraffic::scare);
	ClassDB::bind_method(D_METHOD("set_external", "player", "standing", "others"), &OsmTraffic::set_external);
	ClassDB::bind_method(D_METHOD("missed"), &OsmTraffic::missed);
	ClassDB::bind_method(D_METHOD("dodge", "dt", "car", "vx", "vy"), &OsmTraffic::dodge);
	ClassDB::bind_method(D_METHOD("crossings_shut"), &OsmTraffic::crossings_shut);
	ClassDB::bind_method(D_METHOD("dots", "x", "y", "r", "rail"), &OsmTraffic::dots);
	ClassDB::bind_method(D_METHOD("metrics"), &OsmTraffic::metrics);
}

PackedStringArray OsmAgentView::pool_names() { PackedStringArray a; for (const char *n : AgentView::POOL_NAMES) a.push_back(n); return a; }
void OsmAgentView::attach(const String &pool, const Ref<MultiMesh> &mm) {
	for (int p = 0; p < AgentView::POOLS; p++) if (pool == AgentView::POOL_NAMES[p]) { mesh[p] = mm; cap[p] = 0; return; }
	// "<pool>@<level>": attached in this order, 1 first.
	for (int p = 0; p < AgentView::POOLS; p++) for (int l = 1; l < AgentView::LEVELS; l++) if (pool == String(AgentView::POOL_NAMES[p]) + "@" + itos(l)) {
		ERR_FAIL_COND_MSG(v.levels[p] != l - 1, "Levels in order: " + pool);
		more[l - 1][p] = mm; more_cap[l - 1][p] = 0; v.levels[p] = l;
		return;
	}
	for (int p = 0; p < AgentView::CASTERS; p++) if (pool == String("cast_") + AgentView::POOL_NAMES[p]) { cast[p] = mm; cast_cap[p] = 0; return; }
	for (int k = 0; k < 2; k++) if (pool == (k ? "shade_person@1" : "shade_person")) { shade[k] = mm; shade_cap[k] = 0; return; }
	ERR_FAIL_MSG("No such pool: " + pool);
}
int OsmAgentView::count(const String &pool) const { for (int p = 0; p < AgentView::POOLS; p++) if (pool == AgentView::POOL_NAMES[p]) { int n = v.pools[p].count(); for (const auto &l : v.more) n += l[p].count(); return n; } return 0; }
void OsmAgentView::upload(int p) {
	give(v.pools[p], mesh[p], cap[p]);
	for (int l = 0; l < v.levels[p]; l++) give(v.more[l][p], more[l][p], more_cap[l][p]);
	if (p < AgentView::CASTERS) give(v.cast[p], cast[p], cast_cap[p]);
}
void OsmAgentView::give(const AgentView::Buffer &from, const Ref<MultiMesh> &to, int &room) {
	if (to.is_null()) return;
	const int n = from.count();
	if (n > room) {
		room = std::max(16, std::max(n, room * 2));
		to->set_instance_count(0);
		to->set_transform_format(MultiMesh::TRANSFORM_3D);
		to->set_use_colors(true);
		to->set_use_custom_data(true);
		to->set_instance_count(room);
	}
	to->set_visible_instance_count(n);
	if (!n) return;
	PackedFloat32Array b;
	b.resize(int64_t(room) * AgentView::STRIDE);
	std::memcpy(b.ptrw(), from.data.data(), from.data.size() * 4);
	std::memset(b.ptrw() + from.data.size(), 0, (size_t(b.size()) - from.data.size()) * 4);
	to->set_buffer(b);
}
void OsmAgentView::set_frustum(const TypedArray<Plane> &planes, const Vector3 &shade, double slack) {
	v.frustum.clear();
	for (int64_t i = 0; i < planes.size(); i++) { const Plane q = planes[i]; v.frustum.push_back({ q.normal.x, q.normal.y, q.normal.z, q.d }); }
	v.shade = { shade.x, -shade.z, shade.y };
	v.slack = slack;
}
void OsmAgentView::upload_people() {
	if (people.is_null()) return;
	const int n = int(v.rows.size() / (AgentView::ROW * 4));
	const bool more = n > people_cap || !people_cap;
	if (more) people_cap = std::max(64, std::max(n, people_cap * 2));
	PackedByteArray b;
	b.resize(int64_t(people_cap) * AgentView::ROW * 16);
	std::memcpy(b.ptrw(), v.rows.data(), v.rows.size() * 4);
	const Ref<Image> i = Image::create_from_data(AgentView::ROW, people_cap, false, Image::FORMAT_RGBAF, b);
	if (more) people->set_image(i); else if (n) people->update(i);
}
void OsmAgentView::upload_all() {
	if (lights_of.is_valid()) v.signals(lights_of->d.graph);
	for (int p = 0; p < AgentView::POOLS; p++) upload(p);
	for (int k = 0; k < 2; k++) give(v.plain[k], shade[k], shade_cap[k]);
}
void OsmAgentView::build_signals(const Ref<OsmMap> &map) {
	if (map.is_null()) return;
	lights_of = map;
}
void OsmAgentView::update(const Ref<OsmTraffic> &t, double alpha, const Ref<CarSet> &standing, const TypedArray<CarBody> &extra, const TypedArray<PedBody> &peds) {
	v.ground = lights_of.is_valid() ? &lights_of->walk() : nullptr;
	v.begin();
	if (t.is_valid() && t->sim) {
		for (const Vehicle *q : t->sim->vehicles) v.vehicle(*q, alpha);
		if (t->sim->rail) for (const RailCar *c : t->sim->rail->cars) v.vehicle(*c, alpha);
		for (const Walker *w : t->sim->peds) if (const Ragdoll *r = reeling(w)) v.limp(*w, *r); else v.person(*w, alpha, w->ox, w->oy);
		v.lamps(*t->sim);
	}
	v.crew = false;
	if (standing.is_valid()) for (const auto &c : standing->list) v.vehicle(*c->b, 1);
	for (int64_t i = 0; i < extra.size(); i++) { const Ref<CarBody> c = extra[i]; if (c.is_valid()) v.vehicle(*c->b, 1); }
	v.crew = true;
	for (int64_t i = 0; i < peds.size(); i++) { const Ref<PedBody> p = peds[i]; if (p.is_valid() && p->rag) v.limp(*p->p, *p->rag); else if (p.is_valid()) v.person(*p->p, 1, p->get_ox(), p->get_oy()); }
	if (due) {
		due = false;
		Shot &s = tape.back();
		auto near = [&](double x, double y) { return std::fabs(x - v.cull_x) < v.cull_r + 15 && std::fabs(y - v.cull_y) < v.cull_r + 15; };
		auto car = [&](const Body &b) { if (near(b.x, b.y)) s.cars.push_back(b); };
		auto man = [&](const Person &p, double ox, double oy) { if (near(p.x, p.y)) { s.people.push_back(p); Person &q = s.people.back(); q.x += ox; q.y += oy; } };
		if (t.is_valid() && t->sim) {
			for (const Vehicle *q : t->sim->vehicles) car(*q);
			if (t->sim->rail) for (const RailCar *c : t->sim->rail->cars) car(*c);
			for (const Walker *w : t->sim->peds) if (const Ragdoll *r = reeling(w)) s.limp.push_back({ *w, *r }); else man(*w, w->ox, w->oy);
		}
		if (standing.is_valid()) for (const auto &c : standing->list) car(*c->b);
		for (int64_t i = 0; i < extra.size(); i++) { const Ref<CarBody> c = extra[i]; if (c.is_valid()) car(*c->b); }
		for (int64_t i = 0; i < peds.size(); i++) { const Ref<PedBody> p = peds[i]; if (p.is_valid() && p->rag) s.limp.push_back({ *p->p, *p->rag }); else if (p.is_valid()) man(*p->p, p->get_ox(), p->get_oy()); }
	}
	v.finish();
	upload_all();
	upload_people();
}
void OsmAgentView::watch(double now, const Vector3 &at, bool on) {
	if (!on || (!tape.empty() && now < tape.back().t)) { tape.clear(); due = false; if (!on) return; }
	if (!tape.empty() && now - tape.back().t < 0.049) return;
	tape.emplace_back();
	tape.back().t = now; tape.back().at = at; due = true;
	while (tape.front().t < now - 12) tape.pop_front();
}
Vector3 OsmAgentView::replay(double back) {
	if (tape.size() < 2) return tape.empty() ? Vector3() : tape.back().at;
	const double when = tape.back().t - back;
	size_t i = 1;
	while (i + 1 < tape.size() && tape[i].t < when) i++;
	const Shot &a = tape[i - 1], &b = tape[i];
	const double k = std::max(0.0, std::min(1.0, (when - a.t) / std::max(1e-6, b.t - a.t)));
	std::unordered_map<int, const Body *> cars;
	std::unordered_map<int, const Person *> people;
	for (const Body &q : a.cars) cars[q.id] = &q;
	for (const Person &q : a.people) people[q.id] = &q;
	v.begin();
	for (Body q : b.cars) {
		const auto f = cars.find(q.id);
		q.settle(); q.curved = false;
		if (f != cars.end() && std::fabs(f->second->x - q.x) < 6 && std::fabs(f->second->y - q.y) < 6) { const Body &o = *f->second; q.px = o.x; q.py = o.y; q.ph = o.h; q.pyaw = o.yaw; q.ppitch = o.pitch; }
		v.vehicle(q, k);
	}
	for (Person q : b.people) {
		const auto f = people.find(q.id);
		q.px = q.x; q.py = q.y; q.ph = q.h; q.pyaw = q.yaw;
		if (f != people.end() && std::fabs(f->second->x - q.x) < 3 && std::fabs(f->second->y - q.y) < 3) { const Person &o = *f->second; q.px = o.x; q.py = o.y; q.ph = o.h; q.pyaw = o.yaw; q.gait = o.gait + (q.gait - o.gait) * (std::fabs(q.gait - o.gait) < 1 ? k : 1); }
		v.person(q, k, 0, 0);
	}
	for (const Limp &q : b.limp) v.limp(q.p, q.r);
	v.finish();
	upload_all();
	upload_people();
	return a.at.lerp(b.at, real_t(k));
}
void OsmAgentView::set_fleet(int n) { fleet = n; }
void OsmAgentView::set_livery(const PackedInt32Array &a) {
	if (a.size() != 18) return;
	v.painted = a[0] != 0; v.tone_police = a[1]; v.tone_others = a[2];
	AgentView::Outfit *const to[] = { &v.police, &v.medic, &v.fire };
	for (int i = 0; i < 3; i++) *to[i] = { uint32_t(a[3 + i * 5]), uint32_t(a[4 + i * 5]), uint32_t(a[5 + i * 5]), uint32_t(a[6 + i * 5]), uint32_t(a[7 + i * 5]) };
}
// The people of the story: an id each, then the numbers of AgentView::Look.
void OsmAgentView::set_cast(const PackedInt32Array &a) {
	const int n = AgentView::LOOK_NUMBERS + 1;
	v.known.clear();
	for (int64_t i = 0; i + n <= a.size(); i += n) {
		AgentView::Look &l = v.known[a[i]];
		int *const to[] = { &l.face, &l.cut, &l.hair, &l.skin, &l.iris, &l.top, &l.legs, &l.trousers, &l.cap, &l.cap_c, &l.extras, &l.extras_c, &l.under, &l.neck, &l.fat, &l.skull, &l.skull_n, &l.skull2, &l.skull2_n };
		for (int k = 0; k < n - 1; k++) *to[k] = a[i + 1 + k];
	}
}
void OsmAgentView::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_cast", "numbers"), &OsmAgentView::set_cast);
	ClassDB::bind_static_method("OsmAgentView", D_METHOD("people_row"), &OsmAgentView::people_row);
	ClassDB::bind_method(D_METHOD("set_livery", "numbers"), &OsmAgentView::set_livery);
	ClassDB::bind_method(D_METHOD("set_fleet", "which"), &OsmAgentView::set_fleet);
	ClassDB::bind_static_method("OsmAgentView", D_METHOD("pool_names"), &OsmAgentView::pool_names);
	ClassDB::bind_method(D_METHOD("attach", "pool", "multimesh"), &OsmAgentView::attach);
	ClassDB::bind_method(D_METHOD("set_cull", "x", "y", "r"), &OsmAgentView::set_cull);
	ClassDB::bind_method(D_METHOD("set_look", "night", "time", "semantic"), &OsmAgentView::set_look);
	ClassDB::bind_method(D_METHOD("set_people", "texture"), &OsmAgentView::set_people);
	ClassDB::bind_method(D_METHOD("set_eye", "at", "fine"), &OsmAgentView::set_eye);
	ClassDB::bind_method(D_METHOD("set_frustum", "planes", "shade", "slack"), &OsmAgentView::set_frustum);
	ClassDB::bind_method(D_METHOD("set_dress", "of", "reach", "evening"), &OsmAgentView::set_dress);
	ClassDB::bind_method(D_METHOD("set_air", "celsius"), &OsmAgentView::set_air);
	ClassDB::bind_method(D_METHOD("grip"), &OsmAgentView::grip);
	ClassDB::bind_method(D_METHOD("set_rain", "rain"), &OsmAgentView::set_rain);
	ClassDB::bind_method(D_METHOD("set_held", "on"), &OsmAgentView::set_held);
	ClassDB::bind_method(D_METHOD("set_size", "size"), &OsmAgentView::set_size);
	ClassDB::bind_method(D_METHOD("set_casters", "n"), &OsmAgentView::set_casters);
	ClassDB::bind_method(D_METHOD("set_costume", "on"), &OsmAgentView::set_costume);
	ClassDB::bind_method(D_METHOD("set_outfit", "costume"), &OsmAgentView::set_outfit);
	ClassDB::bind_method(D_METHOD("set_steady", "on"), &OsmAgentView::set_steady);
	ClassDB::bind_method(D_METHOD("set_hover", "metres", "light"), &OsmAgentView::set_hover);
	ClassDB::bind_method(D_METHOD("set_jacket", "rgb"), &OsmAgentView::set_jacket);
	ClassDB::bind_method(D_METHOD("build_signals", "map"), &OsmAgentView::build_signals);
	ClassDB::bind_method(D_METHOD("update", "traffic", "alpha", "standing", "extra_cars", "extra_peds"), &OsmAgentView::update);
	ClassDB::bind_method(D_METHOD("count", "pool"), &OsmAgentView::count);
	ClassDB::bind_method(D_METHOD("has_shades"), &OsmAgentView::has_shades);
	ClassDB::bind_method(D_METHOD("watch", "now", "at", "on"), &OsmAgentView::watch);
	ClassDB::bind_method(D_METHOD("replay_length"), &OsmAgentView::replay_length);
	ClassDB::bind_method(D_METHOD("replay", "back"), &OsmAgentView::replay);
	ClassDB::bind_method(D_METHOD("set_native", "most", "own"), &OsmAgentView::set_native);
	ClassDB::bind_method(D_METHOD("lights"), &OsmAgentView::lights);
}

} // namespace osmcore
