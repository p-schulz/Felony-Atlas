// The ink look for what moves only (Options > Graphics > Ink look > What moves): one quad over the picture that
// touches the pixels whose stencil says so. Vehicles, people, animals and loose things write it while they are drawn,
// after the city (Materials.MOVING); the furniture of the streets has a pass of its own (mark_city.gdshader).
// It lies below everything transparent: rain, smoke and glows come on top. Explosions draw themselves (particles.gdshader).
shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
stencil_mode read, compare_equal, 1;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float night = 0.0;
uniform float exposure = 1.0;      // of the Environment, and what its curve makes of white
uniform float white = 0.8;
uniform bool glowing = false;
#include "color.gdshaderinc"
// The ink works on the finished picture, and this one is not finished: the ACES curve of the engine, and the way back.
const mat3 RRT = mat3(vec3(0.59719, 0.35458, 0.04823), vec3(0.07600, 0.90834, 0.01566), vec3(0.02840, 0.13383, 0.83777));
const mat3 ODT = mat3(vec3(1.60475, -0.53108, -0.07367), vec3(-0.10208, 1.10813, -0.00605), vec3(-0.00327, -0.07276, 1.07602));
const float KA = 0.0245786, KB = 0.000090537, KC = 0.983729, KD = 0.432951, KE = 0.238081;
vec3 srgb(vec3 c) { return mix(1.055 * pow(max(c, vec3(0.0)), vec3(0.416666667)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308))); }
vec3 unsrgb(vec3 c) { return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045))); }
vec3 seen(vec3 c) {
	// Compatibility has done all of it already; with glow on, only the exposure.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	if (!glowing) return c;
	c = unsrgb(c);
#else
	c *= exposure;
#endif
	c = (min(c, vec3(64.0)) * 1.8) * RRT;
	c = ((c * (c + KA) - KB) / (c * (KC * c + KD) + KE)) * ODT / white;
	return srgb(clamp(c, 0.0, 1.0));
}
vec3 unseen(vec3 c) {
	vec3 y = clamp((unsrgb(c) * white) * inverse(ODT), 0.0, 0.97), a = 1.0 - y * KC, b = KA - y * KD;
	c = (-b + sqrt(max(b * b + 4.0 * a * (KB + y * KE), 0.0))) / (2.0 * a);
	return max(c * inverse(RRT), 0.0) / (exposure * 1.8);
}
// By its own name, not the parameter: with glow the engine keeps the picture at a fraction of its brightness, and makes up for it only there.
#define INK_TAP(s, p) seen(textureLod(screen, p, 0.0).rgb)
#include "ink.gdshaderinc"
void vertex() { POSITION = vec4(VERTEX.xz * 2.0, 0.5, 1.0); }
void fragment() {
	ALBEDO = to_output(unseen(inked(screen, SCREEN_UV, 1.0 / VIEWPORT_SIZE, night)));
	ALPHA = ink;
}
