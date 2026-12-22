// Districts and regions (districts.js): administrative boundaries (admin_level 7-11) and
// place polygons. Where an area has no sub-municipal polygons, districts fall back to Voronoi
// cells around place nodes, marked as approximate.
#include "gen.h"

namespace osmcore::gen {
namespace {
bool node_fine(Str p) { return p.in({ "suburb", "quarter", "neighbourhood", "borough" }); }
bool node_coarse(Str p) { return p.in({ "city", "town", "village", "hamlet" }); }
// Finer regions get higher levels; 0: none.
double level_of(const Tags &t) {
	if (t["boundary"] == "administrative") { const double l = parse_int(t["admin_level"]); return l >= 7 && l <= 11 ? l : 0; }
	static const std::pair<const char *, double> LEVEL[] = { { "city", 8 }, { "town", 8 }, { "village", 8.5 }, { "borough", 9 }, { "suburb", 9.5 }, { "hamlet", 9.5 }, { "quarter", 10 }, { "neighbourhood", 10.5 }, { "city_block", 11.5 } };
	for (auto &l : LEVEL) if (t["place"] == l.first) return l.second;
	return 0;
}
Str name_of(const Tags &t) { return t["name"].or_(t["name:en"]); }

// Convex Voronoi cell of site i, clipped to the square extent.
Pts voronoi_cell(const std::vector<Place> &sites, size_t i, double half) {
	Pts poly{ pt(-half, -half), pt(half, -half), pt(half, half), pt(-half, half) };
	const Place &a = sites[i];
	for (size_t j = 0; j < sites.size() && !poly.empty(); j++) {
		if (j == i) continue;
		const Place &b = sites[j];
		const double nx = b.x - a.x, ny = b.y - a.y, c = (b.x * b.x + b.y * b.y - a.x * a.x - a.y * a.y) / 2;
		Pts out;
		for (size_t k = 0; k < poly.size(); k++) {
			const Pt &p = poly[k], &q = poly[(k + 1) % poly.size()];
			const bool ip = p.x * nx + p.y * ny <= c, iq = q.x * nx + q.y * ny <= c;
			if (ip) out.push_back(p);
			if (ip != iq) { const double t = (c - (p.x * nx + p.y * ny)) / ((q.x - p.x) * nx + (q.y - p.y) * ny); out.push_back(pt(p.x + (q.x - p.x) * t, p.y + (q.y - p.y) * t)); }
		}
		poly = std::move(out);
	}
	return poly;
}
// Even-odd scanline fill of a region's rings into a grid of cell centres.
template <class F>
void rasterize(const Region &r, int n, double cs, double half, F visit) {
	for (const auto &ring : r.rings) {
		const Bounds b = bounds(ring.outer);
		const int j0 = int(jmax(0, std::floor((b.y0 + half) / cs))), j1 = int(jmin(n - 1, std::floor((b.y1 + half) / cs)));
		for (int j = j0; j <= j1; j++) {
			const std::vector<double> xs = scan_row(ring.outer, ring.holes, -half + (j + 0.5) * cs);
			for (size_t k = 0; k + 1 < xs.size(); k += 2) {
				const int i0 = int(jmax(0, std::ceil((xs[k] + half) / cs - 0.5))), i1 = int(jmin(n - 1, std::floor((xs[k + 1] + half) / cs - 0.5)));
				for (int i = i0; i <= i1; i++) visit(j * n + i);
			}
		}
	}
}
bool in_region(const Region &r, double x, double y) { for (const auto &g : r.rings) if (in_area(g.outer, g.holes, x, y)) return true; return false; }
} // namespace

ParsedDistricts parse_districts(const Net &net) {
	ParsedDistricts out;
	const Osm &osm = *net.osm;
	const double half = net.half;
	// Empty if a node is missing.
	auto ring_pts = [&](const std::vector<int64_t> &ids, size_t n) {
		Pts r;
		for (size_t i = 0; i < n; i++) { const Node *k = osm.nodes.find(ids[i]); if (!k) return Pts(); const V2 p = net.proj.forward(k->lat, k->lon); r.push_back(pt(p.x, p.y)); }
		return r;
	};
	auto add = [&](const Tags &t, const std::vector<Region::Ring> &polys, OsmRef ref) {
		const Str name = name_of(t);
		Region r;
		r.level = level_of(t);
		if (!name || !(r.level > 0)) return;
		for (const auto &g : polys) {
			Region::Ring c{ clip_polygon(g.outer, half), {} };
			if (c.outer.size() < 3) continue;
			double s = 0;
			for (const Pts &h : g.holes) { Pts q = clip_polygon(h, half); if (q.size() >= 3) { s += std::fabs(polygon_area(q)); c.holes.push_back(std::move(q)); } }
			const double a = std::fabs(polygon_area(c.outer)) - s;
			if (a < 50) continue;
			r.rings.push_back(std::move(c));
			r.area += a;
		}
		if (r.rings.empty()) return;
		r.name = std::string(name);
		r.kind = t["boundary"] == "administrative" ? "admin" : "place";
		r.place = std::string(t["place"]);
		const double al = t["admin_level"] ? js_number(t["admin_level"]) : -1;
		r.admin_level = std::isfinite(al) ? int(al) : -1;
		r.osm = ref;
		out.regions.push_back(std::move(r));
	};
	for (const Way &w : osm.ways) {
		if (!w.tags["place"] || w.nodes.size() < 4 || w.nodes.front() != w.nodes.back()) continue;
		Pts r = ring_pts(w.nodes, w.nodes.size() - 1);
		if (!r.empty()) add(w.tags, { { std::move(r), {} } }, { 'w', w.id, &w.tags });
	}
	for (const Relation &rel : osm.relations) {
		const Tags &t = rel.tags;
		if (!(t["boundary"] == "administrative" || (t["place"] && t["type"].in({ "multipolygon", "boundary" }))) || !(level_of(t) > 0)) continue;
		std::vector<std::vector<int64_t>> outer, inner;
		for (const Member &m : rel.members) {
			const Way *w = m.way ? osm.way(m.ref) : nullptr;
			if (!w || m.role == "subarea") continue;
			std::vector<int64_t> ids;
			for (int64_t id : w->nodes) if (osm.nodes.has(id)) ids.push_back(id);
			(m.role == "inner" ? inner : outer).push_back(std::move(ids));
		}
		Rings inners;
		for (const auto &ids : assemble_ids(inner)) { Pts r = ring_pts(ids, ids.size()); if (!r.empty()) inners.push_back(std::move(r)); }
		std::vector<Region::Ring> polys;
		for (const auto &ids : assemble_ids(outer)) {
			Region::Ring g{ ring_pts(ids, ids.size()), {} };
			if (g.outer.empty()) continue;
			for (const Pts &h : inners) if (point_in_ring(h[0], g.outer)) g.holes.push_back(h);
			polys.push_back(std::move(g));
		}
		add(t, polys, { 'r', rel.id, &t });
	}
	// The same area is often mapped twice (admin boundary and place polygon): one is kept.
	std::unordered_set<std::string> seen;
	for (int i = int(out.regions.size()) - 1; i >= 0; i--) {
		const Region &r = out.regions[i];
		if (!seen.insert(r.name + "|" + num_str(mround(r.area / 1000))).second) out.regions.erase(out.regions.begin() + i);
	}
	for (auto &[id, n] : osm.nodes) {
		const Str p = n.tags["place"];
		if (!p || !name_of(n.tags) || !(node_fine(p) || node_coarse(p))) continue;
		const V2 q = net.proj.forward(n.lat, n.lon);
		out.places.push_back({ std::string(name_of(n.tags)), std::string(p), q.x, q.y, id });
	}
	return out;
}

Districts build_districts(const Net &net, const ParsedDistricts &parsed, const HeightFn &top) {
	Districts D;
	const double half = net.half;
	const int n = int(jmax(1, mround((2 * half) / 10)));
	const double cs = (2 * half) / n;
	D.half = half; D.n = n; D.cs = cs;
	std::vector<Region> &regions = D.regions;
	regions = parsed.regions;
	std::stable_sort(regions.begin(), regions.end(), [](const Region &a, const Region &b) { return a.level != b.level ? a.level < b.level : a.area > b.area; });
	const int polys = int(regions.size());
	// Sub-municipal polygons covering less than 40 % of the extent: add node-based districts.
	double fine = 0;
	for (const Region &r : regions) if (r.level >= 9) fine += r.area;
	D.mode = polys ? "polygons" : "none";
	std::vector<std::pair<Region, int>> aliases;            // cell, polygon it extends
	if (fine < 0.4 * (4 * half * half)) {
		std::vector<Place> sites;
		for (const Place &p : parsed.places) if (node_fine(p.place) && std::fabs(p.x) < half * 3 && std::fabs(p.y) < half * 3) sites.push_back(p);
		if (sites.size() < 2) { sites.clear(); for (const Place &p : parsed.places) if (node_coarse(p.place) && std::fabs(p.x) < half * 3 && std::fabs(p.y) < half * 3) sites.push_back(p); }
		// One site per name (places are sometimes mapped twice).
		OrderedMap<std::string, Place> by_name;
		for (const Place &s : sites) { const Place *q = by_name.find(s.name); if (!q || jhypot(s.x, s.y) < jhypot(q->x, q->y)) by_name[s.name] = s; }
		sites.clear();
		for (auto &p : by_name) sites.push_back(p.second);
		if (!sites.empty()) {
			D.mode = polys ? "mixed" : "nodes";
			bool coarse = true;
			for (const Place &s : sites) coarse = coarse && node_coarse(s.place);
			for (size_t i = 0; i < sites.size(); i++) {
				const Place &s = sites[i];
				Region r;
				r.rings.push_back({ voronoi_cell(sites, i, half), {} });
				if (r.rings[0].outer.size() < 3) continue;
				r.name = s.name; r.kind = "nodes"; r.level = coarse ? 8.2 : 9.2; r.place = s.place;
				r.area = std::fabs(polygon_area(r.rings[0].outer));
				r.osm = { 'n', s.id, nullptr };
				r.approximate = true;
				r.site = { s.x, s.y };
				// A place mapped both as polygon and as node: the node's cell extends the polygon.
				int alias = -1;
				for (int k = 0; k < polys; k++) if (regions[k].name == s.name) alias = k;
				if (alias >= 0) aliases.push_back({ std::move(r), alias }); else regions.push_back(std::move(r));
			}
		}
	}
	// Finest region per cell: polygons first, coarse to fine. Node cells then fill what only a
	// municipality (or nothing) covers, inside the municipality that holds their place node.
	for (size_t i = 0; i < regions.size(); i++) regions[i].id = int(i);
	D.grid.assign(size_t(n) * n, -1);
	for (int i = 0; i < polys; i++) rasterize(regions[i], n, cs, half, [&](int k) { const int cur = D.grid[k]; if (cur < 0 || regions[cur].level <= regions[i].level) D.grid[k] = int16_t(i); });
	const double lim = half - 0.5;
	const std::vector<int16_t> poly_grid = D.grid;
	auto fill = [&](const Region &r, int target) {
		const double x = jmax(-lim, jmin(lim, r.site.x)), y = jmax(-lim, jmin(lim, r.site.y));
		int home = -1;
		for (int q = 0; q < polys; q++) if (regions[q].level < 9 && in_region(regions[q], x, y) && (home < 0 || regions[q].area < regions[home].area)) home = q;
		rasterize(r, n, cs, half, [&](int k) { const int cur = poly_grid[k]; if (cur < 0 ? home < 0 : regions[cur].level < 9 && (home < 0 || cur == home)) D.grid[k] = int16_t(target); });
		return home;
	};
	std::vector<int> home(regions.size(), -1);
	for (size_t i = polys; i < regions.size(); i++) home[i] = fill(regions[i], int(i));
	for (const auto &a : aliases) fill(a.first, a.second);
	struct Sum { double x = 0, y = 0; int c = 0; };
	std::vector<Sum> cells(regions.size());
	for (int j = 0; j < n; j++) for (int i = 0; i < n; i++) {
		const int id = D.grid[j * n + i];
		if (id < 0) continue;
		cells[id].x += -half + (i + 0.5) * cs; cells[id].y += -half + (j + 0.5) * cs; cells[id].c++;
	}
	for (Region &r : regions) {
		// Label at the centre of the cells the region owns (or of its outline), moved onto an
		// owned cell if the centre falls outside.
		const Sum &s = cells[r.id];
		Pt p;
		if (s.c) {
			p = pt(s.x / s.c, s.y / s.c);
			const int i = int(jmin(n - 1, jmax(0, std::floor((p.x + half) / cs)))), j = int(jmin(n - 1, jmax(0, std::floor((p.y + half) / cs))));
			if (D.grid[j * n + i] != r.id) {
				double best = INF;
				Pt q = p;
				for (int jj = 0; jj < n; jj++) for (int ii = 0; ii < n; ii++) {
					if (D.grid[jj * n + ii] != r.id) continue;
					const double x = -half + (ii + 0.5) * cs, y = -half + (jj + 0.5) * cs, d = (x - p.x) * (x - p.x) + (y - p.y) * (y - p.y);
					if (d < best) { best = d; q = pt(x, y); }
				}
				p = q;
			}
		} else {
			const Pts &o = r.rings[0].outer;
			for (const Pt &q : o) { p.x += q.x; p.y += q.y; }
			p = pt(p.x / double(o.size()), p.y / double(o.size()));
		}
		r.cells = s.c;
		r.label = pt(p.x, p.y, top(p.x, p.y));
	}
	// Parent: the finest coarser region around the label point.
	for (Region &r : regions) {
		if (r.kind == "nodes") { r.parent = home[r.id]; continue; }
		const Region *best = nullptr;
		for (const Region &q : regions) if (&q != &r && q.level < r.level && q.name != r.name && in_region(q, r.label.x, r.label.y) && (!best || q.level > best->level || (q.level == best->level && q.area < best->area))) best = &q;
		r.parent = best ? best->id : -1;
	}
	// Borders: ring edges that do not lie on the extent boundary, resampled every 4 m.
	auto owns_border = [&](int id, double x, double y) {
		const int i0 = int(std::floor((x + half) / cs)), j0 = int(std::floor((y + half) / cs));
		bool mine = false, other = false;
		for (int j = j0 - 1; j <= j0 + 1; j++) for (int i = i0 - 1; i <= i0 + 1; i++) if (i >= 0 && j >= 0 && i < n && j < n) (D.grid[j * n + i] == id ? mine : other) = true;
		return mine && other;
	};
	auto same = [&](double a, double b) { return std::fabs(a) > half - 0.05 && std::fabs(b) > half - 0.05 && (a > 0) == (b > 0); };
	for (const Region &r : regions) {
		const bool nodes = r.kind == "nodes";
		if (nodes && !r.cells) continue;
		auto trace = [&](const Pts &ring) {
			std::vector<float> cur;
			auto flush = [&] { if (cur.size() >= 6) D.lines.push_back({ r.id, r.level, cur }); cur.clear(); };
			for (size_t k = 0; k < ring.size(); k++) {
				const Pt &a = ring[k], &b = ring[(k + 1) % ring.size()];
				if (same(a.x, b.x) || same(a.y, b.y)) { flush(); continue; }
				const int m = int(jmax(1, std::ceil(jhypot(b.x - a.x, b.y - a.y) / 4)));
				for (int s = cur.empty() ? 0 : 1; s <= m; s++) {
					const double x = a.x + ((b.x - a.x) * s) / m, y = a.y + ((b.y - a.y) * s) / m;
					// Node cells: only where the grid really changes owner next to this region.
					if (nodes && !owns_border(r.id, x, y)) { flush(); continue; }
					cur.insert(cur.end(), { float(x), float(y), float(top(x, y)) });
				}
			}
			flush();
		};
		for (const auto &g : r.rings) { trace(g.outer); for (const Pts &h : g.holes) trace(h); }
	}
	return D;
}

} // namespace osmcore::gen
