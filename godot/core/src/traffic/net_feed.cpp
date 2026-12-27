#include "net_feed.h"
#include <algorithm>
#include <cstring>

namespace osmcore {
namespace {

enum { R_VEHICLE = 1, R_PERSON = 2, R_SHUT = 3, FULL = 0x80 };
const uint8_t MAGIC = 0xf7;
const char *const CLASSES[] = { "tram", "light_rail", "rail", "subway", "narrow_gauge", "preserved", "funicular", "monorail" };
const int N_CLASSES = 8;
const double GRID = 0.02;                    // m

struct Out {
	std::vector<uint8_t> &b;
	void u8(double v) { b.push_back(uint8_t(std::max(0.0, std::min(255.0, std::round(v))))); }
	void i8(double v) { b.push_back(uint8_t(int8_t(std::max(-127.0, std::min(127.0, std::round(v)))))); }
	void u16(double v) { const uint16_t q = uint16_t(std::max(0.0, std::min(65535.0, std::round(v)))); b.push_back(uint8_t(q)); b.push_back(uint8_t(q >> 8)); }
	void i16(double v) { const uint16_t q = uint16_t(int16_t(std::max(-32767.0, std::min(32767.0, std::round(v))))); b.push_back(uint8_t(q)); b.push_back(uint8_t(q >> 8)); }
	void u32(uint32_t v) { for (int i = 0; i < 4; i++) b.push_back(uint8_t(v >> (8 * i))); }
	void f32(double v) { float f = float(v); uint32_t q; std::memcpy(&q, &f, 4); u32(q); }
	void turn(double a) { const double k = std::fmod(a, 2 * PI) / (2 * PI); const uint16_t q = uint16_t(int64_t(std::round((k < 0 ? k + 1 : k) * 65536)) & 65535); b.push_back(uint8_t(q)); b.push_back(uint8_t(q >> 8)); }
};
struct In {
	const uint8_t *p, *end;
	bool bad = false;
	bool has(size_t n) { if (size_t(end - p) < n) bad = true; return !bad; }
	double u8() { return has(1) ? *p++ : 0; }
	double i8() { return has(1) ? int8_t(*p++) : 0; }
	uint16_t w() { if (!has(2)) return 0; const uint16_t q = uint16_t(p[0] | p[1] << 8); p += 2; return q; }
	double u16() { return w(); }
	double i16() { return int16_t(w()); }
	uint32_t u32() { if (!has(4)) return 0; const uint32_t q = uint32_t(p[0]) | uint32_t(p[1]) << 8 | uint32_t(p[2]) << 16 | uint32_t(p[3]) << 24; p += 4; return q; }
	double f32() { const uint32_t q = u32(); float f; std::memcpy(&f, &q, 4); if (!std::isfinite(f) || std::fabs(f) > 1e6f) { bad = true; return 0; } return f; }
	double turn() { return std::remainder(w() / 65536.0 * 2 * PI, 2 * PI); }
};

} // namespace

int rail_class_id(const std::string &n) { for (int i = 0; i < N_CLASSES; i++) if (n == CLASSES[i]) return i; return 1; }
const char *rail_class_name(int i) { return CLASSES[i >= 0 && i < N_CLASSES ? i : 1]; }

std::vector<uint8_t> *NetWriter::open(size_t need) {
	if (packets.empty() || packets.back().size() + need > ROOM) {
		packets.emplace_back();
		packets.back().reserve(ROOM);
		Out o{ packets.back() };
		packets.back().push_back(MAGIC);
		o.f32(when); o.f32(cx); o.f32(cy); o.f32(ch);
	}
	return &packets.back();
}
void NetWriter::vehicle(const NetVehicle &v) {
	const Body &b = v.b;
	Out o{ *open(56) };
	o.b.push_back(uint8_t(R_VEHICLE | (v.full ? FULL : 0) | (b.rail ? 0x10 : 0)));
	o.u32(uint32_t(b.id));
	o.i16((b.x - cx) / GRID); o.i16((b.y - cy) / GRID); o.i16((b.h - ch) / GRID); o.turn(b.yaw);
	o.i8(std::remainder(b.pitch, 2 * PI) * 80); o.i8(std::remainder(b.roll, 2 * PI) * 80); o.i16(b.v * 100);
	o.b.push_back(uint8_t((b.brake & 3) | (b.lights_off ? 4 : 0) | (b.siren ? 8 : 0) | (b.rider ? 16 : 0) | (b.wreck ? 32 : 0) | (b.flat ? 64 : 0) | (b.last ? 128 : 0)));
	o.i8(b.door * 100); o.i8(std::remainder(b.turret_yaw, 2 * PI) * 40); o.u8(b.out * 200);
	if (b.rail) { o.u32(uint32_t(v.train)); o.u8(v.index); o.b.push_back(uint8_t((v.rail_class & 15) | (v.dwells ? 16 : 0) | (v.leaves ? 32 : 0))); }
	if (!v.full) return;
	o.u8(int(b.type)); o.u32(b.color); o.u16(b.L * 100); o.u16(b.W * 100); o.u16(b.H * 100);
	o.b.push_back(uint8_t((b.police ? 1 : 0) | (b.ambulance ? 2 : 0) | (b.metro ? 4 : 0) | (b.electric ? 8 : 0) | (b.service & 3) << 4));
	o.u16(b.dents); o.u8(b.glass); o.u16(b.torn);
}
void NetWriter::person(const NetPerson &n) {
	const Person &p = n.p;
	Out o{ *open(40) };
	o.b.push_back(uint8_t(R_PERSON | (n.full ? FULL : 0)));
	o.u32(uint32_t(p.id));
	o.i16((p.x - cx) / GRID); o.i16((p.y - cy) / GRID); o.i16((p.h - ch) / GRID); o.turn(p.yaw);
	o.b.push_back(uint8_t((p.state & 7) | (p.halt ? 8 : 0) | (p.air ? 16 : 0) | (p.ride & 7) << 5));
	o.b.push_back(uint8_t((p.aim & 15) | (p.move & 7) << 4));
	o.u8(p.pace * 255); o.u8(n.v * 25);
	if (!n.full) return;
	o.u8(p.shirt); o.b.push_back(p.shirt_hex >= 0 ? 1 : 0); o.u32(uint32_t(std::max<int64_t>(0, p.shirt_hex)));
	o.u16(p.size * 1000); o.u8(p.burnt * 255);
}
void NetWriter::shut(const std::vector<int> &nodes) {
	const size_t n = std::min<size_t>(nodes.size(), 200);
	Out o{ *open(4 + 4 * n) };
	o.b.push_back(R_SHUT); o.u8(double(n));
	for (size_t i = 0; i < n; i++) o.u32(uint32_t(nodes[i]));
}

bool net_read(const uint8_t *data, size_t n, const NetSink &to) {
	if (n < 17 || n > 4096 || data[0] != MAGIC) return false;
	In r{ data + 1, data + n };
	const double t = r.f32(), cx = r.f32(), cy = r.f32(), ch = r.f32();
	if (r.bad) return false;
	if (to.time) to.time(t);
	while (r.p < r.end) {
		const int head = int(r.u8()), kind = head & 15;
		const bool full = head & FULL;
		if (kind == R_VEHICLE) {
			NetVehicle v;
			Body &b = v.b;
			v.full = full; b.rail = head & 0x10;
			b.id = int(r.u32());
			b.x = cx + r.i16() * GRID; b.y = cy + r.i16() * GRID; b.h = ch + r.i16() * GRID; b.yaw = r.turn();
			b.pitch = r.i8() / 80; b.roll = r.i8() / 80; b.v = std::max(-90.0, std::min(90.0, r.i16() / 100));
			const int f = int(r.u8());
			b.brake = f & 3; b.lights_off = f & 4; b.siren = f & 8; b.rider = f & 16 ? 1 : 0; b.wreck = f & 32; b.flat = f & 64; b.last = f & 128;
			b.door = r.i8() / 100; b.turret_yaw = r.i8() / 40; b.out = r.u8() / 200;
			if (b.rail) { v.train = int(r.u32()); v.index = int(r.u8()); const int q = int(r.u8()); v.rail_class = q & 15; v.dwells = q & 16; v.leaves = q & 32; }
			if (full) {
				const int type = int(r.u8());
				b.color = r.u32() & 0xffffff;
				b.L = r.u16() / 100; b.W = r.u16() / 100; b.H = r.u16() / 100;
				const int q = int(r.u8());
				b.police = q & 1; b.ambulance = q & 2; b.metro = q & 4; b.electric = q & 8; b.service = (q >> 4) & 3;
				b.dents = int(r.u16()); b.glass = int(r.u8()) & 31; b.torn = int(r.u16()) & 0xfff;
				if (type >= VTYPES || !(b.L > 0.2 && b.L < 40) || !(b.W > 0.1 && b.W < 8) || !(b.H > 0.1 && b.H < 10)) return false;
				b.type = VType(type);
			}
			if (r.bad || (b.rail && (v.index > 15 || v.rail_class >= N_CLASSES))) return false;
			if (to.vehicle) to.vehicle(v);
		} else if (kind == R_PERSON) {
			NetPerson q;
			Person &p = q.p;
			q.full = full;
			p.id = int(r.u32());
			p.x = cx + r.i16() * GRID; p.y = cy + r.i16() * GRID; p.h = ch + r.i16() * GRID; p.yaw = r.turn();
			const int f = int(r.u8()), a = int(r.u8());
			p.state = f & 7; p.halt = f & 8; p.air = f & 16; p.ride = std::min(6, f >> 5); p.aim = std::min(12, a & 15); p.move = (a >> 4) & 7;
			p.pace = r.u8() / 255; q.v = r.u8() / 25;
			if (full) {
				p.shirt = int(r.u8()) & 7;
				const bool own = r.u8() != 0;
				const uint32_t c = r.u32();
				p.shirt_hex = own ? int64_t(c & 0xffffff) : -1;
				p.size = r.u16() / 1000; p.burnt = r.u8() / 255;
				if (!(p.size > 0.2 && p.size < 3)) return false;
			}
			if (r.bad) return false;
			if (to.person) to.person(q);
		} else if (kind == R_SHUT) {
			const int k = int(r.u8());
			std::vector<int> l;
			for (int i = 0; i < k && !r.bad; i++) l.push_back(int(r.u32()));
			if (r.bad) return false;
			if (to.shut) to.shut(l);
		} else return false;
	}
	return !r.bad;
}
void net_dress(Body &b, const NetVehicle &v) {
	const Body &q = v.b;
	b.brake = q.brake; b.lights_off = q.lights_off; b.siren = q.siren; b.rider = q.rider; b.wreck = q.wreck; b.flat = q.flat; b.last = q.last;
	b.door = q.door; b.turret_yaw = q.turret_yaw; b.out = q.out;
	if (!v.full) return;
	b.type = q.type; b.color = q.color; b.L = q.L; b.W = q.W; b.H = q.H; b.police = q.police; b.ambulance = q.ambulance; b.metro = q.metro; b.electric = q.electric;
	b.service = q.service; b.dents = q.dents; b.glass = q.glass; b.torn = q.torn; b.rail = q.rail;
}
void net_dress(Person &p, const NetPerson &n) {
	const Person &q = n.p;
	p.state = q.state; p.halt = q.halt; p.air = q.air; p.ride = q.ride; p.aim = q.aim; p.move = q.move; p.pace = q.pace;
	if (!n.full) return;
	p.shirt = q.shirt; p.shirt_hex = q.shirt_hex; p.size = q.size; p.burnt = q.burnt;
}

} // namespace osmcore
