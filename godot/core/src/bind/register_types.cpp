#include "plants_gd.h"
#include "generator_gd.h"
#include "loose_gd.h"
#include "rooms_gd.h"
#include "traffic_gd.h"
#include "feed_gd.h"
#include <gdextension_interface.h>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

static void init(ModuleInitializationLevel level) {
	if (level != MODULE_INITIALIZATION_LEVEL_SCENE) return;
	GDREGISTER_CLASS(osmcore::CarBody);
	GDREGISTER_CLASS(osmcore::PedBody);
	GDREGISTER_CLASS(osmcore::CarSet);
	GDREGISTER_CLASS(osmcore::OsmMap);
	GDREGISTER_CLASS(osmcore::OsmTraffic);
	GDREGISTER_CLASS(osmcore::OsmAgentView);
	GDREGISTER_CLASS(osmcore::OsmFeed);
	GDREGISTER_CLASS(osmcore::OsmGhosts);
	GDREGISTER_CLASS(osmcore::OsmLoose);
	GDREGISTER_CLASS(osmcore::OsmPlants);
	GDREGISTER_CLASS(osmcore::OsmRooms);
	GDREGISTER_CLASS(osmcore::OsmGenerator);
}
static void done(ModuleInitializationLevel) {}

extern "C" GDExtensionBool GDE_EXPORT osmcore_init(GDExtensionInterfaceGetProcAddress get_proc, GDExtensionClassLibraryPtr library, GDExtensionInitialization *r) {
	GDExtensionBinding::InitObject o(get_proc, library, r);
	o.register_initializer(init);
	o.register_terminator(done);
	o.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return o.init();
}
