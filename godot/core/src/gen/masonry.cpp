// Buildings as one solid: every house is a prism with a roof made of planes, and only the outside of
// all of them together is built. Walls lose what is inside a neighbour or stands there twice, roofs
// what is under something higher.
#include "gen.h"

namespace osmcore::gen {
namespace {
constexpr double SIDE = 0.03;                   // m; how far beside a wall is asked for what is there
constexpr double SAME = 0.03;                   // m; roofs this close in height are one
constexpr double WELD = 0.25;                   // m; corners this close to another house's wall belong on it

double area2(const Pts &p) { double a = 0; for (size_t i = 0, j = p.size() - 1; i < p.size(); j = i++) a += p[j].x * p[i].y - p[i].x * p[j].y; return a; }
// What of the convex p lies where a x + b y + c >= 0.
Pts keep(const Pts &p, double a, double b, double c) {
	Pts out;
	for (size_t i = 0; i < p.size(); i++) {
		const Pt &q = p[i], &r = p[(i + 1) % p.size()];
		const double u = a * q.x + b * q.y + c, v = a * r.x + b * r.y + c;
		if (u >= 0) out.push_back(q);
		if ((u > 0 && v < 0) || (u < 0 && v > 0)) { const double t = u / (u - v); out.push_back(pt(q.x + (r.x - q.x) * t, q.y + (r.y - q.y) * t)); }
	}
	return out;
}
Pts keep(const Pts &p, const Lin &l) { return keep(p, l.a, l.b, l.c); }
Lin operator-(const Lin &p, const Lin &q) { return { p.a - q.a, p.b - q.b, p.c - q.c }; }
} // namespace

double Solid::top_at(double x, double y) const { double z = INF; for (const Lin &l : top) z = jmin(z, l.at(x, y)); return z; }
bool Solid::has(double x, double y) const {
	if (x < box.x0 || x > box.x1 || y < box.y0 || y > box.y1) return false;
	for (const auto &t : cells) {
		bool in = true;
		for (int i = 0; i < 3 && in; i++) { const Pt &a = t[i], &b = t[(i + 1) % 3]; in = (b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x) >= -1e-9; }
		if (in) return true;
	}
	return false;
}
void Solid::cell(const Pt &a, const Pt &b, const Pt &c) {
	const double q = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x);
	if (std::fabs(q) < 1e-7) return;
	if (q > 0) cells.push_back({ a, b, c }); else cells.push_back({ a, c, b });
	for (const Pt *p : { &a, &b, &c }) box.add(p->x, p->y);
}
void Solid::outline(const Pts &outer, const Rings &holes) {
	std::vector<double> xy;
	std::vector<int> starts;
	Pts all;
	auto ring = [&](const Pts &r) {
		for (size_t i = 0; i < r.size(); i++) { xy.push_back(r[i].x); xy.push_back(r[i].y); all.push_back(r[i]); rim.push_back({ r[i], r[(i + 1) % r.size()] }); }
	};
	ring(outer);
	for (const Pts &h : holes) { starts.push_back(int(all.size())); ring(h); }
	const std::vector<int> idx = earcut(xy, starts);
	for (size_t t = 0; t + 2 < idx.size(); t += 3) cell(all[idx[t]], all[idx[t + 1]], all[idx[t + 2]]);
}

int Masonry::add(Solid s) {
	const int k = int(solids.size());
	if (!s.cells.empty()) for (int i = at(s.box.x0); i <= at(s.box.x1); i++) for (int j = at(s.box.y0); j <= at(s.box.y1); j++) grid_[{ i, j }].push_back(k);
	solids.push_back(std::move(s));
	return k;
}
std::vector<int> Masonry::near(const Bounds &b, int owner) const {
	std::vector<int> out;
	for (int i = at(b.x0 - 0.1); i <= at(b.x1 + 0.1); i++) for (int j = at(b.y0 - 0.1); j <= at(b.y1 + 0.1); j++) {
		const auto it = grid_.find({ i, j });
		if (it == grid_.end()) continue;
		for (int k : it->second) {
			const Solid &s = solids[size_t(k)];
			if (s.owner != owner && s.box.x0 < b.x1 + 0.1 && s.box.x1 > b.x0 - 0.1 && s.box.y0 < b.y1 + 0.1 && s.box.y1 > b.y0 - 0.1) out.push_back(k);
		}
	}
	std::sort(out.begin(), out.end());
	out.erase(std::unique(out.begin(), out.end()), out.end());
	return out;
}
// Where a -> b (0 to 1) meets the outlines of others.
std::vector<double> Masonry::cuts(const Pt &a, const Pt &b, const std::vector<int> &others) const {
	std::vector<double> ts{ 0, 1 };
	const double dx = b.x - a.x, dy = b.y - a.y, l2 = dx * dx + dy * dy, l = std::sqrt(l2);
	for (int j : others) for (const auto &[c, d] : solids[size_t(j)].rim) {
		if (jmax(c.x, d.x) < jmin(a.x, b.x) - 0.1 || jmin(c.x, d.x) > jmax(a.x, b.x) + 0.1 || jmax(c.y, d.y) < jmin(a.y, b.y) - 0.1 || jmin(c.y, d.y) > jmax(a.y, b.y) + 0.1) continue;
		const double sc = (dx * (c.y - a.y) - dy * (c.x - a.x)) / l, sd = (dx * (d.y - a.y) - dy * (d.x - a.x)) / l;
		const double tc = ((c.x - a.x) * dx + (c.y - a.y) * dy) / l2, td = ((d.x - a.x) * dx + (d.y - a.y) * dy) / l2;
		if (std::fabs(sc) < SIDE * 1.5) ts.push_back(tc);
		if (std::fabs(sd) < SIDE * 1.5) ts.push_back(td);
		if ((sc > 0) != (sd > 0)) ts.push_back(tc + (td - tc) * sc / (sc - sd));
	}
	return ts;
}
void Masonry::order(std::vector<double> &ts, double l) {
	std::sort(ts.begin(), ts.end());
	std::vector<double> out{ 0 };
	for (double t : ts) if (t > 0 && t < 1 && (t - out.back()) * l > 0.01 && (1 - t) * l > 0.01) out.push_back(t);
	out.push_back(1);
	ts = std::move(out);
}
void Masonry::wall(int me, const Pt &a, const Pt &b, const Piece &emit) const {
	const Solid &S = solids[size_t(me)];
	const double l = jhypot(b.x - a.x, b.y - a.y);
	if (l < 1e-3) return;
	const V2 n{ (b.y - a.y) / l, -(b.x - a.x) / l };                // outwards
	auto on = [&](double t) { return V2{ a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t }; };
	Bounds box;
	box.add(a.x, a.y); box.add(b.x, b.y);
	const std::vector<int> others = near(box, S.owner);
	std::vector<double> ts = cuts(a, b, others);
	auto creases = [&](const Solid &s) {
		for (size_t i = 0; i < s.top.size(); i++) for (size_t j = i + 1; j < s.top.size(); j++) {
			const Lin d = s.top[i] - s.top[j];
			const double u = d.at(a.x, a.y), v = d.at(b.x, b.y);
			if ((u > 0) != (v > 0)) ts.push_back(u / (u - v));
		}
	};
	creases(S);
	for (int j : others) creases(solids[size_t(j)]);
	order(ts, l);
	struct F { double u, v; double mid(double t) const { return u + (v - u) * t; } };       // a height at both ends of a stretch
	struct Range { F lo, hi; };
	for (size_t k = 0; k + 1 < ts.size(); k++) {
		const double t0 = ts[k], t1 = ts[k + 1];
		const V2 p = on(t0), q = on(t1), m = on((t0 + t1) / 2);
		// A crease may be a hair beside the cut: the planes of the middle count.
		auto top = [&](const Solid &s) { const Lin *best = &s.top[0]; for (const Lin &x : s.top) if (x.at(m.x, m.y) < best->at(m.x, m.y)) best = &x; return F{ best->at(p.x, p.y), best->at(q.x, q.y) }; };
		const Range whole{ { S.base, S.base }, top(S) };
		std::vector<Range> hidden;
		for (int j : others) {
			const Solid &s = solids[size_t(j)];
			if (!s.has(m.x + n.x * SIDE, m.y + n.y * SIDE) && !(j < me && s.has(m.x - n.x * SIDE, m.y - n.y * SIDE) && s.on_rim(m, n))) continue;
			const double base = s.grounded ? -1e6 : s.base;
			hidden.push_back({ { base, base }, top(s) });
		}
		std::vector<double> us{ 0, 1 };
		if (!hidden.empty()) {
			std::vector<F> f{ whole.lo, whole.hi };
			for (const Range &r : hidden) { f.push_back(r.lo); f.push_back(r.hi); }
			for (size_t i = 0; i < f.size(); i++) for (size_t j = i + 1; j < f.size(); j++) { const double u = f[i].u - f[j].u, v = f[i].v - f[j].v; if ((u > 1e-6 && v < -1e-6) || (u < -1e-6 && v > 1e-6)) us.push_back(u / (u - v)); }
			order(us, l * (t1 - t0));
		}
		for (size_t h = 0; h + 1 < us.size(); h++) {
			const double u0 = us[h], u1 = us[h + 1], mid = (u0 + u1) / 2;
			std::vector<Range> left{ whole };
			for (const Range &r : hidden) {
				std::vector<Range> next;
				for (const Range &w : left) {
					if (r.hi.mid(mid) <= w.lo.mid(mid) || r.lo.mid(mid) >= w.hi.mid(mid)) { next.push_back(w); continue; }
					if (r.lo.mid(mid) > w.lo.mid(mid)) next.push_back({ w.lo, r.lo });
					if (r.hi.mid(mid) < w.hi.mid(mid)) next.push_back({ r.hi, w.hi });
				}
				left = std::move(next);
			}
			for (const Range &w : left) {
				const double l0 = w.lo.mid(u0), l1 = w.lo.mid(u1), h0 = jmax(l0, w.hi.mid(u0)), h1 = jmax(l1, w.hi.mid(u1));
				if (jmax(h0 - l0, h1 - l1) > SAME) emit(t0 + (t1 - t0) * u0, t0 + (t1 - t0) * u1, l0, l1, h0, h1);
			}
		}
	}
}
bool Masonry::cover(int me, const std::vector<Pts> &convex, const Lin &z, const std::function<void(const Pts &)> &emit) const {
	Bounds box;
	for (const Pts &p : convex) for (const Pt &q : p) box.add(q.x, q.y);
	std::vector<Pts> cutters;
	for (int j : near(box, solids[size_t(me)].owner)) {
		const Solid &s = solids[size_t(j)];
		for (const auto &t : s.cells) {
			Pts c(t.begin(), t.end());
			for (const Lin &top : s.top) { Lin d = top - z; d.c += j < me ? SAME : -SAME; c = keep(c, d); if (c.size() < 3) break; }
			if (c.size() >= 3 && !s.grounded) c = keep(c, Lin{ z.a, z.b, z.c - s.base });
			if (c.size() >= 3 && area2(c) > 2e-3) cutters.push_back(std::move(c));
		}
	}
	bool cut = false;
	std::vector<Pts> left = convex;
	for (Pts &p : left) if (area2(p) < 0) std::reverse(p.begin(), p.end());
	for (const Pts &c : cutters) {
		std::vector<Pts> next;
		for (Pts &p : left) {
			std::vector<Pts> out;
			Pts in = p;
			for (size_t i = 0; i < c.size() && in.size() >= 3; i++) {
				const Pt &a = c[i], &b = c[(i + 1) % c.size()];
				const double ex = -(b.y - a.y), ey = b.x - a.x, ec = -(ex * a.x + ey * a.y);
				if (ex * ex + ey * ey < 1e-12) continue;
				Pts away = keep(in, -ex, -ey, -ec);
				if (away.size() >= 3 && area2(away) > 2e-4) out.push_back(std::move(away));
				in = keep(in, ex, ey, ec);
			}
			if (in.size() < 3 || area2(in) < 2e-3) next.push_back(std::move(p));         // only touches
			else { cut = true; for (Pts &o : out) next.push_back(std::move(o)); }
		}
		left = std::move(next);
	}
	if (cut) for (const Pts &p : left) emit(p);
	return cut;
}
bool Solid::on_rim(V2 m, V2 n) const {
	for (const auto &[c, d] : rim) {
		const double l = jhypot(d.x - c.x, d.y - c.y);
		if (l < 1e-6 || ((d.y - c.y) * n.x - (d.x - c.x) * n.y) / l < 0.9) continue;
		const Near q = closest_on_segment(m.x, m.y, c, d);
		if (jhypot(q.x - m.x, q.y - m.y) < SIDE) return true;
	}
	return false;
}
bool Masonry::hidden(int me, const Pt &p, double r, double z) const {
	Bounds b;
	b.add(p.x - r, p.y - r); b.add(p.x + r, p.y + r);
	for (int j : near(b, solids[size_t(me)].owner)) {
		const Solid &s = solids[size_t(j)];
		for (const V2 &d : { V2{ 0, 0 }, V2{ r, 0 }, V2{ -r, 0 }, V2{ 0, r }, V2{ 0, -r } }) if (s.has(p.x + d.x, p.y + d.y) && s.top_at(p.x + d.x, p.y + d.y) > z - 0.1 && (s.grounded || s.base < z + 1.5)) return true;
	}
	return false;
}
// The stretches of a -> b along which a flat roof ends: not where it goes on at the same height or
// disappears in something higher. (Two houses side by side keep their fire wall.)
std::vector<Span> Masonry::free_edge(int me, const Pt &a, const Pt &b, bool part) const {
	const double l = jhypot(b.x - a.x, b.y - a.y), z = solids[size_t(me)].top[0].c;
	std::vector<Span> out;
	if (l < 1e-3) return out;
	const V2 n{ (b.y - a.y) / l, -(b.x - a.x) / l };
	Bounds box;
	box.add(a.x, a.y); box.add(b.x, b.y);
	const std::vector<int> others = near(box, solids[size_t(me)].owner);
	std::vector<double> ts = cuts(a, b, others);
	order(ts, l);
	for (size_t k = 0; k + 1 < ts.size(); k++) {
		const double t = (ts[k] + ts[k + 1]) / 2, x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t;
		bool open = true;
		for (int j : others) {
			const Solid &s = solids[size_t(j)];
			if (!s.has(x + n.x * SIDE, y + n.y * SIDE) || !(s.grounded || s.base < z)) continue;
			const double d = s.top_at(x + n.x * SIDE, y + n.y * SIDE) - z;
			const bool deep = s.has(x - n.x * SIDE, y - n.y * SIDE);
			if (std::fabs(d) < 0.05 ? deep || (part && s.part) : d > 0 && deep) { open = false; break; }
		}
		if (!open) continue;
		if (!out.empty() && out.back().second == ts[k]) out.back().second = ts[k + 1]; else out.push_back({ ts[k], ts[k + 1] });
	}
	return out;
}

// Outlines of neighbours that nearly touch are brought together, so that they share one wall.
void weld_outlines(std::vector<Footprint> &houses) {
	auto cell = [](double v) { return int(std::floor(v)); };
	std::map<std::pair<int, int>, std::vector<Pt>> fixed;
	std::vector<Rings> before;
	std::vector<std::vector<Pts *>> rings;
	for (Footprint &fp : houses) {
		rings.push_back({ &fp.outer });
		for (Pts &h : fp.holes) rings.back().push_back(&h);
		before.emplace_back();
		for (Pts *r : rings.back()) before.back().push_back(*r);
	}
	// Corners to corners.
	for (auto &rs : rings) for (Pts *r : rs) for (Pt &q : *r) {
		const int i = cell(q.x), j = cell(q.y);
		const Pt *best = nullptr;
		double bd = WELD;
		for (int di = -1; di <= 1; di++) for (int dj = -1; dj <= 1; dj++) {
			const auto it = fixed.find({ i + di, j + dj });
			if (it != fixed.end()) for (const Pt &p : it->second) if (const double d = dist(p, q); d < bd) { bd = d; best = &p; }
		}
		if (best) { q.x = best->x; q.y = best->y; } else fixed[{ i, j }].push_back(q);
	}
	// Corners to walls; a corner that several houses share moves for all of them.
	struct Wall { int house; };
	SegmentGrid<Wall> walls(10);
	std::map<std::pair<double, double>, std::vector<int>> users;
	for (size_t k = 0; k < rings.size(); k++) for (Pts *r : rings[k]) for (size_t i = 0; i < r->size(); i++) {
		const Pt &a = (*r)[i], &b = (*r)[(i + 1) % r->size()];
		if (dist(a, b) > 1e-6) walls.insert(a, b, { int(k) });
		users[{ a.x, a.y }].push_back(int(k));
	}
	std::map<std::pair<double, double>, V2> moved;
	for (const auto &[at, own] : users) {
		double bd = WELD;
		V2 to;
		for (auto *w : walls.query(at.first, at.second, 0.5)) {
			if (std::find(own.begin(), own.end(), w->data.house) != own.end()) continue;
			const Near q = closest_on_segment(at.first, at.second, w->a, w->b);
			const double d = jhypot(q.x - at.first, q.y - at.second);
			if (d > 1e-9 && d < bd && q.t > 0 && q.t < 1) { bd = d; to = { q.x, q.y }; }
		}
		if (bd < WELD) moved[at] = to;
	}
	for (size_t k = 0; k < rings.size(); k++) for (size_t n = 0; n < rings[k].size(); n++) {
		Pts &r = *rings[k][n];
		for (Pt &q : r) if (const auto it = moved.find({ q.x, q.y }); it != moved.end()) { q.x = it->second.x; q.y = it->second.y; }
		Pts d = dedupe(r, 0.01);
		while (d.size() > 3 && dist(d.front(), d.back()) < 0.01) d.pop_back();
		const Pts &old = before[k][n];
		const double was = std::fabs(polygon_area(old)), is = std::fabs(polygon_area(d));
		r = d.size() >= 3 && std::fabs(was - is) < 0.1 * was + 1 && (simple_polygon(d) || !simple_polygon(old)) ? d : old;
	}
}
} // namespace osmcore::gen
