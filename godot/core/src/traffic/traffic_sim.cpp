#include "../world/motions.h"
#include "traffic_sim.h"

namespace osmcore {

const VehicleType VEHICLE_TYPES[6] = {
	{ 4.3, 4.9, 1.8, 1.45, 1.7, 2.4, 1.15, 2.0 },
	{ 5.1, 5.6, 2.0, 2.05, 1.4, 2.4, 1.3, 2.0 },
	{ 12, 12, 2.55, 3.1, 1.0, 2.0, 1.5, 2.5 },
	{ 8.6, 9.4, 2.5, 3.4, 0.9, 2.0, 1.6, 2.5 },
	{ 2.1, 2.2, 0.8, 1.15, 2.4, 2.8, 1.1, 2.0 },
	{ 1.7, 1.8, 0.6, 1.05, 1.0, 2.4, 0.9, 1.0 },
};
const uint32_t CAR_COLOURS[10] = { 0xe8e8e8, 0x1d1f22, 0x9aa0a6, 0x5b6168, 0x2c4a7a, 0x8c1c1c, 0xd8d2c4, 0x3a5a40, 0x6b4f3a, 0x1f6fb2 };

namespace {

const uint32_t TRUCK_COLOURS[4] = { 0xf2f2f2, 0x8a1d1d, 0x2d4f8a, 0x4a5a4a };
// The order of draws matters; float32 sums stay in double as in JavaScript.
const double RUN = 3.2;          // frightened pedestrians run at this multiple of walking speed
const double A_DILEMMA = 3.2;    // deceleration that still counts as a comfortable stop on amber
const double B_COMF = 1.6;       // anticipation for lower speeds ahead
const double PED_LOOK = 1.4;     // drivers project pedestrians this far ahead [s]
const double PED_MARGIN = 1.0;   // and keep this much extra clearance [m]
// Focus mode keeps lanes at this share of the seeding density: what the whole network settles
// to once seeded vehicles have left through sinks and only the sources feed it.
const double FOCUS_VEH = 0.2;
double seat_occ(SeatSpot::Kind k) { return k == SeatSpot::Bench ? 0.3 : k == SeatSpot::Picnic ? 0.22 : k == SeatSpot::Stop ? 0.4 : 0.3; }
double seat_rate(SeatSpot::Kind k) { return k == SeatSpot::Bench ? 1.0 / 160 : k == SeatSpot::Picnic ? 1.0 / 260 : k == SeatSpot::Stop ? 1.0 / 45 : 1.0 / 160; }

template <class V, class X> void drop(V &v, const X &x) {
	auto it = std::find(v.begin(), v.end(), x);
	if (it != v.end()) v.erase(it);
}
template <class T> void bury(std::vector<std::unique_ptr<T>> &store, std::vector<std::unique_ptr<T>> &dead, T *x) {
	for (auto &q : store) if (q.get() == x) { dead.push_back(std::move(q)); q = std::move(store.back()); store.pop_back(); return; }
}

} // namespace

TrafficSim::TrafficSim(const TrafficGraph &g, const SimOptions &opts, std::function<bool(double, double, double)> ground) : T(g), o(opts), rideable(std::move(ground)), P(g.paths) {
	for (const WalkLink &l : T.ped_links) if (l.cw < 0) walk_len += l.len;
	for (const Path &p : P) if (p.source > 0) sources.push_back(p.id);
	lane_smp.resize(P.size());
	if (o.focus_r > 0) set_focus(o.focus_x, o.focus_y, o.focus_r, 0);
	reset();
	built = true;
}
TrafficSim::~TrafficSim() = default;

void TrafficSim::reset() {
	refocus = false;
	rng = Mulberry32(uint32_t(o.seed * 9973 + 17));
	t = 0; acc = 0; next_id = 1; seq = 0; idle = 0; desperate = false;
	vehicles.clear(); bikes.clear(); bike_acc = 0; peds.clear(); veh_store.clear(); ped_store.clear(); dead_v.clear(); dead_p.clear();
	occ.assign(P.size(), {}); jam.assign(P.size(), 0); shut.assign(P.size(), 0);
	claims.assign(P.size(), {});
	for (const Path &p : P) if (p.kind == Path::Conn) claims[p.id].resize(p.conflicts.size());
	ped_on.assign(T.crosswalks.size(), {}); ped_wait.assign(T.crosswalks.size(), {});
	ctrl.assign(T.ctrls.size(), {});
	update_signals();
	metrics = Metrics();
	// Seats and standing spots at stops, each with the nearest node of the walking graph
	// (within 30 m) to arrive from and leave to.
	seats.clear();
	for (const SeatSpot &s : T.seats) { Seat q; static_cast<SeatSpot &>(q) = s; seats.push_back(q); }
	const auto &PN = T.ped_nodes;
	std::unordered_map<int64_t, std::vector<size_t>> near;         // nodes by cells of 30 m
	const auto cell = [](double v) { return int64_t(std::floor(v / 30)); };
	if (!seats.empty()) for (size_t i = 0; i + 2 < PN.size(); i += 3) near[cell(PN[i]) * 65536 + cell(PN[i + 1])].push_back(i);
	for (Seat &s : seats) {
		double bd = 900;
		size_t best = SIZE_MAX;
		for (int a = -1; a <= 1; a++) for (int b = -1; b <= 1; b++) {
			const auto it = near.find((cell(s.x) + a) * 65536 + cell(s.y) + b);
			if (it != near.end()) for (const size_t i : it->second) {
				const double d = sq(PN[i] - s.x) + sq(PN[i + 1] - s.y);
				if (d < bd || (d == bd && i < best && best != SIZE_MAX)) { bd = d; best = i; s.node = int(i / 3); }
			}
		}
	}
	// Trams and trains (own random stream, so road traffic stays as it was for a seed).
	rail.reset();
	if (o.vehicles && !T.rail.links.empty()) rail = std::make_unique<RailSim>(T.rail, o.seed, o.vehicle_density, o.barriers);
	ext_all = external;
	if (o.vehicles) { seed_vehicles(); refill_bikes(true); }
	// Seeded road vehicles standing where a seeded train is (on a level crossing) go.
	if (rail) {
		rail->update_cars();
		for (const RailCar *c : rail->cars) {
			const double cc = std::cos(c->yaw), cs = std::sin(c->yaw);
			for (Vehicle *v : std::vector<Vehicle *>(vehicles)) {
				const double dx = v->x - c->x, dy = v->y - c->y;
				if (std::fabs(dx * cc + dy * cs) < c->L / 2 + v->L / 2 && std::fabs(-dx * cs + dy * cc) < c->W / 2 + v->W / 2) remove_vehicle(v);
			}
		}
	}
	if (o.peds) seed_peds();
	// Warm-up: let queues and platoons form before the first frame.
	for (int i = 0; i < o.warmup / DT; i++) tick();
	t = 0;
}

// ---------- signals ----------
void TrafficSim::update_signals() {
	for (size_t i = 0; i < T.ctrls.size(); i++) {
		const Controller &c = T.ctrls[i];
		double tc = std::fmod(t + c.offset, c.cycle);
		size_t k = 0;
		while (k + 1 < c.phases.size() && tc >= c.phases[k].d) { tc -= c.phases[k].d; k++; }
		ctrl[i] = { int(k), tc };
	}
}
bool TrafficSim::force_signals(double x, double y, double r, int state, double secs) {
	int best = -1;
	double least = r * r;
	for (const SignalHead &h : T.heads) {
		const double d = sq(h.x - x) + sq(h.y - y);
		if (!h.down && h.ref.ok() && d < least) { least = d; best = h.ref.c; }
	}
	if (best < 0) return false;
	forced.resize(T.ctrls.size());
	forced[size_t(best)] = { state, t + secs };
	return true;
}
double TrafficSim::p_green_left(GroupRef r) const {
	if (taken(r)) return 0;
	const auto &ph = T.ctrls[r.c].phases;
	const CtrlState &st = ctrl[r.c];
	auto green = [&](size_t k) { return r.g < int(ph[k].p.size()) && ph[k].p[r.g] == 2; };
	size_t k = st.ph, n = 0;
	double left = ph[k].d - st.into;
	if (!green(k)) return 0;
	while (n++ < ph.size()) { k = (k + 1) % ph.size(); if (!green(k)) break; left += ph[k].d; }
	return left;
}

// ---------- main loop ----------
int TrafficSim::step(double dt_real) {
	acc += dt_real;
	int n = 0;
	while (acc >= DT && n < 40) { tick(); acc -= DT; n++; }
	if (n >= 40) acc = 0;
	return n;
}

void TrafficSim::tick() {
	dead_v.clear(); dead_p.clear();
	update_signals();
	if (mirror) { step_mirror(); t += DT; return; }
	if (has_focus) focus_step();
	if (o.vehicles) {
		if (rail) {
			std::vector<Obstacle> road;
			road.reserve(vehicles.size() + external.size());
			for (const Vehicle *v : vehicles) { Obstacle b; b.x = v->x; b.y = v->y; b.h = v->h; b.yaw = v->yaw; b.L = v->L; b.W = v->W; road.push_back(b); }
			road.insert(road.end(), external.begin(), external.end());
			rail->step(DT, road);
		}
		ext_all = external;
		alarms.clear();
		for (const Obstacle &b : external) if (b.siren > 0) alarms.push_back(b);
		if (rail) ext_all.insert(ext_all.end(), rail->obstacles.begin(), rail->obstacles.end());
		spawn_vehicles();
		if (o.jams && (jam_acc += DT) >= 1) { jam_acc = 0; update_jams(); }
		if (o.bicycles > 0 && (bike_acc += DT) >= 0.5) { bike_acc = 0; refill_bikes(false); }
		for (Vehicle *v : vehicles) if (v->type == VType::Bicycle) decide_bike(v); else decide(v);
		for (Vehicle *v : std::vector<Vehicle *>(vehicles)) move(v);
	}
	if (o.peds) step_peds();
	t += DT;
}

// ---------- focus (free roam) ----------
// Simulate only a disc of radius r around (x, y). Agents beyond r + 25 m are dropped; new ones
// appear between r_in (the edge of the view) and r at the seeding densities. A jump reseeds
// the whole disc. r <= 0: the whole network.
void TrafficSim::set_focus(double x, double y, double r, double r_in) {
	if (!(r > 0)) { has_focus = false; return; }
	const bool jump = has_focus && (jhypot(x - F.x, y - F.y) > std::max(60.0, r * 0.5) || F.r != r);
	const double ri = std::max(0.0, std::min(std::ceil(r_in / 10) * 10, r - 30));
	if (has_focus && !jump) { F.x = x; F.y = y; F.r_in = ri; return; }
	F = { x, y, r, ri }; focus_acc = 0; walk.ready = false;
	has_focus = true;
	if (built) refocus = true;                 // not while constructing: reset() seeds the disc
}
void TrafficSim::reseed() { if (o.vehicles) { seed_vehicles(); refill_bikes(true); } if (o.peds) seed_peds(); }
void TrafficSim::set_others(const std::vector<Focus> &list) {
	if (!has_focus) { more.clear(); return; }
	std::vector<Focus> was = std::move(more);
	more.clear();
	for (Focus q : list) {
		q.r_in = std::max(0.0, std::min(std::ceil(q.r_in / 10) * 10, q.r - 30));
		more.push_back(q);
		bool known = jhypot(q.x - F.x, q.y - F.y) < 60;
		for (const Focus &o : was) known = known || jhypot(q.x - o.x, q.y - o.y) < 60;
		if (known || !built) continue;
		lone = int(more.size()) - 1; walk.ready = false;
		if (o.vehicles) seed_vehicles();
		if (o.peds) seed_peds();
		lone = -1; walk.ready = false;
	}
}
// In sight of nobody (band) counts for all players: what is out of one's view may be in front of another.
bool TrafficSim::in_focus(double x, double y, bool band) const {
	if (!has_focus) return true;
	if (!any_focus([&](const Focus &f) { return sq(x - f.x) + sq(y - f.y) <= f.r * f.r; })) return false;
	if (lone >= 0) {
		// Only what the others do not have yet.
		if (sq(x - F.x) + sq(y - F.y) <= F.r * F.r) return false;
		for (int i = 0; i < int(more.size()); i++) if (i != lone && sq(x - more[i].x) + sq(y - more[i].y) <= more[i].r * more[i].r) return false;
		return true;
	}
	return !band || !any_focus([&](const Focus &f) { return sq(x - f.x) + sq(y - f.y) < f.r_in * f.r_in; });
}
template <class S> static void sample_line(S &out, const std::vector<float> &pts, const std::vector<float> &cum, double len, double every) {
	const int n = std::max(1, int(jround(len / every)));
	out.pts.resize(n * 3);
	PathPoint a;
	double cx = 0, cy = 0;
	for (int i = 0; i < n; i++) {
		const double s = ((i + 0.5) * len) / n;
		pos_at(pts, cum, s, a);
		out.pts[i * 3] = float(a.x); out.pts[i * 3 + 1] = float(a.y); out.pts[i * 3 + 2] = float(s);
		cx += a.x / n; cy += a.y / n;
	}
	double rad = 0;
	for (int i = 0; i < n; i++) rad = std::max(rad, jhypot(out.pts[i * 3] - cx, out.pts[i * 3 + 1] - cy));
	out.cx = cx; out.cy = cy; out.rad = rad + len / n; out.step = len / n; out.ready = true;
}
const TrafficSim::LaneSamples &TrafficSim::lane_samples(const Path &L) {
	LaneSamples &S = lane_smp[L.id];
	if (!S.ready) sample_line(S, L.pts, L.cum, L.len, 10);
	return S;
}
bool TrafficSim::lane_near(const Path &L) { const LaneSamples &S = lane_samples(L); return any_focus([&](const Focus &f) { return jhypot(S.cx - f.x, S.cy - f.y) - S.rad <= f.r; }); }
// Walking links inside the disc and in the spawn band, as sample positions every ~5 m.
const TrafficSim::FocusWalk &TrafficSim::focus_walk() {
	auto same = [&](const Focus &a, const Focus &b) { return jhypot(a.x - b.x, a.y - b.y) < 15 && a.r_in == b.r_in; };
	bool still = walk.ready && walk.of.size() == more.size() + 1 && same(walk.of[0], F);
	for (size_t i = 0; still && i < more.size(); i++) still = same(walk.of[i + 1], more[i]);
	if (still) return walk;
	const auto &links = T.ped_links;
	if (ped_smp.empty()) {
		ped_smp.resize(links.size());
		for (size_t i = 0; i < links.size(); i++) if (links[i].cw < 0) sample_line(ped_smp[i], links[i].pts, links[i].cum, links[i].len, 5);
	}
	walk = FocusWalk();
	walk.of.push_back(F); walk.of.insert(walk.of.end(), more.begin(), more.end()); walk.ready = true;
	for (size_t li = 0; li < ped_smp.size(); li++) {
		const LaneSamples &S = ped_smp[li];
		if (!S.ready || !any_focus([&](const Focus &f) { return jhypot(S.cx - f.x, S.cy - f.y) - S.rad <= f.r; })) continue;
		WalkSpan qd{ int(li), {} }, qb{ int(li), {} };
		for (size_t i = 0; i < S.pts.size(); i += 3) {
			if (!in_focus(S.pts[i], S.pts[i + 1])) continue;
			qd.qs.push_back(S.pts[i + 2]);
			if (in_focus(S.pts[i], S.pts[i + 1], true)) qb.qs.push_back(S.pts[i + 2]);
		}
		if (!qd.qs.empty()) { walk.disc_n += qd.qs.size(); walk.len += qd.qs.size() * S.step; walk.disc.push_back(std::move(qd)); }
		if (!qb.qs.empty()) { walk.band_n += qb.qs.size(); walk.band_len += qb.qs.size() * S.step; walk.band.push_back(std::move(qb)); }
	}
	return walk;
}
void TrafficSim::focus_step() {
	if (refocus) {
		refocus = false;
		drop_far(0);
		reseed();
		return;
	}
	focus_acc += DT;
	if (focus_acc < 0.5) return;
	focus_acc = 0;
	drop_far(25);
	if (o.vehicles) refill_vehicles();
	if (o.peds) refill_peds();
}
// The band is topped up to the walking density at once (the disc moves with a driving player
// faster than the trickle of newcomers), and seats entering it get their sitters.
void TrafficSim::refill_peds() {
	const FocusWalk &W = focus_walk();
	const double all = o.ped_density * walk_len / 30, cap = std::min(1.0, o.max_peds / std::max(all, 1.0));
	int have = 0;
	for (const Walker *p : peds) {
		if (p->seat) continue;
		if (in_focus(p->x, p->y, true)) have++;
	}
	const int want = int(jround((o.ped_density * W.band_len / 30) * cap));
	for (int i = std::min(80, want - have); i > 0; i--) spawn_ped(false);
	for (Seat &s : seats) {
		const bool band = in_focus(s.x, s.y, true);
		if (band && !s.band && !s.occ && !s.broken && rng() < std::min(0.9, seat_occ(s.kind) * o.ped_density)) spawn_idler(s, true);
		s.band = band;
	}
}
void TrafficSim::drop_far(double margin) {
	auto far = [&](double x, double y) { return !any_focus([&](const Focus &f) { return sq(x - f.x) + sq(y - f.y) <= sq(f.r + margin); }); };
	for (Vehicle *v : std::vector<Vehicle *>(vehicles)) if (far(v->x, v->y)) remove_vehicle(v);
	for (Walker *p : std::vector<Walker *>(peds)) if (far(p->x, p->y)) remove_ped(p);
}
// Lanes in the band below their seeding density get a vehicle now and then.
void TrafficSim::refill_vehicles() {
	if (o.vehicle_density <= 0 || int(vehicles.size()) >= o.max_vehicles) return;
	PathPoint at;
	for (const Path &L : P) {
		if (L.kind != Path::Lane || L.bus || shut[L.id] || !lane_near(L)) continue;
		const LaneSamples &S = lane_samples(L);
		const auto &Q = S.pts;
		auto in_band = [&](double x, double y) { return in_focus(x, y, true); };
		int nb = 0;
		for (size_t i = 0; i < Q.size(); i += 3) if (in_band(Q[i], Q[i + 1])) nb++;
		if (!nb) continue;
		int have = 0;
		for (const Vehicle *u : occ[L.id]) if (in_band(u->x, u->y)) have++;
		const double deficit = lane_density(L) * nb * S.step - have;
		if (deficit <= 0 || rng() > std::min(1.0, deficit) * 0.5) continue;
		// A random band sample on this lane, clear of other vehicles and of obstacles.
		int pick = int(rng() * nb);
		double s = -1;
		for (size_t i = 0; i < Q.size(); i += 3) if (in_band(Q[i], Q[i + 1]) && pick-- == 0) { s = Q[i + 2] + (rng() - 0.5) * S.step * 0.8; break; }
		if (s < 6 || s > L.len - 1) continue;
		bool free = true;
		for (const Vehicle *u : occ[L.id]) if (!(std::fabs(u->s - s) > u->L + 9)) { free = false; break; }
		if (!free) continue;
		pos_at(L.pts, L.cum, s, at);
		for (const Obstacle &b : ext_all) if (std::fabs(b.x - at.x) < 12 && std::fabs(b.y - at.y) < 12) { free = false; break; }
		if (!free) continue;
		Vehicle *v = make_vehicle(pick_type(L), L.id, s);
		v->v = std::min(L.vmax * v->f, 8 + rng() * 6);
		if (L.sig.ok() && L.stop_s >= s) v->v = std::min(v->v, std::sqrt(2 * 2.5 * std::max(0.0, L.stop_s - s - 1)));
	}
}

// ---------- vehicles ----------
VType TrafficSim::pick_type(const Path &L) {
	const double r = rng();
	if (L.rank >= 6 && r < 0.04) return VType::Bus;
	if (L.rank >= 5 && r < 0.10) return VType::Truck;
	if (r > 1 - o.motorcycles) return VType::Motorcycle;
	return r < 0.22 ? VType::Van : VType::Car;
}
Vehicle *TrafficSim::make_vehicle(VType type, int link, double s) {
	const VehicleType &ty = vehicle_type(type);
	veh_store.push_back(std::make_unique<Vehicle>());
	Vehicle *v = veh_store.back().get();
	v->L = (ty.L0 + (ty.L1 - ty.L0) * rng()) * o.size;
	v->id = next_id++; v->type = type; v->W = ty.W * o.size; v->H = ty.H * o.size; v->ty = &ty;
	v->f = 0.9 + 0.22 * rng();
	v->color = type == VType::Bus ? 0xd8b21e : type == VType::Truck ? TRUCK_COLOURS[int(rng() * 4)] : o.colours.size() == 10 ? o.colours[int(rng() * 10)] : CAR_COLOURS[int(rng() * 10)];
	if (type == VType::Car && v->id % 13 == 5) { v->service = 1; v->color = o.taxi; }      // taxis
	v->rider = type == VType::Motorcycle ? 1 : 0;
	v->link = link; v->s = v->odo = s;
	vehicles.push_back(v);
	occ[link].push_back(v);
	plan(v);
	pose(v); pose(v);
	metrics.spawned++;
	return v;
}
void TrafficSim::close_seats(double x, double y, double r) {
	for (Seat &s : seats) {
		if (!s.sit || sq(s.x - x) + sq(s.y - y) > r * r) continue;
		s.broken = true;
		if (Walker *p = s.occ) {
			if (p->out > 0 || p->state == P_FROM_SEAT) continue;
			p->fear = std::max(p->fear, 5.0); p->stay = 0;
			if (s.node >= 0) p->state = P_FROM_SEAT; else p->out = DT;
		}
	}
}
void TrafficSim::set_size(double k) {
	const double f = k / o.size;
	o.size = k;
	for (Vehicle *v : vehicles) { v->L *= f; v->W *= f; v->H *= f; }
	for (Walker *p : peds) p->size *= f;
}
void TrafficSim::remove_vehicle(Vehicle *v) {
	for (const auto &h : v->held) unclaim(h, v);
	v->held.clear();
	if (v->link >= 0) drop(occ[v->link], v);
	drop(vehicles, v);
	if (v->type == VType::Bicycle) drop(bikes, v);
	bury(veh_store, dead_v, v);
}
Vehicle *TrafficSim::find_vehicle(int id) const { for (Vehicle *v : vehicles) if (v->id == id) return v; return nullptr; }
Walker *TrafficSim::find_ped(int id) const { for (Walker *p : peds) if (p->id == id) return p; return nullptr; }

void TrafficSim::seed_vehicles() {
	if (o.vehicle_density <= 0) return;
	PathPoint at;
	for (const Path &L : P) {
		if (L.kind != Path::Lane || L.bus) continue;
		if (has_focus && !lane_near(L)) continue;
		const double k = lane_density(L);
		double s = L.len - rng() / k;
		while (s > 6) {
			const VType type = pick_type(L);
			bool ok = true;
			for (const Vehicle *u : occ[L.id]) if (!(std::fabs(u->s - s) > u->L + 9)) { ok = false; break; }
			if (ok && has_focus) { pos_at(L.pts, L.cum, s, at); ok = in_focus(at.x, at.y); }
			if (ok) {
				Vehicle *v = make_vehicle(type, L.id, s);
				v->v = std::min(L.vmax * v->f, 8 + rng() * 6);
				// Seeded just before a signal: slow enough to stop at the line if it shows red.
				if (L.sig.ok() && L.stop_s >= s) v->v = std::min(v->v, std::sqrt(2 * 2.5 * std::max(0.0, L.stop_s - s - 1)));
			}
			s -= std::max(14.0, -std::log(1 - rng()) / k);
		}
	}
}
// Equilibrium density (veh/m) from the class flow (veh/s per lane) over a typical speed.
double TrafficSim::lane_density(const Path &L) const {
	const int r = L.rank;
	const double q = (r >= 9 ? 0.3 : r >= 8 ? 0.16 : r >= 7 ? 0.12 : r >= 6 ? 0.08 : r >= 5 ? 0.05 : r >= 4 ? 0.03 : 0.01) * o.vehicle_density;
	return (q / std::max(L.vmax * 0.8, 4.0)) * (has_focus ? FOCUS_VEH : 1);
}
void TrafficSim::spawn_vehicles() {
	const double dens = o.vehicle_density;
	if (dens <= 0 || int(vehicles.size()) >= o.max_vehicles) return;
	for (int id : sources) {
		const Path &L = P[id];
		if (shut[id] || (has_focus && !in_focus(L.pts[0], L.pts[1]))) continue;      // map edge far from the player
		if (rng() > L.source * dens * DT) continue;
		const VType type = pick_type(L);
		const VehicleType &ty = vehicle_type(type);
		double rear = INF; Vehicle *lead = nullptr;
		lane_rear(id, 0, 0, rear, lead);
		if (rear < ty.L1 + 4) continue;
		// Not into an obstacle at the lane start (a train or closed gate at the track).
		const double x0 = L.pts[0], y0 = L.pts[1];
		bool hit = false;
		for (const Obstacle &b : ext_all) if (std::fabs(b.x - x0) < 30 && std::fabs(b.y - y0) < 30 && jhypot(b.x - x0, b.y - y0) < b.L / 2 + 8) { hit = true; break; }
		if (hit) continue;
		Vehicle *v = make_vehicle(type, id, std::min(ty.L0, L.len - 0.1));
		v->v = std::min(L.vmax * v->f, lead ? lead->v + 2 : L.vmax * v->f);
	}
}
// Rear-most occupied position in lane coordinates, including vehicles that have moved on to
// the following links but still reach back onto the lane.
void TrafficSim::lane_rear(int id, double off, int depth, double &rear, Vehicle *&lead) const {
	for (Vehicle *u : occ[id]) if (off + u->s - u->L < rear) { rear = off + u->s - u->L; lead = u; }
	if (depth < 2 && off + P[id].len < 14) for (int n : P[id].next) lane_rear(n, off + P[id].len, depth + 1, rear, lead);
}

// Route: alternate lanes and connectors, a few links ahead.
void TrafficSim::plan(Vehicle *v, int avoid) {
	int last = v->route.empty() ? v->link : v->route.back();
	int guard = 0;
	std::vector<int> cand;
	std::vector<double> w;
	const bool is_bus = v->type == VType::Bus, heavy = is_bus || v->type == VType::Truck;
	while (v->route.size() < 4 && guard++ < 8) {
		const Path &X = P[last];
		if (X.next.empty()) break;
		int nxt;
		if (X.kind == Path::Conn) nxt = X.next[0];
		else {
			cand.clear(); w.clear();
			for (int id : X.next) if (is_bus || !P[id].bus_only) cand.push_back(id);
			if (cand.size() > 1 && std::find(cand.begin(), cand.end(), avoid) != cand.end()) cand.erase(std::remove(cand.begin(), cand.end(), avoid), cand.end());
			if (cand.empty()) break;
			double sum = 0;
			for (int id : cand) {
				const Path &C = P[id];
				double x = C.turn == 'S' ? 0.55 : 0.22;
				if (is_bus && C.bus_only) x *= 3;
				const Path &D = P[C.dst];
				if (D.sink == 2) x *= 0.3;
				if (heavy && D.rank < 4) x *= 0.1;
				// Drivers avoid exits that are backed up (keeps closed loops from filling up).
				double used = 0;
				for (const Vehicle *u : occ[D.id]) used += u->L + 2;
				if (shut[D.id]) x *= 1e-7;
				x *= 1 - 0.94 * jam[D.id];
				w.push_back(x * (0.04 + std::max(0.0, 1 - used / std::max(D.len, 1.0))));
				sum += w.back();
			}
			double r = rng() * sum;
			size_t k = 0;
			while (k + 1 < w.size() && (r -= w[k]) > 0) k++;
			nxt = cand[k];
		}
		v->route.push_back(nxt);
		last = nxt;
	}
}

void TrafficSim::update_jams() {
	std::vector<float> want(P.size(), 0);
	for (const Path &L : P) {
		if (L.kind != Path::Lane) continue;
		double used = 0, longest = 0;
		int n = 0;
		for (const Vehicle *u : occ[L.id]) if (u->v < 1 && u->type != VType::Bicycle) { n++; used += u->L + 2; longest = std::max(longest, u->wait); }
		if (!n) continue;
		const double fill = std::min(1.0, 1.25 * used / std::max(L.len, 12.0));
		double own = longest > 35 ? std::max(fill, 0.45) : longest > 18 ? fill * 0.6 : 0;
		// Behind a jam that already is one.
		double ahead = 0;
		for (int c : L.next) if (P[c].kind == Path::Conn && P[c].dst >= 0) ahead = std::max(ahead, double(jam[P[c].dst]));
		want[L.id] = float(std::max(own, fill > 0.3 ? 0.85 * ahead : 0));
	}
	for (size_t i = 0; i < jam.size(); i++) jam[i] += (want[i] - jam[i]) * (want[i] > jam[i] ? 0.2f : 0.08f);
	// Those on their way into one think again.
	for (Vehicle *v : vehicles) {
		if (v->type == VType::Bicycle || t - v->rerouted < 15) continue;
		for (size_t i = 0; i < v->route.size(); i++) {
			const Path &C = P[v->route[i]];
			if (C.kind != Path::Conn || C.dst < 0 || !avoid_lane(C.dst)) continue;
			if (v->entry(C.id)) break;
			if (i == 0) { if (P[v->link].kind == Path::Lane && P[v->link].len - v->s > 4) v->reroute = C.id; }
			else { v->route.resize(i); v->rerouted = t; }
			break;
		}
	}
}
std::vector<int> TrafficSim::close_block(double x, double y, double least, double most) {
	int mid = -1;
	double best = 3;
	// How far a point is from a lane; z: how high the lane is there.
	auto off = [&](const Path &L, double px, double py, double *z = nullptr) {
		double b = INF;
		for (size_t i = 0; i + 5 < L.pts.size(); i += 3) {
			const double ax = L.pts[i], ay = L.pts[i + 1], dx = L.pts[i + 3] - ax, dy = L.pts[i + 4] - ay, l2 = dx * dx + dy * dy;
			const double k = l2 > 0 ? std::min(1.0, std::max(0.0, ((px - ax) * dx + (py - ay) * dy) / l2)) : 0;
			const double d = jhypot(ax + dx * k - px, ay + dy * k - py);
			if (d >= b) continue;
			b = d;
			if (z) *z = L.pts[i + 2] + (L.pts[i + 5] - L.pts[i + 2]) * k;
		}
		return b;
	};
	for (const Path &L : P) {
		if (L.kind != Path::Lane || L.bus || L.bus_only || L.len < least || L.len > most || L.rank > 6 || L.rank < 3) continue;
		if (std::fabs(L.pts[0] - x) > most + 5 || std::fabs(L.pts[1] - y) > most + 5) continue;
		const double d = off(L, x, y);
		if (d < best) { best = d; mid = L.id; }
	}
	if (mid < 0) return {};
	std::vector<int> out{ mid };
	const Path &M = P[mid];
	for (const Path &L : P) {
		if (L.id == mid || L.kind != Path::Lane || L.pts.size() < 6) continue;
		const size_t e = L.pts.size() - 3, h = L.pts.size() / 6 * 3;
		if (std::fabs(L.pts[h] - M.pts[0]) > most + 20 || std::fabs(L.pts[h + 1] - M.pts[1]) > most + 20) continue;
		double z = 0;      // beside it, not at its beginning: streets climb
		if (off(M, L.pts[h], L.pts[h + 1], &z) < 8 && off(M, L.pts[0], L.pts[1]) < 9 && off(M, L.pts[e], L.pts[e + 1]) < 9 && std::fabs(L.pts[h + 2] - z) < 3) out.push_back(L.id);
	}
	std::vector<char> now = shut;
	for (int id : out) { now[id] = 1; if (P[id].bus || P[id].rank > 6) return {}; }
	// Nobody may be left without a way on.
	for (int id : out) for (int c : P[id].prev) {
		const int from = P[c].kind == Path::Conn ? P[c].src : c;
		if (from < 0 || now[from]) continue;
		bool ok = false;
		for (int n : P[from].next) if (!P[n].bus_only && (P[n].kind == Path::Conn ? P[n].dst >= 0 && !now[P[n].dst] : !now[n])) ok = true;
		if (!ok) return {};
	}
	shut = now;
	return out;
}

// Seconds to cover d from the current speed with the type's acceleration.
double TrafficSim::eta(const Vehicle *v, double d) const {
	if (d <= 0) return 0;
	if (v->v > 2) return d / v->v;
	const double a = v->ty->a;
	return (-v->v + std::sqrt(v->v * v->v + 2 * a * d)) / a;
}
// Remaining time until vehicle u's rear passes arclength b1 on connector D.
double TrafficSim::clear_time(const Vehicle *u, const Path &D, double b1) const {
	double rem;
	if (u->link == D.id) rem = b1 - (u->s - u->L);
	else if (!u->route.empty() && u->route[0] == D.id) rem = (P[u->link].len - u->s) + b1 + u->L;
	else if (!u->back.empty() && u->back[0] == D.id) rem = b1 - (D.len + u->s - u->L);
	else return 0;
	if (rem <= 0) return 0;
	if (u->v < 0.5 && u->a < 0.3) return 60 + rem;            // standing: no clearance in sight
	if (u->v > 2) return rem / u->v;
	const double a = std::max(u->a, 0.5);
	return (-u->v + std::sqrt(u->v * u->v + 2 * a * rem)) / a;
}
bool TrafficSim::held_by_signal(const Vehicle *u, const Path &S) const {
	if (!S.sig.ok()) return false;
	const int st = v_state(S.sig);
	if (st == 0 || st == 1) return !u->committed(S.id * 16 + 15);
	if (st == 3) return !u->committed(S.id * 16 + 15) && (S.len - u->s) > u->v * u->v / (2 * A_DILEMMA) + 0.6;
	return false;
}
bool TrafficSim::claimed_by(int p, int ci, const Vehicle *v) const {
	const auto &c = claims[p][ci];
	return std::find(c.begin(), c.end(), v) != c.end();
}

static int route0(const Vehicle *u) { return u->route.empty() ? -1 : u->route[0]; }

// Can v use conflict zone ci of connector C, being dz metres before the zone start?
bool TrafficSim::zone_free(Vehicle *v, const Path &C, int ci, double dz, bool relaxed) {
	if (claimed_by(C.id, ci, v)) return true;
	const Conflict &cf = C.conflicts[ci];
	const Path &D = P[cf.p];
	const double t_me = eta(v, dz), t_clear = eta(v, dz + (cf.a1 - cf.a0) + v->L + 1);
	if (D.kind == Path::Lane) return lane_zone_free(v, cf, D, t_clear, relaxed);
	const auto &held = claims[D.id][cf.m];
	for (const Vehicle *u : held) {
		if (u == v) continue;
		if (desperate && u->wait > 20) continue;
		if (t_me < clear_time(u, D, cf.b1) + 1.5) { zwhy = "claimed"; return false; }
	}
	zwhy = "yield";
	if (cf.y && !cf.sig) {
		const double margin = relaxed ? 0.3 : 1.2;
		for (const Vehicle *u : occ[D.id]) {
			if (u == v || claimed_by(D.id, cf.m, u) || u->s - u->L > cf.b1) continue;
			const double d = cf.b0 - u->s;
			if (d < -0.5) return false;
			if (u->v < 0.3 && d > 3) continue;
			if (d / std::max(u->v, 0.5) < t_clear + margin) return false;
		}
		const Path &S = P[D.src];
		for (const Vehicle *u : occ[S.id]) {
			if (route0(u) != D.id || u == v) continue;
			const double d = S.len - u->s + cf.b0;
			if (d > 70) continue;
			if (u->v < 0.5 && d > 3) continue;
			if (held_by_signal(u, S)) continue;
			if (S.ctl == Path::Stop && u->stopped != S.id && d > 2) continue;
			if (d / std::max(u->v, 0.5) < t_clear + margin) return false;
		}
	}
	return true;
}
// Zone over another lane: lane traffic has priority.
bool TrafficSim::lane_zone_free(Vehicle *v, const Conflict &cf, const Path &D, double t_clear, bool relaxed) {
	zwhy = "yield";
	const double margin = relaxed ? 0.3 : 1.2;
	auto ok = [&](const Vehicle *u, double d) { return (u->v < 0.3 && d > 3) || d / std::max(u->v, 0.5) >= t_clear + margin; };
	for (const Vehicle *u : occ[D.id]) {
		if (u == v || u->s - u->L > cf.b1 + 0.5) continue;
		const double d = cf.b0 - u->s;
		if (d < -0.5 || !ok(u, d)) return false;
	}
	for (int K : D.prev) {
		const Path &X = P[K];
		for (const Vehicle *u : occ[K]) {
			if (u == v) continue;
			const double d = X.len - u->s + cf.b0;
			if (d < 70 && !ok(u, d)) return false;
		}
		if (X.kind != Path::Conn) continue;
		const Path &S = P[X.src];
		for (const Vehicle *u : occ[S.id]) {
			if (u == v || route0(u) != K) continue;
			const double d = S.len - u->s + X.len + cf.b0;
			if (d < 70 && !held_by_signal(u, S) && !ok(u, d)) return false;
		}
	}
	return true;
}
void TrafficSim::claim(Vehicle *v, const Path &C, int ci, double odo_start) {
	if (claimed_by(C.id, ci, v)) return;
	claims[C.id][ci].push_back(v);
	v->held.push_back({ C.id, ci, odo_start + C.conflicts[ci].a0, odo_start + C.conflicts[ci].a1, ++seq });
}
void TrafficSim::unclaim(const Vehicle::Claim &h, Vehicle *v) { drop(claims[h.p][h.ci], v); }

// Gap to the nearest external obstacle whose outline reaches into this vehicle's path.
double TrafficSim::external_gap(const Vehicle *v, double look) const {
	double best = INF;
	std::vector<double> pts;
	for (const Obstacle &b : ext_all) best = std::min(best, path_gap(v, b, look, v->lat, v->W / 2 + 0.35, pts));
	return best - 0.2;
}
// The way along the path to one obstacle that comes within `reach` of it; side: how far right
// of the path the vehicle keeps. pts: scratch.
double TrafficSim::path_gap(const Vehicle *v, const Obstacle &b, double look, double side, double reach, std::vector<double> &pts) const {
	double best = INF;
	if (std::fabs(b.x - v->x) > look + 15 || std::fabs(b.y - v->y) > look + 15) return best;
	if (b.has_h && std::fabs(b.h - v->h) > 3) return best;
	const double c = std::cos(b.yaw), s = std::sin(b.yaw);
	// A closed level crossing does not hold vehicles that are already on it.
	if (b.gate && std::fabs((v->x - b.x) * s - (v->y - b.y) * c) < b.W / 2 + v->L / 2 - 0.3 && std::fabs((v->x - b.x) * c + (v->y - b.y) * s) < b.L / 2 + v->W) return best;
	// An oncoming tram on street track passes alongside unless the vehicle is on the track.
	if (b.rail && std::cos(b.yaw - v->yaw) < -0.5 && std::fabs((v->x - b.x) * s - (v->y - b.y) * c) > 0.9) return best;
	// Sample points over the outline (every ~1.5 m along long obstacles).
	const double l = b.L / 2, w = b.W / 2;
	const int nA = std::max(3, int(std::ceil(b.L / 1.5)) + 1), nB = std::max(3, int(std::ceil(b.W / 1.5)) + 1);
	pts.clear();
	for (int i = 0; i < nA; i++) for (int j = 0; j < nB; j++) {
		if (i > 0 && i < nA - 1 && j > 0 && j < nB - 1 && j != (nB >> 1)) continue;
		const double a = -l + (2 * l * i) / (nA - 1), q = -w + (2 * w * j) / (nB - 1);
		pts.push_back(b.x + a * c - q * s); pts.push_back(b.y + a * s + q * c);
	}
	double base = -v->s;
	for (int k = -1; k < int(v->route.size()) && base < look; k++) {
		const Path &X = P[k < 0 ? v->link : v->route[k]];
		const auto &Q = X.pts; const auto &cum = X.cum;
		for (size_t i = 0; i + 1 < cum.size(); i++) {
			const double s0 = base + cum[i];
			if (s0 > look) break;
			if (base + cum[i + 1] < 0) continue;
			double ax = Q[i * 3], ay = Q[i * 3 + 1];
			const double dx = Q[i * 3 + 3] - ax, dy = Q[i * 3 + 4] - ay;
			double l2 = dx * dx + dy * dy;
			if (l2 == 0) l2 = 1e-9;
			if (side != 0) { const double u = side / std::sqrt(l2); ax += dy * u; ay -= dx * u; }
			for (size_t m = 0; m < pts.size(); m += 2) {
				const double tt = std::max(0.0, std::min(1.0, ((pts[m] - ax) * dx + (pts[m + 1] - ay) * dy) / l2));
				const double qx = ax + dx * tt - pts[m], qy = ay + dy * tt - pts[m + 1];
				if (qx * qx + qy * qy > sq(reach)) continue;
				const double along = s0 + tt * std::sqrt(l2);
				if (along > 0.2 && along < best) best = along;
			}
		}
		base += X.len;
	}
	return best;
}

// Physical safety: a zone ahead that another vehicle's body is in (whatever the claims say).
double TrafficSim::occupied(const Vehicle *v, double look) const {
	double base = -v->s, stop = INF;
	const bool desp = is_desperate(v);
	for (int k = -1; k < int(v->route.size()) && base < look; k++) {
		const Path &C = P[k < 0 ? v->link : v->route[k]];
		for (const Conflict &cf : C.conflicts) {
			const double dz = base + cf.a0;
			if (dz < 0.3 || dz > look || dz - 1.2 > stop) continue;
			const Path &D = P[cf.p];
			auto in_zone = [&](const Vehicle *u, double s) { return s > cf.b0 - 0.5 && s - u->L < cf.b1 + 0.5; };
			auto blocks = [&](const Vehicle *u) { return u != v && !(desp && u->wait > 20); };
			bool hit = false;
			for (const Vehicle *u : occ[D.id]) if (blocks(u) && in_zone(u, u->s)) { hit = true; break; }
			if (!hit) for (int n : D.next) for (const Vehicle *u : occ[n]) if (blocks(u) && u->s - u->L < 0 && in_zone(u, D.len + u->s)) { hit = true; break; }
			if (hit) stop = std::min(stop, dz - 1.2);
		}
		base += C.len;
	}
	return stop;
}

// Holders of conflicting zones that claimed earlier keep precedence: a later holder that would
// arrive before they clear stops in front of its zone. Returns the stop distance.
double TrafficSim::hold_back(const Vehicle *v) const {
	double stop = INF;
	for (const auto &h : v->held) {
		const double dz = h.start - v->odo;
		if (dz < 0.5) continue;                              // already in (or at) the zone
		if (is_desperate(v)) continue;
		const Conflict &cf = P[h.p].conflicts[h.ci];
		const Path &D = P[cf.p];
		if (D.kind != Path::Conn) continue;
		const double t_me = eta(v, dz);
		for (const Vehicle *u : claims[D.id][cf.m]) {
			if (u == v) continue;
			const Vehicle::Claim *hu = nullptr;
			for (const auto &x : u->held) if (x.p == D.id && x.ci == cf.m) { hu = &x; break; }
			if (!hu || hu->seq > h.seq) continue;
			if (t_me < clear_time(u, D, cf.b1) + 1.0) { stop = std::min(stop, dz - 1.2); break; }
		}
	}
	return stop;
}

// Entry decision for connector C (front d_start before C's start).
TrafficSim::Decision TrafficSim::try_enter(Vehicle *v, const Path &C, double d_start) {
	Vehicle::Entry *ent = v->entry(C.id);
	const bool relaxed = v->wait > 25;
	desperate = is_desperate(v);          // gridlock breaker: standing claim holders are ignored
	// Do not block the box: room behind the last vehicle on the way out.
	if (!ent && v->type != VType::Bicycle && d_start > 0 && C.has_junction() && P[C.src].has_junction() && exit_space(v, C) < v->L + 3) {
		// Blocked exit for a while: try another turn at this junction.
		if (v->wait > 8 && route0(v) == C.id && t - v->rerouted > 15) v->reroute = C.id;
		return { false, -1, "box" };
	}
	const double odo_start = v->odo + d_start;
	auto set_entry = [&](int k) { if (ent) ent->k = k; else v->ent.push_back({ C.id, k }); };
	std::vector<int> got;
	const int nz = int(C.zorder.size());
	for (int k = ent ? ent->k : 0; k < nz; k++) {
		const int ci = C.zorder[k];
		const Conflict &cf = C.conflicts[ci];
		if (zone_free(v, C, ci, d_start + cf.a0, relaxed)) { got.push_back(ci); continue; }
		const double wait_s = cf.a0 - 1.2;
		// Already inside: take what is free and wait in front of the blocked zone. Not yet
		// inside: roll in and wait (a turn across oncoming traffic) only when the blocker is
		// approaching traffic, never another vehicle's claim.
		if (ent || (zwhy[0] == 'y' && wait_s >= std::max(4.0, v->L * 0.6))) {
			for (int g : got) claim(v, C, g, odo_start);
			set_entry(k);
			return { false, wait_s, zwhy };
		}
		return { false, -1, zwhy };
	}
	for (int g : got) claim(v, C, g, odo_start);
	set_entry(nz);
	if (desperate && !v->forced) { v->forced = true; metrics.forced++; }
	return { true, 0, "" };
}

// Free length on the way out of connector C (exit lane and beyond, along the route).
double TrafficSim::exit_space(const Vehicle *v, const Path &C) const {
	const auto it = std::find(v->route.begin(), v->route.end(), C.id);
	const Path &X = P[C.dst];
	double merging = 0;
	for (int D : X.prev) if (D != C.id) for (const Vehicle *u : occ[D]) merging += u->L + 2;
	double space = 0;
	const int k = it == v->route.end() ? -1 : int(it - v->route.begin());
	for (int i = 0; ; i++) {
		int id;
		if (i == 0) id = X.id;
		else if (k >= 0 && k + 1 + i < int(v->route.size())) id = v->route[k + 1 + i];
		else break;
		double rear = INF; bool slow = true;
		for (const Vehicle *u : occ[id]) if (u->s - u->L < rear) { rear = u->s - u->L; slow = u->v < 3; }
		if (rear < INF) return slow ? space + rear - merging : INF;
		space += P[id].len;
		if (space - merging > v->L + 8) return INF;
	}
	return INF;
}

bool TrafficSim::sig_stop(Vehicle *v, GroupRef r, double d, int key) {
	const int st = v_state(r);
	if (v->committed(key)) return false;
	if (st == 2) { if (d < std::max(3.0, v->v * 0.6)) v->commit.push_back(key); return false; }
	if (st == 3 && d < v->v * v->v / (2 * A_DILEMMA) + 0.6) { v->commit.push_back(key); return false; }
	return d > -1.5;
}

bool TrafficSim::cw_blocked(const Vehicle *v, const LaneCrosswalk &c, double d, bool turned_in) const {
	const Crosswalk &cw = T.crosswalks[c.cw];
	const double lo = c.q - c.hw - PED_MARGIN, hi = c.q + c.hw + PED_MARGIN;
	for (const Walker *p : ped_on[c.cw]) {
		const double q1 = p->q + p->dir * p->v * PED_LOOK;
		const double a = std::min(p->q, q1) - 0.3, b = std::max(p->q, q1) + 0.3;
		if (b >= lo && a <= hi) {
			// Already past the lane and walking away: no conflict.
			if ((p->dir > 0 && p->q > hi) || (p->dir < 0 && p->q < lo)) continue;
			return true;
		}
	}
	if (!ped_wait[c.cw].empty()) {
		bool yield_to = cw.kind == Crosswalk::Zebra;
		if (turned_in && (cw.kind == Crosswalk::PlainArm || (cw.kind == Crosswalk::Signal && cw.ctl.ok() && p_state(cw.ctl) == 2))) yield_to = true;
		if (yield_to && (v->v < 1 || (d > 0.5 && v->v * v->v / (2 * d) < 3.0))) return true;
	}
	return false;
}

// A siren is coming: to the side and stop, or slow down if it comes from ahead, and not into the
// junction it wants to cross. Returns the speed that is left (INF: nothing to do with us).
double TrafficSim::give_way(Vehicle *v, double &stop) {
	constexpr double PATIENCE = 9;              // s; then they drive on, whoever is behind them
	double most = INF;
	bool aside = false;
	const Path &X = P[v->link];
	for (const Obstacle &a : alarms) {
		if (std::fabs(a.x - v->x) > 75 || std::fabs(a.y - v->y) > 75 || std::fabs(a.h - v->h) > 4) continue;
		const double ux = std::cos(a.yaw), uy = std::sin(a.yaw), dx = v->x - a.x, dy = v->y - a.y;
		const double along = dx * ux + dy * uy, off = dy * ux - dx * uy, same = std::cos(v->yaw - a.yaw);
		if (along < -v->L / 2 - 3 || along > std::min(70.0, 22 + a.siren * 3)) continue;
		if (std::fabs(same) > 0.6) {
			if (std::fabs(off) > 8) continue;
			aside = true;
			most = std::min(most, same < 0 ? 5.0 : along < 12 + a.siren * 1.6 ? 0.0 : 4.0);
		} else if (std::fabs(off) < 32 && off * std::sin(v->yaw - a.yaw) < 0 && X.kind == Path::Lane && X.has_junction()) {
			const double d = X.stop_s - v->s;
			if (d > v->v * v->v / 7 - 0.5 && v->gave < PATIENCE) { stop = std::min(stop, std::max(0.0, d)); v->gave += DT; }
		}
	}
	if (!aside) { if (most == INF && alarms.empty()) v->gave = 0; return INF; }
	if (X.kind != Path::Lane) return most == 0 ? INF : most;                   // out of the junction first
	const double sign = T.left_hand ? -1 : 1;
	double room = 0.45;                         // the lane further in goes the other way: a gap down the middle
	if (X.outer) room = std::min(1.4, std::max(0.0, std::min(std::fabs(bike_lat(v, 0)), std::fabs(bike_lat(v, -std::min(v->s, v->L)))) + 0.4 - v->W / 2));
	v->lat_to = (X.outer ? 1 : -1) * sign * room;
	if (most > 0) return most;
	// No room to stand aside, or at the end of the street: better to clear it.
	if (room < 0.3 || X.len - v->s < 8 || v->gave > PATIENCE) return INF;
	if (v->v < 0.5) v->gave += DT;
	return std::fabs(v->lat - v->lat_to) > 0.3 ? 2.0 : 0.0;
}

void TrafficSim::decide(Vehicle *v) {
	const VehicleType &ty = *v->ty;
	if (v->reroute >= 0) {
		const int avoid = v->reroute;
		v->reroute = -1; v->rerouted = t;
		v->route.clear();
		plan(v, avoid);
	}
	if (v->route.size() < 3) plan(v);
	const double look = std::max(45.0, v->v * v->v / (2 * B_COMF) + 20);
	const double decide_at = v->v * v->v / (2 * 2.2) + 10;
	double base = -v->s, gap = INF, vl = 0, stop = INF;
	double v_allow = P[v->link].vmax * v->f;
	bool prev_turn = false;
	const char *why = "";
	auto stop_at = [&](double d, const char *w) { if (d < stop) { why = w; stop = d; } };
	for (int k = -1; k < int(v->route.size()) && base < look; k++) {
		const Path &X = P[k < 0 ? v->link : v->route[k]];
		const Path *next = k + 1 < int(v->route.size()) ? &P[v->route[k + 1]] : nullptr;
		if (k >= 0) v_allow = std::min(v_allow, std::sqrt(sq(X.vmax * v->f) + 2 * B_COMF * std::max(0.0, base)));
		for (size_t i = 0; i < X.vc.size(); i++) {
			const double d = base + X.cum[i];
			if (d > look) break;
			if (d < -v->L) continue;
			const double lim = X.vc[i] * (0.9 + 0.2 * (v->f - 0.9) / 0.22);
			v_allow = std::min(v_allow, d <= 0 ? lim : std::sqrt(lim * lim + 2 * B_COMF * d));
		}
		// Leaders on X, and on sibling links whose rear is still at X's end.
		for (const Vehicle *u : occ[X.id]) {
			if (u == v || (k < 0 && u->s <= v->s)) continue;
			const double g = base + u->s - u->L;
			if (g < gap) { gap = g; vl = u->v; }
		}
		if (X.kind == Path::Lane && X.next.size() > 1) {
			for (int nid : X.next) {
				if (next && nid == next->id) continue;
				double div = 0;
				if (next) for (const Sibling &s : next->sib) if (s.id == nid) { div = s.div; break; }
				for (const Vehicle *u : occ[nid]) {
					if (u->s - u->L >= div) continue;
					const double g = base + X.len + u->s - u->L;
					if (g < gap && g > -u->L) { gap = g; vl = u->v; }
				}
			}
		} else if (X.kind == Path::Conn && !X.sib.empty()) {
			const double my_s = k < 0 ? v->s : -INF;
			for (const Sibling &sb : X.sib) for (const Vehicle *u : occ[sb.id]) {
				if (u->s - u->L >= sb.div || u->s <= my_s) continue;
				const double g = base + u->s - u->L;
				if (g < gap) { gap = g; vl = u->v; }
			}
		}
		if (X.kind == Path::Lane) {
			for (size_t i = 0; i < X.stops.size(); i++) {
				const double d = base + X.stops[i].s;
				if (d > -1.5 && d < look && sig_stop(v, X.stops[i].ref, d, X.id * 16 + int(i))) stop_at(std::max(d, 0.0), "signal");
			}
			for (const LaneCrosswalk &c : X.cws) {
				const double d = base + c.s - c.w / 2 - 1.2;
				if (d > -0.8 && d < look && cw_blocked(v, c, d, k >= 0 ? prev_turn : v->turned_in)) stop_at(std::max(d, 0.0), "crosswalk");
			}
			if (next && next->kind == Path::Conn) {
				const double d = base + X.stop_s, d_start = base + X.len;
				const Vehicle::Entry *en = v->entry(next->id);
				const bool undecided = k < 0 && !en && !next->zorder.empty();
				if ((d > -1.5 || undecided) && d < look) {
					if (d > -1.5 && X.sig.ok() && sig_stop(v, X.sig, d, X.id * 16 + 15)) stop_at(std::max(d, 0.0), "signal");
					else if ((en ? en->k : -1) < int(next->zorder.size())) {
						if (X.ctl == Path::Stop && v->stopped != X.id) {
							stop_at(std::max(d, 0.0), "stopsign");
							if (v->v < 0.3 && d < 2) v->stopped = X.id;
						} else if ((d < decide_at && (gap > d - 1 || gap > 6) && stop > d - 3) || d <= -1.5) {
							const Decision r = try_enter(v, *next, d_start);
							if (!r.ok) stop_at(r.wait_s < 0 ? std::max(d, 0.0) : d_start + r.wait_s, r.why);
						} else if (!next->conflicts.empty() && X.ctl != Path::None) stop_at(std::max(d, 0.0), "approach");
					}
				}
			}
			if (!next && X.sink == 2) stop_at(base + X.len - 1, "park");
		} else if (const Vehicle::Entry *en = v->entry(X.id); en && en->k < int(X.zorder.size())) {
			const Decision r = try_enter(v, X, base);
			if (!r.ok) stop_at(r.wait_s < 0 ? std::max(base, 0.0) : base + r.wait_s, r.why);
		}
		prev_turn = X.kind == Path::Conn && X.turn != 'S';
		base += X.len;
	}
	if (!ext_all.empty()) { const double g = external_gap(v, look); if (g < gap) { gap = g; vl = 0; } }
	if (!bikes.empty() || v->lat != 0) pass_bikes(v, look, gap, vl);
	if (!v->held.empty()) stop_at(std::max(0.0, hold_back(v)), "holdback");
	{ const double oc = occupied(v, look); if (oc < stop) { why = "occupied"; stop = std::max(0.0, oc); } }
	// Held up well before a junction (crosswalk, queue): give the claims back for now.
	if (!v->held.empty() && v->v < 1 && std::min(stop, gap) < INF) {
		const double hold = std::min(stop, gap) + 3;
		std::vector<int> back;
		for (const auto &h : v->held) if (h.p != v->link && h.start - v->odo > hold && std::find(back.begin(), back.end(), h.p) == back.end()) back.push_back(h.p);
		for (int p : back) {
			for (size_t i = v->held.size(); i-- > 0;) if (v->held[i].p == p) { unclaim(v->held[i], v); v->held.erase(v->held.begin() + i); }
			v->ent.erase(std::remove_if(v->ent.begin(), v->ent.end(), [&](const Vehicle::Entry &e) { return e.c == p; }), v->ent.end());
		}
	}
	double calm = INF;
	if (!alarms.empty()) calm = give_way(v, stop); else v->gave = 0;
	v->why = gap < stop ? "leader" : why;
	// IDM against the leader and the nearest stop point (a standing obstacle).
	const double v0 = std::max(0.5, v_allow);
	const double free = 1 - std::pow(v->v / v0, 4);
	auto s_star = [&](double s0, double dv) { return s0 + std::max(0.0, v->v * ty.T + (v->v * dv) / (2 * std::sqrt(ty.a * ty.b))); };
	double a = ty.a * free;
	if (gap < INF) a = std::min(a, ty.a * (free - sq(s_star(ty.s0, v->v - vl) / std::max(gap, 0.05))));
	if (stop < INF) a = std::min(a, ty.a * (free - sq(s_star(0.6, v->v) / std::max(stop + 0.6, 0.05))));
	if (calm < INF) a = std::min(a, std::max(-3.5, (calm - v->v) / 0.6));
	v->a = std::max(-9.0, std::min(a, ty.a));
	v->gap_lead = gap;
	v->brake = v->a < -0.6 || (v->v < 0.3 && stop < 6) ? 1 : 0;
}

void TrafficSim::move(Vehicle *v) {
	double vn = v->v + v->a * DT;
	double ds = vn < 0 ? (v->v * v->v) / (2 * std::max(-v->a, 1e-6)) : (v->v + vn) / 2 * DT;
	if (vn < 0) vn = 0;
	// Hard limit: never into the leader.
	if (ds > v->gap_lead - 0.3) { ds = std::max(0.0, v->gap_lead - 0.3); vn = std::min(vn, ds / DT); metrics.blocked_overlaps += v->gap_lead < 0 ? 1 : 0; }
	const Path &X0 = P[v->link];
	// Red-light audit: crossing a signal stop line on red without a commitment.
	if (X0.sig.ok() && !v->route.empty() && v->s < X0.stop_s && v->s + ds >= X0.stop_s) {
		const int st = v_state(X0.sig);
		if ((st == 0 || st == 1) && !v->committed(X0.id * 16 + 15)) metrics.red_entries++;
	}
	v->v = vn; v->s += ds; v->odo += ds; v->age += DT;
	v->wait = vn < 0.3 ? v->wait + DT : 0;
	while (v->s >= P[v->link].len) {
		const Path &X = P[v->link];
		if (v->route.empty()) {
			(X.sink == 2 ? metrics.parked : metrics.exited)++;
			remove_vehicle(v);
			return;
		}
		if (v->type != VType::Bicycle) drop(occ[v->link], v);
		v->s -= X.len;
		v->back.insert(v->back.begin(), v->link);
		if (v->back.size() > 3) v->back.pop_back();
		v->commit.erase(std::remove_if(v->commit.begin(), v->commit.end(), [&](int key) { return key / 16 == X.id; }), v->commit.end());
		v->turned_in = X.kind == Path::Conn && X.turn != 'S';
		if (X.kind == Path::Conn) v->ent.erase(std::remove_if(v->ent.begin(), v->ent.end(), [&](const Vehicle::Entry &e) { return e.c == X.id; }), v->ent.end());
		if (v->stopped == X.id) v->stopped = -1;
		v->link = v->route.front(); v->route.erase(v->route.begin());
		if (v->type != VType::Bicycle) occ[v->link].push_back(v);
		if (v->route.size() < 3) plan(v);
	}
	// Parking at an interior dead end: fade out once stopped near the end of the trip.
	const Path &last = P[v->route.empty() ? v->link : v->route.back()];
	if (v->v < 0.3 && last.sink == 2 && last.next.empty() && v->route.size() <= 2) {
		double rest = 0;
		for (int id : v->route) rest += P[id].len;
		if ((P[v->link].len - v->s) + rest < 3) {
			v->out += DT;
			if (v->out > 1.2) { metrics.parked++; remove_vehicle(v); return; }
		}
	}
	if (v->lat != v->lat_to) { const double most = (0.15 + 0.12 * v->v) * std::min(1.0, 0.12 + std::fabs(v->lat_to - v->lat) / 0.6) * DT; v->lat += std::max(-most, std::min(most, v->lat_to - v->lat)); }
	v->gait += v->type == VType::Bicycle && v->a > -0.3 ? ds * 3 : 0;
	// Release claims behind the rear.
	const double rear = v->odo - v->L;
	for (size_t i = v->held.size(); i-- > 0;) if (rear > v->held[i].end + 0.3) { unclaim(v->held[i], v); v->held.erase(v->held.begin() + i); }
	// Stuck behind a gridlock for a long time: give up the junction claims and vanish.
	if (v->wait > 150) { metrics.forced++; remove_vehicle(v); return; }
	pose(v);
}

// ---------- cyclists ----------
// They ride at the kerb, or in the cycle lane or the empty parking lane beside the traffic, pass
// queues there and are passed. Signals, crosswalks and junction claims hold for them too, but
// they stay out of the lanes' queues. Everything here is off without SimOptions::bicycles.
double TrafficSim::bike_lat(const Vehicle *v, double ahead) {
	if (kerb.empty()) kerb.resize(P.size());
	double s = v->s + ahead;
	int id = v->link;
	for (size_t k = 0; s > P[id].len && k < v->route.size(); k++) { s -= P[id].len; id = v->route[k]; }
	const Path &X = P[id];
	const double sign = T.left_hand ? -1 : 1;
	if (X.kind != Path::Lane) return sign * (X.turn == 'R' ? 0.8 : 1.2);
	auto &K = kerb[id];
	if (K.empty()) {
		const int n = std::max(2, int(X.len / 3) + 1);
		std::vector<float> raw(n);
		PathPoint a;
		for (int i = 0; i < n; i++) {
			const double most = X.width / 2;
			double q = X.outer ? most - 0.4 : 0.5;
			pos_at(X.pts, X.cum, X.len * i / (n - 1), a);
			// Outward from the middle: parked cars may reach into the lane.
			if (X.outer && rideable) q = 0;
			if (X.outer && rideable) for (double e = 0.1; e < most + 1.7; e += 0.2) {
				if (!rideable(a.x + a.ty * sign * (e + 0.3), a.y - a.tx * sign * (e + 0.3), a.h)) break;
				q = std::max(0.0, e - 0.1);
			}
			raw[i] = float(q);
		}
		// No weaving in and out between parked cars.
		K.resize(n);
		for (int i = 0; i < n; i++) { float m = raw[i]; for (int j = std::max(0, i - 5); j <= std::min(n - 1, i + 5); j++) m = std::min(m, raw[j]); K[i] = m; }
	}
	return sign * K[std::min(int(K.size()) - 1, std::max(0, int(s / X.len * (K.size() - 1) + 0.5)))];
}
Vehicle *TrafficSim::make_bike(int link, double s) {
	Vehicle *v = make_vehicle(VType::Bicycle, link, s);
	drop(occ[link], v);
	bikes.push_back(v);
	v->rider = 1; v->f = 0.75 + 0.5 * rng();
	v->v = std::min(4.0, std::sqrt(4 * std::max(0.0, P[link].stop_s - s - 1)));
	v->lat = v->lat_to = bike_lat(v, 0);
	pose(v); v->settle();
	return v;
}
// Seeding fills the disc (or the map); later newcomers appear at its rim or at the map's edge.
void TrafficSim::refill_bikes(bool seeding) {
	if (o.bicycles <= 0) return;
	struct At { int link; double s; };
	std::vector<At> spots;
	double metres = 0;
	for (const Path &L : P) {
		if (L.kind != Path::Lane || !L.outer || L.rank >= 9 || L.len < 12 || (has_focus && !lane_near(L))) continue;
		if (!has_focus && !seeding) { metres += L.len; if (L.source > 0) spots.push_back({ L.id, 2.5 }); continue; }
		const LaneSamples &S = lane_samples(L);
		for (size_t i = 0; i < S.pts.size(); i += 3) {
			if (!in_focus(S.pts[i], S.pts[i + 1])) continue;
			metres += S.step;
			if (S.pts[i + 2] > 4 && S.pts[i + 2] < L.len - 6 && (seeding || in_focus(S.pts[i], S.pts[i + 1], true))) spots.push_back({ L.id, S.pts[i + 2] });
		}
	}
	const int want = std::min(150, int(jround(metres / 1000 * o.bicycles)));
	for (int tries = seeding ? want * 3 : 2; tries > 0 && int(bikes.size()) < want && !spots.empty(); tries--) {
		const At a = spots[size_t(rng() * spots.size())];
		PathPoint q;
		pos_at(P[a.link].pts, P[a.link].cum, a.s, q);
		bool free = true;
		for (const Vehicle *u : vehicles) if (std::fabs(u->x - q.x) < 7 && std::fabs(u->y - q.y) < 7) { free = false; break; }
		for (const Obstacle &b : ext_all) if (std::fabs(b.x - q.x) < b.L / 2 + 3 && std::fabs(b.y - q.y) < b.L / 2 + 3) { free = false; break; }
		if (free) make_bike(a.link, a.s);
	}
}
void TrafficSim::decide_bike(Vehicle *v) {
	const VehicleType &ty = *v->ty;
	if (v->route.size() < 3) plan(v);
	const double look = 26;
	double base = -v->s, stop = INF, gap = INF, vl = 0, v_allow = 5.4 * v->f;
	bool prev_turn = false;
	auto stop_at = [&](double d) { stop = std::min(stop, std::max(d, 0.0)); };
	for (int k = -1; k < int(v->route.size()) && base < look; k++) {
		const Path &X = P[k < 0 ? v->link : v->route[k]];
		const Path *next = k + 1 < int(v->route.size()) ? &P[v->route[k + 1]] : nullptr;
		for (size_t i = 0; i < X.vc.size(); i++) {
			const double d = base + X.cum[i];
			if (d > look) break;
			if (d >= -v->L) v_allow = std::min(v_allow, std::sqrt(sq(X.vc[i] * 0.8) + 2 * std::max(0.0, d)));
		}
		if (X.kind == Path::Lane) {
			for (size_t i = 0; i < X.stops.size(); i++) { const double d = base + X.stops[i].s; if (d > -1.5 && d < look && sig_stop(v, X.stops[i].ref, d, X.id * 16 + int(i))) stop_at(d); }
			for (const LaneCrosswalk &c : X.cws) { const double d = base + c.s - c.w / 2 - 1.0; if (d > -0.8 && d < look && cw_blocked(v, c, d, k >= 0 ? prev_turn : v->turned_in)) stop_at(d); }
			if (next && next->kind == Path::Conn) {
				const double d = base + X.stop_s, d_start = base + X.len;
				const Vehicle::Entry *en = v->entry(next->id);
				if (d < look && (d > -1.5 || !en)) {
					if (d > -1.5 && X.sig.ok() && sig_stop(v, X.sig, d, X.id * 16 + 15)) stop_at(d);
					else if ((en ? en->k : -1) < int(next->zorder.size()) && d < v->v * v->v / 3 + 5) {
						const Decision r = try_enter(v, *next, d_start);
						if (!r.ok) stop_at(r.wait_s < 0 ? d : d_start + r.wait_s);
					}
				}
			}
		} else if (const Vehicle::Entry *en = v->entry(X.id); en && en->k < int(X.zorder.size())) {
			const Decision r = try_enter(v, X, base);
			if (!r.ok) stop_at(r.wait_s < 0 ? base : base + r.wait_s);
		}
		prev_turn = X.kind == Path::Conn && X.turn != 'S';
		base += X.len;
	}
	if (!v->held.empty()) stop_at(hold_back(v));
	// Whatever stands or moves in the way; after a while they squeeze past other traffic.
	std::vector<double> pts;
	auto see = [&](const Obstacle &b, double speed) { const double g = path_gap(v, b, look, v->lat, v->W / 2 + 0.2, pts) - 0.2; if (g < gap) { gap = g; vl = speed; } };
	for (const Obstacle &b : ext_all) see(b, 0);
	if (v->wait < 5) for (const Vehicle *u : vehicles) {
		if (u == v || std::fabs(u->x - v->x) > look + 8 || std::fabs(u->y - v->y) > look + 8) continue;
		Obstacle b;
		b.x = u->x; b.y = u->y; b.h = u->h; b.yaw = u->yaw; b.L = u->L; b.W = u->W;
		see(b, std::max(0.0, u->v * std::cos(u->yaw - v->yaw)));
	}
	const double v0 = std::max(0.5, v_allow), free = 1 - std::pow(v->v / v0, 4);
	auto s_star = [&](double s0, double dv) { return s0 + std::max(0.0, v->v * ty.T + (v->v * dv) / (2 * std::sqrt(ty.a * ty.b))); };
	double a = ty.a * free;
	if (gap < INF) a = std::min(a, ty.a * (free - sq(s_star(0.7, v->v - vl) / std::max(gap, 0.05))));
	if (stop < INF) a = std::min(a, ty.a * (free - sq(s_star(0.9, v->v) / std::max(stop + 0.5, 0.05))));
	v->a = std::max(-6.0, std::min(a, ty.a));
	v->gap_lead = gap;
	v->brake = v->a < -0.6 ? 1 : 0;
	v->lat_to = bike_lat(v, 4 + v->v);
}
// A driver behind a cyclist: past them if there is room, a little to the other side of the lane
// if nobody comes, else behind them.
void TrafficSim::pass_bikes(Vehicle *v, double look, double &gap, double &vl) {
	const double c = std::cos(v->yaw), s = std::sin(v->yaw), sign = T.left_hand ? -1 : 1;
	double swing = 0;
	std::vector<double> pts;
	for (const Vehicle *u : bikes) {
		if (std::fabs(u->x - v->x) > look + 5 || std::fabs(u->y - v->y) > look + 5) continue;
		const double dx = u->x - v->x, dy = u->y - v->y, along = dx * c + dy * s;
		if (along < -v->L / 2 - 2) continue;
		const bool same = std::cos(u->yaw - v->yaw) > 0.8;
		Obstacle b;
		b.x = u->x; b.y = u->y; b.h = u->h; b.yaw = u->yaw; b.L = u->L; b.W = 0.5;
		const double reach = v->W / 2 + 0.15;
		// Where the cyclist is against the middle of the lane, and how far that is too close.
		const double need = same ? reach + 0.4 - (dx * s - dy * c + v->lat) * sign : INF;
		if (same && along < 16 && need > 0 && need < 1.5) {
			bool clear = true;
			for (const Vehicle *w : vehicles) {
				const double ex = w->x - v->x, ey = w->y - v->y, a2 = ex * c + ey * s, q = (ex * s - ey * c) * sign;
				if (w != v && std::cos(w->yaw - v->yaw) < 0.3 && a2 > -4 && a2 < 14 + v->v * 4 && q < 0.5 && q > -5) { clear = false; break; }
			}
			if (clear || v->wait > 6) swing = std::max(swing, need);
		}
		const double g = path_gap(v, b, look, -swing * sign, reach, pts) - 0.2;
		if (g < gap && !(v->wait > 8)) { gap = g; vl = same ? u->v : 0; }
		// Not beside them yet: slow down until the swing has happened.
		if (swing > 0 && along > 0 && std::fabs(v->lat + swing * sign) > 0.35) { const double g2 = along - v->L / 2 - u->L / 2; if (g2 > 0 && g2 < gap) { gap = g2; vl = u->v; } }
	}
	v->lat_to = -swing * sign;
}

// Pose from the front and rear points (rear may be on previous links).
void TrafficSim::pose(Vehicle *v) {
	PathPoint a, b;
	const Path &X = P[v->link];
	pos_at(X.pts, X.cum, v->s, a);
	double sr = v->s - v->L;
	const Path *link = &X;
	size_t k = 0;
	while (sr < 0 && k < v->back.size()) { link = &P[v->back[k++]]; sr += link->len; }
	pos_at(link->pts, link->cum, sr, b);
	v->settle();
	v->x = (a.x + b.x) / 2; v->y = (a.y + b.y) / 2; v->h = (a.h + b.h) / 2;
	const double dx = a.x - b.x, dy = a.y - b.y, l = jhypot(dx, dy);
	if (v->lat != 0 && l > 0.1) { v->x += dy / l * v->lat; v->y -= dx / l * v->lat; }
	v->yaw = l > 0.1 ? std::atan2(dy, dx) : std::atan2(a.ty, a.tx);
	v->pitch = l > 0.1 ? std::atan2(a.h - b.h, l) : 0;
	if (v->age == 0 || std::fabs(std::remainder(v->yaw - v->pyaw, 2 * PI)) > 3) v->settle();
	v->course(DT);
}

// ---------- pedestrians ----------
void TrafficSim::seed_peds() {
	const int n = ped_target() - (lone >= 0 ? 0 : int(peds.size()) - idle);
	for (int i = 0; i < n; i++) spawn_ped(true);
	for (Seat &s : seats) {
		if (s.occ || s.broken || (has_focus && !in_focus(s.x, s.y))) continue;
		if (rng() < std::min(0.9, seat_occ(s.kind) * o.ped_density)) spawn_idler(s, true);
	}
}
Walker *TrafficSim::new_walker() {
	ped_store.push_back(std::make_unique<Walker>());
	Walker *p = ped_store.back().get();
	p->id = next_id++;
	return p;
}

// ---------- sitting and waiting ----------
// A pedestrian at a seat or a standing spot: walks there from the nearest walking-graph node,
// sits or waits for a while, then walks back and carries on as an ordinary walker. Spots
// without a node nearby fade in and out instead.
void TrafficSim::spawn_idler(Seat &s, bool initial) {
	const auto &N = T.ped_nodes;
	Walker *p = new_walker();
	p->v = 1.05 + 0.3 * rng(); p->state = s.sit ? P_SIT : P_STAND;
	p->age = initial ? 1 + rng() * 60 : 0;
	p->gait = rng() * 6.28; p->shirt = int(rng() * 8); p->size = (0.92 + 0.16 * rng()) * o.size;
	p->x = p->px = s.x; p->y = p->py = s.y; p->h = p->ph = s.h; p->yaw = p->pyaw = s.yaw;
	p->seat = &s; p->stay = s.kind == SeatSpot::Stop ? 30 + 150 * rng() : 60 + 300 * rng();
	if (initial) p->stay *= rng();
	if (!initial && s.node >= 0) {
		p->state = P_TO_SEAT; p->age = 1;
		p->x = p->px = N[s.node * 3]; p->y = p->py = N[s.node * 3 + 1]; p->h = p->ph = N[s.node * 3 + 2];
		p->yaw = p->pyaw = std::atan2(s.y - p->y, s.x - p->x);
	}
	s.occ = p; idle++;
	peds.push_back(p);
	if (!initial) metrics.seat_arrivals++;
}
void TrafficSim::step_idler(Walker *p) {
	const Seat &s = *p->seat;
	const auto &N = T.ped_nodes;
	p->age += DT;
	p->px = p->x; p->py = p->y; p->ph = p->h; p->pyaw = p->yaw;
	if (p->out > 0) { p->out += DT; p->scale = std::max(0.0, 1 - p->out / 0.8); if (p->out > 0.8) remove_ped(p); return; }
	p->scale = std::min(1.0, p->age / 0.8);
	if (p->state == P_TO_SEAT || p->state == P_FROM_SEAT) {
		const bool to = p->state == P_TO_SEAT;
		const double tx = to ? s.x : double(N[s.node * 3]), ty = to ? s.y : double(N[s.node * 3 + 1]), th = to ? s.h : double(N[s.node * 3 + 2]);
		if (p->fear > 0) p->fear -= DT;
		const double dx = tx - p->x, dy = ty - p->y, d = jhypot(dx, dy), step = p->v * DT * (p->fear > 0 ? RUN : 1);
		if (d <= step) {
			p->x = tx; p->y = ty; p->h = th;
			if (to) { p->state = s.sit ? P_SIT : P_STAND; p->yaw = s.yaw; if (s.sit) { p->deed = SIT_DOWN; p->deed_at = clock_now; p->deed_for = 1.3; } } else idler_joins(p);
			return;
		}
		p->x += (dx / d) * step; p->y += (dy / d) * step; p->h += (th - p->h) * std::min(1.0, step / d);
		p->yaw = std::atan2(dy, dx); p->gait += p->v * DT * stride_rate(0) / p->size;
		return;
	}
	p->stay -= DT;
	// Waiting at a stop: look up and down the road now and then.
	if (p->state == P_STAND && rng() < 0.15 * DT) p->yaw = s.yaw + (rng() - 0.5) * 1.4;
	if (p->stay > 0) return;
	metrics.seat_leaves++;
	if (s.node >= 0 && p->state == P_SIT && clipped(p->motion)) { p->state = P_FROM_SEAT; p->deed = SIT_UP; p->deed_at = clock_now; p->deed_for = 1.03; p->hold = 1.0; }
	else if (s.node >= 0) { p->state = P_FROM_SEAT; p->yaw = std::atan2(N[s.node * 3 + 1] - p->y, N[s.node * 3] - p->x); }
	else p->out = DT;
}
std::vector<int> TrafficSim::walking_links(int node) const {
	std::vector<int> out;
	for (int i : T.ped_adj[node]) if (T.ped_links[i].cw < 0) out.push_back(i);
	return out;
}
// Leave the seat at its walking-graph node and walk on as an ordinary pedestrian.
void TrafficSim::idler_joins(Walker *p) {
	const int node = p->seat->node;
	const std::vector<int> alt = walking_links(node);
	if (alt.empty()) { p->out = DT; return; }
	p->seat->occ = nullptr; p->seat = nullptr; idle--;
	const int li = p->fear > 0 ? away_link(p, node, alt) : alt[int(rng() * alt.size())];
	const WalkLink &l = T.ped_links[li];
	p->link = li; p->dir = l.a == node ? 1 : -1;
	if (l.a == l.b) p->dir = 1;
	p->q = p->dir > 0 ? 0 : l.len;
	p->state = P_WALK; p->wait = 0; p->off = (rng() - 0.5) * 1.0;
	p->life = p->age + 40 + 120 * rng();
	ped_pose(p);
}
int TrafficSim::ped_target() {
	const double all = o.ped_density * walk_len / 30;
	if (!has_focus) return int(std::min(double(o.max_peds), jround(all)));
	// The same density the whole network gets under its cap.
	return int(jround((o.ped_density * focus_walk().len / 30) * std::min(1.0, o.max_peds / std::max(all, 1.0))));
}
Walker *TrafficSim::spawn_ped(bool initial) {
	const auto &links = T.ped_links;
	if (links.empty() || walk_len <= 0) return nullptr;
	int li = 0;
	double q = -1;
	if (has_focus) {
		// Inside the disc when seeding, else in the band outside the view.
		const FocusWalk &W = focus_walk();
		const auto &list = initial ? W.disc : W.band;
		const size_t tot = initial ? W.disc_n : W.band_n;
		if (!tot) return nullptr;
		double r = rng() * tot;
		size_t k = 0;
		while (k + 1 < list.size() && (r -= list[k].qs.size()) > 0) k++;
		li = list[k].li;
		q = list[k].qs[int(rng() * list[k].qs.size())];
	} else {
		double r = rng() * walk_len;
		const int n = int(links.size());
		for (; li < n; li++) { if (links[li].cw >= 0) continue; if ((r -= links[li].len) <= 0) break; }
		if (li >= n) for (li = 0; li < n && links[li].cw >= 0;) li++;
		if (li >= n) return nullptr;
	}
	Walker *p = new_walker();
	p->link = li; p->q = q >= 0 ? q : rng() * links[li].len; p->dir = rng() < 0.5 ? 1 : -1;
	p->v = 1.2 + 0.38 * rng(); p->off = (rng() - 0.5) * 1.0;
	p->life = 80 + 220 * rng(); p->age = initial ? 1 + rng() * 60 : 0;
	p->jay = rng() < 0.25; p->gait = rng() * 6.28;
	p->shirt = int(rng() * 8); p->size = (0.92 + 0.16 * rng()) * o.size;
	// Not a draw of its own: the others stay as they are.
	const uint32_t lot = (uint32_t(p->id + 11) * 2654435761u) >> 12;
	if (lot % 1000 < o.scooters * 1000) { p->ride = 3; p->v = 4.2 + 1.8 * ((lot >> 10) % 100) / 100.0; p->off *= 0.6; }
	peds.push_back(p);
	ped_pose(p); ped_pose(p);
	return p;
}
void TrafficSim::remove_ped(Walker *p) {
	drop(peds, p);
	if (p->seat) { p->seat->occ = nullptr; p->seat = nullptr; idle--; }
	else if (p->link < 0) {}
	else if (p->state == P_WAITING) drop_from(ped_wait, p);
	else if (p->state == P_CROSS) drop_from(ped_on, p);
	bury(ped_store, dead_p, p);
}
void TrafficSim::drop_from(std::vector<std::vector<Walker *>> &lists, Walker *p) {
	const int cw = T.ped_links[p->link].cw;
	if (cw >= 0) drop(lists[cw], p);
}

// Fright (shots, people run over, blasts): pedestrians within r of (x, y) run away for up to
// `secs` seconds. Returns how many took fright.
int TrafficSim::scare(double x, double y, double r, double secs) {
	int n = 0;
	if (mirror) return 0;                       // the host is told, and they run there
	const auto &N = T.ped_nodes;
	for (Walker *p : peds) {
		const double d = jhypot(p->x - x, p->y - y);
		if (d > r || p->out > 0) continue;
		p->fear = std::max(p->fear, secs * (1 - 0.5 * d / r));
		p->fx = x; p->fy = y; n++;
		if (p->halt) { p->halt = false; p->aim = 0; p->hold = 0; }
		if (p->seat) {
			if (p->state == P_SIT || p->state == P_STAND || p->state == P_TO_SEAT) {
				const int node = p->seat->node;
				if (node >= 0) { p->state = P_FROM_SEAT; p->stay = 0; p->yaw = std::atan2(N[node * 3 + 1] - p->y, N[node * 3] - p->x); }
				else p->out = DT;
			}
			continue;
		}
		if (p->state == P_WAITING) {
			// Waiting at a crossing: leave by the walking link that leads away.
			const WalkLink &l = T.ped_links[p->link];
			const int at = p->dir > 0 ? l.a : l.b;
			drop_from(ped_wait, p);
			p->state = P_WALK; p->wait = 0;
			const std::vector<int> alt = walking_links(at);
			if (!alt.empty()) {
				const int li = away_link(p, at, alt);
				const WalkLink &nl = T.ped_links[li];
				p->link = li; p->dir = nl.a == at ? 1 : -1; p->q = p->dir > 0 ? 0 : nl.len;
			} else p->dir = -p->dir;
			ped_pose(p);
			continue;
		}
		// Walking toward it: turn round (not in the middle of a crossing).
		if (p->state == P_WALK && std::cos(p->yaw) * (x - p->x) + std::sin(p->yaw) * (y - p->y) > 0) p->dir = -p->dir;
	}
	return n;
}
// Of the links at node, the one whose first stretch leads most directly away from the fright.
int TrafficSim::away_link(Walker *p, int node, const std::vector<int> &cand) {
	const auto &N = T.ped_nodes;
	const double ax = N[node * 3] - p->fx, ay = N[node * 3 + 1] - p->fy;
	double al = jhypot(ax, ay), bs = -INF;
	if (al == 0) al = 1;
	int best = cand[0];
	for (int li : cand) {
		double tx, ty;
		link_dir(T.ped_links[li], node, false, tx, ty);
		const double sc = (tx * ax + ty * ay) / al - (T.ped_links[li].cw >= 0 ? 3 : 0) + rng() * 0.2;
		if (sc > bs) { bs = sc; best = li; }
	}
	return best;
}

void TrafficSim::step_peds() {
	const auto &links = T.ped_links;
	const int target = ped_target();
	if (int(peds.size()) - idle < target && rng() < 0.5) spawn_ped(false);
	// New arrivals at free seats and stops.
	for (Seat &s : seats) {
		if (s.occ || s.broken || (has_focus && !in_focus(s.x, s.y, true))) continue;
		if (rng() < seat_rate(s.kind) * o.ped_density * DT) spawn_idler(s, false);
	}
	for (Walker *p : std::vector<Walker *>(peds)) {
		if (p->hold > 0) {
			p->hold -= DT; p->px = p->x; p->py = p->y; p->ph = p->h; p->pyaw = p->yaw;
			if (p->halt) {
				const double turn = std::remainder(p->face - p->yaw, 2 * PI);
				p->yaw += std::max(-0.5, std::min(0.5, turn));
				if (p->hold <= 0) { p->halt = false; p->aim = 0; if (p->seat) p->yaw = p->back; }
			}
			continue;
		}
		if (p->seat) { step_idler(p); continue; }
		p->age += DT;
		if (p->age > p->life && p->state == P_WALK) p->out += DT;
		if (p->out > 0.8) { remove_ped(p); continue; }
		const WalkLink &l = links[p->link];
		if (p->state == P_WAITING) {
			p->wait += DT;
			if (ped_may_cross(p, l)) {
				drop_from(ped_wait, p);
				p->state = P_CROSS; p->wait = 0;
				ped_on[l.cw].push_back(p);
				metrics.ped_crossings++;
				const Crosswalk &cw = T.crosswalks[l.cw];
				if (cw.ctl.ok() && p_state(cw.ctl) != 2) metrics.ped_red_starts++;
			} else if (p->wait > 40) {
				// Give up: leave the start node of the crosswalk on a walking link.
				drop_from(ped_wait, p);
				p->state = P_WALK; p->wait = 0;
				const int at = p->dir > 0 ? l.a : l.b;
				const std::vector<int> alt = walking_links(at);
				if (!alt.empty()) {
					const int li = alt[int(rng() * alt.size())];
					const WalkLink &nl = links[li];
					p->link = li; p->dir = nl.a == at ? 1 : -1; p->q = p->dir > 0 ? 0 : nl.len;
				} else p->dir = -p->dir;
			}
			ped_pose(p);
			continue;
		}
		if (p->fear > 0) p->fear -= DT;
		const double sp = p->v * (p->state == P_CROSS && !p->ride ? 1.15 : 1) * (p->fear > 0 ? (p->ride ? 1.2 : RUN) : 1);
		p->q += p->dir * sp * DT;
		p->gait += sp * DT * stride_rate(std::min(1.0, std::max(0.0, sp - 2) / 2.5)) / p->size;
		if (p->q >= 0 && p->q <= l.len) { ped_pose(p); continue; }
		// Reached a node.
		if (p->state == P_CROSS) { drop_from(ped_on, p); p->state = P_WALK; p->last_cw = l.cw; p->last_cw_t = t; }
		const int node = p->dir > 0 ? l.b : l.a;
		const double over = p->dir > 0 ? p->q - l.len : -p->q;
		int li;
		if (p->fear > 0) {
			std::vector<int> cand = T.ped_adj[node];
			if (cand.size() > 1) cand.erase(std::remove(cand.begin(), cand.end(), p->link), cand.end());
			li = cand.empty() ? p->link : away_link(p, node, cand);
		} else li = choose_ped_link(p, node, p->link);
		const WalkLink &nl = links[li];
		p->link = li;
		p->dir = nl.a == node ? 1 : -1;
		if (nl.a == nl.b) p->dir = 1;
		p->q = p->dir > 0 ? std::min(over, nl.len) : std::max(nl.len - over, 0.0);
		if (nl.cw >= 0) {
			p->q = p->dir > 0 ? 0 : nl.len;
			// Running for it: straight across, no waiting.
			if (p->fear > 0) { p->state = P_CROSS; ped_on[nl.cw].push_back(p); }
			else { p->state = P_WAITING; p->wait = 0; ped_wait[nl.cw].push_back(p); }
		}
		ped_pose(p);
	}
}

int TrafficSim::choose_ped_link(Walker *p, int node, int from) {
	const auto &cand = T.ped_adj[node];
	if (cand.size() == 1) return cand[0];
	double ix, iy, sum = 0;
	link_dir(T.ped_links[from], node, true, ix, iy);
	std::vector<double> w;
	w.reserve(cand.size());
	for (int li : cand) {
		double x;
		if (li == from) x = 0.02;
		else {
			const WalkLink &l = T.ped_links[li];
			double tx, ty;
			link_dir(l, node, false, tx, ty);
			const double c = ix * tx + iy * ty;
			x = 0.15 + (1 + c) * (1 + c);
			if (l.cw >= 0) {
				const Crosswalk &cw = T.crosswalks[l.cw];
				const double k = cw.kind == Crosswalk::Jay ? (o.jaywalk && p->jay ? 0.25 : 0) : cw.kind == Crosswalk::Signal || cw.kind == Crosswalk::Zebra ? 1.2 : 0.8;
				x = (0.35 + (1 + c) * 0.5) * k;
				if (l.cw == p->last_cw && t - p->last_cw_t < 60) x *= 0.05;
			}
		}
		if (p->ride) {
			// Stairs are not for wheels.
			const WalkLink &l = T.ped_links[li];
			for (size_t i = 5; i < l.pts.size(); i += 3) if (std::fabs(l.pts[i] - l.pts[i - 3]) > 0.3 * jhypot(l.pts[i - 2] - l.pts[i - 5], l.pts[i - 1] - l.pts[i - 4]) + 0.15) { x *= 0.01; break; }
		}
		w.push_back(x); sum += x;
	}
	double r = rng() * sum;
	size_t k = 0;
	while (k + 1 < w.size() && (r -= w[k]) > 0) k++;
	return cand[k];
}
void TrafficSim::link_dir(const WalkLink &l, int node, bool arriving, double &x, double &y) const {
	const int n = int(l.pts.size() / 3);
	const bool at_a = l.a == node;
	const int i0 = at_a ? 0 : n - 1, i1 = at_a ? std::min(1, n - 1) : std::max(n - 2, 0);
	double dx = double(l.pts[i1 * 3]) - l.pts[i0 * 3], dy = double(l.pts[i1 * 3 + 1]) - l.pts[i0 * 3 + 1];
	double d = jhypot(dx, dy);
	if (d == 0) d = 1;
	dx /= d; dy /= d;
	x = arriving ? -dx : dx; y = arriving ? -dy : dy;
}

// Crossing rules: signal (green with time left), zebra (approaching vehicles can stop),
// unmarked (gap acceptance), jaywalking (longer gaps). Never in front of moving cars.
bool TrafficSim::ped_may_cross(const Walker *p, const WalkLink &l) const {
	const Crosswalk &cw = T.crosswalks[l.cw];
	if (cw.kind == Crosswalk::Jay && !o.jaywalk) return false;
	if (cw.ctl.ok()) {
		if (p_state(cw.ctl) != 2) return false;
		if (p_green_left(cw.ctl) < 2.5) return false;
	}
	const double q0 = p->dir > 0 ? 0 : l.len, vp = p->v * 1.15;
	for (const auto &pr : cw.paths) {
		const Path &L = P[pr.p];
		const double t_clear = (std::fabs(pr.q - q0) + pr.hw + 1.0) / vp;
		const double b0 = pr.s - cw.w / 2 - 0.5, b1 = pr.s + cw.w / 2 + 0.5;
		auto check = [&](const Vehicle *u, double d) {
			const double v = u->v;
			if (v < 0.5 && d > 0.3) return true;
			if (cw.kind == Crosswalk::Zebra) return v * v / (2 * 3.0) + 1.5 < d;
			if (cw.ctl.ok()) return v < 2 || v * v / (2 * 3.5) + 2 < d;
			const double need = t_clear + (cw.kind == Crosswalk::Jay ? 3.5 : 2.0);
			return d / std::max(v, 0.1) > need && v * v / (2 * 4) + 1 < d;
		};
		for (const Vehicle *u : occ[L.id]) {
			const double front = u->s, rear = u->s - u->L;
			if (front > b0 && rear < b1) return false;
			if (front <= b0 && !check(u, b0 - front)) return false;
		}
		for (int K : L.prev) {
			const Path &X = P[K];
			for (const Vehicle *u : occ[K]) { const double d = X.len - u->s + b0; if (d < 80 && !check(u, d)) return false; }
			if (X.kind != Path::Conn) continue;
			const Path &S = P[X.src];
			for (const Vehicle *u : occ[S.id]) {
				if (route0(u) != K) continue;
				const double d = S.len - u->s + X.len + b0;
				if (d < 80 && !check(u, d)) return false;
			}
		}
	}
	return true;
}

void TrafficSim::ped_pose(Walker *p) {
	const WalkLink &l = T.ped_links[p->link];
	PathPoint a;
	pos_at(l.pts, l.cum, std::max(0.0, std::min(l.len, p->q)), a);
	p->px = p->x; p->py = p->y; p->ph = p->h; p->pyaw = p->yaw;
	const double tx = a.tx * p->dir, ty = a.ty * p->dir;
	// Keep to the walker's offset (crosswalks: spread along the road).
	const double off = l.cw >= 0 ? p->off * 1.6 : p->off;
	p->x = a.x + -ty * off * 0.6; p->y = a.y + tx * off * 0.6; p->h = a.h;
	if (p->state != P_WAITING || l.cw >= 0) p->yaw = std::atan2(ty, tx);
	p->scale = std::min(std::min(1.0, p->age / 0.8), 1 - std::min(1.0, p->out / 0.8));
	if (p->age < DT * 1.5) { p->px = p->x; p->py = p->y; p->ph = p->h; p->pyaw = p->yaw; }
}

// ---------- someone else's simulation ----------
void TrafficSim::set_mirror(bool on) {
	if (on == mirror) return;
	mirror = on;
	for (Vehicle *v : std::vector<Vehicle *>(vehicles)) remove_vehicle(v);
	for (Walker *p : std::vector<Walker *>(peds)) remove_ped(p);
	if (rail) rail->set_mirror(on);
	if (!on) reseed();
}
Vehicle *TrafficSim::mirror_vehicle(int id) {
	if (Vehicle *v = find_vehicle(id)) return v;
	veh_store.push_back(std::make_unique<Vehicle>());
	Vehicle *v = veh_store.back().get();
	v->id = id; v->link = -1; v->ty = &VEHICLE_TYPES[0];
	vehicles.push_back(v);
	return v;
}
Walker *TrafficSim::mirror_ped(int id) {
	if (Walker *p = find_ped(id)) return p;
	ped_store.push_back(std::make_unique<Walker>());
	Walker *p = ped_store.back().get();
	p->id = id; p->scale = 0;
	peds.push_back(p);
	return p;
}
// They go on as they went until there is news, and are led back to where the news says they are.
// far: that is no way anyone goes; they are put there.
template <class B> static void follow(B &b, Echo &e, double far, double turn) {
	b.px = b.x; b.py = b.y; b.ph = b.h; b.pyaw = b.yaw;
	e.age += DT;
	const double ahead = std::min(e.age, 0.7) * e.v, c = std::cos(e.yaw), s = std::sin(e.yaw);
	const double tx = e.x + c * ahead, ty = e.y + s * ahead, go = e.age < 0.7 ? e.v * DT : 0;
	b.x += c * go; b.y += s * go;
	if (jhypot(tx - b.x, ty - b.y) > far) { b.x = b.px = tx; b.y = b.py = ty; b.h = b.ph = e.h; b.yaw = b.pyaw = e.yaw; return; }
	b.x += (tx - b.x) * 0.3; b.y += (ty - b.y) * 0.3; b.h += (e.h - b.h) * 0.4;
	b.yaw += std::remainder(e.yaw - b.yaw, 2 * PI) * turn;
}
void TrafficSim::step_mirror() {
	const double GONE = 2.0;                    // s without news
	for (Vehicle *v : std::vector<Vehicle *>(vehicles)) {
		v->ppitch = v->pitch;
		follow(static_cast<Body &>(*v), v->echo, 9, 0.4);
		if (v->x == v->px && v->y == v->py) v->pyaw = v->yaw;
		v->v = v->echo.v; v->pitch += (v->echo.pitch - v->pitch) * 0.4; v->roll = v->echo.roll;
		if (v->type == VType::Bicycle) v->gait += std::fabs(v->v) * DT * 3;
		if (v->echo.age > GONE) remove_vehicle(v);
	}
	for (Walker *p : std::vector<Walker *>(peds)) {
		if (p->handle && p->hold > 0) p->hold -= DT;
		follow(static_cast<Person &>(*p), p->echo, 5, 0.5);
		p->age += DT;
		const double sp = std::fabs(p->echo.v);
		if (sp > 0.05) p->gait += sp * DT * stride_rate(std::min(1.0, std::max(0.0, sp - 2) / 2.5)) / std::max(0.2, p->size);
		p->scale = std::min(1.0, p->age / 0.8) * (p->echo.age > GONE - 0.8 ? std::max(0.0, (GONE - p->echo.age) / 0.8) : 1);
		if (p->echo.age > GONE) remove_ped(p);
	}
	if (rail) rail->step_mirror();
}

} // namespace osmcore
