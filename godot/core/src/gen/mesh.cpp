// Triangle buffers (meshbuf.js) and polygon triangulation (vendor/earcut.js 3, ISC licence,
// Copyright (c) 2016, Mapbox). x = east, y = up, z = south; UVs in metres.
#include "model.h"

namespace osmcore::gen {

void MeshBuf::wall(const Pts &p, const std::vector<double> &top, const std::vector<double> &bot, int side, int f) {
	const int n = int(p.size());
	if (n < 2) return;
	double s = 0;
	const int base = count();                   // top i = base + 2i, bottom i = base + 2i + 1
	for (int i = 0; i < n; i++) {
		if (i > 0) s += jhypot(p[i].x - p[i - 1].x, p[i].y - p[i - 1].y);
		v(p[i].x, p[i].y, top[i], s, top[i]);
		v(p[i].x, p[i].y, bot[i], s, bot[i]);
	}
	for (int i = 0; i < n - 1; i++) {
		if (top[i] - bot[i] < 1e-4 && top[i + 1] - bot[i + 1] < 1e-4) continue;
		if (std::fabs(p[i + 1].x - p[i].x) + std::fabs(p[i + 1].y - p[i].y) < 1e-6) continue;
		const int t0 = base + 2 * i, b0 = t0 + 1, t1 = t0 + 2, b1 = t0 + 3;
		if (side < 0) { t(b0, b1, t1, f); t(b0, t1, t0, f); }
		else { t(b0, t1, b1, f); t(b0, t0, t1, f); }
	}
}
void MeshBuf::cap(const Pt &p, const Pt &q, double top0, double bot0, double top1, double bot1, V2 face, int f) {
	const double dx = q.x - p.x, dy = q.y - p.y;
	wall({ p, q }, { top0, top1 }, { bot0, bot1 }, (-dy * face.x + dx * face.y) >= 0 ? 1 : -1, f);
}
void MeshBuf::face(const Pts &p, const Pt &dir, int f, const std::vector<Span> *uvs) {
	const int n = int(p.size());
	if (n < 3) return;
	const int a = count();
	for (int i = 0; i < n; i++) v(p[i].x, p[i].y, p[i].h, uvs ? (*uvs)[i].first : p[i].x + p[i].y, uvs ? (*uvs)[i].second : p[i].h);
	const double *P = pos.data();
	for (int i = 1; i < n - 1; i++) {
		const int b = a + i, c = a + i + 1;
		const double ux = P[b * 3] - P[a * 3], uy = P[b * 3 + 1] - P[a * 3 + 1], uz = P[b * 3 + 2] - P[a * 3 + 2];
		const double vx = P[c * 3] - P[a * 3], vy = P[c * 3 + 1] - P[a * 3 + 1], vz = P[c * 3 + 2] - P[a * 3 + 2];
		const double nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
		if (nx * nx + ny * ny + nz * nz < 1e-14) continue;
		if (nx * dir.x + ny * dir.h - nz * dir.y >= 0) t(a, b, c, f); else t(a, c, b, f);
	}
}
void MeshBuf::box(const Pts &c, double h0, double h1, int f) {
	Pts top;
	for (const Pt &q : c) top.push_back(pt(q.x, q.y, h1));
	face(top, pt(0, 0, 1), f);
	double cx = 0, cy = 0;
	for (const Pt &q : c) { cx += q.x; cy += q.y; }
	cx /= 4; cy /= 4;
	for (int i = 0; i < 4; i++) {
		const Pt &a = c[i], &b = c[(i + 1) % 4];
		face({ pt(a.x, a.y, h0), pt(b.x, b.y, h0), pt(b.x, b.y, h1), pt(a.x, a.y, h1) }, pt((a.x + b.x) / 2 - cx, (a.y + b.y) / 2 - cy, 0), f);
	}
}
int MeshBuf::polygon(const Pts &p, int f, const Pt *center) {
	if (p.size() < 3) return 0;
	Pts ring = p;
	std::vector<int> tris;
	bool ok = false;
	if (simple_polygon(ring)) {
		std::vector<double> flat;
		for (const Pt &q : ring) { flat.push_back(q.x); flat.push_back(q.y); }
		tris = earcut(flat);
		double a = 0;                           // earcut drops triangles on degenerate input
		for (size_t i = 0; i < tris.size(); i += 3) {
			const Pt &A = ring[tris[i]], &B = ring[tris[i + 1]], &C = ring[tris[i + 2]];
			a += std::fabs((B.x - A.x) * (C.y - A.y) - (B.y - A.y) * (C.x - A.x)) / 2;
		}
		ok = !(std::fabs(a - std::fabs(polygon_area(ring))) > 0.05 * std::fabs(polygon_area(ring)) + 0.01);
	}
	if (!ok && center) {
		const int c = v(center->x, center->y, center->h, center->x, center->y), base = count(), n = int(p.size());
		for (const Pt &q : p) v(q.x, q.y, q.h, q.x, q.y);
		for (int i = 0; i < n; i++) t_up(c, base + i, base + (i + 1) % n, f);
		return n;
	}
	if (!ok) {
		ring = convex_hull(p);
		if (ring.size() < 3) return 0;
		tris.clear();
		for (int i = 1; i < int(ring.size()) - 1; i++) { tris.push_back(0); tris.push_back(i); tris.push_back(i + 1); }
	}
	const int base = count();
	for (const Pt &q : ring) v(q.x, q.y, q.h, q.x, q.y);
	for (size_t i = 0; i < tris.size(); i += 3) t_up(base + tris[i], base + tris[i + 1], base + tris[i + 2], f);
	return int(tris.size() / 3);
}
MeshBuf &MeshSet::get(std::string_view group, std::string_view material) {
	if (under && group.substr(0, 6) != "tunnel") group = group == "marking" || group == "curb_shadow" ? "tunnel_marking" : "tunnel";
	std::string k;
	k.reserve(group.size() + material.size() + 1);
	k.append(group).append("/").append(material);
	auto [it, fresh] = map_.try_emplace(std::move(k), nullptr);
	if (fresh) { all.emplace_back(); it->second = &all.back(); it->second->group = group; it->second->material = material; }
	return *it->second;
}

// ---------- earcut ----------
namespace {
struct ENode { int i; double x, y; ENode *prev = nullptr, *next = nullptr; int32_t z = 0; ENode *prevZ = nullptr, *nextZ = nullptr; };

class Earcut {
public:
	std::vector<int> run(const std::vector<double> &data, const std::vector<int> &holes) {
		const int outer_len = holes.empty() ? int(data.size()) : holes[0] * 2;
		ENode *outer = list(data, 0, outer_len, true);
		if (!outer || outer->next == outer->prev) return std::move(tri_);
		if (!holes.empty()) outer = eliminate_holes(data, holes, outer);
		if (data.size() > 160) {
			minX_ = data[0]; minY_ = data[1];
			double maxX = minX_, maxY = minY_;
			for (int i = 2; i < outer_len; i += 2) {
				const double x = data[i], y = data[i + 1];
				if (x < minX_) minX_ = x;
				if (y < minY_) minY_ = y;
				if (x > maxX) maxX = x;
				if (y > maxY) maxY = y;
			}
			inv_ = jmax(maxX - minX_, maxY - minY_);
			inv_ = inv_ != 0 ? 32767 / inv_ : 0;
		}
		linked(outer);
		while (!split_.empty()) { ENode *n = split_.back(); split_.pop_back(); linked(n); }
		return std::move(tri_);
	}
private:
	std::deque<ENode> pool_;
	std::vector<int> tri_;
	std::unordered_set<ENode *> steiners_;
	std::vector<ENode *> split_, sort_;
	bool filtered_ = false, index_active_ = false;
	double minX_ = 0, minY_ = 0, inv_ = 0;
	struct Block { double b[4]; ENode *head, *stop; };
	std::vector<Block> blocks_;

	static double area(const ENode *p, const ENode *q, const ENode *r) { return (q->y - p->y) * (r->x - q->x) - (q->x - p->x) * (r->y - q->y); }
	static bool equals(const ENode *a, const ENode *b) { return a->x == b->x && a->y == b->y; }
	ENode *create(int i, double x, double y) { pool_.push_back({ i, x, y }); return &pool_.back(); }
	ENode *insert(int i, double x, double y, ENode *last) {
		ENode *p = create(i, x, y);
		if (!last) p->prev = p->next = p;
		else { p->next = last->next; p->prev = last; last->next->prev = p; last->next = p; }
		return p;
	}
	void remove(ENode *p) {
		p->next->prev = p->prev; p->prev->next = p->next;
		if (p->prevZ) p->prevZ->nextZ = p->nextZ;
		if (p->nextZ) p->nextZ->prevZ = p->prevZ;
		if (index_active_) grow(p->prev, p->next);
	}
	ENode *list(const std::vector<double> &d, int start, int end, bool clockwise) {
		ENode *last = nullptr;
		double sum = 0;
		for (int i = start, j = end - 2; i < end; i += 2) { sum += (d[j] - d[i]) * (d[i + 1] + d[j + 1]); j = i; }
		if (clockwise == (sum > 0)) for (int i = start; i < end; i += 2) last = insert(i / 2, d[i], d[i + 1], last);
		else for (int i = end - 2; i >= start; i -= 2) last = insert(i / 2, d[i], d[i + 1], last);
		if (last && equals(last, last->next)) { remove(last); last = last->next; }
		return last;
	}
	ENode *filter(ENode *start, ENode *end = nullptr) {
		if (!end) end = start;
		const bool full = end == start;
		ENode *p = start;
		bool again;
		do {
			again = false;
			if (p != p->next && !steiners_.count(p) && (equals(p, p->next) || area(p->prev, p, p->next) == 0)) {
				if (full || p == end) end = p->prev;
				filtered_ = true;
				remove(p);
				p = p->prev;
				again = true;
			} else if (full || p != end) { p = p->next; again = !full; }
		} while (again || p != end);
		return end;
	}
	void linked(ENode *ear) {
		if (inv_ != 0) index_curve(ear);
		ENode *stop = ear;
		bool cured = false, convex = inv_ != 0 && is_convex(ear);
		while (ear->prev != ear->next) {
			ENode *prev = ear->prev, *next = ear->next;
			if (area(prev, ear, next) < 0 && (convex || (inv_ != 0 ? is_ear_hashed(ear) : is_ear(ear)))) {
				tri_.push_back(prev->i); tri_.push_back(ear->i); tri_.push_back(next->i);
				remove(ear);
				ear = stop = next;
				continue;
			}
			convex = false;
			ear = next;
			if (ear == stop) {
				filtered_ = false;
				ear = filter(ear);
				if (filtered_) { stop = ear; continue; }
				if (!cured) { ear = cure(ear); stop = ear; cured = true; continue; }
				split(ear);
				break;
			}
		}
	}
	static bool is_convex(ENode *s) { ENode *p = s; do { if (area(p->prev, p, p->next) >= 0) return false; p = p->next; } while (p != s); return true; }
	static bool in_triangle(double ax, double ay, double bx, double by, double cx, double cy, double px, double py) {
		return (cx - px) * (ay - py) >= (ax - px) * (cy - py) && (ax - px) * (by - py) >= (bx - px) * (ay - py) && (bx - px) * (cy - py) >= (cx - px) * (by - py);
	}
	struct Ear {
		const ENode *a, *b, *c; double x0, y0, x1, y1;
		explicit Ear(const ENode *e) : a(e->prev), b(e), c(e->next), x0(std::min({ a->x, b->x, c->x })), y0(std::min({ a->y, b->y, c->y })), x1(std::max({ a->x, b->x, c->x })), y1(std::max({ a->y, b->y, c->y })) {}
		bool blocked(const ENode *p) const {
			return p->x >= x0 && p->x <= x1 && p->y >= y0 && p->y <= y1 && !(a->x == p->x && a->y == p->y) && in_triangle(a->x, a->y, b->x, b->y, c->x, c->y, p->x, p->y) && area(p->prev, p, p->next) >= 0;
		}
	};
	static bool is_ear(ENode *ear) {
		const Ear e(ear);
		for (const ENode *p = e.c->next; p != e.a; p = p->next) if (e.blocked(p)) return false;
		return true;
	}
	bool is_ear_hashed(ENode *ear) {
		const Ear e(ear);
		const int32_t minZ = z_order(e.x0, e.y0), maxZ = z_order(e.x1, e.y1);
		for (const ENode *p = ear->prevZ; p && p->z >= minZ; p = p->prevZ) if (p != e.c && e.blocked(p)) return false;
		for (const ENode *n = ear->nextZ; n && n->z <= maxZ; n = n->nextZ) if (n != e.c && e.blocked(n)) return false;
		return true;
	}
	ENode *cure(ENode *start) {
		ENode *p = start;
		bool cured = false;
		do {
			ENode *a = p->prev, *b = p->next->next;
			if (intersects(a, p, p->next, b, false) && locally_inside(a, b) && locally_inside(b, a)) {
				tri_.push_back(a->i); tri_.push_back(p->i); tri_.push_back(b->i);
				remove(p);
				remove(p->next);
				p = start = b;
				cured = true;
			}
			p = p->next;
		} while (p != start);
		return cured ? filter(p) : p;
	}
	void split(ENode *start) {
		ENode *a = start;
		do {
			for (ENode *b = a->next->next; b != a->prev; b = b->next) {
				if (a->i == b->i || !valid_diagonal(a, b)) continue;
				ENode *c = split_polygon(a, b);
				a = filter(a, a->next);
				c = filter(c, c->next);
				split_.push_back(c); split_.push_back(a);
				return;
			}
			a = a->next;
		} while (a != start);
	}
	ENode *eliminate_holes(const std::vector<double> &d, const std::vector<int> &holes, ENode *outer) {
		std::vector<ENode *> queue;
		for (size_t i = 0; i < holes.size(); i++) {
			ENode *l = list(d, holes[i] * 2, i + 1 < holes.size() ? holes[i + 1] * 2 : int(d.size()), false);
			if (l == l->next) steiners_.insert(l);
			ENode *p = l, *left = l;
			do { if (p->x < left->x || (p->x == left->x && p->y < left->y)) left = p; p = p->next; } while (p != l);
			queue.push_back(left);
		}
		std::stable_sort(queue.begin(), queue.end(), [](const ENode *a, const ENode *b) {
			if (a->x != b->x) return a->x < b->x;
			if (a->y != b->y) return a->y < b->y;
			return (a->next->y - a->y) / (a->next->x - a->x) < (b->next->y - b->y) / (b->next->x - b->x);
		});
		index_segment(outer, outer);
		index_active_ = true;
		for (ENode *h : queue) outer = eliminate_hole(h, outer);
		index_active_ = false;
		return filter(outer);
	}
	ENode *eliminate_hole(ENode *hole, ENode *outer) {
		ENode *bridge = find_bridge(hole, outer);
		if (!bridge) return outer;
		ENode *rev = split_polygon(bridge, hole), *b2 = rev->next;
		index_segment(bridge, b2->next);
		filter(rev->prev, rev);
		ENode *a = bridge->prev;
		if (area(a, bridge, hole) == 0 && (a->x - bridge->x) * (hole->x - bridge->x) + (a->y - bridge->y) * (hole->y - bridge->y) < 0) return bridge;
		return filter(bridge, bridge->next);
	}
	// Blocks of 16 edges with bounding boxes speed up the search for hole bridges.
	void index_segment(ENode *head, ENode *stop) {
		ENode *p = head;
		do {
			Block b{ { p->x, p->y, p->x, p->y }, p, nullptr };
			int k = 0;
			do {
				ENode *c = p->next;
				p->z = int32_t(blocks_.size());
				if (c->x < b.b[0]) b.b[0] = c->x;
				if (c->x > b.b[2]) b.b[2] = c->x;
				if (c->y < b.b[1]) b.b[1] = c->y;
				if (c->y > b.b[3]) b.b[3] = c->y;
				p = c;
			} while (++k < 16 && p != stop);
			b.stop = p;
			blocks_.push_back(b);
		} while (p != stop);
	}
	void grow(ENode *head, ENode *tail) {
		double *b = blocks_[size_t(head->z)].b;
		if (tail->x < b[0]) b[0] = tail->x;
		if (tail->y < b[1]) b[1] = tail->y;
		if (tail->x > b[2]) b[2] = tail->x;
		if (tail->y > b[3]) b[3] = tail->y;
	}
	static ENode *live(ENode *&n) { while (n->prev->next != n) n = n->next; return n; }
	ENode *find_bridge(ENode *hole, ENode *outer) {
		const double hx = hole->x, hy = hole->y;
		double qx = -INF;
		ENode *m = nullptr;
		if (equals(hole, outer)) return outer;
		for (Block &b : blocks_) {
			if (hy < b.b[1] || hy > b.b[3] || b.b[0] > hx || b.b[2] <= qx) continue;
			ENode *stop = live(b.stop), *p = live(b.head);
			do {
				if (equals(hole, p->next)) return p->next;
				if (hy <= p->y && hy >= p->next->y && p->next->y != p->y) {
					const double x = p->x + (hy - p->y) * (p->next->x - p->x) / (p->next->y - p->y);
					if (x <= hx && x > qx) { qx = x; m = p->x < p->next->x ? p : p->next; if (x == hx) return m; }
				}
				p = p->next;
			} while (p != stop);
		}
		if (!m) return nullptr;
		const double mx = m->x, my = m->y, y0 = jmin(hy, my), y1 = jmax(hy, my);
		double tan_min = INF;
		for (Block &b : blocks_) {
			if (b.b[2] < mx || b.b[0] > hx || b.b[3] < y0 || b.b[1] > y1) continue;
			ENode *stop = live(b.stop), *p = live(b.head);
			do {
				if (hx >= p->x && p->x >= mx && hx != p->x && in_triangle(hy < my ? hx : qx, hy, mx, my, hy < my ? qx : hx, hy, p->x, p->y)) {
					const double tan = std::fabs(hy - p->y) / (hx - p->x);
					if ((locally_inside(p, hole) || (p->y == hy && p->next->y == hy && p->next->x > hx)) &&
						(tan < tan_min || (tan == tan_min && (p->x > m->x || (p->x == m->x && area(m->prev, m, p->prev) < 0 && area(p->next, m, m->next) < 0))))) { m = p; tan_min = tan; }
				}
				p = p->next;
			} while (p != stop);
		}
		return m;
	}
	void index_curve(ENode *start) {
		sort_.clear();
		ENode *p = start;
		do { p->z = z_order(p->x, p->y); sort_.push_back(p); p = p->next; } while (p != start);
		std::stable_sort(sort_.begin(), sort_.end(), [](const ENode *a, const ENode *b) { return uint32_t(a->z) < uint32_t(b->z); });
		ENode *prev = nullptr;
		for (ENode *n : sort_) { n->prevZ = prev; if (prev) prev->nextZ = n; prev = n; }
	}
	int32_t z_order(double dx, double dy) const {
		uint32_t x = uint32_t(toint32((dx - minX_) * inv_)), y = uint32_t(toint32((dy - minY_) * inv_));
		for (uint32_t *v : { &x, &y }) { *v = (*v | (*v << 8)) & 0x00FF00FF; *v = (*v | (*v << 4)) & 0x0F0F0F0F; *v = (*v | (*v << 2)) & 0x33333333; *v = (*v | (*v << 1)) & 0x55555555; }
		return int32_t(x | (y << 1));
	}
	bool valid_diagonal(ENode *a, ENode *b) {
		const bool zero = equals(a, b) && area(a->prev, a, a->next) > 0 && area(b->prev, b, b->next) > 0;
		return a->next->i != b->i && (zero || (locally_inside(a, b) && locally_inside(b, a) && (area(a->prev, a, b->prev) != 0 || area(a, b->prev, b) != 0))) &&
			!crosses_polygon(a, b) && (zero || middle_inside(a, b));
	}
	static bool on_segment(const ENode *p, const ENode *q, const ENode *r) { return q->x <= jmax(p->x, r->x) && q->x >= jmin(p->x, r->x) && q->y <= jmax(p->y, r->y) && q->y >= jmin(p->y, r->y); }
	static bool intersects(const ENode *p1, const ENode *q1, const ENode *p2, const ENode *q2, bool boundary) {
		const double o1 = area(p1, q1, p2), o2 = area(p1, q1, q2), o3 = area(p2, q2, p1), o4 = area(p2, q2, q1);
		if (((o1 > 0 && o2 < 0) || (o1 < 0 && o2 > 0)) && ((o3 > 0 && o4 < 0) || (o3 < 0 && o4 > 0))) return true;
		if (!boundary) return false;
		return (o1 == 0 && on_segment(p1, p2, q1)) || (o2 == 0 && on_segment(p1, q2, q1)) || (o3 == 0 && on_segment(p2, p1, q2)) || (o4 == 0 && on_segment(p2, q1, q2));
	}
	static bool crosses_polygon(const ENode *a, const ENode *b) {
		const double x0 = jmin(a->x, b->x), x1 = jmax(a->x, b->x), y0 = jmin(a->y, b->y), y1 = jmax(a->y, b->y);
		const ENode *p = a;
		do {
			const ENode *n = p->next;
			const bool away = (p->x > x1 && n->x > x1) || (p->x < x0 && n->x < x0) || (p->y > y1 && n->y > y1) || (p->y < y0 && n->y < y0);
			if (!away && p->i != a->i && n->i != a->i && p->i != b->i && n->i != b->i && intersects(p, n, a, b, true)) return true;
			p = n;
		} while (p != a);
		return false;
	}
	static bool locally_inside(const ENode *a, const ENode *b) {
		return area(a->prev, a, a->next) < 0 ? area(a, b, a->next) >= 0 && area(a, a->prev, b) >= 0 : area(a, b, a->prev) < 0 || area(a, a->next, b) < 0;
	}
	static bool middle_inside(const ENode *a, const ENode *b) {
		const ENode *p = a;
		bool inside = false;
		const double px = (a->x + b->x) / 2, py = (a->y + b->y) / 2;
		do {
			const ENode *n = p->next;
			if (((p->y > py) != (n->y > py)) && (px < (n->x - p->x) * (py - p->y) / (n->y - p->y) + p->x)) inside = !inside;
			p = n;
		} while (p != a);
		return inside;
	}
	ENode *split_polygon(ENode *a, ENode *b) {
		ENode *a2 = create(a->i, a->x, a->y), *b2 = create(b->i, b->x, b->y), *an = a->next, *bp = b->prev;
		a->next = b; b->prev = a;
		a2->next = an; an->prev = a2;
		b2->next = a2; a2->prev = b2;
		bp->next = b2; b2->prev = bp;
		return b2;
	}
};
} // namespace

std::vector<int> earcut(const std::vector<double> &data, const std::vector<int> &holes) { return Earcut().run(data, holes); }

} // namespace osmcore::gen
