// One generation run: the network, the meshes made so far, and the parts that add to them.
#pragma once
#include <algorithm>
#include <array>
#include <deque>
#include <map>
#include <memory>
#include "model.h"
#include <unordered_set>

namespace osmcore::gen {

struct Traffic;
using HeightFn = std::function<double(double, double)>;

// Slopes beside raised ways (earthworks.cpp): a height field, very low where there are none.
struct Mounds { double half = 0; int N = 0; std::vector<float> H; double sample(double x, double y) const; };
// Ground surface: flat, or a height grid shaped by the ways. H always holds the grid.
struct Ground {
	bool flat = true;
	double h = 0, half = 0, step = 1;
	int n = 1, N = 2;
	std::vector<float> H;
	std::shared_ptr<Mounds> mounds;
	double sample(double x, double y) const;    // without the mounds
	// Height of a draped layer above the ground, by draw order z.
	double lift(double z) const { return flat ? 0.0008 + 0.0024 * z : 0.01 * z; }
};
struct Region {
	std::string name, kind, place;              // kind: admin, place, nodes
	double level = 0, area = 0;
	int admin_level = -1, id = 0, parent = -1, cells = 0;
	bool approximate = false;
	struct Ring { Pts outer; Rings holes; };
	std::vector<Ring> rings;
	OsmRef osm;
	Pt label;
	// Node districts: the place node, and the polygon of the same name it extends.
	V2 site;
	std::string alias_name;
	bool alias = false;
};
struct Place { std::string name, place; double x, y; int64_t id; };
struct Districts {
	std::string mode;
	double cs = 10, half = 0;
	int n = 0;
	std::vector<int16_t> grid;
	std::vector<Region> regions;
	struct Line { int id; double level; std::vector<float> pts; };
	std::vector<Line> lines;
};
struct ParsedDistricts { std::vector<Region> regions; std::vector<Place> places; };

struct Tri { Pt a, b, c; };
// Collision outline (x, y pairs) with its width and height.
struct Barrier { std::vector<float> pts; double w = 0; double h = -1; };
struct Seat { double x, y, h, yaw; std::string kind; bool sit; };
struct Knock { double x, y, h, H; std::string kind; int f; int lamp = -1; double extra = 0; };
struct RoofPath { std::string kind; Pts path; double top = 0; };
struct ParkedCar { double x, y, h, yaw; bool van; double L, W, H; uint32_t colour; std::string kind = {}; };      // kind: taxi, caravan
struct Spot { double x, y, r; };                // a circle to keep clear

struct ShopSign { double x, y; std::string word, name, hours; double room = 0; };     // room: how wide its sign may get
using Hours = std::array<std::vector<std::array<int, 2>>, 7>;      // from, to in minutes, Monday first

struct Mover { std::string kind; double x, y, h, yaw, r; };         // what turns: radar, windsock, turbine
// A sign over or beside the motorway: x, y, h is the middle of its lower edge, yaw where it faces.
struct Board { double x, y, h, yaw, w, tall; std::string text; };     // text: see roadboards.cpp
struct Hall { const Footprint *fp; std::string type; Pts outer; double top, gmin, area; bool flat; int f; bool saw = false; };       // saw: works.cpp makes its roof
struct Objects {
	std::vector<ShopSign> shops;
	struct Well { double x, y, h, yaw, len, wide, deep; std::string name; };
	std::vector<Well> wells;                    // stairs of underground stations: the first step, and which way down
	std::vector<double> work_lights, stacks;    // x, y, h, kind (works.cpp, Light); x, y, h, r, steam
	std::vector<Mover> movers;
	std::vector<Board> boards;
	std::vector<double> statues, jets;          // monuments.cpp: x, y, h, yaw, who, scale, material; x, y, h, r, up, out, drop
	struct Gate { double x, y, h, yaw, len; std::vector<int> nodes; };      // a barrier at a level crossing: its post, where the arm points
	std::vector<Gate> gates;
	struct Stand { double x, y, h, yaw; std::string kind; };
	struct Lift { std::string kind; double x, y, h, top, yaw, roof, in; };      // lifts.cpp: the middle of the floor; yaw away from the wall, in: m from there onto the roof
	std::vector<Lift> lifts;
	std::vector<Stand> ranks, washes, huts;      // town.cpp: where one asks for a taxi, drives in, hides
	std::vector<double> points, lamps, trees, neon, doors;       // doors: x, y, h, which way out, kind, width (walls.cpp)
	std::vector<Barrier> lines;
	std::vector<Seat> seats;
	std::vector<Knock> knock;
	std::vector<ParkedCar> parked;
	std::vector<RoofPath> stairs, roof_links;
};

// A house that looks like its part of the world, kept until the ground is known. kind: RegionStyle::Kind.
struct Regional { const Footprint *fp; int kind, f; double id, top, base; bool flat, cornice; Pts outer; std::string wall, roof; std::vector<Spot> units; double attic = 0; double slope = 0, half = 0; V2 along{ 1, 0 }; Pt mid; bool across = false; };      // attic: how high its steep roof is; of a ridge: m up per m, half the width below it, its course and middle, across the street
// What a house of Nocturne gets on top (deco.cpp): steps of a tower, from and to what height above the street, and a style.
struct DecoPlan {
	struct Step { Pts ring; double z0, z1; };
	const Footprint *fp = nullptr;
	int style = 0, f = -1;
	double H = 0, block = 0, top = 0, base = 0;
	bool parapet = false;
	V2 u;
	Pts outer;
	std::string wall;
	std::vector<Step> steps;
};
// A way on a bridge or on its ramp, as it was built: extent to both sides and the height of its edges.
struct Extent2 { double l, r; };
struct BridgeKind { double depth, parapet, parapet_w, span; };
struct Deck { enum What { Road, Path, Rail }; Pts P; std::vector<Extent2> ext, top; const BridgeKind *kind; int f; What what; bool structure; std::string paving; };
struct Arena {                                  // a stadium, or a hall for games (arenas.cpp)
	bool hall = false, diamond = false;         // diamond: baseball, seats right up to the field
	OsmRef osm;
	Pts ground, hull;                           // what belongs to it; round the pitch
	std::vector<Footprint> parts;               // what the map draws of its stands
	double H = 0;
};
struct Gen {
	MeshSet ms;
	Net &net;
	const Options &o;
	Style style;
	std::vector<Feature> features;
	Objects out;
	std::vector<Cover> covers, uses, urban, fountains;
	std::vector<Spot> monuments;                // where trees keep away (monuments.cpp)
	std::deque<Pts> stair_footprints;           // a deque: Places keeps pointers into it while wells.cpp adds more
	std::deque<Footprint> shells;               // houses the map does not have yet (sites.cpp)
	std::deque<Pts> work_footprints;            // likewise, of what works.cpp and airport.cpp put up
	std::vector<Hall> halls;
	// Moves a point off the carriageway; false: no room beside the road.
	std::function<bool(double &, double &, double)> to_curb;
	// Nearest road point within 60 m.
	std::function<bool(double, double, V2 &)> road_near;
	std::shared_ptr<struct StairPlaces> stairs;
	std::shared_ptr<struct OldTown> old_town;
	std::function<bool(const Pt &, const Footprint *)> old_town_other;       // is p in a house other than this?
	std::unordered_set<const Footprint *> walled;       // houses with walls that stand on the ground
	std::shared_ptr<class Masonry> masonry;
	std::shared_ptr<struct RegionStyle> region; // region.h; null: houses as ever
	std::vector<struct Regional> regional;
	std::deque<struct DecoPlan> deco;           // deco.cpp; empty in a city of today
	std::shared_ptr<SegmentGrid<char>> main_roads;
	std::vector<Arena> arenas;
	std::deque<struct Deck> decks;              // what runs above the ground; decks.cpp
	struct OpenWall { Pt a, b; double deep; };
	std::vector<OpenWall> open_walls;           // arcades and passages: no door there, but `deep` further in
	std::vector<Tri> plaza;                     // triangles of pedestrian squares
	Ground ground;
	Districts districts;
	Traffic *traffic = nullptr;

	Gen(Net &n, const Options &opt) : net(n), o(opt) {}
	int feat(std::string kind, std::string cls = "", int64_t way = 0, const Tags *tags = nullptr);
	int feat(std::string kind, std::string cls, const OsmRef &r) { return feat(std::move(kind), std::move(cls), r.type == 'w' ? r.id : 0, r.tags); }
	bool step(int stage);                       // stages 0, 1, 2 ... until false
	std::shared_ptr<void> open_cuts;            // over the ramps of tunnels
	std::shared_ptr<void> main;                 // state between the stages
};

// ---------- markings.js ----------
constexpr double MARK_DH = 0.012, DECAL_DH = 0.006;
void ribbon(MeshBuf &buf, const Pts &P, double width, double dh, int f);
void line(MeshBuf &buf, const Pts &P, double width, double dash, double gap, double dh, int f, double margin = 0, const std::vector<Span> &solid = {});
bool lane_interval(const Profile &p, bool toward_end, bool left_hand, Span &iv);
struct Zones { std::vector<Span> fwd, bwd; };
void lane_markings(Gen &g, const Pts &P, const Frames &fr, const Profile &p, int f, const Zones &z);
void parking_marks(Gen &g, const Pts &P, const Cum &cum, const Profile &p, int f, const std::vector<double> &bL, const std::vector<double> &bR);
void control_line(Gen &g, const Pts &P, const Cum &cum, double s, double lo, double hi, bool stop, int f, int dir = 1);
std::vector<std::string> turn_kinds(std::string_view v);
void turn_arrow(Gen &g, const Pts &P, const Cum &cum, double s0, int sign, double u, const std::vector<std::string> &kinds, int f);
void crossing_marks(Gen &g, const Pts &P, const std::string &style, double width, int f);

// ---------- decals.js ----------
struct OnLine { double x, y, h; V2 t; };
OnLine point_off(const Pts &P, const Cum &cum, double s, double u);
void curb_shadow(MeshBuf &buf, const Pts &curb, const Pts &inner, int f, double lift = 0.004);
void curb_shadow_along(MeshBuf &buf, const Pts &P, const Frames &fr, int i0, int i1, double off, double inward, int f);
void disc(MeshBuf &buf, double x, double y, double h, double r, int f, double rot = 0, int sides = 16);
void rect(MeshBuf &buf, double x, double y, V2 axis, double L, double W, double h, int f);
void stencil(MeshBuf &buf, const Pts &P, const Cum &cum, double s0, double u, int dir, const char *word, double lane_w, int f, double length = 2.8);
void chevrons(MeshBuf &buf, const Pt &nose, V2 axis, double w, double len, const HeightFn &h, int f);
void expansion_joint(MeshBuf &buf, const Pts &P, const Cum &cum, double s, double left, double right, int f);

// ---------- bridges.js, rail.js, ground.js ----------
constexpr BridgeKind BRIDGE_ROAD{ 1.0, 1.0, 0.3, 30 }, BRIDGE_PATH{ 0.5, 1.1, 0.08, 20 }, BRIDGE_RAIL{ 1.2, 1.0, 0.3, 30 };
inline bool is_deck(const Pt &q) { return q.bridge >= 0.999; }
inline bool any_deck(const Pts &P) { for (const Pt &q : P) if (is_deck(q)) return true; return false; }
using PierGrid = SegmentGrid<double>;
PierGrid &pier_obstacles(Gen &g, std::unique_ptr<PierGrid> &grid);
Extent2 zone_widths(const Profile &p);     // cycle track and sidewalk
void bridge_structure(MeshSet &ms, const Pts &P, const Frames &fr, const std::vector<Extent2> &ext, const std::vector<Extent2> &top, const BridgeKind &c, int f, const HeightFn &ground, PierGrid &obstacles, const std::vector<uint8_t> *open_l = nullptr, const std::vector<uint8_t> *open_r = nullptr);      // open: no parapet there
void emit_decks(Gen &g, const HeightFn &ground, const std::function<PierGrid &()> &obstacles);       // decks.cpp
void emit_rails(Gen &g, const HeightFn &surface, const HeightFn &ground_at, const std::function<PierGrid &()> &obstacles);
constexpr double GROUND_DROP = 0.08, WALL_FOOT = 0.12;
Ground add_ground(Gen &g, int f, const std::vector<Tri> &areas);

// ---------- tunnels.cpp ----------
bool roofed(const Junction &j);                 // all its roads are tunnels
// The way of a lane across a junction. early: it turns within so many metres, where a wall is close.
Pts bezier(const Pt &p0, V2 t0, const Pt &p1, V2 t1, double early = INF);
void emit_tunnels(Gen &g);
void carve_cuts(Gen &g);
bool over_pit(const Gen &g, double x, double y);
void add_open_cut(Gen &g, const Pts &quad, double floor);          // a hole in all that lies on the ground there
void clean_streets(Gen &g);                    // pavements.cpp: where streets, pavements and crossings meet
void emit_wells(Gen &g, struct Places &pl, const HeightFn &surface);  // wells.cpp
bool by_well(const Gen &g, double x, double y, double off);

// ---------- earthworks.cpp ----------
std::shared_ptr<Mounds> add_mounds(Gen &g);
double track_clearance(const Net &net, const Pts &outer);   // how high a roof has to be for the trains below it; -INF: no track
void canopy_edge(Gen &g, const Pts &outer, double top, int f);
void canopy_posts(Gen &g, const Pts &outer, double under, const HeightFn &ground_at, int f);

// ---------- coast.js, urban.js, districts.js, landscape.js ----------
std::vector<Cover> sea_areas(const Net &net);
std::vector<Cover> urban_areas(const Gen &g, const std::vector<Region> &regions);
ParsedDistricts parse_districts(const Net &net);
Districts build_districts(const Net &net, const ParsedDistricts &p, const HeightFn &top);
void parse_areas(const Net &net, std::vector<Cover> &covers, std::vector<Cover> &uses);
const Cover *land_use_at(const std::vector<Cover> &uses, double x, double y);
inline std::string land_use(const std::vector<Cover> &uses, double x, double y) { const Cover *c = land_use_at(uses, x, y); return c ? c->cls : ""; }
void drape(MeshBuf &buf, const Pts &outer, const Rings &holes, const Ground &G, double lift, int f, const double *level = nullptr);
double hash2(double a, double b = 0);           // landscape.js hash: 0 .. 1
inline bool in_area(const Pts &outer, const Rings &holes, double x, double y) {
	if (!point_in_ring(x, y, outer)) return false;
	for (const Pts &h : holes) if (point_in_ring(x, y, h)) return false;
	return true;
}
inline bool in_area(const Cover &c, double x, double y) { return in_area(c.outer, c.holes, x, y); }
struct Bounds { double x0 = INF, y0 = INF, x1 = -INF, y1 = -INF; void add(double x, double y) { x0 = jmin(x0, x); y0 = jmin(y0, y); x1 = jmax(x1, x); y1 = jmax(y1, y); } };
inline Bounds bounds(const Pts &p) { Bounds b; for (const Pt &q : p) b.add(q.x, q.y); return b; }
// Buildings as one solid (masonry.cpp).
struct Lin { double a = 0, b = 0, c = 0; double at(double x, double y) const { return a * x + b * y + c; } };     // a plane: height over x, y
struct Solid {
	int owner = 0;                              // solids of one house do not cut each other
	bool grounded = true, part = false;
	double base = 0;
	std::vector<Lin> top;                       // the roof: the lowest of these
	std::vector<std::array<Pt, 3>> cells;       // the footprint in triangles
	std::vector<std::pair<Pt, Pt>> rim;         // its outline, the outside to the right
	Bounds box;
	void cell(const Pt &a, const Pt &b, const Pt &c);
	void outline(const Pts &outer, const Rings &holes);
	bool has(double x, double y) const;
	double top_at(double x, double y) const;
	bool on_rim(V2 m, V2 n) const;
};
class Masonry {
public:
	std::vector<Solid> solids;
	int add(Solid s);
	// A piece of a wall: from and to (0 to 1 along a -> b), and below and above the heights at both.
	using Piece = std::function<void(double t0, double t1, double lo0, double lo1, double hi0, double hi1)>;
	void wall(int me, const Pt &a, const Pt &b, const Piece &emit) const;        // the outside is to the right
	// A roof in convex pieces on the plane z. false: nothing covers it, and nothing was emitted.
	bool cover(int me, const std::vector<Pts> &convex, const Lin &z, const std::function<void(const Pts &)> &emit) const;
	bool hidden(int me, const Pt &p, double r, double z) const;                  // is something of r m at p inside another house?
	std::vector<Span> free_edge(int me, const Pt &a, const Pt &b, bool part) const;
private:
	static int at(double v) { return int(std::floor(v / 25)); }
	std::map<std::pair<int, int>, std::vector<int>> grid_;
	std::vector<int> near(const Bounds &b, int owner) const;
	std::vector<double> cuts(const Pt &a, const Pt &b, const std::vector<int> &others) const;
	static void order(std::vector<double> &ts, double l);
};
// Crossings of a horizontal line with rings, sorted.
std::vector<double> scan_row(const Pts &outer, const Rings &holes, double y);


// ---------- small helpers for things that stand around ----------
double hash3(double a, double b = 0, double c = 0);
// Deterministic random stream for a key.
struct Stream {
	double a, k;
	int i = 0;
	Stream(double a, double b = 0, double c = 0) : a(a), k(b * 7919 + c) {}
	double operator()() { return hash3(a, k, i++ * 2654435761.0); }
	int below(int n) { return int(std::floor((*this)() * n)); }
};
// Corners of a len x wid rectangle around c, len along u.
inline Pts corners(double x, double y, V2 u, double len, double wid) {
	const double nx = -u.y, ny = u.x;
	Pts p;
	for (auto [a, b] : { std::pair<int, int>(1, 1), std::pair<int, int>(-1, 1), std::pair<int, int>(-1, -1), std::pair<int, int>(1, -1) })
		p.push_back(pt(x + u.x * a * len / 2 + nx * b * wid / 2, y + u.y * a * len / 2 + ny * b * wid / 2));
	return p;
}
inline Pt at_h(const Pt &q, double h) { return pt(q.x, q.y, h); }
struct AlongPt { double x, y, h, tx, ty; int i; };
AlongPt along(const Pts &P, const Cum &cum, double s, double lat);
// Things in square cells by their bounding box.
template <class T>
class Buckets {
public:
	explicit Buckets(double cell) : cell_(cell) {}
	void add(const Bounds &b, T v) { for (int i = f(b.x0); i <= f(b.x1); i++) for (int j = f(b.y0); j <= f(b.y1); j++) map_[key(i, j)].push_back(v); }
	void put(double x, double y, T v, int di = 0, int dj = 0) { map_[key(f(x) + di, f(y) + dj)].push_back(std::move(v)); }
	const std::vector<T> &at(double x, double y, int di = 0, int dj = 0) const { static const std::vector<T> none; auto it = map_.find(key(f(x) + di, f(y) + dj)); return it == map_.end() ? none : it->second; }
private:
	int f(double v) const { return int(std::floor(v / cell_)); }
	static int64_t key(int i, int j) { return int64_t(i) * 100003 + j; }
	double cell_;
	std::unordered_map<int64_t, std::vector<T>> map_;
};
struct WayRef { double w; const Edge *road, *path; };
// What props and parked cars ask about a place.
struct Places {
	const Net &net;
	SegmentGrid<WayRef> ways{ 20 };
	Buckets<const Pts *> buildings{ 25 };
	std::vector<const Cover *> bare;
	explicit Places(Gen &g);
	bool near_way(double x, double y, double extra);
	bool in_building(double x, double y, double pad = 0) const;
	bool on_bare(double x, double y) const { for (const Cover *c : bare) if (in_area(*c, x, y)) return true; return false; }
	struct Hit { Near c; bool left; double hw, depth; V2 t; };
	bool carriageway(double x, double y, Hit &best);
	bool to_curb(double &x, double &y, double gap = 0.6);
};
inline std::vector<double> heights(const Pts &P, double dh = 0) { std::vector<double> h; for (const Pt &q : P) h.push_back(q.h + dh); return h; }
void kerb(MeshSet &ms, const Pts &edge, double hc, int side, int f, double foot = 0, bool closed = false);
void edging(MeshSet &ms, const Pts &edge, int side, int f, bool closed = false);
void hydrant(MeshSet &ms, const char *group, double x, double y, double h, int f);
void poster(MeshSet &ms, const char *group, const char *mat, double x, double y, V2 n, double W, double z0, double z1, int f, int at = 0);
const char *street_object_kind(const Tags &t);       // street_objects.cpp; null: none
double street_object(Gen &g, std::string_view kind, double x, double y, double h, V2 u, V2 n, const Tags &t, int f, double id, Barrier &row);
void emit_fence(Gen &g, Places &pl, const HeightFn &surface, const Pts &line, const Tags &t, double id, const std::vector<V2> &gates);     // scenery.cpp
void emit_jersey(Gen &g, Places &pl, const HeightFn &surface, const Pts &line);
bool has_sport(const Cover &c);                 // draws its own lines
void emit_scenery(Gen &g, Places &pl, const HeightFn &surface);
bool is_fountain(const Tags &t);                // monuments.cpp
bool is_tap(const Tags &t);                     // one drinks from it
void emit_monuments(Gen &g, Places &pl, const HeightFn &surface);
void plan_arenas(Gen &g);                       // arenas.cpp: before the houses are built; then
void emit_arenas(Gen &g, Places &pl, const HeightFn &surface);
void billboard(Gen &g, double x, double y, V2 n, double W, double z0, int f, int at = 0);
double cover_z(std::string_view cls);           // draw order of a land cover or land use class, 0 if none
double use_z(std::string_view cls);
bool parse_hours(std::string_view text, Hours &out);
std::string places_json(const Gen &g);
std::string neon_key(const std::string &word, int colour);
constexpr int NEON_COLOURS = 7, BIKE_COLOURS = 6;
void bike_mesh(MeshSet &ms, double x, double y, double yaw, double h, int colour, int f);
void emit_landscape(Gen &g, const HeightFn &surface);
const char *work_kind(const Tags &t);           // works.cpp: chimney, silo ...; null: a house or nothing
void emit_works(Gen &g, Places &pl, const HeightFn &surface);
void tower_crane(Gen &g, Places &pl, const HeightFn &surface, double x, double y, double h, double H, V2 u, int f);
void site_container(Gen &g, double x, double y, V2 u, double L, double z0, int f, double dice);
// clear: m to the nearest way (-1: as usual, -100: anywhere but in a wall); tone: things of one tone have one colour.
struct Thing { const char *kind; double x, y, yaw; double clear = -1; int tone = -1; };
void sweep(MeshBuf &buf, const Pts &pts, double W, double h0, double Hh, int f);      // a box along a line
// ---------- churches.cpp ----------
enum HolyRole { NoChurch, Nave, Aisle, Arm, Tower };
enum HolyStyle { Gothic, Romanesque, Baroque };
struct HouseBox { bool ok = false; double cx = 0, cy = 0; V2 u, v; double A = 0, B = 0; };       // the box around a house, u along its longer side
HouseBox house_box(const Pts &pts);
// How a part of a church looks. eave, roofH: heights (0: as the map says); u: towards the front.
struct Holy {
	int role = NoChurch, style = Gothic;
	bool rich = false, small = false, mapped = false, portal = false, clock = false, turret = false, fleche = false, apse = false, west = false, rose = false;
	const char *wall = "church_stone", *roof = "church_slate", *spire = "church_slate";
	double id = 0, eave = 0, roofH = 0, reach = 0, over = 0, upper = 0, inner = 0, roofH_done = 0;      // reach, over: from the aisle to the wall of the nave and how high that is; upper: how high the aisles beside it are
	std::string shape;
	V2 u{ 1, 0 };
	const Footprint *of = nullptr;
};
struct HolyPart { Footprint fp; Holy look; };
struct WallBit { int edge; double s0, s1, lo0, lo1, hi0, hi1; };       // what is left to see of a wall
bool is_church(const Tags &t);
bool plan_church(const Gen &g, const Footprint &fp, const Pts &mapped, std::deque<HolyPart> &store, std::vector<HolyPart *> &out);      // mapped: the parts of it that are on the map
Holy church_style(const Gen &g, const Footprint &fp);
Holy part_of_church(const Gen &g, const Footprint &whole, const Footprint &part, bool under, bool topped);
void dress_church(Gen &g, const Holy &h, const std::vector<WallBit> &bits, const Pts &ring, double base, double top, double roofH, const std::function<double(const Pt &)> &roof, const HouseBox &box, const HeightFn &ground, int f);
bool loft_shape(const std::string &s);
void emit_loft(Gen &g, const std::string &shape, const char *mat, const Pts &ring, const HouseBox &box, double top, double H, int f);
// ---------- town.cpp ----------
void emit_town(Gen &g, Places &pl, const HeightFn &surface, std::vector<Spot> &avoid);      // avoid: gets places where no car may stand
void emit_wash(Gen &g, double x, double y, double h, V2 u, double L, double W);
bool is_wash(const Footprint &fp, double &x, double &y, V2 &u, double &L, double &W);
void emit_mapped_noise(Gen &g, Places &pl, const HeightFn &surface, const Pts &line);      // guardrails.cpp
void put_things(Gen &g, Places &pl, const std::vector<Thing> &list);      // props.cpp: those that have room there
struct StairPlan;
bool is_shell(const Tags &t);                   // sites.cpp
std::deque<Footprint> plan_shells(const Gen &g, const std::function<bool(const Pt &)> &taken);
double emit_shell(Gen &g, const Footprint &fp, const HeightFn &ground, int &f);
void dress_scaffold(Gen &g, const StairPlan &plan, const HeightFn &foot, int f);
struct CarPark { Pt o; V2 e1, e2; double L1 = 0, L2 = 0, w = 5, z0 = 0, lo = 0, H = 0; };      // corner of the way in, along the first ramp, inwards
bool plan_car_park(const Gen &g, const Footprint &fp, const HeightFn &ground, CarPark &c);      // carpark.cpp
void emit_car_park(Gen &g, const Footprint &fp, const CarPark &c);
void emit_gates(Gen &g);                        // after build_rail_graph
void wrap_scaffold(Gen &g, const Pts &ring, double top, const HeightFn &foot, int f, double id, const std::function<bool(const Pt &)> &free);
void emit_sites(Gen &g, Places &pl, const HeightFn &surface);
void airport_covers(const Net &net, std::vector<Cover> &covers);      // airport.cpp
void emit_airport(Gen &g, Places &pl, const HeightFn &surface);
void control_tower(Gen &g, Places &pl, double x, double y, double h, double H, double r, int f);
void radar(Gen &g, Places &pl, double x, double y, double h, double H, int f);
void emit_road_boards(Gen &g, const HeightFn &surface);               // roadboards.cpp
void emit_guard_rails(Gen &g, Places &pl, const HeightFn &surface);   // guardrails.cpp
void emit_mapped_rail(Gen &g, Places &pl, const HeightFn &surface, const Pts &line);
bool guarded(const Profile &p);                                       // gets guard rails
void emit_props(Gen &g, Places &places);
void emit_parked(Gen &g, Places &places, const std::vector<Spot> &avoid);
void emit_neon(Gen &g, const HeightFn &ground_at, std::vector<double> &out);
void emit_signs(Gen &g, const HeightFn &surface);
void emit_buildings(Gen &g, const HeightFn &ground_at);
void emit_roof_stairs(Gen &g, const HeightFn &ground_at, const HeightFn &foot_at);
// ---------- lifts.cpp ----------
void emit_lifts(Gen &g, const HeightFn &ground_at);
struct LiftAsk {
	HeightFn ground;
	std::function<bool(double, double, V2 &)> road_near;
	std::function<bool(const Pt &, bool walk)> free;       // walk: the sidewalk will do
	std::function<void(const Pt &)> mark;
};
bool plan_lift(Gen &g, const struct FlatRoof &r, const LiftAsk &ask, bool site);      // a mast with a cabin, up a wall to the roof
bool plan_cradle(Gen &g, const struct FlatRoof &r, const LiftAsk &ask);              // a platform on ropes from the roof
void emit_billboards(Gen &g, const HeightFn &ground_at);
struct Front;                                   // kit.h
struct Block { const Pts *outer; double top; const Footprint *fp; bool raised; };       // a house as others see it
std::vector<Block> blocks_of(const Gen &g);
bool stairs_at(const Gen &g, const Pt &p);
void emit_region(Gen &g, const HeightFn &ground_at);  // region.cpp
void emit_era(Gen &g, const HeightFn &ground_at);  // era.cpp
bool plan_deco(Gen &g, const Footprint &fp, const Pts &outer, double area, double height, DecoPlan &P);      // deco.cpp; false: it stays as it is
void emit_deco(Gen &g, const HeightFn &ground_at, const std::function<bool(const Footprint *, const Front &, double s, double z, double out)> &open);

// ---------- traffic graph (traffic/graph.js, traffic/rail.js) ----------
// Arclength of the unmarked crossing at one end of a road edge; false: none there.
bool arm_crosswalk(const Net &net, const Edge &e, const End &end, bool at_end, double &s);
struct Signal { int c, g; };
struct TrafficPath {
	struct Cross { int cw; double s, w, q, hw; };
	struct Stop { double s; int c, g; };
	struct Conflict { int p; double a0, a1, b0, b1; int y, sig; };
	struct Part { int conn, lane; double off, len; };   // conn: index of a piece, or -1
	int id = 0, edge = 0, idx = 0, n = 0, src = -1, dst = -1, arm_in = 0, arm_out = 0, group = 0, rank = 0, sink = 0, ctx = -1;
	bool conn = false, under = false, to_end = false, bus = false, roundabout = false, has_cut = false, has_sig = false, controlled = false, has_junction = false;
	char turn = 'S';
	int64_t from = 0, to = 0, junction = 0;
	double u = 0, w = 0, len = 0, Lc = 0, vmax = 0, cut0 = 0, stop_s = 0, source = 0, shift = 0;
	std::string cls, ctl;
	Pts pts;
	Cum cum, cs, ls;
	std::vector<float> vc;
	std::vector<int> next, prev;
	std::vector<Cross> cws;
	std::vector<Stop> stops;
	std::vector<Conflict> conflicts;
	std::vector<Part> parts;
	Signal sig{ 0, 0 };
	Bounds bb;
};
struct Phase { double d; std::vector<int> v, p; };
struct Controller { int id; bool mid; double x, y; std::vector<Phase> phases; double cycle, offset; std::vector<int64_t> junctions; };
struct SignalHead { double x, y, h, yaw; int c, g, ped; double arm = 0; };      // arm: m it reaches over the street, to the right of where it looks
struct Crosswalk {
	struct Path { int p; double s, q, hw; };
	int id; std::string kind; int edge; double s, w, x, y, h, lat_a, lat_b; bool has_ctl = false; Signal ctl{ 0, 0 }; std::vector<Path> paths; bool has_node = false; int64_t node = 0; double tx, ty; int link = -1;
};
struct PedLink { int a, b; Pts pts; double len; int cw, kind; };
struct RailLink { std::vector<double> pts, cum; double len; int a, b; std::string cls; bool embedded; std::vector<double> offsets, stops; bool cross_a, cross_b; int64_t way; int pref; bool has_pref; bool under; };
struct RailEnd { int link; bool at_a, border; };
struct RailCrossing { double x, y, h, yaw; int node; int64_t id = 0; bool tram = false; };
struct RailGraph { std::vector<RailLink> links; std::vector<std::vector<int>> adj; std::vector<RailEnd> ends; std::vector<RailCrossing> crossings; };
struct Traffic {
	std::vector<TrafficPath> paths;
	std::vector<Controller> ctrls;
	std::vector<SignalHead> heads;
	std::vector<Crosswalk> crosswalks;
	std::vector<float> nodes;
	std::vector<PedLink> links;
	std::vector<std::vector<int>> adj;
	RailGraph rail;
	bool has_rail = false;
};
void build_traffic(Gen &g, Traffic &out);
void build_rail_graph(const Net &net, bool left_hand, RailGraph &out);

// ---------- roof stairs (stairs.js) ----------
struct Wall { int i = 0; Pt a, b; V2 u, n; double L = 0, back = 0; };
struct Flight { Pt from, to; V2 nrm; double h0, h1; bool bridge = false; };
struct Landing { Pt from, to; V2 nrm; double h; bool wall = false, corner = false; Pts poly; };
struct StairPlan { std::vector<Flight> flights; std::vector<Landing> landings; double top = 0, base = 0; bool bridge = false; int lo = 0, hi = 0; };
struct FlatRoof { Pts outer; Rings holes; double top, parapet; const Footprint *fp; int f; std::vector<Spot> units; std::vector<Wall> edges; bool have_edges = false; int links = 0; Bounds box; };
struct StairAsk {
	HeightFn ground, foot;
	std::function<bool(double, double, V2 &)> road_near;
	std::function<bool(const Pt &)> in_own, roof_free, free;
	bool any_side = false, more = false;        // more: also turning stairs, other places along the wall
};
bool plan_stairs(const Pts &outer, double top, double parapet, const StairAsk &ask, StairPlan &out);
struct LinkAsk {
	HeightFn ground;
	std::function<bool(const Pt &)> near_stairs;
	std::function<void(const Pt &)> mark;
	std::function<bool(const Pt &, double, const Footprint *, const Footprint *)> solid_at;
};
// ---------- walls.cpp ----------
int colour_of(Str v);
int year_of(const Tags &t);
bool listed(const Tags &t);
bool compass(Str v, V2 &d);
std::string wall_of(const Gen &g, const Tags &t, const Tags *whole, Str type, double levels, double id, const std::string &usual);
std::string roof_of(const Tags &t, bool flat, bool round);
std::string_view plain(std::string_view material);
struct Covered { enum Kind { Arcade, Colonnade, Passage }; int kind = Arcade; Pts line; double wide = 3; Bounds box; };
struct Opening { int ring, edge; double s0, s1, deep, top; int kind; const Covered *way; };
void find_covered(const Gen &g, std::vector<Covered> &out);
void plan_openings(const std::vector<Covered> &all, const std::vector<const Pts *> &rings, bool raised, const std::function<double(const Pt &, double)> &line, std::vector<Opening> &out);
void dress_openings(Gen &g, const std::vector<Covered> &all, const std::vector<Opening> &list, const std::vector<const Pts *> &rings, bool raised, const std::string &wall, const HeightFn &ground, int f);
double storey_line(int feature, double tall, int k);
bool wants_portico(const Tags &t, const Tags *whole, Str type, double area);
Pts portico(Gen &g, const OsmRef &ref, const Pts &ring, double top, const HeightFn &ground, int f, const std::function<bool(const Pt &)> &taken);
void find_doors(Gen &g, const std::vector<const Pts *> &outlines, const HeightFn &ground);

bool inside_ring(const Pt &p, const Pts &ring);     // even-odd, without the edge cases of point_in_ring
std::vector<StairPlan> plan_roof_links(std::vector<FlatRoof> &roofs, const LinkAsk &ask);
void emit_stairs(MeshBuf &buf, const StairPlan &plan, const HeightFn &ground, int f);
Pts landing_poly(const Landing &l);
Pts stair_path(const StairPlan &plan);

} // namespace osmcore::gen
