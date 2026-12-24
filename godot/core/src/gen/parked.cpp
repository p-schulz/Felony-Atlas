// Parked cars and bicycles (parked.js): cars in the parking bands of roads and in the stalls
// of parking lots, bicycles against facades. The game turns every parked car into a vehicle.
#include "../traffic/traffic_sim.h"
#include "gen.h"

namespace osmcore::gen {
namespace {

void lbox(MeshBuf &buf, double x, double y, V2 u, double len, double wid, double z0, double z1, int f) { buf.box(corners(x, y, u, len, wid), z0, z1, f); }
// Square beam between two points.
void beam(MeshBuf &buf, const Pt &A, const Pt &B, double w, int f) {
	const double dx = B.x - A.x, dy = B.y - A.y, dh = B.h - A.h;
	double sx = -dy, sy = dx;
	const double sl = jhypot(sx, sy);
	if (sl < 1e-6) { sx = 1; sy = 0; } else { sx /= sl; sy /= sl; }
	double ux = dy * 0 - dh * sy, uy = dh * sx - dx * 0, uh = dx * sy - dy * sx, ul = jhypot(ux, uy, uh);
	if (ul == 0) ul = 1;
	ux /= ul; uy /= ul; uh /= ul;
	const double r = w / 2;
	auto corner = [&](const Pt &P, int a, int b) { return pt(P.x + sx * a * r + ux * b * r, P.y + sy * a * r + uy * b * r, P.h + uh * b * r); };
	const int k[4][2] = { { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } };
	for (int i = 0; i < 4; i++) {
		const int a0 = k[i][0], b0 = k[i][1], a1 = k[(i + 1) % 4][0], b1 = k[(i + 1) % 4][1];
		buf.face({ corner(A, a0, b0), corner(B, a0, b0), corner(B, a1, b1), corner(A, a1, b1) }, pt(sx * (a0 + a1) + ux * (b0 + b1), sy * (a0 + a1) + uy * (b0 + b1), uh * (b0 + b1)), f);
	}
}

struct Lot {
	Gen &g;
	Places &pl;
	Buckets<Spot> avoid{ 20 };
	const int max_cars = 4000;

	bool avoided(double x, double y) const {
		for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) for (const Spot &a : avoid.at(x, y, i, j)) if (jhypot(a.x - x, a.y - y) < a.r) return true;
		return false;
	}
	bool full() const { return int(g.out.parked.size()) >= max_cars; }
	void add(double x, double y, double h, double yaw, bool van, double L, int colour) {
		const VehicleType &T = VEHICLE_TYPES[van];
		g.out.parked.push_back({ x, y, h, yaw, van, L, T.W, T.H, CAR_COLOURS[colour] });
	}
	static double length_of(bool van, Stream &r) { const VehicleType &T = VEHICLE_TYPES[van]; return T.L0 + (T.L1 - T.L0) * r(); }

	void band(const Edge &e, int s, bool left_hand) {
		const Profile &p = e.prof;
		const Park &pk = s > 0 ? p.parkL : p.parkR;
		if (!pk.on) return;
		const Cyc &cyc = s > 0 ? p.cycL : p.cycR;
		const std::vector<double> &b = s > 0 ? e.tp.bL : e.tp.bR;
		const Pts &P = e.tp.P;
		const double total = e.tp.cum.back(), inner = p.travel / 2 + (cyc.on && cyc.lane ? cyc.width : 0), outer = inner + pk.width, mid = (inner + outer) / 2;
		const bool parallel = pk.orientation == "parallel", forward = p.oneway || (s < 0) != left_hand;
		const double step = parallel ? 5.9 : 2.6, occ = pk.inferred ? 0.7 : 0.8;
		Stream r(double(e.way_ids[0]), s + 3, mround(total * 10));
		for (double sl = 2.5; sl + step < total - 2.5; sl += step) {
			if (full()) break;
			const double roll = r();
			const bool van = r() < 0.12;
			const double Lc = length_of(van, r);
			const int colour = r.below(10);
			if (roll > occ) continue;
			const int A = along(P, e.tp.cum, sl, 0).i, B = along(P, e.tp.cum, sl + step, 0).i;
			if (b[A] < outer - 0.05 || b[B] < outer - 0.05 || b[std::max(0, A - 1)] < outer - 0.05) continue;
			const AlongPt c = along(P, e.tp.cum, sl + step / 2, s * mid);
			if (avoided(c.x, c.y) || pl.in_building(c.x, c.y, 0.6)) continue;
			const double dir = fd::atan2(c.ty, c.tx);
			double yaw = dir + (forward ? 0 : PI);
			if (pk.orientation == "diagonal") yaw = dir + (forward ? 0 : PI) + (forward ? s : -s) * (PI / 3);
			else if (pk.orientation == "perpendicular") yaw = dir + s * (PI / 2) * (r() < 0.5 ? 1 : -1);
			if (!parallel && van) continue;       // vans do not fit angled stalls
			g.feat("parked_vehicle", van ? "van" : "car", e.way_ids[0]);
			add(c.x, c.y, c.h, yaw, van, parallel ? Lc : jmin(Lc, 4.6), colour);
		}
	}
	// Surface parking lots: stalls in double rows, painted lines.
	void lot(const Cover &lot) {
		const Pts &ring = lot.outer;
		double best = 0;
		V2 ax{ 1, 0 };
		for (size_t i = 0; i < ring.size(); i++) {
			const Pt &a = ring[i], &b = ring[(i + 1) % ring.size()];
			const double L = jhypot(b.x - a.x, b.y - a.y);
			if (L > best) { best = L; ax = { (b.x - a.x) / L, (b.y - a.y) / L }; }
		}
		const V2 nx{ -ax.y, ax.x };
		Bounds q;
		for (const Pt &p : ring) q.add(p.x * ax.x + p.y * ax.y, p.x * nx.x + p.y * nx.y);
		const double u0 = q.x0, u1 = q.x1, v0 = q.y0, v1 = q.y1, lift = g.ground.lift(6);
		auto W = [&](double u, double v) { return pt(ax.x * u + nx.x * v, ax.y * u + nx.y * v); };
		Stream r(double(lot.osm.id), mround(lot.area), 71);
		MeshBuf &lines = g.ms.get("marking", "marking_white");
		const int f = g.feat("parking_stalls", "lot", lot.osm.type == 'w' ? lot.osm.id : 0);
		std::vector<std::pair<double, int>> rows;
		for (double v = v0 + 0.6; v + 5 <= v1 - 0.4; v += 16) { rows.push_back({ v + 2.5, 1 }); if (v + 10 <= v1 - 0.4) rows.push_back({ v + 7.5, -1 }); }
		for (auto [vc, face] : rows) {
			bool prev = false;
			for (double u = u0 + 0.8; u + 2.5 <= u1 - 0.5; u += 2.5) {
				const Pt c = W(u + 1.25, vc);
				bool ok = true;
				for (const Pt &k : { W(u + 0.05, vc - 2.4), W(u + 2.45, vc - 2.4), W(u + 2.45, vc + 2.4), W(u + 0.05, vc + 2.4) }) ok = ok && in_area(lot, k.x, k.y);
				ok = ok && !pl.in_building(c.x, c.y, 1.2) && !pl.near_way(c.x, c.y, 0.4);
				if (!ok) { prev = false; continue; }
				const double h = g.ground.sample(c.x, c.y) + lift + 0.002;
				if (g.o.markings) for (double du : { 0.0, 2.5 }) {
					if (du == 0 && prev) continue;
					const Pt a = W(u + du, vc - 2.4), b = W(u + du, vc + 2.4);
					const double sx = ax.x * 0.06, sy = ax.y * 0.06;
					int v[4], i = 0;
					for (const Pt &p : { pt(a.x - sx, a.y - sy), pt(a.x + sx, a.y + sy), pt(b.x + sx, b.y + sy), pt(b.x - sx, b.y - sy) }) v[i++] = lines.v(p.x, p.y, g.ground.sample(p.x, p.y) + lift + 0.004, p.x, p.y);
					lines.t_up(v[0], v[1], v[2], f); lines.t_up(v[0], v[2], v[3], f);
				}
				prev = true;
				if (full() || r() > 0.65) continue;
				const bool van = r() < 0.12;
				const double Lc = jmin(length_of(van, r), 4.7);
				const int colour = r.below(10);
				if (van) continue;
				// Nose in toward the stall end away from the aisle, sometimes backed in.
				const double aisle = fd::atan2(nx.y * face, nx.x * face), yaw = r() < 0.8 ? aisle + PI : aisle;
				g.feat("parked_vehicle", "car");
				add(c.x, c.y, h, yaw, false, Lc, colour);
			}
		}
	}
	// Bicycles leaning against facades at the back of sidewalks.
	void facade(const Edge &e, int s) {
		const Walk &sw = s > 0 ? e.prof.left : e.prof.right;
		if (!sw.has || sw.width < 1.6) return;
		const Pts &P = e.tp.P;
		const Cum &cum = e.tp.cum;
		const double total = cum.back(), off = (s > 0 ? e.prof.hwL : e.prof.hwR) + sw.width - 0.35;
		Stream r(double(e.way_ids[0]), s + 5, 83);
		for (double sl = 8 + r() * 10; sl < total - 4; sl += 14 + r() * 14) {
			if (r() > 0.22) continue;
			size_t i = 1;
			while (i < P.size() - 1 && cum[i] < sl) i++;
			const Pt &a = P[i - 1], &b = P[i];
			double seg = cum[i] - cum[i - 1];
			if (seg == 0) seg = 1;
			const double t = (sl - cum[i - 1]) / seg, tx = (b.x - a.x) / seg, ty = (b.y - a.y) / seg, nx = -ty * s, ny = tx * s;
			const double x = a.x + (b.x - a.x) * t + nx * off, y = a.y + (b.y - a.y) * t + ny * off;
			if (!pl.in_building(x + nx * 1.1, y + ny * 1.1, 0) || pl.in_building(x, y, 0.25) || avoided(x, y)) continue;
			const int k = 1 + r.below(3);
			const double h = a.h + (b.h - a.h) * t + g.o.curb_height;
			for (int j = 0; j < k; j++) {
				const double cx = x + tx * j * 0.75, cy = y + ty * j * 0.75;
				if (pl.in_building(cx, cy, 0.25)) break;
				const double yaw = fd::atan2(ty, tx) + (r() < 0.5 ? 0 : PI);
				const int colour = r.below(BIKE_COLOURS);
				bike_mesh(g.ms, cx, cy, yaw, h, colour, g.feat("bicycle", "", e.way_ids[0]));
			}
		}
	}
};

} // namespace

void bike_mesh(MeshSet &ms, double x, double y, double yaw, double h, int colour, int f) {
	const V2 u{ fd::cos(yaw), fd::sin(yaw) };
	auto P = [&](double a, double z, double lat = 0) { return pt(x + u.x * a - u.y * lat, y + u.y * a + u.x * lat, h + z); };
	MeshBuf &tyre = ms.get("bicycle", "tyre");
	for (double ax : { -0.52, 0.52 }) {
		Pts ring;
		for (int k = 0; k < 8; k++) { const double a = (k / 8.0) * PI * 2; ring.push_back(P(ax + fd::cos(a) * 0.34, 0.34 + fd::sin(a) * 0.34)); }
		tyre.face(ring, pt(-u.y, u.x, 0), f);
		tyre.face(ring, pt(u.y, -u.x, -0.0), f);
	}
	MeshBuf &frame = ms.get("bicycle", "bike_" + std::to_string(colour));
	const Pt BB = P(0, 0.3), head = P(0.42, 0.8), seat = P(-0.13, 0.86), rear = P(-0.52, 0.34), front = P(0.52, 0.34);
	for (auto [A, B] : { std::pair(BB, head), std::pair(BB, seat), std::pair(seat, head), std::pair(BB, rear), std::pair(seat, rear), std::pair(head, front) }) beam(frame, A, B, 0.045, f);
	beam(frame, head, P(0.38, 1.0), 0.04, f);
	beam(tyre, P(0.38, 1.0, -0.28), P(0.38, 1.0, 0.28), 0.035, f);
	const Pt s = P(-0.15, 0);
	lbox(tyre, s.x, s.y, u, 0.26, 0.12, h + 0.9, h + 0.96, f);
}

void emit_parked(Gen &g, Places &places, const std::vector<Spot> &avoid) {
	const Options &o = g.o;
	Lot p{ g, places };
	for (const Spot &a : avoid) p.avoid.put(a.x, a.y, a);
	const bool left_hand = o.driving_side == "left" || (o.driving_side != "right" && left_hand_country(o.country));
	for (const Edge &e : g.net.road.edges) {
		if (!e.tp.on || e.prof.tunnel || (!e.prof.parkL.on && !e.prof.parkR.on) || p.full() || e.tp.bL.empty() || e.tp.cum.back() < 6) continue;
		p.band(e, 1, left_hand);
		p.band(e, -1, left_hand);
	}
	for (const Cover &c : g.covers) if (c.cls == "parking" && c.area > 1 && !(c.area < 150 || p.full())) p.lot(c);
	for (const Edge &e : g.net.road.edges) if (e.tp.on && !e.prof.tunnel) { p.facade(e, 1); p.facade(e, -1); }
}

} // namespace osmcore::gen
