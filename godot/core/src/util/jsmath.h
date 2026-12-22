// Number helpers that reproduce JavaScript semantics, so the port stays in step with the
// reference implementation (web/src) down to the last bit wherever that is possible.
#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <limits>

namespace osmcore {

constexpr double INF = std::numeric_limits<double>::infinity();
constexpr double PI = 3.14159265358979323846;

// Math.hypot as V8 computes it: scaled by the largest value, Kahan-summed. The plain
// sqrt(x*x + y*y) differs in the last bit often enough to make long simulations diverge.
inline double jhypot(double a, double b) {
	a = std::fabs(a); b = std::fabs(b);
	const double m = a > b ? a : b;
	if (m == 0) return 0;
	double sum = 0, comp = 0;
	for (double v : { a, b }) {
		const double n = v / m, s = n * n - comp, p = sum + s;
		comp = (p - sum) - s; sum = p;
	}
	return std::sqrt(sum) * m;
}
inline double jhypot(double a, double b, double c) {
	a = std::fabs(a); b = std::fabs(b); c = std::fabs(c);
	const double m = std::max(a, std::max(b, c));
	if (m == 0) return 0;
	double sum = 0, comp = 0;
	for (double v : { a, b, c }) {
		const double n = v / m, s = n * n - comp, p = sum + s;
		comp = (p - sum) - s; sum = p;
	}
	return std::sqrt(sum) * m;
}

inline double jround(double v) { return std::floor(v + 0.5); }
inline double sgn(double v) { return v > 0 ? 1 : v < 0 ? -1 : 0; }
inline double clampd(double v, double lo, double hi) { return v < lo ? lo : v > hi ? hi : v; }
inline double sq(double v) { return v * v; }

// The seeded generator used by both simulations.
struct Mulberry32 {
	uint32_t a = 0;
	Mulberry32() = default;
	explicit Mulberry32(uint32_t seed) : a(seed) {}
	double operator()() {
		a += 0x6d2b79f5u;
		uint32_t t = (a ^ (a >> 15)) * (1u | a);
		t = (t + ((t ^ (t >> 7)) * (61u | t))) ^ t;
		return double(t ^ (t >> 14)) / 4294967296.0;
	}
};

} // namespace osmcore
