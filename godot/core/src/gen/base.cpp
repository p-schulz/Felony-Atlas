#include "base.h"

#include <cstring>


#include <charconv>
#include <cstdio>
#include <cstdlib>

namespace osmcore::gen {

thread_local const volatile bool *g_cancel = nullptr;
const Tags NO_TAGS;

// ---------- numbers ----------
std::string num_str(double v) {
	if (std::isnan(v)) return "NaN";
	if (std::isinf(v)) return v > 0 ? "Infinity" : "-Infinity";
	if (v == 0) return "0";
	if (std::fabs(v) < 1e15 && v == std::trunc(v)) {
		char b[24];
		auto r = std::to_chars(b, b + sizeof b, int64_t(v));
		return std::string(b, size_t(r.ptr - b));
	}
	// Shortest digits that read back as v, laid out by JavaScript's rules.
	char b[40], out[64];
#ifdef __APPLE__                                // to_chars(double) needs macOS 13.3
	struct { char *ptr; } r{ b };
	for (int d = 14; d <= 16; d++) { r.ptr = b + std::snprintf(b, sizeof b, "%.*e", d, std::fabs(v)); if (std::strtod(b, nullptr) == std::fabs(v)) break; }
	char *x = std::strchr(b, 'e'), *z = x;
	while (z > b && z[-1] == '0') z--;
	std::memmove(z, x, size_t(r.ptr - x));
	r.ptr -= x - z;
#else
	auto r = std::to_chars(b, b + sizeof b, std::fabs(v), std::chars_format::scientific);
#endif
	std::string digits;
	const char *p = b;
	for (; p < r.ptr && *p != 'e'; p++) if (*p != '.') digits += *p;
	const int e = std::atoi(std::string(p + 1, size_t(r.ptr - p - 1)).c_str()), k = int(digits.size()), n = e + 1;
	std::string s = v < 0 ? "-" : "";
	if (k <= n && n <= 21) return s + digits + std::string(size_t(n - k), '0');
	if (0 < n && n <= 21) return s + digits.substr(0, size_t(n)) + "." + digits.substr(size_t(n));
	if (-6 < n && n <= 0) return s + "0." + std::string(size_t(-n), '0') + digits;
	std::snprintf(out, sizeof out, "e%c%d", n - 1 < 0 ? '-' : '+', std::abs(n - 1));
	return s + digits.substr(0, 1) + (k > 1 ? "." + digits.substr(1) : "") + out;
}
// Number.toFixed rounds the exact binary value, halves up; printf rounds exact halves to
// even, so only a value that lies exactly between two results needs care.
std::string to_fixed(double v, int d) {
	char b[64];
	const double k = std::pow(10.0, d), t = std::fabs(v) * k;
	if (t < 1e15 && t - std::floor(t) == 0.5 && std::fma(std::fabs(v), k, -t) == 0) v = (v < 0 ? -1 : 1) * (std::floor(t) + 1) / k;
	std::snprintf(b, sizeof b, "%.*f", d, v);
	if (b[0] == '-' && v == 0) return b + 1;
	return b;
}
static size_t number_length(std::string_view s) {
	size_t i = 0, n = s.size();
	if (i < n && (s[i] == '+' || s[i] == '-')) i++;
	size_t d = 0;
	while (i < n && s[i] >= '0' && s[i] <= '9') { i++; d++; }
	if (i < n && s[i] == '.') { size_t j = i + 1, e = 0; while (j < n && s[j] >= '0' && s[j] <= '9') { j++; e++; } if (d || e) { i = j; d += e; } }
	if (!d) return 0;
	if (i < n && (s[i] == 'e' || s[i] == 'E')) {
		size_t j = i + 1;
		if (j < n && (s[j] == '+' || s[j] == '-')) j++;
		if (j < n && s[j] >= '0' && s[j] <= '9') { while (j < n && s[j] >= '0' && s[j] <= '9') j++; i = j; }
	}
	return i;
}
static double to_double(std::string_view s) {
	return std::strtod(std::string(s).c_str(), nullptr);        // (libc++ lacks from_chars for double)
}
double js_number(std::string_view s) {
	s = trim(s);
	if (s.empty()) return 0;
	return number_length(s) == s.size() ? to_double(s) : NAN;
}
double parse_float(std::string_view s) {
	s = trim(s);
	const size_t n = number_length(s);
	return n ? to_double(s.substr(0, n)) : NAN;
}
double parse_int(std::string_view s) {
	s = trim(s);
	size_t i = 0;
	const bool neg = !s.empty() && s[0] == '-';
	if (!s.empty() && (s[0] == '+' || s[0] == '-')) i++;
	const size_t i0 = i;
	double v = 0;
	for (; i < s.size() && s[i] >= '0' && s[i] <= '9'; i++) v = v * 10 + (s[i] - '0');
	return i == i0 ? NAN : neg ? -v : v;
}

// ---------- text ----------
std::vector<std::string_view> split(std::string_view s, char sep) {
	std::vector<std::string_view> out;
	size_t a = 0;
	for (size_t i = 0; i <= s.size(); i++) if (i == s.size() || s[i] == sep) { out.push_back(s.substr(a, i - a)); a = i + 1; }
	return out;
}
std::string_view trim(std::string_view s) {
	auto ws = [](char c) { return c == ' ' || (c >= '\t' && c <= '\r'); };
	while (!s.empty() && ws(s.front())) s.remove_prefix(1);
	while (!s.empty() && ws(s.back())) s.remove_suffix(1);
	return s;
}
std::string lower(std::string_view s) {
	std::string o(s);
	for (char &c : o) if (c >= 'A' && c <= 'Z') c = char(c + 32);
	return o;
}
bool icontains(std::string_view s, std::string_view part) { return lower(s).find(part) != std::string::npos; }
std::string upper(std::string_view s) {
	std::string o;
	auto put = [&](uint32_t c) {
		if (c < 0x80) o += char(c);
		else if (c < 0x800) { o += char(0xc0 | (c >> 6)); o += char(0x80 | (c & 63)); }
		else if (c < 0x10000) { o += char(0xe0 | (c >> 12)); o += char(0x80 | ((c >> 6) & 63)); o += char(0x80 | (c & 63)); }
		else { o += char(0xf0 | (c >> 18)); o += char(0x80 | ((c >> 12) & 63)); o += char(0x80 | ((c >> 6) & 63)); o += char(0x80 | (c & 63)); }
	};
	for (size_t i = 0; i < s.size();) {
		const uint8_t b = uint8_t(s[i]);
		const int n = b < 0x80 ? 1 : b < 0xe0 ? 2 : b < 0xf0 ? 3 : 4;
		uint32_t c = n == 1 ? b : b & (0xff >> (n + 1));
		for (int k = 1; k < n && i + size_t(k) < s.size(); k++) c = (c << 6) | (uint8_t(s[i + size_t(k)]) & 63);
		i += size_t(n);
		if (c >= 'a' && c <= 'z') c -= 32;
		else if (c == 0xdf) { put('S'); c = 'S'; }                                          // sharp s
		else if (c == 0xb5) c = 0x39c;
		else if ((c >= 0xe0 && c <= 0xfe && c != 0xf7)) c -= 32;
		else if (c == 0xff) c = 0x178;
		else if (c == 0x131) c = 'I';
		else if ((c >= 0x100 && c <= 0x137) || (c >= 0x14a && c <= 0x177)) { if (c & 1) c--; }
		else if ((c >= 0x139 && c <= 0x148) || (c >= 0x179 && c <= 0x17e)) { if (!(c & 1)) c--; }
		else if (c == 0x219 || c == 0x21b) c--;
		else if (c == 0x3ac) c = 0x386;
		else if (c >= 0x3ad && c <= 0x3af) c -= 37;
		else if (c == 0x3c2) c = 0x3a3;
		else if (c >= 0x3b1 && c <= 0x3cb) c -= 32;
		else if (c == 0x3cc) c = 0x38c;
		else if (c == 0x3cd || c == 0x3ce) c -= 63;
		else if (c >= 0x430 && c <= 0x44f) c -= 32;
		else if (c >= 0x450 && c <= 0x45f) c -= 80;
		else if (c >= 0x460 && c <= 0x4ff && !(c >= 0x482 && c <= 0x48a) && !(c >= 0x4c0 && c <= 0x4cf)) { if (c & 1) c--; }
		else if (c >= 0x1e00 && c <= 0x1eff && !(c >= 0x1e96 && c <= 0x1e9f)) { if (c & 1) c--; }
		else if (c >= 0x561 && c <= 0x586) c -= 48;
		put(c);
	}
	return o;
}

// ---------- polylines ----------
Pts dedupe(const Pts &p, double eps) {
	Pts out;
	for (const Pt &q : p) if (out.empty() || dist(out.back(), q) > eps) out.push_back(q);
	return out;
}
Cum cumulative(const Pts &p) {
	Cum s(p.size());
	for (size_t i = 1; i < p.size(); i++) s[i] = s[i - 1] + dist(p[i - 1], p[i]);
	return s;
}
Pt interp(const Pt &a, const Pt &b, double t) {
	Pt p;
	p.x = lerp(a.x, b.x, t); p.y = lerp(a.y, b.y, t); p.h = lerp(a.h, b.h, t); p.lift = lerp(a.lift, b.lift, t); p.bridge = lerp(a.bridge, b.bridge, t); p.sink = lerp(a.sink, b.sink, t);
	return p;
}
PtS point_at(const Pts &p, const Cum &cum, double s) {
	const int n = int(p.size());
	PtS r;
	if (s <= 0) { static_cast<Pt &>(r) = p[0]; r.seg = 0; return r; }
	if (s >= cum[n - 1]) { static_cast<Pt &>(r) = p[n - 1]; r.seg = n - 2; return r; }
	int lo = 0, hi = n - 1;
	while (hi - lo > 1) { const int mid = (lo + hi) >> 1; if (cum[mid] <= s) lo = mid; else hi = mid; }
	static_cast<Pt &>(r) = interp(p[lo], p[hi], (s - cum[lo]) / jmax(cum[hi] - cum[lo], 1e-12));
	r.seg = lo;
	return r;
}
static Pt plain(const Pt &q) { Pt p; p.x = q.x; p.y = q.y; p.h = q.h; p.lift = q.lift; p.bridge = q.bridge; p.sink = q.sink; return p; }
Pts slice(const Pts &p, const Cum &cum, double s0, double s1) {
	const PtS a = point_at(p, cum, s0), b = point_at(p, cum, s1);
	Pts out{ plain(a) };
	for (int i = a.seg + 1; i <= b.seg; i++) if (cum[i] > s0 + 1e-6 && cum[i] < s1 - 1e-6) out.push_back(p[i]);
	out.push_back(plain(b));
	return dedupe(out, 1e-4);
}
Frames frames(const Pts &p, double max_miter) {
	const int n = int(p.size());
	Frames out(p.size());
	std::vector<V2> seg;
	seg.reserve(p.size());
	for (int i = 0; i < n - 1; i++) seg.push_back(norm(p[i + 1].x - p[i].x, p[i + 1].y - p[i].y));
	for (int i = 0; i < n; i++) {
		if (i == 0 || i == n - 1) { const V2 d = seg[i == 0 ? 0 : n - 2]; out[i] = { -d.y, d.x, 1, d.x, d.y }; continue; }
		const V2 d0 = seg[i - 1], d1 = seg[i], n0{ -d0.y, d0.x }, n1{ -d1.y, d1.x };
		double mx = n0.x + n1.x, my = n0.y + n1.y, l = jhypot(mx, my);
		if (l < 1e-6) { mx = n0.x; my = n0.y; l = 1; }
		mx /= l; my /= l;
		const double c = mx * n0.x + my * n0.y;
		const V2 t = norm(d0.x + d1.x, d0.y + d1.y);
		out[i] = { mx, my, jmin(1 / jmax(c, 1e-6), max_miter), t.x, t.y };
	}
	return out;
}
Pts offset_pts(const Pts &p, const Frames &f, double o) {
	Pts out(p.size());
	for (size_t i = 0; i < p.size(); i++) { out[i].x = p[i].x + f[i].nx * f[i].m * o; out[i].y = p[i].y + f[i].ny * f[i].m * o; out[i].h = p[i].h; }
	unfold(p, out);
	return out;
}
Pts offset_pts(const Pts &p, const Frames &f, const std::vector<double> &o) {
	Pts out(p.size());
	for (size_t i = 0; i < p.size(); i++) { out[i].x = p[i].x + f[i].nx * f[i].m * o[i]; out[i].y = p[i].y + f[i].ny * f[i].m * o[i]; out[i].h = p[i].h; }
	unfold(p, out);
	return out;
}
void unfold(const Pts &base, Pts &q) {
	const int n = int(q.size());
	auto rev = [&](int i) {
		const double dx = base[i + 1].x - base[i].x, dy = base[i + 1].y - base[i].y;
		return (q[i + 1].x - q[i].x) * dx + (q[i + 1].y - q[i].y) * dy < -1e-9;
	};
	for (int iter = 0; iter < 8; iter++) {
		bool changed = false;
		for (int i = 0; i < n - 1; i++) {
			if (!rev(i)) continue;
			int j = i;
			while (j + 1 < n - 1 && rev(j + 1)) j++;
			V2 c;
			if (i == 0) c = { q[0].x, q[0].y };
			else if (j + 1 == n - 1) c = { q[n - 1].x, q[n - 1].y };
			else c = { (q[i].x + q[j + 1].x) / 2, (q[i].y + q[j + 1].y) / 2 };
			for (int k = i; k <= j + 1; k++) q[k] = pt(c.x, c.y, q[k].h);
			changed = true;
			i = j;
		}
		if (!changed) break;
	}
}
std::vector<Span> dashes(double L, double dash, double gap, double margin, double phase) {
	std::vector<Span> out;
	const double period = dash + gap;
	for (double s = margin + phase; s < L - margin - 0.2; s += period) {
		const double e = jmin(s + dash, L - margin);
		if (e - s > 0.2) out.push_back({ s, e });
	}
	return out;
}

// ---------- polygons ----------
double polygon_area(const Pts &p) {
	double a = 0;
	for (size_t i = 0, j = p.size() - 1; i < p.size(); j = i++) a += p[j].x * p[i].y - p[i].x * p[j].y;
	return a / 2;
}
bool segments_cross(const Pt &a, const Pt &b, const Pt &c, const Pt &d) {
	const double rx = b.x - a.x, ry = b.y - a.y, sx = d.x - c.x, sy = d.y - c.y, den = rx * sy - ry * sx;
	if (std::fabs(den) < 1e-12) return false;
	const double qx = c.x - a.x, qy = c.y - a.y, t = (qx * sy - qy * sx) / den, u = (qx * ry - qy * rx) / den;
	return t > 1e-6 && t < 1 - 1e-6 && u > 1e-6 && u < 1 - 1e-6;
}
bool simple_polygon(const Pts &p) {
	const int n = int(p.size());
	if (n < 3) return false;
	for (int i = 0; i < n; i++) for (int j = i + 2; j < n; j++) {
		if (i == 0 && j == n - 1) continue;
		if (segments_cross(p[i], p[(i + 1) % n], p[j], p[(j + 1) % n])) return false;
	}
	return true;
}
Pts convex_hull(const Pts &pts) {
	Pts p = pts;
	std::stable_sort(p.begin(), p.end(), [](const Pt &a, const Pt &b) { return a.x != b.x ? a.x < b.x : a.y < b.y; });
	if (p.size() < 3) return p;
	auto turn = [](const Pts &l, const Pt &q) {
		const Pt &a = l[l.size() - 1], &b = l[l.size() - 2];
		return (a.x - b.x) * (q.y - b.y) - (a.y - b.y) * (q.x - b.x);
	};
	Pts lo, hi;
	for (const Pt &q : p) { while (lo.size() >= 2 && turn(lo, q) <= 0) lo.pop_back(); lo.push_back(q); }
	for (size_t i = p.size(); i-- > 0;) { while (hi.size() >= 2 && turn(hi, p[i]) <= 0) hi.pop_back(); hi.push_back(p[i]); }
	hi.pop_back(); lo.pop_back();
	lo.insert(lo.end(), hi.begin(), hi.end());
	return lo;
}
bool clip_segment(const Pt &a, const Pt &b, double h, double &t0, double &t1) {
	t0 = 0; t1 = 1;
	const double dx = b.x - a.x, dy = b.y - a.y, p[4] = { -dx, dx, -dy, dy }, q[4] = { a.x + h, h - a.x, a.y + h, h - a.y };
	for (int i = 0; i < 4; i++) {
		if (std::fabs(p[i]) < 1e-12) { if (q[i] < 0) return false; continue; }
		const double r = q[i] / p[i];
		if (p[i] < 0) { if (r > t1) return false; if (r > t0) t0 = r; }
		else { if (r < t0) return false; if (r < t1) t1 = r; }
	}
	return true;
}
Pts clip_polygon(const Pts &poly, double h) {
	Pts out = poly;
	for (int k = 0; k < 4; k++) {
		const Pts inp = std::move(out);
		out = {};
		auto in = [&](const Pt &p) { return k == 0 ? p.x >= -h : k == 1 ? p.x <= h : k == 2 ? p.y >= -h : p.y <= h; };
		auto cut = [&](const Pt &a, const Pt &b) {
			const double lim = k % 2 ? h : -h;
			return interp(a, b, k < 2 ? (lim - a.x) / (b.x - a.x) : (lim - a.y) / (b.y - a.y));
		};
		for (size_t i = 0; i < inp.size(); i++) {
			const Pt &cur = inp[i], &prev = inp[(i + inp.size() - 1) % inp.size()];
			const bool ci = in(cur), pi = in(prev);
			if (ci) { if (!pi) out.push_back(cut(prev, cur)); out.push_back(cur); }
			else if (pi) out.push_back(cut(prev, cur));
		}
		if (out.empty()) break;
	}
	return out;
}
bool point_in_ring(double x, double y, const Pts &ring) {
	bool inside = false;
	for (size_t i = 0, j = ring.size() - 1; i < ring.size(); j = i++) {
		const Pt &a = ring[i], &b = ring[j];
		if ((a.y > y) != (b.y > y) && x < ((b.x - a.x) * (y - a.y)) / (b.y - a.y) + a.x) inside = !inside;
	}
	return inside;
}

// ---------- projection ----------
namespace {
constexpr double WGS_A = 6378137.0, WGS_F = 1 / 298.257223563, WGS_E2 = WGS_F * (2 - WGS_F), DEG = PI / 180;
struct V3 { double x, y, z; };
V3 ecef(double lat_deg, double lon_deg) {
	const double lat = lat_deg * DEG, lon = lon_deg * DEG, s = fd::sin(lat), c = fd::cos(lat), n = WGS_A / std::sqrt(1 - WGS_E2 * s * s);
	return { n * c * fd::cos(lon), n * c * fd::sin(lon), n * (1 - WGS_E2) * s };
}
} // namespace
Projection::Projection(double lat, double lon) : lat0(lat), lon0(lon) {
	const V3 o = ecef(lat, lon);
	x0_ = o.x; y0_ = o.y; z0_ = o.z;
	sl_ = fd::sin(lat * DEG); cl_ = fd::cos(lat * DEG); so_ = fd::sin(lon * DEG); co_ = fd::cos(lon * DEG);
	const double w = 1 - WGS_E2 * sl_ * sl_;
	n0_ = WGS_A / std::sqrt(w);
	m0_ = (WGS_A * (1 - WGS_E2)) / (w * std::sqrt(w));
}
V2 Projection::forward(double lat, double lon) const {
	const V3 p = ecef(lat, lon);
	const double dx = p.x - x0_, dy = p.y - y0_, dz = p.z - z0_;
	return { -so_ * dx + co_ * dy, -sl_ * co_ * dx - sl_ * so_ * dy + cl_ * dz };
}
Projection::LL Projection::inverse(double x, double y) const {
	double lat = lat0 + (y / m0_) / DEG, lon = lon0 + (x / (n0_ * cl_)) / DEG;
	for (int i = 0; i < 3; i++) {
		const V2 p = forward(lat, lon);
		lat += ((y - p.y) / m0_) / DEG;
		lon += ((x - p.x) / (n0_ * cl_)) / DEG;
	}
	return { lat, lon };
}
Box bbox_around(const Projection &p, double half, double margin) {
	const double h = half + margin;
	Box b{ INF, INF, -INF, -INF };
	for (V2 q : { V2{ -h, -h }, V2{ h, -h }, V2{ h, h }, V2{ -h, h } }) {
		const auto g = p.inverse(q.x, q.y);
		b.south = jmin(b.south, g.lat); b.north = jmax(b.north, g.lat); b.west = jmin(b.west, g.lon); b.east = jmax(b.east, g.lon);
	}
	return b;
}

} // namespace osmcore::gen
