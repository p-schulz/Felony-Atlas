#include "plants_gd.h"
#include <cstring>

using namespace godot;

namespace osmcore {

Ref<ArrayMesh> OsmPlants::mesh(int kind, int seed, bool far) {
	Ref<ArrayMesh> m;
	ERR_FAIL_INDEX_V(kind, int(PLANT_KINDS), m);
	const PlantMesh p = plant(kind, seed, far);
	const int64_t n = int64_t(p.pos.size() / 3);
	PackedVector3Array v, nrm; PackedVector2Array uv; PackedColorArray c; PackedInt32Array idx;
	v.resize(n); nrm.resize(n); uv.resize(n); c.resize(n); idx.resize(int64_t(p.idx.size()));
	for (int64_t i = 0; i < n; i++) {
		v[i] = Vector3(p.pos[i * 3], p.pos[i * 3 + 1], p.pos[i * 3 + 2]); nrm[i] = Vector3(p.nrm[i * 3], p.nrm[i * 3 + 1], p.nrm[i * 3 + 2]);
		uv[i] = Vector2(p.uv[i * 2], p.uv[i * 2 + 1]); c[i] = Color(p.col[i * 4], p.col[i * 4 + 1], p.col[i * 4 + 2], p.col[i * 4 + 3]);
	}
	std::memcpy(idx.ptrw(), p.idx.data(), p.idx.size() * sizeof(int));
	Array a;
	a.resize(Mesh::ARRAY_MAX);
	a[Mesh::ARRAY_VERTEX] = v; a[Mesh::ARRAY_NORMAL] = nrm; a[Mesh::ARRAY_TEX_UV] = uv; a[Mesh::ARRAY_COLOR] = c; a[Mesh::ARRAY_INDEX] = idx;
	m.instantiate();
	m->add_surface_from_arrays(Mesh::PRIMITIVE_TRIANGLES, a);
	return m;
}
Vector2 OsmPlants::size(int kind) { ERR_FAIL_INDEX_V(kind, int(PLANT_KINDS), Vector2()); double H, R; plant_size(kind, H, R); return Vector2(float(R), float(H)); }

void OsmPlants::_bind_methods() {
	ClassDB::bind_static_method("OsmPlants", D_METHOD("mesh", "kind", "seed", "far"), &OsmPlants::mesh);
	ClassDB::bind_static_method("OsmPlants", D_METHOD("size", "kind"), &OsmPlants::size);
}

} // namespace osmcore
