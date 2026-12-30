#include "rooms.h"
#include <algorithm>

namespace osmcore {

void RoomPlan::index() {
	at.clear(); box_at.clear();
	for (size_t i = 0; i < slabs.size(); i++) {
		RoomSlab &s = slabs[i];
		s.bounds();
		for (double x = std::floor(s.x0 / C) * C; x <= s.x1; x += C) for (double y = std::floor(s.y0 / C) * C; y <= s.y1; y += C) at[key(x + 0.01, y + 0.01)].push_back(int(i));
	}
	for (size_t i = 0; i < boxes.size(); i++) {
		const RoomBox &b = boxes[i];
		const double r = std::hypot(b.hl, b.hw) + 0.6;
		for (double x = std::floor((b.x - r) / C) * C; x <= b.x + r; x += C) for (double y = std::floor((b.y - r) / C) * C; y <= b.y + r; y += C) box_at[key(x + 0.01, y + 0.01)].push_back(int(i));
	}
}
void RoomPlan::owners(double x, double y, std::vector<int> &out) const {
	out.clear();
	const auto it = at.find(key(x, y));
	if (it == at.end()) return;
	for (size_t k = it->second.size(); k-- > 0;) {
		const int i = it->second[k];
		bool taken = false;
		for (int o : out) taken = taken || slabs[size_t(o)].storey == slabs[size_t(i)].storey;
		if (!taken && slabs[size_t(i)].has(x, y)) out.push_back(i);
	}
}
int RoomPlan::under(double x, double y, double h, double climb) const {
	thread_local std::vector<int> o;
	owners(x, y, o);
	int best = -1;
	double z = -1e300;
	for (int i : o) if (const double f = slabs[size_t(i)].floor(x, y); f <= h + climb && f > z) { z = f; best = i; }
	return best;
}
bool RoomPlan::solid(double x, double y, double h, double head, double rad) const {
	const auto it = box_at.find(key(x, y));
	if (it == box_at.end()) return false;
	for (int i : it->second) {
		const RoomBox &b = boxes[size_t(i)];
		if (b.z1 < h + 0.3 || b.z0 > h + head) continue;
		const double c = std::cos(b.yaw), s = std::sin(b.yaw), dx = x - b.x, dy = y - b.y;
		const double u = std::fmax(0, std::fabs(dx * c + dy * s) - b.hl), v = std::fmax(0, std::fabs(-dx * s + dy * c) - b.hw);
		if (u * u + v * v < rad * rad || (u == 0 && v == 0)) return true;
	}
	return false;
}

double Rooms::height(double x, double y, double ref, double climb) const {
	double best = NAN;
	for (const auto &[id, p] : plans) if (const int i = p.under(x, y, ref, climb); i >= 0 && !p.slabs[size_t(i)].pit) if (const double f = p.slabs[size_t(i)].floor(x, y); !(f <= best)) best = f;
	return best;
}
double Rooms::brink(double x, double y) const {
	std::vector<int> o;
	for (const auto &[id, p] : plans) { p.owners(x, y, o); for (int i : o) if (const RoomSlab &s = p.slabs[size_t(i)]; s.pit) { double z = -INFINITY; for (const RoomSlab::P3 &q : s.line) z = std::fmax(z, q.z); return z; } }
	return NAN;
}
double Rooms::pit(double x, double y) const {
	thread_local std::vector<int> o;
	for (const auto &[id, p] : plans) { p.owners(x, y, o); for (int i : o) if (p.slabs[size_t(i)].pit) return p.slabs[size_t(i)].floor(x, y); }
	return NAN;
}
int Rooms::blocked(double x, double y, double h, double head, double step, double rad) const {
	thread_local std::vector<int> o;
	const RoomPlan *P = nullptr;
	int me = -1;
	double z = -1e300;
	for (const auto &[id, p] : plans) if (const int i = p.under(x, y, h, std::fmax(step, 0.3)); i >= 0 && !p.slabs[size_t(i)].pit) if (const double f = p.slabs[size_t(i)].floor(x, y); f > z) { z = f; me = i; P = &p; }
	if (!P) return -1;
	const RoomSlab &S = P->slabs[size_t(me)];
	if (P->solid(x, y, h, head, rad)) return 1;
	if (S.top(x, y) < h + std::fmin(head, 1.7)) return 1;
	for (int k = 0; k < 8; k++) {
		const double a = k * 0.785398163, px = x + std::cos(a) * rad, py = y + std::sin(a) * rad;
		P->owners(px, py, o);
		bool open = false;
		for (int i : o) {
			const RoomSlab &T = P->slabs[size_t(i)];
			const double f = T.floor(px, py);
			if (i != me && (!S.open_to(T) || ((S.rail || T.rail) && std::fabs(f - z) > 0.7))) continue;
			if (f <= h + step && T.top(px, py) > h + 1.2) { open = true; break; }
		}
		if (!open) return 1;
	}
	return 0;
}

} // namespace osmcore
