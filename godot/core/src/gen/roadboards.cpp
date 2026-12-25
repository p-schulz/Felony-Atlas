// The big signs of motorways and trunk roads (option road_boards): announcements, beacons, the board
// with the arrows, a gantry over the lanes at the exit and the sign at its nose. Here: where they
// stand, what they say and what holds them. scripts/world/road_boards.gd paints the faces.
//
// Board.text: fields between "|": the kind (announce, ahead, exit, through, nose, beacon), then
//   m or t (motorway, trunk), r: road number, x: number of the junction, j: its name, d: metres,
//   n: a destination, q: a road that is reached, s:airport, a: arrow (left, right, down1 .. down5).
#include "kit.h"

namespace osmcore::gen {
namespace {
struct Travel { const Edge *e; bool to_end; };
struct On { double x, y, h; V2 d; const Edge *e; bool to_end; bool ok = false; };
bool link(const Edge &e) { return e.prof.cls.size() > 5 && e.prof.cls.compare(e.prof.cls.size() - 5, 5, "_link") == 0; }
bool big(const Edge &e) { return e.prof.cls == "motorway" || e.prof.cls == "trunk"; }
int lanes_of(const Travel &t) { return t.to_end ? t.e->prof.lanes_fwd : t.e->prof.lanes_bwd; }
const Tags &tags_of(const Travel &t) { return (t.to_end ? t.e->segs.back() : t.e->segs.front()).way->tags; }
std::vector<std::string> names(Str v, size_t most) {
	std::vector<std::string> out;
	if (!v) return out;
	for (std::string_view s : split(v, ';')) {
		std::string q(trim(s));
		for (char &c : q) if (c == '|') c = '/';
		if (!q.empty() && std::find(out.begin(), out.end(), q) == out.end() && out.size() < most) out.push_back(q);
	}
	return out;
}
// Of "A;B|A;B|C" what is over the first or the last lane.
std::string of_lane(Str v, bool last) { if (!v) return ""; const auto p = split(v, '|'); return std::string(last ? p.back() : p.front()); }
size_t letters(const std::string &s) { size_t n = 0; for (char c : s) n += (c & 0xC0) != 0x80; return n; }

struct Boards {
	Gen &g;
	const HeightFn &surface;
	const Graph &road;
	mutable SegmentGrid<const Edge *> all{ 30 };

	Boards(Gen &g, const HeightFn &s) : g(g), surface(s), road(g.net.road) { for (const Edge &e : road.edges) for (size_t k = 0; k + 1 < e.pts.size(); k++) all.insert(e.pts[k], e.pts[k + 1], &e); }
	bool inside(double x, double y) const { return std::fabs(x) < g.net.half - 2 && std::fabs(y) < g.net.half - 2; }
	std::vector<Travel> leaving(const Junction &j) const { std::vector<Travel> v; for (const End &x : j.ends) if (x.edge->L > 0 && lanes_of({ x.edge, x.at_start })) v.push_back({ x.edge, x.at_start }); return v; }
	std::vector<Travel> arriving(const Junction &j) const { std::vector<Travel> v; for (const End &x : j.ends) if (x.edge->L > 0 && lanes_of({ x.edge, !x.at_start })) v.push_back({ x.edge, !x.at_start }); return v; }
	const Junction *start_of(const Travel &t) const { return road.junctions.find(t.to_end ? t.e->a : t.e->b); }
	const Junction *end_of(const Travel &t) const { return road.junctions.find(t.to_end ? t.e->b : t.e->a); }
	static On spot(const Travel &t, double before_end) {
		const Edge &e = *t.e;
		const double s = std::clamp(t.to_end ? e.L - before_end : before_end, 0., e.L);
		const PtS q = point_at(e.pts, e.cum, s);
		const Pt &a = e.pts[q.seg], &b = e.pts[std::min(q.seg + 1, int(e.pts.size()) - 1)];
		V2 d = norm(b.x - a.x, b.y - a.y);
		if (!t.to_end) d = { -d.x, -d.y };
		return { q.x, q.y, q.h, d, &e, t.to_end, true };
	}
	// So many metres before the end of t, against the traffic.
	On upstream(Travel t, double dist) const {
		for (int i = 0; i < 60; i++) {
			if (dist <= t.e->L) return spot(t, dist);
			dist -= t.e->L;
			const Junction *j = start_of(t);
			if (!j) break;
			Travel best{ nullptr, false };
			for (const Travel &q : arriving(*j)) if (q.e != t.e && !link(*q.e) && big(*q.e) && (!best.e || q.e->prof.cls == t.e->prof.cls)) best = q;
			if (!best.e) break;
			t = best;
		}
		return {};
	}
	double side_width(const On &q, bool left) const { const Profile &p = q.e->prof; const bool l = left == q.to_end; return (l ? p.hwL : p.hwR); }
	bool under_bridge(double x, double y, double h, double r) const { for (auto *it : all.query(x, y, r)) { const Near c = closest_on_segment(x, y, it->a, it->b); if (jhypot(c.x - x, c.y - y) < r && jmax(it->a.h, it->b.h) > h + 3) return true; } return false; }
	bool on_road(double x, double y, double h, double pad) const {
		for (auto *it : all.query(x, y, 25)) {
			const Near c = closest_on_segment(x, y, it->a, it->b);
			const double w = (it->b.x - it->a.x) * (y - it->a.y) - (it->b.y - it->a.y) * (x - it->a.x) > 0 ? it->data->prof.hwL : it->data->prof.hwR;
			if (jhypot(c.x - x, c.y - y) < w + pad && std::fabs(it->a.h - h) < 4) return true;
		}
		return false;
	}
	void board(const On &q, double x, double y, double low, double w, double tall, const std::string &text, int f) {
		const Kit k{ g.ms, "pole", f };
		const V2 r{ -q.d.y, q.d.x };
		k.box("sign_back", x + q.d.x * 0.08, y + q.d.y * 0.08, r, w, 0.1, low, low + tall);
		g.out.boards.push_back({ x, y, low, fd::atan2(-q.d.y, -q.d.x), w, tall, text });
	}
	// Beside the road, on the side one leaves it.
	bool beside(const On &q, bool left, double w, double tall, double low, const std::string &text, int f) {
		if (!q.ok || q.e->prof.tunnel) return false;
		const V2 out = left ? V2{ -q.d.y, q.d.x } : V2{ q.d.y, -q.d.x };
		const double off = side_width(q, left) + 0.9 + w / 2;
		const double x = q.x + out.x * off, y = q.y + out.y * off;
		if (!inside(x, y) || !inside(x + out.x * w / 2, y + out.y * w / 2) || under_bridge(x, y, q.h, 5)) return false;
		for (double s : { -0.45, 0., 0.45 }) if (on_road(x + out.x * w * s, y + out.y * w * s, q.h, 0.25)) return false;
		const double z = q.h > surface(x, y) + 1.5 ? q.h : surface(x, y);
		const Kit k{ g.ms, "pole", f };
		for (double s : w > 1.5 ? std::vector<double>{ -0.32, 0.32 } : std::vector<double>{ 0. }) {
			const double px = x + out.x * w * s + q.d.x * 0.16, py = y + out.y * w * s + q.d.y * 0.16, r = w > 1.5 ? 0.11 : 0.05;
			k.tube("steel_light", px, py, r, r, surface(px, py) - 0.2, z + low + tall * 0.9, true, 8);
			g.out.points.insert(g.out.points.end(), { px, py, r + 0.05 });
		}
		board(q, x, y, z + low, w, tall, text, f);
		return true;
	}
	static double width_for(const std::vector<std::string> &rows, double letter, double least) { size_t n = 0; for (const std::string &s : rows) n = std::max(n, letters(s)); return std::clamp(double(n) * letter + 1.3, least, 8.5); }

	void exit(const Junction &J, const Travel &in, const Travel &on, const Travel &off) {
		const V2 a = spot(on, on.e->L - jmin(20, on.e->L)).d, b = spot(off, off.e->L - jmin(20, off.e->L)).d;
		if (a.x * b.x + a.y * b.y < 0.55) return;
		const bool left = a.x * b.y - a.y * b.x > 0, motor = in.e->prof.cls == "motorway";
		const Tags &ti = tags_of(in), &to = tags_of(on), &tx = tags_of({ off.e, !off.to_end });       // the first part of the exit
		const Tags none, &tj = J.tags ? *J.tags : none;
		const std::string cls = motor ? "m" : "t", ref(ti["ref"]);
		std::string x, j(tj["name"]);
		if (tj["highway"] == "motorway_junction") x = std::string(tj["ref"]);
		for (std::string *s : { &x, &j }) for (char &c : *s) if (c == '|') c = '/';
		// Where the exit leads: as mapped, or the first street with a name behind it.
		std::vector<std::string> dest = names(tx["destination"], 3), via = names(tx["destination:ref"], 2);
		if (dest.empty()) dest = names(tj["exit_to"], 3);
		if (dest.empty()) if (const std::string s = of_lane(ti["destination:lanes"], !left); !s.empty()) dest = names(Str(std::string_view(s)), 3);
		if (dest.empty() || via.empty()) {
			Travel t = off;
			for (int i = 0; i < 8; i++) {
				if (!link(*t.e)) {
					const Tags &q = tags_of(t);
					if (via.empty() && q["ref"]) via = names(q["ref"], 1);
					if (dest.empty() && q["name"]) dest = names(q["name"], 1);
					break;
				}
				const Junction *n = end_of(t);
				if (!n) break;
				Travel next{ nullptr, false };
				for (const Travel &q : leaving(*n)) if (q.e != t.e && (!next.e || (link(*next.e) && !link(*q.e)))) next = q;
				if (!next.e) break;
				t = next;
			}
		}
		if (j.empty() && !dest.empty()) j = dest[0];
		if (dest.empty() && !j.empty()) dest = { j };
		if (dest.empty() && x.empty() && via.empty()) return;
		std::vector<std::string> far = names(to["destination"], 3);
		if (far.empty()) far = names(ti["destination"], 3);
		if (far.empty()) if (const std::string s = of_lane(ti["destination:lanes"], left); !s.empty()) far = names(Str(std::string_view(s)), 3);
		far.erase(std::remove_if(far.begin(), far.end(), [&](const std::string &s) { return std::find(dest.begin(), dest.end(), s) != dest.end(); }), far.end());
		bool plane = tx["destination:symbol"].contains("airport");
		for (const std::string &s : dest) plane = plane || lower(s).find("flughafen") != s.npos || lower(s).find("airport") != s.npos;
		const int f = g.feat("traffic_sign", "road_board", { 'n', J.id, J.tags });
		const std::string side = left ? "left" : "right", head = "|" + cls + (ref.empty() ? "" : "|r:" + std::string(names(Str(std::string_view(ref)), 1)[0])) + (x.empty() ? "" : "|x:" + x);
		auto rows = [](const std::vector<std::string> &v, const char *k) { std::string s; for (const std::string &q : v) s += std::string("|") + k + ":" + q; return s; };
		// "In 1000 m".
		for (int d : { 1000, 500 }) if (!j.empty()) beside(upstream(in, d), left, width_for({ j }, 0.36, 4), 2.9, 1.7, "announce" + head + "|j:" + j + "|d:" + std::to_string(d), f);
		if (motor) for (int i = 3; i >= 1; i--) for (bool l : { left, !left }) { if (l != left && i != 3) continue; beside(upstream(in, 100. * i), l, 0.55, 1.35, 0.7, "beacon|" + cls + "|d:" + std::to_string(i) + "|a:" + (l ? "left" : "right") + (i == 3 && !x.empty() ? "|x:" + x : ""), f); }
		// The board with arrows: straight on above, off below.
		std::vector<std::string> longest = far;
		longest.insert(longest.end(), dest.begin(), dest.end());
		const double wa = width_for(longest, 0.38, 4.2) + 0.7, ta = 1.5 + 0.62 * double(jmax(1, double(far.size())) + dest.size()) + 0.5;
		for (double d : { 250., 170., 120. }) if (beside(upstream(in, d), left, wa, ta, 1.7, "ahead" + head + "|a:" + side + rows(far, "n") + rows(via, "q") + rows(dest, "e") + (plane ? "|s:airport" : ""), f)) break;
		// "Exit", where the ways part.
		{
			const On m = spot(on, jmax(0, on.e->L - 24)), q = spot(off, jmax(0, off.e->L - 24));
			const double cx = (m.x + q.x) / 2, cy = (m.y + q.y) / 2;
			for (double s = 0; s < 26; s += 4) {
				const double X = cx + a.x * s, Y = cy + a.y * s;
				if (!inside(X, Y) || on_road(X, Y, m.h, 0.9) || std::fabs(m.h - surface(X, Y)) > 2) continue;
				const double z = surface(X, Y);
				On o = m;
				o.d = norm(a.x + b.x, a.y + b.y);
				Kit{ g.ms, "pole", f }.tube("steel_light", X + o.d.x * 0.16, Y + o.d.y * 0.16, 0.07, 0.07, z - 0.2, z + 2.4, true, 8);
				g.out.points.insert(g.out.points.end(), { X, Y, 0.1 });
				board(o, X, Y, z + 1.4, 2.5, 1.0, "nose|" + cls + "|a:" + side, f);
				break;
			}
		}
		gantry(in, left, cls, head, far, via, dest, side, plane, f);
	}
	// Two boards over the lanes shortly before the exit.
	void gantry(const Travel &in, bool left, const std::string &cls, const std::string &head, const std::vector<std::string> &far, const std::vector<std::string> &via, const std::vector<std::string> &dest, const std::string &side, bool plane, int f) {
		for (double d : { 35., 55., 20. }) {
			const On q = upstream(in, d);
			if (!q.ok || q.e->prof.tunnel || q.e->prof.bridge || !inside(q.x, q.y) || under_bridge(q.x, q.y, q.h, 14)) continue;
			const V2 out = left ? V2{ -q.d.y, q.d.x } : V2{ q.d.y, -q.d.x };
			const double wo = side_width(q, left), wi = side_width(q, !left), po = wo + 1.6, pi = wi + 1.2;
			auto at = [&](double s, double z, double b = 0) { return pt(q.x + out.x * s + q.d.x * b, q.y + out.y * s + q.d.y * b, q.h + z); };
			const Pt A = at(po, 0), B = at(-pi, 0);
			if (!inside(A.x, A.y) || !inside(B.x, B.y) || on_road(A.x, A.y, q.h, 0.3) || on_road(B.x, B.y, q.h, 0.3)) continue;
			std::vector<std::string> fa = far, de = dest;
			if (fa.size() > 2) fa.resize(2);
			if (de.size() > 2) de.resize(2);
			const double span = wo + wi, ex = std::clamp(width_for(de, 0.36, 3.4), 3.4, jmax(3.4, span * 0.55)), th = jmin(width_for(fa, 0.36, 3.6), jmax(3, span - ex + 1.5)), tall = 1.3 + 0.62 * double(std::max(fa.size(), de.size())) + 0.7, low = 5.4;
			const Kit k{ g.ms, "pole", f };
			for (const Pt &p : { A, B }) {
				const double z = surface(p.x, p.y);
				k.box("concrete", p.x, p.y, q.d, 1.2, 1.2, z - 0.2, z + 0.35); k.tube("steel_light", p.x, p.y, 0.24, 0.2, z, q.h + low + tall * 0.75, true, 10);
				g.out.points.insert(g.out.points.end(), { p.x, p.y, 0.5 });
			}
			for (double z : { 0.25, 0.75 }) for (double b : { 0.25, 0.65 }) k.rod("steel_light", at(po, low + tall * z, b), at(-pi, low + tall * z, b), 0.12);
			for (double s = -pi; s < po - 0.9; s += 1.8) { k.rod("steel_light", at(s, low + tall * 0.25, 0.25), at(s + 0.9, low + tall * 0.75, 0.25), 0.07, 3); k.rod("steel_light", at(s + 0.9, low + tall * 0.75, 0.25), at(s + 1.8, low + tall * 0.25, 0.25), 0.07, 3); }
			const double lane = q.e->prof.lanes > 0 ? q.e->prof.travel / q.e->prof.lanes : 3.6;
			const Pt E = at(jmin(po - ex / 2 + 0.4, wo - jmax(q.e->prof.shoulderL, q.e->prof.shoulderR) - lane / 2 + 0.6), 0), F = at(-wi + th / 2 + jmax(0, (span - ex - th) / 2), 0);
			auto rows = [](const std::vector<std::string> &v, const char *k_) { std::string s; for (const std::string &n : v) s += std::string("|") + k_ + ":" + n; return s; };
			board(q, E.x, E.y, q.h + low, ex, tall, "exit" + head + "|a:" + side + rows(via, "q") + rows(de, "n") + (plane ? "|s:airport" : ""), f);
			if (jhypot(E.x - F.x, E.y - F.y) > (ex + th) / 2 + 0.2 && !(fa.empty() && head.find("|r:") == head.npos)) board(q, F.x, F.y, q.h + low, th, tall, "through" + head + "|a:down" + std::to_string(std::clamp(lanes_of({ q.e, q.to_end }) - 1, 1, 4)) + rows(fa, "n"), f);
			// Lamps shine up at them.
			for (const Pt &p : { E, F }) g.out.work_lights.insert(g.out.work_lights.end(), { p.x - q.d.x * 0.9, p.y - q.d.y * 0.9, q.h + low - 0.25, 0. });
			break;
		}
		(void)cls;
	}
};
} // namespace

void emit_road_boards(Gen &g, const HeightFn &surface) {
	Boards b(g, surface);
	for (auto &[id, j] : g.net.road.junctions) {
		if (j.ends.size() != 3) continue;
		const std::vector<Travel> in = b.arriving(j), out = b.leaving(j);
		if (in.size() != 1 || out.size() != 2 || !big(*in[0].e) || link(*out[0].e) == link(*out[1].e)) continue;
		const Travel &on = link(*out[0].e) ? out[1] : out[0], &off = link(*out[0].e) ? out[0] : out[1];
		if (big(*on.e)) b.exit(j, in[0], on, off);
	}
}
} // namespace osmcore::gen
