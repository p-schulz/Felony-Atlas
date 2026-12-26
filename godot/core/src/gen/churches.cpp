// Churches (option churches; the web edition has none of it). Most maps only know the outline of a
// church: it is taken apart into nave, aisles, transept and towers, which are houses like all others
// and are united by masonry.cpp. Then what makes a church one goes on the walls that are left to see:
// arched windows with tracery, buttresses, portals, a rose, friezes, belfries, clocks, spires.
#include "kit.h"

namespace osmcore::gen {
namespace {
double dice(double id, double k) { return hash3(id, 77, k); }
// Colours as words or #rrggbb. 0: none, 1: red, 2: green, 3: dark or grey, 4: light
int tone(Str c) {
	if (!c) return 0;
	std::string s(c);
	if (s.size() == 7 && s[0] == '#') {
		const int v = int(std::strtol(s.c_str() + 1, nullptr, 16)), r = v >> 16, g = v >> 8 & 255, b = v & 255;
		return g > r + 12 && g >= b ? 2 : r > g + 30 && r > b + 30 ? 1 : r + g + b > 480 ? 4 : 3;
	}
	if (c.in({ "red", "maroon", "brown", "darkred", "firebrick", "indianred", "sienna", "orange" })) return 1;
	if (c.in({ "green", "darkgreen", "seagreen", "darkseagreen", "teal", "turquoise", "lightgreen", "olive" })) return 2;
	return c.in({ "white", "beige", "ivory", "yellow", "lightyellow", "lightgrey", "lightgray", "cream" }) ? 4 : 3;
}
bool kin(Str b) { return b.in({ "church", "cathedral", "chapel", "basilica", "minster", "monastery", "abbey", "bell_tower", "campanile" }); }
Pts cut(const Pts &poly, double nx, double ny, double c) {
	Pts out;
	for (size_t i = 0; i < poly.size(); i++) {
		const Pt &a = poly[i], &b = poly[(i + 1) % poly.size()];
		const double da = nx * a.x + ny * a.y - c, db = nx * b.x + ny * b.y - c;
		if (da <= 0) out.push_back(a);
		if ((da < 0 && db > 0) || (da > 0 && db < 0)) { const double t = da / (da - db); out.push_back(pt(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)); }
	}
	return out;
}
} // namespace

bool is_church(const Tags &t) {
	const Str b = t["building"], r = t["religion"];
	if (r && r != "christian") return false;
	return b.in({ "church", "cathedral", "chapel", "basilica", "minster" }) || (t["amenity"] == "place_of_worship" && r == "christian" && b.in({ "yes", "religious" })) || (b.in({ "bell_tower", "campanile" }))
		|| (b && t["man_made"].in({ "campanile", "bell_tower" })) || (b && t["tower:type"] == "bell_tower");
}

Holy church_style(const Gen &g, const Footprint &fp) {
	const Tags &t = *fp.tags;
	Holy h;
	h.id = double(fp.osm.id);
	const Str arch = t["building:architecture"], mat = t["building:material"], den = t["denomination"], rm = t["roof:material"];
	h.rich = t["building"].in({ "cathedral", "basilica", "minster" });
	h.small = t["building"] == "chapel";
	const double r = dice(h.id, 1);
	if (arch.contains("goth")) h.style = Gothic;
	else if (arch.contains("roman")) h.style = Romanesque;
	else if (arch.contains("baro") || arch.contains("class") || arch.contains("rococo") || arch.contains("renaiss")) h.style = Baroque;
	else if (den.contains("orthodox")) h.style = Baroque;
	else h.style = h.rich ? (r < 0.72 ? Gothic : Romanesque) : r < 0.5 ? Gothic : r < 0.75 ? Romanesque : Baroque;
	const bool north = Str(g.o.country).in({ "de", "nl", "dk", "pl", "be", "gb", "us", "se", "lt", "lv", "ee" });
	const double w = dice(h.id, 2);
	const int c = tone(t["building:colour"]);
	h.wall = mat.contains("brick") || c == 1 ? "church_brick" : mat.contains("plaster") || h.style == Baroque ? "church_plaster" : mat.contains("stone") ? "church_stone"
		: h.style == Romanesque && c == 4 ? "church_plaster" : north && !h.rich && g.o.lat > 51.5 && w < 0.4 ? "church_brick" : w < 0.7 ? "church_stone" : "church_stone_grey";
	const int rc = rm.contains("copper") ? 2 : rm.contains("slate") || rm.contains("metal") ? 3 : rm.contains("tile") ? 1 : tone(t["roof:colour"]);
	h.roof = rc == 2 ? "church_copper" : rc == 3 ? "church_slate" : rc == 1 || dice(h.id, 3) < 0.55 ? "roof_red" : "church_slate";
	h.spire = rc == 2 || (rc == 0 && (h.style == Baroque || dice(h.id, 4) < 0.45)) ? "church_copper" : rc == 1 ? "roof_red" : "church_slate";
	return h;
}

// A bare outline -> its parts. false: leave it in one piece.
bool plan_church(const Gen &g, const Footprint &fp, const Pts &mapped, std::deque<HolyPart> &store, std::vector<HolyPart *> &out) {
	const Tags &t = *fp.tags;
	const double area = std::fabs(polygon_area(fp.outer));
	if (fp.outer.size() < 3 || area < 25) return false;
	const HouseBox box = house_box(fp.outer);
	if (!box.ok) return false;
	const Holy look = church_style(g, fp);
	const Str shape = t["roof:shape"];
	auto num = [&](const char *k) { return parse_length(t[k]).value_or(0); };
	const double told = num("height") > 0 ? num("height") : num("est_height");
	Pts outer = fp.outer;
	if (!(polygon_area(outer) >= 0)) std::reverse(outer.begin(), outer.end());
	auto add = [&](const Pts &ring, Holy h) {
		store.push_back({ fp, h });
		HolyPart &p = store.back();
		p.fp.outer = ring; p.fp.holes.clear();
		p.look.of = &fp;
		out.push_back(&p);
		return &p;
	};
	const Str b = t["building"];
	const double side = std::sqrt(area);
	// A tower of its own.
	if (b.in({ "bell_tower", "campanile" }) || t["man_made"].in({ "campanile", "bell_tower" }) || t["tower:type"] == "bell_tower" || (area < 230 && box.A < box.B * 1.5 && told > side * 1.9)) {
		Holy h = look;
		h.role = Tower; h.portal = true; h.clock = side > 4;
		h.shape = shape ? std::string(shape) : h.style == Baroque ? "onion" : h.style == Gothic ? "spire" : "pyramidal";
		const double T = told > 0 ? told : side * 4.5;
		h.roofH = num("roof:height") > 0 ? num("roof:height") : jmin(T * 0.45, side * (h.shape == "onion" ? 1.6 : h.shape == "spire" ? 2.3 : h.style == Gothic ? 1.7 : 1.0));
		h.eave = T - (told > 0 ? h.roofH : 0);
		add(outer, h);
		return true;
	}
	if (!fp.holes.empty() || shape == "flat" || (shape && !shape.in({ "gabled", "hipped", "half-hipped", "half_hipped", "side_hipped", "gambrel", "mansard", "saltbox", "pyramidal", "round" }))) return false;
	// How wide it is along its length.
	constexpr int N = 40;
	double lo[N], hi[N];
	std::vector<double> ws, ls, hs;
	auto U = [&](const Pt &p) { return (p.x - box.cx) * box.u.x + (p.y - box.cy) * box.u.y; };
	auto V = [&](const Pt &p) { return -(p.x - box.cx) * box.u.y + (p.y - box.cy) * box.u.x; };
	auto at = [&](double a, double c) { return pt(box.cx + box.u.x * a - box.u.y * c, box.cy + box.u.y * a + box.u.x * c); };
	for (int i = 0; i < N; i++) {
		const double c = box.A * (2 * (i + 0.5) / N - 1);
		lo[i] = INF; hi[i] = -INF;
		for (size_t k = 0; k < outer.size(); k++) {
			const Pt &p = outer[k], &q = outer[(k + 1) % outer.size()];
			const double a = U(p) - c, e = U(q) - c;
			if ((a > 0) == (e > 0)) continue;
			const double v = V(p) + (V(q) - V(p)) * a / (a - e);
			lo[i] = jmin(lo[i], v); hi[i] = jmax(hi[i], v);
		}
		if (!(hi[i] > lo[i])) return false;
		ws.push_back(hi[i] - lo[i]); ls.push_back(lo[i]); hs.push_back(hi[i]);
	}
	auto median = [](std::vector<double> v) { std::sort(v.begin(), v.end()); return v[v.size() / 2]; };
	const double wm = median(ws), l0 = median(ls), l1 = median(hs), W = l1 - l0, L = 2 * box.A;
	if (W < 3) return false;
	int from = -1, to = -1;
	for (int i = 0; i < N; i++) {
		if (hi[i] - lo[i] < wm * 1.28 || hi[i] - lo[i] < wm + 2.5) continue;
		int j = i;
		while (j + 1 < N && hi[j + 1] - lo[j + 1] > wm * 1.25) j++;
		if (j - i > to - from && i > 0 && j < N - 1 && (j - i + 1) < N * 0.5) { from = i; to = j; }
		i = j;
	}
	// The front: away from the narrow end (the choir), else in the west, else at the street.
	auto end = [&](int s) { double w = 0; for (int i = 0; i < 4; i++) w += ws[size_t(s > 0 ? N - 1 - i : i)] / 4; return w; };
	const double e0 = end(-1), e1 = end(1);
	int west = box.u.x > 0 ? -1 : 1;
	if (std::fabs(e0 - e1) > 0.12 * W) west = e0 > e1 ? -1 : 1;
	else if (from >= 0 && std::abs((N - 1 - to) - from) > 4) west = N - 1 - to > from ? 1 : -1;
	else if (std::fabs(box.u.x) < 0.5 && g.road_near) {
		double d[2];
		for (int k = 0; k < 2; k++) { const Pt p = at(k ? box.A : -box.A, 0); V2 r; d[k] = g.road_near(p.x, p.y, r) ? jhypot(r.x - p.x, r.y - p.y) : 99; }
		west = d[1] < d[0] ? 1 : -1;
	}
	const bool choir = (west > 0 ? e0 : e1) < 0.8 * W;
	// Is there a tower on the map already?
	bool tower = !look.small && W >= 7 && area >= 150;
	bool beside = false;
	for (const Footprint &o : g.net.footprints) {
		if (&o == &fp || o.outer.empty() || std::fabs(o.outer[0].x - box.cx) > box.A + 60 || std::fabs(o.outer[0].y - box.cy) > box.A + 60) continue;
		const Tags &q = *o.tags;
		if (!(kin(q["building"]) || q["man_made"].in({ "tower", "campanile", "bell_tower" }) || q["tower:type"] == "bell_tower")) continue;
		for (const Pt &p : o.outer) { const double a = U(p), c = V(p); if (std::fabs(a) < box.A + 4 && std::fabs(c) < box.B + 4) { beside = true; if (std::fabs(a) > box.A * 0.7) west = a > 0 ? 1 : -1; break; } }
	}
	double far = 0.35 * box.A;                   // towers stand in front, mostly
	for (const Pt &p : mapped) { beside = true; if (std::fabs(U(p)) > far) { far = std::fabs(U(p)); west = U(p) > 0 ? 1 : -1; } }
	if (beside) tower = false;
	const double pitch = look.style == Gothic ? 1.35 : look.style == Baroque ? 0.95 : 0.85;
	const bool aisled = W >= 15.5 || (look.rich && W >= 12);
	const double core = aisled ? W * 0.5 : W;
	double roofH = num("roof:height") > 0 ? num("roof:height") : jmin(14, core / 2 * pitch);
	double eave = look.rich ? std::clamp(W * 0.8, 13.0, 26.0) : look.small ? std::clamp(2.5 + W * 0.3, 3.6, 6.0) : std::clamp(4.2 + W * 0.45, 5.5, 14.0);
	double T = 0;                               // the tower, all of it
	if (told > 0) { if (tower && told > 2.1 * W) T = told; else eave = jmax(told - roofH, told * 0.55); roofH = jmin(roofH, told * 0.6); }
	const double ridge = eave + roofH;
	V2 u = box.u;
	if (west < 0) u = { -u.x, -u.y };           // from now on u points to the front
	auto slab = [&](Pts p, double a0, double a1, double c0, double c1) {      // along box.u and across
		const V2 n = box.u, m{ -n.y, n.x };
		const double o = box.cx * n.x + box.cy * n.y, q = box.cx * m.x + box.cy * m.y;
		if (a1 < box.A) p = cut(p, n.x, n.y, o + a1);
		if (a0 > -box.A) p = cut(p, -n.x, -n.y, -(o + a0));
		if (c1 < box.B) p = cut(p, m.x, m.y, q + c1);
		if (c0 > -box.B) p = cut(p, -m.x, -m.y, -(q + c0));
		p = dedupe(p, 0.02);
		while (p.size() > 3 && dist(p.front(), p.back()) < 0.02) p.pop_back();
		return p;
	};
	auto good = [&](const Pts &p) { return p.size() >= 3 && std::fabs(polygon_area(p)) > 6 && simple_polygon(p); };
	Holy h = look;
	h.u = u; h.shape = "gabled"; h.apse = choir;
	Pts body = outer, arm;
	if (from >= 0) {
		const double a0 = box.A * (2.0 * from / N - 1), a1 = box.A * (2.0 * (to + 1) / N - 1);
		// To the corners that are really there.
		auto snap = [&](double a) { double best = 0.06 * L, r = a; for (const Pt &p : outer) if (std::fabs(U(p) - a) < best) { best = std::fabs(U(p) - a); r = U(p); } return r; };
		body = slab(outer, -INF, INF, l0 - 0.02, l1 + 0.02); arm = slab(outer, snap(a0), snap(a1), -INF, INF);
		if (!good(body) || !good(arm)) { body = outer; arm.clear(); }
	}
	// Round a choir the aisles go on as an ambulatory.
	const double back = choir ? -box.A + (W - core) / 2 : -INF;
	const Pts mid = aisled ? slab(body, west > 0 ? back : -INF, west > 0 ? INF : -back, (l0 + l1) / 2 - core / 2, (l0 + l1) / 2 + core / 2) : Pts();
	const bool split = aisled && good(mid);
	{
		Holy n = h;
		n.role = Nave; n.eave = eave; n.roofH = roofH; n.portal = !beside || !mapped.empty(); n.turret = !tower && !beside && !look.rich;
		if (split) {
			Holy a = h;
			a.role = Aisle; a.eave = jmax(4, eave * 0.52); a.roofH = jmin(W / 2 * 0.55, (eave - a.eave) * 1.6); a.reach = W / 2 - core / 2; a.over = eave;
			n.upper = a.eave; n.fleche = look.rich;
			add(mid, n);                         // first: of walls in one plane it keeps its own
			add(body, a);
		} else add(body, n);
	}
	if (!arm.empty()) {
		Holy a = h;
		const double w = std::fabs(U(arm[0]) - U(arm[0])) + (box.A * 2 * (to - from + 1) / N);
		a.role = Arm; a.u = { -u.y, u.x }; a.apse = false; a.roofH = jmin(roofH * (split ? 1 : 0.92), w / 2 * pitch); a.eave = split ? eave : eave + (roofH - a.roofH) * 0.2;
		add(arm, a);
	}
	if (tower) {
		const double cv = (l0 + l1) / 2, m = 0.02;
		// The front may lie further back than the box.
		auto put = [&](double c, double s) {
			double f = -INF;
			for (const Pt &p : outer) if (std::fabs(V(p) - c) < s / 2 + 0.5) f = jmax(f, U(p) * west);
			double g0 = INF;
			for (size_t k = 0; k < outer.size(); k++) for (double q : { c - s / 2 + 0.05, c + s / 2 - 0.05 }) {
				const Pt &p = outer[k], &e = outer[(k + 1) % outer.size()];
				const double a = V(p) - q, b2 = V(e) - q;
				if ((a > 0) == (b2 > 0)) continue;
				const double x = (U(p) + (U(e) - U(p)) * a / (a - b2)) * west;
				if (x > f - s * 0.6) g0 = jmin(g0, x);
			}
			if (g0 == INF) return false;
			const double a1 = g0 - 0, a0 = a1 - s;
			Pts r{ at(west * a0, c - s / 2 + m), at(west * a1, c - s / 2 + m), at(west * a1, c + s / 2 - m), at(west * a0, c + s / 2 - m) };
			if (!(polygon_area(r) >= 0)) std::reverse(r.begin(), r.end());
			for (const Pt &p : r) if (!inside_ring(pt(p.x + (at(west * (a0 + a1) / 2, c).x - p.x) * 0.06, p.y + (at(west * (a0 + a1) / 2, c).y - p.y) * 0.06), outer)) return false;
			Holy h2 = look;
			h2.role = Tower; h2.u = u; h2.clock = true; h2.portal = std::fabs(c - cv) < 0.1; h2.west = true; h2.inner = eave;
			h2.shape = h2.style == Baroque ? "onion" : h2.style == Gothic ? "spire" : "pyramidal";
			const double k = h2.shape == "onion" ? 1.6 : h2.shape == "spire" ? 2.5 : 1.0;
			h2.roofH = T > 0 ? jmin(s * k, T * 0.45) : s * k;
			h2.eave = T > 0 ? T - h2.roofH : ridge * (look.rich ? 1.35 : 1.12) + 1.5 + 3 * dice(look.id, 5);
			add(r, h2);
			return true;
		};
		bool ok = false;
		if (look.rich && W > 14) { const double s = std::clamp(W * 0.29, 4.5, 11.0); ok = put(l0 + s / 2, s); ok = put(l1 - s / 2, s) || ok; }
		const double s = std::clamp(W * 0.44, 4.0, 8.5);
		if (!ok) ok = put(cv, s) || put(l0 + s / 2, s) || put(l1 - s / 2, s);
		if (ok) for (HolyPart *p : out) if (p->look.role == Nave) { bool central = false; for (HolyPart *q : out) central = central || (q->look.role == Tower && q->look.portal); p->look.portal = !central; p->look.rose = !central; }
		if (!ok) for (HolyPart *p : out) if (p->look.role == Nave) p->look.turret = true;
	}
	return true;
}

// What the mapped part of a church is.
Holy part_of_church(const Gen &g, const Footprint &whole, const Footprint &part, bool under, bool topped) {
	Holy h = church_style(g, whole);
	const Tags &t = *part.tags;
	const Str shape = t["roof:shape"];
	auto num = [&](const char *k) { return parse_length(t[k]).value_or(0); };
	const double area = std::fabs(polygon_area(part.outer)), side = std::sqrt(area), H = num("height"), low = num("min_height");
	h.of = &whole; h.mapped = true;
	const int c = tone(t["roof:colour"]);
	if (c) h.roof = h.spire = c == 2 ? "church_copper" : c == 1 ? "roof_red" : "church_slate";
	h.role = area < 260 && H - low > side * 1.5 ? Tower : Nave;
	h.portal = h.role == Tower && !(low > 0); h.clock = h.role == Tower && !topped && side > 4;
	if (h.role == Tower && !shape && !topped && !under) { h.shape = h.style == Baroque ? "onion" : "pyramidal"; h.roofH = jmin(H * 0.4, side * (h.style == Baroque ? 1.4 : 1.6)); }
	else if (shape.in({ "dome", "onion", "cone", "pyramidal" })) h.shape = std::string(shape);
	return h;
}

// ---------- on the walls ----------
namespace {
struct Dresser {
	Gen &g;
	const Holy &h;
	const std::vector<WallBit> &bits;
	const Pts &ring;
	double base, top;
	const HeightFn &ground;
	int f;
	Kit k{ g.ms, "building", f };
	std::vector<Pt> miter{};
	const char *trim = "church_trim";

	Dresser(Gen &g_, const Holy &h_, const std::vector<WallBit> &b, const Pts &r, double base_, double top_, const HeightFn &gr, int f_) : g(g_), h(h_), bits(b), ring(r), base(base_), top(top_), ground(gr), f(f_) {
		const int n = int(ring.size());
		for (int i = 0; i < n; i++) {
			const Front a = wall((i + n - 1) % n), c = wall(i);
			const double q = 1 + a.n.x * c.n.x + a.n.y * c.n.y;
			miter.push_back(q > 0.3 ? pt((a.n.x + c.n.x) / q, (a.n.y + c.n.y) / q) : pt(c.n.x, c.n.y));
		}
		if (h.style != Baroque && std::string_view(h.wall) == "church_plaster") trim = "church_stone";
	}
	Front wall(int i) const {
		const Pt &a = ring[size_t(i)], &b = ring[(size_t(i) + 1) % ring.size()];
		Front w; w.a = a; w.b = b; w.L = jhypot(b.x - a.x, b.y - a.y);
		w.t = { (b.x - a.x) / jmax(w.L, 1e-6), (b.y - a.y) / jmax(w.L, 1e-6) }; w.n = { w.t.y, -w.t.x };
		return w;
	}
	// Is there a wall to see at s, z?
	bool open(int i, double s, double z) const { for (const WallBit &b : bits) if (b.edge == i && s >= b.s0 - 0.01 && s <= b.s1 + 0.01) { const double t = (s - b.s0) / jmax(b.s1 - b.s0, 1e-6); if (z >= b.lo0 + (b.lo1 - b.lo0) * t - 0.05 && z <= b.hi0 + (b.hi1 - b.hi0) * t + 0.05) return true; } return false; }
	bool open(int i, double s0, double s1, double z0, double z1) const { for (double a : { 0.0, 0.5, 1.0 }) for (double b : { 0.0, 0.35, 0.7, 1.0 }) if (!open(i, s0 + (s1 - s0) * a, z0 + (z1 - z0) * b)) return false; return true; }
	bool arch_open(int i, double s, double w, double z0, double z1) const { return open(i, s - w / 2, s + w / 2, z0, z1 - w * 0.7) && open(i, s, z1); }
	bool neighbour(const Pt &p) const { return g.old_town_other && g.old_town_other(p, h.of); }
	Pt at(const Front &w, double s, double out, double z) const { return pt(w.a.x + w.t.x * s + w.n.x * out, w.a.y + w.t.y * s + w.n.y * out, z); }
	// A course from s0 to s1, round the corners where it starts or ends at one. slope: how much lower its front edge is.
	void band(const char *mat, int i, double s0, double s1, double z0, double z1, double out, double slope = 0) {
		const Front w = wall(i);
		MeshBuf &m = k.m(mat);
		const bool c0 = s0 < 0.02, c1 = s1 > w.L - 0.02;
		const Pt &m0 = miter[size_t(i)], &m1 = miter[(size_t(i) + 1) % ring.size()];
		auto P = [&](bool last, double o, double z) { if (last ? c1 : c0) { const Pt &c = last ? w.b : w.a, &q = last ? m1 : m0; return pt(c.x + q.x * o, c.y + q.y * o, z); } return at(w, last ? s1 : s0, o, z); };
		const Pt n = pt(w.n.x, w.n.y);
		const double L = s1 - s0, zf = z1 - slope;
		const std::vector<Span> uv{ { s0, z0 - base }, { s0 + L, z0 - base }, { s0 + L, zf - base }, { s0, zf - base } }, tv{ { s0, 0 }, { s0 + L, 0 }, { s0 + L, out }, { s0, out } };
		m.face({ P(0, out, z0), P(1, out, z0), P(1, out, zf), P(0, out, zf) }, n, f, &uv);
		m.face({ P(0, out, zf), P(1, out, zf), P(1, 0, z1), P(0, 0, z1) }, pt(w.n.x * 0.1, w.n.y * 0.1, 1), f, &tv);
		if (z0 > base + 1) m.face({ P(0, 0, z0), P(1, 0, z0), P(1, out, z0), P(0, out, z0) }, pt(0, 0, -1), f, &tv);
		for (int e = 0; e < 2; e++) if (!(e ? c1 : c0)) m.face({ P(e, 0, z0), P(e, out, z0), P(e, out, zf), P(e, 0, z1) }, pt(w.t.x * (e ? 1 : -1), w.t.y * (e ? 1 : -1)), f);
	}
	// The same along a whole wall, where it is free.
	void course(const char *mat, int i, double z0, double z1, double out, double slope = 0) {
		const double L = wall(i).L;
		const int n = std::max(1, int(L / 0.5));
		double from = -1;
		for (int j = 0; j <= n; j++) {
			const bool ok = j < n && open(i, L * (j + 0.5) / n, (z0 + z1) / 2);
			if (ok && from < 0) from = L * j / n;
			if (!ok && from >= 0) { band(mat, i, from, L * j / n, z0, z1, out, slope); from = -1; }
		}
	}
	// The outline of an arched opening, from its lower left corner over the arch to the lower right.
	static std::vector<Span> arch(double w, double z0, double spring, bool pointed, int n) {
		std::vector<Span> p{ { -w / 2, z0 } };
		if (pointed) {
			for (int j = 0; j <= n; j++) { const double a = PI - PI / 3 * j / n; p.push_back({ w / 2 + fd::cos(a) * w, spring + fd::sin(a) * w }); }
			for (int j = n - 1; j >= 0; j--) { const double a = PI / 3 * j / n; p.push_back({ -w / 2 + fd::cos(a) * w, spring + fd::sin(a) * w }); }
		} else for (int j = 0; j <= 2 * n; j++) { const double a = PI - PI * j / (2 * n); p.push_back({ fd::cos(a) * w / 2, spring + fd::sin(a) * w / 2 }); }
		p.push_back({ w / 2, z0 });
		return p;
	}
	void pane(const char *mat, const Front &w, double s, double out, const std::vector<Span> &p, double z0) {
		Pts q;
		std::vector<Span> uv;
		for (const Span &c : p) { q.push_back(at(w, s + c.first, out, c.second)); uv.push_back({ c.first, c.second - z0 }); }
		k.m(mat).face(q, pt(w.n.x, w.n.y), f, &uv);
	}
	// A frame between two outlines with as many points: its front, its inner and its outer side.
	void frame(const char *mat, const Front &w, double s, const std::vector<Span> &in, const std::vector<Span> &ex, double back, double out, bool closed = false) {
		MeshBuf &m = k.m(mat);
		const size_t n = in.size();
		double run = 0;
		for (size_t j = 0; j + (closed ? 0 : 1) < n; j++) {
			const Span &a = in[j], &b = in[(j + 1) % n], &c = ex[(j + 1) % n], &d = ex[j];
			const double l = jhypot(c.first - d.first, c.second - d.second);
			const std::vector<Span> uv{ { 0, run }, { 0, run + l }, { 0.25, run + l }, { 0.25, run } };
			run += l;
			m.face({ at(w, s + a.first, out, a.second), at(w, s + b.first, out, b.second), at(w, s + c.first, out, c.second), at(w, s + d.first, out, d.second) }, pt(w.n.x, w.n.y), f, &uv);
			const double mx = (c.first + d.first - a.first - b.first) / 2, mz = (c.second + d.second - a.second - b.second) / 2;
			m.face({ at(w, s + a.first, back, a.second), at(w, s + b.first, back, b.second), at(w, s + b.first, out, b.second), at(w, s + a.first, out, a.second) }, pt(-w.t.x * mx, -w.t.y * mx, -mz), f, &uv);
			m.face({ at(w, s + d.first, 0, d.second), at(w, s + c.first, 0, c.second), at(w, s + c.first, out, c.second), at(w, s + d.first, out, d.second) }, pt(w.t.x * mx, w.t.y * mx, mz), f, &uv);
		}
	}
	// A bar in a window from one place to another.
	void bar(const char *mat, const Front &w, double s, Span a, Span b, double wide, double back, double out) {
		const double dx = b.first - a.first, dz = b.second - a.second, l = jhypot(dx, dz);
		if (l < 0.01) return;
		const double nx = -dz / l * wide / 2, nz = dx / l * wide / 2;
		MeshBuf &m = k.m(mat);
		auto P = [&](const Span &p, double q, double o) { return at(w, s + p.first + nx * q, o, p.second + nz * q); };
		m.face({ P(a, -1, out), P(b, -1, out), P(b, 1, out), P(a, 1, out) }, pt(w.n.x, w.n.y), f);
		for (int q : { -1, 1 }) m.face({ P(a, q, back), P(b, q, back), P(b, q, out), P(a, q, out) }, pt(w.t.x * nx * q, w.t.y * nx * q, nz * q), f);
	}
	double rise(double w) const { return h.style == Gothic ? w * 0.866 : w / 2; }
	void window(int i, double s, double w, double z0, double z1, const char *mat = "church_glass") {
		const Front q = wall(i);
		const bool pointed = h.style == Gothic;
		const double spring = jmax(z0 + 0.1, z1 - rise(w)), b = std::clamp(w * 0.16, 0.12, 0.3);
		const int n = w > 1.3 ? 5 : 3;
		const auto in = arch(w, z0, spring, pointed, n), ex = arch(w + 2 * b, z0, spring, pointed, n);
		pane(mat, q, s, 0.03, in, z0);
		frame(trim, q, s, in, ex, 0.03, 0.17);
		k.m(trim).box({ at(q, s - w / 2 - b * 1.6, 0, 0), at(q, s + w / 2 + b * 1.6, 0, 0), at(q, s + w / 2 + b * 1.6, 0.28, 0), at(q, s - w / 2 - b * 1.6, 0.28, 0) }, z0 - 0.2, z0, f);
		if (std::string_view(mat) != "church_glass") {       // louvres of a belfry
			const int m = std::max(3, int((spring - z0) / 0.34));
			for (int j = 0; j < m; j++) {
				const double z = z0 + (spring + rise(w) * 0.5 - z0) * (j + 0.3) / m, half = z < spring ? w / 2 : w * 0.3;
				k.m("church_slate").face({ at(q, s - half, 0.05, z + 0.22), at(q, s + half, 0.05, z + 0.22), at(q, s + half, 0.15, z), at(q, s - half, 0.15, z) }, pt(q.n.x, q.n.y, 0.6), f);
			}
			if (w > 1) bar(trim, q, s, { 0, z0 }, { 0, spring + rise(w) * 0.6 }, 0.16, 0.03, 0.17);
			return;
		}
		const double t = 0.09;
		if (h.style == Baroque) {                // glazing bars
			bar("paint_white", q, s, { 0, z0 }, { 0, z1 }, 0.06, 0.03, 0.07);
			for (double z = z0 + 0.8; z < spring + 0.1; z += 0.8) bar("paint_white", q, s, { -w / 2, z }, { w / 2, z }, 0.05, 0.03, 0.065);
			return;
		}
		if (w < 1.05) return;
		// Tracery: lights with arches of their own, and a wheel above them.
		const int lights = w > 2.3 ? 3 : 2;
		const double lw = w / lights, low = spring - lw * 0.35;
		for (int j = 1; j < lights; j++) bar(trim, q, s, { -w / 2 + lw * j, z0 }, { -w / 2 + lw * j, low }, t * 1.3, 0.03, 0.12);
		for (int j = 0; j < lights; j++) {
			const auto a = arch(lw, low, low, pointed, 2);
			for (size_t c = 1; c + 2 < a.size(); c++) { const double x = -w / 2 + lw * (j + 0.5); bar(trim, q, s, { x + a[c].first, a[c].second }, { x + a[c + 1].first, a[c + 1].second }, t, 0.03, 0.12); }
		}
		if (pointed || w > 1.6) wheel(q, s, spring + rise(w) * (pointed ? 0.44 : 0.36), w * (pointed ? 0.2 : 0.17), t, 0);
	}
	void wheel(const Front &q, double s, double z, double r, double t, int spokes) {
		const int n = r > 0.9 ? 16 : 8;
		std::vector<Span> in, ex;
		for (int j = 0; j < n; j++) { const double a = PI * 2 * j / n; in.push_back({ fd::cos(a) * (r - t), z + fd::sin(a) * (r - t) }); ex.push_back({ fd::cos(a) * r, z + fd::sin(a) * r }); }
		frame(trim, q, s, in, ex, 0.03, 0.12, true);
		for (int j = 0; j < spokes; j++) { const double a = PI * 2 * (j + 0.5) / spokes; bar(trim, q, s, { fd::cos(a) * r * 0.26, z + fd::sin(a) * r * 0.26 }, { fd::cos(a) * (r - t), z + fd::sin(a) * (r - t) }, t, 0.03, 0.11); }
	}
	void round(int i, double s, double z, double r) {
		const Front q = wall(i);
		const int n = 20;
		std::vector<Span> in, ex;
		for (int j = 0; j < n; j++) { const double a = PI * 2 * j / n; in.push_back({ fd::cos(a) * r, z + fd::sin(a) * r }); ex.push_back({ fd::cos(a) * r * 1.2, z + fd::sin(a) * r * 1.2 }); }
		pane("church_glass", q, s, 0.03, in, z);
		frame(trim, q, s, in, ex, 0.03, 0.22, true);
		if (r < 0.7) return;
		const int spokes = r > 1.6 ? 12 : 8;
		wheel(q, s, z, r * 0.3, 0.1, 0); wheel(q, s, z, r, 0.1, spokes);
		if (r > 1.2) for (int j = 0; j < spokes; j++) { const double a = PI * 2 * j / spokes, m = r * 0.8, e = r * 0.15; std::vector<Span> o, x; for (int c = 0; c < 6; c++) { const double b = PI * 2 * c / 6; o.push_back({ fd::cos(a) * m + fd::cos(b) * e * 0.65, z + fd::sin(a) * m + fd::sin(b) * e * 0.65 }); x.push_back({ fd::cos(a) * m + fd::cos(b) * e, z + fd::sin(a) * m + fd::sin(b) * e }); } frame(trim, q, s, o, x, 0.03, 0.1, true); }
	}
	void portal(int i, double s, double w, double z, double tall) {
		const Front q = wall(i);
		const bool pointed = h.style == Gothic;
		for (int j = 0; j < 2; j++) {                   // steps
			const double d = 0.75 + (1 - j) * 0.4, half = w / 2 + 0.9 + (1 - j) * 0.35;
			k.m(trim).box({ at(q, s - half, 0, 0), at(q, s + half, 0, 0), at(q, s + half, d, 0), at(q, s - half, d, 0) }, z - 0.6, z + 0.15 * (j + 1), f);
		}
		z += 0.3;
		const double spring = z + jmax(1.2, tall - rise(w));
		pane("church_door", q, s, 0.03, arch(w, z, spring, pointed, 5), z);
		const int rings = h.rich ? 4 : h.small ? 1 : 3;
		for (int j = 0; j < rings; j++) frame(j % 2 ? trim : h.wall, q, s, arch(w + 0.36 * j, z, spring, pointed, 5), arch(w + 0.36 * (j + 1), z, spring, pointed, 5), j ? 0.12 * (j - 1) + 0.12 : 0.03, 0.12 * (j + 1));
		if (h.style == Baroque) return;
		// A gable over it.
		const double e = w / 2 + 0.18 * rings + 0.25, a = spring + rise(w + 0.36 * rings) + 0.7, lo = spring + 0.1, o = 0.12 * rings;
		if (!open(i, s, a + 0.3)) return;
		bar(trim, q, s, { -e, lo }, { 0, a }, 0.24, 0, o); bar(trim, q, s, { e, lo }, { 0, a }, 0.24, 0, o);
		cross(at(q, s, o * 0.5, a), 0.8, q.t, trim);
	}
	void cross(const Pt &p, double H, V2 u, const char *mat) {
		const double t = H * 0.12;
		k.box(mat, p.x, p.y, u, t, t, p.h, p.h + H); k.box(mat, p.x, p.y, u, H * 0.6, t, p.h + H * 0.58, p.h + H * 0.58 + t);
	}
	void finial(const Pt &p, double H, V2 u) {
		k.tube("church_gold", p.x, p.y, 0.04 * H, 0.02 * H, p.h - 0.3, p.h + H * 0.45, true, 6);
		k.lathe("church_gold", p.x, p.y, { { 0.02 * H, p.h + 0.02 * H }, { 0.1 * H, p.h + 0.1 * H }, { 0.02 * H, p.h + 0.18 * H } }, 8);
		if (dice(h.id, 9) < 0.6) { cross(pt(p.x, p.y, p.h + H * 0.4), H * 0.6, u, "church_gold"); return; }
		// A cock instead.
		const double z = p.h + H * 0.45, e = H * 0.05;
		auto Q = [&](double a, double b) { return pt(p.x + u.x * a * H, p.y + u.y * a * H, z + b * H); };
		const std::vector<Pts> parts{ { Q(-0.12, 0.1), Q(0, 0), Q(0.14, 0.06), Q(0.16, 0.2), Q(-0.02, 0.14) }, { Q(0.1, 0.14), Q(0.2, 0.18), Q(0.17, 0.32), Q(0.09, 0.3) }, { Q(0.18, 0.24), Q(0.27, 0.22), Q(0.17, 0.29) }, { Q(-0.12, 0.08), Q(0, 0.14), Q(-0.2, 0.36), Q(-0.32, 0.24) } };
		for (const Pts &c : parts) for (int d : { -1, 1 }) { Pts r = c; for (Pt &v : r) { v.x -= u.y * d * e * 0.4; v.y += u.x * d * e * 0.4; } k.m("church_gold").face(r, pt(-u.y * d, u.x * d), f); }
	}
	void pinnacle(const Pt &p, double w, double z0, double z1) {
		const V2 u = h.u;
		k.box(trim, p.x, p.y, u, w, w, z0, z1);
		k.box(trim, p.x, p.y, u, w * 1.25, w * 1.25, z1, z1 + 0.12);
		tent(trim, corners(p.x, p.y, u, w * 1.1, w * 1.1), z1 + 0.12, z1 + 0.12 + w * 2.6);
	}
	void tent(const char *mat, const Pts &foot, double z0, double z1) {
		Pt c;
		for (const Pt &q : foot) { c.x += q.x / double(foot.size()); c.y += q.y / double(foot.size()); }
		for (size_t j = 0; j < foot.size(); j++) {
			const Pt &a = foot[j], &b = foot[(j + 1) % foot.size()];
			const double l = dist(a, b), t = jhypot(z1 - z0, l / 2);
			const std::vector<Span> uv{ { -l / 2, 0 }, { l / 2, 0 }, { 0, t } };
			k.m(mat).face({ at_h(a, z0), at_h(b, z0), pt(c.x, c.y, z1) }, pt((a.x + b.x) / 2 - c.x, (a.y + b.y) / 2 - c.y, 0.1), f, &uv);
		}
	}
	// A buttress in steps that get slimmer upwards.
	bool buttress(int i, double s, double w, double z0, double z1, double d) {
		const Front q = wall(i);
		s = std::clamp(s, w / 2 + 0.02, jmax(w / 2 + 0.02, q.L - w / 2 - 0.02));
		if (!open(i, s - w / 2, s + w / 2, z0 + 0.6, z1) || neighbour(at(q, s, d + 0.5, 0))) return false;
		const double zm = z0 + (z1 - z0) * 0.56;
		MeshBuf &m = k.m(h.wall);
		double from = z0 - 0.6;
		for (int j = 0; j < 2; j++) {
			const double o = j ? d * 0.55 : d, hi = j ? z1 : zm, in = j ? 0 : d * 0.55, cap = (o - in) * 1.1;
			auto P = [&](double a, double b, double z) { return at(q, s + a * w / 2, b, z); };
			const std::vector<Span> uv{ { 0, from - base }, { w, from - base }, { w, hi - base }, { 0, hi - base } };
			m.face({ P(-1, o, from), P(1, o, from), P(1, o, hi), P(-1, o, hi) }, pt(q.n.x, q.n.y), f, &uv);
			for (int e : { -1, 1 }) m.face({ P(e, 0, from), P(e, o, from), P(e, o, hi), P(e, in, hi + cap), P(e, 0, hi + cap) }, pt(q.t.x * e, q.t.y * e), f);
			k.m(trim).face({ P(-1.15, o + 0.05, hi - 0.03), P(1.15, o + 0.05, hi - 0.03), P(1.15, in, hi + cap + 0.03), P(-1.15, in, hi + cap + 0.03) }, pt(q.n.x, q.n.y, 1), f);
			from = hi;
		}
		return true;
	}
	void frieze(int i, double z) {               // blocks under the eaves
		const Front q = wall(i);
		const int n = int(q.L / 0.62);
		if (n > 90) return;
		for (int j = 0; j < n; j++) {
			const double s = q.L * (j + 0.5) / n;
			if (!open(i, s, z - 0.15)) continue;
			auto P = [&](double a, double o, double c) { return at(q, s + a * 0.15, o, z + c); };
			MeshBuf &m = k.m(trim);
			m.face({ P(-1, 0.14, -0.3), P(1, 0.14, -0.3), P(1, 0.14, 0), P(-1, 0.14, 0) }, pt(q.n.x, q.n.y), f);
			for (int e : { -1, 1 }) m.face({ P(e, 0, -0.3), P(e, 0.14, -0.3), P(e, 0.14, 0), P(e, 0, 0) }, pt(q.t.x * e, q.t.y * e), f);
		}
	}
	void clock(int i, double s, double z, double r) {
		const Front q = wall(i);
		std::vector<Span> in, ex;
		for (int j = 0; j < 20; j++) { const double a = PI * 2 * j / 20; in.push_back({ fd::cos(a) * r, z + fd::sin(a) * r }); ex.push_back({ fd::cos(a) * r * 1.13, z + fd::sin(a) * r * 1.13 }); }
		pane("church_clock", q, s, 0.05, in, z);
		frame("church_gold", q, s, in, ex, 0.05, 0.13, true);
		// Seen from outside the numbers run against s. Ten past ten: clocks look friendly then.
		auto ray = [&](double turn, double a, double b, double w, double o) { const double t = turn * 2 * PI, x = fd::sin(t), y = fd::cos(t); bar("paint_black", q, s, { x * a * r, z + y * a * r }, { x * b * r, z + y * b * r }, w * r, 0.05, o); };
		for (int j = 0; j < 12; j++) ray(j / 12.0, 0.78, 0.93, j % 3 ? 0.06 : 0.11, 0.062);
		ray(10.0 / 12 + 1.0 / 72, -0.1, 0.5, 0.09, 0.075); ray(1.0 / 6, -0.14, 0.75, 0.06, 0.085);
	}
};
} // namespace

// The walls of one part. roof(p): how high the roof is there above `top`.
void dress_church(Gen &g, const Holy &h, const std::vector<WallBit> &bits, const Pts &ring, double base, double top, double roofH, const std::function<double(const Pt &)> &roof, const HouseBox &box, const HeightFn &ground, int f) {
	Dresser d(g, h, bits, ring, base, top, ground, f);
	const int n = int(ring.size());
	double gmax = -INF;
	for (const Pt &p : ring) gmax = jmax(gmax, ground(p.x, p.y));
	const bool low = base < gmax + 0.5;          // stands on the ground
	const double g0 = low ? gmax : base, tall = top - g0;
	if (tall < 2) return;
	// Where the way in is: the free wall that looks to the front, else to a street.
	int door = -1;
	double best = 0;
	if (h.portal && low) for (int i = 0; i < n; i++) {
		const Front w = d.wall(i);
		const double dw = std::clamp(w.L * 0.3, 1.5, h.rich ? 3.4 : 2.4);
		if (w.L < 3 || !d.open(i, w.L / 2 - dw * 0.7, w.L / 2 + dw * 0.7, g0 + 0.5, g0 + 3) || d.neighbour(d.at(w, w.L / 2, 2.5, 0))) continue;
		double score = w.n.x * h.u.x + w.n.y * h.u.y;
		if (h.mapped || h.role == Tower) {
			const Pt m = d.at(w, w.L / 2, 0, 0);
			V2 r;
			if (!h.west) score = g.road_near && g.road_near(m.x, m.y, r) ? 0.2 + ((r.x - m.x) * w.n.x + (r.y - m.y) * w.n.y) / (jhypot(r.x - m.x, r.y - m.y) + 1e-6) : 0.1;
		} else if (score < 0.7) continue;
		if (score > best) { best = score; door = i; }
	}
	const bool plain = std::string_view(h.wall) == "church_plaster";
	for (int i = 0; i < n; i++) {
		const Front w = d.wall(i);
		if (w.L < 0.8) continue;
		if (low) d.course(d.trim, i, base, g0 + 0.7, 0.12, 0.08);
		// Does the wall end in a gable?
		double peak = 0, ps = w.L / 2;
		for (double s = 0.0; s <= 1.0001; s += 0.05) { const double z = roof(pt(w.a.x + w.t.x * w.L * s, w.a.y + w.t.y * w.L * s)); if (z > peak + 0.01) { peak = z; ps = w.L * s; } }
		const bool gable = h.role != Tower && peak > 0.8;
		if (h.role == Tower) {
			const double L = w.L;
			const int stages = std::clamp(int(mround(tall / 8)), 2, 6);
			const double st = tall / stages, cw = std::clamp(L * 0.14, 0.35, 0.95), out = h.style == Gothic ? 0.32 : 0.14;
			if (L < 1.8) continue;
			if (L > 3) for (int e = 0; e < 2; e++) for (int j = 0; j < stages; j++) {      // the corners
				const double z0 = j ? g0 + st * j : base, z1 = g0 + st * (j + 1), o = h.style == Gothic ? out * (1.25 - 0.75 * j / stages) : out, s0 = e ? L - cw : 0, s1 = e ? L : cw;
				if (d.open(i, (s0 + s1) / 2, (z0 + z1) / 2)) d.band(plain ? d.trim : h.wall, i, s0, s1, z0, z1, o, h.style == Gothic ? o * 0.5 : 0);
			}
			for (int j = 1; j < stages; j++) d.course(d.trim, i, g0 + st * j - 0.12, g0 + st * j + 0.12, out * 1.3 + 0.08, 0.08);
			d.course(d.trim, i, top - 0.45, top - 0.02, out * 1.3 + 0.2, 0.05); d.course(d.trim, i, top - 0.75, top - 0.45, out + 0.1);
			if (h.style == Romanesque) d.frieze(i, top - 0.75);
			// The belfry on top, the clock under it, slits below.
			const double bz = g0 + st * (stages - 1) + 0.6, bt = top - 1.1, free = L - 2 * cw;
			const int openings = free > 4.2 ? 2 : 1;
			const double bw = std::clamp(free / openings * 0.42, 0.45, 1.7), bh = jmin(bt - bz, bw * 3.6);
			if (bh > 1.0) for (int j = 0; j < openings; j++) { const double s = cw + free * (j + 0.5) / openings; if (d.arch_open(i, s, bw, bt - bh, bt)) d.window(i, s, bw, bt - bh, bt, "church_louvre"); }
			if (h.clock && L > 3.2) { const double r = std::clamp(free * 0.24, 0.55, 1.5), z = g0 + st * (stages - 1) - 0.4 - r * 1.25; if (z - r > g0 + 4 && d.open(i, L / 2 - r, L / 2 + r, z - r, z + r)) d.clock(i, L / 2, z, r); }
			double z = g0 + (i == door ? 5.2 : 2.6);
			for (int j = 0; j < stages - 1; j++) {
				const double sz = jmax(z, g0 + st * j + 1.2), wt = sz + jmin(2.4, st * 0.42);
				if (wt > g0 + st * (j + 1) - (j == stages - 2 && h.clock ? 3.4 : 0.6)) continue;
				const double sw = j == 0 && i == door ? std::clamp(free * 0.3, 0.6, 1.4) : std::clamp(free * 0.14, 0.4, 0.8);
				if (d.arch_open(i, L / 2, sw, sz, wt)) d.window(i, L / 2, sw, sz, wt);
			}
			if (i == door) d.portal(i, L / 2, std::clamp(L * 0.34, 1.4, 2.6), g0, 3.0);
			continue;
		}
		if (gable) {
			// The coping, up one side and down the other.
			for (const WallBit &b : bits) {
				if (h.role == Aisle || b.edge != i || std::fabs(b.hi0 - b.hi1) < 0.05 * (b.s1 - b.s0) || b.s1 - b.s0 < 0.4) continue;
				const double za = roof(d.at(w, b.s0, 0, 0)) + top, zb = roof(d.at(w, b.s1, 0, 0)) + top;
				if (std::fabs(b.hi0 - za) > 0.1 || std::fabs(b.hi1 - zb) > 0.1) continue;
				MeshBuf &m = d.k.m(d.trim);
				const double o = 0.2, r = 0.28, dn = 0.25;
				auto P = [&](bool e, double q, double z) { return d.at(w, e ? b.s1 : b.s0, q, (e ? b.hi1 : b.hi0) + z); };
				m.face({ P(0, o, -dn), P(1, o, -dn), P(1, o, r), P(0, o, r) }, pt(w.n.x, w.n.y), f);
				m.face({ P(0, o, r), P(1, o, r), P(1, -0.35, r), P(0, -0.35, r) }, pt(0, 0, 1), f);
				m.face({ P(0, -0.35, r), P(1, -0.35, r), P(1, -0.35, -0.3), P(0, -0.35, -0.3) }, pt(-w.n.x, -w.n.y), f);
				m.face({ P(0, 0, -dn), P(1, 0, -dn), P(1, o, -dn), P(0, o, -dn) }, pt(0, 0, -1), f);
			}
			if (h.role != Aisle && d.open(i, ps, top + peak - 0.3)) { const Pt c = d.at(w, ps, -0.08, top + peak + 0.2); if (h.style == Gothic) d.pinnacle(c, 0.42, c.h - 0.2, c.h + 0.5); else d.cross(c, 1.3, w.t, d.trim); }
			const double mid = ps;
			if (i == door) {
				const double pw = std::clamp(w.L * 0.2, 1.4, h.rich ? 3.2 : 2.3), ph = jmin(tall * 0.62, pw * 1.7 + 0.6);
				d.portal(i, mid, pw, g0, ph);
				const double r = std::clamp(w.L * 0.13, 0.55, h.rich ? 3.6 : 2.2), z = jmax(g0 + ph + pw * 0.4 + 1.2 + r * 1.3, top - r * 0.1);
				if (d.open(i, mid - r, mid + r, z - r, z + r * 0.7)) d.round(i, mid, z, r);
				else if (const double r2 = r * 0.55; d.open(i, mid - r2, mid + r2, top - r2, top + r2)) d.round(i, mid, top, r2);
				for (int e : { -1, 1 }) { const double s = mid + e * w.L * 0.33, ww = std::clamp(w.L * 0.07, 0.6, 1.3), z0 = g0 + jmin(2.2, tall * 0.3), z1 = jmin(top - 0.4, z0 + ww * 4); if (w.L > 9 && z1 - z0 > 1.5 && d.arch_open(i, s, ww, z0, z1)) d.window(i, s, ww, z0, z1); }
			} else {
				if (h.role == Aisle) {        // left and right of the nave
					const double s0 = h.reach / 2, ww = std::clamp(h.reach * 0.3, 0.6, 1.8), z0 = g0 + std::clamp(tall * 0.28, 1.6, 4.0);
					for (double s : { s0, w.L - s0 }) if (d.arch_open(i, s, ww, z0, top - 0.5)) d.window(i, s, ww, z0, top - 0.5);
					continue;
				}
				const double ww = std::clamp(w.L * 0.13, 0.7, 2.0), z0 = g0 + std::clamp(tall * 0.28, 1.6, 4.0), z1 = top + peak * 0.12;
				if (d.arch_open(i, mid, ww, jmax(z0, h.upper > 0 ? g0 + h.upper + 2 : 0), z1)) d.window(i, mid, ww, jmax(z0, h.upper > 0 ? g0 + h.upper + 2 : 0), z1);
				for (int e : { -1, 1 }) { const double s = mid + e * ww * 1.75, zt = z1 - ww * 1.2; if (w.L > 6 && d.arch_open(i, s, ww * 0.8, z0, zt)) d.window(i, s, ww * 0.8, z0, zt); }
				if (peak > 4) { const double r = jmin(0.8, peak * 0.1); if (d.open(i, mid - r, mid + r, top + peak * 0.5 - r, top + peak * 0.5 + r)) d.round(i, mid, top + peak * 0.5, r); }
			}
			continue;
		}
		// A long side: bays with a window each and something upright between them.
		d.course(d.trim, i, top - 0.38, top - 0.02, 0.24, 0.05);
		if (h.style == Romanesque) d.frieze(i, top - 0.38);
		const double z0w = h.upper > 0 ? g0 + h.upper : g0, wall = top - z0w;
		const double pitch = std::clamp(tall * 0.55, 3.2, h.rich ? 6.5 : 5.2);
		const int bays = w.L < 1.25 ? 0 : std::max(1, int(mround(w.L / pitch)));
		const double bay = w.L / jmax(1, bays);
		const double bd = std::clamp(tall * 0.07, 0.3, h.role == Aisle ? 1.1 : 0.8), bwid = std::clamp(bay * 0.13, 0.35, 0.8);
		for (int j = 0; j < bays; j++) {
			const double s = bay * (j + 0.5);
			double ww = h.style == Gothic ? std::clamp(bay * 0.36, 0.55, 2.4) : h.style == Baroque ? std::clamp(bay * 0.33, 0.55, 1.7) : std::clamp(bay * 0.24, 0.5, 1.15);
			double lo = z0w + std::clamp(wall * 0.28, 1.2, 3.6), hi = top - jmax(0.7, wall * 0.09);
			if (h.upper > 0) for (double q = lo; q < hi - 1; q += 0.25) { lo = q; if (d.open(i, s, q - 0.4)) break; }
			if (h.style == Romanesque) lo = jmax(lo, hi - ww * 3.2);
			if (h.style == Baroque) lo = jmax(lo, hi - ww * 3.4);
			if (hi - lo < 0.9) continue;
			if (hi - lo < ww * 1.3) ww = (hi - lo) / 1.3;
			if (d.arch_open(i, s, ww, lo, hi)) d.window(i, s, ww, lo, hi);
		}
		if (w.L > 4 || h.style == Gothic) for (int j = 0; j <= bays; j++) {
			const double s = bay * j;
			if (h.style != Gothic) {
				const double s0 = std::clamp(s - 0.3, 0., jmax(0, w.L - 0.6)), z0 = h.upper > 0 ? z0w + 0.3 : base;
				if (d.open(i, s0, s0 + 0.6, jmax(z0, g0) + 0.8, top - 0.8)) d.band(plain ? d.trim : h.wall, i, s0, s0 + 0.6, z0, top - 0.38, 0.13);
				continue;
			}
			if (h.upper > 0) continue;
			if (!d.buttress(i, s, bwid, g0, top - jmax(0.7, bd * 0.7), bd)) continue;
			// Over the aisles arches reach up to the walls of the nave.
			if (h.role == Aisle && h.rich && std::fabs(w.n.x * h.u.x + w.n.y * h.u.y) < 0.2 && j > 0 && j < bays) {
				const Pt p = d.at(w, s, bd * 0.3, 0);
				const double z1 = top + (h.over - h.eave) * 0.35, zc = top + (h.over - h.eave) * 0.78;
				d.pinnacle(p, 0.6, top - 0.8, z1);
				const Pt a = pt(p.x, p.y, z1 - 0.5), b = d.at(w, s, -h.reach + 0.1, zc);
				Pt last = a;
				for (int c = 1; c <= 5; c++) { const double t = c / 5.0; const Pt q = pt(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.h + (b.h - a.h) * fd::sin(t * PI / 2)); d.k.rod(d.trim, last, q, 0.34); last = q; }
			}
		}
	}
	const double cx = box.cx, cy = box.cy;
	if (h.turret || h.fleche) {                  // a rider on the ridge
		const double e = h.fleche ? 1.5 : std::clamp(box.B * 0.32, 1.1, 2.2), s = h.fleche ? -box.A * 0.15 : box.A - e * 1.3, z = top + roofH;
		const Pt p = pt(cx + h.u.x * s, cy + h.u.y * s);
		const double up = h.fleche ? 3 : 1.6 * e, sink = e * 0.5 * roofH / jmax(box.B, 1) + 0.4;
		const char *mat = h.fleche ? "church_slate" : h.wall;
		d.k.box(mat, p.x, p.y, h.u, e, e, z - sink, z + up);
		Dresser q(g, h, bits, ring, base, top, ground, f);
		for (int c = 0; c < 4; c++) {
			const V2 nn = c == 0 ? h.u : c == 1 ? V2{ -h.u.y, h.u.x } : c == 2 ? V2{ -h.u.x, -h.u.y } : V2{ h.u.y, -h.u.x };
			Front w; w.n = nn; w.t = { -nn.y, nn.x }; w.L = e; w.a = pt(p.x + nn.x * e / 2 - w.t.x * e / 2, p.y + nn.y * e / 2 - w.t.y * e / 2);
			const double ow = e * 0.42, zt = z + up - 0.25, zb = jmax(z + 0.25, zt - ow * 2.4), sp = zt - d.rise(ow);
			d.pane("church_louvre", w, e / 2, 0.02, Dresser::arch(ow, zb, sp, h.style == Gothic, 3), zb);
			d.frame(d.trim, w, e / 2, Dresser::arch(ow, zb, sp, h.style == Gothic, 3), Dresser::arch(ow + 0.2, zb, sp, h.style == Gothic, 3), 0.02, 0.08);
		}
		const double tip = z + up + e * (h.fleche ? 5 : h.style == Gothic ? 2.2 : 1.2);
		d.k.box(d.trim, p.x, p.y, h.u, e + 0.3, e + 0.3, z + up, z + up + 0.12);
		d.tent(h.spire, corners(p.x, p.y, h.u, e + 0.4, e + 0.4), z + up + 0.12, tip);
		d.finial(pt(p.x, p.y, tip), 1.3, h.u);
	}
	if (h.role != Tower || h.roofH_done <= 0) return;
	// What tops a tower: h.roofH_done is how high its roof goes.
	const double R = h.roofH_done, s = 2 * jmin(box.A, box.B);
	Pt c;
	for (const Pt &p : ring) { c.x += p.x / n; c.y += p.y / n; }
	if (h.style == Gothic && s > 3 && n <= 6 && !h.mapped) for (const Pt &p : ring) { const double l = dist(p, c); d.pinnacle(pt(p.x + (c.x - p.x) / l * 0.3, p.y + (c.y - p.y) / l * 0.3), std::clamp(s * 0.11, 0.4, 0.9), top - 0.1, top + s * 0.28); }
	d.finial(pt(c.x, c.y, top + R), std::clamp(s * 0.36, 1.2, 3.0), h.u);
}

// Roofs that are no planes: they get slimmer from the outline to a point in the middle.
bool loft_shape(const std::string &s) { return s == "onion" || s == "dome" || s == "spire" || s == "cone"; }
void emit_loft(Gen &g, const std::string &shape, const char *mat, const Pts &ring, const HouseBox &box, double top, double H, int f) {
	if ((shape == "onion" || shape == "dome") && std::string_view(mat) == "roof_red") mat = "church_copper";      // nobody bends tiles
	Kit k{ g.ms, "building", f };
	Pt c;
	for (const Pt &p : ring) { c.x += p.x / double(ring.size()); c.y += p.y / double(ring.size()); }
	const double s = 2 * jmin(box.A, box.B);
	auto loft = [&](const std::vector<Span> &prof) {     // how wide (1: the outline) and how high
		double run = 0;
		for (size_t i = 0; i + 1 < prof.size(); i++) {
			const double r0 = prof[i].first, r1 = prof[i + 1].first, z0 = top + prof[i].second, z1 = top + prof[i + 1].second, l = jhypot((r0 - r1) * s / 2, z1 - z0);
			for (size_t j = 0; j < ring.size(); j++) {
				const Pt &a = ring[j], &b = ring[(j + 1) % ring.size()];
				auto P = [&](const Pt &q, double r, double z) { return pt(c.x + (q.x - c.x) * r, c.y + (q.y - c.y) * r, z); };
				const double w = dist(a, b);
				Pts p{ P(a, r0, z0), P(b, r0, z0) };
				std::vector<Span> uv{ { -w * r0 / 2, run }, { w * r0 / 2, run } };
				if (r1 > 0.001) { p.push_back(P(b, r1, z1)); p.push_back(P(a, r1, z1)); uv.push_back({ w * r1 / 2, run + l }); uv.push_back({ -w * r1 / 2, run + l }); } else { p.push_back(pt(c.x, c.y, z1)); uv.push_back({ 0, run + l }); }
				const double dz = (r0 - r1) * s / 2;
				const V2 n{ (b.y - a.y) / jmax(w, 1e-6), -(b.x - a.x) / jmax(w, 1e-6) };
				k.m(mat).face(p, pt(n.x * (z1 - z0), n.y * (z1 - z0), dz + 1e-3), f, &uv);
			}
			run += l;
		}
	};
	if (shape == "cone") { loft({ { 1, 0 }, { 0, H } }); return; }
	if (shape == "dome") { std::vector<Span> p; for (int i = 0; i <= 7; i++) { const double a = PI / 2 * i / 7; p.push_back({ i == 7 ? 0.0 : fd::cos(a), fd::sin(a) * H }); } loft(p); return; }
	if (shape == "spire") {
		// Eight sides that grow out of a square.
		loft({ { 1.05, -0.05 }, { 1.0, 0.05 }, { 0, jmin(s * 1.1, H * 0.6) } });
		const Pts eight = ring.size() == 4 ? [&] { Pts q; const double r = s * 0.5 * 1.0, a0 = fd::atan2(box.u.y, box.u.x) + PI / 8; for (int i = 0; i < 8; i++) q.push_back(pt(c.x + fd::cos(a0 + i * PI / 4) * r, c.y + fd::sin(a0 + i * PI / 4) * r)); return q; }() : ring;
		for (size_t j = 0; j < eight.size(); j++) {
			const Pt &a = eight[j], &b = eight[(j + 1) % eight.size()];
			const double w = dist(a, b);
			const std::vector<Span> uv{ { -w / 2, 0 }, { w / 2, 0 }, { 0, H } };
			k.m(mat).face({ at_h(a, top), at_h(b, top), pt(c.x, c.y, top + H) }, pt((a.x + b.x) / 2 - c.x, (a.y + b.y) / 2 - c.y, 0.1), f, &uv);
		}
		return;
	}
	loft({ { 1.08, -0.05 }, { 1.0, 0.08 }, { 0.72, H * 0.1 }, { 0.6, H * 0.16 } });
	k.lathe(mat, c.x, c.y, { { s * 0.4, top + H * 0.08 }, { s * 0.42, top + H * 0.2 }, { s * 0.5, top + H * 0.27 }, { s * 0.52, top + H * 0.34 }, { s * 0.46, top + H * 0.42 }, { s * 0.31, top + H * 0.5 }, { s * 0.18, top + H * 0.56 }, { s * 0.13, top + H * 0.61 }, { s * 0.13, top + H * 0.72 }, { s * 0.18, top + H * 0.75 }, { s * 0.17, top + H * 0.79 }, { s * 0.08, top + H * 0.86 }, { 0.02, top + H } }, 16);
}
} // namespace osmcore::gen
