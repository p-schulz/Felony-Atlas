#include "rail_sim.h"
#include <cstdio>

namespace osmcore {
namespace {

const double GAP = 0.8;      // coupling gap between cars [m]

const RailKind KINDS[] = {
	{ "tram", { 10, 10, 10 }, 2.4, 3.4, 12, 1.0, 1.3, 15, 350, { VType::Tram }, { 0xe8e2d0, 0xc8202a, 0x2f6fb2, 0xf0c419 } },
	{ "light_rail", { 14, 14 }, 2.65, 3.6, 17, 0.9, 1.2, 18, 500, { VType::Tram }, { 0xd9dde2, 0x2f6fb2, 0x2f6b3a } },
	{ "rail", { 19, 24, 24, 24, 24 }, 2.9, 4.0, 25, 0.6, 0.9, 25, 1200, { VType::Loco, VType::Coach }, { 0xc0392b, 0x1f4f8a, 0x2f6b3a, 0xb9bec4 } },
	{ "subway", { 18, 18, 18, 18 }, 2.8, 3.5, 18, 1.0, 1.2, 20, 900, { VType::Coach }, { 0xb9bec4, 0xf0c419 } },
	{ "narrow_gauge", { 10, 12, 12 }, 2.4, 3.2, 10, 0.5, 0.8, 25, 900, { VType::Loco, VType::Coach }, { 0x6b2a20, 0x2f6b3a } },
	{ "preserved", { 12, 16, 16 }, 2.8, 3.8, 10, 0.4, 0.7, 30, 1500, { VType::Loco, VType::Coach }, { 0x1d1f22, 0x6b2a20 } },
};
const RailKind &kind_of(const std::string &cls) {
	for (const RailKind &k : KINDS) if (cls == k.name) return k;
	return KINDS[1];                                       // funicular, monorail: as light rail
}

struct At { double x, y, h, tx, ty; };
At at(const RailLink &l, double s) {
	const auto &cum = l.cum;
	s = std::max(0.0, std::min(l.len, s));
	size_t i = 1;
	while (i < cum.size() - 1 && cum[i] < s) i++;
	double span = cum[i] - cum[i - 1];
	if (span == 0) span = 1;
	const double t = (s - cum[i - 1]) / span;
	const double *p = &l.pts[(i - 1) * 3];
	const double dx = p[3] - p[0], dy = p[4] - p[1];
	double d = jhypot(dx, dy);
	if (d == 0) d = 1;
	return { p[0] + dx * t, p[1] + dy * t, p[2] + (p[5] - p[2]) * t, dx / d, dy / d };
}

} // namespace

RailSim::RailSim(const RailGraph &g, int seed_, double dens, bool barriers_) : R(g), rng(uint32_t(seed_ * 7919 + 101)), barriers(barriers_) {
	locks.assign(R.links.size(), 0);
	// Target number of trains: by track length per class.
	std::vector<std::pair<std::string, double>> by;
	for (const RailLink &l : R.links) {
		auto it = std::find_if(by.begin(), by.end(), [&](auto &p) { return p.first == l.cls; });
		if (it == by.end()) by.emplace_back(l.cls, l.len); else it->second += l.len;
	}
	for (auto &[cls, L] : by) if (L > (cls == "tram" ? 60 : 150)) target.emplace_back(cls, int(std::max(1.0, jround((L / kind_of(cls).per) * dens))));
	for (auto &[cls, n] : target) for (int i = 0; i < n; i++) seed(cls);
	update_cars();
}

int RailSim::count(const std::string &cls) const {
	int n = 0;
	for (auto &t : trains) if (t->cls == cls) n++;
	return n;
}

std::unique_ptr<Train> RailSim::make_train(const std::string &cls) {
	const RailKind &K = kind_of(cls);
	auto T = std::make_unique<Train>();
	const bool freight = cls == "rail" && rng() < 0.35;
	const std::vector<double> lens = freight ? std::vector<double>{ 19, 14, 14, 14, 14, 14 } : K.cars;
	const uint32_t colour = K.colours[int(rng() * K.colours.size())];
	static const uint32_t FREIGHT[] = { 0x6b4a2d, 0x5b6168, 0x3a4a5a };
	T->cars.resize(lens.size());
	double total = -GAP;
	for (size_t i = 0; i < lens.size(); i++) {
		RailCar &c = T->cars[i];
		c.id = 100000 + next_id * 10 + int(i); c.rail = true; c.train = next_id;
		c.last = i == lens.size() - 1; c.lights_off = i != 0; c.metro = cls == "subway";
		c.electric = i == 0 && (cls == "tram" || cls == "light_rail" || cls == "rail" || cls == "narrow_gauge");
		c.type = freight ? (i == 0 ? VType::Loco : VType::Wagon) : K.types.size() > 1 ? (i == 0 ? K.types[0] : K.types[1]) : K.types[0];
		c.L = lens[i]; c.W = K.W; c.H = K.H; c.out = 1.2;
		c.color = freight && i ? FREIGHT[int(rng() * 3)] : i == 0 && K.types.size() > 1 ? K.colours[0] : colour;
		total = total + lens[i] + GAP;
	}
	T->id = next_id++; T->cls = cls; T->K = &K; T->total = total;
	return T;
}

// A train somewhere on the network (start of a run).
void RailSim::seed(const std::string &cls) {
	std::vector<int> ls;
	for (size_t i = 0; i < R.links.size(); i++) if (R.links[i].cls == cls && R.links[i].len > 30) ls.push_back(int(i));
	if (ls.empty()) return;
	auto T = make_train(cls);
	const int li = ls[int(rng() * ls.size())];
	const RailLink &l = R.links[li];
	T->link = li; T->dir = l.pref ? l.pref : (rng() < 0.5 ? 1 : -1);
	T->s = T->dir > 0 ? std::min(l.len, T->total + rng() * std::max(0.0, l.len - T->total)) : std::max(0.0, l.len - T->total - rng() * std::max(0.0, l.len - T->total));
	if (blocked(*T, 80) || against(li, T->dir)) return;
	T->hist.push_back({ li, T->dir, -INF });
	locks[li] = int8_t(T->dir);
	// Trail behind the head along the link (what does not fit stays hidden until revealed).
	const double back = std::min(T->total + 2, T->dir > 0 ? T->s : l.len - T->s);
	for (double b = back; b >= 0; b -= 1.5) { const LinePoint p = pos_on(li, T->dir, T->s - T->dir * b); trail_push(*T, p.x, p.y, p.h); }
	T->fade = 1;
	trains.push_back(std::move(T));
	metrics.spawned++;
}

// A train entering at a dead end (border entry, or fading in at a buffer stop).
bool RailSim::spawn(const std::string &cls, const std::vector<Obstacle> &road) {
	std::vector<const RailEnd *> ends;
	for (const RailEnd &e : R.ends) if (R.links[e.link].cls == cls) ends.push_back(&e);
	if (ends.empty()) return false;
	const RailEnd &E = *ends[int(rng() * ends.size())];
	auto T = make_train(cls);
	const RailLink &l = R.links[E.link];
	T->link = E.link; T->dir = E.at_a ? 1 : -1; T->s = E.at_a ? 0 : l.len;
	if (l.pref && l.pref != T->dir) return false;
	if (blocked(*T, T->total + 40) || against(T->link, T->dir)) return false;
	T->hist.push_back({ T->link, T->dir, -INF });
	locks[T->link] = int8_t(T->dir);
	if (E.border) {
		// Approach from outside: the trail starts beyond the border.
		const LinePoint p = pos_on(T->link, T->dir, T->s);
		for (double b = T->total + 2; b > 0; b -= 1.5) trail_push(*T, p.x - p.tx * b, p.y - p.ty * b, p.h);
		trail_push(*T, p.x, p.y, p.h);
		T->fade = 1;
	} else {
		// Buffer stop: the whole train fades in on the track.
		T->s = T->dir > 0 ? std::min(l.len, T->total + 1) : std::max(0.0, l.len - T->total - 1);
		for (double b = T->total + 1; b >= 0; b -= 1.5) { const LinePoint p = pos_on(T->link, T->dir, T->s - T->dir * b); trail_push(*T, p.x, p.y, p.h); }
		T->fade = 0.01;
	}
	// Not into road vehicles standing on the track (a level crossing next to the buffer stop).
	for (const TrailPoint &q : T->trail) for (const Obstacle &o : road)
		if (std::fabs(o.x - q.x) < 8 && std::fabs(o.y - q.y) < 8 && jhypot(o.x - q.x, o.y - q.y) < o.L / 2 + T->K->W / 2 + 0.5) return false;
	trains.push_back(std::move(T));
	metrics.spawned++;
	return true;
}

// Head position on a link for a direction, shifted onto the right-hand track.
RailSim::LinePoint RailSim::pos_on(int li, int dir, double s) const {
	const RailLink &l = R.links[li];
	const At p = at(l, s);
	double off = 0;
	if (l.offsets.size() > 1) off = dir > 0 ? *std::min_element(l.offsets.begin(), l.offsets.end()) : *std::max_element(l.offsets.begin(), l.offsets.end());
	return { p.x - p.ty * off, p.y + p.tx * off, p.h, p.tx * dir, p.ty * dir, 0 };
}
void RailSim::trail_push(Train &T, double x, double y, double h) {
	if (!T.trail.empty()) T.d += jhypot(x - T.trail.back().x, y - T.trail.back().y);
	T.trail.push_back({ x, y, h, T.d });
}
bool RailSim::blocked(const Train &T, double r) const {
	const LinePoint p = pos_on(T.link, T.dir, T.s);
	for (auto &o : trains) for (const TrailPoint &q : o->trail) if (jhypot(q.x - p.x, q.y - p.y) < r && std::fabs(q.h - p.h) < 3.5) return true;
	return false;
}

// Next link at the far end: the straightest continuation (switch angle up to 50 degrees).
bool RailSim::next_of(int li, int dir, RailStep &out, const Train *hand) {
	const RailLink &l = R.links[li];
	const int node = dir > 0 ? l.b : l.a;
	const At end = at(l, dir > 0 ? l.len : 0);
	const double ix = end.tx * dir, iy = end.ty * dir;
	std::vector<RailStep> cand;
	for (int j : R.adj[node]) {
		if (j == li) continue;
		const RailLink &m = R.links[j];
		const int d2 = m.a == node ? 1 : -1;
		const At st = at(m, d2 > 0 ? 0 : m.len);
		const double c = ix * st.tx * d2 + iy * st.ty * d2;
		if (c > std::cos(50 * PI / 180) && (hand || !(m.pref && m.pref != d2))) cand.push_back({ j, d2, c });
	}
	if (cand.empty()) return false;
	std::stable_sort(cand.begin(), cand.end(), [](const RailStep &a, const RailStep &b) { return a.c > b.c; });
	if (hand) {
		// The switch goes where the driver looks, straight on otherwise.
		out = cand[0];
		double most = -INF;
		if (hand->turn) for (const RailStep &q : cand) {
			const RailLink &m = R.links[q.link];
			const double some = std::min(m.len, 12.0);
			const LinePoint p = pos_on(q.link, q.dir, q.dir > 0 ? some : m.len - some);
			const double side = (ix * (p.y - end.y) - iy * (p.x - end.x)) * hand->turn;
			if (side > most) { most = side; out = q; }
		}
		return true;
	}
	out = cand.size() > 1 && rng() < 0.3 ? cand[1] : cand[0];
	return true;
}

// Look-ahead polyline from the head and the stops on it. With reserve, sections ahead are
// reserved in this direction; the line ends before a section held against it.
RailSim::Line RailSim::ahead(Train &T, double dist, bool reserve, std::vector<StopAt> *stops) {
	Line out;
	int li = T.link, dir = T.dir;
	double s = T.s, acc = 0;
	size_t k = 0;
	while (acc < dist && li >= 0) {
		const RailLink &l = R.links[li];
		const double remain = dir > 0 ? l.len - s : s;
		if (stops) for (double st : l.stops) {
			const double ds = (st - s) * dir;
			char key[40];
			snprintf(key, sizeof key, "%d:%.1f", li, st);
			if (ds > -T.total && !T.served.count(key)) stops->push_back({ acc + ds + T.total / 2, key });
		}
		for (double q = 0; q <= remain && acc + q <= dist; q += 3) { LinePoint p = pos_on(li, dir, s + dir * q); p.d = acc + q; out.pts.push_back(p); }
		acc += remain;
		if (k >= T.route.size()) { RailStep n; if (!next_of(li, dir, n, T.hand ? &T : nullptr)) { out.end = acc; out.has_end = true; break; } T.route.push_back(n); }
		const RailStep &rt = T.route[k];
		if (!T.hand && against(rt.link, rt.dir)) { out.end = acc; out.has_end = out.held = true; break; }
		if (reserve) locks[rt.link] = int8_t(rt.dir);
		li = rt.link; dir = rt.dir; s = dir > 0 ? 0 : R.links[li].len; k++;
	}
	return out;
}

// Distance along the line to the first obstacle with any part within `w` of it. Oncoming road
// vehicles count only with their centre within `w_on` of the track axis (w_on < 0: off).
double RailSim::first_hit(const Line &L_, const std::vector<Obstacle> &obs, double w, double w_on) const {
	const auto &line = L_.pts;
	double best = INF;
	if (line.size() < 2) return best;
	double x0 = INF, x1 = -INF, y0 = INF, y1 = -INF;
	for (const LinePoint &q : line) { x0 = std::min(x0, q.x); x1 = std::max(x1, q.x); y0 = std::min(y0, q.y); y1 = std::max(y1, q.y); }
	static const int S[9][2] = { { 0, 0 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } };
	for (const Obstacle &o : obs) {
		const double Rr = std::max(o.L, o.W) / 2 + w + 1;
		if (o.x < x0 - Rr || o.x > x1 + Rr || o.y < y0 - Rr || o.y > y1 + Rr) continue;
		const double c = std::cos(o.yaw), s = std::sin(o.yaw), l = o.L / 2, ww = o.W / 2;
		double pts[18];
		for (int i = 0; i < 9; i++) { const double a = S[i][0] * l, b = S[i][1] * ww; pts[i * 2] = o.x + a * c - b * s; pts[i * 2 + 1] = o.y + a * s + b * c; }
		for (size_t i = 0; i + 1 < line.size(); i++) {
			const LinePoint &a = line[i], &b = line[i + 1];
			if (std::fabs(o.x - a.x) > Rr + 3 || std::fabs(o.y - a.y) > Rr + 3 || (o.has_h && std::fabs(o.h - a.h) > 3.5)) continue;
			const double dx = b.x - a.x, dy = b.y - a.y;
			double l2 = dx * dx + dy * dy;
			if (l2 == 0) l2 = 1e-9;
			const double L = std::sqrt(l2);
			const bool on = w_on >= 0 && c * dx + s * dy < -0.5 * L;
			const int n = on ? 2 : 18;
			const double thr = on ? w_on : w;
			double hit = INF;
			for (int k = 0; k < n; k += 2) {
				const double t = std::max(0.0, std::min(1.0, ((pts[k] - a.x) * dx + (pts[k + 1] - a.y) * dy) / l2));
				if (i == 0 && t == 0) continue;
				const double qx = a.x + dx * t - pts[k], qy = a.y + dy * t - pts[k + 1];
				if (qx * qx + qy * qy < thr * thr) hit = std::min(hit, a.d + t * L);
			}
			if (hit < INF) { best = std::min(best, std::max(0.0, hit)); break; }
		}
	}
	return best;
}

// By hand: no signals, no stops, no timetable. It ends at the end of the track, at another train,
// or in a bend taken much too fast.
void RailSim::drive(Train &T, double dt) {
	const RailKind &K = *T.K;
	T.fade = 1; T.dwell = 0;
	T.route.clear();
	const Line line = ahead(T, std::max(30.0, T.v * T.v / (2 * K.b) + 20), true, nullptr);
	T.v = std::max(0.0, std::min(K.vmax * 1.5, T.v + (T.lever > 0 ? K.a * 1.6 * T.lever : T.lever < 0 ? K.b * 2.2 * T.lever : -0.25) * dt));
	const double left = line.has_end ? line.end - (barriers ? 1.6 : 1.0) : INF;
	T.at_end = left < 1.5;
	T.v = std::min(T.v, std::sqrt(2 * K.b * 2.5 * std::max(0.0, left)));
	std::vector<Obstacle> others;
	for (auto &o : trains) if (o.get() != &T) for (const RailCar &c : o->cars) if (c.out < 1.2) { Obstacle b; b.x = c.x; b.y = c.y; b.h = c.h; b.yaw = c.yaw; b.L = c.L; b.W = c.W; others.push_back(b); }
	if (first_hit(line, others, K.W / 2, -1) < 0.6 + T.v * dt) { T.struck = std::max(T.struck, T.v); T.v = 0; }
	// Sideways acceleration over the next metres.
	const auto &p = line.pts;
	if (p.size() > 4 && T.v > 7 && !T.glued) {
		double bend = 0;
		for (size_t i = 0; i + 3 < p.size() && p[i].d < 6; i++) {
			const double run = p[i + 3].d - p[i].d;
			if (run > 4) bend = std::max(bend, std::fabs(std::atan2(p[i].tx * p[i + 3].ty - p[i].ty * p[i + 3].tx, p[i].tx * p[i + 3].tx + p[i].ty * p[i + 3].ty)) / run);
		}
		if (T.v * T.v * bend > 7.5) { T.derailed = true; T.v = 0; return; }
	}
	advance(T, T.v * dt);
}

bool RailSim::turn_round(Train &T) {
	if (T.v > 0.1 || T.exiting || T.hist.empty() || T.trail.size() < 2) return false;
	const double tail = T.d - T.total, C = T.d + tail;
	size_t i = T.hist.size() - 1;
	while (i > 0 && T.hist[i].d0 > tail) i--;
	const RailHist q = T.hist[i];
	const double len = R.links[q.link].len;
	const double s = i + 1 == T.hist.size() ? T.s - T.dir * T.total : (q.dir > 0 ? len : 0) - q.dir * (T.hist[i + 1].d0 - tail);
	if (s < 0 || s > len) return false;
	std::vector<RailHist> h;
	for (size_t k = T.hist.size(); k-- > i;) h.push_back({ T.hist[k].link, -T.hist[k].dir, k + 1 == T.hist.size() ? -INF : C - T.hist[k + 1].d0 });
	std::deque<TrailPoint> t;
	TrailPoint end;
	if (!trail_at(T, tail, end)) return false;
	for (const TrailPoint &p : T.trail) if (p.d > tail + 0.01) t.push_front({ p.x, p.y, p.h, C - p.d });
	t.push_back({ end.x, end.y, end.h, T.d });
	T.trail = t; T.hist = h; T.route.clear();
	T.link = q.link; T.dir = -q.dir; T.s = s; T.at_end = false;
	std::reverse(T.cars.begin(), T.cars.end());
	for (size_t k = 0; k < T.cars.size(); k++) { T.cars[k].lights_off = k != 0; T.cars[k].last = k + 1 == T.cars.size(); }
	update_cars();
	return true;
}

void RailSim::step(double dt, const std::vector<Obstacle> &road) {
	t += dt;
	for (auto &[cls, n] : target) if (count(cls) < n && rng() < dt / 20) spawn(cls, road);
	// Occupied sections first (where any car of a train still is), then reservations ahead.
	std::fill(locks.begin(), locks.end(), 0);
	for (auto &T : trains) {
		auto &h = T->hist;
		h.erase(std::remove_if(h.begin(), h.end(), [&](const RailHist &q) { return !(q.link == T->link || q.d0 > T->d - T->total - 3); }), h.end());
		for (const RailHist &q : h) if (!locks[q.link]) locks[q.link] = int8_t(q.dir);
	}
	std::vector<Train *> list;
	for (auto &T : trains) list.push_back(T.get());
	auto remove = [&](Train *T) { trains.erase(std::find_if(trains.begin(), trains.end(), [&](auto &q) { return q.get() == T; })); };
	std::vector<Obstacle> others;
	for (Train *Tp : list) {
		Train &T = *Tp;
		const RailKind &K = *T.K;
		if (T.hand && !T.dying) { drive(T, dt); continue; }
		if (T.fade < 1 && !T.dying) T.fade = std::min(1.0, T.fade + dt);
		if (T.dying) { T.fade -= dt; if (T.fade <= 0) { remove(Tp); continue; } }
		const double look = std::max(80.0, (T.v * T.v) / (2 * K.b) + 40);
		std::vector<StopAt> stops;
		const Line line = ahead(T, look, true, &stops);
		// Constraints: stops, trains ahead, anything on the track ahead, the end of the line.
		others.clear();
		for (auto &o : trains) if (o.get() != Tp) for (const RailCar &c : o->cars) if (c.out < 1.2) { Obstacle b; b.x = c.x; b.y = c.y; b.h = c.h; b.yaw = c.yaw; b.L = c.L; b.W = c.W; others.push_back(b); }
		const double hit_train = first_hit(line, others, K.W / 2 + 0.3, -1), hit_road = first_hit(line, road, K.W / 2 + 0.25, 0.9);
		const StopAt *stop = nullptr;
		for (const StopAt &q : stops) if (!stop || q.at < stop->at) stop = &q;
		const double end_at = line.has_end && (line.held || !border_ahead(T)) ? line.end - (line.held || !barriers ? 0.5 : 1.6) : INF;       // a buffer stop stands there
		double dist = INF; T.why = "free";
		auto lim = [&](double d, const char *w) { if (d < dist) { dist = d; T.why = w; } };
		lim(hit_train - 6, "train ahead"); if (!barriers || T.cls == "tram") lim(hit_road - 3, "road traffic on the track");      // a train takes far too long to stop, so it does not try
		lim(stop ? stop->at : INF, "stop"); lim(end_at, line.held ? "single track occupied" : "end of the line");
		// Speed: the most that still stops in time.
		const double vT = std::min(K.vmax, std::sqrt(2 * K.b * std::max(0.0, dist)));
		T.v = vT > T.v ? std::min(vT, T.v + K.a * dt) : std::max(vT, T.v - K.b * 2 * dt);
		if (T.v < 0.05 && stop && stop->at < 1.5) {
			T.dwell += dt;
			if (T.dwell > K.dwell) { T.served.insert(stop->key); T.dwell = 0; metrics.stops++; }
		}
		// Buffer stop inside the extent: wait, then fade out.
		if (T.v < 0.05 && line.has_end && line.end < (barriers ? 3 : 2) && !border_ahead(T)) { T.dwell += dt; if (T.dwell > K.dwell) T.dying = true; }
		// Nose to nose with another train (head-on on single track): give up after 25 s.
		T.stuck = T.v < 0.05 && hit_train < 12 ? T.stuck + dt : 0;
		if (T.stuck > 25) T.dying = true;
		advance(T, T.v * dt);
		if (T.exiting && T.d - T.total > T.exit_at + 2) { remove(Tp); metrics.exited++; continue; }
	}
	update_cars();
	update_gates();
}

bool RailSim::border_ahead(const Train &T) const {
	int li = T.link, dir = T.dir;
	for (size_t k = 0; k <= T.route.size(); k++) {
		const RailLink &l = R.links[li];
		const int node = dir > 0 ? l.b : l.a;
		if (R.adj[node].size() == 1) {
			for (const RailEnd &e : R.ends) if (e.link == li && e.at_a == (dir < 0) && e.border) return true;
			return false;
		}
		if (k == T.route.size()) return false;
		li = T.route[k].link; dir = T.route[k].dir;
	}
	return false;
}

void RailSim::advance(Train &T, double ds) {
	if (ds <= 0) return;
	if (T.exiting) {
		// Leaving past the border: straight on beyond the end of the track.
		const TrailPoint last = T.trail.back(), prev = T.trail.size() > 1 ? T.trail[T.trail.size() - 2] : last;
		const double dx = last.x - prev.x, dy = last.y - prev.y;
		double d = jhypot(dx, dy);
		if (d == 0) d = 1;
		T.d += ds;
		T.trail.push_back({ last.x + (dx / d) * ds, last.y + (dy / d) * ds, last.h, T.d });
		prune(T);
		return;
	}
	const RailLink *l = &R.links[T.link];
	double s = T.s + T.dir * ds;
	while (s < 0 || s > l->len) {
		const double over = s < 0 ? -s : s - l->len;
		RailStep n;
		bool ok = true;
		if (!T.route.empty()) { n = T.route.front(); T.route.pop_front(); } else ok = next_of(T.link, T.dir, n, T.hand ? &T : nullptr);
		if (!ok) {
			s = std::max(0.0, std::min(l->len, s));
			bool border = border_ahead(T);
			for (const RailEnd &e : R.ends) if (e.link == T.link && e.at_a == (T.dir < 0) && e.border) border = true;
			if (border) { T.exiting = true; T.exit_at = T.d + over; }
			break;
		}
		T.link = n.link; T.dir = n.dir; l = &R.links[T.link];
		T.hist.push_back({ T.link, T.dir, T.d });
		s = T.dir > 0 ? over : l->len - over;
	}
	T.s = s;
	const LinePoint p = pos_on(T.link, T.dir, T.s);
	if (T.trail.empty()) { T.trail.push_back({ p.x, p.y, p.h, T.d }); return; }
	TrailPoint &last = T.trail.back();
	const double step = jhypot(p.x - last.x, p.y - last.y);
	T.d += step;
	if (step >= 1) T.trail.push_back({ p.x, p.y, p.h, T.d });
	else last = { p.x, p.y, p.h, T.d };
	prune(T);
}
void RailSim::prune(Train &T) { while (T.trail.size() > 2 && T.trail[1].d < T.d - T.total - 6) T.trail.pop_front(); }

// Point on the trail at distance d (false before the trail starts).
bool RailSim::trail_at(const Train &T, double d, TrailPoint &o) const {
	const auto &tr = T.trail;
	if (tr.empty() || d < tr[0].d - 0.01) return false;
	size_t i = 1;
	while (i + 1 < tr.size() && tr[i].d < d) i++;
	const TrailPoint &a = tr[i - 1], &b = i < tr.size() ? tr[i] : a;
	double span = b.d - a.d;
	if (span == 0) span = 1;
	const double t = (d - a.d) / span;
	o = { a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.h + (b.h - a.h) * t, d };
	return true;
}

void RailSim::update_cars() {
	cars.clear();
	for (auto &Tp : trains) {
		Train &T = *Tp;
		double off = 0;
		for (RailCar &c : T.cars) {
			const double mid = T.d - off - c.L / 2;
			TrailPoint f, r;
			const bool okf = trail_at(T, mid + c.L * 0.35, f), okr = trail_at(T, mid - c.L * 0.35, r);
			c.settle();
			if (okf && okr && std::fabs(f.x + r.x) / 2 < R.half && std::fabs(f.y + r.y) / 2 < R.half) {
				c.x = (f.x + r.x) / 2; c.y = (f.y + r.y) / 2; c.h = (f.h + r.h) / 2;
				c.yaw = std::atan2(f.y - r.y, f.x - r.x);
				double run = jhypot(f.x - r.x, f.y - r.y);
				c.pitch = std::atan2(f.h - r.h, run == 0 ? 1 : run);
				const double show = (1 - T.fade) * 1.2;
				if (c.out >= 1.2 && show < 1.2) c.settle();
				c.out = show;
			} else c.out = 1.2;
			c.v = T.v; c.brake = T.v < 0.3 ? 1 : 0;
			off += c.L + GAP;
			if (c.out < 1.2) cars.push_back(&c);
		}
	}
}

// Level crossings: closed while a train is within ~10 s (at least 60 m) or on it.
void RailSim::update_gates() {
	obstacles.clear();
	for (const RailCar *c : cars) { Obstacle o; o.x = c->x; o.y = c->y; o.h = c->h - 0.6; o.yaw = c->yaw; o.L = c->L; o.W = c->W; o.rail = true; obstacles.push_back(o); }
	for (const RailCrossing &X : R.crossings) {
		bool shut = false;
		for (auto &T : trains) {
			for (const RailCar &c : T->cars) if (c.out < 1.2 && std::fabs(c.h - X.h) < 3.5 && jhypot(c.x - X.x, c.y - X.y) < c.L / 2 + 8) { shut = true; break; }
			if (shut) break;
			const Line line = ahead(*T, std::max(60.0, T->v * 10), false, nullptr);
			for (const LinePoint &q : line.pts) if (jhypot(q.x - X.x, q.y - X.y) < 4 && std::fabs(q.h - X.h) < 3.5) { shut = true; break; }
			if (shut) break;
		}
		if (shut && !closed.count(X.node)) metrics.crossing_closures++;
		if (shut) {
			closed.insert(X.node);
			Obstacle o; o.x = X.x; o.y = X.y; o.h = X.h - 0.6; o.yaw = X.yaw; o.L = 10; o.gate = true;
			o.W = 4.5;
			if (barriers) for (int l : R.adj[X.node]) if (R.links[l].cls != "tram") o.W = 9.6;          // the barriers stand there (gen/sites.cpp)
			obstacles.push_back(o);
		} else closed.erase(X.node);
	}
}

RailCar *RailSim::mirror_car(int train, int index, const std::string &cls) {
	Train *T = find(train);
	if (!T) {
		trains.push_back(std::make_unique<Train>());
		T = trains.back().get();
		T->id = train; T->K = &kind_of(cls); T->cls = cls;
	}
	if (index < 0 || index > 15) return nullptr;
	// Those in front may still be on their way.
	while (int(T->cars.size()) <= index) { T->cars.emplace_back(); T->cars.back().train = train; T->cars.back().out = 1.2; T->cars.back().age = 99; }
	return &T->cars[size_t(index)];
}
void RailSim::step_mirror() {
	cars.clear(); obstacles.clear();
	for (size_t i = 0; i < trains.size();) {
		Train &T = *trains[i];
		bool any = false;
		for (RailCar &c : T.cars) {
			c.settle();
			c.age += 0.1;
			if (c.age > 2) { c.out = 1.2; continue; }
			any = true;
			const double k = std::cos(c.eyaw), s = std::sin(c.eyaw), go = c.age < 0.7 ? c.v * 0.1 : 0, ahead = std::min(c.age, 0.7) * c.v;
			c.x += k * go; c.y += s * go;
			const double dx = c.ex + k * ahead - c.x, dy = c.ey + s * ahead - c.y;
			if (jhypot(dx, dy) > 12) { c.x += dx; c.y += dy; c.h = c.eh; c.yaw = c.eyaw; c.settle(); }
			else { c.x += dx * 0.3; c.y += dy * 0.3; c.h += (c.eh - c.h) * 0.4; c.yaw += std::remainder(c.eyaw - c.yaw, 2 * PI) * 0.4; }
			if (c.out < 1.2) cars.push_back(&c);
		}
		if (any) i++; else trains.erase(trains.begin() + long(i));
	}
	for (const RailCar *c : cars) { Obstacle o; o.x = c->x; o.y = c->y; o.h = c->h - 0.6; o.yaw = c->yaw; o.L = c->L; o.W = c->W; o.rail = true; obstacles.push_back(o); }
}

} // namespace osmcore
