// Bridges of several ways. The map has each carriageway, footpath and track as a line of its own: what lies open
// between two of them becomes one deck, and the parapets in between go. In Nocturne such a bridge gets its arches here.
#include "deco.h"

namespace osmcore::gen {
namespace {
constexpr double GAP = 7.5, OVER = 3, STEP = 1.2;      // m: as wide as a gap may be; how far decks may overlap; how different in height
struct Side { int deck, left; };
struct Hit { bool on = false; int deck = -1, left = 0; double d = 0; Pt p; };

// More points along it, so that gaps are found where they begin.
void refine(Deck &D, double step) {
	Deck q = D;
	q.P.clear(); q.ext.clear(); q.top.clear();
	for (size_t i = 0; i < D.P.size(); i++) {
		q.P.push_back(D.P[i]); q.ext.push_back(D.ext[i]); q.top.push_back(D.top[i]);
		if (i + 1 == D.P.size()) break;
		const int n = int(std::ceil(dist(D.P[i], D.P[i + 1]) / step));
		for (int k = 1; k < n; k++) {
			const double t = double(k) / n;
			Pt p = interp(D.P[i], D.P[i + 1], t);
			p.lift = lerp(D.P[i].lift, D.P[i + 1].lift, t); p.bridge = jmin(D.P[i].bridge, D.P[i + 1].bridge);
			q.P.push_back(p);
			q.ext.push_back({ lerp(D.ext[i].l, D.ext[i + 1].l, t), lerp(D.ext[i].r, D.ext[i + 1].r, t) }); q.top.push_back({ lerp(D.top[i].l, D.top[i + 1].l, t), lerp(D.top[i].r, D.top[i + 1].r, t) });
		}
	}
	D = std::move(q);
}
} // namespace

void emit_decks(Gen &g, const HeightFn &ground, const std::function<PierGrid &()> &obstacles) {
	if (g.decks.empty()) return;
	const int N = int(g.decks.size());
	auto edge_of = [&](const Deck &D, const Frames &fr, int left) {
		std::vector<double> o;
		for (const Extent2 &e : D.ext) o.push_back(left ? e.l : -e.r);
		Pts q = offset_pts(D.P, fr, o);
		for (size_t i = 0; i < q.size(); i++) q[i].h = left ? D.top[i].l : D.top[i].r;
		return q;
	};
	for (Deck &D : g.decks) refine(D, 2);
	std::vector<Frames> fr;
	std::vector<Pts> edges[2];
	SegmentGrid<Side> grid(20);
	for (int i = 0; i < N; i++) {
		const Deck &D = g.decks[size_t(i)];
		fr.push_back(frames(D.P));
		for (int s : { 0, 1 }) { edges[s].push_back(edge_of(D, fr.back(), s)); const Pts &e = edges[s].back(); for (size_t k = 0; k + 1 < e.size(); k++) if (dist(e[k], e[k + 1]) > 1e-3) grid.insert(e[k], e[k + 1], { i, s }); }
	}
	auto up_there = [](const Pt &p) { return is_deck(p) || p.lift > 0.3; };
	// From an edge outwards to the next deck: the side of it that looks back. Overlapping decks count with a negative distance.
	auto look = [&](int i, int left, size_t k, double far, bool back) {
		Hit best;
		const Pt &p = edges[left][size_t(i)][k];
		const Frame &F = fr[size_t(i)][k];
		const double l = jhypot(F.nx, F.ny), s = left ? 1 : -1;
		const V2 n{ F.nx / l * s, F.ny / l * s };
		for (auto *it : grid.query(pt(p.x + n.x * far / 2, p.y + n.y * far / 2), far / 2 + 4)) {
			if (it->data.deck == i) continue;
			const double ex = it->b.x - it->a.x, ey = it->b.y - it->a.y, den = n.x * ey - n.y * ex, L = jhypot(ex, ey);
			if (std::fabs(den) < 0.8 * L) continue;                                         // not along it
			const double d = ((it->a.x - p.x) * ey - (it->a.y - p.y) * ex) / den, u = ((it->a.x - p.x) * n.y - (it->a.y - p.y) * n.x) / den;
			if (u < -1e-3 || u > 1 + 1e-3 || d > far || d < (back ? -OVER : 0.5)) continue;
			// Its outside, and whether that looks back at us.
			const double os = it->data.left ? 1 : -1, ox = -ey / L * os, oy = ex / L * os;
			if ((ox * n.x + oy * n.y < 0) != back) continue;
			const double h = lerp(it->a.h, it->b.h, jmin(1, jmax(0, u)));
			if (std::fabs(h - p.h) > STEP) continue;
			if (!best.on || d < best.d) best = { true, it->data.deck, it->data.left, d, pt(p.x + n.x * d, p.y + n.y * d, h) };
		}
		return best;
	};
	std::vector<std::vector<uint8_t>> joined[2];
	for (int s : { 0, 1 }) for (int i = 0; i < N; i++) {
		const Deck &D = g.decks[size_t(i)];
		const Pts &E = edges[s][size_t(i)];
		const size_t n = E.size();
		std::vector<Hit> h(n);
		std::vector<uint8_t> is(n, 0);
		for (size_t k = 0; k < n; k++) if (up_there(D.P[k])) { h[k] = look(i, s, k, GAP, true); }
		// is[k]: from k to k + 1
		for (size_t k = 0; k + 1 < n; k++) is[k] = h[k].on && h[k + 1].on && dist(h[k].p, h[k + 1].p) < 4 * dist(E[k], E[k + 1]) + 0.5;
		joined[s].push_back(is);
		for (size_t a = 0; a + 1 < n; a++) {
			if (!is[a]) continue;
			size_t b = a + 1;
			while (b + 1 < n && is[b]) b++;
			// Built once, from the side with the lower number.
			auto mine = [&](size_t k) { return h[k].d > 0.02 && (i < h[k].deck || (i == h[k].deck && s)); };
			for (size_t k = a; k < b; k++) {
				if (!mine(k) && !mine(k + 1)) continue;
				const Deck &O = g.decks[size_t(h[k].deck)];
				const Pt &p0 = E[k], &p1 = E[k + 1];
				const Pt q0 = h[k].d > 0.02 ? h[k].p : p0, q1 = h[k + 1].d > 0.02 ? h[k + 1].p : p1;
				const std::string &m = !D.paving.empty() ? D.paving : O.paving;
				MeshBuf &top = g.ms.get("sidewalk", m.empty() ? "concrete_smooth" : m), &low = g.ms.get("bridge");
				auto uv = [](const Pt &p) { return Span(p.x, p.y); };
				auto quad = [&](MeshBuf &to, double dh, bool down) { const Pts A{ up(p0, dh), up(p1, dh) }, B{ up(q0, dh), up(q1, dh) }; to.strip(A, B, D.f, [&](int j) { return uv(A[size_t(j)]); }, [&](int j) { return uv(B[size_t(j)]); }, down); };
				quad(top, 0, false);
				// A little further at its ends, just below whatever else is there: corners between a crossing and a path stay closed.
				for (size_t j : { k, k + 1 }) if ((j == a && k == a) || (j == b && k + 1 == b)) {
					const Pt &p = j == k ? p0 : p1, &q = j == k ? q0 : q1, &pi = j == k ? p1 : p0, &qi = j == k ? q1 : q0;
					const V2 u = norm(p.x - pi.x, p.y - pi.y), v = norm(q.x - qi.x, q.y - qi.y);
					const Pts A{ up(p, -0.03), pt(p.x + u.x * 5, p.y + u.y * 5, p.h - 0.06) }, B{ up(q, -0.03), pt(q.x + v.x * 5, q.y + v.y * 5, q.h - 0.06) };
					for (bool down : { false, true }) (down ? low : top).strip(A, B, D.f, [&](int m) { return uv(A[size_t(m)]); }, [&](int m) { return uv(B[size_t(m)]); }, down);
				}
				const double deep = jmax(D.kind->depth, O.kind->depth);
				if (is_deck(D.P[k]) && is_deck(D.P[k + 1])) quad(low, -deep, true);
				// Both ends are closed, and so is a step between two heights that differ.
				for (size_t j : { k, k + 1 }) if ((j == a && (!a || !is[a - 1])) || j == b) {
					const Pt &p = j == k ? p0 : p1, &q = j == k ? q0 : q1;
					const double sg = j == a ? -1 : 1, foot = is_deck(D.P[j]) ? deep : D.P[j].lift + 0.3;
					if (dist(p, q) > 0.05) low.face({ up(p, -foot), up(q, -foot), q, p }, pt(fr[size_t(i)][j].tx * sg, fr[size_t(i)][j].ty * sg, 0), D.f);
				}
			}
			a = b - 1;
		}
	}
	// Nobody can walk on ballast as such: where one can step over to the tracks of a bridge they get a floor, or one falls through into the river.
	for (int i = 0; i < N; i++) if (const Deck &D = g.decks[size_t(i)]; D.what == Deck::Rail) {
		auto any = [](const std::vector<uint8_t> &v) { return std::find(v.begin(), v.end(), uint8_t(1)) != v.end(); };
		if (!any(joined[0][size_t(i)]) && !any(joined[1][size_t(i)])) continue;
		for (size_t k = 0; k + 1 < D.P.size(); k++) {
			if (!is_deck(D.P[k]) && !is_deck(D.P[k + 1])) continue;
			const Pts &l = edges[1][size_t(i)], &r = edges[0][size_t(i)], A{ up(l[k], -0.02), up(l[k + 1], -0.02) }, B{ up(r[k], -0.02), up(r[k + 1], -0.02) };
			g.ms.get("sidewalk", "concrete_smooth").strip(A, B, D.f, [&](int m) { return Span(A[size_t(m)].x, A[size_t(m)].y); }, [&](int m) { return Span(B[size_t(m)].x, B[size_t(m)].y); });
		}
	}
	for (int i = 0; i < N; i++) if (const Deck &D = g.decks[size_t(i)]; D.structure) bridge_structure(g.ms, D.P, fr[size_t(i)], D.ext, D.top, *D.kind, D.f, ground, obstacles(), &joined[1][size_t(i)], &joined[0][size_t(i)]);
	if (g.o.bridges <= 0) return;

	// The outer edges of every bridge, each with the outside to its left, put together where one way follows another.
	struct Line { Pts p; int f; bool big, used = false; };
	std::vector<Line> lines;
	for (int i = 0; i < N; i++) for (int s : { 0, 1 }) {
		const Deck &D = g.decks[size_t(i)];
		const Pts &E = edges[s][size_t(i)];
		const std::vector<uint8_t> &is = joined[s][size_t(i)];
		for (size_t a = 0; a + 1 < E.size(); a++) {
			auto good = [&](size_t k) { return !is[k] && is_deck(D.P[k]) && is_deck(D.P[k + 1]); };
			if (!good(a)) continue;
			size_t b = a + 1;
			while (b + 1 < E.size() && good(b)) b++;
			Line l{ Pts(E.begin() + long(a), E.begin() + long(b) + 1), D.f, D.what != Deck::Path };
			if (!s) std::reverse(l.p.begin(), l.p.end());
			lines.push_back(l);
			a = b;
		}
	}
	for (bool again = true; again;) {
		again = false;
		for (Line &a : lines) if (!a.used) for (Line &b : lines) if (&a != &b && !b.used && dist(a.p.back(), b.p.front()) < 3) {
			const V2 u = norm(a.p.back().x - a.p[a.p.size() - 2].x, a.p.back().y - a.p[a.p.size() - 2].y), v = norm(b.p[1].x - b.p[0].x, b.p[1].y - b.p[0].y);
			if (u.x * v.x + u.y * v.y < 0.85) continue;
			a.p.insert(a.p.end(), b.p.begin() + (dist(a.p.back(), b.p.front()) < 0.05 ? 1 : 0), b.p.end()); a.big = a.big || b.big; b.used = true; again = true;
		}
	}
	SegmentGrid<int> ends(30);
	for (size_t i = 0; i < lines.size(); i++) if (!lines[i].used) for (size_t k = 0; k + 1 < lines[i].p.size(); k++) ends.insert(lines[i].p[k], lines[i].p[k + 1], int(i));
	std::vector<uint8_t> done(lines.size(), 0);
	std::vector<size_t> order;
	for (size_t i = 0; i < lines.size(); i++) if (!lines[i].used) order.push_back(i);
	auto length = [&](size_t i) { return cumulative(lines[i].p).back(); };
	std::stable_sort(order.begin(), order.end(), [&](size_t a, size_t b) { return length(a) < length(b); });
	for (size_t i : order) {
		if (done[i] || length(i) < 9) continue;
		const Pts L = [&] { Pts q; const Cum c = cumulative(lines[i].p); const int n = std::max(2, int(c.back() / 3)); for (int k = 0; k <= n; k++) q.push_back(point_at(lines[i].p, c, c.back() * k / n)); return q; }();
		const Frames F = frames(L);
		Pts a, b;
		int other = -1;
		bool big = lines[i].big;
		for (size_t k = 0; k < L.size(); k++) {
			double best = 40;
			Pt at;
			int who = -1;
			const double l = jhypot(F[k].nx, F[k].ny);
			const V2 n{ -F[k].nx / l, -F[k].ny / l };                                         // inwards
			for (auto *it : ends.query(pt(L[k].x + n.x * 20, L[k].y + n.y * 20), 22)) {
				const double ex = it->b.x - it->a.x, ey = it->b.y - it->a.y, den = n.x * ey - n.y * ex, len = jhypot(ex, ey);
				if (len < 1e-3 || std::fabs(den) < 0.8 * len || ex * F[k].tx + ey * F[k].ty > 0) continue;
				const double d = ((it->a.x - L[k].x) * ey - (it->a.y - L[k].y) * ex) / den, u = ((it->a.x - L[k].x) * n.y - (it->a.y - L[k].y) * n.x) / den;
				if (d < 1 || d >= best || u < -0.01 || u > 1.01 || std::fabs(lerp(it->a.h, it->b.h, u) - L[k].h) > STEP) continue;
				best = d; at = pt(L[k].x + n.x * d, L[k].y + n.y * d, lerp(it->a.h, it->b.h, u)); who = it->data;
			}
			if (who < 0) { if (a.size() >= 4) break; a.clear(); b.clear(); continue; }
			a.push_back(L[k]); b.push_back(at); other = who; big = big || lines[size_t(who)].big; done[size_t(who)] = 1;
		}
		done[i] = 1;
		if (a.size() < 4 || other < 0 || !big) continue;
		// Only as far as it has its whole width: where ways part at an end it has none.
		std::vector<double> widths;
		for (size_t k = 0; k < a.size(); k++) widths.push_back(dist(a[k], b[k]));
		std::vector<double> sorted = widths;
		std::sort(sorted.begin(), sorted.end());
		const double usual = sorted[sorted.size() / 2];
		size_t k0 = a.size() / 2, k1 = k0;
		auto fits = [&](size_t k) { return std::fabs(widths[k] - usual) < 0.15 * usual + 0.8; };
		if (!fits(k0)) continue;
		while (k0 && fits(k0 - 1)) k0--;
		while (k1 + 1 < a.size() && fits(k1 + 1)) k1++;
		a = Pts(a.begin() + long(k0), a.begin() + long(k1) + 1); b = Pts(b.begin() + long(k0), b.begin() + long(k1) + 1);
		if (a.size() < 4) continue;
		const double len = cumulative(a).back(), W = dist(a[a.size() / 2], b[b.size() / 2]);
		if (W < 4.5 || len < 9) continue;
		// Nothing may pass above, and no house stand beside it.
		bool free = len >= 24 && W < 34;
		for (const Edge *e : [&] { std::vector<const Edge *> v; for (auto *n : { &g.net.road.edges, &g.net.path.edges, &g.net.rail.edges }) for (const Edge &x : *n) v.push_back(&x); return v; }()) for (size_t k = 0; k + 1 < e->pts.size() && free; k++) if (e->pts[k].h > a[0].h + 2.5) for (size_t j = 0; j < a.size(); j += 2) if (segments_cross(a[j], b[j], e->pts[k], e->pts[k + 1]) || dist(a[j], e->pts[k]) < 6) { free = false; break; }
		dark::deck_bridge(g, a, b, lines[i].f, free);
	}
}

} // namespace osmcore::gen
