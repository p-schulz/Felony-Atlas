#include "graph.h"
#include "../util/jsmath.h"
#include "agents.h"
#include <cstring>
#include <numeric>

namespace osmcore {

static const char *TYPE_NAMES[] = { "car", "van", "bus", "truck", "tank", "tram", "loco", "coach", "wagon", "heli", "speedboat", "rowboat", "trailer", "caravan", "motorcycle", "bicycle", "scooter" };
const char *type_name(VType t) { return TYPE_NAMES[int(t)]; }
VType type_from_name(const char *n) {
	for (int i = 0; i < VTYPES; i++) if (!strcmp(n, TYPE_NAMES[i])) return VType(i);
	return VType::Car;
}

static GroupRef group_ref(const Json &j) { return j.is_null() ? GroupRef{} : GroupRef{ j["c"].integer(), j["g"].integer() }; }

bool TrafficGraph::load(const Json &j) {
	*this = TrafficGraph();
	if (j.type != Json::Object) return false;
	left_hand = j["leftHand"].truthy();
	half = j["half"].number();
	for (const Json &p : j["paths"].items) {
		Path P;
		const std::string &k = p["kind"].str;
		P.kind = k == "lane" ? Path::Lane : k == "conn" ? Path::Conn : Path::Other;
		P.id = p["id"].integer();
		P.pts = p["pts"].floats(); P.cum = p["cum"].floats(); P.vc = p["vc"].floats();
		P.len = p["len"].number(); P.vmax = p["vmax"].number(); P.stop_s = p["stopS"].number(); P.source = p["source"].number();
		P.width = p["w"].number(3); P.outer = left_hand ? p["idx"].integer() == 0 : p["idx"].integer() >= p["n"].integer(1) - 1;
		P.next = p["next"].ints(); P.prev = p["prev"].ints();
		for (const Json &c : p["conflicts"].items) P.conflicts.push_back({ c["p"].integer(), c["y"].integer(), c["sig"].integer(), -1, c["a0"].number(), c["a1"].number(), c["b0"].number(), c["b1"].number() });
		P.src = p["src"].integer(-1); P.dst = p["dst"].integer(-1);
		P.junction = p["junction"].integer(INT_MIN);
		P.rank = p["rank"].integer(); P.sink = p["sink"].integer();
		if (!p["turn"].str.empty()) P.turn = p["turn"].str[0];
		P.bus = p["bus"].truthy(); P.bus_only = p["busOnly"].truthy(); P.under = p["under"].truthy();
		const std::string &c = p["ctl"].str;
		P.ctl = c.empty() ? Path::None : c == "signal" ? Path::Signal : c == "stop" ? Path::Stop : Path::Yield;
		P.sig = group_ref(p["sig"]);
		for (const Json &s : p["stops"].items) P.stops.push_back({ s["s"].number(), group_ref(s) });
		for (const Json &s : p["cws"].items) P.cws.push_back({ s["cw"].integer(), s["s"].number(), s["w"].number(), s["q"].number(), s["hw"].number() });
		if (P.pts.size() < 6 || P.cum.size() * 3 != P.pts.size()) return false;
		paths.push_back(std::move(P));
	}
	for (const Json &c : j["crosswalks"].items) {
		Crosswalk C;
		const std::string &k = c["kind"].str;
		C.kind = k == "zebra" ? Crosswalk::Zebra : k == "signal" ? Crosswalk::Signal : k == "jay" ? Crosswalk::Jay : k == "plain_arm" ? Crosswalk::PlainArm : Crosswalk::Plain;
		C.w = c["w"].number(); C.ctl = group_ref(c["ctl"]);
		for (const Json &p : c["paths"].items) C.paths.push_back({ p["p"].integer(), p["q"].number(), p["s"].number(), p["hw"].number() });
		crosswalks.push_back(std::move(C));
	}
	for (const Json &c : j["ctrls"].items) {
		Controller C;
		C.offset = c["offset"].number(); C.cycle = c["cycle"].number(1);
		for (const Json &p : c["phases"].items) C.phases.push_back({ p["d"].number(), p["v"].ints(), p["p"].ints() });
		if (C.phases.empty()) return false;
		ctrls.push_back(std::move(C));
	}
	for (const Json &h : j["heads"].items) heads.push_back({ h["x"].number(), h["y"].number(), h["h"].number(), h["yaw"].number(), group_ref(h), h["ped"].truthy(), false, float(h["arm"].number()) });
	const Json &G = j["ped"];
	ped_nodes = G["nodes"].floats();
	for (const Json &l : G["links"].items) {
		WalkLink K;
		K.a = l["a"].integer(); K.b = l["b"].integer(); K.cw = l["cw"].integer(-1); K.len = l["len"].number(); K.pts = l["pts"].floats();
		if (K.pts.size() < 6) return false;
		ped_links.push_back(std::move(K));
	}
	const Json &A = G["adj"];
	if (A.type == Json::Array) for (const Json &a : A.items) ped_adj.push_back(a.ints());
	for (const Json &s : j["seats"].items) {
		const std::string &k = s["kind"].str;
		seats.push_back({ k == "bench" ? SeatSpot::Bench : k == "picnic" ? SeatSpot::Picnic : k == "stop" ? SeatSpot::Stop : SeatSpot::OtherSeat,
			s["x"].number(), s["y"].number(), s["h"].number(), s["yaw"].number(), s["sit"].truthy() });
	}
	const Json &R = j["rail"];
	if (R.type == Json::Object) {
		rail.half = R["half"].number();
		for (const Json &l : R["links"].items) {
			RailLink K;
			K.pts = l["pts"].numbers(); K.cum = l["cum"].numbers(); K.offsets = l["offsets"].numbers(); K.stops = l["stops"].numbers();
			K.len = l["len"].number(); K.a = l["a"].integer(); K.b = l["b"].integer(); K.pref = l["pref"].integer(); K.cls = l["cls"].str; K.under = l["under"].truthy();
			if (K.offsets.empty()) K.offsets.push_back(0);
			rail.links.push_back(std::move(K));
		}
		for (const Json &a : R["adj"].items) rail.adj.push_back(a.ints());
		for (const Json &e : R["ends"].items) rail.ends.push_back({ e["link"].integer(), e["atA"].truthy(), e["border"].truthy() });
		for (const Json &c : R["crossings"].items) rail.crossings.push_back({ c["x"].number(), c["y"].number(), c["h"].number(), c["yaw"].number(), c["node"].integer() });
	}
	derive();
	return true;
}

void pos_at(const std::vector<float> &pts, const std::vector<float> &cum, double s, PathPoint &o) {
	const int n = int(cum.size());
	int lo = 0, hi = n - 1;
	if (s <= 0) s = std::max(s, -50.0);
	else if (s >= cum[n - 1]) lo = n - 2;
	else while (hi - lo > 1) { const int m = (lo + hi) >> 1; if (cum[m] <= s) lo = m; else hi = m; }
	hi = lo + 1;
	double l = double(cum[hi]) - double(cum[lo]);
	if (l == 0) l = 1e-6;
	const double t = (s - cum[lo]) / l;
	const double ax = pts[lo * 3], ay = pts[lo * 3 + 1], ah = pts[lo * 3 + 2];
	const double bx = pts[hi * 3], by = pts[hi * 3 + 1], bh = pts[hi * 3 + 2];
	o.x = ax + (bx - ax) * t; o.y = ay + (by - ay) * t; o.h = ah + (bh - ah) * t;
	o.tx = (bx - ax) / l; o.ty = (by - ay) / l;
}

// Arclength along A from which it is more than 2.3 m away from B (both start together).
static double divergence(const Path &A, const Path &B) {
	PathPoint a, b;
	for (double s = 0; s <= A.len; s += 0.5) {
		pos_at(A.pts, A.cum, s, a);
		double best = INF;
		for (double t = std::max(0.0, s - 6); t <= std::min(B.len, s + 6); t += 0.5) {
			pos_at(B.pts, B.cum, t, b);
			best = std::min(best, jhypot(a.x - b.x, a.y - b.y));
		}
		if (best > 2.3) return s;
	}
	return A.len;
}

void TrafficGraph::derive() {
	for (Path &C : paths) {
		for (Conflict &cf : C.conflicts) {
			const auto &D = paths[cf.p].conflicts;
			for (size_t i = 0; i < D.size(); i++) if (D[i].p == C.id) { cf.m = int(i); break; }
		}
		if (C.kind != Path::Conn) continue;
		C.zorder.resize(C.conflicts.size());
		std::iota(C.zorder.begin(), C.zorder.end(), 0);
		std::stable_sort(C.zorder.begin(), C.zorder.end(), [&](int a, int b) { return C.conflicts[a].a0 < C.conflicts[b].a0; });
	}
	// Diverging connectors from one lane stay side by side for a while: a vehicle on a sibling
	// is a leader until its rear has passed the divergence point.
	for (Path &C : paths) {
		C.sib.clear();
		if (C.kind != Path::Conn) continue;
		for (int id : paths[C.src].next) {
			if (id == C.id) continue;
			const double d = divergence(C, paths[id]);
			if (d > 0.5) C.sib.push_back({ id, d });
		}
	}
	for (WalkLink &l : ped_links) {
		const size_t n = l.pts.size() / 3;
		l.cum.assign(n, 0);
		for (size_t i = 1; i < n; i++) l.cum[i] = float(l.cum[i - 1] + jhypot(double(l.pts[i * 3]) - l.pts[i * 3 - 3], double(l.pts[i * 3 + 1]) - l.pts[i * 3 - 2]));
	}
}

} // namespace osmcore
