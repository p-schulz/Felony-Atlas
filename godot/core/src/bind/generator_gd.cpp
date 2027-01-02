#include "generator_gd.h"
#include <cstring>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>

using namespace godot;

namespace osmcore {
namespace {
String text_of(const std::string &s) { return String::utf8(s.data(), int64_t(s.size())); }
std::string string_of(const Variant &v) { if (v.get_type() == Variant::NIL) return ""; const CharString c = String(v).utf8(); return std::string(c.get_data(), size_t(c.length())); }
std::string_view view_of(const PackedByteArray &b) { return { reinterpret_cast<const char *>(b.ptr()), size_t(b.size()) }; }
MapSpec spec_of(const Dictionary &d) {
	MapSpec m;
	m.lat = d["lat"]; m.lon = d["lon"]; m.half = d["half"];
	m.country = string_of(d.get("country", Variant())); m.name = string_of(d.get("name", "")); m.title = string_of(d.get("title", ""));
	m.has_buildings = bool(d.get("has_buildings", false));
	m.smooth_segment = d.get("smooth", -1.0);
	m.era = string_of(d.get("era", "")); m.region = string_of(d.get("region", ""));
	m.twin_lamps = d.get("twin_lamps", 0.0); m.kiosks = d.get("kiosks", 0.0);
	m.towers = d.get("towers", 0.0); m.bridges = d.get("bridges", 0.0); m.towers_to = d.get("towers_to", 200.0); m.raise = d.get("raise", 0.0); m.raise_by = d.get("raise_by", 0.0); m.pipes = d.get("pipes", 0.0); m.screens = d.get("screens", 0.0); m.strips = d.get("strips", 0.0); m.skyways = d.get("skyways", 0.0);
	m.more_stairs = d.get("more_stairs", -1);
	m.earthworks = d.get("earthworks", -1);
	m.ridged_roofs = d.get("ridged_roofs", -1);
	m.core_houses = d.get("core_houses", -1);
	m.rail_tunnels = d.get("rail_tunnels", -1);
	m.road_tunnels = d.get("road_tunnels", -1);
	m.joined_buildings = d.get("joined_buildings", -1);
	m.curbstones = d.get("curbstones", -1); m.adverts = d.get("adverts", -1); m.hydrants = d.get("hydrants", -1); m.street_objects = d.get("street_objects", -1); m.scenery = d.get("scenery", -1); m.works = d.get("works", -1); m.sites = d.get("sites", -1); m.road_boards = d.get("road_boards", -1); m.guard_rails = d.get("guard_rails", -1); m.turn_lanes = d.get("turn_lanes", -1); m.highways = d.get("highways", -1); m.subways = d.get("subways", -1); m.churches = d.get("churches", -1); m.merged_junctions = d.get("merged_junctions", -1); m.clean_streets = d.get("clean_streets", -1); m.lifts = d.get("lifts", -1); m.building_tags = d.get("building_tags", -1);
	return m;
}
} // namespace

Dictionary OsmGenerator::plan(const Dictionary &place) const {
	std::string query;
	std::vector<std::string> urls;
	const std::string e = map_plan(spec_of(place), query, urls);
	Dictionary r;
	if (!e.empty()) { r["error"] = text_of(e); return r; }
	PackedStringArray t;
	for (const std::string &u : urls) t.push_back(text_of(u));
	r["query"] = text_of(query); r["tiles"] = t;
	return r;
}
Dictionary OsmGenerator::extent(const PackedByteArray &text) const {
	MapSpec m;
	const std::string e = map_extent(view_of(text), m);
	Dictionary r;
	if (!e.empty()) { r["error"] = text_of(e); return r; }
	r["lat"] = m.lat; r["lon"] = m.lon; r["half"] = m.half;
	r["country"] = m.country.empty() ? Variant() : Variant(text_of(m.country));
	return r;
}
void OsmGenerator::begin(const Dictionary &place, const PackedByteArray &text, const Dictionary &tiles) {
	job.reset();
	stop = false;
	data = text;
	images.clear();
	const Array urls = tiles.keys();
	for (int64_t i = 0; i < urls.size(); i++) images.push_back({ string_of(urls[i]), tiles[urls[i]] });
	MapJob::Tile tile;
	if (!images.empty()) tile = [this](const std::string &url) -> const uint8_t * {
		for (const auto &t : images) if (t.first == url && t.second.size() >= 256 * 256 * 3) return t.second.ptr();
		return nullptr;
	};
	job = std::make_unique<MapJob>(spec_of(place), view_of(data), std::move(tile), &stop);
	name = job->stage();
}
bool OsmGenerator::step() {
	if (!job) return false;
	const bool more = job->step();
	name = job->stage();
	return more;
}
Dictionary OsmGenerator::take() {
	Dictionary r;
	if (!job || !job->error.empty()) { r["error"] = job ? text_of(job->error) : String("nothing to do"); job.reset(); return r; }
	Dictionary files;
	for (MapFile &f : job->files) {
		PackedByteArray b;
		b.resize(int64_t(f.data.size()));
		std::memcpy(b.ptrw(), f.data.data(), f.data.size());
		files[text_of(f.name)] = b;
		std::string().swap(f.data);
	}
	r["files"] = files;
	job.reset(); images.clear(); data = PackedByteArray();
	return r;
}
void OsmGenerator::_bind_methods() {
	ClassDB::bind_method(D_METHOD("plan", "place"), &OsmGenerator::plan);
	ClassDB::bind_method(D_METHOD("extent", "text"), &OsmGenerator::extent);
	ClassDB::bind_method(D_METHOD("begin", "place", "text", "tiles"), &OsmGenerator::begin);
	ClassDB::bind_method(D_METHOD("step"), &OsmGenerator::step);
	ClassDB::bind_method(D_METHOD("stage"), &OsmGenerator::stage);
	ClassDB::bind_method(D_METHOD("take"), &OsmGenerator::take);
	ClassDB::bind_method(D_METHOD("cancel"), &OsmGenerator::cancel);
}

} // namespace osmcore
