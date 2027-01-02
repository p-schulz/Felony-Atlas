// A start for every place (option core_houses): where the map has too few houses along its streets,
// the ones that story and jobs need (a shop, a garage, a clinic, a police station ...) are put on
// free ground beside a road, as if they had been mapped. They go into the map data itself, so walls,
// signs, doors and opening hours come from where those of all other houses come from.
#include "gen.h"

namespace osmcore::gen {
namespace {
struct Core { const char *key, *value, *building; double wide, deep; int floors; const char *or_key = "", *or_value = ""; };
// The most important first: a hamlet may not have room for all of them. What has to hold rooms is deep enough for them.
const Core CORE[] = {
	{ "tourism", "hotel", "hotel", 18, 12, 3, "tourism", "hostel" }, { "shop", "car_repair", "industrial", 18, 13, 1 }, { "amenity", "pub", "retail", 14, 12, 2, "amenity", "bar" },
	{ "amenity", "restaurant", "retail", 14, 12, 2, "amenity", "fast_food" }, { "shop", "pawnbroker", "retail", 12, 12, 1 }, { "amenity", "pharmacy", "retail", 12, 12, 2 },
	{ "amenity", "police", "public", 20, 13, 2 }, { "amenity", "hospital", "hospital", 26, 15, 3, "amenity", "clinic" }, { "building", "warehouse", "warehouse", 26, 18, 1 },
	{ "building", "office", "office", 18, 14, 4 }, { "shop", "clothes", "retail", 12, 12, 2 }, { "amenity", "bank", "commercial", 15, 12, 3 },
	{ "shop", "kiosk", "retail", 12, 11, 1, "shop", "convenience" }, { "shop", "hairdresser", "retail", 12, 11, 2 }, { "shop", "jewelry", "retail", 12, 12, 2 },
};
constexpr int ENOUGH = 24;                      // houses at the pavement: then the city gets along by itself
constexpr double GAP = 3.0;                     // m to everything else
constexpr int64_t FIRST = int64_t(1) << 60;     // ids no map has

double to_way(const Edge &e, double x, double y) {
	double d = INF;
	for (size_t k = 0; k + 1 < e.pts.size(); k++) { const Near c = closest_on_segment(x, y, e.pts[k], e.pts[k + 1]); d = jmin(d, jhypot(c.x - x, c.y - y)); }
	return d;
}
double tracks(const Cyc &q) { return q.on && !q.lane ? q.width : 0; }
double side(const Profile &p, bool left) { return (left ? p.hwL : p.hwR) + ((left ? p.left : p.right).has ? (left ? p.left : p.right).width : 0) + tracks(left ? p.cycL : p.cycR); }
Bounds grown(Bounds b, double by) { b.x0 -= by; b.y0 -= by; b.x1 += by; b.y1 += by; return b; }
} // namespace

// How many were added to the map data. net: how the streets lie without them.
int add_core_houses(const Net &net, Osm &osm) {
	const double lim = net.half - 8;
	struct Line { const Edge *e; double reach; bool street; };
	Buckets<Line> lines(40);
	Buckets<const Pts *> full(40);
	for (const Graph *g : { &net.road, &net.path, &net.rail }) for (const Edge &e : g->edges) {
		if (e.pts.size() < 2 || e.prof.tunnel) continue;
		const double reach = g == &net.rail ? 4.0 : g == &net.path ? jmax(e.prof.width, 2) / 2 : jmax(side(e.prof, true), side(e.prof, false));
		for (size_t k = 0; k + 1 < e.pts.size(); k++) lines.add(grown(bounds({ e.pts[k], e.pts[k + 1] }), 1), { &e, reach, g == &net.road });
	}
	// Houses one can walk up to from the pavement.
	int fronts = 0;
	for (const Footprint &f : net.footprints) {
		full.add(bounds(f.outer), &f.outer);
		if (f.part || std::fabs(polygon_area(f.outer)) < 70) continue;
		bool at = false;
		for (size_t i = 0; i < f.outer.size() && !at; i++) {
			const Pt &a = f.outer[i], &b = f.outer[(i + 1) % f.outer.size()];
			const double x = (a.x + b.x) / 2, y = (a.y + b.y) / 2;
			for (int di = -1; di <= 1 && !at; di++) for (int dj = -1; dj <= 1 && !at; dj++) for (const Line &l : lines.at(x, y, di, dj)) if (l.street && to_way(*l.e, x, y) < l.reach + 4.5) { at = true; break; }
		}
		if (at && ++fronts >= ENOUGH) return 0;
	}
	std::vector<const Core *> lacks;
	auto inside = [&](double lat, double lon) { const V2 p = net.proj.forward(lat, lon); return std::fabs(p.x) < lim && std::fabs(p.y) < lim; };
	for (const Core &c : CORE) {
		auto is = [&](const Tags &t) { return t[c.key] == c.value || (*c.or_key && t[c.or_key] == c.or_value); };
		bool has = false;
		for (const auto &[id, n] : osm.nodes) if (!n.tags.v.empty() && is(n.tags) && inside(n.lat, n.lon)) { has = true; break; }
		if (!has) for (const Way &w : osm.ways) if (is(w.tags) && !w.nodes.empty()) if (const Node *n = osm.nodes.find(w.nodes[0])) if (inside(n->lat, n->lon)) { has = true; break; }
		if (!has) lacks.push_back(&c);
	}
	if (lacks.empty()) return 0;
	// Water, pitches, car parks and the like stay what they are; a meadow does not mind.
	std::vector<Cover> covers, uses;
	parse_areas(net, covers, uses);
	for (const Cover &c : covers) if (c.outer.size() >= 3 && (!Str(c.cls).in({ "grass", "scrub", "wood", "farmland", "sand", "park" }) || tag(c.osm.tags, "landuse").in({ "cemetery", "allotments", "construction", "quarry", "landfill" }))) full.add(bounds(c.outer), &c.outer);
	for (const Area &a : net.areas) full.add(bounds(a.pts), &a.pts);
	std::deque<Pts> mine;
	auto free_at = [&](const Pts &rect) {
		const Bounds b = grown(bounds(rect), GAP);
		if (b.x0 < -lim || b.y0 < -lim || b.x1 > lim || b.y1 > lim) return false;
		double low = INF, high = -INF;
		for (size_t i = 0; i < 4; i++) {
			const Pt &p = rect[i], &q = rect[(i + 1) % 4];
			const int n = int(std::ceil(jhypot(q.x - p.x, q.y - p.y) / 3));
			for (int k = 0; k < n; k++) {
				const double x = p.x + (q.x - p.x) * k / n, y = p.y + (q.y - p.y) * k / n;
				if (net.terrain) { const double h = net.terrain->sample(x, y); low = jmin(low, h); high = jmax(high, h); }
				for (int di = -1; di <= 1; di++) for (int dj = -1; dj <= 1; dj++) {
					for (const Line &l : lines.at(x, y, di, dj)) if (to_way(*l.e, x, y) < l.reach + 1.0) return false;
					for (const Pts *o : full.at(x, y, di, dj)) {
						if (point_in_ring(x, y, *o)) return false;
						for (size_t j = 0; j < o->size(); j++) { const Near c = closest_on_segment(x, y, (*o)[j], (*o)[(j + 1) % o->size()]); if (jhypot(c.x - x, c.y - y) < GAP) return false; }
					}
				}
			}
		}
		// Something small, or the line of a path, that lies within.
		const Pt mid = pt((rect[0].x + rect[2].x) / 2, (rect[0].y + rect[2].y) / 2);
		for (int di = -1; di <= 1; di++) for (int dj = -1; dj <= 1; dj++) {
			for (const Pts *o : full.at(mid.x, mid.y, di, dj)) if (point_in_ring((*o)[0], rect)) return false;
			for (const Line &l : lines.at(mid.x, mid.y, di, dj)) for (const Pt &q : l.e->pts) if (point_in_ring(q, rect)) return false;
		}
		return !(high - low > 2.5);
	};
	// Spots along the streets, the ones near the middle first: that is where the game begins.
	struct Spot { double d; const Edge *e; double s; bool left; };
	std::vector<Spot> spots;
	for (const Edge &e : net.road.edges) {
		if (e.prof.tunnel || e.prof.bridge || Str(e.prof.cls).in({ "motorway", "motorway_link", "trunk", "trunk_link", "raceway" }) || e.pts.size() < 2) continue;
		const Cum cum = cumulative(e.pts);
		for (double s = 10; s < cum.back() - 8; s += 6) {
			const PtS p = point_at(e.pts, cum, s);
			if (e.pts[size_t(p.seg)].lift > 0.3 || e.pts[size_t(p.seg)].sink > 0.3) continue;
			// A track between fields is a street only if there is nothing better.
			const double d = jhypot(p.x, p.y) + (Str(e.prof.cls).in({ "service", "track" }) ? 250 : 0);
			spots.push_back({ d, &e, s, true }); spots.push_back({ d, &e, s, false });
		}
	}
	std::sort(spots.begin(), spots.end(), [](const Spot &a, const Spot &b) { return a.d < b.d; });
	int added = 0;
	for (const Core *c : lacks) for (const Spot &q : spots) {
		const Cum cum = cumulative(q.e->pts);
		const PtS p = point_at(q.e->pts, cum, q.s);
		const Pt &a = q.e->pts[size_t(p.seg)], &b = q.e->pts[size_t(p.seg) + 1];
		const V2 t = norm(b.x - a.x, b.y - a.y), n = q.left ? V2{ -t.y, t.x } : V2{ t.y, -t.x };
		// Two metres for the pavement such a street gets once there are houses.
		const double out = side(q.e->prof, q.left) + ((q.left ? q.e->prof.left : q.e->prof.right).has ? 0.8 : 2.8) + c->deep / 2;
		const Pts rect = corners(p.x + n.x * out, p.y + n.y * out, t, c->wide, c->deep);
		if (!free_at(rect)) continue;
		Way w;
		w.id = FIRST + added * 8;
		for (int i = 0; i < 4; i++) { const Projection::LL at = net.proj.inverse(rect[size_t(i)].x, rect[size_t(i)].y); Node &o = osm.nodes[w.id + 1 + i]; o.lat = at.lat; o.lon = at.lon; w.nodes.push_back(w.id + 1 + i); }
		w.nodes.push_back(w.nodes[0]);
		w.tags.set("building", c->building); w.tags.set(c->key, c->value); w.tags.set("building:levels", std::to_string(c->floors));
		osm.ways.push_back(std::move(w));
		mine.push_back(rect); full.add(bounds(rect), &mine.back());
		added++;
		break;
	}
	return added;
}
} // namespace osmcore::gen
