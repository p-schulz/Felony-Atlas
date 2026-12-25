#include "ragdoll.h"

namespace osmcore {
namespace {
const double R = 0.09, TICK = 1.0 / 90, G = 9.81;
} // namespace

V3 bend(const V3 &a, V3 &b, double l1, double l2, const V3 &out) {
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
	if (p.ride == 6) {
		// In the water, the surface at 0. pace 0: upright, treading; 1: a crawl, flat on the water.
		const double go = std::min(1.0, pace), g = p.gait, roll = go * 0.3 * std::sin(g), bob = 0.025 * std::sin(time * 2.2 + (hsh & 63));
		const V3 along = V3{ go, 0, 1.05 - go }.unit(), front{ along.z, 0, -along.x }, top{ 0.15 * go, 0, -0.1 + 0.03 * go + bob }, mid = top - along * 0.5;
		s.key = 210; s.nod = -0.9 * go;
		s.at[HEAD] = top + along * 0.17 + V3{ 0.05, 0, 0.05 + 0.06 * go };
		for (int k = 0; k < 2; k++) {
			const double y = k ? -1 : 1, kick = std::sin(g * 2.4 + (k ? PI : 0)), arm = g + (k ? PI : 0);
			s.at[HIP_L + k] = mid + V3{ 0, y * hw, 0 }; s.at[SHOULDER_L + k] = top + V3{ 0, y * sw, y * roll * 0.2 };
			V3 foot = mid - along * 0.8 + front * ((0.1 + 0.06 * go) * kick) + V3{ 0, y * (0.09 + 0.1 * (1 - go)), 0 };
			s.at[KNEE_L + k] = bend(s.at[HIP_L + k], foot, thigh, shin, front + V3{ 0, y * 0.2, 0 });
			const V3 crawl = s.at[SHOULDER_L + k] + V3{ 0.46 * std::cos(arm), y * 0.08, 0.2 * std::sin(arm) }, scull = s.at[SHOULDER_L + k] + V3{ 0.2 + 0.12 * std::sin(g + k), y * (0.3 + 0.1 * std::cos(g)), -0.12 };
			V3 hand = scull + (crawl - scull) * go;
			s.at[ELBOW_L + k] = bend(s.at[SHOULDER_L + k], hand, upper, fore, { -0.3, y * 0.6, 0.5 * go });
			s.at[FOOT_L + k] = foot; s.at[HAND_L + k] = hand; s.sole[k] = front;
		}
		return s;
	}
	if (p.ride > 3) {
		// In a boat: at the wheel, or at the oars (gait 0 .. pi: pulling; the handles as in boat_model.gd).
		const bool row = p.ride == 5;
		const double hip = row ? 0.34 : 0.5, lean = row ? 0.1 + 0.2 * std::cos(p.gait) : -0.06, sx = lean, tall = hip + std::sqrt(0.25 - lean * lean) + breath;
		s.at[HEAD] = { sx * 1.25 + 0.05, 0, tall + 0.2 };
		for (int k = 0; k < 2; k++) {
			const double y = k ? -1 : 1;
			s.at[HIP_L + k] = { 0, y * hw, hip }; s.at[SHOULDER_L + k] = { sx, y * sw, tall };
			V3 foot = row ? V3{ 0.68, y * 0.13, 0.12 } : V3{ 0.52, y * 0.13, 0.08 };
			V3 hand = row ? V3{ 0.44 + 0.2 * std::cos(p.gait), y * 0.2, 0.62 - 0.07 * std::sin(p.gait) } : V3{ 0.42, y * 0.15, 0.86 };
			s.at[KNEE_L + k] = bend(s.at[HIP_L + k], foot, thigh, shin, { 0.2, y * 0.15, 1 });
			s.at[ELBOW_L + k] = bend(s.at[SHOULDER_L + k], hand, upper, fore, { -0.3, y * 0.7, -0.6 });
			s.at[FOOT_L + k] = foot; s.at[HAND_L + k] = hand; s.curl[k] = 0.95; s.twist[k] = 1.2;
		}
		return s;
	}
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
			s.at[FOOT_L + k] = foot; s.at[HAND_L + k] = hand; s.curl[k] = 0.95; s.twist[k] = 1.2;
		}
		return s;
	}
	const int habit = p.id < 0 ? 9 : int((hsh >> 10) % 8);        // what someone does while waiting
	auto wave = [&](double every, int salt) { return std::sin(time * 2 * PI / every + ((hsh >> salt) & 63)); };
	if (p.state == P_SIT) {
		// Hips on the seat (0.47 m), thighs forward, shins down. Some lean on their knees, some cross their legs.
		const bool bent = habit < 2, crossed = habit > 4;
		const double sx = bent ? 0.14 : -0.1, sz = bent ? 0.98 : 1.03;
		s.key = 1; s.look = 0.5 * std::pow(wave(9, 4), 3); s.nod = bent ? 0.35 : habit == 3 ? 0.45 : 0.05;
		s.at[HEAD] = { sx + (bent ? 0.13 : 0.06), 0, sz + 0.18 + breath };
		for (int k = 0; k < 2; k++) {
			const double y = k ? -1 : 1;
			s.at[SHOULDER_L + k] = { sx, y * sw, sz + breath }; s.at[HIP_L + k] = { -0.08, y * hw, 0.54 };
			s.at[KNEE_L + k] = { 0.34, y * (bent ? 0.17 : 0.12), 0.53 }; s.at[FOOT_L + k] = { 0.36 + 0.06 * k, y * (bent ? 0.16 : 0.11), 0.08 };
			if (crossed && k) { s.at[KNEE_R] = { 0.35, -0.02, 0.62 }; s.at[FOOT_R] = { 0.55, 0.1, 0.27 + 0.015 * wave(1.6, 8) }; s.sole[1] = { -0.45, 0, 0.89 }; }
			s.at[HAND_L + k] = bent ? V3{ 0.42, y * 0.05, 0.62 } : V3{ 0.2, y * 0.08, crossed ? 0.7 : 0.64 };
			s.at[ELBOW_L + k] = bend(s.at[SHOULDER_L + k], s.at[HAND_L + k], upper, fore, { -0.6, y * 0.6, -0.3 });
		}
		return s;
	}
	if (p.state == P_KNEEL) {
		// Kneeling over someone; pace: pressing on their chest.
		const double push = p.pace * 0.035 * std::sin(p.gait);
		s.key = 200; s.nod = 0.55; s.look = p.pace ? 0 : 0.35 * std::sin(time * 0.8);
		const V3 top{ 0.3, 0, 0.92 + push };
		s.at[HEAD] = top + V3{ 0.12, 0, 0.17 };
		for (int k = 0; k < 2; k++) {
			const double y = k ? -1 : 1;
			s.at[HIP_L + k] = { -0.06, y * hw, 0.46 + push * 0.4 }; s.at[SHOULDER_L + k] = top + V3{ 0, y * sw, 0 };
			s.at[KNEE_L + k] = { 0.14, y * 0.15, 0.08 }; s.at[FOOT_L + k] = { -0.28, y * 0.13, 0.1 }; s.sole[k] = V3{ 1, 0, 0.15 }.unit();
			s.at[HAND_L + k] = p.pace ? V3{ 0.52, y * 0.03, 0.36 + push } : V3{ 0.5 + 0.03 * std::sin(time * 2.1 + k), y * 0.16, 0.34 + 0.03 * std::sin(time * 1.7 + 2 * k) };
			s.at[ELBOW_L + k] = bend(s.at[SHOULDER_L + k], s.at[HAND_L + k], upper, fore, { -0.4, y * 1.0, 0 });
		}
		return s;
	}
	if (p.air) {
		// In the air: knees drawn up, arms out for balance.
		s.key = 2; s.nod = 0.15;
		const V3 mid{ 0, 0, 0.95 }, top{ 0.09, 0, 1.44 };
		s.at[HEAD] = top + V3{ 0.05, 0, 0.2 };
		for (int k = 0; k < 2; k++) {
			const double y = k ? -1 : 1;
			s.at[HIP_L + k] = mid + V3{ 0, y * hw, 0 }; s.at[SHOULDER_L + k] = top + V3{ 0, y * sw, 0 };
			s.at[FOOT_L + k] = { k ? -0.32 : 0.1, y * 0.12, k ? 0.42 : 0.3 }; s.sole[k] = V3{ k ? 0.7 : 0.1, 0, 0.8 }.unit();
			s.at[KNEE_L + k] = bend(s.at[HIP_L + k], s.at[FOOT_L + k], thigh, shin, { 1, y * 0.1, 0 });
			s.at[HAND_L + k] = top + V3{ k ? 0.22 : 0.02, y * 0.52, -0.1 };
			s.at[ELBOW_L + k] = bend(s.at[SHOULDER_L + k], s.at[HAND_L + k], upper, fore, { -0.4, y * 0.2, -0.8 });
		}
		return s;
	}
	const double go = walking ? 1 : 0, ph = p.gait;
	// Everyone has a way to walk: how far the arms swing, how much spring is in it, how upright.
	const uint32_t own = (hsh ^ (hsh >> 13)) * 0x5bd1e995u;
	const bool she = woman(p), plain = p.id < 0;
	const double vigour = plain ? 1 : 0.65 + 0.6 * ((own >> 8) & 31) / 31.0, spring = plain ? 1 : 0.7 + 0.7 * ((own >> 14) & 31) / 31.0, stoop = plain ? 0 : std::max(0.0, ((own >> 20) & 31) / 31.0 - 0.55);
	// The legs go where the body goes, which need not be where it looks: ahead, sideways, backwards.
	const double cc = std::cos(p.course), cs = std::sin(p.course), aside = go * std::fabs(cs), reach = (0.355 + 0.075 * pace) * (1 - 0.35 * aside);
	const double lean = go * (0.02 + 0.2 * pace) + 0.12 * stoop, stance = 0.60 - 0.24 * pace;
	// Walking, the hip is highest when the legs pass each other. A runner sinks into the step and is in the air between two.
	const double walk_hip = 0.888 + 0.017 * spring * std::cos(2 * ph), run_hip = 0.875 - 0.034 * std::cos(2 * (ph - PI / 2 - PI * stance));
	const double hip = go ? walk_hip + (run_hip - walk_hip) * pace : 0.922;
	// Waiting: the weight on one leg, then on the other; shoulders the other way round.
	auto pulse = [&](double every, int salt) { const double k = std::max(0.0, std::min(1.0, (wave(every, salt) - 0.72) / 0.2)); return k * k * (3 - 2 * k); };      // now and then, for a while
	const double rest = go ? 0 : std::tanh(3 * wave(11, 3)), sway = -go * (0.018 + 0.010 * she) * std::cos(ph) * (1 - 0.5 * pace) + rest * 0.035;
	const double tilt_hip = go * (0.010 + 0.010 * she + 0.008 * pace) * std::cos(ph) - rest * 0.018;         // the hip over the leg that carries is the higher one
	const double hit = p.strike > 0 ? std::sin(PI * std::min(1.0, p.strike)) : 0, swing_ = p.move == 3 ? p.strike : 0;
	const V3 mid{ hit * (p.move && p.move < 3 ? 0.05 : 0), sway, hip - std::fabs(rest) * 0.008 - hit * 0.03 }, top{ mid.x + std::sin(lean) * 0.5 * cc + hit * (p.move == 5 ? -0.025 : 0.06), sway * 0.4 + std::sin(lean) * 0.5 * cs, mid.z + std::cos(lean) * 0.5 + breath };
	s.at[HEAD] = top + V3{ 0.03 + std::sin(lean) * 0.12 * cc + 0.05 * stoop, -rest * 0.012 + std::sin(lean) * 0.08 * cs, 0.205 - 0.03 * stoop };
	s.key = 3 + int(go) + 2 * p.aim + (umbrella ? 100 : 0);
	if (!go && !p.aim) s.look = 0.75 * std::pow(wave(7.3, 5), 3) + 0.25 * std::pow(wave(3.1, 9), 5);
	else if (go && !p.aim && p.id >= 0) s.look = 0.3 * std::pow(wave(12, 7), 5);
	s.nod = 0.12 * pace * go + 0.35 * stoop;
	double twist = go * (0.11 * vigour + 0.2 * pace) * std::sin(ph) * (1 - 0.6 * aside);         // shoulders turn against the hips
	if (p.strike > 0) twist += p.move == 1 ? 0.6 * hit : p.move == 2 ? -0.6 * hit : p.move == 3 ? -0.7 + 1.5 * std::min(1.0, swing_ * 1.3) : p.move == 4 ? -0.5 + 1.1 * p.strike : 0;
	const double hc = std::cos(-twist * 0.6), hs = std::sin(-twist * 0.6), tc = std::cos(twist), ts = std::sin(twist);
	const bool idle = !walking && !p.aim && !umbrella && !p.move, crossed_arms = idle && habit == 2, akimbo = idle && habit == 3, phone = !walking && !p.aim && p.id >= 0 && habit < 2;
	const double watch = idle && habit == 5 ? pulse(9, 6) : 0, scratch = idle && (habit == 6 || plain) ? pulse(plain ? 23 : 13, 7) : 0;
	if (phone) { s.nod = 0.42; s.look *= 0.2; }
	if (watch > 0) { s.nod += 0.4 * watch; s.look = s.look * (1 - watch) + 0.25 * watch; }
	for (int k = 0; k < 2; k++) {
		const double y = k ? -1 : 1, f = ph + (k ? PI : 0);
		s.at[HIP_L + k] = mid + V3{ -hs * y * hw, hc * y * hw, -y * tilt_hip };
		s.at[SHOULDER_L + k] = top + V3{ -ts * y * sw, tc * y * sw, y * tilt_hip * 0.8 };
		V3 foot{ -0.02, y * (0.1 - (she ? 0.050 : 0.035) * go * (0.55 + 0.45 * pace) * (1 - aside)), 0.075 };
		if (walking) {
			// The foot lands on the heel, stays where it is while the body passes over it, rolls over the
			// ball, and is carried forward again. tilt: heel up.
			double u = (f - PI / 2) / (2 * PI), along, lift = 0, tilt, toes = 0;
			u -= std::floor(u);
			const double land = -(0.30 - 0.22 * pace) * (cc < 0 ? 0.2 : 1), leave = 0.80 + 0.25 * pace;
			auto ease = [](double q) { q = std::max(0.0, std::min(1.0, q)); return q * q * (3 - 2 * q); };
			if (u < stance) {
				const double q = u / stance;
				along = reach * (1 - 2 * q);
				tilt = land * (1 - ease(q / 0.2)) + leave * std::pow(std::max(0.0, (q - 0.5) / 0.5), 1.7);
				toes = std::max(0.0, tilt);
			} else {
				const double q = (u - stance) / (1 - stance);
				along = reach * (2 * ease(q) - 1); lift = std::sin(PI * std::pow(q, 0.85)) * (0.035 * spring + 0.13 * pace) + pace * 0.25 * std::sin(PI * std::min(1.0, q * 1.5)) * (q < 0.67);
				tilt = leave + (land - leave) * ease(q * 1.15) + 0.3 * pace * std::sin(PI * q);
				toes = std::max(0.0, tilt) * (1 - ease(q * 3));
			}
			tilt *= cc < 0 ? 0.6 : 1 - 0.5 * aside;
			const double st = std::sin(tilt), ct = std::cos(tilt);
			// Turned about the ball of the foot or about the heel.
			V3 roll = tilt > 0 ? V3{ 0.10 * (1 - ct) + 0.055 * st, 0, 0.10 * st - 0.055 * (1 - ct) } : V3{ -0.05 * (1 - ct), 0, -0.05 * st };
			foot.x += along * cc + roll.x; foot.y += along * cs; foot.z += lift + roll.z;
			s.sole[k] = { st, 0, ct }; s.toe[k] = toes * 0.95;
		} else {
			const bool free = rest * y < 0;                          // the leg without weight stands out, its knee bent
			foot.x += ((hsh >> (6 + k)) & 1 ? 0.05 : -0.02) + (free ? 0.05 * std::fabs(rest) : 0); foot.y += y * (free ? 0.03 * std::fabs(rest) : 0) + sway * 0.3;
			if (p.move || (p.aim && p.aim != 4 && p.aim != 5 && p.aim != 9)) { foot.x = k ? -0.16 : 0.14; foot.y = y * 0.13; }      // stands firm
		}
		s.at[KNEE_L + k] = bend(s.at[HIP_L + k], foot, thigh, shin, { 1, y * 0.08 + cs * 0.4, 0 });
		s.at[FOOT_L + k] = foot;
		const V3 sh = s.at[SHOULDER_L + k];
		// Arms swing against the legs, the forearm a little behind.
		const double sw1 = std::sin(f), sw2 = std::sin(f - 0.45), amp = go * (0.36 * vigour + (0.72 - 0.36 * vigour) * pace) * (1 - 0.5 * aside) * (cc < 0 ? -0.7 : 1);
		const double a = -sw1 * amp + 0.02 - 0.12 * pace * go, e = 0.20 + 1.35 * pace * go + go * (0.30 + 0.15 * pace) * std::max(0.0, -sw2), out = 0.055 + 0.05 * aside + 0.02 * pace + (she ? 0 : 0.012);
		V3 el = sh + V3{ std::sin(a) * upper, y * out, -std::cos(a) * upper };
		V3 hand = el + V3{ std::sin(a + e) * fore, -y * 0.02 * (1 + 3 * pace), -std::cos(a + e) * fore };
		s.curl[k] = 0.35 + 0.45 * pace * go;
		auto hold = [&](V3 at, V3 way) { hand = at; el = bend(sh, hand, upper, fore, way); };
		auto toward = [&](double w, V3 at, V3 way) { if (w <= 0) return; hand = hand + (at - hand) * w; el = bend(sh, hand, upper, fore, way * w + (el - sh) * (1 - w)); };
		if (crossed_arms) hold(top + V3{ k ? 0.19 : 0.16, y * -0.09, k ? -0.2 : -0.25 }, { 0.3, y * 1.0, -0.8 });
		if (akimbo) { hold(mid + V3{ 0.03, y * 0.17, 0.09 }, { -0.4, y * 1.0, 0 }); s.twist[k] = 0.9; }
		if (idle && habit == 4) { hold(mid + V3{ 0.075, y * 0.165, -0.03 }, { -1, y * 0.6, 0 }); s.curl[k] = 0.6; }                // hands in the pockets
		if (idle && habit == 7) { hold(mid + V3{ -0.15, y * 0.02, 0.05 }, { -0.5, y * 1.0, 0 }); s.twist[k] = -1.2; }             // behind the back
		if (!k) { toward(watch, top + V3{ 0.27, 0.05, -0.13 }, { 0.1, 1.0, -0.6 }); if (watch > 0) s.twist[0] = 1.2 * watch; }
		else toward(scratch, top + V3{ 0.05, -0.12, 0.27 + 0.012 * std::sin(time * 14) }, { 0.3, -1.0, 0.1 });
		// Some wait with a phone in the hand.
		if (phone && k) { hold(top + V3{ 0.25, -0.06, -0.14 + 0.004 * wave(0.9, 2) }, { -0.2, -0.5, -1 }); s.curl[1] = 0.65; }
		if (umbrella && k) { hold(top + V3{ 0.2, -0.1, -0.05 }, { -0.2, -0.5, -1 }); s.curl[1] = 1; }
		if (p.aim == 1 && k) hold(top + V3{ 0.53, -0.1, 0.0 }, { 0, -0.5, -1 });
		if (p.aim == 3) { hold(mid + V3{ 0.12, y * 0.27, -0.13 }, { -1, y * 0.2, 0 }); s.curl[k] = 1; }
		if (p.aim == 4 && k) { hold(top + V3{ 0.09, -0.13, 0.17 }, { 0.2, -1.0, -0.4 }); s.curl[1] = 0.8; }
		if (p.aim == 5) { hold(top + V3{ 0.33, y * 0.06, 0.1 }, { 0, y * 0.5, -1 }); s.curl[k] = 0.7; }
		if (p.aim == 6) { hold(top + V3{ 0.1, y * 0.32, 0.36 + 0.01 * std::sin(time * 13 + k) }, { 0, y * 1.0, 0.1 }); s.curl[k] = 0; s.twist[k] = 1.4; }
		if (p.aim == 7 && k) { hold(top + V3{ 0.06, -0.3 + 0.12 * std::sin(time * 7), 0.44 }, { 0, -1.0, 0 }); s.curl[1] = 0; s.twist[1] = 1.4; }
		if (p.aim == 8) hold(top + V3{ 0.12 + 0.2 * std::sin(time * 17 + 2.1 * k), y * (0.3 + 0.12 * std::sin(time * 13 + k)), 0.3 + 0.16 * std::cos(time * 19 + 1.7 * k) }, { -0.2, y * 1.0, 0.1 });
		if (p.aim == 2) hold(k ? top + V3{ 0.2, -0.13, -0.1 } : top + V3{ 0.42, -0.03, -0.06 }, { 0, y * 0.6, -1 });
		if (p.aim == 9 && k) { hold(top + V3{ 0.17, -0.20 + 0.01 * sw1 * go, -0.14 + 0.008 * go * std::cos(2 * ph) }, { -0.6, -0.7, -1 }); s.tool = V3{ -0.62, -0.10, 0.78 }.unit(); }
		if ((p.aim == 1 && k) || p.aim == 2 || (p.aim == 9 && k)) s.curl[k] = 1;
		// Recoil goes up the arms.
		if (p.move == 5 && (p.aim == 2 || k)) hold(hand + V3{ -0.05 * hit, 0, 0.035 * hit }, { 0, y * 0.6, -1 });
		if (p.move == 1 || p.move == 2) {
			// The fist goes out from the chin and comes back; the other one stays up.
			const bool hits = (p.move == 1) == (k == 1);
			const double go_ = hits ? std::pow(hit, 0.7) : 0;
			hold(top + V3{ 0.24 + 0.30 * go_, y * (0.13 - 0.09 * go_), -0.02 + 0.03 * go_ }, { 0, y * 0.7, -1 }); s.curl[k] = 1.1; s.twist[k] = 1.3 * go_;
		}
		if (p.move == 3) {
			// Both hands, from behind the right shoulder all the way round.
			const double w = std::max(0.0, std::min(1.0, swing_ * 1.25)), q = w * w * (3 - 2 * w), at = -1.7 + 2.9 * q;
			hold(top + V3{ 0.12 + 0.28 * std::cos(at * 0.8), 0.24 * std::sin(at) + (k ? -0.015 : 0.025), -0.10 - 0.08 * std::sin(PI * q) + (k ? 0.03 : -0.05) }, { -0.1, y * 0.9, -0.7 });
			s.tool = V3{ std::cos(at + 0.35), std::sin(at + 0.35), 0.75 * (1 - q) * (1 - q) + 0.05 }.unit(); s.curl[k] = 1.1;
		}
		if (p.move == 4 && k) {
			const double q = p.strike; const V3 from{ -0.10, -0.30, 0.22 }, over{ 0.20, -0.18, 0.38 }, to{ 0.44, -0.02, -0.02 };
			hold(top + (q < 0.5 ? from + (over - from) * (q * 2) : over + (to - over) * (q * 2 - 1)), { -0.3, -1, 0 }); s.curl[1] = q < 0.5 ? 1 : 0.1;
		}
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
