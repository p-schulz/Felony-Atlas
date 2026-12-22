#include "map_data.h"

namespace osmcore {

void MapData::set_features(const Json &j) {
	features.assign(j["kind"].size(), {});
	for (const Json &u : j["under"].items) if (u.nums.size() == 2 && size_t(u.nums[0]) < features.size()) features[size_t(u.nums[0])].under = u.nums[1];
	for (double i : j["passage"].numbers()) if (size_t(i) < features.size()) features[size_t(i)].passage = true;
}

void MapData::finish(const Json &o, const Json &traffic) {
	grid.finish_meshes();
	const auto &P = o["points"].numbers();
	for (size_t i = 0; i + 2 < P.size(); i += 3) grid.add_post(P[i], P[i + 1], P[i + 2]);
	for (const Json &l : o["lines"].items) grid.add_barrier(l["pts"].numbers(), l["w"].number(), l["h"].number(NAN));
	for (const Json &k : o["knock"].items) grid.knocks.push_back({ k["x"].number(), k["y"].number(), k["h"].number(), k["H"].number(), k["f"].integer(-1), k["lamp"].integer(-1), k["kind"].str });
	grid.finish_objects();
	has_traffic = !traffic.is_null() && graph.load(traffic) && !graph.paths.empty();
	index_lanes(traffic);
}

void MapData::index_lanes(const Json &T) {
	for (const Json &s : T["streets"].items) streets.push_back(s.str);
	const Json &PJ = T["paths"];
	for (size_t p = 0; p < PJ.items.size(); p++) {
		const Json &q = PJ.items[p];
		if (q["kind"].str != "lane" || q["busOnly"].truthy()) continue;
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
