// The smaller things of a street that OpenStreetMap knows and the web edition leaves out (option
// street_objects): post boxes, machines, cabinets, containers, signposts, clocks ... Each is one
// feature "furniture:<kind>", so that a vehicle can take it along (src/world/loose.cpp).
#include "kit.h"

namespace osmcore::gen {
namespace {

// Pictures of tools/make-street.mjs: material, then left, top, right, bottom in pixels of its 512.
struct Pic { const char *mat; float x0, y0, x1, y1; };
const Pic POST = { "street_a", 0, 0, 256, 256 }, CABINET[] = { { "street_a", 256, 0, 512, 256 }, { "street_a", 0, 256, 256, 512 } }, SOS = { "street_a", 256, 256, 512, 512 },
	LOCKERS = { "street_b", 0, 0, 512, 256 }, GLASS = { "street_b", 0, 256, 256, 512 }, CLOTHES = { "street_b", 256, 256, 512, 512 },
	CITY = { "street_c", 0, 0, 256, 256 }, NOTES = { "street_c", 256, 0, 512, 256 }, PAPER = { "street_c", 256, 256, 512, 512 },
	TICKETS = { "street_lit_a", 0, 0, 256, 512 }, METER = { "street_lit_a", 256, 0, 512, 512 }, SMOKES = { "street_lit_b", 0, 0, 256, 512 }, DRINKS = { "street_lit_b", 256, 0, 512, 512 },
	SNACKS = { "street_lit_c", 0, 0, 256, 512 }, CASH = { "street_lit_c", 256, 0, 512, 256 }, CHARGE = { "street_lit_c", 256, 256, 512, 512 },
	CLOCK = { "street_lit_d", 0, 0, 256, 256 }, PHONE = { "street_lit_d", 0, 256, 256, 512 }, COFFEE = { "street_lit_d", 256, 0, 512, 512 };

struct Maker {
	MeshSet &ms;
	int f;
	double x, y, h;                // where it stands
	V2 u, n;                       // along its front, and where that looks
	Pt spot(double a, double b) const { return pt(x + u.x * a + n.x * b, y + u.y * a + n.y * b); }
	void box(const char *mat, double a, double b, double len, double wid, double z0, double z1) { const Pt q = spot(a, b); ms.get("furniture", mat).box(corners(q.x, q.y, u, len, wid), h + z0, h + z1, f); }
	// A picture that looks along d (front: n), its middle at a, b.
	void face(const Pic &p, double a, double b, V2 d, double W, double z0, double z1) {
		MeshBuf &buf = ms.get("furniture", p.mat);
		const Pt q = spot(a, b);
		const double rx = -d.y * W / 2, ry = d.x * W / 2, l = (p.x0 + 1) / 512, r = (p.x1 - 1) / 512, lo = 1 - (p.y1 - 1) / 512, hi = 1 - (p.y0 + 1) / 512;
		const int i = buf.v(q.x - rx, q.y - ry, h + z0, l, lo);
		buf.v(q.x + rx, q.y + ry, h + z0, r, lo); buf.v(q.x + rx, q.y + ry, h + z1, r, hi); buf.v(q.x - rx, q.y - ry, h + z1, l, hi);
		buf.t(i, i + 1, i + 2, f); buf.t(i, i + 2, i + 3, f);
	}
	void front(const Pic &p, double a, double b, double W, double z0, double z1) { face(p, a, b, n, W, z0, z1); }
	void cyl(const char *mat, double a, double b, double r, double z0, double z1, int sides = 8, double r1 = -1) {
		if (r1 < 0) r1 = r;
		MeshBuf &buf = ms.get("furniture", mat);
		const Pt c = spot(a, b);
		Pts low, top;
		for (int k = 0; k < sides; k++) { const double t = double(k) / sides * PI * 2, s = fd::sin(t), q = fd::cos(t); low.push_back(pt(c.x + q * r, c.y + s * r, h + z0)); top.push_back(pt(c.x + q * r1, c.y + s * r1, h + z1)); }
		for (int k = 0; k < sides; k++) { const int j = (k + 1) % sides; buf.face({ low[k], low[j], top[j], top[k] }, pt((low[k].x + low[j].x) / 2 - c.x, (low[k].y + low[j].y) / 2 - c.y, 0), f); }
		buf.face(top, pt(0, 0, 1), f);
	}
	// A cabinet with a picture on its front and a slightly wider lid.
	double cabinet(const char *body, const Pic &p, double a, double W, double D, double z0, double z1, double lid = 0.04) {
		box(body, a, 0, W, D, z0, z1);
		if (lid > 0) box(body, a, 0, W + 0.05, D + 0.05, z1, z1 + lid);
		front(p, a, D / 2 + 0.006, W - 0.02, jmax(z0, 0.02), z1 - 0.01);
		return jhypot(W, D) / 2;
	}
};
bool yes(const Tags &t, const char *k) { return t[k] == "yes"; }

} // namespace

// Only what stands in the open: many of these are in stations and shops.
const char *street_object_kind(const Tags &t) {
	const Str am = t["amenity"], in = t["information"], ve = t["vending"], mm = t["man_made"], ad = t["advertising"];
	const char *kind =
		am == "post_box" ? "post_box" : am == "parcel_locker" || ve == "parcel_pickup" || ve.starts("parcel_") ? "parcel_locker" :
		am == "vending_machine" ? (ve.starts("parking_tickets") ? "parking_meter" : ve.starts("public_transport") || ve == "tickets" ? "ticket_machine" : ve.starts("cigarettes") ? "cigarette_machine" :
			ve.in({ "excrement_bags", "condoms", "stamps", "chewing_gums", "toys", "feminine_hygiene", "admission_tickets" }) ? "dispenser" : "vending_machine") :
		am == "recycling" && t["recycling_type"] == "container" ? "recycling" : am == "grit_bin" ? "grit_bin" : am == "charging_station" ? "charging_station" : am == "clock" ? "clock" : am == "atm" ? "atm" :
		am == "drinking_water" || is_tap(t) ? "drinking_water" : am == "telephone" ? "telephone" : am == "bicycle_repair_station" ? "repair_station" : am == "ticket_validator" ? "ticket_validator" :
		t["emergency"] == "phone" ? "sos_phone" : mm == "street_cabinet" ? "street_cabinet" : mm == "flagpole" ? "flagpole" : ad == "poster_box" ? "city_light" : ad == "billboard" ? "billboard" :
		in == "guidepost" ? "guidepost" : in == "map" || in == "board" ? "info_board" : t["barrier"] == "block" ? "block" : nullptr;
	if (!kind) return nullptr;
	const auto level = [&](const char *k) { const Str v = t[k]; return v && v != "0" && v != "1"; };
	if (level("layer") || t["layer"] == "1" || level("level") || (t["level"] == "1") || (t["indoor"] && t["indoor"] != "no") || t["location"] == "indoor" || t["tunnel"] == "yes") return nullptr;
	const Str on = t["support"];
	if (on.in({ "wall", "wall_mounted", "roof", "ceiling", "building" })) return nullptr;
	return kind;
}

// Builds one; returns its radius for walking around it (0: `row` instead).
double street_object(Gen &g, std::string_view kind, double x, double y, double h, V2 u, V2 n, const Tags &t, int f, double id, Barrier &row) {
	Maker m{ g.ms, f, x, y, h, u, n };
	const int dice = int(std::floor(hash2(id, 77) * 1000));
	const Str cc = g.o.country, ve = t["vending"];
	const auto wide = [&](double L, double W, double H) { const Pt a = m.spot(-L / 2, 0), b = m.spot(L / 2, 0); row = { { float(a.x), float(a.y), float(b.x), float(b.y) }, W, H }; return 0.0; };
	if (kind == "post_box" && cc.in({ "gb", "ie" })) {       // a pillar
		const Kit k{ g.ms, "furniture", f };
		const char *red = cc == "ie" ? "paint_green" : "paint_red";
		k.tube("paint_black", x, y, 0.29, 0.29, h - 0.05, h + 0.14, false, 12); k.tube(red, x, y, 0.26, 0.26, h + 0.14, h + 1.4, false, 12);
		k.lathe(red, x, y, { { 0.26, h + 1.4 }, { 0.32, h + 1.44 }, { 0.32, h + 1.5 }, { 0.2, h + 1.6 }, { 0.03, h + 1.63 } }, 12);
		m.box("paint_black", 0, 0.25, 0.3, 0.04, 1.2, 1.25); m.box("sign", 0, 0.25, 0.16, 0.04, 0.9, 1.08);
		return 0.35;
	}
	if (kind == "post_box") {
		// Yellow in most of the continent, blue in America, red elsewhere.
		const bool yellow = t["colour"] ? t["colour"] == "yellow" : cc.in({ "", "de", "at", "ch", "li", "lu", "fr", "mc", "es", "se", "gr", "tr", "si", "hr", "sk", "cy" });
		const char *body = yellow ? "post_box" : t["colour"] == "blue" || cc == "us" ? "wheelie_blue" : "hydrant";
		m.box("pole_metal", 0, 0, 0.3, 0.2, -0.05, 0.62);
		m.box("pole_metal", 0, 0, 0.42, 0.32, -0.03, 0.03);
		m.box(body, 0, 0, 0.66, 0.44, 0.58, 1.34);
		m.box(body, 0, -0.01, 0.62, 0.36, 1.34, 1.4);          // a rounded top
		m.box(body, 0, -0.02, 0.54, 0.24, 1.4, 1.43);
		if (yellow) { m.front(POST, 0, 0.226, 0.64, 0.6, 1.32); m.face(POST, 0, -0.226, { -n.x, -n.y }, 0.64, 0.6, 1.32); }
		else { m.box("pole_metal", 0, 0.2, 0.44, 0.06, 1.16, 1.21); m.box("sign", 0, 0.2, 0.3, 0.05, 0.75, 1.0); }
		return 0.4;
	}
	if (kind == "parcel_locker") { m.box("curb", 0, 0, 3.7, 0.8, -0.05, 0.06); m.cabinet("post_box", LOCKERS, 0, 3.6, 0.62, 0.05, 2.05, 0); m.box("sign", 0, 0.18, 3.8, 1.1, 2.12, 2.2); for (int s : { -1, 1 }) m.box("pole_metal", s * 1.7, 0.1, 0.08, 0.08, 2.0, 2.14); return wide(3.0, 0.7, 2.2); }
	if (kind == "ticket_machine") return m.cabinet("sign", TICKETS, 0, 0.86, 0.6, -0.05, 1.95);
	if (kind == "parking_meter") {
		const double r = m.cabinet("pole_metal", METER, 0, 0.44, 0.32, -0.05, 1.62);
		m.cyl("pole_metal", 0, 0, 0.03, 1.62, 1.95, 6); m.box("shelter_frame", 0, 0, 0.5, 0.36, 1.95, 1.98);      // its solar panel
		return r;
	}
	if (kind == "cigarette_machine") { for (int s : { -1, 1 }) m.box("pole_metal", s * 0.28, 0, 0.07, 0.07, -0.05, 0.62); m.cabinet("cabinet", SMOKES, 0, 0.78, 0.32, 0.6, 1.8); return 0.42; }
	if (kind == "vending_machine") {
		const bool drink = ve.starts("drinks") || ve.starts("water") || ve == "milk", coffee = ve.starts("coffee"), snack = ve.starts("food") || ve.starts("sweets") || ve.starts("snack") || ve == "ice_cream" || ve == "bread";
		const int k = drink ? 0 : snack ? 1 : coffee ? 2 : dice % 3, both = ve.contains(";");
		const auto one = [&](int q, double a) { return m.cabinet(q == 0 ? "wheelie_blue" : q == 1 ? "trash_bag" : "wheelie_brown", q == 0 ? DRINKS : q == 1 ? SNACKS : COFFEE, a, 0.96, 0.82, -0.05, 1.9); };
		if (!both) return one(k, 0);
		one(k, -0.5); one((k + 1) % 3, 0.5);
		return wide(1.2, 0.85, 1.9);
	}
	if (kind == "dispenser") {                 // bags for dogs, and what one does not ask for aloud
		const bool dog = ve == "excrement_bags";
		m.cyl("pole_metal", 0, 0, 0.035, -0.05, 1.5, 6);
		m.box(dog ? "wheelie_green" : "sign", 0, 0.06, 0.32, 0.16, 1.0, 1.5); m.box("pole_metal", 0, 0.145, 0.2, 0.02, 1.08, 1.13); m.box("sign", 0, 0.145, 0.2, 0.012, 1.24, 1.42);
		if (dog) m.cyl("bin", 0, 0.06, 0.17, 0.35, 0.85, 8);
		return 0.18;
	}
	if (kind == "recycling") {
		const bool below = t["location"] == "underground";
		std::vector<int> list;                 // 0..2 glass by colour, 3 paper, 4 clothes
		if (yes(t, "recycling:glass_bottles") || yes(t, "recycling:glass")) list = { 0, 1, 2 };
		if (yes(t, "recycling:paper") || yes(t, "recycling:cardboard")) list.push_back(3);
		if (yes(t, "recycling:clothes") || yes(t, "recycling:shoes")) list.push_back(4);
		if (list.empty()) list = { 0, 3 };
		if (yes(t, "one")) list = { list[size_t(dice) % list.size()] };
		const char *const BODY[] = { "dumpster_green", "dumpster_green", "dumpster_green", "dumpster_blue", "sign" }, *const LID[] = { "sign", "wheelie_brown", "wheelie_green", "wheelie_blue", "wheelie_blue" };
		const double W = below ? 0.8 : 1.45, D = below ? 0.8 : 1.3, H = below ? 1.15 : 1.55, step = W + 0.18;
		for (size_t i = 0; i < list.size(); i++) {
			const int q = list[i];
			const double a = (double(i) - (double(list.size()) - 1) / 2) * step;
			if (below) m.box("cabinet", a, 0.05, W + 0.12, 1.5, -0.05, 0.04);
			m.box(BODY[q], a, 0, W, D, 0.02, H);
			m.box(LID[q], a, 0, W * 0.94, D * 0.8, H, H + 0.1);
			m.box(LID[q], a, 0, W * 0.8, D * 0.45, H + 0.1, H + 0.16);
			const Pic &p = q < 3 ? GLASS : q == 3 ? PAPER : CLOTHES;
			m.front(p, a, D / 2 + 0.006, W - 0.04, 0.05, H - 0.02); m.face(p, a, -D / 2 - 0.006, { -n.x, -n.y }, W - 0.04, 0.05, H - 0.02);
		}
		return wide(jmax(0.1, step * double(list.size()) - D), D, H);
	}
	if (kind == "grit_bin") {
		const char *body = t["colour"] == "brown" ? "wheelie_brown" : t["colour"] == "green" ? "wheelie_green" : dice % 3 ? "post_box" : "cabinet";
		m.box(body, 0, 0, 1.05, 0.66, -0.03, 0.62); m.box(body, 0, 0, 1.14, 0.76, 0.62, 0.68); m.box(body, 0, -0.06, 1.08, 0.56, 0.68, 0.76); m.box(body, 0, -0.14, 1.0, 0.34, 0.76, 0.82);
		m.box("pole_metal", 0, 0.38, 0.2, 0.03, 0.56, 0.64);
		return 0.6;
	}
	if (kind == "charging_station") {
		m.box("curb", 0, 0, 0.7, 0.5, -0.05, 0.05); m.box("sign", 0, 0, 0.5, 0.3, 0.05, 1.7); m.box("dumpster_green", 0, 0, 0.52, 0.32, 1.7, 1.76);
		for (int s : { -1, 1 }) { m.face(CHARGE, 0, s * 0.156, { n.x * s, n.y * s }, 0.48, 1.12, 1.62); m.box("trash_bag", s * 0.3, 0, 0.08, 0.1, 0.55, 1.05); }       // cables on their hooks
		return 0.35;
	}
	if (kind == "guidepost") {
		const int k = 2 + dice % 3;
		m.cyl("pole_metal", 0, 0, 0.045, -0.05, 2.9, 6); m.cyl("pole_metal", 0, 0, 0.07, 2.9, 2.95, 6);
		for (int i = 0; i < k; i++) {
			const double a = hash2(id, i + 3) * PI * 2, z = 2.62 - i * 0.24;
			const V2 d{ fd::cos(a), fd::sin(a) }, q{ -d.y, d.x };
			const Pt c = pt(x + d.x * 0.52, y + d.y * 0.52);
			g.ms.get("furniture", "pole_metal").box(corners(c.x, c.y, d, 0.92, 0.03), h + z, h + z + 0.2, f);
			const float v = float(((dice >> 2) + i) % 4 * 64);
			// The arrow points away from the post; the far side has the name only.
			const Pic p{ "street_c", 0, 256 + v, 256, 320 + v }, back{ "street_c", 18, 256 + v, 204, 320 + v };
			Maker w{ g.ms, f, c.x, c.y, h, d, { -q.x, -q.y } };
			w.face(p, 0, 0.018, { -q.x, -q.y }, 0.9, z + 0.005, z + 0.195);
			w.face(back, 0, -0.018, q, 0.9, z + 0.005, z + 0.195);
		}
		return 0.12;
	}
	if (kind == "info_board") {
		for (int s : { -1, 1 }) m.box("pole_metal", s * 0.72, 0, 0.09, 0.09, -0.05, 2.2);
		m.box("shelter_frame", 0, 0, 1.36, 0.08, 0.75, 2.12); m.box("shelter_frame", 0, 0, 1.7, 0.42, 2.2, 2.26);
		const Pic &p = t["information"] == "map" || dice % 2 ? CITY : NOTES;
		m.front(p, 0, 0.046, 1.26, 0.8, 2.07); m.face(&p == &CITY ? NOTES : CITY, 0, -0.046, { -n.x, -n.y }, 1.26, 0.8, 2.07);
		return wide(1.4, 0.16, 2.2);
	}
	if (kind == "clock") {
		m.cyl("pole_metal", 0, 0, 0.11, -0.05, 0.5, 8); m.cyl("pole_metal", 0, 0, 0.065, 0.5, 3.6, 8);
		m.box("shelter_frame", 0, 0, 0.8, 0.8, 3.55, 4.35); m.box("shelter_frame", 0, 0, 0.62, 0.62, 4.35, 4.42);
		for (int s : { -1, 1 }) { m.face(CLOCK, 0, s * 0.406, { n.x * s, n.y * s }, 0.76, 3.57, 4.33); m.face(CLOCK, s * 0.406, 0, { u.x * s, u.y * s }, 0.76, 3.57, 4.33); }
		return 0.18;
	}
	if (kind == "atm") { m.box("wheelie_blue", 0, 0, 1.0, 0.8, -0.05, 2.15); m.box("sign", 0, 0.06, 1.06, 0.95, 2.15, 2.3); m.front(CASH, 0, 0.406, 0.96, 0.75, 2.1); return 0.62; }
	if (kind == "drinking_water") {
		m.cyl("curb", 0, 0, 0.26, -0.05, 0.08, 10); m.cyl("ad_column", 0, 0, 0.13, 0.08, 0.8, 8); m.cyl("ad_column", 0, 0, 0.14, 0.8, 0.95, 10, 0.27);
		m.cyl("pole_metal", 0, -0.1, 0.02, 0.95, 1.15, 6); m.box("pole_metal", 0, -0.05, 0.03, 0.13, 1.13, 1.16);
		return 0.3;
	}
	if (kind == "telephone" && cc == "gb") {     // red iron, small panes, a low dome
		for (int s : { -1, 1 }) for (int q : { -1, 1 }) m.box("paint_red", s * 0.41, q * 0.41, 0.1, 0.1, -0.05, 2.1);
		m.box("paint_red", 0, 0, 0.92, 0.92, -0.05, 0.12); m.box("paint_red", 0, 0, 0.94, 0.94, 2.05, 2.34); m.box("paint_red", 0, 0, 0.8, 0.8, 2.34, 2.42); m.box("paint_red", 0, 0, 0.5, 0.5, 2.42, 2.47);
		for (int s : { -1, 1 }) m.box("sign", 0, s * 0.47, 0.66, 0.02, 2.12, 2.26);
		for (int s : { -1, 1 }) m.box("shelter_glass", s * 0.42, 0, 0.02, 0.74, 0.3, 2.05);
		m.box("shelter_glass", 0, -0.42, 0.74, 0.02, 0.3, 2.05);
		for (int s : { -1, 1 }) m.box("paint_red", s * 0.42, 0, 0.04, 0.74, 0.1, 0.3);
		m.box("paint_red", 0, -0.42, 0.74, 0.04, 0.1, 0.3);
		for (int i = 1; i < 6; i++) { const double z = 0.3 + i * 0.29; for (int s : { -1, 1 }) m.box("paint_red", s * 0.42, 0, 0.035, 0.74, z, z + 0.03); m.box("paint_red", 0, -0.42, 0.74, 0.035, z, z + 0.03); }
		for (double a : { -0.2, 0.2 }) { for (int s : { -1, 1 }) m.box("paint_red", s * 0.42, a, 0.035, 0.03, 0.3, 2.05); m.box("paint_red", a, -0.42, 0.03, 0.035, 0.3, 2.05); }
		m.box("cabinet", 0, -0.33, 0.44, 0.16, 0.95, 1.55); m.front(PHONE, 0, -0.24, 0.42, 0.97, 1.53);
		return 0.7;
	}
	if (kind == "telephone") {
		for (int s : { -1, 1 }) { m.box("shelter_glass", s * 0.46, 0, 0.03, 0.86, 0.12, 2.1); for (int q : { -1, 1 }) m.box("shelter_frame", s * 0.46, q * 0.46, 0.07, 0.07, -0.05, 2.15); }
		m.box("shelter_glass", 0, -0.46, 0.86, 0.03, 0.12, 2.1); m.box("shelter_frame", 0, 0, 0.98, 0.98, -0.05, 0.05);
		m.box("phone_pink", 0, 0, 1.04, 1.04, 2.12, 2.36); m.box("cabinet", 0, -0.33, 0.44, 0.2, 0.95, 1.55); m.front(PHONE, 0, -0.226, 0.42, 0.97, 1.53);
		return 0.7;
	}
	if (kind == "sos_phone") { m.box("container_orange", 0, 0, 0.34, 0.26, -0.05, 1.6); m.box("lamp", 0, 0, 0.2, 0.16, 1.6, 1.7); for (int s : { -1, 1 }) m.face(SOS, 0, s * 0.136, { n.x * s, n.y * s }, 0.33, 1.2, 1.56); return 0.25; }
	if (kind == "repair_station") {
		m.box("container_orange", 0, 0, 0.32, 0.16, -0.05, 1.35); m.box("pole_metal", 0, 0, 0.9, 0.06, 1.35, 1.41); m.box("sign", 0, 0.083, 0.24, 0.01, 0.8, 1.25);
		m.cyl("pole_metal", 0.3, 0.14, 0.03, -0.05, 0.75, 6); m.box("trash_bag", 0.3, 0.14, 0.26, 0.04, 0.75, 0.79);         // the pump
		return 0.35;
	}
	if (kind == "ticket_validator") { m.cyl("pole_metal", 0, 0, 0.04, -0.05, 0.9, 6); m.box("container_orange", 0, 0, 0.2, 0.14, 0.9, 1.25); m.box("pole_metal", 0, 0.075, 0.14, 0.01, 1.02, 1.05); return 0.15; }
	if (kind == "flagpole") {
		const char *const FLAG[] = { "awning_red", "awning_green", "awning_blue" };
		m.cyl("sign", 0, 0, 0.07, -0.1, 8, 8, 0.035); m.cyl("lamp", 0, 0, 0.07, 8, 8.1, 6);
		m.box(FLAG[dice % 3], 0.88, 0, 1.6, 0.03, 6.75, 7.8);
		return 0.12;
	}
	if (kind == "block") { m.box("parapet", 0, 0, 1.0, 0.5, -0.05, 0.42); m.box("parapet", 0, 0, 0.94, 0.44, 0.42, 0.46); return 0.55; }
	if (kind == "city_light") {
		for (double s : { -0.45, 0.45 }) m.box("shelter_frame", s, 0, 0.12, 0.2, -0.05, 0.45);
		m.box("shelter_frame", 0, 0, 1.44, 0.26, 0.45, 2.5);
		for (int s : { -1, 1 }) { const Pt q = m.spot(0, s * 0.135); poster(g.ms, "furniture", "ad_poster", q.x, q.y, { n.x * s, n.y * s }, 1.2, h + 0.58, h + 2.38, f, s > 0); }
		return wide(1.1, 0.3, 2.5);
	}
	if (kind == "billboard") {
		for (int s : { -1, 1 }) m.box("pole_metal", s * 1.35, -0.06, 0.12, 0.12, -0.1, 3.0);
		m.box("shelter_frame", 0, 0, 3.84, 0.12, 1.05, 3.05);
		for (int s : { -1, 1 }) { const Pt q = m.spot(0, s * 0.066); poster(g.ms, "furniture", "ad_board", q.x, q.y, { n.x * s, n.y * s }, 3.6, h + 1.15, h + 2.95, f, s > 0); }
		return wide(3.0, 0.3, 3);
	}
	// A street cabinet: a wide one of the telephone people, or a narrower one of the power company.
	const Str what = t["street_cabinet"];
	const bool power = what == "power" || (!what.in({ "telecom", "cable_tv" }) && dice % 2);
	const double W = power ? 0.8 : 1.3, D = power ? 0.34 : 0.42, H = power ? 1.05 : 1.35;
	m.box("curb", 0, 0, W + 0.06, D + 0.06, -0.05, 0.08);
	m.cabinet("cabinet", CABINET[power], 0, W, D, 0.08, H, 0.05);
	return W > 1 ? wide(0.9, 0.44, H) : 0.45;
}

} // namespace osmcore::gen
