#include "motions.h"

namespace osmcore {
// Where the hands are at something held with both, seen from between the shoulders.
static V3 at_gun(const Person &p, int right) { const V3 r{ 0.2 + p.rest_out, -0.13, -0.1 }; return right ? r : r + V3{ p.rest_ahead, 0.035, p.rest_up - 0.01 }; }
namespace {
const double TICK = 1.0 / 180;
const int TURNS = 4;
// Per cent of the body at each point (parts of the body after Dempster and Winter, each shared by its
// ends), and how thick it is there, m.
const double MASS[JOINTS] = { 8.1, 14.4, 14.4, 17, 17, 2.2, 2.2, 1.4, 1.4, 7.3, 7.3, 3.8, 3.8 };
const double THICK[JOINTS] = { 0.10, 0.11, 0.11, 0.12, 0.12, 0.05, 0.05, 0.04, 0.04, 0.065, 0.065, 0.07, 0.07 };
// How firmly the muscles hold each point, rad/s: legs carry, arms swing after.
const double FIRM[JOINTS] = { 16, 22, 22, 40, 40, 14, 14, 11, 11, 45, 45, 60, 60 };
const double ANKLE = 0.075, HALF_HIP = 0.092, HALF_SHOULDER = 0.19, LEG = 0.43;
inline double weigh(int i) { return Ragdoll::tune.weight ? MASS[i] : 7.7; }
inline double pull_down() { return 9.81 * Ragdoll::tune.gravity; }
// The joint limits and the points each of them moves.
enum { KNEE_TURN, HIP_BACK, HIP_OUT, HIP_IN, ELBOW_TURN, ARM_BACK, HAND_OUT, NECK, LIMITS };
struct Moved { int n; int p[2][6]; };
const Moved MOVED[LIMITS] = {
	{ 4, { { HIP_L, HIP_R, KNEE_L, FOOT_L }, { HIP_L, HIP_R, KNEE_R, FOOT_R } } },
	{ 5, { { HIP_L, HIP_R, SHOULDER_L, SHOULDER_R, KNEE_L }, { HIP_L, HIP_R, SHOULDER_L, SHOULDER_R, KNEE_R } } },
	{ 3, { { HIP_L, HIP_R, KNEE_L }, { HIP_L, HIP_R, KNEE_R } } },
	{ 3, { { HIP_L, HIP_R, KNEE_L }, { HIP_L, HIP_R, KNEE_R } } },
	{ 4, { { SHOULDER_L, SHOULDER_R, ELBOW_L, HAND_L }, { SHOULDER_L, SHOULDER_R, ELBOW_R, HAND_R } } },
	{ 5, { { SHOULDER_L, SHOULDER_R, HIP_L, HIP_R, ELBOW_L }, { SHOULDER_L, SHOULDER_R, HIP_L, HIP_R, ELBOW_R } } },
	{ 5, { { SHOULDER_L, SHOULDER_R, HIP_L, HIP_R, HAND_L }, { SHOULDER_L, SHOULDER_R, HIP_L, HIP_R, HAND_R } } },
	{ 5, { { SHOULDER_L, SHOULDER_R, HIP_L, HIP_R, HEAD }, {} } },
};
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

static Skeleton plain_pose(const Person &p, double pace, double time, bool umbrella) {
	Skeleton s;
	const uint32_t hsh = uint32_t(p.id + 3) * 2654435761u;
	const bool walking = !p.halt && (p.state == P_WALK || p.state == P_CROSS || p.state == P_TO_SEAT || p.state == P_FROM_SEAT);
	const double breath = std::sin(time * 1.7 + (hsh & 63)) * 0.004;
	// Someone who talks: syllables in phrases, with a pause for air.
	const double speech = std::max(0.0, std::sin(time * 11.3 + (hsh & 31)) * 0.5 + 0.28 + 0.35 * std::sin(time * 6.7 + (hsh & 15))) * (std::sin(time * 0.9 + (hsh & 7)) > -0.72 ? 1 : 0);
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
	if (p.act && std::abs(p.act) < 5) {
		// From standing beside a vehicle, looking where it looks, into its seat: the near leg first, the head down under
		// the roof, then the other leg. The scripts move the person sideways by `over` meanwhile.
		auto ease = [](double q) { q = std::max(0.0, std::min(1.0, q)); return q * q * (3 - 2 * q); };
		const int kind = std::abs(p.act);
		const double to = p.act > 0 ? 1 : -1, k = std::max(0.0, std::min(1.0, p.into)), e = ease(k), over = kind == 1 ? 1.0 : 0.6;
		s.key = 220 + p.act;
		if (kind > 1) {
			Person r;
			r.id = p.id; r.ride = kind - 1; r.gait = 0;
			const Skeleton on = pose_of(r, 0, time);
			Person q;
			q.id = -1; q.state = P_STAND;
			const Skeleton off = pose_of(q, 0, time);
			for (int i = 0; i < JOINTS; i++) s.at[i] = off.at[i] + (on.at[i] - off.at[i]) * e;
			const double arc = std::sin(PI * e);
			for (int i = 0; i < 2; i++) {
				const double y = i ? -1 : 1;
				V3 foot = s.at[FOOT_L + i];
				// The far foot stays where it stands, the near one swings over the saddle.
				if (y == to) foot = foot + V3{ -0.38 * arc, 0, (kind == 4 ? 0.25 : 0.72) * arc };
				else foot = foot + V3{ 0, -to * over * e * (1 - ease((k - 0.6) / 0.4)), 0 };
				s.at[KNEE_L + i] = bend(s.at[HIP_L + i], foot, thigh, shin, { 1, y * 0.35, 0.1 }); s.at[FOOT_L + i] = foot;
				s.at[ELBOW_L + i] = bend(s.at[SHOULDER_L + i], s.at[HAND_L + i], upper, fore, { -0.3, y * 0.7, -0.6 }); s.curl[i] = 0.95 * e; s.twist[i] = 1.2 * e;
			}
			return s;
		}
		const double fold = 0.95 * std::sin(PI * std::min(1.0, k * 1.08)) + 0.1 * (1 - e) - 0.32 * e, hip = 0.922 + (0.52 - 0.922) * ease(k * 1.15);
		const V3 mid{ -0.08 * e, to * 0.05 * std::sin(PI * e), hip }, top = mid + V3{ std::sin(fold) * 0.5, to * 0.16 * std::sin(PI * e), std::cos(fold) * 0.5 };
		s.nod = 0.5 * std::sin(PI * e);
		s.at[HEAD] = top + V3{ 0.04 + std::sin(fold) * 0.13, to * 0.05 * std::sin(PI * e), 0.2 - 0.06 * std::fabs(std::sin(fold)) - 0.03 * e };
		for (int i = 0; i < 2; i++) {
			const double y = i ? -1 : 1;
			const bool first = y == to;
			s.at[HIP_L + i] = mid + V3{ 0, y * hw, 0 }; s.at[SHOULDER_L + i] = top + V3{ 0, y * sw, 0 };
			const double step = first ? ease(k / 0.5) : ease((k - 0.5) / 0.5), lag = first ? e * (1 - step) : e * (1 - step);
			V3 foot{ -0.02 + 0.46 * step, y * 0.1 - to * over * lag, 0.075 + 0.03 * step + 0.26 * std::sin(PI * step) };
			s.at[KNEE_L + i] = bend(s.at[HIP_L + i], foot, thigh, shin, { 0.6, y * 0.12, 1 }); s.at[FOOT_L + i] = foot;
			const V3 grip = first ? top + V3{ 0.36, to * 0.02, -0.12 } : top + V3{ 0.32, -to * 0.26, -0.06 }, wheel{ 0.40, y * 0.15, 0.90 }, hang = s.at[SHOULDER_L + i] + V3{ 0.06, y * 0.05, -0.5 };
			V3 hand = k < 0.4 ? hang + (grip - hang) * ease(k / 0.25) : grip + (wheel - grip) * ease((k - 0.4) / 0.5);
			if (p.aim == 6) { hand = top + V3{ 0.24, y * 0.2, 0.18 + 0.01 * std::sin(time * 13 + i) }; s.twist[i] = 1.4; }
			s.at[ELBOW_L + i] = bend(s.at[SHOULDER_L + i], hand, upper, fore, p.aim == 6 ? V3{ 0.8, y * 0.1, -0.6 } : V3{ -0.3, y * 0.8, -0.6 }); s.at[HAND_L + i] = hand; s.curl[i] = p.aim == 6 ? 0 : 0.7;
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
	if (p.leap > 0 && !p.ride) {
		// Out of the way, head over heels: the body leads, one leg follows, the arms fly up.
		const double u = 1 - p.leap, hop = 0.26 * std::sin(PI * std::min(1.0, u * 1.35)), far = std::sin(PI * std::min(1.0, u * 1.1 + 0.05));
		const V3 way{ p.leap_x, p.leap_x || p.leap_y ? p.leap_y : 1, 0 }, mid{ way.x * 0.08 * far, way.y * 0.08 * far, 0.90 - 0.06 * far + hop }, top = mid + V3{ way.x * 0.24 * far, way.y * 0.24 * far, 0.5 - 0.05 * far };
		s.key = 230; s.nod = -0.1;
		s.at[HEAD] = top + V3{ 0.03 + way.x * 0.03, way.y * 0.03, 0.2 };
		for (int k = 0; k < 2; k++) {
			const double y = k ? -1 : 1, lead = way.y * y > 0 || (std::fabs(way.y) < 0.2 && k == 0) ? 1 : 0;
			s.at[HIP_L + k] = mid + V3{ 0, y * hw, 0 }; s.at[SHOULDER_L + k] = top + V3{ 0, y * sw, 0 };
			const double out = lead ? 0.42 : -0.38;
			V3 foot = V3{ way.x * out * far, y * 0.1 + way.y * out * far, 0.08 + hop + (lead ? 0.10 : 0.22) * far };
			s.at[KNEE_L + k] = bend(s.at[HIP_L + k], foot, thigh, shin, { 1, y * 0.2, 0 }); s.at[FOOT_L + k] = foot;
			s.at[HAND_L + k] = top + V3{ 0.16 + way.x * 0.1, y * (0.24 + 0.18 * far) + way.y * 0.1, -0.35 + 0.62 * far };
			s.at[ELBOW_L + k] = bend(s.at[SHOULDER_L + k], s.at[HAND_L + k], upper, fore, { -0.2, y * 1.0, -0.5 }); s.curl[k] = 0.1;
		}
		return s;
	}
	if (p.air && p.vault) {
		// A leap at a run: off one foot, the other knee first, legs apart at the top, down on the foot in front.
		const double q = std::min(1.0, std::fabs(p.vault)), far = std::sin(PI * std::min(1.0, q * 1.05)), side = p.vault > 0 ? 1 : -1;
		auto way = [&](const V3 (&w)[4]) {
			static const double AT[4] = { 0, 0.3, 0.65, 1 };
			const int i = q < AT[1] ? 0 : q < AT[2] ? 1 : 2;
			const double u = (q - AT[i]) / (AT[i + 1] - AT[i]);
			const V3 a = w[std::max(0, i - 1)], b = w[i], c = w[i + 1], d = w[std::min(3, i + 2)];
			return (b * 2 + (c - a) * u + (a * 2 - b * 5 + c * 4 - d) * (u * u) + (b * 3 - a - c * 3 + d) * (u * u * u)) * 0.5;
		};
		static const V3 LEAD[4] = { { 0.16, 0.09, 0.42 }, { 0.44, 0.10, 0.50 }, { 0.56, 0.09, 0.34 }, { 0.34, 0.08, 0.09 } }, REAR[4] = { { -0.44, 0.09, 0.13 }, { -0.62, 0.10, 0.42 }, { -0.60, 0.11, 0.52 }, { -0.36, 0.10, 0.44 } },
			AHEAD[4] = { { 0.24, 0.13, -0.20 }, { 0.42, 0.10, 0.02 }, { 0.38, 0.20, -0.04 }, { 0.26, 0.17, -0.22 } }, BEHIND[4] = { { -0.22, 0.28, -0.30 }, { -0.36, 0.34, -0.22 }, { -0.30, 0.42, -0.16 }, { -0.14, 0.32, -0.32 } };
		const double lean = 0.24 - 0.10 * far + 0.06 * q, twist = -side * (0.34 - 0.10 * q);
		s.key = 6; s.nod = -0.12; s.jaw = 0.2; s.brow = -0.2;
		const V3 mid{ 0, 0, 0.93 - 0.03 * q }, top = mid + V3{ std::sin(lean) * 0.5, 0, std::cos(lean) * 0.5 };
		s.at[HEAD] = top + V3{ 0.06, 0, 0.19 }; s.look = -twist * 0.8;
		for (int k = 0; k < 2; k++) {
			const double y = k ? -1 : 1;
			const bool leads = y == side;
			const V3 leg = way(leads ? LEAD : REAR), arm = way(leads ? BEHIND : AHEAD);
			s.at[HIP_L + k] = mid + V3{ (leads ? 0.03 : -0.03), y * hw, 0 }; s.at[SHOULDER_L + k] = top + V3{ -std::sin(twist) * y * sw, std::cos(twist) * y * sw, 0 };
			V3 foot{ leg.x, y * leg.y, leg.z };
			s.at[KNEE_L + k] = bend(s.at[HIP_L + k], foot, thigh, shin, { 1, y * 0.12, 0.2 }); s.at[FOOT_L + k] = foot;
			// The sole: heel first in front, toes stretched away behind.
			const double tilt = leads ? 0.35 - 0.65 * q : 1.0 + 0.45 * far;
			s.sole[k] = { std::sin(tilt), 0, std::cos(tilt) }; s.toe[k] = leads ? 0 : 0.5 * (1 - q);
			V3 hand = top + V3{ arm.x, y * arm.y, arm.z };
			s.at[ELBOW_L + k] = bend(s.at[SHOULDER_L + k], hand, upper, fore, { -0.6, y * 0.5, -0.8 }); s.at[HAND_L + k] = hand;
			s.curl[k] = 0.45; s.twist[k] = 0.3;
		}
		// A weapon stays in front.
		if (p.aim == 1 || p.aim == 2) {
			for (int k = p.aim == 1 ? 1 : 0; k < 2; k++) { V3 hand = p.aim == 1 ? top + V3{ 0.50, -0.10, 0 } : top + at_gun(p, k); s.at[ELBOW_L + k] = bend(s.at[SHOULDER_L + k], hand, upper, fore, { 0, k ? -0.6 : 0.6, -1 }); s.at[HAND_L + k] = hand; s.curl[k] = 1; s.trigger[k] = k; }
			s.key = 6 + 2 * p.aim;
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
	const double lean = go * (0.02 + 0.2 * pace) + 0.12 * stoop + (p.act == 5 ? 0.22 * p.into : p.act == 6 ? 0.75 - 1.0 * p.into : 0), stance = 0.60 - 0.24 * pace;
	// Walking, the hip is highest when the legs pass each other. A runner sinks into the step and is in the air between two.
	const double walk_hip = 0.888 + 0.017 * spring * std::cos(2 * ph), run_hip = 0.875 - 0.034 * std::cos(2 * (ph - PI / 2 - PI * stance));
	const double hip = go ? walk_hip + (run_hip - walk_hip) * pace : 0.922;
	// Waiting: the weight on one leg, then on the other; shoulders the other way round.
	auto pulse = [&](double every, int salt) { const double k = std::max(0.0, std::min(1.0, (wave(every, salt) - 0.72) / 0.2)); return k * k * (3 - 2 * k); };      // now and then, for a while
	const double rest = go ? 0 : std::tanh(3 * wave(11, 3)), sway = -go * (0.018 + 0.010 * she) * std::cos(ph) * (1 - 0.5 * pace) + rest * 0.035;
	const double tilt_hip = go * (0.010 + 0.010 * she + 0.008 * pace) * std::cos(ph) - rest * 0.018;         // the hip over the leg that carries is the higher one
	const double hit = p.strike > 0 ? std::sin(PI * std::min(1.0, p.strike)) : 0, swing_ = p.move == 3 ? p.strike : 0;
	const bool kicks = p.move == 7 && !walking;
	// The lowest layer: legs, back and arms out of the clips, each person with their own share of the two walks.
	const bool tape = walking && clipped(p.motion);
	Moment m;
	if (tape) {
		const double u = (ph - PI / 2) / (2 * PI), free = plain ? 0.75 : ((own >> 3) & 31) / 31.0;
		m = mix(moment(FORMAL, u), moment(STROLL, u), she ? 0.25 + 0.5 * free : 0.35 + 0.65 * free);
		if (pace > 0) m = mix(m, moment(JOG, u), pace);
	}
	V3 mid{ hit * (p.move && p.move < 3 ? 0.05 : p.move == 6 ? 0.07 : kicks ? 0.06 : 0), sway, hip - std::fabs(rest) * 0.008 - hit * 0.03 }, top{ mid.x + std::sin(lean) * 0.5 * cc + hit * (p.move == 5 ? -0.025 : p.move == 6 ? 0.13 : kicks ? -0.20 : 0.06), sway * 0.4 + std::sin(lean) * 0.5 * cs, mid.z + std::cos(lean) * 0.5 + breath };
	const double keen = p.aim && p.aim != 4 && p.aim != 5 ? 0.35 : 1;               // who aims keeps the shoulders still
	double chest = 0, pelvis = 0;
	const bool loose = !walking && clipped(p.motion) && !p.move && !p.act && !p.aim;
	if (loose) {
		// Waiting: the back and the arms breathe as in the clip, the weight goes from leg to leg as before.
		m = moment(IDLE, time * 0.26 + (hsh & 63) / 64.0);
		mid.z += (m.mid.z - 0.8925) * 0.7; top = top + V3{ (m.spine.x - 0.019) * 0.6, (m.spine.y - 0.010) * 0.6, (m.mid.z - 0.8925) * 0.7 };
	}
	if (tape) {
		mid = { m.mid.x + mid.x, m.mid.y * (she ? 1.25 : 0.9), m.mid.z - hit * 0.03 };
		const double fore_ = m.spine.x + 0.06 * stoop + hit * (p.move == 5 ? -0.025 : p.move == 6 ? 0.13 : 0.06);
		top = mid + V3{ fore_ * cc, m.spine.y + fore_ * cs, m.spine.z + breath };
		chest = std::atan2(-m.shoulder.x, m.shoulder.y) * (1 - 0.5 * pace) * (1 - 0.6 * aside) * keen; pelvis = std::atan2(-m.hip.x, m.hip.y) * (1 - 0.3 * pace) * (1 - 0.6 * aside);
	}
	s.at[HEAD] = top + V3{ 0.03 + std::sin(lean) * 0.12 * cc + 0.05 * stoop, -rest * 0.012 + std::sin(lean) * 0.08 * cs, 0.205 - 0.03 * stoop };
	if (tape) s.at[HEAD] = top + V3{ m.head.x * cc * (cc < 0 ? 0.4 : 1) + 0.05 * stoop, m.head.y * 0.6 + m.head.x * cs * 0.6, m.head.z - 0.03 * stoop };
	s.key = 3 + int(go) + 2 * p.aim + (umbrella ? 100 : 0) + 300 * p.act;
	if (!go && !p.aim) s.look = 0.75 * std::pow(wave(7.3, 5), 3) + 0.25 * std::pow(wave(3.1, 9), 5);
	else if (go && !p.aim && p.id >= 0) s.look = 0.3 * std::pow(wave(12, 7), 5);
	s.nod = 0.12 * pace * go + 0.35 * stoop;
	// The eyes stay ahead while the shoulders turn, and level while the back bobs.
	if (tape) { s.look -= chest; s.nod = m.nod + 0.06 + 0.12 * pace + 0.3 * stoop - 0.10 * pace; }
	double twist = tape ? chest : go * (0.11 * vigour + 0.2 * pace) * std::sin(ph) * (1 - 0.6 * aside);         // shoulders turn against the hips
	if (p.strike > 0) twist += p.move == 1 ? 0.6 * hit : p.move == 2 ? -0.6 * hit : p.move == 3 ? -0.7 + 1.5 * std::min(1.0, swing_ * 1.3) : p.move == 4 ? -0.5 + 1.1 * p.strike : kicks ? 0.35 * hit : 0;
	// Three for a picture: looks back over the shoulder while walking on, is dragged along and does not like it, passes by.
	if (p.aim == 2 && !p.move) twist -= 0.5;              // the shoulder with the stock back, the other one ahead
	if (p.aim == LOOKS_BACK) { twist = 0.70; s.look = 1.25; s.nod = 0.12; s.brow = 0.75; s.jaw = 0.10; s.smile = -0.9; }
	else if (p.aim == HOLDS_HAND) { twist = 0.05; s.look = -0.28; s.nod = -0.04; s.brow = -1; s.jaw = 0.6; s.smile = -0.9; }
	else if (p.aim == PASSES_BY) { twist = -0.10; s.look = 0.06; s.nod = 0.03; s.brow = 0.25; s.smile = 1.0; s.jaw = 0.12; }
	const double hip_turn = tape ? pelvis : -twist * 0.6, hc = std::cos(hip_turn), hs = std::sin(hip_turn), tc = std::cos(twist), ts = std::sin(twist);
	const int busy = p.aim || p.move || p.act || pace > 0.45 ? 0 : errand(p);
	if (busy && !umbrella) s.key += 1000 * busy;
	const bool idle = !walking && !p.aim && !umbrella && !p.move && !p.act && !busy, crossed_arms = idle && habit == 2, akimbo = idle && habit == 3, phone = !walking && !p.aim && p.id >= 0 && habit < 2 && !busy;
	const double drag = busy == 2 ? pulse(8, 6) : busy == 4 ? pulse(11, 6) : 0;
	// What the face says to it.
	if (p.aim == 11) { s.jaw = 0.75 * speech; s.brow = 0.55 * std::pow(wave(2.7, 6), 3); s.smile = 0.25 * wave(7, 8); }
	else if (p.aim == 4 || (busy == 1 && !umbrella)) s.jaw = wave(9, 5) > 0 ? 0.6 * speech : 0;
	else if (p.aim == 8) { s.jaw = 0.95; s.brow = 1; }
	else if (p.aim == 6) { s.jaw = 0.18; s.brow = 0.9; s.smile = -0.4; }
	else if (p.aim == 10) { s.jaw = 0.8 * speech; s.brow = -0.9; s.smile = -0.5; }
	else if (p.aim == 7 || p.aim == 12) s.jaw = 0.5 * speech;
	else if (p.aim == 1 || p.aim == 2) { s.brow = -0.55; s.nod += p.aim == 2 ? 0.10 : 0.05; }
	if (p.strike > 0) { s.brow = -0.8; s.jaw = 0.35 * hit; s.smile = -0.4; }
	else if (go && pace > 0.7) { s.jaw = 0.16 + 0.10 * std::sin(2 * ph); s.brow = -0.2; }
	if (p.aim == 11) { s.look = 0.18 * wave(5, 4); s.nod = 0.07 * wave(1.3, 6) * std::max(0.0, wave(4, 9)); }
	const double watch = idle && (habit == 5 || plain) ? pulse(plain ? 31 : 9, plain ? 12 : 6) : 0, scratch = idle && (habit == 6 || plain) ? pulse(plain ? 23 : 13, 7) : 0;
	if (phone) { s.nod = 0.42; s.look *= 0.2; }
	if (watch > 0) { s.nod += 0.4 * watch; s.look = s.look * (1 - watch) + 0.25 * watch; }
	for (int k = 0; k < 2; k++) {
		const double y = k ? -1 : 1, f = ph + (k ? PI : 0);
		s.at[HIP_L + k] = mid + V3{ -hs * y * hw, hc * y * hw, tape ? y * m.hip.z : -y * tilt_hip };
		s.at[SHOULDER_L + k] = top + V3{ -ts * y * sw, tc * y * sw, (tape ? y * m.shoulder.z : y * tilt_hip * 0.8) + breath * (go ? 0.6 : 1.3) };
		V3 foot{ -0.02, y * (0.1 - (she ? 0.050 : 0.035) * go * (0.55 + 0.45 * pace) * (1 - aside)), 0.075 };
		if (tape) {
			const V3 &a = m.foot[k], &up = m.sole[k];
			foot = { a.x * cc, a.y - y * (she ? 0.045 : 0.02) * (1 - aside) + a.x * cs, a.z };
			s.sole[k] = V3{ up.x * (cc < 0 ? 0.5 : 1 - 0.5 * aside), up.y, up.z }.unit(); s.toe[k] = m.toe[k];
		} else if (walking) {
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
			if (p.move || p.act || (p.aim && p.aim != 4 && p.aim != 5 && p.aim != 9 && p.aim != 11)) { foot.x = k ? -0.16 : 0.14; foot.y = y * 0.13; }      // stands firm
			if (kicks && k) {
				// The knee comes up, the sole goes out at the height of the belt, and back.
				static const double AT[5] = { 0, 0.28, 0.5, 0.75, 1 };
				static const V3 WAY[5] = { { -0.16, -0.13, 0.075 }, { 0.16, -0.10, 0.48 }, { 0.80, -0.03, 0.80 }, { 0.20, -0.10, 0.45 }, { -0.16, -0.13, 0.075 } };
				int j = 0;
				while (j < 3 && p.strike > AT[j + 1]) j++;
				const double q = std::max(0.0, std::min(1.0, (p.strike - AT[j]) / (AT[j + 1] - AT[j]))), e = j == 1 ? q * (2 - q) : q * q * (3 - 2 * q);
				foot = WAY[j] + (WAY[j + 1] - WAY[j]) * e;
				s.sole[1] = V3{ -1.3 * hit, 0, 1 - 0.6 * hit }.unit();
			} else if (kicks) { foot.x = 0.03; foot.y = 0.08; }
		}
		s.at[KNEE_L + k] = bend(s.at[HIP_L + k], foot, thigh, shin, tape ? V3{ 1, m.knee[k].y * 0.5 + y * 0.04 + cs * 0.4, 0 } : V3{ 1, y * 0.08 + cs * 0.4, 0 });
		s.at[FOOT_L + k] = foot;
		const V3 sh = s.at[SHOULDER_L + k];
		// Arms swing against the legs, the forearm a little behind.
		const double sw1 = std::sin(f), sw2 = std::sin(f - 0.45), amp = go * (0.36 * vigour + (0.72 - 0.36 * vigour) * pace) * (1 - 0.5 * aside) * (cc < 0 ? -0.7 : 1);
		const double a = -sw1 * amp + 0.02 - 0.12 * pace * go, e = 0.20 + 1.35 * pace * go + go * (0.30 + 0.15 * pace) * std::max(0.0, -sw2), out = 0.055 + 0.05 * aside + 0.02 * pace + (she ? 0 : 0.012);
		V3 el = sh + V3{ std::sin(a) * upper, y * out, -std::cos(a) * upper };
		V3 hand = el + V3{ std::sin(a + e) * fore, -y * 0.02 * (1 + 3 * pace), -std::cos(a + e) * fore };
		if (tape) {
			// Some swing their arms more than others. The clips keep them low.
			const double wide = 1 + (0.15 + 0.5 * (vigour - 0.65)) * (1 - pace), back = -0.03 * (1 - pace);
			const V3 u{ (m.upper[k].x + 0.03) * wide + back, m.upper[k].y * (she ? 0.7 : 0.85) * (1 - 0.55 * pace), m.upper[k].z }, f_{ (m.fore[k].x - 0.10 * (1 - pace)) * wide + 0.10 * (1 - pace), m.fore[k].y, m.fore[k].z };
			el = sh + u.unit() * upper; hand = el + f_.unit() * fore;
		} else if (loose) {
			el = sh + (m.upper[k] * 0.6 + (el - sh) * 0.4).unit() * upper; hand = el + (m.fore[k] * 0.6 + V3{ 0.05, 0, -0.255 } * 0.4).unit() * fore;
		}
		s.curl[k] = 0.24 + 0.10 * std::sin(sw1 + 0.8 * k) * go + (0.62 - 0.0) * pace * go + (go ? 0 : 0.05 * wave(6, 3 + 4 * k)); s.twist[k] = 0.22 - 0.12 * pace;
		auto hold = [&](V3 at, V3 way) { hand = at; el = bend(sh, hand, upper, fore, way); };
		auto toward = [&](double w, V3 at, V3 way) { if (w <= 0) return; hand = hand + (at - hand) * w; el = bend(sh, hand, upper, fore, way * w + (el - sh) * (1 - w)); };
		if (crossed_arms) hold(top + V3{ k ? 0.19 : 0.16, y * -0.09, k ? -0.2 : -0.25 }, { 0.3, y * 1.0, -0.8 });
		if (akimbo) { hold(mid + V3{ 0.03, y * 0.17, 0.09 }, { -0.4, y * 1.0, 0 }); s.twist[k] = 0.9; }
		if (idle && habit == 4) { hold(mid + V3{ 0.075, y * 0.165, -0.03 }, { -1, y * 0.6, 0 }); s.curl[k] = 0.6; }                // hands in the pockets
		if (idle && habit == 7) { hold(mid + V3{ -0.15, y * 0.02, 0.05 }, { -0.5, y * 1.0, 0 }); s.twist[k] = -1.2; }             // behind the back
		if (!k) { toward(watch, top + V3{ 0.27, 0.05, -0.13 }, { 0.1, 1.0, -0.6 }); if (watch > 0) s.twist[0] = 1.2 * watch; }
		else { toward(scratch, top + V3{ 0.02, -0.185, 0.285 + 0.012 * std::sin(time * 14) }, { 0.3, -1.0, 0.1 }); if (scratch > 0) s.curl[1] = 0.85 * scratch + s.curl[1] * (1 - scratch); }
		// Some wait with a phone in the hand.
		if (phone && k) { hold(top + V3{ 0.25, -0.06, -0.14 + 0.004 * wave(0.9, 2) }, { -0.2, -0.5, -1 }); s.curl[1] = 0.62; s.point[1] = 0.25; }
		// Busy: on the phone, a cigarette, bags, a cup. The umbrella wins.
		if (busy == 3 && !(umbrella && k) && (k == 0 || (hsh >> 5) % 2)) { const double w = -sw1 * amp * 0.3; hold(sh + V3{ 0.02 + std::sin(w) * 0.54, y * 0.065, -0.535 }, { -0.6, y * 0.5, 0 }); s.curl[k] = 1.05; s.twist[k] = 0.25; }
		if (busy == 1 && k && !umbrella) { hold(top + V3{ 0.115, -0.155, 0.085 }, { 0.5, -0.55, -1.0 }); s.curl[1] = 0.55; s.twist[1] = -0.5; }
		if (busy == 2 && k && !umbrella) { toward(drag, top + V3{ 0.15, -0.05, 0.13 }, { 0.2, -1.0, -0.5 }); s.curl[1] = 0.55; s.point[1] = 0.7; }
		if (busy == 4 && k && !umbrella) { hold(top + V3{ 0.27 - 0.12 * drag, -0.15 + 0.10 * drag, -0.21 + 0.30 * drag + 0.008 * go * std::cos(2 * ph) }, { -0.3, -0.7, -1 }); s.curl[1] = 0.75; }
		if (umbrella && k) { hold(top + V3{ 0.2, -0.1, -0.05 }, { -0.2, -0.5, -1 }); s.curl[1] = 1; }
		if (p.aim == 1) {
			// Both hands at it, the left one under the right one; on the run and in a car one has to do.
			const double both = pace < 0.5 && !umbrella ? 1 : 0;
			if (k) { hold(top + V3{ 0.53 - 0.06 * both, -0.10 + 0.06 * both, 0.03 * both }, { 0, -0.6, -1 }); s.trigger[1] = 1; }
			else if (both > 0) { hold(top + V3{ 0.455, 0.050, -0.012 }, { 0, 0.8, -1 }); s.curl[0] = 0.75; s.twist[0] = 0.35; }
		}
		if (p.aim == 3) { hold(mid + V3{ 0.12, y * 0.27, -0.13 }, { -1, y * 0.2, 0 }); s.curl[k] = 1; }
		if (p.aim == 4 && k) { hold(top + V3{ 0.115, -0.155, 0.085 }, { 0.5, -0.55, -1.0 }); s.curl[1] = 0.55; s.twist[1] = -0.5; }
		if (p.aim == 5) { hold(top + V3{ 0.33, y * 0.06, 0.1 }, { 0, y * 0.5, -1 }); s.curl[k] = 0.7; }
		if (p.aim == 6) { hold(top + V3{ 0.1, y * 0.32, 0.36 + 0.01 * std::sin(time * 13 + k) }, { 0, y * 1.0, 0.1 }); s.curl[k] = 0; s.twist[k] = 1.4; }
		if (p.aim == 7 && k) { hold(top + V3{ 0.06, -0.3 + 0.12 * std::sin(time * 7), 0.44 }, { 0, -1.0, 0 }); s.curl[1] = 0; s.twist[1] = 1.4; }
		if (p.aim == 8) hold(top + V3{ 0.12 + 0.2 * std::sin(time * 17 + 2.1 * k), y * (0.3 + 0.12 * std::sin(time * 13 + k)), 0.3 + 0.16 * std::cos(time * 19 + 1.7 * k) }, { -0.2, y * 1.0, 0.1 });
		if (p.aim == 10 && k) { const double q = std::sin(time * 12); hold(top + V3{ 0.24 + 0.05 * q, -0.20, 0.24 + 0.05 * q }, { 0.1, -1.0, -0.5 }); s.curl[1] = 1.2; s.twist[1] = 0.6; }
		if (p.aim == 11) { const double w = pulse(3.3 + 0.7 * k, 5 + 3 * k); toward(w, top + V3{ 0.29, y * 0.15, -0.20 + 0.045 * std::sin(time * 6.1 + 2 * k) }, { -0.3, y * 0.8, -0.8 }); s.curl[k] = 0.3 - 0.2 * w; s.twist[k] = 0.9 * w - 1.7 * w * (k ? 1 : 0.4) * (wave(8, 5) > 0 ? 1 : 0); if (k) { const double f_ = std::max(0.0, std::min(1.0, 4 * wave(6.1, 9) - 1.6)) * w; s.point[1] = f_; s.curl[1] += 0.7 * f_; } }
		if (p.aim == 12 && k) { hold(top + V3{ 0.52, -0.08, 0.03 + 0.01 * std::sin(time * 3) }, { 0, -0.6, -1 }); s.curl[1] = 0.95; s.point[1] = 1; }
		if (p.aim == 2) hold(top + at_gun(p, k), { 0, y * 0.6, -1 }), s.trigger[1] = 1;
		if (p.aim == 13 && k) { hold(top + V3{ 0.255, -0.045, 0.0 + 0.006 * std::sin(time * 5) }, { 0.1, -0.9, -0.7 }); s.curl[1] = 1; s.trigger[1] = 1; }
		if (p.aim == 9 && k) { hold(top + V3{ 0.17, -0.20 + 0.01 * sw1 * go, -0.14 + 0.008 * go * std::cos(2 * ph) }, { -0.6, -0.7, -1 }); s.tool = V3{ -0.62, -0.10, 0.78 }.unit(); }
		if (p.aim == 2 && !k) { s.curl[0] = 0.8; s.twist[0] = -0.9; }
		if ((p.aim == 1 && k) || (p.aim == 2 && k) || (p.aim == 9 && k)) s.curl[k] = 1;
		// Recoil goes up the arms.
		if (p.move == 5 && (p.aim == 2 || k)) hold(hand + V3{ -0.05 * hit, 0, 0.035 * hit }, { 0, y * 0.6, -1 });
		if (p.act == 5 && k) toward(p.into, top + V3{ 0.40, -0.10, -0.38 }, { -0.4, y * 0.6, -0.6 });
		if (p.act == 6) {
			// Both hands at a collar, then back with it.
			hold(top + V3{ 0.48 - 0.24 * p.into, y * 0.11, -0.16 - 0.08 * p.into }, { -0.2, y * 0.8, -0.7 }); s.curl[k] = 1.1; s.twist[k] = 0.8;
		}
		if (p.aim == LOOKS_BACK) {
			if (k) { hold(mid + V3{ -0.235, -0.345, 0.035 }, { -0.7, -0.6, 0 }); s.curl[1] = 0.6; s.twist[1] = 1.5; }
			else { s.curl[0] = 0.5; s.twist[0] = -0.9; }
		}
		if (p.aim == HOLDS_HAND) {
			if (!k) { hold(mid + V3{ 0.34, 0.075, 0.025 }, { -0.7, 0.5, -0.5 }); s.curl[0] = 1.0; s.twist[0] = 0.5; }
			else s.curl[1] = 0.6;
		}
		if (p.move == 6) {
			// Both hands flat against a chest.
			const double go_ = std::pow(hit, 0.6);
			hold(top + V3{ 0.20 + 0.34 * go_, y * 0.13, -0.10 + 0.05 * go_ }, { 0, y * 0.8, -0.8 }); s.curl[k] = 0.05; s.twist[k] = 1.3;
		}
		if (kicks) { hold(top + V3{ 0.22 - 0.06 * hit, y * (0.15 + 0.12 * hit), -0.06 }, { 0, y * 0.8, -0.9 }); s.curl[k] = 1.1; }
		if (p.move == 1 || p.move == 2) {
			// The fist goes out from the chin and comes back; the other one stays up.
			const bool hits = (p.move == 1) == (k == 1);
			const double go_ = hits ? std::pow(hit, 0.7) : 0;
			hold(top + V3{ 0.24 + 0.30 * go_, y * (0.13 - 0.09 * go_), -0.02 + 0.03 * go_ }, { 0, y * 0.7, -1 }); s.curl[k] = 1.1; s.twist[k] = 1.3 * go_;
		}
		if (p.move == 3) {
			// Both hands, from behind the right shoulder all the way round.
			const double w = std::max(0.0, std::min(1.0, swing_ * 1.25)), q = w * w * (3 - 2 * w), at = -1.7 + 2.9 * q;
			s.tool = V3{ std::cos(at + 0.35), std::sin(at + 0.35), 0.75 * (1 - q) * (1 - q) + 0.05 }.unit();
			// The left fist sits on the handle, right below the other one.
			const V3 right{ 0.12 + 0.28 * std::cos(at * 0.8), 0.24 * std::sin(at) - 0.015, -0.07 - 0.08 * std::sin(PI * q) };
			hold(top + right + (k ? V3{} : V3{ 0, 0.045, -0.045 } - s.tool * 0.05), { -0.1, y * 0.9, -0.7 }); s.curl[k] = 1.1;
		}
		if (p.move == 4 && k) {
			const double q = p.strike; const V3 from{ -0.10, -0.30, 0.22 }, over{ 0.20, -0.18, 0.38 }, to{ 0.44, -0.02, -0.02 };
			hold(top + (q < 0.5 ? from + (over - from) * (q * 2) : over + (to - over) * (q * 2 - 1)), { -0.3, -1, 0 }); s.curl[1] = q < 0.5 ? 1 : 0.1;
		}
		s.at[ELBOW_L + k] = el; s.at[HAND_L + k] = hand;
	}
	return s;
}

// What the animated clips add: whole bodies for those who stand, arms and back over the legs of those who walk.
namespace {
struct Deed { Clip clip; double at; bool once; double w; };
void lay(Skeleton &s, const Moment &m, const Deed &d, bool legs) {
	const double w = d.w;
	auto to = [&](int i, const V3 &v) { s.at[i] = s.at[i] + (v - s.at[i]) * w; };
	V3 mid = (s.at[HIP_L] + s.at[HIP_R]) * 0.5;
	V3 hip_from[2] = { s.at[HIP_L], s.at[HIP_R] };
	if (legs) {
		mid = mid + (m.mid - mid) * w;
		for (int k = 0; k < 2; k++) {
			to(HIP_L + k, m.mid + m.hip * (k ? -1 : 1));
			V3 foot = s.at[FOOT_L + k] + (m.foot[k] - s.at[FOOT_L + k]) * w;
			const V3 was = s.at[KNEE_L + k] - (hip_from[k] + s.at[FOOT_L + k]) * 0.5;
			s.at[KNEE_L + k] = bend(s.at[HIP_L + k], foot, LEG, LEG, was.unit() * (1 - w) + m.knee[k] * w); s.at[FOOT_L + k] = foot;
			s.sole[k] = (s.sole[k] + (m.sole[k] - s.sole[k]) * w).unit(); s.toe[k] += (m.toe[k] - s.toe[k]) * w;
		}
	}
	const V3 top = mid + m.spine;
	to(HEAD, top + m.head);
	for (int k = 0; k < 2; k++) {
		const V3 sh = top + m.shoulder * (k ? -1 : 1), el = sh + m.upper[k], hand = el + m.fore[k];
		to(SHOULDER_L + k, sh); to(ELBOW_L + k, el); to(HAND_L + k, hand);
		s.curl[k] += (m.curl[k] - s.curl[k]) * w; s.point[k] *= 1 - w; s.trigger[k] *= 1 - w; s.palm[k] = m.palm[k] * w;
	}
	s.look += (m.look - s.look) * w; s.nod += (m.nod - s.nod) * w;
}
bool goes_round(int c) { return (c >= TALK && c <= SEAT_TALK) && c != YES; }
double secs_of(int c) { return c == TALK || c == PHONE || c == SEAT_TALK ? 2.93 : c == DANCE ? 1.0 : c == FIX ? 5.2 : c == SEATED ? 1.67 : 2.5; }
// These keep the legs of whoever stands there, with their weight on one of them; the others bring their own.
bool arms_only(int c) { return c <= PHONE || c == HIT_CHEST || c == HIT_HEAD || c == USE || c == RELOAD || c == EAT; }
bool sits(int c) { return c >= SEATED && c <= SIT_UP; }
} // namespace

Skeleton pose_of(const Person &p, double pace, double time, bool umbrella) {
	Skeleton s = plain_pose(p, pace, time, umbrella);
	if (!clipped(p.motion) || p.ride || p.air || p.leap > 0 || p.act || p.state == P_KNEEL) return s;
	const bool rises = p.deed == SIT_UP && time - p.deed_at < p.deed_for, sitting = p.state == P_SIT;
	const bool walking = !p.halt && !rises && (p.state == P_WALK || p.state == P_CROSS || p.state == P_TO_SEAT || p.state == P_FROM_SEAT);
	const uint32_t hsh = uint32_t(p.id + 3) * 2654435761u;
	const double own = (hsh & 1023) / 1023.0;
	auto round = [&](int c) { return time / secs_of(c) + own * 7; };
	Deed d{ CLIPS, 0, false, 1 };
	const double gone = time - p.deed_at;
	if (p.deed > IDLE && p.deed < CLIPS && gone >= 0 && (p.deed_for <= 0 || gone < p.deed_for)) {
		d = { Clip(p.deed), p.deed_for > 0 ? gone / p.deed_for : 0, true, 1 };
		if (goes_round(p.deed)) { d.at = round(p.deed); d.once = false; }
		// Hits are over at once and come at once; the rest is blended by the posture (AgentView::blend).
		if (p.deed == HIT_CHEST || p.deed == HIT_HEAD) d.w = std::min(1.0, 5 * (1 - d.at));
		else s.key = 20000 + p.deed * 100 + (walking ? 1 : 0);
	} else if (p.move && p.strike > 0 && (p.move == 4 || (p.move <= 2 && !p.aim))) {
		// The blow lands in the middle of the clip, as it does in the game.
		d = { p.move == 1 ? CROSS : p.move == 2 ? JAB : THROW, p.strike, true, std::min(1.0, std::min(p.strike * 7, (1 - p.strike) * 5)) };
	} else if (sitting) {
		const int habit = p.id < 0 ? 9 : int((hsh >> 10) % 8);
		if (p.aim == 11) d.clip = SEAT_TALK;
		else if (habit == 2 || habit == 3 || habit == 9) d.clip = SEATED;
		if (d.clip != CLIPS) { d.at = round(d.clip); s.key = 20000 + d.clip * 100; }
	} else if (!walking && !p.move && !umbrella) {
		const int habit = p.id < 0 ? 9 : int((hsh >> 10) % 8), busy = p.aim ? 0 : errand(p);
		if (p.aim == 11) {
			// Of two who stopped for each other one talks and the other one listens, nods or does not.
			d.clip = TALK;
			if (p.halt) {
				const int turn_ = int(std::floor(time / 3.7));
				const uint32_t dice = (uint32_t(turn_) * 2654435761u ^ hsh) >> 24;
				if ((turn_ + (std::cos(p.yaw + 0.3) > 0 ? 1 : 0)) & 1) { d.clip = dice % 5 == 0 ? YES : dice % 5 == 1 ? NO : ARMS; s.jaw = 0; }
			}
		} else if (p.aim == 4 || busy == 1) d.clip = PHONE;
		else if (!p.aim && !busy && habit == 2) d.clip = ARMS;
		if (d.clip != CLIPS) { d.at = round(d.clip); s.key = 20000 + d.clip * 100; }
	}
	if (d.clip == CLIPS) return s;
	if (sits(d.clip) != sitting && d.clip != SIT_UP) return s;
	const V3 chest = (s.at[SHOULDER_L] + s.at[SHOULDER_R]) * 0.5;
	const V3 held_hand[2] = { s.at[HAND_L] - chest, s.at[HAND_R] - chest }, held_elbow[2] = { s.at[ELBOW_L] - chest, s.at[ELBOW_R] - chest };
	const double curl[2] = { s.curl[0], s.curl[1] };
	const Skeleton base = s;
	lay(s, moment(d.clip, d.at, d.once), d, d.clip == ROLL || d.clip == CLIMB || (!walking && !arms_only(d.clip)));
	// What a hand holds stays in it: a weapon in front, a cup, bags, an umbrella.
	const int busy = p.aim ? 0 : errand(p);
	const bool full[2] = { p.aim == 2 || p.aim == 3 || (busy == 3 && !sitting), (p.aim && p.aim != 11) || umbrella || (busy && !sitting) };
	const V3 now = (s.at[SHOULDER_L] + s.at[SHOULDER_R]) * 0.5;
	for (int k = 0; k < 2; k++) if (full[k] && !p.move && d.clip != RELOAD && d.clip != ROLL && d.clip != CLIMB) {
		s.at[HAND_L + k] = now + held_hand[k]; s.at[ELBOW_L + k] = now + held_elbow[k]; s.curl[k] = curl[k]; s.palm[k] = {}; s.point[k] = base.point[k]; s.trigger[k] = base.trigger[k];
	}
	return s;
}

Ragdoll::Ragdoll(const Person &p, double ox, double oy, V3 v, V3 push, double hit_h, double feet) : size(p.size), yaw(p.yaw), id(p.id) {
	const double c = std::cos(p.yaw), s = std::sin(p.yaw);
	const Skeleton k0 = pose_of(p, p.pace, 0);
	for (int i = 0; i < JOINTS; i++) { const V3 q = k0.at[i]; at[i] = V3{ p.x + ox + (q.x * c - q.y * s) * size, p.y + oy + (q.x * s + q.y * c) * size, p.h + q.z * size }; }
	// (lengths of limbs come from the pose, which keeps them)
	auto add = [&](int a, int b, int kind = 0, double len = 0) { sticks.push_back({ a, b, len > 0 ? len * size : (at[a] - at[b]).len(), kind }); };
	// The trunk bends and turns a little, the head sits on it, limbs have two parts.
	add(SHOULDER_L, SHOULDER_R); add(HIP_L, HIP_R);
	for (int a = SHOULDER_L; a <= SHOULDER_R; a++) for (int b = HIP_L; b <= HIP_R; b++) { const double l = (at[a] - at[b]).len() / size, give = b - a == 2 ? 0.93 : 0.90; add(a, b, 1, l * give); add(a, b, 2, l * 1.02); }
	for (int k = 0; k < 2; k++) {
		const double l = (at[HEAD] - at[SHOULDER_L + k]).len() / size;
		add(HEAD, SHOULDER_L + k, 1, l * 0.86); add(HEAD, SHOULDER_L + k, 2, l * 1.06);
		add(SHOULDER_L + k, ELBOW_L + k); add(ELBOW_L + k, HAND_L + k); add(HIP_L + k, KNEE_L + k); add(KNEE_L + k, FOOT_L + k);
		add(SHOULDER_L + k, HAND_L + k, 1, 0.19); add(HIP_L + k, FOOT_L + k, 1, 0.28);
		add(KNEE_L + k, SHOULDER_L + k, 1, 0.42); add(ELBOW_L + k, HIP_L + 1 - k, 1, 0.3); add(HEAD, HAND_L + k, 1, 0.13);
	}
	add(KNEE_L, KNEE_R, 1, 0.13); add(KNEE_L, KNEE_R, 2, 0.58); add(FOOT_L, FOOT_R, 1, 0.11); add(KNEE_L, FOOT_R, 1, 0.11); add(KNEE_R, FOOT_L, 1, 0.11);
	for (int i = 0; i < JOINTS; i++) old[i] = at[i] - v * TICK;
	blow(push, hit_h, p.h);
	if (feet <= 0 || p.ride || p.air || p.state == P_SIT || p.state == P_KNEEL) return;
	up = true; legs = feet;
	double all = 0;
	for (int i = 0; i < JOINTS; i++) { mass = mass + at[i] * weigh(i); vel = vel + (at[i] - old[i]) * (weigh(i) / TICK); all += weigh(i); }
	mass = mass * (1 / all); vel = vel * (1 / all); vel.z = 0;
	tall = (at[HIP_L].z + at[HIP_R].z) * 0.5 - p.h;
	for (int k = 0; k < 2; k++) { plant[k] = at[FOOT_L + k]; plant[k].z = p.h + ANKLE * size; }
	tip = ((at[SHOULDER_L] - old[SHOULDER_L]) + (at[SHOULDER_R] - old[SHOULDER_R]) - (at[HIP_L] - old[HIP_L]) - (at[HIP_R] - old[HIP_R])) * (0.5 / TICK); tip.z = 0;
}
void Ragdoll::blow(V3 push, double hit_h, double ground) {
	for (int i = 0; i < JOINTS; i++) {
		const double d = (at[i].z - ground - hit_h * size) / (0.7 * size), k = 0.35 + 0.65 * std::exp(-d * d);
		// No two falls alike; the same person falls the same way.
		const double n = ((uint32_t(id * 13 + i + 7) * 2654435761u) >> 20) / 4096.0 - 0.5;
		old[i] = old[i] - (push * (k * (1 + 0.3 * n)) + V3{ -push.y, push.x, 0 } * (0.12 * n)) * TICK;
		// Where it hurts, the muscles let go for a moment.
		if (i < HIP_L || (i >= ELBOW_L && i <= HAND_R)) hurt[i] = std::min(0.92, hurt[i] + 0.9 * std::exp(-4 * d * d) * std::min(1.0, push.len() / 2));
	}
}
void Ragdoll::hit(V3 push, double hit_h, double feet) {
	const V3 was = vel;
	blow(push, hit_h, up ? stands().z : at[HIP_L].z - 0.9 * size);
	rest = rising = false; still = 0; age = 0;
	if (feet <= 0) { up = false; return; }
	if (!up) return;
	vel = was + V3{ push.x, push.y, 0 } * 0.6; tip = tip + V3{ push.x, push.y, 0 } * 0.4; legs = feet; feet_t = 0; found = 0;
}

// Below 0: how far a joint is past what a person can do, as a distance.
double Ragdoll::limit(int kind, int k) const {
	const double y = k ? -1 : 1;
	if (kind == ELBOW_TURN) {
		// The forearm does not go behind the upper arm (how far that counts depends on how much the arm lies along the shoulders).
		const V3 u = (at[ELBOW_L + k] - at[SHOULDER_L + k]).unit(), a = (at[SHOULDER_L] - at[SHOULDER_R]).unit();
		return 0.05 * size - (at[HAND_L + k] - at[ELBOW_L + k]).dot((a - u * u.dot(a)).cross(u));
	}
	const V3 a = (at[HIP_L] - at[HIP_R]).unit();
	if (kind == KNEE_TURN) {
		// The shin goes back, and to the side only as far as the thigh turns in the hip.
		const V3 u = (at[KNEE_L + k] - at[HIP_L + k]).unit(), l = (a - u * u.dot(a)).unit(), s = at[FOOT_L + k] - at[KNEE_L + k];
		return s.dot(l.cross(u)) * 0.85 + 0.04 * size - std::fabs(s.dot(l));
	}
	const V3 t = at[KNEE_L + k] - at[HIP_L + k];
	if (kind == HIP_OUT) return 0.5 * t.len() - y * t.dot(a);
	if (kind == HIP_IN) return 0.36 * t.len() + y * t.dot(a);
	const V3 mid = (at[SHOULDER_L] + at[SHOULDER_R]) * 0.5, hip = (at[HIP_L] + at[HIP_R]) * 0.5, up_ = (mid - hip).unit();
	if (kind == NECK) { const V3 n = at[HEAD] - mid; return n.dot(up_) - 0.62 * n.len(); }
	if (kind == HIP_BACK) return t.dot(a.cross(up_).unit()) + 0.38 * t.len();
	const V3 front = (at[SHOULDER_L] - at[SHOULDER_R]).unit().cross(up_).unit();
	if (kind == ARM_BACK) { const V3 q = at[ELBOW_L + k] - at[SHOULDER_L + k]; return q.dot(front) + 0.8 * q.len(); }
	// The hand stays outside of the trunk.
	const V3 q = at[HAND_L + k] - hip;
	const double h = q.dot(up_);
	if (h < -0.05 * size || h > 0.5 * size) return 1;
	return (q - up_ * h).len() - 0.14 * size;
}
void Ragdoll::limits() {
	if (!tune.joints) return;
	for (int kind = 0; kind < LIMITS; kind++) for (int k = 0; k < (kind == NECK ? 1 : 2); k++) {
		const double c = limit(kind, k);
		if (c >= 0) continue;
		// Which way the points have to go, the light ones further: neither a push nor a turn comes from nowhere.
		const Moved &m = MOVED[kind];
		const double e = 1e-5;
		V3 g[6];
		double sum = 0;
		for (int i = 0; i < m.n; i++) {
			V3 &q = at[m.p[k][i]];
			const V3 q0 = q;
			q.x += e; g[i].x = (limit(kind, k) - c) / e; q = q0;
			q.y += e; g[i].y = (limit(kind, k) - c) / e; q = q0;
			q.z += e; g[i].z = (limit(kind, k) - c) / e; q = q0;
			sum += g[i].dot(g[i]) / weigh(m.p[k][i]);
		}
		if (sum < 1e-9) continue;
		const double by = std::min(-c, 0.04 * size) * 0.6 / sum;
		for (int i = 0; i < m.n; i++) at[m.p[k][i]] = at[m.p[k][i]] + g[i] * (by / weigh(m.p[k][i]));
	}
}

// Reeling. The body is a pendulum over its feet: where it would come to a stop (`stop`) has to be
// stood on. Ankles do what they can; if that is not enough a foot goes there.
void Ragdoll::balance(double dt, WalkGrid &grid) {
	const double G = std::max(0.05, tune.gravity) * 9.81, H = 0.95 * size, om = std::sqrt(G / H), T = 0.19 / std::max(0.1, tune.balance);
	feet_t += dt; legs -= dt;
	const V3 f{ std::cos(yaw), std::sin(yaw), 0 }, l{ -f.y, f.x, 0 };
	auto flat = [](V3 v) { v.z = 0; return v; };
	auto on = [&](const V3 &q, double extra) {
		// The nearest spot to q that the feet on the ground cover.
		const V3 a = flat(moves == 0 ? plant[1] : plant[0]), b = flat(moves == 1 ? plant[0] : plant[1]), d = b - a, w = flat(q);
		const double n = d.dot(d);
		const V3 p = a + d * (n > 1e-9 ? std::max(0.0, std::min(1.0, (w - a).dot(d) / n)) : 0), r = w - p;
		return r.len() <= extra ? w : p + r.unit() * extra;
	};
	const V3 c = flat(mass);
	V3 stop = c + vel * (1 / om);
	const V3 mid = moves < 0 ? flat(plant[0] + plant[1]) * 0.5 : flat(plant[1 - moves]), push = on(stop + (stop - mid) * 0.7, 0.07 * size);
	vel = vel + (c - push) * (om * om * dt);
	V3 go = c + vel * dt;
	const double ground = std::min(plant[0].z, plant[1].z) - ANKLE * size;
	if (grid.blocked(go.x, go.y, ground + 0.05)) { go = c; vel = vel * -0.15; tip = tip * -0.3; }
	mass.x = go.x; mass.y = go.y;
	stop = go + vel * (1 / om);
	const double off = (stop - on(stop, 0)).len();
	if (moves < 0) {
		const bool wide = flat(plant[0] - plant[1]).len() > 0.34 * size || flat(plant[0] - plant[1]).len() < 0.12 * size || (flat(plant[0] + plant[1]) * 0.5 - go).len() > 0.1 * size;
		const bool calm = off < 0.02 * size && vel.len() < 0.25;
		if (off > 0.07 * size || (calm && wide)) {
			const V3 ahead = calm ? go : on(stop, 0.07 * size) + (stop - on(stop, 0.07 * size)) * std::exp(om * T), way = calm ? V3{} : flat(ahead - go).unit() * (0.05 * size);
			auto place = [&](int k) { return calm ? go + l * ((k ? -0.1 : 0.1) * size) : ahead + way; };
			int k = flat(plant[0] - place(0)).len() > flat(plant[1] - place(1)).len() ? 0 : 1;
			if (last == k && !calm && flat(plant[1 - k] - place(1 - k)).len() > 0.12 * size) k = 1 - k;       // one after the other
			V3 q = place(k);
			const V3 other = flat(plant[1 - k]);
			// Legs do not cross.
			const double y = k ? -1 : 1, side = (q - other).dot(l) * y;
			if (side < 0.12 * size) q = q + l * (y * (0.12 * size - side));
			const V3 d = q - other;
			if (d.len() > 0.95 * size) q = other + d * (0.95 * size / d.len());
			if (grid.blocked(q.x, q.y, ground + 0.05)) q = other + (q - other) * 0.35;
			const double h = grid.height(q.x, q.y, ground + 0.3, 0.6);
			if (std::isnan(h) || h < ground - 0.45) { up = false; return; }       // no ground there
			moves = k; swing = 0; from = plant[k]; to = V3{ q.x, q.y, h + ANKLE * size };
			if (!calm) steps++;
		}
	} else {
		swing += dt / T;
		const double q = std::min(1.0, swing), e = q * q * (3 - 2 * q);
		plant[moves] = from + (to - from) * e + V3{ 0, 0, std::sin(PI * q) * std::min(0.11 * size, 0.03 + 0.2 * flat(to - from).len()) };
		if (q >= 1) { plant[moves] = to; last = moves; moves = -1; }
	}
	const double far = std::max(moves == 0 ? 0 : flat(plant[0] - go).len(), moves == 1 ? 0 : flat(plant[1] - go).len());
	if (legs <= 0 || off > 0.95 * size || far > 0.72 * size || steps > 7 * std::max(1.0, tune.balance) || tune.balance <= 0) { up = false; return; }
	found = moves < 0 && vel.len() < 0.12 && off < 0.03 * size && feet_t > 0.5 ? found + dt : 0;
	// How unsteady: the arms go out, the knees give.
	const double shaky = std::min(1.0, off / (0.3 * size) + vel.len() * 0.55 + tip.len() * 0.15 + (legs < 0.6 ? 0.6 - legs : 0));
	flail += (shaky - flail) * std::min(1.0, dt * (shaky > flail ? 9 : 2.2));
	// The trunk is thrown over and bends back against the fall.
	const V3 want = (stop - mid) * -0.35;
	tip = tip + ((want - lean) * 60 - tip * 8.5) * dt; lean = lean + tip * dt;
	if (lean.len() > 0.75) lean = lean.unit() * 0.75;
	double most = 0.92 * size - 0.07 * size * flail - (legs < 0.5 ? (0.5 - legs) * 0.5 * size : 0), low = INFINITY;
	for (int k = 0; k < 2; k++) if (moves != k) {
		const double d = flat(plant[k] - go).len();
		low = std::min(low, plant[k].z - ANKLE * size);
		most = std::min(most, std::sqrt(std::max(0.09 * size * size, sq(2 * LEG * size * 0.99) - d * d)) + ANKLE * size);
	}
	tall += (most - tall) * std::min(1.0, dt * 14);
	// The pose that goes with it.
	V3 aim[JOINTS];
	const V3 hip = go + V3{ 0, 0, low + tall } - lean * (0.22 * size), spine = V3{ lean.x, lean.y, 1 }.unit(), top = hip + spine * (0.5 * size);
	aim[HEAD] = top + spine * (0.19 * size) + f * (0.03 * size) - lean * (0.05 * size);
	for (int k = 0; k < 2; k++) {
		const double y = k ? -1 : 1, t = feet_t * 8 + k * 2.4 + id % 7;
		aim[HIP_L + k] = hip + l * (y * HALF_HIP * size); aim[SHOULDER_L + k] = top + l * (y * HALF_SHOULDER * size);
		V3 foot = plant[k];
		aim[KNEE_L + k] = bend(aim[HIP_L + k], foot, LEG * size, LEG * size, f + l * (y * 0.12)); aim[FOOT_L + k] = foot;
		const V3 down{ 0, 0, -0.54 }, out = f * (0.16 + 0.12 * std::sin(t)) + l * (y * (0.40 + 0.05 * std::cos(t * 1.3))) + V3{ 0, 0, -0.10 + 0.17 * std::sin(t * 1.17) };
		V3 hand = aim[SHOULDER_L + k] + ((down + f * 0.05 + l * (y * 0.05)) * (1 - flail) + out * flail) * size;
		aim[ELBOW_L + k] = bend(aim[SHOULDER_L + k], hand, 0.29 * size, 0.26 * size, f * -0.5 + l * (y * 0.7) + V3{ 0, 0, -0.5 }); aim[HAND_L + k] = hand;
	}
	muscles(aim, vel, dt, std::min(1.0, 0.25 + feet_t * 5));       // (takes over softly from the pose before)
}
void Ragdoll::muscles(const V3 *aim, const V3 &drift, double dt, double soft) {
	for (int i = 0; i < JOINTS; i++) {
		hurt[i] = std::max(0.0, hurt[i] - dt * 1.5);
		const V3 v = (at[i] - old[i]) * (1 / dt), u = aimed ? (aim[i] - aims[i]) * (1 / dt) : drift;
		const double w = std::min(75.0, FIRM[i] * tune.muscle) * (1 - hurt[i]) * soft;
		at[i] = at[i] + ((aim[i] - at[i]) * (w * w) + (u - v) * (2 * w) + V3{ 0, 0, pull_down() * (1 - hurt[i]) }) * (dt * dt);
		aims[i] = aim[i];
	}
	aimed = true;
}

// Getting up: postures one after the other, x forward from where the hips lie, y left, z up.
namespace {
struct Stage { double t; V3 hip, shoulder, head, hand[2], foot[2]; };
// From the back: sits up on one hand, draws the feet in, stands up over them.
const Stage SUPINE[] = {
	{ 0.8, { 0, 0, 0.13 }, { -0.16, 0, 0.60 }, { -0.06, 0, 0.80 }, { { 0.16, 0.24, 0.42 }, { -0.38, -0.30, 0.06 } }, { { 0.44, 0.12, ANKLE }, { 0.40, -0.13, ANKLE } } },
	{ 1.5, { 0.24, 0, 0.36 }, { 0.50, 0, 0.77 }, { 0.62, 0, 0.93 }, { { 0.60, 0.17, 0.42 }, { 0.22, -0.34, 0.24 } }, { { 0.44, 0.12, ANKLE }, { 0.40, -0.13, ANKLE } } },
	{ 2.2, { 0.42, 0, 0.90 }, { 0.44, 0, 1.40 }, { 0.47, 0, 1.60 }, { { 0.50, 0.25, 0.87 }, { 0.50, -0.25, 0.87 } }, { { 0.42, 0.10, ANKLE }, { 0.42, -0.10, ANKLE } } },
};
// From the front: pushes up onto all fours, one foot forward, hand on the knee, up.
const Stage PRONE[] = {
	{ 0.8, { 0.02, 0, 0.50 }, { 0.48, 0, 0.60 }, { 0.68, 0, 0.66 }, { { 0.52, 0.19, 0.05 }, { 0.52, -0.19, 0.05 } }, { { -0.42, 0.12, 0.09 }, { -0.42, -0.12, 0.09 } } },
	{ 1.5, { 0.08, 0, 0.50 }, { 0.30, 0, 0.95 }, { 0.42, 0, 1.12 }, { { 0.42, 0.15, 0.53 }, { 0.36, -0.30, 0.48 } }, { { 0.40, 0.12, ANKLE }, { -0.32, -0.12, 0.10 } } },
	{ 2.0, { 0.28, 0, 0.66 }, { 0.48, 0, 1.12 }, { 0.58, 0, 1.30 }, { { 0.48, 0.17, 0.62 }, { 0.46, -0.27, 0.62 } }, { { 0.42, 0.11, ANKLE }, { 0.30, -0.11, ANKLE } } },
	{ 2.5, { 0.42, 0, 0.90 }, { 0.44, 0, 1.40 }, { 0.47, 0, 1.60 }, { { 0.50, 0.25, 0.87 }, { 0.50, -0.25, 0.87 } }, { { 0.42, 0.10, ANKLE }, { 0.42, -0.10, ANKLE } } },
};
const double STAND = 0.42;
double soft_step(double q) { q = std::max(0.0, std::min(1.0, q)); return q * q * (3 - 2 * q); }
} // namespace
double Ragdoll::kilos(int i) { return weigh(i) * 0.75; }
double Ragdoll::girth(int i) const { return THICK[i] * size; }
bool Ragdoll::rise(double look, WalkGrid &grid) {
	if (up || rising || !rest || held >= 0) return false;
	const V3 hip = (at[HIP_L] + at[HIP_R]) * 0.5, top = (at[SHOULDER_L] + at[SHOULDER_R]) * 0.5, along = top - hip;
	const V3 front = (at[SHOULDER_L] - at[SHOULDER_R] + at[HIP_L] - at[HIP_R]).cross(along);
	prone = front.z < 0;
	facing = std::atan2(along.y, along.x) + (prone ? 0 : PI);
	const double g = grid.height(hip.x, hip.y, hip.z + 0.2, 0.6);
	spot = V3{ hip.x + std::cos(facing) * STAND * size, hip.y + std::sin(facing) * STAND * size, 0 };
	double h = grid.height(spot.x, spot.y, hip.z + 0.2, 0.6);
	if (grid.blocked(spot.x, spot.y, hip.z) || std::isnan(h) || (!std::isnan(g) && std::fabs(h - g) > 0.6)) { spot.x = hip.x; spot.y = hip.y; h = g; }       // no room there
	spot.z = std::isnan(h) ? hip.z - 0.12 * size : h;
	turn = std::isnan(look) ? 0 : look - facing;
	turn -= 2 * PI * std::floor(turn / (2 * PI) + 0.5);
	for (int i = 0; i < JOINTS; i++) { lay[i] = at[i]; hurt[i] = 0; }
	rising = true; rest = aimed = false; rose = 0;
	return true;
}
void Ragdoll::get_up(double dt, WalkGrid &grid) {
	const Stage *S = prone ? PRONE : SUPINE;
	const int n = prone ? 4 : 3;
	const double all = S[n - 1].t + 0.25, t = (rose += dt / all) * all;
	int k = 0;
	while (k < n - 1 && t > S[k].t) k++;
	const double t0 = k ? S[k - 1].t : 0, q = soft_step((t - t0) / (S[k].t - t0)), spun = turn * soft_step((t - S[n - 2].t + 0.3) / (S[n - 1].t - S[n - 2].t + 0.3));
	const double c = std::cos(facing + spun), s = std::sin(facing + spun);
	auto put = [&](const V3 &p) { const double x = p.x - STAND; return spot + V3{ x * c - p.y * s, x * s + p.y * c, p.z } * size; };
	auto mix = [&](int joint, V3 Stage::*m, double y) {
		const V3 b = put(S[k].*m + V3{ 0, y, 0 });
		return k ? put(S[k - 1].*m + V3{ 0, y, 0 }) * (1 - q) + b * q : lay[joint] * (1 - q) + b * q;
	};
	const V3 f{ c, s, 0 }, l{ -s, c, 0 };
	V3 aim[JOINTS];
	aim[HEAD] = mix(HEAD, &Stage::head, 0);
	for (int i = 0; i < 2; i++) {
		const double y = i ? -1 : 1;
		aim[HIP_L + i] = mix(HIP_L + i, &Stage::hip, y * HALF_HIP); aim[SHOULDER_L + i] = mix(SHOULDER_L + i, &Stage::shoulder, y * HALF_SHOULDER);
		auto end = [&](int joint, const V3 *a, const V3 *b) { return (a ? put(a[i]) : lay[joint]) * (1 - q) + put(b[i]) * q; };
		V3 hand = end(HAND_L + i, k ? S[k - 1].hand : nullptr, S[k].hand), foot = end(FOOT_L + i, k ? S[k - 1].foot : nullptr, S[k].foot);
		if (k && (S[k - 1].foot[i] - S[k].foot[i]).len() > 0.1) foot.z += 0.10 * size * std::sin(PI * q);        // a step, not a slide
		// Steps and curbs: the foot stands on what is there.
		const double g = grid.height(foot.x, foot.y, spot.z + 0.3, 0.6);
		if (!std::isnan(g) && std::fabs(g - spot.z) < 0.5) foot.z += (g - spot.z) * (k ? 1 : q);
		aim[KNEE_L + i] = bend(aim[HIP_L + i], foot, LEG * size, LEG * size, f + l * (y * 0.15) + V3{ 0, 0, prone && k < 1 ? -0.4 : 0.3 });
		aim[ELBOW_L + i] = bend(aim[SHOULDER_L + i], hand, 0.29 * size, 0.26 * size, f * -0.6 + l * (y * 0.6) + V3{ 0, 0, -0.2 });
		// The limbs come out of the way they lie in little by little.
		if (!k) { aim[KNEE_L + i] = lay[KNEE_L + i] * (1 - q) + aim[KNEE_L + i] * q; aim[ELBOW_L + i] = lay[ELBOW_L + i] * (1 - q) + aim[ELBOW_L + i] * q; }
		aim[FOOT_L + i] = foot; aim[HAND_L + i] = hand;
	}
	muscles(aim, {}, dt, std::min(1.0, 0.15 + t * 1.4));
}
V3 Ragdoll::sole(int k) const {
	const V3 shin = (at[KNEE_L + k] - at[FOOT_L + k]).unit();
	if (up || (rising && rose > (prone && k ? 0.75 : 0.45))) return V3{ 0, 0, 1 };
	return shin;
}

void Ragdoll::shove(V3 v, double x, double y, double h, double r) {
	const V3 c = centre();
	const double d = (c - V3{ x, y, h }).len();
	if (d > r) return;
	up = rising = false;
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
	if (held >= 0) still = age = 0;
	left = std::min(left + dt, 0.1);
	const V3 before = centre();
	double t = 0;
	while (left >= TICK) { tick(TICK, grid, cars); left -= TICK; t += TICK; }
	age += t;
	if (up || rising) still = age = 0;
	else if (t > 0) still = (centre() - before).len() / t < 0.12 ? still + t : 0;
	if (!up && !rising && (still > 0.6 || age > 8)) { rest = true; for (int i = 0; i < JOINTS; i++) old[i] = at[i]; }
	return !rest;
}

void Ragdoll::tick(double dt, WalkGrid &grid, const std::vector<const Body *> &cars) {
	const double G = pull_down();
	double floor[JOINTS];
	if (held >= 0) {
		const V3 d = goal - grip;
		const double l = d.len(), most = std::min(l, std::min(12.0, 9 * l + 0.3) * dt);
		if (l > 1e-6) grip = grip + d * (most / l);
	}
	if (up) balance(dt, grid);
	else if (rising) get_up(dt, grid);
	for (int i = 0; i < JOINTS; i++) {
		V3 v = (at[i] - old[i]) * 0.999;
		const double l = v.len(), most = 30 * dt;
		if (l > most) v = v * (most / l);
		old[i] = at[i];
		at[i] = at[i] + v + V3{ 0, 0, -G * dt * dt };
		// Walls: stay on this side, and come back a little.
		if (grid.blocked(at[i].x, at[i].y, old[i].z - 0.05, 0.1, 0.1, 0.05)) { const V3 o = old[i]; at[i].x = o.x; at[i].y = o.y; old[i].x = o.x + v.x * 0.3; old[i].y = o.y + v.y * 0.3; }
		const double g = grid.height(at[i].x, at[i].y, std::max(old[i].z, at[i].z), 0.5);
		floor[i] = std::isnan(g) ? -INFINITY : g;
	}
	for (int k = 0; k < TURNS; k++) {
		for (const Stick &s : sticks) {
			const V3 d = at[s.b] - at[s.a];
			const double l = d.len();
			if (l < 1e-6 || (s.kind == 1 && l >= s.len) || (s.kind == 2 && l <= s.len)) continue;
			const double ma = weigh(s.a), mb = weigh(s.b);
			const V3 m = d * ((l - s.len) / l / (ma + mb));
			at[s.a] = at[s.a] + m * mb; at[s.b] = at[s.b] - m * ma;
		}
		limits();
		if (held >= 0) at[held] = grip;
		for (int i = 0; i < JOINTS; i++) if (at[i].z < floor[i] + THICK[i] * size) at[i].z = floor[i] + THICK[i] * size;
	}
	for (int i = 0; i < JOINTS; i++) if (at[i].z <= floor[i] + THICK[i] * size + 1e-4) {
		// Ground: rubs, hardly bounces.
		const V3 v = at[i] - old[i];
		const double l = jhypot(v.x, v.y), keep = l > 1e-9 ? std::max(0.0, l - 6.5 * dt * dt - l * 2.5 * dt) / l : 0;
		old[i].x = at[i].x - v.x * keep; old[i].y = at[i].y - v.y * keep; old[i].z = at[i].z + std::min(0.0, v.z) * 0.15;
	}
	// Vehicles: over the bonnet and the roof, or pushed aside with their speed.
	for (const Body *b : cars) {
		const double c = std::cos(b->yaw), s = std::sin(b->yaw), R = 0.09 * size, hx = b->L / 2 + R, hy = b->W / 2 + R;
		for (int i = 0; i < JOINTS; i++) {
			const double dx = at[i].x - b->x, dy = at[i].y - b->y, f = dx * c + dy * s, l = -dx * s + dy * c, z = at[i].z - b->h;
			if (std::fabs(f) >= hx || std::fabs(l) >= hy || z < -0.3) continue;
			const double nose = b->type == VType::Car ? 0.24 * b->L : 0.05, top = (f > b->L / 2 - nose ? 0.62 : 1) * b->H + R;
			if (z >= top) continue;
			if (up && std::fabs(b->v) > 4.2) up = false;
			const double px = hx - std::fabs(f), py = hy - std::fabs(l), pz = top - z;
			const V3 bv{ c * b->v * dt, s * b->v * dt, 0 };
			if (pz < 0.55 && pz < std::max(px, py) + 0.3) { at[i].z += pz; const V3 v = at[i] - old[i]; old[i].x = at[i].x - (v.x * 0.94 + bv.x * 0.06); old[i].y = at[i].y - (v.y * 0.94 + bv.y * 0.06); old[i].z = at[i].z - std::max(0.0, v.z) * 0.3; }
			else {
				const double kx = px < py ? (f > 0 ? px : -px) : 0, ky = px < py ? 0 : (l > 0 ? py : -py);
				at[i].x += kx * c - ky * s; at[i].y += kx * s + ky * c;
				if (up && (i == HIP_L || i == HIP_R)) {
					// Nudged by a slow car: moved along with it.
					const V3 n = V3{ kx * c - ky * s, kx * s + ky * c, 0 }.unit();
					mass = mass + n * (std::fabs(kx + ky) * 0.5);
					const double lack = (c * b->v * n.x + s * b->v * n.y) - vel.dot(n);
					if (lack > 0) vel = vel + n * lack;
				}
				old[i] = at[i] - (bv + V3{ 0, 0, b->v * 0.12 * dt });
			}
		}
	}
}

} // namespace osmcore
