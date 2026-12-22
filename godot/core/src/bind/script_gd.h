// OsmScript: runs the map generator (assets/generator/generator.js, the code of the web
// edition) in an embedded JavaScript engine. Not on the web, where the browser runs it.
#pragma once
#include <atomic>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>

namespace osmcore {

class OsmScript : public godot::RefCounted {
	GDCLASS(OsmScript, godot::RefCounted)
public:
	// Calls felony(command, options, text) and waits for the result: { files: { name: bytes } }
	// or { error }. One engine per call, so any thread may call it. It takes seconds.
	godot::Dictionary run(const godot::String &source, const godot::String &command, const godot::String &options, const godot::PackedByteArray &text);
	void cancel() { stop = true; }
	bool cancelled() const { return stop; }

protected:
	static void _bind_methods();

private:
	std::atomic<bool> stop{ false };
};

} // namespace osmcore
