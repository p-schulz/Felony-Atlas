#include "agent_view.h"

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
const uint32_t TROUSERS[] = { 0x22252b, 0x34405a, 0x4a3d30, 0x2b2b2b };
const uint32_t SKIN[] = { 0xe0b48f, 0xc68a62, 0x8d5a3b, 0xf1c7a5 };
template <int N> uint32_t pick(const uint32_t (&l)[N], int i) { return l[((i % N) + N) % N]; }
uint32_t semantic_of(VType t) {
	switch (t) { case VType::Car: case VType::Van: return 0x00008e; case VType::Bus: return 0x003c64; case VType::Truck: case VType::Tank: return 0x000046; default: return 0x005064; }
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
	if (v.police) { dirt = 0.25 + 0.2 * h(1); rust = 0; return; }
	if (v.type == VType::Tank) { dirt = 0.9; rust = 0.25; return; }
	const bool heavy = v.type == VType::Truck || v.type == VType::Wagon || v.type == VType::Loco;
	dirt = std::min(1.0, (heavy ? 0.55 : 0.15) + 0.6 * h(2));
	rust = h(3) < (heavy ? 0.6 : 0.3) ? 0.2 + 0.6 * h(4) : 0.05 * h(5);
}

} // namespace

const char *const AgentView::POOL_NAMES[POOLS] = { "paint", "cabin", "glass", "dark", "wheel", "tail", "head", "torso", "leg", "arm", "skin", "hand", "lamp",
	"beam", "glare", "glow", "shadow", "sig_pole", "sig_head" };

void AgentView::begin() { for (int p = 0; p < P_SIG_POLE; p++) pools[p].data.clear(); }
bool AgentView::near(double x, double y, double pad) const { return cull_r <= 0 || sq(x - cull_x) + sq(y - cull_y) <= sq(cull_r + pad); }
void AgentView::push(Pool p, const Mat34 &m, const float *c, float a, const float *custom) {
	auto &d = pools[p].data;
	const size_t at = d.size();
	d.resize(at + STRIDE);
	float *o = &d[at];
	for (int i = 0; i < 12; i++) o[i] = m.m[i];
	o[12] = c[0]; o[13] = c[1]; o[14] = c[2]; o[15] = a;
	for (int i = 0; i < 4; i++) o[16 + i] = custom ? custom[i] : 0;
}

void AgentView::vehicle(const Body &v, double alpha) {
	if (!near(v.x, v.y, v.L)) return;
	const double pitch = v.ppitch + (v.pitch - v.ppitch) * alpha, scale = 1 - std::min(1.0, v.out / 1.2);
	const Mat34 base = basis(v.px, v.x, v.py, v.y, v.ph, v.h, v.pyaw, v.yaw, alpha, pitch, scale);
	double dirt, rust;
	wear_of(v, dirt, rust);
	// Both in one number: twentieths of dirt before the point, rust after it.
	const float wear = float(std::floor(dirt * 20) + std::min(rust, 0.99));
	const Rgb white{ { 1, 1, 1 } }, sem = hex(semantic_of(v.type));
	const bool phase = int(std::floor(time * 3.5 + (v.id & 3) * 0.25)) % 2 == 0;
	Mat34 turret{};
	if (v.turret_yaw != 0) turret = mul(base, mul(mul(box_at(-0.4f, 0, 0, 1, 1, 1), pose(0, 0, 0, v.turret_yaw, 0, 1)), box_at(0.4f, 0, 0, 1, 1, 1)));
	parts.clear();
	vehicle_shape(v, parts);
	static const Pool POOL[] = { P_PAINT, P_CABIN, P_GLASS, P_DARK, P_WHEEL, P_TAIL, P_HEAD };
	for (const VehiclePart &p : parts) {
		const Pool pool = POOL[p.mat];
		const bool skinned = pool == P_PAINT || pool == P_CABIN || pool == P_DARK;
		Rgb c = white;
		if (semantic) c = sem;
		else if (v.wreck && pool != P_WHEEL && !skinned) c = hex(0x141414);
		else if (pool == P_PAINT) {
			if (p.slot == VehiclePart::Cargo) c = hex(v.type == VType::Tank ? 0x84915f : v.type == VType::Truck ? v.color : v.rail ? 0xa9aeb3 : 0xe8e8e8);
			else c = hex(v.type == VType::Truck ? 0xd0d0d0 : v.color);
		} else if (p.slot == VehiclePart::SirenL) c = hex(v.siren && phase ? 0x3060ff : 0x10183a);
		else if (p.slot == VehiclePart::SirenR) c = hex(v.siren && !phase ? 0xff3030 : 0x3a1010);
		else if (pool == P_TAIL) c = hex(v.brake ? (night > 0.3 ? 0xff5040 : 0xff1a10) : night > 0.3 && !v.lights_off ? 0xc8140c : 0x5a0f0c);
		else if (pool == P_HEAD) c = hex(0xfff4d6);
		push(pool, mul(p.turret && v.turret_yaw != 0 ? turret : base, box_at(p.x, p.y, p.z, p.sx, p.sy, p.sz)), c.c, skinned ? wear : 1, p.cells);
	}
	if (semantic) return;
	const float L = float(v.L), W = float(v.W);
	Mat34 sm = mul(base, box_at(0, 0.08f, 0, L + 1.1f, 1, W + 1.1f));
	sm.m[3] += SHADOW_SHIFT; sm.m[11] += SHADOW_SHIFT;
	push(P_SHADOW, sm, white.c);
	const float hw = W / 2 - 0.3f;
	auto light = [&](Pool p, float x, float y, float z, float sx, float sz, float r, float g, float b) { const float c[3] = { r, g, b }; push(p, mul(base, box_at(x, y, z, sx, 1, sz)), c); };
	if (night > 0.15 && !v.lights_off && !v.wreck) {
		const float len = v.rail ? 36.f : v.type == VType::Bus || v.type == VType::Truck ? 30.f : v.type == VType::Tank ? 22.f : 26.f;
		light(P_BEAM, L / 2 + len / 2 - 0.4f, 0.07f, 0, len, std::max(7.f, W * 4.4f), 1, 1, 1);
		for (int sd : { -1, 1 }) {
			light(P_GLARE, L / 2 + 0.25f, 0.75f, sd * hw, 1.5f, 1.5f, 2.2f, 2.0f, 1.6f);
			if (v.brake) light(P_GLARE, -L / 2 - 0.1f, 0.85f, sd * hw, 0.8f, 0.8f, 2.6f, 0.18f, 0.08f);
			else light(P_GLARE, -L / 2 - 0.1f, 0.85f, sd * hw, 0.8f, 0.8f, 1.2f, 0.08f, 0.04f);
		}
		if (v.brake) light(P_GLOW, -L / 2 - 1.1f, 0.06f, 0, 3.4f, W * 1.6f, 0.9f, 0.06f, 0.03f);
		else light(P_GLOW, -L / 2 - 1.1f, 0.06f, 0, 3.4f, W * 1.6f, 0.36f, 0.025f, 0.015f);
	}
	// Police lights: red and blue light thrown around the car while the siren is on. The
	// materials fade with the night; by day a little of it stays.
	if (v.siren && !v.wreck) {
		const float k = float(0.35 + 0.65 * night), H = float(v.H);
		if (phase) { light(P_GLOW, 0, 0.06f, -1.2f, 13, 13, 0.25f * k, 0.4f * k, 1.6f * k); light(P_GLARE, 0, H + 0.15f, -0.35f, 2.2f, 2.2f, 0.6f, 0.9f, 3); }
		else { light(P_GLOW, 0, 0.06f, 1.2f, 13, 13, 1.6f * k, 0.12f * k, 0.12f * k); light(P_GLARE, 0, H + 0.15f, 0.35f, 2.2f, 2.2f, 3, 0.3f, 0.3f); }
	}
}

void AgentView::person(const Person &p, double alpha, double ox, double oy) {
	if (!near(p.x, p.y, 0)) return;
	Mat34 base = basis(p.px, p.x, p.py, p.y, p.ph, p.h, p.pyaw, p.yaw, alpha, p.fall > 0 ? -p.fall * PI / 2 : 0, p.scale * p.size);
	base.m[3] += float(ox); base.m[11] -= float(oy);
	const bool walking = p.fall <= 0 && (p.state == P_WALK || p.state == P_CROSS || p.state == P_TO_SEAT || p.state == P_FROM_SEAT);
	const float sw = walking ? float(std::sin(p.gait) * 0.5) : 0;
	const Rgb person = hex(0xdc143c);
	const Rgb shirt = semantic ? person : hex(p.shirt_hex >= 0 ? uint32_t(p.shirt_hex) : pick(SHIRTS, p.shirt)), trousers = semantic ? person : hex(pick(TROUSERS, p.id)), skin = semantic ? person : hex(pick(SKIN, p.id));
	const uint32_t hsh = uint32_t(p.id + 7) * 2654435761u;
	const float top[4] = { float(hsh % 8), 0, 0, 0 }, leg[4] = { float((hsh >> 8) % 8), 0, 0, 0 }, head[4] = { float((hsh >> 16) % 8), 0, 0, 0 };
	auto part = [&](Pool pool, const Rgb &c, const Mat34 &m, const float *var) { push(pool, mul(base, m), c.c, 1, var); };
	if (p.state == P_SIT) {
		// Hips on the seat (0.47 m), thighs forward, shins down, hands in the lap.
		part(P_TORSO, shirt, rot_z(-0.1f, 0.77f, 0, 0.06f, 0.24f, 0.6f, 0.42f), top);
		part(P_SKIN, skin, box_at(-0.07f, 1.21f, 0, 0.21f, 0.24f, 0.2f), head);
		for (int s : { -1, 1 }) {
			part(P_LEG, trousers, box_at(0.13f, 0.47f, s * 0.1f, 0.46f, 0.16f, 0.15f), leg);
			part(P_LEG, trousers, box_at(0.35f, 0.24f, s * 0.1f, 0.15f, 0.46f, 0.14f), leg);
			part(P_ARM, shirt, rot_z(0.02f, 0.86f, s * 0.24f, 0.55f, 0.09f, 0.46f, 0.09f), top);
			part(P_HAND, skin, box_at(0.2f, 0.66f, s * 0.18f, 0.085f, 0.085f, 0.085f), nullptr);
		}
		return;
	}
	part(P_TORSO, shirt, box_at(0, 1.18f, 0, 0.24f, 0.6f, 0.42f), top);
	part(P_SKIN, skin, box_at(0.02f, 1.62f, 0, 0.21f, 0.24f, 0.2f), head);
	// Legs and arms swing about the lateral axis at hip and shoulder.
	for (int s : { -1, 1 }) {
		const float a = sw * -s;
		part(P_LEG, trousers, mul(rot_z(0, 0.88f, s * 0.1f, a, 1, 1, 1), box_at(0, -0.44f, 0, 0.16f, 0.88f, 0.15f)), leg);
		const Mat34 sh = rot_z(0, 1.45f, s * 0.27f, -a * 0.8f, 1, 1, 1);
		part(P_ARM, shirt, mul(sh, box_at(0, -0.29f, 0, 0.09f, 0.58f, 0.09f)), top);
		part(P_HAND, skin, mul(sh, box_at(0, -0.62f, 0, 0.085f, 0.085f, 0.085f)), nullptr);
	}
}

void AgentView::lamps(const TrafficSim &sim) {
	const Rgb off = hex(0x1d1d1d), red = hex(0xff2a1a), amber = hex(0xffb000), green = hex(0x2bff6a), sem = hex(0xfaaa1e);
	for (const SignalHead &h : sim.T.heads) {
		if (!near(h.x, h.y, 2)) continue;
		const int st = sim.head_state(h);
		const float x = float(h.x + std::cos(h.yaw) * 0.16), z = float(-(h.y + std::sin(h.yaw) * 0.16)), cy = float(h.h + (h.ped ? 2.45 : 3.1)), r = h.ped ? 0.17f : 0.2f;
		auto lamp = [&](float o, bool on, const Rgb &c) { push(P_LAMP, box_at(x, cy + o, z, r, r, r), semantic ? sem.c : on ? c.c : off.c); };
		if (h.ped) { lamp(0.15f, st == 0, red); lamp(-0.15f, st == 2, green); }
		else { lamp(0.28f, st == 0 || st == 1, red); lamp(0, st == 1 || st == 3, amber); lamp(-0.28f, st == 2, green); }
	}
}
void AgentView::signals(const TrafficGraph &T) {
	const float white[3] = { 1, 1, 1 };
	pools[P_SIG_POLE].data.clear(); pools[P_SIG_HEAD].data.clear();
	for (const SignalHead &h : T.heads) {
		push(P_SIG_POLE, box_at(float(h.x), float(h.h), float(-h.y), 1, h.ped ? 2.75f : 3.6f, 1), white);
		push(P_SIG_HEAD, mul(pose(h.x, h.y, h.h + (h.ped ? 2.45 : 3.1), h.yaw, 0, 1), h.ped ? box_at(0, 0, 0, 0.24f, 0.62f, 0.32f) : box_at(0, 0, 0, 0.28f, 0.9f, 0.34f)), white);
	}
}

} // namespace osmcore
