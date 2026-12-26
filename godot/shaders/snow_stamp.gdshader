// What presses into the snow, drawn from above onto the map of tracks (scripts/world/snow_tracks.gd).
// Red: how deep, green: how much was pushed up beside it. COLOR: kind / 8, strength, seed.
shader_type canvas_item;
render_mode unshaded, blend_mix;
varying flat vec4 v_k;
void vertex() { v_k = COLOR; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float lumps(vec2 p) { vec2 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	int kind = int(v_k.r * 8.0 + 0.5);
	vec2 q = UV * 2.0 - 1.0;
	float in_ = 0.0, rim = 0.0;
	if (kind == 0) { in_ = 0.0; rim = 0.0; }
	else if (kind == 1) {            // a shoe: ball and heel
		float d = min(length((q - vec2(0.0, 0.3)) / vec2(0.62, 0.5)), length((q + vec2(0.0, 0.5)) / vec2(0.5, 0.34)));
		in_ = 1.0 - smoothstep(0.8, 1.1, d); rim = (1.0 - smoothstep(1.15, 1.7, d)) * (1.0 - in_);
	} else if (kind == 2) {          // a tyre; UV.y runs in metres
		float x = abs(q.x);
		in_ = (1.0 - smoothstep(0.6, 0.76, x)) * (0.82 + 0.18 * step(0.45, fract(UV.y * 4.0 + x * 0.8)));
		rim = smoothstep(0.68, 0.8, x) * (1.0 - smoothstep(0.84, 1.0, x)) * (0.55 + 0.45 * lumps(vec2(q.x * 2.0, UV.y * 5.0)));
	} else {                         // 3 somebody lay here, 4 something blew up
		float d = length(q) + (lumps(q * 3.0 + v_k.b * 40.0) - 0.5) * 0.45;
		in_ = 1.0 - smoothstep(kind == 4 ? 0.35 : 0.5, 0.75, d); rim = (1.0 - smoothstep(0.75, 1.0, d)) * smoothstep(0.5, 0.75, d);
		rim *= 1.0 - smoothstep(0.85, 1.0, length(q));
	}
	COLOR = kind == 0 ? vec4(0.0, 0.0, 0.0, 1.0) : vec4(in_ > 0.02 ? 1.0 : 0.0, in_ > 0.02 ? 0.0 : 1.0, kind == 4 ? in_ : 0.0, max(in_ * v_k.g, rim * 0.7 * v_k.g));
}
