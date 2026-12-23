// The beam of a searchlight in the air: a cone from the lamp (UV.y 0) to the ground (1).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "color.gdshaderinc"
uniform float strength = 0.0;
void fragment() {
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = to_output(vec3(0.8, 0.9, 1.0));
	ALPHA = strength * rim * rim * (0.05 + 0.22 * (1.0 - UV.y) * (1.0 - UV.y));
}
