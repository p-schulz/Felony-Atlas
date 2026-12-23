#pragma once
#include <cstdio>

#include "gen.h"

namespace osmcore::gen {

// Writes JSON as JSON.stringify does; numbers rounded to a number of decimals.
struct Writer {
	std::string s;
	double k = 0;
	bool first = true;
	explicit Writer(double scale = 0) : k(scale) {}
	void sep() { if (!first) s += ','; first = false; }
	void raw(double v) { if (!std::isfinite(v)) s += "null"; else s += num_str(k != 0 && v != std::trunc(v) ? mround(v * k) / k : v); }
	void text(std::string_view t) {
		s += '"';
		for (char c : t) {
			const unsigned char u = (unsigned char)c;
			if (c == '"' || c == '\\') { s += '\\'; s += c; }
			else if (c == '\n') s += "\\n"; else if (c == '\r') s += "\\r"; else if (c == '\t') s += "\\t"; else if (c == '\b') s += "\\b"; else if (c == '\f') s += "\\f";
			else if (u < 32) { char b[8]; std::snprintf(b, sizeof b, "\\u%04x", u); s += b; }
			else s += c;
		}
		s += '"';
	}
	Writer &open(char c) { sep(); s += c; first = true; return *this; }
	Writer &close(char c) { s += c; first = false; return *this; }
	Writer &key(std::string_view n) { sep(); text(n); s += ':'; first = true; return *this; }
	Writer &n(double v) { sep(); raw(v); return *this; }
	Writer &t(std::string_view v) { sep(); text(v); return *this; }
	Writer &null() { sep(); s += "null"; return *this; }
	Writer &b(bool v) { sep(); s += v ? "true" : "false"; return *this; }
	Writer &kn(std::string_view name, double v) { return key(name).n(v); }
	Writer &kt(std::string_view name, std::string_view v) { return key(name).t(v); }
	Writer &kb(std::string_view name, bool v) { return key(name).b(v); }
	template <class V>
	Writer &nums(const V &v) { open('['); for (auto x : v) n(double(x)); return close(']'); }
	template <class V>
	Writer &floats(const V &v) { open('['); for (auto x : v) n(double(float(x))); return close(']'); }
	Writer &points(const Pts &p) { open('['); for (const Pt &q : p) open('{').kn("x", q.x).kn("y", q.y).kn("h", q.h).close('}'); return close(']'); }
	Writer &flat(const Pts &p, bool h) { open('['); for (const Pt &q : p) { n(double(float(q.x))).n(double(float(q.y))); if (h) n(double(float(q.h))); } return close(']'); }
};

} // namespace osmcore::gen
