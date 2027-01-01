#include "agents_gd.h"
#include "../view/shapes.h"
#include "map_gd.h"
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
PackedFloat64Array CarBody::panel(int i) const {
	PackedFloat64Array a;
	const int m = b->type == VType::Car ? car_model(*b) : b->type == VType::Van ? 5 : b->type == VType::Truck ? 7 : -1;
	Panel p;
	if (m < 0 || !panel_of(b->police ? 5 : b->ambulance ? 10 : model_of(m).layer, i, p)) return a;
	const double k = b->W / model_of(m).W;
	a.push_back((m == 7 ? b->L / 2 - 1.15 * k : 0) + k * p.mid[0]); a.push_back(-k * p.mid[2]); a.push_back(k * p.mid[1]);
	return a;
}
PackedFloat64Array CarBody::way_in() const {
	PackedFloat64Array a;
	int m = -1;
	switch (b->type) {
		case VType::Car: m = car_model(*b); break;
		case VType::Van: m = 5; break;
		case VType::Bus: m = 6; break;
		case VType::Truck: m = 7; break;
		case VType::Tram: m = 8; break;
		default: break;
	}
	if (m < 0) { for (double v : { 0.0, 0.0, 0.0, b->H * 0.4, 0.0, 0.0, 0.0 }) a.push_back(v); return a; }
	const VehicleModel &M = model_of(m);
	const DoorShape &D = door_of(M.layer);
	const double k = b->W / M.W, off = m == 7 ? b->L / 2 - 1.15 * k : 0, kx = (m == 7 ? k : b->L / M.L) * (m == 8 && b->lights_off ? -1 : 1);
	const bool leaves = D.half > 0;
	for (double v : { off + kx * (leaves ? D.x0 : (D.x0 + D.x1) / 2), off + kx * D.seat[0], k * D.seat[2], k * D.seat[1], k * D.y0, leaves ? 2.0 : 1.0, leaves ? off + kx * D.x1 : 0.0 }) a.push_back(v);
	return a;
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
	// Where they touch: the middle of all corners of one inside the other.
	double cx = 0, cy = 0;
	int n = 0;
	auto corners = [&](double qx, double qy, const double *u, const double *w, double l, double b, double rx, double ry, const double *ru, const double *rw, double rl, double rb) {
		for (int i = -1; i <= 1; i += 2) for (int j = -1; j <= 1; j += 2) {
			const double px = qx + u[0] * i * l / 2 + w[0] * j * b / 2, py = qy + u[1] * i * l / 2 + w[1] * j * b / 2, ex = px - rx, ey = py - ry;
			if (std::fabs(ex * ru[0] + ey * ru[1]) <= rl / 2 + 0.02 && std::fabs(ex * rw[0] + ey * rw[1]) <= rb / 2 + 0.02) { cx += px; cy += py; n++; }
		}
	};
	corners(x, y, ax, ay, L, W, o.x, o.y, bx, by, o.L, o.W);
	corners(o.x, o.y, bx, by, o.L, o.W, x, y, ax, ay, L, W);
	out.resize(6);
	out[4] = n ? cx / n : (x + o.x) / 2; out[5] = n ? cy / n : (y + o.y) / 2;
	out[0] = nx * best; out[1] = ny * best; out[2] = nx; out[3] = ny;
	return out;
}

void CarBody::_bind_methods() {
	OC_BIND(CarBody, INT, id) OC_BIND(CarBody, STRING, type)
	OC_BIND(CarBody, FLOAT, x) OC_BIND(CarBody, FLOAT, y) OC_BIND(CarBody, FLOAT, h) OC_BIND(CarBody, FLOAT, yaw) OC_BIND(CarBody, FLOAT, pitch)
	OC_BIND(CarBody, FLOAT, L) OC_BIND(CarBody, FLOAT, W) OC_BIND(CarBody, FLOAT, H) OC_BIND(CarBody, FLOAT, v) OC_BIND(CarBody, FLOAT, out) OC_BIND(CarBody, FLOAT, turret_yaw) OC_BIND(CarBody, FLOAT, roll)
	OC_BIND(CarBody, INT, rider) OC_BIND(CarBody, FLOAT, gait) OC_BIND(CarBody, FLOAT, door) OC_BIND(CarBody, INT, dents) OC_BIND(CarBody, INT, glass) OC_BIND(CarBody, INT, torn) OC_BIND(CarBody, INT, only) OC_BIND(CarBody, BOOL, last)
	ClassDB::bind_method(D_METHOD("way_in"), &CarBody::way_in);
	ClassDB::bind_method(D_METHOD("panel", "i"), &CarBody::panel);
	ClassDB::bind_method(D_METHOD("is_two_wheeled"), &CarBody::is_two_wheeled);
	OC_BIND(CarBody, INT, brake) OC_BIND(CarBody, INT, color)
	OC_BIND(CarBody, BOOL, lights_off) OC_BIND(CarBody, BOOL, police) OC_BIND(CarBody, BOOL, ambulance) OC_BIND(CarBody, BOOL, siren) OC_BIND(CarBody, BOOL, hazard) OC_BIND(CarBody, BOOL, flat) OC_BIND(CarBody, INT, service) OC_BIND(CarBody, BOOL, wreck) OC_BIND(CarBody, BOOL, rail)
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

void PedBody::go_limp(const Vector3 &v, const Vector3 &push, double hit_h, double feet) {
	rag = std::make_unique<Ragdoll>(*p, get_ox(), get_oy(), V3{ v.x, v.y, v.z }, V3{ push.x, push.y, push.z }, hit_h, feet);
}
int PedBody::step_reel(double dt, const Ref<OsmMap> &map, const TypedArray<CarBody> &cars) {
	if (!rag || map.is_null()) return 1;
	std::vector<const Body *> list;
	for (int64_t i = 0; i < cars.size(); i++) { const Ref<CarBody> c = cars[i]; if (c.is_valid()) list.push_back(c->b); }
	rag->step(dt, map->d.grid, list);
	V3 at = rag->stands();
	if (!rag->up && !rag->rising) at.z -= 0.12 * p->size;
	// Someone of the traffic keeps their place in it and stands beside it.
	if (sim) { sim->ox = at.x - sim->x; sim->oy = at.y - sim->y; sim->hold = 0.25; }
	else place(at.x, at.y, at.z, rag->rising ? rag->facing : p->yaw);
	if (rag->rising ? !rag->risen() : !rag->up || !rag->steady()) return rag->rising ? 3 : rag->up ? 0 : 2;
	rag.reset();
	return 1;
}
bool PedBody::stop_for(double secs, int aim, double yaw) {
	if (!sim || rag || sim->ride || sim->fear > 0.3 || sim->out > 0 || sim->leap > 0 || (sim->state != P_WALK && sim->state != P_STAND)) return false;
	if (!sim->halt) sim->back = sim->yaw;
	sim->halt = true; sim->hold = secs; sim->aim = aim; sim->face = yaw;
	return true;
}
bool PedBody::rise(const Ref<OsmMap> &map) { return rag && map.is_valid() && rag->rise(sim ? p->yaw : NAN, map->d.grid); }
bool PedBody::step_limp(double dt, const Ref<OsmMap> &map, const TypedArray<CarBody> &cars) {
	if (!rag || map.is_null()) return false;
	std::vector<const Body *> list;
	for (int64_t i = 0; i < cars.size(); i++) { const Ref<CarBody> c = cars[i]; if (c.is_valid()) list.push_back(c->b); }
	const bool moving = rag->step(dt, map->d.grid, list);
	const V3 c = rag->centre();
	p->x = p->px = c.x; p->y = p->py = c.y; p->h = p->ph = c.z - 0.1;
	return moving;
}
PackedVector3Array PedBody::bones() const {
	PackedVector3Array a;
	if (!rag) return a;
	auto add = [&](const V3 &v) { a.push_back(Vector3(real_t(v.x), real_t(v.y), real_t(v.z))); };
	for (const V3 &v : rag->at) add(v);
	if (rag->up) { V3 w = rag->weight(), s = rag->stops(); s.z = rag->stands().z; add(w); add(s); add(rag->foot(0)); add(rag->foot(1)); }
	return a;
}
void PedBody::tune(const Dictionary &o) {
	Tuning t;
	t.gravity = o.get("gravity", 1.0); t.muscle = o.get("muscle", 1.0); t.balance = o.get("balance", 1.0); t.joints = o.get("joints", true); t.weight = o.get("weight", true);
	Ragdoll::tune = t;
}
void PedBody::_bind_methods() {
	ClassDB::bind_method(D_METHOD("pull", "joint", "to"), &PedBody::pull);
	ClassDB::bind_method(D_METHOD("bones"), &PedBody::bones);
	ClassDB::bind_static_method("PedBody", D_METHOD("tune", "options"), &PedBody::tune);
	ClassDB::bind_static_method("PedBody", D_METHOD("clips", "on"), &PedBody::clips);
	ClassDB::bind_method(D_METHOD("play", "deed", "secs", "again"), &PedBody::play, DEFVAL(0.0), DEFVAL(true));
	ClassDB::bind_method(D_METHOD("playing"), &PedBody::playing);
	ClassDB::bind_static_method("PedBody", D_METHOD("stride", "pace", "motion"), &PedBody::stride);
	OC_BIND(PedBody, INT, ride) OC_BIND(PedBody, INT, act) OC_BIND(PedBody, FLOAT, leap) OC_BIND(PedBody, FLOAT, into)
	ClassDB::bind_method(D_METHOD("going"), &PedBody::going);
	ClassDB::bind_method(D_METHOD("go_limp", "velocity", "push", "height", "feet"), &PedBody::go_limp, DEFVAL(0.0));
	ClassDB::bind_method(D_METHOD("hit", "push", "height", "feet"), &PedBody::hit, DEFVAL(0.0));
	ClassDB::bind_method(D_METHOD("step_reel", "dt", "map", "cars"), &PedBody::step_reel);
	ClassDB::bind_method(D_METHOD("take", "from"), &PedBody::take);
	ClassDB::bind_method(D_METHOD("rise", "map"), &PedBody::rise);
	ClassDB::bind_method(D_METHOD("on_feet"), &PedBody::on_feet);
	ClassDB::bind_method(D_METHOD("step_limp", "dt", "map", "cars"), &PedBody::step_limp);
	ClassDB::bind_method(D_METHOD("shove", "velocity", "x", "y", "h", "r"), &PedBody::shove);
	ClassDB::bind_method(D_METHOD("is_limp"), &PedBody::is_limp);
	ClassDB::bind_method(D_METHOD("is_santa"), &PedBody::is_santa);
	ClassDB::bind_method(D_METHOD("errand"), &PedBody::get_errand);
	ClassDB::bind_method(D_METHOD("stop_for", "seconds", "aim", "yaw"), &PedBody::stop_for);
	ClassDB::bind_method(D_METHOD("is_stopped"), &PedBody::is_stopped);
	ClassDB::bind_static_method("PedBody", D_METHOD("set_christmas", "on"), &PedBody::set_christmas);
	ClassDB::bind_static_method("PedBody", D_METHOD("set_feast", "i"), &PedBody::set_feast);
	ClassDB::bind_method(D_METHOD("get_costume"), &PedBody::get_costume);
	OC_BIND(PedBody, INT, aim) OC_BIND(PedBody, INT, arm) OC_BIND(PedBody, FLOAT, rest_ahead) OC_BIND(PedBody, FLOAT, rest_up) OC_BIND(PedBody, FLOAT, rest_out) OC_BIND(PedBody, FLOAT, pace) OC_BIND(PedBody, FLOAT, course) OC_BIND(PedBody, BOOL, air) OC_BIND(PedBody, FLOAT, vault) OC_BIND(PedBody, INT, motion) OC_BIND(PedBody, INT, move) OC_BIND(PedBody, FLOAT, strike)
	OC_BIND(PedBody, FLOAT, burnt) OC_BIND(PedBody, INT, id) OC_BIND(PedBody, INT, state) OC_BIND(PedBody, INT, shirt) OC_BIND(PedBody, INT, shirt_hex)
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
TypedArray<CarBody> CarSet::of(const PackedStringArray &types) const {
	uint64_t want = 0;
	for (const String &t : types) want |= uint64_t(1) << int(type_from_name(t.utf8().get_data()));
	TypedArray<CarBody> a;
	for (const auto &c : list) if (want >> int(c->b->type) & 1) a.push_back(c);
	return a;
}
TypedArray<CarBody> CarSet::wrecks() const {
	TypedArray<CarBody> a;
	for (const auto &c : list) if (c->b->wreck) a.push_back(c);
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
	ClassDB::bind_method(D_METHOD("of", "types"), &CarSet::of);
	ClassDB::bind_method(D_METHOD("wrecks"), &CarSet::wrecks);
	ClassDB::bind_method(D_METHOD("moved"), &CarSet::moved);
}

} // namespace osmcore
