// See fdlibm.cpp: the same digits on every platform.
#pragma once

namespace osmcore::fd {
double sin(double x);
double cos(double x);
double tan(double x);
double atan(double x);
double atan2(double y, double x);
double asin(double x);
double acos(double x);
double log(double x);
double exp(double x);
} // namespace osmcore::fd
