// Reader for the map tiles (tools/lib/glb.mjs): glTF binaries with one primitive per mesh,
// named group__material. Godot's own importer drops the feature ids, and the walk grid needs
// the same triangles, so one reader serves both.
#pragma once
#include "walk_grid.h"
#include <string>

namespace osmcore {

bool read_glb(const uint8_t *data, size_t size, std::vector<MeshPart> &out, std::string *error = nullptr);

} // namespace osmcore
