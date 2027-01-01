class_name Graphics
## The settings that belong to the machine and not to the city: window, frame rate, resolution, edges,
## shadow maps. And sets of settings that go together (PRESETS); rain and snow are in none of them.

const PRESETS := {
	"low": { "shadows": false, "traffic_shadows": false, "mirrors": false, "cloud_shadows": false, "contact": false, "glow": false, "textures": "plain", "lighting": "near", "msaa": 0, "scale3d": 75, "view": 50, "objects": 50, "detail": "low", "shadow_size": 2048 },
	"medium": { "shadows": true, "traffic_shadows": false, "mirrors": false, "cloud_shadows": false, "contact": false, "glow": true, "textures": "plain", "lighting": "near", "msaa": 1, "scale3d": 100, "view": 75, "objects": 75, "detail": "medium", "shadow_size": 2048 },
	"high": { "shadows": true, "room_shadows": true, "traffic_shadows": false, "mirrors": true, "cloud_shadows": true, "contact": true, "glow": true, "textures": "fine", "lighting": "full", "msaa": 2, "scale3d": 100, "view": 100, "objects": 100, "detail": "high", "shadow_size": 4096 },
	"ultra": { "shadows": true, "room_shadows": true, "traffic_shadows": true, "mirrors": true, "cloud_shadows": true, "contact": true, "glow": true, "textures": "fine", "lighting": "full", "msaa": 3, "scale3d": 100, "view": 150, "objects": 150, "detail": "ultra", "shadow_size": 8192 } }
const KEYS: Array[String] = ["detail", "vsync", "fps", "scale3d", "msaa", "shadow_size", "fullscreen"]

## The set in use, "" for a mixture of one's own.
static func preset() -> String:
	for p: String in PRESETS: if PRESETS[p].keys().all(func(k: String) -> bool: return Settings.get_value(k) == PRESETS[p][k]): return p
	return ""
static func choose(p: String) -> void: for k: String in PRESETS[p]: Settings.put(k, PRESETS[p][k])

static func apply(w: Window, key := "") -> void:
	var on := func(k: String) -> bool: return key in ["", k]
	var plain := RenderingServer.get_current_rendering_method() != "forward_plus"
	if on.call("scale3d"):
		var s: float = Settings.get_value("scale3d") / 100.0
		w.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if s < 1.0 and not plain else Viewport.SCALING_3D_MODE_BILINEAR
		w.scaling_3d_scale = s
	if on.call("detail"): w.mesh_lod_threshold = 1.5 / Settings.detail_scale()      # pixels a tile's things may be off
	if on.call("msaa"): w.msaa_3d = Settings.get_value("msaa") as Viewport.MSAA
	if on.call("shadow_size"):
		var n: int = Settings.get_value("shadow_size")
		RenderingServer.directional_shadow_atlas_set_size(n, true)
	if DisplayServer.get_name() == "headless": return
	if on.call("vsync"): DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if Settings.get_value("vsync") else DisplayServer.VSYNC_DISABLED)
	if on.call("fps"): Engine.max_fps = Settings.get_value("fps")
	if on.call("fullscreen") and not OS.has_feature("mobile"):
		var full: bool = Settings.get_value("fullscreen")
		if full != (w.mode == Window.MODE_FULLSCREEN): w.mode = Window.MODE_FULLSCREEN if full else Window.MODE_WINDOWED
