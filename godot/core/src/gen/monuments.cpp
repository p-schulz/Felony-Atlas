// Fountains and statues: where the map has them, and nobody in particular on the plinth. The figures are models
// (assets/models/statues.res, scripts/world/monuments.gd); plinths, basins, obelisks and columns are made here.
#include "kit.h"

namespace osmcore::gen {
namespace {
enum Who { Statesman, Scholar, Victory, Guard, Thinker, Bust, Rider, Lion, Fish, Loop, Hollow, Sail, Walkers };        // as in monuments.gd
enum Made { Bronze, Verdigris, Sandstone, Marble, Steel, Red, Gold };
struct Look { const char *stone, *trim; };
const Look STONE[] = { { "curb", "curb" }, { "wall_plain@17", "wall_plain@15" }, { "wall_plain@15", "wall_plain@21" }, { "wall_plain@21", "wall_plain@23" }, { "wall_plain@10", "wall_plain@15" } };
constexpr double TALL[] = { 1.78, 1.8, 1.92, 1.8, 1.3, 0.92, 2.5, 1.45, 1.56, 1.84, 1.61, 2.29, 1.97 };

std::string low(Str s) { return lower(s); }
bool any(const std::string &s, std::initializer_list<const char *> l) { for (const char *w : l) if (s.find(w) != s.npos) return true; return false; }
// What remembers the dead is left alone (as in scripts/game/sights.gd).
bool quiet(const std::string &n) { return any(n, { "gedenk", "opfer", "stolperstein", "victim", "holocaust", "deport", "erinnerungs", "mahnmal", "synagog", "friedhof", "cemetery", "memorial to", "gefallene", "morts", "caduti" }); }
bool indoors(const Tags &t) { return t["indoor"] == "yes" || t["location"] == "indoor" || t["location"] == "underground" || t["tunnel"] == "yes" || (t["level"].has() && t["level"] != "0") || t["building"].has() || t["building:part"].has() || t["highway"].has(); }
bool fountain_tag(const Tags &t) { return (t["amenity"] == "fountain" || (t["water"] == "fountain" && t["natural"] == "water")) && !indoors(t); }
// Those one drinks from stand at the kerb like a post box (street_objects.cpp).
bool tap(const Tags &t) { return t["fountain"].in({ "drinking", "bubbler", "bottle_refill", "nasone" }) || t["fountain"] == "drinking_water"; }

enum Kind { None, Figure, Modern, Obelisk, Column, Stele };
Kind kind_of(const Tags &t, double id) {
	if (indoors(t) || t["removed"].has()) return None;
	const std::string n = low(t["name"]);
	const Str mem = t["memorial"] ? t["memorial"] : t["memorial:type"], art = t["artwork_type"], hi = t["historic"], mm = t["man_made"];
	if (quiet(n) || quiet(low(t["description"])) || quiet(low(t["inscription"]))) return None;
	if (mm == "obelisk" || art == "obelisk" || mem == "obelisk" || t["monument"] == "obelisk" || (t["tourism"] == "artwork" && any(n, { "obelis" }))) return Obelisk;
	if (mm == "column" || art.in({ "column", "rostral column", "rostral_column" }) || mem == "column" || t["monument"] == "column") return Column;
	if (t["tourism"] == "artwork") {
		if (art.in({ "statue", "bust" })) return Figure;
		if (art == "sculpture") return any(n, { "denkmal", "monument", "statue" }) || t["historic"].has() || hash2(id, 3) < 0.25 ? Figure : Modern;
		if (art.in({ "installation", "stele" }) && !t["historic"].has()) return art == "stele" ? Stele : Modern;
		return None;
	}
	if (hi == "memorial") return mem.in({ "statue", "bust", "equestrian_statue", "equestrian" }) ? Figure : mem == "sculpture" ? (hash2(id, 3) < 0.5 ? Figure : Modern) : mem.in({ "stele", "stone", "war_memorial" }) ? Stele : None;
	if (hi == "monument" && !mem) return hash2(id, 4) < 0.25 ? Obelisk : Figure;
	return None;
}
int who_is(const Tags &t, Kind k, double id) {
	const std::string n = low(t["name"]);
	const double r = hash2(id, 7);
	if (t["artwork_type"] == "bust" || t["memorial"] == "bust" || t["memorial:type"] == "bust") return Bust;
	if (any(n, { "reiter", "equestrian", "équestre", "ecuestre", "equestre", "horse", "pferd", "cheval" }) || t["memorial"].in({ "equestrian_statue", "equestrian" }) || t["statue"] == "equestrian") return Rider;
	if (any(n, { "löwe", "lion", "león", "leone", "lejon" })) return Lion;
	if (any(n, { "fisch", "fish", "delfin", "delphin", "dolphin", "dauphin", "delfín" })) return Fish;
	if (any(n, { "viktoria", "victory", "victoria", "engel", "angel", "liberty", "freiheit", "victoire", "nike", "justiti", "germania", "marien", "madonna" })) return Victory;
	if (k == Modern) return r < 0.27 ? Loop : r < 0.5 ? Hollow : r < 0.74 ? Sail : r < 0.93 ? Walkers : Lion;
	return r < 0.32 ? Statesman : r < 0.52 ? Scholar : r < 0.66 ? Thinker : r < 0.79 ? Guard : r < 0.88 ? Victory : r < 0.94 ? Bust : Rider;
}
int made_of(const Tags &t, int who, double id) {
	const std::string m = low(t["material"]), c = low(t["colour"]);
	const double r = hash2(id, 11);
	if (any(m, { "gold" }) || c == "gold") return Gold;
	if (any(m, { "bronze", "copper", "brass" })) return r < 0.5 ? Verdigris : Bronze;
	if (any(m, { "sandstone", "limestone", "stone", "concrete" })) return Sandstone;
	if (any(m, { "marble", "plaster" })) return Marble;
	if (any(m, { "steel", "metal", "iron", "aluminium" })) return c == "red" ? Red : Steel;
	if (who >= Loop) return who == Walkers ? Bronze : who == Hollow ? (r < 0.5 ? Marble : Bronze) : r < 0.35 ? Steel : r < 0.6 ? Red : Bronze;
	return r < 0.34 ? Verdigris : r < 0.64 ? Bronze : r < 0.84 ? Sandstone : r < 0.97 ? Marble : Gold;
}

struct Site {
	Gen &g;
	Places &pl;
	const HeightFn &surface;

	// How large a circle has room here, at most r; lo, hi: the ground below it.
	double room(double x, double y, double r, double &lo, double &hi) {
		for (; r > 0.35; r -= 0.2) {
			bool ok = true;
			lo = hi = surface(x, y);
			for (int k = 0; k < 12 && ok; k++) for (double q : { 0.5, 1.0 }) {
				const double a = PI * k / 6, px = x + fd::cos(a) * (r + 0.25) * q, py = y + fd::sin(a) * (r + 0.25) * q, h = surface(px, py);
				Places::Hit hit;
				lo = jmin(lo, h); hi = jmax(hi, h);
				ok = ok && hi - lo < 0.7 && !pl.in_building(px, py, 0.1) && !pl.carriageway(px, py, hit) && !(g.o.rail_tunnels && over_pit(g, px, py)) && !by_well(g, px, py, 0.3);
			}
			if (ok) return r;
		}
		return 0;
	}
	bool taken(double x, double y, double r) const { for (const Spot &s : g.monuments) if (jhypot(s.x - x, s.y - y) < r + s.r) return true; return false; }
	double facing(double x, double y, const Tags &t, double id) const {
		if (const double deg = parse_float(t["direction"]); t["direction"] && !std::isnan(deg)) return PI / 2 - deg * PI / 180;
		double best = 40, yaw = hash2(id, 5) * PI * 2;
		for (auto *it : pl.ways.query(x, y, 40)) { const Near c = closest_on_segment(x, y, it->a, it->b); const double d = jhypot(c.x - x, c.y - y); if (d > 1 && d < best) { best = d; yaw = fd::atan2(c.y - y, c.x - x); } }
		return yaw;
	}
	void stand(double x, double y, double z, double yaw, int who, double scale, int made_) { g.out.statues.insert(g.out.statues.end(), { x, y, z, yaw, double(who), scale, double(made_) }); }
	// Falling water: from a ring r wide at height z: up by `up`, out by `out`, down by `drop`.
	void jet(double x, double y, double z, double r, double up, double out, double drop) { g.out.jets.insert(g.out.jets.end(), { x, y, z, r, up, out, drop }); }
};
void frustum(MeshBuf &b, double x, double y, V2 u, double L0, double W0, double L1, double W1, double z0, double z1, int f, bool lid = true) {
	const Pts lo = corners(x, y, u, L0, W0), hi = corners(x, y, u, L1, W1);
	for (size_t k = 0; k < 4; k++) { const size_t j = (k + 1) % 4; b.face({ at_h(lo[k], z0), at_h(lo[j], z0), at_h(hi[j], z1), at_h(hi[k], z1) }, pt((lo[k].x + lo[j].x) / 2 - x, (lo[k].y + lo[j].y) / 2 - y, 0.01), f); }
	if (lid && L1 > 0.02) { Pts t; for (const Pt &q : hi) t.push_back(at_h(q, z1)); b.face(t, pt(0, 0, 1), f); }
}
// A plinth with foot and cornice; returns its top.
double plinth(const Kit &k, const Look &s, double x, double y, V2 u, double L, double W, double z0, double z, double H, bool steps) {
	double top = z;
	if (steps) { k.box(s.stone, x, y, u, L + 1.3, W + 1.3, z0, top + 0.17); k.box(s.stone, x, y, u, L + 0.7, W + 0.7, top + 0.17, top + 0.34); top += 0.34; z0 = top; }
	k.box(s.stone, x, y, u, L + 0.22, W + 0.22, z0, top + 0.2); frustum(k.m(s.trim), x, y, u, L + 0.22, W + 0.22, L, W, top + 0.2, top + 0.3, k.f);
	k.box(s.stone, x, y, u, L, W, top + 0.3, top + H - 0.2);
	for (int q : { 1, -1 }) { k.box(s.trim, x + u.x * q * (L / 2 + 0.005), y + u.y * q * (L / 2 + 0.005), u, 0.03, W * 0.66, top + 0.3 + (H - 0.5) * 0.18, top + 0.3 + (H - 0.5) * 0.82); }        // where the name was
	frustum(k.m(s.trim), x, y, u, L, W, L + 0.26, W + 0.26, top + H - 0.2, top + H - 0.1, k.f); k.box(s.trim, x, y, u, L + 0.26, W + 0.26, top + H - 0.1, top + H);
	return top + H;
}
void monument(Site &S, const Tags &t, Kind kind, double x, double y, double id, const HouseBox *ped) {
	Gen &g = S.g;
	if (std::fabs(x) > g.o.half - 4 || std::fabs(y) > g.o.half - 4 || S.taken(x, y, 0.9)) return;
	int who = who_is(t, kind, id);
	double lo, hi, r = S.room(x, y, ped && ped->ok ? std::clamp(jhypot(ped->A, ped->B), 0.9, 4.0) : kind == Obelisk || kind == Column || who == Rider ? 2.3 : 1.5, lo, hi);
	if (r < 0.55) return;
	if (who == Rider && r < 1.5) who = Statesman;
	const double yaw = S.facing(x, y, t, id), h = parse_length(t["height"]).value_or(0), d = hash2(id, 13);
	const V2 u{ fd::cos(yaw), fd::sin(yaw) };
	const Look &s = STONE[int(hash2(id, 17) * 4.99)];
	const int made = made_of(t, who, id), f = g.feat("furniture", "monument", id, &t);
	const Kit k{ g.ms, "building", f };
	const double z0 = lo - 0.3;
	double solid = 0.6;
	if (kind == Stele) {
		const double H = h > 0.6 && h < 5 ? h : 1.5 + 0.8 * d;
		k.box(s.stone, x, y, u, 0.55, 1.1, z0, hi + 0.12); frustum(k.m(s.stone), x, y, u, 0.3, 0.85, 0.24, 0.75, hi + 0.12, hi + H, f);
		k.box("church_bronze", x + u.x * 0.14, y + u.y * 0.14, u, 0.05, 0.42, hi + H * 0.5, hi + H * 0.78);
	} else if (kind == Obelisk) {
		const double H = h > 3 && h < 60 ? h : 6 + 7 * d, w = jmin(H * 0.095, r * 0.55), b = hi + 0.5 + H * 0.1;
		k.box(s.stone, x, y, u, w * 3.2, w * 3.2, z0, hi + 0.2); k.box(s.stone, x, y, u, w * 2.5, w * 2.5, hi + 0.2, hi + 0.42); k.box(s.trim, x, y, u, w * 1.7, w * 1.7, hi + 0.42, b); k.box(s.trim, x, y, u, w * 1.95, w * 1.95, b, b + 0.14);
		frustum(k.m(s.stone), x, y, u, w * 1.15, w * 1.15, w * 0.72, w * 0.72, b + 0.14, hi + H * 0.93, f, false); frustum(k.m(s.trim), x, y, u, w * 0.72, w * 0.72, 0.01, 0.01, hi + H * 0.93, hi + H, f, false);
		solid = w * 1.6;
	} else if (kind == Column) {
		const double H = h > 5 && h < 60 ? h : 9 + 6 * d, q = jmin(0.035 * H + 0.1, r * 0.45), b = plinth(k, s, x, y, u, q * 2.9, q * 2.9, z0, hi, H * 0.16 + 0.5, r > 1.8), e = hi + H - 1.9;
		if (e > b + 2) { column(k, s.trim, x, y, u, q, b, e, false); k.tube(s.trim, x, y, q * 0.8, q * 0.7, e, e + 0.35, true, 12); S.stand(x, y, e + 0.35, yaw, d < 0.6 ? Victory : who < Bust ? who : Statesman, 1.1 + 0.02 * H, made == Steel || made == Red ? Gold : made); }
		solid = q * 1.9;
	} else if (who >= Loop) {
		const double tall = h > 1 && h < 14 ? h : 1.9 + 1.9 * d, H = 0.12 + 0.35 * hash2(id, 19), sc = jmin(jmax(tall - H, 1.2) / TALL[who], r * 1.25), w = jmin(r * 1.5, sc * 1.25);
		k.box(s.stone, x, y, u, w, w, z0, hi + H); S.stand(x, y, hi + H - 0.01, yaw, who, sc, made); solid = w * 0.55;
	} else {
		const bool rider = who == Rider, lion = who == Lion;
		double L = rider ? 2.7 : lion ? 1.7 : who == Bust ? 0.6 : 0.95, W = rider ? 1.15 : lion ? 1.05 : who == Bust ? 0.6 : 0.95;
		double sc = rider ? 1.12 : who == Bust ? 1.1 : lion ? 1.05 : 1.15 + 0.25 * d, H = rider ? 1.8 : who == Bust ? 1.45 : lion ? 0.9 : 1.1 + 0.9 * hash2(id, 23);
		if (h > 1.5 && h < 16) { const double all = H + TALL[who] * sc, q = std::clamp(h / all, 0.6, 2.2); H *= q; sc *= q; }
		const double most = (r * 1.75) / jhypot(L, W);      // it has to fit
		if (most < 1) { L *= most; W *= most; sc *= jmax(0.7, most); }
		sc = jmin(sc, (rider ? L / 2.35 : who == Bust ? 9 : L / (lion ? 1.45 : 0.72)));
		const double top = plinth(k, s, x, y, u, L, W, z0, hi, H, r > jhypot(L, W) / 2 + 0.6 && who != Bust);
		S.stand(x, y, top - 0.01, yaw, who, sc, made == Steel || made == Red ? Bronze : made); solid = jhypot(L, W) * 0.48;
	}
	g.out.points.insert(g.out.points.end(), { x, y, solid });
	S.g.monuments.push_back({ x, y, 1.6 });
}

// A rim along a ring (counter-clockwise), and water in it.
void basin(const Kit &k, const Look &s, const Pts &ring, double wide, double z0, double top, double water, const char *wet) {
	Pts closed = ring;
	closed.push_back(ring[0]);
	Pts in = offset_pts(closed, frames(closed), wide), out = offset_pts(closed, frames(closed), -0.06);
	in.pop_back(); out.pop_back();
	MeshBuf &b = k.m(s.stone), &c = k.m(s.trim);
	for (size_t i = 0; i < ring.size(); i++) {
		const size_t j = (i + 1) % ring.size();
		const V2 d = norm(ring[j].x - ring[i].x, ring[j].y - ring[i].y);
		const Pt n = pt(d.y, -d.x, 0), m = pt(-d.y, d.x, 0), up = pt(0, 0, 1);
		b.face({ at_h(ring[i], z0), at_h(ring[j], z0), at_h(ring[j], top - 0.1), at_h(ring[i], top - 0.1) }, n, k.f);
		c.face({ at_h(out[i], top - 0.1), at_h(out[j], top - 0.1), at_h(out[j], top), at_h(out[i], top) }, n, k.f);
		c.face({ at_h(out[i], top), at_h(out[j], top), at_h(in[j], top), at_h(in[i], top) }, up, k.f);
		b.face({ at_h(in[i], z0), at_h(in[j], z0), at_h(in[j], top), at_h(in[i], top) }, m, k.f);
	}
	std::vector<double> xy;
	for (const Pt &q : in) { xy.push_back(q.x); xy.push_back(q.y); }
	MeshBuf &w = k.ms.get("pole", wet);
	const int v = w.count();
	for (const Pt &q : in) w.v(q.x, q.y, water, q.x, q.y);
	const std::vector<int> idx = earcut(xy, {});
	for (size_t t = 0; t + 2 < idx.size(); t += 3) w.t_up(v + idx[t], v + idx[t + 1], v + idx[t + 2], k.f);
}
// What stands in the middle: bowls above each other, or a figure above its jets. r: the room around it.
void heart(Site &S, const Kit &k, const Look &s, double x, double y, double yaw, double r, double floor, double water, double id, const Tags &t) {
	const double d = hash2(id, 31), q = std::clamp(r * 0.42, 0.34, 1.5);
	const V2 u{ fd::cos(yaw), fd::sin(yaw) };
	if (d < 0.5) {
		const int n = r > 2.4 ? 3 : r > 1.2 ? 2 : 1;
		double z = water, w = q;
		k.tube(s.stone, x, y, w * 0.62, w * 0.5, floor, water + 0.16, true, 8); z += 0.16;
		for (int i = 0; i < n; i++) {
			const double H = i ? 0.75 : 0.5 + 0.45 * q, foot = z;
			k.lathe(s.stone, x, y, { { w * 0.26, foot }, { w * 0.19, foot + H * 0.3 }, { w * 0.28, foot + H * 0.6 }, { w * 0.20, foot + H * 0.8 }, { w * 0.42, foot + H } }, 12);
			z = foot + H; k.lathe(s.trim, x, y, { { w * 0.42, z }, { w * 0.86, z + 0.13 }, { w, z + 0.26 }, { w, z + 0.32 } }, 18); k.tube("basin", x, y, w * 0.93, w * 0.93, z + 0.30, z + 0.325, true, 18);
			S.jet(x, y, z + 0.33, w, 0.02, 0.10, z + 0.33 - (i ? foot - 0.02 : water)); z += 0.3; w *= 0.56;
		}
		S.jet(x, y, z + 0.02, 0.0, 0.5 + 0.35 * q, jmin(0.3, w * 0.9), 0.5 + 0.35 * q);
	} else {
		const int who = d < 0.72 ? Fish : d < 0.84 ? Victory : d < 0.93 ? Lion : Guard;
		const double H = 0.7 + 0.5 * q, w = jmax(q * 0.9, 0.6), sc = jmin(1.35, (who == Lion ? 0.95 : 1.15) * jmax(0.62, w / 0.95)), z = water + H;
		k.box(s.stone, x, y, u, w * 1.35, w * 1.35, floor, water + 0.14); k.box(s.stone, x, y, u, w, w, water + 0.14, z - 0.12); k.box(s.trim, x, y, u, w * 1.18, w * 1.18, z - 0.12, z);
		S.stand(x, y, z - 0.01, yaw, who, sc, made_of(t, who, id + 1));
		for (int i = 0; i < 4; i++) { const double a = yaw + PI / 2 * i + PI / 4; S.jet(x + fd::cos(a) * w * 0.55, y + fd::sin(a) * w * 0.55, water + 0.1, 0.02, 0.3 + 0.2 * r, 0.25 + 0.16 * r, 0.3 + 0.2 * r + 0.1); }
	}
}
void fountain_at(Site &S, const Tags &t, double x, double y, double id) {
	Gen &g = S.g;
	if (std::fabs(x) > g.o.half - 5 || std::fabs(y) > g.o.half - 5 || S.taken(x, y, 1.2)) return;
	double lo, hi;
	const double r = S.room(x, y, 1.5 + 1.5 * hash2(id, 3), lo, hi);
	if (r < 0.7) return;
	const Look &s = STONE[int(hash2(id, 17) * 4.99)];
	const int f = g.feat("furniture", "fountain", id, &t);
	const Kit k{ g.ms, "building", f };
	const double yaw = S.facing(x, y, t, id), top = hi + 0.52, water = hi + 0.38, d = hash2(id, 9);
	const int n = d < 0.35 ? 8 : 20;
	Pts ring = Kit::ring(x, y, r, 0, n);
	if (n == 20 && d > 0.7 && r > 1.5) for (int i = 0; i < n; i++) { const double a = PI * 2 * i / n, q = r * (0.86 + 0.14 * std::fabs(fd::cos(2 * a))); ring[size_t(i)] = pt(x + fd::cos(a) * q, y + fd::sin(a) * q, 0); }       // four lobes
	if (hi - lo < 0.25 && r > 1.6) k.tube(s.stone, x, y, r + 0.45, r + 0.45, lo - 0.2, hi + 0.14, true, n);
	basin(k, s, ring, r > 1.4 ? 0.34 : 0.22, lo - 0.3, top, water, "basin");
	heart(S, k, s, x, y, yaw, r - 0.3, lo - 0.1, water, id, t);
	g.out.points.insert(g.out.points.end(), { x, y, r });
	S.g.monuments.push_back({ x, y, r });
}
void fountain_in(Site &S, const Cover &c) {
	Gen &g = S.g;
	Pts ring = c.outer;
	if (ring.size() > 1 && dist(ring.front(), ring.back()) < 0.05) ring.pop_back();
	for (size_t i = 0; i < ring.size() && ring.size() > 4;) if (dist(ring[i], ring[(i + 1) % ring.size()]) < 0.25) ring.erase(ring.begin() + long(i)); else i++;
	if (ring.size() < 3) return;
	if (polygon_area(ring) < 0) std::reverse(ring.begin(), ring.end());
	double lo = INF, hi = -INF, len = 0;
	V2 m{ 0, 0 };
	for (size_t i = 0; i < ring.size(); i++) {
		if (std::fabs(ring[i].x) > g.o.half - 2 || std::fabs(ring[i].y) > g.o.half - 2) return;
		const double h = S.surface(ring[i].x, ring[i].y), l = dist(ring[i], ring[(i + 1) % ring.size()]);
		lo = jmin(lo, h); hi = jmax(hi, h); len += l; m.x += (ring[i].x + ring[(i + 1) % ring.size()].x) / 2 * l; m.y += (ring[i].y + ring[(i + 1) % ring.size()].y) / 2 * l;
	}
	m = { m.x / len, m.y / len };
	static const Tags none;
	const Tags &t = c.osm.tags ? *c.osm.tags : none;
	const double id = double(c.osm.id);
	auto edge = [&](double x, double y) { double d = INF; for (size_t i = 0; i < ring.size(); i++) { const Near q = closest_on_segment(x, y, ring[i], ring[(i + 1) % ring.size()]); d = jmin(d, jhypot(q.x - x, q.y - y)); } return point_in_ring(x, y, ring) ? d : -d; };
	const double r = edge(m.x, m.y), area = std::fabs(polygon_area(ring));
	if (area < 1.2) { fountain_at(S, t, m.x, m.y, id); return; }
	const Look &s = STONE[int(hash2(id, 17) * 4.99)];
	const int f = g.feat("furniture", "fountain", id, &t);
	const Kit k{ g.ms, "building", f };
	const bool flat = hi - lo < 0.5, large = area > 140;
	const double rise = large ? 0.32 : 0.5, top = hi + rise, water = top - 0.14, wide = std::clamp(0.12 + r * 0.14, 0.14, large ? 0.55 : 0.36);
	basin(k, s, ring, wide, lo - 0.3, top, water, "basin");
	S.g.monuments.push_back({ m.x, m.y, jmax(0.5, r * 0.6) });
	Barrier b;
	for (size_t i = 0; i <= ring.size(); i++) { b.pts.push_back(float(ring[i % ring.size()].x)); b.pts.push_back(float(ring[i % ring.size()].y)); }
	b.w = 0.3; b.h = top;
	if (area < 20) g.out.points.insert(g.out.points.end(), { m.x, m.y, jmax(0.6, r) }); else g.out.lines.push_back(std::move(b));
	if (r < 0.45) { S.jet(m.x, m.y, water, 0.0, 0.45, 0.1, 0.45); return; }
	bool art = false;                           // the map has somebody standing in it
	for (size_t i = 0; i + 6 < g.out.statues.size(); i += 7) art = art || jhypot(g.out.statues[i] - m.x, g.out.statues[i + 1] - m.y) < r + 1;
	const HouseBox box = house_box(ring);
	const bool modern = large && hash2(id, 41) < 0.55;
	if (!art && !modern && flat) heart(S, k, s, m.x, m.y, S.facing(m.x, m.y, t, id), jmin(r - wide, 3.2), lo - 0.1, water, id, t);
	else if (!art && !(box.ok && box.A > 2.2 * box.B)) S.jet(m.x, m.y, water, 0.0, std::clamp(r * 0.7, 0.8, 5.5), jmin(r * 0.25, 0.8), std::clamp(r * 0.7, 0.8, 5.5));
	if (!box.ok || r < 1.6) return;
	// Jets: along a long pool in its middle, around a round one toward it.
	const double up = std::clamp(r * 0.38, 0.5, 2.4);
	if (box.A > 2.2 * box.B) for (double a = -box.A + box.B; a <= box.A - box.B + 0.01; a += std::clamp(box.B * 1.1, 1.8, 6.0)) {
		const double x = box.cx + box.u.x * a, y = box.cy + box.u.y * a;
		if (jhypot(x - m.x, y - m.y) > (art || modern ? 0.0 : 2.5) && edge(x, y) > 0.8) S.jet(x, y, water, 0.0, up * 1.3, 0.2, up * 1.3);
	} else for (int i = 0, n = std::clamp(int(r * 2.6), 6, 24); i < n; i++) {
		const double a = PI * 2 * i / n, q = r * 0.78, x = m.x + fd::cos(a) * q, y = m.y + fd::sin(a) * q;
		if (edge(x, y) > 0.3) S.jet(x, y, water, -0.02 - a, up, q * 0.55, up);        // r below zero: one stream, and where it points from
	}
}
} // namespace

bool is_fountain(const Tags &t) { return fountain_tag(t); }
bool is_tap(const Tags &t) { return t["amenity"] == "fountain" && tap(t); }
void emit_monuments(Gen &g, Places &pl, const HeightFn &surface) {
	Site S{ g, pl, surface };
	const Net &net = g.net;
	auto shape = [&](const Way &w) { Pts p; for (size_t i = 0; i + 1 < w.nodes.size(); i++) if (const Node *n = net.osm->nodes.find(w.nodes[i])) { const V2 q = net.proj.forward(n->lat, n->lon); p.push_back(pt(q.x, q.y)); } return p; };
	for (const Way &w : net.osm->ways) {
		if (w.tags.v.empty() || w.nodes.size() < 4 || w.nodes.front() != w.nodes.back() || fountain_tag(w.tags)) continue;
		const Kind k = kind_of(w.tags, double(w.id));
		if (k == None) continue;
		const Pts p = shape(w);
		if (p.size() < 3 || std::fabs(polygon_area(p)) > 90) continue;
		if (const HouseBox b = house_box(p); b.ok) monument(S, w.tags, k, b.cx, b.cy, double(w.id), &b);
	}
	for (const auto &[id, n] : net.osm->nodes) {
		if (n.tags.v.empty()) continue;
		const Kind k = kind_of(n.tags, double(id));
		if (k == None) continue;
		const V2 p = net.proj.forward(n.lat, n.lon);
		monument(S, n.tags, k, p.x, p.y, double(id), nullptr);
	}
	for (const Cover &c : g.fountains) fountain_in(S, c);
	for (const auto &[id, n] : net.osm->nodes) if (!n.tags.v.empty() && fountain_tag(n.tags) && !tap(n.tags)) {
		const V2 p = net.proj.forward(n.lat, n.lon);
		bool in = false;
		for (const Cover &c : g.fountains) in = in || in_area(c, p.x, p.y);
		if (!in) fountain_at(S, n.tags, p.x, p.y, double(id));
	}
}
} // namespace osmcore::gen
