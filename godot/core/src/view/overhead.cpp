#include "overhead.h"
#include "../world/ragdoll.h"
#include <algorithm>
#include <cmath>
#include <unordered_map>
#include <unordered_set>

namespace osmcore {

double wire_height(const std::string &c) { return c == "tram" || c == "light_rail" ? 5.0 : c == "rail" ? 5.5 : c == "narrow_gauge" ? 4.8 : 0; }

namespace {

struct Near {                                                  // points on the ground, by cells of 4 m
	struct Q { double x, y, r; };
	std::unordered_map<int64_t, std::vector<Q>> cells;
	static int64_t key(double x, double y) { return int64_t(std::floor(x / 4)) * 1000003 + int64_t(std::floor(y / 4)); }
	void add(double x, double y, double r) { cells[key(x, y)].push_back({ x, y, r }); }
	bool hits(double x, double y, double more = 0) const {
		for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) if (const auto it = cells.find(key(x + i * 4, y + j * 4)); it != cells.end()) for (const Q &q : it->second) if (std::hypot(q.x - x, q.y - y) < q.r + more) return true;
		return false;
	}
};
struct Track { std::vector<V3> p; std::vector<double> cum; std::string cls; double wire, cable, side, most; bool under = false; };
struct At { V3 p, t, n; };
At at(const Track &T, double s) {
	size_t i = 1;
	while (i + 1 < T.cum.size() && T.cum[i] < s) i++;
	const V3 a = T.p[i - 1], b = T.p[i];
	const double l = std::max(1e-6, T.cum[i] - T.cum[i - 1]);
	const V3 t = V3{ b.x - a.x, b.y - a.y, 0 }.unit();
	return { a + (b - a) * std::clamp((s - T.cum[i - 1]) / l, 0.0, 1.0), t, { -t.y, t.x, 0 } };
}

constexpr double CEILING = 5.5;        // of a rail tunnel, over the rails (gen/model.h: RAIL_CLEAR - RAIL_TOP)
const V3 STEEL{ 0.33, 0.34, 0.34 }, GREEN{ 0.045, 0.075, 0.06 }, CONCRETE{ 0.36, 0.35, 0.33 }, CLAY{ 0.16, 0.055, 0.03 };

struct Builder {
	Overhead &O;
	OverheadBlock &block(V3 p) { return O.blocks[{ int(std::floor(p.x / O.BLOCK)), int(std::floor(p.y / O.BLOCK)) }]; }
	static int put(OverheadBlock::Mesh &m, V3 p, V3 n, double u, double v, V3 c) {
		m.pos.insert(m.pos.end(), { float(p.x), float(p.z), float(-p.y) }); m.nrm.insert(m.nrm.end(), { float(n.x), float(n.z), float(-n.y) });
		m.uv.insert(m.uv.end(), { float(u), float(v) }); m.col.insert(m.col.end(), { float(c.x), float(c.y), float(c.z), 1.f });
		return int(m.pos.size() / 3) - 1;
	}
	void wire(V3 a, V3 b, double r) {
		OverheadBlock::Mesh &m = block((a + b) * 0.5).wire;
		const V3 t = (b - a).unit();
		const int i = put(m, a, t, -1, r, {}); put(m, a, t, 1, r, {}); put(m, b, t, 1, r, {}); put(m, b, t, -1, r, {});
		m.idx.insert(m.idx.end(), { i, i + 1, i + 2, i, i + 2, i + 3 });
	}
	// A tube, or with four sides a beam.
	void tube(V3 a, V3 b, double r0, double r1, int sides, V3 c) {
		OverheadBlock::Mesh &m = block(a).solid;
		const V3 t = (b - a).unit(), u = t.cross(std::fabs(t.z) > 0.9 ? V3{ 1, 0, 0 } : V3{ 0, 0, 1 }).unit(), w = t.cross(u);
		for (int i = 0; i < sides; i++) {
			const double p = (i + 0.5) * 6.283185 / sides, q = (i + 1.5) * 6.283185 / sides, mid = (p + q) / 2;
			const V3 e = u * std::cos(p) + w * std::sin(p), f = u * std::cos(q) + w * std::sin(q), n = u * std::cos(mid) + w * std::sin(mid);
			const int k = put(m, a + e * r0, sides > 4 ? e : n, 0, 0, c); put(m, a + f * r0, sides > 4 ? f : n, 0, 0, c); put(m, b + f * r1, sides > 4 ? f : n, 0, 0, c); put(m, b + e * r1, sides > 4 ? e : n, 0, 0, c);
			m.idx.insert(m.idx.end(), { k, k + 2, k + 1, k, k + 3, k + 2 });
		}
		// Its end, as seen from above.
		const int k = put(m, b, t, 0, 0, c);
		for (int i = 0; i < sides; i++) { const double p = (i + 0.5) * 6.283185 / sides; put(m, b + (u * std::cos(p) + w * std::sin(p)) * r1, t, 0, 0, c); }
		for (int i = 0; i < sides; i++) m.idx.insert(m.idx.end(), { k, k + 1 + (i + 1) % sides, k + 1 + i });
	}
	void mast(double x, double y, double foot, double top, bool rail) {
		if (rail) { tube({ x, y, foot - 0.4 }, { x, y, foot + 0.25 }, 0.36, 0.36, 4, CONCRETE); tube({ x, y, foot }, { x, y, top }, 0.16, 0.13, 4, STEEL); }
		else { tube({ x, y, foot - 0.3 }, { x, y, foot + 0.5 }, 0.17, 0.15, 8, GREEN); tube({ x, y, foot }, { x, y, top }, 0.12, 0.07, 8, GREEN); }
		O.masts.insert(O.masts.end(), { x, y, foot, rail ? 0.3 : 0.18 });
	}
	void insulator(V3 a, V3 dir) { const V3 u = dir.unit(); tube(a, a + u * 0.35, 0.05, 0.05, 6, CLAY); }
};

} // namespace

Overhead plan_overhead(MapData &d, const std::vector<double> &keep) {
	Overhead O;
	Builder B{ O };
	WalkGrid &g = d.grid;
	std::vector<Track> tracks;
	Near rails, busy;
	std::unordered_set<int64_t> corridor;                      // cells of 24 m along the wires: the rest of the city does not matter
	const auto close = [&](double x, double y) { return corridor.count(Near::key(x / 6, y / 6)) > 0; };
	for (const RailLink &l : d.graph.rail.links) for (const double off : l.offsets) {
		const bool wired = wire_height(l.cls) > 0, rail = l.cls == "rail";
		Track T{ {}, {}, l.cls, wire_height(l.cls), rail ? 1.25 : l.cls == "tram" ? 0 : 0.85, rail ? 2.9 : 2.25, rail ? 48. : l.cls == "tram" ? 28. : 36. };
		const size_t n = l.pts.size() / 3;
		if (n < 2) continue;
		for (size_t i = 0; i < n; i++) {
			const double *a = &l.pts[(i ? i - 1 : 0) * 3], *b = &l.pts[std::min(i + 1, n - 1) * 3];
			const V3 t = V3{ b[0] - a[0], b[1] - a[1], 0 }.unit();
			T.p.push_back({ l.pts[i * 3] - t.y * off, l.pts[i * 3 + 1] + t.x * off, l.pts[i * 3 + 2] });
			T.cum.push_back(i ? T.cum.back() + std::hypot(T.p[i].x - T.p[i - 1].x, T.p[i].y - T.p[i - 1].y) : 0);
		}
		if (T.cum.back() < 0.5) continue;
		if (l.under) {                                         // from the ceiling
			for (double s = 0, L = T.cum.back(); wired && s < L; s += 6) {
				const V3 up{ 0, 0, T.wire }, a = at(T, s).p + up, b = at(T, std::min(L, s + 6)).p + up;
				B.wire(a, b, 0.011); O.metres += (b - a).len();
				B.wire(a, a + V3{ 0, 0, std::max(0.1, CEILING - T.wire) }, 0.02);
			}
			continue;
		}
		for (double s = 0; s <= T.cum.back(); s += 1.5) { const V3 p = at(T, s).p; rails.add(p.x, p.y, rail ? 2.6 : 2.05); }
		if (!wired) continue;
		for (double s = 0; s <= T.cum.back() + 8; s += 8) { const V3 p = at(T, s).p; for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) corridor.insert(Near::key(p.x / 6 + i * 4, p.y / 6 + j * 4)); }
		tracks.push_back(std::move(T));
	}
	if (tracks.empty()) return O;
	for (const Path &p : d.graph.paths) if (!p.under) for (size_t i = 0; i + 5 < p.pts.size(); i += 3) {
		if (!close(p.pts[i], p.pts[i + 1]) && !close(p.pts[i + 3], p.pts[i + 4])) continue;
		const double dx = p.pts[i + 3] - p.pts[i], dy = p.pts[i + 4] - p.pts[i + 1];
		const int n = std::max(1, int(std::hypot(dx, dy) / 1.5));
		for (int k = 0; k <= n; k++) busy.add(p.pts[i] + dx * k / n, p.pts[i + 1] + dy * k / n, 2.0);
	}
	for (size_t i = 0; i + 2 < keep.size(); i += 3) if (close(keep[i], keep[i + 1])) busy.add(keep[i], keep[i + 1], keep[i + 2]);

	double cut = 0;                                            // how far the street lies above a track on a ramp
	auto foot_at = [&](double x, double y, double h) {
		if (cut > 0) {
			const double f = g.ground(x, y);
			return std::isnan(f) || f < h - 1.3 || f > h + cut + 1 || std::fabs(x) > g.half - 2 || std::fabs(y) > g.half - 2 || rails.hits(x, y) || busy.hits(x, y, 0.2) || g.blocked(x, y, f, 7.5, 0.5, 0.2) ? double(NAN) : f;
		}
		double f = g.height(x, y, h, 0.9);
		// Below a low deck: the mast stands on that.
		if (const int k = g.idx(x, y); k >= 0 && !std::isnan(f) && std::fabs(f - h) <= 1.3 && g.ov_top[k] > f + 1 && g.ov_top[k] < h + 3.6) {
			f = g.ov_top[k];
			return rails.hits(x, y) || g.blocked(x, y, f, 4.5, 0.5, 0.45) ? double(NAN) : f;
		}
		if (std::isnan(f) || std::fabs(f - h) > 1.3 || std::fabs(x) > g.half - 2 || std::fabs(y) > g.half - 2) return double(NAN);
		if (rails.hits(x, y) || busy.hits(x, y, 0.2) || g.footway(x, y) || g.blocked(x, y, f, 7.5, 0.5, 0.45)) return double(NAN);
		return f;
	};
	// On a bridge: beside its deck, held by a beam.
	auto deck_at = [&](double x, double y, double h) {
		const double f = g.ground(x, y);
		return !std::isnan(f) && f < h - 1.3 && std::fabs(x) < g.half - 2 && std::fabs(y) < g.half - 2 && !rails.hits(x, y) && !g.wall_at(x, y, h) && !g.wall_at(x, y, h + 4);
	};
	// A house, or a bridge so low that the wire would hang above its deck.
	auto covered = [&](V3 p, const Track &T) {
		const int k = g.idx(p.x, p.y);
		return k >= 0 && (g.wall_at(p.x, p.y, p.z + T.wire) || (g.ov_top[k] > p.z + T.wire - 2.2 && g.ov_low[k] < p.z + T.wire + T.cable + 0.2 && g.ov_low[k] > p.z + 1));
	};
	struct Span { V3 a, b; };
	std::vector<Span> spans;
	std::vector<At> held;                                      // where something carries the wire
	struct Anchor { bool ok = false, wall = false; V3 p; };
	auto anchor = [&](const At &q, double side, double from, double wire) {
		Anchor A;
		for (double off = from; off < 18; off += 0.3) {
			const V3 p = q.p + q.n * (side * off);
			if (g.wall_at(p.x, p.y, q.p.z + wire + 1.4)) { A = { true, true, { p.x, p.y, q.p.z + wire + 1.0 } }; return A; }
			if (const double f = foot_at(p.x, p.y, q.p.z); !std::isnan(f)) { A = { true, false, { p.x, p.y, f } }; return A; }
		}
		return A;
	};
	// Something that holds the wire of T at q; c: where the wire is, m: the cable above it.
	auto hold = [&](const Track &T, const At &q, V3 c, V3 m, bool end) {
		for (const At &o : held) {
			const V3 v = o.p - q.p;
			if (std::fabs(v.dot(q.n)) < 1.2 && std::fabs(v.dot(q.t)) < (end ? 11 : 5) && std::fabs(v.z) < 2) return;
		}
		held.push_back(q);
		for (const Span &s : spans) {                          // the wire across the street that holds the other track
			const V3 v = s.b - s.a;
			const double l2 = v.x * v.x + v.y * v.y, u = ((q.p.x - s.a.x) * v.x + (q.p.y - s.a.y) * v.y) / l2;
			if (u <= 0 || u >= 1 || std::hypot(s.a.x + v.x * u - q.p.x, s.a.y + v.y * u - q.p.y) > 1.0) continue;
			B.wire(c, { c.x, c.y, c.z + 0.45 }, 0.02);
			return;
		}
		const bool rail = T.cls == "rail", tram = T.cable == 0;
		// Beside the track, on the side without a second one if there is a choice.
		double side = 0, off = 0, foot = 0, worst = 1e9;
		bool deck = false;
		for (const double sd : { 1.0, -1.0 }) for (double o = T.side; o < T.side + 1.6; o += 0.4) {
			const V3 p = q.p + q.n * (sd * o);
			double f = foot_at(p.x, p.y, q.p.z);
			const bool hangs = std::isnan(f) && deck_at(p.x, p.y, q.p.z);
			if (hangs) f = q.p.z - 0.7;
			if (std::isnan(f)) continue;
			const V3 far = q.p + q.n * (sd * 4.5);
			const double cost = o + (rails.hits(far.x, far.y) ? 3 : 0);
			if (cost < worst) { worst = cost; side = sd; off = o; foot = f; deck = hangs; }
			break;
		}
		auto cantilever = [&](V3 p, bool deck = false) {
			if (deck) { const V3 in = V3{ q.p.x - p.x, q.p.y - p.y, 0 }.unit(); for (const double z : { -0.6, -0.25 }) B.tube({ p.x, p.y, q.p.z + z }, V3{ p.x, p.y, q.p.z + z } + in * (off - 1.4), 0.09, 0.09, 4, STEEL); }
			const double top = c.z + (tram ? 0.95 : T.cable + 0.45);
			B.mast(p.x, p.y, p.z, top, rail);
			const V3 in = (V3{ c.x, c.y, 0 } - V3{ p.x, p.y, 0 }).unit(), col = rail ? STEEL : GREEN;
			if (tram) {
				const V3 tip{ c.x + in.x * 0.25, c.y + in.y * 0.25, c.z + 0.42 };
				B.tube({ p.x, p.y, c.z + 0.42 }, tip, 0.035, 0.03, 5, col); B.wire({ p.x, p.y, top - 0.05 }, c + V3{ -in.x * 0.4, -in.y * 0.4, 0.42 }, 0.012); B.insulator(c + V3{ 0, 0, 0.4 }, { 0, 0, -1 });
			} else {
				const V3 tip = m + V3{ 0, 0, 0.04 }, low{ p.x, p.y, c.z + 0.3 }, high{ p.x, p.y, m.z + 0.1 };
				B.insulator(low, tip - low); B.insulator(high, tip - high);
				B.tube(low, tip, 0.035, 0.035, 5, col); B.tube(high, tip, 0.028, 0.028, 5, col);
				const V3 mid = low + (tip - low) * 0.3;
				B.tube(mid, { c.x, c.y, c.z + 0.12 }, 0.02, 0.015, 4, col); B.wire({ c.x, c.y, c.z + 0.12 }, c, 0.015);
			}
			O.arms++;
		};
		if (side != 0) { const V3 p = q.p + q.n * (side * off); cantilever({ p.x, p.y, foot }, deck); if (deck) O.masts.back() = 0; return; }
		const Anchor l = anchor(q, 1, T.side, T.wire), r = anchor(q, -1, T.side, T.wire);
		if (l.ok && r.ok) {
			V3 e[2];
			int k = 0;
			for (const Anchor &A : { l, r }) {
				V3 &p = e[k++];
				p = { A.p.x, A.p.y, c.z + 1.0 };
				if (A.wall) { const V3 in = (V3{ c.x, c.y, 0 } - V3{ p.x, p.y, 0 }).unit(); B.tube(p, p + in * 0.6, 0.11, 0.05, 6, CLAY); p = p + in * 0.5; O.walls++; }
				else B.mast(p.x, p.y, A.p.z, c.z + 1.15, false);
			}
			const V3 over = c + V3{ 0, 0, tram ? 0.45 : T.cable };
			for (const V3 &p : e) { B.wire(p, over, 0.014); B.insulator(p + (over - p).unit() * 0.7, over - p); }
			if (!tram) for (const V3 &p : e) B.wire({ p.x, p.y, p.z - 0.6 }, c + V3{ 0, 0, 0.05 }, 0.01);
			B.wire(over, c, 0.018);
			spans.push_back({ e[0], e[1] }); O.spans++;
			return;
		}
		for (const Anchor &A : { l, r }) if (A.ok && !A.wall && std::hypot(A.p.x - c.x, A.p.y - c.y) < 8) { cantilever(A.p); return; }
		// Between the walls of a ramp there is no room: from the street above them.
		if (cut == 0) for (const double sd : { 1.0, -1.0 }) if (const V3 p = q.p + q.n * (sd * 5); !std::isnan(g.ground(p.x, p.y))) cut = std::max(cut, g.ground(p.x, p.y) - q.p.z);
		if (cut > 1 && cut < 9) {
			for (const double sd : { 1.0, -1.0 }) for (double o = 2.5; o < 5; o += 0.3) {
				const V3 p = q.p + q.n * (sd * o);
				const double f = foot_at(p.x, p.y, q.p.z);
				if (std::isnan(f) || f < q.p.z + cut - 1.5) continue;
				cut = 0; cantilever({ p.x, p.y, f }); return;
			}
		}
		cut = 0;
		O.bare++;
	};

	for (const Track &T : tracks) {
		const double L = T.cum.back();
		// Straight between its supports, the wire must not leave the track: closer ones in curves.
		std::vector<double> stops{ 0 };
		auto split = [&](auto &&self, double a, double b, int deep) -> void {
			const V3 p = at(T, a).p, q = at(T, b).p, v = q - p;
			const double l2 = std::max(1e-6, v.x * v.x + v.y * v.y);
			double off = 0;
			for (double s = a + 2; s < b; s += 2) { const V3 m = at(T, s).p; const double u = std::clamp(((m.x - p.x) * v.x + (m.y - p.y) * v.y) / l2, 0.0, 1.0); off = std::max({ off, std::hypot(p.x + v.x * u - m.x, p.y + v.y * u - m.y), std::fabs(p.z + v.z * u - m.z) * 1.6 }); }
			if (off > 0.32 && b - a > 9 && deep < 5) { self(self, a, (a + b) / 2, deep + 1); self(self, (a + b) / 2, b, deep + 1); }
			else stops.push_back(b);
		};
		const int parts = std::max(1, int(std::ceil(L / T.most)));
		for (int i = 0; i < parts; i++) split(split, L * i / parts, L * (i + 1) / parts, 0);
		std::vector<V3> c;
		for (size_t i = 0; i < stops.size(); i++) {
			const At q = at(T, stops[i]);
			// A little to the left and right in turn: it would saw a groove into the pantograph.
			const double zig = i == 0 || i + 1 == stops.size() ? 0 : (i % 2 ? 0.17 : -0.17);
			c.push_back(q.p + q.n * zig + V3{ 0, 0, T.wire });
			const bool inside = covered(q.p, T);
			if (!inside && (L > 9 || i == 0)) hold(T, q, c.back(), c.back() + V3{ 0, 0, T.cable }, i == 0 || i + 1 == stops.size());
		}
		for (size_t i = 0; i + 1 < c.size(); i++) {
			const double l = (c[i + 1] - c[i]).len();
			// The carrying cable hangs through, droppers hold the contact wire.
			const double sag = std::max(0.0, T.cable - 0.3) * std::min(1.0, l * l / (T.most * T.most));
			auto cable = [&](double t) { return c[i] + (c[i + 1] - c[i]) * t + V3{ 0, 0, T.cable - sag * 4 * t * (1 - t) }; };
			const int n = std::max(1, int(l / 5));
			const auto wire = [&](double t) { return c[i] + (c[i + 1] - c[i]) * t; };
			for (int k = 0; k < n; k++) {
				const double t = double(k) / n, u = double(k + 1) / n;
				if (covered(at(T, stops[i] + (stops[i + 1] - stops[i]) * (t + u) / 2).p, T)) continue;
				O.metres += l / n;
				B.wire(wire(t), wire(u), 0.011);
				if (T.cable == 0) continue;
				B.wire(cable(t), cable(u), 0.011);
				if (k) B.wire(cable(t), wire(t), 0.005);
			}
		}
	}
	return O;
}

} // namespace osmcore
