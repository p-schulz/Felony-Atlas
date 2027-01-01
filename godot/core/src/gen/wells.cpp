// The stairs of an underground: a flight down into the pavement at every mapped entrance that finds
// room for one, and where the map has its real stairs or escalators, if they are mapped. Below its last step the station takes over (scripts/world/metro.gd).
#include "gen.h"
#include "kit.h"

namespace osmcore::gen {
namespace {
constexpr double LEN = 5.8, BROAD = 2.6, DEEP = 3.3, WALL = 0.2, PARAPET = 1.0;
constexpr double NEAR = 130;     // m from the tracks to what still belongs to a station
struct WayDown { V2 top, dir; double len, wide; };
/// A mapped way down from the street: which end is up, or nothing.
bool way_down(const Net &net, const Way &w, WayDown &out) {
	if (w.nodes.size() < 2 || w.tags["highway"] != "steps" || w.tags["indoor"] == "yes") return false;
	bool street = false, below = false;
	std::string lv(w.tags["level"]);
	for (char &c : lv) if (c == ',') c = ';';
	for (auto v : split(lv, ';')) { const double l = js_number(v); street = street || l >= 0; below = below || l < 0; }
	if (!street || !below) return false;
	const Node *a = net.osm->nodes.find(w.nodes.front()), *b = net.osm->nodes.find(w.nodes.back());
	const Str in = w.tags["incline"];
	if (!a || !b || !in || in == "0") return false;
	if (in != "down" && !in.starts("-")) std::swap(a, b);
	const V2 p = net.proj.forward(a->lat, a->lon), q = net.proj.forward(b->lat, b->lon);
	const double len = std::hypot(q.x - p.x, q.y - p.y), wide = js_number(w.tags["width"]);
	if (len < 4) return false;
	out = { p, norm(q.x - p.x, q.y - p.y), len, wide > 0.5 && wide < 12 ? wide : w.tags["conveying"] ? 1.2 : 2.4 };
	return true;
}
bool low(const Tags &t) { return is_tunnel(t) || t["layer"].starts("-") || t["level"].contains("-"); }
}

/// The points of tracks and platforms below ground.
std::vector<V2> tracks_below(const Net &net) {
	std::vector<V2> out;
	for (const Way &w : net.osm->ways) if (is_tunnel(w.tags) && w.tags["railway"].in({ "rail", "light_rail", "subway", "tram", "platform" })) for (const int64_t id : w.nodes) if (const Node *n = net.osm->nodes.find(id)) out.push_back(net.proj.forward(n->lat, n->lon));
	return out;
}
/// Stairs and passages of a station that nobody tagged as a tunnel: they would lie flat on the pavement.
bool of_station(const Net &net, const Way &w, const std::vector<V2> &tracks) {
	const Tags &t = w.tags;
	if (!t["highway"].in({ "steps", "footway", "corridor", "pedestrian", "path" })) return false;
	std::string lv(t["level"]);
	for (char &c : lv) if (c == ',') c = ';';
	double top = -INF, deep = INF;
	for (auto v : split(lv, ';')) { const double l = js_number(v); if (std::isfinite(l)) { top = jmax(top, l); deep = jmin(deep, l); } }
	if (!(t["highway"] == "steps" ? deep < 0 : std::isfinite(top) && top < 0)) return false;
	const Node *n = net.osm->nodes.find(w.nodes.front());
	if (!n) return false;
	const V2 p = net.proj.forward(n->lat, n->lon);
	for (const V2 &q : tracks) if (std::hypot(q.x - p.x, q.y - p.y) < NEAR) return true;
	return false;
}

/// In the stairs of a station or right before them.
bool by_well(const Gen &g, double x, double y, double off) {
	for (const auto &w : g.out.wells) {
		const double dx = x - w.x, dy = y - w.y, c = std::cos(w.yaw), s = std::sin(w.yaw), l = dx * c + dy * s;
		if (l > -1.4 - off && l < w.len + off && std::fabs(dy * c - dx * s) < w.wide / 2 + off) return true;
	}
	return false;
}

void emit_wells(Gen &g, Places &pl, const HeightFn &surface) {
	const Net &net = g.net;
	// Where tracks run below. No stairs into nowhere.
	const std::vector<V2> tracks = tracks_below(net);
	if (tracks.empty()) return;
	// The way down as mapped, from the entrance on.
	std::unordered_map<int64_t, V2> down;
	for (const Way &w : net.osm->ways) {
		if (w.nodes.size() < 2 || !w.tags["highway"].in({ "steps", "footway", "corridor", "pedestrian" }) || !low(w.tags)) continue;
		for (const bool front : { true, false }) {
			const Node *a = net.osm->nodes.find(front ? w.nodes.front() : w.nodes.back()), *b = net.osm->nodes.find(front ? w.nodes[1] : w.nodes[w.nodes.size() - 2]);
			if (!a || !b || a->tags["railway"] != "subway_entrance") continue;
			const V2 p = net.proj.forward(a->lat, a->lon), q = net.proj.forward(b->lat, b->lon);
			if (std::hypot(q.x - p.x, q.y - p.y) > 0.5 && (w.tags["highway"] == "steps" || !down.count(front ? w.nodes.front() : w.nodes.back()))) down[front ? w.nodes.front() : w.nodes.back()] = norm(q.x - p.x, q.y - p.y);
		}
	}
	std::vector<WayDown> flights;
	for (const Way &w : net.osm->ways) if (WayDown f; way_down(net, w, f)) flights.push_back(f);
	// What stands on the pavement already: trees, lamps, benches, and walls.
	struct Thing { Pt a, b; };
	std::vector<Thing> things;
	for (const auto &[id, n] : net.osm->nodes) {
		if (n.tags["natural"] != "tree" && !n.tags["highway"].in({ "street_lamp", "bus_stop" }) && !n.tags["barrier"].has() && !n.tags["advertising"].has() && !n.tags["man_made"].has() && !n.tags["emergency"].has() && !n.tags["tourism"].has() && !n.tags["historic"].has() && !n.tags["leisure"].has() && !n.tags["amenity"].in({ "bench", "waste_basket", "post_box", "vending_machine", "telephone", "bicycle_parking", "recycling", "clock", "fountain", "drinking_water", "parcel_locker" })) continue;
		const V2 p = net.proj.forward(n.lat, n.lon);
		things.push_back({ pt(p.x, p.y, 0), pt(p.x, p.y, 0) });
	}
	for (const Way &w : net.osm->ways) {
		if (!w.tags["barrier"].has() && w.tags["natural"] != "tree_row" && !w.tags["highway"].in({ "steps", "elevator" })) continue;
		for (size_t i = 0; i + 1 < w.nodes.size(); i++) if (const Node *a = net.osm->nodes.find(w.nodes[i]), *b = net.osm->nodes.find(w.nodes[i + 1]); a && b && !low(w.tags)) { const V2 p = net.proj.forward(a->lat, a->lon), q = net.proj.forward(b->lat, b->lon); things.push_back({ pt(p.x, p.y, 0), pt(q.x, q.y, 0) }); }
	}
	std::vector<V2> made;
	struct Pit { V2 at, dir; double len, wide; };
	std::vector<Pit> pits;
	for (const auto &[id, n] : net.osm->nodes) {
		if (n.tags["railway"] != "subway_entrance") continue;
		const V2 c = net.proj.forward(n.lat, n.lon);
		if (std::fabs(c.x) > net.half - 14 || std::fabs(c.y) > net.half - 14) continue;
		double near = INF;
		V2 to{ 1, 0 };
		for (const V2 &t : tracks) if (const double d = std::hypot(t.x - c.x, t.y - c.y); d < near) { near = d; to = norm(t.x - c.x, t.y - c.y); }
		if (near > NEAR) continue;
		bool twin = false;
		for (const V2 &m : made) twin = twin || std::hypot(m.x - c.x, m.y - c.y) < 11;
		if (twin) continue;
		const auto it = down.find(id);
		const V2 want = it != down.end() ? it->second : to;
		double best = INF, LONG = LEN, WIDE = BROAD;
		V2 at, dir;
		std::vector<Thing> about;
		for (const Thing &t : things) if (const Near q = closest_on_segment(c.x, c.y, t.a, t.b); std::hypot(q.x - c.x, q.y - c.y) < 40) about.push_back(t);
		// mapped: the way that comes to the first step may touch it.
		auto fits = [&](double sx, double sy, V2 u, double len, double wide, bool mapped) {
			double lo = INF, hi = -INF;
			for (double l = -1.4; l <= len + 0.9; l += 0.7) for (double w = -wide / 2 - 0.7; w <= wide / 2 + 0.71; w += 0.66) {
				const double x = sx + u.x * l - u.y * w, y = sy + u.y * l + u.x * w;
				if (pl.in_building(x, y, 0.15) || pl.on_bare(x, y) || (l > (mapped ? 1.5 : 0) && pl.near_way(x, y, 0.15))) return false;
				for (const Pit &q : pits) { const double dx = x - q.at.x, dy = y - q.at.y, a = dx * q.dir.x + dy * q.dir.y; if (a > -2 && a < q.len + 0.7 && std::fabs(dy * q.dir.x - dx * q.dir.y) < q.wide / 2 + 0.7) return false; }
				const double h = surface(x, y);
				lo = jmin(lo, h); hi = jmax(hi, h);
			}
			// Around mapped stairs a railing may stand close by.
			for (const Thing &t : about) for (double l = -1; l <= len + 0.4; l += mapped ? 0.3 : 0.9) { const double x = sx + u.x * l, y = sy + u.y * l; const Near q = closest_on_segment(x, y, t.a, t.b); if (std::hypot(q.x - x, q.y - y) <= (mapped ? jmin(wide / 2 + 0.35, jmax(0.1, len + 0.4 - l)) : wide / 2 + 0.75)) return false; }
			return hi - lo < 0.9;
		};
		// Where the map has it: stairs and escalators side by side are one hole.
		const WayDown *own = nullptr;
		double off = 16;
		for (const WayDown &f : flights) if (const double d = std::hypot(f.top.x - c.x, f.top.y - c.y); d < off) { off = d; own = &f; }
		if (own) {
			const V2 u = own->dir;
			double l0 = 0, l1 = own->len, a = -own->wide / 2, b = own->wide / 2;
			for (const WayDown &f : flights) {
				const double dx = f.top.x - own->top.x, dy = f.top.y - own->top.y, l = dx * u.x + dy * u.y, w = dy * u.x - dx * u.y;
				if (f.dir.x * u.x + f.dir.y * u.y < 0.96 || std::fabs(l) > 3 || std::fabs(w) > 5) continue;
				l0 = jmin(l0, l); l1 = jmax(l1, l + f.len); a = jmin(a, w - f.wide / 2); b = jmax(b, w + f.wide / 2);
			}
			const double m = (a + b) / 2, len = jmin(9, jmax(LEN, l1 - l0)), wide = jmin(3.4, jmax(BROAD, b - a));
			for (const bool full : { true, false }) for (double k = 0; k <= 4 && !(best < INF); k += 0.5) for (const double side : { 0.0, 0.7, -0.7, 1.4, -1.4 }) {
				const double x = own->top.x + u.x * (l0 + k) - u.y * (m + side), y = own->top.y + u.y * (l0 + k) + u.x * (m + side);
				if (std::fabs(x) > net.half - 14 || std::fabs(y) > net.half - 14 || !fits(x, y, u, full ? len : LEN, full ? wide : BROAD, true)) continue;
				best = 0; at = { x, y }; dir = u; LONG = full ? len : LEN; WIDE = full ? wide : BROAD;
				break;
			}
		}
		if (!(best < INF)) for (int r = 0; r <= 6; r++) for (int a = 0; a < (r ? 12 : 1); a++) {
			const double A = a * PI / 6, sx = c.x + fd::cos(A) * r * 2, sy = c.y + fd::sin(A) * r * 2;
			for (int k = 0; k < 16; k++) {
				const double B = k * PI / 8, co = fd::cos(B), si = fd::sin(B);
				const V2 u{ want.x * co - want.y * si, want.x * si + want.y * co };
				const double cost = r * 2 + std::fabs(k > 8 ? 16 - k : k) * 0.8;
				if (cost < best && fits(sx, sy, u, LEN, BROAD, false)) { best = cost; at = { sx, sy }; dir = u; }
			}
		}
		if (!(best < INF)) continue;
		made.push_back(c); pits.push_back({ at, dir, LONG, WIDE });
		const double h = surface(at.x, at.y), T = WALL, W = WIDE / 2;
		auto P = [&](double l, double w, double z) { return pt(at.x + dir.x * l - dir.y * w, at.y + dir.y * l + dir.x * w, z); };
		const int f = g.feat("street_furniture", "subway_entrance", { 'n', id, &n.tags });
		add_open_cut(g, { P(0, -W, h), P(LONG, -W, h), P(LONG, W, h), P(0, W, h) }, h - DEEP);
		g.stair_footprints.push_back({ P(-1.6, -W - 0.4, h), P(LONG + 0.5, -W - 0.4, h), P(LONG + 0.5, W + 0.4, h), P(-1.6, W + 0.4, h) });
		const Kit K{ g.ms, "pole", f };
		const int S = 19;
		for (int i = 0; i < S; i++) {
			const double l0 = LONG * i / S, l1 = LONG * (i + 1) / S, z = h - DEEP * (i + 1) / S;
			K.m("steps").face({ P(l0, -W, z), P(l1, -W, z), P(l1, W, z), P(l0, W, z) }, pt(0, 0, 1), f);
			K.m("steps").face({ P(l0, -W, z), P(l0, W, z), P(l0, W, z + DEEP / S), P(l0, -W, z + DEEP / S) }, pt(dir.x, dir.y, 0), f);
		}
		// Walls: from the bottom to the parapet, with a rail on top; at the end the way in, dark.
		for (const double s : { -1.0, 1.0 }) {
			double rim = h;
			for (double l = 0; l <= LONG; l += 1) { const Pt q = P(l, s * (W + T), 0); rim = jmax(rim, surface(q.x, q.y)); }
			const Pt a = P(0, s * W, 0), b = P(LONG + T, s * W, 0), c0 = P(0, s * (W + T), 0), d = P(LONG + T, s * (W + T), 0);
			const V2 o{ -dir.y * s, dir.x * s };
			const double t = rim + PARAPET;
			auto z = [&](const Pt &p, double v) { return pt(p.x, p.y, v); };
			K.m("bridge").face({ z(a, h - DEEP), z(b, h - DEEP), z(b, t), z(a, t) }, pt(-o.x, -o.y, 0), f);
			K.m("bridge").face({ z(c0, h - 0.6), z(d, h - 0.6), z(d, t), z(c0, t) }, pt(o.x, o.y, 0), f);
			K.m("bridge").face({ z(a, h - 0.6), z(c0, h - 0.6), z(c0, t), z(a, t) }, pt(-dir.x, -dir.y, 0), f);
			K.m("bridge").face({ z(a, t), z(b, t), z(d, t), z(c0, t) }, pt(0, 0, 1), f);
			K.rod("steel", P(-0.2, s * (W + T / 2), t + 0.12), P(LONG + T, s * (W + T / 2), t + 0.12), 0.05, 6);
			K.rod("steel", P(-0.25, s * (W - 0.08), h + 0.95), P(LONG, s * (W - 0.08), h - DEEP + 0.95), 0.05, 6);
			const Pt p = P(-0.05, s * (W + T / 2), 0), q = P(LONG + T, s * (W + T / 2), 0);
			g.out.lines.push_back({ { float(p.x), float(p.y), float(q.x), float(q.y) }, T, PARAPET + 0.1 });
		}
		const double e = h + PARAPET;
		K.m("bridge").face({ P(LONG, -W, h - 0.9), P(LONG, W, h - 0.9), P(LONG, W, e), P(LONG, -W, e) }, pt(-dir.x, -dir.y, 0), f);
		K.m("bridge").face({ P(LONG + T, -W - T, h - 0.6), P(LONG + T, W + T, h - 0.6), P(LONG + T, W + T, e), P(LONG + T, -W - T, e) }, pt(dir.x, dir.y, 0), f);
		K.m("bridge").face({ P(LONG, -W - T, e), P(LONG, W + T, e), P(LONG + T, W + T, e), P(LONG + T, -W - T, e) }, pt(0, 0, 1), f);
		K.m("rubber").face({ P(LONG + 0.02, -W, h - DEEP), P(LONG + 0.02, W, h - DEEP), P(LONG + 0.02, W, h - 0.9), P(LONG + 0.02, -W, h - 0.9) }, pt(-dir.x, -dir.y, 0), f);
		K.box("lamp", P(LONG - 0.08, 0, 0).x, P(LONG - 0.08, 0, 0).y, dir, 0.1, 1.6, h - 1.05, h - 0.95);
		const Pt p = P(LONG + T / 2, -W, 0), q = P(LONG + T / 2, W, 0);
		g.out.lines.push_back({ { float(p.x), float(p.y), float(q.x), float(q.y) }, T, PARAPET + 0.1 });
		g.out.wells.push_back({ at.x, at.y, h, std::atan2(dir.y, dir.x), LONG, WIDE, DEEP, std::string(tag(&n.tags, "name")) });
	}
}

} // namespace osmcore::gen
