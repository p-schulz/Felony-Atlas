// Planters of the trees on pavement (scripts/world/plants.gd). COLOR.r: soil. INSTANCE_CUSTOM.x: the
// style of the street: concrete, brick, rusty steel, wood; bowls are pale stone.
shader_type spatial;
render_mode diffuse_lambert;
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
uniform vec3 class_colour = vec3(0.2);
varying flat float v_style;
varying float v_soil;
varying vec3 v_pos;
varying vec3 v_n;
varying vec3 v_own;                        // m along the sides of the planter
varying vec3 v_on;                         // the normal in its own frame

void vertex() {
	v_style = INSTANCE_CUSTOM.x; v_soil = COLOR.r;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_own = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), 1.0, length(MODEL_MATRIX[2].xyz)); v_on = NORMAL;
}
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; ROUGHNESS = 1.0; EMISSION = to_output(class_colour); }
	else {
		vec3 n = normalize(v_n), albedo;
		float rough = 0.9, metal = 0.0;
		vec2 q = abs(v_on.y) > 0.7 ? v_own.xz : vec2(abs(v_on.x) > abs(v_on.z) ? v_own.z : v_own.x, v_own.y);
		float a = texture(wx_noise, v_pos.xz * 0.45 + v_pos.y * 0.3).r, b = texture(wx_noise, q * 1.9 + v_pos.xz * 0.2).r;
		if (v_soil > 0.5) albedo = mix(vec3(0.050, 0.034, 0.022), vec3(0.115, 0.080, 0.050), b) * (0.7 + 0.6 * a);
		else if (v_style > 0.7) albedo = vec3(0.42, 0.40, 0.36) * (0.75 + 0.45 * b);
		else if (v_style > 0.5) {              // planks
			float y = v_own.y / 0.105, f = fract(y), w = fwidth(y);
			albedo = vec3(0.200, 0.120, 0.065) * (0.7 + 0.5 * texture(wx_noise, vec2(q.x * 0.35, floor(y) * 0.37 + q.y * 3.0)).r);
			if (abs(v_on.y) < 0.7) albedo *= mix(1.0, 0.35, (1.0 - smoothstep(0.08, 0.08 + w, f)) * (1.0 - smoothstep(0.3, 0.8, w)));
		} else if (v_style > 0.34) { albedo = mix(vec3(0.150, 0.062, 0.030), vec3(0.330, 0.140, 0.055), smoothstep(0.3, 0.7, 0.5 * a + 0.5 * b)); rough = 0.8; }
		else if (v_style > 0.18) {             // bricks under a stone rim
			vec2 c = vec2(q.x / 0.22, q.y / 0.075); c.x += 0.5 * mod(floor(c.y), 2.0);
			vec2 f = abs(fract(c) - 0.5), w = fwidth(c);
			float joint = max(smoothstep(0.46 - w.x, 0.46, f.x), smoothstep(0.42 - w.y, 0.42, f.y)) * (1.0 - smoothstep(0.4, 0.9, w.y));
			albedo = mix(vec3(0.300, 0.105, 0.066) * (0.7 + 0.6 * wx_hash(floor(c))), vec3(0.30, 0.28, 0.25), joint);
			if (abs(v_on.y) > 0.7) albedo = vec3(0.36, 0.34, 0.31) * (0.8 + 0.4 * b);
		} else albedo = vec3(0.27, 0.27, 0.26) * (0.72 + 0.5 * b);
		// Dirt splashes up from the pavement.
		if (abs(v_on.y) < 0.7) albedo *= mix(0.6, 1.0, smoothstep(0.0, 0.16, v_own.y + 0.08 * a));
		vec2 pw = wx_surface(albedo, rough, metal, n, v_pos, n.y, 0.8, 0.0, 0.0, 0.9, -1.0, 0.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ALBEDO = to_output(albedo);
		ROUGHNESS = rough;
		SKY_LIGHT(hemisphere(n)); EMISSION = to_output(albedo * hemisphere(n) * SKY_PART + wx_reflect(pw, n, normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), v_pos));
	}
}
