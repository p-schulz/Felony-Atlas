#include "ragdoll.h"

namespace osmcore {
namespace {
const double R = 0.09, TICK = 1.0 / 90, G = 9.81;
} // namespace

// Two bones from a to b, the joint between them bent toward `out`.
static V3 bend(const V3 &a, V3 &b, double l1, double l2, const V3 &out) {
	V3 d = b - a;
	double l = d.len();
	const double most = (l1 + l2) * 0.999;
	if (l > most) { b = a + d * (most / l); d = b - a; l = most; }
	const V3 u = d.unit(), side = (out - u * out.dot(u)).unit();
	const double k = (l1 * l1 - l2 * l2 + l * l) / (2 * l), h = std::sqrt(std::max(0.0, l1 * l1 - k * k));
	return a + u * k + side * h;
}

Skeleton pose_of(const Person &p, double pace, double time, bool umbrella) {
	Skeleton s;
	const uint32_t hsh = uint32_t(p.id + 3) * 2654435761u;
	const bool walking = p.state == P_WALK || p.state == P_CROSS || p.state == P_TO_SEAT || p.state == P_FROM_SEAT;
	const double breath = std::sin(time * 1.7 + (hsh & 63)) * 0.004;
	const double thigh = 0.43, shin = 0.43, upper = 0.29, fore = 0.26, hw = 0.092, sw = 0.19;
	s.sole[0] = s.sole[1] = { 0, 0, 1 };
	if (p.ride) {
		// Grips, saddles and pedals as in view/shapes.cpp. The ground is that under the wheels.
		const bool moto = p.ride == 1, bike = p.ride == 2;
		const double hip = moto ? 0.89 : bike ? 0.99 : 1.06, back = moto ? -0.28 : bike ? -0.19 : -0.1, bow = moto ? 0.26 : bike ? 0.3 : 0.12, tall = hip + std::sqrt(0.25 - bow * bow) + breath, sx = back + bow;
		s.at[HEAD] = { sx + (moto ? 0.12 : 0.08), 0, tall + 0.2 };
		for (int k = 0; k < 2; k++) {
			const double y = k ? -1 : 1, a = -p.gait * 0.75 + (k ? PI : 0);
			s.at[HIP_L + k] = { back, y * hw, hip }; s.at[SHOULDER_L + k] = { sx, y * sw, tall };
			V3 foot = moto ? V3{ -0.08, y * 0.21, 0.36 } : bike ? V3{ 0.02 + 0.17 * std::cos(a) - 0.04, y * 0.12, 0.39 + 0.17 * std::sin(a) } : V3{ k ? -0.2 : 0.1, y * 0.045, 0.265 };
			V3 hand = moto ? V3{ 0.34, y * 0.32, 1.08 } : bike ? V3{ 0.32, y * 0.24, 1.04 } : V3{ 0.25, y * 0.2, 1.13 };
			s.at[KNEE_L + k] = bend(s.at[HIP_L + k], foot, thigh, shin, { 1, y * (moto ? 0.35 : 0.08), 0.2 });
			s.at[ELBOW_L + k] = bend(s.at[SHOULDER_L + k], hand, upper, fore, { -0.3, y * 0.7, -0.6 });
			s.at[FOOT_L + k] = foot; s.at[HAND_L + k] = hand;
		}
		return s;
	}
	if (p.state == P_SIT) {
		// Hips on the seat (0.47 m), thighs forward, shins down, hands in the lap.
		s.at[HEAD] = { -0.02, 0, 1.2 + breath };
		for (int k = 0; k < 2; k++) {
			const double y = k ? -1 : 1;
			s.at[SHOULDER_L + k] = { -0.1, y * sw, 1.03 + breath }; s.at[HIP_L + k] = { -0.08, y * hw, 0.54 };
			s.at[KNEE_L + k] = { 0.34, y * 0.12, 0.53 }; s.at[FOOT_L + k] = { 0.36 + 0.06 * k, y * 0.11, 0.08 };
			s.at[HAND_L + k] = { 0.2, y * 0.08, 0.66 };
			s.at[ELBOW_L + k] = bend(s.at[SHOULDER_L + k], s.at[HAND_L + k], upper, fore, { -0.6, y * 0.6, -0.3 });
		}
		return s;
	}
	const double go = walking ? 1 : 0, ph = p.gait, lean = go * (0.03 + 0.2 * pace), reach = 0.36 + 0.14 * pace;
	// Highest when the legs pass each other; a runner sinks into the step.
	const double hip = 0.925 - go * (0.035 + 0.045 * pace) + go * (0.018 + 0.03 * pace) * std::cos(2 * ph), sway = go * 0.018 * std::cos(ph);
	const V3 mid{ 0, sway, hip }, top{ std::sin(lean) * 0.5, sway * 0.5, hip + std::cos(lean) * 0.5 + breath };
	s.at[HEAD] = top + V3{ 0.03 + std::sin(lean) * 0.12, 0, 0.205 };
	for (int k = 0; k < 2; k++) {
		const double y = k ? -1 : 1, f = ph + (k ? PI : 0), swing = std::sin(f), air = std::max(0.0, std::cos(f));
		// Shoulders turn against the hips.
		s.at[HIP_L + k] = mid + V3{ go * 0.03 * swing, y * hw, 0 };
		s.at[SHOULDER_L + k] = top + V3{ -go * (0.03 + 0.03 * pace) * swing, y * sw, 0 };
		V3 foot{ -0.02, y * (0.1 - 0.03 * go * pace), 0.075 };
		if (walking) {
			foot.x = swing * reach - 0.03; foot.z += air * (0.07 + 0.2 * pace) + pace * std::max(0.0, -swing) * 0.12;
			// The heel comes up behind, the toes in front.
			const double tilt = swing > 0 ? -0.35 * swing * (0.4 + air) : 0.8 * -swing * (0.35 + 0.65 * std::max(air, pace));
			s.sole[k] = { std::sin(tilt), 0, std::cos(tilt) };
			if (tilt > 0) foot.z += std::sin(tilt) * 0.07;
		} else foot.x += (hsh >> (6 + k)) & 1 ? 0.05 : -0.02;
		s.at[FOOT_L + k] = foot;
		s.at[KNEE_L + k] = bend(s.at[HIP_L + k], s.at[FOOT_L + k], thigh, shin, { 1, y * 0.08, 0 });
		s.at[FOOT_L + k] = foot;
		const V3 sh = s.at[SHOULDER_L + k];
		const double a = -swing * go * (0.42 + 0.35 * pace), e = 0.18 + 1.35 * pace * go + go * 0.25 * std::max(0.0, -swing);
		V3 el = sh + V3{ std::sin(a) * upper, y * 0.055, -std::cos(a) * upper }, hand = el + V3{ std::sin(a + e) * fore, -y * 0.02 * (1 + 2 * pace), -std::cos(a + e) * fore };
		auto hold = [&](V3 at, V3 out) { hand = at; el = bend(sh, hand, upper, fore, out); };
		// Some wait with a phone in the hand.
		if (!walking && !p.aim && k && p.id >= 0 && (hsh >> 10) % 5 < 2) hold(top + V3{ 0.24, -0.07, -0.13 }, { -0.2, -0.5, -1 });
		if (umbrella && k) hold(top + V3{ 0.2, -0.1, -0.05 }, { -0.2, -0.5, -1 });
		if (p.aim == 1 && k) hold(top + V3{ 0.53, -0.1, 0.0 }, { 0, -0.5, -1 });
		if (p.aim == 2) hold(k ? top + V3{ 0.2, -0.13, -0.1 } : top + V3{ 0.42, -0.03, -0.06 }, { 0, y * 0.6, -1 });
		s.at[ELBOW_L + k] = el; s.at[HAND_L + k] = hand;
	}
	return s;
}

Ragdoll::Ragdoll(const Person &p, double ox, double oy, V3 v, V3 push, double hit_h) : size(p.size) {
	const double c = std::cos(p.yaw), s = std::sin(p.yaw);
	const Skeleton k0 = pose_of(p, p.pace, 0);
	for (int i = 0; i < JOINTS; i++) { const V3 q = k0.at[i]; at[i] = V3{ p.x + ox + (q.x * c - q.y * s) * size, p.y + oy + (q.x * s + q.y * c) * size, p.h + q.z * size }; }
	// (lengths of limbs come from the pose, which keeps them)
	auto add = [&](int a, int b, int kind = 0, double len = 0) { sticks.push_back({ a, b, len > 0 ? len * size : (at[a] - at[b]).len(), kind }); };
	// The trunk is one stiff piece, the head sits on it, limbs have two parts.
	for (int a = SHOULDER_L; a <= HIP_R; a++) for (int b = a + 1; b <= HIP_R; b++) add(a, b);
	add(HEAD, SHOULDER_L); add(HEAD, SHOULDER_R); add(HEAD, HIP_L, 1, 0.55); add(HEAD, HIP_R, 1, 0.55);
	for (int k = 0; k < 2; k++) {
		add(SHOULDER_L + k, ELBOW_L + k); add(ELBOW_L + k, HAND_L + k); add(HIP_L + k, KNEE_L + k); add(KNEE_L + k, FOOT_L + k);
		add(SHOULDER_L + k, HAND_L + k, 1, 0.25); add(HIP_L + k, FOOT_L + k, 1, 0.4);
		add(KNEE_L + k, SHOULDER_L + k, 1, 0.5); add(ELBOW_L + k, HIP_L + 1 - k, 1, 0.3);
	}
	add(KNEE_L, KNEE_R, 1, 0.16); add(KNEE_L, KNEE_R, 2, 0.75); add(FOOT_L, FOOT_R, 1, 0.14);
	for (int i = 0; i < JOINTS; i++) {
		const double d = (at[i].z - p.h - hit_h) / 0.7, k = 0.35 + 0.65 * std::exp(-d * d);
		// No two falls alike; the same person falls the same way.
		const double n = ((uint32_t(p.id * 13 + i + 7) * 2654435761u) >> 20) / 4096.0 - 0.5;
		const V3 u = v + push * (k * (1 + 0.3 * n)) + V3{ -push.y, push.x, 0 } * (0.12 * n);
		old[i] = at[i] - u * TICK;
	}
}

void Ragdoll::shove(V3 v, double x, double y, double h, double r) {
	const V3 c = centre();
	const double d = (c - V3{ x, y, h }).len();
	if (d > r) return;
	for (int i = 0; i < JOINTS; i++) old[i] = old[i] - v * ((1 - d / r) * (0.7 + 0.05 * i) * TICK);
	rest = false; still = 0; age = 0;
}

bool Ragdoll::step(double dt, WalkGrid &grid, const std::vector<const Body *> &cars) {
	if (rest) {
		// Only something that drives over it moves it again.
		const V3 c = centre();
		for (const Body *b : cars) if (b->v > 0.5 && std::fabs(b->h - c.z) < 1.5 && jhypot(b->x - c.x, b->y - c.y) < b->L / 2 + 0.8) rest = false;
		if (rest) return false;
		still = 0; age = 0;
	}
	left = std::min(left + dt, 0.1);
	const V3 before = centre();
	double t = 0;
	while (left >= TICK) { tick(TICK, grid, cars); left -= TICK; t += TICK; }
	age += t;
	if (t > 0) still = (centre() - before).len() / t < 0.12 ? still + t : 0;
	if (still > 0.6 || age > 8) { rest = true; for (int i = 0; i < JOINTS; i++) old[i] = at[i]; }
	return !rest;
}

void Ragdoll::tick(double dt, WalkGrid &grid, const std::vector<const Body *> &cars) {
	double floor[JOINTS];
	for (int i = 0; i < JOINTS; i++) {
		V3 v = (at[i] - old[i]) * 0.998;
		const double l = v.len(), most = 30 * dt;
		if (l > most) v = v * (most / l);
		old[i] = at[i];
		at[i] = at[i] + v + V3{ 0, 0, -G * dt * dt };
		// Walls: stay on this side, and come back a little.
		if (grid.blocked(at[i].x, at[i].y, old[i].z - 0.05, 0.1, 0.1, 0.05)) { const V3 o = old[i]; at[i].x = o.x; at[i].y = o.y; old[i].x = o.x + v.x * 0.3; old[i].y = o.y + v.y * 0.3; }
		const double g = grid.height(at[i].x, at[i].y, std::max(old[i].z, at[i].z), 0.5);
		floor[i] = std::isnan(g) ? -INFINITY : g;
	}
	for (int k = 0; k < 6; k++) {
		for (const Stick &s : sticks) {
			const V3 d = at[s.b] - at[s.a];
			const double l = d.len();
			if (l < 1e-6 || (s.kind == 1 && l >= s.len) || (s.kind == 2 && l <= s.len)) continue;
			const V3 m = d * ((l - s.len) / l * 0.5);
			at[s.a] = at[s.a] + m; at[s.b] = at[s.b] - m;
		}
		for (int i = 0; i < JOINTS; i++) if (at[i].z < floor[i] + R) at[i].z = floor[i] + R;
	}
	for (int i = 0; i < JOINTS; i++) if (at[i].z <= floor[i] + R + 1e-4) {
		// Ground: rubs, hardly bounces.
		const V3 v = at[i] - old[i];
		const double l = jhypot(v.x, v.y), keep = l > 1e-9 ? std::max(0.0, l - 6.5 * dt * dt - l * 2.5 * dt) / l : 0;
		old[i].x = at[i].x - v.x * keep; old[i].y = at[i].y - v.y * keep; old[i].z = at[i].z + std::min(0.0, v.z) * 0.15;
	}
	// Vehicles: over the bonnet and the roof, or pushed aside with their speed.
	for (const Body *b : cars) {
		const double c = std::cos(b->yaw), s = std::sin(b->yaw), hx = b->L / 2 + R, hy = b->W / 2 + R;
		for (int i = 0; i < JOINTS; i++) {
			const double dx = at[i].x - b->x, dy = at[i].y - b->y, f = dx * c + dy * s, l = -dx * s + dy * c, z = at[i].z - b->h;
			if (std::fabs(f) >= hx || std::fabs(l) >= hy || z < -0.3) continue;
			const double nose = b->type == VType::Car ? 0.24 * b->L : 0.05, top = (f > b->L / 2 - nose ? 0.62 : 1) * b->H + R;
			if (z >= top) continue;
			const double px = hx - std::fabs(f), py = hy - std::fabs(l), pz = top - z;
			const V3 bv{ c * b->v * dt, s * b->v * dt, 0 };
			if (pz < 0.55 && pz < std::max(px, py) + 0.3) { at[i].z += pz; const V3 v = at[i] - old[i]; old[i].x = at[i].x - (v.x * 0.94 + bv.x * 0.06); old[i].y = at[i].y - (v.y * 0.94 + bv.y * 0.06); old[i].z = at[i].z - std::max(0.0, v.z) * 0.3; }
			else {
				const double kx = px < py ? (f > 0 ? px : -px) : 0, ky = px < py ? 0 : (l > 0 ? py : -py);
				at[i].x += kx * c - ky * s; at[i].y += kx * s + ky * c;
				old[i] = at[i] - (bv + V3{ 0, 0, b->v * 0.12 * dt });
			}
		}
	}
}

} // namespace osmcore
