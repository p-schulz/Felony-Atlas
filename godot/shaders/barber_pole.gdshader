shader_type spatial;
// The pole of a barber: stripes that climb for ever.
render_mode diffuse_lambert;
#include "light.gdshaderinc"
uniform vec3 class_colour = vec3(1.0);
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	if (!IN_SHADOW_PASS && (cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6) || peek_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 0.1))) discard;
	float up = at.y * 3.0 - atan(at.z, at.x) / TAU - TIME * 0.35;
	float s = fract(up), w = fwidth(at.y) * 3.0 + 0.01;
	vec3 c = vec3(0.93, 0.92, 0.88);
	c = mix(c, vec3(0.62, 0.03, 0.04), smoothstep(0.0, w, s) * smoothstep(0.27 + w, 0.27, s));
	c = mix(c, vec3(0.03, 0.09, 0.42), smoothstep(0.5, 0.5 + w, s) * smoothstep(0.77 + w, 0.77, s));
	float cap = step(0.4, abs(at.y));       // the ends are metal
	c = mix(c, vec3(0.45, 0.46, 0.48), cap);
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(class_colour); }
	else {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		ALBEDO = to_output(c); ROUGHNESS = mix(0.15, 0.3, cap);
		SKY_LIGHT(hemisphere(n)); EMISSION = to_output(c * hemisphere(n) * SKY_PART + c * (1.0 - cap) * lx_night * 0.8);
	}
}
