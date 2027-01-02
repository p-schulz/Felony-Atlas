// What stands around in a town and beside it (option sites; the web edition has none of it): café
// terraces, taxi ranks, car washes; allotments with sheds, campsites, open-air pools.
#include "../traffic/traffic_sim.h"
#include "region.h"

namespace osmcore::gen {
namespace {
V2 axis_of(const Pts &ring) {                    // along the longest edge
	V2 u{ 1, 0 };
	double best = 0;
	for (size_t i = 0; i < ring.size(); i++) { const Pt &a = ring[i], &b = ring[(i + 1) % ring.size()]; const double l = jhypot(b.x - a.x, b.y - a.y); if (l > best) { best = l; u = { (b.x - a.x) / l, (b.y - a.y) / l }; } }
	return u;
}
struct Town {
	Gen &g;
	Places &pl;
	const HeightFn &surface;
	std::vector<Spot> &avoid;
	std::vector<Thing> things;
	Buckets<Spot> posts{ 4 };
	const double lim = g.net.half - 6;

	Town(Gen &g, Places &p, const HeightFn &s, std::vector<Spot> &a) : g(g), pl(p), surface(s), avoid(a) {
		const std::vector<double> &P = g.out.points;
		for (size_t k = 0; k < P.size(); k += 3) posts.put(P[k], P[k + 1], { P[k], P[k + 1], P[k + 2] });
	}
	bool inside(double x, double y) const { return std::fabs(x) < lim && std::fabs(y) < lim; }
	bool post(double x, double y, double r) const { for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) for (const Spot &c : posts.at(x, y, i, j)) if (jhypot(c.x - x, c.y - y) < r + c.r) return true; return false; }
	bool track(double x, double y) { for (auto *it : pl.ways.query(x, y, 6)) if (!it->data.road && !it->data.path) { const Near c = closest_on_segment(x, y, it->a, it->b); if (jhypot(c.x - x, c.y - y) < it->data.w + 0.8) return true; } return false; }
	bool on_road(double x, double y) { Places::Hit h; return pl.carriageway(x, y, h); }
	void keep(Pts p) { g.work_footprints.push_back(std::move(p)); pl.buildings.add(bounds(g.work_footprints.back()), &g.work_footprints.back()); }
	bool free(double x, double y, double r) { return inside(x, y) && !pl.near_way(x, y, r) && !pl.in_building(x, y, r) && !post(x, y, r); }

	// ---------- terraces ----------
	// The wall the sign hangs on: a point on it and the way out.
	bool wall_at(double x, double y, Pt &at, V2 &t, V2 &n, double &left, double &right) const {
		double best = 2.5;
		for (const Pts *r : pl.buildings.at(x, y)) {
			const bool ccw = polygon_area(*r) >= 0;
			for (size_t i = 0; i < r->size(); i++) {
				const Pt &a = (*r)[i], &b = (*r)[(i + 1) % r->size()];
				const Near c = closest_on_segment(x, y, a, b);
				const double d = jhypot(c.x - x, c.y - y), L = jhypot(b.x - a.x, b.y - a.y);
				if (d >= best || L < 3) continue;
				best = d; at = pt(c.x, c.y); t = { (b.x - a.x) / L, (b.y - a.y) / L }; n = ccw ? V2{ t.y, -t.x } : V2{ -t.y, t.x };
				left = L * c.t; right = L * (1 - c.t);
			}
		}
		return best < 2.5;
	}
	void cafes() {
		std::vector<V2> had;
		for (const ShopSign &s : g.out.shops) {
			if (had.size() >= 260) break;
			const Str w(s.word);
			const bool sweet = w.in({ "CAFE", "ICE" });
			if (!sweet && !w.in({ "FOOD", "PIZZA", "BURGER", "SUSHI", "KEBAB", "NOODLES", "BAKERY", "BAR", "PUB", "CHICKEN" })) continue;
			if (hash2(s.x * 3.1, s.y * 1.7) > (sweet ? 0.85 : w.in({ "BAR", "PUB" }) ? 0.5 : 0.38)) continue;
			bool near = false;
			for (const V2 &q : had) near = near || jhypot(q.x - s.x, q.y - s.y) < 9;
			Pt at;
			V2 t, n;
			double left, right;
			if (near || !inside(s.x, s.y) || !wall_at(s.x, s.y, at, t, n, left, right)) continue;
			Stream r(mround(s.x * 10), mround(s.y * 10), 91);
			const int tone = r.below(1000), most = 2 + r.below(3);
			int put = 0;
			for (int row = 0; row < 2; row++) for (int side : { -1, 1 }) for (int k = 0; k < most; k++) {
				// The door stays free. The second row only where the pavement is wide.
				const double a = side * (2.3 + k * 2.3), d = 1.25 + row * 2.1;
				if (a < -left + 0.9 || a > right - 0.9 || (row && !put)) continue;
				const Pt c = pt(at.x + t.x * a + n.x * d, at.y + t.y * a + n.y * d);
				bool ok = inside(c.x, c.y);
				for (double e : { -0.9, 0.0, 0.9 }) for (double o : { 0.0, 0.9, 1.9, 2.9 }) { const double x = c.x + t.x * e + n.x * o, y = c.y + t.y * e + n.y * o; ok = ok && !on_road(x, y) && !track(x, y) && !pl.in_building(x, y); }
				if (!ok) continue;
				const double yaw = fd::atan2(t.y, t.x);
				things.push_back({ "cafe_table", c.x, c.y, yaw, -100, tone });
				for (int e : { -1, 1 }) if (r() < 0.93) things.push_back({ "cafe_chair", c.x + t.x * e * 0.74, c.y + t.y * e * 0.74, yaw + (e > 0 ? PI / 2 : -PI / 2) + (r() - 0.5) * 0.5, -100, tone });
				if ((k + row) % 2 == 0) things.push_back({ "parasol", c.x + n.x * 0.62 + t.x * 0.25, c.y + n.y * 0.62 + t.y * 0.25, yaw, -100, tone });
				put++;
			}
			if (!put) continue;
			had.push_back({ s.x, s.y });
			things.push_back({ "menu_board", at.x + t.x * 1.35 + n.x * 1.9, at.y + t.y * 1.35 + n.y * 1.9, fd::atan2(t.y, t.x) + 0.2, -100, tone });
		}
	}

	// ---------- taxi ranks ----------
	void ranks() {
		std::vector<V2> want;
		size_t mapped = 0;
		auto ask = [&](double x, double y, double gap) { if (!inside(x, y)) return; for (const V2 &q : want) if (jhypot(q.x - x, q.y - y) < gap) return; want.push_back({ x, y }); };
		auto each = [&](const std::function<bool(const Tags &)> &is, double gap) {
			for (auto &[id, n] : g.net.osm->nodes) if (!n.tags.v.empty() && is(n.tags)) { const V2 p = g.net.proj.forward(n.lat, n.lon); ask(p.x, p.y, gap); }
			for (const Way &w : g.net.osm->ways) if (!w.nodes.empty() && is(w.tags)) if (const Node *n = g.net.osm->nodes.find(w.nodes[w.nodes.size() / 2])) { const V2 p = g.net.proj.forward(n->lat, n->lon); ask(p.x, p.y, gap); }
		};
		each([](const Tags &t) { return t["amenity"] == "taxi"; }, 40);
		mapped = want.size();
		each([](const Tags &t) { return t["railway"] == "station" || t["aeroway"] == "terminal"; }, 220);
		if (want.size() > jmax(mapped, 8.0)) want.resize(size_t(jmax(mapped, 8.0)));
		for (const V2 &q : want) rank(q.x, q.y);
	}
	void rank(double x, double y) {
		const Edge *best = nullptr;
		double bd = 70, bs = 0;
		for (const Edge &e : g.net.road.edges) {
			const Profile &p = e.prof;
			if (!e.tp.on || p.tunnel || p.bridge || p.layer < 0 || e.tp.cum.back() < 30 || Str(p.cls).in({ "motorway", "trunk", "motorway_link", "trunk_link", "track" })) continue;
			for (size_t i = 0; i + 1 < e.tp.P.size(); i++) { const Near c = closest_on_segment(x, y, e.tp.P[i], e.tp.P[i + 1]); const double d = jhypot(c.x - x, c.y - y); if (d < bd) { bd = d; best = &e; bs = e.tp.cum[i] + (e.tp.cum[i + 1] - e.tp.cum[i]) * c.t; } }
		}
		if (!best) return;
		const Profile &p = best->prof;
		const double total = best->tp.cum.back();
		const int home = g.style.left_hand ? 1 : -1;
		// Beside the lane, on the side that leads there.
		for (int side : { home, -home }) for (double shift : { 0.0, 12.0, -12.0, 24.0, -24.0, 36.0, -36.0 }) {
			const double hw = side > 0 ? p.hwL : p.hwR, off = side * (hw + 1.25);
			std::vector<AlongPt> cars;
			for (int k = 0; k < 4; k++) {
				const double s = bs + shift + (k - 1.5) * 6.0;
				if (s < 9 || s > total - 9) continue;
				const AlongPt c = along(best->tp.P, best->tp.cum, s, off);
				bool ok = inside(c.x, c.y);
				for (const Pt &e : corners(c.x, c.y, { c.tx, c.ty }, 5, 1.95)) ok = ok && !on_road(e.x, e.y) && !track(e.x, e.y) && !pl.in_building(e.x, e.y, 0.3) && !pl.on_bare(e.x, e.y);
				for (double e : { -2.0, 0.0, 2.0 }) ok = ok && !post(c.x + c.tx * e, c.y + c.ty * e, 1.1);
				if (ok) cars.push_back(c);
			}
			if (cars.size() < 2) continue;
			const int f = g.feat("marking", "taxi_rank");
			const int dir = p.oneway ? (!p.lanes_fwd && p.lanes_bwd ? -1 : 1) : side == home ? 1 : -1;       // sides are along the direction of drawing
			Stream r(mround(x), mround(y), 92);
			for (size_t k = 0; k < cars.size(); k++) {
				const AlongPt &c = cars[k];
				const V2 u{ c.tx, c.ty }, n{ -c.ty * side, c.tx * side };
				const double h = surface(c.x, c.y);
				MeshBuf &m = g.ms.get("marking", "marking_yellow");
				rect(m, c.x + n.x * 1.12, c.y + n.y * 1.12, u, 5.9, 0.1, h + 0.02 + MARK_DH, f);
				for (double e : { -2.95, 2.95 }) rect(m, c.x + u.x * e, c.y + u.y * e, u, 0.1, 2.3, h + 0.02 + MARK_DH, f);
				if (k == 0 || r() < 0.85) {
					const VehicleType &T = VEHICLE_TYPES[0];
					g.out.parked.push_back({ c.x, c.y, h, fd::atan2(u.y * dir, u.x * dir), false, 4.6, T.W, T.H, uint32_t(g.region ? g.region->taxi : 0xe9deb4), "taxi" });
				}
				avoid.push_back({ c.x, c.y, 4 });
			}
			const AlongPt &c = cars[0];
			const V2 n{ -c.ty * side, c.tx * side };
			for (double e : { -3.4, 3.4, 0.0 }) {
				const double sx = c.x + c.tx * e + n.x * 1.7, sy = c.y + c.ty * e + n.y * 1.7;
				if (pl.in_building(sx, sy, 0.3) || post(sx, sy, 0.5)) continue;
				things.push_back({ "taxi_sign", sx, sy, fd::atan2(c.ty, c.tx) + PI / 2, -100, 0 });
				g.out.ranks.push_back({ sx + c.tx, sy + c.ty, surface(sx, sy), fd::atan2(-n.y, -n.x), "" });
				break;
			}
			return;
		}
	}

	// ---------- car washes ----------
	void washes() {
		int left = 6;
		auto beside = [&](double x, double y) {
			if (left <= 0) return;
			V2 to;
			for (double d = 7; d < 34; d += 3) for (int i = 0; i < 16; i++) {
				const double a = i * PI / 8, cx = x + fd::cos(a) * d, cy = y + fd::sin(a) * d;
				if (!inside(cx, cy) || !g.road_near || !g.road_near(cx, cy, to)) continue;
				const V2 v = norm(to.x - cx, to.y - cy);
				for (const V2 &u : { v, V2{ -v.y, v.x } }) {
					bool ok = true;
					for (double e : { -9.0, -5.0, -2.0, 2.0, 5.0, 9.0 }) for (double o : { -2.5, 0.0, 2.5 }) { const double px = cx + u.x * e - u.y * o, py = cy + u.y * e + u.x * o; ok = ok && (std::fabs(e) < 6 ? free(px, py, 0.6) : inside(px, py) && !pl.in_building(px, py, 0.2)); }
					if (!ok) continue;
					emit_wash(g, cx, cy, surface(cx, cy), u, 9, 4.4);
					keep(corners(cx, cy, u, 9.6, 5.4));
					avoid.push_back({ cx, cy, 9 });
					left--;
					return;
				}
			}
		};
		std::vector<V2> at, fuel;
		auto each = [&](const Tags &t, double x, double y) { if (t["amenity"] == "car_wash" || t["car_wash"] == "yes") at.push_back({ x, y }); else if (t["amenity"] == "fuel") fuel.push_back({ x, y }); };
		for (auto &[id, n] : g.net.osm->nodes) if (!n.tags.v.empty()) { const V2 p = g.net.proj.forward(n.lat, n.lon); each(n.tags, p.x, p.y); }
		for (const Way &w : g.net.osm->ways) if (!w.nodes.empty() && !w.tags.v.empty()) if (const Node *n = g.net.osm->nodes.find(w.nodes[0])) { const V2 p = g.net.proj.forward(n->lat, n->lon); each(w.tags, p.x, p.y); }
		for (std::vector<V2> *l : { &at, &fuel }) for (const V2 &q : *l) {
			bool had = false;
			for (const auto &o : g.out.washes) had = had || jhypot(o.x - q.x, o.y - q.y) < (l == &at ? 40 : 250);
			if (!had) beside(q.x, q.y);
		}
	}

	// ---------- allotments ----------
	void shed(double x, double y, V2 u, double L, double W, double h, int f, int tone) {
		static const char *const WALL[] = { "bench_wood", "paint_green", "crate", "paint_red" };
		const Kit k{ g.ms, "building", f }, p{ g.ms, "pole", f };
		const char *wood = WALL[tone % 4];
		const V2 v{ -u.y, u.x };
		auto at = [&](double a, double b, double z) { return pt(x + u.x * a + v.x * b, y + u.y * a + v.y * b, h + z); };
		k.box(wood, x, y, u, L, W, h - 0.2, h + 2.05);
		const double e = 0.22, H = 2.75;
		for (int s : { -1, 1 }) {
			k.m("roof_sheet").face({ at(-L / 2 - e, s * (W / 2 + e), 1.95), at(L / 2 + e, s * (W / 2 + e), 1.95), at(L / 2 + e, 0, H), at(-L / 2 - e, 0, H) }, pt(v.x * s, v.y * s, 1.5), f);
			k.m(wood).face({ at(s * L / 2, -W / 2, 2.05), at(s * L / 2, W / 2, 2.05), at(s * L / 2, 0, H - 0.05) }, pt(u.x * s, u.y * s, 0), f);
		}
		const Pt d = at(0, W / 2 + 0.02, 0), w = at(L / 2 - 0.55, W / 2 + 0.02, 0);
		p.box("steel_white", d.x, d.y, u, 0.85, 0.05, h, h + 1.9); p.box(tone % 4 == 0 ? "paint_green" : "bench_wood", d.x, d.y, u, 0.73, 0.08, h + 0.04, h + 1.84);
		p.box("steel_white", w.x, w.y, u, 0.62, 0.05, h + 1.0, h + 1.62); p.box("glass_dark", w.x, w.y, u, 0.5, 0.08, h + 1.06, h + 1.56);
		keep(corners(x, y, u, L, W));
		const Pt door = at(0, W / 2 + 0.9, 0);
		g.out.huts.push_back({ door.x, door.y, h, fd::atan2(v.y, v.x), "" });
	}
	void allotments(const Cover &c, int &budget) {
		const V2 u = axis_of(c.outer), v{ -u.y, u.x };
		const double id = double(c.osm.id), PW = 11, PD = 15;
		Bounds b;
		for (const Pt &q : c.outer) b.add(q.x * u.x + q.y * u.y, q.x * v.x + q.y * v.y);
		const int nx = int((b.x1 - b.x0) / PW), ny = int((b.y1 - b.y0) / PD);
		if (nx < 1 || ny < 1) return;
		const double mx = (b.x0 + b.x1 - nx * PW) / 2, my = (b.y0 + b.y1 - ny * PD) / 2;
		const int f = g.feat("vegetation", "allotment", c.osm);
		for (int j = 0; j < ny; j++) for (int i = 0; i < nx && budget > 0; i++) {
			const double pu = mx + (i + 0.5) * PW, pv = my + (j + 0.5) * PD;
			auto at = [&](double a, double o) { const double A = pu + a, B = pv + (j % 2 ? -o : o); return V2{ A * u.x + B * v.x, A * u.y + B * v.y }; };       // +o: towards the lane shared by two rows
			bool ok = true;
			for (double a : { -PW / 2 + 0.3, 0.0, PW / 2 - 0.3 }) for (double o : { -PD / 2 + 0.3, 0.0, PD / 2 - 1.0 }) { const V2 q = at(a, o); ok = ok && inside(q.x, q.y) && in_area(c, q.x, q.y) && !pl.near_way(q.x, q.y, 0.3) && !pl.on_bare(q.x, q.y); }
			if (!ok) continue;
			budget--;
			Stream r(id, i, j);
			// A low hedge around, a gap towards the lane.
			const double top = PD / 2 - 1.0, w = PW / 2 - 0.25;
			auto hedge = [&](V2 p, V2 q) {
				Pts l{ pt(p.x, p.y, surface(p.x, p.y)), pt(q.x, q.y, surface(q.x, q.y)) };
				sweep(g.ms.get("vegetation", "hedge"), l, 0.45, 0, 0.95, f);
				g.out.lines.push_back({ { float(p.x), float(p.y), float(q.x), float(q.y) }, 0.45, 0.95 });
			};
			hedge(at(-w, top), at(-0.9, top)); hedge(at(0.9, top), at(w, top));
			hedge(at(-w, -PD / 2 + 0.3), at(-w, top));
			if (i == nx - 1) hedge(at(w, -PD / 2 + 0.3), at(w, top));
			bool house = false;
			for (double a : { -3.5, 0.0, 3.5 }) for (double o : { -5.0, 0.0, 4.0 }) { const V2 q = at(a, o); house = house || pl.in_building(q.x, q.y, 0.5); }
			const int s = r() < 0.5 ? 1 : -1;
			if (!house) {
				const V2 q = at(s * 2.6, -PD / 2 + 2.6), to = at(s * 2.6, 0);
				const V2 n = norm(to.x - q.x, to.y - q.y);
				if (!post(q.x, q.y, 2)) shed(q.x, q.y, { n.y, -n.x }, 3.2, 2.5, surface(q.x, q.y) - 0.02, g.feat("building", "shed", c.osm), r.below(4));
				const V2 t = at(-s * 2.4, -PD / 2 + 3);
				things.push_back({ r() < 0.5 ? "cafe_table" : "picnic", t.x, t.y, r() * PI, -100, r.below(1000) });
				if (r() < 0.6) things.push_back({ "parasol", t.x + 0.9, t.y + 0.6, 0, -100, r.below(1000) });
				const V2 tub = at(s * 0.4, -PD / 2 + 1.6);
				things.push_back({ "barrels", tub.x, tub.y, 0, -100, 0 });
			}
			// Beds with what grows in them, beans on poles.
			static const char *const GREEN[] = { "hedge", "hedge", "paint_green" };
			for (int k = 0; k < 4; k++) {
				if (r() < 0.15) continue;
				const V2 q = at((k < 2 ? -1 : 1) * 2.9, k % 2 ? 0.4 : 3.6);
				if (pl.in_building(q.x, q.y, 1.6) || post(q.x, q.y, 1.3)) continue;
				const double h = surface(q.x, q.y);
				const Kit K{ g.ms, "vegetation", f };
				K.box("heap_earth", q.x, q.y, v, 2.7, 3.2, h - 0.1, h + 0.09);
				const int kind = r.below(4);
				if (kind == 3) for (int a = -1; a <= 1; a++) for (int o : { -1, 1 }) K.rod("bench_wood", pt(q.x + u.x * o * 0.45 + v.x * a * 0.8, q.y + u.y * o * 0.45 + v.y * a * 0.8, h), pt(q.x + v.x * a * 0.8, q.y + v.y * a * 0.8, h + 1.9), 0.05, 3);
				for (int a = -1; a <= 1; a++) for (int e = -2; e <= 2; e++) {
					if (r() < 0.12) continue;
					const double x = q.x + u.x * a * 0.95 + v.x * e * 0.5, y = q.y + u.y * a * 0.95 + v.y * e * 0.5, R = 0.16 + r() * 0.1;
					K.tube(GREEN[kind % 3], x, y, R, R * 0.4, h + 0.05, h + 0.2 + r() * 0.3, true, 5);
				}
			}
		}
	}

	// ---------- campsites ----------
	void campsite(const Cover &c) {
		const double id = double(c.osm.id);
		Stream r(id, 95);
		const Bounds b = bounds(c.outer);
		const bool vans = (*c.osm.tags)["tourism"] == "caravan_site";
		const int n = std::clamp(int(c.area / 95), 3, 90);
		std::vector<Spot> had;
		for (int i = 0, k = 0; i < n * 6 && k < n; i++) {
			const double x = b.x0 + (b.x1 - b.x0) * r(), y = b.y0 + (b.y1 - b.y0) * r(), a = r() * PI * 2, dice = r();
			bool ok = in_area(c, x, y) && free(x, y, 3.2) && !pl.on_bare(x, y);
			for (const Spot &s : had) ok = ok && jhypot(s.x - x, s.y - y) > 7.5;
			if (!ok) continue;
			had.push_back({ x, y, 4 }); k++;
			const V2 u{ fd::cos(a), fd::sin(a) }, v{ -u.y, u.x };
			const int tone = r.below(1000);
			if (dice < (vans ? 0.8 : 0.25)) {
things.push_back({ "caravan", x, y, a, 0.2, tone });
				things.push_back({ "cafe_table", x + v.x * 2.4, y + v.y * 2.4, a, -100, tone });
				for (int e : { -1, 1 }) things.push_back({ "cafe_chair", x + v.x * 2.4 + u.x * e * 0.75, y + v.y * 2.4 + u.y * e * 0.75, a + (e > 0 ? PI / 2 : -PI / 2), -100, tone });
			} else {
				things.push_back({ "tent", x, y, a, 0.2, tone });
				g.out.huts.push_back({ x + u.x * 1.9, y + u.y * 1.9, surface(x, y), a, "tent" });
				if (dice > 0.7) things.push_back({ "cafe_chair", x + u.x * 2.2 + v.x * 1.2, y + u.y * 2.2 + v.y * 1.2, a, 0.2, tone });
				if (dice > 0.88) things.push_back({ "picnic", x + v.x * 3.2, y + v.y * 3.2, a, 0.2, tone });
			}
		}
	}

	// ---------- open-air pools ----------
	void pool(const Pts &ring0, const Tags &t, int64_t id) {
		Pts ring = ring0;
		const double area = std::fabs(polygon_area(ring));
		if (!(polygon_area(ring) >= 0)) std::reverse(ring.begin(), ring.end());
		Stream r(double(id), 96);
		const int f = g.feat("landcover", "pool_deck", { 'w', id, &t });
		const double wide = area > 90 ? 2.4 : 1.2;
		const Kit k{ g.ms, "pole", f };
		for (size_t i = 0; i < ring.size(); i++) {
			const Pt &a = ring[i], &b = ring[(i + 1) % ring.size()];
			const double L = jhypot(b.x - a.x, b.y - a.y);
			if (L < 0.3) continue;
			const V2 u{ (b.x - a.x) / L, (b.y - a.y) / L }, n{ u.y, -u.x };
			const double mx = (a.x + b.x) / 2 + n.x * wide / 2, my = (a.y + b.y) / 2 + n.y * wide / 2, h = surface(mx, my);
			if (!inside(mx, my)) continue;
			rect(g.ms.get("path", "path_paved"), mx, my, u, L + wide * 1.9, wide, h + 0.045 + 0.002 * double(i % 5), f);
			k.box("paint_white", (a.x + b.x) / 2 + n.x * 0.1, (a.y + b.y) / 2 + n.y * 0.1, u, L, 0.22, h - 0.3, h + 0.1);
			if (area < 90) continue;
			// Starting blocks on the short sides, ladders on the long ones; loungers all around.
			const bool shorts = area > 200 && L > 6 && L * L < area * 0.75;
			if (shorts) for (int e = 0, m = int(L / 2.5); e < m; e++) { const double s = L * (e + 0.5) / m; k.box("paint_blue", a.x + u.x * s + n.x * 0.5, a.y + u.y * s + n.y * 0.5, u, 0.5, 0.5, h, h + 0.6); }
			else if (L > 5) for (double s : { 1.2, L - 1.2 }) for (double e : { -0.25, 0.25 }) {
				const double x = a.x + u.x * (s + e), y = a.y + u.y * (s + e);
				k.rod("steel_white", pt(x + n.x * 0.45, y + n.y * 0.45, h), pt(x + n.x * 0.3, y + n.y * 0.3, h + 0.75), 0.05, 4); k.rod("steel_white", pt(x + n.x * 0.3, y + n.y * 0.3, h + 0.75), pt(x - n.x * 0.12, y - n.y * 0.12, h - 0.2), 0.05, 4);
			}
			for (double row : { wide + 1.6, wide + 4.4 }) for (double s = 1; s < L; s += 1.7) {
				if (r() < 0.45) continue;
				const double x = a.x + u.x * s + n.x * row, y = a.y + u.y * s + n.y * row;
				bool wet = pl.on_bare(x, y);
				if (wet || !inside(x, y) || pl.near_way(x, y, 0.6)) continue;
				const int tone = r.below(1000);
				things.push_back({ "lounger", x, y, fd::atan2(n.y, n.x) + (r() - 0.5) * 0.3, 0.3, tone });
				if (r() < 0.3) things.push_back({ "parasol", x + u.x * 0.85, y + u.y * 0.85, 0, 0.3, tone });
			}
		}
		if (area > 260) tower(ring, f);
	}
	// Boards at 1, 3 and 5 m, over the middle of a short side.
	void tower(const Pts &ring, int f) {
		const V2 u = axis_of(ring);
		size_t at = 0;
		double best = INF;
		for (size_t i = 0; i < ring.size(); i++) { const Pt &a = ring[i], &b = ring[(i + 1) % ring.size()]; const double L = jhypot(b.x - a.x, b.y - a.y), c = std::fabs((b.x - a.x) * u.x + (b.y - a.y) * u.y) / jmax(L, 0.1); if (L > 5 && c + (i ? 0.01 : 0) < best) { best = c + (i ? 0.01 : 0); at = i; } }
		const Pt &a = ring[at], &b = ring[(at + 1) % ring.size()];
		const double L = jhypot(b.x - a.x, b.y - a.y);
		const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L }, n{ t.y, -t.x };
		const double x = (a.x + b.x) / 2 + n.x * 2.4, y = (a.y + b.y) / 2 + n.y * 2.4, h = surface(x, y);
		if (!free(x, y, 1.6)) return;
		const Kit k{ g.ms, "pole", f };
		for (double e : { -0.9, 0.9 }) for (double o : { -0.9, 0.9 }) k.box("concrete", x + t.x * e + n.x * o, y + t.y * e + n.y * o, t, 0.24, 0.24, h - 0.1, h + 5.0);
		const double Z[] = { 1.0, 3.0, 5.0 };
		for (int i = 0; i < 3; i++) {
			const double z = h + Z[i], s = (i - 1) * 0.65;
			k.box("concrete", x, y, t, 2.1, 2.1, z - 0.16, z);
			k.box("paint_blue", x + t.x * s - n.x * 2.4, y + t.y * s - n.y * 2.4, n, 3.4, 0.5, z, z + 0.07);
			for (double e : { -1.0, 1.0 }) k.rod("steel_white", pt(x + t.x * e + n.x * 1.0, y + t.y * e + n.y * 1.0, z + 0.95), pt(x + t.x * e - n.x * 1.0, y + t.y * e - n.y * 1.0, z + 0.95), 0.05, 4);
		}
		for (double e : { -0.25, 0.25 }) k.rod("steel_white", pt(x + t.x * e + n.x * 1.15, y + t.y * e + n.y * 1.15, h), pt(x + t.x * e + n.x * 1.15, y + t.y * e + n.y * 1.15, h + 6), 0.05, 4);
		for (double z = 0.3; z < 5.9; z += 0.3) k.rod("steel_white", pt(x - t.x * 0.25 + n.x * 1.15, y - t.y * 0.25 + n.y * 1.15, h + z), pt(x + t.x * 0.25 + n.x * 1.15, y + t.y * 0.25 + n.y * 1.15, h + z), 0.035, 3);
		g.out.points.insert(g.out.points.end(), { x, y, 1.3 });
		keep(corners(x, y, t, 2.6, 2.6));
	}
	void run() {
		int plots = 700, camps = 24, pools = 60;
		for (const Cover &c : g.covers) {
			if (!c.osm.tags || c.area < 30) continue;
			const Tags &t = *c.osm.tags;
			if (t["landuse"] == "allotments" && c.area > 250) allotments(c, plots);
			else if (t["tourism"].in({ "camp_site", "caravan_site" }) && camps-- > 0) campsite(c);
			else if (t["leisure"] == "swimming_pool" && pools-- > 0) pool(c.outer, t, c.osm.id);
		}
		if (g.o.buildings) cafes();
		if (g.o.parked_vehicles) ranks();
		washes();
		put_things(g, pl, things);
	}
};
} // namespace

// A hall one drives through: walls left and right, portals with brushes, open above. u: the way through.
void emit_wash(Gen &g, double x, double y, double h, V2 u, double L, double W) {
	const int f = g.feat("pole", "car_wash");
	const Kit k{ g.ms, "pole", f };
	const V2 v{ -u.y, u.x };
	auto at = [&](double a, double b, double z) { return pt(x + u.x * a + v.x * b, y + u.y * a + v.y * b, h + z); };
	auto box = [&](const char *m, double a, double b, double l, double w, double z0, double z1) { const Pt p = at(a, b, 0); k.box(m, p.x, p.y, u, l, w, h + z0, h + z1); };
	rect(g.ms.get("parking_lot", "road_concrete"), x, y, u, L + 3, W, h + 0.05, f);
	for (int s : { -1, 1 }) {
		const double b = s * (W / 2 + 0.12);
		box("concrete_wall", 0, b, L, 0.24, -0.2, 0.9); box("glass_dim", 0, b, L, 0.08, 0.9, 2.5); box("paint_blue", 0, b, L, 0.3, 2.5, 2.85);
		for (int i = 0; i <= 3; i++) box("steel_white", -L / 2 + 0.1 + (L - 0.2) * i / 3, b, 0.14, 0.3, 0, 2.9);
		const Pt p = at(-L / 2, b, 0), q = at(L / 2, b, 0);
		g.out.lines.push_back({ { float(p.x), float(p.y), float(q.x), float(q.y) }, 0.3, 2.8 });
		// Upright brushes; the turning is done by scripts/world/works.gd.
		const Pt r = at(-1.2, s * (W / 2 - 0.55), 0);
		g.out.movers.push_back({ "brush", r.x, r.y, h + 0.15, fd::atan2(u.y, u.x), 0.55 });
		const Pt w = at(L / 2 - 0.6, s * (W / 2 - 0.25), 0);
		g.out.work_lights.insert(g.out.work_lights.end(), { w.x, w.y, h + 2.4, 0 });
	}
	for (double a : { -L / 2 + 0.2, -1.2, L / 2 - 0.2 }) box(a == -1.2 ? "paint_yellow" : "paint_blue", a, 0, 0.36, W + 0.5, 2.85, a == -1.2 ? 3.1 : 3.3);
	for (int s : { -1, 1 }) box("paint_yellow", -1.2, s * (W / 2 - 0.12), 0.4, 0.16, 0, 2.85);
	// Foam, painted along the edge above the ways in.
	for (int e : { -1, 1 }) for (int i = 0; i < 7; i++) { const Pt p = at(e * (L / 2 + 0.02), (i - 3) * W / 7.5, 3.32 + 0.1 * (i % 2)); k.tube("paint_white", p.x, p.y, 0.26, 0.14, p.h - 0.12, p.h + 0.14, true, 7); }
	g.out.washes.push_back({ x, y, h, fd::atan2(u.y, u.x), "" });
}
bool is_wash(const Footprint &fp, double &x, double &y, V2 &u, double &L, double &W) {
	const Tags &t = *fp.tags;
	if (t["amenity"] != "car_wash" || fp.part || fp.outer.size() < 4 || std::fabs(polygon_area(fp.outer)) > 500) return false;
	u = axis_of(fp.outer);
	Bounds q;
	for (const Pt &p : fp.outer) q.add(p.x * u.x + p.y * u.y, -p.x * u.y + p.y * u.x);
	const double a = q.x1 - q.x0, b = q.y1 - q.y0, cu = (q.x0 + q.x1) / 2, cv = (q.y0 + q.y1) / 2;
	if (a < 6 || b < 4.4) return false;
	x = cu * u.x - cv * u.y; y = cu * u.y + cv * u.x; L = jmin(a, 16.0); W = jmin(b - 0.5, 4.8);
	return true;
}
void emit_town(Gen &g, Places &pl, const HeightFn &surface, std::vector<Spot> &avoid) { Town(g, pl, surface, avoid).run(); }
} // namespace osmcore::gen
