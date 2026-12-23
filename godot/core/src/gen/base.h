// Shared basics of the map generator (a port of web/src): OSM tags, points, polylines, the
// segment grid. Names and order of operations follow the JavaScript, because the two are
// compared byte for byte (tools/parity-generator.mjs).
#pragma once
#include <cstdint>
#include <deque>
#include <functional>
#include <initializer_list>
#include <memory>
#include <string>
#include <string_view>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

#include "../util/jsmath.h"
#include "fdlibm.h"

namespace osmcore::gen {

// Set from another thread to abandon a run; the long loops ask stopped().
extern thread_local const volatile bool *g_cancel;
inline bool stopped() { return g_cancel && *g_cancel; }

// ---------- numbers ----------
// Math.round: halves go up, also below zero, and 0.49999999999999994 stays 0.
inline double mround(double x) { const double c = std::ceil(x); return c - 0.5 > x ? c - 1 : c; }
inline double jmin(double a, double b) { return a < b ? a : b; }
inline double jmax(double a, double b) { return a > b ? a : b; }
inline int32_t imul(int32_t a, int32_t b) { return int32_t(uint32_t(a) * uint32_t(b)); }
inline int32_t shr(int32_t a, int n) { return int32_t(uint32_t(a) >> n); }     // a >>> n, as bits
inline int32_t toint32(double v) { return std::isfinite(v) ? int32_t(uint32_t(int64_t(std::fmod(std::trunc(v), 4294967296.0)))) : 0; }
std::string num_str(double v);                      // Number -> text as JavaScript prints it
std::string to_fixed(double v, int digits);
// Number(text): NaN unless the whole trimmed text is a number (hex and infinities aside).
double js_number(std::string_view s);
// parseFloat / parseInt(…, 10): the leading number, else NaN.
double parse_float(std::string_view s);
double parse_int(std::string_view s);

// ---------- text ----------
// A tag value: compares like a string_view, and knows whether the tag was there at all.
struct Str : std::string_view {
	Str() = default;
	Str(std::string_view v) : std::string_view(v) {}
	Str(const std::string &v) : std::string_view(v) {}
	Str(const char *v) : std::string_view(v) {}
	bool has() const { return data() != nullptr; }          // != null
	explicit operator bool() const { return !empty(); }     // JavaScript truth
	bool in(std::initializer_list<std::string_view> l) const { for (auto v : l) if (*this == v) return true; return false; }
	bool contains(std::string_view v) const { return find(v) != npos; }
	bool starts(std::string_view v) const { return substr(0, v.size()) == v; }
	Str or_(Str o) const { return has() ? *this : o; }      // ??
};
std::vector<std::string_view> split(std::string_view s, char sep);
std::string_view trim(std::string_view s);
std::string lower(std::string_view s);
std::string upper(std::string_view s);                      // Latin, Greek and Cyrillic
bool icontains(std::string_view s, std::string_view lower_part);

struct Tags {
	std::vector<std::pair<std::string, std::string>> v;
	Str operator[](std::string_view k) const { for (auto &p : v) if (p.first == k) return std::string_view(p.second); return {}; }
	void set(std::string k, std::string val) { for (auto &p : v) if (p.first == k) { p.second = std::move(val); return; } v.emplace_back(std::move(k), std::move(val)); }
};
extern const Tags NO_TAGS;
inline Str tag(const Tags *t, std::string_view k) { return t ? (*t)[k] : Str(); }

// ---------- points ----------
struct V2 { double x = 0, y = 0; };
struct Pt {
	double x = 0, y = 0, h = 0, lift = 0, bridge = 0, sink = 0;     // sink: how far it lies below the street level (tunnels and their ramps)
	int64_t id = 0;
	const Tags *tags = nullptr;
};
struct PtS : Pt { int seg = 0; };           // a point on a polyline and the segment it lies on
using Pts = std::vector<Pt>;
using Rings = std::vector<Pts>;
inline Pt pt(double x, double y, double h = 0) { Pt p; p.x = x; p.y = y; p.h = h; return p; }
inline Pt up(const Pt &q, double dh) { return pt(q.x, q.y, q.h + dh); }
inline double dist(const Pt &a, const Pt &b) { return jhypot(a.x - b.x, a.y - b.y); }
inline double lerp(double a, double b, double t) { return a + (b - a) * t; }
inline V2 norm(double x, double y) { const double l = jhypot(x, y); return l > 1e-12 ? V2{ x / l, y / l } : V2{ 1, 0 }; }

using Cum = std::vector<double>;
Pts dedupe(const Pts &p, double eps = 0.01);
Cum cumulative(const Pts &p);
Pt interp(const Pt &a, const Pt &b, double t);
PtS point_at(const Pts &p, const Cum &cum, double s);
Pts slice(const Pts &p, const Cum &cum, double s0, double s1);

struct Frame { double nx, ny, m, tx, ty; };
using Frames = std::vector<Frame>;
Frames frames(const Pts &p, double max_miter = 2.5);
Pts offset_pts(const Pts &p, const Frames &f, double o);
Pts offset_pts(const Pts &p, const Frames &f, const std::vector<double> &o);
void unfold(const Pts &base, Pts &q);
using Span = std::pair<double, double>;
std::vector<Span> dashes(double L, double dash, double gap, double margin = 0, double phase = 0);

double polygon_area(const Pts &p);
bool segments_cross(const Pt &a, const Pt &b, const Pt &c, const Pt &d);
bool simple_polygon(const Pts &p);
Pts convex_hull(const Pts &p);
bool clip_segment(const Pt &a, const Pt &b, double h, double &t0, double &t1);
Pts clip_polygon(const Pts &poly, double h);
bool point_in_ring(double x, double y, const Pts &ring);
inline bool point_in_ring(const Pt &p, const Pts &ring) { return point_in_ring(p.x, p.y, ring); }
struct Near { double x, y, t; };
inline Near closest_on_segment(double px, double py, const Pt &a, const Pt &b) {
	const double dx = b.x - a.x, dy = b.y - a.y, l2 = dx * dx + dy * dy;
	const double t = l2 > 0 ? clampd(((px - a.x) * dx + (py - a.y) * dy) / l2, 0, 1) : 0;
	return { a.x + dx * t, a.y + dy * t, t };
}
inline Near closest_on_segment(const Pt &p, const Pt &a, const Pt &b) { return closest_on_segment(p.x, p.y, a, b); }
// Flat outline (x, y pairs) and the start of each hole -> triangles.
std::vector<int> earcut(const std::vector<double> &data, const std::vector<int> &holes = {});

// Uniform grid over segments. query() returns each segment once, in the order of the cells
// (cells whose keys collide share a list, as in the original).
template <class T>
class SegmentGrid {
public:
	struct Item { Pt a, b; T data; uint32_t stamp = 0; };
	explicit SegmentGrid(double cell = 20) : cell_(cell) {}
	void insert(const Pt &a, const Pt &b, T data) {
		const double c = cell_;
		const int i0 = int(std::floor(jmin(a.x, b.x) / c)), i1 = int(std::floor(jmax(a.x, b.x) / c));
		const int j0 = int(std::floor(jmin(a.y, b.y) / c)), j1 = int(std::floor(jmax(a.y, b.y) / c));
		const int n = int(items_.size());
		items_.push_back({ a, b, std::move(data), 0 });
		for (int i = i0; i <= i1; i++) for (int j = j0; j <= j1; j++) map_[key(i, j)].push_back(n);
	}
	std::vector<Item *> query(double x, double y, double r) {
		std::vector<Item *> out;
		const double c = cell_;
		stamp_++;
		const int i1 = int(std::floor((x + r) / c)), j0 = int(std::floor((y - r) / c)), j1 = int(std::floor((y + r) / c));
		for (int i = int(std::floor((x - r) / c)); i <= i1; i++) for (int j = j0; j <= j1; j++) {
			auto it = map_.find(key(i, j));
			if (it == map_.end()) continue;
			for (int n : it->second) if (items_[n].stamp != stamp_) { items_[n].stamp = stamp_; out.push_back(&items_[n]); }
		}
		return out;
	}
	std::vector<Item *> query(const Pt &p, double r) { return query(p.x, p.y, r); }
	bool empty() const { return items_.empty(); }
private:
	static int32_t key(int i, int j) { return int32_t(uint32_t(int64_t(i) * 73856093) ^ uint32_t(int64_t(j) * 19349663)); }
	double cell_;
	uint32_t stamp_ = 0;
	std::deque<Item> items_;
	std::unordered_map<int32_t, std::vector<int>> map_;
};

// A Map that keeps insertion order and hands out stable references.
template <class K, class V>
class OrderedMap {
public:
	V *find(const K &k) { auto it = at_.find(k); return it == at_.end() ? nullptr : &list_[it->second].second; }
	const V *find(const K &k) const { auto it = at_.find(k); return it == at_.end() ? nullptr : &list_[it->second].second; }
	bool has(const K &k) const { return at_.count(k) > 0; }
	V &operator[](const K &k) {
		auto [it, fresh] = at_.try_emplace(k, list_.size());
		if (fresh) list_.emplace_back(k, V());
		return list_[it->second].second;
	}
	size_t size() const { return list_.size(); }
	auto begin() { return list_.begin(); }
	auto end() { return list_.end(); }
	auto begin() const { return list_.begin(); }
	auto end() const { return list_.end(); }
private:
	std::deque<std::pair<K, V>> list_;
	std::unordered_map<K, size_t> at_;
};
template <class K>
struct OrderedSet {
	std::vector<K> list;
	bool add(const K &k) { if (!seen_.insert(k).second) return false; list.push_back(k); return true; }
	bool has(const K &k) const { return seen_.count(k) > 0; }
	size_t size() const { return list.size(); }
private:
	std::unordered_set<K> seen_;
};

// ---------- projection ----------
class Projection {
public:
	double lat0 = 0, lon0 = 0;
	Projection() = default;
	Projection(double lat, double lon);
	V2 forward(double lat, double lon) const;
	struct LL { double lat, lon; };
	LL inverse(double x, double y) const;
private:
	double x0_ = 0, y0_ = 0, z0_ = 0, sl_ = 0, cl_ = 1, so_ = 0, co_ = 1, n0_ = 1, m0_ = 1;
};
struct Box { double south, west, north, east; };
Box bbox_around(const Projection &p, double half, double margin = 30);

} // namespace osmcore::gen
