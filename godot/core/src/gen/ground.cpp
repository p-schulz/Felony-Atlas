// Ground, bridges and railway tracks (ground.js, bridges.js, rail.js).
#include "gen.h"

namespace osmcore::gen {

// ---------- ground ----------
double Ground::sample(double x, double y) const {
	if (flat) return h;
	const double fx = (x + half) / step, fy = (y + half) / step;
	const int i = int(jmin(n - 1, jmax(0, std::floor(fx)))), j = int(jmin(n - 1, jmax(0, std::floor(fy))));
	const double u = jmin(1, jmax(0, fx - i)), v = jmin(1, jmax(0, fy - j));
	const double a = H[j * N + i], b = H[j * N + i + 1], c = H[(j + 1) * N + i], d = H[(j + 1) * N + i + 1];
	return v <= u ? a + u * (b - a) + v * (d - b) : a + u * (d - c) + v * (c - a);
}

std::vector<double> scan_row(const Pts &outer, const Rings &holes, double y) {
	std::vector<double> xs;
	auto ring = [&](const Pts &r) {
		for (size_t k = 0; k < r.size(); k++) {
			const Pt &a = r[k], &b = r[(k + 1) % r.size()];
			if ((a.y > y) != (b.y > y)) xs.push_back(a.x + ((y - a.y) * (b.x - a.x)) / (b.y - a.y));
		}
	};
	ring(outer);
	for (const Pts &h : holes) ring(h);
	std::sort(xs.begin(), xs.end());
	return xs;
}

// The ground grid follows the ways: just below them inside their corridors, back to the
// elevation model over `falloff` metres outside.
Ground add_ground(Gen &g, int f, const std::vector<Tri> &areas) {
	const Net &net = g.net;
	const Options &o = g.o;
	const double half = net.half;
	const HeightGrid *T = net.terrain;
	Ground G;
	G.half = half;
	if (!T) {
		// Flat ground on a 25 m grid: huge triangles lose depth precision near the camera.
		const int n = std::max(1, int(std::ceil((2 * half) / 25))), N = n + 1;
		const double step = (2 * half) / n, h = -0.02;
		if (f >= 0) {
			MeshBuf &buf = g.ms.get("ground");
			for (int j = 0; j <= n; j++) for (int i = 0; i <= n; i++) { const double x = -half + i * step, y = -half + j * step; buf.v(x, y, h, x, y); }
			for (int j = 0; j < n; j++) for (int i = 0; i < n; i++) { const int a = j * N + i, b = a + 1, c = a + N, d = c + 1; buf.t_up(a, b, d, f); buf.t_up(a, d, c, f); }
		}
		G.h = h; G.n = n; G.N = N; G.step = step; G.H.assign(size_t(N) * N, float(h));
		return G;
	}
	const int n = int(std::ceil((2 * half) / jmax(2, (2 * half) / o.ground_cells))), N = n + 1;
	const double step = (2 * half) / n;
	const size_t total = size_t(N) * N;
	auto X = [&](int i) { return -half + i * step; };
	std::vector<float> dem(total);
	for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) dem[j * N + i] = float(T->sample(X(i), X(j)));
	const double falloff = o.ground_falloff, margin = 1.5 * step + 0.3;
	// Per family of ways: distance to the nearest corridor, its height, and the lowest surface
	// of all corridors over a vertex.
	struct Field { std::vector<float> d, h, low; explicit Field(size_t n) : d(n, INFINITY), h(n, 0.f), low(n, INFINITY) {} } ways(total), rails(total);
	std::vector<float> ceil(total, INFINITY);   // bridge decks: the ground stays below them
	auto box = [&](const Pt &a, const Pt &b, double R, int grow, int &i0, int &i1, int &j0, int &j1) {
		i0 = std::max(0, int(std::floor((jmin(a.x, b.x) - R + half) / step)) - grow); i1 = std::min(n, int(std::ceil((jmax(a.x, b.x) + R + half) / step)) + grow);
		j0 = std::max(0, int(std::floor((jmin(a.y, b.y) - R + half) / step)) - grow); j1 = std::min(n, int(std::ceil((jmax(a.y, b.y) + R + half) / step)) + grow);
	};
	auto each = [&](std::deque<Edge> &edges, Field &F, auto width, bool skip_embedded) {
		for (const Edge &e : edges) {
			if ((skip_embedded && e.prof.embedded == 1) || e.prof.tunnel) continue;
			const double C = width(e.prof);
			for (size_t k = 0; k + 1 < e.pts.size(); k++) {
				const Pt &a = e.pts[k], &b = e.pts[k + 1];
				const bool deck = is_deck(a) && is_deck(b);
				const double dx = b.x - a.x, dy = b.y - a.y, l2 = dx * dx + dy * dy;
				int i0, i1, j0, j1;
				if (deck) box(a, b, C, 1, i0, i1, j0, j1); else box(a, b, C + margin + falloff, 0, i0, i1, j0, j1);
				for (int j = j0; j <= j1; j++) for (int i = i0; i <= i1; i++) {
					const double px = X(i), py = X(j), t = l2 > 0 ? jmax(0, jmin(1, ((px - a.x) * dx + (py - a.y) * dy) / l2)) : 0;
					const double r = jhypot(px - a.x - dx * t, py - a.y - dy * t), h = a.h + a.sink + (b.h + b.sink - a.h - a.sink) * t;      // ramps down are cut out later
					const size_t q = size_t(j) * N + i;
					if (deck) { if (r <= C + step) ceil[q] = float(jmin(ceil[q], h - 1.2)); continue; }
					const double d = r - C;
					if (d < F.d[q]) { F.d[q] = float(d); F.h[q] = float(h); }
					if (d <= margin && h < F.low[q]) F.low[q] = float(h);
				}
			}
		}
	};
	each(g.net.road.edges, ways, [](const Profile &p) { return jmax(p.hwL + (p.left.has ? p.left.width : 0), p.hwR + (p.right.has ? p.right.width : 0)) + 0.3; }, false);
	each(g.net.path.edges, ways, [](const Profile &p) { return p.width / 2 + 0.2; }, false);
	each(g.net.rail.edges, rails, [](const Profile &p) { return p.width / 2 + 0.3; }, true);
	std::vector<float> H(total);
	for (size_t k = 0; k < total; k++) {
		double h;
		if (ways.d[k] <= margin) h = ways.low[k] - GROUND_DROP;
		else if (rails.d[k] <= margin) h = rails.low[k] - GROUND_DROP;
		else {
			const Field &F = rails.d[k] < ways.d[k] ? rails : ways;
			const double d = F.d[k];
			if (d < margin + falloff) { const double u = (d - margin) / falloff, w = u * u * (3 - 2 * u); h = (F.h[k] - GROUND_DROP) * (1 - w) + dem[k] * w; }
			else h = dem[k];
		}
		H[k] = float(jmin(h, ceil[k]));
	}
	// Squares: the ground follows their triangles, just below them.
	for (const Tri &t : areas) {
		const Pt &A = t.a, &B = t.b, &C = t.c;
		const double den = (B.y - C.y) * (A.x - C.x) + (C.x - B.x) * (A.y - C.y);
		if (std::fabs(den) < 1e-9) continue;
		const int i0 = std::max(0, int(std::floor((std::min({ A.x, B.x, C.x }) + half) / step)) - 1), i1 = std::min(n, int(std::ceil((std::max({ A.x, B.x, C.x }) + half) / step)) + 1);
		const int j0 = std::max(0, int(std::floor((std::min({ A.y, B.y, C.y }) + half) / step)) - 1), j1 = std::min(n, int(std::ceil((std::max({ A.y, B.y, C.y }) + half) / step)) + 1);
		const double tol = (1.5 * step) / std::sqrt(std::fabs(den));
		for (int j = j0; j <= j1; j++) for (int i = i0; i <= i1; i++) {
			const double px = X(i), py = X(j), l1 = ((B.y - C.y) * (px - C.x) + (C.x - B.x) * (py - C.y)) / den, l2 = ((C.y - A.y) * (px - C.x) + (A.x - C.x) * (py - C.y)) / den, l3 = 1 - l1 - l2;
			if (l1 < -tol || l2 < -tol || l3 < -tol) continue;
			float &q = H[size_t(j) * N + i];
			q = float(jmin(q, A.h * l1 + B.h * l2 + C.h * l3 - GROUND_DROP));
		}
	}
	// The sea bed lies at least 0.8 m below sea level away from ways.
	if (o.landcover) for (const Cover &c : g.covers) {
		if (!c.sea) continue;
		const double sea = -T->origin - 0.8;
		const Bounds b = bounds(c.outer);
		for (int j = std::max(0, int(std::ceil((b.y0 + half) / step))); j <= std::min(n, int(std::floor((b.y1 + half) / step))); j++) {
			const std::vector<double> xs = scan_row(c.outer, c.holes, X(j));
			for (size_t m = 0; m + 1 < xs.size(); m += 2) for (int i = std::max(0, int(std::ceil((xs[m] + half) / step))); i <= std::min(n, int(std::floor((xs[m + 1] + half) / step))); i++) {
				const size_t k = size_t(j) * N + i;
				if (ways.d[k] > margin && rails.d[k] > margin) H[k] = float(jmin(H[k], sea));
			}
		}
	}
	if (f >= 0) {
		MeshBuf &buf = g.ms.get("ground");
		const int base = buf.count();
		for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) buf.v(X(i), X(j), H[j * N + i], X(i), X(j));
		for (int j = 0; j < n; j++) for (int i = 0; i < n; i++) { const int a = base + j * N + i, b = a + 1, c = a + N, d = c + 1; buf.t_up(a, b, d, f); buf.t_up(a, d, c, f); }
	}
	G.flat = false; G.n = n; G.N = N; G.step = step; G.H = std::move(H);
	return G;
}

// ---------- bridges ----------
// Ways a pier must not stand on, with their half widths.
PierGrid &pier_obstacles(Gen &g, std::unique_ptr<PierGrid> &grid) {
	if (grid) return *grid;
	grid = std::make_unique<PierGrid>(30);
	auto add = [&](const std::deque<Edge> &edges, auto width) {
		for (const Edge &e : edges) if (!e.prof.tunnel) for (size_t k = 0; k + 1 < e.pts.size(); k++) if (!(is_deck(e.pts[k]) && is_deck(e.pts[k + 1]))) grid->insert(e.pts[k], e.pts[k + 1], width(e.prof));
	};
	add(g.net.road.edges, [](const Profile &p) { return jmax(p.hwL + (p.left.has ? p.left.width : 0), p.hwR + (p.right.has ? p.right.width : 0)); });
	add(g.net.path.edges, [](const Profile &p) { return p.width / 2; });
	add(g.net.rail.edges, [](const Profile &p) { return p.width / 2; });
	return *grid;
}
// Underside, parapets and piers along the bridge spans of an edge. ext: lateral extent per
// vertex, top: surface height at the deck edges.
void bridge_structure(MeshSet &ms, const Pts &P, const Frames &fr, const std::vector<Extent2> &ext, const std::vector<Extent2> &top, const BridgeKind &c, int f, const HeightFn &ground, PierGrid &obstacles, const std::vector<uint8_t> *open_l, const std::vector<uint8_t> *open_r) {
	MeshBuf &deck = ms.get("bridge");
	const int n = int(P.size());
	for (int i0 = 0; i0 < n; i0++) {
		if (!is_deck(P[i0])) continue;
		int i1 = i0;
		while (i1 + 1 < n && is_deck(P[i1 + 1])) i1++;
		const int first = i0;
		i0 = i1;
		if (i1 == first) continue;
		const Pts Pi(P.begin() + first, P.begin() + i1 + 1);
		const Frames Fi(fr.begin() + first, fr.begin() + i1 + 1);
		const int m = int(Pi.size()), last = m - 1;
		std::vector<double> ol(m), orr(m);
		for (int k = 0; k < m; k++) { ol[k] = ext[first + k].l; orr[k] = -ext[first + k].r; }
		const Pts L = offset_pts(Pi, Fi, ol), R = offset_pts(Pi, Fi, orr);
		auto uv = [](const Pts &a) { return [&a](int i) { return Span(a[i].x, a[i].y); }; };
		auto down = [&](const Pts &a) { Pts q; for (const Pt &p : a) q.push_back(pt(p.x, p.y, p.h - c.depth)); return q; };
		deck.strip(down(L), down(R), f, uv(L), uv(R), true);
		for (int s : { 1, -1 }) {
			const Pts &edge = s > 0 ? L : R;
			std::vector<double> tops(m), ph(m), in(m);
			for (int k = 0; k < m; k++) {
				tops[k] = s > 0 ? top[first + k].l : top[first + k].r; ph[k] = tops[k] + c.parapet;
				in[k] = s * (s > 0 ? ext[first + k].l : ext[first + k].r) - s * c.parapet_w;
			}
			const Pts inner = offset_pts(Pi, Fi, in);
			// Where the deck of another way goes on there is none.
			const std::vector<uint8_t> *open = s > 0 ? open_l : open_r;
			for (int a = 0, b; a < last; a = b) {
				b = a + 1;
				if (open && (*open)[first + a]) continue;
				while (b < last && !(open && (*open)[first + b])) b++;
				auto part = [&](const auto &v) { return std::decay_t<decltype(v)>(v.begin() + a, v.begin() + b + 1); };
				const Pts in_ = part(inner), out_ = part(edge);
				const std::vector<double> hi = part(ph), lo = part(tops);
				auto at = [&](const Pts &q) { Pts r; for (size_t k = 0; k < q.size(); k++) r.push_back(pt(q[k].x, q[k].y, hi[k])); return r; };
				deck.wall(in_, hi, lo, -s, f);
				deck.wall(out_, hi, lo, s, f);
				if (s > 0) deck.strip(at(out_), at(in_), f, uv(out_), uv(in_));
				else deck.strip(at(in_), at(out_), f, uv(in_), uv(out_));
				for (int k : { a, b }) {
					const double sg = k == b ? 1 : -1;
					deck.face({ pt(edge[k].x, edge[k].y, tops[k]), pt(inner[k].x, inner[k].y, tops[k]), pt(inner[k].x, inner[k].y, ph[k]), pt(edge[k].x, edge[k].y, ph[k]) }, pt(sg * Fi[k].tx, sg * Fi[k].ty, 0), f);
				}
			}
		}
		// Piers at regular spacing, moved off any way that passes below.
		const Cum cum = cumulative(Pi);
		const double len = cum.back();
		const int np = int(jmax(1, mround(len / c.span)));
		for (int k = 1; k < np; k++) for (double shift : { 0., 2., -2., 4., -4., 6., -6., 9., -9. }) {
			const double s = (k * len) / np + shift;
			if (s < 4 || s > len - 4) continue;
			const PtS q = point_at(Pi, cum, s);
			const Pt &a = Pi[q.seg], &b = Pi[q.seg + 1];
			const V2 t = norm(b.x - a.x, b.y - a.y), nn{ -t.y, t.x };
			const Extent2 &el = ext[first + q.seg];
			const double wl = el.l * 0.6, wr = el.r * 0.6, th = &c == &BRIDGE_PATH || c.span == 20 ? 0.4 : 0.6, top_h = q.h - c.depth, gh = ground(q.x, q.y);
			if (top_h - gh < 1.5) break;
			bool clear = true;
			for (auto *it : obstacles.query(q, 20)) {
				const Near cc = closest_on_segment(q, it->a, it->b);
				const double h = it->a.h + (it->b.h - it->a.h) * cc.t;
				if (!(h > top_h - 1 || jhypot(cc.x - q.x, cc.y - q.y) > it->data + std::max({ wl, wr, th }) + 0.5)) { clear = false; break; }
			}
			if (!clear) continue;
			auto corner = [&](double u, double v) { return pt(q.x + t.x * u + nn.x * v, q.y + t.y * u + nn.y * v); };
			deck.box({ corner(-th, -wr), corner(th, -wr), corner(th, wl), corner(-th, wl) }, gh - 0.5, top_h, f);
			break;
		}
	}
}

// ---------- railway tracks ----------
namespace {
constexpr double BALLAST_H = 0.35, SLEEPER_TOP = 0.45, RAIL_W = 0.072, SLEEPER_STEP = 0.6, TRACK_SPACING = 4.0, RAIL_SINK = 20;
Pts resample(const Pts &P, double step) {
	Pts out{ P[0] };
	for (size_t i = 0; i + 1 < P.size(); i++) {
		const Pt &a = P[i], &b = P[i + 1];
		const int n = int(std::ceil(jhypot(b.x - a.x, b.y - a.y) / step));
		for (int k = 1; k < n; k++) out.push_back(interp(a, b, double(k) / n));
		out.push_back(b);
	}
	return out;
}
} // namespace

void emit_rails(Gen &g, const HeightFn &surface, const HeightFn &ground_at, const std::function<PierGrid &()> &obstacles) {
	MeshSet &ms = g.ms;
	Net &net = g.net;
	for (Edge &e : net.rail.edges) {
		const bool under = e.prof.tunnel;
		const char *group = under ? "tunnel_rail" : "rail";
		MeshBuf &ballast = ms.get(group, "ballast"), &sleeper = ms.get(group, "sleeper"), &steel = ms.get(group, "rail_steel");
		bool low = under;
		for (const Pt &q : e.pts) low = low || q.sink > 0.01;
		const Profile &p = e.prof;
		const int f = g.feat("rail", p.cls, e.way_ids[0], &e.way->tags);
		const double L = e.L;
		if (L < 0.5) continue;
		const RoadInfo *xA = net.road_info.find(e.a), *xB = net.road_info.find(e.b);      // level crossings
		const double zA = xA ? xA->hw + 0.5 : 0, zB = xB ? xB->hw + 0.5 : 0;
		auto sink = [&](double s) {
			return jmax(xA ? RAIL_TOP * jmin(1, jmax(0, 1 - (s - zA) / RAIL_SINK)) : 0, xB ? RAIL_TOP * jmin(1, jmax(0, 1 - (L - s - zB) / RAIL_SINK)) : 0);
		};
		std::vector<double> offsets;
		for (int k = 0; k < p.tracks; k++) offsets.push_back((k - (p.tracks - 1) / 2.0) * TRACK_SPACING);
		const double zfix = (e.index % 7) * 0.002;      // overlapping beds at switches
		{
			const Pts R = resample(e.pts, 3);
			const Cum cR = cumulative(R);
			e.run.clear();
			for (size_t i = 0; i < R.size(); i++) {
				const double s = cR[i];
				const bool flush = p.embedded == 1 || (xA && s < jmin(zA, L / 2)) || (xB && s > jmax(L - zB, L / 2));
				e.run.push_back(pt(R[i].x, R[i].y, flush ? surface(R[i].x, R[i].y) + 0.004 : R[i].h + RAIL_TOP - sink(s)));
			}
			e.track_offsets = offsets;
		}
		auto rail_uv = [](double u) { return [u](int i) { return Span(u, i); }; };
		// Rail heads flush with a road surface.
		auto flush = [&](double s0, double s1) {
			if (s1 - s0 < 0.2) return;
			Pts P = resample(slice(e.pts, e.cum, s0, s1), 1.5);
			for (Pt &q : P) q.h = surface(q.x, q.y) + 0.004;
			const Frames fr = frames(P);
			for (double off : offsets) for (int side : { -1, 1 }) {
				const double c = off + side * (p.gauge / 2 + RAIL_W / 2);
				steel.strip(offset_pts(P, fr, c + RAIL_W / 2), offset_pts(P, fr, c - RAIL_W / 2), f, rail_uv(0), rail_uv(1));
			}
		};
		if (p.embedded == 1) { flush(0, L); continue; }
		if (xA) flush(0, jmin(zA, L / 2));
		if (xB) flush(jmax(L - zB, L / 2), L);
		const double s0 = xA ? zA : 0, s1 = xB ? L - zB : L;
		if (s1 - s0 < 0.5) continue;

		Pts P = resample(slice(e.pts, e.cum, s0, s1), 4);
		const Cum cP = cumulative(P);
		for (size_t i = 0; i < P.size(); i++) P[i].h = P[i].h - sink(s0 + cP[i]) + zfix;
		const Frames fr = frames(P);
		const double top = (p.tracks - 1) * TRACK_SPACING / 2 + (low ? 1.55 : 1.6), bot = top + (low ? 0.4 : 0.7);
		const int last = int(P.size()) - 1;
		auto lifted = [&](double o, double dh) { Pts q = offset_pts(P, fr, o); for (Pt &r : q) r.h += dh; return q; };
		if (p.bed) {
			const Pts BL = offset_pts(P, fr, bot), TL = lifted(top, BALLAST_H), TR = lifted(-top, BALLAST_H), BR = offset_pts(P, fr, -bot);
			auto uv = [](const Pts &a) { return [&a](int i) { return Span(a[i].x, a[i].y); }; };
			ballast.strip(BL, TL, f, uv(BL), uv(TL));
			// In a tunnel the lamps along it show on the ground (shaders/surface.gdshaderinc).
			if (under) ballast.strip(TL, TR, f, [&](int i) { return Span(top, s0 + cP[i]); }, [&](int i) { return Span(-top, s0 + cP[i]); });
			else ballast.strip(TL, TR, f, uv(TL), uv(TR));
			ballast.strip(TR, BR, f, uv(TR), uv(BR));
			ballast.face({ BL[0], TL[0], TR[0], BR[0] }, pt(-fr[0].tx, -fr[0].ty, 0), f);
			ballast.face({ BL[last], TL[last], TR[last], BR[last] }, pt(fr[last].tx, fr[last].ty, 0), f);
		}
		bool raised = false;
		for (const Pt &q : P) raised |= is_deck(q) || q.lift > 0.3;
		if (raised) {
			MeshBuf &wall = ms.get("bridge");
			for (int s : { 1, -1 }) {
				const Pts B = offset_pts(P, fr, s * bot);
				wall.wall_by(B, [&](int i) { return B[i].h; }, [&](int i) { return B[i].h - (is_deck(P[i]) ? BRIDGE_RAIL.depth : net.terrain ? 0 : P[i].lift); }, s, f);
			}
			if (g.o.bridge_structures) {
				std::vector<Extent2> ext(P.size(), { bot, bot }), tops;
				for (const Pt &q : P) tops.push_back({ q.h, q.h });
				g.decks.push_back({ P, ext, tops, &BRIDGE_RAIL, f, Deck::Rail, true, "" });
			}
		}
		const double base = p.bed ? BALLAST_H : 0, len = cP.back();
		// Where the track leads nowhere: a buffer stop.
		if (g.o.rail_tunnels && len > 12) for (bool start : { true, false }) {
			const Junction *J = net.rail.junctions.find(start ? e.a : e.b);
			const Pt &q = start ? P.front() : P.back();
			if (!J || J->ends.size() != 1 || (start ? xA : xB) || jmax(std::fabs(q.x), std::fabs(q.y)) > net.half - 12) continue;
			const Frame &r = start ? fr.front() : fr.back();
			const V2 in = start ? V2{ r.tx, r.ty } : V2{ -r.tx, -r.ty }, n{ -in.y, in.x };
			for (double off : offsets) {
				const double cx = q.x + r.nx * off + in.x * 0.8, cy = q.y + r.ny * off + in.y * 0.8, z = q.h + RAIL_TOP;
				auto box = [&](MeshBuf &b, double u0, double u1, double v0, double v1, double h0, double h1) {
					auto c = [&](double u, double v) { return pt(cx + in.x * u + n.x * v, cy + in.y * u + n.y * v); };
					b.box({ c(u0, v0), c(u1, v0), c(u1, v1), c(u0, v1) }, z + h0, z + h1, f);
				};
				const char *prop = under ? "tunnel_rail" : "prop";
				for (double v : { -0.75, 0.75 }) { box(steel, -0.1, 0.1, v - 0.08, v + 0.08, -0.1, 1.0); box(steel, -0.7, -0.1, v - 0.05, v + 0.05, -0.1, 0.35); }
				MeshBuf &white = ms.get(prop, "steel_white"), &red = ms.get(prop, "paint_red");
				for (int k = 0; k < 6; k++) box(k % 2 ? white : red, 0.1, 0.24, -1.2 + k * 0.4, -0.8 + k * 0.4, 0.55, 0.95);
				if (!under) g.out.lines.push_back({ { float(cx - n.x * 1.2), float(cy - n.y * 1.2), float(cx + n.x * 1.2), float(cy + n.y * 1.2) }, 0.3, 1.6 });
			}
		}
		for (double off : offsets) {
			if (p.bed && g.o.rail_detail) for (double s = 0.4; s < len - 0.3; s += SLEEPER_STEP) {
				const PtS q = point_at(P, cP, s);
				const Pt &a = P[q.seg], &b = P[q.seg + 1];
				const V2 t = norm(b.x - a.x, b.y - a.y), n{ -t.y, t.x };
				const double cx = q.x + n.x * off, cy = q.y + n.y * off;
				auto corner = [&](double u, double v) { return pt(cx + t.x * u + n.x * v, cy + t.y * u + n.y * v); };
				if (under) {                    // seen from above only
					const int k = sleeper.count();
					for (const auto &[u, v] : { std::pair{ -0.125, -1.3 }, { 0.125, -1.3 }, { 0.125, 1.3 }, { -0.125, 1.3 } }) { const Pt c = corner(u, v); sleeper.v(c.x, c.y, q.h + SLEEPER_TOP, v, s0 + s + u); }
					sleeper.t_up(k, k + 1, k + 2, f); sleeper.t_up(k, k + 2, k + 3, f);
				} else sleeper.box({ corner(-0.125, -1.3), corner(0.125, -1.3), corner(0.125, 1.3), corner(-0.125, 1.3) }, q.h + base - 0.02, q.h + SLEEPER_TOP, f);
			}
			for (int side : { -1, 1 }) {
				const double c = off + side * (p.gauge / 2 + RAIL_W / 2);
				const Pts lt = lifted(c + RAIL_W / 2, RAIL_TOP), rt = lifted(c - RAIL_W / 2, RAIL_TOP), lb = lifted(c + RAIL_W / 2, SLEEPER_TOP - 0.01), rb = lifted(c - RAIL_W / 2, SLEEPER_TOP - 0.01);
				steel.strip(lt, rt, f, rail_uv(0), rail_uv(1));
				steel.wall_by(lt, [&](int i) { return lt[i].h; }, [&](int i) { return lb[i].h; }, 1, f);
				steel.wall_by(rt, [&](int i) { return rt[i].h; }, [&](int i) { return rb[i].h; }, -1, f);
			}
		}
	}
}

} // namespace osmcore::gen
