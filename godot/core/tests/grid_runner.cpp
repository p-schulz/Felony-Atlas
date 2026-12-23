// Loads an unzipped map package and answers queries read from a file, one line each:
//   h x y ref climb | b x y h head step | c x y yaw L W h H | p ax ay bx by | l x y r
// tools/parity-grid.mjs asks the JavaScript original the same questions.
#include "../src/world/map_data.h"
#include <chrono>
#include <cstdio>
#include <fstream>
#include <sstream>

using namespace osmcore;
static std::string slurp(const std::string &f) { std::ifstream in(f, std::ios::binary); std::stringstream s; s << in.rdbuf(); return s.str(); }

int main(int argc, char **argv) {
	if (argc < 3) return 2;
	const std::string dir = argv[1];
	const auto t0 = std::chrono::steady_clock::now();
	const Json M = Json::parse(slurp(dir + "/manifest.json"));
	MapData D;
	D.begin(M["half"].number());
	D.begin_meshes();
	D.set_features(Json::parse(slurp(dir + "/features.json")));
	for (const Json &t : M["tiles"].items) {
		const std::string b = slurp(dir + "/" + t["file"].str);
		std::vector<MeshPart> parts;
		std::string err;
		if (!read_glb(reinterpret_cast<const uint8_t *>(b.data()), b.size(), parts, &err)) { fprintf(stderr, "%s: %s\n", t["file"].str.c_str(), err.c_str()); return 1; }
		for (const MeshPart &p : parts) D.grid.add_mesh(p, D.features);
	}
	const Json O = Json::parse(slurp(dir + "/objects.json"));
	D.finish(O, Json::parse(slurp(dir + "/traffic.json")));
	D.nav.build(D.grid, D.has_traffic ? &D.graph : nullptr);
	std::vector<ParkedBox> parked;
	for (const Json &q : O["parked"].items) parked.push_back({ q["x"].number(), q["y"].number(), q["yaw"].number(), q["L"].number(), q["W"].number() });
	D.build_nav(parked);
	fprintf(stderr, "native load %.2f s, n %d\n", std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count(), D.grid.n);
	std::ifstream in(argv[2]);
	std::string line;
	const auto t1 = std::chrono::steady_clock::now();
	D.grid.props_fixed = true;               // the web edition has no breakable props
	while (std::getline(in, line)) {
		std::istringstream s(line);
		char k; double a[7] = {};
		s >> k; for (double &v : a) s >> v;
		if (k == 'h') printf("%.6f\n", D.grid.height(a[0], a[1], a[2], a[3]));
		else if (k == 'b') printf("%d\n", D.grid.blocked(a[0], a[1], a[2], a[3], a[4]));
		else if (k == 'c') { std::vector<int> sm; const bool r = D.grid.car_blocked(a[0], a[1], a[2], a[3], a[4], a[5], a[6], &sm); printf("%d\n", r ? -1 : int(sm.size())); }
		else if (k == 'p') { double L = 0, x = a[0], y = a[1]; const auto P = D.nav.path(a[0], a[1], a[2], a[3]); for (auto &q : P) { L += jhypot(q.x - x, q.y - y); x = q.x; y = q.y; } printf("%.4f\n", P.empty() ? -1 : L); }
		else { const int i = D.near_lane(a[0], a[1], a[2]); if (i < 0) printf("-1\n"); else printf("%.4f\n", D.lanes[i].x + D.lanes[i].y); }
	}
	fprintf(stderr, "native queries %.2f s\n", std::chrono::duration<double>(std::chrono::steady_clock::now() - t1).count());
}
