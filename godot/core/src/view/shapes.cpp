#include "shapes.h"
#include <cmath>
#include <string>
#include <unordered_map>

namespace osmcore {
namespace {

const int COLS = 8;
const std::pair<const char *, int> CELL_LIST[] = {
	{ "plain", 1 }, { "plain_dark", 1 }, { "car_side", 1 }, { "car_front", 1 }, { "car_back", 1 }, { "car_top", 1 }, { "car_roof", 1 }, { "car_win_side", 1 },
	{ "car_windshield", 1 }, { "car_rear_window", 1 }, { "police_side", 1 }, { "police_roof", 1 }, { "hatch", 1 }, { "van_side", 1 }, { "van_front", 1 }, { "van_back", 1 },
	{ "van_roof", 1 }, { "van_hood_side", 1 }, { "van_grille", 1 }, { "van_hood_top", 1 }, { "cab_side", 1 }, { "cab_front", 1 }, { "cab_roof", 1 }, { "cargo_back", 1 },
	{ "bus_side", 2 }, { "bus_roof", 2 }, { "cargo_side", 2 }, { "cargo_roof", 2 },
	{ "bus_front", 1 }, { "bus_back", 1 }, { "ac_top", 1 }, { "tram_front", 1 }, { "tram_end", 1 }, { "loco_front", 1 }, { "coach_end", 1 }, { "wagon_end", 1 },
	{ "tram_side", 2 }, { "tram_roof", 2 }, { "loco_side", 2 }, { "loco_roof", 2 },
	{ "coach_side", 2 }, { "coach_roof", 2 }, { "metro_side", 2 }, { "wagon_side", 2 },
	{ "wagon_top", 2 }, { "track_side", 2 }, { "track_top", 2 }, { "hull_top", 2 },
	{ "hull_side", 1 }, { "hull_front", 1 }, { "hull_back", 1 }, { "turret_side", 1 }, { "turret_front", 1 }, { "turret_top", 1 }, { "track_end", 1 }, { "bumper", 1 },
	{ "car_side_b", 1 }, { "car_top_b", 1 }, { "car_front_b", 1 }, { "car_back_b", 1 },
};
float cell(const std::string &name) {
	static const std::unordered_map<std::string, float> M = [] {
		std::unordered_map<std::string, float> m;
		int col = 0, row = 0;
		for (auto &[n, span] : CELL_LIST) {
			if (col + span > COLS) { col = 0; row++; }
			m[n] = float(row * COLS + col + (span > 1 ? 128 * span : 0));
			col += span;
		}
		return m;
	}();
	return name.empty() ? -1 : M.at(name);
}

struct Builder {
	std::vector<VehiclePart> &out;
	bool turret = false;
	void box(VehiclePart::Mat m, VehiclePart::Slot c, double x, double y, double z, double sx, double sy, double sz,
			const std::string &side = "", const std::string &front = "", const std::string &back = "", const std::string &top = "") {
		out.push_back({ m, c, float(x), float(y), float(z), float(sx), float(sy), float(sz), { cell(side), cell(front), cell(back), cell(top) }, turret });
	}
	// A bar from (x0, y0) to (x1, y1) at z.
	void bar(VehiclePart::Mat m, VehiclePart::Slot c, double x0, double y0, double x1, double y1, double z, double thick, double wide) {
		box(m, c, (x0 + x1) / 2, (y0 + y1) / 2, z, std::hypot(x1 - x0, y1 - y0) + thick * 0.6, thick, wide);
		out.back().tilt = float(std::atan2(y1 - y0, x1 - x0));
	}
};
const auto PAINT = VehiclePart::Paint, DARK = VehiclePart::Dark, WHEEL = VehiclePart::Wheel, HEAD = VehiclePart::Head, TAIL = VehiclePart::Tail;
const auto NONE = VehiclePart::NoSlot, BODY = VehiclePart::BodyColour, CARGO = VehiclePart::Cargo;

// Riders are drawn by AgentView; their hands and feet find grips and pedals by the numbers in
// ragdoll.cpp.
void two_wheeler(const Body &v, Builder &b) {
	const auto HOOP = VehiclePart::Hoop;
	if (v.type == VType::Motorcycle && fleet) {
		// Closed wings: one skin from the lamp to the tail.
		for (double x : { -0.72, 0.72 }) { b.box(VehiclePart::Alloy, NONE, x, 0.32, 0, 0.64, 0.64, 0.14); b.out.back().role = VehiclePart::Rolls; }
		b.box(VehiclePart::Model, BODY, 0, 0, 0, v.L / 2.15, 1, 1); b.out.back().model = D_BIKE;
		b.box(DARK, NONE, 0.38, 1.04, 0, 0.05, 0.05, 0.74);
	} else if (v.type == VType::Motorcycle) {
		for (double x : { -0.72, 0.72 }) {
			b.box(HOOP, NONE, x, 0.32, 0, 0.64, 0.64, x < 0 ? 0.62 : 0.5); b.out.back().role = VehiclePart::Rolls;
			b.box(DARK, NONE, x, 0.32, 0, 0.24, 0.24, 0.05);
		}
		b.box(DARK, NONE, 0.02, 0.42, 0, 0.5, 0.36, 0.32);                                                    // engine
		b.bar(DARK, NONE, -0.72, 0.32, 0.0, 0.4, 0, 0.09, 0.26);
		b.bar(DARK, NONE, -0.85, 0.34, -0.1, 0.27, 0.2, 0.1, 0.1);                                            // exhaust
		b.bar(PAINT, BODY, -0.1, 0.8, 0.36, 0.86, 0, 0.24, 0.3);                                              // fuel tank
		b.bar(DARK, NONE, -0.6, 0.84, -0.12, 0.8, 0, 0.1, 0.27);                                              // seat
		b.bar(PAINT, BODY, -0.95, 0.9, -0.55, 0.78, 0, 0.13, 0.2);
		for (int s : { -1, 1 }) b.bar(DARK, NONE, 0.72, 0.32, 0.4, 1.0, s * 0.11, 0.05, 0.05);
		b.bar(PAINT, BODY, 0.55, 0.66, 0.9, 0.62, 0, 0.04, 0.17);                                             // mudguard
		b.bar(PAINT, BODY, 0.44, 0.84, 0.56, 0.98, 0, 0.22, 0.27);                                            // nose
		b.box(DARK, NONE, 0.38, 1.04, 0, 0.05, 0.05, 0.74);
		for (int s : { -1, 1 }) b.box(DARK, NONE, 0.45, 1.13, s * 0.27, 0.03, 0.08, 0.13);                    // mirrors
		b.box(HEAD, NONE, 0.65, 0.88, 0, 0.05, 0.13, 0.18);
		b.box(TAIL, NONE, -0.97, 0.88, 0, 0.04, 0.07, 0.16);
	} else if (v.type == VType::Bicycle) {
		for (double x : { -0.52, 0.52 }) { b.box(HOOP, NONE, x, 0.34, 0, 0.68, 0.68, 0.22); b.out.back().role = VehiclePart::Rolls; }
		auto tube = [&](double x0, double y0, double x1, double y1) { b.bar(PAINT, BODY, x0, y0, x1, y1, 0, 0.042, 0.042); };
		tube(0.02, 0.3, -0.17, 0.84); tube(0.02, 0.3, 0.37, 0.74); tube(-0.14, 0.76, 0.36, 0.8); tube(-0.52, 0.34, -0.14, 0.76); tube(-0.52, 0.34, 0.02, 0.3); tube(0.52, 0.34, 0.35, 0.86);
		b.bar(DARK, NONE, 0.35, 0.86, 0.33, 0.99, 0, 0.035, 0.035);
		b.box(DARK, NONE, 0.35, 1.0, 0, 0.04, 0.04, 0.54);
		b.box(DARK, NONE, -0.2, 0.9, 0, 0.26, 0.06, 0.15);
		b.box(WHEEL, NONE, 0.02, 0.3, 0.05, 0.19, 0.19, 0.02);
		for (int s : { -1, 1 }) {
			const double a = -v.gait * 0.75 + (s > 0 ? PI : 0), px = 0.02 + 0.17 * std::cos(a), py = 0.3 + 0.17 * std::sin(a);
			b.bar(DARK, NONE, 0.02, 0.3, px, py, s * 0.07, 0.025, 0.02);
			b.box(DARK, NONE, px, py, s * 0.12, 0.09, 0.025, 0.09);
		}
		b.box(HEAD, NONE, 0.42, 0.88, 0, 0.05, 0.06, 0.06);
		b.box(TAIL, NONE, -0.27, 0.78, 0, 0.03, 0.05, 0.05);
	} else {
		for (double x : { -0.45, 0.45 }) { b.box(WHEEL, NONE, x, 0.11, 0, 0.22, 0.22, 0.055); b.out.back().role = VehiclePart::Rolls; }
		b.box(PAINT, BODY, -0.02, 0.15, 0, 0.72, 0.055, 0.17);
		b.box(DARK, NONE, -0.03, 0.182, 0, 0.6, 0.012, 0.15);
		b.bar(PAINT, BODY, 0.45, 0.13, 0.35, 0.62, 0, 0.06, 0.06);
		b.bar(DARK, NONE, 0.37, 0.52, 0.27, 1.08, 0, 0.045, 0.045);
		b.box(DARK, NONE, 0.27, 1.1, 0, 0.04, 0.04, 0.46);
		b.bar(PAINT, BODY, -0.56, 0.24, -0.36, 0.25, 0, 0.02, 0.08);
		b.box(HEAD, NONE, 0.32, 1.02, 0, 0.04, 0.06, 0.05);
		b.box(TAIL, NONE, -0.58, 0.22, 0, 0.03, 0.04, 0.06);
	}
}

// Hull and turret are sculpted (tools/models/tank.py), in the same frame; the wheels turn by themselves.
void tank(const Body &v, Builder &b) {
	const double fx = v.L / 7.4, fz = v.W / 3.6;
	b.box(VehiclePart::TankHull, BODY, 0, 0, 0, fx, 1, fz);
	b.turret = true;
	b.box(VehiclePart::TankTurret, BODY, 0, 0, 0, fx, 1, fz);
	b.turret = false;
	auto wheel = [&](double x, double y, double r) {
		for (int s : { -1, 1 }) b.box(WHEEL, NONE, x * fx, y, s * 1.45 * fz, 2 * r, 2 * r, 0.5), b.out.back().role = VehiclePart::Rolls;
	};
	for (int i = 0; i < 7; i++) wheel(-2.42 + i * 4.84 / 6, 0.39, 0.34);
	wheel(-3.12, 0.60, 0.31); wheel(3.14, 0.62, 0.29);
}

void rail(const Body &v, Builder &b) {
	const double L = v.L, W = v.W, H = v.H;
	const bool lead = !v.lights_off, last = v.last, tram = v.type == VType::Tram;
	const double r = tram ? 0.34 : 0.46, floor = tram ? 0.38 : 1.05;
	const std::string d = "plain_dark", p = "plain";
	if (tram) {
		if (fleet) {
			const int i = lead || last ? 8 : D_TRAM_MIDDLE; const VehicleModel &M = model_of(i);
			b.box(VehiclePart::Model, BODY, 0, 0, 0, (lead || !last ? 1 : -1) * L / M.L, H / 3.2, (lead || !last ? 1 : -1) * W / M.W);
			b.out.back().model = i;
		} else if (lead || last) {
			// The first car has a rounded front; the last one is the same turned round.
			const VehicleModel &M = model_of(8);
			const double f = lead ? 1 : -1;
			b.box(VehiclePart::Model, BODY, 0, 0, 0, f * L / M.L, H / 3.4, f * W / M.W);
			b.out.back().model = 8;
		} else {
			b.box(PAINT, BODY, 0, (floor + H - 0.25) / 2, 0, L, H - 0.25 - floor, W, "tram_side", "tram_end", "tram_end", p);
			b.box(PAINT, CARGO, 0, H - 0.12, 0, L * 0.94, 0.24, W * 0.84, p, p, p, "tram_roof");
		}
		if (!fleet) b.box(DARK, NONE, 0.1 * L, H + 0.05, 0, L * 0.3, 0.2, W * 0.5, d, d, d, "track_top");
		if (lead) b.box(DARK, NONE, -0.15 * L, H + 0.3, 0, 1.6, 0.12, 0.5);
	} else if (v.type == VType::Loco) {
		b.box(PAINT, BODY, 0, (floor + H - 0.2) / 2, 0, L, H - 0.2 - floor, W, "loco_side", "loco_front", "loco_front", p);
		b.box(PAINT, CARGO, 0, H - 0.1, 0, L * 0.94, 0.2, W * 0.9, p, p, p, "loco_roof");
		for (double x : { -0.25, 0.0, 0.25 }) b.box(DARK, NONE, x * L, H + 0.02, 0, 1.4, 0.12, W * 0.55, d, d, d, "ac_top");
		b.box(DARK, NONE, 0, floor - 0.15, 0, L * 0.9, 0.3, W * 0.8, d, d, d, d);
	} else if (v.type == VType::Coach) {
		b.box(PAINT, BODY, 0, (floor + H - 0.25) / 2, 0, L, H - 0.25 - floor, W, v.metro ? "metro_side" : "coach_side", lead ? "tram_front" : "coach_end", "coach_end", p);
		b.box(PAINT, CARGO, 0, H - 0.12, 0, L * 0.96, 0.25, W * 0.92, p, p, p, "coach_roof");
		b.box(DARK, NONE, 0, floor - 0.15, 0, L * 0.9, 0.3, W * 0.8, d, d, d, d);
	} else {
		b.box(DARK, NONE, 0, floor - 0.1, 0, L, 0.3, W * 0.95, d, d, d, d);
		b.box(PAINT, BODY, 0, (floor + 0.05 + H - 0.5) / 2, 0, L - 0.4, H - 0.5 - floor - 0.05, W * 0.96, "wagon_side", "wagon_end", "wagon_end", "wagon_top");
	}
	if (v.electric) {
		// The pantograph reaches up to the contact wire (view/overhead.cpp has its height).
		const double wire = tram ? 5.0 : H < 3.5 ? 4.8 : 5.5, x = (tram ? -0.15 : -0.3) * L, y0 = H + 0.2, knee = y0 + (wire - y0) * 0.48;
		b.box(DARK, NONE, x, H + 0.12, 0, 1.5, 0.12, 0.9);
		for (int s : { -1, 1 }) b.bar(DARK, NONE, x + 0.55, y0, x - 0.75, knee, s * 0.12, 0.07, 0.07), b.bar(DARK, NONE, x - 0.75, knee, x + 0.35, wire - 0.08, s * 0.3, 0.05, 0.05);
		for (double f : { 0.2, 0.5 }) b.box(DARK, NONE, x + f, wire - 0.05, 0, 0.06, 0.05, 1.7);
	}
	const double ly = tram ? 0.8 : 1.3;
	if (!tram) for (int s : { -1, 1 }) {
		if (lead) b.box(HEAD, NONE, L / 2 + 0.012, ly, s * (W / 2 - 0.3), 0.03, 0.14, 0.3);
		if (last) b.box(TAIL, NONE, -L / 2 - 0.012, ly, s * (W / 2 - 0.3), 0.03, 0.14, 0.3);
	}
	const double bog = tram ? L / 2 - 2 : L / 2 - 3, ax = tram ? 0.9 : 1.25;
	for (double c : { -bog, bog }) {
		b.box(DARK, NONE, c, r + 0.05, 0, 2 * ax + 2 * r, 0.5, 1.9, d, d, d, d);
		for (double x : { c - ax, c + ax }) for (int s : { -1, 1 }) { b.box(WHEEL, NONE, x, r, s * 0.78, 2 * r, 2 * r, 0.16); b.out.back().role = VehiclePart::Rolls; }
	}
}

} // namespace

static const VehicleModel MODELS[2][MODEL_COUNT] = { {
#include "models.inc"
}, {
#include "models_deco.inc"
} };
int fleet = 0;
const VehicleModel &model_of(int i) { return MODELS[fleet][i]; }
static const DoorShape DOORS[2][15] = { {
	{ -0.01f, 0.98f, 0.30f, 1.35f, 0.93f, 1.45f, { -0.16f, 0.60f, 0.36f }, 0 }, { 0.02f, 1.04f, 0.30f, 1.37f, 0.93f, 1.5f, { -0.16f, 0.60f, 0.36f }, 0 }, { -0.01f, 0.98f, 0.30f, 1.37f, 0.93f, 1.45f, { -0.16f, 0.60f, 0.36f }, 0 },
	{ -0.01f, 1.00f, 0.52f, 1.56f, 1.12f, 1.35f, { -0.10f, 0.74f, 0.37f }, 0 }, { -0.66f, 0.86f, 0.28f, 1.20f, 0.90f, 1.9f, { -0.16f, 0.60f, 0.36f }, 0 }, { -0.01f, 0.98f, 0.30f, 1.35f, 0.93f, 1.45f, { -0.16f, 0.60f, 0.36f }, 0 },
	{ 0.01f, 1.02f, 0.42f, 1.92f, 3, 0, { 0.62f, 0.98f, 0.42f }, 0 }, { 4.95f, -0.20f, 0.40f, 2.62f, 3, 0, { 4.6f, 0.9f, 0.6f }, 0.6f }, { -0.35f, 0.95f, 1.12f, 2.62f, 3, 0, { 0.05f, 1.45f, 0.62f }, 0 },
	{ 1.10f, -2.90f, 0.42f, 2.60f, 3, 0, { 1.1f, 0.9f, 0.0f }, 0.65f }, { 0.01f, 1.02f, 0.42f, 1.92f, 3, 0, { 0.62f, 0.98f, 0.42f }, 0 }, { 0, 0.92f, 0.34f, 1.36f, 0.95f, 1.3f, { -0.16f, 0.60f, 0.36f }, 0 },
	{ 0, 0.92f, 0.34f, 1.36f, 0.95f, 1.3f, { -0.16f, 0.60f, 0.36f }, 0 }, { -0.62f, 0.62f, 0.32f, 1.22f, 0.90f, 1.6f, { -0.32f, 0.50f, 0.36f }, 0 }, { -0.60f, 1.00f, 0.34f, 1.35f, 0.93f, 1.4f, { -0.16f, 0.60f, 0.36f }, 0 },
}, {      // Nocturne: saloon, short saloon, taxi, load of a lorry, coupe; police, van, bus, cab, tram; ambulance, tram between two others, motorcycle
	{ -0.16f, 0.54f, 0.60f, 1.40f, 1.04f, 0.6f, { -0.28f, 0.66f, 0.33f }, 0 }, { -0.41f, 0.58f, 0.60f, 1.38f, 1.04f, 0.6f, { -0.24f, 0.66f, 0.33f }, 0 }, { -0.17f, 0.59f, 0.60f, 1.49f, 1.04f, 0.6f, { -0.24f, 0.68f, 0.33f }, 0 },
	{ 0, 0, 0, 0, 3, 0, { 0, 0, 0 }, 0 }, { -1.02f, -0.03f, 0.60f, 1.27f, 1.04f, 0.9f, { -0.84f, 0.58f, 0.32f }, 0 }, { -0.11f, 0.61f, 0.60f, 1.44f, 1.04f, 0.6f, { -0.24f, 0.66f, 0.33f }, 0 },
	{ -0.34f, 0.99f, 0.62f, 1.68f, 1.10f, 0.5f, { 0.14f, 0.74f, 0.36f }, 0 }, { 4.85f, -0.20f, 0.42f, 2.60f, 3, 0, { 4.5f, 0.9f, 0.6f }, 0.6f }, { -0.37f, 0.93f, 1.20f, 2.60f, 3, 0, { 0.05f, 1.45f, 0.62f }, 0 },
	{ 1.10f, -2.90f, 0.42f, 2.60f, 3, 0, { 1.1f, 0.9f, 0.0f }, 0.6f }, { -0.34f, 0.99f, 0.62f, 1.68f, 1.10f, 0.5f, { 0.14f, 0.74f, 0.36f }, 0 }, { 1.10f, -2.90f, 0.42f, 2.60f, 3, 0, { 1.1f, 0.9f, 0.0f }, 0.6f },
	{ 0, 0, 0, 0, 3, 0, { 0, 0, 0 }, 0 }, { 0, 0, 0, 0, 3, 0, { 0, 0, 0 }, 0 }, { 0, 0, 0, 0, 3, 0, { 0, 0, 0 }, 0 },
} };
const DoorShape &door_of(int layer) { return DOORS[fleet][layer]; }
// The same numbers as in shaders/doors.gdshaderinc: LID (bonnet: x from, to, height at both ends), BOOT (as LID, or for
// a tailgate: hinge x, y, where the slope ends, from what height), BUMPER (front x, rear x, up to what height).
static const float LID[2][15][4] = { { { 1.18f, 2.1f, 0.83f, 0.69f }, { 1.24f, 2.1f, 0.83f, 0.69f }, { 1.17f, 2.1f, 0.83f, 0.69f }, { 1.2f, 2.1f, 0.97f, 0.83f }, { 1.08f, 2.05f, 0.78f, 0.61f }, { 1.18f, 2.1f, 0.83f, 0.69f },
	{ 2.05f, 2.5f, 0.95f, 0.84f }, { 99, 99, 0, 0 }, { 99, 99, 0, 0 }, { 99, 99, 0, 0 }, { 2.05f, 2.5f, 0.95f, 0.84f }, { 1.07f, 2.23f, 0.885f, 0.83f }, { 1.07f, 2.23f, 0.885f, 0.83f }, { 0.75f, 2.23f, 0.83f, 0.78f }, { 1.14f, 2.23f, 0.865f, 0.8f } }, {
	{ 0.70f, 1.98f, 0.92f, 0.92f }, { 0.74f, 1.98f, 0.92f, 0.92f }, { 0.74f, 1.98f, 0.92f, 0.92f }, { 99, 99, 0, 0 }, { 0.14f, 2.0f, 0.92f, 0.92f }, { 0.76f, 1.98f, 0.92f, 0.92f }, { 1.14f, 2.3f, 0.97f, 0.97f }, { 99, 99, 0, 0 }, { 99, 99, 0, 0 }, { 99, 99, 0, 0 }, { 1.14f, 2.3f, 0.97f, 0.97f }, { 99, 99, 0, 0 }, { 99, 99, 0, 0 }, { 99, 99, 0, 0 }, { 99, 99, 0, 0 } } };
static const float BOOT[2][15][4] = { { { -2.2f, -1.63f, 0.86f, 0.91f }, { -1.72f, 1.36f, 1.0f, 0.62f }, { -1.98f, 1.36f, 1.05f, 0.62f }, { -1.96f, 1.54f, 1.17f, 0.7f }, { -2.2f, -1.9f, 0.86f, 0.87f }, { -2.2f, -1.63f, 0.86f, 0.91f },
	{ -2.5f, 2.0f, 1.9f, 0.5f }, { 99, 99, 0, 0 }, { 99, 99, 0, 0 }, { 99, 99, 0, 0 }, { -2.5f, 2.0f, 1.9f, 0.5f }, { -2.2f, -1.38f, 0.88f, 0.91f }, { -2.1f, 1.38f, 1.02f, 0.62f }, { -2.2f, -1.68f, 0.825f, 0.875f }, { -1.62f, 1.36f, 0.99f, 0.62f } }, {
	{ -2.3f, -1.68f, 0.92f, 0.94f }, { -2.3f, -1.66f, 0.92f, 0.94f }, { -2.3f, -1.80f, 0.92f, 0.94f }, { 99, 99, 0, 0 }, { -2.3f, -1.70f, 0.92f, 0.94f }, { -2.3f, -1.66f, 0.92f, 0.94f }, { -2.42f, 1.88f, 1.5f, 0.6f }, { 99, 99, 0, 0 }, { 99, 99, 0, 0 }, { 99, 99, 0, 0 }, { -2.42f, 1.88f, 1.5f, 0.6f }, { 99, 99, 0, 0 }, { 99, 99, 0, 0 }, { 99, 99, 0, 0 }, { 99, 99, 0, 0 } } };
bool panel_of(int l, int i, Panel &p) {
	if (i < 0 || i > 5 || l < 0 || l > 14 || l == 7 || l == 9 || (fleet && (l == 3 || l > 10))) return false;
	const bool van = l == 6 || l == 10;
	p.gate = van || (!fleet && (l == 1 || l == 2 || l == 3 || l == 12 || l == 14));
	auto set = [&](float x, float y, float z, float hx, float hy, float hz) { const float m[3] = { x, y, z }, h[3] = { hx, hy, hz }; for (int k = 0; k < 3; k++) { p.mid[k] = m[k]; p.hinge[k] = h[k]; } return true; };
	if (i == 1 || i == 2) {
		const DoorShape &D = door_of(l);
		const float z = (i == 2 ? 1.f : -1.f) * (l == 8 ? 1.25f : van ? 1.f : 0.9f) * (fleet && l != 8 ? 0.82f : 0.95f);
		return set((D.x0 + D.x1) / 2, (D.y0 + D.y1) / 2, z, D.x1, D.y0, z);
	}
	if (l == 8) return false;
	if (i == 0) return set((LID[fleet][l][0] + LID[fleet][l][1]) / 2, (LID[fleet][l][2] + LID[fleet][l][3]) / 2 + 0.06f, 0, LID[fleet][l][0], LID[fleet][l][2] + 0.08f, 0);
	if (i == 3) {
		const float *b = BOOT[fleet][l], back = van ? -2.6f : -2.2f;
		return p.gate ? set((b[0] + back) / 2, (b[1] + b[3]) / 2, 0, b[0], b[1], 0) : set((b[0] + b[1]) / 2, b[2] + 0.06f, 0, b[1], b[3] + 0.05f, 0);
	}
	return set((i == 4 ? 1.f : -1.f) * (van ? 2.5f : 2.15f), l == 3 ? 0.52f : 0.42f, 0, (i == 4 ? 1.f : -1.f) * (van ? 2.5f : 2.15f), 0.45f, 0.75f);
}
int car_model(const Body &v) {
	if (v.police) return fleet ? int(D_POLICE) : 0;
	if (fleet && v.service == 1) return D_TAXI;
	static const int KINDS[] = { 0, 1, 9, 2, 3, 12, 0, 4, 10, 1, 11, 2, 9, 3, 12, 1, 9, 11, 0, 10 };       // saloon, hatchback, estate, SUV, coupe; from 9 on the old ones
	uint32_t h = uint32_t(v.id) * 2654435761u;
	h = (h ^ (h >> 15)) * 2246822519u;
	h = (h ^ (h >> 13)) % 20;
	return fleet ? (h < 10 ? 0 : h < 15 ? 1 : 4) : KINDS[h];
}

void vehicle_shape(const Body &v, std::vector<VehiclePart> &out) {
	Builder b{ out };
	if (v.rail) return rail(v, b);
	if (v.type == VType::Tank) return tank(v, b);
	if (two_wheeled(v.type)) return two_wheeler(v, b);
	const double L = v.L, W = v.W, H = v.H;
	const VType t = v.type;
	const std::string d = "plain_dark", bu = "bumper";
	double front = 0, back = 0, more = 1.1, r = 0.5, track = W / 2 - 0.14, wide = 0.22;
	auto model = [&](int i, double x, double len) {
		const VehicleModel &M = model_of(i);
		const double k = len / M.L;
		b.box(VehiclePart::Model, BODY, x, 0, 0, k, 1, W / M.W);
		out.back().model = i;
		front = x + M.front * k; back = x + M.back * k; r = M.wheel;
	};
	if (t == VType::Car) model(car_model(v), 0, L);
	else if (t == VType::Van) model(5, 0, L);
	else if (t == VType::Bus) { model(6, 0, L); wide = 0.3; track = W / 2 - 0.2; }
	else {
		model(7, L / 2 - 1.15, 2.3);
		wide = 0.3; track = W / 2 - 0.2; back = -L / 2 + 1.5;
		if (fleet) {
			// One long round body behind the cab, its wings over both axles.
			const double k = (L - 2.5) / model_of(D_LOAD).L;
			b.box(VehiclePart::Model, CARGO, -L / 2 + 3 * k, 0, 0, k, 1, W / 2.5); out.back().model = D_LOAD;
			back = -L / 2 + 1.5 * k; more = 1.1 * k;
		} else {
		b.box(PAINT, CARGO, -1.25, (0.98 + H) / 2, 0, L - 2.6, H - 0.98, W, "cargo_side", "cargo_back", "cargo_back", "cargo_roof");
		b.box(DARK, NONE, -0.4, 0.8, 0, L - 1.2, 0.26, W * 0.42, d, d, d, d);                                  // frame
		b.box(DARK, NONE, -L / 2 + 0.05, 0.62, 0, 0.12, 0.14, W * 0.94, d, bu, bu, d);
		for (int s : { -1, 1 }) {
			b.box(DARK, NONE, -L / 2 + 1.5 + 0.55, 0.98, s * (W / 2 - 0.22), 2.3, 0.05, 0.42, d, d, d, d);        // mudguards
			b.box(DARK, NONE, 0.1, 0.62, s * (W / 2 - 0.12), L - 6.1, 0.36, 0.05, d, d, d, d);                    // side guards
			b.box(TAIL, NONE, -L / 2 - 0.02, 0.66, s * (W / 2 - 0.3), 0.03, 0.1, 0.34);
		}
		}
	}
	// Police: a light bar on the roof (the livery is in the texture).
	if (fleet) {          // one red lamp, a lit sign
		auto lamp = [&](double x, double y, double k) { b.box(HEAD, VehiclePart::SirenL, x, y, 0, 0.17 * k, 0.24 * k, 0.17 * k); };
		if (v.police) lamp(-0.13 * L / 4.6, 1.66, 1); else if (v.ambulance) lamp(0.1, 1.86, 1.1); else if (v.service == 2) lamp(L / 2 - 1.55, 3.06, 1.3);
		if (v.service == 1) b.box(HEAD, VehiclePart::Sign, -0.22 * L / 4.6, 1.69, 0, 0.13, 0.17, 0.62);
	} else if (v.police) {
		b.box(HEAD, VehiclePart::SirenL, -0.08 * L, H + 0.07, -0.3, 0.32, 0.14, 0.56);
		b.box(HEAD, VehiclePart::SirenR, -0.08 * L, H + 0.07, 0.3, 0.32, 0.14, 0.56);
	}
	if (v.ambulance && !fleet) for (double x : { 0.24 * L, -0.42 * L }) {
		b.box(HEAD, VehiclePart::SirenL, x, H + 0.05, -0.42, 0.26, 0.17, 0.6);
		b.box(HEAD, VehiclePart::SirenR, x, H + 0.05, 0.42, 0.26, 0.17, 0.6);
	}
	if (v.service == 1 && !fleet) b.box(HEAD, VehiclePart::Sign, -0.04 * L, H + 0.14, 0, 0.24, 0.24, 0.62);
	if (v.service == 2) {
		// A ladder over the cargo box, lamps on the cab.
		if (!fleet) for (int s : { -1, 1 }) b.box(HEAD, s < 0 ? VehiclePart::SirenL : VehiclePart::SirenR, L / 2 - 1.3, 2.75, s * 0.5, 0.3, 0.2, 0.7);
		for (int s : { -1, 1 }) b.box(DARK, NONE, -0.6, H + 0.2, s * 0.38, L - 1.6, 0.12, 0.08, bu, bu, bu, bu);
		for (int i = 0; i < 9; i++) b.box(DARK, NONE, -L / 2 + 0.6 + i * (L - 2.0) / 9, H + 0.2, 0, 0.07, 0.07, 0.76, bu, bu, bu, bu);
	}
	const auto rim = fleet || (t == VType::Car && (v.police || car_model(v) < 9)) ? VehiclePart::Alloy : WHEEL;
	for (int s : { -1, 1 }) {
		b.box(rim, NONE, front, r, s * track, 2 * r, 2 * r, wide); out.back().role = VehiclePart::Steers;
		b.box(rim, NONE, back, r, s * track, 2 * r, 2 * r, wide * (t == VType::Bus || t == VType::Truck ? 1.5 : 1)); out.back().role = VehiclePart::Rolls;
		if (t == VType::Truck) { b.box(rim, NONE, back + more, r, s * track, 2 * r, 2 * r, wide * 1.5); out.back().role = VehiclePart::Rolls; }
	}
}

} // namespace osmcore
