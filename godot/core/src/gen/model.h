// What the generator works on: map data, options, the road / path / rail network, meshes.
#pragma once
#include <map>
#include <optional>

#include "../util/json.h"
#include "base.h"

namespace osmcore::gen {

// ---------- map data (osm.js) ----------
struct Node { double lat = 0, lon = 0; Tags tags; };
struct Way { int64_t id = 0; std::vector<int64_t> nodes; Tags tags; };
struct Member { bool way = false; int64_t ref = 0; std::string role; };
struct Relation { int64_t id = 0; std::vector<Member> members; Tags tags; };
struct Osm {
	OrderedMap<int64_t, Node> nodes;
	std::deque<Way> ways;
	std::deque<Relation> relations;
	std::vector<Projection::LL> buildings;      // centres only (queries without outlines)
	bool has_buildings = false;
	std::string error;
	const Way *way(int64_t id) const;
private:
	mutable std::unordered_map<int64_t, const Way *> by_id_;
};
void parse_osm(std::string_view text, Osm &out);            // Overpass JSON or OSM XML
std::string overpass_query(const Box &b);
struct Extent { double lat = 0, lon = 0, half = 0; std::string error; };
Extent file_extent(std::string_view text);

// ---------- terrain (terrain.js) ----------
class HeightGrid {
public:
	double x0 = 0, step = 1, origin = 0;
	int n = 0;
	std::vector<float> data;
	double sample(double x, double y) const {
		const double fx = jmax(0, jmin(n - 1.000001, (x - x0) / step)), fy = jmax(0, jmin(n - 1.000001, (y - x0) / step));
		const int i = int(std::floor(fx)), j = int(std::floor(fy));
		const double u = fx - i, v = fy - j;
		const float *d = data.data() + j * n + i;
		return (double(d[0]) * (1 - u) + double(d[1]) * u) * (1 - v) + (double(d[n]) * (1 - u) + double(d[n + 1]) * u) * v;
	}
};
std::vector<std::string> terrain_tiles(const Projection &p, double half, std::string *error);
// tile(url) -> 256 x 256 RGB, or null.
bool load_terrain(const Projection &p, double half, const std::function<const uint8_t *(const std::string &)> &tile, HeightGrid &out);

// ---------- options (generator.js DEFAULTS) ----------
struct Options {
	double lat = 0, lon = 0, half = 300;
	std::string country, marking_style = "auto", driving_side = "auto";
	bool infer_sidewalks = true, built_up_only = true, include_paths = true, include_areas = true, include_tunnels = false, elevate_bridges = true, markings = true, parking = true,
		infer_parking = true, controls = true, crossings = true, ground = true, railways = true, rail_detail = true, bridge_structures = true, buildings = true, roof_stairs = true, more_stairs = true, earthworks = true, ridged_roofs = true, road_tunnels = true, rail_tunnels = true, joined_buildings = true, curbstones = true, adverts = true, hydrants = true, street_objects = true, scenery = true, works = true, sites = true, road_boards = true, guard_rails = true, turn_lanes = true, highways = true, subways = true, churches = true, merged_junctions = true, clean_streets = true, lifts = true, building_tags = true,     // these: beyond what the web edition does
		landcover = true, trees = true, furniture = true, infer_lamps = true, landuse = true, signs = true, decals = true, shop_signs = true, urban_ground = true, props = true,
		parked_vehicles = true, districts = true;
	double sidewalk_width = 2.0, curb_height = 0.15, bridge_height = 5.5, ramp_grade = 0.06, rail_ramp_grade = 0.025, crossing_width = 3.0, prop_density = 1, max_trees = 12000,
		grade_smoothing = 20, max_grade = 0.2, max_rail_grade = 0.035, densify_step = 8, built_up_density = 1.5, ground_cells = 300, ground_falloff = 12,
		smooth_segment = 10;                    // m; road segments longer than this are curved (smooth.cpp), 0: none
	// Of another time (era.cpp, eras/*.json); 0: nothing of it. raise: the share of houses that grew, by up to raise_by
	// metres; pipes, screens, strips: the share of them with such on their walls; skyways: of pairs with a bridge between them.
	// bridges: of the walls that could have one high above a street, in Nocturne only (deco.cpp).
	// towers: of large plots with a slim tower, up to towers_to metres; the other houses get flat roofs (deco.cpp).
	// twin_lamps: street lamps with two arms, one every so many metres; kiosks: food stands as stepped kiosks.
	double twin_lamps = 0, kiosks = 0;
	bool core_houses = true;                    // what story and jobs need is built where the map has too few houses (core_houses.cpp)
	double raise = 0, raise_by = 0, pipes = 0, screens = 0, strips = 0, skyways = 0, towers = 0, towers_to = 200, bridges = 0;
	std::string region;                         // JSON: how houses look here (region.cpp, regions/*.json)
	bool other_time() const { return towers > 0 || twin_lamps > 0 || kiosks > 0 || raise > 0 || pipes > 0 || screens > 0 || strips > 0 || skyways > 0; }
	void apply(const Json &settings);
};

// ---------- profiles (profile.js) ----------
struct RoadClass { const char *name; int lanes2, lanes1; double lane_w, curb_r; bool infer, edge_lines; double dash, gap; int rank; bool link, no_markings; };
const RoadClass *road_class(std::string_view cls);
inline int road_rank(std::string_view cls) { auto c = road_class(cls); return c ? c->rank : 0; }
struct Park { bool on = false; double width = 0; std::string orientation; bool marked = false, on_street = false, inferred = false; };
struct Cyc { bool on = false, lane = false; double width = 0; bool advisory = false; };
struct Walk { bool has = false; double width = 0; std::string src; };
struct BusDir { std::vector<int> idx; int outer = 0; };
struct Profile {
	std::string cls, material, urban, group, service;
	double travel = 0, hwL = 0, hwR = 0, width = 0, curb_radius = 0, raise = 0, gauge = 0;
	double shoulderL = 0, shoulderR = 0;        // hard shoulder of a motorway, part of hwL, hwR
	Park parkL, parkR;
	Cyc cycL, cycR;
	BusDir bus_fwd, bus_bwd;
	int lanes = 0, lanes_fwd = 0, lanes_bwd = 0, layer = 0, tracks = 1;
	bool lanes_tagged = false, oneway = false, markings = false, bridge = false, sidewalk = false, bed = false, tunnel = false;
	int embedded = -1;                          // tracks in the street: 1 yes, 0 no, -1 decide from geometry
	Walk left, right;
};
struct WayKind { enum { None, Road, Path, Crossing, Area, Rail } kind = None; std::string cls, material, style; bool island = false; };
constexpr double TUNNEL_CLEAR = 4.7, TUNNEL_COVER = 5.7, TUNNEL_GRADE = 0.07, TUNNEL_TURN = 5;     // headroom, floor to street level, steepest
constexpr double RAIL_CLEAR = 6.1, RAIL_COVER = 7.1, RAIL_STEEP = 0.12;      // the same for tracks: room for the wire
constexpr double RAIL_TOP = 0.6;                // running surface above the formation
bool left_hand_country(std::string_view cc);
std::optional<double> parse_length(Str v);
bool is_bridge(const Tags &t);
bool is_tunnel(const Tags &t);
std::string crossing_style(const Tags &t);
WayKind area_kind(const Tags &t);
WayKind classify_way(const Way &w);
std::vector<std::string_view> turn_lanes(const Tags &t, bool forward, int lanes);
Profile road_profile(const Way &w, const std::string &cls, const Options &o);
Profile path_profile(const Way &w, const std::string &cls, const Options &o);
Profile rail_profile(const Way &w);
Profile flip_profile(const Profile &p);
std::string road_key(const Profile &p);
std::string path_key(const Profile &p);
std::string rail_key(const Profile &p);

// ---------- curves through the mapped nodes (smooth.cpp) ----------
struct SmoothCurves {
	struct Item { int group; double hw; std::vector<int64_t> nodes; std::vector<V2> at; std::vector<uint8_t> tagged; };     // group: 0 road, 1 track, 2 path
	using Key = std::pair<int64_t, int64_t>;    // node ids, the smaller first
	std::map<Key, std::vector<V2>> points[3];   // extra points between two nodes
	std::unordered_map<int64_t, V2> moved;
	void build(const std::vector<Item> &items, double min_seg);
};

// ---------- network (network.js) ----------
struct EdgeSeg { const Way *way; bool fwd; };
struct Squeeze { bool from_start; std::vector<double> s, off; double s_free, s_free_sw; };
struct Cap { bool on = false; Pt L, R; V2 nL, t; double h = 0, sink = 0; };
struct ControlLine { double s, lo, hi; std::string kind; bool to_end; std::string src; int64_t node; };
struct Arrow { double s; int sign; double u; std::vector<std::string> kinds; };
struct Controls { std::vector<ControlLine> lines; std::vector<Arrow> arrows; bool turn_to_end = false, turn_to_start = false; };
// Trimmed centreline of an edge, as drawn.
struct Trimmed { bool on = false; Pts P; Frames fr; Cum cum; double tA = 0, tB = 0, w0 = 0, w1 = 0; std::vector<double> bL, bR; std::vector<uint8_t> swL, swR; };
struct Edge {
	bool ring = false;                          // part of a roundabout, tagged as one or not
	Pts pts;
	std::vector<EdgeSeg> segs;
	Profile prof;
	const Way *way = nullptr;
	std::vector<int64_t> way_ids;
	int64_t a = 0, b = 0;
	int index = 0;
	Cum cum;
	double L = 0;
	std::vector<Squeeze> squeezeL, squeezeR;
	std::vector<Squeeze> flareL, flareR;        // wider here than it is: where a turning lane leaves (off: from the centre line)
	std::string district, road_mat, sw_mat;
	Trimmed tp;
	bool inner = false;                         // lies within a merged junction: neither drawn nor driven (junctions.cpp)
	bool has_ctl = false;
	Controls ctl;
	Pts run;                                    // rail: running line
	std::vector<double> track_offsets;
};
struct End { Edge *edge; bool at_start; bool solved = false; double trim = 0; bool contL = false, contR = false; V2 dir; Cap cap; };
struct Corner { int i, j; double phi; enum { Direct, Fillet, Median } type = Direct; Pts arc, outer; bool has_outer = false, sidewalk = false, joint = false; double r = 0, wa = 0, wb = 0; bool curve = false, nose = false; };      // curve: from cut to cut, nose: round a median
struct Solution { std::vector<int> order; std::vector<Corner> corners; std::vector<double> trims; };
struct EndDesc { V2 dir; double hwL, hwR, r, swL, swR, max_trim, min_trim; V2 at{}; double len = 100; };
struct Junction {
	int64_t id = 0;
	double x = 0, y = 0, h = 0, lift = 0, sink = 0;
	const Tags *tags = nullptr;
	std::vector<End> ends;
	bool solved = false, merged = false;
	std::vector<uint8_t> reach;                 // merged: from arm i one gets to arm k [i * n + k]
	Solution sol;
	std::vector<EndDesc> desc;
};
Solution solve_junction(double jx, double jy, const std::vector<EndDesc> &ends);
double corner_arc(V2 c, V2 di, V2 dj, double phi, double r, Pts &out);
struct Graph { std::deque<Edge> edges; OrderedMap<int64_t, Junction> junctions; };
// ---------- several nodes, one junction (junctions.cpp) ----------
EndDesc describe(const Edge &e, bool at_start, double aim);
Solution solve_merged(double jx, double jy, const std::vector<EndDesc> &ends);
void merge_junctions(Graph &g);
struct RoadInfo { double hw, tx, ty, h; int count; bool interior; };
struct Crossing { Pts pts; const Way *way; std::string style; double width; bool bridge; int layer; };
struct CrossingNode { int64_t id; double x, y, h, hw, tx, ty; std::string style; const Tags *tags; };
struct OsmRef { char type = 'w'; int64_t id = 0; const Tags *tags = nullptr; };     // w(ay), r(elation), n(ode)
struct Area { Pts pts; Rings holes; OsmRef osm; std::string cls, material; bool island; };
struct Footprint { Pts outer; Rings holes; const Tags *tags; OsmRef osm; bool part; std::string landuse; };
void weld_outlines(std::vector<Footprint> &houses);     // corners that nearly touch a neighbour are put on its wall (masonry.cpp)

struct Cover {                                  // land cover or land use polygon (landscape.js)
	std::string cls;
	Pts outer;
	Rings holes;
	double area = 0;
	OsmRef osm;
	bool sea = false, pool = false;
	std::string sport, kind;
};
struct Net {
	const Osm *osm = nullptr;
	Projection proj;
	double half = 0;
	const HeightGrid *terrain = nullptr;
	Graph road, path, rail;
	std::vector<Crossing> crossings;
	std::vector<CrossingNode> crossing_nodes;
	std::unordered_set<int64_t> crossing_way_nodes;
	std::vector<Area> areas;
	std::vector<Footprint> footprints;
	std::vector<Pt> building_centres;
	OrderedMap<int64_t, RoadInfo> road_info;
	std::unordered_map<int64_t, V2> ring;       // nodes of roundabouts: the middle of it
	std::deque<Way> cut_ways;                   // ways with missing nodes dropped
};
std::vector<V2> tracks_below(const Net &net);                       // wells.cpp
bool of_station(const Net &net, const Way &w, const std::vector<V2> &tracks);
Rings assemble_rings(const std::vector<std::vector<int64_t>> &ways, const std::function<Pts(const std::vector<int64_t> &)> &points);
std::vector<std::vector<int64_t>> assemble_ids(const std::vector<std::vector<int64_t>> &ways);
void build_network(const Osm &osm, const Options &o, const HeightGrid *terrain, Net &net);
int add_core_houses(const Net &net, Osm &osm);                     // core_houses.cpp

// ---------- meshes (meshbuf.js) ----------
class MeshBuf {
public:
	std::string group, material;
	std::vector<double> pos;
	std::vector<float> uv;
	std::vector<uint32_t> idx;
	std::vector<int> tri;                       // feature per triangle

	int count() const { return int(pos.size() / 3); }
	int v(double x, double y, double h, double u, double w) {
		pos.insert(pos.end(), { x, h, -y });
		uv.push_back(float(u)); uv.push_back(float(w));
		return int(pos.size() / 3) - 1;
	}
	void t(int a, int b, int c, int f) { idx.insert(idx.end(), { uint32_t(a), uint32_t(b), uint32_t(c) }); tri.push_back(f); }
	void t_up(int a, int b, int c, int f, bool down = false) {
		const double *p = pos.data();
		const double ax = p[a * 3], ay = -p[a * 3 + 2], bx = p[b * 3], by = -p[b * 3 + 2], cx = p[c * 3], cy = -p[c * 3 + 2], cr = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
		if (std::fabs(cr) < 1e-10) return;
		if ((cr > 0) != down) t(a, b, c, f); else t(a, c, b, f);
	}
	// Strip between two polylines A (left) and B (right); uvA(i), uvB(i) -> Span.
	template <class UA, class UB>
	void strip(const Pts &A, const Pts &B, int f, UA uvA, UB uvB, bool down = false) {
		const int n = int(A.size());
		if (!n) return;
		const int base = count();
		for (int i = 0; i < n; i++) {
			const Span ua = uvA(i), ub = uvB(i);
			v(A[i].x, A[i].y, A[i].h, ua.first, ua.second);
			v(B[i].x, B[i].y, B[i].h, ub.first, ub.second);
		}
		for (int i = 0; i < n - 1; i++) {
			const int a0 = base + 2 * i, b0 = a0 + 1, a1 = a0 + 2, b1 = a0 + 3;
			if (down) { t_up(a0, b1, b0, f, true); t_up(a0, a1, b1, f, true); }
			else { t_up(a0, b0, b1, f); t_up(a0, b1, a1, f); }
		}
	}
	// Vertical wall along a polyline: side +1 faces the left of the direction, -1 the right.
	void wall(const Pts &p, const std::vector<double> &top, const std::vector<double> &bot, int side, int f);
	template <class T, class B>
	void wall_by(const Pts &p, T top, B bot, int side, int f) {
		std::vector<double> a(p.size()), b(p.size());
		for (size_t i = 0; i < p.size(); i++) { a[i] = top(int(i)); b[i] = bot(int(i)); }
		wall(p, a, b, side, f);
	}
	void cap(const Pt &p, const Pt &q, double top0, double bot0, double top1, double bot1, V2 face, int f);
	// Convex planar face wound so that its normal points along `dir` (x, y, h).
	void face(const Pts &p, const Pt &dir, int f, const std::vector<Span> *uvs = nullptr);
	void box(const Pts &corners, double h0, double h1, int f);       // 4 corners, no bottom
	int polygon(const Pts &p, int f, const Pt *center = nullptr);
};
class MeshSet {
public:
	MeshBuf &get(std::string_view group, std::string_view material);
	MeshBuf &get(std::string_view both) { return get(both, both); }
	std::deque<MeshBuf> all;
	bool under = false;                         // what comes now lies in a tunnel
private:
	std::unordered_map<std::string, MeshBuf *> map_;
};

struct Feature { std::string kind, cls; int64_t way = 0; bool has_under = false, passage = false, listed = false; double under = 0; };
struct Style {
	bool us = false, left_hand = false, coloured_cycle = false, red_bus = false;
	// Those of a region (regions/*.json, "streets"); as ever without one.
	double dash = 0, gap = 0;                   // of the line in the middle
	int kerb = 0;                               // yellow lines at the edge where nobody may park
	bool zigzag = false;                        // before and after zebras
	std::string park = "marking_white", slow = "SLOW", stop = "STOP";      // lines of parking bays; the words before zebras and stop lines
	enum { Blocks, Double, Teeth } yield = Blocks;
};

} // namespace osmcore::gen
