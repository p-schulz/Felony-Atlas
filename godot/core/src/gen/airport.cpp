// Airports (option works): runways, taxiways and aprons as ground covers with their paint and
// lights, stands with airliners and boarding bridges, windsocks, the tower and the radar.
#include "kit.h"

namespace osmcore::gen {
const uint8_t *glyph(char c);                   // markings.cpp

namespace {
enum Light { White, Blue, Green, Red, Warning, Strobe, Beacon, Amber };     // works.gd knows them
constexpr double Z_PAINT = 11;                  // draw order above runway (10), taxiway (9), apron (8)

Pts line_of(const Net &net, const Way &w) {
	Pts p;
	for (int64_t id : w.nodes) if (const Node *n = net.osm->nodes.find(id)) { const V2 v = net.proj.forward(n->lat, n->lon); if (p.empty() || jhypot(p.back().x - v.x, p.back().y - v.y) > 0.3) p.push_back(pt(v.x, v.y)); }
	return p;
}
Pts band(const Pts &line, double W) {
	const Frames fr = frames(line);
	Pts a = offset_pts(line, fr, W / 2), b = offset_pts(line, fr, -W / 2);
	a.insert(a.end(), b.rbegin(), b.rend());
	return a;
}
bool closed(const Way &w) { return w.nodes.size() > 3 && w.nodes.front() == w.nodes.back(); }
bool soft(const Tags &t) { return t["surface"].in({ "grass", "ground", "dirt", "earth", "gravel", "sand", "unpaved" }); }
double width_of(const Tags &t, bool runway) { return std::clamp(parse_length(t["width"]).value_or(runway ? 45. : 21.), 5., 80.); }
bool strip(const Tags &t) { return t["aeroway"].in({ "runway", "taxiway", "taxilane", "stopway" }); }
Pt centre(const Pts &p) { Pt c; for (const Pt &q : p) { c.x += q.x / double(p.size()); c.y += q.y / double(p.size()); } return c; }
} // namespace

// The paved parts, as land covers: they keep trees and litter away.
void airport_covers(const Net &net, std::vector<Cover> &covers) {
	auto add = [&](const char *cls, Pts ring, const OsmRef &ref, Rings holes = {}) {
		if (ring.size() < 3) return;
		Cover c;
		c.cls = cls; c.outer = clip_polygon(ring, net.half); c.osm = ref;
		if (c.outer.size() < 3) return;
		for (const Pts &h : holes) if (Pts q = clip_polygon(h, net.half); q.size() >= 3) c.holes.push_back(std::move(q));
		c.area = std::fabs(polygon_area(c.outer));
		covers.push_back(std::move(c));
	};
	for (const Way &w : net.osm->ways) {
		const Str a = w.tags["aeroway"];
		if (a == "aerodrome" && closed(w)) { add("airfield", line_of(net, w), { 'w', w.id, &w.tags }); continue; }
		if (!a || soft(w.tags) || is_tunnel(w.tags)) continue;
		const bool area = closed(w) && (w.tags["area"] == "yes" || a == "apron" || a == "helipad");
		Pts p = line_of(net, w);
		if (closed(w) && !p.empty() && area && p.size() > 3 && jhypot(p[0].x - p.back().x, p[0].y - p.back().y) < 0.4) p.pop_back();
		const OsmRef ref{ 'w', w.id, &w.tags };
		if (area) { if (a.in({ "apron", "helipad", "runway", "taxiway", "taxilane" })) add(a == "runway" ? "runway" : a == "apron" || a == "helipad" ? "apron" : "taxiway", p, ref); }
		else if (strip(w.tags) && p.size() > 1) {
			if (a != "runway") { add("taxiway", band(p, width_of(w.tags, false)), ref); continue; }
			// With shoulders, and a bit more at both ends.
			const V2 u = norm(p[1].x - p[0].x, p[1].y - p[0].y), v = norm(p.back().x - p[p.size() - 2].x, p.back().y - p[p.size() - 2].y);
			p[0].x -= u.x * 6; p[0].y -= u.y * 6; p.back().x += v.x * 6; p.back().y += v.y * 6;
			add("runway", band(p, width_of(w.tags, true) + 7), ref);
		}
	}
	for (const Relation &r : net.osm->relations) {
		if (!r.tags["aeroway"].in({ "apron", "aerodrome" }) || r.tags["type"] != "multipolygon") continue;
		std::vector<std::vector<int64_t>> outer, inner;
		for (const Member &m : r.members) if (const Way *w = m.way ? net.osm->way(m.ref) : nullptr) (m.role == "inner" ? inner : outer).push_back({ w->nodes.begin(), w->nodes.end() });
		auto points = [&](const std::vector<int64_t> &ids) { Pts p; for (int64_t id : ids) if (const Node *n = net.osm->nodes.find(id)) { const V2 v = net.proj.forward(n->lat, n->lon); p.push_back(pt(v.x, v.y)); } return p; };
		const Rings holes = assemble_rings(inner, points);
		for (Pts &ring : assemble_rings(outer, points)) { Rings mine; for (const Pts &h : holes) if (!h.empty() && point_in_ring(h[0], ring)) mine.push_back(h); add(r.tags["aeroway"] == "apron" ? "apron" : "airfield", std::move(ring), { 'r', r.id, &r.tags }, mine); }
	}
}

// A shaft of concrete, a glass cab that leans outwards, aerials. The beacon turns above it.
void control_tower(Gen &g, Places &pl, double x, double y, double h, double H, double r, int f) {
	const Kit k{ g.ms, "building", f }, p{ g.ms, "pole", f };
	if (r < 1.5) r = std::clamp(H * 0.085, 2.0, 4.5);
	const double R = jmax(r * 1.35, 3.6), z = h + H - 6.2;
	k.tube("concrete", x, y, r, r * 0.9, h - 0.3, z - 1.4, false); k.tube("steel_white", x, y, r * 0.9, R, z - 1.4, z, false); k.tube("steel_white", x, y, R + 0.5, R + 0.5, z, z + 1.1);
	for (int i = 0; i < 4; i++) { const double a = PI / 2 * i, q = r + 0.02; for (double w = 4; w < H - 11; w += 3.4) k.box("glass_dark", x + fd::cos(a) * q * 0.94, y + fd::sin(a) * q * 0.94, { fd::cos(a), fd::sin(a) }, 0.3, 0.9, h + w, h + w + 1.5); }
	k.tube("glass_cab", x, y, R, R + 0.9, z + 1.1, z + 4.2, false, 10);
	for (int i = 0; i < 10; i++) { const double a = PI * 2 * i / 10; p.rod("steel", pt(x + fd::cos(a) * R, y + fd::sin(a) * R, z + 1.1), pt(x + fd::cos(a) * (R + 0.92), y + fd::sin(a) * (R + 0.92), z + 4.2), 0.16); }
	k.tube("steel_white", x, y, R + 1.3, R + 1.3, z + 4.2, z + 4.9, true, 20); k.tube("steel_light", x, y, 1.3, 1.0, z + 4.9, z + 6.2, true, 12);
	for (int i = 0; i < 5; i++) { const double a = 1.1 * i, q = R * 0.75; p.rod("steel", pt(x + fd::cos(a) * q, y + fd::sin(a) * q, z + 4.9), pt(x + fd::cos(a) * q, y + fd::sin(a) * q, z + 7 + (i % 3)), 0.06, 3); }
	g.out.work_lights.insert(g.out.work_lights.end(), { x, y, z + 6.6, double(Beacon) });
	for (int s = 0; s < 4; s++) g.out.work_lights.insert(g.out.work_lights.end(), { x + fd::cos(s * PI / 2) * (R + 1.2), y + fd::sin(s * PI / 2) * (R + 1.2), z + 5.1, double(Warning) });
	g.work_footprints.push_back(Kit::ring(x, y, r + 0.4, 0, 8)); pl.buildings.add(bounds(g.work_footprints.back()), &g.work_footprints.back());
}
// The dish itself turns: works.gd.
void radar(Gen &g, Places &pl, double x, double y, double h, double H, int f) {
	const Kit k{ g.ms, "building", f }, p{ g.ms, "pole", f };
	k.box("concrete", x, y, { 1, 0 }, 7, 5, h - 0.2, h + 3);
	p.lattice("paint_red", "paint_white", x, y, { 1, 0 }, 4.4, 3, h + 3, h + H, 3, 0.2);
	k.box("steel", x, y, { 1, 0 }, 4.6, 4.6, h + H, h + H + 0.25); k.tube("steel_white", x, y, 0.9, 0.6, h + H + 0.2, h + H + 1.6);
	for (double a : { -2.2, 2.2 }) { p.rod("steel", pt(x + a, y - 2.2, h + H + 1.3), pt(x + a, y + 2.2, h + H + 1.3), 0.06, 3); p.rod("steel", pt(x - 2.2, y + a, h + H + 1.3), pt(x + 2.2, y + a, h + H + 1.3), 0.06, 3); }
	g.out.movers.push_back({ "radar", x, y, h + H + 1.6, 0, 3.4 });
	for (double a : { -2.2, 2.2 }) g.out.work_lights.insert(g.out.work_lights.end(), { x + a, y + a, h + H + 1.5, double(Warning) });
	g.work_footprints.push_back(corners(x, y, { 1, 0 }, 7.4, 5.4)); pl.buildings.add(bounds(g.work_footprints.back()), &g.work_footprints.back());
}

namespace {
struct Port {
	Gen &g;
	Places &pl;
	const HeightFn &surface;
	std::vector<const Cover *> paved, aprons;   // everything, and where aircraft stand
	struct Stand { double x, y, yaw, size; };
	std::vector<Stand> planes;

	bool inside(double x, double y, double r = 0) const { return std::fabs(x) < g.net.half - 1 - r && std::fabs(y) < g.net.half - 1 - r; }
	double at(double x, double y) const { return g.ground.sample(x, y); }
	void lamp(double x, double y, double z, Light k) { if (inside(x, y)) g.out.work_lights.insert(g.out.work_lights.end(), { x, y, at(x, y) + z, double(k) }); }
	bool on(const std::vector<const Cover *> &list, double x, double y, const void *but = nullptr) const { for (const Cover *c : list) if (c->osm.tags != but && in_area(*c, x, y)) return true; return false; }
	// Paint that lies on the ground as it is.
	void paint(const char *mat, const Pts &ring, int f, double z = Z_PAINT) { const Pts c = clip_polygon(ring, g.net.half); if (c.size() >= 3) drape(g.ms.get("marking", mat), c, {}, g.ground, g.ground.lift(z), f); }
	void bar(const char *mat, double x, double y, V2 u, double L, double W, int f, double z = Z_PAINT) { if (inside(x, y, -L)) paint(mat, corners(x, y, u, L, W), f, z); }
	void stripe(const char *mat, const Pts &line, double W, int f) { if (line.size() > 1) paint(mat, band(line, W), f); }
	// Large letters, to be read along u; x, y is the middle of their lower edge.
	void word(const std::string &s, double x, double y, V2 u, double high, int f, const char *mat = "marking_white") {
		const double cw = high / 14, ch = high / 7, wide = (6 * double(s.size()) - 1) * cw;
		for (size_t i = 0; i < s.size(); i++) {
			const uint8_t *q = glyph(s[i]);
			if (!q) continue;
			for (int r = 0; r < 7; r++) for (int c = 0; c < 5; c++) {
				if (!((q[r] >> (4 - c)) & 1)) continue;
				int e = c;
				while (e < 4 && ((q[r] >> (3 - e)) & 1)) e++;
				const double a = (6.5 - r) * ch, b = wide / 2 - (double(i) * 6 + (c + e + 1) / 2.0) * cw;
				bar(mat, x + u.x * a - u.y * b, y + u.y * a + u.x * b, u, ch * 1.02, (e - c + 1) * cw, f);
				c = e;
			}
		}
	}

	void runway(const Way &w) {
		const Pts P = line_of(g.net, w);
		if (P.size() < 2) return;
		const Tags &t = w.tags;
		const bool grass = soft(t);
		const int f = g.feat("landcover", "runway", w.id, &t);
		const double W = width_of(t, true), L = jhypot(P.back().x - P[0].x, P.back().y - P[0].y);
		const V2 u = norm(P.back().x - P[0].x, P.back().y - P[0].y), v{ -u.y, u.x };
		if (L < 60) return;
		const bool before = t["runway"] == "displaced_threshold" || t["aeroway"] == "stopway";
		auto on_line = [&](double s, double o) { return pt(P[0].x + u.x * s + v.x * o, P[0].y + u.y * s + v.y * o); };
		// Edge lamps, white; the last 600 m of the other direction would be amber.
		for (double s = 0; s <= L; s += 60) for (double o : { -1., 1. }) { const Pt q = on_line(s, o * (W / 2 + 1.6)); if (!pl.near_way(q.x, q.y, 0)) lamp(q.x, q.y, 0.35, White); }
		if (grass) { for (double s = 0; s <= L; s += 40) for (double o : { -1., 1. }) { const Pt q = on_line(s, o * W / 2); bar("marking_white", q.x, q.y, u, 3, 0.8, f); } return; }
		for (double o : { -1., 1. }) { const Pt a = on_line(0, o * (W / 2 - 0.6)), b = on_line(L, o * (W / 2 - 0.6)); stripe("marking_white", { a, b }, 0.9, f); }
		if (before) {                           // one rolls here, one does not land
			for (double s = 15; s + 12 < L; s += 30) for (double o : { -1., 1. }) { const Pt q = on_line(s, 0); bar("marking_white", q.x + v.x * o * 1.6, q.y + v.y * o * 1.6, norm(u.x - v.x * o * 0.55, u.y - v.y * o * 0.55), 7, 0.9, f); }
			return;
		}
		const double k = std::clamp(W / 45, 0.35, 1.4), margin = jmin(130 * k, L * 0.25);
		for (double s = margin; s + 30 < L - margin; s += 50) { const Pt q = on_line(s + 15, 0); bar("marking_white", q.x, q.y, u, 30, 0.9, f); if (W >= 40) lamp(q.x, q.y, 0.06, White); }
		std::string names[2];
		{
			const double deg = std::fmod(fd::atan2(u.x, u.y) * 180 / PI + 360, 360);
			auto number = [](double d) { int n = int(mround(d / 10)) % 36; if (n <= 0) n += 36; return std::string(n < 10 ? "0" : "") + std::to_string(n); };
			names[0] = number(deg); names[1] = number(deg + 180);
			const std::string ref(t["ref"]);
			if (const size_t c = ref.find('/'); c != ref.npos && c >= 1) {
				std::string a = ref.substr(0, c), b = ref.substr(c + 1);
				double d = std::fabs(parse_float(a) * 10 - deg);
				if (jmin(d, 360 - d) > 90) std::swap(a, b);
				names[0] = a; names[1] = b;
			}
		}
		for (int e = 0; e < 2; e++) {           // both thresholds, as seen by who lands there
			const V2 d = e ? V2{ -u.x, -u.y } : u, l{ -d.y, d.x };
			const Pt o = e ? P.back() : P[0];
			auto q = [&](double s, double b) { return pt(o.x + d.x * s + l.x * b, o.y + d.y * s + l.y * b); };
			if (!inside(o.x, o.y, 5)) continue;
			const int n = std::max(2, int(W / 2 / 3.6));
			for (int i = 0; i < n; i++) for (double b : { -1., 1. }) { const Pt c = q(6 + 15 * k, b * (1.8 + i * 3.6 * (W / 2 - 3) / (n * 3.6))); bar("marking_white", c.x, c.y, d, 30 * k, 1.8 * jmin(1, k + 0.3), f); }
			const Pt num = q(6 + 30 * k + 12 * k, 0);
			std::string digits, side;
			for (char c : names[e]) (c >= '0' && c <= '9' ? digits : side) += c;
			if (!side.empty()) word(side, num.x, num.y, d, 14 * k, f);
			const Pt m = side.empty() ? num : pt(num.x + d.x * 20 * k, num.y + d.y * 20 * k);
			word(digits, m.x, m.y, d, 18 * k, f);
			if (L > 900) for (double b : { -1., 1. }) { const Pt c = q(320, b * W * 0.2); bar("marking_white", c.x, c.y, d, 45, W * 0.13, f); for (int j = 0; j < 3; j++) for (double s : { 170., 470. }) { if (s > L / 2) continue; const Pt z = q(s, b * (W * 0.16 + j * 3.2)); bar("marking_white", z.x, z.y, d, 22, 1.7, f); } }
			// Black rubber where the wheels come down.
			for (int i = 0; i < 26; i++) { const double s = 200 + 330 * hash3(double(w.id), i, e); if (s > L * 0.6) continue; const Pt c = q(s, (hash3(double(w.id), i, e + 5) < 0.5 ? -1 : 1) * (2.6 + 2.2 * hash3(double(w.id), i, e + 9))); bar("marking_rubber", c.x, c.y, d, 30 + 40 * hash3(double(w.id), i, e + 3), 0.55, f, 10.6); }
			for (double b = -W / 2; b <= W / 2 + 0.1; b += W / 10) { const Pt c = q(-2, b), r = q(1.5, b); lamp(c.x, c.y, 0.35, Green); if (int(mround((b + W / 2) / (W / 10))) % 2 == 0) lamp(r.x, r.y, 0.3, Red); }
			// The way in: bars of five lamps on poles, flashes that run to the threshold.
			for (int i = 1; i <= 14; i++) {
				const Pt c = q(-30. * i, 0);
				if (!inside(c.x, c.y, 8)) break;
				if (pl.near_way(c.x, c.y, 5) || pl.in_building(c.x, c.y, 2)) continue;
				const double z = 0.5 + 0.12 * i;
				const Kit p{ g.ms, "pole", f };
				const double h = at(c.x, c.y);
				p.box("paint_orange", c.x, c.y, l, i == 10 ? 26 : 5, 0.12, h + z - 0.1, h + z);
				for (double b : { -2., 2. }) p.box("paint_orange", c.x + l.x * b, c.y + l.y * b, l, 0.1, 0.1, h - 0.1, h + z);
				for (int j = -2; j <= 2; j++) lamp(c.x + l.x * j * 1.1, c.y + l.y * j * 1.1, z + 0.12, White);
				if (i == 10) for (int j = 3; j < 12; j++) for (double b : { -1., 1. }) lamp(c.x + l.x * j * b * 1.1, c.y + l.y * j * b * 1.1, z + 0.12, White);
				if (i > 3) lamp(c.x, c.y, z + 0.35, Strobe);
			}
			// Too high, too low: two white, two red.
			if (L > 700) for (int i = 0; i < 4; i++) {
				const Pt c = q(310, W / 2 + 15 + i * 6);
				if (!inside(c.x, c.y, 2) || on(paved, c.x, c.y) || pl.near_way(c.x, c.y, 1)) continue;
				const double h = at(c.x, c.y);
				Kit{ g.ms, "pole", f }.box("paint_orange", c.x, c.y, l, 1.4, 1.0, h + 0.2, h + 0.6);
				lamp(c.x - d.x * 0.6, c.y - d.y * 0.6, 0.45, i < 2 ? White : Red);
			}
		}
	}
	void taxiway(const Way &w) {
		const Pts P = line_of(g.net, w);
		if (P.size() < 2 || soft(w.tags)) return;
		const int f = g.feat("landcover", "taxiway", w.id, &w.tags);
		stripe("marking_yellow", P, 0.45, f);
		if (w.tags["aeroway"] == "taxilane") return;
		const double W = width_of(w.tags, false);
		const Cum cum = cumulative(P);
		for (double s = 6; s < cum.back(); s += 22) for (double o : { -1., 1. }) {
			const AlongPt q = along(P, cum, s, o * (W / 2 + 0.8));
			if (!on(paved, q.x, q.y, &w.tags) && !pl.near_way(q.x, q.y, 0)) lamp(q.x, q.y, 0.35, Blue);
		}
		// Signs where the runway begins: painted bars, and a pair of amber lamps.
		for (size_t i = 0; i < w.nodes.size(); i++) {
			const Node *n = g.net.osm->nodes.find(w.nodes[i]);
			if (!n || n->tags["aeroway"] != "holding_position") continue;
			const V2 p = g.net.proj.forward(n->lat, n->lon);
			double best = 1e9;
			V2 u{ 1, 0 };
			for (size_t j = 0; j + 1 < P.size(); j++) { const Near c = closest_on_segment(p.x, p.y, P[j], P[j + 1]); if (const double d = jhypot(c.x - p.x, c.y - p.y); d < best) { best = d; u = norm(P[j + 1].x - P[j].x, P[j + 1].y - P[j].y); } }
			for (int j = 0; j < 4; j++) for (double b = -W / 2 + 0.6; b < W / 2; b += j < 2 ? 200 : 1.8) {
				const double s = (j - 1.5) * 0.6;
				if (j < 2) bar("marking_yellow", p.x + u.x * s, p.y + u.y * s, { -u.y, u.x }, W, 0.3, f, 11.5); else bar("marking_yellow", p.x + u.x * s - u.y * b, p.y + u.y * s + u.x * b, { -u.y, u.x }, 0.9, 0.3, f, 11.5);
			}
			for (double b : { -1., 1. }) lamp(p.x - u.y * b * (W / 2 + 1.6), p.y + u.x * b * (W / 2 + 1.6), 0.5, Amber);
		}
	}

	// ---------- aircraft ----------
	static double span(double k) { return 17.4 * k; }
	bool room(double x, double y, double yaw, double k) {      // k 1: 37 m long, 35 m wide
		const V2 u{ fd::cos(yaw), fd::sin(yaw) };
		for (const Stand &s : planes) if (jhypot(s.x - x, s.y - y) < span(k) + span(s.size) + 3) return false;
		for (double a : { 18.5, 9., 0., -9., -18. }) { const double q = a == 0 ? 17 : a == -18 ? 6 : 2.5; for (double b : { -q, 0., q }) { const double X = x + (u.x * a - u.y * b) * k, Y = y + (u.y * a + u.x * b) * k; if (!inside(X, Y, 1) || pl.in_building(X, Y, 0.8)) return false; } }
		return on(aprons, x, y) && on(aprons, x + u.x * 14 * k, y + u.y * 14 * k);
	}
	// x, y: the middle of the wings. Made up airlines.
	void plane(double x, double y, double yaw, double k, int f, double id) {
		planes.push_back({ x, y, yaw, k });
		static const char *const TAIL[] = { "paint_blue", "paint_red", "paint_yellow", "paint_green", "paint_orange", "paint_purple" };
		const char *tail = TAIL[int(hash2(id, 12) * 5.999)], *skin = "plane_white";
		const V2 u{ fd::cos(yaw), fd::sin(yaw) };
		const double h = at(x, y) + g.ground.lift(8);
		const Kit p{ g.ms, "prop", f };
		auto q = [&](double a, double b, double z) { return pt(x + (u.x * a - u.y * b) * k, y + (u.y * a + u.x * b) * k, h + z * k); };
		// The body: stations of length, radius, height of the middle.
		static const double S[][3] = { { 18.6, 0.1, 3.0 }, { 18.2, 0.65, 3.05 }, { 17.2, 1.25, 3.2 }, { 15.8, 1.72, 3.4 }, { 14, 1.95, 3.5 }, { 7, 1.98, 3.5 }, { 0, 1.98, 3.5 }, { -8, 1.98, 3.5 }, { -12, 1.75, 3.75 }, { -15.5, 1.1, 4.2 }, { -18.2, 0.35, 4.65 } };
		constexpr int N = 14;
		for (size_t i = 0; i + 1 < std::size(S); i++) for (int s = 0; s < N; s++) {
			const double a = PI * 2 * s / N, b = PI * 2 * (s + 1) / N, m = (a + b) / 2;
			auto on_ = [&](const double *S_, double A) { return q(S_[0], fd::cos(A) * S_[1], S_[2] + fd::sin(A) * S_[1]); };
			const Pt dir = pt(-u.y * fd::cos(m) - u.x * 0.0, u.x * fd::cos(m), fd::sin(m));
			p.m(i >= 8 ? tail : fd::sin(m) < -0.55 ? "steel_light" : skin).face({ on_(S[i], a), on_(S[i], b), on_(S[i + 1], b), on_(S[i + 1], a) }, dir, f);
		}
		for (double b : { -1., 1. }) {          // windows and a line in the colour of the firm
			auto side = [&](const char *mat, double a0, double a1, double z0, double z1, double o) { const double y0 = std::sqrt(jmax(0, 1.98 * 1.98 - (z0 - 3.5) * (z0 - 3.5))) + o, y1 = std::sqrt(jmax(0, 1.98 * 1.98 - (z1 - 3.5) * (z1 - 3.5))) + o; p.m(mat).face({ q(a0, b * y0, z0), q(a1, b * y0, z0), q(a1, b * y1, z1), q(a0, b * y1, z1) }, pt(-u.y * b, u.x * b, 0.2), f); };
			for (double a = -7.8; a < 13; a += 0.95) side("glass_lit", a, a + 0.42, 3.8, 4.3, 0.02);
			side(tail, -7.9, 13.4, 3.2, 3.42, 0.015);
			for (double a : { 13.1, -7.0 }) side("steel_light", a, a + 0.9, 2.85, 4.7, 0.012);
			p.m("glass_dark").face({ q(17.15, 0.02 * b, 4.42), q(16.75, 1.05 * b, 4.2), q(15.9, 1.3 * b, 4.62), q(16.2, 0.02 * b, 5.0) }, pt(u.x, u.y, 1), f);
			auto wing = [&](const char *mat, std::vector<std::array<double, 3>> P, double thick) {      // P: front root, front tip, back tip, back root
				Pts top, low;
				for (size_t i = 0; i < 4; i++) { const double d = i == 1 || i == 2 ? thick * 0.25 : thick; top.push_back(q(P[i][0], P[i][1] * b, P[i][2] + d / 2)); low.push_back(q(P[i][0], P[i][1] * b, P[i][2] - d / 2)); }
				p.m(mat).face(top, pt(0, 0, 1), f); p.m(mat).face(low, pt(0, 0, -1), f);
				for (int i = 0; i < 3; i++) p.m(mat).face({ low[i], low[i + 1], top[i + 1], top[i] }, i == 0 ? pt(u.x, u.y, 0) : i == 1 ? pt(-u.y * b, u.x * b, 0) : pt(-u.x, -u.y, 0), f);
			};
			wing("steel_light", { { 4.6, 1.5, 2.6 }, { -4.2, 17.2, 4.0 }, { -5.8, 17.2, 4.0 }, { -3.6, 1.5, 2.6 } }, 0.5);
			wing("steel_light", { { -14.2, 0.7, 4.7 }, { -17.6, 6.2, 5.1 }, { -18.8, 6.2, 5.1 }, { -17.6, 0.5, 4.7 } }, 0.24);
			p.m(tail).face({ q(-4.2, 17.2 * b, 4.0), q(-5.8, 17.2 * b, 4.0), q(-6.6, 17.7 * b, 6.0), q(-5.6, 17.7 * b, 6.0) }, pt(-u.y * b, u.x * b, 0), f); p.m(tail).face({ q(-4.2, 17.15 * b, 4.0), q(-5.8, 17.15 * b, 4.0), q(-6.6, 17.65 * b, 6.0), q(-5.6, 17.65 * b, 6.0) }, pt(u.y * b, -u.x * b, 0), f);
			// The fin, seen from both sides.
			p.m(tail).face({ q(-12.2, 0.12 * b, 5.3), q(-17.4, 0.12 * b, 5.0), q(-19.4, 0.04 * b, 11.2), q(-17.2, 0.04 * b, 11.2) }, pt(-u.y * b, u.x * b, 0), f);
			const Pt e0 = q(4.8, 5.7 * b, 1.75), e1 = q(3.6, 5.7 * b, 1.75), e2 = q(1.4, 5.7 * b, 1.85), e3 = q(0.4, 5.7 * b, 1.9);
			p.rod(tail, e0, e1, 2.2 * k, 12); p.rod(skin, e1, e2, 2.05 * k, 12); p.rod("steel", e2, e3, 1.3 * k, 10); p.rod("steel_light", q(3, 5.7 * b, 2.3), q(0.6, 5.7 * b, 3.0), 0.5 * k);
			p.m("rubber").face(Pts(engine(e0, u, 1.0 * k)), pt(u.x, u.y, 0), f);
			p.rod("steel", q(-1.6, 3.6 * b, 0.5), q(-1.6, 3.4 * b, 2.7), 0.26 * k, 6);
			for (double o : { -0.32, 0.32 }) wheel(p, q(-1.6, 3.6 * b + o, 0.55), u, 0.55 * k, 0.3 * k);
			lamp(q(-5, 17.5 * b, 0).x, q(-5, 17.5 * b, 0).y, h - at(x, y) + 4.2 * k, b > 0 ? Red : Green);
		}
		p.rod("steel", q(13.6, 0, 0.4), q(13.6, 0, 2), 0.2 * k, 6); wheel(p, q(13.6, 0, 0.4), u, 0.4 * k, 0.5 * k);
		lamp(q(0, 0, 0).x, q(0, 0, 0).y, h - at(x, y) + 5.7 * k, Warning);
		// One bumps into the body and walks under the wings.
		Barrier body;
		for (double a : { 17., -16.5 }) { const Pt c = q(a, 0, 0); body.pts.push_back(float(c.x)); body.pts.push_back(float(c.y)); }
		body.w = 3.4 * k; body.h = 5.4 * k;
		g.out.lines.push_back(std::move(body));
		for (double b : { -5.7, 5.7 }) { Barrier e; for (double a : { 4.6, 0.6 }) { const Pt c = q(a, b, 0); e.pts.push_back(float(c.x)); e.pts.push_back(float(c.y)); } e.w = 2 * k; e.h = 2.8 * k; g.out.lines.push_back(std::move(e)); }
	}
	static Pts engine(const Pt &c, V2 u, double r) { Pts p; for (int i = 0; i < 12; i++) { const double a = PI * 2 * i / 12; p.push_back(pt(c.x + u.x * 0.02 - u.y * fd::cos(a) * r, c.y + u.y * 0.02 + u.x * fd::cos(a) * r, c.h + fd::sin(a) * r)); } return p; }
	static void wheel(const Kit &p, const Pt &c, V2 u, double r, double w) {
		p.rod("tyre", pt(c.x + u.y * w / 2, c.y - u.x * w / 2, c.h), pt(c.x - u.y * w / 2, c.y + u.x * w / 2, c.h), r * 2, 10);
		for (double s : { -1., 1. }) { Pts q; for (int i = 0; i < 10; i++) { const double a = PI * 2 * i / 10; q.push_back(pt(c.x - u.y * s * w / 2 + u.x * fd::cos(a) * r, c.y + u.x * s * w / 2 + u.y * fd::cos(a) * r, c.h + fd::sin(a) * r)); } p.m("tyre").face(q, pt(-u.y * s, u.x * s, 0), p.f); }
	}
	// A boarding bridge along a line, from the house to the door.
	void bridge(const Pts &P, int f, double h1) {
		const Kit k{ g.ms, "building", f }, p{ g.ms, "pole", f };
		g.features[size_t(f)].has_under = true; g.features[size_t(f)].under = at(P[0].x, P[0].y) + 3.0;
		for (size_t i = 0; i + 1 < P.size(); i++) {
			const Pt &a = P[i], &b = P[i + 1];
			const double L = jhypot(b.x - a.x, b.y - a.y), h = at(a.x, a.y);
			if (L < 0.5 || !inside(a.x, a.y) || !inside(b.x, b.y)) continue;
			const V2 u{ (b.x - a.x) / L, (b.y - a.y) / L };
			const double x = (a.x + b.x) / 2, y = (a.y + b.y) / 2;
			k.box("steel_light", x, y, u, L + 1.4, 2.9, h + h1, h + h1 + 0.5); k.box("glass_lit", x, y, u, L + 1.2, 2.7, h + h1 + 0.5, h + h1 + 2.3); k.box("steel_white", x, y, u, L + 1.4, 3.0, h + h1 + 2.3, h + h1 + 2.75);
			for (double s = 0; s <= L; s += 2.4) k.box("steel", a.x + u.x * s, a.y + u.y * s, u, 0.14, 2.8, h + h1 + 0.4, h + h1 + 2.4);
			if (i == 0) { p.tube("steel_white", b.x, b.y, 0.5, 0.5, h - 0.1, h + h1); g.out.points.insert(g.out.points.end(), { b.x, b.y, 0.55 }); }
		}
		// The cabin at the end stands on wheels.
		const Pt &e = P.back(), &d = P[P.size() - 2];
		const V2 u = norm(e.x - d.x, e.y - d.y);
		const double h = at(e.x, e.y);
		if (!inside(e.x, e.y)) return;
		k.box("steel_white", e.x, e.y, u, 3.2, 3.8, h + h1 - 0.2, h + h1 + 3); k.box("paint_yellow", e.x + u.x * 1.65, e.y + u.y * 1.65, u, 0.15, 3.4, h + h1 + 0.1, h + h1 + 2.7);
		for (double s : { -1., 1. }) { const Pt c = pt(e.x - u.x * 3 - u.y * s * 1.2, e.y - u.y * 3 + u.x * s * 1.2); p.rod("steel", at_h(c, h + 0.4), at_h(c, h + h1), 0.34); wheel(p, at_h(c, h + 0.45), u, 0.45, 0.3); g.out.points.insert(g.out.points.end(), { c.x, c.y, 0.4 }); }
		lamp(e.x, e.y, h1 + 3.3, Amber);
	}
	void stand(const Pt &nose, V2 d, const std::string &ref, int f, double id, bool taken) {
		// The stop, its number, the box where nothing may stand.
		bar("marking_yellow", nose.x, nose.y, { -d.y, d.x }, 4, 0.35, f, 11.5);
		if (!ref.empty() && ref.size() < 5) { const Pt n = pt(nose.x - d.x * 9 + d.y * 4.5, nose.y - d.y * 9 - d.x * 4.5); word(upper(ref), n.x, n.y, d, 3.2, f, "marking_yellow"); }
		if (!taken) return;
		const double yaw = fd::atan2(d.y, d.x);
		for (double k : { hash2(id, 3) < 0.25 ? 1.6 : 1., 1., 0.62, 0.4 }) {
			const double x = nose.x - d.x * 13.6 * k, y = nose.y - d.y * 13.6 * k;
			if (room(x, y, yaw, k)) { plane(x, y, yaw, k, f, id); return; }
		}
	}
	void windsock(double x, double y, int f) {
		const double h = surface(x, y);
		const Kit p{ g.ms, "pole", f };
		p.tube("paint_white", x, y, 0.09, 0.06, h - 0.1, h + 6, true, 8);
		g.out.movers.push_back({ "windsock", x, y, h + 5.7, 0, 2.6 });
		g.out.points.insert(g.out.points.end(), { x, y, 0.2 });
		bar("marking_white", x, y, { 1, 0 }, 1, 1, f);
		lamp(x, y, 6.3, Red);
	}
};
} // namespace

void emit_airport(Gen &g, Places &pl, const HeightFn &surface) {
	Port a{ g, pl, surface };
	const Net &net = g.net;
	for (const Cover &c : g.covers) if (Str(c.cls).in({ "runway", "taxiway", "apron" })) { a.paved.push_back(&c); if (c.cls == "apron") a.aprons.push_back(&c); }
	double longest = 0;
	std::vector<const Way *> stands;
	std::vector<std::pair<Pts, const Way *>> bridges;
	for (const Way &w : net.osm->ways) {
		const Str k = w.tags["aeroway"];
		if (!k || is_tunnel(w.tags)) continue;
		if (k == "runway" && !closed(w)) { a.runway(w); const Pts P = line_of(net, w); if (P.size() > 1) longest = jmax(longest, jhypot(P[0].x - P.back().x, P[0].y - P.back().y)); }
		else if ((k == "taxiway" || k == "taxilane") && !closed(w)) a.taxiway(w);
		else if (k == "parking_position" && !closed(w)) stands.push_back(&w);
		else if (k == "jet_bridge" && !closed(w)) { const Pts P = line_of(net, w); if (P.size() > 1) bridges.emplace_back(P, &w); }
		else if (k == "helipad" && closed(w)) { const Pt c = centre(line_of(net, w)); if (a.inside(c.x, c.y, 4)) disc(g.ms.get("parking_lot", "helipad"), c.x, c.y, g.ground.sample(c.x, c.y) + g.ground.lift(11), 6, g.feat("landcover", "helipad", w.id, &w.tags), 0, 24); }
		if (stopped()) return;
	}
	std::vector<const Hall *> terminals;
	for (const Hall &H : g.halls) if (H.type == "terminal") terminals.push_back(&H);
	auto to_terminal = [&](const Pt &p) { double d = INF; for (const Hall *H : terminals) for (size_t i = 0; i < H->outer.size(); i++) { const Near c = closest_on_segment(p.x, p.y, H->outer[i], H->outer[(i + 1) % H->outer.size()]); d = jmin(d, jhypot(c.x - p.x, c.y - p.y)); } return d; };
	// ---------- mapped stands ----------
	// Bridges belong to the houses: their first point is the one at the wall.
	for (auto &[P, w] : bridges) {
		if (!pl.in_building(P[0].x, P[0].y, 1) && pl.in_building(P.back().x, P.back().y, 1)) std::reverse(P.begin(), P.end());
		a.bridge(P, g.feat("building", "jet_bridge", w->id, &w->tags), 3.3);
	}
	for (const Way *w : stands) {
		Pts P = line_of(net, *w);
		if (P.size() < 2) continue;
		if (!terminals.empty() && to_terminal(P[0]) + 3 < to_terminal(P.back())) std::reverse(P.begin(), P.end());
		const int f = g.feat("landcover", "stand", w->id, &w->tags);
		a.stripe("marking_yellow", P, 0.3, f);
		const Pt &e = P.back(), &d = P[P.size() - 2];
		if (a.inside(e.x, e.y, 2)) a.stand(e, norm(e.x - d.x, e.y - d.y), std::string(w->tags["ref"]), f, double(w->id), hash2(double(w->id), 21) < 0.72);
	}
	size_t mapped = stands.size();
	bool tower = false, dish = false, sock = false;
	auto seen = [&](const Tags &t) { const char *k = work_kind(t); tower = tower || (k && Str(k) == "control"); dish = dish || (k && Str(k) == "radar"); };
	for (const Way &w : net.osm->ways) seen(w.tags);
	for (auto &[id, n] : net.osm->nodes) {
		if (n.tags.v.empty()) continue;
		seen(n.tags);
		const Str k = n.tags["aeroway"];
		if (!k) continue;
		const V2 q = net.proj.forward(n.lat, n.lon);
		if (!a.inside(q.x, q.y, 3)) continue;
		if (k == "windsock") { a.windsock(q.x, q.y, g.feat("pole", "windsock", 0, &n.tags)); sock = true; }
		else if (k == "helipad" && !pl.in_building(q.x, q.y)) disc(g.ms.get("parking_lot", "helipad"), q.x, q.y, g.ground.sample(q.x, q.y) + g.ground.lift(11), 6, g.feat("landcover", "helipad", 0, &n.tags), 0, 24);
		else if (k == "parking_position" && a.on(a.aprons, q.x, q.y)) {
			mapped++;
			Pt best = pt(q.x + 1, q.y);
			double bd = 120;
			for (const Hall *H : terminals) for (size_t i = 0; i < H->outer.size(); i++) { const Near c = closest_on_segment(q.x, q.y, H->outer[i], H->outer[(i + 1) % H->outer.size()]); if (const double d = jhypot(c.x - q.x, c.y - q.y); d < bd && d > 0.5) { bd = d; best = pt(c.x, c.y); } }
			const V2 d = norm(best.x - q.x, best.y - q.y);
			a.stand(pt(q.x + d.x * 5, q.y + d.y * 5), d, std::string(n.tags["ref"]), g.feat("landcover", "stand", 0, &n.tags), double(id), hash2(double(id), 21) < 0.72);
		}
	}
	// ---------- what the map leaves out ----------
	for (const Hall *H : terminals) {
		const double id = double(H->fp->osm.id);
		for (size_t i = 0; i < H->outer.size(); i++) {
			const Pt &p = H->outer[i], &q = H->outer[(i + 1) % H->outer.size()];
			const double L = jhypot(q.x - p.x, q.y - p.y);
			if (L < 30) continue;
			Front w{ p, q, { (q.x - p.x) / L, (q.y - p.y) / L }, { (q.y - p.y) / L, -(q.x - p.x) / L }, L };
			const int n = int(L / 42);
			for (int j = 0; j < std::max(1, n); j++) {
				const double s = n ? L * (j + 0.5) / n : L / 2;
				const Pt o = w.at(s, 22);
				if (!a.on(a.aprons, o.x, o.y)) continue;
				if (j % 2 == 0) { const Pt l = w.at(s + 19, 2.5); if (a.inside(l.x, l.y) && !pl.in_building(l.x, l.y)) { const double h = surface(l.x, l.y); Kit{ g.ms, "pole", H->f }.tube("steel", l.x, l.y, 0.3, 0.16, h - 0.1, h + 18); Kit{ g.ms, "pole", H->f }.box("glass_lit", l.x + w.n.x * 0.3, l.y + w.n.y * 0.3, w.t, 3, 0.4, h + 17.4, h + 18.2); g.out.lamps.insert(g.out.lamps.end(), { l.x, l.y, h, 18.0 }); g.out.points.insert(g.out.points.end(), { l.x, l.y, 0.4 }); } }
				if (mapped || hash3(id, i, j) > 0.8) continue;
				const Pt nose = w.at(s, 9 + 5);          // the wheel at the nose stops here
				const V2 d{ -w.n.x, -w.n.y };
				const size_t before = a.planes.size();
				const int f = g.feat("landcover", "stand", H->fp->osm);
				a.stripe("marking_yellow", { w.at(s, 60), nose }, 0.3, f);
				a.stand(nose, d, std::to_string(int(i) * 10 + j + 1), f, id + double(i) * 31 + j, true);
				if (a.planes.size() > before && a.planes.back().size > 0.9) {
					// The door is on the left behind the nose.
					const double k = a.planes.back().size;
					const Pt door = pt(a.planes.back().x + d.x * 13.5 * k + d.y * -3.6 * k, a.planes.back().y + d.y * 13.5 * k + d.x * 3.6 * k);
					const double along_ = (door.x - p.x) * w.t.x + (door.y - p.y) * w.t.y;
					if (along_ > -4 && along_ < L + 4) a.bridge({ w.at(std::clamp(along_ + 12, 2., L - 2)), w.at(std::clamp(along_ + 12, 2., L - 2), 7), door }, g.feat("building", "jet_bridge", H->fp->osm), 3.0 * jmin(k, 1.2));
				}
			}
		}
	}
	if (terminals.empty() && longest < 400) return;
	const Pt c = terminals.empty() ? (a.aprons.empty() ? pt(0, 0) : centre(a.aprons[0]->outer)) : centre(terminals[0]->outer);
	auto somewhere = [&](double from, double r, Pt &out) {
		for (double d = from; d < 420; d += 15) for (int i = 0; i < 24; i++) {
			const double t = PI * 2 * i / 24 + d, x = c.x + fd::cos(t) * d, y = c.y + fd::sin(t) * d;
			if (!a.inside(x, y, r + 4) || pl.near_way(x, y, r + 3) || pl.in_building(x, y, r + 3) || a.on(a.paved, x, y) || pl.on_bare(x, y)) continue;
			bool ok = true;
			for (int j = 0; j < 8 && ok; j++) { const double X = x + fd::cos(j * PI / 4) * (r + 4), Y = y + fd::sin(j * PI / 4) * (r + 4); ok = !a.on(a.paved, X, Y) && !pl.on_bare(X, Y); }
			if (ok) { out = pt(x, y); return true; }
		}
		return false;
	};
	Pt q;
	const OsmRef none{ 'n', 0, nullptr };
	if (!tower && longest > 700 && somewhere(35, 5, q)) control_tower(g, pl, q.x, q.y, surface(q.x, q.y), 38, 0, g.feat("building", "control", none));
	if (!dish && longest > 700 && somewhere(110, 5, q)) radar(g, pl, q.x, q.y, surface(q.x, q.y), 15, g.feat("building", "radar", none));
	if (!sock && longest > 400 && somewhere(170, 2, q)) a.windsock(q.x, q.y, g.feat("pole", "windsock", none));
}
} // namespace osmcore::gen
