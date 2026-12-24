// Light that shows in mist and dust: a cone from the lamp (UV.y 0) outward (1).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "color.gdshaderinc"
#include "cut.gdshaderinc"
uniform float strength = 0.0;
uniform vec3 tint = vec3(1.0);
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	// Thick in the middle, nothing at the rim, thinner the further from the lamp.
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW))), y = clamp(UV.y * 2.0, 0.0, 1.0);
	ALBEDO = to_output(tint * COLOR.rgb);
	ALPHA = strength * pow(rim, 2.5) * (1.0 - y) * (0.25 + 0.75 * (1.0 - y));
}
