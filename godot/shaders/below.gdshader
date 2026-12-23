// Tunnels and sewers (core/src/world/below.cpp). COLOR: r light of the lamps, g what it is
// (0 floor, .5 wall, .75 rail, 1 sleeper), b distance to the wall / 8 m.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "light.gdshaderinc"
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float sewer = 0.0;
uniform vec4 beam = vec4(0.0);     // the headlight of a train: x, z, brightness
varying vec3 v_pos;
varying vec3 v_n;

void vertex() { v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_n = NORMAL; }
void fragment() {
	float light = COLOR.r * 1.9, kind = COLOR.g, edge = COLOR.b * 8.0;
	float along = abs(v_n.x) > abs(v_n.z) ? v_pos.z : v_pos.x, up = v_pos.y + 60.0;
	vec2 at = kind > 0.4 && kind < 0.6 ? vec2(along, up) : v_pos.xz;
	float n1 = texture(noise, at * 0.11).r, n2 = texture(noise, at * 0.9).r;
	vec3 c;
	if (kind < 0.2) {
		// Slabs, darker towards the middle where the tracks are; a gutter in a sewer.
		vec2 g = abs(fract(at / 1.2) - 0.5);
		float seam = smoothstep(0.485, 0.497, max(g.x, g.y));
		c = mix(vec3(0.4, 0.38, 0.34), vec3(0.2, 0.19, 0.18), n1) * (0.75 + 0.5 * n2) * (1.0 - 0.5 * seam);
		float water = sewer * smoothstep(0.95, 1.15, edge);
		vec2 w = at * 0.35 + vec2(TIME * 0.05, TIME * 0.04);
		float ripple = texture(noise, w).r * texture(noise, w * 1.9 - TIME * 0.03).r;
		c = mix(c, vec3(0.02, 0.05, 0.035) + vec3(0.25, 0.3, 0.2) * smoothstep(0.3, 0.55, ripple), water);
		c *= 0.55 + 0.45 * smoothstep(0.0, 0.7, edge);
	} else if (kind < 0.6) {
		// Tiles with a coloured band; bricks in a sewer. Dirt runs down from the top.
		vec2 size = mix(vec2(0.3, 0.3), vec2(0.5, 0.16), sewer);
		vec2 t = at / size;
		t.x += sewer * 0.5 * mod(floor(t.y), 2.0);
		vec2 g = abs(fract(t) - 0.5) * size;
		float seam = smoothstep(-0.012, -0.004, max(g.x - size.x * 0.5, g.y - size.y * 0.5));
		float one = fract(sin(dot(floor(t), vec2(12.99, 78.2))) * 43758.5);
		vec3 tile = mix(vec3(0.5, 0.48, 0.4), vec3(0.06, 0.2, 0.34), step(1.5, up) * step(up, 1.8));
		c = mix(tile, vec3(0.19, 0.085, 0.05), sewer) * (0.8 + 0.35 * one);
		c = mix(c, vec3(0.05), seam * 0.7) * mix(1.0, 0.45, smoothstep(0.45, 0.75, texture(noise, vec2(along * 0.23, up * 0.04)).r)) * (0.5 + 0.5 * smoothstep(0.0, 0.9, up));
	} else c = kind < 0.9 ? vec3(0.42, 0.4, 0.38) * (0.7 + 0.4 * n2) : vec3(0.09, 0.07, 0.055) * (0.6 + 0.8 * n2);
	vec3 lit = mix(vec3(1.0, 0.86, 0.6), vec3(0.75, 0.9, 0.7), sewer) * light;
	vec2 d = v_pos.xz - beam.xy;
	lit += vec3(1.0, 0.95, 0.8) * beam.z / (1.0 + dot(d, d) * 0.02);
	ALBEDO = to_output(lx_semantic > 0.5 ? vec3(0.2) : c * lit);
}
