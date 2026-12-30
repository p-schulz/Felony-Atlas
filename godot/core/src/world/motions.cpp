#include "motions.h"
#include "motions.inc"

namespace osmcore {
static_assert(sizeof(Moment) == 49 * sizeof(double), "a row of motions.inc is a Moment");

static Moment between(const double *a, const double *b, double k) {
	Moment m;
	double *o = reinterpret_cast<double *>(&m);
	for (int i = 0; i < 49; i++) o[i] = a[i] + (b[i] - a[i]) * k;
	return m;
}
Moment moment(Clip clip, double at) {
	const auto *rows = CLIPS_[clip];
	at = (at - std::floor(at)) * 32;
	const int i = int(at) & 31, j = (i + 1) & 31;
	double a[49], b[49];
	for (int n = 0; n < 49; n++) { a[n] = rows[i][n] * 1e-4; b[n] = rows[j][n] * 1e-4; }
	return between(a, b, at - std::floor(at));
}
Moment mix(const Moment &a, const Moment &b, double k) { return between(reinterpret_cast<const double *>(&a), reinterpret_cast<const double *>(&b), k); }

} // namespace osmcore
