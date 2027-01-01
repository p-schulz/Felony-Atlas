#include "map_data.h"
#include "loose.h"

namespace osmcore {
namespace gen { int deco_style(double way); }      // gen/deco.cpp

void MapData::set_features(const Json &j) {
	features.assign(j["kind"].size(), {});
	for (const Json &u : j["under"].items) if (u.nums.size() == 2 && size_t(u.nums[0]) < features.size()) features[size_t(u.nums[0])].under = u.nums[1];
	std::vector<int> prop;
	std::vector<uint8_t> home, green;
	for (const Json &k : j["kinds"].items) {
		prop.push_back(prop_kind(k.str));
		const std::string t = k.str.compare(0, 9, "building:") == 0 ? k.str.substr(9) : "";
		home.push_back(t == "apartments" || t == "residential" || t == "dormitory" || t == "hotel" ? 2 : t == "yes" || t == "house" || t == "detached" || t == "terrace" || t == "semidetached_house" ? 1 : 0);
		green.push_back(k.str == "landcover:park" ? 1 : k.str == "landcover:grass" ? 2 : k.str == "landcover:wood" ? 3 : k.str == "landcover:scrub" ? 4 : 0);
	}
	const auto &K = j["kind"].numbers();
	for (size_t i = 0; i < K.size() && i < features.size(); i++) if (K[i] >= 0 && size_t(K[i]) < prop.size()) { features[i].prop = prop[size_t(K[i])]; features[i].home = home[size_t(K[i])]; features[i].green = green[size_t(K[i])]; }
	// Buildings only, with the same dice as their crowns.
	const auto &W = j["way"].numbers();
	for (size_t i = 0; i < K.size() && i < features.size() && i < W.size(); i++) if (K[i] >= 0 && size_t(K[i]) < j["kinds"].size() && j["kinds"].items[size_t(K[i])].str.compare(0, 8, "building") == 0) features[i].deco = int8_t(gen::deco_style(W[i]));
	for (double i : j["passage"].numbers()) if (size_t(i) < features.size()) features[size_t(i)].passage = true;
	for (double i : j["listed"].numbers()) if (size_t(i) < features.size()) features[size_t(i)].listed = true;
}

void MapData::load_graph(const Json &traffic) { has_traffic = !traffic.is_null() && graph.load(traffic) && !graph.paths.empty(); }

void MapData::finish(const Json &o, const Json &traffic) {
	if (!surveyed) { grid.finish_meshes(); box_props(); }
	const auto &P = o["points"].numbers();
	for (size_t i = 0; i + 2 < P.size(); i += 3) grid.add_post(P[i], P[i + 1], P[i + 2]);
	// Maps made before 1.3 do not say that the parapets of underground stairs (0.2 m thick) are only a metre high.
	for (const Json &l : o["lines"].items) grid.add_barrier(l["pts"].numbers(), l["w"].number(), l["h"].number(l["w"].number() == 0.2 && l["pts"].numbers().size() == 4 ? 1.1 : NAN));
	for (const Json &k : o["knock"].items) grid.knocks.push_back({ k["x"].number(), k["y"].number(), k["h"].number(), k["H"].number(), k["f"].integer(-1), k["lamp"].integer(-1), k["kind"].str });
	grid.finish_objects();
	for (const char *list : { "stairs", "roof_links" }) for (const Json &s : o[list].items) {
		std::vector<double> p;
		for (const Json &q : s["path"].items) for (const char *c : { "x", "y", "h" }) p.push_back(q[c].number());
		grid.add_stairs(p);
	}
	static const int BIKE = prop_kind("bicycle"), SHELTER = prop_kind("shelter");
	for (const Knock &k : loose) grid.add_knock(k, k.prop == BIKE || k.prop == SHELTER ? 0 : 0.7);
	if (!has_traffic) load_graph(traffic);
	for (size_t i = 0; i < graph.heads.size(); i++) {
		const SignalHead &s = graph.heads[i];
		Knock k{ s.x, s.y, s.h, s.ped ? 2.75 : 3.6, -1, int(i), "signal" };
		k.hw = 0.12;
		grid.add_knock(k, 0);
	}
	index_lanes(traffic);
	nav.begin(grid);
}

void MapData::add_props(const MeshPart &p) {
	if (p.feat.size() * 3 != p.pos.size()) return;
	Corners *c = nullptr;
	int last = -1;
	for (size_t i = 0; i < p.feat.size(); i++) {
		const int f = int(p.feat[i]);
		if (f != last) {
			last = f; c = nullptr;
			const int prop = size_t(f) < features.size() ? features[size_t(f)].prop : -1;
			if (prop >= 0) {
				const bool shelter = p.group == "furniture" && PROP_KINDS[prop].name == std::string("furniture:bus_stop");
				auto &l = props[f];
				for (Corners &q : l) if (q.shelter == shelter) c = &q;
				if (!c) { l.emplace_back(); c = &l.back(); c->prop = prop; c->shelter = shelter; }
			}
		}
		if (!c) continue;
		c->xy.push_back(p.pos[i * 3]); c->xy.push_back(-p.pos[i * 3 + 2]);
		c->z0 = std::min(c->z0, double(p.pos[i * 3 + 1])); c->z1 = std::max(c->z1, double(p.pos[i * 3 + 1]));
	}
}
// The smallest box round the corners of each prop, and its shape on the ground.
void MapData::box_props() {
	static const int BIKE = prop_kind("bicycle"), SHELTER = prop_kind("shelter"), RACK = prop_kind("prop:bike_rack");
	std::vector<int> order;
	for (const auto &e : props) order.push_back(e.first);
	std::sort(order.begin(), order.end());
	std::vector<Knock> list, bikes;
	for (int f : order) for (const Corners &c : props[f]) {
		Knock k{ 0, 0, c.z0, c.z1 - c.z0, f, -1, "prop" };
		k.prop = c.shelter ? SHELTER : c.prop;
		k.need = PROP_KINDS[k.prop].need;
		double best = INFINITY;
		for (int s = 0; s < 45; s++) {
			const double a = s * PI / 90, u = std::cos(a), v = std::sin(a);
			double x0 = INFINITY, x1 = -INFINITY, y0 = INFINITY, y1 = -INFINITY;
			for (size_t i = 0; i < c.xy.size(); i += 2) {
				const double p = c.xy[i] * u + c.xy[i + 1] * v, q = -c.xy[i] * v + c.xy[i + 1] * u;
				x0 = std::min(x0, p); x1 = std::max(x1, p); y0 = std::min(y0, q); y1 = std::max(y1, q);
			}
			const double A = (x1 - x0) * (y1 - y0);
			if (!(A < best - 1e-6)) continue;
			best = A;
			const double mx = (x0 + x1) / 2, my = (y0 + y1) / 2;
			k.x = mx * u - my * v; k.y = mx * v + my * u;
			k.yaw = a; k.hl = (x1 - x0) / 2; k.hw = (y1 - y0) / 2;
			if (k.hw > k.hl) { std::swap(k.hl, k.hw); k.yaw += PI / 2; }
		}
		(k.prop == BIKE ? bikes : list).push_back(k);
	}
	for (const Knock &b : bikes) {
		Knock *rack = nullptr;
		for (Knock &k : list) if (k.prop == RACK && jhypot(k.x - b.x, k.y - b.y) < k.hl + 0.2) rack = &k;
		if (rack) rack->more.push_back(b.feature); else list.push_back(b);
	}
	loose = std::move(list);
	props.clear();
}

void MapData::index_lanes(const Json &T) {
	for (const Json &s : T["streets"].items) streets.push_back(s.str);
	const Json &PJ = T["paths"];
	for (size_t p = 0; p < PJ.items.size(); p++) {
		const Json &q = PJ.items[p];
		if (q["kind"].str != "lane" || q["busOnly"].truthy() || q["under"].truthy()) continue;
		const auto &pts = graph.paths[p].pts;
		const int street = q["edge"].integer(-1);
		double acc = 8;
		for (size_t i = 0; i + 5 < pts.size(); i += 3) {
			const double ax = pts[i], ay = pts[i + 1], dx = pts[i + 3] - ax, dy = pts[i + 4] - ay, L = jhypot(dx, dy);
			for (; acc < L; acc += 8) {
				const LaneSample s{ ax + dx * acc / L, ay + dy * acc / L, pts[i + 2], std::atan2(dy, dx), street >= 0 && street < int(streets.size()) && !streets[street].empty() ? street : -1 };
				lane_hash[int64_t(std::floor(s.x / 20)) * 65536 + int64_t(std::floor(s.y / 20))].push_back(int(lanes.size()));
				lanes.push_back(s);
			}
			acc -= L;
		}
	}
}
int MapData::near_lane(double x, double y, double r, bool named) const {
	int best = -1;
	double bd = r;
	for (int64_t j = int64_t(std::floor((y - r) / 20)); j <= int64_t(std::floor((y + r) / 20)); j++) for (int64_t i = int64_t(std::floor((x - r) / 20)); i <= int64_t(std::floor((x + r) / 20)); i++) {
		const auto it = lane_hash.find(i * 65536 + j);
		if (it == lane_hash.end()) continue;
		for (int k : it->second) {
			if (named && lanes[k].street < 0) continue;
			const double d = jhypot(lanes[k].x - x, lanes[k].y - y);
			if (d < bd) { bd = d; best = k; }
		}
	}
	return best;
}

} // namespace osmcore
