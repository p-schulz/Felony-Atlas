// What the game knows about the real city: places.json. Stations, cameras, banks, sights, stops
// from the map data, and the opening hours of the shops that have a sign (see emit_neon).
#include "writer.h"

namespace osmcore::gen {
namespace {
int day_of(std::string_view s) {
	static const char *D[] = { "Mo", "Tu", "We", "Th", "Fr", "Sa", "Su" };
	for (int i = 0; i < 7; i++) if (s == D[i]) return i;
	return -1;
}
// "8:30" in minutes, -1: no time.
int minute_of(std::string_view s) {
	s = trim(s);
	const size_t c = s.find(':');
	if (c == s.npos || c < 1 || c > 2 || s.size() != c + 3) return -1;
	for (size_t i = 0; i < s.size(); i++) if (i != c && (s[i] < '0' || s[i] > '9')) return -1;
	const int h = c == 2 ? (s[0] - '0') * 10 + s[1] - '0' : s[0] - '0', m = (s[c + 1] - '0') * 10 + s[c + 2] - '0';
	return h <= 28 && m < 60 ? h * 60 + m : -1;
}
} // namespace

// The common part of the opening_hours format: weekdays with times, "24/7", "off". Rules about
// months, holidays or the sun are passed over. False: nothing usable.
bool parse_hours(std::string_view text, Hours &out) {
	bool any = false;
	for (std::string_view rule : split(text, ';')) {
		rule = trim(rule);
		if (rule.empty()) continue;
		if (rule == "24/7") { for (auto &d : out) d = { { 0, 1440 } }; any = true; continue; }
		// Days up to the first digit or word that is none.
		bool days[7] = {}, some = false, holiday = false, bad = false;
		size_t i = 0;
		while (i < rule.size()) {
			while (i < rule.size() && (rule[i] == ' ' || rule[i] == ',')) i++;
			const std::string_view w = rule.substr(i, 2);
			if (w == "PH" || w == "SH") { holiday = true; i += 2; continue; }
			const int a = day_of(w);
			if (a < 0) break;
			i += 2;
			int b = a;
			if (i < rule.size() && rule[i] == '-') { b = day_of(rule.substr(i + 1, 2)); if (b < 0) { bad = true; break; } i += 3; }
			for (int d = a;; d = (d + 1) % 7) { days[d] = true; if (d == b) break; }
			some = true;
		}
		if (bad || (holiday && !some)) continue;
		if (i < rule.size() && rule[i] == ':') i++;
		const std::string_view rest = trim(rule.substr(std::min(i, rule.size())));
		std::vector<std::array<int, 2>> open;
		if (rest != "off" && rest != "closed") {
			for (std::string_view r : split(rest, ',')) {
				r = trim(r);
				const size_t m = r.find('-');
				if (m == r.npos) { bad = true; break; }
				const int a = minute_of(r.substr(0, m));
				int b = minute_of(r.substr(m + 1, r.size() - m - 1 - (r.back() == '+')));
				if (a < 0 || b < 0) { bad = true; break; }
				if (b <= a) b += 1440;                      // past midnight
				open.push_back({ a, b });
			}
			if (bad || open.empty()) continue;
		} else if (!some) { for (auto &d : out) d.clear(); any = true; continue; }
		for (int d = 0; d < 7; d++) if (days[d] || !some) out[d] = open;
		any = true;
	}
	return any;
}

namespace {
const char *kind_of(const Tags &t) {
	const Str am = t["amenity"], hw = t["highway"], to = t["tourism"], hi = t["historic"], rw = t["railway"];
	if (t["man_made"] == "surveillance") return t["surveillance"] == "indoor" ? nullptr : "camera";
	if (hw == "speed_camera") return "radar";
	if (am == "police") return "police";
	if (am == "hospital") return "hospital";
	if (am == "clinic") return "clinic";
	if (am == "fire_station") return "fire";
	if (am == "bank") return "bank";
	if (am == "fuel") return "fuel";
	if (am == "charging_station") return "charge";
	if (am == "marketplace") return "market";
	if (t["leisure"] == "stadium") return "stadium";
	if (rw == "subway_entrance") return "subway";
	if (rw == "station" || rw == "halt") return "station";
	if (rw == "tram_stop" || hw == "bus_stop") return t["name"] ? "stop" : nullptr;
	// Stones for people who were murdered are no attraction (docs/city-plan.md).
	if (t["memorial"] == "stolperstein" || t["memorial:type"] == "stolperstein") return nullptr;
	if (!t["name"]) return nullptr;
	if (to.in({ "attraction", "museum", "viewpoint", "gallery", "artwork" }) || hi.in({ "castle", "monument", "memorial", "ruins", "citywalls", "city_gate", "railway_station" })) return "sight";
	return nullptr;
}
double direction(const Tags &t) {
	Str s = t["camera:direction"].or_(t["direction"]);
	const double d = parse_float(s);
	return std::isnan(d) ? -1 : d;
}
void write_hours(Writer &w, std::string_view text) {
	Hours h;
	w.key("hours");
	if (text.empty() || !parse_hours(text, h)) { w.null(); return; }
	w.open('[');
	for (const auto &d : h) { w.open('['); for (const auto &r : d) w.n(r[0]).n(r[1]); w.close(']'); }
	w.close(']');
}
// Tunnels, as mapped: tracks, ways for walking, and platforms as their middle line and half width.
void write_below(Writer &w, const Gen &g) {
	const Net &net = g.net;
	const double lim = net.half - 3;
	w.key("below").open('[');
	auto layer = [](const Tags &t) { double v = parse_float(t["layer"]); if (std::isnan(v)) v = parse_float(t["level"]); return std::isnan(v) || v >= 0 ? -1. : v; };
	auto put = [&](const char *kind, const std::vector<V2> &p, double r, const Tags &t, const std::vector<V2> *outline = nullptr) {
		w.open('{').kt("kind", kind).kn("r", r).kn("layer", layer(t)).key("p").open('[');
		for (const V2 &q : p) w.n(q.x).n(q.y);
		w.close(']');
		if (const Str n = t["name"]) w.kt("name", std::string(n));
		if (const Str n = t["railway"]) w.kt("cls", std::string(n));
		if (outline) { w.key("outline").open('['); for (const V2 &q : *outline) w.n(q.x).n(q.y); w.close(']'); }
		w.close('}');
	};
	for (const Way &q : net.osm->ways) {
		const Tags &t = q.tags;
		if (!is_tunnel(t)) continue;
		const Str rail = t["railway"], road = t["highway"];
		const bool track = rail.in({ "rail", "light_rail", "subway", "tram", "narrow_gauge" }), platform = rail == "platform" || t["public_transport"] == "platform";
		if (!track && !platform && !road.in({ "footway", "pedestrian", "steps", "corridor", "path", "cycleway" })) continue;
		std::vector<V2> p;
		for (const int64_t id : q.nodes) if (const Node *n = net.osm->nodes.find(id)) p.push_back(net.proj.forward(n->lat, n->lon));
		if (p.size() < 2) continue;
		if (platform || (road && q.nodes.front() == q.nodes.back() && p.size() > 3)) {
			// An area: between its two farthest corners.
			V2 a = p[0], b = p[0];
			double best = 0, area = 0;
			for (size_t i = 0; i < p.size(); i++) {
				const V2 &c = p[(i + 1) % p.size()];
				area += p[i].x * c.y - c.x * p[i].y;
				for (size_t j = i + 1; j < p.size(); j++) if (const double d = std::hypot(p[i].x - p[j].x, p[i].y - p[j].y); d > best) { best = d; a = p[i]; b = p[j]; }
			}
			if (best < 4 || std::fabs(a.x) > lim || std::fabs(a.y) > lim || std::fabs(b.x) > lim || std::fabs(b.y) > lim) continue;
			const bool ring = q.nodes.front() == q.nodes.back();
			put(platform ? "platform" : "foot", { a, b }, ring ? std::clamp(std::fabs(area) / 2 / best / 2 + 0.6, 1.6, 7.0) : 2.2, t, &p);
			continue;
		}
		std::vector<V2> run;
		auto flush = [&]() { if (run.size() > 1) put(track ? "rail" : "foot", run, track ? 2.7 : 1.7, t); run.clear(); };
		for (const V2 &c : p) { if (std::fabs(c.x) < lim && std::fabs(c.y) < lim) run.push_back(c); else flush(); }
		flush();
	}
	w.close(']');
	w.key("wells").open('[');
	for (const auto &q : g.out.wells) { w.open('{').kn("x", q.x).kn("y", q.y).kn("h", q.h).kn("yaw", q.yaw).kn("len", q.len).kn("wide", q.wide).kn("deep", q.deep); if (!q.name.empty()) w.kt("name", q.name); w.close('}'); }
	w.close(']');
}
} // namespace

std::string places_json(const Gen &g) {
	const Net &net = g.net;
	Writer w(1e2);
	w.open('{').kn("v", 1).key("list").open('[');
	auto put = [&](const Tags &t, double x, double y) {
		const char *k = kind_of(t);
		if (!k || std::fabs(x) > net.half || std::fabs(y) > net.half) return;
		w.open('{').kt("kind", k).kn("x", x).kn("y", y);
		if (const Str n = t["name"]) w.kt("name", std::string(n));
		const double d = direction(t);
		if (d >= 0) w.kn("dir", d);
		if (const double v = parse_float(t["maxspeed"]); v > 0) w.kn("limit", v);
		w.close('}');
	};
	for (auto &[id, n] : net.osm->nodes) if (!n.tags.v.empty()) { const V2 p = net.proj.forward(n.lat, n.lon); put(n.tags, p.x, p.y); }
	auto middle = [&](const Way &q, double &x, double &y) {
		int c = 0;
		x = y = 0;
		for (const int64_t id : q.nodes) if (const Node *n = net.osm->nodes.find(id)) { const V2 p = net.proj.forward(n->lat, n->lon); x += p.x; y += p.y; c++; }
		if (c) { x /= c; y /= c; }
		return c > 0;
	};
	double x, y;
	for (const Way &q : net.osm->ways) if (kind_of(q.tags) && middle(q, x, y)) put(q.tags, x, y);
	for (const Relation &r : net.osm->relations) if (kind_of(r.tags)) for (const Member &m : r.members) if (m.way) if (const Way *q = net.osm->way(m.ref)) if (middle(*q, x, y)) { put(r.tags, x, y); break; }
	w.close(']').key("shops").open('[');
	for (const ShopSign &s : g.out.shops) {
		w.open('{').kn("x", s.x).kn("y", s.y).kt("word", s.word);
		if (!s.name.empty()) w.kt("name", s.name);
		if (s.room > 0) w.kn("room", mround(s.room * 100) / 100);
		write_hours(w, s.hours);
		w.close('}');
	}
	w.close(']');
	write_below(w, g);
	return w.close('}').s;
}

} // namespace osmcore::gen
