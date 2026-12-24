// Kerb stones and edgings along pavements and paths, and advertisements: billboards on walls and
// flat roofs, poster stands. None of it exists in the web edition (options curbstones, adverts).
// The pictures: tools/make-ads.mjs, the stones: tools/paint/paint.cpp.
#include "gen.h"

namespace osmcore::gen {
namespace {
// The line moved `d` to its left; corners do not run away.
Pts beside(const Pts &p, double d, bool closed) {
	const int n = int(p.size());
	Pts r;
	for (int i = 0; i < n; i++) {
		const Pt &q = p[i], &a = i ? p[i - 1] : closed ? p[n - 2] : q, &b = i + 1 < n ? p[i + 1] : closed ? p[1] : q;
		const V2 u = norm(q.x - a.x, q.y - a.y), w = norm(b.x - q.x, b.y - q.y);
		V2 t = norm(u.x + w.x, u.y + w.y);
		const double c = t.x * (w.x || w.y ? w.x : u.x) + t.y * (w.x || w.y ? w.y : u.y), k = d * jmin(1.4, 1 / jmax(0.3, c));
		r.push_back(pt(q.x - t.y * k, q.y + t.x * k, q.h));
	}
	return r;
}
// A strip along two lines at the heights of its own; v counts the rows of the painted stones.
void stones(MeshBuf &buf, const Pts &A, const Pts &B, double v0, double v1, int f) {
	const int base = buf.count(), n = int(A.size()), row = f & 3;
	double s = (f * 7) % 13;
	for (int i = 0; i < n; i++) {
		if (i) s += jhypot(A[i].x - A[i - 1].x, A[i].y - A[i - 1].y);
		buf.v(A[i].x, A[i].y, A[i].h, s, -(row + v0)); buf.v(B[i].x, B[i].y, B[i].h, s, -(row + v1));
	}
	for (int i = 0; i + 1 < n; i++) { const int a = base + 2 * i; buf.t_up(a, a + 1, a + 3, f); buf.t_up(a, a + 3, a + 2, f); }
}
} // namespace

// The kerb along the edge of a road: a slightly sloping face and a worn top, a little proud of the
// paving behind it. side: which way the face looks, as for a wall.
void kerb(MeshSet &ms, const Pts &edge, double hc, int side, int f, double foot, bool closed) {
	if (edge.size() < 2) return;
	MeshBuf &buf = ms.get("curb", "curbstone");
	Pts top = beside(edge, -side * 0.025, closed), back = beside(edge, -side * 0.17, closed), low = edge;
	for (Pt &q : top) q.h += hc + 0.014;
	for (Pt &q : back) q.h += hc + 0.006;
	stones(buf, low, top, 0.02, 0.42, f);
	stones(buf, top, back, 0.42, 0.98, f);
	if (foot > 0) ms.get("curb").wall(edge, heights(edge), heights(edge, -foot), side, f);
}
// Narrow stones set flush along the edge of a path; they lie on the inner side of the line.
void edging(MeshSet &ms, const Pts &edge, int side, int f, bool closed) {
	if (edge.size() < 2) return;
	Pts out = edge, in = beside(edge, side * 0.1, closed);
	for (Pt &q : out) q.h += 0.012;
	for (Pt &q : in) q.h += 0.008;
	stones(ms.get("curb", "edging"), out, in, 0.03, 0.97, f);
}

// A picture on a face: middle of its lower edge, facing n. at: which one of several on the same thing.
void poster(MeshSet &ms, const char *group, const char *mat, double x, double y, V2 n, double W, double z0, double z1, int f, int at) {
	MeshBuf &buf = ms.get(group, mat);
	const double rx = -n.y * W / 2, ry = n.x * W / 2, lo = at + 0.003, hi = at + 0.997;
	const int a = buf.v(x - rx, y - ry, z0, lo, 0.003);
	buf.v(x + rx, y + ry, z0, hi, 0.003); buf.v(x + rx, y + ry, z1, hi, 0.997); buf.v(x - rx, y - ry, z1, lo, 0.997);
	buf.t(a, a + 1, a + 2, f); buf.t(a, a + 2, a + 3, f);
}
// A fire hydrant with its bonnet, two side outlets and a flange.
void hydrant(MeshSet &ms, const char *group, double x, double y, double h, int f) {
	MeshBuf &b = ms.get(group, "hydrant");
	const auto tube = [&](double r, double z0, double z1, int n) { Pts ring; for (int k = 0; k < n; k++) { const double a = double(k) / n * PI * 2; ring.push_back(pt(x + fd::cos(a) * r, y + fd::sin(a) * r)); }
		for (int k = 0; k < n; k++) { const Pt &p = ring[k], &q = ring[(k + 1) % n]; b.face({ at_h(p, z0), at_h(q, z0), at_h(q, z1), at_h(p, z1) }, pt((p.x + q.x) / 2 - x, (p.y + q.y) / 2 - y, 0), f); }
		for (Pt &q : ring) q.h = z1;
		b.face(ring, pt(0, 0, 1), f);
	};
	tube(0.2, h - 0.05, h + 0.06, 10); tube(0.135, h + 0.06, h + 0.62, 10); tube(0.18, h + 0.56, h + 0.63, 10);
	tube(0.13, h + 0.63, h + 0.72, 10); tube(0.05, h + 0.72, h + 0.8, 6);
	b.box(corners(x, y, { 1, 0 }, 0.46, 0.13), h + 0.38, h + 0.51, f); b.box(corners(x, y, { 0, 1 }, 0.4, 0.15), h + 0.3, h + 0.45, f);
}
// A billboard in its frame.
void billboard(Gen &g, double x, double y, V2 n, double W, double z0, int f, int at) {
	const V2 u{ -n.y, n.x };
	g.ms.get("signage", "shelter_frame").box(corners(x + n.x * 0.06, y + n.y * 0.06, u, W + 0.24, 0.12), z0 - 0.12, z0 + W / 2 + 0.12, f);
	poster(g.ms, "signage", "ad_board", x + n.x * 0.125, y + n.y * 0.125, n, W, z0, z0 + W / 2, f, at);
}
} // namespace osmcore::gen
