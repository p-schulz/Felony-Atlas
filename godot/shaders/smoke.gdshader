// Smoke puffs and the glass of the phone booth: lit, see-through.
shader_type spatial;
render_mode diffuse_lambert, ambient_light_disabled, depth_draw_never, blend_mix, shadows_disabled;
#include "light.gdshaderinc"
uniform vec3 tint = vec3(0.042, 0.039, 0.037);
uniform float opacity = 0.6;
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	ALBEDO = to_output(tint); ROUGHNESS = 1.0; ALPHA = opacity;
	EMISSION = to_output(tint * hemisphere(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz)));
}
