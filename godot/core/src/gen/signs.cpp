// Traffic signs (signs.js): mapped traffic_sign nodes, plus signs implied by the network:
// stop and give-way at their lines, speed limits where they change, no entry at the end of
// oneway streets, and pedestrian crossing signs at zebras.
#include <cstring>

#include "region.h"

namespace osmcore::gen {
namespace {
enum Shape { Octagon, TriDown, Circle, Rect, Diamond, TriUp };
struct Plate { const char *type; Shape shape; double w, h; };
const Plate PLATE[] = {
	{ "stop", Octagon, 0.75, 0.75 }, { "give_way", TriDown, 0.9, 0.78 }, { "speed", Circle, 0.6, 0.6 }, { "speedus", Rect, 0.6, 0.75 }, { "no_entry", Circle, 0.6, 0.6 }, { "prohibit", Circle, 0.6, 0.6 },
	{ "no_parking", Circle, 0.6, 0.6 }, { "mandatory", Circle, 0.6, 0.6 }, { "crossing", Rect, 0.6, 0.6 }, { "priority", Diamond, 0.6, 0.6 }, { "warning", TriUp, 0.9, 0.78 }, { "one_way", Rect, 0.8, 0.4 },
	{ "city_limit", Rect, 1.2, 0.6 }, { "info", Rect, 0.6, 0.6 },
	// Those of a region carry its prefix (tools/paint-signs.py).
	{ "us_give_way", TriDown, 0.9, 0.9 }, { "us_warning", Diamond, 0.9, 0.9 }, { "us_crossing", Diamond, 0.9, 0.9 }, { "us_no_entry", Rect, 0.75, 0.75 }, { "us_no_parking", Rect, 0.5, 0.5 }, { "us_prohibit", Rect, 0.6, 0.6 },
	{ "us_mandatory", Rect, 0.6, 0.6 }, { "us_one_way", Rect, 0.9, 0.34 }, { "us_one_way_left", Rect, 0.9, 0.34 }, { "speedca", Rect, 0.6, 0.75 },
	{ "qc_stop", Octagon, 0.75, 0.75 }, { "qc_give_way", TriDown, 0.9, 0.9 }, { "qc_no_entry", Rect, 0.75, 0.75 }, { "qc_one_way", Rect, 0.9, 0.34 }, { "qc_one_way_left", Rect, 0.9, 0.34 },
	{ "gb_give_way", TriDown, 0.9, 0.78 }, { "gb_one_way", Rect, 0.45, 0.67 }, { "fr_one_way", Rect, 0.6, 0.6 }, { "fr_city_limit", Rect, 1.2, 0.6 }, { "eu_city_limit", Rect, 1.2, 0.6 },
	{ "it_one_way", Rect, 1.0, 0.375 }, { "it_one_way_left", Rect, 1.0, 0.375 }, { "es_one_way", Rect, 0.9, 0.34 }, { "es_one_way_left", Rect, 0.9, 0.34 },
	{ "se_prohibit", Circle, 0.6, 0.6 }, { "se_no_entry", Circle, 0.6, 0.6 }, { "se_warning", TriUp, 0.9, 0.78 }, { "se_give_way", TriDown, 0.9, 0.78 }, { "se_speed", Circle, 0.6, 0.6 },
};
bool known(std::string_view t) { for (const Plate &p : PLATE) if (t == p.type) return true; return false; }
const Plate &plate_of(std::string_view t) { for (const Plate &p : PLATE) if (t == p.type) return p; return PLATE[13]; }
// Outline in the plate's own coordinates: right, up.
std::vector<V2> outline(const Plate &p) {
	const double w = p.w / 2, h = p.h / 2;
	std::vector<V2> out;
	switch (p.shape) {
		case Octagon: for (int k = 0; k < 8; k++) { const double a = PI / 8 + (k * PI) / 4; out.push_back({ fd::cos(a) * w / fd::cos(PI / 8), fd::sin(a) * h / fd::cos(PI / 8) }); } return out;
		case Circle: for (int k = 0; k < 20; k++) { const double a = (k / 20.0) * PI * 2; out.push_back({ fd::cos(a) * w, fd::sin(a) * h }); } return out;
		case TriDown: return { { w, h }, { 0, -h }, { -w, h } };
		case TriUp: return { { -w, -h }, { w, -h }, { 0, h } };
		case Diamond: return { { 0, -h }, { w, 0 }, { 0, h }, { -w, 0 } };
		default: return { { -w, -h }, { w, -h }, { w, h }, { -w, h } };
	}
}
bool digit(char c) { return c >= '0' && c <= '9'; }
bool word_char(char c) { return digit(c) || c == '_' || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z'); }
// Does a code (at the start or after a colon) satisfy the test?
template <class F>
bool code(std::string_view s, F test) { for (size_t i = 0; i <= s.size(); i++) if ((i == 0 || s[i - 1] == ':') && test(s.substr(i))) return true; return false; }
// Three digits and then no further letter or digit; -1 if not.
int number3(std::string_view r) { return r.size() >= 3 && digit(r[0]) && digit(r[1]) && digit(r[2]) && (r.size() == 3 || !word_char(r[3])) ? (r[0] - '0') * 100 + (r[1] - '0') * 10 + r[2] - '0' : -1; }
struct Sign { std::string type; double value = -1; };

// Vienna-convention codes (DE:..., AT:...), plain names and maxspeed.
std::vector<Sign> parse_sign(std::string_view v, const Tags &tags) {
	std::vector<Sign> out;
	std::string text(v);
	for (char &c : text) if (c == ',') c = ';';
	for (auto raw : split(text, ';')) {
		const std::string_view s = trim(raw);
		if (s.empty() || s == "none") continue;
		const std::string l = lower(s);
		auto starts = [](std::string_view r, std::string_view p) { return r.substr(0, p.size()) == p; };
		auto ends = [&](std::string_view p) { return l.size() >= p.size() && l.compare(l.size() - p.size(), p.size(), p) == 0; };
		auto is = [&](const char *c) { return code(s, [&](std::string_view r) { return r == c; }); };
		auto has = [&](const char *p) { return l.find(p) != l.npos; };
		double value = -1;
		code(s, [&](std::string_view r) {
			if (!starts(r, "274")) return false;
			size_t i = 3;
			if (i < r.size() && r[i] == '-') { size_t j = i + 1; while (j < r.size() && digit(r[j])) j++; if (j == i + 1) return false; i = j; }
			if (i >= r.size() || r[i] != '[') return false;
			size_t j = ++i;
			while (j < r.size() && digit(r[j])) j++;
			if (j == i || j >= r.size() || r[j] != ']') return false;
			value = js_number(r.substr(i, j - i));
			return true;
		});
		for (size_t p = l.find("maxspeed"); value < 0 && p != l.npos; p = l.find("maxspeed", p + 1)) {
			size_t i = p + 8;
			if (i < l.size() && l[i] == '[') i++;
			size_t j = i;
			while (j < l.size() && digit(l[j])) j++;
			if (j > i) value = js_number(std::string_view(l).substr(i, j - i));
		}
		if (value >= 0) { out.push_back({ "speed", value }); continue; }
		if (s == "maxspeed" || (s.size() >= 4 && s.substr(s.size() - 4) == ":274")) if (parse_length(tags["maxspeed"]).value_or(0) != 0) { out.push_back({ "speed", mround(parse_float(tags["maxspeed"])) }); continue; }
		const char *t = "info";
		if (is("206") || l == "stop" || ends(":r1-1")) t = "stop";
		else if (is("205") || l == "give_way" || ends(":r1-2")) t = "give_way";
		else if (is("267") || has("no_entry")) t = "no_entry";
		else if (is("350") || is("351") || has("crossing")) t = "crossing";
		else if (is("306") || has("priority_road")) t = "priority";
		else if (code(s, [&](std::string_view r) { return starts(r, "220"); }) || has("one_way") || has("oneway")) t = "one_way";
		else if (code(s, [&](std::string_view r) { return starts(r, "310") || starts(r, "311"); }) || has("city_limit")) t = "city_limit";
		else if (code(s, [&](std::string_view r) { return r.size() >= 3 && starts(r, "28") && r[2] >= '3' && r[2] <= '6'; }) || has("no_parking") || has("no_stopping")) t = "no_parking";
		else if (code(s, [&](std::string_view r) { const int n = number3(r); return n == 209 || (n >= 210 && n <= 222) || (n >= 230 && n <= 249); }) || has("roundabout")) t = "mandatory";
		else if (code(s, [&](std::string_view r) { return number3(r) / 100 == 1; }) || has("hazard") || has("warning")) t = "warning";
		else if (code(s, [&](std::string_view r) { return number3(r) / 100 == 2; })) t = "prohibit";
		out.push_back({ t });
	}
	if (out.size() > 2) out.resize(2);
	return out;
}
struct Speed { double v = -1; bool mph = false; explicit operator bool() const { return v >= 0; } };
Speed kmh(Str t) {
	const std::string_view s = trim(t);
	size_t i = 0;
	while (i < s.size() && digit(s[i])) i++;
	if (!i) return {};
	const std::string_view rest = trim(s.substr(i));
	if (!rest.empty() && rest != "mph") return {};
	return { js_number(s.substr(0, i)), !rest.empty() };
}
double bearing(Str v) {                         // NaN: none
	if (!v.has()) return NAN;
	const std::string s = upper(trim(v));
	static const char *const COMPASS[] = { "N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW" };
	for (int i = 0; i < 16; i++) if (s == COMPASS[i]) return i * 22.5;
	return !s.empty() && (digit(s[0]) || (s[0] == '-' && s.size() > 1 && digit(s[1]))) ? parse_float(s) : NAN;
}
// Convex plate polygon, wound so that it faces along F.
void plate(MeshBuf &buf, const Pts &pts, const std::vector<Span> &uv, V2 F, int f) {
	std::vector<int> ids;
	for (size_t i = 0; i < pts.size(); i++) ids.push_back(buf.v(pts[i].x, pts[i].y, pts[i].h, uv[i].first, uv[i].second));
	const double *P = buf.pos.data();
	for (size_t i = 1; i + 1 < ids.size(); i++) {
		const int a = ids[0], b = ids[i], c = ids[i + 1];
		const double ux = P[b * 3] - P[a * 3], uy = P[b * 3 + 1] - P[a * 3 + 1], uz = P[b * 3 + 2] - P[a * 3 + 2], vx = P[c * 3] - P[a * 3], vy = P[c * 3 + 1] - P[a * 3 + 1], vz = P[c * 3 + 2] - P[a * 3 + 2];
		if ((uy * vz - uz * vy) * F.x - (ux * vy - uy * vx) * F.y >= 0) buf.t(a, b, c, f); else buf.t(a, c, b, f);
	}
}
} // namespace

void emit_signs(Gen &g, const HeightFn &surface) {
	Net &net = g.net;
	Graph &road = net.road;
	const bool lh = g.style.left_hand;
	const double half = net.half;
	struct Placed { std::string type; double x, y; };
	std::vector<Placed> placed;

	// Post plus double-sided plate facing F (toward the traffic that reads it).
	const std::string signs = g.region ? g.region->signs : "";
	auto own = [&](const std::string &kind) { for (auto p : split(signs, ' ')) if (const std::string t = std::string(p) + "_" + kind; known(t)) return t; return kind; };
	auto sign = [&](const std::string &kind, double value, double x, double y, V2 F, int f, int slot = 0) {      // slot -1: the back of the last one
		const std::string type = own(kind);
		// Off any carriageway (a roadside next to a parallel road, or mapped loosely).
		if (g.to_curb && !g.to_curb(x, y, 0.5)) return;
		if (g.o.rail_tunnels && over_pit(g, x, y)) return;
		if (std::fabs(x) > half - 0.3 || std::fabs(y) > half - 0.3) return;
		const Plate &P = plate_of(type);
		const double base = surface(x, y);
		const V2 R{ -F.y, F.x };
		const double top = base + 2.3 + P.h / 2 - std::max(slot, 0) * (P.h + 0.08), cy = top - P.h / 2;
		MeshBuf &front = g.ms.get("traffic_sign", "sign_" + type + (value >= 0 ? "_" + num_str(value) : "")), &back = g.ms.get("traffic_sign", "sign_back");
		Pts a, b;
		std::vector<Span> ua, ub;
		for (const V2 &q : outline(P)) {
			a.push_back(pt(x + R.x * q.x + F.x * 0.05, y + R.y * q.x + F.y * 0.05, cy + q.y)); ua.push_back({ 0.5 + q.x / P.w, 0.5 + q.y / P.h });
			b.push_back(pt(x + R.x * q.x + F.x * 0.03, y + R.y * q.x + F.y * 0.03, cy + q.y)); ub.push_back({ 0, 0 });
		}
		plate(front, a, ua, F, f);
		plate(back, b, ub, { -F.x, -F.y }, f);
		if (slot == 0) {
			MeshBuf &pole = g.ms.get("pole", "pole_metal");
			Pt ring[6];
			for (int k = 0; k < 6; k++) { const double w = (k / 6.0) * PI * 2; ring[k] = pt(x + fd::cos(w) * 0.035, y + fd::sin(w) * 0.035); }
			for (int k = 0; k < 6; k++) {
				const Pt &p = ring[k], &q = ring[(k + 1) % 6];
				pole.face({ at_h(p, base - 0.1), at_h(q, base - 0.1), at_h(q, top - 0.02), at_h(p, top - 0.02) }, pt((p.x + q.x) / 2 - x, (p.y + q.y) / 2 - y, 0), f);
			}
			g.out.points.insert(g.out.points.end(), { x, y, 0.08 });
			g.out.knock.push_back({ x, y, base, top - base, "sign", f });
		}
		placed.push_back({ kind, x, y });
	};
	auto near = [&](std::string_view type, double x, double y, double r) { for (const Placed &p : placed) if (p.type == type && jhypot(p.x - x, p.y - y) < r) return true; return false; };

	// Roadside spot for traffic travelling along edge e at arclength s.
	struct Spot2 { double x, y; V2 F; };
	auto roadside = [&](const Edge &e, double s, bool to_end, bool other_side = false) {
		const PtS q = point_at(e.pts, e.cum, jmax(0, jmin(e.L, s)));
		const Pt &a = e.pts[q.seg], &b = e.pts[std::min(q.seg + 1, int(e.pts.size()) - 1)];
		const V2 t = norm(b.x - a.x, b.y - a.y), d = to_end ? t : V2{ -t.x, -t.y };
		const V2 side = lh == other_side ? V2{ d.y, -d.x } : V2{ -d.y, d.x };       // the side traffic keeps to
		const bool left = side.x * -t.y + side.y * t.x > 0;
		const Profile &p = e.prof;
		const Walk &sw = left ? p.left : p.right;
		const double off = (left ? p.hwL : p.hwR) + (sw.has ? jmin(0.5, sw.width / 2) : 0.7);
		return Spot2{ q.x + side.x * off, q.y + side.y * off, { -d.x, -d.y } };
	};
	auto end_of = [&](const Edge &e, bool at_start) -> const End * {
		const Junction *j = road.junctions.find(at_start ? e.a : e.b);
		if (j) for (const End &x : j->ends) if (x.edge == &e && x.at_start == at_start) return &x;
		return nullptr;
	};
	auto lanes = [](const Edge &e, bool to_end) { return to_end ? e.prof.lanes_fwd : e.prof.lanes_bwd; };
	struct At { const Edge *e; int k; };
	std::unordered_map<int64_t, At> node_edge;
	for (const Edge &e : road.edges) if (!e.prof.tunnel) for (size_t k = 0; k < e.pts.size(); k++) if (e.pts[k].id > 0) node_edge.try_emplace(e.pts[k].id, At{ &e, int(k) });

	// ---------- mapped signs ----------
	for (auto &[id, n] : net.osm->nodes) {
		const Tags &t = n.tags;
		if (t.v.empty() || !t["traffic_sign"]) continue;
		const std::vector<Sign> list = parse_sign(t["traffic_sign"], t);
		if (list.empty()) continue;
		const int f = g.feat("traffic_sign", list[0].type, 0, &t);
		auto it = node_edge.find(id);
		if (it != node_edge.end()) {
			// On a road: per direction (forward / backward along the way, both if untagged).
			const Edge &e = *it->second.e;
			const int k = it->second.k;
			const EdgeSeg &seg = e.segs[std::min(size_t(k), e.segs.size() - 1)];
			const Str dir = t["traffic_sign:direction"].or_(t["direction"]);
			std::vector<bool> dirs{ true, false };
			if (dir == "forward") dirs = { seg.fwd }; else if (dir == "backward") dirs = { !seg.fwd };
			for (bool to_end : dirs) {
				if (!lanes(e, to_end)) continue;
				const Spot2 r = roadside(e, e.cum[k], to_end);
				for (size_t i = 0; i < list.size(); i++) sign(list[i].type, list[i].value, r.x, r.y, r.F, f, int(i));
			}
			continue;
		}
		const V2 p = net.proj.forward(n.lat, n.lon);
		V2 F{ 0, -1 };
		const double b = bearing(t["direction"]);
		if (std::isfinite(b)) F = { fd::sin((b * PI) / 180), fd::cos((b * PI) / 180) };
		else {
			// Face the traffic on the nearest road that passes the sign on the driving side.
			double bd = 25;
			for (const Edge &e : road.edges) if (!e.prof.tunnel) for (size_t i = 0; i + 1 < e.pts.size(); i++) {
				const Pt &a = e.pts[i], &c = e.pts[i + 1];
				const double dx = c.x - a.x, dy = c.y - a.y;
				double l2 = dx * dx + dy * dy;
				if (l2 == 0) l2 = 1;
				const double u = jmax(0, jmin(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / l2)), d = jhypot(a.x + dx * u - p.x, a.y + dy * u - p.y);
				if (d >= bd) continue;
				bd = d;
				const V2 q = norm(dx, dy);
				const bool right = q.x * (p.y - a.y - dy * u) - q.y * (p.x - a.x - dx * u) < 0;
				F = right != lh ? V2{ -q.x, -q.y } : q;
			}
		}
		for (size_t i = 0; i < list.size(); i++) sign(list[i].type, list[i].value, p.x, p.y, F, f, int(i));
	}
	// ---------- stop and give-way signs at their lines ----------
	for (const Edge &e : road.edges) if (!e.prof.tunnel) for (const ControlLine &l : e.ctl.lines) {
		if (l.src != "stop" && l.src != "give_way") continue;
		const Spot2 r = roadside(e, l.s, l.to_end);
		if (!near(l.src, r.x, r.y, 12)) sign(l.src, -1, r.x, r.y, r.F, g.feat("traffic_sign", l.src, e.way_ids[0]));
	}
	// ---------- speed limits where they change ----------
	auto speed_of = [&](const EdgeSeg &seg, bool to_end) { const Tags &t = seg.way->tags; return kmh(t[seg.fwd == to_end ? "maxspeed:forward" : "maxspeed:backward"].or_(t["maxspeed"])); };
	auto edge_speed = [&](const Edge &e, bool to_end, bool at_start) { return speed_of(at_start == to_end ? e.segs.front() : e.segs.back(), to_end); };
	auto post = [&](const Edge &e, double s, bool to_end, Speed v, int64_t way) {
		const Spot2 r = roadside(e, s, to_end);
		const char *type = g.region && !v.mph && g.o.country == "ca" ? "speedca" : g.style.us ? "speedus" : "speed";
		if (!near(type, r.x, r.y, 15)) sign(type, v.v, r.x, r.y, r.F, g.feat("traffic_sign", type, way));
	};
	for (const Edge &e : road.edges) if (!e.prof.tunnel) for (bool to_end : { true, false }) {
		if (!lanes(e, to_end)) continue;
		const Speed v = edge_speed(e, to_end, to_end);
		if (!v) continue;
		const End *end = end_of(e, to_end);
		const Junction *J = road.junctions.find(to_end ? e.a : e.b);
		if (!end || !J || J->ends.size() < 2) continue;
		// The straightest arriving arm is the road this traffic comes from.
		const End *up = nullptr;
		double best = fd::cos((50 * PI) / 180);
		for (const End &x : J->ends) {
			if (&x == end || !x.solved || !end->solved || !lanes(*x.edge, !x.at_start)) continue;
			const double c = -(x.dir.x * end->dir.x + x.dir.y * end->dir.y);
			if (c > best) { best = c; up = &x; }
		}
		const Speed vup = up ? edge_speed(*up->edge, !up->at_start, up->at_start) : Speed();
		if (vup ? vup.v == v.v : v.v == (v.mph ? 25 : 50)) continue;
		const End *far = end_of(e, !to_end);
		if (e.L - end->trim - (far ? far->trim : 0) < 18) continue;
		const double s = end->trim + 10;
		post(e, to_end ? s : e.L - s, to_end, v, e.way_ids[0]);
	}
	// Changes inside an edge, where one way ends and the next begins.
	for (const Edge &e : road.edges) if (!e.prof.tunnel) for (size_t k = 1; k < e.segs.size(); k++) {
		const EdgeSeg &A = e.segs[k - 1], &B = e.segs[k];
		if (A.way == B.way) continue;
		for (bool to_end : { true, false }) {
			if (!lanes(e, to_end)) continue;
			const EdgeSeg &from = to_end ? A : B, &to = to_end ? B : A;
			const Speed v = speed_of(to, to_end), vup = speed_of(from, to_end);
			if (!v || (vup && vup.v == v.v) || (!vup && v.v == (v.mph ? 25 : 50))) continue;
			const double s = e.cum[k] + (to_end ? 6 : -6);
			if (s < 3 || s > e.L - 3) continue;
			post(e, s, to_end, v, to.way->id);
		}
	}
	// ---------- no entry where a oneway street ends at a junction ----------
	for (const Edge &e : road.edges) {
		const Profile &p = e.prof;
		if (p.tunnel) continue;
		const Str jn = e.way->tags["junction"], cls(p.cls);
		if (!p.oneway || jn.contains("roundabout") || jn.contains("circular") || cls.contains("motorway") || cls.contains("trunk")) continue;
		const bool to_end = p.lanes_fwd > 0;
		const End *end = end_of(e, !to_end);        // where the traffic leaves the edge
		const Junction *K = road.junctions.find(to_end ? e.b : e.a);
		if (!end || !K || K->ends.size() < 3 || e.L - end->trim < 8) continue;
		const double s = to_end ? e.L - end->trim - 1.5 : end->trim + 1.5;
		const int f = g.feat("traffic_sign", "no_entry", e.way_ids[0]);
		// Wrong-way drivers would come out of the junction: the signs face them, on both sides.
		for (bool other : { false, true }) { const Spot2 r = roadside(e, s, !to_end, other); if (!near("no_entry", r.x, r.y, 4)) sign("no_entry", -1, r.x, r.y, r.F, f); }
	}
	// ---------- one way, for those who would cross it: where the region has such signs ----------
	if (own("one_way") != "one_way") for (const Edge &e : road.edges) {
		const Profile &p = e.prof;
		if (p.tunnel || !p.oneway || !Str(p.cls).in({ "residential", "unclassified", "tertiary", "secondary", "primary" }) || e.way->tags["junction"]) continue;
		const bool to_end = p.lanes_fwd > 0;
		for (bool first : { true, false }) {
			const bool at_start = first == to_end;
			const End *end = end_of(e, at_start);
			const Junction *K = road.junctions.find(at_start ? e.a : e.b);
			if (!end || !K || K->ends.size() < 3 || e.L - end->trim < 12) continue;
			if (own("one_way_left") == "one_way_left") {       // a plate for those who turn into it
				if (!first) continue;
				const Spot2 r = roadside(e, at_start ? end->trim + 1.5 : e.L - end->trim - 1.5, to_end);
				if (!near("one_way", r.x, r.y, 6)) sign("one_way", -1, r.x, r.y, r.F, g.feat("traffic_sign", "one_way", e.way_ids[0]));
				continue;
			}
			const double s = at_start ? end->trim + 0.7 : e.L - end->trim - 0.7;
			const Spot2 r = roadside(e, s, to_end, !first);
			if (near("one_way", r.x, r.y, 6)) continue;
			// It lies along the street; on either face the arrow shows where the traffic goes.
			const V2 go{ -r.F.x, -r.F.y }, side{ -go.y, go.x };
			const int f = g.feat("traffic_sign", "one_way", e.way_ids[0]);
			sign("one_way", -1, r.x, r.y, { go.y, -go.x }, f); sign("one_way_left", -1, r.x, r.y, side, f, -1);
		}
	}
	// ---------- pedestrian crossing signs at zebras ----------
	std::vector<int64_t> zebras;
	for (const Crossing &c : net.crossings) if (c.style == "zebra" && !c.way->tags["crossing"].contains("traffic_signals")) for (const Pt &q : c.pts) if (net.road_info.has(q.id)) zebras.push_back(q.id);
	for (const CrossingNode &c : net.crossing_nodes) if (c.style == "zebra" && !tag(c.tags, "crossing").contains("traffic_signals")) zebras.push_back(c.id);
	for (int64_t id : zebras) {
		auto it = node_edge.find(id);
		if (it == node_edge.end()) continue;
		const Edge &e = *it->second.e;
		const int f = g.feat("traffic_sign", "crossing", e.way_ids[0]);
		for (bool to_end : { true, false }) {
			if (!lanes(e, to_end)) continue;
			Spot2 r = roadside(e, e.cum[it->second.k] + (to_end ? -2.2 : 2.2), to_end);
			if (g.region && g.region->beacons) {
				if (near("crossing", r.x, r.y, 4) || (g.to_curb && !g.to_curb(r.x, r.y, 0.4)) || jmax(std::fabs(r.x), std::fabs(r.y)) > half - 1) continue;
				const Kit k{ g.ms, "pole", f };
				const double z = surface(r.x, r.y);
				for (int i = 0; i < 8; i++) k.tube(i & 1 ? "paint_white" : "paint_black", r.x, r.y, 0.05, 0.05, z + (i ? i * 0.32 : -0.1), z + (i + 1) * 0.32, i == 7, 8);
				k.lathe("beacon", r.x, r.y, { { 0.06, z + 2.56 }, { 0.15, z + 2.64 }, { 0.19, z + 2.76 }, { 0.15, z + 2.88 }, { 0.02, z + 2.95 } }, 10);
				placed.push_back({ "crossing", r.x, r.y }); g.out.points.insert(g.out.points.end(), { r.x, r.y, 0.1 });
				g.out.knock.push_back({ r.x, r.y, z, 2.95, "sign", f });
				continue;
			}
			if (!near("crossing", r.x, r.y, 6)) sign("crossing", -1, r.x, r.y, r.F, f);
		}
	}
}

} // namespace osmcore::gen
