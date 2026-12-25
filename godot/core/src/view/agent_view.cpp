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
const uint32_t TROUSERS[] = { 0x22252b, 0x34405a, 0x4a3d30, 0x2b2b2b };
const uint32_t SKIN[] = { 0xe0b48f, 0xc68a62, 0x8d5a3b, 0xf1c7a5 };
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
	"body_sedan", "body_hatch", "body_estate", "body_suv", "body_coupe", "body_van", "body_bus", "body_cab", "body_tram", "body_saloon80", "body_wagon80", "body_coupe70", "body_compact70", "torso", "thigh", "shin", "foot", "upper", "fore", "skin", "ball", "hand",
	"hair", "hair_long", "hat", "bag", "skirt", "umbrella", "lamp",
	"beam", "glare", "glow", "shadow", "sig_pole", "sig_head" };

void AgentView::begin() { for (int p = 0; p < P_SIG_POLE; p++) pools[p].data.clear(); lit.clear(); lights.clear(); frame++; }
// How a vehicle moves, told by where it is: wheels turn and steer, the body dips under the brakes and
// leans out of the curve on its springs.
const AgentView::Motion &AgentView::follow(const Body &v, double x, double y, double yaw, double base) {
	auto [it, fresh] = motions.try_emplace(&v, Motion{ x, y, yaw, time });
	Motion &m = it->second;
	m.seen = frame;
	const double dx = x - m.x, dy = y - m.y, dt = time - m.t;
	if (fresh || dx * dx + dy * dy > 36 || dt > 0.5 || dt < 0) { const double s = m.spin; m = Motion{ x, y, yaw, time }; m.spin = s; m.seen = frame; return m; }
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
void AgentView::blend(const Person &p, double x, double y, Skeleton &s) {
	auto [it, fresh] = postures.try_emplace(&p);
	Posture &q = it->second;
	const double dt = time - q.t;
	if (fresh || sq(x - q.x) + sq(y - q.y) > 9 || dt > 0.5 || dt < 0) { q.key = s.key; q.since = 9; }
	else if (q.key != s.key) { q.from = q.shown; q.key = s.key; q.since = 0; }
	else q.since += dt;
	q.x = x; q.y = y; q.t = time; q.seen = frame;
	const double k = q.since / (s.key == 1 ? 0.45 : 0.2);
	if (k < 1) {
		const double b = k * k * (3 - 2 * k);
		for (int i = 0; i < JOINTS; i++) s.at[i] = q.from.at[i] + (s.at[i] - q.from.at[i]) * b;
		for (int i = 0; i < 2; i++) s.sole[i] = (q.from.sole[i] + (s.sole[i] - q.from.sole[i]) * b).unit();
		s.look = q.from.look + (s.look - q.from.look) * b; s.nod = q.from.nod + (s.nod - q.from.nod) * b;
	}
	q.shown = s;
}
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

void AgentView::vehicle(const Body &body, double alpha) {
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
	const bool slim = two_wheeled(v.type), springs = !slim && !v.rail && !v.wreck && v.type != VType::Tank;
	if (v.roll != 0 && !springs) { const float c = float(std::cos(v.roll)), s = float(std::sin(v.roll)); base = mul(base, Mat34{ { 1, 0, 0, 0, 0, c, -s, 0, 0, s, c, 0 } }); }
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
	const Motion &m = v.id < -1000000 || semantic ? STILL : follow(body, base.m[3], -base.m[11], v.pyaw + dyaw * alpha, v.L * 0.6);
	// What sits on the springs.
	Mat34 sprung = base;
	if (springs) {
		const float a = float(v.roll != 0 ? v.roll : m.lean), c = std::cos(a), s = std::sin(a), up = 0.35f, d = float(v.ppitch != 0 || v.pitch != 0 ? m.dive * 0.4 : m.dive);
		sprung = mul(base, mul(box_at(0, up, 0, 1, 1, 1), mul(Mat34{ { 1, 0, 0, 0, 0, c, -s, 0, 0, s, c, 0 } }, rot_z(0, 0, 0, d, 1, 1, 1))));
		sprung = mul(sprung, box_at(0, -up, 0, 1, 1, 1));
	}
	const bool duty = painted && (v.police || v.ambulance || v.service == 2);
	const int tone = v.police ? tone_police : tone_others;
	const bool lamps_on = night > 0.3 && !v.lights_off && !v.wreck;
	const float tail = v.wreck ? 0.f : v.brake ? 1.f : lamps_on ? 0.45f : 0.f, head = lamps_on ? 1.f : 0.f, blink = !v.wreck && m.blinks && std::fmod(time * 1.5, 1.0) < 0.5 ? float(m.blinks) : 0.f;
	parts.clear();
	vehicle_shape(v, parts);
	static const Pool POOL[] = { P_PAINT, P_GLASS, P_DARK, P_WHEEL, P_TAIL, P_HEAD, P_HOOP, P_ALLOY, P_BODY };
	for (const VehiclePart &p : parts) {
		if (p.model >= 0) {
			const VehicleModel &M = MODELS[p.model];
			// A last tram car is the first one turned round: its lamps are red.
			// A quarter more: there is a driver, body.gdshader shows them behind the glass.
			const bool manned = !v.wreck && !v.rail && (crew || &v == own || v.siren || std::fabs(v.v) > 0.3);
			const float cells[4] = { (v.police ? 5.f : v.ambulance ? 10.f : float(M.layer)) + (duty ? 16.f : 0.f) + (manned ? 0.25f : 0.f), v.rail ? 0.f : tail, v.rail && p.sx < 0 ? -1.f : head, blink };
			push(Pool(P_BODY + p.model), mul(sprung, box_at(p.x, p.y, p.z, p.sx, p.sy, p.sz)), semantic ? sem.c : hex(v.type == VType::Truck && v.service != 2 ? 0xd0d0d0 : v.color).c, wear, cells);
			continue;
		}
		if (p.role != VehiclePart::Still) {
			// Wheels show their outside, turn, and in front steer.
			const double a = -m.spin / (p.sy / 2), side = p.z < 0 ? PI : 0;
			const Mat34 w = mul(mul(mul(box_at(p.x, p.y, p.z, 1, 1, 1), pose(0, 0, 0, p.role == VehiclePart::Steers ? m.steer : 0, 0, 1)), rot_z(0, 0, 0, float(std::fmod(a, 2 * PI)), 1, 1, 1)), mul(pose(0, 0, 0, side, 0, 1), box_at(0, 0, 0, p.sx, p.sy, p.sz)));
			const uint32_t h = uint32_t(v.id + 7) * 2654435761u;
			const float rim[4] = { p.mat == VehiclePart::Alloy ? float((h >> 9) % 4) : 0.f, 0, 0, 0 };
			push(POOL[p.mat], mul(base, w), semantic ? sem.c : v.wreck ? hex(0x303030).c : white.c, 1, rim);
			continue;
		}
		const Pool pool = POOL[p.mat];
		const bool skinned = pool == P_PAINT || pool == P_DARK;
		Rgb c = white;
		if (semantic) c = sem;
		else if (v.wreck && pool != P_WHEEL && pool != P_HOOP && !skinned) c = hex(0x141414);
		else if (pool == P_PAINT) {
			if (p.slot == VehiclePart::Cargo) c = hex(v.type == VType::Tank ? 0x84915f : v.type == VType::Truck ? v.color : v.rail ? 0xa9aeb3 : 0xe8e8e8);
			else c = hex(v.type == VType::Truck && v.service != 2 ? 0xd0d0d0 : v.color);
		} else if (p.slot == VehiclePart::SirenL || p.slot == VehiclePart::SirenR) {
			const bool left = p.slot == VehiclePart::SirenL, on = v.siren && (steady || phase == left);
			c = tone == Red || (tone == RedBlue && !left) ? hex(on ? 0xff3030 : 0x3a1010) : hex(on ? 0x3060ff : 0x10183a);
		}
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
	Mat34 sm = mul(base, box_at(0, 0.08f, 0, L + 1.1f, 1, W + 1.1f));
	sm.m[3] += SHADOW_SHIFT; sm.m[11] += SHADOW_SHIFT;
	push(P_SHADOW, sm, white.c);
	const float hw = slim ? 0.f : W / 2 - 0.3f;
	auto light = [&](Pool p, float x, float y, float z, float sx, float sz, float r, float g, float b) { const float c[3] = { r, g, b }; push(p, mul(base, box_at(x, y, z, sx, 1, sz)), c); };
	Lit l{};
	l.d2 = &body == own ? -1 : sq(body.x - cull_x) + sq(body.y - cull_y);
	const double cy = std::cos(body.yaw), sy = std::sin(body.yaw), hl = body.L / 2;
	const float mine = &body == own ? 1.f : 0.f;
	auto real = [&](LightKind kind, double fwd, double up, double range) { return std::array<float, LIGHT_STRIDE>{ float(kind), float(body.x + cy * fwd), float(body.y + sy * fwd), float(body.h + std::sin(body.pitch) * fwd + up), float(body.yaw), float(slim ? 0.04 * k : body.W / 2 - 0.3 * k), float(range), mine }; };
	auto put = [](float *to, const std::array<float, LIGHT_STRIDE> &a) { std::copy(a.begin(), a.end(), to); };
	if (night > 0.15 && !v.lights_off && !v.wreck) {
		// The little lamps of bicycles and e-scooters light nothing but themselves.
		const bool little = v.type >= VType::Bicycle && &body != own;
		l.head = !little;
		const float len = v.rail ? 36.f : v.type == VType::Bus || v.type == VType::Truck ? 30.f : v.type == VType::Tank ? 22.f : v.type >= VType::Bicycle ? 14.f : 26.f;
		l.beam = mul(base, box_at(L / 2 + len / 2 - 0.4f, 0.07f, 0, len, 1, std::max(10.f, W * 6.f)));
		put(l.real[0], real(L_HEAD, hl - 0.1, 0.7 * k, len * 1.6));
		put(l.real[1], real(v.brake ? L_BRAKE : L_TAIL, -hl - 0.35, 0.7 * k, v.brake ? 6.5 : 4));
		if (little) { light(P_GLARE, L / 2, 0.9f, 0, 0.7f, 0.7f, 1.6f, 1.5f, 1.3f); light(P_GLARE, -L / 2, 0.5f, 0, 0.5f, 0.5f, 1.4f, 0.1f, 0.05f); }
		else for (int sd : { -1, 1 }) {
			if (slim && sd < 0) continue;
			light(P_GLARE, L / 2 + 0.25f, 0.75f, sd * hw, 1.5f, 1.5f, 2.2f, 2.0f, 1.6f);
			if (v.brake) light(P_GLARE, -L / 2 - 0.1f, 0.85f, sd * hw, 0.8f, 0.8f, 2.6f, 0.18f, 0.08f);
			else light(P_GLARE, -L / 2 - 0.1f, 0.85f, sd * hw, 0.8f, 0.8f, 1.2f, 0.08f, 0.04f);
		}
		l.glow = mul(base, box_at(-L / 2 - 1.1f, 0.06f, 0, 3.4f, 1, W * 1.6f));
		const float g[2][3] = { { 0.36f, 0.025f, 0.015f }, { 0.9f, 0.06f, 0.03f } };
		std::copy(g[v.brake ? 1 : 0], g[v.brake ? 1 : 0] + 3, l.glow_rgb);
	}
	// Police lights: red and blue light thrown around the car while the siren is on (the
	// materials fade with the night).
	if (v.siren && !v.wreck) {
		const float k = float(0.35 + 0.65 * night), H = float(v.H);
		l.wail = true;
		l.siren = mul(base, box_at(0, 0.06f, phase ? -1.2f : 1.2f, 13, 1, 13));
		const float c[2][3] = { { 1.6f * k, 0.12f * k, 0.12f * k }, { 0.25f * k, 0.4f * k, 1.6f * k } };
		const bool blue = tone == Blue || (tone == RedBlue && phase);
		std::copy(c[blue], c[blue] + 3, l.siren_rgb);
		put(l.wailing, real(blue ? L_BLUE : L_RED, 0, body.H + 0.7, 17));
		if (blue) light(P_GLARE, 0, H + 0.15f, phase ? -0.35f : 0.35f, 2.2f, 2.2f, 0.6f, 0.9f, 3);
		else light(P_GLARE, 0, H + 0.15f, phase ? -0.35f : 0.35f, 2.2f, 2.2f, 3, 0.3f, 0.3f);
	}
	if (l.head || l.wail) lit.push_back(l);
}

namespace {
uint32_t looks_of(const Person &p) { return uint32_t(p.id + 7) * 2654435761u; }
bool has_umbrella(const Person &p, double rain) { return rain > 0.15 && p.id >= 0 && p.state != P_SIT && !p.aim && !p.ride && (looks_of(p) >> 5) % 100 < 45; }
} // namespace

// On two wheels: the pose in the frame of the vehicle, leaning with it. k: its scale.
void AgentView::mounted(const Person &p, const Mat34 &base, double k) {
	if (k < 0.01) return;
	const Skeleton q = pose_of(p, 0, time);
	const float *m = base.m;
	auto turn = [&](const V3 &v) { const double x = v.x, y = v.z, z = -v.y; return V3{ m[0] * x + m[1] * y + m[2] * z, -(m[8] * x + m[9] * y + m[10] * z), m[4] * x + m[5] * y + m[6] * z }; };
	const V3 o{ m[3], -m[11], m[7] };
	V3 at[JOINTS], sole[2] = { turn(q.sole[0]).unit(), turn(q.sole[1]).unit() };
	for (int i = 0; i < JOINTS; i++) at[i] = o + turn(q.at[i]);
	Person r = p;
	r.size = k; r.scale = 1;
	dress(r, at, sole, o, false);
}
void AgentView::person(const Person &p, double alpha, double ox, double oy) {
	if (!near(p.x, p.y, 0)) return;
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
	Skeleton q = pose_of(p, pace, time, umbrella);
	blend(p, o.x, o.y, q);
	auto turn = [&](const V3 &v) { return V3{ v.x * c - v.y * s, v.x * s + v.y * c, v.z }; };
	V3 at[JOINTS], sole[2] = { turn(q.sole[0]), turn(q.sole[1]) };
	for (int i = 0; i < JOINTS; i++) at[i] = o + turn(q.at[i]) * k;
	dress(p, at, sole, o, umbrella, q.look, q.nod);
}
void AgentView::limp(const Person &p, const Ragdoll &r) {
	const V3 mid = r.centre();
	if (!near(mid.x, mid.y, 1)) return;
	const V3 sole[2] = { (r.at[KNEE_L] - r.at[FOOT_L]).unit(), (r.at[KNEE_R] - r.at[FOOT_R]).unit() };
	dress(p, r.at, sole, mid - V3{ 0, 0, 0.12 }, false);
}

// Draws a person around the given joints. `foot`: the point they shrink to when they fade.
void AgentView::dress(const Person &p, const V3 *at, const V3 *sole, const V3 &foot, bool umbrella, double look, double bow) {
	const Rgb one = hex(p.ride ? 0xff0000 : 0xdc143c);        // riders are a class of their own
	const uint32_t h = looks_of(p);
	// The player always wears the orange jacket, officers uniform and cap.
	const bool you = p.id == -1, uniform = p.id < 0 && p.shirt_hex == 0x22345e, claus = santa(p), fireman = p.id < 0 && p.shirt_hex == 0x2a2c33, medical = p.id < 0 && p.shirt_hex == 0xe0561f;
	const Outfit *out = uniform ? &police : fireman ? &fire : medical ? &medic : nullptr;
	const int top = claus || fireman ? 6 : you || uniform ? 5 : h % 8, legs = you || claus || fireman ? 0 : (h >> 8) % 8, face = claus || fireman ? 4 : you ? 1 : (uniform ? 6 : (h >> 16) % 8);
	static const uint32_t HAIR[] = { 0x2a1d14, 0x6b4426, 0xc9a15a, 0x9c9a96, 0, 0x121212, 0x2e4f86, 0x7a3a1c }, BAGS[] = { 0x3b2a1e, 0x1d1f24, 0x8a2f2f, 0xc9b48a }, BROLLY[] = { 0x16181c, 0x20304e, 0x7a1f24, 0x3c5a48, 0xc8b23a, 0x5a5d63 };
	// Who burnt is black, whatever they wore.
	const float soot = semantic ? 0.f : float(std::min(1.0, std::max(0.0, p.burnt)));
	auto col = [&](uint32_t c) {
		if (semantic) return one;
		Rgb q = hex(c);
		const Rgb coal = hex(0x15110f);
		for (int i = 0; i < 3; i++) q.c[i] += (coal.c[i] - q.c[i]) * soot;
		return q;
	};
	Rgb hair = col(HAIR[face]), trousers = col(pick(TROUSERS, p.id));
	if (uniform) hair = col(out->cap);
	if (out) trousers = col(out->legs);
	if (claus) trousers = col(0xb3141a);
	const Rgb shirt = col(claus ? 0xb3141a : out ? out->top : p.shirt_hex >= 0 ? uint32_t(p.shirt_hex) : pick(SHIRTS, p.shirt)), skin = col(pick(SKIN, p.id));
	const float vt[4] = { float(top), 0, 0, p.id <= -6000 || out ? 1.f : 0.f }, vl[4] = { float(legs), 0, 0, 0 }, vf[4] = { float(face), 0, 0, 0 };
	// Build: slim to broad; what is short-sleeved, who wears a skirt.
	const double k = p.size * p.scale, wide = 0.9 + 0.22 * ((h >> 20) % 16) / 15.0, deep = 0.88 + 0.3 * ((h >> 24) % 16) / 15.0;
	const bool bare = p.id >= 0 && (top == 0 || top == 4) && (h >> 13) % 3, skirt = p.id >= 0 && !claus && (face == 2 || face == 5 || face == 7) && (h >> 11) % 3 == 0;
	auto put = [&](Pool pool, const Rgb &c, const V3 &o, const V3 &f, const V3 &u, const V3 &r, double sx, double sy, double sz, const float *var) {
		const V3 q = foot + (o - foot) * p.scale;
		sx *= k; sy *= k; sz *= k;
		const float own[4] = { var ? var[0] : 0.f, 0, soot, var ? var[3] : 0.f };
		push(pool, { { float(f.x * sx), float(u.x * sy), float(r.x * sz), float(q.x), float(f.z * sx), float(u.z * sy), float(r.z * sz), float(q.z), float(-f.y * sx), float(-u.y * sy), float(-r.y * sz), float(-q.y) } }, c.c, 1, own);
	};
	const V3 sh = (at[SHOULDER_L] + at[SHOULDER_R]) * 0.5, hp = (at[HIP_L] + at[HIP_R]) * 0.5, up = (sh - hp).unit();
	V3 right = at[SHOULDER_R] - at[SHOULDER_L];
	right = (right - up * right.dot(up)).unit();
	const V3 fwd = up.cross(right);
	// A limb from a down to b, a little longer than the bone so that the joints close.
	auto limb = [&](Pool pool, const Rgb &c, const V3 &a, const V3 &b, double sx, double over, double sz, const float *var) {
		const V3 d = a - b, u = d.unit();
		V3 r = right - u * right.dot(u);
		r = r.len() > 0.05 ? r.unit() : (fwd - u * fwd.dot(u)).unit();
		put(pool, c, (a + b) * 0.5, u.cross(r), u, r, sx, d.len() / p.size + over, sz, var);
	};
	put(P_TORSO, shirt, hp + (sh - hp) * 0.5, fwd, up, right, 0.24 * deep, 0.67, 0.42 * wide, vt);
	put(P_BALL, trousers, hp - up * 0.03, fwd, up, right, 0.19 * deep, 0.2, 0.33 * wide, nullptr);
	const V3 head = at[HEAD], neck = (up + (head - sh).unit()).unit(), ahead = neck.cross(right).unit();
	// The head turns on the neck.
	const V3 left_ = right * -1, face_to = ahead * std::cos(look) + left_ * std::sin(look), hf = (face_to * std::cos(bow) - neck * std::sin(bow)).unit(), hr = hf.cross(neck).unit(), nod = hr.cross(hf).unit();
	if (claus) {
		// Cap with a rim and a bobble, beard, belly, belt, and the hem of the coat.
		const Rgb red = col(0xb3141a), fur = col(0xf2f0ea), black = col(0x141414);
		const double z = p.size;
		put(P_BALL, fur, head + (nod * 0.075 + hf * 0.005) * z, hf, nod, hr, 0.265, 0.075, 0.235, nullptr);
		put(P_BALL, red, head + (nod * 0.135 - hf * 0.015) * z, hf, nod, hr, 0.225, 0.2, 0.2, nullptr);
		put(P_BALL, red, head + (nod * 0.17 - hf * 0.12) * z, (hf - nod * 0.5).unit(), (nod + hf * 0.5).unit(), hr, 0.22, 0.1, 0.11, nullptr);
		put(P_BALL, fur, head + (nod * 0.09 - hf * 0.23) * z, hf, nod, hr, 0.09, 0.09, 0.09, nullptr);
		put(P_BALL, fur, head + (nod * -0.115 + hf * 0.075) * z, hf, nod, hr, 0.13, 0.22, 0.17, nullptr);
		put(P_BALL, red, hp + up * (0.17 * z) + fwd * (0.05 * z), fwd, up, right, 0.36, 0.42, 0.44, nullptr);
		put(P_BALL, black, hp + up * (0.13 * z) + fwd * (0.045 * z), fwd, up, right, 0.385, 0.085, 0.47, nullptr);
		put(P_BALL, col(0xd8a422), hp + up * (0.13 * z) + fwd * (0.235 * z), fwd, up, right, 0.03, 0.085, 0.09, nullptr);
		put(P_BALL, fur, hp - up * (0.03 * z), fwd, up, right, 0.33, 0.09, 0.42, nullptr);
	}
	if (fireman) {
		// Helmet with a brim and a neck guard, bright bands on the coat, an air bottle.
		const Rgb shell = col(out->cap), band = col(out->band), grey = col(0xc4c8c8);
		const double z = p.size;
		put(P_BALL, shell, head + nod * (0.05 * z), hf, nod, hr, 0.3, 0.27, 0.27, nullptr);
		put(P_BALL, shell, head + (nod * 0.05 - hf * 0.03) * z, hf, nod, hr, 0.37, 0.05, 0.31, nullptr);
		put(P_BALL, col(0x1a1c20), head + (nod * -0.05 - hf * 0.08) * z, hf, nod, hr, 0.17, 0.2, 0.24, nullptr);
		put(P_BALL, band, hp + (sh - hp) * 0.62, fwd, up, right, 0.285 * deep, 0.07, 0.455 * wide, nullptr);
		put(P_BALL, grey, hp + (sh - hp) * 0.18, fwd, up, right, 0.29 * deep, 0.06, 0.45 * wide, nullptr);
		put(P_BALL, col(0xb8a21e), hp + (sh - hp) * 0.55 - fwd * (0.17 * z), fwd, up, right, 0.16, 0.5, 0.16, nullptr);
	}
	if (out && !fireman) {
		// A bright band round the chest; on the back a cross or the bar with the word.
		const double z = p.size;
		if (out->band) put(P_BALL, col(out->band), hp + (sh - hp) * 0.3, fwd, up, right, 0.285 * deep, 0.06, 0.45 * wide, nullptr);
		const V3 back = hp + (sh - hp) * 0.68 - fwd * (0.118 * deep * z);
		if (out->badge && medical) { put(P_BALL, col(out->badge), back, fwd, up, right, 0.05, 0.24, 0.075, nullptr); put(P_BALL, col(out->badge), back, fwd, up, right, 0.05, 0.075, 0.24, nullptr); }
		else if (out->badge) put(P_BALL, col(out->badge), back, fwd, up, right, 0.05, 0.08, 0.3, nullptr);
	}
	put(P_BALL, skin, sh + (head - sh) * 0.38, ahead, neck, right, 0.115, 0.2, 0.11, nullptr);
	put(P_SKIN, skin, head, hf, nod, hr, 0.205, 0.255, 0.172, vf);
	// Whoever rides a motorcycle wears a helmet, except you.
	if (p.ride == 1 && !you) put(P_BALL, semantic ? one : hex(pick(BROLLY, int(h >> 9)) + 0x202020), head + nod * (0.015 * p.size), hf, nod, hr, 0.29, 0.3, 0.265, nullptr);
	else if (face == 6) put(P_HAT, hair, head, hf, nod, hr, 0.215, 0.255, 0.185, nullptr);
	else if (face != 4) {
		const bool lng = face == 2 || face == 5;
		put(lng ? P_HAIR_LONG : P_HAIR, hair, head, hf, nod, hr, 0.215, 0.26, 0.188, nullptr);
		if (face == 7) put(P_BALL, hair, head + (nod * 0.09 - hf * 0.105) * p.size, hf, nod, hr, 0.1, 0.1, 0.1, nullptr);
	}
	for (int s = 0; s < 2; s++) {
		limb(P_THIGH, skirt ? skin : trousers, at[HIP_L + s], at[KNEE_L + s], 0.168 * deep, 0.07, 0.158 * wide, vl);
		limb(P_SHIN, skirt ? skin : trousers, at[KNEE_L + s], at[FOOT_L + s], 0.125, 0.05, 0.12, vl);
		const V3 u = sole[s];
		V3 r = right - u * right.dot(u);
		r = r.unit();
		const V3 f = u.cross(r);
		put(P_FOOT, claus ? col(0x141414) : shirt, at[FOOT_L + s] + (f * 0.045 - u * 0.022) * p.size, f, u, r, 0.265, 0.1, 0.1, vl);
		limb(P_UPPER, shirt, at[SHOULDER_L + s] + right * ((s ? -0.012 : 0.012) * p.size), at[ELBOW_L + s], 0.122 * deep, 0.085, 0.115 * wide, vt);
		limb(P_FORE, bare ? skin : shirt, at[ELBOW_L + s], at[HAND_L + s], 0.088, 0.035, 0.085, vt);
		{
			const V3 d = (at[ELBOW_L + s] - at[HAND_L + s]).unit();
			V3 r = right - d * right.dot(d);
			r = r.len() > 0.05 ? r.unit() : (fwd - d * fwd.dot(d)).unit();
			put(P_HAND, skin, at[HAND_L + s] - d * (0.055 * p.size), d.cross(r), d, r, 0.088, 0.165, 0.052, nullptr);
		}
	}
	// A coat reaches the knees, a skirt too.
	if ((top == 6 && !claus && !fireman) || skirt) {
		const V3 kn = (at[KNEE_L] + at[KNEE_R]) * 0.5, d = hp + up * (0.1 * p.size) - kn, u = d.unit();
		const double spread = std::max(1.0, (std::fabs((at[KNEE_L] - at[KNEE_R]).dot(fwd)) / p.size + 0.24) / 0.27);
		V3 r = (right - u * right.dot(u)).unit();
		put(P_SKIRT, top == 6 ? shirt : trousers, (hp + up * (0.1 * p.size) + kn) * 0.5, u.cross(r), u, r, 0.25 * deep * spread, d.len() / p.size + 0.04, 0.37 * wide, nullptr);
	}
	if (top == 7) put(P_BAG, col(0x3b4035), sh - up * (0.22 * p.size) - fwd * (0.17 * p.size), fwd, up, right, 0.15, 0.42, 0.29, nullptr);
	else if (p.id >= 0 && !claus && (h >> 26) % 5 == 0 && p.state != P_SIT && !p.ride) {
		// A bag in the left hand hangs straight down.
		const V3 z{ 0, 0, 1 }, f = V3{ fwd.x, fwd.y, 0 }.unit();
		put(P_BAG, col(BAGS[(h >> 9) % 4]), at[HAND_L] - z * (0.24 * p.size), f, z, f.cross(z), 0.3, 0.27, 0.1, nullptr);
	}
	if (umbrella) {
		const V3 z{ 0, 0, 1 }, f = V3{ fwd.x, fwd.y, 0 }.unit(), tip = at[HAND_R] + z * (0.78 * p.size) - f * (0.1 * p.size);
		put(P_UMBRELLA, col(pick(BROLLY, int(h >> 7))), tip, f, z, f.cross(z), 1.12, 0.26, 1.12, nullptr);
		limb(P_BALL, col(0x202225), tip, at[HAND_R], 0.022, 0.02, 0.022, nullptr);
	}
}

void AgentView::finish() {
	if (frame % 64 == 0) {
		for (auto i = motions.begin(); i != motions.end();) i = frame - i->second.seen > 64 ? motions.erase(i) : std::next(i);
		for (auto i = postures.begin(); i != postures.end();) i = frame - i->second.seen > 64 ? postures.erase(i) : std::next(i);
	}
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
void AgentView::lamps(const TrafficSim &sim) {
	const Rgb off = hex(0x1d1d1d), red = hex(0xff2a1a), amber = hex(0xffb000), green = hex(0x2bff6a), sem = hex(0xfaaa1e);
	for (const SignalHead &h : sim.T.heads) {
		if (h.down || !near(h.x, h.y, 2)) continue;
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
		if (h.down) continue;
		push(P_SIG_POLE, box_at(float(h.x), float(h.h), float(-h.y), 1, h.ped ? 2.75f : 3.6f, 1), white);
		push(P_SIG_HEAD, mul(pose(h.x, h.y, h.h + (h.ped ? 2.45 : 3.1), h.yaw, 0, 1), h.ped ? box_at(0, 0, 0, 0.24f, 0.62f, 0.32f) : box_at(0, 0, 0, 0.28f, 0.9f, 0.34f)), white);
	}
}

} // namespace osmcore
