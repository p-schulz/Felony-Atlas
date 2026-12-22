#include "map_gd.h"
#include <godot_cpp/core/class_db.hpp>
#include <cstring>

using namespace godot;

namespace osmcore {
namespace {

Json parse(const PackedByteArray &b, bool &ok) { return Json::parse(std::string_view(reinterpret_cast<const char *>(b.ptr()), size_t(b.size())), &ok); }
bool one_of(const std::string &s, std::initializer_list<const char *> l) { for (const char *c : l) if (s == c) return true; return false; }

} // namespace

bool OsmMap::set_features(const PackedByteArray &json) { bool ok; const Json j = parse(json, ok); if (ok) d.set_features(j); return ok; }

Dictionary OsmMap::add_tile(const PackedByteArray &glb) {
	std::vector<MeshPart> parts;
	std::string err;
	Dictionary out;
	ERR_FAIL_COND_V_MSG(!read_glb(glb.ptr(), size_t(glb.size()), parts, &err), out, String("Map tile: ") + err.c_str());
	Ref<ArrayMesh> mesh[3];
	const char *names[3] = { "cast", "flat", "trees" };
	for (const MeshPart &p : parts) {
		d.grid.add_mesh(p, d.features);
		const int cls = p.group == "vegetation" ? 2 : one_of(p.group, { "building", "stairs", "bridge", "wall", "fence", "guard_rail", "pole", "street_light", "traffic_sign", "furniture", "signage", "car", "bicycle", "prop" }) ? 0 : 1;
		if (mesh[cls].is_null()) mesh[cls].instantiate();
		const size_t n = p.pos.size() / 3;
		PackedVector3Array pos, nrm;
		PackedVector2Array uv;
		PackedInt32Array idx;
		pos.resize(n); std::memcpy((void *)pos.ptrw(), p.pos.data(), n * 12);
		if (p.nrm.size() == p.pos.size()) { nrm.resize(n); std::memcpy((void *)nrm.ptrw(), p.nrm.data(), n * 12); }
		if (p.uv.size() == n * 2) { uv.resize(n); std::memcpy((void *)uv.ptrw(), p.uv.data(), n * 8); }
		idx.resize(p.idx.size());
		int32_t *I = idx.ptrw();
		// Godot's front faces wind the other way round.
		for (size_t t = 0; t + 2 < p.idx.size(); t += 3) { I[t] = p.idx[t]; I[t + 1] = p.idx[t + 2]; I[t + 2] = p.idx[t + 1]; }
		Array a;
		a.resize(Mesh::ARRAY_MAX);
		a[Mesh::ARRAY_VERTEX] = pos;
		if (nrm.size()) a[Mesh::ARRAY_NORMAL] = nrm;
		if (uv.size()) a[Mesh::ARRAY_TEX_UV] = uv;
		a[Mesh::ARRAY_INDEX] = idx;
		const int s = mesh[cls]->get_surface_count();
		mesh[cls]->add_surface_from_arrays(Mesh::PRIMITIVE_TRIANGLES, a, TypedArray<Array>(), Dictionary(), Mesh::ARRAY_FLAG_USE_DYNAMIC_UPDATE * one_of(p.group, { "pole", "street_light", "traffic_sign" }));
		mesh[cls]->surface_set_name(s, String::utf8((p.group + "__" + p.material).c_str()));
		if (one_of(p.group, { "pole", "street_light", "traffic_sign" }) && !p.feat.empty()) {
			std::unordered_map<uint32_t, int> at;
			for (size_t t = 0; t + 2 < p.idx.size(); t += 3) {
				const uint32_t f = p.feat[p.idx[t]];
				auto it = at.find(f);
				if (it == at.end()) {
					it = at.emplace(f, int(pieces.size())).first;
					pieces.push_back({ int(f), mesh[cls], s, {} });
					piece_of[int(f)].push_back(it->second);
				}
				for (int k = 0; k < 3; k++) pieces[it->second].tri.push_back(uint32_t(I[t + k]));
			}
		}
	}
	for (int k = 0; k < 3; k++) if (mesh[k].is_valid()) out[names[k]] = mesh[k];
	return out;
}

Ref<ArrayMesh> OsmMap::detach(int feature, double x, double y, double h, double r) {
	Ref<ArrayMesh> out;
	const auto it = piece_of.find(feature);
	if (it == piece_of.end()) return out;
	for (int i : it->second) {
		Piece &p = pieces[i];
		if (p.tri.empty()) continue;
		// The static mesh holds the only copy of the geometry; it is read back once per hit.
		const Array a = p.mesh->surface_get_arrays(p.surface);
		const PackedVector3Array pos = a[Mesh::ARRAY_VERTEX], nrm = a[Mesh::ARRAY_NORMAL];
		const PackedVector2Array uv = a[Mesh::ARRAY_TEX_UV];
		PackedVector3Array op, on;
		PackedVector2Array ou;
		std::vector<uint32_t> keep;
		PackedByteArray zero;
		zero.resize(12);
		for (size_t t = 0; t + 2 < p.tri.size(); t += 3) {
			const Vector3 c = (pos[p.tri[t]] + pos[p.tri[t + 1]] + pos[p.tri[t + 2]]) / 3;
			if (jhypot(c.x - x, c.z + y) > r) { for (int k = 0; k < 3; k++) keep.push_back(p.tri[t + k]); continue; }
			for (int k = 0; k < 3; k++) {
				const uint32_t v = p.tri[t + k];
				op.push_back(pos[v] - Vector3(real_t(x), real_t(h), real_t(-y)));
				if (nrm.size()) on.push_back(nrm[v]);
				if (uv.size()) ou.push_back(uv[v]);
			}
		}
		if (op.is_empty()) continue;
		// All vertices of the pole move into one point under the ground: nothing is drawn.
		const float hole[3] = { float(x), float(h - 50), float(-y) };
		std::memcpy(zero.ptrw(), hole, 12);
		std::vector<bool> kept(size_t(pos.size()), false);
		for (uint32_t v : keep) kept[v] = true;
		for (uint32_t v : p.tri) if (!kept[v]) p.mesh->surface_update_vertex_region(p.surface, int(v) * 12, zero);
		p.tri = std::move(keep);
		if (out.is_null()) out.instantiate();
		Array o;
		o.resize(Mesh::ARRAY_MAX);
		o[Mesh::ARRAY_VERTEX] = op;
		if (on.size()) o[Mesh::ARRAY_NORMAL] = on;
		if (ou.size()) o[Mesh::ARRAY_TEX_UV] = ou;
		out->add_surface_from_arrays(Mesh::PRIMITIVE_TRIANGLES, o);
		out->surface_set_name(out->get_surface_count() - 1, p.mesh->surface_get_name(p.surface));
	}
	return out;
}

bool OsmMap::finish(const PackedByteArray &objects, const PackedByteArray &traffic) {
	bool a, b;
	const Json o = parse(objects, a), t = parse(traffic, b);
	d.finish(o, t);
	return a && b;
}
void OsmMap::build_nav(const PackedFloat64Array &p) {
	std::vector<ParkedBox> v;
	for (int64_t i = 0; i + 4 < p.size(); i += 5) v.push_back({ p[i], p[i + 1], p[i + 2], p[i + 3], p[i + 4] });
	d.build_nav(v);
}

bool OsmMap::car_blocked(double x, double y, double yaw, double L, double W, double h, double H, bool smash) {
	std::vector<int> s;
	const bool r = d.grid.car_blocked(x, y, yaw, L, W, h, H, smash ? &s : nullptr);
	hit.clear();
	for (int i : s) hit.push_back(i);
	return r;
}
bool OsmMap::is_lamp(int i) const {
	const auto &s = d.grid.shapes();
	return i >= 0 && i < int(s.size()) && s[i].knock >= 0 && d.grid.knocks[s[i].knock].kind == "lamp";
}
Array OsmMap::take_fallen() {
	Array a;
	for (const Fallen &f : d.grid.fallen) {
		const Knock &k = d.grid.knocks[f.knock];
		Dictionary o;
		o["x"] = k.x; o["y"] = k.y; o["h"] = k.h; o["H"] = k.H; o["feature"] = k.feature; o["lamp"] = k.lamp; o["kind"] = String(k.kind.c_str());
		o["vx"] = f.vx; o["vy"] = f.vy; o["speed"] = f.speed;
		a.push_back(o);
	}
	d.grid.fallen.clear();
	return a;
}

PackedVector2Array OsmMap::nav_path(double ax, double ay, double bx, double by) {
	PackedVector2Array o;
	for (const NavPoint &p : d.nav.path(ax, ay, bx, by)) o.push_back(Vector2(real_t(p.x), real_t(p.y)));
	return o;
}
Dictionary OsmMap::lane(int i) const {
	Dictionary o;
	if (i < 0 || i >= int(d.lanes.size())) return o;
	const LaneSample &s = d.lanes[i];
	o["x"] = s.x; o["y"] = s.y; o["h"] = s.h; o["yaw"] = s.yaw; o["name"] = s.street >= 0 ? String::utf8(d.streets[s.street].c_str()) : String();
	return o;
}
PackedFloat32Array OsmMap::walk_nodes() const {
	PackedFloat32Array o;
	const auto &n = d.graph.ped_nodes;
	o.resize(n.size());
	if (n.size()) std::memcpy(o.ptrw(), n.data(), n.size() * 4);
	return o;
}

void OsmMap::_bind_methods() {
	ClassDB::bind_method(D_METHOD("begin", "half"), &OsmMap::begin);
	ClassDB::bind_method(D_METHOD("set_features", "json"), &OsmMap::set_features);
	ClassDB::bind_method(D_METHOD("add_tile", "glb"), &OsmMap::add_tile);
	ClassDB::bind_method(D_METHOD("finish", "objects", "traffic"), &OsmMap::finish);
	ClassDB::bind_method(D_METHOD("build_nav", "parked"), &OsmMap::build_nav);
	ClassDB::bind_method(D_METHOD("height", "x", "y", "ref", "climb"), &OsmMap::height, DEFVAL(0.0), DEFVAL(1.2));
	ClassDB::bind_method(D_METHOD("blocked", "x", "y", "h", "head", "step", "rad"), &OsmMap::blocked, DEFVAL(1.9), DEFVAL(0.8), DEFVAL(0.25));
	ClassDB::bind_method(D_METHOD("car_blocked", "x", "y", "yaw", "length", "width", "h", "height", "smash"), &OsmMap::car_blocked, DEFVAL(false));
	ClassDB::bind_method(D_METHOD("smashed"), &OsmMap::smashed);
	ClassDB::bind_method(D_METHOD("is_lamp", "shape"), &OsmMap::is_lamp);
	ClassDB::bind_method(D_METHOD("knock_down", "shape", "vx", "vy", "speed"), &OsmMap::knock_down);
	ClassDB::bind_method(D_METHOD("knock_near", "x", "y", "r", "speed"), &OsmMap::knock_near, DEFVAL(8.0));
	ClassDB::bind_method(D_METHOD("take_fallen"), &OsmMap::take_fallen);
	ClassDB::bind_method(D_METHOD("detach", "feature", "x", "y", "h", "r"), &OsmMap::detach);
	ClassDB::bind_method(D_METHOD("nav_path", "ax", "ay", "bx", "by"), &OsmMap::nav_path);
	ClassDB::bind_method(D_METHOD("nav_clear", "ax", "ay", "bx", "by"), &OsmMap::nav_clear);
	ClassDB::bind_method(D_METHOD("nav_free", "x", "y"), &OsmMap::nav_free);
	ClassDB::bind_method(D_METHOD("lane_count"), &OsmMap::lane_count);
	ClassDB::bind_method(D_METHOD("near_lane", "x", "y", "r", "named"), &OsmMap::near_lane, DEFVAL(false));
	ClassDB::bind_method(D_METHOD("lane", "index"), &OsmMap::lane);
	ClassDB::bind_method(D_METHOD("walk_nodes"), &OsmMap::walk_nodes);
	ClassDB::bind_method(D_METHOD("head_count"), &OsmMap::head_count);
}

} // namespace osmcore
