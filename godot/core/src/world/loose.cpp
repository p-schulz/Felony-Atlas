#include "loose.h"

namespace osmcore {

const PropKind PROP_KINDS[] = {
	{ "prop:bench", 60, 0, 7, PROP_PLAIN, 0 }, { "furniture:bench", 60, 0, 7, PROP_PLAIN, 0 }, { "prop:picnic_table", 90, 0, 7, PROP_PLAIN, 0 },
	{ "prop:bin", 22, 0, 0, PROP_PLAIN, 1 }, { "furniture:waste_basket", 22, 0, 0, PROP_PLAIN, 1 }, { "prop:wheelie_bins", 18, 0, 0, PROP_UNITS, 4 },
	{ "prop:dumpster", 450, 0, 0, PROP_UNITS, 2 }, { "prop:container", 3500, 5, 0, PROP_UNITS, 2 },
	{ "prop:pallets", 60, 0, 6, PROP_UNITS | PROP_BOARDS, 0 }, { "prop:crates", 35, 0, 4.5, PROP_UNITS | PROP_BOARDS, 0 },
	{ "prop:barrels", 45, 0, 0, PROP_UNITS, 1 }, { "prop:cones", 3, 0, 0, PROP_UNITS, 4 }, { "prop:planter", 420, 2, 10, PROP_PLAIN, 2 },
	{ "prop:bike_rack", 14, 2, 0, PROP_UNITS, 1 }, { "furniture:bicycle_parking", 14, 2, 0, PROP_UNITS, 1 }, { "bicycle", 14, 0, 0, PROP_PLAIN, 1 },
	{ "prop:vending_machine", 280, 1.5, 0, PROP_UNITS, 3 }, { "prop:food_stand", 650, 3, 8, PROP_PLAIN, 0 }, { "prop:food_cart", 160, 0, 8, PROP_PLAIN, 1 },
	{ "furniture:bollard", 45, 4, 0, PROP_PLAIN, 1 }, { "furniture:fire_hydrant", 70, 3, 0, PROP_PLAIN, 1 }, { "furniture:post_box", 90, 1.5, 0, PROP_PLAIN, 1 },
	{ "furniture:street_cabinet", 160, 2, 0, PROP_PLAIN, 2 }, { "furniture:advertising_column", 650, 4, 0, PROP_PLAIN, 2 }, { "furniture:telephone", 220, 3, 0, PROP_PLAIN, 3 },
	{ "furniture:bus_stop", 35, 3, 0, PROP_PLAIN, 1 }, { "shelter", 400, 3, 0.1, PROP_GLASS, 3 }, { "prop:city_light", 240, 2.5, 0, PROP_PLAIN, 3 }, { "prop:fire_hydrant", 70, 3, 0, PROP_PLAIN, 1 },
	// gen/street_objects.cpp
	{ "prop:street_cabinet", 160, 2, 0, PROP_PLAIN, 2 }, { "furniture:ticket_machine", 260, 2, 0, PROP_PLAIN, 2 }, { "furniture:parking_meter", 110, 2, 0, PROP_PLAIN, 2 },
	{ "furniture:cigarette_machine", 120, 1.5, 0, PROP_PLAIN, 2 }, { "furniture:vending_machine", 280, 1.5, 0, PROP_PLAIN, 3 }, { "furniture:dispenser", 18, 1, 0, PROP_PLAIN, 1 },
	{ "furniture:parcel_locker", 900, 4, 0, PROP_PLAIN, 2 }, { "furniture:recycling", 350, 2, 0, PROP_PLAIN, 2 }, { "furniture:grit_bin", 70, 0, 0, PROP_PLAIN, 4 },
	{ "furniture:charging_station", 140, 2, 0, PROP_PLAIN, 2 }, { "furniture:guidepost", 40, 2, 0, PROP_PLAIN, 1 }, { "furniture:info_board", 80, 2, 9, PROP_PLAIN, 0 },
	{ "furniture:clock", 160, 3, 0, PROP_PLAIN, 3 }, { "furniture:atm", 600, 4, 0, PROP_PLAIN, 2 }, { "furniture:drinking_water", 150, 2.5, 0, PROP_PLAIN, 2 },
	{ "furniture:sos_phone", 70, 2, 0, PROP_PLAIN, 1 }, { "furniture:repair_station", 60, 2, 0, PROP_PLAIN, 1 }, { "furniture:ticket_validator", 15, 1, 0, PROP_PLAIN, 1 },
	{ "furniture:flagpole", 60, 2.5, 0, PROP_PLAIN, 1 }, { "furniture:block", 420, 2.5, 0, PROP_PLAIN, 2 }, { "furniture:city_light", 240, 2.5, 0, PROP_PLAIN, 3 },
	{ "furniture:billboard", 300, 3, 9, PROP_PLAIN, 0 },
	// gen/scenery.cpp
	{ "furniture:fence_panel", 28, 2, 0, PROP_PLAIN, 1 }, { "furniture:tall_fence", 45, 3, 0, PROP_PLAIN, 1 }, { "furniture:goal", 70, 1.5, 0, PROP_PLAIN, 1 }, { "furniture:hoop", 120, 4, 0, PROP_PLAIN, 1 },
	{ "furniture:court_net", 45, 2, 0, PROP_PLAIN, 1 }, { "furniture:ping_pong", 700, 4, 0, PROP_PLAIN, 2 }, { "furniture:jersey", 1900, 9, 0, PROP_PLAIN, 2 }, { "furniture:trough", 1100, 5, 0, PROP_PLAIN, 2 },
	// gen/guardrails.cpp
	{ "furniture:guard_rail", 90, 21, 0, PROP_PLAIN, 1 }, { "furniture:concrete_wall", 6000, 34, 0, PROP_PLAIN, 2 }, { "furniture:marker_post", 6, 0, 0, PROP_PLAIN, 1 },
	// the yards of gen/props.cpp
	{ "prop:tyres", 36, 0, 0, PROP_UNITS, 4 }, { "prop:cable_drum", 90, 0, 9, PROP_PLAIN, 0 }, { "prop:skip", 700, 4, 0, PROP_PLAIN, 2 }, { "prop:junk", 40, 0, 6, PROP_BOARDS, 0 }, { "prop:gas_bottles", 55, 0, 0, PROP_UNITS, 1 },
	{ "prop:wreck", 800, 2, 0, PROP_PLAIN, 2 }, { "prop:planks", 120, 0, 7, PROP_BOARDS, 0 },
	// gen/sites.cpp
	{ "prop:bricks", 380, 1.5, 8, PROP_BOARDS, 2 }, { "prop:mixer", 120, 1, 0, PROP_PLAIN, 2 }, { "prop:toilet", 90, 0, 0, PROP_PLAIN, 4 },
	// gen/town.cpp
	{ "prop:cafe_table", 11, 0, 7, PROP_PLAIN, 1 }, { "prop:cafe_chair", 5, 0, 8, PROP_PLAIN, 0 }, { "prop:parasol", 24, 0, 0, PROP_PLAIN, 1 }, { "prop:menu_board", 9, 0, 6, PROP_BOARDS, 0 },
	{ "prop:caravan", 780, 0, 0, PROP_PLAIN, 2 }, { "prop:tent", 7, 0, 0, PROP_PLAIN, 4 }, { "prop:lounger", 9, 0, 7, PROP_PLAIN, 4 }, { "prop:taxi_sign", 45, 2, 0, PROP_PLAIN, 1 }, { "furniture:noise_barrier", 520, 24, 0, PROP_PLAIN, 2 },
};
int prop_kind(const std::string &f) {
	int i = 0;
	for (const PropKind &k : PROP_KINDS) { if (f == k.name) return i; i++; }
	return -1;
}

void LooseBody::axes(V3 (&a)[3]) const {
	const double W = q[0], X = q[1], Y = q[2], Z = q[3];
	a[0] = { 1 - 2 * (Y * Y + Z * Z), 2 * (X * Y + W * Z), 2 * (X * Z - W * Y) };
	a[1] = { 2 * (X * Y - W * Z), 1 - 2 * (X * X + Z * Z), 2 * (Y * Z + W * X) };
	a[2] = { 2 * (X * Z + W * Y), 2 * (Y * Z - W * X), 1 - 2 * (X * X + Y * Y) };
}
void LooseBody::set_yaw(double yaw) { q[0] = std::cos(yaw / 2); q[1] = q[2] = 0; q[3] = std::sin(yaw / 2); }
void LooseBody::set_box(const V3 &e, double m) {
	half = { std::max(e.x, 0.04), std::max(e.y, 0.04), std::max(e.z, 0.04) };
	mass = m;
	const double k = 3 / m;
	inv = { k / (sq(half.y) + sq(half.z)), k / (sq(half.x) + sq(half.z)), k / (sq(half.x) + sq(half.y)) };
}
V3 LooseBody::spin_of(const V3 &t) const {
	V3 a[3];
	axes(a);
	return a[0] * (a[0].dot(t) * inv.x) + a[1] * (a[1].dot(t) * inv.y) + a[2] * (a[2].dot(t) * inv.z);
}
void LooseBody::kick(const V3 &j, const V3 &r) {
	v = v + j * (1 / mass);
	w = w + spin_of(r.cross(j));
	const double s = w.len();
	if (s > 14) w = w * (14 / s);
	rest = false;
}

namespace {
const double MU = 0.55, BOUNCE = 0.25;
// Pushes along n with the share a contact at r allows; vn < 0 is the closing speed.
double impulse(const LooseBody &b, const V3 &r, const V3 &n, double vn, double e, double other = 0) { return -(1 + e) * vn / (other + 1 / b.mass + n.dot(b.spin_of(r.cross(n)).cross(r))); }
} // namespace

void LooseSim::push(Pusher &c, LooseBody &b) {
	const double reach = b.half.len() + jhypot(c.L, c.W) / 2;
	if (sq(b.p.x - c.x) + sq(b.p.y - c.y) > reach * reach || std::fabs(b.p.z - c.h) > 6) return;
	V3 ax[3];
	b.axes(ax);
	const double cx = std::cos(c.yaw), cy = std::sin(c.yaw), l = c.L / 2, w = c.W / 2;
	double z0 = INFINITY, z1 = -INFINITY;
	std::vector<V3> P;
	P.reserve(b.pts.size());
	for (const V3 &q : b.pts) { P.push_back(ax[0] * q.x + ax[1] * q.y + ax[2] * q.z); z0 = std::min(z0, P.back().z); z1 = std::max(z1, P.back().z); }
	// What lies flat goes under the wheels; what flies passes over the roof.
	if (b.p.z + z1 < c.h + 0.22 || b.p.z + z0 > c.h + c.H) return;
	V3 long_ = std::fabs(ax[0].z) < 0.8 ? ax[0] : ax[1];
	const double ll = jhypot(long_.x, long_.y);
	const V3 dirs[4] = { { cx, cy, 0 }, { -cy, cx, 0 }, { long_.x / ll, long_.y / ll, 0 }, { -long_.y / ll, long_.x / ll, 0 } };
	const double dx = b.p.x - c.x, dy = b.p.y - c.y;
	double ov = INFINITY;
	V3 n;
	for (const V3 &d : dirs) {
		const double ext = l * std::fabs(cx * d.x + cy * d.y) + w * std::fabs(-cy * d.x + cx * d.y), at = dx * d.x + dy * d.y;
		double lo = INFINITY, hi = -INFINITY;
		for (const V3 &q : P) { const double s = at + q.x * d.x + q.y * d.y; lo = std::min(lo, s); hi = std::max(hi, s); }
		const double a = ext - lo, e = hi + ext;     // to clear it forward, backward along d
		if (a <= 0 || e <= 0) return;
		if (a < ov) { ov = a; n = d; }
		if (e < ov) { ov = e; n = d * -1; }
	}
	// Where they touch: corners of one inside the other.
	V3 at{ 0, 0, 0 };
	int k = 0;
	for (const V3 &q : P) {
		const double a = (dx + q.x) * cx + (dy + q.y) * cy, e = -(dx + q.x) * cy + (dy + q.y) * cx;
		if (std::fabs(a) <= l + 0.01 && std::fabs(e) <= w + 0.01) { at = at + q; k++; }
	}
	for (int i = 0; i < 4; i++) {
		const double sa = i & 1 ? l : -l, sb = i & 2 ? w : -w;
		const V3 q{ sa * cx - sb * cy - dx, sa * cy + sb * cx - dy, 0 };
		if (std::fabs(q.x * dirs[2].x + q.y * dirs[2].y) < std::max(b.half.x, b.half.y) && std::fabs(q.x * dirs[3].x + q.y * dirs[3].y) < std::min(b.half.x, b.half.y)) { at = at + q; k++; }
	}
	V3 r = k ? at * (1.0 / k) : V3{ -n.x * std::min(b.half.x, b.half.y), -n.y * std::min(b.half.x, b.half.y), 0 };
	r.z = std::min(std::max(0.0, c.h + 0.25 - b.p.z), std::max(z1 - 0.05, z0)) + (b.p.z > c.h + 0.6 ? c.h + 0.6 - b.p.z : 0);
	const V3 ra{ dx + r.x, dy + r.y, 0 };
	const V3 vc{ c.vx + c.dvx - (c.spin + c.dspin) * ra.y, c.vy + c.dvy + (c.spin + c.dspin) * ra.x, 0 };
	const V3 rel = b.v + b.w.cross(r) - vc;
	const double vn = rel.dot(n), im = c.mass > 0 ? 1 / c.mass : 0;
	b.rest = false; b.still = 0;
	if (b.pin > 0 && b.mass >= 150) {              // heavy, and nowhere to go
		const double into = vc.dot(n);
		if (into > 0 && im > 0) { c.dvx -= n.x * into; c.dvy -= n.y * into; }
		return;
	}
	b.p = b.p + n * std::min(ov, 0.7);
	if (vn >= 0) return;
	const double ic = c.mass > 0 ? 12 / (c.mass * (sq(c.L) + sq(c.W))) : 0, ran = ra.x * n.y - ra.y * n.x;
	const double j = impulse(b, r, n, vn, 0.12, im + ran * ran * ic);
	const V3 slip = rel - n * vn;
	const double sl = slip.len();
	V3 J = n * j;
	if (sl > 0.01) J = J - slip * (std::min(0.3 * j, sl * b.mass * 0.4) / sl);
	J.z = b.mass < 120 ? 0.16 * j * (0.5 + random()) : 0;       // bumpers are wedges
	b.kick(J, r);
	c.dvx -= J.x * im; c.dvy -= J.y * im;
	c.dspin -= (ra.x * J.y - ra.y * J.x) * ic;
	if (b.burst > 0 && -vn > b.burst) b.broke = true;
	if (-vn > 1.2) hits.push_back({ b.p.x, b.p.y, b.p.z, -vn, b.kind, b.broke });
}

void LooseSim::tick(LooseBody &b, double dt, WalkGrid &grid) {
	b.v.z -= 9.8 * dt;
	b.w = b.w * std::exp(-0.6 * dt);
	const V3 was = b.p;
	b.p = b.p + b.v * dt;
	const V3 &w = b.w;
	const double *q = b.q, k = dt / 2;
	double d[4] = { q[0] - k * (w.x * q[1] + w.y * q[2] + w.z * q[3]), q[1] + k * (w.x * q[0] + w.y * q[3] - w.z * q[2]), q[2] + k * (w.y * q[0] + w.z * q[1] - w.x * q[3]), q[3] + k * (w.z * q[0] + w.x * q[2] - w.y * q[1]) };
	const double len = std::sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2] + d[3] * d[3]);
	for (int i = 0; i < 4; i++) b.q[i] = d[i] / len;
	// Walls stop its centre. What stood against one may leave.
	auto wall = [&](double x, double y) { return grid.wall_at(x, y, std::max(b.floor, b.p.z - 0.5)); };
	b.pin = std::max(0.0, b.pin - dt);
	if (wall(b.p.x, b.p.y) && !wall(was.x, was.y)) {
		if (!wall(b.p.x, was.y)) { b.p.y = was.y; b.v.y *= -0.3; }
		else if (!wall(was.x, b.p.y)) { b.p.x = was.x; b.v.x *= -0.3; }
		else { b.p.x = was.x; b.p.y = was.y; b.v.x *= -0.3; b.v.y *= -0.3; }
		b.pin = 0.12;
	}
	const double g0 = grid.height(b.p.x, b.p.y, b.p.z, 0.6);
	if (!std::isnan(g0)) b.floor = g0;
	V3 a[3];
	b.axes(a);
	double deep = 0;
	bool touch = b.on;
	b.on = false;
	const double hard = b.v.z;
	for (const V3 &p : b.pts) {
		const V3 r = a[0] * p.x + a[1] * p.y + a[2] * p.z;
		double g = grid.height(b.p.x + r.x, b.p.y + r.y, b.p.z, 0.6);
		if (std::isnan(g) || std::fabs(g - b.floor) > 1) g = b.floor;
		const double pen = g - (b.p.z + r.z);
		if (pen < -0.005) continue;
		touch = true;
		deep = std::max(deep, pen);
		const V3 u = b.v + b.w.cross(r), n{ 0, 0, 1 };
		if (u.z >= 0) continue;
		const double j = impulse(b, r, n, u.z, hard < -1.5 ? BOUNCE : 0);
		V3 t{ u.x, u.y, 0 };
		const double tl = t.len();
		V3 J = n * j;
		if (tl > 1e-4) { t = t * (1 / tl); J = J - t * std::min(MU * j, impulse(b, r, t, -tl, 0)); }
		b.kick(J, r);
	}
	b.p.z += std::max(0.0, deep - 0.004) * 0.4;
	if (touch && hard < -3) hits.push_back({ b.p.x, b.p.y, b.p.z, -hard * 0.6, b.kind, false });
	if (touch && b.v.len() < 0.3 && b.w.len() < 2) b.w = b.w * std::exp(-5 * dt);       // settles instead of rattling
	if (touch && b.v.len() < 0.3 && b.w.len() < 0.9) { if ((b.still += dt) > 0.35) { b.rest = true; b.v = b.w = {}; } } else b.still = std::max(0.0, b.still - dt);
}

void LooseSim::step(double dt, WalkGrid &grid, std::vector<Pusher> &cars) {
	for (LooseBody &b : bodies) { b.age += dt; if (b.rest) b.still = 0; for (Pusher &c : cars) push(c, b); }
	const int n = std::min(6, std::max(1, int(std::ceil(dt / 0.009))));
	for (int i = 0; i < n; i++) {
		for (LooseBody &b : bodies) if (!b.rest) tick(b, std::min(dt / n, 0.015), grid);
		for (size_t j = 1; j < bodies.size(); j++) if (bodies[j].stacks) for (size_t k = 0; k < j; k++) if (bodies[k].stacks && !(bodies[j].rest && bodies[k].rest)) meet(bodies[j], bodies[k]);
	}
	for (Ragdoll *r : people) for (LooseBody &b : bodies) trip(b, *r);
	people.clear();
}
// Two boxes: along the one direction in which they overlap least, at the corners that are furthest in.
void LooseSim::meet(LooseBody &a, LooseBody &b) {
	const V3 d = a.p - b.p;
	if (d.len() > a.half.len() + b.half.len()) return;
	// What moves wakes its neighbours: they may have stood on it.
	for (int i = 0; i < 2; i++) { LooseBody &q = i ? a : b, &o = i ? b : a; if (o.rest && q.v.len() + 0.3 * q.w.len() > 0.35) { o.rest = false; o.still = 0; } }
	V3 ax[2][3], n;
	a.axes(ax[0]); b.axes(ax[1]);
	const double ha[3] = { a.half.x, a.half.y, a.half.z }, hb[3] = { b.half.x, b.half.y, b.half.z };
	double over = INFINITY;
	for (int i = 0; i < 6; i++) {
		const V3 &u = ax[i / 3][i % 3];
		double e = -std::fabs(d.dot(u));
		for (int k = 0; k < 3; k++) e += ha[k] * std::fabs(ax[0][k].dot(u)) + hb[k] * std::fabs(ax[1][k].dot(u));
		if (e < -0.004) return;
		if (e < over - 0.002) { over = e; n = u * (d.dot(u) < 0 ? -1 : 1); }
	}
	if (n.z > 0.7) a.on = true;
	if (n.z < -0.7) b.on = true;
	V3 at[16];
	double in[16], most = -INFINITY;
	int count = 0;
	for (int i = 0; i < 2; i++) {
		const LooseBody &q = i ? b : a, &o = i ? a : b;
		const double *h = i ? ha : hb;
		for (const V3 &c : q.pts) {
			const V3 w = q.p + ax[i][0] * c.x + ax[i][1] * c.y + ax[i][2] * c.z, l = w - o.p;
			if (std::fabs(l.dot(ax[1 - i][0])) > h[0] + 0.01 || std::fabs(l.dot(ax[1 - i][1])) > h[1] + 0.01 || std::fabs(l.dot(ax[1 - i][2])) > h[2] + 0.01) continue;
			at[count] = w; in[count] = i ? w.dot(n) : -w.dot(n);
			// (a corner of a reaches in against n, one of b along it: made comparable by the face it goes through)
			double face = i ? -a.p.dot(n) : b.p.dot(n);
			for (int k = 0; k < 3; k++) face += (i ? ha[k] : hb[k]) * std::fabs(ax[1 - i][k].dot(n));
			in[count] += face; most = std::max(most, in[count]); count++;
		}
	}
	if (!count) {                                  // edge against edge
		at[0] = (a.p + b.p) * 0.5; in[0] = most = over; count = 1;
	}
	// All of them at once, by going round: one after the other would tip it over.
	double sum[16] = {};
	for (int t = 0; t < 6 * count; t++) {
		const int i = t % count;
		if (in[i] < most - 0.02) continue;
		const V3 ra = at[i] - a.p, rb = at[i] - b.p, u = a.v + a.w.cross(ra) - b.v - b.w.cross(rb);
		const double vn = u.dot(n);
		const double im = b.rest ? 0 : 1 / b.mass + n.dot(b.spin_of(rb.cross(n)).cross(rb)), ia = a.rest ? 0 : 1 / a.mass + n.dot(a.spin_of(ra.cross(n)).cross(ra));
		const double j = std::max(-sum[i], -vn * (t < count && vn < -1.5 ? 1.15 : 1) / (im + ia));
		if (std::fabs(j) < 1e-9) continue;
		sum[i] += j;
		const V3 slip = u - n * vn;
		const double sl = slip.len();
		const V3 J = n * j - (sl > 1e-4 ? slip * (std::min(MU * std::max(0.0, j), 0.4 * sl / (im + ia)) / sl) : V3{});
		if (!a.rest || j > 0.4 * a.mass) a.kick(J, ra);
		if (!b.rest || j > 0.4 * b.mass) b.kick(J * -1, rb);
		if (t < count && vn < -1.5) hits.push_back({ at[i].x, at[i].y, at[i].z, -vn, a.kind, false });
	}
	if (over > 0.004) {
		const V3 by = n * (std::min(0.05, over - 0.004) * 0.4);
		const double share = a.rest ? 0 : b.rest ? 1 : b.mass / (a.mass + b.mass);
		a.p = a.p + by * share; b.p = b.p - by * (1 - share);
	}
}
// A body falls against it, over it, onto it.
void LooseSim::trip(LooseBody &b, Ragdoll &r) {
	if (std::min(b.half.x, std::min(b.half.y, b.half.z)) < 0.06 || (r.centre() - b.p).len() > b.half.len() + 1.3) return;
	V3 ax[3];
	b.axes(ax);
	const double h[3] = { b.half.x, b.half.y, b.half.z };
	for (int i = 0; i < JOINTS; i++) {
		const V3 d = r.at[i] - b.p;
		const double R = r.girth(i), l[3] = { d.dot(ax[0]), d.dot(ax[1]), d.dot(ax[2]) };
		int k = -1;
		double pen = INFINITY;
		for (int m = 0; m < 3 && pen > 0; m++) { const double e = h[m] + R - std::fabs(l[m]); if (e < pen) { pen = e; k = m; } }
		if (pen <= 0) continue;
		const V3 n = ax[k] * (l[k] > 0 ? 1 : -1), at = d - n * R, u = r.speed(i) - b.v - b.w.cross(at);
		const double vn = u.dot(n), m = Ragdoll::kilos(i);
		// Legs that run into something do not carry any more.
		if (r.up && i >= KNEE_L && vn < -0.5 && b.mass > 6) r.up = false;
		const bool lies = b.rest && vn > -0.6;
		if (r.rest && b.rest) continue;
		const double turn = n.dot(b.spin_of(at.cross(n)).cross(at)), give = lies ? 0 : 1 / b.mass + turn, j = vn < 0 ? -vn / (1 / m + give) : 0;
		const V3 slip = u - n * vn;
		const double sl = slip.len();
		const V3 J = n * j - (sl > 1e-4 ? slip * (std::min(0.5 * j, sl * m * 0.5) / sl) : V3{});
		const double share = lies ? 1 : b.mass / (b.mass + 4 * m);
		r.bump(i, n * (std::min(pen, 0.10) * share), J * (1 / m));
		if (lies) continue;
		b.p = b.p - n * (std::min(pen, 0.05) * (1 - share));
		if (j > 0) b.kick(J * -1, at);
		if (vn < -2.5) hits.push_back({ b.p.x, b.p.y, b.p.z, -vn * 0.5, b.kind, false });
	}
}
void LooseSim::blast(double x, double y, double h, double r, double speed) {
	for (LooseBody &b : bodies) {
		const V3 d{ b.p.x - x, b.p.y - y, 0 };
		const double l = d.len();
		if (l > r || std::fabs(b.p.z - h) > 4) continue;
		const double s = speed * (1 - 0.7 * l / r) * std::min(1.0, 90 / b.mass);
		const V3 n = l > 0.05 ? d * (1 / l) : V3{ 1, 0, 0 };
		b.kick(V3{ n.x * s, n.y * s, s * 0.7 } * b.mass, { 0, 0, -0.3 * b.half.z });
		b.still = 0;
		if (b.burst > 0 && speed * (1 - 0.7 * l / r) > b.burst) b.broke = true;
	}
}

} // namespace osmcore
