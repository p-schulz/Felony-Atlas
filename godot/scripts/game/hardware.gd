class_name Hardware
## The machine, and which preset one would expect of it. A guess from names and numbers: Benchmark.tune
## starts there and measures. A first start on a desktop uses it as it is.

static func facts() -> Dictionary:
	var v := Engine.get_version_info()
	return { "system": "%s %s" % [OS.get_name(), OS.get_version()], "model": OS.get_model_name(), "processor": OS.get_processor_name(), "cores": OS.get_processor_count(), "memory_gb": snappedf(memory_gb(), 0.1),
		"graphics": RenderingServer.get_video_adapter_name(), "vendor": RenderingServer.get_video_adapter_vendor(), "api": RenderingServer.get_video_adapter_api_version(), "type": RenderingServer.get_video_adapter_type(),
		"renderer": RenderingServer.get_current_rendering_method(), "driver": RenderingServer.get_current_rendering_driver_name(), "screen": "%d x %d" % [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y], "refresh": roundi(Benchmark.refresh_rate()), "godot": v.string, "debug": OS.is_debug_build() }
static func memory_gb() -> float: return OS.get_memory_info().physical / 1073741824.0
static func guess() -> String:
	var px := DisplayServer.screen_get_size()
	return rate(RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_type(), OS.get_processor_count(), memory_gb(), float(px.x * px.y) / 1e6, Settings.light)
## Without having measured: nothing above high.
static func first() -> String:
	var p := guess()
	return "high" if p == "ultra" else p
## type: RenderingDevice.DeviceType; mega: millions of pixels on the screen.
static func rate(card: String, type: int, cores: int, gb: float, mega: float, phone: bool) -> String:
	var n := card.to_lower()
	var has := func(l: Array) -> bool: return l.any(func(s: String) -> bool: return n.contains(s))
	if type == RenderingDevice.DEVICE_TYPE_CPU or has.call(["llvmpipe", "swiftshader", "softpipe", "basic render"]): return "low"
	if phone: return "medium" if cores >= 8 and gb >= 7.0 else "low"
	var points := 2                # low, medium, high, ultra
	if has.call(["apple m"]): points = 2
	elif has.call(["rtx 40", "rtx 50", "rtx 3080", "rtx 3090", "rx 79", "rx 90", "rx 6800", "rx 6900"]): points = 3
	elif type == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or has.call(["intel", "iris", "uhd graphics", "vega 8", "radeon graphics", "radeon(tm) graphics"]) and not has.call(["arc"]): points = 1
	elif has.call(["gtx 6", "gtx 7", "gtx 9", "gt 7", "gt 10", "mx1", "mx2", "mx3", "mx4", "rx 4", "rx 5", "r9 ", "r7 "]) and not has.call(["rx 5600", "rx 5700"]): points = 1
	if cores < 4 or gb > 0.0 and gb < 6.0: points -= 1
	if mega > 7.0 and points in [1, 2] and not has.call(["max", "ultra"]): points -= 1          # 4K
	return Graphics.PRESETS.keys()[clampi(points, 0, 3)]
