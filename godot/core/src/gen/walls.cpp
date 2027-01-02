// What the map says about the looks of a house: colours, materials, age, style, which way the roof falls;
// and what stands before the walls because of it: arcades, passages, columns, porticoes, doors.
// Names of materials with a colour end in @ and a number, see PALETTE.
#include "kit.h"

namespace osmcore::gen {
namespace {
// The same list as in scripts/world/materials.gd. Taken from the colours of 9,000 houses and roofs in 17 cities.
constexpr int PALETTE[] = { 0x1c1b1b, 0x521f14, 0x34507e, 0x3b3939, 0x8a3a32, 0x5f5e5f, 0x7d5043, 0x3f7a5a, 0x947171, 0xa9644f, 0x7d807d, 0xa83a30, 0xcf6d50, 0xa78f74,
	0xc58b72, 0xa3a49f, 0x93a9c4, 0xc0ae91, 0x7fb39c, 0xe3ab55, 0xe6a896, 0xc2c2bc, 0xded0b0, 0xd7dad7, 0xdccb72, 0xf3ebd3, 0xf0e3ac, 0xf4f4f0 };
enum { BLACK = 0, DARK_GREY = 3, GREY = 5, GREEN = 7, MID_GREY = 10, PALE_GREY = 15, VERDIGRIS = 18, ZINC = 21, SAND = 22, WHITE = 23, STRAW = 13 };
struct Name { const char *s; int rgb; };
constexpr Name NAMES[] = {
#include "colours.inc"
	{ "brown", 0x8c543c }, { "lightbrown", 0xb58e6a }, { "darkbrown", 0x4a2c1e }, { "cream", 0xf3ebd0 }, { "ochre", 0xcc8a3c }, { "sandstone", 0xd2bd92 }, { "terracotta", 0xc4694a }, { "verdigris", 0x5fae92 },
	{ "copper", 0x7fb39c }, { "anthracite", 0x3b3f42 }, { "redbrown", 0x7d3a2a }, { "brickred", 0x9a4a38 }, { "offwhite", 0xf0ede2 }, { "bronze", 0x6b5236 }
};
struct Lab { double L, a, b; };
Lab lab(int rgb) {
	auto f = [](int v) { const double c = v / 255.0; return c <= 0.04045 ? c / 12.92 : std::pow((c + 0.055) / 1.055, 2.4); };
	const double r = f(rgb >> 16), g = f(rgb >> 8 & 255), b = f(rgb & 255);
	const double l = std::cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b), m = std::cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b), s = std::cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
	return { 0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s };
}
double dice(double id, double k) { return hash3(id, 131, k); }
bool any(Str s, std::initializer_list<const char *> l) { if (s) for (const char *q : l) if (s.contains(q)) return true; return false; }
std::string in_colour(const std::string &m, int c) { return c < 0 ? m : m + "@" + (c < 10 ? "0" : "") + std::to_string(c); }
bool ruddy(int c) { return c == 1 || c == 4 || c == 6 || c == 8 || c == 9 || c == 11 || c == 12 || c == 14; }
bool greyish(int c) { return c == BLACK || c == DARK_GREY || c == GREY || c == MID_GREY || c == PALE_GREY || c == ZINC || c == WHITE; }
std::string low(Str s) { return lower(s); }
} // namespace

// The nearest colour of the palette, -1: none given or not understood.
int colour_of(Str v) {
	if (!v) return -1;
	std::string s;
	for (char c : v) { if (c == ';' || c == ',' || c == '/') break; if (c != ' ' && c != '_' && c != '-') s += char(c >= 'A' && c <= 'Z' ? c + 32 : c); }
	int rgb = -1;
	const std::string hex = s.size() && s[0] == '#' ? s.substr(1) : s;
	if ((hex.size() == 6 || (hex.size() == 3 && s[0] == '#')) && hex.find_first_not_of("0123456789abcdef") == hex.npos) {
		rgb = int(std::strtol(hex.c_str(), nullptr, 16));
		if (hex.size() == 3) rgb = (rgb >> 8) * 0x110000 | (rgb >> 4 & 15) * 0x1100 | (rgb & 15) * 0x11;
	} else for (const Name &n : NAMES) if (s == n.s) rgb = n.rgb;      // the last one counts
	if (rgb < 0) return -1;
	const Lab q = lab(rgb);
	int best = -1;
	double bd = INF;
	for (int i = 0; i < int(std::size(PALETTE)); i++) { const Lab p = lab(PALETTE[i]); const double a = (p.a - q.a) * 2.2, b = (p.b - q.b) * 2.2, d = (p.L - q.L) * (p.L - q.L) + a * a + b * b; if (d < bd) { bd = d; best = i; } }
	return best;
}
// The year a house was built, 0: unknown. "1890s", "C19", "~1902", "1720..1730". Amsterdam writes 1005 for what nobody knows.
int year_of(const Tags &t) {
	for (const char *k : { "start_date", "year_of_construction", "construction_date" }) {
		const Str s = t[k];
		for (size_t i = 0; i < s.size(); i++) {
			if (!std::isdigit(static_cast<unsigned char>(s[i]))) continue;
			size_t e = i;
			while (e < s.size() && std::isdigit(static_cast<unsigned char>(s[e]))) e++;
			const int y = std::atoi(std::string(s.substr(i, e - i)).c_str());
			if (e - i == 4 && y > 1005 && y < 2100) return y;
			if (e - i == 2 && i > 0 && (s[i - 1] == 'C' || s[i - 1] == 'c') && y > 10 && y < 22) return y * 100 - 50;
			i = e;
		}
	}
	return 0;
}
bool listed(const Tags &t) {
	const Str h = t["heritage"], w = t["historic"];
	return (h && h != "no") || (w && w != "no") || t["castle_type"] || t["listed_status"] || t["heritage:operator"];
}
// Degrees or a point of the compass -> which way that is.
bool compass(Str v, V2 &d) {
	if (!v) return false;
	double a = parse_float(v);
	if (!std::isfinite(a)) {
		std::string s;
		for (char c : low(v)) if (std::isalpha(static_cast<unsigned char>(c))) s += c;
		for (auto [word, l] : { std::pair("north", "n"), std::pair("south", "s"), std::pair("east", "e"), std::pair("west", "w") }) for (size_t k; (k = s.find(word)) != s.npos;) s.replace(k, std::string(word).size(), l);
		static const char *const P[16] = { "n", "nne", "ne", "ene", "e", "ese", "se", "sse", "s", "ssw", "sw", "wsw", "w", "wnw", "nw", "nnw" };
		for (int i = 0; i < 16; i++) if (s == P[i]) a = i * 22.5;
		if (!std::isfinite(a)) return false;
	}
	d = { fd::sin(a * PI / 180), fd::cos(a * PI / 180) };
	return true;
}

// Which facade: by material, else by style and age, else `usual`, which was drawn by lot.
std::string wall_of(const Gen &g, const Tags &t, const Tags *whole, Str type, double levels, double id, const std::string &usual) {
	auto T = [&](std::initializer_list<const char *> l) { for (const Tags *q : { &t, whole }) if (q) for (const char *k : l) if (const Str v = (*q)[k]) return v; return Str(); };
	const int c = colour_of(T({ "building:facade:colour", "building:colour", "building:color" }));
	const std::string m = low(T({ "building:facade:material", "building:material", "building:cladding" })), arch = low(T({ "building:architecture", "architect:style" }));
	const Str cc(g.o.country), part = t["building:part"];
	const bool works = type.in({ "industrial", "warehouse", "manufacture", "factory", "logistics", "hangar", "garage", "garages", "shed", "barn", "service" });
	const bool office = type.in({ "commercial", "retail", "office", "supermarket", "hotel", "hospital", "university", "college", "public", "civic", "government" });
	const bool bricks = cc.in({ "gb", "ie", "nl", "be", "dk", "us", "ca", "au" });
	const int year = year_of(t) ? year_of(t) : whole ? year_of(*whole) : 0;
	const bool is_listed = listed(t) || (whole && listed(*whole));
	if (t["window"] == "no" || t["windows"] == "no" || part.in({ "verticalpassage", "stairwell", "elevator" }))
		return any(m, { "brick" }) ? "church_brick" : any(m, { "glass" }) ? "facade_glass" : in_colour("wall_plain", c >= 0 ? c : any(m, { "concrete" }) ? PALE_GREY : -1);
	std::string base;
	int own = c;                                // colour, if only the material is known
	auto natural = [&](int k) { if (own < 0) own = k; };
	if (any(m, { "timber_fram", "timber fram", "half_timb", "half-timb", "fachwerk" })) base = "facade_timber";
	else if (any(m, { "brick", "clinker" })) base = "facade_masonry";
	else if (any(m, { "glass", "mirror" })) base = "facade_glass";
	else if (any(m, { "sandstone", "limestone", "stone", "granite", "marble", "travertin", "tuff", "ashlar" })) { base = "facade_stone"; if (any(m, { "marble" })) natural(WHITE); else if (any(m, { "granite" })) natural(PALE_GREY); }
	else if (any(m, { "metal", "steel", "alumin", "copper", "iron", "zinc", "tin", "plastic" })) { base = works ? "facade_industrial" : "facade_metal"; if (any(m, { "corten" })) natural(9); else if (any(m, { "copper" })) natural(VERDIGRIS); }
	else if (any(m, { "wood", "timber", "shingle", "weatherboard" })) base = "facade_wood";
	else if (any(m, { "concrete", "cement", "block", "tiles", "eternit" })) base = "facade_concrete";
	const bool render = any(m, { "plaster", "stucco", "render", "mortar" });
	if (base.empty()) {
		const std::string castle = low(T({ "castle_type" })), old = low(T({ "historic" }));
		const double r = dice(id, 1);
		if (any(arch, { "tudor", "half_timb", "timber" })) base = "facade_timber";
		else if (any(arch, { "class", "baro", "rococo", "renaiss", "rundbogen", "maximilian", "histori", "palladian", "empire", "art_nouveau", "art nov", "jugend", "gruender", "gr\u00fcnder", "beaux" })) base = "facade_stucco";
		else if (any(arch, { "georgian", "victorian", "edwardian" })) base = r < 0.6 ? "facade_masonry" : "facade_stucco";
		else if (any(arch, { "goth", "roman", "byzant", "norman", "art_deco", "art deco" })) base = "facade_stone";
		else if (any(arch, { "brutal" })) base = "facade_concrete";
		else if (any(arch, { "modern", "objectiv", "bauhaus", "functional", "contemporary", "international" })) base = "facade_modern";
		else if (castle == "palace" || castle == "stately" || any(old, { "palais", "palace", "manor" })) base = "facade_stucco";
		else if (any(old, { "castle", "fort", "city_gate", "tower", "ruins", "temple", "citywall" })) base = "facade_stone";
		else if (year && year < 1915) {
			if (works) base = "facade_masonry";
			else if (!render && year < 1830 && levels <= 5 && cc.in({ "de", "ch", "at", "fr", "dk", "gb" }) && r < 0.4) base = "facade_timber";
			else if (!render && bricks && r < 0.8) base = "facade_masonry";
			else base = levels >= 3 || is_listed ? "facade_stucco" : "facade_residential";
		} else if (year && year < 1950) base = !render && r < (bricks ? 0.85 : 0.35) ? "facade_masonry" : "facade_residential";
		else if (year && year < 1990) { if (!works && !office) base = !render && bricks && r < 0.5 ? "facade_masonry" : r < 0.55 && levels >= 4 ? "facade_concrete" : "facade_residential"; }
		else if (year) { if (office) base = r < 0.4 ? "facade_glass" : r < 0.7 ? "facade_commercial" : "facade_modern"; else if (!works) base = r < 0.75 ? "facade_modern" : "facade_masonry"; }
		else if (is_listed && !works) base = render || !bricks ? "facade_stucco" : "facade_masonry";
		else if (render) base = "facade_residential";
	}
	const std::string bare = usual.substr(0, usual.find('@'));      // it may come with a colour of its own (region.cpp)
	if (own < 0) return base.empty() || base == bare ? usual : base;
	if (base.empty()) {
		base = bare;
		if (base == "facade_brick" || base == "facade_brick_dark") base = ruddy(own) && dice(id, 2) < 0.7 ? "facade_masonry" : "facade_residential";
		else if (base == "facade_commercial") base = greyish(own) && dice(id, 2) < 0.5 ? "facade_metal" : dice(id, 2) < 0.8 ? "facade_modern" : "facade_stone";
		else if (base.compare(0, 5, "hall_") == 0) base = "facade_industrial";
		else if (base == "concrete") base = "wall_plain";
	}
	if (base == "facade_glass" || base == "facade_commercial") return base;
	return in_colour(base, own);
}

// Which roof; "": nothing known.
std::string roof_of(const Tags &t, bool flat, bool round) {
	const std::string m = low(t["roof:material"]);
	int c = colour_of(t["roof:colour"].or_(t["roof:color"]));
	auto natural = [&](int k) { if (c < 0) c = k; };
	if (any(m, { "glass", "giass", "polycarb" })) return "roof_glass";
	if (any(m, { "grass", "green", "plant", "sedum", "turf" })) return flat ? "roof_grass" : in_colour("roof_pan", GREEN);
	const bool copper = any(m, { "copper" }), metal = copper || any(m, { "metal", "tin", "zinc", "steel", "alumin", "lead", "gold" }), slate = any(m, { "slate", "stone", "eternit", "asbestos", "shingle", "tar", "asphalt", "bitumen", "concrete" }), tiles = any(m, { "tile", "brick" }), straw = any(m, { "thatch", "reed" });
	if (copper) natural(VERDIGRIS); else if (any(m, { "gold" })) natural(19); else if (metal) natural(ZINC); else if (straw) natural(STRAW);
	if (flat && !round) return c >= 0 ? in_colour("roof_flat", c) : "";
	if (metal) return in_colour("roof_metal", c);
	if (slate) return in_colour("roof_slate", c);
	if (tiles || straw) return round && c < 0 ? "" : c < 0 || c == 4 || c == 11 ? "roof_pan" : in_colour("roof_pan", c);
	if (c < 0) return "";
	if ((c == 4 || c == 11) && !round) return "roof_pan";      // nobody burns tiles that red
	return in_colour(round || c == VERDIGRIS || c == GREEN || c == 16 || c >= ZINC ? "roof_metal" : greyish(c) ? "roof_slate" : "roof_pan", c);
}

// What a material is without its colour.
std::string_view plain(std::string_view m) { return m.substr(0, m.find('@')); }

// ---------- columns ----------
// Round, slightly slimmer towards the top, on a square foot and under a square plate.
void column(const Kit &k, const char *mat, double x, double y, V2 u, double r, double z0, double z1, bool plain) {
	const double H = z1 - z0;
	if (H < 0.6) return;
	if (plain) { k.tube(mat, x, y, r, r, z0, z1, true, 12); return; }
	const double foot = jmin(0.22, H * 0.08), cap = jmin(0.2, H * 0.07);
	k.box(mat, x, y, u, r * 2.7, r * 2.7, z0, z0 + foot);
	k.lathe(mat, x, y, { { r * 1.28, z0 + foot }, { r * 1.28, z0 + foot + 0.07 }, { r * 1.02, z0 + foot + 0.13 }, { r, z0 + H * 0.35 }, { r * 0.86, z1 - cap - 0.24 }, { r * 0.95, z1 - cap - 0.2 }, { r * 0.88, z1 - cap - 0.16 }, { r * 1.25, z1 - cap } }, 12);
	k.box(mat, x, y, u, r * 2.6, r * 2.6, z1 - cap, z1);
}

// ---------- arcades and passages ----------
void find_covered(const Gen &g, std::vector<Covered> &out) {
	const Osm &osm = *g.net.osm;
	for (const Way &w : osm.ways) {
		const Str c = w.tags["covered"], hw = w.tags["highway"];
		if (!hw || is_bridge(w.tags) || is_tunnel(w.tags)) continue;
		Covered q;
		if (c.in({ "arcade", "colonnade" })) q.kind = c == "arcade" ? Covered::Arcade : Covered::Colonnade;
		else if (w.tags["tunnel"] == "building_passage" || c == "yes") q.kind = Covered::Passage;
		else continue;
		for (int64_t id : w.nodes) if (const Node *n = osm.nodes.find(id)) { const V2 e = g.net.proj.forward(n->lat, n->lon); q.line.push_back(pt(e.x, e.y)); }
		if (q.line.size() < 2) continue;
		if (q.line.size() > 3 && dist(q.line.front(), q.line.back()) < 0.01 && w.tags["area"] == "yes") continue;
		q.wide = parse_length(w.tags["width"]).value_or(hw.in({ "service", "track", "living_street" }) ? 4.4 : hw.in({ "footway", "path", "cycleway", "pedestrian", "steps", "corridor" }) ? 2.8 : 6.4);
		q.wide = std::clamp(q.wide, 2.0, 12.0);
		for (const Pt &p : q.line) q.box.add(p.x, p.y);
		out.push_back(std::move(q));
	}
}
namespace {
// How far inside a wall a covered walk runs that goes the same way. NaN: none there.
double walk_at(const std::vector<const Covered *> &near, const Pt &q, V2 t, V2 in, int &kind) {
	double best = NAN;
	for (const Covered *c : near) if (c->kind != Covered::Passage) for (size_t i = 0; i + 1 < c->line.size(); i++) {
		const Pt &a = c->line[i], &b = c->line[i + 1];
		const double l = dist(a, b);
		if (l < 0.3 || std::fabs(((b.x - a.x) * t.x + (b.y - a.y) * t.y) / l) < 0.85) continue;
		// Where the line through q square to the wall meets it.
		const double sa = (a.x - q.x) * t.x + (a.y - q.y) * t.y, sb = (b.x - q.x) * t.x + (b.y - q.y) * t.y;
		if ((sa > 0.7 && sb > 0.7) || (sa < -0.7 && sb < -0.7) || std::fabs(sb - sa) < 1e-6) continue;
		const double k = jmax(0, jmin(1, sa / (sa - sb))), d = ((a.x + (b.x - a.x) * k) - q.x) * in.x + ((a.y + (b.y - a.y) * k) - q.y) * in.y;
		if (d > 0.3 && d < 7 && !(best < d)) { best = d; kind = c->kind; }
	}
	return best;
}
} // namespace
// The openings in the walls of a house. line: the first storey above a point that leaves so much room, NaN: none;
// raised: the house hangs in the air, so there is no wall to open.
void plan_openings(const std::vector<Covered> &all, const std::vector<const Pts *> &rings, bool raised, const std::function<double(const Pt &, double)> &line, std::vector<Opening> &out) {
	if (all.empty()) return;
	Bounds box;
	for (const Pt &p : *rings[0]) box.add(p.x, p.y);
	std::vector<const Covered *> near;
	for (const Covered &c : all) if (c.box.x0 < box.x1 + 1 && c.box.x1 > box.x0 - 1 && c.box.y0 < box.y1 + 1 && c.box.y1 > box.y0 - 1) near.push_back(&c);
	if (near.empty()) return;
	for (size_t r = 0; r < rings.size(); r++) for (size_t i = 0; i < rings[r]->size(); i++) {
		const Pt &a = (*rings[r])[i], &b = (*rings[r])[(i + 1) % rings[r]->size()];
		const double L = dist(a, b);
		if (L < 1.5) continue;
		const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L }, in{ -t.y, t.x };      // the house is to the left
		if (L > 3.5) {
			double from = -1;
			std::vector<double> deep;
			int kind = 0;
			auto close = [&](double to) {
				if (from >= 0 && to - from > 3) {
					std::sort(deep.begin(), deep.end());
					Opening o{ int(r), int(i), from < 2.5 ? 0 : from, L - to < 2.5 ? L : to, std::clamp(deep[deep.size() / 2] * 2, 2.4, 5.5), 0, kind, nullptr };
					const double m = (o.s0 + o.s1) / 2;
					o.top = line(pt(a.x + t.x * m, a.y + t.y * m), 2.6);
					if (std::isfinite(o.top)) out.push_back(o);
				}
				from = -1; deep.clear();
			};
			for (double s = 0.4; s < L; s += 0.5) {
				int k = 0;
				const double d = walk_at(near, pt(a.x + t.x * s, a.y + t.y * s), t, in, k);
				if (std::isfinite(d)) { if (from < 0) { from = s; kind = k; } deep.push_back(d); } else close(s - 0.5);
			}
			close(L);
		}
		if (raised) continue;
		for (const Covered *c : near) if (c->kind == Covered::Passage) for (size_t k = 0; k + 1 < c->line.size(); k++) {
			const Pt &p = c->line[k], &q = c->line[k + 1];
			const double sp = (p.x - a.x) * in.x + (p.y - a.y) * in.y, sq = (q.x - a.x) * in.x + (q.y - a.y) * in.y;
			if ((sp > 0) == (sq > 0)) continue;
			const double w = sp / (sp - sq), x = p.x + (q.x - p.x) * w, y = p.y + (q.y - p.y) * w, s = (x - a.x) * t.x + (y - a.y) * t.y, l = dist(p, q);
			if (s < 0.2 || s > L - 0.2) continue;
			const double steep = jmax(0.45, std::fabs(sq - sp) / l), half = c->wide / 2 / steep;
			Opening o{ int(r), int(i), jmax(0.1, s - half), jmin(L - 0.1, s + half), 0, line(pt(x, y), c->wide > 3.5 ? 3.1 : 2.4), Covered::Passage, c };
			if (o.s1 - o.s0 > 1.2 && std::isfinite(o.top)) out.push_back(o);
		}
	}
}

namespace {
struct Bay { Pt a; V2 t, n; };      // a wall: its start, along it, out of it
Pt at(const Bay &w, double s, double out, double h = 0) { return pt(w.a.x + w.t.x * s + w.n.x * out, w.a.y + w.t.y * s + w.n.y * out, h); }
// Arches between piers, from s0 to s1; the wall above begins at z.
void arches(const Kit &k, const char *mat, const Bay &w, double s0, double s1, const HeightFn &ground, double z, std::vector<double> &points) {
	const double pier = 0.62, thick = 0.55;
	const int n = std::max(1, int(mround((s1 - s0) / 3.5)));
	const double step = (s1 - s0) / n;
	MeshBuf &m = k.m(mat);
	for (int i = 0; i <= n; i++) {
		const double s = s0 + step * i, lo = jmax(s0, s - pier / 2), hi = jmin(s1, s + pier / 2);
		const Pt c = at(w, (lo + hi) / 2, -thick / 2);
		const double g0 = ground(c.x, c.y);
		m.box(corners(c.x, c.y, w.t, hi - lo, thick), g0 - 0.3, z, k.f);
		k.box(mat, c.x, c.y, w.t, hi - lo + 0.12, thick + 0.12, g0 - 0.3, g0 + 0.32);
		points.insert(points.end(), { c.x, c.y, 0.32 });
	}
	for (int i = 0; i < n; i++) {
		const double a = s0 + step * i + pier / 2, b = s0 + step * (i + 1) - pier / 2, R = (b - a) / 2, c = (a + b) / 2;
		if (R < 0.4) continue;
		const Pt mid = at(w, c, -thick / 2);
		const double clear = z - ground(mid.x, mid.y), rise = jmin(R, jmax(0.3, clear - 2.1)), base = z - 0.22 - rise;
		const int N = 10;
		auto P = [&](int j, double out) { const double q = PI * (1 - double(j) / N); return at(w, c + fd::cos(q) * R, out, base + fd::sin(q) * rise); };
		k.box(mat, at(w, a - 0.03, -thick / 2).x, at(w, a - 0.03, -thick / 2).y, w.t, 0.14, thick + 0.1, base - 0.12, base);
		k.box(mat, at(w, b + 0.03, -thick / 2).x, at(w, b + 0.03, -thick / 2).y, w.t, 0.14, thick + 0.1, base - 0.12, base);
		for (int j = 0; j < N; j++) {
			for (int side = 0; side < 2; side++) {
				const double out = side ? -thick : 0.0;
				const Pt p = P(j, out), q = P(j + 1, out);
				const double sp = c + fd::cos(PI * (1 - double(j) / N)) * R, sq = c + fd::cos(PI * (1 - double(j + 1) / N)) * R;
				const std::vector<Span> uv{ { sp, p.h }, { sq, q.h }, { sq, z }, { sp, z } };
				m.face({ p, q, at_h(q, z), at_h(p, z) }, pt(side ? -w.n.x : w.n.x, side ? -w.n.y : w.n.y, 0), k.f, &uv);
			}
			const double q = PI * (1 - (j + 0.5) / N);
			m.face({ P(j, 0), P(j + 1, 0), P(j + 1, -thick), P(j, -thick) }, pt(-w.t.x * fd::cos(q), -w.t.y * fd::cos(q), -fd::sin(q)), k.f);
		}
	}
}
void columns(const Kit &k, const char *mat, const Bay &w, double s0, double s1, const HeightFn &ground, double z, std::vector<double> &points) {
	const double beam = 0.38;
	const int n = std::max(1, int(mround((s1 - s0) / 3.1)));
	for (int i = 0; i <= n; i++) {
		const double s = std::clamp(s0 + (s1 - s0) * i / n, s0 + 0.36, s1 - 0.36);
		const Pt c = at(w, s, -0.4);
		column(k, mat, c.x, c.y, w.t, 0.25, ground(c.x, c.y) - 0.05, z - beam, false);
		points.insert(points.end(), { c.x, c.y, 0.3 });
	}
	const Pt m = at(w, (s0 + s1) / 2, -0.38);
	k.m(mat).box(corners(m.x, m.y, w.t, s1 - s0, 0.76), z - beam, z + 0.02, k.f);
	// Its underside.
	k.m(mat).face({ at(w, s0, 0, z - beam), at(w, s1, 0, z - beam), at(w, s1, -0.76, z - beam), at(w, s0, -0.76, z - beam) }, pt(0, 0, -1), k.f);
}
} // namespace
// What belongs to the openings of a house: piers or columns, the wall behind them, floor and ceiling.
void dress_openings(Gen &g, const std::vector<Covered> &all, const std::vector<Opening> &list, const std::vector<const Pts *> &rings, bool raised, const std::string &wall, const HeightFn &ground, int f) {
	if (list.empty()) return;
	const char *mat = wall.find("masonry") != wall.npos || wall.find("brick") != wall.npos ? "church_brick" : "church_trim";
	const Kit k{ g.ms, "pole", f };             // stands in the way by itself (points), not cell by cell
	auto inside = [&](const Pt &p) { if (!inside_ring(p, *rings[0])) return false; for (size_t i = 1; i < rings.size(); i++) if (inside_ring(p, *rings[i])) return false; return true; };
	int ff = -1;
	auto floor_f = [&] { if (ff < 0) { ff = g.feat("path", "arcade"); g.features[size_t(ff)].passage = true; } return ff; };
	MeshBuf &ceiling = g.ms.get("building", "wall_plain@23");
	for (const Opening &o : list) {
		const Pts &ring = *rings[size_t(o.ring)];
		const Pt &a = ring[size_t(o.edge)], &b = ring[(size_t(o.edge) + 1) % ring.size()];
		const double L = dist(a, b);
		const V2 t{ (b.x - a.x) / L, (b.y - a.y) / L };
		const Bay w{ a, t, { t.y, -t.x } };
		if (o.kind == Covered::Passage) {
			g.open_walls.push_back({ at(w, o.s0, 0), at(w, o.s1, 0), 0 });
			// A frame around the opening.
			const Pt m = at(w, (o.s0 + o.s1) / 2, 0);
			const double g0 = ground(m.x, m.y);
			for (double s : { o.s0 - 0.14, o.s1 + 0.14 }) { const Pt c = at(w, s, 0.0); k.box(mat, c.x, c.y, t, 0.3, 0.16, g0 - 0.3, o.top + 0.24); }
			k.m(mat).box(corners(m.x, m.y, t, o.s1 - o.s0 + 0.5, 0.18), o.top - 0.02, o.top + 0.28, f);
			continue;
		}
		const Pt m = at(w, (o.s0 + o.s1) / 2, -1);
		if (o.top - ground(m.x, m.y) < 2.5) continue;
		// Does the walk go on beyond an end?
		auto on = [&](double s) {
			std::vector<const Covered *> near;
			for (const Covered &c : all) near.push_back(&c);
			int kind;
			return std::isfinite(walk_at(near, at(w, s, 0), t, { -w.n.x, -w.n.y }, kind));
		};
		const bool go0 = o.s0 < 0.1 && on(-1.2), go1 = o.s1 > L - 0.1 && on(L + 1.2);
		if (o.kind == Covered::Arcade) arches(k, mat, w, o.s0, o.s1, ground, o.top, g.out.points); else columns(k, mat, w, o.s0, o.s1, ground, o.top, g.out.points);
		if (raised) continue;
		double deep = o.deep;
		auto fits = [&](double d) { for (double q : { 0.15, 0.5, 0.85 }) if (!inside(at(w, o.s0 + (o.s1 - o.s0) * q, -d - 0.2))) return false; return true; };
		const bool back = fits(deep) || (deep = 2.4, fits(deep));
		g.open_walls.push_back({ at(w, o.s0, 0), at(w, o.s1, 0), back ? deep : 0 });
		// At a corner the arcade of the next wall takes its share.
		double s0 = o.s0, s1 = o.s1;
		for (const Opening &q : list) if (q.ring == o.ring && q.kind != Covered::Passage && &q != &o) {
			if (o.s0 < 0.1 && size_t(q.edge) == (size_t(o.edge) + ring.size() - 1) % ring.size() && q.s1 > 1) s0 = -1;
			if (o.s1 > L - 0.1 && size_t(q.edge) == (size_t(o.edge) + 1) % ring.size() && q.s0 < 0.1) s1 = -1;
		}
		const bool corner0 = s0 < 0, corner1 = s1 < 0;
		s0 = corner0 ? jmin(o.deep, L * 0.4) : o.s0; s1 = corner1 ? jmax(L - o.deep, L * 0.6) : o.s1;
		const int F = floor_f();
		MeshBuf &fl = g.ms.get("path", "path_paved");
		const int n = std::max(1, int((o.s1 - o.s0) / 2));
		for (int i = 0; i < n; i++) {
			const double p = o.s0 + (o.s1 - o.s0) * i / n, q = o.s0 + (o.s1 - o.s0) * (i + 1) / n;
			Pts c{ at(w, p, 0.05), at(w, q, 0.05), at(w, q, -deep), at(w, p, -deep) };
			std::vector<Span> uv;
			for (Pt &e : c) { e.h = ground(e.x, e.y) + 0.03; uv.push_back({ e.x, e.y }); }
			fl.face(c, pt(0, 0, 1), F, &uv);
		}
		ceiling.face({ at(w, o.s0, 0, o.top), at(w, o.s1, 0, o.top), at(w, o.s1, -deep, o.top), at(w, o.s0, -deep, o.top) }, pt(0, 0, -1), f);
		MeshBuf &walls = g.ms.get("building", wall);
		auto put = [&](const Pt &p, const Pt &q, V2 nrm) {
			const double l = dist(p, q), z0 = jmin(ground(p.x, p.y), ground(q.x, q.y)) - 0.3;
			if (l < 0.3) return;
			const std::vector<Span> uv{ { 0, 0 }, { l, 0 }, { l, o.top - z0 }, { 0, o.top - z0 } };
			walls.face({ at_h(p, z0), at_h(q, z0), at_h(q, o.top), at_h(p, o.top) }, pt(nrm.x, nrm.y, 0), f, &uv);
		};
		if (back) put(at(w, s0, -deep), at(w, s1, -deep), w.n);
		if (!go0 && !corner0) put(at(w, o.s0, 0), at(w, o.s0, -deep), t);
		if (!go1 && !corner1) put(at(w, o.s1, -deep), at(w, o.s1, 0), { -t.x, -t.y });
	}
	// Inside the passages: from one opening to the next.
	if (raised) return;
	for (const Covered &c : all) {
		if (c.kind != Covered::Passage) continue;
		double z = -INF;
		for (const Opening &o : list) if (o.way == &c) z = o.top;
		if (!std::isfinite(z)) continue;
		// The line in pieces of at most 1 m; those in the house get walls and a ceiling.
		Pts line;
		for (size_t i = 0; i + 1 < c.line.size(); i++) { const int n = std::max(1, int(std::ceil(dist(c.line[i], c.line[i + 1])))); for (int j = 0; j < n; j++) line.push_back(interp(c.line[i], c.line[i + 1], double(j) / n)); }
		line.push_back(c.line.back());
		const Frames fr = frames(line);
		const Pts l = offset_pts(line, fr, c.wide / 2), r = offset_pts(line, fr, -c.wide / 2);
		MeshBuf &side = g.ms.get("building", "wall_plain");
		double s = 0;
		for (size_t i = 0; i + 1 < line.size(); i++) {
			const double d = dist(line[i], line[i + 1]);
			if (d < 0.01) continue;
			if (inside(interp(line[i], line[i + 1], 0.5))) {
				const Pt q = interp(line[i], line[i + 1], 0.5);
				const double z0 = ground(q.x, q.y) - 0.2;
				for (const Pts *e : { &l, &r }) {
					const Pt &p0 = (*e)[i], &p1 = (*e)[i + 1], mid = interp(p0, p1, 0.5);
					if (!inside(mid)) continue;
					const std::vector<Span> uv{ { s, 0 }, { s + d, 0 }, { s + d, z - z0 }, { s, z - z0 } };
					side.face({ at_h(p0, z0), at_h(p1, z0), at_h(p1, z), at_h(p0, z) }, pt(q.x - mid.x, q.y - mid.y, 0), f, &uv);
				}
				ceiling.face({ at_h(l[i], z), at_h(l[i + 1], z), at_h(r[i + 1], z), at_h(r[i], z) }, pt(0, 0, -1), f);
			}
			s += d;
		}
	}
}

// ---------- porticoes ----------
// Columns under a gable before the middle of a front, if the map says classicism and there is room.
bool wants_portico(const Tags &t, const Tags *whole, Str type, double area) {
	auto T = [&](const char *k) { const Str v = t[k]; return low(v ? v : whole ? (*whole)[k] : Str()); };
	const std::string a = T("building:architecture"), c = T("castle_type");
	return area > 350 && !type.in({ "apartments", "residential", "house", "terrace", "garage", "roof" }) && (any(a, { "classic", "palladian", "greek", "neoclass" }) || c == "palace" || c == "stately");
}
Pts portico(Gen &g, const OsmRef &ref, const Pts &ring, double top, const HeightFn &ground, int f, const std::function<bool(const Pt &)> &taken) {
	Pts outer;                                  // without the points on a straight wall, such as its door
	for (size_t i = 0; i < ring.size(); i++) {
		const Pt &p = ring[(i + ring.size() - 1) % ring.size()], &q = ring[i], &n = ring[(i + 1) % ring.size()];
		const Near c = closest_on_segment(q, p, n);
		if (jhypot(c.x - q.x, c.y - q.y) > 0.05) outer.push_back(q);
	}
	int best = -1;
	double score = 0;
	Pts gates;                                  // main entrances on the map: the front is where one is
	if (const Way *way = ref.type == 'w' ? g.net.osm->way(ref.id) : nullptr) for (int64_t id : way->nodes) if (const Node *n = g.net.osm->nodes.find(id); n && n->tags["entrance"] == "main") { const V2 v = g.net.proj.forward(n->lat, n->lon); gates.push_back(pt(v.x, v.y)); }
	for (size_t i = 0; i < outer.size(); i++) {
		const Pt &a = outer[i], &b = outer[(i + 1) % outer.size()];
		const double L = dist(a, b);
		if (L < 13) continue;
		const V2 n{ (b.y - a.y) / L, -(b.x - a.x) / L };
		const Pt m = pt((a.x + b.x) / 2, (a.y + b.y) / 2);
		V2 r;
		const double see = g.road_near(m.x, m.y, r) ? ((r.x - m.x) * n.x + (r.y - m.y) * n.y) / (jhypot(r.x - m.x, r.y - m.y) + 1e-6) : -0.5;
		double v = L * (1.2 + see);
		for (const Pt &q : gates) { const Near c = closest_on_segment(q, a, b); if (jhypot(c.x - q.x, c.y - q.y) < 0.5) v += 1000; }
		if (v > score) { score = v; best = int(i); }
	}
	if (best < 0) return {};
	const Pt &a = outer[size_t(best)], &b = outer[(size_t(best) + 1) % outer.size()];
	const double L = dist(a, b), D = 3.0;
	const Bay w{ a, { (b.x - a.x) / L, (b.y - a.y) / L }, { (b.y - a.y) / L, -(b.x - a.x) / L } };
	const double W = std::clamp(L * 0.36, 8.0, 17.0), m = L / 2;
	const int n = W > 13 ? 6 : 4;
	double lo = INF, hi = -INF;
	for (double s = m - W / 2 - 0.8; s <= m + W / 2 + 0.8; s += 0.8) for (double d : { 0.6, 1.8, D + 1.4 }) {
		const Pt p = at(w, s, d);
		V2 r;
		if (taken(p) || (g.road_near(p.x, p.y, r) && jhypot(r.x - p.x, r.y - p.y) < 6.5)) return {};
		lo = jmin(lo, ground(p.x, p.y)); hi = jmax(hi, ground(p.x, p.y));
	}
	const double H = jmin(top - hi - 0.6, W * 0.75);      // to the beam
	if (hi - lo > 0.8 || H < 5) return {};
	const Kit k{ g.ms, "pole", f }, solid{ g.ms, "building", f };
	const char *mat = "church_trim";
	const double z = hi + H, gable = W * 0.17;
	for (int i = 0; i < n; i++) {
		const Pt c = at(w, m - W / 2 + 0.5 + (W - 1) * i / (n - 1), D - 0.5);
		column(k, mat, c.x, c.y, w.t, jmin(0.5, 0.3 + H * 0.02), ground(c.x, c.y) - 0.1, z - 0.9, false);
		g.out.points.insert(g.out.points.end(), { c.x, c.y, jmin(0.6, 0.36 + H * 0.02) });
	}
	const Pt c = at(w, m, D / 2);
	k.m(mat).box(corners(c.x, c.y, w.t, W + 0.3, D), z - 0.9, z - 0.25, f);
	k.m(mat).box(corners(at(w, m, D / 2 + 0.15).x, at(w, m, D / 2 + 0.15).y, w.t, W + 0.8, D + 0.3), z - 0.25, z, f);
	const Pt q[4] = { at(w, m - W / 2 - 0.15, 0.02, z - 0.9), at(w, m + W / 2 + 0.15, 0.02, z - 0.9), at(w, m + W / 2 + 0.15, D, z - 0.9), at(w, m - W / 2 - 0.15, D, z - 0.9) };
	k.m(mat).face({ q[0], q[1], q[2], q[3] }, pt(0, 0, -1), f);
	// The gable: a field set back behind its frame, and the roof.
	const Pt l = at(w, m - W / 2 - 0.4, D + 0.3, z), r = at(w, m + W / 2 + 0.4, D + 0.3, z), p = at(w, m, D + 0.3, z + gable);
	k.m("church_plaster").face({ at(w, m - W / 2, D, z), at(w, m + W / 2, D, z), at(w, m, D, z + gable * 0.95) }, pt(w.n.x, w.n.y, 0), f);
	for (int s : { 0, 1 }) {
		const Pt &e = s ? r : l, e2 = pt(e.x - w.n.x * (D + 0.3), e.y - w.n.y * (D + 0.3), e.h), p2 = pt(p.x - w.n.x * (D + 0.3), p.y - w.n.y * (D + 0.3), p.h);
		auto up = [](Pt v, double h) { v.h += h; return v; };
		k.m("church_copper").face({ up(e, 0.3), up(p, 0.3), up(p2, 0.3), up(e2, 0.3) }, pt(0, 0, 1), f);
		k.m(mat).face({ e, p, up(p, 0.3), up(e, 0.3) }, pt(w.n.x, w.n.y, 0), f);
		k.m(mat).face({ e, p, pt(p.x - w.n.x * 0.35, p.y - w.n.y * 0.35, p.h), pt(e.x - w.n.x * 0.35, e.y - w.n.y * 0.35, e.h) }, pt(0, 0, -1), f);
		k.m(mat).face({ e, e2, up(e2, 0.3), up(e, 0.3) }, pt(w.t.x * (s ? 1 : -1), w.t.y * (s ? 1 : -1), 0), f);
	}
	Pts room;
	for (double u = m - W / 2 - 0.8; u < m + W / 2 + 1.6; u += 1.2) for (double d : { 0.8, 2.0, D + 0.3 }) room.push_back(at(w, u, d));
	return room;
}

// ---------- doors ----------
// Doors the map knows of: they are put on the wall by view/fronts.cpp, as high as people are.
void find_doors(Gen &g, const std::vector<const Pts *> &outlines, const HeightFn &ground) {
	SegmentGrid<char> walls(12);
	for (const Pts *r : outlines) for (size_t i = 0; i < r->size(); i++) if (dist((*r)[i], (*r)[(i + 1) % r->size()]) > 1.3) walls.insert((*r)[i], (*r)[(i + 1) % r->size()], 0);
	for (const auto &[id, n] : g.net.osm->nodes) {
		const Str e = n.tags["entrance"], d = n.tags["door"];
		if (!(e && e != "no") && !(d && d != "no")) continue;
		if (n.tags["railway"] == "subway_entrance" || (e && !d && n.tags["barrier"])) continue;
		const auto [x, y] = g.net.proj.forward(n.lat, n.lon);
		if (std::fabs(x) > g.net.half || std::fabs(y) > g.net.half) continue;
		double best = 0.7, bl = 0;
		Pt a, b;
		for (auto *w : walls.query(x, y, 1)) { const Near q = closest_on_segment(x, y, w->a, w->b); const double q_d = jhypot(q.x - x, q.y - y), l = dist(w->a, w->b); if (q_d < best - 0.02 || (q_d < best + 0.02 && l > bl)) { best = q_d; bl = l; a = w->a; b = w->b; } }
		if (bl == 0) continue;
		const V2 t{ (b.x - a.x) / bl, (b.y - a.y) / bl }, out{ t.y, -t.x };
		const int kind = e == "main" ? 1 : e.in({ "garage" }) || d.in({ "overhead", "garage" }) ? 3 : e.in({ "service", "exit", "emergency", "secondary", "delivery", "maintenance" }) ? 2 : d == "sliding" || d == "revolving" || n.tags["automatic_door"].in({ "yes", "motion", "button" }) || n.tags["shop"] ? 4 : 0;
		const double wide = std::clamp(parse_length(n.tags["door:width"].or_(n.tags["width"])).value_or(kind == 1 ? 1.9 : kind == 3 ? 2.6 : kind == 4 ? 2.2 : 1.05), 0.8, jmin(4, bl - 0.2)), s = std::clamp((x - a.x) * t.x + (y - a.y) * t.y, wide / 2 + 0.1, jmax(wide / 2 + 0.1, bl - wide / 2 - 0.1));
		Pt p = pt(a.x + t.x * s, a.y + t.y * s);
		bool gone = false;
		for (const Gen::OpenWall &o : g.open_walls) { const Near q = closest_on_segment(p, o.a, o.b); if (jhypot(q.x - p.x, q.y - p.y) < 0.3) { if (o.deep > 0) p = pt(p.x - out.x * o.deep, p.y - out.y * o.deep); else gone = true; break; } }
		if (gone) continue;
		g.out.doors.insert(g.out.doors.end(), { p.x, p.y, ground(p.x + out.x * 0.4, p.y + out.y * 0.4), out.x, out.y, double(kind), wide });
	}
}
// The number of the storey line above ground: as bind/map_gd.cpp fits whole storeys into a wall of `tall` m.
double storey_line(int feature, double tall, int k) {
	const uint32_t r = uint32_t(feature + 1) * 2246822519u;
	const double n = jmax(1, std::round((tall - 0.8) / 3 * (0.9 + 0.2 * double(r >> 16 & 255) / 255)));
	return k < n ? tall * (k + 0.1) / (n + 0.1) : NAN;
}
} // namespace osmcore::gen
