#include "rooms_gd.h"
#include <algorithm>
#include <godot_cpp/classes/geometry2d.hpp>
#include <godot_cpp/classes/mesh.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <map>

using namespace godot;

namespace osmcore {
namespace {
constexpr double CELL = 3, PIECE = 24, CAP = 0.2;
struct Look { int floor = 0, wall = 0, top = 0, cap = 0; double yaw = 0; bool steps = false, ghost = false, bare = false; Color tint = Color(1, 1, 1); };
struct Out { std::vector<Vector3> v, n; std::vector<Color> c; std::vector<Vector2> uv, uv2; };

struct Lamps {
	const double *p; int n;
	std::unordered_map<int64_t, std::vector<int>> at;
	static int64_t key(int i, int j) { return int64_t(i) * 1000003 + j; }
	explicit Lamps(const PackedFloat64Array &a) : p(a.ptr()), n(int(a.size() / 4)) { for (int i = 0; i < n; i++) at[key(int(std::floor(p[i * 4] / 10)), int(std::floor(p[i * 4 + 1] / 10)))].push_back(i); }
	double light(double x, double y, double z) const {
		double s = 0;
		const int ci = int(std::floor(x / 10)), cj = int(std::floor(y / 10));
		for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) if (const auto it = at.find(key(ci + i, cj + j)); it != at.end()) for (int k : it->second) {
			const double *q = p + k * 4, dx = q[0] - x, dy = q[1] - y, dz = q[2] - z, d = dx * dx + dy * dy + dz * dz;
			if (dz < -1.5 || dz > 6) continue;
			s += std::max(0.0, 1 - d / 90) * q[3] * 4 / (3 + d);
		}
		return std::min(1.6, s);
	}
};

struct Work {
	RoomPlan &plan;
	std::vector<Look> looks;
	Lamps lamps;
	std::map<std::pair<int, int64_t>, Out> out;
	std::vector<PackedVector2Array> polys;

	void put(int slab, double x, double y, double z, Vector3 n, int mat, Vector2 uv, double base) {
		Out &o = *cur;
		const Color t = looks[size_t(slab)].tint;
		o.v.push_back(Vector3(real_t(x), real_t(z), real_t(-y))); o.n.push_back(n);
		o.c.push_back(Color(t.r, t.g, t.b, real_t(mat / 63.0))); o.uv.push_back(uv);
		o.uv2.push_back(Vector2(real_t(lamps.light(x, y, z)), real_t(base)));
	}
	Out *cur = nullptr;
	void piece(double x, double y, int storey) { cur = &out[{ storey, int64_t(std::floor(x / PIECE)) * 1000003 + int64_t(std::floor(y / PIECE)) }]; }
	// Clockwise seen from the front is the front side here.
	void quad(int slab, const Vector3 p[4], Vector3 n, int mat, const Vector2 uv[4], double base) {
		const Vector3 g = (p[1] - p[0]).cross(p[2] - p[0]);
		const bool flip = g.dot(n) > 0;
		for (int k : { 0, 1, 2, 0, 2, 3 }) { const int q = flip ? (4 - k) % 4 : k; put(slab, p[q].x, -p[q].z, p[q].y, n, mat, uv[q], base); }
	}
	double base_of(const RoomSlab &s) const { double z = 1e300; for (const auto &p : s.line) z = std::min(z, p.z); return z; }

	// ---------- floors and ceilings ----------
	void floors(int i) {
		const RoomSlab &s = plan.slabs[size_t(i)];
		const Look &k = looks[size_t(i)];
		if (k.ghost) return;
		if (k.steps) { stairs(i); return; }
		for (double x = std::floor(s.x0 / CELL) * CELL; x < s.x1; x += CELL) for (double y = std::floor(s.y0 / CELL) * CELL; y < s.y1; y += CELL) cell(i, x, y, CELL, 0);
	}
	void cell(int i, double x, double y, double size, int depth) {
		const RoomSlab &s = plan.slabs[size_t(i)];
		Geometry2D *G = Geometry2D::get_singleton();
		PackedVector2Array box;
		const real_t X = real_t(x), Y = real_t(y), S = real_t(size);
		box.push_back(Vector2(X, Y)); box.push_back(Vector2(X + S, Y)); box.push_back(Vector2(X + S, Y + S)); box.push_back(Vector2(X, Y + S));
		std::vector<PackedVector2Array> parts;
		TypedArray<PackedVector2Array> a = G->intersect_polygons(box, polys[size_t(i)]);
		for (int q = 0; q < a.size(); q++) parts.push_back(a[q]);
		for (size_t j = size_t(i) + 1; j < plan.slabs.size() && !parts.empty(); j++) {
			const RoomSlab &o = plan.slabs[j];
			if (o.storey != s.storey || o.x0 > x + size || o.x1 < x || o.y0 > y + size || o.y1 < y) continue;
			std::vector<PackedVector2Array> next;
			for (const PackedVector2Array &p : parts) {
				TypedArray<PackedVector2Array> c = G->clip_polygons(p, polys[j]);
				for (int q = 0; q < c.size(); q++) {
					const PackedVector2Array r = c[q];
					if (G->is_polygon_clockwise(r) && depth < 4) { for (int m = 0; m < 4; m++) cell(i, x + (m & 1) * size / 2, y + (m >> 1) * size / 2, size / 2, depth + 1); return; }
					next.push_back(r);
				}
			}
			parts.swap(next);
		}
		const Look &k = looks[size_t(i)];
		const double base = base_of(s), c = std::cos(k.yaw), n = std::sin(k.yaw);
		piece(x + size / 2, y + size / 2, s.storey);
		for (const PackedVector2Array &p : parts) {
			const PackedInt32Array t = G->triangulate_polygon(p);
			for (int q = 0; q + 2 < t.size(); q += 3) {
				Vector2 v[3] = { p[t[q]], p[t[q + 1]], p[t[q + 2]] };
				if ((v[1] - v[0]).cross(v[2] - v[0]) > 0) std::swap(v[1], v[2]);         // clockwise from above
				for (int m = 0; m < 3; m++) put(i, v[m].x, v[m].y, s.floor(v[m].x, v[m].y), Vector3(0, 1, 0), k.floor, Vector2(real_t(v[m].x * c + v[m].y * n), real_t(-v[m].x * n + v[m].y * c)), base);
				if (!s.pit) for (int m : { 0, 2, 1 }) put(i, v[m].x, v[m].y, s.top(v[m].x, v[m].y), Vector3(0, -1, 0), k.top, Vector2(v[m].x, v[m].y), base);
			}
		}
	}
	// A flight between two points: line[0] to line[1], as wide as its polygon.
	void stairs(int i) {
		const RoomSlab &s = plan.slabs[size_t(i)];
		const Look &k = looks[size_t(i)];
		const auto &a = s.line[0], &b = s.line[1];
		const double L = std::hypot(b.x - a.x, b.y - a.y), base = base_of(s);
		if (L < 0.1) return;
		const double ux = (b.x - a.x) / L, uy = (b.y - a.y) / L;
		double w0 = 1e300, w1 = -1e300, from = 1e300, to = -1e300;
		for (const auto &p : s.poly) { const double w = -(p.x - a.x) * uy + (p.y - a.y) * ux, l = (p.x - a.x) * ux + (p.y - a.y) * uy; w0 = std::min(w0, w); w1 = std::max(w1, w); from = std::min(from, l); to = std::max(to, l); }
		const int n = std::max(1, int(std::lround(std::fabs(b.z - a.z) / 0.17)));
		auto at = [&](double l, double w, double z) { return Vector3(real_t(a.x + ux * l - uy * w), real_t(z), real_t(-(a.y + uy * l + ux * w))); };
		auto tread = [&](double l0, double l1, double z) {
			const Vector3 q[4] = { at(l0, w0, z), at(l1, w0, z), at(l1, w1, z), at(l0, w1, z) };
			const Vector2 uv[4] = { Vector2(0, real_t(w0)), Vector2(real_t(l1 - l0), real_t(w0)), Vector2(real_t(l1 - l0), real_t(w1)), Vector2(0, real_t(w1)) };
			quad(i, q, Vector3(0, 1, 0), k.floor, uv, base);
		};
		piece((a.x + b.x) / 2, (a.y + b.y) / 2, s.storey);
		if (from < -0.01) tread(from, 0, a.z);
		if (to > L + 0.01) tread(L, to, b.z);
		for (int q = 0; q < n; q++) {
			const double l0 = L * q / n, l1 = L * (q + 1) / n, z0 = a.z + (b.z - a.z) * q / n, z1 = a.z + (b.z - a.z) * (q + 1) / n, z = std::min(z0, z1);
			tread(l0, l1, z);
			const bool up = b.z > a.z;
			const double l = up ? l1 : l0, d = up ? -1 : 1;
			const Vector3 r[4] = { at(l, w0, z), at(l, w1, z), at(l, w1, std::max(z0, z1)), at(l, w0, std::max(z0, z1)) };
			const Vector2 uv[4] = { Vector2(0, 0), Vector2(real_t(w1 - w0), 0), Vector2(real_t(w1 - w0), 0.17f), Vector2(0, 0.17f) };
			quad(i, r, Vector3(real_t(ux * d), 0, real_t(-uy * d)), k.floor, uv, base);
		}
	}

	// ---------- walls ----------
	struct End { int slab; bool top; };
	double at(const End &e, double x, double y) const { const RoomSlab &s = plan.slabs[size_t(e.slab)]; return e.top ? s.top(x, y) : s.floor(x, y); }
	// What of slab a stays closed towards the others, as a wall from p to q that faces along n.
	void wall(int a, const std::vector<int> &others, double px, double py, double qx, double qy, double nx, double ny, double u, bool cap, double e0, double e1) {
		const RoomSlab &s = plan.slabs[size_t(a)];
		const double mx = (px + qx) / 2, my = (py + qy) / 2;
		std::vector<std::pair<End, End>> left{ { { a, false }, { a, true } } };
		for (int o : others) {
			if (o == a || !s.open_to(plan.slabs[size_t(o)])) continue;
			const End lo{ o, false }, hi{ o, true };
			std::vector<std::pair<End, End>> next;
			for (const auto &[f, t] : left) {
				const double F = at(f, mx, my), T = at(t, mx, my), L = at(lo, mx, my), H = at(hi, mx, my);
				if (H <= F + 0.01 || L >= T - 0.01) { next.push_back({ f, t }); continue; }
				if (L > F + 0.01) next.push_back({ f, lo });
				if (H < T - 0.01) next.push_back({ hi, t });
			}
			left.swap(next);
		}
		const Look &k = looks[size_t(a)];
		const double base = base_of(s), len = std::hypot(qx - px, qy - py);
		piece(mx, my, s.storey);
		for (const auto &[f, t] : left) {
			const double f0 = at(f, px, py), f1 = at(f, qx, qy), t0 = at(t, px, py), t1 = at(t, qx, qy), z = s.floor(mx, my);
			const Vector3 v[4] = { Vector3(real_t(px), real_t(f0), real_t(-py)), Vector3(real_t(qx), real_t(f1), real_t(-qy)), Vector3(real_t(qx), real_t(t1), real_t(-qy)), Vector3(real_t(px), real_t(t0), real_t(-py)) };
			const Vector2 uv[4] = { Vector2(real_t(u), real_t(f0 - z)), Vector2(real_t(u + len), real_t(f1 - z)), Vector2(real_t(u + len), real_t(t1 - z)), Vector2(real_t(u), real_t(t0 - z)) };
			quad(a, v, Vector3(real_t(nx), 0, real_t(-ny)), k.wall, uv, base);
			if (!cap || !k.cap || !t.top || t.slab != a) continue;
			const double dx = (qx - px) / len, dy = (qy - py) / len, X0 = px - dx * e0, Y0 = py - dy * e0, X1 = qx + dx * e1, Y1 = qy + dy * e1;
			const Vector3 c[4] = { Vector3(real_t(X0), real_t(t0), real_t(-Y0)), Vector3(real_t(X1), real_t(t1), real_t(-Y1)), Vector3(real_t(X1 - nx * CAP), real_t(t1), real_t(-(Y1 - ny * CAP))), Vector3(real_t(X0 - nx * CAP), real_t(t0), real_t(-(Y0 - ny * CAP))) };
			const Vector2 w[4] = { Vector2(real_t(u), 0), Vector2(real_t(u + len), 0), Vector2(real_t(u + len), real_t(CAP)), Vector2(real_t(u), real_t(CAP)) };
			quad(a, c, Vector3(0, 1, 0), k.cap, w, base);
		}
	}
	void walls(int i) {
		const RoomSlab &s = plan.slabs[size_t(i)];
		const size_t n = s.poly.size();
		std::vector<int> in, off;
		double u = 0;
		for (size_t e = 0; e < n; e++) {
			const auto &a = s.poly[e], &b = s.poly[(e + 1) % n], &z = s.poly[(e + n - 1) % n], &c = s.poly[(e + 2) % n];
			const double L = std::hypot(b.x - a.x, b.y - a.y);
			if (L < 1e-4) continue;
			const double dx = (b.x - a.x) / L, dy = (b.y - a.y) / L, nx = -dy, ny = dx;           // n: inwards
			std::vector<double> cut{ 0, L };
			for (double q = CELL; q < L - 0.3; q += CELL) cut.push_back(q);
			for (size_t j = 0; j < plan.slabs.size(); j++) {
				const RoomSlab &o = plan.slabs[j];
				if (j == size_t(i) || o.x0 > std::max(a.x, b.x) + 0.05 || o.x1 < std::min(a.x, b.x) - 0.05 || o.y0 > std::max(a.y, b.y) + 0.05 || o.y1 < std::min(a.y, b.y) - 0.05) continue;
				for (size_t m = 0; m < o.poly.size(); m++) {
					const auto &p = o.poly[m], &q = o.poly[(m + 1) % o.poly.size()];
					const double sp = (p.x - a.x) * nx + (p.y - a.y) * ny, sq = (q.x - a.x) * nx + (q.y - a.y) * ny, lp = (p.x - a.x) * dx + (p.y - a.y) * dy, lq = (q.x - a.x) * dx + (q.y - a.y) * dy;
					if (std::fabs(sp) < 0.02) { if (lp > 0 && lp < L) cut.push_back(lp); }
					else if (sp * sq < 0 && std::fabs(sq) >= 0.02) { const double l = lp + (lq - lp) * sp / (sp - sq); if (l > 0 && l < L) cut.push_back(l); }
				}
			}
			std::sort(cut.begin(), cut.end());
			const bool convex0 = (a.x - z.x) * dy - (a.y - z.y) * dx > 1e-6, convex1 = dx * (c.y - b.y) - dy * (c.x - b.x) > 1e-6;
			for (size_t q = 0; q + 1 < cut.size(); q++) {
				const double l0 = cut[q], l1 = cut[q + 1], m = (l0 + l1) / 2;
				if (l1 - l0 < 0.004) continue;
				const double mx = a.x + dx * m, my = a.y + dy * m, E = 0.015;
				plan.owners(mx + nx * E, my + ny * E, in);
				if (std::find(in.begin(), in.end(), i) == in.end()) continue;                 // painted over here
				plan.owners(mx - nx * E, my - ny * E, off);
				const double px = a.x + dx * l0, py = a.y + dy * l0, qx = a.x + dx * l1, qy = a.y + dy * l1;
				if (!looks[size_t(i)].ghost && !looks[size_t(i)].bare) wall(i, off, px, py, qx, qy, nx, ny, u + l0, true, q == 0 && convex0 ? CAP : 0, q + 2 == cut.size() && convex1 ? CAP : 0);
				// The others go on underneath: their side of this edge.
				for (int o : off) if (o != i && !looks[size_t(o)].ghost && std::find(in.begin(), in.end(), o) == in.end() && plan.slabs[size_t(o)].open_to(s) && plan.slabs[size_t(o)].has(mx + nx * E, my + ny * E)) wall(o, { i }, px, py, qx, qy, -nx, -ny, u + l0, false, 0, 0);
			}
			u += L;
		}
	}
};
} // namespace

Array OsmRooms::build(const Array &slabs, const PackedFloat64Array &lamps) {
	plan = RoomPlan();
	Work w{ plan, {}, Lamps(lamps), {}, {} };
	for (int i = 0; i < slabs.size(); i++) {
		const Dictionary d = slabs[i];
		PackedVector2Array p = d["poly"];
		if (p.size() < 3) continue;
		if (Geometry2D::get_singleton()->is_polygon_clockwise(p)) p.reverse();
		RoomSlab s;
		for (const Vector2 &q : p) s.poly.push_back({ q.x, q.y, 0 });
		for (const Vector3 &q : PackedVector3Array(d["line"])) s.line.push_back({ q.x, q.y, q.z });
		if (s.line.empty()) continue;
		s.tall = d.get("tall", 3.0); s.ceil = d.get("ceil", NAN); s.storey = d.get("storey", 0);
		s.link = d.get("link", false); s.rail = d.get("rail", false); s.pit = d.get("pit", false);
		plan.slabs.push_back(std::move(s));
		Look k;
		k.floor = d.get("floor", 0); k.wall = d.get("wall", 0); k.top = d.get("top", 0); k.cap = d.get("cap", 0);
		k.yaw = d.get("yaw", 0.0); k.steps = d.get("steps", false); k.ghost = d.get("ghost", false); k.bare = d.get("bare", false); k.tint = d.get("tint", Color(1, 1, 1));
		w.looks.push_back(k); w.polys.push_back(p);
	}
	plan.index();
	for (size_t i = 0; i < plan.slabs.size(); i++) { w.floors(int(i)); w.walls(int(i)); }
	Array out;
	for (auto &[k, o] : w.out) {
		if (o.v.empty()) continue;
		Array a;
		a.resize(Mesh::ARRAY_MAX);
		const int64_t n = int64_t(o.v.size());
		PackedVector3Array v, m; PackedColorArray c; PackedVector2Array u, u2;
		v.resize(n); m.resize(n); c.resize(n); u.resize(n); u2.resize(n);
		std::copy(o.v.begin(), o.v.end(), v.ptrw()); std::copy(o.n.begin(), o.n.end(), m.ptrw()); std::copy(o.c.begin(), o.c.end(), c.ptrw()); std::copy(o.uv.begin(), o.uv.end(), u.ptrw()); std::copy(o.uv2.begin(), o.uv2.end(), u2.ptrw());
		a[Mesh::ARRAY_VERTEX] = v; a[Mesh::ARRAY_NORMAL] = m; a[Mesh::ARRAY_COLOR] = c; a[Mesh::ARRAY_TEX_UV] = u; a[Mesh::ARRAY_TEX_UV2] = u2;
		Dictionary d;
		d["arrays"] = a; d["storey"] = k.first;
		out.push_back(d);
	}
	return out;
}
void OsmRooms::add_boxes(const PackedFloat64Array &b) {
	for (int i = 0; i + 6 < b.size(); i += 7) plan.boxes.push_back({ b[i], b[i + 1], b[i + 2], b[i + 3], b[i + 4], b[i + 5], b[i + 6] });
	plan.index();
}
void OsmRooms::give(const Ref<OsmMap> &map, int id) const { if (map.is_valid()) { RoomPlan p = plan; map->walk().rooms.put(id, std::move(p)); } }
double OsmRooms::floor_at(double x, double y, double h, double climb) const { const int i = plan.under(x, y, h, climb); return i < 0 ? NAN : plan.slabs[size_t(i)].floor(x, y); }
bool OsmRooms::inside(double x, double y, double h, double rad) const {
	Rooms r;
	const int i = plan.under(x, y, h, 0.5);
	if (i < 0 || std::fabs(plan.slabs[size_t(i)].floor(x, y) - h) > 0.45 || plan.solid(x, y, h, 1.7, rad)) return false;
	std::vector<int> o;
	for (int k = 0; k < 8; k++) { plan.owners(x + std::cos(k * 0.7853981) * rad, y + std::sin(k * 0.7853981) * rad, o); bool ok = false; for (int j : o) ok = ok || std::fabs(plan.slabs[size_t(j)].floor(x, y) - plan.slabs[size_t(i)].floor(x, y)) < 0.4; if (!ok) return false; }
	return true;
}
double OsmRooms::light(const PackedFloat64Array &lamps, double x, double y, double z) const { return Lamps(lamps).light(x, y, z); }

void OsmRooms::_bind_methods() {
	ClassDB::bind_method(D_METHOD("build", "slabs", "lamps"), &OsmRooms::build);
	ClassDB::bind_method(D_METHOD("add_boxes", "boxes"), &OsmRooms::add_boxes);
	ClassDB::bind_method(D_METHOD("give", "map", "id"), &OsmRooms::give);
	ClassDB::bind_method(D_METHOD("floor_at", "x", "y", "h", "climb"), &OsmRooms::floor_at);
	ClassDB::bind_method(D_METHOD("inside", "x", "y", "h", "rad"), &OsmRooms::inside);
	ClassDB::bind_method(D_METHOD("light", "lamps", "x", "y", "z"), &OsmRooms::light);
}

} // namespace osmcore
