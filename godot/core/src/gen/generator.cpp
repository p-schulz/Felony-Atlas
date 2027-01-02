// The main pass (generator.js): junctions, streets, paths, crossings and squares become
// meshes, then the other parts add rails, buildings, ground, landscape, signs and traffic.
#include "region.h"
#include "../util/json.h"

namespace osmcore::gen {

int Gen::feat(std::string kind, std::string cls, int64_t way, const Tags *tags) {
	Feature f;
	f.kind = std::move(kind); f.cls = std::move(cls); f.way = way;
	f.passage = tags && ((*tags)["tunnel"] == "building_passage" || (*tags)["covered"].in({ "yes", "arcade", "colonnade" }));
	features.push_back(std::move(f));
	return int(features.size()) - 1;
}

namespace {
constexpr double DECK = 1.0;                    // bridge deck thickness (skirt depth)
constexpr double MAX_TRIM = 40;                 // most an edge is cut back from a junction centre
constexpr double CONTROL_RANGE = 40;            // stop and signal nodes this close belong to a junction's approach
// Sub-centimetre lift by road rank, so that coplanar overlaps do not flicker.
double rank_lift(const Profile &p) { return road_rank(p.cls) * 0.0005; }
double track_w(const Cyc &q) { return q.on && !q.lane ? q.width : 0; }
double lane_w(const Cyc &q) { return q.on && q.lane ? q.width : 0; }
bool lifted(const Pt &q) { return q.lift > 0.3 || is_deck(q); }
template <class F>
bool some(const Pts &P, F f) { for (const Pt &q : P) if (f(q)) return true; return false; }

std::vector<double> neg(const std::vector<double> &v) { std::vector<double> o; for (double x : v) o.push_back(-x); return o; }

// Median split for acute corners: along the leaving polyline PA, the boundary on one side
// (+1 left, -1 right) is limited to its share of the distance to PB's centreline.
Squeeze squeeze_profile(const Pts &PA, const Pts &PB, int side, double wA, double wB, double swA, double swB, bool apart = false) {
	const Cum cum = cumulative(PA);
	const double LA = cum.back();
	Squeeze q{ false, {}, {}, INF, INF };
	int over = 0;
	for (double sl = 0; sl <= jmin(LA, 250); sl += 1) {
		const PtS p = point_at(PA, cum, jmax(sl, 0.25));
		const Pt &a = PA[p.seg], &b = PA[p.seg + 1];
		const V2 t = norm(b.x - a.x, b.y - a.y), n{ -t.y * side, t.x * side };
		double d = INF;
		if (sl == 0 && !apart) d = 0;
		else for (size_t k = 0; k + 1 < PB.size(); k++) {
			const Pt &c = PB[k], &e = PB[k + 1];
			const double ex = e.x - c.x, ey = e.y - c.y, den = n.x * ey - n.y * ex;
			if (std::fabs(den) < 1e-12) continue;
			const double qx = c.x - p.x, qy = c.y - p.y, tau = (qx * ey - qy * ex) / den, u = (qx * n.y - qy * n.x) / den;
			if (tau > 0 && u >= -1e-9 && u <= 1 + 1e-9 && tau < d) d = tau;
		}
		const double o = jmin(wA, (d * wA) / (wA + wB));
		q.s.push_back(sl); q.off.push_back(o);
		// First arclength from which the condition holds for the rest of the sampled range.
		if (o < wA - 1e-6) q.s_free = INF; else if (q.s_free == INF) q.s_free = sl;
		if (d < wA + wB + swA + swB + 0.5) q.s_free_sw = INF; else if (q.s_free_sw == INF) q.s_free_sw = sl;
		if (q.s_free != INF && q.s_free_sw != INF) { if (++over > 3) break; } else over = 0;
	}
	q.s_free_sw = jmax(q.s_free_sw, q.s_free);
	return q;
}
// The other side of such a corner. A turning lane starts on the centre line of the street it leaves and
// takes half of the ground between them with it, but it is narrow: until it has really left, it reaches
// as far as the edge of that street did. PX: the narrow one, leaving; PY: the wide one, `reach` wide
// towards X; hw: half of X on the far side; side: where Y lies (+1 left).
Squeeze flare_profile(const Pts &PX, const Pts &PY, int side, double hw, double reach) {
	const Cum cum = cumulative(PX);
	const double most = jmin(70, cum.back() - 0.5), fade = jmin(18, most / 2);
	Squeeze q{ false, {}, {}, 0, 0 };
	for (double sl = 0; sl <= most; sl += 1) {
		const PtS p = point_at(PX, cum, jmax(sl, 0.25));
		const Pt &a = PX[p.seg], &b = PX[p.seg + 1];
		const V2 t = norm(b.x - a.x, b.y - a.y), n{ -t.y * side, t.x * side };
		double d = INF, cs = 1;
		if (sl == 0) d = 0;
		else for (size_t k = 0; k + 1 < PY.size(); k++) {
			const Pt &c = PY[k], &e = PY[k + 1];
			const double ex = e.x - c.x, ey = e.y - c.y, den = n.x * ey - n.y * ex;
			if (std::fabs(den) < 1e-12) continue;
			const double qx = c.x - p.x, qy = c.y - p.y, tau = (qx * ey - qy * ex) / den, u = (qx * n.y - qy * n.x) / den;
			if (tau > 0 && u >= -1e-9 && u <= 1 + 1e-9 && tau < d) { d = tau; cs = jmax(0.45, std::fabs(ex * t.x + ey * t.y) / jmax(jhypot(ex, ey), 1e-9)); }
		}
		const double need = jmin(reach / cs - d, hw + 14), off = hw + jmax(0, need - hw) * jmin(1, (most - sl) / jmax(fade, 1));
		q.s.push_back(sl); q.off.push_back(off);
		if (off <= hw + 1e-6) break;
	}
	return q;
}
Pts with_heights(const Pts &arc, double h0, double h1) {
	Pts out;
	const int n = int(arc.size());
	for (int k = 0; k < n; k++) out.push_back(pt(arc[k].x, arc[k].y, n > 1 ? h0 + ((h1 - h0) * k) / (n - 1) : (h0 + h1) / 2));
	return out;
}
// Drops corner arc points that overshoot the actual edge caps (curved edges).
Pts trim_arc(const Junction &J, const Pts &arc, const Pt &ci, V2 di, const Pt &cj, V2 dj) {
	auto along = [&](const Pt &q, V2 d) { return (q.x - J.x) * d.x + (q.y - J.y) * d.y; };
	const double li = along(ci, di) + 0.01, lj = along(cj, dj) + 0.01;
	Pts out;
	for (const Pt &q : arc) if (along(q, di) <= li && along(q, dj) <= lj) out.push_back(q);
	return out;
}
void close_ring(Pts &poly) { if (poly.size() > 2 && dist(poly.front(), poly.back()) < 0.005) poly.pop_back(); }
double hashF(int a, int b) {
	int32_t x = imul(a, int32_t(0x9e3779b1)) ^ imul(b, int32_t(0x85ebca6b));
	x = imul(x ^ shr(x, 15), 0x2c1b3c6d);
	return double(uint32_t(x ^ shr(x, 13))) / 4294967296.0;
}
const char *district_of(Str u) {
	if (u == "residential") return "residential";
	if (u.in({ "commercial", "retail", "civic", "education" })) return "commercial";
	return u.in({ "industrial", "railway", "military" }) ? "industrial" : "";
}

// Height of the nearest graded way within 25 m (lifted decks excluded), else the terrain.
// road_surface: include the rank lift of the carriageway (flush rails sit on top of it).
HeightFn surface_lookup(std::initializer_list<const Graph *> graphs, const HeightGrid *terrain, bool road_surface = false) {
	auto grid = std::make_shared<SegmentGrid<double>>(30);
	auto street = [](const Pt &q) { Pt p = q; p.h += p.sink; return p; };
	for (const Graph *g : graphs) for (const Edge &e : g->edges) if (!e.prof.tunnel) for (size_t k = 0; k + 1 < e.pts.size(); k++) if (!(e.pts[k].lift > 0.3 || e.pts[k + 1].lift > 0.3)) grid->insert(street(e.pts[k]), street(e.pts[k + 1]), road_surface ? rank_lift(e.prof) : 0);
	return [grid, terrain](double x, double y) {
		double best = INF, h = terrain ? terrain->sample(x, y) : 0;
		for (auto *it : grid->query(x, y, 25)) {
			const Near c = closest_on_segment(x, y, it->a, it->b);
			const double d = jhypot(c.x - x, c.y - y);
			if (d < best && d < 25) { best = d; h = it->a.h + (it->b.h - it->a.h) * c.t + it->data; }
		}
		return h;
	};
}
// Top surface for things on the street side: carriageway, sidewalk (plus curb), path, else ground.
HeightFn top_surface(const Net &net, const Ground &ground, double hc) {
	struct Ref { const Profile *p; bool road; };
	auto grid = std::make_shared<SegmentGrid<Ref>>(20);
	for (const Edge &e : net.road.edges) if (!e.prof.tunnel) for (size_t k = 0; k + 1 < e.pts.size(); k++) grid->insert(e.pts[k], e.pts[k + 1], { &e.prof, true });
	for (const Edge &e : net.path.edges) for (size_t k = 0; k + 1 < e.pts.size(); k++) grid->insert(e.pts[k], e.pts[k + 1], { &e.prof, false });
	return [grid, &ground, hc](double x, double y) {
		double best = INF, h = ground.sample(x, y);
		if (ground.mounds) h = jmax(h, ground.mounds->sample(x, y));
		for (auto *it : grid->query(x, y, 15)) {
			const Near c = closest_on_segment(x, y, it->a, it->b);
			const double d = jhypot(c.x - x, c.y - y), sh = it->a.h + (it->b.h - it->a.h) * c.t;
			const Profile &p = *it->data.p;
			double top;
			if (it->data.road) {
				const bool left = (it->b.x - it->a.x) * (y - it->a.y) - (it->b.y - it->a.y) * (x - it->a.x) > 0;
				const double hw = left ? p.hwL : p.hwR;
				const Walk &sw = left ? p.left : p.right;
				if (d <= hw) top = sh; else if (sw.has && d <= hw + sw.width + 0.3) top = sh + hc; else continue;
			} else if (d <= p.width / 2 + 0.2) top = sh + p.raise; else continue;
			if (d < best) { best = d; h = top; }
		}
		return h;
	};
}

} // namespace
Extent2 zone_widths(const Profile &p) { return { (p.left.has ? p.left.width : 0) + track_w(p.cycL), (p.right.has ? p.right.width : 0) + track_w(p.cycR) }; }
namespace {
struct Main {
	Gen &g;
	Net &net = g.net;
	const Options &o = g.o;
	MeshSet &ms = g.ms;
	Graph &road = net.road, &path = net.path;
	const double hc = o.curb_height, foot = net.terrain ? WALL_FOOT : 0;    // walls reach below the conformed ground
	std::unordered_set<int64_t> zebra;
	HeightFn lookup;
	std::unique_ptr<PierGrid> pier_grid;

	// Pier footing: the lower of terrain and the graded way nearby (cuttings).
	double ground_at(double x, double y, double sink) {
		if (!lookup) lookup = surface_lookup({ &road, &path }, net.terrain);
		return jmin(net.terrain ? net.terrain->sample(x, y) : 0, lookup(x, y)) - sink;
	}
	HeightFn footing(double sink) { return [this, sink](double x, double y) { return ground_at(x, y, sink); }; }
	PierGrid &obstacles() { return pier_obstacles(g, pier_grid); }
	static End &end_of(Graph &gr, const Edge &e, bool at_start) {
		Junction &j = *gr.junctions.find(at_start ? e.a : e.b);
		for (End &x : j.ends) if (x.edge == &e && x.at_start == at_start) return x;
		return j.ends[0];
	}

	// Junctions have no direction for the joints between slabs to follow.
	static std::string between_slabs(const std::string &m) { return m == "road_motorway" ? "road_concrete" : m; }
	// Where two streets part: j leaves to the left of i, seen from their junction.
	struct Fork { End i, j; };
	std::vector<Fork> forks;
	// The tip between them is asphalt, until there is room for something else.
	void fork_tip(const Fork &k) {
		const Edge &ei = *k.i.edge, &ej = *k.j.edge;
		const Trimmed &A = ei.tp, &B = ej.tp;
		if (!A.on || !B.on) return;
		const bool wi = (k.i.at_start ? ei.prof.left : ei.prof.right).has, wj = (k.j.at_start ? ej.prof.right : ej.prof.left).has;
		const std::vector<uint8_t> &oi = k.i.at_start ? A.swL : A.swR, &oj = k.j.at_start ? B.swR : B.swL;
		auto paved = [](const std::vector<uint8_t> &ok, const Cum &cum, bool start, double s) {
			const double at = start ? s : cum.back() - s;
			size_t i = 0;
			while (i + 1 < cum.size() && cum[i + 1] < at) i++;
			return ok[i] || ok[std::min(i + 1, ok.size() - 1)];
		};
		const std::vector<double> &a = k.i.at_start ? A.bL : A.bR, &b = k.j.at_start ? B.bR : B.bL;
		auto leaving = [](const Trimmed &T, const std::vector<double> &w, double side) {
			std::vector<double> v;
			for (double x : w) v.push_back(side * x);
			return offset_pts(T.P, T.fr, v);
		};
		Pts P = leaving(A, a, k.i.at_start ? 1 : -1), Q = leaving(B, b, k.j.at_start ? -1 : 1);
		if (!k.i.at_start) std::reverse(P.begin(), P.end());
		if (!k.j.at_start) std::reverse(Q.begin(), Q.end());
		Pts L, R;
		const Cum cp = cumulative(P);
		for (double s = 0; s <= jmin(cp.back(), 60); s += 1) {
			if (wi && paved(oi, A.cum, k.i.at_start, s)) break;
			if (wj && paved(oj, B.cum, k.j.at_start, s)) break;
			const PtS p = point_at(P, cp, s);
			double best = 6;
			Pt q;
			for (size_t m = 0; m + 1 < Q.size(); m++) {
				const Near c = closest_on_segment(p.x, p.y, Q[m], Q[m + 1]);
				const double d = jhypot(c.x - p.x, c.y - p.y);
				if (d < best) { best = d; q = pt(c.x, c.y, Q[m].h + (Q[m + 1].h - Q[m].h) * c.t); }
			}
			const Pt &u = P[size_t(p.seg)], &w = P[size_t(std::min(p.seg + 1, int(P.size()) - 1))];
			const bool apart = best < 6 && (w.x - u.x) * (q.y - p.y) - (w.y - u.y) * (q.x - p.x) > 0;       // Q lies to the left
			if (best > 4 || std::fabs(q.h - p.h) > 0.4) break;
			if (!apart) { if (best < 0.3) { L.clear(); R.clear(); L.push_back(pt(p.x, p.y, p.h)); R.push_back(pt(p.x, p.y, p.h)); } continue; }
			R.push_back(pt(p.x, p.y, p.h)); L.push_back(q);
		}
		if (L.size() < 2) return;
		const int f = g.feat("junction", "", ei.way_ids[0]);
		ms.get("junction", between_slabs(ei.road_mat)).strip(L, R, f, [&](int i) { return Span(L[i].x, L[i].y); }, [&](int i) { return Span(R[i].x, R[i].y); });
	}

	// ---------- junction solving ----------
	static V2 dir_at(const Edge &e, bool at_start, double s0) {
		const double s = jmin(e.L * 0.5, s0);
		const Pt &J = at_start ? e.pts.front() : e.pts.back();
		const PtS q = point_at(e.pts, e.cum, at_start ? s : e.L - s);
		return norm(q.x - J.x, q.y - J.y);
	}
	void solve(Graph &gr, bool is_path) {
		std::vector<const Edge *> inner;
		for (const Edge &e : gr.edges) if (e.inner) inner.push_back(&e);
		for (auto &[id, j] : gr.junctions) {
			const size_t n = j.ends.size();
			if (n < 2 || (is_path && net.road_info.has(id))) continue;
			std::vector<EndDesc> desc;
			for (const End &end : j.ends) {
				const Edge &e = *end.edge;
				const Profile &p = e.prof;
				const Junction &other = *gr.junctions.find(end.at_start ? e.b : e.a);
				const bool other_j = other.ends.size() >= 2 && !(is_path && net.road_info.has(other.id));
				const Extent2 z = zone_widths(p);
				EndDesc d;
				d.dir = dir_at(e, end.at_start, 6);
				// Left and right as seen walking away from the junction.
				d.hwL = end.at_start ? p.hwL : p.hwR; d.hwR = end.at_start ? p.hwR : p.hwL;
				d.r = is_path ? jmin(1.0, p.width * 0.4) : p.curb_radius;
				d.swL = is_path ? 0 : end.at_start ? z.l : z.r; d.swR = is_path ? 0 : end.at_start ? z.r : z.l;
				d.max_trim = jmin(MAX_TRIM, e.L * (e.a == e.b ? 0.45 : other_j ? 0.48 : 0.9));
				d.min_trim = 0; d.len = e.L;
				d.at = { (end.at_start ? e.pts.front() : e.pts.back()).x, (end.at_start ? e.pts.front() : e.pts.back()).y };
				desc.push_back(d);
			}
			if (n == 2) {
				const double dw = jmax(std::fabs(desc[0].hwL - desc[1].hwR), std::fabs(desc[0].hwR - desc[1].hwL));
				// Beyond the web edition the change takes longer.
				const bool slow = o.clean_streets && !is_path && dw > 0.4 && !j.ends[0].edge->prof.tunnel && !j.ends[1].edge->prof.tunnel;
				desc[0].min_trim = desc[1].min_trim = jmin(jmin(slow ? jmax(0.3 + dw * 2, jmin(jmin(12, 0.3 + dw * 5), 0.2 * jmin(j.ends[0].edge->L, j.ends[1].edge->L))) : 0.3 + dw * 2, desc[0].max_trim), desc[1].max_trim);
			} else for (EndDesc &d : desc) d.min_trim = jmin(0.5, d.max_trim);
			// A street that went into the junction needs its width there, such as a gap in a median.
			if (j.merged) for (EndDesc &d : desc) for (const Edge *e : inner) for (bool start : { true, false }) {
				const Pt &q = start ? e->pts.front() : e->pts.back();
				if (jhypot(q.x - d.at.x, q.y - d.at.y) > 0.5) continue;
				const V2 u = dir_at(*e, start, 6);
				d.min_trim = jmax(d.min_trim, jmin(d.max_trim, e->prof.width / 2 / jmax(0.5, std::fabs(u.x * d.dir.y - u.y * d.dir.x)) + 1));
			}
			// Second pass: re-aim each end at the point where it will actually be cut.
			auto solved = [&] { return j.merged ? solve_merged(j.x, j.y, desc) : solve_junction(j.x, j.y, desc); };
			const Solution s0 = solved();
			for (size_t i = 0; i < n; i++) desc[i].dir = dir_at(*j.ends[i].edge, j.ends[i].at_start, jmax(3, s0.trims[i]));
			j.sol = solved();
			j.desc = desc;
			j.solved = true;
			for (size_t i = 0; i < n; i++) { End &x = j.ends[i]; x.trim = j.sol.trims[i]; x.contL = x.contR = false; x.dir = desc[i].dir; x.solved = true; }
			// Nearly straight on is no fork, however short the pieces are.
			if (o.turn_lanes && !is_path) for (Corner &c : j.sol.corners) if (c.type == Corner::Median && c.phi > 2.3) { c.type = Corner::Direct; if (desc[c.i].swL > 0 && desc[c.j].swR > 0) { c.joint = true; c.wa = desc[c.i].swL; c.wb = desc[c.j].swR; } }
			// No room for a round outer edge: the pavement still goes round the corner.
			if (o.clean_streets && !is_path) for (Corner &c : j.sol.corners) if (c.type == Corner::Fillet && !c.sidewalk && !c.joint && desc[c.i].swL > 0 && desc[c.j].swR > 0) { c.joint = true; c.wa = desc[c.i].swL; c.wb = desc[c.j].swR; }
			for (const Corner &c : j.sol.corners) {
				End &ei = j.ends[c.i], &ej = j.ends[c.j];
				if (c.sidewalk || c.joint) { ei.contL = true; ej.contR = true; }
				if (c.type != Corner::Median) continue;
				// Acute corner: both carriageways share the median between their centrelines.
				auto leaving = [](const End &x) { Pts p = x.edge->pts; if (!x.at_start) std::reverse(p.begin(), p.end()); return p; };
				const EndDesc &di = desc[c.i], &dj = desc[c.j];
				const Pts A = leaving(ei), B = leaving(ej);
				Squeeze qi = squeeze_profile(A, B, 1, di.hwL, dj.hwR, di.swL, dj.swR, j.merged), qj = squeeze_profile(B, A, -1, dj.hwR, di.hwL, dj.swR, di.swL, j.merged);
				qi.from_start = ei.at_start; qj.from_start = ej.at_start;
				(ei.at_start ? ei.edge->squeezeL : ei.edge->squeezeR).push_back(std::move(qi));
				(ej.at_start ? ej.edge->squeezeR : ej.edge->squeezeL).push_back(std::move(qj));
				if (o.turn_lanes && !is_path && !ei.edge->prof.tunnel && !ej.edge->prof.tunnel) forks.push_back({ ei, ej });
				if (!o.turn_lanes || is_path || n < 3 || j.merged || ei.edge->prof.tunnel || ej.edge->prof.tunnel) continue;
				// Which one is the turning lane, and does the street go on straight across from it?
				for (int narrow : { c.j, c.i }) {
					const bool right = narrow == c.j;                // Y lies on its right, seen leaving
					const int wide = right ? c.i : c.j;
					const EndDesc &X = desc[size_t(narrow)], &Y = desc[size_t(wide)];
					for (Corner &k : j.sol.corners) {
						if ((right ? k.i : k.j) != narrow || k.type == Corner::Median || k.phi + c.phi < 2.6 || k.phi + c.phi > 3.8 || k.phi < 1.9) continue;
						const int next = right ? k.j : k.i;
						if (next == wide || j.ends[size_t(next)].edge->prof.tunnel) continue;
						const double far = right ? X.hwL : X.hwR, reach = jmax(right ? Y.hwL : Y.hwR, right ? desc[size_t(next)].hwR : desc[size_t(next)].hwL);
						Squeeze q = flare_profile(right ? B : A, right ? A : B, right ? -1 : 1, far, reach);
						const size_t cut = size_t(j.sol.trims[size_t(narrow)]);
						if (q.s.size() < 3 || cut + 1 >= q.s.size() || q.off[cut] < far + 0.05) continue;
						End &x = j.ends[size_t(narrow)];
						q.from_start = x.at_start;
						(right == x.at_start ? x.edge->flareL : x.edge->flareR).push_back(std::move(q));
						if (k.type == Corner::Fillet) { k.type = Corner::Direct; k.arc.clear(); k.outer.clear(); k.has_outer = false; if (k.sidewalk) { k.sidewalk = false; k.joint = true; } }
					}
				}
			}
		}
	}

	// Edge polyline between trims, with extra vertices inside squeeze zones, the boundary
	// limits per vertex and the arclength window outside all squeeze zones.
	struct Prepared { Pts P; Cum cum; std::vector<double> bL, bR; double w0, w1; std::vector<uint8_t> okL, okR; };
	Prepared prepare(const Edge &e, double tA, double tB, double lift) {
		Prepared G;
		Pts P = slice(e.pts, e.cum, tA, e.L - tB);
		std::vector<double> extra;
		for (auto *side : { &e.squeezeL, &e.squeezeR, &e.flareL, &e.flareR }) for (const Squeeze &q : *side) for (double sl : q.s) {
			const double s = q.from_start ? sl : e.L - sl;
			if (s > tA + 0.05 && s < e.L - tB - 0.05) extra.push_back(s - tA);
		}
		if (!extra.empty()) {
			const Cum cum0 = cumulative(P);
			std::unordered_set<std::string> at;
			for (double v : cum0) at.insert(to_fixed(v, 3));
			std::vector<double> marks = cum0;
			for (double v : extra) if (!at.count(to_fixed(v, 3))) marks.push_back(v);
			std::stable_sort(marks.begin(), marks.end());
			Pts Q;
			for (double v : marks) Q.push_back(point_at(P, cum0, v));
			P = dedupe(Q, 0.02);
		}
		for (const Pt &q : P) { Pt p = pt(q.x, q.y, q.h + lift); p.lift = q.lift; p.bridge = q.bridge; p.sink = q.sink; G.P.push_back(p); }
		G.cum = cumulative(G.P);
		auto limit = [&](const std::vector<Squeeze> &side, double base) {
			std::vector<double> out;
			for (double c : G.cum) {
				const double sE = tA + c;
				double b = base;
				for (const Squeeze &q : side) {
					const double sl = q.from_start ? sE : e.L - sE;
					if (sl >= q.s.back()) continue;
					const int k = int(jmin(std::floor(sl), double(q.s.size()) - 2));
					const double f = jmax(0, jmin(1, sl - q.s[k]));
					b = jmin(b, q.off[k] + (q.off[k + 1] - q.off[k]) * f);
				}
				out.push_back(b);
			}
			return out;
		};
		G.bL = limit(e.squeezeL, e.prof.hwL); G.bR = limit(e.squeezeR, e.prof.hwR);
		for (auto [side, b] : { std::pair(&e.flareL, &G.bL), std::pair(&e.flareR, &G.bR) }) for (const Squeeze &q : *side) for (size_t i = 0; i < b->size(); i++) {
			const double sl = q.from_start ? tA + G.cum[i] : e.L - tA - G.cum[i];
			if (sl >= q.s.back()) continue;
			const int k = int(jmin(std::floor(jmax(sl, 0)), double(q.s.size()) - 2));
			(*b)[i] = jmax((*b)[i], q.off[k] + (q.off[k + 1] - q.off[k]) * jmax(0, jmin(1, sl - q.s[k])));
		}
		// Window where both sides are at full width (markings live here).
		double w0 = tA, w1 = e.L - tB;
		for (auto *side : { &e.squeezeL, &e.squeezeR }) for (const Squeeze &q : *side) {
			if (q.from_start) w0 = jmax(w0, jmin(q.s_free, e.L)); else w1 = jmin(w1, e.L - jmin(q.s_free, e.L));
		}
		for (auto *side : { &e.flareL, &e.flareR }) for (const Squeeze &q : *side) if (q.from_start) w0 = jmax(w0, q.s.back()); else w1 = jmin(w1, e.L - q.s.back());
		G.w0 = w0 - tA; G.w1 = w1 - tA;
		auto sw_ok = [&](const std::vector<Squeeze> &side) {
			std::vector<uint8_t> out;
			for (double c : G.cum) { const double sE = tA + c; bool ok = true; for (const Squeeze &q : side) ok = ok && (q.from_start ? sE : e.L - sE) >= q.s_free_sw - 1e-6; out.push_back(ok); }
			return out;
		};
		G.okL = sw_ok(e.squeezeL); G.okR = sw_ok(e.squeezeR);
		return G;
	}

	// ---------- road edges ----------
	void road_edge(Edge &e) {
		const Profile &p = e.prof;
		const int64_t way = e.way_ids[0];
		const int f = g.feat("road", p.cls, way, &e.way->tags);
		End &endA = end_of(road, e, true), &endB = end_of(road, e, false);
		double tA = endA.trim, tB = endB.trim;
		if (tA + tB > e.L - 0.02) { const double k = (e.L - 0.02) / jmax(tA + tB, 1e-9); tA *= k; tB *= k; }
		const Prepared G = prepare(e, tA, tB, rank_lift(p));
		const Pts &P = G.P;
		const Cum &cum = G.cum;
		const std::vector<double> &bL = G.bL, &bR = G.bR;
		if (P.size() < 2) return;
		const Frames fr = frames(P);
		const int n = int(P.size()), last = n - 1;
		// Cross-section bands from the centre out: travel lanes | cycle lane | parking | curb,
		// each clipped by the squeeze boundary.
		const double half = p.travel / 2, cLw = lane_w(p.cycL), cRw = lane_w(p.cycR);
		auto clip = [](const std::vector<double> &b, double w) { std::vector<double> v; for (double x : b) v.push_back(jmin(w, x)); return v; };
		const std::vector<double> tL = clip(bL, half), tR = clip(bR, half), kL = clip(bL, half + cLw), kR = clip(bR, half + cRw);
		const Pts Tl = offset_pts(P, fr, tL), Tr = offset_pts(P, fr, neg(tR)), Kl = cLw != 0 ? offset_pts(P, fr, kL) : Tl, Kr = cRw != 0 ? offset_pts(P, fr, neg(kR)) : Tr;
		const Pts Ol = offset_pts(P, fr, bL), Or = offset_pts(P, fr, neg(bR));
		// Wall depth below the surface: deck slab on bridges, embankment down to the ground on
		// lifted approaches, a short foot elsewhere on terrain.
		std::vector<double> depth;
		for (const Pt &q : P) depth.push_back(is_deck(q) ? BRIDGE_ROAD.depth : jmax(q.lift, foot));
		auto uv = [&](const std::vector<double> &lat, int sign) { return [&lat, sign, tA, &cum](int i) { return Span(sign * lat[i], tA + cum[i]); }; };
		// What little is left between two junctions belongs to their surface.
		auto arms = [&](int64_t id) { const Junction *J = road.junctions.find(id); return J ? J->ends.size() : 0; };
		const bool joined = o.clean_streets && cum[last] < 5 && !p.tunnel && arms(e.a) > 2 && arms(e.b) > 2;
		if (joined) ms.get("junction", between_slabs(e.road_mat)).strip(Ol, Or, f, [&](int i) { return Span(Ol[i].x, Ol[i].y); }, [&](int i) { return Span(Or[i].x, Or[i].y); });
		else if (e.road_mat == "road_motorway") {
			// Slabs: u counts lanes, 3.75 to each, whatever their width.
			auto slab = [&](const std::vector<double> &lat, int sign) { return [&, sign](int i) { return Span((sign * lat[i] + half) * 3.75 * p.lanes / p.travel, tA + cum[i]); }; };
			ms.get("road", e.road_mat).strip(Tl, Tr, f, slab(tL, 1), slab(tR, -1));
		} else ms.get("road", e.road_mat).strip(Tl, Tr, f, uv(tL, 1), uv(tR, -1));
		for (int s : { 1, -1 }) {                       // hard shoulders are asphalt
			const std::vector<double> &b = s > 0 ? bL : bR, &k = s > 0 ? kL : kR;
			if (!((s > 0 ? p.shoulderL : p.shoulderR) > 0) || p.tunnel || joined) continue;
			for (int i = 0; i < last; i++) if (jmax(b[i] - k[i], b[i + 1] - k[i + 1]) > 1e-6) {
				const Pts A{ s > 0 ? Ol[i] : Kr[i], s > 0 ? Ol[i + 1] : Kr[i + 1] }, B{ s > 0 ? Kl[i] : Or[i], s > 0 ? Kl[i + 1] : Or[i + 1] };
				const std::vector<double> &a = s > 0 ? b : k, &d = s > 0 ? k : b;
				ms.get("road", "road_shoulder").strip(A, B, f, [&](int m) { return Span(s * a[i + m], tA + cum[i + m]); }, [&](int m) { return Span(s * d[i + m], tA + cum[i + m]); });
			}
		}
		const std::string cyc_mat = g.region && !g.region->cycle.empty() ? g.region->cycle : g.style.coloured_cycle ? "cycleway" : e.road_mat;
		if (cLw != 0 && !joined) ms.get("cycleway", cyc_mat).strip(Kl, Tl, f, uv(kL, 1), uv(tL, 1));
		if (cRw != 0 && !joined) ms.get("cycleway", cyc_mat).strip(Tr, Kr, f, uv(tR, -1), uv(kR, -1));
		if (p.tunnel) { ms.get("road", e.road_mat).strip(Ol, Kl, f, uv(bL, 1), uv(kL, 1)); ms.get("road", e.road_mat).strip(Kr, Or, f, uv(kR, -1), uv(bR, -1)); }
		// What it is wider than its lanes where it leaves a street.
		for (int s : { 1, -1 }) {
			const std::vector<double> &b = s > 0 ? bL : bR;
			if ((s > 0 ? e.flareL : e.flareR).empty() || joined || (s > 0 ? p.parkL : p.parkR).on || p.tunnel || (s > 0 ? p.shoulderL : p.shoulderR) > 0) continue;
			for (int i = 0; i < last; i++) if (jmax(b[i], b[i + 1]) > (s > 0 ? p.hwL : p.hwR) + 1e-6) {
				const Pts A{ s > 0 ? Ol[i] : Kr[i], s > 0 ? Ol[i + 1] : Kr[i + 1] }, B{ s > 0 ? Kl[i] : Or[i], s > 0 ? Kl[i + 1] : Or[i + 1] };
				const std::vector<double> &a = s > 0 ? b : kR, &d = s > 0 ? kL : b;
				ms.get("road", e.road_mat).strip(A, B, f, [&](int m) { return Span(s * a[i + m], tA + cum[i + m]); }, [&](int m) { return Span(s * d[i + m], tA + cum[i + m]); });
			}
		}
		if (p.parkL.on && !joined) ms.get("parking", e.road_mat).strip(Ol, Kl, f, uv(bL, 1), uv(kL, 1));
		if (p.parkR.on && !joined) ms.get("parking", e.road_mat).strip(Kr, Or, f, uv(kR, -1), uv(bR, -1));

		const Frame &F0 = fr[0], &F1 = fr[last];
		endA.cap = { true, Ol[0], Or[0], { F0.nx, F0.ny }, { F0.tx, F0.ty }, P[0].h, P[0].sink };
		endB.cap = { true, Or[last], Ol[last], { -F1.nx, -F1.ny }, { -F1.tx, -F1.ty }, P[last].h, P[last].sink };
		// Trimmed centreline and sidewalk availability for the traffic graph.
		Trimmed &T = e.tp;
		T.on = true; T.P = P; T.fr = fr; T.cum = cum; T.tA = tA; T.tB = tB; T.w0 = jmax(0, G.w0); T.w1 = jmin(cum[last], G.w1); T.bL = bL; T.bR = bR;
		for (int i = 0; i < n; i++) { T.swL.push_back(bL[i] >= p.hwL - 1e-6 && G.okL[i]); T.swR.push_back(bR[i] >= p.hwR - 1e-6 && G.okR[i]); }

		// Raised zone outside the curb: cycle track, then sidewalk, where the boundary is at
		// full width.
		for (int s : { 1, -1 }) {
			const bool L = s > 0;
			Walk sw = L ? p.left : p.right;
			// A short piece between two corners with pavement has some as well.
			if (o.clean_streets && !sw.has && !p.tunnel && cum[last] < 6 && (L ? endA.contL && endB.contR : endA.contR && endB.contL)) sw = { true, o.sidewalk_width, "between" };
			const double full = L ? p.hwL : p.hwR, tw = track_w(L ? p.cycL : p.cycR), zone = tw + (sw.has ? sw.width : 0);
			const std::vector<uint8_t> &ok = L ? T.swL : T.swR;
			const Pts &edge = L ? Ol : Or;
			std::vector<std::pair<int, int>> runs;
			if (zone > 0) for (int i = 0, a = -1; i <= n; i++) {
				if (i < n && ok[i]) { if (a < 0) a = i; }
				else if (a >= 0) { if (i - a >= 2) runs.push_back({ a, i - 1 }); a = -1; }
			}
			if (runs.empty()) {
				if (p.tunnel) continue;
				if (foot > 0 || some(P, lifted)) (some(P, lifted) ? ms.get("bridge", "bridge") : ms.get("road", e.road_mat)).wall_by(edge, [&](int i) { return edge[i].h; }, [&](int i) { return edge[i].h - depth[i]; }, s, f);
				continue;
			}
			const int fs = g.feat("sidewalk", "", way, &e.way->tags);
			MeshBuf &buf = ms.get("sidewalk", e.sw_mat);
			for (auto [i0, i1] : runs) {
				const Pts Pi(P.begin() + i0, P.begin() + i1 + 1), curb(edge.begin() + i0, edge.begin() + i1 + 1);
				const Frames Fi(fr.begin() + i0, fr.begin() + i1 + 1);
				const std::vector<double> &wide = L ? bL : bR;
				const bool flared = !(L ? e.flareL : e.flareR).empty();
				auto beside = [&, i0 = i0, i1 = i1](double w) {
					if (!flared) return offset_pts(Pi, Fi, s * (full + w));
					std::vector<double> v;
					for (int i = i0; i <= i1; i++) v.push_back(s * (jmax(full, wide[i]) + w));
					return offset_pts(Pi, Fi, v);
				};
				const Pts outer = beside(zone);
				auto raised = [&](const Pts &q) { Pts r; for (const Pt &x : q) r.push_back(up(x, hc)); return r; };
				const Pts cT = raised(curb), oT = raised(outer);
				// Paving: u = distance from the curb, v = along the street.
				auto band = [&](MeshBuf &b, const Pts &A, const Pts &B, double uA, double uB) {
					auto at = [&, i0 = i0](double u) { return [&, u, i0](int i) { return Span(u, tA + cum[i0 + i]); }; };
					if (L) b.strip(B, A, fs, at(uB), at(uA)); else b.strip(A, B, fs, at(uA), at(uB));
				};
				if (tw != 0) {
					const Pts mid = raised(beside(tw));
					band(ms.get("cycleway", "cycleway"), cT, mid, 0, tw);
					if (zone > tw) band(buf, mid, oT, 0, zone - tw);
				} else band(buf, cT, oT, 0, zone);
				if (o.decals) {
					int a = i0, b = i1;
					while (flared && a < b && wide[a] > full + 0.02) a++;
					while (flared && b > a && wide[b] > full + 0.02) b--;
					if (a < b) curb_shadow_along(ms.get("curb_shadow"), P, fr, a, b, s * full, s * 0.45, f);
				}
				if (o.curbstones) {
					kerb(ms, curb, hc, -s, fs);
					edging(ms, oT, -s, fs);
				} else ms.get("curb").wall(curb, heights(cT), heights(curb), -s, fs);
				std::vector<double> bot;
				for (size_t k = 0; k < outer.size(); k++) bot.push_back(outer[k].h - depth[i0 + k]);
				// Paving down to the road level, concrete below (deck fascia, retaining wall).
				buf.wall(outer, heights(oT), heights(outer), s, fs);
				bool deep = false;
				for (double d : depth) deep = deep || d > foot + 1e-6;
				(deep ? ms.get("bridge") : buf).wall(outer, heights(outer), bot, s, fs);
				const size_t m = curb.size() - 1;
				const Frame &S = fr[i0], &E = fr[i1];
				if (!(i0 == 0 && (L ? endA.contL : endA.contR))) buf.cap(curb[0], outer[0], cT[0].h, curb[0].h, oT[0].h, bot[0], { -S.tx, -S.ty }, fs);
				if (!(i1 == last && (L ? endB.contR : endB.contL))) buf.cap(curb[m], outer[m], cT[m].h, curb[m].h, oT[m].h, bot[m], { E.tx, E.ty }, fs);
			}
		}
		if (o.bridge_structures && !p.tunnel && some(P, lifted)) {
			const Extent2 z = zone_widths(p);
			std::vector<Extent2> ext, top;
			for (int i = 0; i < n; i++) ext.push_back({ bL[i] + (bL[i] >= p.hwL - 1e-6 ? z.l : 0), bR[i] + (bR[i] >= p.hwR - 1e-6 ? z.r : 0) });
			for (int i = 0; i < n; i++) top.push_back({ P[i].h + (ext[i].l > bL[i] ? hc : 0), P[i].h + (ext[i].r > bR[i] ? hc : 0) });
			g.decks.push_back({ P, ext, top, &BRIDGE_ROAD, f, Deck::Road, any_deck(P), e.sw_mat });
		}

		// Markings inside the full-width window. Controls are always derived (the traffic
		// graph uses them); drawn only if enabled.
		const double m0 = T.w0, m1 = T.w1;
		approach_controls(e, endA, endB);
		if (o.markings && m1 - m0 > 2 && !joined) {
			const Pts Pm = slice(P, cum, m0, m1);
			const Frames frm = frames(Pm);
			const double Lm = m1 - m0;
			Zones z;
			if (o.controls && e.ctl.turn_to_end) z.fwd = { { jmax(0, 1 - 30 / Lm), 1 } };
			if (o.controls && e.ctl.turn_to_start) z.bwd = { { 0, jmin(1, 30 / Lm) } };
			if (p.markings) lane_markings(g, Pm, frm, p, f, z);
			if (p.parkL.on || p.parkR.on) parking_marks(g, P, cum, p, f, bL, bR);
			stencils(e, m0, m1, f);
		}
		if (o.decals && !joined) decals(e, m0, m1, f);
		if (!o.controls) return;
		for (const ControlLine &c : e.ctl.lines) {
			const double s = c.s - tA;
			if (s < jmax(m0, 0.3) || s > jmin(m1, cum[last] - 0.3)) continue;
			control_line(g, P, cum, s, c.lo, c.hi, c.kind == "stop", f, c.to_end ? 1 : -1);
		}
		for (const Arrow &a : e.ctl.arrows) {
			const double s = a.s - tA;
			if (a.sign > 0 ? s < m0 || s + 5 > m1 : s > m1 || s - 5 < m0) continue;
			turn_arrow(g, P, cum, s, a.sign, a.u, a.kinds, f);
		}
	}
	// Painted words: SLOW before zebras, STOP before stop-sign lines, BUS on bus lanes.
	void stencils(const Edge &e, double m0, double m1, int f) {
		const Profile &p = e.prof;
		MeshBuf &buf = ms.get("marking", "marking_white");
		const double lw = p.travel / p.lanes;
		struct Lane { int i; double u; };
		auto lanes = [&](bool to_end) {
			std::vector<Lane> out;
			Span iv;
			if (lane_interval(p, to_end, g.style.left_hand, iv)) for (int i = 0; i < (to_end ? p.lanes_fwd : p.lanes_bwd); i++) out.push_back({ i, to_end ? iv.second - (i + 0.5) * lw : iv.first + (i + 0.5) * lw });
			return out;
		};
		auto put = [&](const char *word, double s, bool to_end, const std::vector<Lane> &list) {
			const int dir = to_end ? 1 : -1;
			const double far = s + dir * 2.8;
			if (jmin(s, far) < m0 + 1 || jmax(s, far) > m1 - 1) return;
			for (const Lane &l : list) stencil(buf, e.tp.P, e.tp.cum, s, l.u, dir, word, lw, f);
		};
		for (size_t k = 1; k + 1 < e.pts.size(); k++) if (zebra.count(e.pts[k].id)) for (bool to_end : { true, false }) put(g.style.slow.c_str(), e.cum[k] - e.tp.tA - (to_end ? 1 : -1) * 16, to_end, lanes(to_end));
		if (g.style.zigzag && !p.oneway && lw > 2.2) for (size_t k = 1; k + 1 < e.pts.size(); k++) if (zebra.count(e.pts[k].id)) for (int way : { 1, -1 }) for (double lat : { p.travel / 2 - 0.4, 0.0, -p.travel / 2 + 0.4 }) {
			Pts z;
			for (int i = 0; i <= 8; i++) {
				const double s = e.cum[k] - e.tp.tA + way * (3.2 + i * 1.6);
				if (s < m0 + 0.5 || s > m1 - 0.5) break;
				const OnLine q = point_off(e.tp.P, e.tp.cum, s, lat + (i & 1 ? 0.14 : -0.14));
				z.push_back(pt(q.x, q.y, q.h));
			}
			if (z.size() > 2) ribbon(buf, z, 0.1, MARK_DH, f);
		}
		for (const ControlLine &l : e.ctl.lines) if (l.src == "stop") put(g.style.stop.c_str(), l.s - e.tp.tA - (l.to_end ? 1 : -1) * 6.5, l.to_end, lanes(l.to_end));
		for (bool to_end : { true, false }) {
			const BusDir &b = to_end ? p.bus_fwd : p.bus_bwd;
			const std::vector<Lane> all = lanes(to_end);
			std::vector<Lane> bus;
			for (const Lane &l : all) if (std::find(b.idx.begin(), b.idx.end(), l.i) != b.idx.end() || (b.outer > 0 && (g.style.left_hand ? l.i < b.outer : l.i >= int(all.size()) - b.outer))) bus.push_back(l);
			if (!bus.empty()) for (double s = m0 + 12; s < m1 - 12; s += 70) put("BUS", to_end ? s : m1 - (s - m0), to_end, bus);
		}
	}
	// Manholes in the lanes, potholes by district and class, expansion joints at deck ends.
	void decals(const Edge &e, double m0, double m1, int f) {
		const Profile &p = e.prof;
		if (e.road_mat.compare(0, 4, "road") != 0 || e.road_mat == "road_motorway" || e.road_mat == "road_country") return;
		const Pts &P = e.tp.P;
		const Cum &cum = e.tp.cum;
		const double lw = p.travel / p.lanes;
		const int id = e.index + 1;
		int k = 0;
		for (double s = m0 + 8 + hashF(id, 1) * 20; s < m1 - 6; s += 32 + hashF(id, k + 2) * 30, k++) {
			const double lane = std::floor(hashF(id, k + 50) * p.lanes);
			const OnLine q = point_off(P, cum, s, -p.travel / 2 + (lane + 0.5) * lw + (hashF(id, k + 90) - 0.5) * 0.6);
			disc(ms.get("road", "manhole"), q.x, q.y, q.h + DECAL_DH, 0.33, f, hashF(id, k + 7) * 6, 10);
		}
		const Str c(p.cls);
		const double rough = e.district == "industrial" ? 0.4 : e.district == "residential" ? 0.22 : e.district == "commercial" ? 0.08 : 0.14;
		const double cls = c.in({ "unclassified", "service", "track", "road" }) ? 0.15 : c.starts("motorway") || c.starts("trunk") || c.starts("primary") ? -0.1 : 0;
		k = 0;
		for (double s = m0 + 5; s < m1 - 5; s += 22, k++) {
			if (hashF(id, k + 300) > rough + cls) continue;
			const OnLine q = point_off(P, cum, s + hashF(id, k + 500) * 15, (hashF(id, k + 400) - 0.5) * jmax(0.5, p.travel - 1.2));
			disc(ms.get("road", "pothole"), q.x, q.y, q.h + DECAL_DH * 0.8, 0.25 + hashF(id, k + 600) * 0.4, f, hashF(id, k + 700) * 6, 12);
		}
		const double L = cum.back();
		auto joint = [&](double s, size_t i) { expansion_joint(ms.get("road", "expansion_joint"), P, cum, s, e.tp.bL[i], e.tp.bR[i], f); };
		if (is_deck(P[0]) && L > 2) joint(0.4, 0);
		if (is_deck(P.back()) && L > 2) joint(L - 0.4, P.size() - 1);
		for (size_t i = 1; i < P.size(); i++) if (is_deck(P[i]) != is_deck(P[i - 1])) joint(is_deck(P[i]) ? cum[i] + 0.3 : cum[i - 1] - 0.3, i);
	}

	// Stop and give-way lines and turn arrows of one road edge, in edge arclength. Sources:
	// tags on the junction node (all approaches for signals; minor roads for signs unless
	// stop=all) or on edge nodes, where the direction tag selects the approach and untagged
	// nodes near a junction belong to the approach toward it.
	void approach_controls(Edge &e, const End &endA, const End &endB) {
		const Profile &p = e.prof;
		Controls &res = e.ctl;
		e.has_ctl = true;
		auto kind_of = [](Str hw) { return hw == "traffic_signals" || hw == "stop" ? "stop" : hw == "give_way" ? "give_way" : nullptr; };
		std::vector<double> crossing_at;
		for (size_t k = 0; k < e.pts.size(); k++) if (tag(e.pts[k].tags, "highway") == "crossing" || net.crossing_way_nodes.count(e.pts[k].id)) crossing_at.push_back(e.cum[k]);
		// Unmarked crossings at junction arms also keep the stop line clear.
		double arm;
		if (arm_crosswalk(net, e, endA, false, arm)) crossing_at.push_back(arm);
		if (arm_crosswalk(net, e, endB, true, arm)) crossing_at.push_back(arm);
		auto junction = [&](bool to_end) { return road.junctions.find(to_end ? e.b : e.a); };
		auto deg = [&](int64_t id) { const Junction *j = road.junctions.find(id); return j ? j->ends.size() : 0; };
		auto line_for = [&](bool to_end, double node, bool is_crossing) {
			// Before the node, and before a crossing just ahead of it, in travel coordinates.
			const int sign = to_end ? 1 : -1;
			const double clear = o.crossing_width / 2 + 1;
			double tau = node * sign - (is_crossing ? clear : 0.5);
			std::vector<double> at = crossing_at;
			std::stable_sort(at.begin(), at.end(), [&](double x, double y) { return (y - x) * sign < 0; });
			for (double sc : at) { const double ahead = sc * sign - tau; if (ahead > -12 && ahead < 12) tau = jmin(tau, sc * sign - clear); }
			return tau * sign;
		};
		auto add = [&](bool to_end, double s, const char *kind, Str src, int64_t node) { Span iv; if (lane_interval(p, to_end, g.style.left_hand, iv)) res.lines.push_back({ s, iv.first, iv.second, kind, to_end, std::string(src), node }); };
		auto cap_s = [&](bool to_end) { return to_end ? e.L - endB.trim - 1.0 : endA.trim + 1.0; };
		bool done[2] = { false, false };
		for (bool to_end : { true, false }) {
			const Junction *J = junction(to_end);
			if (!J || J->ends.size() < 3) continue;
			const Str hw = tag(J->tags, "highway");
			const char *kind = kind_of(hw);
			if (!kind) continue;
			if (hw != "traffic_signals") {
				int lo = 1 << 30, hi = -(1 << 30);
				for (const End &x : J->ends) { const int r = road_rank(x.edge->prof.cls); lo = std::min(lo, r); hi = std::max(hi, r); }
				if (!(tag(J->tags, "stop") == "all" || lo == hi) && road_rank(p.cls) >= hi) continue;
			}
			add(to_end, line_for(to_end, cap_s(to_end) + (to_end ? 0.5 : -0.5), false), kind, hw, J->id);
			done[to_end] = true;
		}
		for (size_t k = 1; k + 1 < e.pts.size(); k++) {
			const Pt &q = e.pts[k];
			const Str hw = tag(q.tags, "highway");
			const char *kind = kind_of(hw);
			if (!kind) continue;
			const double s = e.cum[k];
			const EdgeSeg &seg = e.segs[std::min(k, e.segs.size() - 1)];
			const Str dir = tag(q.tags, "direction").or_(tag(q.tags, "traffic_signals:direction"));
			const bool is_crossing = tag(q.tags, "crossing") || net.crossing_way_nodes.count(q.id);
			std::vector<bool> dirs;
			if (dir == "forward" || dir == "backward") dirs = { (dir == "forward") == seg.fwd };
			else if (s <= CONTROL_RANGE && deg(e.a) >= 3 && s <= e.L - s) dirs = { false };
			else if (e.L - s <= CONTROL_RANGE && deg(e.b) >= 3) dirs = { true };
			else if (hw == "traffic_signals") dirs = { true, false };
			for (bool to_end : dirs) {
				const bool close = (to_end ? e.L - s : s) <= CONTROL_RANGE;
				if (done[to_end] && close) continue;
				const double sl = line_for(to_end, s, is_crossing);
				add(to_end, to_end ? jmin(sl, cap_s(to_end)) : jmax(sl, cap_s(to_end)), kind, hw, q.id);
				if (close) done[to_end] = true;
			}
		}
		// Turn arrows from turn:lanes of the way at each end.
		for (bool to_end : { true, false }) {
			const Junction *J = junction(to_end);
			if (!J || J->ends.size() < 3) continue;
			const EdgeSeg &seg = to_end ? e.segs.back() : e.segs.front();
			const int n = to_end ? p.lanes_fwd : p.lanes_bwd;
			const std::vector<std::string_view> tl = n ? turn_lanes(seg.way->tags, to_end ? seg.fwd : !seg.fwd, n) : std::vector<std::string_view>();
			if (tl.empty()) continue;
			(to_end ? res.turn_to_end : res.turn_to_start) = true;
			Span iv;
			lane_interval(p, to_end, g.style.left_hand, iv);
			const double lw = p.travel / p.lanes;
			double stop = cap_s(to_end);
			for (const ControlLine &l : res.lines) if (l.to_end == to_end && (to_end ? e.L - l.s : l.s) < CONTROL_RANGE) { stop = l.s; break; }
			const int sign = to_end ? 1 : -1;
			for (int back : { 3, 25 }) {
				const double tail = stop - sign * back - sign * 5;
				if (to_end ? tail < endA.trim + 2 : tail > e.L - endB.trim - 2) break;
				for (size_t i = 0; i < tl.size(); i++) {
					std::vector<std::string> kinds = turn_kinds(tl[i]);
					// Lane i is counted from the left in travel direction.
					if (!kinds.empty()) res.arrows.push_back({ tail, sign, to_end ? iv.second - (double(i) + 0.5) * lw : iv.first + (double(i) + 0.5) * lw, std::move(kinds) });
				}
			}
		}
	}

	// ---------- road junctions ----------
	void road_junction(Junction &j) {
		if (j.ends.size() < 2 || !j.solved) return;
		const End *widest = &j.ends[0];
		for (const End &x : j.ends) if (x.edge->prof.width > widest->edge->prof.width) widest = &x;
		const std::string mat = between_slabs(widest->edge->road_mat);
		const int64_t way = j.ends[0].edge->way_ids[0];
		const int f = g.feat("junction", "", way, j.tags);
		std::vector<Corner> &corners = j.sol.corners;
		const double hJ = j.h + rank_lift(widest->edge->prof);
		for (Corner &c : corners) {
			const End &ei = j.ends[c.i], &ej = j.ends[c.j];
			const Cap &ci = ei.cap, &cj = ej.cap;
			if (!ci.on || !cj.on) continue;
			if (!c.arc.empty()) c.arc = trim_arc(j, c.arc, ci.L, ei.dir, cj.R, ej.dir);
			if (!c.outer.empty()) c.outer = trim_arc(j, c.outer, pt(ci.L.x + ci.nL.x * c.wa, ci.L.y + ci.nL.y * c.wa), ei.dir, pt(cj.R.x - cj.nL.x * c.wb, cj.R.y - cj.nL.y * c.wb), ej.dir);
		}
		for (Corner &c : corners) {
			const End &ei = j.ends[c.i], &ej = j.ends[c.j];
			if (!c.curve || !ei.cap.on || !ej.cap.on) continue;
			const Pt &a = ei.cap.L, &b = ej.cap.R;
			const V2 d = norm(ei.dir.x + ej.dir.x, ei.dir.y + ej.dir.y);
			c.arc.clear();
			if (c.nose) { const double r = jmin(1.5, dist(a, b) / 2); for (int i = 1; i < 8; i++) { const double t = i / 8.0, w = 4 * r * t * (1 - t); c.arc.push_back(pt(a.x + (b.x - a.x) * t - d.x * w, a.y + (b.y - a.y) * t - d.y * w)); } }
			else if (dist(a, b) > 1) { c.arc = bezier(a, { -ei.dir.x, -ei.dir.y }, b, ej.dir); c.arc.erase(c.arc.begin()); c.arc.pop_back(); }
		}
		// Between two arms of a roundabout it goes round.
		bool round = false;
		if (auto it = net.ring.find(j.id); it != net.ring.end() && !j.merged) for (Corner &c : corners) {
			const End &ei = j.ends[c.i], &ej = j.ends[c.j];
			auto on_ring = [](const End &x) { return x.cap.on && x.edge->ring; };
			if (!on_ring(ei) || !on_ring(ej) || c.type == Corner::Median) continue;
			const V2 C = it->second;
			const Pt &a = ei.cap.L, &b = ej.cap.R;
			const double a0 = fd::atan2(a.y - C.y, a.x - C.x), r0 = jhypot(a.x - C.x, a.y - C.y), r1 = jhypot(b.x - C.x, b.y - C.y);
			double turn = fd::atan2(b.y - C.y, b.x - C.x) - a0;
			while (turn > PI) turn -= 2 * PI;
			while (turn < -PI) turn += 2 * PI;
			if (std::fabs(turn) > 2.2) continue;
			c.arc.clear(); c.outer.clear(); c.has_outer = false; c.type = Corner::Direct; round = true;
			if (c.sidewalk) { c.sidewalk = false; c.joint = true; }
			const int n = int(jmax(2, std::fabs(turn) * 180 / PI / 8));
			for (int k = 1; k < n; k++) { const double t = double(k) / n, w = a0 + turn * t, r = r0 + (r1 - r0) * t; c.arc.push_back(pt(C.x + fd::cos(w) * r, C.y + fd::sin(w) * r)); }
		}
		// Corner arcs take their heights from the two adjacent caps (sloped junctions).
		for (Corner &c : corners) {
			const Cap &ci = j.ends[c.i].cap, &cj = j.ends[c.j].cap;
			const double h0 = ci.on ? ci.L.h : hJ, h1 = cj.on ? cj.R.h : hJ;
			c.arc = with_heights(c.arc, h0, h1);
			if (!c.outer.empty()) c.outer = with_heights(c.outer, h0, h1);
			if (!ms.under || !ci.on || !cj.on || c.type == Corner::Median) continue;
			const End &ei = j.ends[c.i], &ej = j.ends[c.j];
			// In a tunnel the wall stands right there: some more room for those who turn.
			Pts q{ ci.L };
			q.insert(q.end(), c.arc.begin(), c.arc.end());
			q.push_back(cj.R);
			// (Straight on it bends as the lanes do.)
			if (-(ei.dir.x * ej.dir.x + ei.dir.y * ej.dir.y) > 0.8) q = bezier(ci.L, V2{ -ei.dir.x, -ei.dir.y }, cj.R, ej.dir, TUNNEL_TURN);
			const Cum cum = cumulative(q);
			const double L = cum.back();
			if (L < 3) continue;
			c.arc.clear();
			for (int i = 1, n = int(std::ceil(L / 2)); i < n; i++) {
				const double s = L * i / n;
				size_t k = 0;
				while (k + 2 < q.size() && cum[k + 1] < s) k++;
				Pt p = interp(q[k], q[k + 1], (s - cum[k]) / jmax(cum[k + 1] - cum[k], 1e-9));
				const V2 t = norm(q[k + 1].x - q[k].x, q[k + 1].y - q[k].y);
				double nx = -t.y, ny = t.x;
				if (nx * (p.x - j.x) + ny * (p.y - j.y) < 0) { nx = -nx; ny = -ny; }
				const double w = 1.3 * jmin(1, jmin(s, L - s) / 5);
				p.x += nx * w; p.y += ny * w;
				c.arc.push_back(p);
			}
		}
		Pts ring;
		for (size_t k = 0; k < j.sol.order.size(); k++) {
			const Cap &cap = j.ends[j.sol.order[k]].cap;
			if (!cap.on) continue;
			ring.push_back(cap.R); ring.push_back(cap.L);
			ring.insert(ring.end(), corners[k].arc.begin(), corners[k].arc.end());
		}
		Pts poly = dedupe(ring, 0.005);
		close_ring(poly);
		const Pt centre = pt(j.x, j.y, hJ);
		ms.get("junction", mat).polygon(poly, f, &centre);

		const double deck = jmax(j.lift > 0.3 ? jmin(DECK, j.lift) : 0, foot);
		for (const Corner &c : corners) {
			const Cap &ci = j.ends[c.i].cap, &cj = j.ends[c.j].cap;
			if (!ci.on || !cj.on) continue;
			MeshBuf &sw = ms.get("sidewalk", widest->edge->sw_mat);
			const int fc = c.sidewalk || c.joint ? g.feat("sidewalk", "", way) : -1;
			auto between = [&](const Pt &a, const Pts &arc, const Pt &b) { Pts q{ a }; q.insert(q.end(), arc.begin(), arc.end()); q.push_back(b); return dedupe(q, 0.005); };
			if (c.sidewalk) {
				const Pts curb = between(ci.L, c.arc, cj.R);
				const Pt oA = pt(ci.L.x + ci.nL.x * c.wa, ci.L.y + ci.nL.y * c.wa, ci.L.h), oB = pt(cj.R.x - cj.nL.x * c.wb, cj.R.y - cj.nL.y * c.wb, cj.R.h);
				const Pts outer = between(oA, c.outer, oB);
				Pts top;
				for (const Pt &q : curb) top.push_back(up(q, hc));
				for (size_t i = outer.size(); i-- > 0;) top.push_back(up(outer[i], hc));
				if (o.decals && curb.size() > 1) {
					Pts inner;
					for (const Pt &q : curb) { const V2 d = norm(j.x - q.x, j.y - q.y); inner.push_back(pt(q.x + d.x * 0.45, q.y + d.y * 0.45, q.h)); }
					curb_shadow(ms.get("curb_shadow"), curb, inner, f);
				}
				sw.polygon(top, fc);
				if (o.curbstones) {
					Pts rim;
					for (const Pt &q : outer) rim.push_back(up(q, hc));
					kerb(ms, curb, hc, 1, fc); edging(ms, rim, 1, fc);
				} else ms.get("curb").wall(curb, heights(curb, hc), heights(curb), 1, fc);
				sw.wall(outer, heights(outer, hc), heights(outer, -deck), -1, fc);
				if (!(j.desc[c.i].swL > 0)) sw.cap(ci.L, oA, ci.L.h + hc, ci.L.h, oA.h + hc, oA.h, ci.t, fc);
				if (!(j.desc[c.j].swR > 0)) sw.cap(cj.R, oB, cj.R.h + hc, cj.R.h, oB.h + hc, oB.h, cj.t, fc);
			} else if (c.joint) {
				const int K = int(jmax(1, std::ceil(std::fabs(PI - c.phi) / (PI / 12))));
				const double a0 = fd::atan2(ci.nL.y, ci.nL.x);
				double a1 = fd::atan2(-cj.nL.y, -cj.nL.x);
				while (a1 - a0 > PI) a1 -= 2 * PI;
				while (a0 - a1 > PI) a1 += 2 * PI;
				Pts curb, outer, cT, oT;
				if ((j.merged || round || c.type == Corner::Fillet) && !c.arc.empty()) {
					curb = between(ci.L, c.arc, cj.R);
					const Frames fr = frames(curb);
					const Cum cum = cumulative(curb);
					std::vector<double> w;
					for (double s : cum) w.push_back(-(c.wa + (c.wb - c.wa) * s / jmax(cum.back(), 1e-6)));
					outer = offset_pts(curb, fr, w);
					for (size_t k = 0; k < curb.size(); k++) { outer[k].h = curb[k].h; cT.push_back(up(curb[k], hc)); oT.push_back(up(outer[k], hc)); }
				} else for (int k = 0; k <= K; k++) {
					const double t = double(k) / K, a = a0 + (a1 - a0) * t, w = c.wa + (c.wb - c.wa) * t;
					const Pt q = pt(ci.L.x + (cj.R.x - ci.L.x) * t, ci.L.y + (cj.R.y - ci.L.y) * t, ci.L.h + (cj.R.h - ci.L.h) * t);
					curb.push_back(q); outer.push_back(pt(q.x + fd::cos(a) * w, q.y + fd::sin(a) * w, q.h));
					cT.push_back(up(curb.back(), hc)); oT.push_back(up(outer.back(), hc));
				}
				sw.strip(oT, cT, fc, [&](int i) { return Span(oT[i].x, oT[i].y); }, [&](int i) { return Span(cT[i].x, cT[i].y); });
				if (o.curbstones) { kerb(ms, curb, hc, 1, fc); edging(ms, oT, 1, fc); }
				else ms.get("curb").wall(curb, heights(cT), heights(curb), 1, fc);
				sw.wall(outer, heights(oT), heights(outer, -deck), -1, fc);
			} else if (deck != 0 && c.type != Corner::Median) {
				const Pts rim = between(ci.L, c.arc, cj.R);
				(j.lift > 0.3 ? ms.get("bridge") : ms.get("junction", mat)).wall(rim, heights(rim), heights(rim, -deck), -1, f);
			}
		}
	}

	// ---------- paths ----------
	void paths() {
		std::unordered_map<int64_t, double> raise_at;
		for (auto &[id, j] : path.junctions) if (j.ends.size() >= 2 && !net.road_info.has(id)) { double r = -INF; for (const End &x : j.ends) r = jmax(r, x.edge->prof.raise); raise_at[id] = r; }
		auto at = [&](int64_t id, double r0) { auto it = raise_at.find(id); return it == raise_at.end() ? r0 : it->second; };
		for (Edge &e : path.edges) {
			const Profile &p = e.prof;
			const int f = g.feat("path", p.cls, e.way_ids[0], &e.way->tags);
			End &endA = end_of(path, e, true), &endB = end_of(path, e, false);
			const RoadInfo *ra = net.road_info.find(e.a), *rb = net.road_info.find(e.b);
			double tA = ra ? ra->hw : endA.trim, tB = rb ? rb->hw : endB.trim;
			if (tA + tB > e.L - 0.3) {
				if (ra || rb) continue;                 // path lies within a carriageway
				const double k = (e.L - 0.02) / jmax(tA + tB, 1e-9);
				tA *= k; tB *= k;
			}
			const Prepared G = prepare(e, tA, tB, 0);
			const Pts &P = G.P;
			const Cum &cum = G.cum;
			if (P.size() < 2) continue;
			const Frames fr = frames(P);
			const double L = cum.back(), r0 = p.raise, rA = at(e.a, r0), rB = at(e.b, r0), ramp = jmin(1.5, L / 3);
			std::vector<double> raise, bot;
			for (double s : cum) { double r = r0; if (rA != r0 && s < ramp) r = rA + (r0 - rA) * (s / ramp); if (rB != r0 && L - s < ramp) r = rB + (r0 - rB) * ((L - s) / ramp); raise.push_back(r); }
			auto raised = [&](const Pts &q) { Pts r; for (size_t i = 0; i < q.size(); i++) r.push_back(up(q[i], raise[i])); return r; };
			const Pts Lb = offset_pts(P, fr, G.bL), Rb = offset_pts(P, fr, neg(G.bR)), Lt = raised(Lb), Rt = raised(Rb);
			MeshBuf &buf = ms.get(p.group, p.material);
			buf.strip(Lt, Rt, f, [&](int i) { return Span(G.bL[i], tA + cum[i]); }, [&](int i) { return Span(-G.bR[i], tA + cum[i]); });
			for (const Pt &q : P) bot.push_back(q.h - (is_deck(q) ? BRIDGE_PATH.depth : jmax(q.lift, foot)));
			MeshBuf &side = some(P, lifted) ? ms.get("bridge") : buf;
			side.wall(Lb, heights(Lt), bot, 1, f);
			side.wall(Rb, heights(Rt), bot, -1, f);
			const bool stones = o.curbstones && p.cls != "steps" && p.width >= 1.2 && (p.material == "path_paved" || p.material.compare(0, 8, "sidewalk") == 0 || p.material == "path_unpaved");
			if (stones) { edging(ms, Lt, -1, f); edging(ms, Rt, 1, f); }
			const size_t last = P.size() - 1;
			endA.cap = { true, Lt[0], Rt[0], {}, {}, Lt[0].h };
			endB.cap = { true, Rt[last], Lt[last], {}, {}, Lt[last].h };
			Trimmed &T = e.tp;
			T.on = true; T.P = raised(P); T.fr = fr; T.cum = cum; T.tA = tA; T.tB = tB;
			if (!(raise_at.count(e.a) && endA.solved)) buf.cap(Lb[0], Rb[0], Lt[0].h, bot[0], Rt[0].h, bot[0], { -fr[0].tx, -fr[0].ty }, f);
			if (!(raise_at.count(e.b) && endB.solved)) buf.cap(Lb[last], Rb[last], Lt[last].h, bot[last], Rt[last].h, bot[last], { fr[last].tx, fr[last].ty }, f);
			if (o.bridge_structures && p.cls != "steps" && some(P, lifted)) {
				std::vector<Extent2> ext, top;
				for (size_t i = 0; i < P.size(); i++) { ext.push_back({ G.bL[i], G.bR[i] }); top.push_back({ Lt[i].h, Rt[i].h }); }
				g.decks.push_back({ P, ext, top, &BRIDGE_PATH, f, Deck::Path, any_deck(P), p.material });
			}
		}
		for (auto &[id, j] : path.junctions) {
			if (!j.solved || !raise_at.count(id)) continue;
			const End *widest = &j.ends[0];
			for (const End &x : j.ends) if (x.edge->prof.width > widest->edge->prof.width) widest = &x;
			const int f = g.feat("path", "", j.ends[0].edge->way_ids[0]);
			const double top = j.h + raise_at[id];
			for (Corner &c : j.sol.corners) {
				const End &ei = j.ends[c.i], &ej = j.ends[c.j];
				if (ei.cap.on && ej.cap.on && !c.arc.empty()) c.arc = trim_arc(j, c.arc, ei.cap.L, ei.dir, ej.cap.R, ej.dir);
				for (Pt &q : c.arc) q = at_h(q, top);
			}
			Pts ring;
			for (size_t k = 0; k < j.sol.order.size(); k++) {
				const Cap &cap = j.ends[j.sol.order[k]].cap;
				if (!cap.on) continue;
				ring.push_back(cap.R); ring.push_back(cap.L);
				ring.insert(ring.end(), j.sol.corners[k].arc.begin(), j.sol.corners[k].arc.end());
			}
			Pts poly = dedupe(ring, 0.005);
			close_ring(poly);
			MeshBuf &buf = ms.get(widest->edge->prof.group, widest->edge->prof.material);
			const Pt centre = pt(j.x, j.y, top);
			buf.polygon(poly, f, &centre);
			for (const Corner &c : j.sol.corners) {
				const Cap &ci = j.ends[c.i].cap, &cj = j.ends[c.j].cap;
				if (!ci.on || !cj.on || c.type == Corner::Median) continue;
				Pts q{ ci.L };
				q.insert(q.end(), c.arc.begin(), c.arc.end());
				q.push_back(cj.R);
				const Pts rim = dedupe(q, 0.005);
				buf.wall(rim, heights(rim), std::vector<double>(rim.size(), j.h), -1, f);
				if (o.curbstones && buf.material.compare(0, 5, "path_") == 0) edging(ms, rim, 1, f);
			}
		}
	}

	void crossings() {
		for (const Crossing &c : net.crossings) {
			if (c.style == "none") continue;
			const Pts pts = dedupe(c.pts);
			if (pts.size() < 2) continue;
			const Cum cum = cumulative(pts);
			const double L = cum.back();
			const int f = g.feat("crossing", "", c.way->id, &c.way->tags);
			std::vector<Span> iv;
			for (size_t k = 0; k < pts.size(); k++) {
				const RoadInfo *info = net.road_info.find(pts[k].id);
				if (!info) continue;
				const Pt &a = pts[k ? k - 1 : 0], &b = pts[std::min(pts.size() - 1, k + 1)];
				const V2 t = norm(b.x - a.x, b.y - a.y);
				const double ext = jmax(0.5, info->hw - 0.4) / jmax(std::fabs(t.x * info->ty - t.y * info->tx), 0.35);
				iv.push_back({ jmax(0, cum[k] - ext), jmin(L, cum[k] + ext) });
			}
			if (iv.empty()) iv.push_back({ jmin(0.5, L * 0.1), L - jmin(0.5, L * 0.1) });
			for (auto [s0, s1] : iv) if (!(s1 - s0 < 0.5)) crossing_marks(g, slice(pts, cum, s0, s1), c.style, c.width, f);
		}
		for (const CrossingNode &c : net.crossing_nodes) {
			const int f = g.feat("crossing", "", 0, c.tags);
			const double nx = -c.ty, ny = c.tx, ext = jmax(0.5, c.hw - 0.4);
			crossing_marks(g, { pt(c.x - nx * ext, c.y - ny * ext, c.h), pt(c.x + nx * ext, c.y + ny * ext, c.h) }, c.style, o.crossing_width, f);
		}
	}

	// ---------- pedestrian areas and traffic islands ----------
	void area(const Area &a, const HeightFn &surface, std::vector<Tri> &tris) {
		const int f = g.feat("area", a.cls, a.osm);
		const double lift = a.island ? hc : 0.02;
		Rings rings{ a.pts };
		rings.insert(rings.end(), a.holes.begin(), a.holes.end());
		std::vector<double> flat;
		std::vector<int> holes;
		Pts all;
		for (size_t k = 0; k < rings.size(); k++) {
			if (k) holes.push_back(int(all.size()));
			for (Pt &q : rings[k]) { q = pt(q.x, q.y, surface(q.x, q.y)); flat.push_back(q.x); flat.push_back(q.y); all.push_back(q); }
		}
		const std::vector<int> idx = earcut(flat, holes);
		MeshBuf &buf = a.island ? ms.get("island", "sidewalk") : ms.get("pedestrian_area", a.material);
		const int base = buf.count();
		for (const Pt &q : all) buf.v(q.x, q.y, q.h + lift, q.x, q.y);
		for (size_t t = 0; t < idx.size(); t += 3) {
			buf.t_up(base + idx[t], base + idx[t + 1], base + idx[t + 2], f);
			tris.push_back({ all[idx[t]], all[idx[t + 1]], all[idx[t + 2]] });
			if (!a.island) g.plaza.push_back(tris.back());
		}
		if (!a.island) return;
		if (o.markings && o.decals) {
			// Chevron hatching ahead of both noses of the island (along its longest extent).
			const Pts &R = rings[0];
			double bd = -1;
			Pt A, B;
			for (size_t i = 0; i < R.size(); i++) for (size_t k = i + 1; k < R.size(); k++) { const double d = dist(R[i], R[k]); if (d > bd) { bd = d; A = R[i]; B = R[k]; } }
			if (bd > 2) {
				const V2 ax = norm(B.x - A.x, B.y - A.y);
				double wide = 0;
				for (const Pt &q : R) wide = jmax(wide, std::fabs((q.x - A.x) * -ax.y + (q.y - A.y) * ax.x));
				const double w = jmax(0.5, jmin(2, wide / 2 + 0.3));
				const int fc = g.feat("marking", "chevrons", a.osm.type == 'w' ? a.osm.id : 0);
				chevrons(ms.get("marking", "marking_white"), A, { -ax.x, -ax.y }, w, 8, surface, fc);
				chevrons(ms.get("marking", "marking_white"), B, ax, w, 8, surface, fc);
			}
		}
		// Curb walls: the outer ring faces outward, holes face into the hole.
		for (size_t k = 0; k < rings.size(); k++) {
			Pts closed = rings[k];
			closed.push_back(closed[0]);
			const int side = (k == 0) == (polygon_area(rings[k]) > 0) ? -1 : 1;
			if (o.curbstones) kerb(ms, closed, hc, side, f, foot, true);
			else ms.get("curb").wall(closed, heights(closed, hc), heights(closed, -foot), side, f);
		}
	}

	HeightFn surface, top;
	std::vector<double> neon;
	// One stage of the work; false when there is none of that number.
	bool step(int stage) {
		switch (stage) {
		case 0:
		for (Graph *gr : { &road, &path, &net.rail }) for (Edge &e : gr->edges) { e.cum = cumulative(e.pts); e.L = e.cum.back(); }
		{
		const Str cc(o.country);
		if (!o.region.empty()) g.region = region_style(o.region);
		g.style.us = o.marking_style == "us" || (o.marking_style == "auto" && cc.in({ "us", "ca" }));
		if (g.region) {
			const Json s = Json::parse(o.region)["streets"];
			if (const auto &d = s["dash"].numbers(); d.size() == 2) { g.style.dash = d[0]; g.style.gap = d[1]; }
			g.style.kerb = int(s["kerb"].number()); g.style.zigzag = s["zigzag"].truthy();
			if (!s["park"].str.empty()) g.style.park = s["park"].str;
			if (s["slow"].type == Json::String) g.style.slow = s["slow"].str;
			if (!s["stop"].str.empty()) g.style.stop = s["stop"].str;
			g.style.yield = s["yield"].str == "double" ? Style::Double : s["yield"].str == "teeth" ? Style::Teeth : Style::Blocks;
		}
		g.style.left_hand = o.driving_side == "left" || (o.driving_side == "auto" && left_hand_country(cc));
		// Countries where cycle lanes are usually red or green, and bus lanes red.
		g.style.coloured_cycle = cc.in({ "nl", "dk", "be", "fr", "us", "ca", "gb", "ie", "es", "pt", "au", "nz" });
		g.style.red_bus = cc.in({ "gb", "ie", "us", "ca", "fr", "es", "au", "nz", "cz", "pl" });
		solve(road, false);
		solve(path, true);
		// Land use around each road decides its asphalt and sidewalk paving.
		parse_areas(net, g.covers, g.uses);
		if (o.works) airport_covers(net, g.covers);
		if (o.sites) for (size_t i = 0; i < g.covers.size();) {         // a basin is not a pond
			if (!(g.covers[i].cls == "water" && g.covers[i].osm.tags && is_fountain(*g.covers[i].osm.tags))) { i++; continue; }
			g.fountains.push_back(std::move(g.covers[i])); g.covers.erase(g.covers.begin() + long(i));
		}
		// Nothing grows in them.
		for (const Cover &b : g.fountains) for (Cover &c : g.covers) if (c.outer.size() > 2 && std::all_of(b.outer.begin(), b.outer.end(), [&](const Pt &q) { return in_area(c, q.x, q.y); })) c.holes.push_back(b.outer);
		if (o.sites) for (Cover &c : g.covers) if (c.osm.tags && Str((*c.osm.tags)["landuse"]).in({ "construction", "brownfield", "landfill", "quarry" })) c.cls = "site";
		if (o.sites) for (Cover &c : g.covers) if (c.osm.tags && c.cls == "water" && (*c.osm.tags)["leisure"] == "swimming_pool") c.cls = "pool";
		if (o.sites) for (const Way &w : net.osm->ways) if (w.tags["tourism"].in({ "camp_site", "caravan_site" }) && !w.tags["landuse"] && !w.tags["leisure"] && w.nodes.size() > 3 && w.nodes.front() == w.nodes.back()) {
			Cover c;
			for (size_t i = 0; i + 1 < w.nodes.size(); i++) if (const Node *n = net.osm->nodes.find(w.nodes[i])) { const V2 q = net.proj.forward(n->lat, n->lon); c.outer.push_back(pt(q.x, q.y)); }
			if (c.outer.size() + 1 != w.nodes.size()) continue;
			c.cls = "grass"; c.osm = { 'w', w.id, &w.tags }; c.area = std::fabs(polygon_area(c.outer));
			g.covers.push_back(std::move(c));
		}
		for (Edge &e : road.edges) {
			const PtS mid = point_at(e.pts, e.cum, e.L / 2);
			e.district = g.uses.empty() ? "" : district_of(land_use(g.uses, mid.x, mid.y));
			e.road_mat = e.prof.material == "road" && !e.district.empty() ? "road_" + e.district : e.prof.material;
			if (o.highways && e.prof.material == "road") {
				const Str cls(e.prof.cls);
				if (cls == "motorway") e.road_mat = "road_motorway";
				else if (cls == "motorway_link" || (e.prof.urban == "rural" && (cls.starts("trunk") || cls.starts("primary") || cls.starts("secondary") || cls.starts("tertiary") || cls == "unclassified"))) e.road_mat = "road_country";
			}
			e.sw_mat = e.district.empty() ? "sidewalk" : "sidewalk_" + e.district;
		}
		for (const Crossing &c : net.crossings) if (c.style == "zebra") for (const Pt &q : c.pts) zebra.insert(q.id);
		for (const CrossingNode &c : net.crossing_nodes) if (c.style == "zebra") zebra.insert(c.id);
		for (Edge &e : road.edges) { if (stopped()) return true; if (e.inner) continue; ms.under = e.prof.tunnel; road_edge(e); }
		ms.under = false;
		for (const Fork &k : forks) fork_tip(k);
		for (auto &[id, j] : road.junctions) { ms.under = roofed(j); road_junction(j); }
		ms.under = false;
		}
			break;
		case 1:
		paths();
		if (o.crossings) crossings();
		if (o.clean_streets) clean_streets(g);
		if (stopped()) return true;
		// Area heights follow the graded network nearby, far from it the terrain.
		surface = surface_lookup({ &road, &path }, net.terrain);
		if (!net.rail.edges.empty()) emit_rails(g, surface_lookup({ &road }, net.terrain, true), footing(0.3), [this]() -> PierGrid & { return obstacles(); });
		emit_decks(g, footing(0.3), [this]() -> PierGrid & { return obstacles(); });
			break;
		case 2:
		if (o.works && o.buildings) plan_arenas(g);
		// Generic buildings take their style from the land use.
		if (o.landuse && !g.uses.empty()) for (Footprint &fp : net.footprints) {
			const double n = double(fp.outer.size());
			double x = 0, y = 0;
			for (const Pt &q : fp.outer) { x += q.x / n; y += q.y / n; }
			fp.landuse = land_use(g.uses, x, y);
		}
		if (o.buildings) {
			emit_buildings(g, footing(0));
			if (stopped()) return true;
			if (o.shop_signs) emit_neon(g, footing(0), neon);
		}
			break;
		case 3:
		{
		std::vector<Tri> tris;
		for (const Area &a : net.areas) area(a, surface, tris);
		const int fg = o.ground ? g.feat("ground") : -1;
		g.ground = add_ground(g, fg, tris);
		if (o.earthworks && o.ground) g.ground.mounds = add_mounds(g);
		if (o.road_tunnels || o.rail_tunnels) emit_tunnels(g);
		const Ground &G = g.ground;
		if (stopped()) return true;
		top = top_surface(net, G, hc);
		// Roof stairs stand on what is walkable there now (ground, roads, sidewalks).
		if (o.buildings && o.roof_stairs) emit_roof_stairs(g, [&](double x, double y) { return jmax(top(x, y), G.sample(x, y)); }, [&](double x, double y) { return jmin(top(x, y), G.sample(x, y)); });
		if (o.lifts && o.buildings) emit_lifts(g, [&](double x, double y) { return jmax(top(x, y), G.sample(x, y)); });
		if (o.adverts && o.buildings) emit_billboards(g, [&](double x, double y) { return jmax(top(x, y), G.sample(x, y)); });
		if (g.region && o.buildings) emit_region(g, [&](double x, double y) { return jmax(top(x, y), G.sample(x, y)); });
		if (o.other_time() && o.buildings) emit_era(g, [&](double x, double y) { return jmax(top(x, y), G.sample(x, y)); });
		if (stopped()) return true;
		ParsedDistricts parsed;
		if (o.districts || o.urban_ground) parsed = parse_districts(net);
		if (o.urban_ground && o.ground) {
			g.urban = urban_areas(g, parsed.regions);
			for (const Cover &a : g.urban) { const int f = g.feat("landuse", "urban"); drape(ms.get("landuse_paved", "lu_urban"), a.outer, a.holes, G, G.lift(0.2), f); }
		}
		if (o.districts) g.districts = build_districts(net, parsed, top);
		if (stopped()) return true;
		}
			break;
		case 4:
		if (o.subways && o.ground) { Places pl(g); emit_wells(g, pl, top); }
		if (o.works) { Places pl(g); if (o.buildings) emit_arenas(g, pl, [&](double x, double y) { return jmax(top(x, y), g.ground.sample(x, y)); }); emit_works(g, pl, top); emit_airport(g, pl, top); }
		if (o.sites) { Places pl(g); emit_sites(g, pl, top); emit_monuments(g, pl, [&](double x, double y) { return jmax(top(x, y), g.ground.sample(x, y)); }); }
		if (stopped()) return true;
		if (o.landcover || o.trees || o.furniture || o.landuse || o.props || o.parked_vehicles) emit_landscape(g, top);
		g.out.neon.insert(g.out.neon.begin(), neon.begin(), neon.end());
		if (stopped()) return true;
			break;
		case 5:
		if (o.signs) emit_signs(g, top);
		if (o.signs && g.region && g.region->name_signs) emit_name_signs(g, top);
		if (o.signs && o.road_boards) emit_road_boards(g, top);
		if (o.furniture && o.guard_rails) { Places pl(g); emit_guard_rails(g, pl, top); }
		carve_cuts(g);
			break;
		case 6:
		build_traffic(g, *g.traffic);
		if (!net.rail.edges.empty()) { build_rail_graph(net, g.style.left_hand, g.traffic->rail); g.traffic->has_rail = true; if (o.sites) emit_gates(g); }
			break;
		default: return false;
		}
		return true;
	}
};
} // namespace

bool Gen::step(int stage) {
	if (!main) main = std::make_shared<Main>(Main{ *this });
	return static_cast<Main *>(main.get())->step(stage);
}

} // namespace osmcore::gen
