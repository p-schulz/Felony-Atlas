// The beam of a searchlight against the sky (scripts/world/searchlights.gd): a cone from the lamp (UV.y 0) upwards (1).
// It fades on its way up, and where the camera comes near it, so that nobody is dazzled from inside.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "color.gdshaderinc"
uniform float strength = 0.0;
uniform vec3 tint = vec3(1.0, 0.86, 0.66);
void fragment() {
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW))), up = 1.0 - UV.y;
	float body = 0.45 * smoothstep(0.0, 0.25, rim) + 0.55 * smoothstep(0.55, 0.85, rim);      // a pale beam with a bright core, as with a brush
	ALBEDO = to_output(tint);
	ALPHA = strength * body * (0.10 + 0.34 * up * up) * smoothstep(0.0, 0.12, up) * smoothstep(12.0, 70.0, -VERTEX.z);
}
