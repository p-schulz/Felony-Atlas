// Wheels of vehicles.glb: UV2.x 0 rubber, 1 rim, 2 what is dark behind it, 3 the brake, 4 a white wall. CUSTOM.x: the finish of the rim.
shader_type spatial;
render_mode diffuse_lambert;
stencil_mode write, compare_always, 1;      // it moves: ink_things.gdshader
#include "light.gdshaderinc"
#include "scaled.gdshaderinc"
varying flat vec3 v_rim;
varying vec4 v_at;
void vertex() {
	float k = INSTANCE_CUSTOM.x;
	v_rim = k < 0.5 ? vec3(0.42, 0.43, 0.45) : k < 1.5 ? vec3(0.06, 0.062, 0.068) : k < 2.5 ? vec3(0.3, 0.31, 0.33) : vec3(0.62, 0.62, 0.6);
	v_at = vec4(VERTEX, UV2.x);
	NORMAL = unstretched(NORMAL, MODEL_MATRIX);
}
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(COLOR.rgb); }
	else {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), albedo;
		float metal = 0.0, r = 0.9;
		if (v_at.w < 0.5) {
			// Rubber: grooves across the tread, a scuffed wall.
			float q = length(v_at.xy), turn = atan(v_at.y, v_at.x) / TAU, groove = step(0.488, q) * max(step(0.72, fract(turn * 44.0 + abs(v_at.z) * 1.5)), step(abs(abs(v_at.z) - 0.12), 0.025));
			albedo = mix(vec3(0.022, 0.022, 0.024), vec3(0.006), groove) + 0.012 * step(abs(q - 0.44), 0.006);
		} else if (v_at.w < 1.5) {
			// A dish of steel: darker where it is deep, with holes round it. Spokes lie further out than that.
			float q = length(v_at.xy), turn = atan(v_at.y, v_at.x) / TAU;
			albedo = v_rim * (q < 0.33 ? mix(0.42, 1.0, smoothstep(0.18, 0.36, v_at.z)) : 1.0);
			if (v_at.z < 0.26 && length(vec2(q - 0.238, (fract(turn * 10.0) - 0.5) * 0.15)) < 0.024) albedo = vec3(0.01);
			metal = 0.35; r = 0.35;
		}
		else if (v_at.w > 3.5) { albedo = vec3(0.42, 0.39, 0.33); r = 0.7; }      // a white wall
		else if (v_at.w < 2.5) albedo = vec3(0.012);
		else { float q = length(v_at.xy); albedo = q < 0.302 && v_at.z < 0.09 ? vec3(0.16, 0.155, 0.15) * (0.85 + 0.3 * step(0.5, fract(q * 90.0))) : vec3(0.05); metal = 0.3; r = 0.5; }
		albedo *= COLOR.rgb;
		ALBEDO = to_output(albedo); ROUGHNESS = r; METALLIC = metal;
		SKY_LIGHT(light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)); EMISSION = to_output(albedo * light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * (1.0 + metal) * SKY_PART);
	}
}
