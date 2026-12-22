#include "glb.h"
#include "../util/json.h"
#include <cstring>

namespace osmcore {
namespace {

uint32_t u32(const uint8_t *p) { uint32_t v; std::memcpy(&v, p, 4); return v; }

struct View { const uint8_t *p = nullptr; size_t count = 0, stride = 0; int comp = 0, n = 0; bool norm = false; };

int comp_size(int c) { return c == 5120 || c == 5121 ? 1 : c == 5122 || c == 5123 ? 2 : 4; }
double value(const uint8_t *p, int c, bool norm) {
	switch (c) {
		case 5120: { const int8_t v = int8_t(*p); return norm ? std::max(v / 127.0, -1.0) : v; }
		case 5121: return norm ? *p / 255.0 : *p;
		case 5122: { int16_t v; std::memcpy(&v, p, 2); return norm ? std::max(v / 32767.0, -1.0) : v; }
		case 5123: { uint16_t v; std::memcpy(&v, p, 2); return norm ? v / 65535.0 : v; }
		case 5125: return u32(p);
		default: { float v; std::memcpy(&v, p, 4); return v; }
	}
}

} // namespace

bool read_glb(const uint8_t *data, size_t size, std::vector<MeshPart> &out, std::string *error) {
	auto fail = [&](const char *why) { if (error) *error = why; return false; };
	if (size < 28 || u32(data) != 0x46546c67 || u32(data + 4) != 2) return fail("not a glTF 2 binary");
	const size_t jl = u32(data + 12);
	if (28 + jl > size || u32(data + 16) != 0x4e4f534a) return fail("no JSON chunk");
	bool ok = false;
	const Json J = Json::parse(std::string_view(reinterpret_cast<const char *>(data) + 20, jl), &ok);
	if (!ok) return fail("bad JSON chunk");
	const uint8_t *bin = data + 28 + jl;
	const size_t bl = u32(data + 20 + jl);
	if (28 + jl + bl > size) return fail("truncated");
	const Json &acc = J["accessors"], &views = J["bufferViews"], &mats = J["materials"];
	auto view = [&](const Json &index, View &v) {
		if (index.is_null() || size_t(index.integer()) >= acc.items.size()) return false;
		const Json &a = acc.items[index.integer()];
		const size_t vi = size_t(a["bufferView"].integer(-1));
		if (vi >= views.items.size()) return false;
		const Json &b = views.items[vi];
		const std::string &t = a["type"].str;
		v.comp = a["componentType"].integer();
		v.n = t == "VEC3" ? 3 : t == "VEC2" ? 2 : t == "VEC4" ? 4 : 1;
		v.norm = a["normalized"].truthy();
		v.count = size_t(a["count"].number());
		const size_t s = size_t(b["byteStride"].number());
		v.stride = s ? s : size_t(comp_size(v.comp) * v.n);
		const size_t off = size_t(b["byteOffset"].number()) + size_t(a["byteOffset"].number());
		if (v.count && off + v.stride * (v.count - 1) + size_t(comp_size(v.comp) * v.n) > bl) return false;
		v.p = bin + off;
		return true;
	};
	auto floats = [&](const View &v, std::vector<float> &o) {
		o.resize(v.count * v.n);
		const int cs = comp_size(v.comp);
		if (v.comp == 5126 && v.stride == size_t(4 * v.n)) { std::memcpy(o.data(), v.p, o.size() * 4); return; }
		for (size_t i = 0; i < v.count; i++) for (int k = 0; k < v.n; k++) o[i * v.n + k] = float(value(v.p + i * v.stride + k * cs, v.comp, v.norm));
	};
	for (const Json &m : J["meshes"].items) {
		if (m["primitives"].items.empty()) continue;
		const Json &p = m["primitives"].items[0], &at = p["attributes"];
		MeshPart q;
		const std::string &name = m["name"].str;
		const size_t cut = name.find("__");
		q.group = name.substr(0, cut);
		q.material = cut == std::string::npos ? "" : name.substr(cut + 2);
		if (q.material.empty() && size_t(p["material"].integer(-1)) < mats.items.size()) q.material = mats.items[p["material"].integer()]["name"].str;
		View v;
		if (!view(at["POSITION"], v) || v.n != 3) return fail("bad POSITION");
		floats(v, q.pos);
		const size_t n = v.count;
		if (view(at["NORMAL"], v) && v.count == n) floats(v, q.nrm);
		if (view(at["TEXCOORD_0"], v) && v.count == n) floats(v, q.uv);
		if (view(at["_FEATURE_ID"], v) && v.count == n) { q.feat.resize(n); for (size_t i = 0; i < n; i++) q.feat[i] = uint32_t(value(v.p + i * v.stride, v.comp, false)); }
		if (!view(p["indices"], v)) return fail("bad indices");
		q.idx.resize(v.count);
		for (size_t i = 0; i < v.count; i++) { q.idx[i] = uint32_t(value(v.p + i * v.stride, v.comp, false)); if (q.idx[i] >= n) return fail("index out of range"); }
		out.push_back(std::move(q));
	}
	return true;
}

} // namespace osmcore
