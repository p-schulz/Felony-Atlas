// Weapons and things in hands: one sheet for all, the instance colour tints.
shader_type spatial;
render_mode diffuse_lambert;
stencil_mode write, compare_always, 1;      // it moves: ink_things.gdshader
#include "light.gdshaderinc"
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap, repeat_disable;       // normal x, y, roughness, metal
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define PALER(c) pow(c, vec3(1.25))
const float SHINE = 0.8;
#else
#define PALER(c) (c * 1.5 + 0.004)
const float SHINE = 0.45;
#endif
varying float v_open;

void vertex() { v_open = UV2.x; }
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(COLOR.rgb); }
	else {
		vec4 q = texture(relief, UV);
		vec2 b = (q.xy * 2.0 - 1.0) * (FRONT_FACING ? 1.0 : -1.0);
		vec3 bent = normalize(TANGENT * b.x + BINORMAL * b.y + NORMAL * sqrt(max(1.0 - dot(b, b), 0.05)));
		NORMAL = bent;
		vec3 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, n = normalize((INV_VIEW_MATRIX * vec4(bent, 0.0)).xyz);
		// Scanned colours are paler than what the rest of the city is painted with; the full renderer has no sky to show in metal indoors.
		vec3 albedo = PALER(texture(map, UV).rgb) * COLOR.rgb * mix(0.35, 1.0, v_open);
		ALBEDO = to_output(albedo); ROUGHNESS = q.z; METALLIC = q.w * SHINE;
		SKY_LIGHT(light_in(n, at)); EMISSION = to_output(albedo * (1.0 - 0.6 * q.w) * light_in(n, at) * v_open * SKY_PART);
	}
}
