// What belongs together where streets, pavements and crossings meet (option clean_streets, beyond the
// web edition). They are made one by one and know little of each other, so in the end:
// - pavements, paths and kerbs end where there is a carriageway, with a kerb along the cut;
// - crossings are painted on asphalt only; between two carriageways there is paving to wait on, and
//   the way from the carriageway to the footpath is paved as well;
// - kerbs are lowered at crossings.
#include "gen.h"

namespace osmcore::gen {
namespace {
constexpr double TOUCH = 0.03, LEVEL = 0.6, FLUSH = 0.1;       // m: overlaps less than this do not count; of one level; how far a kerb is lowered

struct P5 { double x, y, h, u, v; bool cut; };     // cut: the edge from here to the next one is new
using Poly = std::vector<P5>;
struct Flat { V2 p[3]; double a, b, c; int f; double at(double x, double y) const { return a * x + b * y + c; } };       // counter-clockwise, height a x + b y + c

double plan_area(const Poly &q) { double s = 0; for (size_t i = 0; i < q.size(); i++) { const P5 &a = q[i], &b = q[(i + 1) % q.size()]; s += a.x * b.y - b.x * a.y; } return s / 2; }
double extent(const Poly &q) { double d = 0; for (const P5 &a : q) d = jmax(d, jhypot(a.x - q[0].x, a.y - q[0].y)); return d; }

// Splits at a line: in takes what lies left of a -> b, out the rest.
void split(const Poly &q, V2 a, V2 b, Poly &in, Poly &out) {
	in.clear(); out.clear();
	const V2 d = norm(b.x - a.x, b.y - a.y);
	const size_t n = q.size();
	auto side = [&](const P5 &p) { const double s = d.x * (p.y - a.y) - d.y * (p.x - a.x); return std::fabs(s) < 1e-7 ? 0.0 : s; };
	for (size_t i = 0; i < n; i++) {
		const P5 &p = q[i], &r = q[(i + 1) % n];
		const double s = side(p), t = side(r);
		if (s >= 0) in.push_back(p);
		if (s <= 0) out.push_back(p);
		if (s == 0) { (t < 0 ? in : out).back().cut = true; if (t == 0) in.back().cut = out.back().cut = p.cut; }
		if (s * t < 0) {
			const double k = s / (s - t);
			P5 m{ p.x + (r.x - p.x) * k, p.y + (r.y - p.y) * k, p.h + (r.h - p.h) * k, p.u + (r.u - p.u) * k, p.v + (r.v - p.v) * k, p.cut };
			P5 c = m; c.cut = true;
			in.push_back(s > 0 ? c : m); out.push_back(s > 0 ? m : c);
		}
	}
	for (Poly *o : { &in, &out }) { bool any = false; for (const P5 &p : *o) { const double s = side(p); any = any || (o == &in ? s > 0 : s < 0); } if (!any || o->size() < 3) o->clear(); }
}

class Cover2 {                                     // triangles seen from above
public:
	SegmentGrid<int> grid{ 6 };
	std::vector<Flat> all;
	void add(const MeshBuf &m, const std::function<bool(int)> &wanted) {
		for (size_t t = 0; t < m.tri.size(); t++) {
			if (!wanted(m.tri[t])) continue;
			double q[3][3];
			for (int k = 0; k < 3; k++) { const double *p = &m.pos[size_t(m.idx[t * 3 + size_t(k)]) * 3]; q[k][0] = p[0]; q[k][1] = -p[2]; q[k][2] = p[1]; }
			double ar = (q[1][0] - q[0][0]) * (q[2][1] - q[0][1]) - (q[1][1] - q[0][1]) * (q[2][0] - q[0][0]);
			if (std::fabs(ar) < 0.002) continue;
			if (ar < 0) { std::swap(q[1], q[2]); ar = -ar; }
			Flat F;
			for (int k = 0; k < 3; k++) F.p[k] = { q[k][0], q[k][1] };
			const double x1 = q[1][0] - q[0][0], y1 = q[1][1] - q[0][1], h1 = q[1][2] - q[0][2], x2 = q[2][0] - q[0][0], y2 = q[2][1] - q[0][1], h2 = q[2][2] - q[0][2];
			F.a = (h1 * y2 - h2 * y1) / ar; F.b = (h2 * x1 - h1 * x2) / ar;
			if (F.a * F.a + F.b * F.b > 1) continue;            // a wall, not something one drives on
			F.c = q[0][2] - F.a * q[0][0] - F.b * q[0][1]; F.f = m.tri[t];
			grid.insert(pt(jmin(jmin(q[0][0], q[1][0]), q[2][0]), jmin(jmin(q[0][1], q[1][1]), q[2][1])), pt(jmax(jmax(q[0][0], q[1][0]), q[2][0]), jmax(jmax(q[0][1], q[1][1]), q[2][1])), int(all.size()));
			all.push_back(F);
		}
	}
	const Flat *at(double x, double y, double h, double level = LEVEL) {
		for (auto *it : grid.query(x, y, 0.01)) {
			const Flat &F = all[size_t(it->data)];
			bool in = true;
			for (int k = 0; k < 3 && in; k++) { const V2 &a = F.p[k], &b = F.p[(k + 1) % 3]; in = (b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x) >= -1e-9; }
			if (in && std::fabs(F.at(x, y) - h) < level) return &F;
		}
		return nullptr;
	}
	// Takes what lies on these triangles out of the pieces; it goes to `on` when that is wanted.
	bool subtract(std::vector<Poly> &pieces, std::vector<Poly> *on, double touch = TOUCH, int own = -1) {
		if (pieces.empty() || pieces[0].empty()) return false;
		double x0 = INF, x1 = -INF, y0 = INF, y1 = -INF;
		for (const P5 &p : pieces[0]) { x0 = jmin(x0, p.x); x1 = jmax(x1, p.x); y0 = jmin(y0, p.y); y1 = jmax(y1, p.y); }
		bool any = false;
		Poly in, out;
		for (auto *it : grid.query((x0 + x1) / 2, (y0 + y1) / 2, jmax(x1 - x0, y1 - y0) / 2)) {
			const Flat &F = all[size_t(it->data)];
			if (it->b.x < x0 || it->a.x > x1 || it->b.y < y0 || it->a.y > y1 || F.f == own) continue;
			std::vector<Poly> next;
			for (Poly &q : pieces) {
				bool deep = true;
				for (int k = 0; k < 3 && deep; k++) {
					const V2 &a = F.p[k], &b = F.p[(k + 1) % 3], d = norm(b.x - a.x, b.y - a.y);
					double most = -INF;
					for (const P5 &p : q) most = jmax(most, d.x * (p.y - a.y) - d.y * (p.x - a.x));
					deep = most > (on ? 1e-6 : touch);
				}
				if (!deep) { next.push_back(std::move(q)); continue; }
				Poly rest = q;
				std::vector<Poly> outs;
				for (int k = 0; k < 3 && !rest.empty(); k++) { split(rest, F.p[k], F.p[(k + 1) % 3], in, out); if (!out.empty()) outs.push_back(out); rest = in; }
				bool hit = !rest.empty() && (std::fabs(plan_area(rest)) > (touch < TOUCH ? 0.0002 : 0.002) || (std::fabs(plan_area(q)) < (touch < TOUCH ? 0.0002 : 0.002) && extent(rest) > 0.02));
				if (hit) {
					double x = 0, y = 0, lo = INF, hi = -INF;
					for (const P5 &p : rest) { x += p.x / double(rest.size()); y += p.y / double(rest.size()); lo = jmin(lo, p.h); hi = jmax(hi, p.h); }
					const double h = F.at(x, y);
					hit = hi - h < LEVEL && h - hi < LEVEL && lo - h < LEVEL;
				}
				if (!hit) { next.push_back(std::move(q)); continue; }
				any = true;
				if (on) on->push_back(rest);
				for (Poly &p : outs) next.push_back(std::move(p));
			}
			pieces = std::move(next);
			if (pieces.empty()) break;
		}
		// Slivers that slipped through.
		if (any && !on) pieces.erase(std::remove_if(pieces.begin(), pieces.end(), [&](const Poly &q) {
			double x = 0, y = 0, h = 0;
			for (const P5 &p : q) { x += p.x / double(q.size()); y += p.y / double(q.size()); h += p.h / double(q.size()); }
			const Flat *F = at(x, y, h);
			return F && F->f != own;
		}), pieces.end());
		return any;
	}
};

Poly poly_of(const MeshBuf &m, size_t t) {
	Poly q;
	for (size_t k = 0; k < 3; k++) { const size_t i = m.idx[t * 3 + k]; q.push_back({ m.pos[i * 3], -m.pos[i * 3 + 2], m.pos[i * 3 + 1], m.uv[i * 2], m.uv[i * 2 + 1], false }); }
	return q;
}
void put(MeshBuf &m, const Poly &q, int f) {
	if (q.size() < 3) return;
	const int b = m.count();
	for (const P5 &p : q) m.v(p.x, p.y, p.h, p.u, p.v);
	for (size_t i = 1; i + 1 < q.size(); i++) m.t(b, b + int(i), b + int(i) + 1, f);
}
// Replaces triangles: `work` leaves the pieces of one of them, true when they differ from it.
void rework(MeshBuf &m, const std::function<bool(int, std::vector<Poly> &)> &work) {
	const size_t n = m.tri.size();
	std::vector<uint32_t> idx;
	std::vector<int> tri;
	struct New { Poly q; int f; };
	std::vector<New> more;
	std::vector<Poly> pieces;
	for (size_t t = 0; t < n; t++) {
		pieces.assign(1, poly_of(m, t));
		if (work(m.tri[t], pieces)) { for (Poly &q : pieces) more.push_back({ std::move(q), m.tri[t] }); continue; }
		for (size_t k = 0; k < 3; k++) idx.push_back(m.idx[t * 3 + k]);
		tri.push_back(m.tri[t]);
	}
	if (tri.size() == n) return;
	m.idx = std::move(idx); m.tri = std::move(tri);
	for (const New &q : more) put(m, q.q, q.f);
}

struct Drop { double x, y, wide; V2 t; const Flat *road; };        // a crossing leaves the carriageway here, in direction t
constexpr double DEEP = 1.3, SIDE = 0.8;
double lowered(const Drop &d, double x, double y) {
	const double u = std::fabs((x - d.x) * -d.t.y + (y - d.y) * d.t.x), v = (x - d.x) * d.t.x + (y - d.y) * d.t.y;
	return jmax(0, jmin(1, jmin(1 - jmax(v, 0) / DEEP, (d.wide / 2 + SIDE - u) / SIDE)));
}
} // namespace

void clean_streets(Gen &g) {
	const Options &o = g.o;
	auto kind = [&](int f) -> const std::string & { static const std::string none; return f < 0 ? none : g.features[size_t(f)].kind; };
	auto street = [&](int f) { return kind(f) == "road" || kind(f) == "junction"; };
	auto walk = [&](int f) { return kind(f) == "sidewalk" || (kind(f) == "path" && g.features[size_t(f)].cls != "steps"); };
	Cover2 roads, walks;
	for (MeshBuf &m : g.ms.all) if (Str(m.group).in({ "road", "junction", "parking", "cycleway" })) roads.add(m, street);
	if (roads.all.empty()) return;

	// ---------- pavements end at the carriageway ----------
	struct Side { Pt a, b; int f; };
	std::vector<Side> open;
	for (MeshBuf &m : g.ms.all) {
		if (!Str(m.group).in({ "sidewalk", "path", "cycleway", "curb" })) continue;
		const bool stone = m.group == "curb";
		rework(m, [&](int f, std::vector<Poly> &pieces) {
			if (!walk(f) || !roads.subtract(pieces, nullptr, stone ? 0.008 : TOUCH)) return false;
			if (!stone) for (const Poly &q : pieces) {
				const double A = plan_area(q);
				if (std::fabs(A) < 0.002) continue;
				for (size_t i = 0; i < q.size(); i++) if (q[i].cut) {
					P5 a = q[i], b = q[(i + 1) % q.size()];
					if (A < 0) std::swap(a, b);             // paving is on the left now
					const double L = jhypot(b.x - a.x, b.y - a.y);
					if (L < 0.02) continue;
					const int n = int(std::ceil(L / 0.5));
					const V2 d{ (b.x - a.x) / L, (b.y - a.y) / L };
					for (int k = 0; k < n; k++) {
						const double s = (k + 0.5) / n, x = a.x + (b.x - a.x) * s, y = a.y + (b.y - a.y) * s, h = a.h + (b.h - a.h) * s;
						if (!roads.at(x + d.y * TOUCH, y - d.x * TOUCH, h) || roads.at(x - d.y * TOUCH, y + d.x * TOUCH, h)) continue;
						auto on = [&](double e) { return pt(a.x + (b.x - a.x) * e, a.y + (b.y - a.y) * e, a.h + (b.h - a.h) * e); };
						open.push_back({ on(double(k) / n), on(double(k + 1) / n), f });
					}
				}
			}
			return true;
		});
	}
	for (MeshBuf &m : g.ms.all) if (m.group == "curb_shadow") rework(m, [&](int f, std::vector<Poly> &pieces) { return street(f) && roads.subtract(pieces, nullptr, 0.1, f); });
	// Kerbs along the cuts, in one go as far as they reach.
	{
		auto key = [](const Pt &p) { return std::pair<int64_t, int64_t>(int64_t(std::floor(p.x * 20 + 0.5)), int64_t(std::floor(p.y * 20 + 0.5))); };
		std::map<std::pair<int64_t, int64_t>, std::vector<int>> from;
		std::map<std::pair<int64_t, int64_t>, int> into;
		std::vector<uint8_t> used(open.size());
		for (size_t i = 0; i < open.size(); i++) { from[key(open[i].a)].push_back(int(i)); into[key(open[i].b)]++; }
		for (int round = 0; round < 2; round++) for (size_t s = 0; s < open.size(); s++) {
			if (used[s] || (!round && into.count(key(open[s].a)))) continue;       // from their beginnings first
			Pts line{ open[s].a };
			for (int i = int(s); i >= 0;) {
				used[size_t(i)] = 1; line.push_back(open[size_t(i)].b);
				int next = -1;
				const V2 d = norm(line.back().x - line[line.size() - 2].x, line.back().y - line[line.size() - 2].y);
				for (int k : from[key(line.back())]) { const V2 e = norm(open[size_t(k)].b.x - open[size_t(k)].a.x, open[size_t(k)].b.y - open[size_t(k)].a.y); if (!used[size_t(k)] && d.x * e.x + d.y * e.y > 0.3) next = k; }
				i = next;
			}
			double rise = 0, L = 0;
			for (size_t i = 0; i < line.size(); i++) {
				Pt &p = line[i];
				if (i) L += dist(p, line[i - 1]);
				const Pt &a = line[i ? i - 1 : 0], &b = line[std::min(i + 1, line.size() - 1)];
				const V2 d = norm(b.x - a.x, b.y - a.y);
				const Flat *F = roads.at(p.x + d.y * TOUCH, p.y - d.x * TOUCH, p.h);
				if (!F) F = roads.at(p.x + d.y * TOUCH * 3, p.y - d.x * TOUCH * 3, p.h);
				rise = jmax(rise, F ? p.h - F->at(p.x, p.y) : 0);
			}
			if (L < 0.15 || rise < 0.05) continue;
			Pts low = line;
			for (Pt &p : low) p.h -= rise;
			if (o.curbstones) kerb(g.ms, low, rise, -1, open[s].f);
			else g.ms.get("curb").wall(low, heights(low, rise), heights(low), -1, open[s].f);
		}
	}

	// ---------- crossings ----------
	for (MeshBuf &m : g.ms.all) if (m.group == "crossing") rework(m, [&](int f, std::vector<Poly> &pieces) {
		(void)f;
		std::vector<Poly> on;
		const double whole = std::fabs(plan_area(pieces[0]));
		roads.subtract(pieces, &on);
		double A = 0;
		for (const Poly &q : on) A += std::fabs(plan_area(q));
		if (A > whole * 0.995) return false;
		pieces = std::move(on);
		return true;
	});
	for (MeshBuf &m : g.ms.all) if (Str(m.group).in({ "sidewalk", "path", "cycleway" })) walks.add(m, walk);
	std::unordered_map<int64_t, const Profile *> ends;
	for (const Edge &e : g.net.path.edges) if (e.tp.on) for (int64_t id : { e.a, e.b }) { const Profile *&p = ends[id]; if (!p || e.prof.raise > p->raise) p = &e.prof; }
	std::vector<Drop> drops;
	MeshSet fresh;
	auto run = [&](const Pts &pts, double wide, int64_t way, const Tags *tags) {
		const Cum cum = cumulative(pts);
		const double L = cum.back(), STEP = 0.2;
		if (L < 1) return;
		const int n = int(std::ceil(L / STEP));
		std::vector<const Flat *> on;
		for (int i = 0; i <= n; i++) { const PtS q = point_at(pts, cum, L * i / n); on.push_back(roads.at(q.x, q.y, q.h, 1.5)); }
		int first = 0, last = n;
		while (first <= n && !on[size_t(first)]) first++;
		while (last >= 0 && !on[size_t(last)]) last--;
		if (first > last) return;
		for (int i = 0; i <= n;) {
			if (on[size_t(i)]) { i++; continue; }
			int k = i;
			while (k < n && !on[size_t(k + 1)]) k++;
			const bool head = i == 0, tail = k == n;
			const double s0 = head ? 0 : L * (i - 1) / n, s1 = tail ? L : L * (k + 1) / n;
			const Flat *before = head ? nullptr : on[size_t(i - 1)], *after = tail ? nullptr : on[size_t(k + 1)];
			i = k + 1;
			for (int e = 0; e < 2; e++) if (const Flat *F = e ? after : before) {
				const PtS q = point_at(pts, cum, e ? s1 : s0), r = point_at(pts, cum, e ? jmax(0, s1 - 1) : jmin(L, s0 + 1));
				drops.push_back({ q.x, q.y, wide, norm(r.x - q.x, r.y - q.y), F });
			}
			if (s1 - s0 < 0.4 || s1 - s0 > (head || tail ? 12 : 16)) continue;
			const Profile *to = nullptr;
			if (head || tail) { auto it = ends.find(head ? pts.front().id : pts.back().id); if (it == ends.end()) continue; to = it->second; }
			Pts line = slice(pts, cum, s0, s1);
			const Cum lc = cumulative(line);
			// Ends of ramps need points of their own.
			std::vector<double> marks{ 0, lc.back() };
			for (double s : lc) marks.push_back(s);
			if (lc.back() > DEEP) marks.push_back(head ? lc.back() - DEEP : DEEP);
			std::sort(marks.begin(), marks.end());
			Pts P;
			for (double s : marks) { const PtS q = point_at(line, lc, s); if (P.empty() || dist(q, P.back()) > 0.05) P.push_back(q); }
			if (P.size() < 2) continue;
			const Cum pc = cumulative(P);
			for (size_t j = 0; j < P.size(); j++) {
				const double left = pc[j], right = pc.back() - pc[j], road = jmin(before ? left : INF, after ? right : INF);
				const Flat *F = before && (!after || left < right) ? before : after;
				const double high = to ? to->raise : 0.02;
				P[j].h = F->at(P[j].x, P[j].y) + 0.02 + jmax(0, high - 0.02) * jmin(1, road / DEEP);
			}
			const Frames fr = frames(P);
			const int f = g.feat("path", "crossing", way, tags);
			const std::string mat = to ? to->material : "sidewalk";
			const Pts A = offset_pts(P, fr, wide / 2), B = offset_pts(P, fr, -wide / 2);
			MeshBuf &m = fresh.get(to ? to->group : "sidewalk", mat);
			m.strip(A, B, f, [&](int j) { return Span(wide / 2, pc[size_t(j)]); }, [&](int j) { return Span(-wide / 2, pc[size_t(j)]); });
			m.wall(A, heights(A), heights(A, -0.2), 1, f); m.wall(B, heights(B), heights(B, -0.2), -1, f);
		}
	};
	for (const Crossing &c : g.net.crossings) if (!c.bridge && c.layer == 0) { const Pts pts = dedupe(c.pts); if (pts.size() > 1) run(pts, jmax(1.5, jmin(3, c.width)), c.way->id, &c.way->tags); }
	for (const CrossingNode &c : g.net.crossing_nodes) {
		const double nx = -c.ty, ny = c.tx, ext = c.hw + 1;
		run({ pt(c.x - nx * ext, c.y - ny * ext, c.h), pt(c.x, c.y, c.h), pt(c.x + nx * ext, c.y + ny * ext, c.h) }, 3, 0, c.tags);
	}

	// ---------- lowered kerbs ----------
	if (!drops.empty()) {
		SegmentGrid<int> near(8);
		for (size_t i = 0; i < drops.size(); i++) near.insert(pt(drops[i].x, drops[i].y), pt(drops[i].x, drops[i].y), int(i));
		for (MeshBuf &m : g.ms.all) {
			if (!Str(m.group).in({ "sidewalk", "path", "cycleway", "curb" })) continue;
			rework(m, [&](int f, std::vector<Poly> &pieces) {
				if (!walk(f)) return false;
				double x0 = INF, x1 = -INF, y0 = INF, y1 = -INF, top = -INF;
				for (const P5 &p : pieces[0]) { x0 = jmin(x0, p.x); x1 = jmax(x1, p.x); y0 = jmin(y0, p.y); y1 = jmax(y1, p.y); top = jmax(top, p.h); }
				std::vector<int> here;
				for (auto *it : near.query((x0 + x1) / 2, (y0 + y1) / 2, jmax(x1 - x0, y1 - y0) / 2 + 3)) {
					const Drop &d = drops[size_t(it->data)];
					const double R = d.wide / 2 + SIDE + DEEP;
					if (d.x < x0 - R || d.x > x1 + R || d.y < y0 - R || d.y > y1 + R || std::fabs(top - d.road->at((x0 + x1) / 2, (y0 + y1) / 2)) > 1.5) continue;
					double most = -INF, l = INF, r = -INF, lv = INF;
					for (const P5 &p : pieces[0]) { const double u = (p.x - d.x) * -d.t.y + (p.y - d.y) * d.t.x, v = (p.x - d.x) * d.t.x + (p.y - d.y) * d.t.y; most = jmax(most, v); lv = jmin(lv, v); l = jmin(l, u); r = jmax(r, u); }
					if (lv > DEEP || most < -DEEP || r < -d.wide / 2 - SIDE || l > d.wide / 2 + SIDE) continue;
					here.push_back(it->data);
				}
				if (here.empty()) return false;
				std::sort(here.begin(), here.end());
				Poly in, out;
				for (int i : here) {
					const Drop &d = drops[size_t(i)];
					const V2 n{ -d.t.y, d.t.x };
					auto cut = [&](double u, double v, V2 dir) {
						const V2 a{ d.x + n.x * u + d.t.x * v, d.y + n.y * u + d.t.y * v }, b{ a.x + dir.x, a.y + dir.y };
						std::vector<Poly> next;
						for (const Poly &q : pieces) { split(q, a, b, in, out); if (!in.empty()) next.push_back(in); if (!out.empty()) next.push_back(out); if (in.empty() && out.empty()) next.push_back(q); }
						pieces = std::move(next);
					};
					for (double u : { -d.wide / 2 - SIDE, -d.wide / 2, d.wide / 2, d.wide / 2 + SIDE }) cut(u, 0, d.t);
					cut(0, 0, n); cut(0, DEEP, n);
				}
				for (Poly &q : pieces) for (P5 &p : q) {
					double w = 0;
					for (int i : here) {
						const Drop &d = drops[size_t(i)];
						const double up = p.h - d.road->at(p.x, p.y), v = (p.x - d.x) * d.t.x + (p.y - d.y) * d.t.y;
						if (up > 0.05 && up < 0.35 && v > -DEEP) w = jmax(w, lowered(d, p.x, p.y) * jmin(FLUSH, up - 0.02));
					}
					p.h -= w;
				}
				return true;
			});
		}
	}
	// New paving, where there is none yet.
	for (MeshBuf &m : fresh.all) {
		rework(m, [&](int, std::vector<Poly> &pieces) { const bool a = roads.subtract(pieces, nullptr), b = walks.subtract(pieces, nullptr); return a || b; });
		MeshBuf &to = g.ms.get(m.group, m.material);
		for (size_t t = 0; t < m.tri.size(); t++) put(to, poly_of(m, t), m.tri[t]);
	}
}
} // namespace osmcore::gen
