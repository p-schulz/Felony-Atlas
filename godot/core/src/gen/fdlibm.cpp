// Trigonometry, logarithm and exponential from fdlibm. Libraries disagree about the last
// digit of these functions, and one digit moves a vertex or drops a tree. With the same code
// everywhere, the same data gives the same map on Linux, Windows, Android and in a browser,
// and the same one as the JavaScript original in web/ (V8 uses fdlibm too).
//
// Copyright (C) 1993, 2004 by Sun Microsystems, Inc. All rights reserved.
// Permission to use, copy, modify, and distribute this software is freely granted,
// provided that this notice is preserved.
// The reductions and atan, asin, acos, tan are the versions of musl libc (MIT licence).
#include "fdlibm.h"

#include <cfloat>
#include <cmath>
#include <cstdint>
#include <cstring>

namespace osmcore::fd {
namespace {
inline uint64_t bits(double x) { uint64_t u; std::memcpy(&u, &x, 8); return u; }
inline double from(uint64_t u) { double x; std::memcpy(&x, &u, 8); return x; }
inline double with_high(double x, uint32_t h) { return from((bits(x) & 0xffffffffu) | (uint64_t(h) << 32)); }
#define GET_HIGH_WORD(h, x) (h) = uint32_t(bits(x) >> 32)
#define GET_LOW_WORD(l, x) (l) = uint32_t(bits(x))
#define EXTRACT_WORDS(h, l, x) { (h) = uint32_t(bits(x) >> 32); (l) = uint32_t(bits(x)); }
#define SET_LOW_WORD(x, l) (x) = from((bits(x) & 0xffffffff00000000ull) | uint32_t(l))
#define FORCE_EVAL(x) (void)(x)
#define predict_false(x) (x)
#define EPS DBL_EPSILON

double k_sin(double x, double y, int iy) {
	const double S1 = -1.66666666666666324348e-01, S2 = 8.33333333332248946124e-03, S3 = -1.98412698298579493134e-04, S4 = 2.75573137070700676789e-06, S5 = -2.50507602534068634195e-08, S6 = 1.58969099521155010221e-10;
	const double z = x * x, v = z * x, r = S2 + z * (S3 + z * (S4 + z * (S5 + z * S6)));
	return iy == 0 ? x + v * (S1 + z * r) : x - ((z * (0.5 * y - v * r) - y) - v * S1);
}
double k_cos(double x, double y) {
	const double C1 = 4.16666666666666019037e-02, C2 = -1.38888888888741095749e-03, C3 = 2.48015872894767294178e-05, C4 = -2.75573143513906633035e-07, C5 = 2.08757232129817482790e-09, C6 = -1.13596475577881948265e-11;
	const uint32_t ix = uint32_t(bits(x) >> 32) & 0x7fffffff;
	if (ix < 0x3e400000) return 1;
	const double z = x * x, r = z * (C1 + z * (C2 + z * (C3 + z * (C4 + z * (C5 + z * C6)))));
	if (ix < 0x3fd33333) return 1 - (0.5 * z - (z * r - x * y));
	const double qx = ix > 0x3fe90000 ? 0.28125 : with_high(0, ix - 0x00200000);
	const double iz = 0.5 * z - qx, a = 1 - qx;
	return a - (iz - (z * r - x * y));
}
namespace t_ {
static const double T[] = {
             3.33333333333334091986e-01,
             1.33333333333201242699e-01,
             5.39682539762260521377e-02,
             2.18694882948595424599e-02,
             8.86323982359930005737e-03,
             3.59207910759131235356e-03,
             1.45620945432529025516e-03,
             5.88041240820264096874e-04,
             2.46463134818469906812e-04,
             7.81794442939557092300e-05,
             7.14072491382608190305e-05,
            -1.85586374855275456654e-05,
             2.59073051863633712884e-05,
},
pio4 =       7.85398163397448278999e-01,
pio4lo =     3.06161699786838301793e-17;
double k_tan(double x, double y, int odd)
{
	double z, r, v, w, s, a;
	double w0, a0;
	uint32_t hx;
	int big, sign;
	GET_HIGH_WORD(hx,x);
	big = (hx&0x7fffffff) >= 0x3FE59428;
	if (big) {
		sign = hx>>31;
		if (sign) {
			x = -x;
			y = -y;
		}
		x = (pio4 - x) + (pio4lo - y);
		y = 0.0;
	}
	z = x * x;
	w = z * z;
	r = T[1] + w*(T[3] + w*(T[5] + w*(T[7] + w*(T[9] + w*T[11]))));
	v = z*(T[2] + w*(T[4] + w*(T[6] + w*(T[8] + w*(T[10] + w*T[12])))));
	s = z * x;
	r = y + z*(s*(r + v) + y) + s*T[0];
	w = x + r;
	if (big) {
		s = 1 - 2*odd;
		v = s - 2.0 * (x + (r - w*w/(w + s)));
		return sign ? -v : v;
	}
	if (!odd)
		return w;
	w0 = w;
	SET_LOW_WORD(w0, 0);
	v = r - (w0 - x);
	a0 = a = -1.0 / w;
	SET_LOW_WORD(a0, 0);
	return a0 + a*(1.0 + a0*w0 + a0*v);
}
}
using t_::k_tan;
namespace r_ {
static const double
toint   = 1.5/EPS,
pio4    = 0x1.921fb54442d18p-1,
invpio2 = 6.36619772367581382433e-01,
pio2_1  = 1.57079632673412561417e+00,
pio2_1t = 6.07710050650619224932e-11,
pio2_2  = 6.07710050630396597660e-11,
pio2_2t = 2.02226624879595063154e-21,
pio2_3  = 2.02226624871116645580e-21,
pio2_3t = 8.47842766036889956997e-32;
int rem_pio2(double x, double *y)
{
	union {double f; uint64_t i;} u = {x};
	double z,w,t,r,fn;
	uint32_t ix;
	int sign, n, ex, ey;
	sign = u.i>>63;
	ix = u.i>>32 & 0x7fffffff;
	if (ix <= 0x400f6a7a) {
		if ((ix & 0xfffff) == 0x921fb)
			goto medium;
		if (ix <= 0x4002d97c) {
			if (!sign) {
				z = x - pio2_1;
				y[0] = z - pio2_1t;
				y[1] = (z-y[0]) - pio2_1t;
				return 1;
			} else {
				z = x + pio2_1;
				y[0] = z + pio2_1t;
				y[1] = (z-y[0]) + pio2_1t;
				return -1;
			}
		} else {
			if (!sign) {
				z = x - 2*pio2_1;
				y[0] = z - 2*pio2_1t;
				y[1] = (z-y[0]) - 2*pio2_1t;
				return 2;
			} else {
				z = x + 2*pio2_1;
				y[0] = z + 2*pio2_1t;
				y[1] = (z-y[0]) + 2*pio2_1t;
				return -2;
			}
		}
	}
	if (ix <= 0x401c463b) {
		if (ix <= 0x4015fdbc) {
			if (ix == 0x4012d97c)
				goto medium;
			if (!sign) {
				z = x - 3*pio2_1;
				y[0] = z - 3*pio2_1t;
				y[1] = (z-y[0]) - 3*pio2_1t;
				return 3;
			} else {
				z = x + 3*pio2_1;
				y[0] = z + 3*pio2_1t;
				y[1] = (z-y[0]) + 3*pio2_1t;
				return -3;
			}
		} else {
			if (ix == 0x401921fb)
				goto medium;
			if (!sign) {
				z = x - 4*pio2_1;
				y[0] = z - 4*pio2_1t;
				y[1] = (z-y[0]) - 4*pio2_1t;
				return 4;
			} else {
				z = x + 4*pio2_1;
				y[0] = z + 4*pio2_1t;
				y[1] = (z-y[0]) + 4*pio2_1t;
				return -4;
			}
		}
	}
	if (ix < 0x413921fb) {
medium:
		fn = (double)x*invpio2 + toint - toint;
		n = (int32_t)fn;
		r = x - fn*pio2_1;
		w = fn*pio2_1t;
		if (predict_false(r - w < -pio4)) {
			n--;
			fn--;
			r = x - fn*pio2_1;
			w = fn*pio2_1t;
		} else if (predict_false(r - w > pio4)) {
			n++;
			fn++;
			r = x - fn*pio2_1;
			w = fn*pio2_1t;
		}
		y[0] = r - w;
		u.f = y[0];
		ey = u.i>>52 & 0x7ff;
		ex = ix>>20;
		if (ex - ey > 16) {
			t = r;
			w = fn*pio2_2;
			r = t - w;
			w = fn*pio2_2t - ((t-r)-w);
			y[0] = r - w;
			u.f = y[0];
			ey = u.i>>52 & 0x7ff;
			if (ex - ey > 49) {
				t = r;
				w = fn*pio2_3;
				r = t - w;
				w = fn*pio2_3t - ((t-r)-w);
				y[0] = r - w;
			}
		}
		y[1] = (r - y[0]) - w;
		return n;
	}
	// Beyond a million radians: the generator has no such angles.
	fn = std::floor(x / (2 * pio4) + 0.5);
	y[0] = std::remainder(x, 2 * pio4); y[1] = 0;
	return int(std::fmod(fn, 4));
}
}
using r_::rem_pio2;
} // namespace

double sin(double x) {
	const uint32_t ix = uint32_t(bits(x) >> 32) & 0x7fffffff;
	if (ix <= 0x3fe921fb) return ix < 0x3e400000 ? x : k_sin(x, 0, 0);
	if (ix >= 0x7ff00000) return x - x;
	double y[2];
	switch (rem_pio2(x, y) & 3) {
		case 0: return k_sin(y[0], y[1], 1);
		case 1: return k_cos(y[0], y[1]);
		case 2: return -k_sin(y[0], y[1], 1);
		default: return -k_cos(y[0], y[1]);
	}
}
double cos(double x) {
	const uint32_t ix = uint32_t(bits(x) >> 32) & 0x7fffffff;
	if (ix <= 0x3fe921fb) return k_cos(x, 0);
	if (ix >= 0x7ff00000) return x - x;
	double y[2];
	switch (rem_pio2(x, y) & 3) {
		case 0: return k_cos(y[0], y[1]);
		case 1: return -k_sin(y[0], y[1], 1);
		case 2: return -k_cos(y[0], y[1]);
		default: return k_sin(y[0], y[1], 1);
	}
}
double tan(double x) {
	const uint32_t ix = uint32_t(bits(x) >> 32) & 0x7fffffff;
	if (ix <= 0x3fe921fb) return ix < 0x3e400000 ? x : k_tan(x, 0, 0);
	if (ix >= 0x7ff00000) return x - x;
	double y[2];
	const int n = rem_pio2(x, y);
	return k_tan(y[0], y[1], n & 1);
}
namespace atan_ { namespace {
static const double atanhi[] = {
  4.63647609000806093515e-01,
  7.85398163397448278999e-01,
  9.82793723247329054082e-01,
  1.57079632679489655800e+00,
};
static const double atanlo[] = {
  2.26987774529616870924e-17,
  3.06161699786838301793e-17,
  1.39033110312309984516e-17,
  6.12323399573676603587e-17,
};
static const double aT[] = {
  3.33333333333329318027e-01,
 -1.99999999998764832476e-01,
  1.42857142725034663711e-01,
 -1.11111104054623557880e-01,
  9.09088713343650656196e-02,
 -7.69187620504482999495e-02,
  6.66107313738753120669e-02,
 -5.83357013379057348645e-02,
  4.97687799461593236017e-02,
 -3.65315727442169155270e-02,
  1.62858201153657823623e-02,
};
} }
double atan(double x)
{
	using namespace atan_;
	double w,s1,s2,z;
	uint32_t ix,sign;
	int id;
	GET_HIGH_WORD(ix, x);
	sign = ix >> 31;
	ix &= 0x7fffffff;
	if (ix >= 0x44100000) {
		if (std::isnan(x))
			return x;
		z = atanhi[3] + 0x1p-120f;
		return sign ? -z : z;
	}
	if (ix < 0x3fdc0000) {
		if (ix < 0x3e400000) {
			if (ix < 0x00100000)
				FORCE_EVAL((float)x);
			return x;
		}
		id = -1;
	} else {
		x = std::fabs(x);
		if (ix < 0x3ff30000) {
			if (ix < 0x3fe60000) {
				id = 0;
				x = (2.0*x-1.0)/(2.0+x);
			} else {
				id = 1;
				x = (x-1.0)/(x+1.0);
			}
		} else {
			if (ix < 0x40038000) {
				id = 2;
				x = (x-1.5)/(1.0+1.5*x);
			} else {
				id = 3;
				x = -1.0/x;
			}
		}
	}
	z = x*x;
	w = z*z;
	s1 = z*(aT[0]+w*(aT[2]+w*(aT[4]+w*(aT[6]+w*(aT[8]+w*aT[10])))));
	s2 = w*(aT[1]+w*(aT[3]+w*(aT[5]+w*(aT[7]+w*aT[9]))));
	if (id < 0)
		return x - x*(s1+s2);
	z = atanhi[id] - (x*(s1+s2) - atanlo[id] - x);
	return sign ? -z : z;
}
namespace asin_ { namespace {
static const double
pio2_hi = 1.57079632679489655800e+00,
pio2_lo = 6.12323399573676603587e-17,
pS0 =  1.66666666666666657415e-01,
pS1 = -3.25565818622400915405e-01,
pS2 =  2.01212532134862925881e-01,
pS3 = -4.00555345006794114027e-02,
pS4 =  7.91534994289814532176e-04,
pS5 =  3.47933107596021167570e-05,
qS1 = -2.40339491173441421878e+00,
qS2 =  2.02094576023350569471e+00,
qS3 = -6.88283971605453293030e-01,
qS4 =  7.70381505559019352791e-02;
static double R(double z)
{
	double p, q;
	p = z*(pS0+z*(pS1+z*(pS2+z*(pS3+z*(pS4+z*pS5)))));
	q = 1.0+z*(qS1+z*(qS2+z*(qS3+z*qS4)));
	return p/q;
}
} }
double asin(double x)
{
	using namespace asin_;
	double z,r,s;
	uint32_t hx,ix;
	GET_HIGH_WORD(hx, x);
	ix = hx & 0x7fffffff;
	if (ix >= 0x3ff00000) {
		uint32_t lx;
		GET_LOW_WORD(lx, x);
		if (((ix-0x3ff00000) | lx) == 0)
			return x*pio2_hi + 0x1p-120f;
		return 0/(x-x);
	}
	if (ix < 0x3fe00000) {
		if (ix < 0x3e500000 && ix >= 0x00100000)
			return x;
		return x + x*R(x*x);
	}
	z = (1 - std::fabs(x))*0.5;
	s = std::sqrt(z);
	r = R(z);
	if (ix >= 0x3fef3333) {
		x = pio2_hi-(2*(s+s*r)-pio2_lo);
	} else {
		double f,c;
		f = s;
		SET_LOW_WORD(f,0);
		c = (z-f*f)/(s+f);
		x = 0.5*pio2_hi - (2*s*r - (pio2_lo-2*c) - (0.5*pio2_hi-2*f));
	}
	if (hx >> 31)
		return -x;
	return x;
}
namespace acos_ { namespace {
static const double
pio2_hi = 1.57079632679489655800e+00,
pio2_lo = 6.12323399573676603587e-17,
pS0 =  1.66666666666666657415e-01,
pS1 = -3.25565818622400915405e-01,
pS2 =  2.01212532134862925881e-01,
pS3 = -4.00555345006794114027e-02,
pS4 =  7.91534994289814532176e-04,
pS5 =  3.47933107596021167570e-05,
qS1 = -2.40339491173441421878e+00,
qS2 =  2.02094576023350569471e+00,
qS3 = -6.88283971605453293030e-01,
qS4 =  7.70381505559019352791e-02;
static double R(double z)
{
	double p, q;
	p = z*(pS0+z*(pS1+z*(pS2+z*(pS3+z*(pS4+z*pS5)))));
	q = 1.0+z*(qS1+z*(qS2+z*(qS3+z*qS4)));
	return p/q;
}
} }
double acos(double x)
{
	using namespace acos_;
	double z,w,s,c,df;
	uint32_t hx,ix;
	GET_HIGH_WORD(hx, x);
	ix = hx & 0x7fffffff;
	if (ix >= 0x3ff00000) {
		uint32_t lx;
		GET_LOW_WORD(lx,x);
		if (((ix-0x3ff00000) | lx) == 0) {
			if (hx >> 31)
				return 2*pio2_hi + 0x1p-120f;
			return 0;
		}
		return 0/(x-x);
	}
	if (ix < 0x3fe00000) {
		if (ix <= 0x3c600000)
			return pio2_hi + 0x1p-120f;
		return pio2_hi - (x - (pio2_lo-x*R(x*x)));
	}
	if (hx >> 31) {
		z = (1.0+x)*0.5;
		s = std::sqrt(z);
		w = R(z)*s-pio2_lo;
		return 2*(pio2_hi - (s+w));
	}
	z = (1.0-x)*0.5;
	s = std::sqrt(z);
	df = s;
	SET_LOW_WORD(df,0);
	c = (z-df*df)/(s+df);
	w = R(z)*s+c;
	return 2*(df+w);
}
namespace { const double PI_ = 3.1415926535897931160E+00, PI_LO = 1.2246467991473531772E-16; }
double atan2(double y, double x)
{
	double z;
	uint32_t m,lx,ly,ix,iy;
	if (std::isnan(x) || std::isnan(y))
		return x+y;
	EXTRACT_WORDS(ix, lx, x);
	EXTRACT_WORDS(iy, ly, y);
	if (((ix-0x3ff00000) | lx) == 0)
		return atan(y);
	m = ((iy>>31)&1) | ((ix>>30)&2);
	ix = ix & 0x7fffffff;
	iy = iy & 0x7fffffff;
	if ((iy|ly) == 0) {
		switch(m) {
		case 0:
		case 1: return y;
		case 2: return  PI_;
		case 3: return -PI_;
		}
	}
	if ((ix|lx) == 0)
		return m&1 ? -PI_/2 : PI_/2;
	if (ix == 0x7ff00000) {
		if (iy == 0x7ff00000) {
			switch(m) {
			case 0: return  PI_/4;
			case 1: return -PI_/4;
			case 2: return  3*PI_/4;
			case 3: return -3*PI_/4;
			}
		} else {
			switch(m) {
			case 0: return  0.0;
			case 1: return -0.0;
			case 2: return  PI_;
			case 3: return -PI_;
			}
		}
	}
	if (ix+(64<<20) < iy || iy == 0x7ff00000)
		return m&1 ? -PI_/2 : PI_/2;
	if ((m&2) && iy+(64<<20) < ix)
		z = 0;
	else
		z = atan(std::fabs(y/x));
	switch (m) {
	case 0: return z;
	case 1: return -z;
	case 2: return PI_ - (z-PI_LO);
	default:
		return (z-PI_LO) - PI_;
	}
}

double log(double x) {
	const double ln2_hi = 6.93147180369123816490e-01, ln2_lo = 1.90821492927058770002e-10, Lg1 = 6.666666666666735130e-01, Lg2 = 3.999999999940941908e-01, Lg3 = 2.857142874366239149e-01,
		Lg4 = 2.222219843214978396e-01, Lg5 = 1.818357216161805012e-01, Lg6 = 1.531383769920937332e-01, Lg7 = 1.479819860511658591e-01;
	int32_t hx = int32_t(bits(x) >> 32), k = 0;
	if (hx < 0x00100000) {
		if ((bits(x) & 0x7fffffffffffffffull) == 0) return -INFINITY;
		if (hx < 0) return NAN;
		k -= 54; x *= 0x1p54; hx = int32_t(bits(x) >> 32);
	}
	if (hx >= 0x7ff00000) return x + x;
	k += (hx >> 20) - 1023;
	hx &= 0x000fffff;
	int32_t i = (hx + 0x95f64) & 0x100000;
	x = with_high(x, uint32_t(hx | (i ^ 0x3ff00000)));
	k += i >> 20;
	const double f = x - 1, dk = k;
	if ((0x000fffff & (2 + hx)) < 3) {
		if (f == 0) return k == 0 ? 0 : dk * ln2_hi + dk * ln2_lo;
		const double R = f * f * (0.5 - 0.33333333333333333 * f);
		return k == 0 ? f - R : dk * ln2_hi - ((R - dk * ln2_lo) - f);
	}
	const double s = f / (2 + f), z = s * s, w = z * z;
	const double t1 = w * (Lg2 + w * (Lg4 + w * Lg6)), t2 = z * (Lg1 + w * (Lg3 + w * (Lg5 + w * Lg7))), R = t2 + t1;
	if (((hx - 0x6147a) | (0x6b851 - hx)) > 0) {
		const double h = 0.5 * f * f;
		return k == 0 ? f - (h - s * (h + R)) : dk * ln2_hi - ((h - (s * (h + R) + dk * ln2_lo)) - f);
	}
	return k == 0 ? f - s * (f - R) : dk * ln2_hi - ((s * (f - R) - dk * ln2_lo) - f);
}
double exp(double x) {
	const double ln2HI = 6.93147180369123816490e-01, ln2LO = 1.90821492927058770002e-10, invln2 = 1.44269504088896338700e+00,
		P1 = 1.66666666666666019037e-01, P2 = -2.77777777770155933842e-03, P3 = 6.61375632143793436117e-05, P4 = -1.65339022054652515390e-06, P5 = 4.13813679705723846039e-08;
	const uint32_t hx = uint32_t(bits(x) >> 32) & 0x7fffffff;
	if (std::isnan(x)) return x;
	if (x > 709.782712893383973096) return INFINITY;
	if (x < -745.13321910194110842) return 0;
	double hi = 0, lo = 0;
	int k = 0;
	if (hx > 0x3fd62e42) {
		const bool neg = x < 0;
		if (hx < 0x3ff0a2b2) {
			if (x == 1) return 2.718281828459045;
			hi = neg ? x + ln2HI : x - ln2HI; lo = neg ? -ln2LO : ln2LO; k = neg ? -1 : 1;
		} else {
			k = int(invln2 * x + (neg ? -0.5 : 0.5));
			const double t = k;
			hi = x - t * ln2HI; lo = t * ln2LO;
		}
		x = hi - lo;
	} else if (hx < 0x3e300000) return 1 + x;
	const double t = x * x, c = x - t * (P1 + t * (P2 + t * (P3 + t * (P4 + t * P5))));
	if (k == 0) return 1 - ((x * c) / (c - 2.0) - x);
	return std::ldexp(1 - ((lo - (x * c) / (2.0 - c)) - hi), k);
}

} // namespace osmcore::fd
