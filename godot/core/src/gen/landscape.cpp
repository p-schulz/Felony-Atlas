// Land cover, vegetation, barriers and street furniture (landscape.js).
#include "region.h"
#include "gen.h"

namespace osmcore::gen {

double hash2(double a, double b) { return hash3(a, b, 0); }
double hash3(double a, double b, double c) {
	int32_t h = imul(toint32(a), int32_t(0x9e3779b1u)) ^ imul(toint32(b), int32_t(0x85ebca6bu)) ^ imul(toint32(c), int32_t(0xc2b2ae35u));
	h = imul(h ^ shr(h, 15), 0x2c1b3c6d); h = imul(h ^ shr(h, 12), 0x297a2d39);
	return double(uint32_t(h ^ shr(h, 15))) / 4294967296.0;
}
AlongPt along(const Pts &P, const Cum &cum, double s, double lat) {
	int i = 1;
	const int n = int(P.size());
	while (i < n - 1 && cum[i] < s) i++;
	const Pt &a = P[i - 1], &b = P[i];
	double seg = cum[i] - cum[i - 1];
	if (seg == 0) seg = 1;
	const double t = jmax(0, jmin(1, (s - cum[i - 1]) / seg)), tx = (b.x - a.x) / seg, ty = (b.y - a.y) / seg;
	return { a.x + (b.x - a.x) * t - ty * lat, a.y + (b.y - a.y) * t + tx * lat, a.h + (b.h - a.h) * t, tx, ty, i };
}

namespace {
struct Look { const char *cls, *group, *mat; double z, trees = 0, shrubs = 0; bool lines = false; };
const Look COVER[] = {
	{ "farmland", "landcover", "farmland", 1 }, { "grass", "landcover", "grass", 2 }, { "park", "landcover", "grass", 2, 26 }, { "wood", "landcover", "forest_floor", 3, 6.5 },
	{ "scrub", "landcover", "forest_floor", 3, 0, 4.5 }, { "site", "landcover", "path_unpaved", 1.2 }, { "sand", "landcover", "sand", 4 }, { "pitch", "landcover", "pitch", 5, 0, 0, true }, { "playground", "landcover", "playground", 5 },
	{ "parking", "parking_lot", "road", 6 }, { "water", "water", "water", 7 }, { "pool", "water", "pool", 7 }, { "sea", "water", "sea", 7 },
	{ "airfield", "landcover", "grass", 0.8 }, { "apron", "parking_lot", "apron", 8 }, { "taxiway", "parking_lot", "taxiway", 9 }, { "runway", "parking_lot", "runway", 10 },      // airport.cpp
};
const Look LANDUSE[] = {
	{ "residential", "landuse_paved", "lu_residential", 0.3 }, { "military", "landuse_paved", "lu_military", 0.35 }, { "industrial", "landuse_paved", "lu_industrial", 0.4 }, { "railway", "landuse_paved", "lu_railway", 0.45 },
	{ "commercial", "landuse_paved", "lu_commercial", 0.5 }, { "retail", "landuse_paved", "lu_retail", 0.55 }, { "education", "landuse_paved", "lu_education", 0.6 }, { "civic", "landuse_paved", "lu_civic", 0.65 },
};
template <size_t N>
const Look *look(const Look (&list)[N], std::string_view cls) { for (const Look &l : list) if (cls == l.cls) return &l; return nullptr; }

const char *cover_class(const Tags &t) {
	if (t["building"] || t["highway"] || t["area:highway"]) return nullptr;
	const Str am = t["amenity"], nat = t["natural"], lu = t["landuse"], le = t["leisure"], pk = t["parking"];
	if (am == "parking" && !(pk.contains("underground") || pk.contains("multi-storey") || pk.contains("rooftop"))) return "parking";
	if (nat == "water" || t["waterway"] == "riverbank" || lu == "reservoir" || lu == "basin" || le == "swimming_pool" || am == "fountain") return "water";
	if (le == "pitch" || le == "track") return "pitch";
	if (le == "playground") return "playground";
	if (nat == "beach" || nat == "sand") return "sand";
	if (lu == "forest" || nat == "wood") return "wood";
	if (nat == "scrub" || nat == "heath") return "scrub";
	if (le.in({ "park", "garden", "dog_park", "common" }) || lu.in({ "village_green", "recreation_ground" })) return "park";
	if (lu.in({ "grass", "meadow", "cemetery", "allotments", "orchard", "vineyard", "plant_nursery", "greenfield", "flowerbed" }) || nat == "grassland" || nat == "wetland") return "grass";
	if (lu.in({ "farmland", "farmyard", "construction", "brownfield", "landfill", "quarry" })) return "farmland";
	return nullptr;
}
const char *land_use_class(const Tags &t) {
	if (t["building"] || t["highway"] || t["area:highway"]) return nullptr;
	const Str l = t["landuse"], am = t["amenity"];
	if (l == "residential") return "residential";
	if (l == "commercial") return "commercial";
	if (l == "retail") return "retail";
	if (l == "industrial" || l == "port" || l == "depot") return "industrial";
	if (l == "railway") return "railway";
	if (l == "military") return "military";
	if (l == "education" || am.in({ "school", "university", "college", "kindergarten" })) return "education";
	if (l == "religious" || l == "institutional" || am.in({ "hospital", "townhall", "courthouse", "police", "fire_station" })) return "civic";
	return nullptr;
}

struct BarrierLook { const char *cls, *group, *mat; double w, h, h0 = 0; };
const BarrierLook BARRIER[] = {
	{ "hedge", "vegetation", "hedge", 0.9, 1.4 }, { "fence", "fence", "fence", 0.06, 1.4 }, { "wall", "wall", "wall", 0.3, 1.8 }, { "city_wall", "wall", "wall", 1.2, 4 },
	{ "retaining_wall", "wall", "wall", 0.4, 1.2 }, { "guard_rail", "guard_rail", "guard_rail", 0.12, 0.8, 0.4 },
};
// Point objects, matched in this order.
const char *furniture_kind(const Tags &t) {
	const Str am = t["amenity"];
	if (t["highway"] == "street_lamp") return "street_lamp";
	if (t["highway"] == "bus_stop" || (t["public_transport"] == "platform" && t["bus"] == "yes")) return "bus_stop";
	if (am == "bench" || t["leisure"] == "picnic_table") return "bench";
	if (am == "waste_basket" || (am == "recycling" && t["recycling_type"] == "container")) return "waste_basket";
	if (t["barrier"] == "bollard") return "bollard";
	if (t["emergency"] == "fire_hydrant" && t["fire_hydrant:type"] != "underground") return "fire_hydrant";
	if (am == "post_box") return "post_box";
	if (t["man_made"] == "street_cabinet") return "street_cabinet";
	if (t["advertising"] == "column") return "advertising_column";
	if (am == "telephone") return "telephone";
	if (am == "bicycle_parking") return "bicycle_parking";
	return nullptr;
}

// Sutherland-Hodgman against a triangle.
Pts clip_to_triangle(const Pts &poly, const Pt (&T)[3]) {
	const double w = (T[1].x - T[0].x) * (T[2].y - T[0].y) - (T[1].y - T[0].y) * (T[2].x - T[0].x) > 0 ? 1 : -1;
	Pts out = poly, in;
	for (int k = 0; k < 3 && !out.empty(); k++) {
		const Pt &a = T[k], &b = T[(k + 1) % 3];
		auto side = [&](const Pt &p) { return ((b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x)) * w >= 0; };
		std::swap(in, out);
		out.clear();
		for (size_t i = 0; i < in.size(); i++) {
			const Pt &cur = in[i], &prev = in[(i + in.size() - 1) % in.size()];
			const bool ci = side(cur), pi = side(prev);
			if (ci != pi) {
				const double ex = cur.x - prev.x, ey = cur.y - prev.y, den = (b.x - a.x) * ey - (b.y - a.y) * ex;
				const double t = std::fabs(den) < 1e-12 ? 0 : -((b.x - a.x) * (prev.y - a.y) - (b.y - a.y) * (prev.x - a.x)) / den;
				out.push_back(pt(prev.x + ex * t, prev.y + ey * t));
			}
			if (ci) out.push_back(cur);
		}
	}
	return dedupe(out, 1e-4);
}
double plane_h(const Pt (&T)[3], double x, double y) {
	const Pt &A = T[0], &B = T[1], &C = T[2];
	const double den = (B.y - C.y) * (A.x - C.x) + (C.x - B.x) * (A.y - C.y);
	const double l1 = ((B.y - C.y) * (x - C.x) + (C.x - B.x) * (y - C.y)) / den, l2 = ((C.y - A.y) * (x - C.x) + (A.x - C.x) * (y - C.y)) / den;
	return A.h * l1 + B.h * l2 + C.h * (1 - l1 - l2);
}
void pitch_lines(MeshBuf &buf, const Cover &c, const Ground &G, double lift, int f) {
	Pts ring = c.outer;
	if (ring.size() < 3) return;
	const double s = polygon_area(ring) > 0 ? 1 : -1;
	ring.push_back(ring[0]);
	const Frames fr = frames(ring);
	Pts A = offset_pts(ring, fr, s * 0.6), B = offset_pts(ring, fr, s * 0.72);
	for (Pts *l : { &A, &B }) for (Pt &q : *l) q.h = G.sample(q.x, q.y) + lift;
	buf.strip(A, B, f, [&](int i) { return Span(A[i].x, A[i].y); }, [&](int i) { return Span(B[i].x, B[i].y); });
}
Rings clip_line(const Pts &pts, double half) {
	Rings pieces, out;
	Pts cur;
	auto flush = [&] { if (!cur.empty()) pieces.push_back(cur); cur.clear(); };
	for (size_t i = 0; i + 1 < pts.size(); i++) {
		const Pt &a = pts[i], &b = pts[i + 1];
		double t0, t1;
		if (!clip_segment(a, b, half, t0, t1)) { flush(); continue; }
		auto at = [&](double t) { return pt(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t); };
		if (cur.empty()) cur = { at(t0) };
		else if (t0 > 1e-9) { flush(); cur = { at(t0) }; }
		cur.push_back(at(t1));
		if (t1 < 1 - 1e-9) flush();
	}
	flush();
	for (const Pts &p : pieces) { Pts q = dedupe(p, 0.01); if (q.size() >= 2) out.push_back(std::move(q)); }
	return out;
}
Pts densify_line(const Pts &pts, double step) {
	Pts out{ pts[0] };
	for (size_t i = 0; i + 1 < pts.size(); i++) {
		const Pt &a = pts[i], &b = pts[i + 1];
		const int m = int(std::ceil(jhypot(b.x - a.x, b.y - a.y) / step));
		for (int k = 1; k <= m; k++) out.push_back(pt(a.x + ((b.x - a.x) * k) / m, a.y + ((b.y - a.y) * k) / m));
	}
	return out;
}
// Box swept along a polyline.
void extrude(MeshBuf &buf, const Pts &pts, double W, double h0, double Hh, int f) {
	const Frames fr = frames(pts);
	Pts L = offset_pts(pts, fr, W / 2), R = offset_pts(pts, fr, -W / 2);
	std::vector<double> bot, top;
	for (const Pt &q : pts) { bot.push_back(q.h + h0 - (h0 != 0 ? 0 : 0.15)); top.push_back(q.h + h0 + Hh - (h0 != 0 ? h0 : 0)); }
	buf.wall(L, top, bot, 1, f);
	buf.wall(R, top, bot, -1, f);
	for (size_t i = 0; i < pts.size(); i++) L[i].h = R[i].h = top[i];
	buf.strip(L, R, f, [&](int i) { return Span(L[i].x, L[i].y); }, [&](int i) { return Span(R[i].x, R[i].y); });
	const size_t m = pts.size() - 1;
	buf.cap(L[0], R[0], top[0], bot[0], top[0], bot[0], { -fr[0].tx, -fr[0].ty }, f);
	buf.cap(L[m], R[m], top[m], bot[m], top[m], bot[m], { fr[m].tx, fr[m].ty }, f);
}

struct Tree { double x, y, H, R; bool conifer; int f; bool shrub; };
// Low-poly tree: hexagonal trunk and a faceted crown or cone.
void tree(MeshSet &ms, const Tree &t, double h0) {
	const double x = t.x, y = t.y, H = t.H, R = t.R;
	MeshBuf &bark = ms.get("vegetation", "trunk"), &leaf = ms.get("vegetation", t.conifer ? "foliage_conifer" : "foliage");
	const double seed = hash2(mround(x * 10), mround(y * 10));
	if (!t.shrub) {
		const double rt = 0.12 + H * 0.012, ht = h0 + H * (t.conifer ? 0.3 : 0.5);
		Pt ring[6];
		for (int k = 0; k < 6; k++) { const double a = (k / 6.0) * PI * 2 + seed; ring[k] = pt(x + fd::cos(a) * rt, y + fd::sin(a) * rt); }
		for (int k = 0; k < 6; k++) { const Pt &a = ring[k], &b = ring[(k + 1) % 6]; bark.face({ at_h(a, h0), at_h(b, h0), at_h(b, ht), at_h(a, ht) }, pt((a.x + b.x) / 2 - x, (a.y + b.y) / 2 - y, 0), t.f); }
	}
	auto tri = [&](const Pt &a, const Pt &b, const Pt &c) {
		const double cx = (a.x + b.x + c.x) / 3, cy = (a.y + b.y + c.y) / 3, ch = (a.h + b.h + c.h) / 3;
		leaf.face({ a, b, c }, pt(cx - x, cy - y, ch - (h0 + H * 0.62)), t.f);
	};
	const int K = t.conifer ? 8 : 7;
	auto ring_at = [&](double r, double h, double rot) {
		Pts out;
		for (int k = 0; k < K; k++) { const double a = (double(k) / K) * PI * 2 + rot, j = 0.85 + 0.3 * hash2(k, mround(seed * 1e4)); out.push_back(pt(x + fd::cos(a) * r * j, y + fd::sin(a) * r * j, h)); }
		return out;
	};
	if (t.conifer) {
		const Pts base = ring_at(R, h0 + H * 0.22, seed);
		const Pt top = pt(x, y, h0 + H), mid = pt(x, y, h0 + H * 0.22);
		for (int k = 0; k < K; k++) { const Pt &a = base[k], &b = base[(k + 1) % K]; tri(a, b, top); leaf.face({ a, mid, b }, pt(0, 0, -1), t.f); }
		return;
	}
	const Pts r1 = ring_at(R * 0.92, t.shrub ? h0 + H * 0.45 : h0 + H * 0.58, seed), r2 = ring_at(R * 0.75, t.shrub ? h0 + H * 0.85 : h0 + H * 0.86, seed + PI / K);
	const Pt bot = pt(x, y, t.shrub ? h0 + 0.1 : h0 + H * 0.38), top = pt(x + (seed - 0.5) * 0.4, y, h0 + H);
	for (int k = 0; k < K; k++) {
		const Pt &a = r1[k], &b = r1[(k + 1) % K], &c = r2[k], &d = r2[(k + 1) % K];
		tri(bot, b, a); tri(a, b, d); tri(a, d, c); tri(c, d, top);
	}
}

// Street furniture; returns the collision radius (0: none). A row comes back in `row`.
double furniture(Gen &g, std::string_view kind, double px, double py, double h, double yaw, V2 tw, const Tags &t, int f, double id, Barrier &row) {
	MeshSet &ms = g.ms;
	std::vector<Seat> &seats = g.out.seats;
	auto box = [&](const char *group, const char *mat, double cx, double cy, double ux, double uy, double len, double wid, double z0, double z1) { ms.get(group, mat).box(corners(cx, cy, { ux, uy }, len, wid), z0, z1, f); };
	auto cyl = [&](const char *group, const char *mat, double cx, double cy, double r, double z0, double z1, int sides = 8) {
		MeshBuf &buf = ms.get(group, mat);
		Pts ring;
		for (int k = 0; k < sides; k++) { const double a = (double(k) / sides) * PI * 2; ring.push_back(pt(cx + fd::cos(a) * r, cy + fd::sin(a) * r)); }
		for (int k = 0; k < sides; k++) { const Pt &a = ring[k], &b = ring[(k + 1) % sides]; buf.face({ at_h(a, z0), at_h(b, z0), at_h(b, z1), at_h(a, z1) }, pt((a.x + b.x) / 2 - cx, (a.y + b.y) / 2 - cy, 0), f); }
		for (Pt &q : ring) q.h = z1;
		buf.face(ring, pt(0, 0, 1), f);
	};
	const double ux = fd::cos(yaw), uy = fd::sin(yaw);
	if (kind == "street_lamp") {
		const double H = parse_length(t["height"]).value_or(6), ax = px + tw.x * 1.3, ay = py + tw.y * 1.3;
		if (g.o.twin_lamps > 0) {
			// Nocturne: a stepped foot, a pole with edges, an arm to either side, a lantern below each end.
			const V2 al{ -tw.y, tw.x };
			for (int k = 0; k < 3; k++) box("pole", k == 1 ? "era_trim" : "era_deep", px, py, tw.x, tw.y, 0.5 - 0.12 * k, 0.5 - 0.12 * k, h - 0.1 + (k ? 0.2 + 0.25 * k : 0), h + 0.35 + 0.25 * k);
			cyl("pole", "era_deep", px, py, 0.085, h + 0.85, h + H + 0.1, 6);
			box("pole", "era_deep", px, py, tw.x, tw.y, 1.7, 0.07, h + H - 0.02, h + H + 0.07);
			box("pole", "era_trim", px, py, tw.x, tw.y, 0.9, 0.09, h + H + 0.07, h + H + 0.13);
			box("pole", "era_deep", px, py, tw.x, tw.y, 0.34, 0.09, h + H + 0.13, h + H + 0.42);
			box("pole", "era_trim", px, py, tw.x, tw.y, 0.11, 0.11, h + H + 0.13, h + H + 0.72);
			for (double s : { -0.72, 0.72 }) {
				const double lx = px + tw.x * s, ly = py + tw.y * s;
				cyl("street_light", "era_lit", lx, ly, 0.15, h + H - 0.52, h + H - 0.10, 6);
				box("pole", "era_deep", lx, ly, al.x, al.y, 0.36, 0.36, h + H - 0.10, h + H - 0.02); box("pole", "era_deep", lx, ly, al.x, al.y, 0.2, 0.2, h + H - 0.60, h + H - 0.52);
			}
			return 0.25;
		}
		if (g.o.scenery) {
			// A foot, a pole that gets thinner and bends over the street, a flat head.
			MeshBuf &buf = ms.get("pole", "pole_metal");
			auto tube = [&](Pt a, V2 da, double ra, Pt b, V2 db, double rb) {      // da, db: across the bend (along the street side, up)
				const V2 s{ -tw.y, tw.x };
				const int K = 6;
				for (int k = 0; k < K; k++) {
					auto on = [&](const Pt &c, V2 d, double r, double t) { const double p = fd::cos(t) * r, q = fd::sin(t) * r; return pt(c.x + s.x * p + tw.x * d.x * q, c.y + s.y * p + tw.y * d.x * q, c.h + d.y * q); };
					const double t0 = PI * 2 * k / K, t1 = PI * 2 * (k + 1) / K, tm = (t0 + t1) / 2;
					const Pt n = on(pt(0, 0), da, 1, tm);
					buf.face({ on(a, da, ra, t0), on(a, da, ra, t1), on(b, db, rb, t1), on(b, db, rb, t0) }, n, f);
				}
			};
			const double R = 1.0;
			cyl("pole", "pole_metal", px, py, 0.13, h - 0.1, h + 0.75, 8);
			tube(pt(px, py, h + 0.7), { 1, 0 }, 0.085, pt(px, py, h + H - R), { 1, 0 }, 0.055);
			Pt last = pt(px, py, h + H - R);
			V2 ld{ 1, 0 };
			for (int k = 1; k <= 5; k++) {
				const double t = PI / 2 * k / 5, q = R * (1 - fd::cos(t));
				const Pt c = pt(px + tw.x * q, py + tw.y * q, h + H - R + R * fd::sin(t));
				const V2 d{ fd::sin(PI / 2 - t), -fd::sin(t) };
				tube(last, ld, 0.055 - 0.003 * (k - 1), c, d, 0.055 - 0.003 * k);
				last = c; ld = d;
			}
			box("pole", "pole_metal", ax, ay, tw.x, tw.y, 0.8, 0.3, h + H - 0.05, h + H + 0.05);
			box("pole", "pole_metal", ax - tw.x * 0.1, ay - tw.y * 0.1, tw.x, tw.y, 0.5, 0.2, h + H + 0.05, h + H + 0.1);
			box("street_light", "lamp", ax + tw.x * 0.04, ay + tw.y * 0.04, tw.x, tw.y, 0.62, 0.22, h + H - 0.09, h + H - 0.045);
			return 0.2;
		}
		cyl("pole", "pole_metal", px, py, 0.08, h - 0.1, h + H, 6);
		box("pole", "pole_metal", (px + ax) / 2, (py + ay) / 2, tw.x, tw.y, 1.4, 0.08, h + H - 0.1, h + H);
		box("street_light", "lamp", ax, ay, tw.x, tw.y, 0.6, 0.28, h + H - 0.25, h + H - 0.05);
		return 0.2;
	}
	if (kind == "bus_stop") {
		cyl("pole", "pole_metal", px, py, 0.05, h - 0.1, h + 2.6, 6);
		box("traffic_sign", "sign", px, py, tw.x, tw.y, 0.05, 0.5, h + 2.1, h + 2.6);
		const double face = fd::atan2(tw.y, tw.x);
		if (t["shelter"] != "no") {
			const double bx = px - tw.x * 1.4 + ux * 2.6, by = py - tw.y * 1.4 + uy * 2.6;
			box("furniture", "shelter_glass", bx - tw.x * 0.65, by - tw.y * 0.65, ux, uy, 3.6, 0.06, h, h + 2.3);
			box("furniture", "shelter_frame", bx, by, ux, uy, 3.8, 1.5, h + 2.3, h + 2.42);
			for (int s : { -1, 1 }) box("furniture", "shelter_glass", bx + ux * s * 1.8, by + uy * s * 1.8, tw.x, tw.y, 1.3, 0.06, h, h + 2.3);
			if (g.o.adverts) {                      // a lit case at the end the bus comes from
				const double cx = bx - ux * 1.8, cy = by - uy * 1.8;
				box("furniture", "shelter_frame", cx, cy, tw.x, tw.y, 1.3, 0.16, h + 0.1, h + 2.12);
				for (int s : { -1, 1 }) poster(ms, "furniture", "ad_poster", cx + ux * s * 0.085, cy + uy * s * 0.085, { ux * s, uy * s }, 1.14, h + 0.26, h + 1.97, f, s > 0);
			}
			const double sx = bx - tw.x * 0.33, sy = by - tw.y * 0.33;
			box("furniture", "bench_wood", sx, sy, ux, uy, 2.6, 0.4, h + 0.42, h + 0.47);
			for (int s : { -1, 1 }) box("furniture", "pole_metal", sx + ux * s * 1.1, sy + uy * s * 1.1, ux, uy, 0.06, 0.38, h - 0.05, h + 0.42);
			for (double s : { -0.85, 0.0, 0.85 }) seats.push_back({ sx + ux * s - tw.x * 0.05, sy + uy * s - tw.y * 0.05, h, face, "stop", true });
		}
		// Standing room next to the pole, away from the shelter, facing the road.
		for (int k = 0; k < 4; k++) {
			const double al = -0.6 - k * 0.95 + (hash2(id, k) - 0.5) * 0.4, back = 0.7 + hash2(id, k + 9) * 1.1;
			seats.push_back({ px + ux * al - tw.x * back, py + uy * al - tw.y * back, h, face + (hash2(id, k + 17) - 0.5) * 0.9, "stop", false });
		}
		return 0.15;
	}
	if (kind == "bench") {
		const double fx = -tw.x, fy = -tw.y;
		box("furniture", "bench_wood", px, py, ux, uy, 1.8, 0.45, h + 0.42, h + 0.48);
		box("furniture", "bench_wood", px + fx * 0.22, py + fy * 0.22, ux, uy, 1.8, 0.05, h + 0.5, h + 0.9);
		for (int s : { -1, 1 }) box("furniture", "pole_metal", px + ux * s * 0.75, py + uy * s * 0.75, ux, uy, 0.06, 0.45, h - 0.05, h + 0.42);
		for (double s : { -0.45, 0.45 }) seats.push_back({ px + ux * s - fx * 0.05, py + uy * s - fy * 0.05, h, fd::atan2(-fy, -fx), "bench", true });
		return 0.6;
	}
	if (kind == "waste_basket") { cyl("furniture", "bin", px, py, 0.25, h - 0.05, h + 0.9); return 0.3; }
	if (kind == "bollard") { cyl("furniture", "bollard", px, py, 0.1, h - 0.05, h + 0.9, 6); return 0.15; }
	if (kind == "fire_hydrant" && g.o.hydrants) { hydrant(g.ms, "furniture", px, py, h, f); return 0.25; }
	if (kind == "fire_hydrant") { cyl("furniture", "hydrant", px, py, 0.14, h - 0.05, h + 0.65); cyl("furniture", "hydrant", px, py, 0.09, h + 0.65, h + 0.8); return 0.25; }
	if (kind == "post_box") { box("furniture", "post_box", px, py, ux, uy, 0.5, 0.4, h - 0.05, h + 1.2); return 0.35; }
	if (kind == "street_cabinet") { box("furniture", "cabinet", px, py, ux, uy, 0.9, 0.4, h - 0.05, h + 1.3); return 0.5; }
	if (kind == "advertising_column" && g.o.adverts) {
		cyl("furniture", "ad_column", px, py, 0.62, h - 0.05, h + 0.55, 12); cyl("furniture", "ad_column", px, py, 0.56, h + 0.55, h + 2.5, 12); cyl("furniture", "ad_column", px, py, 0.68, h + 2.4, h + 2.62, 12); cyl("furniture", "ad_column", px, py, 0.4, h + 2.62, h + 2.85, 12);
		MeshBuf &buf = ms.get("furniture", "ad_poster");
		for (int k = 0; k < 12; k++) {          // four posters, each round three sides
			const double a0 = k / 12.0 * PI * 2, a1 = (k + 1) / 12.0 * PI * 2, u0 = k / 3 + (k % 3) / 3.0 + (k % 3 ? 0 : 0.004), u1 = k / 3 + (k % 3 + 1) / 3.0 - (k % 3 == 2 ? 0.004 : 0), R = 0.575;
			const Pt a = pt(px + fd::cos(a0) * R, py + fd::sin(a0) * R), b = pt(px + fd::cos(a1) * R, py + fd::sin(a1) * R);
			const std::vector<Span> uv{ { u0, 0.004 }, { u1, 0.004 }, { u1, 0.996 }, { u0, 0.996 } };
			buf.face({ at_h(a, h + 0.75), at_h(b, h + 0.75), at_h(b, h + 2.25), at_h(a, h + 2.25) }, pt(a.x + b.x - 2 * px, a.y + b.y - 2 * py, 0), f, &uv);
		}
		return 0.7;
	}
	if (kind == "advertising_column") { cyl("furniture", "ad_column", px, py, 0.6, h - 0.05, h + 3, 12); return 0.7; }
	if (kind == "telephone") { box("furniture", "shelter_frame", px, py, ux, uy, 0.9, 0.9, h - 0.05, h + 2.3); return 0.55; }
	// Bicycle parking: hoops along the way, a bicycle in about 60 % of them.
	const double cap = parse_int(t["capacity"]) / 2, k = jmax(2, jmin(10, std::isnan(cap) || cap == 0 ? 5 : cap)), vx = -uy, vy = ux;
	for (int i = 0; i < k; i++) {
		const double s = (i - (k - 1) / 2) * 0.8, cx = px + ux * s, cy = py + uy * s;
		for (double d : { -0.3, 0.3 }) box("furniture", "pole_metal", cx + vx * d, cy + vy * d, ux, uy, 0.05, 0.05, h - 0.05, h + 0.8);
		box("furniture", "pole_metal", cx, cy, vx, vy, 0.65, 0.05, h + 0.75, h + 0.8);
		if (g.o.parked_vehicles && hash2(mround(px * 10) + i, mround(py * 10)) < 0.6)
			bike_mesh(ms, cx, cy, fd::atan2(vy, vx) + (hash2(i, mround(px)) < 0.5 ? 0 : PI), h, int(std::floor(hash2(i * 7, mround(py)) * BIKE_COLOURS)), f);
	}
	const double e = (k - 1) * 0.4;
	row = { { float(px - ux * e), float(py - uy * e), float(px + ux * e), float(py + uy * e) }, 1.8, -1 };
	return 0;
}
} // namespace

double cover_z(std::string_view cls) { const Look *l = look(COVER, cls); return l ? l->z : 0; }
double use_z(std::string_view cls) { const Look *l = look(LANDUSE, cls); return l ? l->z : 0; }

void parse_areas(const Net &net, std::vector<Cover> &covers, std::vector<Cover> &uses) {
	const Osm &osm = *net.osm;
	auto ring_pts = [&](const std::vector<int64_t> &ids) {
		Pts r;
		for (int64_t id : ids) { const Node *n = osm.nodes.find(id); if (!n) return Pts(); const V2 q = net.proj.forward(n->lat, n->lon); r.push_back(pt(q.x, q.y)); }
		return r;
	};
	auto classify = [&](const Tags &t, const char *&cls) -> std::vector<Cover> * {
		if ((cls = cover_class(t))) return &covers;
		if ((cls = land_use_class(t))) return &uses;
		return nullptr;
	};
	const char *cls;
	bool coast = false;
	for (const Way &w : osm.ways) {
		coast |= w.tags["natural"] == "coastline";
		auto *to = classify(w.tags, cls);
		if (!to || w.nodes.size() < 4 || w.nodes.front() != w.nodes.back()) continue;
		Pts r = ring_pts({ w.nodes.begin(), w.nodes.end() - 1 });
		if (r.empty()) continue;
		Cover c;
		c.cls = cls; c.outer = std::move(r); c.osm = { 'w', w.id, &w.tags };
		to->push_back(std::move(c));
	}
	for (const Relation &rel : osm.relations) {
		if (rel.tags["type"] != "multipolygon") continue;
		auto *to = classify(rel.tags, cls);
		if (!to) continue;
		std::vector<std::vector<int64_t>> outer, inner;
		for (const Member &m : rel.members) {
			const Way *w = m.way ? osm.way(m.ref) : nullptr;
			if (!w) continue;
			auto &list = m.role == "inner" ? inner : outer;
			list.emplace_back();
			for (int64_t id : w->nodes) if (osm.nodes.has(id)) list.back().push_back(id);
		}
		const Rings inners = assemble_rings(inner, ring_pts);
		for (Pts &ring : assemble_rings(outer, ring_pts)) {
			Cover c;
			for (const Pts &h : inners) if (point_in_ring(h[0], ring)) c.holes.push_back(h);
			c.cls = cls; c.outer = std::move(ring); c.osm = { 'r', rel.id, &rel.tags };
			to->push_back(std::move(c));
		}
	}
	if (coast) for (Cover &c : sea_areas(net)) covers.push_back(std::move(c));
	for (auto *list : { &covers, &uses }) for (Cover &c : *list) {
		c.outer = clip_polygon(c.outer, net.half);
		Rings holes;
		double cut = 0;
		for (const Pts &h : c.holes) { Pts q = clip_polygon(h, net.half); if (q.size() >= 3) { cut += std::fabs(polygon_area(q)); holes.push_back(std::move(q)); } }
		c.holes = std::move(holes);
		c.area = c.outer.size() >= 3 ? std::fabs(polygon_area(c.outer)) - cut : 0;
	}
}
// Land use around a point: the smallest enclosing area.
const Cover *land_use_at(const std::vector<Cover> &uses, double x, double y) {
	const Cover *best = nullptr;
	for (const Cover &c : uses) if (!(c.area <= 1 || (best && c.area >= best->area)) && in_area(c, x, y)) best = &c;
	return best;
}

// Land cover cut along the ground triangles, each piece in the plane of its triangle.
void drape(MeshBuf &buf, const Pts &outer, const Rings &holes, const Ground &G, double lift, int f, const double *level) {
	const double half = G.half, step = G.step;
	const int n = G.n, N = G.N;
	std::vector<const Pts *> rings{ &outer };
	for (const Pts &h : holes) rings.push_back(&h);
	const Bounds b = bounds(outer);
	const int i0 = std::max(0, int(std::floor((b.x0 + half) / step))), i1 = std::min(n - 1, int(std::floor((b.x1 + half) / step)));
	const int j0 = std::max(0, int(std::floor((b.y0 + half) / step))), j1 = std::min(n - 1, int(std::floor((b.y1 + half) / step)));
	// Cells touched by a ring edge need clipping; the rest are fully in or out.
	std::vector<uint8_t> touched(size_t(N) * N);
	for (const Pts *r : rings) for (size_t k = 0; k < r->size(); k++) {
		const Pt &a = (*r)[k], &c = (*r)[(k + 1) % r->size()];
		const int m = int(jmax(1, std::ceil(jhypot(c.x - a.x, c.y - a.y) / (step * 0.25))));
		for (int s = 0; s <= m; s++) {
			const double x = a.x + ((c.x - a.x) * s) / m, y = a.y + ((c.y - a.y) * s) / m;
			const int i = int(std::floor((x + half) / step)), j = int(std::floor((y + half) / step));
			for (int di = -1; di <= 1; di++) for (int dj = -1; dj <= 1; dj++) { const int64_t q = int64_t(j + dj) * N + (i + di); if (q >= 0 && q < int64_t(touched.size())) touched[q] = 1; }
		}
	}
	auto X = [&](int i) { return -half + i * step; };
	auto V = [&](int i, int j) { return pt(X(i), X(j), (level ? double(float(*level)) : double(G.H[j * N + i])) + lift); };
	auto emit = [&](const Pt &p, const Pt &q, const Pt &r) {
		const int a = buf.v(p.x, p.y, p.h, p.x, p.y), c = buf.v(q.x, q.y, q.h, q.x, q.y), d = buf.v(r.x, r.y, r.h, r.x, r.y);
		buf.t_up(a, c, d, f);
	};
	for (int j = j0; j <= j1; j++) {
		const std::vector<double> xs = scan_row(outer, holes, X(j) + step / 2);
		for (int i = i0; i <= i1; i++) {
			const Pt A = V(i, j), B = V(i + 1, j), C = V(i, j + 1), D = V(i + 1, j + 1);
			if (!touched[j * N + i]) {
				const double xc = X(i) + step / 2;
				bool in = false;
				for (double x : xs) { if (x < xc) in = !in; else break; }
				if (in) { emit(A, B, D); emit(A, D, C); }
				continue;
			}
			const double tri_area = std::fabs(polygon_area({ A, B, D }));
			const Pt Ts[2][3] = { { A, B, D }, { A, D, C } };
			for (auto &T : Ts) {
				Pts pts = clip_to_triangle(outer, T);
				if (pts.size() < 3) continue;
				std::vector<int> starts;
				bool covered = false;
				for (const Pts &hole : holes) {
					const Pts h = clip_to_triangle(hole, T);
					if (h.size() < 3) continue;
					if (std::fabs(polygon_area(h)) > tri_area * 0.999) covered = true;
					starts.push_back(int(pts.size()));
					pts.insert(pts.end(), h.begin(), h.end());
				}
				if (covered) continue;
				std::vector<double> flat;
				for (const Pt &q : pts) { flat.push_back(q.x); flat.push_back(q.y); }
				const std::vector<int> idx = earcut(flat, starts);
				for (size_t t = 0; t < idx.size(); t += 3) {
					Pt p = pts[idx[t]], q = pts[idx[t + 1]], r = pts[idx[t + 2]];
					if (std::fabs(polygon_area({ p, q, r })) < 1e-4) continue;
					for (Pt *v : { &p, &q, &r }) v->h = plane_h(T, v->x, v->y);
					emit(p, q, r);
				}
			}
		}
	}
}

// ---------- questions about a place ----------
Places::Places(Gen &g) : net(g.net) {
	auto add = [&](const std::deque<Edge> &edges, auto ref) { for (const Edge &e : edges) if (!e.prof.tunnel) { const WayRef r = ref(e); for (size_t k = 0; k + 1 < e.pts.size(); k++) ways.insert(e.pts[k], e.pts[k + 1], r); } };
	add(net.road.edges, [](const Edge &e) { const Profile &p = e.prof; return WayRef{ jmax(p.hwL + (p.left.has ? p.left.width : 0), p.hwR + (p.right.has ? p.right.width : 0)), &e, nullptr }; });
	add(net.path.edges, [](const Edge &e) { return WayRef{ e.prof.width / 2, nullptr, &e }; });
	add(net.rail.edges, [](const Edge &e) { return WayRef{ e.prof.width / 2 + 0.5, nullptr, nullptr }; });
	for (const Footprint &fp : net.footprints) buildings.add(bounds(fp.outer), &fp.outer);
	for (const Pts &p : g.stair_footprints) buildings.add(bounds(p), &p);
	for (const Pts &p : g.work_footprints) buildings.add(bounds(p), &p);
	for (const Cover &c : g.covers) if (c.area > 1 && Str(c.cls).in({ "water", "sea", "pool", "parking", "pitch", "playground", "sand", "apron", "taxiway", "runway" })) bare.push_back(&c);
	for (const Cover &c : g.fountains) bare.push_back(&c);
}
bool Places::near_way(double x, double y, double extra) {
	for (auto *it : ways.query(x, y, 30)) { const Near c = closest_on_segment(x, y, it->a, it->b); if (jhypot(c.x - x, c.y - y) < it->data.w + extra) return true; }
	return false;
}
bool Places::in_building(double x, double y, double pad) const {
	for (const Pts *r : buildings.at(x, y)) {
		if (point_in_ring(x, y, *r)) return true;
		if (pad > 0) for (size_t i = 0, j = r->size() - 1; i < r->size(); j = i++) { const Near c = closest_on_segment(x, y, (*r)[j], (*r)[i]); if (jhypot(c.x - x, c.y - y) < pad) return true; }
	}
	return false;
}
// A point more than 0.3 m inside a road's edge on the same level.
bool Places::carriageway(double x, double y, Hit &best) {
	bool any = false;
	for (auto *it : ways.query(x, y, 25)) {
		const Edge *e = it->data.road;
		if (!e || e->prof.bridge || e->prof.layer < 0) continue;
		const Near c = closest_on_segment(x, y, it->a, it->b);
		const double d = jhypot(c.x - x, c.y - y);
		const bool left = (it->b.x - it->a.x) * (y - it->a.y) - (it->b.y - it->a.y) * (x - it->a.x) > 0;
		const double hw = left ? e->prof.hwL : e->prof.hwR;
		if (d < hw - 0.3 && (!any || hw - d > best.depth)) { best = { c, left, hw, hw - d, norm(it->b.x - it->a.x, it->b.y - it->a.y) }; any = true; }
	}
	return any;
}
bool Places::to_curb(double &x, double &y, double gap) {
	for (int i = 0; i < 3; i++) {
		Hit hit;
		if (!carriageway(x, y, hit)) return true;
		const double s = hit.left ? 1 : -1, nx = -hit.t.y * s, ny = hit.t.x * s;
		x = hit.c.x + nx * (hit.hw + gap); y = hit.c.y + ny * (hit.hw + gap);
	}
	return false;
}

void emit_landscape(Gen &g, const HeightFn &surface) {
	MeshSet &ms = g.ms;
	const Net &net = g.net;
	const Options &o = g.o;
	const Osm &osm = *net.osm;
	const Ground &G = g.ground;
	const double half = net.half;
	Objects &out = g.out;
	auto P = [&](int64_t id, Pt &q) { const Node *n = osm.nodes.find(id); if (!n) return false; const V2 v = net.proj.forward(n->lat, n->lon); q = pt(v.x, v.y); return true; };

	if (o.landuse) for (const Cover &c : g.uses) {
		if (c.area <= 1) continue;
		const Look &k = *look(LANDUSE, c.cls);
		const int f = g.feat("landuse", c.cls, c.osm);
		// Houses with gardens: what does not belong to them is lawn.
		bool lawn = false;
		if (g.region && g.region->lawns && Str(c.cls) == "residential") {
			double built = 0;
			for (const Footprint &b : g.net.footprints) if (!b.part && b.outer.size() > 2 && inside_ring(b.outer[0], c.outer)) built += std::fabs(polygon_area(b.outer));
			lawn = built < 0.34 * c.area;
		}
		drape(lawn ? ms.get("landcover", "grass") : ms.get(k.group, k.mat), c.outer, c.holes, G, G.lift(k.z), f);
	}
	if (o.landcover) for (const Cover &c : g.covers) {
		if (!(c.area > 1)) continue;
		const Look &k = *look(COVER, c.cls);
		const int f = g.feat("landcover", c.cls, c.osm);
		const double lift = G.lift(k.z);
		// On terrain the sea is flat, at sea level.
		if (c.sea && net.terrain) { const double sea = -net.terrain->origin; drape(ms.get(k.group, k.mat), c.outer, c.holes, G, 0, f, &sea); }
		else {
			const Str sport = o.scenery && k.lines && c.osm.tags ? (*c.osm.tags)["sport"] : Str();      // nobody dribbles on turf
			drape(ms.get(k.group, sport.contains("basketball") || sport == "tennis" || sport == "multi" ? "playground" : k.mat), c.outer, c.holes, G, lift, f);
		}
		if (k.lines && !(o.scenery && o.furniture && has_sport(c))) pitch_lines(ms.get("landcover", "marking_white"), c, G, lift + (G.flat ? 0.0012 : 0.01), f);
	}

	auto places_ = std::make_shared<Places>(g);
	Places &pl = *places_;
	g.to_curb = [places_](double &x, double &y, double gap) { return places_->to_curb(x, y, gap); };
	Places::Hit hit;

	// ---------- trees ----------
	std::vector<Tree> trees;
	auto add_tree = [&](double x, double y, double H, double R, bool conifer, int f, bool shrub = false) {
		if (!shrub && !pl.to_curb(x, y, 0.9)) return;
		if (o.rail_tunnels && over_pit(g, x, y)) return;
		for (const Spot &s : g.monuments) if (jhypot(s.x - x, s.y - y) < s.r + 0.5) return;
		if (std::fabs(x) > half || std::fabs(y) > half) return;
		trees.push_back({ x, y, H, R, conifer, f, shrub });
	};
	if (o.trees) {
		for (auto &[id, n] : osm.nodes) {
			const Tags &t = n.tags;
			if (t["natural"] != "tree") continue;
			const V2 p = net.proj.forward(n.lat, n.lon);
			const double r = hash2(double(id), 7);
			auto tall = parse_length(t["height"]);
			if (!tall) tall = parse_length(t["est_height"]);
			const double H = jmin(40, tall.value_or(7 + r * 7)), R = parse_length(t["diameter_crown"]).value_or(H * (0.45 + 0.2 * hash2(double(id), 3))) / 2;
			add_tree(p.x, p.y, H, R, t["leaf_type"] == "needleleaved", g.feat("tree", "", 0, &t));
		}
		for (const Way &w : osm.ways) {
			if (w.tags["natural"] != "tree_row") continue;
			Pts pts;
			Pt q;
			for (int64_t id : w.nodes) if (P(id, q)) pts.push_back(q);
			const int f = g.feat("tree_row", "", w.id, &w.tags);
			double acc = 0, next = 4;             // one tree every 9 m
			for (size_t i = 0; i + 1 < pts.size(); i++) {
				const Pt &a = pts[i], &b = pts[i + 1];
				const double L = jhypot(b.x - a.x, b.y - a.y);
				while (next <= acc + L) {
					const double s = next - acc, r = hash2(double(w.id), mround(next * 10)), H = parse_length(w.tags["height"]).value_or(8 + 5 * r);
					add_tree(a.x + ((b.x - a.x) * s) / L, a.y + ((b.y - a.y) * s) / L, H, H * 0.3, w.tags["leaf_type"] == "needleleaved", f);
					next += 9;
				}
				acc += L;
			}
		}
		// Scatter: jittered grid, the same for a position every time.
		double scatter = 0;
		for (const Cover &c : g.covers) if (c.area > 1) { const Look &k = *look(COVER, c.cls); const double sp = k.trees > 0 ? k.trees : k.shrubs; if (sp > 0) scatter += c.area / (sp * sp); else scatter += 0; }
		const double thin = jmax(1, std::sqrt(scatter / jmax(1, o.max_trees - double(trees.size()))));
		for (const Cover &c : g.covers) {
			if (!(c.area > 1)) continue;
			const Look &k = *look(COVER, c.cls);
			const double sp0 = k.trees > 0 ? k.trees : k.shrubs, sp = sp0 * thin;
			if (!(sp0 > 0)) continue;
			const bool shrubs = k.shrubs > 0;
			const int f = g.feat(shrubs ? "shrubs" : "trees", c.cls, c.osm);
			const Bounds b = bounds(c.outer);
			const Str lt = tag(c.osm.tags, "leaf_type");
			for (int i = int(std::floor(b.x0 / sp)); i <= int(std::ceil(b.x1 / sp)) && !stopped(); i++) for (int j = int(std::floor(b.y0 / sp)); j <= int(std::ceil(b.y1 / sp)); j++) {
				const double x = (i + 0.15 + 0.7 * hash2(i, j)) * sp, y = (j + 0.15 + 0.7 * hash2(j + 7919, i)) * sp;
				if (!in_area(c, x, y) || pl.on_bare(x, y)) continue;
				const double R = shrubs ? 1 + hash2(i, j + 3) : 2.3 + 2.4 * hash2(i + 11, j);
				if (pl.near_way(x, y, R * 0.6 + 0.8) || pl.in_building(x, y, R * 0.6)) continue;
				const double r = hash2(i * 3, j * 5);
				const bool conifer = lt == "needleleaved" || (lt == "mixed" && r < 0.5) || (!lt && c.cls == "wood" && r < 0.25);
				if (shrubs) add_tree(x, y, 1.2 + r, R, false, f, true);
				else add_tree(x, y, (conifer ? 12 : 9) + 9 * r, conifer ? R * 0.75 : R, conifer, f);
			}
		}
		for (const Tree &t : trees) {
			const double h0 = G.sample(t.x, t.y) - 0.15;
			tree(ms, t, h0);
			out.points.insert(out.points.end(), { t.x, t.y, t.shrub ? 0.5 : jmax(0.3, 0.12 + t.H * 0.012) });
			// Street trees (near a road or path) carry the Christmas lights.
			if (!t.shrub) out.trees.insert(out.trees.end(), { t.x, t.y, h0, t.H, t.R, t.conifer ? 1. : 0., pl.near_way(t.x, t.y, 12) ? 1. : 0. });
		}
	}

	// ---------- barriers ----------
	std::vector<V2> gates;
	if (o.scenery) for (auto &[id, n] : osm.nodes) if (Str(n.tags["barrier"]).in({ "gate", "entrance", "lift_gate", "swing_gate", "sliding_gate", "kissing_gate" }) || (n.tags["entrance"] && n.tags["barrier"])) gates.push_back(net.proj.forward(n.lat, n.lon));
	// The ramps of tracks bring their own walls and railings.
	SegmentGrid<double> ramps(20);
	if (o.rail_tunnels) for (const Edge &e : net.rail.edges) if (!e.prof.tunnel) for (size_t i = 0; i + 1 < e.pts.size(); i++)
		if (jmax(e.pts[i].sink, e.pts[i + 1].sink) > 0.3) ramps.insert(e.pts[i], e.pts[i + 1], e.prof.width / 2 + 2.6);
	auto by_ramp = [&](const Pt &p) {
		if (!ramps.empty()) for (auto *it : ramps.query(p, 6)) if (const Near q = closest_on_segment(p, it->a, it->b); jhypot(q.x - p.x, q.y - p.y) < it->data) return true;
		return false;
	};
	if (o.furniture) for (const Way &w : osm.ways) {
		const Str cls = w.tags["barrier"];
		if (!cls) continue;
		const BarrierLook *def = nullptr;
		for (const BarrierLook &b : BARRIER) if (cls == b.cls) def = &b;
		const bool jersey = o.scenery && cls == "jersey_barrier";
		if (jersey) def = &BARRIER[5];
		if (!def || (def->group == std::string_view("vegetation") && !o.trees)) continue;
		const double W = parse_length(w.tags["width"]).value_or(def->w), Hh = parse_length(w.tags["height"]).value_or(def->h);
		const bool panels = o.scenery && cls == "fence";
		const bool rail = o.guard_rails && cls == "guard_rail";
		const bool noise = o.sites && w.tags["wall"] == "noise_barrier";
		const int f = panels || jersey || rail || noise ? -1 : g.feat("barrier", std::string(cls), w.id, &w.tags);
		Pts all;
		Pt q;
		bool whole = true;
		for (int64_t id : w.nodes) { if (!P(id, q)) { whole = false; break; } all.push_back(q); }
		if (!whole) continue;
		Rings lines;
		for (const Pts &piece : clip_line(all, half)) {         // leave out what lies on a carriageway
			const Pts D = densify_line(piece, 1);
			std::vector<uint8_t> in;
			bool any = false;
			for (const Pt &d : D) { in.push_back(pl.carriageway(d.x, d.y, hit) || by_ramp(d) || by_well(g, d.x, d.y, 0.4)); any |= in.back() != 0; }
			if (!any) { lines.push_back(piece); continue; }
			Pts cur;
			for (size_t i = 0; i <= D.size(); i++) {
				if (i < D.size() && !in[i]) { cur.push_back(D[i]); continue; }
				if (cur.size() >= 2) lines.push_back(cur);
				cur.clear();
			}
		}
		for (const Pts &piece : lines) {
			Pts pts = densify_line(piece, G.flat ? 1e9 : 4);
			for (Pt &p : pts) p.h = G.sample(p.x, p.y);
			if (pts.size() < 2) continue;
			if (noise) { emit_mapped_noise(g, pl, surface, piece); continue; }
			if (rail) { emit_mapped_rail(g, pl, surface, piece); continue; }
			if (jersey) { emit_jersey(g, pl, surface, piece); continue; }
			if (panels) { emit_fence(g, pl, surface, piece, w.tags, double(w.id), gates); continue; }
			extrude(ms.get(def->group, def->mat), pts, W, def->h0, Hh, f);
			Barrier b;
			for (const Pt &p : pts) { b.pts.push_back(float(p.x)); b.pts.push_back(float(p.y)); }
			b.w = jmax(W, 0.3); b.h = Hh;
			out.lines.push_back(std::move(b));
		}
	}

	// ---------- street furniture ----------
	if (o.furniture) {
		std::vector<std::pair<V2, int64_t>> bins;          // mapped containers for recycling
		std::vector<V2> stand;                         // ... and where they stand
		if (o.street_objects) for (auto &[id, n] : osm.nodes) if (const char *k = n.tags.v.empty() ? nullptr : street_object_kind(n.tags); k && Str(k) == "recycling") bins.push_back({ net.proj.forward(n.lat, n.lon), int64_t(id) });
		for (auto &[id, n] : osm.nodes) {
			const Tags &t = n.tags;
			const char *kind = t.v.empty() ? nullptr : furniture_kind(t);
			// What the plain ones look like is the web edition's; street_objects.cpp knows better, and more.
			const char *more = o.street_objects && !t.v.empty() ? street_object_kind(t) : nullptr;
			if (more) kind = more;
			else if (o.street_objects && kind && Str(kind).in({ "post_box", "street_cabinet", "telephone" })) kind = nullptr;       // it is indoors
			if (!kind) continue;
			const V2 p0 = net.proj.forward(n.lat, n.lon);
			double x = p0.x, y = p0.y;
			if (std::fabs(x) > half - 0.5 || std::fabs(y) > half - 0.5) continue;
			bool near = false;
			Near c{};
			V2 dir;
			double bd = 25;
			WayRef ref{};
			for (auto *it : pl.ways.query(x, y, 25)) {
				if (!it->data.road && !it->data.path) continue;
				const Near q = closest_on_segment(x, y, it->a, it->b);
				const double d = jhypot(q.x - x, q.y - y);
				if (d < bd) { bd = d; near = true; c = q; dir = norm(it->b.x - it->a.x, it->b.y - it->a.y); ref = it->data; }
			}
			// Objects mapped on a road centreline move to the curb.
			if (near && ref.road && bd < 0.5) {
				const double side = Str(o.country).in({ "gb", "ie", "jp", "au", "nz", "in", "za" }) ? 1 : -1, hw = side > 0 ? ref.road->prof.hwL : ref.road->prof.hwR;
				x = x + -dir.y * side * (hw + 0.6); y = y + dir.x * side * (hw + 0.6);
			} else if (!pl.to_curb(x, y)) continue;
			if (more && pl.in_building(x, y, 0.15)) continue;
			if (o.rail_tunnels && over_pit(g, x, y)) continue;
			if (by_well(g, x, y, Str(kind).in({ "bicycle_parking", "shelter" }) ? 3.5 : 0.4)) continue;
			Tags one;
			if (more && Str(more) == "recycling") {
				// Often every container is a point of its own: then each is one, and they keep apart.
				bool alone = true, taken = false;
				for (auto &b : bins) alone = alone && (b.second == int64_t(id) || jhypot(b.first.x - p0.x, b.first.y - p0.y) > 8);
				for (const V2 &q : stand) taken = taken || jhypot(q.x - x, q.y - y) < 1.75;
				if (taken) continue;
				if (!alone) { one = t; one.set("one", "yes"); }
				stand.push_back({ x, y });
			}
			const double h = surface(x, y), yaw = near ? fd::atan2(dir.y, dir.x) : hash2(double(id)) * PI;
			const V2 to_way = near && bd > 0.01 ? norm(c.x - x, c.y - y) : V2{ fd::cos(yaw + PI / 2), fd::sin(yaw + PI / 2) };
			const int f = g.feat("furniture", kind, 0, &t);
			Barrier row;
			double r;
			if (more) {
				V2 n = to_way;
				if (const double deg = parse_float(t["direction"]); t["direction"] && !std::isnan(deg)) n = { fd::sin(deg * PI / 180), fd::cos(deg * PI / 180) };
				r = street_object(g, kind, x, y, h, { -n.y, n.x }, n, one.v.empty() ? t : one, f, double(id), row);
			} else r = furniture(g, kind, x, y, h, yaw, to_way, t, f, double(id), row);
			if (!row.pts.empty()) out.lines.push_back(std::move(row));
			else if (r > 0) out.points.insert(out.points.end(), { x, y, r });
			if (std::string_view(kind) == "street_lamp") {
				const double H = parse_length(t["height"]).value_or(6);
				const double arm = o.twin_lamps > 0 ? 0.05 : 1.3;
				out.lamps.insert(out.lamps.end(), { x + to_way.x * arm, y + to_way.y * arm, h, H });
				out.knock.push_back({ x, y, h, H, "lamp", f, int(out.lamps.size() / 4) - 1 });
			}
		}
		// Street lamps where the map has none: along streets with a sidewalk, about every 30 m.
		if (o.infer_lamps) {
			Buckets<Spot> lamps(20), objs(20), keep(20);
			auto near = [](const Buckets<Spot> &grid, double x, double y, double r) {
				for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) for (const Spot &m : grid.at(x, y, i, j)) if (jhypot(m.x - x, m.y - y) < r + m.r) return true;
				return false;
			};
			for (size_t i = 0; i < out.lamps.size(); i += 4) lamps.put(out.lamps[i], out.lamps[i + 1], { out.lamps[i], out.lamps[i + 1], 0 });
			for (size_t i = 0; i < out.points.size(); i += 3) objs.put(out.points[i], out.points[i + 1], { out.points[i], out.points[i + 1], out.points[i + 2] });
			for (const CrossingNode &c : net.crossing_nodes) keep.put(c.x, c.y, { c.x, c.y, 0 });
			for (const Crossing &c : net.crossings) for (const Pt &q : c.pts) keep.put(q.x, q.y, { q.x, q.y, 0 });
			auto walk = [](const Walk &w) { return w.has || w.src == "separate" || w.src == "separate-detected"; };
			for (const Edge &e : net.road.edges) {
				const Profile &p = e.prof;
				if (!e.tp.on || p.bridge || p.tunnel || p.layer < 0 || (!walk(p.left) && !walk(p.right))) continue;
				const double total = e.tp.cum.back();
				if (total < 16) continue;
				const Str cls(p.cls);
				const bool wide = p.travel >= 7 || cls.starts("trunk") || cls.starts("primary") || cls.starts("secondary"), both = walk(p.left) && walk(p.right);
				const double H = wide ? 8 : 6, step = o.twin_lamps > 0 ? o.twin_lamps : wide ? 32 : 26, arm = o.twin_lamps > 0 ? 0.05 : 1.3;
				int k = 0;
				for (double sl = 9 + hash2(double(e.way_ids[0]), 5) * 8; sl < total - 9; sl += step, k++) for (int sd : { 1, -1 }) {
					if (!walk(sd > 0 ? p.left : p.right)) continue;
					if (!wide && both && (k % 2 == 0) != (sd > 0)) continue;
					const AlongPt c = along(e.tp.P, e.tp.cum, sl + (wide && sd < 0 ? step / 2 : 0), sd * ((sd > 0 ? p.hwL : p.hwR) + 0.7));
					if (std::fabs(c.x) > half - 2 || std::fabs(c.y) > half - 2) continue;
					if (near(lamps, c.x, c.y, o.twin_lamps > 0 ? step * 0.45 : wide ? 16 : 13) || near(keep, c.x, c.y, 5) || near(objs, c.x, c.y, 0.8) || pl.in_building(c.x, c.y, 0.8) || pl.carriageway(c.x, c.y, hit) || (o.rail_tunnels && over_pit(g, c.x, c.y))) continue;
					const V2 to_way{ sd * c.ty, -sd * c.tx };
					const double h = surface(c.x, c.y);
					const int f = g.feat("furniture", "street_lamp", e.way_ids[0]);
					Tags t;
					t.set("height", num_str(H));
					Barrier row;
					furniture(g, "street_lamp", c.x, c.y, h, fd::atan2(c.ty, c.tx), to_way, t, f, 0, row);
					out.points.insert(out.points.end(), { c.x, c.y, 0.2 });
					out.lamps.insert(out.lamps.end(), { c.x + to_way.x * arm, c.y + to_way.y * arm, h, H });
					out.knock.push_back({ c.x, c.y, h, H, "lamp", f, int(out.lamps.size() / 4) - 1 });
					lamps.put(c.x, c.y, { c.x, c.y, 0 }); objs.put(c.x, c.y, { c.x, c.y, 0.2 });
				}
			}
		}
	}
	if (o.scenery && o.furniture) emit_scenery(g, pl, surface);
	std::vector<Spot> avoid;
	if (o.sites) emit_town(g, pl, surface, avoid);
	if (o.props) emit_props(g, pl);
	if (o.parked_vehicles) {
		for (const CrossingNode &c : net.crossing_nodes) avoid.push_back({ c.x, c.y, 5 });
		for (const Crossing &c : net.crossings) for (const Pt &q : c.pts) avoid.push_back({ q.x, q.y, 5 });
		for (auto &[id, n] : osm.nodes) {
			if (n.tags.v.empty()) continue;
			const Str hw = n.tags["highway"];
			const double r = hw == "bus_stop" ? 13 : hw == "traffic_signals" ? 8 : n.tags["emergency"] == "fire_hydrant" ? 2.5 : hw == "crossing" ? 5 : 0;
			if (r > 0) { const V2 q = net.proj.forward(n.lat, n.lon); avoid.push_back({ q.x, q.y, r }); }
		}
		emit_parked(g, pl, avoid);
	}
}

void sweep(MeshBuf &buf, const Pts &pts, double W, double h0, double Hh, int f) { extrude(buf, pts, W, h0, Hh, f); }
} // namespace osmcore::gen
