// Stadiums and indoor arenas (option works). What the map calls a stadium is rarely more than an outline and a
// few slabs: here stands grow where those slabs are, with rows that rise away from the pitch, a roof, floodlights and a
// scoreboard, as the country builds them (regions/*.json, "arena"). Halls without a pitch get a drum, glass
// below and a light vaulted roof.
#include <algorithm>

#include "kit.h"
#include "region.h"

namespace osmcore::gen {
namespace {
const double ROW = 1.0;                         // m, depth of a row
const int SEATS[][2] = { { 11, 27 }, { 2, 27 }, { 7, 27 }, { 19, 1 }, { 2, 19 }, { 1, 16 }, { 3, 11 }, { 12, 27 } };        // colours of the club: materials.gd, PALETTE

double area_of(const Pts &p) { return std::fabs(polygon_area(p)); }
Pt middle(const Pts &p) { Pt c; for (const Pt &q : p) { c.x += q.x / double(p.size()); c.y += q.y / double(p.size()); } return c; }
bool named_arena(const Tags &t) { std::string s(t["name"]); for (char &c : s) c = char(std::tolower((unsigned char)c)); return s.find("arena") != std::string::npos; }
bool hall_like(const Tags &t) {
	return Str(t["building"]).in({ "stadium", "arena", "sports_hall", "sports_centre" }) || t["leisure"].in({ "stadium", "sports_hall", "sports_centre", "ice_rink" }) || named_arena(t);
}
bool of_stand(const Footprint &fp) {
	const Tags &t = *fp.tags;
	return t["building"].in({ "stadium", "grandstand", "bleachers" }) || t["building:part"].in({ "stadium", "grandstand", "bleachers" }) || t["leisure"] == "bleachers" || (t["leisure"] == "stadium" && !fp.part);
}

// One direction in which people look at the game, from the edge of the pitch outwards.
struct Ray { Pt o; V2 n; double d0 = -1, d1 = -1; bool mouth = false; Pt at(double d, double z = 0) const { return pt(o.x + n.x * d, o.y + n.y * d, z); } };
} // namespace

// Takes the slabs of stadiums away from the houses.
void plan_arenas(Gen &g) {
	Net &net = g.net;
	struct Ground { Pts outer; OsmRef osm; double A; };
	std::vector<Ground> grounds;
	const double half = net.half;
	// Stadiums that are no building: ways only, and relations by their ways.
	auto add = [&](const std::vector<int64_t> &ids, OsmRef o) {
		Ground s;
		for (int64_t id : ids) if (const Node *n = net.osm->nodes.find(id)) { const V2 q = net.proj.forward(n->lat, n->lon); s.outer.push_back(pt(q.x, q.y)); }
		if (s.outer.size() > 3 && ids.front() == ids.back()) s.outer.pop_back();
		if (s.outer.size() < 3) return;
		s.osm = o; s.A = area_of(s.outer);
		const Pt c = middle(s.outer);
		if (std::fabs(c.x) < half && std::fabs(c.y) < half && s.A > 1500) grounds.push_back(std::move(s));
	};
	for (const Way &w : net.osm->ways) if (w.tags["leisure"] == "stadium" && !w.tags["building"] && w.nodes.size() > 3) add(w.nodes, { 'w', w.id, &w.tags });
	for (const Relation &r : net.osm->relations) if (r.tags["leisure"] == "stadium" && !r.tags["building"]) {
		std::vector<std::vector<int64_t>> pieces;
		for (const Member &m : r.members) if (m.way && m.role != "inner") for (const Way &w : net.osm->ways) if (w.id == m.ref && w.nodes.size() > 1) pieces.push_back(w.nodes);
		for (std::vector<int64_t> &ring : assemble_ids(pieces)) { ring.push_back(ring.front()); add(ring, { 'r', r.id, &r.tags }); }
	}
	for (const Footprint &fp : net.footprints) if (!fp.part && fp.outer.size() > 2 && ((*fp.tags)["building"].in({ "stadium" }) || (*fp.tags)["leisure"] == "stadium")) grounds.push_back({ fp.outer, fp.osm, area_of(fp.outer) });
	std::stable_sort(grounds.begin(), grounds.end(), [](const Ground &a, const Ground &b) { return a.A > b.A; });
	std::vector<char> gone(net.footprints.size(), 0);
	std::vector<const Cover *> played;
	for (const Ground &s : grounds) {
		// The pitch: the biggest one that is not somebody else's.
		const Cover *best = nullptr;
		bool taken = false;
		for (const Cover &c : g.covers) if (c.cls == "pitch" && c.outer.size() > 2 && (c.area > 1800 || (c.area > 400 && s.A < 12 * c.area)) && c.area < 30000) {
			const Pt m = middle(c.outer);
			if (!point_in_ring(m.x, m.y, s.outer)) continue;
			if (std::find(played.begin(), played.end(), &c) != played.end()) { taken = true; continue; }
			if (c.osm.tags && (*c.osm.tags)["leisure"] == "track") continue;
			if (!best || c.area > best->area) best = &c;
		}
		if (taken || !best) continue;
		Arena a;
		a.osm = s.osm; a.ground = s.outer; a.diamond = best->osm.tags && (*best->osm.tags)["sport"].contains("baseball");
		Pts all = best->outer;
		const Pt m = middle(best->outer);
		played.push_back(best);
		// With the track round it.
		for (const Cover &c : g.covers) if (&c != best && c.cls == "pitch" && c.osm.tags && (*c.osm.tags)["leisure"] == "track" && c.area < 30000 && point_in_ring(m.x, m.y, c.outer)) all.insert(all.end(), c.outer.begin(), c.outer.end());
		a.hull = convex_hull(all);
		if (a.hull.size() < 3) continue;
		if (polygon_area(a.hull) < 0) std::reverse(a.hull.begin(), a.hull.end());
		for (size_t i = 0; i < net.footprints.size(); i++) {
			const Footprint &fp = net.footprints[i];
			if (gone[i] || fp.outer.size() < 3) continue;
			const Pt c = middle(fp.outer);
			double off = INF;
			for (size_t k = 0; k < a.hull.size(); k++) { const Near q = closest_on_segment(c, a.hull[k], a.hull[(k + 1) % a.hull.size()]); off = jmin(off, jhypot(q.x - c.x, q.y - c.y)); }
			const bool in = point_in_ring(c.x, c.y, s.outer), on = point_in_ring(c.x, c.y, a.hull);
			if (!in && off > 70) continue;
			if ((*fp.tags)["historic"].has()) continue;
			// Roofs and towers of the real one, over the stands and the pitch: gone, ours has its own.
			// A long plain one beside the pitch is a stand that somebody did not call so.
			bool like = of_stand(fp) || (!fp.part && point_in_ring(m.x, m.y, fp.outer));       // or runs all round it
			if (!like && in && !on && off < 50 && ((*fp.tags)["building"].in({ "yes", "roof" }) || (*fp.tags)["building:part"].in({ "yes", "roof" })) && !(*fp.tags)["shop"] && !(*fp.tags)["amenity"]) {
				const HouseBox b = house_box(fp.outer);
				like = jmax(b.A, b.B) > 45 && area_of(fp.outer) > 500 && area_of(fp.outer) < 0.6 * s.A;
			}
			if (!like) { if (in && (fp.part || Str((*fp.tags)["building"]) == "roof") && (on || off < 65) && (area_of(fp.outer) > 150 || on)) gone[i] = 1; continue; }
			if ((*fp.tags)["building:part"] && (*fp.tags)["height"].has()) a.H = jmax(a.H, parse_length((*fp.tags)["height"]).value_or(0));
			else a.H = jmax(a.H, parse_length((*fp.tags)["height"]).value_or(0));
			gone[i] = 1; a.parts.push_back(fp);
		}
		// What else the map has in there: the real scoreboard, kiosks. In our stands they would stick out.
		for (size_t i = 0; i < net.footprints.size(); i++) if (const Footprint &fp = net.footprints[i]; !gone[i] && fp.outer.size() > 2 && !(*fp.tags)["historic"].has() && area_of(fp.outer) < 2500) {
			const Pt c = middle(fp.outer);
			bool in = point_in_ring(c.x, c.y, a.hull);
			for (const Footprint &p : a.parts) { bool hole = false; for (const Pts &h : p.holes) hole = hole || point_in_ring(c.x, c.y, h); in = in || (!hole && point_in_ring(c.x, c.y, p.outer)); }
			if (in) gone[i] = 1;
		}
		// A big one of which the map knows the outline only: seats up to there.
		if (a.parts.empty() && a.osm.tags && js_number((*a.osm.tags)["capacity"]) >= 6000 && s.A < 6 * area_of(a.hull)) a.parts.push_back({ s.outer, {}, a.osm.tags, a.osm, false, "" });
		g.arenas.push_back(std::move(a));
	}
	// Halls.
	for (size_t i = 0; i < net.footprints.size(); i++) {
		const Footprint &fp = net.footprints[i];
		if (gone[i] || fp.outer.size() < 3 || !fp.holes.empty() || !(*fp.tags)["building"] || (*fp.tags)["historic"].has() || !hall_like(*fp.tags) || (*fp.tags)["sport"].contains("swimming") || (*fp.tags)["sport"].contains("climbing") || (*fp.tags)["sport"].contains("fitness")) continue;
		const double A = area_of(fp.outer);
		if (A < 2400 || A > 60000) continue;
		Pts hull = convex_hull(fp.outer);
		if (A < 0.82 * area_of(hull)) continue;     // a wing here, a wing there: no drum
		bool open = false;
		for (const Cover &c : g.covers) if (c.cls == "pitch" && c.area > 1800) { const Pt m = middle(c.outer); open = open || point_in_ring(m.x, m.y, fp.outer); }
		if (open) continue;
		Arena a;
		a.hall = true; a.osm = fp.osm; a.ground = A > 0.93 * area_of(hull) ? hull : fp.outer; a.parts.push_back(fp);      // a few niches less: a drum
		if (polygon_area(a.ground) < 0) std::reverse(a.ground.begin(), a.ground.end());
		a.H = parse_length((*fp.tags)["height"]).value_or(0);
		gone[i] = 1;
		for (size_t k = 0; k < net.footprints.size(); k++) if (!gone[k] && net.footprints[k].part) { const Pt c = middle(net.footprints[k].outer); if (point_in_ring(c.x, c.y, fp.outer)) { gone[k] = 1; a.parts.push_back(net.footprints[k]); a.H = jmax(a.H, parse_length((*net.footprints[k].tags)["height"]).value_or(0)); } }
		g.arenas.push_back(std::move(a));
	}
	if (std::count(gone.begin(), gone.end(), 1)) {
		size_t k = 0;
		net.footprints.erase(std::remove_if(net.footprints.begin(), net.footprints.end(), [&](const Footprint &) { return gone[k++] != 0; }), net.footprints.end());
	}
}

namespace {
struct Builder {
	Gen &g;
	Places &pl;
	const HeightFn &surface;
	const ArenaStyle &S;
	int f = -1;
	double base = 0, id = 0;
	const int *club = SEATS[0];

	static std::string plain(int colour) { char s[24]; std::snprintf(s, sizeof s, "wall_plain@%02d", colour); return s; }
	void lamp(const Pt &p, int kind) { g.out.work_lights.insert(g.out.work_lights.end(), { p.x, p.y, p.h, double(kind) }); }
	void keep(Pts p) { g.work_footprints.push_back(std::move(p)); pl.buildings.add(bounds(g.work_footprints.back()), &g.work_footprints.back()); }
	bool inside(const Pt &p) const { return std::fabs(p.x) < g.net.half - 2 && std::fabs(p.y) < g.net.half - 2; }
	void board(const Pt &p, V2 out, double w, double tall, const std::string &text) { g.out.boards.push_back({ p.x, p.y, p.h, fd::atan2(out.y, out.x), w, tall, text }); }

	static std::string title(const Arena &a) { std::string s(a.osm.tags ? (*a.osm.tags)["name"] : Str()); for (char &c : s) if (c == '|') c = '/'; return "arena|t|n:" + s; }

	// ---------- with a pitch ----------
	std::vector<Ray> R;
	double low = 1.2;
	Pts feet;                                   // of the stairs: no hoarding before them
	static constexpr double TIER = 2.5;         // m, the boxes between two tiers
	// How high the seats are d behind the front one.
	double rake(double d, double D, double k) const {
		const double mid = D > 24 ? std::floor(D * 0.45) : 1e9;
		// Steeper and steeper, but no row higher than one can step.
		const double e = jmin(d, 17);
		return low + k * (0.36 * e + 0.0062 * e * e + 0.571 * (d - e)) + (d > mid ? TIER : 0);
	}
	// The stairs begin to gain on the seats well before the upper tier.
	double stair(double d, double D, double k) const {
		const double mid = D > 24 ? std::floor(D * 0.45) : 1e9, n = jmin(mid, 15);
		return rake(d, D, k) + (d <= mid && d > mid - n ? TIER * (d - mid + n) / (n + 1) : 0);
	}
	void rays(const Arena &a) {
		const size_t n = a.hull.size();
		auto normal = [&](size_t i) { const Pt &p = a.hull[i % n], &q = a.hull[(i + 1) % n]; const V2 t = norm(q.x - p.x, q.y - p.y); return V2{ t.y, -t.x }; };
		for (size_t i = 0; i < n; i++) {
			const Pt &p = a.hull[i], &q = a.hull[(i + 1) % n];
			const V2 m = normal(i), w = normal(i + 1);
			const double L = dist(p, q);
			const int k = std::max(1, int(mround(L / 4.5)));
			for (int j = 0; j < k; j++) R.push_back({ pt(p.x + (q.x - p.x) * j / k, p.y + (q.y - p.y) * j / k), m });
			R.push_back({ q, m });
			double turn = fd::atan2(w.y, w.x) - fd::atan2(m.y, m.x);
			while (turn < 0) turn += 2 * PI;
			const int c = int(turn / 0.2);
			for (int j = 1; j <= c; j++) { const double A = fd::atan2(m.y, m.x) + turn * j / (c + 1); R.push_back({ q, { fd::cos(A), fd::sin(A) } }); }
		}
	}
	// Where a ray runs through a slab.
	static void through(const Ray &r, const Footprint &fp, std::vector<Span> &out) {
		std::vector<double> at;
		auto ring = [&](const Pts &p) {
			for (size_t i = 0; i < p.size(); i++) {
				const Pt &a = p[i], &b = p[(i + 1) % p.size()];
				const double ex = b.x - a.x, ey = b.y - a.y, det = r.n.x * -ey + r.n.y * ex;
				if (std::fabs(det) < 1e-9) continue;
				const double x = a.x - r.o.x, y = a.y - r.o.y, d = (x * -ey + y * ex) / det, t = (r.n.x * y - r.n.y * x) / det;
				if (t >= 0 && t < 1) at.push_back(d);
			}
		};
		ring(fp.outer); for (const Pts &h : fp.holes) ring(h);
		std::sort(at.begin(), at.end());
		for (size_t i = 0; i + 1 < at.size(); i += 2) out.push_back({ at[i], at[i + 1] });
	}
	void measure(const Arena &a) {
		for (Ray &r : R) {
			std::vector<Span> l;
			for (const Footprint &fp : a.parts) through(r, fp, l);
			std::sort(l.begin(), l.end());
			for (const Span &s : l) {
				const double a0 = jmax(s.first, 3.5), a1 = s.second;
				if (a1 - a0 < 2 || a0 > 75) continue;
				if (r.d0 < 0) { r.d0 = a0; r.d1 = a1; } else if (a0 - r.d1 < 7) r.d1 = jmax(r.d1, a1);
			}
			if (a.diamond && r.d0 > 7) {
				double d = r.d0;
				while (d > 7) { const Pt p = r.at(d - 1); if (pl.in_building(p.x, p.y, 1)) break; d -= 1; }
				r.d0 = d;
			}
			if (r.d0 >= 0) r.d1 = jmin(r.d1, r.d0 + 62);
		}
		// England: four stands, and air in the corners.
		if (S.roof == "gable") {
			const HouseBox b = house_box(a.hull);
			for (Ray &r : R) if (jmax(std::fabs(r.n.x * b.u.x + r.n.y * b.u.y), std::fabs(r.n.x * b.v.x + r.n.y * b.v.y)) < 0.95) r.d0 = -1;
		}
		// Nothing drawn: terraces for a small club, on what is free beside the pitch.
		bool some = false;
		for (const Ray &r : R) some = some || r.d0 >= 0;
		if (some) return;
		for (Ray &r : R) {
			double d = 4;
			for (; d < 16; d += 1) { const Pt p = r.at(d + 1); if (!point_in_ring(p.x, p.y, a.ground) || !inside(p) || pl.in_building(p.x, p.y, 1.2) || pl.near_way(p.x, p.y, 0.8)) break; }
			if (d > 8) { r.d0 = 4; r.d1 = d; }
		}
	}
	struct Run { std::vector<int> i; bool closed = false; };
	std::vector<Run> runs() const {
		const int n = int(R.size());
		std::vector<Run> out;
		auto joined = [&](int i, int j) { const Ray &a = R[size_t(i)], &b = R[size_t(j)]; return a.d0 >= 0 && b.d0 >= 0 && std::fabs(a.d0 - b.d0) < 12 && std::fabs(a.d1 - b.d1) < 22; };
		int start = -1;
		for (int i = 0; i < n && start < 0; i++) if (!joined((i + n - 1) % n, i)) start = i;
		if (start < 0) { Run r; r.closed = true; for (int i = 0; i <= n; i++) r.i.push_back(i % n); return { r }; }
		for (int k = 0; k < n;) {
			if (R[size_t((start + k) % n)].d0 < 0) { k++; continue; }
			Run r;
			r.i.push_back((start + k) % n); k++;
			while (k < n && joined((start + k - 1) % n, (start + k) % n)) { r.i.push_back((start + k) % n); k++; }
			if (r.i.size() > 2) out.push_back(r);
		}
		return out;
	}
	void stand(const Run &run, double k, double D, bool covered, const V2 *only) {        // only: a roof on this side alone
		const Kit s{ g.ms, "building", f }, air{ g.ms, "pole", f };
		const int rows = std::max(3, int(D / ROW));
		const double mid = D > 24 ? std::floor(D * 0.45) : 1e9, top = base + rake(D, D, k), walk = jmin(2.2, D * 0.12);
		const std::string bare = S.trim.empty() ? "concrete" : S.trim, wall = region_pick(S.walls, hash2(id, 3)).empty() ? "wall_plain@15" : region_pick(S.walls, hash2(id, 3)), one = plain(club[0]), two = plain(club[1]);
		const double roof0 = top + 3.4, roof1 = top + (S.roof == "gable" ? 6.2 : 5.2), reach = S.roof == "gable" ? 0.02 : S.roof == "shell" ? 0.2 : 0.12;      // at the back, at the front, where it ends
		double along = 0;
		const size_t n = run.i.size();
		for (size_t q = 0; q + 1 < n; q++) {
			const Ray &a = R[size_t(run.i[q])], &b = R[size_t(run.i[q + 1])];
			auto A = [&](double t, double z) { return a.at(a.d0 + (a.d1 - a.d0) * t, z); };
			auto B = [&](double t, double z) { return b.at(b.d0 + (b.d1 - b.d0) * t, z); };
			const Pt a0 = A(0, 0), b0 = B(0, 0), a1 = A(1, 0), b1 = B(1, 0);
			const double w0 = dist(a0, b0), w1 = dist(a1, b1);
			if (w1 < 0.05) continue;
			const bool roofed = covered && (!only || a.n.x * only->x + a.n.y * only->y > 0.9);
			const V2 in = norm(-(a.n.x + b.n.x), -(a.n.y + b.n.y));
			const Pt inward = pt(in.x, in.y, 0), outward = pt(-in.x, -in.y, 0), up1 = pt(0, 0, 1);
			auto face = [&](const Kit &kit, const std::string &m, const Pt &p0, const Pt &p1, const Pt &p2, const Pt &p3, const Pt &dir) {
				const double L = dist(p0, p1), h = std::sqrt(dist(p0, p3) * dist(p0, p3) + (p3.h - p0.h) * (p3.h - p0.h));
				const std::vector<Span> uv{ { along, p0.h }, { along + L, p1.h }, { along + L, p1.h + h }, { along, p0.h + h } };
				kit.m(m.c_str()).face({ p0, p1, p2, p3 }, dir, f, &uv);
			};
			const double g0 = jmin(surface(a1.x, a1.y), surface(b1.x, b1.y)) - 0.4;
			if (!a.mouth) {
				// The front, the rows, a passage between two tiers, the way along the top.
				face(s, bare, A(0, base - 0.5), B(0, base - 0.5), B(0, base + low), A(0, base + low), inward);
				const int block = int(along / 13);
				const bool stairs = std::fmod(along, 13) < (w0 + w1) * 0.25 && w0 > 1.5;
				if (stairs) feet.push_back(pt((a0.x + b0.x) / 2, (a0.y + b0.y) / 2));
				if (stairs) {                       // up to them from the grass
					const double q = 0.8 / D, h = base + low * 0.5;
					face(s, bare, A(-q, h), B(-q, h), B(0, h), A(0, h), up1); face(s, bare, A(-q, base - 0.5), B(-q, base - 0.5), B(-q, h), A(-q, h), inward);
					face(s, bare, A(-q, base - 0.5), A(0, base - 0.5), A(0, h), A(-q, h), pt(a0.x - b0.x, a0.y - b0.y, 0)); face(s, bare, B(-q, base - 0.5), B(0, base - 0.5), B(0, h), B(-q, h), pt(b0.x - a0.x, b0.y - a0.y, 0));
				}
				for (int i = 0; i < rows; i++) {
					const double d = i * ROW, e = i + 1 == rows ? D : d + ROW, t0 = d / D, t1 = e / D, z = base + (stairs ? stair(d, D, k) : rake(d, D, k)), zn = i + 1 == rows ? top : base + (stairs ? stair(e, D, k) : rake(e, D, k)), seat0 = base + rake(d, D, k);
					if (z > seat0 + 0.01) { face(s, bare, A(t0, seat0), A(t1, seat0), A(t1, z), A(t0, z), pt(a0.x - b0.x, a0.y - b0.y, 0)); face(s, bare, B(t0, seat0), B(t1, seat0), B(t1, z), B(t0, z), pt(b0.x - a0.x, b0.y - a0.y, 0)); }
					const std::string &seat = (S.stripes == 1 ? (i / 4) % 2 : S.stripes == 2 ? block % 2 : hash3(block, i / 9, id) < 0.14) ? two : one;
					face(s, D - e < walk || stairs ? bare : seat, A(t0, z), B(t0, z), B(t1, z), A(t1, z), up1);
					const bool box = d <= mid && e > mid && !stairs;
					if (box) { face(s, "glass_dim", A(t1, z + 0.9), B(t1, z + 0.9), B(t1, zn - 0.5), A(t1, zn - 0.5), inward); face(s, bare, A(t1, z), B(t1, z), B(t1, z + 0.9), A(t1, z + 0.9), inward); face(s, two, A(t1, zn - 0.5), B(t1, zn - 0.5), B(t1, zn), A(t1, zn), inward); }
					else face(s, stairs ? bare : seat, A(t1, z), B(t1, z), B(t1, zn), A(t1, zn), inward);
				}
				// Behind: piers, dark glass on the ground, the wall with the colours of the country.
				const double foot = jmin(g0 + 4.6, top - 1), crown = covered ? top + 1.2 : top + 1.1;
				face(s, "glass_dim", A(1, g0), B(1, g0), B(1, foot), A(1, foot), outward);
				face(s, bare, A(1, foot - 0.5), B(1, foot - 0.5), B(1, foot + 0.3), A(1, foot + 0.3), outward);
				// Storeys: a parapet, an open gallery behind dark glass, again.
				const int floors = std::max(1, int((crown - foot) / 5.2));
				const double tall = (crown - foot) / floors;
				for (int i = 0; i < floors; i++) {
					const double z = foot + 0.3 + i * tall, gap = i + 1 == floors ? z : z + tall * 0.58;
					if (gap > z) face(s, wall, A(1, z), B(1, z), B(1, gap), A(1, gap), outward);
					if (gap > z) face(s, hash3(std::floor(along / 4.5), i, id) < 0.4 ? "glass_dim" : "steel", A(0.995, gap), B(0.995, gap), B(0.995, foot + 0.3 + (i + 1) * tall), A(0.995, foot + 0.3 + (i + 1) * tall), outward);
					else face(s, wall, A(1, z - (floors > 1 ? 0 : 0.3)), B(1, z - (floors > 1 ? 0 : 0.3)), B(1, crown), A(1, crown), outward);
				}
				face(s, bare, A(1, top), B(1, top), B(1, crown), A(1, crown), inward);
				const V2 t = norm(b1.x - a1.x, b1.y - a1.y);
				if (std::floor(along / 4.5) != std::floor((along + w1) / 4.5)) s.box(bare.c_str(), a1.x + a.n.x * 0.35, a1.y + a.n.y * 0.35, t, 0.55, 0.9, g0, crown + 0.25);
				if (S.ribs && std::floor(along / 2.2) != std::floor((along + w1) / 2.2)) s.box("steel_white", a1.x + a.n.x * 0.5, a1.y + a.n.y * 0.5, t, 0.16, 0.7, foot + 0.3, crown + (roofed ? 2.0 : 0.3));
			} else {
				// A way in: open to the sky or to the roof, with a gate.
				face(s, two, A(0.94, base + 4.2), B(0.94, base + 4.2), B(0.94, jmin(top, base + 6.4)), A(0.94, jmin(top, base + 6.4)), outward);
				face(s, two, A(0.94, base + 4.2), B(0.94, base + 4.2), B(0.94, jmin(top, base + 6.4)), A(0.94, jmin(top, base + 6.4)), inward);
			}
			// Its ends.
			auto end = [&](const Ray &r, V2 dir) {
				Pts p{ r.at(r.d0, base - 0.5) };
				for (int i = 0; i < rows; i++) { const double d = i * ROW, e = i + 1 == rows ? D : d + ROW, L = (r.d1 - r.d0) / D; p.push_back(r.at(r.d0 + d * L, base + rake(d, D, k))); p.push_back(r.at(r.d0 + e * L, base + rake(d, D, k))); }
				p.push_back(r.at(r.d1, top)); p.push_back(r.at(r.d1, base - 0.5));
				// As slices: it is not convex.
				MeshBuf &m = s.m(bare.c_str());
				for (size_t i = 1; i + 2 < p.size(); i++) if (dist(p[i], p[i + 1]) > 0.05) m.face({ pt(p[i].x, p[i].y, base - 0.5), pt(p[i + 1].x, p[i + 1].y, base - 0.5), p[i + 1], p[i] }, pt(dir.x, dir.y, 0), f);
			};
			const V2 t{ -in.y, in.x }, fw = (b1.x - a1.x) * t.x + (b1.y - a1.y) * t.y > 0 ? t : V2{ -t.x, -t.y };
			const bool first = q == 0 && !run.closed, last = q + 2 == n && !run.closed;
			const Ray &before = R[size_t(run.i[q ? q - 1 : n - 2])], &after = R[size_t(run.i[q + 2 < n ? q + 1 : 0])];
			if (!a.mouth) {
				if (first || before.mouth) end(a, { -fw.x, -fw.y });
				if (last || (&after == &b ? b.mouth : false)) end(b, fw);
			}
			if (roofed) {
				const bool shell = S.roof == "shell";
				auto zr = [&](double t) { const double u = (1 - t) / (1 - reach); return shell ? roof0 + (roof1 - roof0) * u + 2.2 * fd::sin(PI * jmin(1, jmax(0, u))) : roof0 + (roof1 - roof0) * u; };
				const double back = 1 + 1.6 / D;
				std::vector<double> T{ back, 0.75, 0.5, 0.3, reach };
				for (size_t i = 0; i + 1 < T.size(); i++) {
					const double u = T[i], v = T[i + 1];
					const bool clear = S.clear && i + 2 == T.size();
					const std::string over = clear ? "shelter_glass" : S.cover.empty() ? "steel_white" : S.cover, below = clear ? "shelter_glass" : "steel_light";
					face(air, over, A(u, zr(u) + 0.35), B(u, zr(u) + 0.35), B(v, zr(v) + 0.35), A(v, zr(v) + 0.35), up1);
					face(air, below, A(u, zr(u)), B(u, zr(u)), B(v, zr(v)), A(v, zr(v)), pt(0, 0, -1));
				}
				const double lip = S.roof == "gable" ? 1.7 : 0.6;
				const std::string edge = S.roof == "gable" ? one : S.cover.empty() ? "steel_white" : S.cover;
				face(air, edge, A(reach, zr(reach) - lip + 0.35), B(reach, zr(reach) - lip + 0.35), B(reach, zr(reach) + 0.36), A(reach, zr(reach) + 0.36), inward);
				face(air, edge, A(reach, zr(reach) - lip + 0.35), B(reach, zr(reach) - lip + 0.35), B(reach, zr(reach) + 0.36), A(reach, zr(reach) + 0.36), outward);
				face(air, edge, A(back, zr(back) - 0.3), B(back, zr(back) - 0.3), B(back, zr(back) + 0.36), A(back, zr(back) + 0.36), outward);
				// Lamps under its edge, all the way.
				face(air, "floodlight", A(reach + 0.03, zr(reach) - 0.06), B(reach + 0.03, zr(reach) - 0.06), B(reach + 0.06, zr(reach) - 0.06), A(reach + 0.06, zr(reach) - 0.06), pt(0, 0, -1));
				if (std::floor(along / 26) != std::floor((along + w1) / 26)) lamp(A(reach + 0.02, zr(reach) - 0.5), 0);
				if (std::floor(along / 9) != std::floor((along + w1) / 9)) {
					air.rod("steel_white", A(0.985, top), A(0.985, zr(0.985)), 0.35);
					air.rod("steel_white", A(0.985, top + 1.2), A(0.55, zr(0.55)), 0.22);
					if (S.roof == "gable") { if (!a.mouth) air.tube("steel_white", A(0.1, 0).x, A(0.1, 0).y, 0.16, 0.16, base + low, zr(0.1), false, 8); }
					else if (S.masts) { const Pt m = A(back, 0); air.rod("steel_white", pt(m.x, m.y, g0), A(back + 2 / D, roof1 + 9), 0.5, 6); air.rod("steel_light", A(back + 2 / D, roof1 + 9), A(reach + 0.1, zr(reach + 0.1) + 0.4), 0.09); air.rod("steel_light", A(back + 2 / D, roof1 + 9), A(0.55, zr(0.55) + 0.4), 0.09); }
					else air.rod("steel_white", A(back, zr(back) + 0.5), A(reach + 0.02, zr(reach) + 1.1), 0.3);
				}
			}
			along += w1;
		}
	}
	// Advertisements along the pitch.
	void boards_round() {
		const double off = 2.6;
		double s = 0;
		int i = 0;
		for (size_t q = 0; q < R.size(); q++) {
			const Ray &a = R[q], &b = R[(q + 1) % R.size()];
			if (a.n.x * b.n.x + a.n.y * b.n.y < 0.9999) continue;
			const Pt p = a.at(off), r = b.at(off);
			const double L = dist(p, r);
			if (L < 1.9) continue;
			const int n = std::max(1, int(mround(L / 2.2)));
			for (int j = 0; j < n; j++, i++) {
				const Pt m = pt(p.x + (r.x - p.x) * (j + 0.5) / n, p.y + (r.y - p.y) * (j + 0.5) / n);
				const double W = L / n, h = surface(m.x, m.y);
				if (!inside(m) || i % 23 > 20 || std::any_of(feet.begin(), feet.end(), [&](const Pt &q) { return dist(q, m) < 3.2; })) continue;
				g.ms.get("signage", "shelter_frame").box(corners(m.x, m.y, { -a.n.y, a.n.x }, W - 0.04, 0.1), h, h + W / 2 + 0.06, f);
				poster(g.ms, "signage", "ad_board", m.x - a.n.x * 0.06, m.y - a.n.y * 0.06, { -a.n.x, -a.n.y }, W - 0.1, h + 0.05, h + 0.02 + W / 2, f, (i / 3) % 16);
			}
			s += L;
		}
	}
	void mast(const Ray &r, double d, double H) {
		for (double e = d; e < d + 26; e += 2) {
			const Pt p = r.at(e);
			if (!inside(p)) return;
			if (pl.in_building(p.x, p.y, 1.5) || pl.near_way(p.x, p.y, 1.6)) continue;
			const Kit k{ g.ms, "pole", f };
			const double h = surface(p.x, p.y);
			const V2 u{ -r.n.y, r.n.x };
			k.lattice("steel_light", nullptr, p.x, p.y, u, 2.2, 1.0, h - 0.2, h + H, 3.4, 0.16);
			const Pt c = pt(p.x - r.n.x * 0.7, p.y - r.n.y * 0.7);
			k.box("steel", c.x, c.y, u, 6.4, 0.35, h + H - 0.5, h + H + 4.1);
			for (int i = 0; i < 6; i++) for (int j = 0; j < 4; j++) { const Pt q = pt(c.x + u.x * (i - 2.5) * 1.02 - r.n.x * 0.28, c.y + u.y * (i - 2.5) * 1.02 - r.n.y * 0.28); k.box("floodlight", q.x, q.y, u, 0.74, 0.22, h + H - 0.25 + j * 1.05, h + H + 0.5 + j * 1.05); }
			lamp(pt(c.x - r.n.x, c.y - r.n.y, h + H + 1.8), 0); lamp(pt(p.x, p.y, h + H + 4.6), 4);
			g.out.points.insert(g.out.points.end(), { p.x, p.y, 1.3 });
			return;
		}
	}
	void ground(const Arena &a) {
		const Pt m = middle(a.hull);
		base = surface(m.x, m.y);
		f = g.feat("building", "stadium", a.osm);
		rays(a); measure(a);
		std::vector<Run> l = runs();
		// The long side with the deepest stand is the main one.
		double deepest = 0;
		size_t main = 0;
		std::vector<double> depth;
		for (const Run &r : l) {
			std::vector<double> d;
			for (int i : r.i) d.push_back(R[size_t(i)].d1 - R[size_t(i)].d0);
			std::sort(d.begin(), d.end());
			depth.push_back(std::clamp(d[d.size() / 2], 3., 60.));
			const double w = depth.back() * jmin(2.5, double(r.i.size()) / 8);
			if (w > deepest) { deepest = w; main = depth.size() - 1; }
		}
		const bool small = a.parts.empty();
		double highest = 0, far = 0;
		for (size_t i = 0; i < l.size(); i++) {
			Run &r = l[i];
			const double D = depth[i];
			double k = small ? 0.85 : 1.0;
			const bool roofed = !small && D > 6 && (S.roof == "all" || S.roof == "gable" || S.roof == "shell" || (S.roof == "main" && i == main));
			const bool round = S.roof == "main" && (r.closed || r.i.size() > 50);
			V2 side;
			if (round) { const HouseBox b = house_box(a.hull); side = b.A >= b.B ? b.v : b.u; if (hash2(id, 9) < 0.5) side = { -side.x, -side.y }; }
			if (a.H > 6 && i == main) k = std::clamp((a.H - (roofed ? 5 : 1)) / rake(D, D, 1), 0.65, 1.12);
			if (r.closed || r.i.size() > 50) {       // gates in the long sides, near the corners
				for (int c = 0; c < 4; c++) {
					size_t best = 0;
					double bd = INF;
					const double want = (c + 0.5) * PI / 2;
					const Pt &e0 = a.hull[0], &e1 = a.hull[1 % a.hull.size()];
					const double turn = fd::atan2(e1.y - e0.y, e1.x - e0.x) + want;
					for (size_t q = 0; q + 1 < r.i.size(); q++) {
						const Ray &p = R[size_t(r.i[q])];
						const double far_ = std::fabs(std::remainder(fd::atan2(p.at(p.d0).y - m.y, p.at(p.d0).x - m.x) - turn, 2 * PI));
						const Ray &p2 = R[size_t(r.i[q + 1])];
						if (far_ < bd && p.n.x * p2.n.x + p.n.y * p2.n.y > 0.9999) { bd = far_; best = q; }
					}
					double w = 0;
					for (size_t q = best; q + 1 < r.i.size() && w < 4.4; q++) { Ray &p = R[size_t(r.i[q])]; const Ray &p2 = R[size_t(r.i[q + 1])]; if (p.n.x * p2.n.x + p.n.y * p2.n.y < 0.9999) break; p.mouth = true; w += dist(p.at(p.d0), p2.at(p2.d0)); }
				}
			}
			stand(r, k, D, roofed, round ? &side : nullptr);
			highest = jmax(highest, rake(D, D, k) + (roofed ? 6 : 0)); far = jmax(far, D);
			// What keeps trees, cars and posts away.
			for (size_t q = 0; q + 1 < r.i.size(); q++) { const Ray &p = R[size_t(r.i[q])], &p2 = R[size_t(r.i[q + 1])]; if (!p.mouth) keep({ p.at(p.d0), p.at(p.d1 + 0.5), p2.at(p2.d1 + 0.5), p2.at(p2.d0) }); }
			// The name over the main one, outside, and the score at both ends.
			if (i == main && !small) {
				const size_t q = r.closed ? r.i.size() / 8 : r.i.size() / 2;
				const Ray &p = R[size_t(r.i[q])];
				const double top = base + rake(D, D, k);
				const Pt at = p.at(p.d1 + 2.1, jmax(top - 2.6, base + 5.6));
				if (top > base + 6) board(at, p.n, 14, 2.2, title(a));
			}
		}
		// What falls on the grass at night (works.gd): a lamp high over each half.
		{ const HouseBox b = house_box(a.hull); const V2 w = b.A >= b.B ? b.u : b.v; const double q = jmax(b.A, b.B) * 0.23; for (int s : { -1, 1 }) lamp(pt(b.cx + w.x * s * q, b.cy + w.y * s * q, base + 24), 8); }
		// Ends: the rays along the longer axis of the pitch.
		const HouseBox box = house_box(a.hull);
		const V2 L = box.A >= box.B ? box.u : box.v;
		for (int e : { -1, 1 }) {
			const Ray *best = nullptr;
			double bd = -2;
			for (const Ray &r : R) { const double c = (r.n.x * L.x + r.n.y * L.y) * e - 0.004 * std::fabs((r.o.x - m.x) * -L.y + (r.o.y - m.y) * L.x); if (c > bd) { bd = c; best = &r; } }
			if (!best) continue;
			const double D = best->d0 >= 0 ? best->d1 - best->d0 : 0, d = best->d0 >= 0 ? best->d1 + 0.8 : 6, z = D > 0 ? base + highest + 0.6 : base + 3, w = small ? 6 : 12, tall = w * 0.5;
			const Pt p = best->at(d, z);
			if (!inside(p)) continue;
			const Kit k{ g.ms, "pole", f };
			const V2 u{ -best->n.y, best->n.x };
			for (int s : { -1, 1 }) k.box("steel", p.x + best->n.x * 0.5 + u.x * s * w * 0.3, p.y + best->n.y * 0.5 + u.y * s * w * 0.3, u, 0.35, 0.35, surface(p.x, p.y) - 0.2, z + tall);
			k.box("steel", p.x + best->n.x * 0.22, p.y + best->n.y * 0.22, u, w + 0.5, 0.4, z - 0.25, z + tall + 0.25);
			const int home = int(hash2(id, 11) * 4), away = int(hash2(id, 12) * 3);
			board(p, { -best->n.x, -best->n.y }, w, tall, "score|t|n:" + std::to_string(home) + "|n:" + std::to_string(away) + "|d:" + std::to_string(20 + int(hash2(id, 13) * 70)));
		}
		if (!small || a.hull.size()) boards_round();
		if (S.lights || small) {
			const double H = small ? 16 : jmax(26, highest + 14);
			for (int sx : { -1, 1 }) for (int sy : { -1, 1 }) {
				const V2 want = norm(L.x * sx * 0.8 - L.y * sy, L.y * sx * 0.8 + L.x * sy);
				const Ray *best = &R[0];
				double bd = -2;
				for (const Ray &r : R) { const V2 o = norm(r.at(20).x - m.x, r.at(20).y - m.y); const double c = o.x * want.x + o.y * want.y; if (c > bd) { bd = c; best = &r; } }
				mast(*best, best->d0 >= 0 ? best->d1 + 2.5 : 7, H);
			}
		}
	}

	// ---------- under one roof ----------
	static Pts grown(const Pts &p, double d) {     // counter-clockwise; d outwards
		Pts out;
		const size_t n = p.size();
		for (size_t i = 0; i < n; i++) {
			const Pt &a = p[(i + n - 1) % n], &b = p[i], &c = p[(i + 1) % n];
			const V2 s = norm(b.x - a.x, b.y - a.y), t = norm(c.x - b.x, c.y - b.y), m = norm(s.y + t.y, -s.x - t.x);
			const double k = jmin(2.5, 1 / jmax(0.3, m.x * s.y - m.y * s.x));
			out.push_back(pt(b.x + m.x * d * k, b.y + m.y * d * k));
		}
		return out;
	}
	void hall(const Arena &a) {
		f = g.feat("building", "stadium", a.osm);
		const Kit k{ g.ms, "building", f }, air{ g.ms, "pole", f };
		const Pts &P = a.ground;
		const size_t n = P.size();
		double g0 = INF, g1 = -INF;
		for (const Pt &q : P) { const double h = surface(q.x, q.y); g0 = jmin(g0, h); g1 = jmax(g1, h); }
		const double A = area_of(P), H = a.H > 6 ? a.H : std::clamp(9 + std::sqrt(A) * 0.12, 11., 34.), top = g1 + H, foot = g1 + 5.2;
		const std::string wall = region_pick(S.drum, hash2(id, 5)).empty() ? "hall_grey" : region_pick(S.drum, hash2(id, 5)), one = plain(club[0]);
		auto band = [&](const Kit &kit, const Pts &p, const std::string &m, double z0, double z1) {
			double s = 0;
			for (size_t i = 0; i < p.size(); i++) {
				const Pt &q = p[i], &r = p[(i + 1) % p.size()];
				const double L = dist(q, r);
				if (L < 0.02) continue;
				const V2 t = norm(r.x - q.x, r.y - q.y);
				const std::vector<Span> uv{ { s, z0 - g0 }, { s + L, z0 - g0 }, { s + L, z1 - g0 }, { s, z1 - g0 } };
				kit.m(m.c_str()).face({ pt(q.x, q.y, z0), pt(r.x, r.y, z0), pt(r.x, r.y, z1), pt(q.x, q.y, z1) }, pt(t.y, -t.x, 0), f, &uv);
				s += L;
			}
		};
		auto rim = [&](const Pts &in, const Pts &out, const char *m, double z, double up) { for (size_t i = 0; i < n; i++) { const size_t j = (i + 1) % n; if (dist(out[i], out[j]) > 0.02) k.m(m).face({ pt(in[i].x, in[i].y, z), pt(out[i].x, out[i].y, z), pt(out[j].x, out[j].y, z), pt(in[j].x, in[j].y, z) }, pt(0, 0, up), f); } };
		const Pts low_ = grown(P, -1.2), lip = grown(P, 0.5), crown = grown(P, -0.2);
		band(k, low_, "glass_dim", g0 - 0.3, foot);
		rim(low_, lip, "steel_white", foot, -1);
		band(k, lip, one, foot, foot + 1.1);
		rim(crown, lip, "steel_white", foot + 1.1, 1);
		band(k, crown, wall, foot + 1.1, top);
		band(air, grown(P, 0.06), "floodlight", top - 1.5, top - 1.15);
		for (int i = 1, m = std::max(2, int((top - foot) / 4.5)); i < m; i++) band(k, grown(P, 0.02), "steel", foot + 1.1 + (top - foot - 2.6) * i / m, foot + 1.3 + (top - foot - 2.6) * i / m);
		for (size_t i = 0; i < n; i++) {        // fins
			const Pt &p = P[i], &q = P[(i + 1) % n];
			const double L = dist(p, q);
			if (L < 1) continue;
			const V2 t = norm(q.x - p.x, q.y - p.y);
			for (int j = 0, c = std::max(1, int(L / 3.2)); j < c; j++) { const double u = (j + 0.5) / c; k.box("steel_white", p.x + (q.x - p.x) * u + t.y * 0.1, p.y + (q.y - p.y) * u - t.x * 0.1, t, 0.14, 0.6, foot + 1.1, top - 1.6); }
		}
		band(k, lip, "steel_white", top - 0.9, top + 0.5);
		rim(crown, lip, "steel_white", top - 0.9, -1);
		for (size_t i = 0; i < n; i++) {        // columns before the glass
			const Pt &p = P[i], &q = P[(i + 1) % n];
			const double L = dist(p, q);
			const int c = int(L / 7);
			for (int j = 0; j <= c && L > 2; j++) { const double t = c ? double(j) / c : 0.5; if (j == c && c) continue; air.tube("steel_white", p.x + (q.x - p.x) * t, p.y + (q.y - p.y) * t, 0.28, 0.28, surface(p.x + (q.x - p.x) * t, p.y + (q.y - p.y) * t) - 0.2, foot, false, 8); }
		}
		// The roof: rings that come closer and rise, as long as the middle sees every corner.
		const Pt c = middle(P);
		bool star = true;
		for (size_t i = 0; i < n && star; i++) { const Pt &p = P[i], &q = P[(i + 1) % n]; star = (p.x - c.x) * (q.y - c.y) - (p.y - c.y) * (q.x - c.x) > 0; }
		const double rise = star ? jmin(7, std::sqrt(A) * 0.07) : 0;
		if (!star) {
			std::vector<double> xy;
			for (const Pt &q : lip) { xy.push_back(q.x); xy.push_back(q.y); }
			MeshBuf &m = k.m("roof_flat@21");
			const int b = m.count();
			for (const Pt &q : lip) m.v(q.x, q.y, top + 0.3, q.x, q.y);
			const std::vector<int> ix = earcut(xy);
			for (size_t t = 0; t + 2 < ix.size(); t += 3) m.t_up(b + ix[t], b + ix[t + 1], b + ix[t + 2], f);
		} else for (int r = 0; r < 5; r++) {
			auto at = [&](size_t i, double t) { const Pt &p = lip[i % n]; return pt(p.x + (c.x - p.x) * t, p.y + (c.y - p.y) * t, top + 0.3 + rise * fd::sin(PI / 2 * t)); };
			for (size_t i = 0; i < n; i++) {
				const Pt p = at(i, r / 5.), q = at(i + 1, r / 5.), s = at(i + 1, (r + 1) / 5.), t = at(i, (r + 1) / 5.);
				const std::vector<Span> uv{ { p.x, p.y }, { q.x, q.y }, { s.x, s.y }, { t.x, t.y } };
				if (dist(p, q) < 0.02) continue;
				if (r < 4) k.m(S.cover.empty() ? "roof_metal@21" : S.cover.c_str()).face({ p, q, s, t }, pt(0, 0, 1), f, &uv);
				else k.m("steel_white").face({ p, q, s }, pt(0, 0, 1), f);
			}
		}
		// The side to the street: a canopy, the name, two screens.
		size_t main = 0;
		double bd = INF;
		for (size_t i = 0; i < n; i++) {
			const Pt &p = P[i], &q = P[(i + 1) % n];
			const double L = dist(p, q);
			V2 road;
			const double mx = (p.x + q.x) / 2, my = (p.y + q.y) / 2;
			double d = 80 - jmin(L, 60);
			const V2 t = norm(q.x - p.x, q.y - p.y);
			if (g.road_near && g.road_near(mx, my, road)) { const V2 w = norm(road.x - mx, road.y - my); if (w.x * t.y - w.y * t.x > 0.5) d -= 50 - jmin(50, jhypot(road.x - mx, road.y - my)); }
			if (L > 5 && d < bd) { bd = d; main = i; }
		}
		const Pt &p = P[main], &q = P[(main + 1) % n];
		const double L = dist(p, q);
		const V2 t = norm(q.x - p.x, q.y - p.y), o{ t.y, -t.x };
		const Pt m = pt((p.x + q.x) / 2, (p.y + q.y) / 2);
		const double w = jmin(18, L * 0.7), tall = jmin(w / 6.5, (top - foot) * 0.3);
		if (w > 4) {
			air.box("steel_white", m.x + o.x * 1.6, m.y + o.y * 1.6, t, w, 3.4, foot - 0.9, foot - 0.45);
			air.box("floodlight", m.x + o.x * 1.6, m.y + o.y * 1.6, t, w - 1, 2.6, foot - 0.95, foot - 0.9);
			const Pt b = pt(m.x + o.x * 0.62, m.y + o.y * 0.62, foot + 1.9 + (top - foot) * 0.18);
			board(b, o, w, tall, title(a));
			lamp(pt(m.x + o.x * 2, m.y + o.y * 2, foot - 1.2), 0);
			if (L > 46 && top - foot > 9) for (int s : { -1, 1 }) { const double W = 9; const Pt c2 = pt(m.x + t.x * s * (w / 2 + W / 2 + 2.5) + o.x * 0.3, m.y + t.y * s * (w / 2 + W / 2 + 2.5) + o.y * 0.3); billboard(g, c2.x, c2.y, o, W, foot + 2, f, int(hash2(id, 20 + s) * 16)); }
		}
		keep(grown(P, 0.5));
		if (S.lights) for (size_t i = 0; i < n; i += std::max<size_t>(1, n / 4)) lamp(pt(lip[i].x, lip[i].y, top + 0.9), 4);
	}
};
} // namespace

void emit_arenas(Gen &g, Places &pl, const HeightFn &surface) {
	static const ArenaStyle usual = [] { ArenaStyle s; s.roof = "all"; s.masts = true; s.clear = true; s.walls = { { "hall_grey", 0.5 }, { "wall_plain@15", 1 } }; s.drum = { { "hall_grey", 0.6 }, { "hall_white", 1 } }; return s; }();
	for (const Arena &a : g.arenas) {
		Builder b{ g, pl, surface, g.region && g.region->arena.known ? g.region->arena : usual };
		b.id = double(a.osm.id);
		b.club = SEATS[int(hash2(b.id, 1) * 8)];
		if (a.hall) b.hall(a); else b.ground(a);
	}
}
} // namespace osmcore::gen
