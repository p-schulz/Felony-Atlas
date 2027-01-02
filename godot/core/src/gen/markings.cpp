// Road markings and decals (markings.js, decals.js).
#include <cstring>
#include "gen.h"

namespace osmcore::gen {

void ribbon(MeshBuf &buf, const Pts &P, double width, double dh, int f) {
	if (P.size() < 2) return;
	const Frames fr = frames(P);
	Pts L = offset_pts(P, fr, width / 2), R = offset_pts(P, fr, -width / 2);
	for (Pt &q : L) q.h += dh;
	for (Pt &q : R) q.h += dh;
	const Cum cum = cumulative(P);
	buf.strip(L, R, f, [&](int i) { return Span(width / 2, cum[i]); }, [&](int i) { return Span(-width / 2, cum[i]); });
}
// Dashed line along P, solid inside zones given as fractions of its length.
void line(MeshBuf &buf, const Pts &P, double width, double dash, double gap, double dh, int f, double margin, const std::vector<Span> &solid) {
	const Cum cum = cumulative(P);
	const double L = cum.back();
	if (L < 2 * margin + 0.3) return;
	std::vector<Span> iv;
	if (gap <= 0) iv.push_back({ margin, L - margin });
	else {
		std::vector<Span> zones;
		for (auto [a, b] : solid) { const Span z(jmax(margin, a * L), jmin(L - margin, b * L)); if (z.second - z.first > 0.5) zones.push_back(z); }
		for (const Span &d : dashes(L, dash, gap, margin)) {
			bool hit = false;
			for (const Span &z : zones) hit |= d.second > z.first && d.first < z.second;
			if (!hit) iv.push_back(d);
		}
		iv.insert(iv.end(), zones.begin(), zones.end());
	}
	for (const Span &s : iv) ribbon(buf, slice(P, cum, s.first, s.second), width, dh, f);
}
// Straight segment from lateral u0 to u1 across the road at arclength s.
static Pts across(const Pts &P, const Cum &cum, double s, double u0, double u1) {
	const PtS p = point_at(P, cum, s);
	const Pt &a = P[p.seg], &b = P[p.seg + 1];
	const V2 t = norm(b.x - a.x, b.y - a.y);
	return { pt(p.x - t.y * u0, p.y + t.x * u0, p.h), pt(p.x - t.y * u1, p.y + t.x * u1, p.h) };
}
// Lateral interval of the lanes travelling toward the edge end, or toward its start.
bool lane_interval(const Profile &p, bool toward_end, bool left_hand, Span &iv) {
	const double tw = p.travel, lw = tw / p.lanes;
	const int k = toward_end ? p.lanes_fwd : p.lanes_bwd;
	if (!k) return false;
	iv = toward_end != left_hand ? Span(-tw / 2, -tw / 2 + k * lw) : Span(tw / 2 - k * lw, tw / 2);
	return true;
}
static std::vector<Span> bus_intervals(const Profile &p, bool left_hand) {
	std::vector<Span> out;
	const double lw = p.travel / p.lanes;
	for (bool to_end : { true, false }) {
		const BusDir &d = to_end ? p.bus_fwd : p.bus_bwd;
		const int n = to_end ? p.lanes_fwd : p.lanes_bwd;
		Span iv;
		if (!n || !lane_interval(p, to_end, left_hand, iv)) continue;
		OrderedSet<int> idx;
		for (int i : d.idx) idx.add(i);
		for (int k = 0; k < d.outer; k++) idx.add(left_hand ? k : n - 1 - k);
		for (int i : idx.list) out.push_back(to_end ? Span(iv.second - (i + 1) * lw, iv.second - i * lw) : Span(iv.first + i * lw, iv.first + (i + 1) * lw));
	}
	return out;
}
void lane_markings(Gen &g, const Pts &P, const Frames &fr, const Profile &p, int f, const Zones &z) {
	const RoadClass &c = *road_class(p.cls);
	const Style &st = g.style;
	const double tw = p.travel, margin = 1.0, lw = tw / p.lanes, dash = st.us ? 3 : st.dash > 0 && p.urban != "rural" ? st.dash : c.dash, gap = st.us ? 9 : st.dash > 0 && p.urban != "rural" ? st.gap : c.gap;
	const int n = p.lanes;
	MeshBuf &white = g.ms.get("marking", "marking_white");
	MeshBuf &center = st.us ? g.ms.get("marking", "marking_yellow") : white;
	Span fwd, bwd;
	const bool has_f = lane_interval(p, true, st.left_hand, fwd), has_b = lane_interval(p, false, st.left_hand, bwd);
	const std::vector<Span> bus = bus_intervals(p, st.left_hand);
	auto bus_edge = [&](double lat) { for (const Span &b : bus) if (std::fabs(lat - b.first) < 0.05 || std::fabs(lat - b.second) < 0.05) return true; return false; };
	for (const Span &b : bus) ribbon(g.ms.get("bus_lane", st.red_bus ? "bus_lane" : p.material), offset_pts(P, fr, (b.first + b.second) / 2), b.second - b.first, MARK_DH * 0.5, f);
	if (n >= 2 && lw >= 2.2) for (int k = 1; k < n; k++) {
		const double lat = -tw / 2 + k * lw;
		if (bus_edge(lat)) { line(white, offset_pts(P, fr, lat), 0.25, 0, 0, MARK_DH, f, margin); continue; }
		const bool inF = has_f && lat > fwd.first + 0.1 && lat < fwd.second - 0.1, inB = has_b && lat > bwd.first + 0.1 && lat < bwd.second - 0.1;
		if (!inF && !inB) {
			if (p.oneway || !has_f || !has_b) continue;
			if (st.us) for (double d : { 0.1, -0.1 }) line(center, offset_pts(P, fr, lat + d), 0.12, 0, 0, MARK_DH, f, margin);
			else if (n >= 4) line(center, offset_pts(P, fr, lat), 0.15, 0, 0, MARK_DH, f, margin);
			else { std::vector<Span> both = z.fwd; both.insert(both.end(), z.bwd.begin(), z.bwd.end()); line(center, offset_pts(P, fr, lat), 0.12, dash, gap, MARK_DH, f, margin, both); }
		} else line(white, offset_pts(P, fr, lat), 0.12, dash, gap, MARK_DH, f, margin, inF ? z.fwd : z.bwd);
	}
	for (int s : { 1, -1 }) {
		const Park &pk = s > 0 ? p.parkL : p.parkR;
		const Cyc &cyc = s > 0 ? p.cycL : p.cycR;
		if (cyc.on && cyc.lane) {
			const Pts l = offset_pts(P, fr, s * (tw / 2 + 0.125));
			if (cyc.advisory) line(white, l, 0.15, 1, 1, MARK_DH, f, margin * 0.5);
			else line(white, l, 0.25, 0, 0, MARK_DH, f, margin * 0.5);
			if (pk.on && pk.marked) line(white, offset_pts(P, fr, s * (tw / 2 + cyc.width)), 0.12, 0, 0, MARK_DH, f, margin * 0.5);
			continue;
		}
		if (const double sh = s > 0 ? p.shoulderL : p.shoulderR; sh > 0) { line(white, offset_pts(P, fr, s * (tw / 2 + 0.1)), sh > 1 ? 0.3 : 0.2, 0, 0, MARK_DH, f, margin * 0.5); continue; }
		if (!pk.on && st.kerb > 0 && p.urban != "rural" && Str(p.cls).in({ "primary", "secondary", "tertiary", "unclassified", "primary_link", "secondary_link" }) && !bus_edge(s * tw / 2)) {
			for (int k = 0; k < st.kerb; k++) line(g.ms.get("marking", "marking_yellow"), offset_pts(P, fr, s * (tw / 2 - 0.22 - 0.2 * k)), 0.1, 0, 0, MARK_DH, f, margin * 0.5);
			continue;
		}
		if (!pk.on) {
			if (c.edge_lines && tw >= 5.5 && !bus_edge(s * tw / 2)) line(st.us && p.oneway && (s > 0) == has_f ? center : white, offset_pts(P, fr, s * (tw / 2 - 0.3)), 0.15, 0, 0, MARK_DH, f, margin * 0.5);
			continue;
		}
		if (pk.marked) line(g.ms.get("marking", st.park), offset_pts(P, fr, s * tw / 2), 0.12, 0, 0, MARK_DH, f, margin * 0.5);
	}
}
void parking_marks(Gen &g, const Pts &P, const Cum &cum, const Profile &p, int f, const std::vector<double> &bL, const std::vector<double> &bR) {
	MeshBuf &buf = g.ms.get("marking", g.style.park);
	const double L = cum.back();
	for (int s : { 1, -1 }) {
		const Park &pk = s > 0 ? p.parkL : p.parkR;
		const Cyc &cyc = s > 0 ? p.cycL : p.cycR;
		const std::vector<double> &b = s > 0 ? bL : bR;
		const bool parallel = pk.orientation == "parallel";
		if (!pk.on || !(pk.marked || !parallel)) continue;
		const double inner = p.travel / 2 + (cyc.on && cyc.lane ? cyc.width : 0), outer = inner + pk.width, step = parallel ? 5.75 : 2.5, skew = pk.orientation == "diagonal" ? pk.width * 0.577 : 0;
		for (double sl = 2; sl + skew < L - 2; sl += step) {
			const int i = std::min(int(std::lower_bound(cum.begin(), cum.end(), sl) - cum.begin()), int(P.size()) - 1);
			if (b[i] < outer - 1e-3) continue;
			if (parallel) ribbon(buf, across(P, cum, sl, s * inner, s * (inner + 0.6)), 0.12, MARK_DH, f);
			else ribbon(buf, { across(P, cum, sl, s * inner, s * inner)[0], across(P, cum, sl + skew, s * outer, s * outer)[0] }, 0.12, MARK_DH, f);
		}
	}
}
void control_line(Gen &g, const Pts &P, const Cum &cum, double s, double lo, double hi, bool stop, int f, int dir) {
	MeshBuf &buf = g.ms.get("marking", "marking_white");
	const Pts seg = across(P, cum, s, lo + 0.15, hi - 0.15);
	if (stop) ribbon(buf, seg, 0.5, MARK_DH, f);
	else if (g.style.yield == Style::Double) for (double d : { 0.0, -0.45 }) { if (s + d * dir > 0.2) line(buf, across(P, cum, s + d * dir, lo + 0.15, hi - 0.15), 0.2, 0.6, 0.3, MARK_DH, f, 0); }
	else if (g.style.yield == Style::Teeth) {       // they bite whoever comes
		const double w = hi - lo - 0.3;
		const int n = std::max(1, int(w / 0.75));
		for (int i = 0; i < n; i++) {
			const double m = lo + 0.15 + w * (i + 0.5) / n;
			const Pts foot = across(P, cum, s + dir * 0.35, m - 0.25, m + 0.25), tip = across(P, cum, s - dir * 0.35, m, m + 0.1);
			buf.polygon({ up(foot[0], MARK_DH), up(foot[1], MARK_DH), up(tip[0], MARK_DH) }, f);
		}
	}
	else line(buf, seg, 0.4, 0.5, 0.25, MARK_DH, f, 0);
}
std::vector<std::string> turn_kinds(std::string_view v) {
	OrderedSet<std::string> out;
	for (Str k : split(v, ';')) {
		if (k.in({ "left", "sharp_left", "slight_left" })) out.add("left");
		else if (k.in({ "right", "sharp_right", "slight_right" })) out.add("right");
		else if (k == "through") out.add("through");
	}
	return out.list;
}
void turn_arrow(Gen &g, const Pts &P, const Cum &cum, double s0, int sign, double u, const std::vector<std::string> &kinds, int f) {
	if (kinds.empty()) return;
	MeshBuf &buf = g.ms.get("marking", "marking_white");
	const PtS p0 = point_at(P, cum, s0);
	const Pt &a = P[p0.seg], &b = P[p0.seg + 1];
	const V2 t0 = norm(b.x - a.x, b.y - a.y), t{ t0.x * sign, t0.y * sign }, r{ t.y, -t.x };
	const double bx = p0.x - t0.y * u, by = p0.y + t0.x * u;
	auto W = [&](double du, double dv) { return pt(bx + r.x * du + t.x * dv, by + r.y * du + t.y * dv, p0.h + MARK_DH); };
	auto stroke = [&](Pt q0, Pt q1) { q0.h -= MARK_DH; q1.h -= MARK_DH; ribbon(buf, { q0, q1 }, 0.18, MARK_DH, f); };
	stroke(W(0, 0), W(0, 2.25));
	for (const std::string &k : kinds) {
		const double x0 = 0, y0 = 2.2, x1 = k == "left" ? -0.75 : k == "right" ? 0.75 : 0, y1 = k == "through" ? 3.6 : 3.25;
		stroke(W(x0, y0), W(x1, y1));
		const V2 d = norm(x1 - x0, y1 - y0);
		const Pt tip = W(x1 + d.x * 1.2, y1 + d.y * 1.2), bl = W(x1 - d.y * 0.38, y1 + d.x * 0.38), br = W(x1 + d.y * 0.38, y1 - d.x * 0.38);
		buf.polygon({ bl, br, tip }, f);
	}
}
void crossing_marks(Gen &g, const Pts &P, const std::string &style, double width, int f) {
	MeshBuf &buf = g.ms.get("crossing", "marking_white");
	if (style == "zebra") line(buf, P, width, 0.5, 0.5, MARK_DH + 0.002, f, 0.1);
	else if (style == "lines") {
		const Frames fr = frames(P);
		for (int s : { 1, -1 }) {
			const Pts l = offset_pts(P, fr, s * (width / 2 - 0.1));
			if (g.style.us) line(buf, l, 0.3, 0, 0, MARK_DH + 0.002, f, 0.1);
			else line(buf, l, 0.2, 0.5, 0.3, MARK_DH + 0.002, f, 0.1);
		}
	}
}

// ---------- decals ----------
OnLine point_off(const Pts &P, const Cum &cum, double s, double u) {
	const PtS q = point_at(P, cum, s);
	const Pt &a = P[q.seg], &b = P[std::min(q.seg + 1, int(P.size()) - 1)];
	const V2 t = norm(b.x - a.x, b.y - a.y);
	return { q.x - t.y * u, q.y + t.x * u, q.h, t };
}
void curb_shadow(MeshBuf &buf, const Pts &curb, const Pts &inner, int f, double lift) {
	Pts a, b;
	for (const Pt &q : curb) a.push_back(up(q, lift));
	for (const Pt &q : inner) b.push_back(up(q, lift));
	buf.strip(a, b, f, [](int) { return Span(0.02, 0.5); }, [](int) { return Span(0.98, 0.5); });
}
void curb_shadow_along(MeshBuf &buf, const Pts &P, const Frames &fr, int i0, int i1, double off, double inward, int f) {
	const Pts Pi(P.begin() + i0, P.begin() + i1 + 1);
	const Frames Fi(fr.begin() + i0, fr.begin() + i1 + 1);
	curb_shadow(buf, offset_pts(Pi, Fi, off), offset_pts(Pi, Fi, off - inward), f);
}
void disc(MeshBuf &buf, double x, double y, double h, double r, int f, double rot, int sides) {
	const int c = buf.v(x, y, h, 0.5, 0.5);
	for (int k = 0; k < sides; k++) {
		const double a = (double(k) / sides) * PI * 2;
		buf.v(x + fd::cos(a) * r, y + fd::sin(a) * r, h, 0.5 + fd::cos(a + rot) * 0.5, 0.5 + fd::sin(a + rot) * 0.5);
	}
	for (int k = 0; k < sides; k++) buf.t_up(c, c + 1 + k, c + 1 + (k + 1) % sides, f);
}
static void quad(MeshBuf &buf, const Pt (&q)[4], int f) {
	const int b = buf.count();
	for (const Pt &p : q) buf.v(p.x, p.y, p.h, p.x, p.y);
	buf.t_up(b, b + 1, b + 2, f); buf.t_up(b, b + 2, b + 3, f);
}
void rect(MeshBuf &buf, double x, double y, V2 a, double L, double W, double h, int f) {
	const V2 n{ -a.y, a.x };
	const int b = buf.count();
	auto p = [&](double s, double u, double U, double V) { buf.v(x + a.x * s + n.x * u, y + a.y * s + n.y * u, h, U, V); };
	p(-L / 2, -W / 2, 0, 0); p(-L / 2, W / 2, 1, 0); p(L / 2, W / 2, 1, 1); p(L / 2, -W / 2, 0, 1);
	buf.t_up(b, b + 1, b + 2, f); buf.t_up(b, b + 2, b + 3, f);
}
// 5 x 7 pixel letters, one byte per row (bit 4 = left column).
const uint8_t *glyph(char c) {
	static const uint8_t S[] = { 15, 16, 16, 14, 1, 1, 30 }, T[] = { 31, 4, 4, 4, 4, 4, 4 }, O[] = { 14, 17, 17, 17, 17, 17, 14 }, P[] = { 30, 17, 17, 30, 16, 16, 16 }, L[] = { 16, 16, 16, 16, 16, 16, 31 },
		W[] = { 17, 17, 17, 21, 21, 21, 10 }, B[] = { 30, 17, 17, 30, 17, 17, 30 }, U[] = { 17, 17, 17, 17, 17, 17, 14 };
	static const uint8_t REST[][7] = { { 14, 17, 19, 21, 25, 17, 14 }, { 4, 12, 4, 4, 4, 4, 14 }, { 14, 17, 1, 2, 4, 8, 31 }, { 30, 1, 1, 14, 1, 1, 30 }, { 2, 6, 10, 18, 31, 2, 2 }, { 31, 16, 30, 1, 1, 17, 14 }, { 6, 8, 16, 30, 17, 17, 14 },
		{ 31, 1, 2, 4, 8, 8, 8 }, { 14, 17, 17, 14, 17, 17, 14 }, { 14, 17, 17, 15, 1, 2, 12 }, { 14, 17, 17, 31, 17, 17, 17 }, { 14, 17, 16, 16, 16, 17, 14 }, { 30, 17, 17, 17, 17, 17, 30 }, { 31, 16, 16, 30, 16, 16, 31 }, { 31, 16, 16, 30, 16, 16, 16 },
		{ 30, 17, 17, 30, 20, 18, 17 }, { 14, 17, 16, 23, 17, 17, 15 }, { 17, 17, 17, 31, 17, 17, 17 } };
	static const char KNOWN[] = "ACDEFRGH";
	if (c >= '0' && c <= '9') return REST[c - '0'];
	if (const char *p = std::strchr(KNOWN, c); p && c) return REST[10 + (p - KNOWN)];
	static const uint8_t HAT[] = { 4, 10, 31, 16, 30, 16, 31 };            // e: an E with a circumflex
	switch (c) { case 'e': return HAT; case 'S': return S; case 'T': return T; case 'O': return O; case 'P': return P; case 'L': return L; case 'W': return W; case 'B': return B; case 'U': return U; }
	return nullptr;
}
void stencil(MeshBuf &buf, const Pts &P, const Cum &cum, double s0, double u, int dir, const char *word, double lane_w, int f, double length) {
	const int n = int(std::char_traits<char>::length(word));
	const double width = jmin(lane_w * 0.78, 0.55 * n + 0.3), cw = width / (6 * n - 1), ch = length / 7;
	auto at = [&](double s, double lat) { const OnLine q = point_off(P, cum, s, lat); return pt(q.x, q.y, q.h + 0.013); };
	for (int li = 0; li < n; li++) {
		const uint8_t *g = glyph(word[li]);
		if (!g) continue;
		for (int row = 0; row < 7; row++) for (int c = 0; c < 5; c++) {
			auto set = [&](int k) { return (g[row] >> (4 - k)) & 1; };
			if (!set(c)) continue;
			int e = c;
			while (e + 1 < 5 && set(e + 1)) e++;
			const double a0 = s0 + dir * (6 - row) * ch, a1 = a0 + dir * ch, l0 = u + dir * (width / 2 - (li * 6 + c) * cw), l1 = u + dir * (width / 2 - (li * 6 + e + 1) * cw);
			const double A0 = jmin(a0, a1), A1 = jmax(a0, a1), B0 = jmin(l0, l1), B1 = jmax(l0, l1);
			quad(buf, { at(A0, B0), at(A0, B1), at(A1, B1), at(A1, B0) }, f);
			c = e;
		}
	}
}
void chevrons(MeshBuf &buf, const Pt &nose, V2 axis, double w, double len, const HeightFn &h, int f) {
	const V2 perp{ -axis.y, axis.x };
	const Pt tri[3] = { pt(nose.x + perp.x * w, nose.y + perp.y * w), pt(nose.x - perp.x * w, nose.y - perp.y * w), pt(nose.x + axis.x * len, nose.y + axis.y * len) };
	auto band = [&](const Pt &p0, const Pt &p1, double wd) {
		const V2 d = norm(p1.x - p0.x, p1.y - p0.y), m{ -d.y * wd / 2, d.x * wd / 2 };
		auto q = [&](double x, double y) { return pt(x, y, h(x, y) + 0.012); };
		quad(buf, { q(p0.x + m.x, p0.y + m.y), q(p1.x + m.x, p1.y + m.y), q(p1.x - m.x, p1.y - m.y), q(p0.x - m.x, p0.y - m.y) }, f);
	};
	band(tri[0], tri[2], 0.15); band(tri[1], tri[2], 0.15);
	const V2 dir = norm(axis.x + perp.x, axis.y + perp.y), nrm{ -dir.y, dir.x };
	auto proj = [&](const Pt &p) { return (p.x - nose.x) * nrm.x + (p.y - nose.y) * nrm.y; };
	const double p0 = proj(tri[0]), p1 = proj(tri[1]), p2 = proj(tri[2]), lo = std::min({ p0, p1, p2 }), hi = std::max({ p0, p1, p2 });
	for (double o = lo + 0.6; o < hi - 0.2; o += 1.2) {
		Pts hits;
		for (int k = 0; k < 3; k++) {
			const Pt &p = tri[k], &q = tri[(k + 1) % 3];
			const double a = proj(p), b = proj(q);
			if ((a - o) * (b - o) <= 0 && a != b) { const double t = (o - a) / (b - a); hits.push_back(pt(p.x + (q.x - p.x) * t, p.y + (q.y - p.y) * t)); }
		}
		if (hits.size() >= 2) band(hits[0], hits[1], 0.3);
	}
}
void expansion_joint(MeshBuf &buf, const Pts &P, const Cum &cum, double s, double left, double right, int f) {
	const OnLine q = point_off(P, cum, s, (left - right) / 2);
	rect(buf, q.x, q.y, q.t, 0.45, left + right, q.h + DECAL_DH, f);
}

} // namespace osmcore::gen
