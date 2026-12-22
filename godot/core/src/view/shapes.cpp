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
const double CAB_FRONT = 0.27, CAB_BACK = 0.18, CAB_SIDE = 0.06;

// Riders are drawn by AgentView; their hands and feet find grips and pedals by the numbers in
// ragdoll.cpp.
void two_wheeler(const Body &v, Builder &b) {
	const auto HOOP = VehiclePart::Hoop;
	if (v.type == VType::Motorcycle) {
		for (double x : { -0.72, 0.72 }) {
			b.box(HOOP, NONE, x, 0.32, 0, 0.64, 0.64, x < 0 ? 0.62 : 0.5);
			b.box(WHEEL, NONE, x, 0.32, 0, 0.3, 0.3, 0.07);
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
		for (double x : { -0.52, 0.52 }) b.box(HOOP, NONE, x, 0.34, 0, 0.68, 0.68, 0.22);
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
		for (double x : { -0.45, 0.45 }) b.box(WHEEL, NONE, x, 0.11, 0, 0.22, 0.22, 0.055);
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

void tank(const Body &v, Builder &b) {
	const double L = v.L, W = v.W;
	const std::string d = "plain_dark";
	for (int s : { -1, 1 }) {
		b.box(DARK, NONE, 0, 0.5, s * (W / 2 - 0.4), L, 0.95, 0.8, "track_side", "track_end", "track_end", "track_top");
		for (int i = 0; i < 6; i++) b.box(WHEEL, NONE, -L / 2 + 0.9 + i * (L - 1.8) / 5, 0.42, s * (W / 2 + 0.01), 0.62, 0.62, 0.06);
	}
	b.box(PAINT, BODY, 0.1, 1.2, 0, L * 0.94, 0.55, W * 0.98, "hull_side", "hull_front", "hull_back", "hull_top");
	b.box(PAINT, BODY, L / 2 - 0.55, 0.85, 0, 0.9, 0.55, W * 0.6, "hull_side", "hull_front", "hull_front", "hull_front");
	b.turret = true;
	b.box(PAINT, CARGO, -0.5, 1.82, 0, 3.0, 0.72, 2.5, "turret_side", "turret_front", "turret_side", "turret_top");
	b.box(DARK, NONE, -1.3, 2.23, 0.55, 0.7, 0.12, 0.7, d, d, d, "hatch");
	b.box(DARK, NONE, 3.1, 1.86, 0, 4.2, 0.22, 0.22, d, d, d, d);
	b.box(DARK, NONE, 1.15, 1.86, 0, 0.5, 0.42, 0.5, d, d, d, d);
	b.turret = false;
	for (int s : { -1, 1 }) b.box(HEAD, NONE, L / 2 + 0.01, 1.1, s * (W / 2 - 0.5), 0.03, 0.12, 0.22);
}

void rail(const Body &v, Builder &b) {
	const double L = v.L, W = v.W, H = v.H;
	const bool lead = !v.lights_off, last = v.last, tram = v.type == VType::Tram;
	const double r = tram ? 0.34 : 0.46, floor = tram ? 0.38 : 1.05;
	const std::string d = "plain_dark", p = "plain";
	if (tram) {
		b.box(PAINT, BODY, 0, (floor + H - 0.25) / 2, 0, L, H - 0.25 - floor, W, "tram_side", lead ? "tram_front" : "tram_end", last ? "tram_front" : "tram_end", p);
		b.box(PAINT, CARGO, 0, H - 0.12, 0, L * 0.94, 0.24, W * 0.84, p, p, p, "tram_roof");
		b.box(DARK, NONE, 0.1 * L, H + 0.05, 0, L * 0.3, 0.2, W * 0.5, d, d, d, "track_top");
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
	const double ly = tram ? 0.8 : 1.3;
	for (int s : { -1, 1 }) {
		if (lead) b.box(HEAD, NONE, L / 2 + 0.012, ly, s * (W / 2 - 0.3), 0.03, 0.14, 0.3);
		if (last) b.box(TAIL, NONE, -L / 2 - 0.012, ly, s * (W / 2 - 0.3), 0.03, 0.14, 0.3);
	}
	const double bog = tram ? L / 2 - 2 : L / 2 - 3, ax = tram ? 0.9 : 1.25;
	for (double c : { -bog, bog }) {
		b.box(DARK, NONE, c, r + 0.05, 0, 2 * ax + 2 * r, 0.5, 1.9, d, d, d, d);
		for (double x : { c - ax, c + ax }) for (int s : { -1, 1 }) b.box(WHEEL, NONE, x, r, s * 0.78, 2 * r, 2 * r, 0.16);
	}
}

} // namespace

void vehicle_shape(const Body &v, std::vector<VehiclePart> &out) {
	Builder b{ out };
	if (v.rail) return rail(v, b);
	if (v.type == VType::Tank) return tank(v, b);
	if (two_wheeled(v.type)) return two_wheeler(v, b);
	const double L = v.L, W = v.W, H = v.H;
	const VType t = v.type;
	const std::string d = "plain_dark", p = "plain", bu = "bumper";
	if (t == VType::Car) {
		const bool second = ((uint64_t(int64_t(v.id) * 2654435761LL)) & 0xffffffffu) % 2 && !v.police;
		const std::string k = second ? "_b" : "";
		b.box(PAINT, BODY, 0, 0.52, 0, L, 0.5, W, v.police ? "police_side" : "car_side" + k, "car_front" + k, "car_back" + k, "car_top" + k);
		const double cl = 0.56 * L, cx = -0.05 * L, cw = W * 0.9, ch = H - 0.84;
		b.box(VehiclePart::Cabin, NONE, cx, 0.77 + ch / 2, 0, cl, ch, cw, "car_win_side", "car_windshield", "car_rear_window", "car_roof");
		const double rl = cl * (1 - CAB_FRONT - CAB_BACK), rx = cx + cl * (CAB_BACK - CAB_FRONT) / 2, rw = cw * (1 - 2 * CAB_SIDE);
		b.box(PAINT, BODY, rx, H - 0.035, 0, rl, 0.07, rw, p, p, p, v.police ? "police_roof" : "car_roof");
		for (int s : { -1, 1 }) b.box(DARK, NONE, s * (L / 2 - 0.05), 0.42, 0, 0.16, 0.2, W * 1.02, d, bu, bu, d);
		for (int s : { -1, 1 }) b.box(DARK, NONE, cx + cl / 2 - 0.06 * L, 0.92, s * (W / 2 + 0.07), 0.1, 0.09, 0.14);
	} else if (t == VType::Van) {
		b.box(PAINT, BODY, -0.06 * L, (0.3 + H) / 2, 0, 0.88 * L, H - 0.3, W, "van_side", "van_front", "van_back", "van_roof");
		b.box(PAINT, BODY, 0.41 * L, 0.66, 0, 0.18 * L, 0.72, W * 0.98, "van_hood_side", "van_grille", p, "van_hood_top");
		for (int s : { -1, 1 }) b.box(DARK, NONE, s * (L / 2 - 0.05), 0.42, 0, 0.16, 0.22, W * 1.02, d, bu, bu, d);
		for (int s : { -1, 1 }) b.box(DARK, NONE, 0.36 * L, 1.45, s * (W / 2 + 0.08), 0.1, 0.18, 0.16);
	} else if (t == VType::Bus) {
		b.box(PAINT, BODY, 0, (0.32 + H) / 2, 0, L, H - 0.32, W, "bus_side", "bus_front", "bus_back", "bus_roof");
		b.box(PAINT, CARGO, -0.12 * L, H + 0.14, 0, 2.6, 0.28, 1.7, p, p, p, "ac_top");
		for (int s : { -1, 1 }) b.box(DARK, NONE, s * (L / 2 - 0.05), 0.45, 0, 0.16, 0.25, W * 1.01, d, bu, bu, d);
	} else {
		b.box(PAINT, BODY, L / 2 - 1.15, 1.65, 0, 2.3, 2.5, W, "cab_side", "cab_front", d, "cab_roof");
		b.box(PAINT, CARGO, -1.25, (0.95 + H) / 2, 0, L - 2.6, H - 0.95, W, "cargo_side", "cargo_back", "cargo_back", "cargo_roof");
		b.box(DARK, NONE, -0.4, 0.72, 0, L - 1.2, 0.32, W * 0.7, d, d, d, d);
		b.box(DARK, NONE, L / 2 - 0.05, 0.5, 0, 0.16, 0.3, W * 1.02, d, bu, bu, d);
	}
	// Police: a light bar on the roof (the livery is in the texture).
	if (v.police) {
		b.box(HEAD, VehiclePart::SirenL, -0.08 * L, H + 0.07, -0.3, 0.32, 0.14, 0.56);
		b.box(HEAD, VehiclePart::SirenR, -0.08 * L, H + 0.07, 0.3, 0.32, 0.14, 0.56);
	}
	const double ly = t == VType::Car ? 0.68 : 0.9;
	for (int s : { -1, 1 }) {
		b.box(TAIL, NONE, -L / 2 - 0.012, ly, s * (W / 2 - 0.22), 0.03, 0.12, 0.28);
		b.box(HEAD, NONE, L / 2 + 0.012, ly - 0.08, s * (W / 2 - 0.25), 0.03, 0.1, 0.26);
	}
	const double r = t == VType::Car ? 0.31 : t == VType::Van ? 0.35 : 0.5;
	const double ax = t == VType::Car ? L / 2 - 0.8 : t == VType::Van ? L / 2 - 0.9 : L / 2 - 1.5;
	const double bx = t == VType::Bus ? -L / 2 + 2.6 : -(L / 2 - (t == VType::Truck ? 1.6 : 0.85));
	for (double x : { ax, bx }) for (int s : { -1, 1 }) b.box(WHEEL, NONE, x, r, s * (W / 2 - 0.16), 2 * r, 2 * r, 0.24);
}

} // namespace osmcore
