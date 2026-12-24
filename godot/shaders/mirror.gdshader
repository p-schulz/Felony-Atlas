// What stands behind a wet street, drawn out towards the eye: one quad over the picture that looks for
// smooth ground (normals and roughness of the frame) and follows the mirrored ray through the depth.
// Forward+ only. It lies below everything transparent, so rain and glows come on top.
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float strength = 1.0;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normals : hint_normal_roughness_texture, filter_nearest, repeat_disable;
#endif
void vertex() { POSITION = vec4(VERTEX.xz * 2.0, 0.5, 1.0); }
void fragment() {
	ALBEDO = vec3(0.0); ALPHA = 0.0;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	float d0 = textureLod(depths, SCREEN_UV, 0.0).r;
	vec4 q = textureLod(normals, SCREEN_UV, 0.0);
	vec3 n = normalize(q.xyz * 2.0 - 1.0);
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y, smooth_ = 1.0 - smoothstep(0.22, 0.62, q.a), k = smooth_ * smoothstep(0.75, 0.95, up) * strength;
	if (k < 0.01 || d0 <= 0.0) discard;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d0, 1.0);
	vec3 p = v.xyz / v.w, eye = normalize(p), r = reflect(eye, n);
	float jit = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))), t = 0.25 + 0.35 * jit, far = 0.0;
	vec3 got = vec3(0.0); float hit = 0.0;
	for (int i = 0; i < 26; i++) {
		float len = 0.35 + t * 0.17;
		t += len;
		vec3 s = p + r * t;
		vec4 c = PROJECTION_MATRIX * vec4(s, 1.0);
		vec2 uv = c.xy / c.w * 0.5 + 0.5;
		if (c.w <= 0.0 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) break;
		vec4 w = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, textureLod(depths, uv, 0.0).r, 1.0);
		float behind = w.z / w.w - s.z;                    // > 0: the ray is behind what is seen there
		if (behind > 0.0 && behind < len * 1.6 + 0.6) {
			vec2 rim = smoothstep(vec2(0.0), vec2(0.08), uv) * smoothstep(vec2(0.0), vec2(0.08), 1.0 - uv);
			got = textureLod(screen, uv, clamp(1.0 + q.a * 6.0 + t * 0.06, 0.0, 6.0)).rgb; hit = rim.x * rim.y * (1.0 - smoothstep(22.0, 40.0, t));
			break;
		}
	}
	float fres = 0.16 + 0.84 * pow(1.0 - clamp(dot(n, -eye), 0.0, 1.0), 4.0);
	// Bright things carry further than fronts in the dark.
	float l = dot(got, vec3(0.3, 0.6, 0.1));
	ALBEDO = min(got * (0.7 + 1.5 * smoothstep(0.1, 0.9, l)), vec3(4.0)) * fres;
	ALPHA = clamp(k * hit, 0.0, 1.0);
#endif
}
