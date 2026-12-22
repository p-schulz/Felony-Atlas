#include "json.h"
#include <cstdint>
#include <cstdlib>
#include <cstring>

namespace osmcore {
namespace {

const Json NIL;

struct Reader {
	const char *p, *e;
	bool ok = true;
	void ws() { while (p < e && (*p == ' ' || *p == '\n' || *p == '\r' || *p == '\t')) p++; }
	bool lit(const char *s) {
		const size_t n = strlen(s);
		if (size_t(e - p) < n || memcmp(p, s, n)) { ok = false; return false; }
		p += n; return true;
	}
	// Exact for up to 15 digits and small exponents (Clinger's fast path); strtod otherwise.
	double number() {
		static const double P10[] = { 1, 1e1, 1e2, 1e3, 1e4, 1e5, 1e6, 1e7, 1e8, 1e9, 1e10, 1e11, 1e12, 1e13, 1e14, 1e15, 1e16, 1e17, 1e18, 1e19, 1e20, 1e21, 1e22 };
		const char *s = p;
		bool neg = false;
		if (p < e && *p == '-') { neg = true; p++; }
		uint64_t m = 0; int digits = 0, exp = 0;
		const char *d0 = p;
		for (; p < e && *p >= '0' && *p <= '9'; p++) { if (digits < 18) { m = m * 10 + (*p - '0'); if (m) digits++; } else { digits++; exp++; } }
		if (p < e && *p == '.') {
			p++;
			for (; p < e && *p >= '0' && *p <= '9'; p++) { if (digits < 18) { m = m * 10 + (*p - '0'); if (m) digits++; exp--; } else digits++; }
		}
		if (p == d0) { ok = false; return 0; }
		if (p < e && (*p == 'e' || *p == 'E')) {
			p++; bool en = false; int x = 0;
			if (p < e && (*p == '+' || *p == '-')) en = *p++ == '-';
			for (; p < e && *p >= '0' && *p <= '9'; p++) x = x * 10 + (*p - '0');
			exp += en ? -x : x;
		}
		if (digits <= 15 && exp >= -22 && exp <= 22) {
			const double v = exp < 0 ? double(m) / P10[-exp] : double(m) * P10[exp];
			return neg ? -v : v;
		}
		char buf[64]; const size_t n = std::min<size_t>(63, size_t(p - s));
		memcpy(buf, s, n); buf[n] = 0;
		return strtod(buf, nullptr);
	}
	static void utf8(std::string &o, unsigned c) {
		if (c < 0x80) o += char(c);
		else if (c < 0x800) { o += char(0xc0 | c >> 6); o += char(0x80 | (c & 63)); }
		else if (c < 0x10000) { o += char(0xe0 | c >> 12); o += char(0x80 | (c >> 6 & 63)); o += char(0x80 | (c & 63)); }
		else { o += char(0xf0 | c >> 18); o += char(0x80 | (c >> 12 & 63)); o += char(0x80 | (c >> 6 & 63)); o += char(0x80 | (c & 63)); }
	}
	unsigned hex4() {
		unsigned v = 0;
		for (int i = 0; i < 4 && p < e; i++, p++) { const char c = *p; v = v * 16 + (c <= '9' ? c - '0' : (c | 32) - 'a' + 10); }
		return v;
	}
	std::string string() {
		std::string o;
		p++;
		while (p < e && *p != '"') {
			if (*p != '\\') { const char *q = p; while (p < e && *p != '"' && *p != '\\') p++; o.append(q, p - q); continue; }
			if (++p >= e) break;
			const char c = *p++;
			switch (c) {
				case 'n': o += '\n'; break; case 't': o += '\t'; break; case 'r': o += '\r'; break;
				case 'b': o += '\b'; break; case 'f': o += '\f'; break;
				case 'u': {
					unsigned u = hex4();
					if (u >= 0xd800 && u < 0xdc00 && e - p >= 6 && p[0] == '\\' && p[1] == 'u') { p += 2; u = 0x10000 + ((u - 0xd800) << 10) + (hex4() - 0xdc00); }
					utf8(o, u); break;
				}
				default: o += c;
			}
		}
		if (p >= e) ok = false; else p++;
		return o;
	}
	void value(Json &v, int depth = 0) {
		ws();
		if (p >= e || depth > 200) { ok = false; return; }
		switch (*p) {
			case '{': {
				v.type = Json::Object; p++; ws();
				if (p < e && *p == '}') { p++; return; }
				while (ok) {
					ws();
					if (p >= e || *p != '"') { ok = false; return; }
					v.members.emplace_back(string(), Json());
					ws();
					if (p >= e || *p++ != ':') { ok = false; return; }
					value(v.members.back().second, depth + 1); ws();
					if (p < e && *p == ',') { p++; continue; }
					if (p < e && *p == '}') { p++; return; }
					ok = false;
				}
				return;
			}
			case '[': {
				p++; ws();
				v.type = Json::Numbers;                       // an empty array counts as numbers
				if (p < e && *p == ']') { p++; return; }
				while (ok) {
					ws();
					if (v.type == Json::Numbers && p < e && (*p == '-' || (*p >= '0' && *p <= '9'))) v.nums.push_back(number());
					else {
						if (v.type == Json::Numbers) {         // mixed after all: one node per item
							v.type = Json::Array;
							for (double d : v.nums) { Json j; j.type = Json::Number; j.num = d; v.items.push_back(std::move(j)); }
							v.nums.clear();
						}
						v.items.emplace_back();
						value(v.items.back(), depth + 1);
					}
					ws();
					if (p < e && *p == ',') { p++; continue; }
					if (p < e && *p == ']') { p++; return; }
					ok = false;
				}
				return;
			}
			case '"': v.type = Json::String; v.str = string(); return;
			case 't': if (lit("true")) { v.type = Json::Bool; v.num = 1; } return;
			case 'f': if (lit("false")) { v.type = Json::Bool; v.num = 0; } return;
			case 'n': lit("null"); return;
			default: v.type = Json::Number; v.num = number();
		}
	}
};

} // namespace

Json Json::parse(std::string_view t, bool *ok) {
	Reader r{ t.data(), t.data() + t.size() };
	Json v;
	r.value(v); r.ws();
	const bool good = r.ok && r.p == r.e;
	if (ok) *ok = good;
	if (!good) return Json();
	return v;
}

const Json &Json::operator[](std::string_view key) const {
	for (const auto &m : members) if (m.first == key) return m.second;
	return NIL;
}

} // namespace osmcore
