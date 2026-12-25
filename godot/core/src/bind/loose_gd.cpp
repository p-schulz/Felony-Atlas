#include "loose_gd.h"
#include <godot_cpp/core/class_db.hpp>
#include <numeric>

using namespace godot;

namespace osmcore {
namespace {

struct Box { V3 lo{ 1e9, 1e9, 1e9 }, hi{ -1e9, -1e9, -1e9 }; void add(const V3 &p) { lo = { std::min(lo.x, p.x), std::min(lo.y, p.y), std::min(lo.z, p.z) }; hi = { std::max(hi.x, p.x), std::max(hi.y, p.y), std::max(hi.z, p.z) }; } V3 size() const { return hi - lo; } V3 mid() const { return (lo + hi) * 0.5; } double vol() const { const V3 s = size(); return std::max(s.x, 0.02) * std::max(s.y, 0.02) * std::max(s.z, 0.02); } };
struct Piece { std::vector<int> tris; Box box; bool bike = false; };

V3 at(const Soup &s, size_t v) { return { s.pos[v * 3], s.pos[v * 3 + 1], s.pos[v * 3 + 2] }; }
Box box_of(const Soup &s) { Box b; for (size_t v = 0; v < s.verts(); v++) b.add(at(s, v)); return b; }
void copy(Soup &o, const Soup &s, int tri) {
	for (int k = 0; k < 3; k++) {
		const size_t v = size_t(tri) * 3 + k;
		o.pos.insert(o.pos.end(), &s.pos[v * 3], &s.pos[v * 3] + 3); o.nrm.insert(o.nrm.end(), &s.nrm[v * 3], &s.nrm[v * 3] + 3);
		o.uv.insert(o.uv.end(), &s.uv[v * 2], &s.uv[v * 2] + 2); o.custom.insert(o.custom.end(), &s.custom[v * 4], &s.custom[v * 4] + 4);
	}
	o.tag.push_back(s.tag[tri]);
}
// The parts a mesh is made of: triangles that share corners.
std::vector<Piece> parts(const Soup &s) {
	std::unordered_map<int64_t, int> ids;
	const int n = int(s.tag.size());
	std::vector<int> up(n);
	std::iota(up.begin(), up.end(), 0);
	auto root = [&](int i) { while (up[i] != i) i = up[i] = up[up[i]]; return i; };
	for (int t = 0; t < n; t++) for (int k = 0; k < 3; k++) {
		const V3 p = at(s, size_t(t) * 3 + k);
		const int64_t key = (int64_t(std::llround(p.x * 500)) & 0x1fffff) | (int64_t(std::llround(p.y * 500)) & 0x1fffff) << 21 | (int64_t(std::llround(p.z * 500)) & 0x1fffff) << 42;
		const auto e = ids.emplace(key, t);
		if (!e.second) up[root(t)] = root(e.first->second);
	}
	std::unordered_map<int, size_t> of;
	std::vector<Piece> out;
	for (int t = 0; t < n; t++) {
		const auto e = of.emplace(root(t), out.size());
		if (e.second) out.emplace_back();
		Piece &p = out[e.first->second];
		p.tris.push_back(t); p.bike = p.bike || (s.tag[t] & Soup::BIKE);
		for (int k = 0; k < 3; k++) p.box.add(at(s, size_t(t) * 3 + k));
	}
	return out;
}
void merge(Piece &a, const Piece &b) { a.tris.insert(a.tris.end(), b.tris.begin(), b.tris.end()); a.box.add(b.box.lo); a.box.add(b.box.hi); }
bool thin(const Box &b) { const V3 s = b.size(); return std::min(s.x, std::min(s.y, s.z)) < 0.012; }
// Panels and lids go with the body they sit on. units: each thing by itself, bicycles whole.
void group(std::vector<Piece> &P, bool units) {
	std::sort(P.begin(), P.end(), [](const Piece &a, const Piece &b) { return a.box.vol() > b.box.vol(); });
	std::vector<Piece> out;
	for (const Piece &p : P) {
		Piece *to = nullptr;
		const V3 m = p.box.mid();
		for (Piece &q : out) {
			if (p.bike || q.bike) { if (p.bike && q.bike && std::fabs(m.x - q.box.mid().x) < 0.35) to = &q; continue; }
			const V3 a = q.box.mid(), d = m - a, h = q.box.size() * 0.5;
			const bool on = std::fabs(d.x) < h.x + 0.03 && std::fabs(d.y) < h.y + 0.03 && std::fabs(d.z) < h.z + 0.05;
			if ((thin(p.box) && on) || (units && jhypot(d.x, d.y) < 0.15 && p.box.vol() < 0.3 * q.box.vol())) { to = &q; break; }
		}
		if (to) merge(*to, p); else out.push_back(p);
	}
	P = std::move(out);
}
// A box with the look of a triangle of another mesh; su, sv: texture tiles per metre.
Soup board(const V3 &lo, const V3 &hi, const Soup &like, int tri, double su, double sv) {
	Soup o;
	for (int f = 0; f < 6; f++) {
		const int a = f / 2, b = (a + 1) % 3, c = (a + 2) % 3;
		auto get = [](const V3 &v, int i) { return i == 0 ? v.x : i == 1 ? v.y : v.z; };
		double q[4][3], n[3] = { 0, 0, 0 };
		n[a] = f % 2 ? 1 : -1;
		for (int k = 0; k < 4; k++) { q[k][a] = get(f % 2 ? hi : lo, a); q[k][b] = get(k == 1 || k == 2 ? hi : lo, b); q[k][c] = get(k > 1 ? hi : lo, c); }
		static const int IN[6] = { 0, 1, 2, 0, 2, 3 }, OUT[6] = { 0, 2, 1, 0, 3, 2 };
		for (int k = 0; k < 6; k++) {              // clockwise from outside, as the engine wants it
			const double *p = q[(f % 2 ? OUT : IN)[k]];
			for (int i = 0; i < 3; i++) { o.pos.push_back(float(p[i])); o.nrm.push_back(float(n[i])); }
			o.uv.push_back(float((a == 0 ? p[1] : p[0]) * su)); o.uv.push_back(float(-(a == 2 ? p[1] : p[2]) * sv));
			o.custom.insert(o.custom.end(), &like.custom[size_t(tri) * 12], &like.custom[size_t(tri) * 12] + 4);
		}
		o.tag.push_back(like.tag[tri]); o.tag.push_back(like.tag[tri]);
	}
	return o;
}

} // namespace

LooseBody &OsmLoose::add(Soup &&s, int kind, double mass, const V3 &p, double yaw) {
	const Box bx = box_of(s);
	const V3 m = bx.mid();
	for (size_t v = 0; v < s.verts(); v++) { s.pos[v * 3] -= float(m.x); s.pos[v * 3 + 1] -= float(m.y); s.pos[v * 3 + 2] -= float(m.z); }
	LooseBody b;
	b.id = next++; b.kind = kind; b.burst = PROP_KINDS[kind].burst;
	b.set_yaw(yaw);
	const double c = std::cos(yaw), q = std::sin(yaw);
	b.p = { p.x + m.x * c - m.y * q, p.y + m.x * q + m.y * c, p.z + m.z };
	b.set_box(bx.size() * 0.5, std::max(1.0, mass));
	b.floor = b.p.z - b.half.z;
	// The corners that stick out furthest in 26 directions.
	std::vector<size_t> far;
	for (int i = 0; i < 27; i++) {
		const V3 d{ double(i % 3 - 1), double(i / 3 % 3 - 1), double(i / 9 - 1) };
		if (i == 13) continue;
		size_t best = 0;
		double bd = -1e9;
		for (size_t v = 0; v < s.verts(); v++) { const double e = at(s, v).dot(d); if (e > bd + 1e-5) { bd = e; best = v; } }
		bool have = false;
		for (size_t f : far) have = have || (at(s, f) - at(s, best)).len() < 0.02;
		if (!have) far.push_back(best);
	}
	for (size_t v : far) b.pts.push_back(at(s, v));
	soups[b.id] = std::move(s);
	fresh.push_back(b.id);
	sim.bodies.push_back(std::move(b));
	return sim.bodies.back();
}
void OsmLoose::drop(size_t i) {
	const int id = sim.bodies[i].id;
	const auto f = std::find(fresh.begin(), fresh.end(), id);
	if (f != fresh.end()) fresh.erase(f); else gone.push_back(id);
	soups.erase(id);
	sim.bodies.erase(sim.bodies.begin() + ptrdiff_t(i));
}
// One body becomes several: the things it stands for (units), or its planks, panes and frame.
void OsmLoose::split(size_t index, bool units) {
	const LooseBody b = sim.bodies[index];
	const PropKind &K = PROP_KINDS[b.kind];
	const Soup s = soups[b.id];
	std::vector<Piece> P = parts(s);
	group(P, units);
	std::vector<Soup> out;
	for (const Piece &p : P) {
		const V3 e = p.box.size(), &lo = p.box.lo, &hi = p.box.hi;
		if (!units && (K.style & PROP_BOARDS)) {
			// Boards round the sides and a lid; the inside was air.
			const double su = K.name == std::string("prop:crates") ? 1.11 : 0.83, sv = su > 1 ? 1.11 : 6.67, t = 0.035;
			const int k = std::max(2, int(std::lround(e.x / 0.3)));
			for (int i = 0; i < k; i++) for (int side = 0; side < 2; side++) {
				const double x0 = lo.x + e.x * i / k, x1 = lo.x + e.x * (i + 1) / k - 0.01;
				out.push_back(side ? board({ x0, hi.y - t, lo.z }, { x1, hi.y, hi.z }, s, p.tris[0], su, sv) : board({ x0, lo.y, hi.z - t }, { x1, hi.y - t, hi.z }, s, p.tris[0], su, sv));
			}
			continue;
		}
		const bool pane = (K.style & PROP_GLASS) && std::min(e.x, e.y) < 0.1 && e.z > 1.5;
		if (!units && pane) {
			const bool along = e.x > e.y;
			const int k = std::max(2, int(std::lround(std::max(e.x, e.y) / 0.8)));
			for (int i = 0; i < k; i++) for (int j = 0; j < 3; j++) {
				const double a = double(i) / k, c = double(i + 1) / k, z0 = lo.z + e.z * j / 3, z1 = lo.z + e.z * (j + 1) / 3;
				out.push_back(along ? board({ lo.x + e.x * a, lo.y, z0 }, { lo.x + e.x * c, hi.y, z1 }, s, p.tris[0], 1, 1) : board({ lo.x, lo.y + e.y * a, z0 }, { hi.x, lo.y + e.y * c, z1 }, s, p.tris[0], 1, 1));
			}
			continue;
		}
		Soup o;
		for (int t : p.tris) copy(o, s, t);
		out.push_back(std::move(o));
	}
	if (out.size() < 2 && units) return;
	if (out.size() < 2) { sim.bodies[index].burst = 0; sim.bodies[index].broke = false; return; }
	double all = 0;
	for (const Soup &o : out) all += box_of(o).vol();
	V3 ax[3];
	b.axes(ax);
	drop(index);
	for (Soup &o : out) {
		const Box bx = box_of(o);
		const V3 m = bx.mid(), r = ax[0] * m.x + ax[1] * m.y + ax[2] * m.z;
		LooseBody &n = add(std::move(o), b.kind, units ? K.mass : b.mass * bx.vol() / all, {}, 0);
		n.p = b.p + r;
		for (int i = 0; i < 4; i++) n.q[i] = b.q[i];
		n.v = b.v + b.w.cross(r); n.w = b.w; n.floor = b.floor;
		if (units) continue;
		n.burst = 0;
		const double hard = std::min(4.0, 0.6 + b.v.len() * 0.35);
		n.v = n.v + V3{ (sim.random() - 0.5) * hard, (sim.random() - 0.5) * hard, sim.random() * hard * 0.8 } + r * 0.8;
		n.w = n.w + V3{ sim.random() - 0.5, sim.random() - 0.5, sim.random() - 0.5 } * (2 * hard);
	}
}

void OsmLoose::take(const Ref<OsmMap> &map, const Dictionary &f) {
	const int i = int(f.get("knock", -1));
	if (map.is_null() || i < 0 || i >= int(map->d.grid.knocks.size()) || map->d.grid.knocks[size_t(i)].prop < 0) return;
	const Knock &k = map->d.grid.knocks[size_t(i)];
	Soup s = map->cut_prop(k);
	if (s.tag.empty()) return;
	const PropKind &K = PROP_KINDS[k.prop];
	const size_t n0 = sim.bodies.size();
	add(std::move(s), k.prop, K.mass, { k.x, k.y, 0 }, k.yaw);
	if (K.style & PROP_UNITS) split(n0, true);
	const double sp = double(f.get("blast", 0.0));
	if (sp <= 0) return;
	const V3 d{ double(f["vx"]), double(f["vy"]), 0 };
	for (size_t b = n0; b < sim.bodies.size(); b++) {
		LooseBody &q = sim.bodies[b];
		const double g = sp * std::min(1.0, 90 / q.mass);
		q.kick(V3{ d.x * g, d.y * g, g * 0.7 } * q.mass, { 0, 0, -0.3 * q.half.z });
		q.broke = q.burst > 0 && sp > q.burst;
	}
}

int OsmLoose::put_box(const Vector3 &foot, double yaw, const Vector3 &size, double mass) {
	LooseBody b;
	b.id = next++; b.kind = std::max(0, prop_kind("prop:crates")); b.stacks = true;
	b.set_yaw(yaw);
	b.set_box(V3{ size.x * 0.5, size.y * 0.5, size.z * 0.5 }, std::max(1.0, mass));
	b.rest = true; b.floor = foot.z; b.p = { foot.x, foot.y, foot.z + size.z * 0.5 };
	for (int i = 0; i < 8; i++) b.pts.push_back({ b.half.x * (i & 1 ? 1 : -1), b.half.y * (i & 2 ? 1 : -1), b.half.z * (i & 4 ? 1 : -1) });
	sim.bodies.push_back(b);
	return b.id;
}
void OsmLoose::hit(int id, const Vector3 &at, const Vector3 &dv, double kilos) {
	LooseBody *b = find(id);
	if (!b) return;
	b->still = 0;
	b->kick(V3{ dv.x, dv.y, dv.z } * (b->mass * kilos / (b->mass + kilos)), V3{ at.x, at.y, at.z } - b->p);
}
void OsmLoose::pull(int id, const Vector3 &to) {
	LooseBody *b = find(id);
	if (!b) return;
	V3 v = (V3{ to.x, to.y, to.z } - b->p) * 9;
	if (v.len() > 12) v = v.unit() * 12;
	b->v = v; b->w = b->w * 0.9; b->rest = false; b->still = 0;
}

PackedFloat64Array OsmLoose::step(double dt, const Ref<OsmMap> &map, const Ref<OsmTraffic> &traffic, const PackedFloat64Array &cars) {
	PackedFloat64Array out;
	const int64_t n = cars.size() / 11;
	out.resize(n * 3);
	out.fill(0);
	if (map.is_null() || sim.bodies.empty()) return out;
	std::vector<Pusher> P;
	for (int64_t i = 0; i < n; i++) { const double *c = cars.ptr() + i * 11; P.push_back({ c[0], c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10] }); }
	if (traffic.is_valid() && traffic->sim) {
		auto drive = [&](const Body &b) { if (std::fabs(b.v) > 0.05) P.push_back({ b.x, b.y, b.yaw, b.L, b.W, b.h, b.H, std::cos(b.yaw) * b.v, std::sin(b.yaw) * b.v, 0, 0 }); };
		for (const Vehicle *v : traffic->sim->vehicles) drive(*v);
		if (traffic->sim->rail) for (const RailCar *c : traffic->sim->rail->cars) drive(*c);
	}
	for (size_t i = 0; i < sim.bodies.size();) { const int id = sim.bodies[i].id; if (sim.bodies[i].broke) split(i, false); if (i < sim.bodies.size() && sim.bodies[i].id == id) i++; }
	sim.step(dt, map->d.grid, P);
	for (int64_t i = 0; i < n; i++) { out[i * 3] = P[size_t(i)].dvx; out[i * 3 + 1] = P[size_t(i)].dvy; out[i * 3 + 2] = P[size_t(i)].dspin; }
	return out;
}

Array OsmLoose::take_new() {
	Array a;
	for (int id : fresh) {
		// Into the engine's axes: x forward, y up, z right.
		Soup s = soups[id];
		for (std::vector<float> *l : { &s.pos, &s.nrm }) for (size_t v = 0; v < s.verts(); v++) { float *p = &(*l)[v * 3]; const float y = p[1]; p[1] = p[2]; p[2] = -y; }
		a.push_back(id); a.push_back(s.mesh());
	}
	fresh.clear();
	return a;
}
PackedInt32Array OsmLoose::take_gone() { PackedInt32Array g = gone; gone.clear(); return g; }
PackedInt32Array OsmLoose::awake() const { PackedInt32Array a; for (const LooseBody &b : sim.bodies) if (!b.rest || b.still > 0) a.push_back(b.id); return a; }
Transform3D OsmLoose::transform(int id) const {
	for (const LooseBody &b : sim.bodies) if (b.id == id) {
		V3 a[3];
		b.axes(a);
		auto v = [](const V3 &q, double k) { return Vector3(real_t(q.x * k), real_t(q.z * k), real_t(-q.y * k)); };
		return Transform3D(Basis(v(a[0], 1), v(a[2], 1), v(a[1], -1)), v(b.p, 1));
	}
	return Transform3D();
}
PackedFloat64Array OsmLoose::take_hits() {
	PackedFloat64Array a;
	for (const Knocked &k : sim.hits) for (double v : { k.x, k.y, k.h, k.speed, double(PROP_KINDS[k.kind].sound), double(k.broke) }) a.push_back(v);
	sim.hits.clear();
	return a;
}
PackedFloat64Array OsmLoose::flying(double speed) const {
	PackedFloat64Array a;
	for (const LooseBody &b : sim.bodies) if (!b.rest && jhypot(b.v.x, b.v.y) > speed) for (double v : { b.p.x, b.p.y, b.p.z, b.v.x, b.v.y, b.mass }) a.push_back(v);
	return a;
}
void OsmLoose::trim(double x, double y, double r, double age, int most) {
	for (size_t i = sim.bodies.size(); i-- > 0;) { const LooseBody &b = sim.bodies[i]; if (b.p.z < -500 || (b.age > age && sq(b.p.x - x) + sq(b.p.y - y) > r * r)) drop(i); }
	while (int(sim.bodies.size()) > most) drop(0);
}
void OsmLoose::clear() { while (!sim.bodies.empty()) drop(sim.bodies.size() - 1); sim.hits.clear(); }

void OsmLoose::_bind_methods() {
	ClassDB::bind_method(D_METHOD("take", "map", "fallen"), &OsmLoose::take);
	ClassDB::bind_method(D_METHOD("step", "dt", "map", "traffic", "cars"), &OsmLoose::step);
	ClassDB::bind_method(D_METHOD("people", "list"), &OsmLoose::people);
	ClassDB::bind_method(D_METHOD("put_box", "foot", "yaw", "size", "mass"), &OsmLoose::put_box);
	ClassDB::bind_method(D_METHOD("hit", "id", "at", "dv", "kilos"), &OsmLoose::hit);
	ClassDB::bind_method(D_METHOD("pull", "id", "to"), &OsmLoose::pull);
	ClassDB::bind_method(D_METHOD("blast", "x", "y", "h", "r", "speed"), &OsmLoose::blast);
	ClassDB::bind_method(D_METHOD("take_new"), &OsmLoose::take_new);
	ClassDB::bind_method(D_METHOD("take_gone"), &OsmLoose::take_gone);
	ClassDB::bind_method(D_METHOD("awake"), &OsmLoose::awake);
	ClassDB::bind_method(D_METHOD("transform", "id"), &OsmLoose::transform);
	ClassDB::bind_method(D_METHOD("take_hits"), &OsmLoose::take_hits);
	ClassDB::bind_method(D_METHOD("flying", "speed"), &OsmLoose::flying);
	ClassDB::bind_method(D_METHOD("trim", "x", "y", "r", "age", "most"), &OsmLoose::trim);
	ClassDB::bind_method(D_METHOD("clear"), &OsmLoose::clear);
	ClassDB::bind_method(D_METHOD("count"), &OsmLoose::count);
}

} // namespace osmcore
