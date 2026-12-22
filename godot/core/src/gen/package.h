#pragma once
#include "gen.h"
#include "mapmaker.h"

namespace osmcore::gen {
// The files of a map package, the manifest first. Formats: docs/map-package.md.
std::vector<MapFile> package_files(const Gen &g, const Traffic &t, const MapSpec &m, bool terrain);
}
