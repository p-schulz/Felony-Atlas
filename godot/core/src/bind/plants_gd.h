// OsmPlants: meshes of trees and shrubs (view/plants.h).
#pragma once
#include "../view/plants.h"
#include <godot_cpp/classes/array_mesh.hpp>
#include <godot_cpp/classes/ref_counted.hpp>

namespace osmcore {

class OsmPlants : public godot::RefCounted {
	GDCLASS(OsmPlants, godot::RefCounted)
public:
	static godot::Ref<godot::ArrayMesh> mesh(int kind, int seed, bool far);
	static godot::Vector2 size(int kind);      // crown radius, height
protected:
	static void _bind_methods();
};

} // namespace osmcore
