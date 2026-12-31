#include "motions.h"
#include "motions.inc"

namespace osmcore {
static const int WIDE = 57;
static_assert(sizeof(CLIPS_) / sizeof(CLIPS_[0]) == CLIPS, "Clip names every clip of motions.inc, in its order");
static_assert(sizeof(Moment) == WIDE * sizeof(double), "a row of motions.inc is a Moment");

static Moment between(const double *a, const double *b, double k) {
	Moment m;
	double *o = reinterpret_cast<double *>(&m);
	for (int i = 0; i < WIDE; i++) o[i] = a[i] + (b[i] - a[i]) * k;
	return m;
}
Moment moment(Clip clip, double at, bool once) {
	const auto *rows = CLIPS_[clip];
	at = once ? std::max(0.0, std::min(1.0, at)) * 31 : (at - std::floor(at)) * 32;
	const int i = int(at) & 31, j = once ? std::min(31, i + 1) : (i + 1) & 31;
	double a[WIDE], b[WIDE];
	for (int n = 0; n < WIDE; n++) { a[n] = rows[i][n] * 1e-4; b[n] = rows[j][n] * 1e-4; }
	return between(a, b, at - std::floor(at));
}
Moment mix(const Moment &a, const Moment &b, double k) { return between(reinterpret_cast<const double *>(&a), reinterpret_cast<const double *>(&b), k); }

} // namespace osmcore
