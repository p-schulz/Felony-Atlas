#include "../world/motions.h"
#include "agent_view.h"
#include <algorithm>
#include <array>

namespace osmcore {
namespace {

const float SHADOW_SHIFT = 0.28f;             // m, vehicle shadows offset east and south
struct Rgb { float c[3]; };
float lin(int v) { const double c = v / 255.0; return float(c <= 0.04045 ? c / 12.92 : std::pow((c + 0.055) / 1.055, 2.4)); }
Rgb hex(uint32_t c) {
	static const std::vector<float> T = [] { std::vector<float> t(256); for (int i = 0; i < 256; i++) t[i] = lin(i); return t; }();
	return { { T[(c >> 16) & 255], T[(c >> 8) & 255], T[c & 255] } };
}
const uint32_t SHIRTS[] = { 0x2f4f6f, 0x8b2f2f, 0xd9d4c7, 0x3d5c3a, 0x6a4c93, 0xc28a2c, 0x1f1f1f, 0x4f7fa8 };
const uint32_t TROUSERS[] = { 0x22252b, 0x34405a, 0x4a3d30, 0x2b2b2b, 0x5b6f8f, 0x8a7a5c, 0x3b4a3a, 0x18191c, 0x6d6a66, 0x24324f };
const uint32_t SKIN[] = { 0xe0b48f, 0xc68a62, 0x5c3a28, 0xf1c7a5, 0xeabf9f, 0xd2a07a, 0x7a4a30, 0xa8734d, 0x472c20, 0xd9ab86 };
template <int N> uint32_t pick(const uint32_t (&l)[N], int i) { return l[((i % N) + N) % N]; }
uint32_t semantic_of(VType t) {
	switch (t) { case VType::Car: case VType::Van: return 0x00008e; case VType::Bus: return 0x003c64; case VType::Truck: case VType::Tank: return 0x000046; case VType::Motorcycle: return 0x0000e6; case VType::Bicycle: case VType::Scooter: return 0x770b20; default: return 0x005064; }
}

Mat34 mul(const Mat34 &a, const Mat34 &b) {
	Mat34 r;
	for (int i = 0; i < 3; i++) for (int j = 0; j < 4; j++)
		r.m[i * 4 + j] = a.m[i * 4] * b.m[j] + a.m[i * 4 + 1] * b.m[4 + j] + a.m[i * 4 + 2] * b.m[8 + j] + (j == 3 ? a.m[i * 4 + 3] : 0);
	return r;
}
Mat34 box_at(float x, float y, float z, float sx, float sy, float sz) { return { { sx, 0, 0, x, 0, sy, 0, y, 0, 0, sz, z } }; }
// Rotation about z (forward to up), then scale.
Mat34 rot_z(float x, float y, float z, float a, float sx, float sy, float sz) {
	const float c = std::cos(a), s = std::sin(a);
	return { { c * sx, -s * sy, 0, x, s * sx, c * sy, 0, y, 0, 0, sz, z } };
}
// Pose: yaw about y, pitch about z, uniform scale.
Mat34 pose(double x, double y, double h, double yaw, double pitch, double s) {
	const double cy = std::cos(yaw), sy = std::sin(yaw), cp = std::cos(pitch), sp = std::sin(pitch);
	return { { float(cy * cp * s), float(-cy * sp * s), float(sy * s), float(x), float(sp * s), float(cp * s), 0, float(h), float(-sy * cp * s), float(sy * sp * s), float(cy * s), float(-y) } };
}
Mat34 basis(double px, double x, double py, double y, double ph, double h, double y0, double y1, double a, double pitch, double s) {
	double dy = y1 - y0;
	if (dy > PI) dy -= 2 * PI; else if (dy < -PI) dy += 2 * PI;
	return pose(px + (x - px) * a, py + (y - py) * a, ph + (h - ph) * a, y0 + dy * a, pitch, s);
}
// How dirty and rusty a vehicle is (stable per id): dirt 0..1 (2: a burnt wreck), rust 0..1.
void wear_of(const Body &v, double &dirt, double &rust) {
	if (v.wreck) { dirt = 2; rust = 1; return; }
	auto h = [&](int k) { return double(uint32_t(uint64_t((int64_t(v.id) + 7) * 2654435761LL + k * 40503LL))) / 4294967296.0; };
	if (v.police || v.ambulance || v.service) { dirt = 0.25 + 0.2 * h(1); rust = 0; return; }
	if (v.type == VType::Tank) { dirt = 0.9; rust = 0.25; return; }
	const bool heavy = v.type == VType::Truck || v.type == VType::Wagon || v.type == VType::Loco;
	dirt = std::min(1.0, (heavy ? 0.55 : 0.15) + 0.6 * h(2));
	rust = h(3) < (heavy ? 0.6 : 0.3) ? 0.2 + 0.6 * h(4) : 0.05 * h(5);
}

} // namespace

const char *const AgentView::POOL_NAMES[POOLS] = { "paint", "glass", "dark", "wheel", "tail", "head", "hoop", "alloy",
	"body_sedan", "body_hatch", "body_estate", "body_suv", "body_coupe", "body_van", "body_bus", "body_cab", "body_tram", "body_saloon80", "body_wagon80", "body_coupe70", "body_compact70", "body_tank_hull", "body_tank_turret", "person", "person_hero", "person_mid", "person_far", "skirt", "coat",
	"hair_crop", "hair_parted", "hair_long", "hair_bob", "hair_bun", "hair_tail", "hair_curls", "hair_swept", "hair_slick", "hair_afro", "hair_bangs", "hair_rim", "beard", "beard_long", "moustache", "glasses", "phones", "hat_beanie", "hat_cap", "hat_felt", "hat_peaked", "helmet", "hat_flat", "hat_hard", "hat_wrap", "hood", "collar", "backpack", "ball", "bag", "umbrella", "lamp",
	"beam", "glare", "glow", "shadow", "sig_pole", "sig_head", "carrier",
	"arm_pistol", "arm_smg", "arm_shotgun", "arm_rifle", "arm_rocket", "arm_flame", "arm_gift", "arm_firework", "arm_bat", "arm_crowbar", "arm_wrench", "arm_molotov", "arm_grenade", "arm_megaphone", "arm_drill", "arm_hammer", "arm_spray", "arm_bottle", "arm_nozzle", "arm_cutters", "arm_binocular", "arm_phone", "arm_cup", "arm_bag", "arm_umbrella" };

void AgentView::begin() { clock_now = time; for (Buffer &b : pools) b.data.clear(); for (Buffer &b : plain) b.data.clear(); for (auto &l : more) for (Buffer &b : l) b.data.clear(); for (Buffer &b : cast) b.data.clear(); casting = false; rows.clear(); lit.clear(); lights.clear(); frame++; }
// How a vehicle moves, told by where it is: wheels turn and steer, the body dips under the brakes and
// leans out of the curve on its springs.
const AgentView::Motion &AgentView::follow(const Body &v, double x, double y, double yaw, double base) {
	auto [it, fresh] = motions.try_emplace(&v, Motion{ x, y, yaw, time });
	Motion &m = it->second;
	m.seen = frame;
	const double dx = x - m.x, dy = y - m.y, dt = time - m.t;
	if (fresh || dx * dx + dy * dy > 36 || dt > 0.5 || dt < 0) { const double s = m.spin, r = m.rise; m = Motion{ x, y, yaw, time }; m.spin = s; m.rise = r; m.seen = frame; return m; }
	if (dt < 1e-4) return m;
	const double fwd = dx * std::cos(yaw) + dy * std::sin(yaw);
	double turn = yaw - m.yaw;
	if (turn > PI) turn -= 2 * PI; else if (turn < -PI) turn += 2 * PI;
	m.x = x; m.y = y; m.yaw = yaw; m.t = time; m.spin = std::fmod(m.spin + fwd, 1000.0);
	const double speed = m.v + (fwd / dt - m.v) * (1 - std::exp(-dt / 0.12));
	m.acc += (clampd((speed - m.v) / dt, -12.0, 12.0) - m.acc) * (1 - std::exp(-dt / 0.18)); m.v = speed;
	m.rate += (turn / dt - m.rate) * (1 - std::exp(-dt / 0.12));
	if (std::fabs(m.v) > 0.4) m.steer += (clampd(std::atan(base * m.rate / m.v), -0.6, 0.6) - m.steer) * (1 - std::exp(-dt / 0.1));
	// Springs, a little under-damped.
	const double w = 8.5, z = 0.38;
	for (double left = std::min(dt, 0.2); left > 0; left -= 0.02) {
		const double h = std::min(left, 0.02);
		m.dive_v += (w * w * (clampd(m.acc * 0.0075, -0.05, 0.04) - m.dive) - 2 * z * w * m.dive_v) * h; m.dive += m.dive_v * h;
		m.lean_v += (w * w * (clampd(m.v * m.rate * 0.011, -0.06, 0.06) - m.lean) - 2 * z * w * m.lean_v) * h; m.lean += m.lean_v * h;
	}
	// Indicators: on in a slow, tight turn, and a moment longer.
	if (std::fabs(m.steer) > 0.14 && std::fabs(m.v) < 9 && m.v > 0.5) { m.blinks = m.steer > 0 ? -1 : 1; m.blink = 1.2; }
	else if ((m.blink -= dt) <= 0) m.blinks = 0;
	return m;
}
// A new posture is not taken at once: the body moves over from the last one.
void AgentView::blend(const Person &p, double x, double y, double yaw, Skeleton &s) {
	auto [it, fresh] = postures.try_emplace(&p);
	Posture &q = it->second;
	const double dt = time - q.t;
	const bool jump = fresh || sq(x - q.x) + sq(y - q.y) > 9 || dt > 0.5 || dt < 0;
	const double lx = q.x, ly = q.y;
	if (jump) { q.key = s.key; q.since = 9; q.vx = q.vy = q.ax = q.ay = q.rate = q.land = 0; }
	else if (q.key != s.key) { q.from = q.shown; q.slow = q.key >= 20000; q.key = s.key; q.since = 0; }
	else q.since += dt;
	q.x = x; q.y = y; q.t = time; q.seen = frame;
	// Into a movement that lasts, or out of it, they take their time.
	const double k = q.since / (s.key == 1 || s.key >= 20000 || q.slow ? 0.38 : 0.2);
	if (k < 1) {
		const double b = k * k * (3 - 2 * k);
		for (int i = 0; i < JOINTS; i++) s.at[i] = q.from.at[i] + (s.at[i] - q.from.at[i]) * b;
		for (int i = 0; i < 2; i++) s.sole[i] = (q.from.sole[i] + (s.sole[i] - q.from.sole[i]) * b).unit();
		s.look = q.from.look + (s.look - q.from.look) * b; s.nod = q.from.nod + (s.nod - q.from.nod) * b;
		for (int i = 0; i < 2; i++) { s.curl[i] = q.from.curl[i] + (s.curl[i] - q.from.curl[i]) * b; s.toe[i] = q.from.toe[i] + (s.toe[i] - q.from.toe[i]) * b; s.twist[i] = q.from.twist[i] + (s.twist[i] - q.from.twist[i]) * b; s.point[i] = q.from.point[i] + (s.point[i] - q.from.point[i]) * b; s.trigger[i] = q.from.trigger[i] + (s.trigger[i] - q.from.trigger[i]) * b; }
		s.smile = q.from.smile + (s.smile - q.from.smile) * b; s.brow = q.from.brow + (s.brow - q.from.brow) * b;
		s.tool = (q.from.tool + (s.tool - q.from.tool) * b).unit();
		for (int i = 0; i < 2; i++) s.palm[i] = q.from.palm[i] + (s.palm[i] - q.from.palm[i]) * b;
	}
	q.shown = s;
	if (p.state == P_SIT || p.state == P_KNEEL || p.ride || (p.act && std::abs(p.act) < 5)) return;
	// Who starts leans into it, who stops leans back, in a bend inward; the head turns first. After a jump the knees give.
	if (!jump && dt > 1e-4) {
		const double a = 1 - std::exp(-dt * 9), vx = q.vx + ((x - lx) / dt - q.vx) * a, vy = q.vy + ((y - ly) / dt - q.vy) * a;
		q.ax += ((vx - q.vx) / dt - q.ax) * a; q.ay += ((vy - q.vy) / dt - q.ay) * a; q.vx = vx; q.vy = vy;
		double dy = yaw - q.yaw;
		dy -= 2 * PI * std::floor(dy / (2 * PI) + 0.5);
		q.rate += (dy / dt - q.rate) * a;
		if (q.air && !p.air) q.land = 1;
		q.land = std::max(0.0, q.land - dt / 0.36);
	}
	q.yaw = yaw; q.air = p.air;
	const double c = std::cos(yaw), n = std::sin(yaw), most = 0.17, fx = std::max(-most, std::min(most, (q.ax * c + q.ay * n) * 0.017)), fy = std::max(-most, std::min(most, (q.ay * c - q.ax * n) * 0.017));
	const double dip = (sq(q.vx) + sq(q.vy) > 9 ? 0.07 : 0.17) * std::sin(PI * std::sqrt(q.land)), hz = (s.at[HIP_L].z + s.at[HIP_R].z) * 0.5;
	if (!p.aim) s.look += std::max(-0.5, std::min(0.5, q.rate * 0.12));
	for (int i = 0; i < JOINTS; i++) if (i != KNEE_L && i != KNEE_R && i != FOOT_L && i != FOOT_R) {
		const double above = std::max(0.0, s.at[i].z - hz) * 1.6;
		s.at[i] = s.at[i] + V3{ fx * above + dip * above * 0.55, fy * above, -dip };
	}
	if (dip > 0.002) for (int i = 0; i < 2; i++) { V3 f = s.at[FOOT_L + i]; s.at[KNEE_L + i] = bend(s.at[HIP_L + i], f, 0.43, 0.43, { 1, i ? -0.25 : 0.25, 0 }); }
}
// On a slope and on stairs the ground is not level under both feet: each goes where its own piece of it is, the hips
// come down until the lower one arrives, and a shoe that stands takes the slope. All in the frame of the pose.
void AgentView::plant(const Person &p, const V3 &o, double yaw, double k, double dt, Skeleton &s) {
	Posture &q = postures[&p];
	double lift[2] = { 0, 0 }, tilt[2][2] = {};
	const bool may = ground && k > 0.2 && !p.air && !p.ride && !p.act && !((p.deed == ROLL || p.deed == CLIMB) && time - p.deed_at < p.deed_for) && p.state != P_SIT && p.state != P_KNEEL && level_at(o.x, o.y, o.z) < 2;
	const double c = std::cos(yaw), n = std::sin(yaw);
	if (may) for (int i = 0; i < 2; i++) {
		const V3 &f = s.at[FOOT_L + i];
		const double x = o.x + (f.x * c - f.y * n) * k, y = o.y + (f.x * n + f.y * c) * k;
		const double g = ground->height(x, y, o.z, 0.8);
		if (std::isnan(g) || std::fabs(g - o.z) > 0.42 * k) continue;
		lift[i] = (g - o.z) / k;
		const double d = 0.15 * k, a = ground->height(x + c * d, y + n * d, o.z, 0.8), b = ground->height(x - n * d, y + c * d, o.z, 0.8);
		if (std::isnan(a) || std::isnan(b)) continue;
		// Steps are level, and a kerb is no slope.
		const double u = (a - g) / d, v = (b - g) / d;
		if (std::fabs(u) + std::fabs(v) < 0.42) tilt[i][0] = u, tilt[i][1] = v;
	}
	const double b = dt > 0 && dt < 0.5 ? 1 - std::exp(-dt * 16) : 1;
	double low = 0;
	for (int i = 0; i < 2; i++) {
		q.lift[i] += (lift[i] - q.lift[i]) * b; low = std::min(low, q.lift[i]);
		for (int j = 0; j < 2; j++) q.tilt[i][j] += (tilt[i][j] - q.tilt[i][j]) * b;
	}
	q.drop += (low - q.drop) * b;
	if (!may || std::fabs(q.lift[0]) + std::fabs(q.lift[1]) + std::fabs(q.drop) < 0.004) return;
	for (int i = 0; i < JOINTS; i++) if (i != KNEE_L && i != KNEE_R && i != FOOT_L && i != FOOT_R) s.at[i].z += q.drop;
	for (int i = 0; i < 2; i++) {
		V3 f = s.at[FOOT_L + i];
		const double down = 1 - std::max(0.0, std::min(1.0, (f.z - 0.09) / 0.1));
		f.z += q.lift[i];
		s.at[KNEE_L + i] = bend(s.at[HIP_L + i], f, 0.43, 0.43, { 1, i ? -0.25 : 0.25, 0 });
		s.at[FOOT_L + i] = f;
		s.sole[i] = (s.sole[i] + V3{ -q.tilt[i][0], -q.tilt[i][1], 0 } * down).unit();
	}
}
bool AgentView::near(double x, double y, double pad) const { return cull_r <= 0 || sq(x - cull_x) + sq(y - cull_y) <= sq(cull_r + pad); }
// Something with its feet at h, so tall: in the picture, or its shadow is.
bool AgentView::seen(double x, double y, double h, double tall, double pad) const {
	const double r = pad + slack, up = h + tall / 2, X = x + shade.x * tall, Y = up + shade.z * tall, Z = -y - shade.y * tall;
	for (const auto &q : frustum) if (q[0] * x + q[1] * up - q[2] * y > q[3] + r && q[0] * X + q[1] * Y + q[2] * Z > q[3] + r) return false;
	return true;
}
int AgentView::level_at(double x, double y, double h) const {
	const double d2 = sq(x - eye.x) + sq(y - eye.y) + sq(h - eye.z), f2 = sq(fine * std::max(0.3, size));
	return d2 < f2 ? 0 : d2 < f2 * 9 ? 1 : d2 < f2 * 64 ? 2 : 3;
}
void AgentView::push(Pool p, const Mat34 &m, const float *c, float a, const float *custom) {
	const int l = std::min(level, levels[p]);
	auto &d = (l ? more[l - 1] : pools)[p].data;
	const size_t at = d.size();
	d.resize(at + STRIDE);
	float *o = &d[at];
	for (int i = 0; i < 12; i++) o[i] = m.m[i];
	o[12] = c[0]; o[13] = c[1]; o[14] = c[2]; o[15] = a;
	for (int i = 0; i < 4; i++) o[16 + i] = custom ? custom[i] : 0;
	if (casting && int(p) < CASTERS) { auto &c2 = cast[p].data; const size_t e = c2.size(); c2.resize(e + STRIDE); std::copy_n(&d[at], size_t(STRIDE), &c2[e]); }
}

// Floor, seats, dashboard and the far side, as shaders/body.gdshader imagines them behind the glass.
static const float BARE[4] = { -1, -1, -1, -1 };
void AgentView::inside(const Body &v, const DoorShape &D, const Mat34 &frame, int side) {
	const float s = float(side), grey[3] = { 1, 1, 1 }, leather[3] = { 2.6f, 2.3f, 2.0f }, light[3] = { 0.62f, 0.64f, 0.62f }, floor[3] = { 0.2f, 0.21f, 0.22f };
	auto box = [&](const float *c, float x, float y, float z, float sx, float sy, float sz) { push(P_DARK, mul(frame, box_at(x, y, z, sx, sy, sz)), c, 25, BARE); };
	if (D.half > 0) {
		// A lit room to stand in.
		auto wall = [&](const float *c, float x, float y, float z, float sx, float sy, float sz) { push(P_PAINT, mul(frame, box_at(x, y, z, sx, sy, sz)), c, 25, BARE); };
		const float end = fleet ? (v.type == VType::Bus ? 5.25f : 4.1f) : (v.type == VType::Bus ? 5.35f : 4.4f);        // the nose is round
		for (float x : { D.x0, D.x1 }) {
			const float a = std::max(-end, x - D.half - 0.42f), b = std::min(end, x + D.half + 0.42f), m = (a + b) / 2;
			wall(floor, m, D.y0 - 0.02f, 0, b - a, 0.05f, 2.2f); wall(light, m, 1.5f, -s * 1.02f, b - a, 2.2f, 0.05f);
			for (float e : { a, b }) wall(light, e, 1.5f, -s * 0.1f, 0.05f, 2.2f, 1.9f);
			box(leather, x, 1.35f, s * 0.35f, 0.045f, 1.9f, 0.045f);
		}
		return;
	}
	const float X = D.seat[0], Y = D.seat[1], w = D.seat[2] + 0.38f, low = D.y0 - 0.02f, top = std::min(D.belt, D.y1 - 0.75f);
	const bool cab = v.type == VType::Truck;                    // short, upright in front
	const float m = cab ? X : X + 0.35f, len = cab ? 1.7f : 1.9f;
	box(grey, m, low, 0, len, 0.05f, 2 * w); box(grey, m, (low + top) / 2, -s * w, len, top - low, 0.05f);
	for (int e : { -1, 1 }) { box(leather, X, Y - 0.08f, e * D.seat[2], 0.52f, 0.16f, 0.48f); box(leather, X - 0.3f, Y + 0.26f, e * D.seat[2], 0.15f, 0.62f, 0.46f); }
	box(grey, X + (cab ? 0.7f : 0.95f), Y + (cab ? -0.1f : 0.1f), 0, 0.34f, 0.3f, 1.4f); box(grey, X - 0.5f, (low + top) / 2, 0, 0.08f, top - low, 2 * w);
	if (!cab) { box(leather, X + 0.62f, Y + 0.22f, -D.seat[2], 0.03f, 0.34f, 0.34f); }
}
// Behind the other panels: the engine, the boot, the beam that the bumper sat on.
void AgentView::bay(const Body &v, const DoorShape &D, int layer, int i, const Mat34 &frame) {
	const float iron[3] = { 5, 5, 5.2f }, black[3] = { 1, 1, 1 }, oil[3] = { 2.2f, 2.1f, 1.9f }, red[3] = { 5, 0.8f, 0.5f };
	auto box = [&](const float *c, float x, float y, float z, float sx, float sy, float sz) { push(P_DARK, mul(frame, box_at(x, y, z, sx, sy, sz)), c, 25, BARE); };
	Panel q;
	if (!panel_of(layer, i, q)) return;
	const int hit = i == 0 || i == 4 ? (v.dents & 3) + (v.dents >> 2 & 3) : (v.dents >> 8 & 3) + (v.dents >> 10 & 3);
	const float crush = 0.11f * hit;
	if (i == 0) {
		const float a = q.hinge[0] - 0.04f, b = std::max(a + 0.3f, 2 * q.mid[0] - q.hinge[0] - crush), m = (a + b) / 2, l = b - a, y = q.mid[1] - 0.32f;
		box(black, m, y - 0.06f, 0, l, 0.05f, 1.45f);
		box(iron, m - 0.05f, y + 0.08f, 0, l * 0.55f, 0.24f, 0.44f); box(oil, m - 0.05f, y + 0.22f, 0, l * 0.42f, 0.05f, 0.2f);
		box(black, a, y + 0.1f, 0, 0.05f, 0.36f, 1.45f); box(oil, b - 0.05f, y + 0.06f, 0, 0.07f, 0.28f, 1.0f);
		box(oil, m + 0.12f, y + 0.09f, -0.52f, 0.2f, 0.2f, 0.26f); box(red, m + 0.12f, y + 0.2f, -0.58f, 0.04f, 0.03f, 0.04f);
		for (int e : { -1, 1 }) box(black, m, y + 0.08f, e * 0.72f, l, 0.3f, 0.04f);
	} else if (i == 3) {
		const float back = (layer == 6 || layer == 10 ? -2.6f : -2.2f) + crush, front = q.gate ? back + 0.75f : q.hinge[0] + 0.02f, m = (front + back) / 2, l = front - back, y = q.gate ? 0.6f : 0.56f, top = q.gate ? D.belt < 2 ? D.belt : 1.7f : 0.86f;
		box(oil, m, y, 0, l, 0.04f, 1.4f); box(black, front, (y + top) / 2, 0, 0.05f, top - y, 1.4f);
		for (int e : { -1, 1 }) box(black, m, (y + top) / 2, e * 0.7f, l, top - y, 0.04f);
	} else if (i > 3) {
		const float s = i == 4 ? 1.f : -1.f, x = q.mid[0] - s * (0.14f + crush);
		box(oil, x, q.mid[1], 0, 0.08f, 0.13f, 1.4f); box(black, x - s * 0.12f, q.mid[1] + 0.02f, 0, 0.06f, 0.32f, 1.5f);
	}
}
// The paint of Nocturne. Cars come in its colours (era "cars"); what is painted for its work is done here.
static uint32_t deco_coat(const Body &v) {
	static const uint32_t DARK[4] = { 0x1a1a1e, 0x701a1d, 0x22376e, 0x1a5a44 };
	if (v.service == 1) return 0xc9801c;
	if (v.service == 2) return 0x7a1414;
	if (v.type == VType::Tram) return DARK[1];
	return v.type == VType::Bus || v.type == VType::Truck ? DARK[(uint32_t(v.id) * 2654435761u >> 13) % 4] : v.color;
}
void AgentView::vehicle(const Body &body, double alpha) {
	casting = casters == 1 && &body == own;
	// The lamps of a car that is not in the picture may still shine into it.
	const bool shines = (night > 0.15 && (!body.lights_off || body.hazard) && !body.wreck) || body.siren;
	if (&body != own && !seen(body.x, body.y, body.h, body.H, body.L / 2 + 1 + (shines ? 40 : 0))) return;
	level = &body == own ? 0 : level_at(body.x, body.y, body.h + 0.7);
	if (body.type == VType::Trailer || body.type == VType::Caravan) return;      // scripts/game/trailers.gd
	const bool sleigh = body.type == VType::Heli && body.service == 9;          // scripts/game/magic.gd
	if ((body.type == VType::Heli && !sleigh) || !near(body.x, body.y, body.L)) return;      // helicopters: scripts/game/helis.gd
	if (sleigh || body.type == VType::Speedboat || body.type == VType::Rowboat) {
		// Boats: scripts/game/boats.gd. Here only who sits in them; a rower looks back.
		if (!body.rider) return;
		const bool row = body.type == VType::Rowboat;
		const float c = float(std::cos(body.roll)), s = float(std::sin(body.roll));
		Mat34 m = mul(basis(body.px, body.x, body.py, body.y, body.ph, body.h, body.pyaw, body.yaw, alpha, body.pitch, size), Mat34{ { 1, 0, 0, 0, 0, c, -s, 0, 0, s, c, 0 } });
		m = mul(m, row ? pose(0.1, 0, 0.1, PI, 0, 1) : sleigh ? pose(-2.7, 0, 0.34, 0, 0, 1) : pose(-0.42, -0.45, 0.16, 0, 0, 1));
		Person q;
		q.id = body.rider == 2 ? -1 : body.id; q.shirt = body.id & 7; q.shirt_hex = body.rider == 2 ? jacket : -1; q.ride = row ? 5 : 4; q.gait = body.gait;
		mounted(q, m, size);
		return;
	}
	// Built at full size and shrunk as a whole: wheels, bumpers and lights have fixed measures.
	Body v = body;
	const double k = body.rail ? 1 : size;
	v.L /= k; v.W /= k; v.H /= k;
	if (v.flat && !v.wreck) { v.h -= 0.06; v.ph -= 0.06; }
	const double pitch = v.ppitch + (v.pitch - v.ppitch) * alpha, scale = (1 - std::min(1.0, v.out / 1.2)) * k;
	Mat34 base = basis(v.px, v.x, v.py, v.y, v.ph, v.h, v.pyaw, v.yaw, alpha, pitch, scale);
	if (v.curved && alpha < 1) {
		// Ten ticks a second, joined by straight lines, show as a tremble: a curve that keeps the speed at both ends.
		const double a = alpha, a2 = a * a, a3 = a2 * a, h1 = 3 * a2 - 2 * a3, h2 = a3 - 2 * a2 + a, h3 = a3 - a2;
		const double far = 3 * std::hypot(v.x - v.px, v.y - v.py), t0 = std::hypot(v.ptx, v.pty), t1 = std::hypot(v.tx, v.ty);
		const double k0 = h2 * (t0 > far ? far / t0 : 1), k1 = h3 * (t1 > far ? far / t1 : 1);        // braking to a stop: not beyond and back
		base.m[3] = float(v.px + (v.x - v.px) * h1 + v.ptx * k0 + v.tx * k1);
		base.m[11] = -float(v.py + (v.y - v.py) * h1 + v.pty * k0 + v.ty * k1);
	}
	const bool slim = two_wheeled(v.type), springs = !slim && !v.only && !v.rail && !v.wreck && v.type != VType::Tank;
	if (v.roll != 0 && !springs && !v.only) { const float c = float(std::cos(v.roll)), s = float(std::sin(v.roll)); base = mul(base, Mat34{ { 1, 0, 0, 0, 0, c, -s, 0, 0, s, c, 0 } }); }
	double dirt, rust;
	wear_of(v, dirt, rust);
	// Both in one number: twentieths of dirt before the point, rust after it.
	const float wear = float(std::floor(dirt * 20) + std::min(rust, 0.99));
	const Rgb white{ { 1, 1, 1 } }, sem = hex(semantic_of(v.type));
	const bool phase = steady || int(std::floor(time * 3.5 + (v.id & 3) * 0.25)) % 2 == 0;
	Mat34 turret{};
	if (v.turret_yaw != 0) turret = mul(base, mul(mul(box_at(-0.4f, 0, 0, 1, 1, 1), pose(0, 0, 0, v.turret_yaw, 0, 1)), box_at(0.4f, 0, 0, 1, 1, 1)));
	double dyaw = v.yaw - v.pyaw;
	if (dyaw > PI) dyaw -= 2 * PI; else if (dyaw < -PI) dyaw += 2 * PI;
	static const Motion STILL{};
	if (v.only) { const float c = float(std::cos(v.roll)), q = float(std::sin(v.roll)); base = mul(base, Mat34{ { 1, 0, 0, 0, 0, c, -q, 0, 0, q, c, 0 } }); }
	const Motion &m = v.only || v.id < -1000000 || semantic ? STILL : follow(body, base.m[3], -base.m[11], v.pyaw + dyaw * alpha, v.L * 0.6);
	const Mat34 floor = base;
	const bool floats = hover > 0 && springs && !semantic;
	if (floats) {
		// Up when somebody is in it, down on the ground when left alone; the rear follows the bend like a boat's.
		const bool used = v.rider || &body == own || v.siren || std::fabs(v.v) > 0.3;
		if (v.id >= -1000000) { Motion &r = motions[&body]; const double dt = std::min(0.1, std::max(0.0, time - r.risen)); r.risen = time; r.rise += ((used ? 1.0 : 0.12) - r.rise) * (1 - std::exp(-dt / 0.45)); }
		base = mul(base, box_at(0, float(hover * m.rise + (used ? 0.035 * std::sin(time * 2.3 + v.id) : 0)), 0, 1, 1, 1));
	}
	if (floats && m.rise > 0.3) {
		const float k = float(m.rise) * (0.35f + 0.65f * float(night)), c[3] = { under[0] * k, under[1] * k, under[2] * k };
		push(P_GLOW, mul(floor, box_at(0, 0.08f, 0, float(v.L) * 1.35f, 1, float(v.W) * 2.3f)), c);
	}
	// What sits on the springs.
	Mat34 sprung = base;
	if (springs) {
		const float a = float(v.roll != 0 ? v.roll : m.lean), c = std::cos(a), s = std::sin(a), up = 0.35f, d = float(m.dive * (1 - 0.6 * std::min(1.0, std::fabs(pitch) / 0.05)));
		sprung = mul(base, mul(box_at(0, up, 0, 1, 1, 1), mul(Mat34{ { 1, 0, 0, 0, 0, c, -s, 0, 0, s, c, 0 } }, rot_z(0, 0, 0, d, 1, 1, 1))));
		sprung = mul(sprung, box_at(0, -up, 0, 1, 1, 1));
	}
	const bool duty = painted && !fleet && (v.police || v.ambulance || v.service == 2);
	const int tone = fleet ? int(Red) : v.police ? tone_police : tone_others;
	const bool blind[2] = { (v.dents & 3) > 1, (v.dents >> 2 & 3) > 1 };              // headlamps, left and right
	const bool flash = v.hazard && !v.wreck, lamps_on = flash || (night > 0.3 && !v.lights_off && !v.wreck);
	const float tail = v.wreck ? 0.f : v.brake || flash ? 1.f : lamps_on ? 0.45f : 0.f, head = lamps_on ? 1.f : 0.f, blink = flash ? 1.5f : !v.wreck && m.blinks && std::fmod(time * 1.5, 1.0) < 0.5 ? float(m.blinks) : 0.f;
	parts.clear();
	vehicle_shape(v, parts);
	static const Pool POOL[] = { P_PAINT, P_GLASS, P_DARK, P_WHEEL, P_TAIL, P_HEAD, P_HOOP, P_ALLOY, P_BODY, P_TANK_HULL, P_TANK_TURRET };
	for (const VehiclePart &p : parts) {
		if (v.only && p.model < 0) continue;
		if (p.model >= 0) {
			const VehicleModel &M = model_of(p.model);
			// A last tram car is the first one turned round: its lamps are red.
			// A quarter more: there is a driver, body.gdshader shows them behind the glass.
			const bool manned = !v.wreck && !v.rail && (crew || &v == own || v.siren || std::fabs(v.v) > 0.3 || v.rider);
			// What stands open or came off is cut out of the body; a panel that still hangs there comes again by itself,
			// turned on its hinge. The code for that rides on the indicator, in fours: 10-30, 40-60 leaves so far apart on
			// the left, right; 64 and a bit per panel that is missing; 128 only this panel. The dents and the broken glass
			// ride on the lamps and the layer. shaders/doors.gdshaderinc takes all that apart again.
			const DoorShape &D = door_of(M.layer);
			const bool ajar = std::fabs(v.door) > 0.01 && !v.wreck;
			const int hand = !ajar ? 0 : (v.door > 0) != (p.sz < 0) ? 0 : 1;      // the tram that is turned round has its left on the right
			const float way = std::min(1.f, float(std::fabs(v.door)));
			int dents = v.rail ? 0 : v.dents, glass = v.rail ? 0 : v.glass, torn = v.rail || D.half > 0 ? 0 : v.torn;
			if (v.wreck) { for (int i = 0; i < 16; i += 2) if ((dents >> i & 3) < 2) dents = (dents & ~(3 << i)) | (1 + ((v.id >> (i / 2)) & 1)) << i; glass = 30; }
			const float lamp_t = v.rail ? 0.f : tail == 0.45f ? 0.5f : tail;
			// Warm and dry: the front windows are down and an elbow rests on the driver's. An eighth more tells the shader;
			// where the left one is broken there is nothing to wind down (and no such precision left in half a float).
			const bool lean = manned && !v.only && !semantic && !v.police && !v.ambulance && !v.wreck && v.type == VType::Car && air > 21 && rain < 0.05 && !(torn >> 2 & 3) && !(ajar && !hand) && (uint32_t(v.id + 5) * 2654435761u >> 11) % 4 == 0;
			float cells[4] = { (lean && !(glass & 8) ? 0.125f : 0.f) + (v.police ? 5.f : v.ambulance ? 10.f : float(M.layer)) + (duty ? 16.f : 0.f) + (manned && !v.only ? 0.25f : 0.f) + 32.f * (glass & 15),
				lamp_t + 2.f * ((dents >> 8 & 255) | (glass >> 4 & 1) << 8), (v.rail && p.sx < 0 ? -1.f : head) + 4.f * (dents & 255), blink };
			const int layer = v.police ? 5 : v.ambulance ? 10 : M.layer;
			const Rgb coat = semantic ? sem : fleet ? hex(deco_coat(v)) : hex(v.type == VType::Truck && v.service != 2 ? 0xd0d0d0 : v.color);
			const Mat34 there = box_at(p.x, p.y, p.z, p.sx, p.sy, p.sz), whole = mul(sprung, there);
			const Pool body_pool = Pool(P_BODY + p.model);
			// The lining of a panel, on the side that looks in.
			auto lining = [&](int i, const Mat34 &at) {
				Panel q;
				if (!panel_of(layer, i, q)) return;
				const float crush = 0.1f * (i == 0 ? (dents & 3) + (dents >> 2 & 3) : (dents >> 8 & 3) + (dents >> 10 & 3));      // the box does not bend along
				if (i == 1 || i == 2) {
					const float top = std::min(D.belt, D.y1 - 0.75f) - 0.04f;
					push(P_DARK, mul(at, box_at((D.x0 + D.x1) / 2, (D.y0 + top) / 2, q.mid[2] * 0.94f, D.x1 - D.x0 - 0.06f, top - D.y0 - 0.04f, 0.05f)), white.c, 25, BARE);
				} else if (i == 0) push(P_DARK, mul(at, box_at(q.mid[0] - crush / 2, q.mid[1] - 0.05f, 0, std::fabs(q.mid[0] - q.hinge[0]) * 1.7f - crush, 0.03f, 1.2f)), white.c, 25, BARE);
				else if (i == 3 && !q.gate) push(P_DARK, mul(at, box_at(q.mid[0] + crush / 2, q.mid[1] - 0.04f, 0, std::max(0.05f, std::fabs(q.mid[0] - q.hinge[0]) * 1.7f - crush), 0.03f, 1.2f)), white.c, 25, BARE);
				else if (i == 3) push(P_DARK, mul(at, box_at((layer == 6 || layer == 10 ? -2.5f : -2.08f) + crush, 0.82f, 0, 0.04f, 0.3f, 1.2f)), white.c, 25, BARE);
			};
			if (v.only) {
				Panel q;
				if (!panel_of(layer, v.only - 1, q)) return;
				const Mat34 alone = mul(base, mul(box_at(p.x, 0, p.z, p.sx, p.sy, p.sz), box_at(-q.mid[0], -q.mid[1], -q.mid[2], 1, 1, 1)));
				cells[1] -= lamp_t; cells[2] = 4.f * (dents & 255); cells[3] = 4.f * float(128 + v.only - 1);
				push(body_pool, alone, coat.c, wear, cells);
				lining(v.only - 1, alone);
				return;
			}
			int holes = 0;
			for (int i = 0; i < 6; i++) { Panel q; if ((torn >> 2 * i & 3 || (ajar && i == 1 + hand)) && panel_of(layer, i, q)) holes |= 1 << i; }
			if (D.half > 0 && ajar) cells[3] += 4.f * ((hand ? 40.f : 10.f) + std::round(way * 20.f));
			else if (holes) cells[3] += 4.f * float(64 + holes);
			push(body_pool, whole, coat.c, wear, cells);
			if (D.half > 0) { if (ajar) inside(v, D, whole, hand ? 1 : -1); continue; }
			if (lean) {
				static const uint32_t TONES[] = { 0xe0b08c, 0xc98f68, 0x8a5a3c, 0xd9a684, 0x5a3a28 };
				const Rgb skin = hex(TONES[(uint32_t(v.id) * 2246822519u >> 9) % 5]);
				const float side = fleet ? -0.69f : -0.90f * (layer == 3 ? 1.02f : 1.f), sill = D.belt + 0.045f, x = std::max(D.seat[0] + 0.02f, D.x0 + 0.12f), tap = 0.012f * std::max(0.f, std::sin(float(time) * 9.f + v.id));
				push(P_BALL, mul(whole, mul(box_at(x + 0.02f, sill + 0.02f, side + 0.09f, 1, 1, 1), box_at(0, 0, 0, 0.10f, 0.10f, 0.30f))), skin.c);
				push(P_BALL, mul(whole, rot_z(x + 0.16f, sill + 0.005f, side - 0.045f, -0.10f, 0.33f, 0.082f, 0.082f)), skin.c);
				push(P_BALL, mul(whole, rot_z(x + 0.34f, sill - 0.02f + tap, side - 0.05f, -0.25f, 0.13f, 0.04f, 0.09f)), skin.c);
			}
			const float speed = float(std::fabs(m.v)), shake = std::min(1.f, speed / 9);
			for (int i = 0; i < 6; i++) {
				if (!(holes >> i & 1)) continue;
				Panel q;
				panel_of(layer, i, q);
				if (i == 1 || i == 2) inside(v, D, whole, i == 2 ? 1 : -1); else bay(v, D, layer, i, whole);
				const int state = torn >> 2 * i & 3;
				if (state >= 2) continue;
				Mat34 turn;
				const float flutter = std::sin(float(time) * (13.f + i) + float(v.id % 7));
				if (i == 0) turn = rot_z(0, 0, 0, 0.1f + std::min(0.75f, std::max(0.f, float(m.v) - 5) * 0.034f) + 0.035f * shake * flutter, 1, 1, 1);
				else if (i == 3) turn = rot_z(0, 0, 0, -(0.24f + float(m.dive) * 3 + 0.05f * shake * flutter), 1, 1, 1);
				else if (i < 3) {
					const float s = i == 2 ? 1.f : -1.f;
					// It swings out in bends and when braking, and hangs a little.
					float a = ajar && i == 1 + hand ? way * 1.15f : 0;
					if (state) a = std::max(a, std::min(1.15f, std::max(0.12f, 0.36f + float(m.acc) * -0.04f + s * float(m.rate) * 0.45f + 0.07f * shake * flutter)));
					turn = mul(pose(0, 0, 0, s * a, 0, 1), rot_z(0, 0, 0, state ? 0.06f : 0, 1, 1, 1));
				} else {
					const float s = v.id & 1 ? 1.f : -1.f, a = s * (0.2f + 0.03f * shake * flutter);
					q.hinge[2] *= s;
					turn = Mat34{ { 1, 0, 0, 0, 0, std::cos(a), -std::sin(a), 0, 0, std::sin(a), std::cos(a), 0 } };
				}
				const Mat34 leaf = mul(whole, mul(mul(box_at(q.hinge[0], q.hinge[1], q.hinge[2], 1, 1, 1), turn), box_at(-q.hinge[0], -q.hinge[1], -q.hinge[2], 1, 1, 1)));
				const float keep = cells[3];
				cells[3] = blink + 4.f * float(128 + i);
				push(body_pool, leaf, coat.c, wear, cells);
				cells[3] = keep;
				lining(i, leaf);
			}
			continue;
		}
		if (p.role != VehiclePart::Still) {
			if (floats) {
				// Where the wheels were, rotors lie flat in a ring; what the arches would show is closed.
				const float r = p.sx * 0.98f, z = p.z * 0.86f, y = 0.27f;
				{
					push(P_DARK, mul(sprung, box_at(p.x, y + 0.13f, z, r, 0.2f, 0.36f)), hex(0x15171c).c, 1, BARE);
				}
				const float rim[4] = { 0, 0, 0, 0 };
				push(POOL[p.mat], mul(sprung, mul(box_at(p.x, y, z, 1, 1, 1), mul(Mat34{ { 1, 0, 0, 0, 0, 0, 1, 0, 0, -1, 0, 0 } }, mul(rot_z(0, 0, 0, float(std::fmod(time * 9 * m.rise + p.x, 2 * PI)), 1, 1, 1), box_at(0, 0, 0, p.sx * 0.92f, p.sy * 0.92f, p.sz * 0.7f))))), v.wreck ? hex(0x303030).c : white.c, 1, rim);
				continue;
			}
			// Wheels show their outside, turn, and in front steer.
			const double a = -m.spin / (p.sy / 2), side = p.z < 0 ? PI : 0;
			const Mat34 w = mul(mul(mul(box_at(p.x, p.y, p.z, 1, 1, 1), pose(0, 0, 0, p.role == VehiclePart::Steers ? m.steer : 0, 0, 1)), rot_z(0, 0, 0, float(std::fmod(a, 2 * PI)), 1, 1, 1)), mul(pose(0, 0, 0, side, 0, 1), box_at(0, 0, 0, p.sx, p.sy, p.sz)));
			const uint32_t h = uint32_t(v.id + 7) * 2654435761u;
			const float rim[4] = { p.mat != VehiclePart::Alloy ? 0.f : fleet ? 3.f : float((h >> 9) % 4), 0, 0, 0 };
			push(POOL[p.mat], mul(base, w), semantic ? sem.c : v.wreck ? hex(0x303030).c : white.c, 1, rim);
			continue;
		}
		const Pool pool = POOL[p.mat];
		if (pool == P_TANK_HULL || pool == P_TANK_TURRET) {
			// How far its tracks have run, and its lamps (shaders/tank.gdshader).
			const float say[4] = { float(std::fmod(m.spin, 170.0)), head, tail == 0.45f ? 0.5f : tail, 0 };
			const Mat34 there = box_at(p.x, p.y, p.z, p.sx, p.sy, p.sz);
			push(pool, mul(p.turret && v.turret_yaw != 0 ? turret : sprung, there), (semantic ? sem : hex(v.color)).c, wear, say);
			continue;
		}
		const bool skinned = pool == P_PAINT || pool == P_DARK;
		Rgb c = white;
		if (semantic) c = sem;
		else if (v.wreck && pool != P_WHEEL && pool != P_HOOP && !skinned) c = hex(0x141414);
		else if (pool == P_PAINT) {
			if (p.slot == VehiclePart::Cargo) c = hex(v.type == VType::Truck ? v.color : v.rail ? 0xa9aeb3 : 0xe8e8e8);
			else c = hex(v.type == VType::Truck && v.service != 2 ? 0xd0d0d0 : v.color);
		} else if (p.slot == VehiclePart::SirenL || p.slot == VehiclePart::SirenR) {
			const bool left = p.slot == VehiclePart::SirenL, on = v.siren && (steady || phase == left);
			c = tone == Red || (tone == RedBlue && !left) ? hex(on ? 0xff3030 : 0x3a1010) : hex(on ? 0x3060ff : 0x10183a);
		}
		else if (p.slot == VehiclePart::Sign && fleet) c = hex(night > 0.3 && !v.lights_off ? 0xffe4a8 : 0xcdbb92);
		else if (p.slot == VehiclePart::Sign) c = hex(night > 0.3 && !v.lights_off ? 0xffd040 : 0xf2c81e);
		else if (pool == P_TAIL) c = hex(v.brake ? (night > 0.3 ? 0xff5040 : 0xff1a10) : night > 0.3 && !v.lights_off ? 0xc8140c : 0x5a0f0c);
		else if (pool == P_HEAD) c = hex(0xfff4d6);
		// The body of a fire engine: past the atlas, the sheet of the country.
		static const float ENGINE[4] = { 8192, 8192, 8192, 8192 };
		const bool engine = duty && v.service == 2 && p.slot == VehiclePart::Cargo;
		push(pool, mul(p.turret && v.turret_yaw != 0 ? turret : sprung, p.tilt != 0 ? rot_z(p.x, p.y, p.z, p.tilt, p.sx, p.sy, p.sz) : box_at(p.x, p.y, p.z, p.sx, p.sy, p.sz)), c.c, skinned ? wear : 1, engine ? ENGINE : p.cells);
	}
	if (slim && v.rider) {
		Person q;
		q.id = v.rider == 2 ? -1 : v.id; q.shirt = v.id & 7; q.shirt_hex = v.rider == 2 ? jacket : -1;
		q.ride = v.type == VType::Motorcycle ? 1 : v.type == VType::Bicycle ? 2 : 3; q.gait = v.gait;
		mounted(q, base, scale);
	}
	if (semantic) return;
	const float L = float(v.L), W = float(v.W);
	Mat34 sm = mul(floor, box_at(0, 0.08f, 0, L + 1.1f, 1, W + 1.1f));
	sm.m[3] += SHADOW_SHIFT; sm.m[11] += SHADOW_SHIFT;
	push(P_SHADOW, sm, white.c, casters + (&body == own) >= 2 && casters ? 0.6f : 1.f);      // darker where there is no other
	const float hw = slim ? 0.f : W / 2 - 0.3f;
	auto light = [&](Pool p, float x, float y, float z, float sx, float sz, float r, float g, float b) { const float c[3] = { r, g, b }; push(p, mul(base, box_at(x, y, z, sx, 1, sz)), c); };
	Lit l{};
	l.d2 = &body == own ? -1 : sq(body.x - cull_x) + sq(body.y - cull_y);
	const double cy = std::cos(body.yaw), sy = std::sin(body.yaw), hl = body.L / 2;
	const float mine = &body == own ? 1.f : 0.f;
	auto real = [&](LightKind kind, double fwd, double up, double range) { return std::array<float, LIGHT_STRIDE>{ float(kind), float(body.x + cy * fwd), float(body.y + sy * fwd), float(body.h + std::sin(body.pitch) * fwd + up), float(body.yaw), float(slim ? 0.04 * k : body.W / 2 - 0.3 * k), float(range), mine }; };
	auto put = [](float *to, const std::array<float, LIGHT_STRIDE> &a) { std::copy(a.begin(), a.end(), to); };
	if (night > 0.15 && (!v.lights_off || v.hazard) && !v.wreck && !(blind[0] && blind[1])) {
		// The little lamps of bicycles and e-scooters light nothing but themselves.
		const bool little = v.type >= VType::Bicycle && &body != own;
		l.head = !little;
		const float len = v.rail ? 36.f : v.type == VType::Bus || v.type == VType::Truck ? 30.f : v.type == VType::Tank ? 22.f : v.type >= VType::Bicycle ? 14.f : 26.f;
		l.beam = mul(floor, box_at(L / 2 + len / 2 - 0.4f, 0.07f, 0, len, 1, std::max(10.f, W * 6.f)));
		put(l.real[0], real(L_HEAD, hl - 0.1, 0.7 * k, len * 1.6));
		put(l.real[1], real(v.brake ? L_BRAKE : L_TAIL, -hl - 0.35, 0.7 * k, v.brake ? 6.5 : 4));
		if (little) { light(P_GLARE, L / 2, 0.9f, 0, 0.7f, 0.7f, 1.6f, 1.5f, 1.3f); light(P_GLARE, -L / 2, 0.5f, 0, 0.5f, 0.5f, 1.4f, 0.1f, 0.05f); }
		else for (int sd : { -1, 1 }) {
			if (slim && sd < 0) continue;
			if (fleet && v.L > 9.5) { if (sd > 0) light(P_GLARE, L / 2 + 0.25f, 1.02f, 0, 1.9f, 1.9f, 2.4f, 2.1f, 1.6f); }      // one lamp in the middle
			else if (!blind[sd > 0]) light(P_GLARE, L / 2 + 0.25f, 0.75f, sd * hw, 1.5f, 1.5f, 2.2f, 2.0f, 1.6f);
			const float low = fleet && v.type == VType::Car ? 0.64f : 0.85f;
			if (v.brake) light(P_GLARE, -L / 2 - 0.1f, low, sd * hw, 0.8f, 0.8f, 2.6f, 0.18f, 0.08f);
			else light(P_GLARE, -L / 2 - 0.1f, low, sd * hw, 0.8f, 0.8f, 1.2f, 0.08f, 0.04f);
		}
		l.glow = mul(floor, box_at(-L / 2 - 1.1f, 0.06f, 0, 3.4f, 1, W * 1.6f));
		const float g[2][3] = { { 0.36f, 0.025f, 0.015f }, { 0.9f, 0.06f, 0.03f } };
		std::copy(g[v.brake ? 1 : 0], g[v.brake ? 1 : 0] + 3, l.glow_rgb);
	}
	// Police lights: red and blue light thrown around the car while the siren is on (the
	// materials fade with the night).
	if (v.siren && !v.wreck) {
		const float k = float(0.35 + 0.65 * night), H = float(v.H);
		l.wail = true;
		l.siren = mul(floor, box_at(0, 0.06f, phase ? -1.2f : 1.2f, 13, 1, 13));
		const float c[2][3] = { { 1.6f * k, 0.12f * k, 0.12f * k }, { 0.25f * k, 0.4f * k, 1.6f * k } };
		const bool blue = tone == Blue || (tone == RedBlue && phase);
		std::copy(c[blue], c[blue] + 3, l.siren_rgb);
		put(l.wailing, real(blue ? L_BLUE : L_RED, 0, body.H + 0.7, 17));
		if (blue) light(P_GLARE, 0, H + 0.15f, phase ? -0.35f : 0.35f, 2.2f, 2.2f, 0.6f, 0.9f, 3);
		else light(P_GLARE, 0, H + 0.15f, fleet ? 0.f : phase ? -0.35f : 0.35f, 2.2f, 2.2f, 3, 0.3f, 0.3f);
	}
	if (l.head || l.wail) lit.push_back(l);
}

namespace {
// Eyelids: now and then down for a moment.
double blink_of(int id, double time) {
	const double every = 3.1 + (uint32_t(id) * 7919u % 17) * 0.17, t = std::fmod(time + (uint32_t(id) * 104729u % 97) * 0.13, every);
	return t < 0.16 ? std::sin(PI * t / 0.16) : 0;
}
uint32_t looks_of(const Person &p) { return uint32_t(p.id + 7) * 2654435761u; }
bool has_umbrella(const Person &p, double rain) { return rain > 0.15 && p.id >= 0 && p.state != P_SIT && !p.aim && !p.ride && (looks_of(p) >> 5) % 100 < 45; }
} // namespace

// On two wheels: the pose in the frame of the vehicle, leaning with it. k: its scale.
void AgentView::mounted(const Person &p, const Mat34 &base, double k) {
	if (k < 0.01) return;
	Skeleton q = pose_of(p, 0, time);
	const float *m = base.m;
	auto turn = [&](const V3 &v) { const double x = v.x, y = v.z, z = -v.y; return V3{ m[0] * x + m[1] * y + m[2] * z, -(m[8] * x + m[9] * y + m[10] * z), m[4] * x + m[5] * y + m[6] * z }; };
	const V3 o{ m[3], -m[11], m[7] };
	V3 at[JOINTS], sole[2] = { turn(q.sole[0]).unit(), turn(q.sole[1]).unit() };
	for (int i = 0; i < JOINTS; i++) at[i] = o + turn(q.at[i]);
	Person r = p;
	r.size = k; r.scale = 1;
	dress(r, at, sole, o, false, q);
}
void AgentView::person(const Person &p, double alpha, double ox, double oy) {
	casting = false;
	if (!near(p.x, p.y, 0) || (p.id != -1 && !seen(p.x + ox, p.y + oy, p.h, 1.9 * p.size, 1.2))) return;
	if (p.ride == 3) {
		Body b;
		b.type = VType::Scooter; b.id = -2000000 - (p.id & 1023); b.color = scooter_colour(p.id);
		b.L = 1.15 * size; b.W = 0.5 * size; b.H = 1.15 * size;
		b.x = p.x + ox; b.y = p.y + oy; b.h = p.h; b.yaw = p.yaw; b.px = p.px + ox; b.py = p.py + oy; b.ph = p.ph; b.pyaw = p.pyaw;
		b.out = 1.2 * (1 - p.scale); b.gait = p.gait;
		vehicle(b, alpha);
		if (p.scale < 0.05) return;
		double dy = p.yaw - p.pyaw;
		if (dy > PI) dy -= 2 * PI; else if (dy < -PI) dy += 2 * PI;
		mounted(p, pose(b.px + (b.x - b.px) * alpha, b.py + (b.y - b.py) * alpha, b.ph + (b.h - b.ph) * alpha, p.pyaw + dy * alpha, 0, p.scale * size), p.scale * size);
		return;
	}
	double dy = p.yaw - p.pyaw;
	if (dy > PI) dy -= 2 * PI; else if (dy < -PI) dy += 2 * PI;
	const double yaw = p.pyaw + dy * alpha, c = std::cos(yaw), s = std::sin(yaw), k = p.size;
	// Benches keep their height, whoever sits on them.
	const V3 o{ p.px + (p.x - p.px) * alpha + ox, p.py + (p.y - p.py) * alpha + oy, p.ph + (p.h - p.ph) * alpha + (p.state == P_SIT ? 0.47 * (1 - size) : 0) };
	// The simulation steps ten times a second: how far tells who runs.
	const double pace = std::max(p.pace, std::min(1.0, std::max(0.0, jhypot(p.x - p.px, p.y - p.py) * 10 - 2) / 2.5));
	const bool umbrella = has_umbrella(p, rain) && !santa(p);
	// Between two steps the legs move on too.
	const double gone = alpha < 1 && p.id >= 0 ? jhypot(p.x - p.px, p.y - p.py) : 0;
	Person now = p;
	if (gone < 1) now.gait -= (1 - alpha) * gone * stride_rate(pace, p.motion) / std::max(0.1, p.size);
	// Drawn, not filmed: a pose stays for a twelfth of a stride or of a second. Where they are does not jump.
	if (held) now.gait = std::floor(now.gait * (6 / PI)) * (PI / 6);
	Skeleton q = pose_of(now, pace, held ? std::floor(time * 12) / 12 : time, umbrella);
	const auto before = postures.find(&p);
	const double dt = before == postures.end() ? 0 : time - before->second.t;
	blend(p, o.x, o.y, yaw, q);
	plant(p, o, yaw, k, dt, q);
	auto turn = [&](const V3 &v) { return V3{ v.x * c - v.y * s, v.x * s + v.y * c, v.z }; };
	V3 at[JOINTS], sole[2] = { turn(q.sole[0]), turn(q.sole[1]) };
	for (V3 &v : q.palm) v = turn(v);
	for (int i = 0; i < JOINTS; i++) at[i] = o + turn(q.at[i]) * k;
	q.tool = turn(q.tool);
	dress(p, at, sole, o, umbrella, q);
	if (p.id == -1) grip[1] = q.tool;
}
void AgentView::limp(const Person &p, const Ragdoll &r) {
	const V3 mid = r.centre();
	if (!near(mid.x, mid.y, 1) || (p.id != -1 && !seen(mid.x, mid.y, mid.z - 0.5, 1, 1.5))) return;
	const V3 sole[2] = { r.sole(0), r.sole(1) };
	Skeleton q;
	q.jaw = 0.22; q.brow = 0.3; q.tool = { 0, 0, 0 };       // whoever falls lets go
	q.toe[0] = q.toe[1] = r.up || r.rising ? 0 : 0.1;
	if (r.up || r.rising) {
		// Who finds their balance goes on from here, not from the pose before.
		const V3 o = r.stands();
		const double c = std::cos(p.yaw), s = std::sin(p.yaw), k = 1 / std::max(0.1, p.size);
		Posture &w = postures[&p];
		for (int i = 0; i < JOINTS; i++) { const V3 d = (r.at[i] - o) * k; w.shown.at[i] = V3{ d.x * c + d.y * s, d.y * c - d.x * s, d.z }; }
		w.shown.sole[0] = w.shown.sole[1] = { 0, 0, 1 };
		w.x = o.x; w.y = o.y; w.t = time; w.yaw = p.yaw; w.key = -5; w.seen = frame; w.vx = w.vy = w.ax = w.ay = w.rate = 0;
	}
	down = true; dress(p, r.at, sole, mid - V3{ 0, 0, 0.12 }, false, q); down = false;
}

// Draws a person around the given joints. `foot`: the point they shrink to when they fade; q: what
// else the pose says (fingers, toes, head).
void AgentView::dress(const Person &p, const V3 *at, const V3 *sole, const V3 &foot, bool umbrella, const Skeleton &q) {
	const Rgb one = hex(p.ride ? 0xff0000 : 0xdc143c);        // riders are a class of their own
	const uint32_t h = looks_of(p), h2 = (h ^ (h >> 15)) * 0x85ebca6bu, h3 = (h2 ^ (h2 >> 13)) * 0xc2b2ae35u;
	auto some = [](uint32_t v, int from, int n) { return int((v >> from) % uint32_t(n)); };
	auto part = [](uint32_t v, int from) { return ((v >> from) & 31) / 31.0; };
	// The player always wears their own jacket, officers uniform and cap.
	const bool you = p.id == -1, uniform = p.id < 0 && p.shirt_hex == 0x22345e;
	const int fancy = you ? costume : costume_of(p);
	const bool claus = fancy == C_SANTA, fireman = p.id < 0 && p.shirt_hex == 0x2a2c33, medical = p.id < 0 && p.shirt_hex == 0xe0561f;
	const Outfit *out = uniform ? &police : fireman ? &fire : medical ? &medic : nullptr;
	const bool she = woman(p), bony = fancy == C_SKELETON, sheet = fancy == C_GHOST, furry = fancy == C_BUNNY, bird = fancy == C_TURKEY, folk = fancy == C_TRACHT, robe = fancy == C_WITCH || sheet, pious = fancy == C_PILGRIM;
	const bool whole = bony || robe || furry || bird || fancy == C_DEVIL || fancy == C_CLOWN || fancy == C_JESTER;      // dressed from head to foot
	const double age = you || out ? 0.2 : part(h3, 3);       // over 0.8: grey
	const bool grey = age > 0.8;
	const float soot = semantic ? 0.f : float(std::min(1.0, std::max(0.0, p.burnt)));
	auto col = [&](uint32_t c) { return semantic ? one : hex(c); };
	auto sooty = [&](Rgb c) { const Rgb coal = hex(0x15110f); if (!semantic) for (int i = 0; i < 3; i++) c.c[i] += (coal.c[i] - c.c[i]) * soot; return c; };
	static const uint32_t HAIR[] = { 0x1a1310, 0x2a1d14, 0x3d2817, 0x6b4426, 0x8a5f35, 0xb98f55, 0x121212, 0x7a3a1c, 0x54301c, 0xd0ad72 }, GREY[] = { 0x8f8d88, 0xb5b3ae, 0x6f6c68, 0xd6d3cc }, ODD[] = { 0x2e4f86, 0x9c2f5c, 0x2f7a5a },
		BAGS[] = { 0x3b2a1e, 0x1d1f24, 0x8a2f2f, 0xc9b48a }, BROLLY[] = { 0x16181c, 0x20304e, 0x7a1f24, 0x3c5a48, 0xc8b23a, 0x5a5d63 }, COATS[] = { 0x1f2a44, 0x2b2c30, 0x8f6d43, 0x5b1f26, 0x3d4630, 0x14151a, 0x6b6e73, 0x274a4e, 0x7c2320, 0x4a3a2c }, FRAMES[] = { 0x17181a, 0x5a3a22, 0x8a8d92, 0x7a2326, 0xb08a3a }, SHOES[] = { 0xe4e2dc, 0x1a1a1c, 0x4a2f1e, 0x7a4a28, 0x26262a, 0xc8c6c0, 0x8a2f2a, 0x33415c }, CAPS[] = { 0x1d2430, 0x7a2226, 0x3c4a34, 0xb9a27a, 0x2a2a2c, 0x35557d };
	// What they wear: 0 T-shirt, 1 shirt, 2 open shirt, 3 hooded jumper, 4 printed T-shirt, 5 jacket, 6 coat, 7 knitted
	// for the air they came out into; some feel it more than others.
	auto [seen_, fresh] = felt.try_emplace(p.id, Felt{ air, frame });
	if (frame - seen_->second.seen > 60) seen_->second.air = air;
	seen_->second.seen = frame;
	const double feels = seen_->second.air + (you || out ? 0 : 8 * part(h ^ h3, 13) - 4 - (grey ? 2 : 0));
	const bool hot = feels >= 23, mild = feels >= 15, cool = !mild, cold = feels < 7;
	static const int HOT[] = { 0, 4, 0, 4, 1, 0, 1, 4 }, MILD[] = { 0, 1, 2, 3, 4, 5, 1, 7 }, COOL[] = { 2, 3, 3, 5, 5, 6, 7, 5 }, COLD[] = { 6, 6, 5, 5, 5, 6, 5, 3 };
	const auto of = known.find(p.id);
	static const Look NOBODY;
	const Look &me = of == known.end() || fancy || uniform ? NOBODY : of->second;      // somebody of the story
	// Nocturne. Who they are: 1 a worker, 2 in hat and coat, 3 a porter; 4 a gown, 5 a coat with fur, 6 a long skirt.
	const bool then = dress_as == 1 && fancy == C_NONE;
	uint32_t h5 = (h ^ (h >> 11)) * 0x9e3779b1u; h5 ^= h5 >> 15;
	if (seen_->second.rich < 0) { seen_->second.rich = std::max(0.0, 1.1 - std::hypot(at[HEAD].x, at[HEAD].y) / std::max(1.0, reach)); seen_->second.late = evening; }
	const double rich = seen_->second.rich + 0.6 * (part(h5, 3) - 0.5);
	const int role = !then || p.id < 0 || me.face >= 0 || out ? 0 : she ? (rich > 0.5 ? (seen_->second.late > part(h5, 8) * 1.4 && !p.ride ? 4 : 5) : 6) : rich < 0.35 ? 1 : some(h5, 8, 16) == 0 ? 3 : 2;
	static const int ROLE_TOP[] = { 0, 1, 6, 6, 0, 6, 1 }, ROLE_HOT[] = { 0, 1, 1, 6, 0, 1, 1 };
	const int top = role ? (role == 1 && (cold || (cool && some(h5, 12, 2))) ? 5 : role == 6 && cool && some(h5, 12, 3) ? 6 : hot ? ROLE_HOT[role] : ROLE_TOP[role]) : then && you ? (hot ? 1 : 6) : me.top >= 0 && !(me.top >= 5 && hot) ? me.top : claus || fireman || robe || pious ? 6 : folk ? 1 : whole ? 7 : you ? (feels >= 24 ? 0 : 5) : out ? (feels >= 24 ? 1 : 5) : (hot ? HOT : mild ? MILD : cool && !cold ? COOL : COLD)[some(h, 3, 8)];
	const bool puffer = !then && cold && top == 5 && !you && !out && me.top < 0, gloves = !claus && !whole && feels < 4 && (you || out || some(h2, 11, 4));
	const bool light = !claus && !fireman && (top == 0 || top == 4 || top == 1);
	const bool skirt = role ? role >= 4 && !p.ride : me.legs < 0 && ((folk && she && !p.ride) || (!whole && !folk && !pious && she && p.id >= 0 && !p.ride && some(h, 11, 12) % (cold ? 6 : 3) < (hot ? 2 : 1))), tights = skirt && (role || feels < 13), coat = (top == 6 && !claus && !fireman) || claus, shorts = !then && me.legs < 0 && !skirt && !whole && ((folk && !she) || (light && p.id >= 0 && feels > 17 && some(h2, 5, 5) < (hot ? 3 : 1)));
	const int legs = me.legs >= 0 ? me.legs : claus ? 1 : you ? 0 : out ? 3 : some(h, 8, 4);
	const double sleeve = role == 4 ? 0.06 : role && light ? (role == 1 ? 0.30 : 0.545) : light && (you || out || hot || ((top != 1 || some(h2, 9, 2)) && (top == 1 || some(h2, 12, 4) > 0))) ? (top == 1 ? 0.30 : she ? 0.13 : 0.19) : 0.545;
	Rgb shirt = hex(claus ? 0xb3141a : out ? out->top : p.shirt_hex >= 0 ? uint32_t(p.shirt_hex) : top == 6 || puffer ? pick(COATS, p.shirt + some(h2, 22, 3) * 4) : pick(SHIRTS, p.shirt)), trousers = hex(claus ? 0xb3141a : out ? out->legs : me.trousers >= 0 ? uint32_t(me.trousers) : you ? 0x2c3a55 : pick(TROUSERS, some(h2, 2, 10)));
	if (fancy > C_SANTA) {
		static const uint32_t BRIGHT[] = { 0xd8262f, 0xf2b91d, 0x2a7de1, 0x3fa34d, 0x8e44ad, 0xef6c1a }, BODICE[] = { 0x7a1f3c, 0x1f5a3c, 0x274a86, 0x5b2a6e };
		const uint32_t one_ = pick(BRIGHT, some(h2, 6, 6)), two = pick(BRIGHT, some(h2, 6, 6) + 2);
		switch (fancy) {
			case C_WITCH: shirt = hex(some(h2, 6, 2) ? 0x17131f : 0x3a1f55); trousers = hex(0x17131f); break;
			case C_SKELETON: shirt = trousers = hex(0x0d0d10); break;
			case C_GHOST: shirt = trousers = hex(0xe9ecee); break;
			case C_PUMPKIN: shirt = hex(0xd9691a); break;
			case C_DEVIL: shirt = trousers = hex(0xa80f16); break;
			case C_CLOWN: case C_JESTER: shirt = hex(one_); trousers = hex(two); break;
			case C_BUNNY: shirt = trousers = hex(some(h2, 6, 3) == 0 ? 0xe8a9bd : some(h2, 6, 3) == 1 ? 0xe9e6df : 0x9a7a5a); break;
			case C_TURKEY: shirt = hex(0x5a3218); trousers = hex(0xd99a2a); break;
			case C_TRACHT: shirt = hex(she ? pick(BODICE, some(h2, 6, 4)) : 0xeeeae0); trousers = hex(she ? pick(BODICE, some(h2, 6, 4) + 1) : 0x5a3a20); break;
			case C_PILGRIM: shirt = hex(0x1b1b20); trousers = hex(0x1b1b20); break;
		}
	}
	uint32_t hat_c = 0x1c1a22, fur_c = 0x4a3b34;
	if (role) {
		static const uint32_t CLOTH[] = { 0x2e2c3a, 0x454054, 0x5c4450, 0x6e5a48, 0x3d4860, 0x702c36, 0x9a7e58, 0x57555f }, GOWN[] = { 0x7a1f3c, 0x1f4f4a, 0x2c2a66, 0x8f7136, 0x2c2438, 0x5a2a58, 0x8a8494 }, WORK[] = { 0x6f6a60, 0x4f5a66, 0x7a5a46, 0x5b5f50 }, DENIM[] = { 0x24304a, 0x2f2c30, 0x3b3328 }, FUR[] = { 0x4a3b34, 0x2a2428, 0x8d8279, 0x6b4a34 };
		const uint32_t c = pick(CLOTH, some(h5, 14, 8)), low = pick(CLOTH, some(h5, 18, 8));
		if (role == 1) { shirt = hex(top == 5 ? c : pick(WORK, some(h5, 14, 4))); trousers = hex(pick(DENIM, some(h5, 18, 3))); hat_c = pick(CLOTH, some(h5, 21, 8)); }
		else if (role == 3) { shirt = trousers = hex(some(h5, 14, 2) ? 0x4d1a24 : 0x1f2a4a); hat_c = some(h5, 14, 2) ? 0x4d1a24 : 0x1f2a4a; }
		else if (role == 4) { shirt = trousers = hex(pick(GOWN, some(h5, 14, 7))); hat_c = 0x17151d; }
		else { shirt = hex(top == 1 ? (some(h5, 14, 2) ? 0xb9b2a6 : 0x8a8494) : c); trousers = hex(low); hat_c = some(h5, 21, 3) ? c : low; }
		fur_c = pick(FUR, some(h5, 24, 4));
	}
	static const uint32_t LEATHER[] = { 0x141214, 0x2a1a14, 0x1c1216, 0x3b2418, 0x141214 };
	if (then && you) for (float &c : shirt.c) c *= 0.22f;     // their own colour, in a darker cloth
	const Rgb skin = hex(sheet || bony ? 0xe9ecee : fancy == C_DEVIL ? 0xb0302a : fancy == C_CLOWN ? 0xf0e6e0 : me.skin >= 0 ? uint32_t(me.skin) : you ? 0xd9a684 : pick(SKIN, some(h3, 9, 10))), shoe = hex(whole ? 0x1a1a1e : claus ? 0x141416 : role || (then && you) ? pick(LEATHER, some(h5, 11, 5)) : you ? 0xe4e2dc : out ? 0x141416 : pick(SHOES, cold ? 1 + some(h2, 15, 8) % 4 : some(h2, 15, 8)));
	const int tone = some(h3, 9, 10);
	const bool dark = tone == 2 || tone >= 6;
	Rgb hair = hex(me.hair >= 0 ? uint32_t(me.hair) : you && !claus ? 0x33211a : grey ? pick(GREY, some(h2, 18, 4)) : some(h2, 21, 24) == 0 ? pick(ODD, some(h2, 27, 3)) : tone == 2 || tone >= 6 ? pick(HAIR, some(h2, 18, 2) * 6) : pick(HAIR, some(h2, 18, 10)));
	// Faces: 0-7 men, 8-15 women; the old ones are 2, 4 and 12, 15 (tools/paint-people.py).
	static const int YOUNG[2][6] = { { 0, 1, 3, 5, 6, 7 }, { 8, 9, 10, 11, 13, 14 } }, OLD[2][2] = { { 2, 4 }, { 12, 15 } };
	const int face = me.face >= 0 ? me.face : claus ? 4 : you ? 16 : age > 0.7 ? OLD[she][some(h3, 20, 2)] : YOUNG[she][some(h3, 20, 6)];
	// Hair: 0 short, 1 parted, 2 long, 3 bob, 4 bun, 5 pony tail, 6 curls, -1 none.
	// 7 pushed back over short sides, 8 combed back, 9 round, 10 a fringe, 11 only round the back.
	static const int MEN[] = { 0, 7, 1, 8, 6, -1, 0, 1, 7, 0 }, WOMEN[] = { 2, 10, 3, 4, 5, 5, 6, 3, 10, 2 };
	int cut = me.cut >= 0 ? me.cut : you ? 7 : she ? WOMEN[some(h3, 24, 10)] : MEN[some(h3, 24, 10)];
	if (me.cut < 0 && !you && cut >= 0) { if (dark && tone != 7 && some(h2, 13, 3) == 0) cut = 9; else if (grey && !she && some(h2, 13, 3) == 0) cut = 11; }
	if (role && she) { static const int THEN[] = { 3, 3, 4, 10, 6, 3, 4, 3 }; cut = THEN[some(h5, 9, 8)]; }
	else if (role && cut >= 0 && cut != 11) { static const int THEN[] = { 8, 1, 7, 8, 0, 8 }; cut = THEN[some(h5, 9, 6)]; }
	const bool beard = !she && !uniform && !whole && fancy != C_PUMPKIN && (claus || (!you && me.face < 0 && some(h3, 27, 4) == 0));
	const int extras = me.face >= 0 ? me.extras : you || claus || whole || fancy == C_PUMPKIN || p.ride == 1 ? 0 : (some(h2, 16, 100) < (grey ? 38 : 13) ? int(EX_GLASSES) : 0) | (!she && !beard && some(h3, 5, 9) == 0 ? int(EX_MOUSTACHE) : 0) | (!uniform && !out && !grey && some(h, 19, 16) == 0 ? int(EX_PHONES) : 0);
	// 0 none, 1 beanie, 2 cap, 3 hat, 4 peaked, 5 helmet
	int cap = fireman ? 0 : uniform ? 4 : out || claus ? 0 : you ? (feels < 2 ? 1 : 0) : cold ? (some(h2, 24, 5) < 3 ? 1 : 0) : hot ? (some(h2, 24, 5) == 0 ? 2 : 0) : some(h2, 24, 16) == 0 ? 1 : some(h2, 24, 16) == 1 || some(h2, 24, 16) == 2 ? 2 : grey && !she && some(h2, 24, 4) == 3 ? 3 : 0;
	// Six in ten wear one: 3 felt, 4 peaked, 6 flat, 20 a bell, 21 a small one over one eye.
	if (role && !fancy) cap = role == 3 ? 4 : part(h5, 4) * 0.5 + part(h5, 27) * 0.5 > (role == 4 ? 0.45 : 0.553) ? 0 : role == 1 ? 6 : role == 2 ? 3 : role == 4 || some(h5, 19, 3) == 0 ? 21 : 20;
	if (me.face >= 0) cap = std::max(0, me.cap);
	if (fancy > C_SANTA) cap = 0;
	if (p.ride == 1 && !you) cap = 5;
	if (cap && cap != 8 && (cut == 6 || cut == 1 || cut == 7 || cut == 8 || cut == 9)) cut = 0;
	if (cap && cut == 4) cut = 5;
	if (cap && cut == 10) cut = 2;
	if (uniform && (cut == 2 || cut == 3 || cut == 10)) cut = 5;
	if (sheet || bony || fancy == C_PUMPKIN || furry || bird) cut = -2;
	if (cap == 20 && cut > 0) cut = 3;
	if (cap == 5 || fireman) cut = -2;                       // under the helmet

	const double k = p.size * p.scale;
	const V3 sh0 = (at[SHOULDER_L] + at[SHOULDER_R]) * 0.5, hp = (at[HIP_L] + at[HIP_R]) * 0.5, spine = (sh0 - hp).unit();
	// The back is not a stick: the pelvis goes a little with the thighs, the ribs make up for it, the belly bends in between.
	const V3 thighs = ((at[KNEE_L] - at[HIP_L]).unit() + (at[KNEE_R] - at[HIP_R]).unit()) * 0.5, up_p = (spine * 0.78 - thighs * 0.22).unit(), up = (spine * 1.22 - up_p * 0.22).unit();
	V3 right = at[SHOULDER_R] - at[SHOULDER_L];
	right = (right - up * right.dot(up)).unit();
	const V3 fwd = up.cross(right), sh = sh0;
	V3 hright = at[HIP_R] - at[HIP_L];
	hright = (hright - up_p * hright.dot(up_p)).unit();
	const V3 hfwd = up_p.cross(hright);
	auto across = [](const V3 &v, const V3 &d) { return v - d * v.dot(d); };

	// ---- the bones: a frame here (front, side, along) and the one in the mesh (tools/build-people.py) ----
	struct Frame { V3 f, l, u; };
	float bone[ROW * 4] = {};
	const V3 base = foot;
	auto set = [&](int i, const Frame &now, const V3 &o, const Frame &was, const V3 &r, double s = 1) {
		// p -> o + now * was^T (p - r), for x ahead, up, right as in the mesh; seen from `foot`.
		V3 c[3];
		const V3 e[3] = { { 1, 0, 0 }, { 0, 0, 1 }, { 0, -1, 0 } };
		for (int j = 0; j < 3; j++) c[j] = (now.f * was.f.dot(e[j]) + now.l * was.l.dot(e[j]) + now.u * was.u.dot(e[j])) * (s * k);
		const V3 t = (o - base) * p.scale - c[0] * r.x - c[1] * r.z + c[2] * r.y;
		float *m = &bone[i * 12];
		for (int j = 0; j < 3; j++) { m[j] = float(c[j].x); m[4 + j] = float(c[j].z); m[8 + j] = float(-c[j].y); }
		m[3] = float(t.x); m[7] = float(t.z); m[11] = float(-t.y);
	};
	// Something stiff (hair, a hat, a bag) on a bone: its place in the world of the engine.
	auto put = [&](Pool pool, const Rgb &c, const V3 &o, const V3 &f, const V3 &u, const V3 &r, double sx, double sy, double sz, const float *own_ = nullptr) {
		const V3 q = foot + (o - foot) * p.scale;
		sx *= k; sy *= k; sz *= k;
		const Rgb own = semantic ? one : sooty(c);
		push(pool, { { float(f.x * sx), float(u.x * sy), float(r.x * sz), float(q.x), float(f.z * sx), float(u.z * sy), float(r.z * sz), float(q.z), float(-f.y * sx), float(-u.y * sy), float(-r.y * sz), float(-q.y) } }, own.c, 1, own_);
	};
	const Frame I{ { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } };
	const V3 M_SH{ 0, 0, 1.425 }, M_HEAD{ 0.03, 0, 1.63 };
	const Frame pelvis{ hfwd, hright * -1, up_p }, chest{ fwd, right * -1, up };
	set(0, pelvis, hp, I, { 0, 0, 0.925 }); set(1, chest, sh, I, M_SH);
	{
		const V3 u = (up_p + up).unit(), r = across(right + hright, u).unit();
		set(28, { u.cross(r), r * -1, u }, (hp + up_p * (0.25 * p.size) + sh - up * (0.25 * p.size)) * 0.5, I, { 0, 0, 1.175 });
	}
	const V3 at_head = at[HEAD], neck = (up + (at_head - sh).unit()).unit(), ahead = neck.cross(right).unit(), left_ = right * -1;
	const double look = std::max(-1.2, std::min(1.2, q.look)), bow = q.nod;
	auto turned = [&](double l, double b) { const V3 t = ahead * std::cos(l) + left_ * std::sin(l), f = (t * std::cos(b) - neck * std::sin(b)).unit(), r = f.cross(neck).unit(); return Frame{ f, r * -1, r.cross(f).unit() }; };
	Frame hf = turned(look, bow * 0.88);
	{
		// Who looks aside or waits tips the head a little.
		const double roll = -0.10 * look + (soot > 0 || p.state == P_KNEEL ? 0 : 0.05 * std::sin(time * 0.43 + (h & 63)) * std::sin(time * 0.19 + (h & 31)));
		const V3 u = hf.u * std::cos(roll) + hf.l * std::sin(roll); hf = { hf.f, hf.l * std::cos(roll) - hf.u * std::sin(roll), u };
	}
	// Half of a nod happens in the neck: the head goes forward with it, so that the chin stays clear of the throat.
	const V3 root = sh + (neck * 0.5 + up * 0.5).unit() * (0.045 * p.size), mast = at_head + neck * (0.013 * p.size) - root, face_to = ahead * std::cos(look) + left_ * std::sin(look);
	const V3 head = root + mast * std::cos(bow * 0.42) + face_to * (mast.len() * std::sin(bow * 0.42));
	set(2, turned(look * 0.45, bow * 0.45), root, I, { 0, 0, 1.47 });
	const double big = she ? 1.01 : 1.045;                    // a little more than life, it is what one looks at
	set(3, hf, head, I, M_HEAD, big);
	const double narrow = (then && !she ? -0.044 : 0) + (you ? 0.008 : she ? 0.028 + 0.012 * part(h, 20) : 0.008 + 0.014 * part(h, 20));
	V3 hand_l = at[HAND_L], hand_r = at[HAND_R];
	for (int s = 0; s < 2; s++) {
		const double y = s ? -1 : 1, c40 = 0.766044, s40 = 0.642788;
		const int b = 4 + 12 * s;
		// The arm. front: the inside of the elbow; it points where the forearm bends to.
		const double raised = std::max(0.0, (at[ELBOW_L + s] - at[SHOULDER_L + s]).unit().dot(up) + 0.35);            // the collarbone goes up with the arm
		const V3 slide = right * (y * narrow * p.size) + up * (0.022 * raised * p.size), a = at[SHOULDER_L + s] + slide, e = at[ELBOW_L + s] + slide * 0.5, w = at[HAND_L + s];
		const V3 u1 = (e - a).unit(), u2 = (w - e).unit();
		const double c1 = u1.dot(fwd);
		const V3 f1 = (across(fwd * (1.05 - std::fabs(c1)) + up * c1, u1).unit() * 0.10 + across(u2 - u1, u1)).unit(), axis = u1.cross(f1), f2 = across(axis.cross(u2), u2).unit();
		const V3 m_along{ 0, y * s40, -c40 }, m_front{ 1, 0, 0 };
		const Frame rest{ m_front, m_along.cross(m_front), m_along };
		auto arm = [&](const V3 &f, const V3 &u) { return Frame{ f, u.cross(f), u }; };
		const V3 m_sh{ 0, y * 0.19, 1.425 };
		set(b, arm(f1, u1), a, rest, m_sh); set(b + 1, arm(f2, u2), e, rest, m_sh + m_along * 0.29);
		// The hand turns with the forearm, a little of it in the wrist; the fingers close toward the palm.
		const V3 inner0 = u2.cross(f2) * y;
		double tw = q.twist[s];
		if (const double much = q.palm[s].len(); much > 0.02) {
			const double to = std::atan2(-q.palm[s].dot(f2), q.palm[s].dot(inner0));
			tw += std::remainder(to - tw, 2 * PI) * std::min(1.0, much);
		}
		const V3 f3 = f2 * std::cos(tw) + inner0 * std::sin(tw), inner = u2.cross(f3) * y;
		const V3 m_wrist = m_sh + m_along * 0.55, m_inner = m_along.cross(m_front) * y;
		set(b + 2, arm(f3, u2), w, rest, m_wrist);
		set(29 + s, arm((f2 * std::cos(tw * 0.5) + inner0 * std::sin(tw * 0.5)).unit(), u2), w, rest, m_wrist);            // the lower half of the forearm turns half as far
		const double c = q.curl[s] * 1.15, c2 = q.curl[s] * 2.4;
		const V3 g1 = u2 * std::cos(c) + inner * std::sin(c), g2 = u2 * std::cos(c2) + inner * std::sin(c2);
		const V3 knuckle = w + u2 * (0.088 * p.size), mid = knuckle + g1 * (0.041 * p.size);
		set(b + 3, arm(f3, g1), knuckle, rest, m_wrist + m_along * 0.088); set(b + 4, arm(f3, g2), mid, rest, m_wrist + m_along * 0.129 + m_inner * 0.003);
		// The index finger has a will of its own: it points, or lies at a trigger. The thumb comes over the fingers of a fist.
		const double po = std::max(0.0, std::min(1.0, q.point[s])), tr = std::max(0.0, std::min(1.0, q.trigger[s]));
		const double i1 = (c * (1 - po) - 0.04 * po) * (1 - tr) + 0.42 * tr, i2 = (c2 * (1 - po)) * (1 - tr) + 1.45 * tr;
		const V3 h1 = u2 * std::cos(i1) + inner * std::sin(i1), h2_ = u2 * std::cos(i2) + inner * std::sin(i2);
		set(b + 5, arm(f3, h1), knuckle, rest, m_wrist + m_along * 0.088); set(b + 6, arm(f3, h2_), knuckle + h1 * (0.040 * p.size), rest, m_wrist + m_along * 0.128 + m_inner * 0.001);
		const double t1 = 0.12 + 0.95 * std::min(1.0, q.curl[s]), t2 = 0.42 * std::min(1.0, q.curl[s]) - 0.05;
		const V3 f4 = f3 * std::cos(t1) + inner * std::sin(t1), u4 = (u2 * std::cos(t2) + f4 * std::sin(-t2)).unit(), f5 = across(f4, u4).unit();
		set(b + 7, arm(f5, u4), w + (u2 * 0.018 + f3 * 0.024 + inner * 0.006) * p.size, rest, m_wrist + m_along * 0.018 + m_front * 0.024 + m_inner * 0.006);
		(s ? hand_r : hand_l) = w + u2 * (0.082 * p.size) + inner * (0.022 * p.size);
		// The leg, whose joint bends the other way.
		const V3 hip = at[HIP_L + s], kn = at[KNEE_L + s], an = at[FOOT_L + s], v1 = (kn - hip).unit(), v2 = (an - kn).unit(), us = sole[s];
		const V3 fr = across(right, us).unit(), ff = us.cross(fr);
		const double c3 = v1.dot(hfwd);
		const V3 k1 = (across(hfwd * (1.05 - std::fabs(c3)) + up * c3, v1).unit() * 0.10 + across(v1 - v2, v1)).unit(), k2 = across(v1.cross(k1).cross(v2), v2).unit();
		const V3 m_down{ 0, 0, -1 };
		const Frame leg{ m_front, m_down.cross(m_front), m_down };
		set(b + 8, arm(k1, v1), hip, leg, { 0, y * 0.092, 0.925 }); set(b + 9, arm(k2, v2), kn, leg, { 0, y * 0.092, 0.495 });
		// Feet point outward a little, more so when standing.
		const double o_ = 0.10 * y; const V3 fo = ff * std::cos(o_) - fr * std::sin(o_);
		const Frame shoe_{ fo, us.cross(fo), us };
		set(b + 10, shoe_, an, I, { 0, y * 0.092, 0.075 });
		const double t = q.toe[s]; const V3 tf = fo * std::cos(t) + us * std::sin(t);
		set(b + 11, { tf, shoe_.l, tf.cross(shoe_.l) }, an + (fo * 0.10 - us * 0.057) * p.size, I, { 0.10, y * 0.092, 0.018 });
	}

	// ---- what they look like: see shaders/person.gdshader ----
	const double lid = blink_of(p.id, time);                                   // blinking
	float *v = &bone[LOOKS_AT * 4];
	auto four = [&](int i, const Rgb &c, double w) { v[i * 4] = c.c[0]; v[i * 4 + 1] = c.c[1]; v[i * 4 + 2] = c.c[2]; v[i * 4 + 3] = float(w); };
	auto nums = [&](int i, double a, double b, double c, double d) { v[i * 4] = float(a); v[i * 4 + 1] = float(b); v[i * 4 + 2] = float(c); v[i * 4 + 3] = float(d); };
	const bool boots = out || claus || (!you && (some(h2, 15, 8) == 3 || (cold && some(h2, 15, 8) < 5)));
	const double fat = me.fat >= 0 ? me.fat * 0.01 : claus ? 1.7 : you ? 0.1 : out ? 0.15 + 0.3 * part(h, 24) : 0.05 + 1.25 * part(h, 24) * part(h2, 7), muscle = she ? 0.1 : you ? 0.7 : 0.2 + 0.7 * part(h3, 14);
	four(0, shirt, top); four(1, trousers, legs); four(2, skin, face); four(3, hair, sleeve); four(4, shoe, boots ? 0.20 : 0.088);
	nums(5, soot, ((h2 >> 8) & 1023) / 1024.0 + (you || out || claus || me.face >= 0 || p.id <= -6000 ? 1 : 0), lid, std::max(-1.0, std::min(1.0, 0.8 * std::sin(time * 0.7 + (h & 63)) * std::sin(time * 0.31 + (h & 31)) + 0.5 * q.look)));
	nums(6, skirt ? 2.0 : shorts ? 0.50 : boots ? 0.17 : 0.095, coat || skirt ? 0.98 : top == 1 && some(h2, 13, 2) ? 0.985 : 0.915, top == 1 || top == 2 ? 0.075 : top == 6 ? 0.10 : top == 5 ? 0.05 : top == 0 && she ? 0.045 : 0.022, me.iris >= 0 ? me.iris : dark && tone != 7 ? some(h3, 17, 2) : some(h3, 17, 6));
	if (you) v[6 * 4 + 3] = 2;
	nums(7, fat, she ? 1 : 0, narrow, muscle);
	nums(8, puffer ? 0.024 : top == 6 ? (cold ? 0.016 : 0.011) : top == 5 || top == 3 ? 0.010 : top == 7 ? 0.008 : 0.005, legs == 0 ? 0.006 : legs == 3 ? 0.014 : 0.010, puffer + 2 * gloves + 4 * tights, cut == -1 ? 0.35 : cut == -2 ? 0 : 1);
	four(9, out && out->band ? hex(out->band) : hex(0), out && out->band ? 1 : 0);
	four(10, hex(out ? out->badge : 0), out && !fireman && out->badge ? (medical ? 1 : 2) : 0);
	// The shape of the face, a little different for everyone, what it says, and what shows at the neck.
	auto odd = [&](uint32_t v_, int from) { return part(v_, from) * 2 - 1; };
	const bool own_face = me.face >= 0 || you;
	nums(11, own_face ? 0 : odd(h2, 3), own_face ? 0 : odd(h2, 19), own_face ? 0 : odd(h3, 15), own_face ? 0 : odd(h, 14));
	const double mood_ = own_face || out ? 0 : 0.35 * odd(h3, 21);
	nums(12, std::max(0.0, std::min(1.0, q.jaw)), std::max(-1.0, std::min(1.0, q.smile + mood_)), std::max(-1.0, std::min(1.0, q.brow)), !then ? 0 : coat ? 0.30 : role == 4 ? 0.78 : skirt ? 0.42 : 0);      // and how much longer than today
	static const uint32_t UNDER[] = { 0xe6e3da, 0x23262b, 0x3b4048, 0xd9d2c2, 0x5a2b2b, 0x2f3d33, 0x8a8f96, 0x1b1c1f };
	const bool layered = !whole && !claus && !fireman && (me.under >= 0 || top == 2 || top == 5 || top == 6);
	four(13, hex(me.under >= 0 ? uint32_t(me.under) : role == 2 ? (some(h5, 23, 3) ? 0xc9c3b6 : 0x8d93a6) : you ? 0x33383f : out ? 0x1c1e22 : pick(UNDER, some(h2, 1, 8))), !layered ? 0 : me.under >= 0 ? me.neck : you || role ? 1 : cold || (cool && some(h, 7, 3) == 0) ? 2 : 1);
	// The shape of the head: two of six, for the story chosen by hand, for the others by their number. What is worn on it bends with it.
	float head_of[4] = { 0, 0, 0, 0 };
	{
		const uint32_t h4 = (h3 ^ (h3 >> 16)) * 0x27d4eb2fu;
		static const int HIS[] = { S_NARROW, S_BROAD, S_ROUND, S_LONG, S_BROAD, S_LONG, S_NARROW, S_ROUND, S_SOFT }, HERS[] = { S_NARROW, S_SOFT, S_ROUND, S_SOFT, S_LONG, S_ROUND, S_NARROW, S_SOFT };
		double a = 0, b = 0; int one_ = 0, two = 0;
		if (me.skull >= 0) { one_ = me.skull; a = me.skull_n * 0.01; two = me.skull2; b = me.skull2_n * 0.01; }
		else if (you) { one_ = S_BROAD; a = 0.35; }
		else if (me.face < 0 && !whole && !claus && fancy != C_PUMPKIN) {
			one_ = she ? HERS[some(h4, 3, 8)] : HIS[some(h4, 3, 9)]; a = she ? 0.40 + 0.45 * part(h4, 9) : 0.45 + 0.55 * part(h4, 9);
			two = some(h4, 15, 5); b = 0.5 * part(h4, 20);
			if (she && two == S_BROAD) two = S_SOFT;             // never a broad jaw
			if (two == one_) b *= 0.4;
			if (age > 0.7) { two = S_OLD; b = 0.5 + 0.5 * part(h4, 20); }
		}
		const float all[4] = { float(one_), float(a), float(two), float(b) };
		std::copy_n(all, 4, head_of); std::copy_n(all, 4, &v[14 * 4]);
	}
	const int row = int(rows.size() / (ROW * 4));
	rows.insert(rows.end(), bone, bone + ROW * 4);
	const bool star = you || me.face >= 0;                    // never a coarse one
	const int seen_as = std::min(star ? 0 : 3, level_at(sh.x, sh.y, sh.z - 0.3));
	const double near2 = sq(sh.x - eye.x) + sq(sh.y - eye.y) + sq(sh.z - eye.z), hero = fine * std::max(0.3, size) * (star ? 1.0 : 0.45);
	const bool close = seen_as < 2;
	const Pool lod = seen_as == 0 ? (near2 < hero * hero ? P_PERSON_HERO : P_PERSON) : close ? P_PERSON_MID : P_PERSON_FAR;
	const float own[4] = { float(row), 0, 0, 0 }, tails[4] = { float(row), 1, 0, 0 };
	const Mat34 here = box_at(float(base.x), float(base.z), float(-base.y), 1, 1, 1);
	level = std::max(0, seen_as - 1);                         // the third mesh goes on with its own two
	push(lod, here, one.c, 1, own);
	level = seen_as;
	{
		auto &d = plain[close ? 0 : 1].data;
		d.insert(d.end(), here.m, here.m + 12);
		d.insert(d.end(), { 1, 1, 1, 1, float(row), 0, 0, 0 });
	}
	if (skirt && !coat) push(P_SKIRT, here, one.c, 1, own);
	if (coat) push(P_COAT, here, one.c, 1, tails);

	// ---- on the head and round the neck; from afar the small things are left out ----
	const V3 hr = hf.l * -1;
	auto on_head = [&](Pool pool, const Rgb &c, double s = 1) { put(pool, c, head, hf.f, hf.u, hr, s * big, s * big, s * big, head_of); };
	const float shape_of = head_of[0];
	if (cap && cut != 11) head_of[0] += 8;                    // pressed flat, see shaders/skull.gdshaderinc
	if (cut >= 0) on_head(Pool(P_HAIR_CROP + cut), hair);
	head_of[0] = shape_of;
	const int face_ = extras | (beard ? int(EX_BEARD) : 0);
	if (close && cap != 5) {
		if (face_ & EX_BEARD) on_head(P_BEARD, claus ? hex(0xf2f0ea) : hair);
		if (face_ & EX_LONG) on_head(P_BEARD_LONG, hair);
		if (face_ & EX_MOUSTACHE) on_head(P_MOUSTACHE, hair);
		if (face_ & EX_GLASSES) on_head(P_GLASSES, hex(me.face >= 0 ? uint32_t(me.extras_c) : pick(FRAMES, some(h2, 20, 5))));
		if ((face_ & EX_PHONES) && !cap) on_head(P_PHONES, hex(me.face >= 0 ? uint32_t(me.extras_c) : pick(FRAMES, some(h2, 23, 5))));
	}
	const double z = p.size;
	auto ball = [&](const Rgb &c, const V3 &o, const V3 &f, const V3 &u, const V3 &r, double a, double b, double d) { put(P_BALL, c, o, f, u, r, a, b, d); };
	if (role && cap && cap != 5) {
		// A hat sits askew, and comes off with whoever wears it.
		const Rgb cloth = hex(hat_c), band = hex(role == 3 ? 0xa8873c : hat_c == 0x17151d ? 0x7a1f3c : 0x0e0d12);
		auto wear = [&](const V3 &o, const V3 &f, const V3 &u, const V3 &r) {
			auto on = [&](Pool pool, const Rgb &c, double s) { put(pool, c, o, f, u, r, s * big, s * big, s * big, head_of); };
			auto ring = [&](const Rgb &c, double up_, double ahead_, double a, double b, double d) { ball(c, o + (u * up_ + f * ahead_) * z, f, u, r, a, b, d); };
			if (cap == 20) { on(P_HAT_BEANIE, cloth, 1.05); ring(cloth, 0.030, 0.006, 0.290, 0.034, 0.262); ring(band, 0.050, -0.006, 0.262, 0.040, 0.228); }
			else if (cap == 21) { ring(cloth, 0.098, 0.010, 0.270, 0.022, 0.250); ring(cloth, 0.120, 0.004, 0.170, 0.080, 0.155); ring(band, 0.106, 0.004, 0.178, 0.026, 0.163); }
			else if (cap == 3) { put(P_HAT_FELT, cloth, o, f, u, r, 1.08 * big, 1.22 * big, 1.08 * big, head_of); ring(cloth, 0.066, 0.012, 0.365, 0.020, 0.315); ring(band, 0.088, -0.004, 0.240, 0.040, 0.198); }
			else { on(Pool(P_HAT_BEANIE + cap - 1), cloth, 1.02); if (cap == 4) ring(band, 0.052, -0.006, 0.236, 0.016, 0.200); }
		};
		auto lost = hats.find(p.id);
		if (lost == hats.end() && down) { const double a = part(h5, 6) * 6.28; lost = hats.emplace(p.id, Hat{ head, { 1.3 * std::cos(a), 1.3 * std::sin(a), 1.8 }, a, 0, time, false, frame }).first; }
		if (lost == hats.end()) {
			const double roll = cap == 3 ? 0.10 : cap == 21 ? 0.30 : cap == 6 ? 0.08 : 0, tip = cap == 3 ? 0.10 : cap == 20 ? 0.06 : 0;
			const V3 u1 = (hf.u * std::cos(roll) + hr * std::sin(roll)).unit(), u2 = (u1 * std::cos(tip) + hf.f * std::sin(tip)).unit(), r1 = hf.f.cross(u2).unit();
			wear(head, u2.cross(r1).unit(), u2, r1);
		} else {
			Hat &o = lost->second;
			const double dt = std::max(0.0, std::min(0.05, time - o.t));
			o.t = time; o.seen = frame;
			if (!o.rest) {
				o.v.z -= 7.5 * dt; o.v = o.v * (1 - 0.8 * dt); o.at = o.at + o.v * dt; o.tip += 5 * dt;
				const double g = ground ? ground->height(o.at.x, o.at.y, o.at.z, 0.8) : foot.z;
				const double floor = (std::isnan(g) ? foot.z : g) - 0.02 * k;                // the brim lies on it, not the middle of the head
				if (o.v.z < 0 && o.at.z < floor + 0.05) { o.at.z = floor; o.rest = true; o.tip = 0; }
			}
			const V3 f0{ std::cos(o.turn), std::sin(o.turn), 0 }, f1 = f0 * std::cos(o.tip) + V3{ 0, 0, 1 } * std::sin(o.tip), u1 = V3{ 0, 0, 1 } * std::cos(o.tip) - f0 * std::sin(o.tip);
			wear(o.at, f1, u1, f1.cross(u1));
		}
	} else if (cap) on_head(Pool(P_HAT_BEANIE + cap - 1), me.face >= 0 && cap != 5 ? hex(uint32_t(me.cap_c)) : cap == 5 ? hex(pick(BROLLY, int(h >> 9)) + 0x202020) : uniform ? hex(out->cap) : hex(pick(CAPS, some(h2, 4, 6))));
	const V3 nape = sh + (up * 0.052 - fwd * 0.004) * p.size;
	const double wide = 1 + 0.07 * std::min(1.6, fat) + (then && !she ? 0.05 : 0);
	auto on_chest = [&](Pool pool, const Rgb &c) { put(pool, c, nape, fwd, up, right, wide, 1, wide); };
	if (close) {
		if (top == 3) on_chest(P_HOOD, shirt);
		else if ((me.extras & EX_HOOD) || (you && top == 5)) on_chest(P_HOOD, hex(me.under >= 0 ? uint32_t(me.under) : 0x4a515b));
		if (top == 1 || top == 2 || top == 5 || top == 6) on_chest(P_COLLAR, claus ? hex(0xf2f0ea) : shirt);
	}
	if (then && close) {
		auto front = [&](uint32_t c, double u_, double f_, double r_, double a, double b, double d) { ball(hex(c), sh + (up * u_ + fwd * f_ + right * r_) * z, fwd, up, right, a, b, d); };
		auto strap = [&](uint32_t c, double side, double lean, double wide_) { const V3 u_ = (up + right * lean).unit(), r_ = fwd.cross(u_).unit(); ball(hex(c), hp + (sh - hp) * 0.52 + (fwd * 0.012 + right * side) * z, fwd, u_, r_, 0.315, 0.58, wide_); };
		if ((role == 1 || role == 2) && top == 1) { const uint32_t c = 0x2a2c34; strap(c, -0.09, 0, 0.034); strap(c, 0.09, 0, 0.034); if (role == 1 && some(h5, 22, 2)) ball(trousers, sh + (up * -0.25 + fwd * 0.085) * z, fwd, up, right, 0.10, 0.34, 0.25); }
		if (role == 2) front(some(h5, 20, 3) == 0 ? 0x6d1f2c : 0x17161c, -0.115, top == 6 ? 0.126 : 0.118, 0, 0.030, top == 6 ? 0.15 : 0.30, 0.042);
		if (role == 3) for (int i = 0; i < 4; i++) for (int s = -1; s < 2; s += 2) front(0xb8923e, -0.09 - 0.075 * i, 0.128, s * 0.050, 0.02, 0.02, 0.02);
		if (role == 5 && (top == 6 || cold)) for (int s = -1; s < 2; s += 2) { const V3 u_ = (up + right * (s * 0.30)).unit(); ball(hex(fur_c), sh + (up * -0.075 + fwd * 0.070 + right * (s * 0.062)) * z, fwd, u_, fwd.cross(u_), 0.155, 0.34, 0.080); }
		if (role == 4 && cool) ball(hex(fur_c), sh + (up * -0.030 - fwd * 0.005) * z, fwd, up, right, 0.300, 0.13, 0.47);       // a stole, over the shoulders
		if (uniform) { strap(0x1a1512, 0, 0.62, 0.050); ball(hex(0x1a1512), hp + up * (0.13 * z), fwd, up, right, 0.315, 0.055, 0.375); }
	}
	if (claus) {
		// Cap with a rim and a bobble, belt, and the hem of the coat.
		const Rgb red = hex(0xb3141a), fur = hex(0xf2f0ea), black = hex(0x141414);
		ball(fur, head + (hf.u * 0.058 + hf.f * -0.006) * z, hf.f, hf.u, hr, 0.232, 0.055, 0.196);
		ball(red, head + (hf.u * 0.105 - hf.f * 0.018) * z, hf.f, hf.u, hr, 0.200, 0.17, 0.168);
		ball(red, head + (hf.u * 0.13 - hf.f * 0.10) * z, (hf.f - hf.u * 0.5).unit(), (hf.u + hf.f * 0.5).unit(), hr, 0.20, 0.09, 0.10);
		ball(fur, head + (hf.u * 0.055 - hf.f * 0.20) * z, hf.f, hf.u, hr, 0.08, 0.08, 0.08);
		ball(black, hp + up * (0.13 * z) + fwd * (0.022 * z), fwd, up, right, 0.355, 0.075, 0.405);
		ball(hex(0xd8a422), hp + up * (0.13 * z) + fwd * (0.196 * z), fwd, up, right, 0.03, 0.08, 0.085);
	}
	if (fancy > C_SANTA) {
		static const uint32_t GAY[] = { 0xe8303a, 0xf4c21f, 0x2f86e8, 0x46b356, 0xa24ccc, 0xf27a24 };
		const uint32_t c1 = pick(GAY, some(h2, 6, 6)), c2 = pick(GAY, some(h2, 6, 6) + 2);
		// At so far up, ahead and to the right of the middle of the head (m); its size ahead, up, across.
		auto top_ = [&](uint32_t c, double u_, double f_, double r_, double a, double b, double d) { ball(hex(c), head + (hf.u * u_ + hf.f * f_ + hr * r_) * z, hf.f, hf.u, hr, a, b, d); };
		// A pointed hat of three pieces, each narrower.
		auto cone = [&](uint32_t c, double low, double wide, double tall, double bend) {
			for (int i = 0; i < 4; i++) { const double t = i / 4.0; top_(c, low + tall * (t + 0.10), -0.012 - bend * t * t, 0, wide * (1 - 0.82 * t), tall * 0.42, wide * (1 - 0.82 * t)); }
		};
		auto eyes = [&](uint32_t c, double u_, double f_, double wide, double s) { for (int i = -1; i < 2; i += 2) top_(c, u_, f_, i * wide, 0.03, s * 1.25, s); };
		switch (fancy) {
			case C_WITCH: {
				const uint32_t felt_ = some(h2, 6, 2) ? 0x17131f : 0x3a1f55;
				top_(felt_, 0.075, -0.01, 0, 0.44, 0.025, 0.42); cone(felt_, 0.07, 0.23, 0.36, 0.13);
				top_(0xd9691a, 0.095, -0.012, 0, 0.235, 0.045, 0.235);
				break;
			}
			case C_SKELETON:
				top_(0xe9ecee, 0.012, -0.008, 0, 0.222, 0.255, 0.188); eyes(0x0a0a0c, 0.012, 0.094, 0.036, 0.048); top_(0x0a0a0c, -0.03, 0.098, 0, 0.02, 0.03, 0.02);
				if (close) for (int i = -2; i < 3; i++) top_(0x0a0a0c, -0.072, 0.086, i * 0.012, 0.012, 0.024, 0.004);
				for (int i = 0; i < 4; i++) ball(hex(0xe9ecee), sh + (up * (-0.03 - 0.065 * i) + fwd * 0.012) * z, fwd, up, right, 0.265, 0.018, 0.27 - 0.022 * i);
				ball(hex(0xe9ecee), sh + (up * -0.17 + fwd * 0.115) * z, fwd, up, right, 0.045, 0.34, 0.028);
				ball(hex(0xe9ecee), hp + (up * 0.02 + fwd * 0.012) * z, fwd, up, right, 0.24, 0.05, 0.29);
				break;
			case C_GHOST:
				top_(0xe9ecee, -0.005, -0.004, 0, 0.27, 0.31, 0.25);
				ball(hex(0xe9ecee), sh + (up * -0.02) * z, fwd, up, right, 0.36, 0.30, 0.50);
				eyes(0x0a0a0c, 0.015, 0.122, 0.042, 0.045); top_(0x0a0a0c, -0.06, 0.12, 0, 0.03, 0.06, 0.036);
				break;
			case C_PUMPKIN:
				for (int i = 0; i < 6; i++) { const double a = i * PI / 6; ball(hex(i % 2 ? 0xe0701c : 0xcf5f12), head + hf.u * (0.01 * z), (hf.f * std::cos(a) + hr * std::sin(a)).unit(), hf.u, (hr * std::cos(a) - hf.f * std::sin(a)).unit(), 0.37, 0.30, 0.20); }
				top_(0x3f5a24, 0.17, -0.01, 0, 0.045, 0.09, 0.045); eyes(0xffd23a, 0.045, 0.168, 0.062, 0.05); top_(0xffd23a, -0.045, 0.172, 0, 0.03, 0.035, 0.17);
				break;
			case C_DEVIL:
				for (int s = -1; s < 2; s += 2) { top_(0x1a0c0c, 0.12, 0.02, s * 0.062, 0.035, 0.075, 0.035); top_(0x1a0c0c, 0.155, 0.032, s * 0.074, 0.022, 0.05, 0.022); }
				if (close) for (int i = 0; i < 5; i++) ball(hex(0xa80f16), hp - fwd * ((0.13 + 0.06 * i) * z) + up * ((-0.08 - 0.05 * i + 0.017 * i * i) * z), fwd, up, right, 0.08, 0.03, 0.03);
				break;
			case C_CLOWN:
				for (int s = -1; s < 2; s += 2) { top_(c1, 0.035, -0.03, s * 0.115, 0.17, 0.17, 0.12); top_(c1, 0.095, -0.03, s * 0.06, 0.18, 0.12, 0.12); }
				top_(0xe01722, -0.012, 0.118, 0, 0.046, 0.046, 0.046);
				ball(hex(0xf4f1ea), sh + up * (0.055 * z), fwd, up, right, 0.33, 0.05, 0.35);
				if (close) for (int i = 0; i < 3; i++) ball(hex(c2), sh + (up * (-0.10 - 0.11 * i) + fwd * 0.135) * z, fwd, up, right, 0.045, 0.045, 0.045);
				break;
			case C_JESTER:
				top_(c1, 0.07, -0.012, 0, 0.235, 0.12, 0.20);
				for (int s = -1; s < 2; s++) {
					const uint32_t c = s ? (s < 0 ? c1 : c2) : 0xf4c21f;
					const double ox_ = s ? 0 : -0.07;
					top_(c, 0.13, ox_, s * 0.07, 0.11, 0.13, 0.10); top_(c, 0.15, ox_ * 1.9, s * 0.14, 0.08, 0.09, 0.10); top_(c, 0.115, ox_ * 2.5, s * 0.19, 0.055, 0.09, 0.055); top_(0xe0b030, 0.07, ox_ * 2.6, s * 0.20, 0.036, 0.036, 0.036);
				}
				break;
			case C_BUNNY: case C_EARS: {
				const Rgb fur = furry ? shirt : hex(some(h2, 6, 2) ? 0xf0eee8 : 0xc9a37c);
				if (furry) {
					ball(fur, head + (hf.u * 0.03 - hf.f * 0.03) * z, hf.f, hf.u, hr, 0.27, 0.28, 0.245); ball(hex(0xf4f1ea), hp - fwd * (0.16 * z), fwd, up, right, 0.13, 0.13, 0.13);
				} else top_(0x2a2a2e, 0.09, -0.01, 0, 0.05, 0.05, 0.21);
				for (int s = -1; s < 2; s += 2) {
					const V3 e_ = (hf.u + hr * (s * 0.16) - hf.f * (s > 0 ? 0.10 : 0.02)).unit(), r_ = across(hr, e_).unit(), f_ = r_.cross(e_) * -1;
					const V3 o_ = head + (hf.u * 0.12 - hf.f * 0.02 + hr * (s * 0.055)) * z + e_ * (0.10 * z);
					ball(fur, o_, f_, e_, r_, 0.035, 0.26, 0.068); ball(hex(0xe9a3b2), o_ + f_ * (0.008 * z), f_, e_, r_, 0.026, 0.20, 0.040);
				}
				break;
			}
			case C_PARTY: cone(c1, 0.10, 0.125, 0.19, 0); top_(c2, 0.175, -0.012, 0, 0.088, 0.02, 0.088); top_(0xf4f1ea, 0.29, -0.012, 0, 0.05, 0.05, 0.05); break;
			case C_FLOWERS: {
				static const uint32_t PETAL[] = { 0xf4f1ea, 0xf2c230, 0xe05a86, 0x4a6fd0, 0xf4f1ea, 0xd63a3a };
				top_(0x3f7a34, 0.062, -0.012, 0, 0.232, 0.022, 0.20);
				if (close) for (int i = 0; i < 9; i++) { const double a = i * 2 * PI / 9; top_(pick(PETAL, i + some(h2, 6, 6)), 0.068, -0.012 + 0.110 * std::cos(a), 0.094 * std::sin(a), 0.052, 0.036, 0.052); }
				break;
			}
			case C_TRACHT:
				if (she) {                                       // the apron
					ball(hex(some(h2, 9, 2) ? 0xf0ece2 : 0xc9a9b8), hp + (up * -0.20 + fwd * 0.155) * z, fwd - up * 0.22, up + fwd * 0.22, right, 0.10, 0.56, 0.27); top_(0x3f7a34, 0.062, -0.012, 0, 0.232, 0.018, 0.20);
				} else {                                         // hat and braces
					top_(0x37482f, 0.072, -0.01, 0, 0.33, 0.022, 0.30); top_(0x37482f, 0.115, -0.012, 0, 0.205, 0.13, 0.17); top_(0x1c2418, 0.088, -0.012, 0, 0.215, 0.03, 0.18); top_(0xf0ece2, 0.15, -0.04, 0.09, 0.03, 0.12, 0.012);
					for (int s = -1; s < 2; s += 2) ball(hex(0x4a2f1a), hp + (sh - hp) * 0.55 + (fwd * 0.012 + right * (s * 0.085)) * z, fwd, up, right, 0.29, 0.50, 0.034);
				}
				break;
			case C_PILGRIM:
				top_(0x1b1b20, 0.072, -0.01, 0, 0.37, 0.022, 0.34); for (int i = 0; i < 3; i++) top_(0x1b1b20, 0.105 + 0.045 * i, -0.012, 0, 0.205 - 0.018 * i, 0.075, 0.18 - 0.018 * i);
				top_(0x8a5a2c, 0.09, -0.012, 0, 0.215, 0.028, 0.19); top_(0xd8a422, 0.092, 0.095, 0, 0.012, 0.04, 0.046);
				ball(hex(0xf0ece2), sh + up * (0.045 * z), fwd, up, right, 0.29, 0.045, 0.34);
				break;
			case C_TURKEY:
				top_(0x7a4a26, 0.015, -0.01, 0, 0.245, 0.27, 0.21); top_(0xe0a020, -0.012, 0.125, 0, 0.09, 0.035, 0.045); top_(0xc22222, -0.06, 0.11, 0.012, 0.03, 0.075, 0.026); eyes(0x0a0a0c, 0.035, 0.10, 0.042, 0.02);
				for (int i = 0; i < 9; i++) {
					const double a = (i - 4) * 0.34; const V3 e_ = up * std::cos(a) + right * std::sin(a), r_ = up.cross(fwd) * std::cos(a) * -1 + up * -std::sin(a);
					ball(hex(i % 3 == 0 ? 0x8a2f1a : i % 3 == 1 ? 0xd08a2a : 0x5a3218), hp + (up * 0.12 - fwd * 0.17) * z + e_ * (0.26 * z), fwd, e_, r_, 0.03, 0.46, 0.115);
				}
				break;
		}
	}
	if (fireman) {
		// Helmet with a brim and a neck guard, an air bottle.
		const Rgb shell = hex(out->cap);
		ball(shell, head + (hf.u * 0.066 - hf.f * 0.012) * z, hf.f, hf.u, hr, 0.255, 0.19, 0.215);
		ball(shell, head + (hf.u * 0.066 - hf.f * 0.02) * z, hf.f, (hf.u + hf.f * 0.12).unit(), hr, 0.325, 0.032, 0.265);
		ball(hex(0x1a1c20), head + (hf.u * -0.04 - hf.f * 0.07) * z, hf.f, hf.u, hr, 0.15, 0.18, 0.20);
		put(P_BAG, hex(0xb8a21e), hp + (sh - hp) * 0.55 - fwd * (0.19 * z), fwd, up, right, 0.14, 0.46, 0.14);
	}
	if (p.id >= 0 && !claus && !p.ride && p.state != P_SIT) {
		const int busy = p.aim || p.act || p.pace > 0.45 ? 0 : errand(p), bag = busy == 3 ? 9 : some(h, 26, 9);
		// What they are busy with. The hands know it by the way they close (pose_of).
		if (busy == 3) {
			static const uint32_t PAPER[] = { 0xb48a5a, 0xe8e6e0, 0x9c2733, 0x2f6b4a, 0xc79a63, 0xd9b23a, 0xc98a9c, 0x2d4f86 };
			for (int s = 0; s < 2; s++) if (std::fabs(q.curl[s] - 1.05) < 0.02) {
				const V3 u_{ 0, 0, 1 }, f = V3{ fwd.x, fwd.y, 0 }.unit(), &hand = s ? hand_r : hand_l;
				const double w = 0.26 + 0.10 * part(h2, 4 + 5 * s), tall = 0.30 + 0.10 * part(h2, 14 - 5 * s);
				// A paper bag: crisp edges, a dark mouth with something in it, cords up to the fist.
				const V3 side = f.cross(u_), mid = hand - u_ * ((tall * 0.5 + 0.13) * z);
				const Rgb paper = hex(pick(PAPER, some(h2, 3 + 7 * s, 8)));
				auto crate = [&](const Rgb &c, const V3 &o, double sx, double sy, double sz) {
					const V3 q_ = foot + (o - foot) * p.scale; const Rgb own = semantic ? one : c;
					const double a_ = sx * k, b_ = sy * k, d_ = sz * k;
					push(P_CARRIER, { { float(f.x * a_), float(u_.x * b_), float(side.x * d_), float(q_.x), float(f.z * a_), float(u_.z * b_), float(side.z * d_), float(q_.z), float(-f.y * a_), float(-u_.y * b_), float(-side.y * d_), float(-q_.y) } }, own.c);
				};
				crate(paper, mid, w, tall, 0.12);
				if (close) {
					crate(hex(0x241d18), mid + u_ * (tall * 0.5 * z), w - 0.02, 0.004, 0.10);
					crate(hex(pick(PAPER, some(h2, 9 + 5 * s, 8))), mid + u_ * ((tall * 0.5 + 0.012) * z) + f * (0.03 * z), w * 0.45, 0.03, 0.07);
					crate(hex(0xf2eee4), mid + side * (0.0605 * z), w * 0.5, w * 0.3, 0.002); crate(hex(0xf2eee4), mid - side * (0.0605 * z), w * 0.5, w * 0.3, 0.002);
					for (int j = -1; j < 2; j += 2) for (int i = -1; i < 2; i += 2) {
						const V3 low = mid + u_ * (tall * 0.5 * z) + f * (i * w * 0.24 * z) + side * (j * 0.05 * z), d = hand - low, up_ = d.unit(), r_ = across(side, up_).unit();
						ball(hex(0xcfc3a8), low + d * 0.5, up_.cross(r_) * -1, up_, r_, 0.010, d.len() / z, 0.010);
					}
				}
			}
		} else if (busy && !umbrella && close) {
			const V3 a = (hand_r - at[HAND_R]).unit(), r = across(right, a).unit(), f = r.cross(a) * -1;
			if (busy == 2) {
				ball(hex(0xf0eee8), hand_r + (a * 0.02 + f * 0.05) * z, f, a, r, 0.085, 0.011, 0.011);
				ball(hex(0xff5a1c), hand_r + (a * 0.02 + f * 0.095) * z, f, a, r, 0.014, 0.014, 0.014);
			} else if (busy == 4) {
				const V3 u_{ 0, 0, 1 }, level = across(fwd, u_).unit();
				put(P_CUP, hex(0xffffff), hand_r + V3{ 0, 0, 0.015 * z } + f * (0.02 * z), level, u_, level.cross(u_), 1, 1, 1);
			}
		}
		if (bag == 0) put(P_BACKPACK, hex(pick(CAPS, some(h2, 6, 6))), nape, fwd, up, right, 1, 1, 1);
		else if (bag == 1) { const V3 u_{ 0, 0, 1 }, f = V3{ fwd.x, fwd.y, 0 }.unit(); put(P_HANDBAG, hex(BAGS[(h >> 9) % 4]), hand_l, f, u_, f.cross(u_), 1, 1, 1); }
	}
	// A phone in the hand of who looks at one, films or calls.
	if ((std::fabs(q.curl[1] - 0.65) < 0.01 && !p.aim) || (std::fabs(q.curl[1] - 0.8) < 0.01 && !p.aim && !p.ride) || p.aim == 4 || p.aim == 5) { 
		// The screen looks at the face.
		const V3 a = (hand_r - at[HAND_R]).unit(), r = across(right, a).unit(), flat = r.cross(a), to = flat.dot(head - hand_r) < 0 ? flat * -1 : flat;
		put(P_PHONE_, hex(0xffffff), hand_r + a * (0.02 * z), a.cross(to), a, to, 1, 1, 1);
	}
	if (p.arm > 0 && p.arm <= P_PHONE_ - P_ARM && q.tool.len() > 0.5) {
		// Guns only while they are held out; a bottle near the face goes to the mouth.
		const Pool what = Pool(P_ARM + p.arm - 1);
		const V3 way = q.tool, r = way.cross(V3{ 0, 0, 1 }).unit(), mouth = head + (hf.f * 0.09 - hf.u * 0.05) * z - hand_r;
		if (what == P_BOTTLE && mouth.len() < 0.30 * k) { const V3 u = mouth.unit(), r_ = across(right, u).unit(); put(what, hex(0xffffff), hand_r, u.cross(r_), u, r_, 1, 1, 1); }
		else if (what >= P_MEGAPHONE || p.aim == 1 || p.aim == 2 || p.aim == 9 || p.move) put(what, hex(0xffffff), hand_r, way, r.cross(way), r, 1, 1, 1);
	}
	if (umbrella) {
		const V3 u_{ 0, 0, 1 }, f = V3{ fwd.x, fwd.y, 0 }.unit(), u = (u_ * 0.74 - f * 0.1).unit(), r = across(right, u).unit();
		put(P_BROLLY, hex(pick(BROLLY, int(h >> 7))), hand_r, u.cross(r), u, r, 1, 1, 1);
	}
	if (you) {
		// Where a weapon goes: the middle of the fist and where it points, seen from the feet.
		grip[0] = hand_r - foot; grip[1] = fwd;
	}
}

void AgentView::finish() {
	if (frame % 64 == 0) {
		for (auto i = hats.begin(); i != hats.end();) i = frame - i->second.seen > 600 ? hats.erase(i) : std::next(i);
		for (auto i = felt.begin(); i != felt.end();) i = frame - i->second.seen > 600 ? felt.erase(i) : std::next(i);
		for (auto i = motions.begin(); i != motions.end();) i = frame - i->second.seen > 64 ? motions.erase(i) : std::next(i);
		for (auto i = postures.begin(); i != postures.end();) i = frame - i->second.seen > 64 ? postures.erase(i) : std::next(i);
	}
	level = 0;
	std::sort(lit.begin(), lit.end(), [](const Lit &a, const Lit &b) { return a.d2 < b.d2; });
	const float white[3] = { 1, 1, 1 };
	for (size_t i = 0; i < lit.size(); i++) {
		const Lit &l = lit[i];
		if (int(i) < native && !semantic) {
			if (l.head) lights.insert(lights.end(), &l.real[0][0], &l.real[0][0] + 2 * LIGHT_STRIDE);
			if (l.wail) lights.insert(lights.end(), l.wailing, l.wailing + LIGHT_STRIDE);
			continue;
		}
		if (l.head) { push(P_BEAM, l.beam, white); push(P_GLOW, l.glow, l.glow_rgb); }
		if (l.wail) push(P_GLOW, l.siren, l.siren_rgb);
	}
}
// Where the lights of an arm hang: share of it, height, from which length on.
static const float SIG_AT[3][3] = { { 1, 5.15f, 0 }, { 0.5f, 5.15f, 5.5f }, { 0, 3.1f, 0 } };
void AgentView::lamps(const TrafficSim &sim) {
	level = 0;
	const Rgb off = hex(0x1d1d1d), red = hex(0xff2a1a), amber = hex(0xffb000), green = hex(0x2bff6a), sem = hex(0xfaaa1e);
	for (const SignalHead &h : sim.T.heads) {
		if (h.down || !near(h.x, h.y, 2) || !seen(h.x, h.y, h.h, h.arm != 0 ? 11 : 3.5, 1)) continue;
		const int st = sim.head_state(h);
		const float x = float(h.x + std::cos(h.yaw) * 0.16), z = float(-(h.y + std::sin(h.yaw) * 0.16)), cy = float(h.h + (h.ped ? 2.45 : 3.1)), r = h.ped ? 0.17f : 0.2f;
		auto lamp = [&](float o, bool on, const Rgb &c) { push(P_LAMP, box_at(x, cy + o, z, r, r, r), semantic ? sem.c : on ? c.c : off.c); };
		if (h.arm != 0) {                       // on an arm over the street: one at its end, one half way, one at the pole
			for (const float (&p)[3] : SIG_AT) {
				if (p[2] > std::fabs(h.arm)) continue;
				const float a = h.arm * p[0], ax = x + std::sin(float(h.yaw)) * a, az = z + std::cos(float(h.yaw)) * a, ay = float(h.h) + p[1];
				auto on = [&](float o, bool is, const Rgb &c) { push(P_LAMP, box_at(ax, ay + o, az, 0.22f, 0.22f, 0.22f), semantic ? sem.c : is ? c.c : off.c); };
				on(0.28f, st == 0 || st == 1, red); on(0, st == 1 || st == 3, amber); on(-0.28f, st == 2, green);
			}
		} else if (h.ped) { lamp(0.15f, st == 0, red); lamp(-0.15f, st == 2, green); }
		else { lamp(0.28f, st == 0 || st == 1, red); lamp(0, st == 1 || st == 3, amber); lamp(-0.28f, st == 2, green); }
	}
}
void AgentView::signals(const TrafficGraph &T) {
	const float white[3] = { 1, 1, 1 };
	casting = false;
	for (const SignalHead &h : T.heads) {
		if (h.down || !near(h.x, h.y, 2) || !seen(h.x, h.y, h.h, h.arm != 0 ? 11 : 3.6, 1)) continue;
		level = level_at(h.x, h.y, h.h + 2);
		if (h.arm != 0) {
			const float yellow[3] = { 7.0f, 4.6f, 0.5f };
			const Mat34 at = pose(h.x, h.y, h.h, h.yaw, 0, 1);
			push(P_SIG_POLE, box_at(float(h.x), float(h.h), float(-h.y), 1.7f, 6.1f, 1.7f), white);
			push(P_SIG_HEAD, mul(at, box_at(0, 5.75f, h.arm / 2, 0.11f, 0.11f, std::fabs(h.arm))), white);
			for (const float (&p)[3] : SIG_AT) if (p[2] <= std::fabs(h.arm)) push(P_SIG_HEAD, mul(at, box_at(0, p[1], h.arm * p[0], 0.3f, 0.98f, 0.36f)), yellow);
			continue;
		}
		push(P_SIG_POLE, box_at(float(h.x), float(h.h), float(-h.y), 1, h.ped ? 2.75f : 3.6f, 1), white);
		push(P_SIG_HEAD, mul(pose(h.x, h.y, h.h + (h.ped ? 2.45 : 3.1), h.yaw, 0, 1), h.ped ? box_at(0, 0, 0, 0.24f, 0.62f, 0.32f) : box_at(0, 0, 0, 0.28f, 0.9f, 0.34f)), white);
	}
	level = 0;
}

} // namespace osmcore
