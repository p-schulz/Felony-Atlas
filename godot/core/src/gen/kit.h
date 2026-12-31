// Building blocks for the big things: works, airports, the frames of motorway signs.
#pragma once
#include "gen.h"

namespace osmcore::gen {

struct Kit {
	MeshSet &ms;
	const char *group;                          // "building": solid, one can stand on it. "pole": neither
	int f;

	MeshBuf &m(const char *mat) const { return ms.get(group, mat); }
	void box(const char *mat, double x, double y, V2 u, double L, double W, double z0, double z1) const { m(mat).box(corners(x, y, u, L, W), z0, z1, f); }
	static Pts ring(double x, double y, double r, double z, int n) {
		Pts p;
		for (int k = 0; k < n; k++) { const double a = PI * 2 * k / n; p.push_back(pt(x + fd::cos(a) * r, y + fd::sin(a) * r, z)); }
		return p;
	}
	static int sides(double r) { return std::clamp(int(8 + r * 1.6), 8, 28); }
	// An upright tube or cone. n 0: as many sides as its size needs.
	void tube(const char *mat, double x, double y, double r0, double r1, double z0, double z1, bool lid = true, int n = 0) const {
		if (!n) n = sides(jmax(r0, r1));
		MeshBuf &b = m(mat);
		const Pts lo = ring(x, y, r0, z0, n), hi = ring(x, y, r1, z1, n);
		const double c = PI * 2 * jmax(r0, r1) / n;
		for (int k = 0; k < n; k++) {
			const int j = (k + 1) % n;
			const std::vector<Span> uv{ { c * k, z0 }, { c * (k + 1), z0 }, { c * (k + 1), z1 }, { c * k, z1 } };
			b.face({ lo[k], lo[j], hi[j], hi[k] }, pt((lo[k].x + lo[j].x) / 2 - x, (lo[k].y + lo[j].y) / 2 - y, 0), f, &uv);
		}
		if (lid && r1 > 0.02) b.face(hi, pt(0, 0, 1), f);
	}
	// A round shape from a list of radius and height.
	void lathe(const char *mat, double x, double y, const std::vector<Span> &rz, int n = 0) const { for (size_t i = 0; i + 1 < rz.size(); i++) tube(mat, x, y, rz[i].first, rz[i + 1].first, rz[i].second, rz[i + 1].second, i + 2 == rz.size(), n); }
	// A beam from a to b, w wide.
	void rod(const char *mat, const Pt &a, const Pt &b, double w, int n = 4) const {
		const double dx = b.x - a.x, dy = b.y - a.y, dz = b.h - a.h, L = std::sqrt(dx * dx + dy * dy + dz * dz);
		if (L < 1e-3) return;
		const Pt d = pt(dx / L, dy / L, dz / L);
		const double h = jhypot(d.x, d.y);
		const Pt s = h > 0.02 ? pt(-d.y / h, d.x / h, 0) : pt(1, 0, 0), t = pt(d.y * s.h - d.h * s.y, d.h * s.x - d.x * s.h, d.x * s.y - d.y * s.x);
		MeshBuf &q = m(mat);
		const double r = w / 2 * (n == 4 ? 1.414 : 1);
		auto on = [&](const Pt &c, double A) { const double p = fd::cos(A) * r, o = fd::sin(A) * r; return pt(c.x + s.x * p + t.x * o, c.y + s.y * p + t.y * o, c.h + s.h * p + t.h * o); };
		for (int k = 0; k < n; k++) {
			const double A = PI * 2 * (k + 0.5) / n, B = PI * 2 * (k + 1.5) / n;
			const Pt mid = on(pt(0, 0, 0), (A + B) / 2);
			q.face({ on(a, A), on(a, B), on(b, B), on(b, A) }, mid, f);
		}
	}
	// A lattice between two heights: posts, rings and one diagonal per field. w0, w1: its width below and above.
	void lattice(const char *mat, const char *mat2, double x, double y, V2 u, double w0, double w1, double z0, double z1, double step, double bar) const {
		const int n = std::max(1, int(mround((z1 - z0) / step)));
		auto corner = [&](int k, double t) { const double w = (w0 + (w1 - w0) * t) / 2, a = k == 0 || k == 3 ? 1 : -1, b = k < 2 ? 1 : -1; return pt(x + (u.x * a - u.y * b) * w, y + (u.y * a + u.x * b) * w, z0 + (z1 - z0) * t); };
		for (int i = 0; i < n; i++) {
			const double t0 = double(i) / n, t1 = double(i + 1) / n;
			const char *c = i % 2 && mat2 ? mat2 : mat;
			for (int k = 0; k < 4; k++) {
				rod(c, corner(k, t0), corner(k, t1), bar);
				rod(c, corner(k, t1), corner((k + 1) % 4, t1), bar * 0.7, 3);
				rod(c, corner(i % 2 ? k : (k + 1) % 4, t0), corner(i % 2 ? (k + 1) % 4 : k, t1), bar * 0.6, 3);
			}
		}
	}
	// A sheet on a wall from a to b (the outside to the right), d in front of it. unit: one picture of its own.
	void sheet(const char *mat, const Pt &a, const Pt &b, double d, double z0, double z1, bool unit = false) const {
		const double L = jhypot(b.x - a.x, b.y - a.y);
		if (L < 0.05 || z1 - z0 < 0.02) return;
		const V2 n{ (b.y - a.y) / L, -(b.x - a.x) / L };
		const double U = unit ? 1 : L, V = unit ? 1 : z1 - z0;
		const std::vector<Span> uv{ { 0, 0 }, { U, 0 }, { U, V }, { 0, V } };
		m(mat).face({ pt(a.x + n.x * d, a.y + n.y * d, z0), pt(b.x + n.x * d, b.y + n.y * d, z0), pt(b.x + n.x * d, b.y + n.y * d, z1), pt(a.x + n.x * d, a.y + n.y * d, z1) }, pt(n.x, n.y, 0), f, &uv);
	}
};

// A wall of a building as a place to put things: from the left end (looking out) along t, n outwards.
struct Front { Pt a, b; V2 t, n; double L = 0; Pt at(double s, double out = 0) const { return pt(a.x + t.x * s + n.x * out, a.y + t.y * s + n.y * out); } };

void column(const Kit &k, const char *mat, double x, double y, V2 u, double r, double z0, double z1, bool plain);       // walls.cpp: round, with foot and capital
} // namespace osmcore::gen
