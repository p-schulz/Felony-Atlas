#include "agents_gd.h"
#include <godot_cpp/core/class_db.hpp>

using namespace godot;

namespace osmcore {

#define OC_BIND(C, vt, name) \
	ClassDB::bind_method(D_METHOD("get_" #name), &C::get_##name); \
	ClassDB::bind_method(D_METHOD("set_" #name, "value"), &C::set_##name); \
	ADD_PROPERTY(PropertyInfo(Variant::vt, #name), "set_" #name, "get_" #name);

double CarBody::distance_to_point(double x, double y) const {
	const double c = std::cos(b->yaw), s = std::sin(b->yaw), dx = x - b->x, dy = y - b->y;
	const double a = dx * c + dy * s, q = -dx * s + dy * c;
	return jhypot(std::max(0.0, std::fabs(a) - b->L / 2), std::max(0.0, std::fabs(q) - b->W / 2));
}
PackedFloat64Array CarBody::push_apart(double x, double y, double yaw, double L, double W, const Ref<CarBody> &oc) {
	PackedFloat64Array out;
	if (oc.is_null()) return out;
	const Body &o = *oc->b;
	const double ax[2] = { std::cos(yaw), std::sin(yaw) }, ay[2] = { -ax[1], ax[0] }, bx[2] = { std::cos(o.yaw), std::sin(o.yaw) }, by[2] = { -bx[1], bx[0] };
	const double dx = x - o.x, dy = y - o.y;
	double best = INF, nx = 0, ny = 0;
	for (const double *n : { ax, ay, bx, by }) {
		auto dot = [&](const double *u) { return std::fabs(u[0] * n[0] + u[1] * n[1]); };
		const double ra = L / 2 * dot(ax) + W / 2 * dot(ay), rb = o.L / 2 * dot(bx) + o.W / 2 * dot(by), dist = dx * n[0] + dy * n[1], over = ra + rb - std::fabs(dist);
		if (over <= 0) return out;
		if (over < best) { best = over; const double k = dist >= 0 ? 1 : -1; nx = n[0] * k; ny = n[1] * k; }
	}
	out.resize(4);
	out[0] = nx * best; out[1] = ny * best; out[2] = nx; out[3] = ny;
	return out;
}

void CarBody::_bind_methods() {
	OC_BIND(CarBody, INT, id) OC_BIND(CarBody, STRING, type)
	OC_BIND(CarBody, FLOAT, x) OC_BIND(CarBody, FLOAT, y) OC_BIND(CarBody, FLOAT, h) OC_BIND(CarBody, FLOAT, yaw) OC_BIND(CarBody, FLOAT, pitch)
	OC_BIND(CarBody, FLOAT, L) OC_BIND(CarBody, FLOAT, W) OC_BIND(CarBody, FLOAT, H) OC_BIND(CarBody, FLOAT, v) OC_BIND(CarBody, FLOAT, out) OC_BIND(CarBody, FLOAT, turret_yaw)
	OC_BIND(CarBody, INT, brake) OC_BIND(CarBody, INT, color)
	OC_BIND(CarBody, BOOL, lights_off) OC_BIND(CarBody, BOOL, police) OC_BIND(CarBody, BOOL, siren) OC_BIND(CarBody, BOOL, wreck) OC_BIND(CarBody, BOOL, rail)
	OC_BIND(CarBody, FLOAT, hp) OC_BIND(CarBody, FLOAT, burn) OC_BIND(CarBody, FLOAT, smoke) OC_BIND(CarBody, FLOAT, hit_at) OC_BIND(CarBody, FLOAT, crime_at)
	OC_BIND(CarBody, FLOAT, blood_m) OC_BIND(CarBody, FLOAT, track_acc)
	OC_BIND(CarBody, BOOL, curb) OC_BIND(CarBody, BOOL, loose) OC_BIND(CarBody, BOOL, used) OC_BIND(CarBody, BOOL, starter) OC_BIND(CarBody, BOOL, job) OC_BIND(CarBody, BOOL, solid_only)
	OC_BIND(CarBody, STRING, where)
	ClassDB::bind_method(D_METHOD("is_simulated"), &CarBody::is_simulated);
	ClassDB::bind_method(D_METHOD("settle"), &CarBody::settle);
	ClassDB::bind_method(D_METHOD("place", "x", "y", "h", "yaw", "pitch"), &CarBody::place, DEFVAL(0.0));
	ClassDB::bind_method(D_METHOD("distance_to_point", "x", "y"), &CarBody::distance_to_point);
	ClassDB::bind_static_method("CarBody", D_METHOD("push_apart", "x", "y", "yaw", "length", "width", "other"), &CarBody::push_apart);
}

void PedBody::_bind_methods() {
	OC_BIND(PedBody, INT, id) OC_BIND(PedBody, INT, state) OC_BIND(PedBody, INT, shirt) OC_BIND(PedBody, INT, shirt_hex)
	OC_BIND(PedBody, FLOAT, x) OC_BIND(PedBody, FLOAT, y) OC_BIND(PedBody, FLOAT, h) OC_BIND(PedBody, FLOAT, yaw)
	OC_BIND(PedBody, FLOAT, size) OC_BIND(PedBody, FLOAT, gait) OC_BIND(PedBody, FLOAT, scale) OC_BIND(PedBody, FLOAT, fall)
	OC_BIND(PedBody, FLOAT, ox) OC_BIND(PedBody, FLOAT, oy)
	ClassDB::bind_method(D_METHOD("is_simulated"), &PedBody::is_simulated);
	ClassDB::bind_method(D_METHOD("place", "x", "y", "h", "yaw"), &PedBody::place);
}

bool CarSet::has(const Ref<CarBody> &c) const { return std::find(list.begin(), list.end(), c) != list.end(); }
bool CarSet::erase(const Ref<CarBody> &c) {
	const auto it = std::find(list.begin(), list.end(), c);
	if (it == list.end()) return false;
	list.erase(it);
	return true;
}
TypedArray<CarBody> CarSet::near(double x, double y, double r) const {
	TypedArray<CarBody> a;
	for (const auto &c : list) if (std::fabs(c->b->x - x) < r && std::fabs(c->b->y - y) < r) a.push_back(c);
	return a;
}
TypedArray<CarBody> CarSet::moved() const {
	TypedArray<CarBody> a;
	for (const auto &c : list) if (!c->curb) a.push_back(c);
	return a;
}
void CarSet::_bind_methods() {
	ClassDB::bind_method(D_METHOD("add", "car"), &CarSet::add);
	ClassDB::bind_method(D_METHOD("has", "car"), &CarSet::has);
	ClassDB::bind_method(D_METHOD("erase", "car"), &CarSet::erase);
	ClassDB::bind_method(D_METHOD("size"), &CarSet::size);
	ClassDB::bind_method(D_METHOD("at", "index"), &CarSet::at);
	ClassDB::bind_method(D_METHOD("near", "x", "y", "r"), &CarSet::near);
	ClassDB::bind_method(D_METHOD("moved"), &CarSet::moved);
}

} // namespace osmcore
