// The static world. One shader for all materials of a render pass: CUSTOM0 of a vertex holds
// the material index (r, b) and the class index (g); the look of a material is one row of
// `looks` (see scripts/world/materials.gd for the columns).
#include "light.gdshaderinc"
#include "weather.gdshaderinc"

uniform sampler2D looks : filter_nearest, repeat_disable;
uniform sampler2D classes : filter_nearest, repeat_disable;
uniform sampler2DArray big : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray small : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

varying flat vec4 v_mode;     // map (0 none, 1 big, 2 small, 3 atlas), layer, glow (0 none, 1 map, 2 big, 3 small, 4 flat), glow layer
varying flat vec4 v_albedo;   // colour, roughness
varying flat vec4 v_wet;      // k, puddle, bias, snow
varying flat vec4 v_glow;     // colour x strength, track
varying flat vec2 v_misc;     // metal, unit
varying vec4 v_pos;           // world position, how far the face looks up

void vertex() {
	int m = int(CUSTOM0.r * 255.0 + 0.5) + 256 * int(CUSTOM0.b * 255.0 + 0.5);
	v_mode = texelFetch(looks, ivec2(0, m), 0);
	v_albedo = texelFetch(looks, ivec2(1, m), 0);
	v_wet = texelFetch(looks, ivec2(2, m), 0);
	vec4 a = texelFetch(looks, ivec2(3, m), 0);            // glow by day, more at night, metal, track
	vec4 b = texelFetch(looks, ivec2(4, m), 0);            // glow colour, flags: 1 unit, 2 lift, 4 spin
	int flags = int(b.a + 0.5);
	v_glow = vec4(b.rgb * (a.x + a.y * lx_night), a.w);
	v_misc = vec2(a.z, float(flags & 1));
	if ((flags & 4) != 0) {
		float t = wx_time * 7.0, c = cos(t), s = sin(t);
		vec2 q = UV - 0.5;
		UV = vec2(q.x * c - q.y * s, q.x * s + q.y * c) + 0.5;
	}
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Decals sit a little closer to the eye than what they lie on.
	if ((flags & 2) != 0) VERTEX += normalize(CAMERA_POSITION_WORLD - world) * 0.035;
	v_pos = vec4(world, normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
	if (lx_semantic > 0.5) v_albedo.rgb = texelFetch(classes, ivec2(int(CUSTOM0.g * 255.0 + 0.5), 0), 0).rgb;
}

vec4 look_up(float map, float layer, vec2 uv, vec2 dx, vec2 dy) {
	if (map < 0.5) return vec4(1.0);
	if (map < 1.5) return textureGrad(big, vec3(uv, layer), dx, dy);
	if (map < 2.5) return textureGrad(small, vec3(uv, layer), dx, dy);
	return textureGrad(signs, uv, dx, dy);
}

void fragment() {
	vec2 uv = UV, dx = dFdx(UV), dy = dFdy(UV);
	if (v_misc.y > 0.5 && v_mode.x < 2.5) uv = clamp(uv, vec2(0.004), vec2(0.996));
	vec4 t = look_up(v_mode.x, v_mode.y, uv, dx, dy);
	t.rgb = to_linear(t.rgb);
#ifdef CUT
	if (t.a < 0.5) discard;
#endif
#ifdef BLEND
	ALPHA = t.a;
#endif
	if (lx_semantic > 0.5) {
#ifdef BLEND
		if (t.a < 0.5) discard;
		ALPHA = 1.0;
#endif
		ALBEDO = vec3(0.0); SPECULAR = 0.0; ROUGHNESS = 1.0;
		EMISSION = to_output(v_albedo.rgb);
	} else {
		vec3 albedo = v_albedo.rgb * t.rgb, n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float rough = v_albedo.a, metal = v_misc.x;
		vec2 pw = wx_surface(albedo, rough, metal, n, v_pos.xyz, v_pos.w, v_wet.x, v_wet.y, v_wet.z, v_wet.w, v_glow.a);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ALBEDO = to_output(albedo);
		ROUGHNESS = rough;
		METALLIC = metal;
		vec3 glow = albedo * (1.0 - metal) * hemisphere(n) + wx_reflect(pw, n, normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), v_pos.xyz);
		if (v_mode.z > 0.5) {
			vec3 g = v_glow.rgb;
			if (v_mode.z < 1.5) g *= t.rgb;
			else if (v_mode.z < 3.5) g *= to_linear(look_up(v_mode.z - 1.0, v_mode.w, uv, dx, dy).rgb);
			glow += g;
		}
		EMISSION = to_output(glow);
	}
}
