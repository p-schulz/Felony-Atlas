#include "feed_gd.h"
#include <godot_cpp/core/class_db.hpp>
#include <cstring>

using namespace godot;

namespace osmcore {

static Array to_array(const NetWriter &w) {
	Array a;
	for (const auto &p : w.packets) { PackedByteArray b; b.resize(int64_t(p.size())); std::memcpy(b.ptrw(), p.data(), p.size()); a.push_back(b); }
	return a;
}
bool OsmFeed::due(std::unordered_map<int, Told> &m, int id, int every, bool &full) {
	Told &q = m[id];
	const bool known = q.full >= 0;
	q.seen = turn;
	if (known && every > 1 && (turn + (id & 0xffff)) % every != 0) return false;
	// Once in a while all about it: the last one may have been lost.
	full = !known || turn - q.full >= 25 + (id & 7);
	if (full) q.full = turn;
	return true;
}
void OsmFeed::prune() {
	if (turn % 20) return;
	for (auto *m : { &told_v, &told_p }) for (auto it = m->begin(); it != m->end();) if (turn - it->second.seen > 20) it = m->erase(it); else ++it;
}
Array OsmFeed::traffic(const Ref<OsmTraffic> &t, double x, double y, double h, double r) {
	if (t.is_null() || !t->sim) return Array();
	turn++;
	const TrafficSim &S = *t->sim;
	NetWriter w(x, y, h, S.t);
	r = std::min(r, 600.0);
	for (const Vehicle *v : S.vehicles) {
		const double d = jhypot(v->x - x, v->y - y);
		bool full = false;
		if (d > r || !due(told_v, v->id, d < 90 ? 1 : 3, full)) continue;
		NetVehicle n;
		n.b = *v; n.full = full;
		w.vehicle(n);
	}
	for (const Walker *p : S.peds) {
		const double d = jhypot(p->x - x, p->y - y);
		bool full = false;
		if (d > r || !due(told_p, p->id, d < 60 ? 1 : d < 130 ? 3 : 5, full)) continue;
		NetPerson n;
		n.p = *p; n.full = full; n.p.x += p->ox; n.p.y += p->oy;
		n.v = p->halt ? 0 : jhypot(p->x - p->px, p->y - p->py) / DT;
		w.person(n);
	}
	if (S.rail) {
		if (turn % 2 == 0) for (const auto &T : S.rail->trains) for (size_t i = 0; i < T->cars.size() && i < 16; i++) {
			const RailCar &c = T->cars[i];
			if (c.out >= 1.2 || jhypot(c.x - x, c.y - y) > r + 60) continue;
			NetVehicle n;
			n.b = c; n.b.rail = true; n.train = T->id; n.index = int(i); n.rail_class = rail_class_id(T->cls); n.dwells = T->dwell > 0; n.leaves = T->exiting || T->dying;
			n.full = true;
			w.vehicle(n);
		}
		if (turn % 5 == 0) { const auto &s = S.rail->shut(); w.shut({ s.begin(), s.end() }); }
	}
	prune();
	return to_array(w);
}
Array OsmFeed::bodies(const TypedArray<CarBody> &cars, const TypedArray<PedBody> &peds, double x, double y, double h) {
	turn++;
	NetWriter w(x, y, h, 0);
	for (int64_t i = 0; i < cars.size() && i < 60; i++) {
		const Ref<CarBody> c = cars[i];
		bool full = false;
		if (c.is_null() || std::fabs(c->b->x - x) > 600 || std::fabs(c->b->y - y) > 600 || !due(told_v, c->b->id, 1, full)) continue;
		NetVehicle n;
		n.b = *c->b; n.b.rail = false; n.full = full;
		w.vehicle(n);
	}
	for (int64_t i = 0; i < peds.size() && i < 60; i++) {
		const Ref<PedBody> q = peds[i];
		bool full = false;
		if (q.is_null() || std::fabs(q->p->x - x) > 600 || std::fabs(q->p->y - y) > 600 || !due(told_p, q->p->id, 1, full)) continue;
		NetPerson n;
		n.p = *q->p; n.full = full; n.p.x += q->get_ox(); n.p.y += q->get_oy();
		// Scripts put people somewhere; how fast that was has to be found out.
		Told &o = told_p[q->p->id];
		const double d = jhypot(n.p.x - o.x, n.p.y - o.y);
		o.v = o.at && turn > o.at && d < 3 ? o.v * 0.5 + d / (DT * double(turn - o.at)) * 0.5 : 0;
		o.x = n.p.x; o.y = n.p.y; o.at = turn;
		n.v = n.p.state == P_STAND || n.p.halt ? 0 : o.v;
		w.person(n);
	}
	prune();
	return to_array(w);
}
void OsmFeed::_bind_methods() {
	ClassDB::bind_method(D_METHOD("traffic", "traffic", "x", "y", "h", "r"), &OsmFeed::traffic);
	ClassDB::bind_method(D_METHOD("bodies", "cars", "peds", "x", "y", "h"), &OsmFeed::bodies);
	ClassDB::bind_method(D_METHOD("forget"), &OsmFeed::forget);
}

bool OsmGhosts::take(int slot, const PackedByteArray &b) {
	NetSink s;
	s.vehicle = [&](const NetVehicle &v) {
		const int64_t k = key(slot, false, v.b.id);
		if (v.b.rail || (!all.count(k) && (!v.full || count(slot) >= 140))) return;
		One &o = all[k];
		const bool fresh = o.car.is_null();
		if (fresh) { o.car.instantiate(); o.slot = slot; o.car->own.id = v.b.id; }
		Body &q = o.car->own;
		net_dress(q, v);
		q.v = v.b.v;
		o.e = { v.b.x, v.b.y, v.b.h, v.b.yaw, v.b.pitch, v.b.roll, v.b.v, 0 };
		if (fresh) { q.x = v.b.x; q.y = v.b.y; q.h = v.b.h; q.yaw = v.b.yaw; q.pitch = v.b.pitch; q.settle(); }
	};
	s.person = [&](const NetPerson &v) {
		const int64_t k = key(slot, true, v.p.id);
		if (!all.count(k) && (!v.full || count(slot) >= 140)) return;
		One &o = all[k];
		const bool fresh = o.ped.is_null();
		if (fresh) { o.ped.instantiate(); o.slot = slot; o.ped->own.id = v.p.id; }
		net_dress(o.ped->own, v);
		o.e = { v.p.x, v.p.y, v.p.h, v.p.yaw, 0, 0, v.v, 0 };
		if (fresh) o.ped->place(v.p.x, v.p.y, v.p.h, v.p.yaw);
	};
	return net_read(b.ptr(), size_t(b.size()), s);
}
void OsmGhosts::step(double dt) {
	const double k = 1 - std::exp(-dt * 6), turn = 1 - std::exp(-dt * 9);
	for (auto it = all.begin(); it != all.end();) {
		One &o = it->second;
		Echo &e = o.e;
		e.age += dt;
		if (e.age > 1.2) { it = all.erase(it); continue; }
		const double c = std::cos(e.yaw), s = std::sin(e.yaw), go = e.age < 0.5 ? e.v * dt : 0, ahead = std::min(e.age, 0.5) * e.v, tx = e.x + c * ahead, ty = e.y + s * ahead;
		auto lead = [&](double &x, double &y, double &h, double &yaw) {
			x += c * go; y += s * go;
			if (jhypot(tx - x, ty - y) > 9) { x = tx; y = ty; h = e.h; yaw = e.yaw; return; }
			x += (tx - x) * k; y += (ty - y) * k; h += (e.h - h) * k; yaw += std::remainder(e.yaw - yaw, 2 * PI) * turn;
		};
		if (o.car.is_valid()) { Body &b = o.car->own; lead(b.x, b.y, b.h, b.yaw); b.pitch += (e.pitch - b.pitch) * k; b.roll += (e.roll - b.roll) * k; b.settle(); }
		else {
			Person &p = o.ped->own;
			lead(p.x, p.y, p.h, p.yaw);
			p.px = p.x; p.py = p.y; p.ph = p.h; p.pyaw = p.yaw;
			if (e.v > 0.05) p.gait += e.v * dt * stride_rate(p.pace) / std::max(0.2, p.size);
		}
		++it;
	}
}
TypedArray<CarBody> OsmGhosts::cars() const { TypedArray<CarBody> a; for (const auto &q : all) if (q.second.car.is_valid()) a.push_back(q.second.car); return a; }
TypedArray<PedBody> OsmGhosts::peds() const { TypedArray<PedBody> a; for (const auto &q : all) if (q.second.ped.is_valid()) a.push_back(q.second.ped); return a; }
int OsmGhosts::owner(const Ref<RefCounted> &o) const { for (const auto &q : all) if (o.ptr() == static_cast<RefCounted *>(q.second.car.ptr()) || o.ptr() == static_cast<RefCounted *>(q.second.ped.ptr())) return o.is_null() ? -1 : q.second.slot; return -1; }
void OsmGhosts::drop(int slot) { for (auto it = all.begin(); it != all.end();) if (slot < 0 || it->second.slot == slot) it = all.erase(it); else ++it; }
void OsmGhosts::_bind_methods() {
	ClassDB::bind_method(D_METHOD("take", "slot", "bytes"), &OsmGhosts::take);
	ClassDB::bind_method(D_METHOD("step", "dt"), &OsmGhosts::step);
	ClassDB::bind_method(D_METHOD("cars"), &OsmGhosts::cars);
	ClassDB::bind_method(D_METHOD("peds"), &OsmGhosts::peds);
	ClassDB::bind_method(D_METHOD("owner", "body"), &OsmGhosts::owner);
	ClassDB::bind_method(D_METHOD("drop", "slot"), &OsmGhosts::drop);
	ClassDB::bind_method(D_METHOD("lose", "slot", "id", "man"), &OsmGhosts::lose);
}

} // namespace osmcore
