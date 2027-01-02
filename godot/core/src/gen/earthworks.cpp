// Slopes beside raised ways, and room for trains below roofs. Not in the web edition, where ramps
// stand between vertical walls (option earthworks).
//
// The slopes are one height field, on flat maps only (elsewhere the ground already follows the
// ways): it falls from the edge of every raised way, and rises, steeper, from whatever has to stay
// free: other ways, houses, squares, water, pitches, car parks. The lower of the two counts. So a
// slope gets narrower where room is short, and what is left of the wall shows above it.
#include "gen.h"

namespace osmcore::gen {
namespace {
constexpr double FALL = 0.5, RISE = 0.95, STEP = 1.0, VERGE = 1.4, UNDER = 0.1, LOWEST = -0.6;

double track_w(const Cyc &q) { return q.on && !q.lane ? q.width : 0; }
double half_width(const Profile &p, int kind) {
	if (kind == 0) return jmax(p.hwL + (p.left.has ? p.left.width + track_w(p.cycL) : 0), p.hwR + (p.right.has ? p.right.width + track_w(p.cycR) : 0));
	return p.width / 2 + (kind == 2 ? 0.3 : 0);
}
} // namespace

double Mounds::sample(double x, double y) const {
	const double fx = (x + half) / STEP, fy = (y + half) / STEP;
	const int i = int(std::floor(fx)), j = int(std::floor(fy));
	if (i < 0 || j < 0 || i >= N - 1 || j >= N - 1) return -INF;
	const double u = fx - i, v = fy - j, a = H[size_t(j) * N + i], b = H[size_t(j) * N + i + 1], c = H[size_t(j + 1) * N + i], d = H[size_t(j + 1) * N + i + 1];
	if (jmin(jmin(a, b), jmin(c, d)) < -100) return -INF;
	return v <= u ? a + u * (b - a) + v * (d - b) : a + u * (d - c) + v * (c - a);
}

std::shared_ptr<Mounds> add_mounds(Gen &g) {
	const Net &net = g.net;
	if (net.terrain) return nullptr;
	const std::deque<Edge> *lists[] = { &net.road.edges, &net.path.edges, &net.rail.edges };
	auto M = std::make_shared<Mounds>();
	M->half = net.half;
	const int N = M->N = int(std::ceil(2 * net.half / STEP)) + 1;
	std::vector<float> &H = M->H;
	const float none = -1000;
	H.assign(size_t(N) * N, none);
	std::vector<uint8_t> below(H.size());                      // well inside a way: its surface hides the ground
	auto X = [&](int i) { return -net.half + i * STEP; };
	auto rows = [&](double x0, double y0, double x1, double y1, double R, auto fn) {
		const int i0 = std::max(0, int(std::ceil((x0 - R + net.half) / STEP))), i1 = std::min(N - 1, int(std::floor((x1 + R + net.half) / STEP)));
		const int j0 = std::max(0, int(std::ceil((y0 - R + net.half) / STEP))), j1 = std::min(N - 1, int(std::floor((y1 + R + net.half) / STEP)));
		for (int j = j0; j <= j1; j++) for (int i = i0; i <= i1; i++) fn(size_t(j) * N + i, X(i), X(j));
	};
	// d: to the strip of half width C along a segment; in: how far inside its long edge; h: the way's height there.
	struct Strip { Pt a, b; double C, l, tx, ty;
		void at(double x, double y, double &d, double &in, double &h) const {
			const double dx = x - a.x, dy = y - a.y, s = dx * tx + dy * ty, lat = std::fabs(dy * tx - dx * ty), over = jmax(0, jmax(-s, s - l));
			in = over > 0 ? 0 : C - lat; d = jhypot(over, jmax(0, lat - C)); h = a.h + (b.h - a.h) * jmax(0, jmin(1, s / l));
		}
	};
	auto each = [&](auto fn) {
		for (int k = 0; k < 3; k++) for (const Edge &e : *lists[k]) {
			if (e.prof.tunnel) continue;
			const double C = half_width(e.prof, k);
			for (size_t i = 0; i + 1 < e.pts.size(); i++) {
				Strip s{ e.pts[i], e.pts[i + 1], C, 0, 0, 0 };
				s.l = jhypot(s.b.x - s.a.x, s.b.y - s.a.y);
				if (s.l < 1e-6) continue;
				s.tx = (s.b.x - s.a.x) / s.l; s.ty = (s.b.y - s.a.y) / s.l;
				fn(s, is_deck(s.a) && is_deck(s.b));
			}
		}
	};
	double most = 0;
	each([&](const Strip &s, bool deck) {
		const double top = jmax(s.a.h, s.b.h);
		if (deck || jmax(s.a.lift, s.b.lift) < 0.1) return;
		most = jmax(most, top);
		rows(jmin(s.a.x, s.b.x), jmin(s.a.y, s.b.y), jmax(s.a.x, s.b.x), jmax(s.a.y, s.b.y), s.C + (top - LOWEST) / FALL, [&](size_t k, double x, double y) {
			double d, in, h;
			s.at(x, y, d, in, h);
			const double v = h - UNDER - FALL * d;
			if (v > LOWEST && v > H[k]) H[k] = float(v);
			if (in > STEP) below[k] = 1;
		});
	});
	if (most <= 0) return nullptr;
	const double reach = (most - LOWEST) / RISE + VERGE;
	each([&](const Strip &s, bool deck) {
		if (jmin(s.a.h, s.b.h) > most) return;
		rows(jmin(s.a.x, s.b.x), jmin(s.a.y, s.b.y), jmax(s.a.x, s.b.x), jmax(s.a.y, s.b.y), s.C + (deck ? 1 : reach), [&](size_t k, double x, double y) {
			if (H[k] <= none) return;
			double d, in, h;
			s.at(x, y, d, in, h);
			if (deck) { if (d <= 0.8) H[k] = float(jmin(H[k], h - 1.4)); }
			else H[k] = float(jmin(H[k], h - UNDER + RISE * jmax(0, d - VERGE)));
		});
	});
	// Polygons that stay free, up to `pad` around them.
	// (VERGE: level ground beside them, more than a cell wide, or the field would cut across their edges.)
	auto keep = [&](const Pts &outer, double pad) {
		if (outer.size() < 3) return;
		const Bounds b = bounds(outer);
		bool any = false;
		rows(b.x0, b.y0, b.x1, b.y1, reach, [&](size_t k, double, double) { any |= H[k] > none; });
		if (!any) return;
		for (size_t i = 0; i < outer.size(); i++) {
			const Pt &p = outer[i], &q = outer[(i + 1) % outer.size()];
			rows(jmin(p.x, q.x), jmin(p.y, q.y), jmax(p.x, q.x), jmax(p.y, q.y), reach + pad, [&](size_t k, double x, double y) {
				if (H[k] <= none) return;
				const Near c = closest_on_segment(x, y, p, q);
				H[k] = float(jmin(H[k], -UNDER + RISE * jmax(0, jhypot(c.x - x, c.y - y) - pad - VERGE)));
			});
		}
		for (int j = std::max(0, int(std::ceil((b.y0 + net.half) / STEP))); j <= std::min(N - 1, int(std::floor((b.y1 + net.half) / STEP))); j++) {
			const std::vector<double> xs = scan_row(outer, {}, X(j));
			for (size_t m = 0; m + 1 < xs.size(); m += 2) for (int i = std::max(0, int(std::ceil((xs[m] + net.half) / STEP))); i <= std::min(N - 1, int(std::floor((xs[m + 1] + net.half) / STEP))); i++)
				if (float &v = H[size_t(j) * N + i]; v > none) v = float(jmin(v, -UNDER));
		}
	};
	for (const Footprint &f : net.footprints) keep(f.outer, 0.8);
	for (const Area &a : net.areas) keep(a.pts, 0.3);
	for (const Cover &c : g.covers) if (Str(c.cls).in({ "water", "sea", "pitch", "playground", "parking" })) keep(c.outer, 0.3);
	for (const Cover &c : g.fountains) keep(c.outer, 0.6);
	// What is drawn lies on top, up to a cell around it: junctions are wider than the ways that meet there.
	for (const MeshBuf &mesh : g.ms.all) {
		const MeshBuf *m = &mesh;
		if (!Str(m->group).in({ "road", "junction", "parking", "sidewalk", "cycleway", "path", "pedestrian_area", "island" })) continue;
		for (size_t t = 0; t + 2 < m->idx.size(); t += 3) {
			Pt p[3];
			for (int i = 0; i < 3; i++) { const double *q = &m->pos[m->idx[t + i] * 3]; p[i] = pt(q[0], -q[2], q[1]); }
			const double den = (p[1].x - p[0].x) * (p[2].y - p[0].y) - (p[2].x - p[0].x) * (p[1].y - p[0].y);
			if (std::fabs(den) < 1e-6) continue;           // a wall
			rows(std::min({ p[0].x, p[1].x, p[2].x }), std::min({ p[0].y, p[1].y, p[2].y }), std::max({ p[0].x, p[1].x, p[2].x }), std::max({ p[0].y, p[1].y, p[2].y }), STEP, [&](size_t k, double x, double y) {
				if (H[k] <= none) return;
				const double u = ((x - p[0].x) * (p[2].y - p[0].y) - (p[2].x - p[0].x) * (y - p[0].y)) / den, v = ((p[1].x - p[0].x) * (y - p[0].y) - (x - p[0].x) * (p[1].y - p[0].y)) / den;
				double h = p[0].h + u * (p[1].h - p[0].h) + v * (p[2].h - p[0].h);
				if (u < 0 || v < 0 || u + v > 1) {
					double best = STEP;
					h = INF;
					for (int i = 0; i < 3; i++) {
						const Pt &a = p[i], &b = p[(i + 1) % 3];
						const Near c = closest_on_segment(x, y, a, b);
						if (const double d = jhypot(c.x - x, c.y - y); d < best) { best = d; h = a.h + (b.h - a.h) * c.t; }
					}
				}
				H[k] = float(jmin(H[k], h - UNDER));
			});
		}
	}

	int f = -1;
	MeshBuf *buf = nullptr;
	std::vector<int> number(H.size(), -1);
	auto vertex = [&](int i, int j) { int &n = number[size_t(j) * N + i]; if (n < 0) n = buf->v(X(i), X(j), jmax(H[size_t(j) * N + i], LOWEST), X(i), X(j)); return n; };
	for (int j = 0; j + 1 < N; j++) for (int i = 0; i + 1 < N; i++) {
		const size_t c[] = { size_t(j) * N + i, size_t(j) * N + i + 1, size_t(j + 1) * N + i, size_t(j + 1) * N + i + 1 };
		bool up = false, hidden = true;
		for (const size_t k : c) { up |= H[k] > 0; hidden &= below[k] > 0; }
		if (!up || hidden) continue;
		if (!buf) { f = g.feat("landcover", "grass"); buf = &g.ms.get("landcover", "grass"); }
		const int a = vertex(i, j), b = vertex(i + 1, j), d = vertex(i, j + 1), e = vertex(i + 1, j + 1);
		buf->t_up(a, b, e, f); buf->t_up(a, e, d, f);
	}
	for (float &v : H) if (v > none) v = float(jmax(v, LOWEST));
	return M;
}

double track_clearance(const Net &net, const Pts &outer) {
	const Bounds b = bounds(outer);
	double need = -INF;
	for (const Edge &e : net.rail.edges) if (!e.prof.tunnel) for (size_t i = 0; i + 1 < e.pts.size(); i++) {
		const Pt &p = e.pts[i], &q = e.pts[i + 1];
		if (jmax(p.x, q.x) < b.x0 || jmin(p.x, q.x) > b.x1 || jmax(p.y, q.y) < b.y0 || jmin(p.y, q.y) > b.y1) continue;
		const int n = std::max(1, int(std::ceil(dist(p, q) / 2)));
		// The wire with its cable, as view/overhead.cpp hangs them, or the train alone.
		const Str c(e.prof.cls);
		const double room = c == "rail" ? 7.1 : c.in({ "tram", "light_rail" }) ? 6.2 : c == "narrow_gauge" ? 6 : 4.4;
		for (int k = 0; k <= n; k++) {
			const double x = p.x + (q.x - p.x) * k / n, y = p.y + (q.y - p.y) * k / n;
			if (point_in_ring(x, y, outer)) need = jmax(need, p.h + (q.h - p.h) * k / n + (e.prof.embedded == 1 ? 0 : RAIL_TOP) + room);
		}
	}
	return need;
}

void canopy_edge(Gen &g, const Pts &outer, double top, int f) {
	Pts ring = outer;
	ring.push_back(outer[0]);
	const auto at = [&](double h) { return std::vector<double>(ring.size(), h); };
	g.ms.get("building", "canopy").wall(ring, at(top + 0.1), at(top - 0.35), -1, f);
}
void canopy_posts(Gen &g, const Pts &outer, double under, const HeightFn &ground_at, int f) {
	MeshBuf &buf = g.ms.get("building", "parapet");
	auto free = [&](double x, double y) {
		const std::deque<Edge> *lists[] = { &g.net.road.edges, &g.net.path.edges, &g.net.rail.edges };
		for (int k = 0; k < 3; k++) for (const Edge &e : *lists[k]) if (!e.prof.tunnel) for (size_t i = 0; i + 1 < e.pts.size(); i++) {
			const Near c = closest_on_segment(x, y, e.pts[i], e.pts[i + 1]);
			if (jhypot(c.x - x, c.y - y) < half_width(e.prof, k) + 0.4) return false;
		}
		return true;
	};
	for (size_t i = 0; i < outer.size(); i++) {
		const Pt &a = outer[i], &b = outer[(i + 1) % outer.size()];
		const double l = dist(a, b);
		if (l < 3) continue;
		const V2 u = norm(b.x - a.x, b.y - a.y);
		const int n = std::max(1, int(std::floor(l / 9)));
		for (int k = 0; k < n; k++) {                          // 0.6 m in from the edge (the ring runs counter-clockwise)
			const double s = l * (k + 0.5) / n, x = a.x + u.x * s - u.y * 0.6, y = a.y + u.y * s + u.x * 0.6;
			if (point_in_ring(x, y, outer) && free(x, y)) buf.box(corners(x, y, u, 0.3, 0.3), ground_at(x, y) - 0.2, under, f);
		}
	}
}

} // namespace osmcore::gen
