// The static world. One shader for all materials of a render pass: CUSTOM0 of a vertex holds
// the material index (r, low bits of b), the class index (g), flags for facades (b) and a hash
// of the building, tree and so on (a); the look of a material is one row of `looks` (see
// scripts/world/materials.gd for the columns). Painted surfaces have several looks, picked per
// building or blended over the ground, and their height in alpha: it gives relief, tells glass
// from wall and lets water stand in the joints.
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
#include "rooms.gdshaderinc"
#include "paint.gdshaderinc"

uniform sampler2D looks : filter_nearest, repeat_disable;
uniform sampler2D classes : filter_nearest, repeat_disable;
uniform sampler2DArray fine : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray mid : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray deco : filter_linear_mipmap_anisotropic, repeat_enable;      // the walls of a painted city (tools/paint-deco.py)
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float relief = 1.0;
uniform float cushion = 0.0;            // m of snow on pitched roofs (0: a map whose roofs have no edge)
uniform float tag_layer = -1.0;         // graffiti and posters: four layers of `mid`, four pictures each
uniform vec3 verge_box = vec3(0.0);     // x0, z0, 1 / size of it
uniform sampler2D verges : filter_linear, repeat_disable, hint_default_white;    // 5 m to the border of the grass = 1

const int PLAIN = 0, GROUND = 1, FACADE = 2, ROOF = 3, TILES = 4, LEAVES = 5, WATER = 6, PROP = 7, LOOSE = 8, POSTER = 9, NET = 10, PANEL = 11, SLABS = 12, SMOOTH = 13, SCREED = 14;    // SLABS (between junctions), SCREED: motorways of concrete, SMOOTH: country roads
global uniform float lx_size;     // how large people are: storeys, doors and shop windows go with them

varying flat vec4 v_mode;     // map (0 none, 1 fine, 2 mid, 3 atlas), layer, glow (0 none, 1 map, 2 windows, 3 mid, 4 flat), glow layer (facades: the kind of wall)
varying flat vec4 v_albedo;   // colour, roughness
varying flat vec4 v_wet;      // k, puddle, bias, snow
varying flat vec4 v_glow;     // colour x strength, track
varying flat vec4 v_misc;     // metal, unit, hash, flags
varying flat vec4 v_kind;     // kind, relief in m, m per tile, macro variation
varying flat vec4 v_more;     // tint of the walls (x = 2: grass, 3: road, 4: its markings, 5: steel stairs, 6: steps, 7: roller doors), second layer (or the ground floor's, -1 none)
varying flat vec4 v_tint;     // the colour the map gives a wall, and 1 / how light it is as painted (0: none given)
varying float v_edge;         // the edge of a roof: m from below, else -1
varying vec4 v_pos;           // world position, how far the face looks up

float hash1(float n) { return fract(sin(n * 91.3458) * 47453.5453); }
float hash3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yzx + 33.33); return fract((p.x + p.y) * p.z); }
float pick(vec4 v, int i) { return i == 0 ? v.x : i == 1 ? v.y : i == 2 ? v.z : v.w; }

vec3 paint(int wall, float h) {
	float a = hash1(h * 255.0 + 3.0), b = hash1(h * 255.0 + 7.0);
	vec3 c = vec3(1.0);
	if (wall == 1) {              // plaster: white, sand, ochre, salmon, green, blue, grey, brick red
		if (a < 0.2) c = vec3(1.06, 1.06, 1.06); else if (a < 0.38) c = vec3(0.95, 0.82, 0.58); else if (a < 0.5) c = vec3(0.88, 0.62, 0.28);
		else if (a < 0.62) c = vec3(0.86, 0.52, 0.4); else if (a < 0.72) c = vec3(0.6, 0.74, 0.52); else if (a < 0.8) c = vec3(0.52, 0.66, 0.78);
		else if (a < 0.92) c = vec3(0.55, 0.55, 0.54); else c = vec3(0.6, 0.27, 0.19);
	} else if (wall == 2) {       // sheet metal: bare, blue, green, sand, red
		if (a < 0.4) c = vec3(1.0); else if (a < 0.58) c = vec3(0.36, 0.52, 0.72); else if (a < 0.72) c = vec3(0.45, 0.6, 0.46); else if (a < 0.9) c = vec3(0.92, 0.8, 0.58); else c = vec3(0.62, 0.26, 0.2);
	} else if (wall == 0) c = mix(vec3(0.72, 0.74, 0.78), vec3(1.12, 1.02, 0.9), a);
	return c * (0.86 + 0.22 * b);
}

void vertex() {
	int code = int(CUSTOM0.b * 255.0 + 0.5), m = int(CUSTOM0.r * 255.0 + 0.5) + 256 * (code & 3);
	v_mode = texelFetch(looks, ivec2(0, m), 0);
	v_albedo = texelFetch(looks, ivec2(1, m), 0);
	v_wet = texelFetch(looks, ivec2(2, m), 0);
	vec4 a = texelFetch(looks, ivec2(3, m), 0);            // glow by day, more at night, metal, track
	vec4 b = texelFetch(looks, ivec2(4, m), 0);            // glow colour, flags: 1 unit, 2 lift, 4 spin, 8 grass, 16 road, 32 its markings, 64 steel stairs, 128 steps, 256 roller doors
	int flags = int(b.a + 0.5);
	v_glow = vec4(b.rgb * (a.x + a.y * lx_night), a.w);
	v_misc = vec4(a.z, float(flags & 1), CUSTOM0.a, float(code >> 2));
	v_kind = texelFetch(looks, ivec2(5, m), 0);
	v_more = vec4(1.0, 1.0, 1.0, -1.0); v_tint = vec4(0.0);
	int kind = int(v_kind.x + 0.5);
	if (kind != PROP) {
		vec4 l0 = texelFetch(looks, ivec2(6, m), 0), l1 = texelFetch(looks, ivec2(7, m), 0);
		int h = int((uint(CUSTOM0.a * 255.0 + 0.5) * 2654435761u) >> 29u);       // core/src/view/fronts.cpp counts on this and on the bays below
		if (v_mode.x > 0.5 && v_mode.x < 2.5) v_mode.y = l0.x;
		if (kind == GROUND || kind == LOOSE || kind >= SLABS) { v_more.w = l0.y; if ((flags & 8) != 0) v_more.x = 2.0; }
		else if (kind == LEAVES) {
			if (l0.y + l0.z > 0.5) v_mode.y = pick(l0, h & 3);
			v_albedo.rgb *= mix(vec3(0.8, 0.86, 0.85), vec3(1.2, 1.08, 0.95), hash1(CUSTOM0.a * 255.0 + 5.0)) ;
		} else if (kind == POSTER) v_more.rgb = l0.xyz;
		else if (kind == ROOF || kind == TILES) { v_mode.y = h < 4 ? pick(l0, h) : pick(l1, h - 4); v_more.rgb = vec3(0.82 + 0.32 * hash1(CUSTOM0.a * 255.0 + 9.0)); }
		else if (kind == FACADE) {
			int f = code >> 2, wall = int(l1.w + 0.5);
			v_mode.y = pick(l0, h & 3); v_mode.w = l1.w;
			v_more.rgb = paint(wall, CUSTOM0.a);
			vec4 given = texelFetch(looks, ivec2(8, m), 0);
			if (given.a > 0.0) v_tint = vec4(given.rgb * (0.94 + 0.12 * hash1(CUSTOM0.a * 255.0 + 7.0)), 1.0 / pick(texelFetch(looks, ivec2(9, m), 0), h & 3));
			// The ground floor: shops under a shop sign and in offices, else a house entrance.
			bool shop = (f & 2) != 0;
			if ((f & 1) == 0 && wall != 2) v_more.w = shop ? ((h & 4) != 0 ? l1.y : l1.z) : l1.x;
		}
	}
	if ((flags & 496) != 0) v_more.x = (flags & 256) != 0 ? 7.0 : (flags & 16) != 0 ? 3.0 : (flags & 32) != 0 ? 4.0 : (flags & 64) != 0 ? 5.0 : 6.0;
	if ((flags & 4) != 0) {
		float t = wx_time * 7.0, c = cos(t), s = sin(t);
		vec2 q = UV - 0.5;
		UV = vec2(q.x * c - q.y * s, q.x * s + q.y * c) + 0.5;
	}
	// Snow lifts the roof as a whole; its edge (overhang() in buildings.cpp, v from -64 m) grows with it.
	v_edge = kind == TILES && abs(NORMAL.y) < 0.2 && UV.y * v_kind.z < -60.0 ? UV.y * v_kind.z + 64.0 : -1.0;
	if (kind == TILES && (NORMAL.y > 0.42 || v_edge > 0.01)) VERTEX.y += cushion * smoothstep(0.1, 0.9, wx_snow);
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Decals sit a little closer to the eye than what they lie on.
	if ((flags & 2) != 0) VERTEX += normalize(CAMERA_POSITION_WORLD - world) * 0.035;
	if (code >= 64 && !IN_SHADOW_PASS) VERTEX = vec3(0.0);
	v_pos = vec4(world, normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
	if (lx_semantic > 0.5) v_albedo.rgb = texelFetch(classes, ivec2(int(CUSTOM0.g * 255.0 + 0.5), 0), 0).rgb;
}

vec4 look_up(float map, float layer, vec2 uv, vec2 dx, vec2 dy) {
	if (map < 0.5) return vec4(1.0);
	if (map < 1.5) return textureGrad(fine, vec3(uv, layer), dx, dy);
	if (map < 2.5) return textureGrad(mid, vec3(uv, layer), dx, dy);
	return textureGrad(signs, uv, dx, dy);
}
// Snow on a pitched roof: a white cushion with soft swells and a thick rounded lip, the tiles faint
// beneath it (h: their height). up: how far the face looks up; edge: see v_edge. Returns how much of the pixel it covers.
float swell(vec2 p) { return textureLod(wx_noise, p / 23.0, 3.6).r + 0.45 * textureLod(wx_noise, p / 11.0 + 0.37, 3.8).r; }
float billow(inout vec3 albedo, inout float rough, inout float metal, inout vec3 n, vec3 pos, float up, float edge, vec3 face, float h) {
	float deep = smoothstep(0.1, 0.9, wx_snow), on = smoothstep(0.02, 0.16, wx_snow - 0.12 * texture(wx_noise, pos.xz * 0.21).r);
	const float WIDE = 0.6;
	vec2 g = vec2(swell(pos.xz + vec2(WIDE, 0.0)) - swell(pos.xz - vec2(WIDE, 0.0)), swell(pos.xz + vec2(0.0, WIDE)) - swell(pos.xz - vec2(0.0, WIDE))) / (2.0 * WIDE);
	vec3 soft;
	if (edge < 0.0) {
		on *= smoothstep(0.26, 0.42, up);
		soft = normalize(face - vec3(g.x, 0.0, g.y) * 2.2);
	} else {
		// The lip hangs a hand down over the board, in waves.
		float share = edge / 0.2, tall = 0.2 + cushion * deep, y = share * tall, lip = tall - cushion * deep - 0.07 + 0.1 * (texture(wx_noise, vec2(pos.x + pos.z, pos.x - pos.z) / 9.0).r - 0.5);
		float px = max(fwidth(y), 0.002);
		on *= smoothstep(lip - px, lip + px, y);
		float t = clamp((y - lip) / max(tall - lip, 0.01), 0.0, 1.0);
		soft = normalize(face * cos(t * 1.2) + vec3(0.0, sin(t * 1.2) - 0.35 * (1.0 - smoothstep(0.0, 0.3, t)), 0.0));
	}
	// The rows of tiles still show, softly, more where the snow is thin.
	float hill = swell(pos.xz) / 1.45, seen = edge < 0.0 ? 1.0 - 0.45 * smoothstep(0.35, 0.65, hill) : 0.0;
	// Nothing stays clean over a city: patches the wind thinned, what melted and ran down the slope, soot and grit.
	vec2 d = length(face.xz) > 0.02 ? normalize(face.xz) : vec2(0.0, 1.0), q = vec2(dot(pos.xz, vec2(-d.y, d.x)), dot(pos.xz, d));
	vec4 m = texture(wx_macro, pos.xz / 17.0 + 0.2), c = texture(wx_macro, pos.zx / 4.3 + 0.3);
	float thin = smoothstep(0.5, 0.85, 0.6 * m.r + 0.4 * c.a), run = smoothstep(0.45, 0.9, texture(wx_macro, vec2(q.x / 3.7, q.y / 31.0)).g), grain = texture(wx_noise, pos.xz * 1.3).r - 0.5;
	seen *= 0.75 + 0.7 * thin;
	vec3 dirt = vec3(1.0 + 0.10 * grain) * mix(vec3(1.0), vec3(0.80, 0.83, 0.88), 0.55 * thin) * mix(vec3(1.0), vec3(0.80, 0.79, 0.77), 0.6 * run) * mix(vec3(1.0), vec3(0.62, 0.59, 0.55), 0.6 * smoothstep(0.80, 0.97, c.b) + 0.25 * smoothstep(0.6, 0.95, m.g));
	n = normalize(mix(n, soft, on * (1.0 - 0.4 * min(seen, 1.0))));
	albedo = mix(albedo, mix(vec3(0.74, 0.81, 0.92), vec3(0.93, 0.95, 0.98), smoothstep(0.32, 0.62, hill)) * mix(vec3(1.0), vec3(0.62, 0.69, 0.80), min(seen, 1.0) * smoothstep(0.62, 0.2, h)) * dirt, on);
	rough = mix(rough, 0.9, on); metal *= 1.0 - on;
	return on;
}
// Height of a pixel: alpha, or for props (alpha is their opacity) how bright it is.
float height_of(vec4 t, bool prop) { return prop ? sqrt(dot(t.rgb, vec3(0.3, 0.6, 0.1))) : t.a; }

#ifdef CUT
// How much of a pixel a fence or net covers. q: metres; what: 0 chain link, 1 double rods, 2 upright bars, 3 a net.
float wires(float x, float gap, float width) {
	float w = max(fwidth(x), 1e-4), d = abs(fract(x / gap + 0.5) - 0.5) * gap;       // to the nearest wire
	return mix(clamp((0.5 * width - d) / w + 0.5, 0.0, 1.0) * min(1.0, width / w + 0.35), width / gap, smoothstep(0.35, 0.9, w / gap));
}
float lattice(vec2 q, int what) {
	float a, b;
	if (what == 0) { a = wires(q.x + q.y, 0.085, 0.011); b = wires(q.x - q.y, 0.085, 0.011); }
	else if (what == 1) { a = wires(q.x, 0.05, 0.009); b = wires(q.y, 0.2, 0.016); }
	else if (what == 2) { a = wires(q.x, 0.12, 0.022); b = 0.0; }
	else if (what == 3) { a = wires(q.x, 0.12, 0.009); b = wires(q.y, 0.12, 0.009); }
	else { a = 0.72; b = wires(q.y, 0.5, 0.05); }                       // dust sheets of a scaffold
	return 1.0 - (1.0 - a) * (1.0 - b);
}
#endif
// What churches are built of, from nothing but UV in metres. v_kind.y: 1 ashlar, 2 plaster, 3 brick, 4 slates,
// 5 leaded glass, 6 a door of planks, 7 copper sheets.
float joint(float x, float half_width, float px) { return (1.0 - smoothstep(half_width, half_width + px, x)) * min(1.0, 2.0 * half_width / px + 0.15); }
void masonry(inout vec3 albedo, inout float rough, inout float glass, vec2 q) {
	int what = int(v_kind.y + 0.5);
	vec2 px = max(fwidth(q), vec2(1e-4));
	float seed = v_misc.z * 255.0;
	vec4 a = texture(wx_macro, q / 5.0 + seed * 0.13), b = texture(wx_macro, vec2(q.x / 7.0, q.y / 45.0));
	float grain = texture(wx_noise, q * 1.3).r;
	if (what == 1 || what == 3 || what == 4) {
		vec2 size = what == 1 ? vec2(0.92, 0.42) : what == 3 ? vec2(0.26, 0.085) : vec2(0.3, 0.24);
		float row = floor(q.y / size.y);
		if (what == 1) size.x *= 0.75 + 0.55 * hash1(row + seed);
		float x = q.x / size.x + 0.5 * mod(row, 2.0) + (what == 1 ? hash1(row * 1.7) * 0.3 : 0.0);
		vec2 cell = vec2(floor(x), row), e = (0.5 - abs(fract(vec2(x, q.y / size.y)) - 0.5)) * size;
		float far = smoothstep(0.35, 0.9, max(px.x / size.x, px.y / size.y)), r = mix(hash3(vec3(cell, 5.0)), 0.5, far);
		if (what == 4) {
			float lit = fract(q.y / size.y);
			albedo *= mix(0.75 + 0.5 * r, 1.0, far) * mix(0.7 + 0.5 * lit, 0.95, far);
			rough = clamp(rough + 0.2 * (r - 0.5), 0.3, 1.0);
		} else {
			albedo *= 0.84 + 0.32 * r;
			albedo = mix(albedo, albedo * vec3(1.12, 0.94, 0.8), what == 1 ? step(0.72, fract(r * 7.0)) * (1.0 - far) * 0.45 : 0.0);
			float w = what == 1 ? 0.011 : 0.005, j = max(joint(e.x, w, px.x), joint(e.y, w, px.y));
			albedo = mix(albedo, what == 3 ? vec3(0.34, 0.31, 0.27) : albedo * 0.42, j * (what == 3 ? 0.65 : 0.8) * (1.0 - 0.5 * far));
			// The light catches the upper edge of every block.
			if (what == 1) albedo *= 1.0 + 0.16 * (1.0 - far) * smoothstep(0.06, 0.02, (1.0 - fract(q.y / size.y)) * size.y) * (1.0 - j);
		}
		albedo *= 0.82 + 0.36 * grain;
	} else if (what == 2) {
		albedo *= mix(vec3(1.0), mix(vec3(1.12, 1.1, 1.06), vec3(1.08, 0.86, 0.55), hash1(seed + 2.0)), 0.8) * (0.9 + 0.2 * grain);
		albedo *= 1.0 - 0.22 * smoothstep(0.62, 0.9, a.r);
	} else if (what == 5) {
		// Diamonds in lead, a border of small panes, and what the glazier had left over.
		vec2 d = vec2(q.x + q.y * 0.62, q.x - q.y * 0.62) / 0.3, c = floor(d), e = (0.5 - abs(fract(d) - 0.5)) * 0.3;
		float p = max(px.x, px.y), far = smoothstep(0.1, 0.4, p);
		float r = hash3(vec3(c, seed)), field = hash3(vec3(floor(q.y / 1.1), step(0.0, q.x), seed + 3.0)), lead = max(joint(e.x, 0.012, p), joint(e.y, 0.012, p));
		vec3 one = field < 0.3 ? vec3(0.05, 0.12, 0.5) : field < 0.55 ? vec3(0.5, 0.035, 0.03) : field < 0.75 ? vec3(0.6, 0.32, 0.04) : vec3(0.05, 0.3, 0.14);
		vec3 two = r < 0.25 ? vec3(0.62, 0.5, 0.22) : r < 0.5 ? vec3(0.08, 0.2, 0.55) : r < 0.7 ? vec3(0.45, 0.05, 0.08) : r < 0.85 ? vec3(0.2, 0.42, 0.3) : vec3(0.5, 0.5, 0.45);
		float plain = step(0.62, hash1(seed + 11.0));          // some never had the money
		vec3 pane = mix(mix(one, two, 0.35 + 0.65 * step(0.45, fract(r * 9.0))), vec3(0.3, 0.28, 0.17) * (0.75 + 0.5 * r), plain);
		albedo = mix(pane * 0.75, mix(one, vec3(0.3, 0.25, 0.2), 0.35) * 0.6, far * (1.0 - plain));
		albedo *= mix(1.0 - 0.9 * lead, 0.8, far);
		float bars = joint(abs(fract(q.y / 0.9) - 0.5) * 0.9, 0.015, px.y);
		albedo *= 1.0 - 0.8 * bars * (1.0 - far);
		// By day they are dark from outside: what they are painted with needs light behind it.
		albedo *= mix(0.3, 1.0, lx_night);
		glass = 0.55 * (1.0 - lead); rough = 0.2 + 0.25 * r;
	} else if (what == 8 || what == 9) {
		// Fair-faced concrete, cast in lengths of five metres: clean, a few faint runs of water.
		float gap = (0.5 - abs(fract(q.x / 5.0) - 0.5)) * 5.0, one = hash1(floor(q.x / 5.0) + seed);
		albedo *= (0.95 + 0.1 * one) * (0.95 + 0.1 * grain) * (0.95 + 0.1 * a.g) * (1.0 - 0.13 * smoothstep(0.5, 0.85, b.r));
		albedo *= 1.0 - 0.5 * joint(gap, 0.012, px.x);
		// At the foot of the walkway it stays damp.
		if (what == 9) albedo = mix(albedo, vec3(0.1, 0.12, 0.06), 0.65 * smoothstep(0.42, 0.02, q.y + 0.35 * (a.r - 0.3)));
	} else if (what == 6) {
		float x = q.x / 0.22, e = (0.5 - abs(fract(x) - 0.5)) * 0.22, gap = joint(abs(q.x), 0.02, px.x);
		albedo *= (0.7 + 0.6 * hash1(floor(x) + seed)) * (0.75 + 0.5 * texture(wx_noise, vec2(q.x * 3.0, q.y * 0.35)).r);
		albedo *= 1.0 - 0.75 * max(joint(e, 0.006, px.x), gap);
		float iron = joint(abs(abs(q.y - 1.25) - 0.75), 0.035, px.y) * step(0.12, abs(q.x));
		albedo = mix(albedo, vec3(0.02), iron); rough = mix(rough, 0.4, iron);
	} else if (what == 7) {
		// Sheets with standing seams; green where the rain runs, brown where it does not.
		float e = (0.5 - abs(fract(q.x / 0.6) - 0.5)) * 0.6;
		albedo = mix(albedo, vec3(0.13, 0.1, 0.06), 0.55 * smoothstep(0.5, 0.85, a.g)) * (0.8 + 0.4 * grain);
		albedo *= 1.0 - 0.45 * joint(e, 0.02, px.x);
		albedo *= 1.0 - 0.2 * joint(abs(fract(q.y / 1.8) - 0.5) * 1.8, 0.012, px.y);
	}
	if (what < 4) {              // rain from the eaves and sills, splashes from the street
		albedo *= 1.0 - 0.3 * smoothstep(0.52, 1.0, b.g * 0.7 + a.r * 0.3);
		albedo = mix(albedo, albedo * vec3(0.45, 0.42, 0.36), 0.65 * exp(-max(q.y, 0.0) / 0.7) * (0.4 + 0.6 * a.g));
	}
}
// Stairs have to be told from the ground at a glance. q: metres on the face; treads of steel
// stairs and mapped steps know where their front edge is.
void stairs(inout vec3 albedo, inout float rough, vec2 q, vec3 tex) {
	if (v_more.x < 5.5) {         // galvanised steel, a worn yellow edge on every tread
		albedo = mix(albedo, vec3(0.36, 0.38, 0.39) * (0.75 + 1.2 * dot(tex, vec3(0.3, 0.6, 0.1))), 0.75);
		if (v_pos.w > 0.8 && int(v_misc.w + 0.5) == 1) {
			float w = fwidth(q.x), edge = 1.0 - smoothstep(0.07 - w, 0.07 + w, q.x);
			albedo *= 1.0 - 0.45 * smoothstep(0.12, 0.25, q.x);
			albedo = mix(albedo, vec3(0.75, 0.5, 0.09), edge * 0.9); rough = mix(rough, 0.8, edge);
		}
		return;
	}
	// Mapped steps, three to a metre: a pale edge, and each tread darker towards the next riser.
	float y = fract(q.y * 3.0), w = min(fwidth(q.y * 3.0), 0.5);
	float edge = smoothstep(0.06 - w, 0.06 + w, y) * (1.0 - smoothstep(0.26 - w, 0.26 + w, y));
	albedo = albedo * mix(1.3, 0.6, smoothstep(0.3, 1.0, y));
	albedo = mix(albedo, vec3(0.62, 0.6, 0.55), 0.8 * edge);
}

// A wall of a painted city, from the sheets of tools/paint-deco.py: which of them and where on it, in sheets. The pattern is
// fitted to the wall, so that no arch and no chevron is cut: at: m along and up, many: bays and storeys (0: not known).
// step_: how much the sheet moves for a metre, piece: which window that is. Returns the sheet.
float deco_at(int style, vec2 at, ivec2 c, vec2 many, bool shop, float seed, out vec2 uv, out vec2 step_, out ivec2 piece) {
	float layer = float(style);
	vec2 q = at / 3.0;                                     // bays, storeys
	int top = many.y > 0.5 ? int(many.y + 0.5) - 1 - c.y : 99;
	bool suns = style == 1 && many.y > 4.5 && many.x > 2.5 && top < 2, wide = suns || style == 5 && c.y > 0 && !(many.y > 3.5 && top == 0);
	// What goes over four bays is fitted to the wall; the rest comes again with every bay.
	float n = many.x, k = wide && n > 0.5 ? (n < 2.5 ? 2.0 : 4.0 * max(1.0, floor(n / 4.0 + 0.5))) / n : 1.0;
	float from = wide && n > 0.5 && n < 2.5 ? 1.0 : 0.0, x = q.x * k + from, y = q.y, ky = 1.0;
	piece = ivec2(int(floor(x)), c.y);
	if (c.y < 1) {                                          // the ground floor
		layer = 7.0; y = fract(clamp(q.y, 0.0, 0.999)) + (shop ? (pt_hash(seed + 3.0) < 0.5 ? 0.0 : 1.0) : style == 1 || style == 5 ? 3.0 : pt_hash(seed + 9.0) < 0.5 ? 2.0 : 3.0);
	} else {
		float left = many.y - 1.0, up = y - 1.0;
		if (suns) { layer = 6.0; y = 1.0 - float(top) + fract(y); piece = ivec2(int(floor(x / 4.0)), 900); }
		else if (style == 3 && many.y > 2.5 && top == 0) { layer = 6.0; y = 2.0 + fract(y); }
		else if ((style == 0 || style == 5) && many.y > 3.5 && top == 0) { layer = 6.0; y = 3.0 + fract(y); piece = ivec2(int(floor(x / 2.0)), 901); }
		else if (style >= 4) {                                // windows higher than a storey
			if (many.y > 3.5 && style == 5) left -= 1.0;
			if (many.y > 0.5) ky = (left < 1.5 ? 2.0 : 4.0 * max(1.0, floor(left / 4.0 + 0.5))) / max(left, 1.0);
			y = up * ky; piece.y = int(floor(y / (style == 4 ? 4.0 : 2.0))) + 40;
			if (style == 5) piece.x = int(floor(x * 2.0));
		} else y = up;
	}
	uv = vec2(x, -y) / 4.0; step_ = vec2(k, -ky) / 12.0;
	return layer;
}
// The wall as in a painting (paint.gdshaderinc): one of six kinds by the number of the house, two tones, windows lit in
// clusters, three times as many on the dark side. Behind the glass of shops is a room. Returns what the wall gives off.
vec3 painting(int kind, inout vec3 albedo, inout float glass, vec3 face, vec3 pos, vec2 at, vec4 slope, ivec3 cell, float high, bool shop, bool plain, float v, vec2 whole) {
	float seed = v_misc.z * 255.0, grain = texture(wx_noise, vec2(pos.x + pos.z, pos.y) / 23.0).r, tone = dot(albedo, vec3(0.3, 0.59, 0.11));
	float px = max(length(slope.xy), length(slope.zw));
	if (kind == ROOF || kind == TILES) {
		vec3 c = pt_plane(seed, face, 12.0, grain) * (0.75 + 0.5 * clamp(tone * 6.0, 0.0, 1.0));
		albedo *= 0.35;
		return c;
	}
	float up = kind == FACADE ? high : max(v, 0.0), lit = pt_lit(face);
	if (wx_deco.x > 0.5 && kind != FACADE) up = dc_up(pos.y) * wx_paint_way.w;
	vec3 c = pt_plane(seed, face, up, grain);
	bool deco_ = wx_deco.x > 0.5;
	vec2 stage = vec2(0.0, 1.0);
	if (deco_ && kind == FACADE) {
		// From the street to the eaves, whatever the height; each pier a little rounder than it is built.
		float t = up / clamp(whole.y > 0.5 ? whole.y * 1.15 : 30.0, 14.0, wx_paint_way.w * 1.3), pier = fract(at.x / (6.0 * lx_size));
		stage = dc_stage(seed, at, whole, px);
		t = max(t * 0.85, dc_up(pos.y) * 0.9);
		vec3 foot = pt_colour(seed, 0.0) * exp(-2.0 * dc_up(pos.y));
		c = pt_colour(seed, clamp(t + (grain - 0.5) * 0.12, 0.0, 1.0)) * mix(0.62, 1.12, smoothstep(0.0, 0.8, pier) * (1.0 - smoothstep(0.86, 1.0, pier))) * stage.y;
		c = c * 0.72 + foot * stage.x * 1.15;
		c *= mix(wx_deco.x < 1.5 ? 0.10 : 0.16, clamp(0.45 * dot(face.xz, wx_paint_way.xy) + 0.6, 0.0, 1.0), lit);
	}
	albedo = vec3(0.10, 0.095, 0.13) * (0.7 + 0.6 * grain);
	if (kind != FACADE) return c * (0.7 + 0.6 * smoothstep(0.02, 0.30, tone) + 0.7 * smoothstep(0.58, 0.75, tone)) * (1.0 - 0.7 * glass);
	if (wx_paint.z > 0.5) {
		albedo *= 0.35;                              // a low sun does not paint them red
		// A city of any other time, for the length of a film: black walls with a trace of their own drawing, their own windows.
		float line = 0.05 + 1.2 * px, edge = whole.x > 0.0 ? max(step(at.x, line), step(whole.x - line, at.x)) : 0.0;
		if (whole.y > 0.0) edge = max(edge, step(whole.y - line, high));
		vec3 w = c * (0.28 + 0.34 * smoothstep(0.02, 0.45, tone)) * (deco_ ? 1.0 + 1.4 * smoothstep(0.02, 0.35, tone) : 1.0) + wx_paint_line * 0.05 * smoothstep(0.10, 0.55, tone);
		w = mix(w, wx_paint_line, edge * mix(0.35, 0.7, lit) * (1.0 - smoothstep(0.3, 1.0, px)));
		return mix(w, vec3(0.0009, 0.0009, 0.003) + c * 0.10 * lit, glass);
	}
	int style = int(seed + 0.5) % 6;
	vec2 uv, k; ivec2 piece;
	vec2 many = floor(whole / 3.0 / lx_size + 0.5) * step(0.5, whole);
	if (whole.x > 0.5) many.x = max(many.x, 1.0);
	if (whole.y > 0.5) many.y = max(many.y, 1.0);
	float layer = deco_at(style, vec2(at.x, at.y * (whole.y > 0.5 ? many.y * 3.0 / whole.y : 1.0 / lx_size)), cell.xy, many, shop, seed, uv, k, piece);
	vec3 t = plain ? vec3(0.5, 0.0, 0.0) : textureGrad(deco, vec3(uv, layer), slope.xy * k, slope.zw * k).rgb;
	float gold = t.b * (1.0 - t.g), own = t.b * t.g;
	glass = t.g;
	// Recesses, the wall, pale trims; on the dark side only the trims are there, faintly.
	vec3 w = mix(c * 0.16, c, smoothstep(0.0, 0.5, t.r));
	w = mix(w, mix(c * 1.25, wx_paint_line, mix(0.26, 0.34, lit)), smoothstep(0.52, 1.0, t.r));
	w += wx_paint_line * 0.035 * (1.0 - lit) * smoothstep(0.35, 0.65, t.r);
	w = mix(w, vec3(1.0, 0.50, 0.16) * dot(wx_paint_line, vec3(0.5)), gold * mix(0.45, 0.9, lit));
	if (deco_) w = mix(w, wx_deco.y * (wx_deco.x < 1.5 ? vec3(0.42) : vec3(0.44, 0.27, 0.10)) * mix(0.10, 1.0, lit) * mix(0.2, 1.0, exp(-up / 26.0)) * stage.y, gold * 0.8);
	// Every edge towards the light is a line: both corners and the eaves, where the wall says how large it is.
	float line = 0.05 + 1.2 * px, edge = 0.0;
	if (whole.x > 0.0) edge = max(step(at.x, line), step(max(1.0, round(whole.x / 3.0 / lx_size)) * 3.0 - line, at.x));
	if (whole.y > 0.0) edge = max(edge, step(whole.y - line, high));
	w = mix(w, wx_paint_line, edge * mix(0.35, 0.7, lit) * (1.0 - smoothstep(0.3, 1.0, px)));
	if (shop) return w * (1.0 - glass);
	ivec3 window = ivec3(piece, cell.z);
	vec3 group = dice2(ivec3(stretch(window, 4, 91), (window.y + 4096 + (cell.z & 3)) / (layer == 4.0 ? 1 : layer == 5.0 ? 2 : 4), cell.z), 92), one = dice2(window, 93);
	float share = mix(0.34, 0.11, lit) * (style == 4 ? 1.7 : style == 2 ? 0.7 : 1.0), dark = smoothstep(0.1, 0.6, lx_night);
	float on = step(group.x, share * dark) * step(one.x, 0.74) * step(0.5, high);
	on = mix(on, step(one.y, 0.7) * dark, step(0.5, own));
	// A dark pane: nearly black, with a gleam where the sheet has one.
	w = mix(w, mix(vec3(0.0009, 0.0009, 0.003), c * 0.16, lit) + wx_paint_line * t.r * mix(0.05, 0.13, lit), glass);
	vec3 lamp = wx_paint_pane * (style == 4 && own < 0.5 && layer < 5.5 ? vec3(0.13, 0.44, 1.60) : vec3(1.0));
	if (deco_) {
		// A pane of milk glass: bright in the middle, and every one of a house the same colour.
		vec2 q = abs(fract(at / (3.0 * lx_size)) - 0.5) * 2.0;
		float h = pt_hash(seed + 12.0);
		lamp = wx_deco.y * (wx_deco.x < 1.5 ? vec3(1.0) : h < 0.45 ? vec3(1.0, 0.86, 0.34) : h < 0.8 ? vec3(0.62, 0.80, 1.05) : vec3(0.62, 0.95, 0.66)) * mix(1.0, 0.45, smoothstep(0.25, 1.0, max(q.x, q.y)));
	}
	return mix(w, lamp * (0.75 + 0.35 * one.y), glass * on);
}

void fragment() {
	int kind = int(v_kind.x + 0.5);
	bool prop = kind == PROP, covered = int(v_misc.w + 0.5) >= 8;
#ifdef CUTAWAY
	// Ground opens only where it is a bridge or a hill, not where it rises a little.
	float low = v_pos.w > 0.8 && (kind == GROUND || kind == LOOSE || kind == PLAIN || kind >= SLABS) ? 1.6 : 0.1;
	if (!IN_SHADOW_PASS && (cut_away(v_pos.xyz, FRAGCOORD.xy, covered ? 3.4 : 2.6) || peek_away(v_pos.xyz, FRAGCOORD.xy, low))) discard;
	if (bay_away(v_pos.xyz, 0.15)) discard;
#endif
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), pos = v_pos.xyz, face = n;
	vec2 uv = UV, uv2;
	float layer = v_mode.y, layer2 = -1.0;
	vec2 wall_at = vec2(0.0), wall_dx = vec2(0.0), wall_dy = vec2(0.0);       // m along and up the ground floor
	ivec3 cell = ivec3(0); vec2 bay = vec2(0.0); bool shop = false; float high = 9.0; vec2 whole = vec2(0.0);
	if (kind == TILES) {
		// Rows across the slope, whichever way the roof faces.
		vec2 d = length(n.xz) > 0.02 ? normalize(n.xz) : vec2(0.0, 1.0);
		uv = vec2(dot(pos.xz, vec2(-d.y, d.x)), dot(pos.xz, d) / max(n.y, 0.2)) / v_kind.z;
	} else if (kind == LEAVES) {
		vec3 a = abs(n);
		uv = (a.y > a.x && a.y > a.z ? pos.xz : a.x > a.z ? vec2(pos.z, -pos.y) : vec2(pos.x, -pos.y)) / v_kind.z;
	}
#ifdef CUT
	else if (kind == NET) { if (lx_semantic < 0.5 && lattice(UV, int(v_mode.y + 0.5)) < fract(52.9829 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711, 0.00584))))) discard; }
	else if (v_more.x > 6.5 && lx_semantic < 0.5) {       // a smaller door in the same wall
		uv = vec2((uv.x - 0.5) / lx_size + 0.5, 1.0 - (1.0 - uv.y) / lx_size);
		if (uv.y < 0.0 || abs(uv.x - 0.5) > 0.5) discard;
	}
#endif
	vec2 dx = dFdx(uv), dy = dFdy(uv), dx2 = dx, dy2 = dy;
	if (v_misc.y > 0.5 && v_mode.x < 2.5) uv = clamp(uv, vec2(0.004), vec2(0.996));
	if (kind == FACADE) {
		// Bays and floors: each shows one of the four of its layer.
		// The wall says how many of them it has (in steps of 64); smaller people get more, lower ones.
		vec2 many = floor((vec2(uv.x, -uv.y) + 0.5) / 64.0), fit = vec2(1.0 / lx_size);
		if (many.x > 0.5) fit.x = max(1.0, round(many.x / lx_size)) / many.x;
		whole = many * 3.0;
		if (many.y > 0.5) fit.y = max(1.0, round(many.y / lx_size)) / many.y;
		vec2 q = vec2(uv.x - 64.0 * many.x, max(-uv.y - 64.0 * many.y - 0.1, 0.004)) * fit, c = floor(q), f = q - c;
		wall_at = vec2(q.x * 3.0, max(-uv.y - 64.0 * many.y - 0.1, 0.0) * 3.0); wall_dx = dx * 3.0 * vec2(fit.x, -1.0); wall_dy = dy * 3.0 * vec2(fit.x, -1.0);
		dx *= fit; dy *= fit; high = max(-uv.y - 64.0 * many.y - 0.1, 0.0) * 3.0;
		// The wall: its building, which way it looks and how far out it stands.
		cell = ivec3(ivec2(c), int(v_misc.z * 255.0 + 0.5) + 256 * int(floor(n.x * 3.0 + 3.5) + 7.0 * floor(n.z * 3.0 + 3.5) + 49.0 * (200.0 + floor(dot(pos, n) / 1.7 + 0.37))));
		bay = f;
		shop = c.y < 0.5 && (int(v_misc.w + 0.5) & 2) != 0;
		vec3 r = dice(cell);
		if (c.y < 0.5 && v_more.w >= 0.0) layer = v_more.w;
		if ((int(v_misc.w + 0.5) & 4) != 0) f = vec2(0.02 * fract(q.x * 7.0), 0.5);      // the band of a parapet
		vec2 k = step(0.5, r.xy);
		if (r.z < 0.5 && !shop) { f.x = 1.0 - f.x; dx.x = -dx.x; dy.x = -dy.x; }
		// Not so close to the edge that the filter reaches into the picture next to it.
		float rim = clamp(max(length(dx), length(dy)), 0.004, 0.2);
		f = clamp(f, vec2(rim), vec2(1.0 - rim));
		uv = vec2(k.x + f.x, 2.0 - k.y - f.y) * 0.5; dx *= 0.5; dy *= 0.5;
	} else if (kind == WATER) {
		uv += vec2(0.013, 0.008) * wx_time; layer2 = layer;
		uv2 = vec2(UV.y, -UV.x) * 1.37 + vec2(0.31, -0.012 * wx_time); dx2 = vec2(dx.y, -dx.x) * 1.37; dy2 = vec2(dy.y, -dy.x) * 1.37;
	} else if (kind == POSTER) {
		// Sheets with four posters or two billboards; every place picks another one.
		cell = ivec3(ivec2(floor(uv)), int(v_misc.z * 255.0 + 0.5));
		vec2 f = fract(uv); float a = hash3(vec3(cell) + 0.7), b = hash3(vec3(cell.zyx) + 3.1); bool wide = v_mode.w > 0.5;
		layer = wide ? pick(vec4(v_more.xyz, v_more.z + 1.0), int(a * 4.0)) : pick(vec4(v_more.xyz, 0.0), int(a * 3.0));
		vec2 part = vec2(wide ? 1.0 : 0.5, 0.5);
		uv = (f * 0.994 + 0.003 + vec2(wide ? 0.0 : floor(b * 2.0), floor(fract(b * 7.0) * 2.0))) * part; dx *= part; dy *= part;
	} else if (kind == GROUND) { uv2 = uv; layer2 = v_more.w; }
	else if (kind == LOOSE || kind >= SLABS) {        // turned, so that the pattern does not repeat
		const mat2 R = mat2(vec2(0.62, 0.55), vec2(-0.55, 0.62));
		uv2 = R * uv + 0.37; dx2 = R * dx; dy2 = R * dy; layer2 = v_more.w;
	}
	vec4 t = look_up(v_mode.x, layer, uv, dx, dy);
	float k2 = 0.0;
	if (layer2 >= 0.0 && lx_semantic < 0.5) {
		vec4 s = look_up(v_mode.x, layer2, uv2, dx2, dy2);
		float w = 0.6 * texture(wx_noise, pos.xz / 61.0).r + 0.4 * texture(wx_noise, pos.zx / 17.0 + 0.3).r;
		k2 = kind == WATER ? 0.5 : kind == GROUND ? smoothstep(0.5, 0.62, w) : smoothstep(0.45, 0.63, w + 0.18 * (s.a - t.a));
		t = mix(t, s, k2);
	}
	// The ink look wants planes, not grain: what one walks on goes most of the way to its average.
	float own = 0.17;          // how light this kind of stone is on the whole
	if (wx_inked > 0.0 && v_pos.w > 0.8 && v_mode.x > 0.5 && v_mode.x < 2.5 && v_misc.y < 0.5) {
		vec3 q = vec3(0.5, 0.5, k2 > 0.5 ? layer2 : layer);
		vec4 all_ = v_mode.x < 1.5 ? textureLod(fine, q, 9.0) : textureLod(mid, q, 9.0);
		t = mix(t, all_, 0.8 * wx_inked);
		own = max(dot(to_linear(all_.rgb) * v_albedo.rgb, vec3(0.3, 0.6, 0.1)), 0.02);
	}
	float h = height_of(t, prop), bump = v_kind.y * relief * (1.0 - 0.75 * wx_inked);
	// What one walks and drives on; paved: stones, slabs and concrete, all that is not asphalt or green.
	bool floor_ = v_pos.w > 0.8 && !covered && (kind == GROUND || kind == PLAIN || kind == LOOSE || kind >= SLABS), paved = floor_ && kind < SLABS && v_more.x < 1.5;
	if (bump > 0.0 && v_mode.x > 0.5 && v_mode.x < 2.5 && lx_semantic < 0.5) {
		// Relief from the height. Close by from one pixel of the picture to the next; on the ground also from
		// further up, over as much of it as a pixel of the screen covers, until the stones themselves are too small.
		float e = v_mode.x < 1.5 ? 1.0 / 1024.0 : 1.0 / 512.0, texels = max(length(dx), length(dy)) / e, near = 1.0 - smoothstep(1.5, 5.0, texels);
		if (floor_ && kind != WATER) {
			near = 1.0 - smoothstep(14.0, 40.0, texels);
			e *= clamp(texels * 0.7, 1.0, 16.0);
			bump *= paved ? mix(1.9, 3.2, smoothstep(1.0, 8.0, texels)) : mix(1.3, 2.2, smoothstep(1.0, 8.0, texels));
		}
		if (near > 0.0) {
			bool second = k2 > 0.5;
			vec2 q = second ? uv2 : uv, qx = second ? dx2 : dx, qy = second ? dy2 : dy;
			float l = second ? layer2 : layer;
			float h0 = kind == WATER || k2 > 0.0 ? height_of(look_up(v_mode.x, l, q, qx, qy), prop) : h;
			vec2 g = vec2(height_of(look_up(v_mode.x, l, q + vec2(e, 0.0), qx, qy), prop), height_of(look_up(v_mode.x, l, q + vec2(0.0, e), qx, qy), prop)) - h0;
			vec3 px = dFdx(pos), py = dFdy(pos), r1 = cross(py, n), r2 = cross(n, px);
			float det = dot(px, r1);
			if (abs(det) > 1e-12) {
				vec3 grad = (r1 * dot(g, qx) + r2 * dot(g, qy)) / (det * e);
				// r1, r2 turn screen steps into world ones: height per step over metres per step.
				grad *= bump * near;
				n = normalize(n - grad / max(1.0, length(grad) / (floor_ ? 0.8 : 1.2)));
			}
		}
	}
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
		if (kind == SLABS || kind == SCREED) t.rgb = vec3(0.25) + (dot(t.rgb, vec3(0.333)) - 0.07) * 0.5;       // only the grain of the asphalt
		vec3 albedo = v_albedo.rgb * t.rgb;
		float rough = v_albedo.a, metal = v_misc.x, glass = 0.0, bias = v_wet.z, dull = 0.0;
		if (v_kind.w > 0.0) {
			// Nothing is the same colour everywhere: wide patches, turned against each other so that
			// none comes twice, a drift between warm and cool, stains, grit up close.
			vec2 e = pos.xz;
			vec4 m1 = texture(wx_macro, e / 113.0 + pos.y / 71.0), m2 = texture(wx_macro, vec2(0.8 * e.x - 0.6 * e.y, 0.6 * e.x + 0.8 * e.y) / 31.0 + pos.y / 23.0);
			float patches = 0.55 * m1.r + 0.45 * m2.r - 0.5, k = v_kind.w * (1.0 - 0.95 * wx_inked);
			albedo *= 1.0 + k * 1.5 * patches;
			albedo *= mix(vec3(1.0), mix(vec3(0.90, 0.99, 1.09), vec3(1.09, 1.0, 0.88), m1.g * 0.5 + (1.0 - m2.r) * 0.5), min(k * 1.6, 0.6));
			if (kind != WATER && kind != LEAVES && v_more.x != 2.0) {
				if (v_pos.w > 0.7) {
					vec4 m3 = texture(wx_macro, vec2(0.6 * e.x + 0.8 * e.y, 0.6 * e.y - 0.8 * e.x) / 7.3);
					float stain = smoothstep(0.45, 1.0, 0.45 * m3.g + 0.3 * m3.r + 0.25 * m2.g) * smoothstep(0.2, 0.9, m1.g);
					albedo *= 1.0 - min(k * 1.5, 0.45) * stain; albedo *= 1.0 + 0.22 * (m3.b - 0.5) * (1.0 - smoothstep(0.02, 0.1, length(fwidth(e)))); rough = clamp(rough - (paved ? 0.0 : 0.12) * stain, 0.05, 1.0);
				} else if (kind == FACADE) {
					// Rain runs down from the eaves and sills, the street splashes up.
					vec2 w = vec2(dot(e, vec2(-n.z, n.x)), pos.y); vec4 m3 = texture(wx_macro, vec2(w.x / 9.0, w.y / 60.0)), m4 = texture(wx_macro, w / 5.0);
					float run = smoothstep(0.58, 1.0, m3.g * 0.75 + m4.r * 0.25), low = exp(-high / 0.55) * (0.35 + 0.65 * m4.r);
					albedo *= 1.0 - 0.34 * run * (0.4 + 0.6 * m2.g); albedo = mix(albedo, albedo * vec3(0.42, 0.39, 0.34), 0.75 * low);
				}
			}
		}
		if (kind == FACADE) {
			glass = 1.0 - smoothstep(0.1, 0.2, h);
			// Roller blinds, down as far as someone cared to pull them.
			if (glass > 0.0 && int(v_mode.w + 0.5) < 2 && !shop) {
				float shut = glass * blind(cell, bay.y, fwidth(bay.y));
				albedo = mix(albedo, slats(cell, bay.y, fwidth(bay.y)), shut); glass -= shut;
			}
			float wall_part = smoothstep(0.42, 0.47, h) * (1.0 - smoothstep(0.74, 0.8, h));
			if (v_tint.a > 0.0) albedo = mix(albedo, v_tint.rgb * min(dot(albedo, vec3(0.3, 0.6, 0.1)) * v_tint.a, 1.7), wall_part * 0.94);
			else albedo *= mix(vec3(1.0), v_more.rgb, wall_part);
			// What people leave on walls: names, and posters over posters.
			if (wx_grit > 0.5 && tag_layer >= 0.0 && high < 2.6 && glass < 1.0) {
				float w = 2.7 * lx_size, c = floor(wall_at.x / w), r = hash3(vec3(c, float(cell.z % 4096), 3.0));
				if (r < 0.19) {
					int k = r < 0.12 ? int(r / 0.12 * 10.0) : 10 + int((r - 0.12) / 0.07 * 6.0);
					float lift = (r < 0.12 ? 0.05 + 0.25 * fract(r * 977.0) : 0.1) * lx_size, s = r < 0.12 ? w : w * 0.8;
					vec2 f = vec2(fract(wall_at.x / w) * w / s, 1.0 - (wall_at.y - lift) / s);
					vec3 side = normalize(vec3(-n.z, 0.0, n.x));
					bool back = dot(dFdx(pos), side) * wall_dx.x + dot(dFdy(pos), side) * wall_dy.x > 0.0;
					if (f.x < 1.0 && f.y > 0.0 && f.y < 1.0) {
						if (back) f.x = 1.0 - f.x;
						vec2 g = vec2(back ? -1.0 : 1.0, -1.0) * 0.5 / s;
						// The sheet is 4 x 4, a layer has 2 x 2 of them.
						vec4 q = textureGrad(mid, vec3((vec2(float(k % 2), float((k / 4) % 2)) + clamp(f, 0.01, 0.99)) * 0.5, tag_layer + float((k % 4) / 2 + 2 * (k / 8))), wall_dx * g, wall_dy * g);
						vec3 ink = to_linear(min(q.rgb / max(q.a, 0.2), vec3(1.0)));
						q.a *= (1.0 - glass) * (0.82 + 0.18 * smoothstep(0.2, 0.6, h));
						albedo = mix(albedo, ink * (0.7 + 0.3 * h), q.a * 0.9);
					}
				}
			}
			rough = mix(max(rough, 0.75), 0.12, glass); metal *= 0.3 * (1.0 - glass);
		} else if (kind == PANEL && v_kind.y > 0.5) masonry(albedo, rough, glass, UV);
		else if (kind == PANEL) {
			// Halls of ribbed sheets: UV in metres. Ribs as light and shade, the joints of the sheets, dirt from the street.
			float px = max(fwidth(UV.x), 1e-4), rib = sin(UV.x * 6.28318 / 0.25), py = max(fwidth(UV.y), 1e-4);
			albedo *= 1.0 + 0.2 * rib * (1.0 - smoothstep(0.05, 0.16, px));
			vec2 j = abs(fract(UV / vec2(6.0, 3.2)) - 0.5) * vec2(6.0, 3.2);
			albedo *= 1.0 - 0.45 * max(smoothstep(3.0 - 0.035 - px, 3.0 - 0.03, j.x), smoothstep(1.6 - 0.035 - py, 1.6 - 0.03, j.y));
			vec4 m3 = texture(wx_macro, UV / vec2(7.0, 45.0)), m4 = texture(wx_macro, UV / 6.0);
			albedo *= 1.0 - 0.28 * smoothstep(0.5, 1.0, m3.g * 0.7 + m4.r * 0.3);
			albedo = mix(albedo, albedo * vec3(0.45, 0.42, 0.36), 0.7 * exp(-max(UV.y, 0.0) / 0.6) * (0.4 + 0.6 * m4.g));
		} else if (kind == ROOF || kind == TILES) albedo *= v_more.rgb;
		else if (kind == LOOSE && v_more.x > 1.5 && v_more.x < 2.5) {
			// Towards its border grass thins out: pale, then straw, then trodden soil, in ragged tufts.
			float d = texture(verges, (pos.xz - verge_box.xy) * verge_box.z).r * 5.0;
			float a = texture(wx_noise, pos.xz / 19.0).r, b = texture(wx_noise, pos.zx / 4.3 + 0.4).r, c = texture(wx_noise, pos.xz / 1.1).r;
			float e = d + (a - 0.5) * 2.6 + (b - 0.5) * 1.3 + (h - 0.5) * 0.7;
			float dry = 1.0 - smoothstep(0.0, 2.2, e), soil = 1.0 - smoothstep(-0.25, 0.55, d + (b - 0.5) * 1.1 + (c - 0.5) * 0.9 + (h - 0.45) * 0.8);
			dry = max(dry, 0.25 * smoothstep(0.66, 0.85, a) * smoothstep(0.4, 0.7, b));       // a few tired spots further in
			float l = dot(albedo, vec3(0.3, 0.6, 0.1));
			albedo = mix(albedo, l * mix(vec3(1.45, 1.22, 0.5), vec3(1.95, 1.5, 0.82), dry), 0.9 * dry);
			albedo = mix(albedo, vec3(0.15, 0.108, 0.07) * (0.6 + 0.8 * h) * (0.8 + 0.4 * c), 0.85 * soil);
		}
		if (!prop && v_mode.x > 0.5) { bias += (0.55 - h) * 0.05; if (kind != WATER) rough = clamp(rough + (0.5 - h) * 0.15, 0.05, 1.0); }
		if (floor_ && v_mode.x > 0.5) {
			// Nothing is laid quite level, and nothing stays so: long swells, seen where the light is low.
			vec2 e = pos.xz; float a = texture(wx_noise, e / 13.0).r;
			vec2 g = vec2(texture(wx_noise, (e + vec2(0.4, 0.0)) / 13.0).r, texture(wx_noise, (e + vec2(0.0, 0.4)) / 13.0).r) - a;
			n = normalize(n - vec3(g.x, 0.0, g.y) * (paved ? 0.55 : 0.35) * relief * (1.0 - wx_inked));
		}
		if (paved) {
			// Dry stone does not shine. The joints lie in their own shade and keep the dirt.
			rough = clamp(max(rough, 0.90) + 0.10 * (1.0 - smoothstep(0.2, 0.7, h)), 0.0, 1.0);
			albedo *= mix(mix(0.62, 1.05, smoothstep(0.12, 0.74, h)), 0.88, 0.8 * wx_inked);
			dull = 1.0;
		}
		if (floor_ && wx_inked > 0.0) {
			// Few tones have to tell a road from a pavement: the darker, the further down, and roads once more. Nothing
			// goes up, and the lightest stone stops short of bare paper.
			float k = wx_ink_ground * wx_inked, l = own * (paved ? 0.88 : 1.0);
			bool road = kind == SLABS || kind == SMOOTH || v_more.x > 2.5 && v_more.x < 4.5;
			albedo *= clamp(pow(l / 0.26, 1.7 * k), 0.35, 1.0) * mix(1.0, min(1.0, 0.25 / l), min(k, 1.0)) * mix(1.0, road ? 0.85 : 1.0, min(k, 1.5));
		}
		if (v_more.x > 4.5) stairs(albedo, rough, uv * v_kind.z, t.rgb);
		else if ((kind >= SLABS) && v_pos.w > 0.8) {
			vec3 clean = albedo; float r0 = rough;
			if (!covered) wx_wear(albedo, rough, pos.xz, h, v_glow.a, false);
			albedo = mix(clean, albedo, kind == SMOOTH ? 0.5 : 0.25); rough = mix(r0, rough, 0.6);
			if (kind == SLABS) {
				// 5 m of concrete to a lane, no two poured on the same day; tar in the joints, brushed across.
				vec2 m = UV * v_kind.z, size = vec2(3.75, 5.0), id = floor(m / size), e = (0.5 - abs(fract(m / size) - 0.5)) * size, px = max(fwidth(m), vec2(1e-4));
				albedo *= 0.93 + 0.14 * hash3(vec3(id, 3.0));
				vec2 on = (1.0 - smoothstep(vec2(0.012), vec2(0.012) + px, e)) * min(vec2(1.0), 0.03 / px);
				albedo *= 1.0 - 0.7 * max(on.x, on.y); albedo *= 1.0 - 0.10 * (1.0 - smoothstep(0.0, 0.35, e.y)) * hash3(vec3(id.yx, 5.0));
				albedo *= 1.0 + 0.05 * sin(m.y * 120.0 + 3.0 * sin(m.x * 2.0)) * (1.0 - smoothstep(0.004, 0.02, px.y));
			}
		} else if (v_more.x > 2.5 && v_pos.w > 0.8 && !covered) wx_wear(albedo, rough, pos.xz, h, v_glow.a, v_more.x > 3.5);
		if (wx_grit > 0.5 && wx_inked < 0.5 && v_pos.w > 0.8 && !covered && kind != SLABS && kind != SMOOTH && (v_more.x == 3.0 || kind == GROUND && v_more.x < 1.5)) wx_street(albedo, rough, pos.xz, v_more.x == 3.0);
		vec3 slates = albedo;
		bool pitched = (kind == TILES || kind == PANEL && (v_kind.y == 4.0 || v_kind.y == 7.0)) && !covered;
		vec2 pw = covered ? vec2(0.0) : wx_surface(albedo, rough, metal, n, pos, v_pos.w, v_wet.x, v_wet.y, bias, pitched ? 0.0 : v_wet.w * (1.0 - glass), v_glow.a, 1.0 - dull);
		if (pitched && wx_snow > 0.02) pw *= 1.0 - billow(albedo, rough, metal, n, pos, v_pos.w, v_edge, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), kind == TILES ? h : clamp(dot(slates, vec3(0.3, 0.6, 0.1)) * 7.0, 0.0, 1.0));
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
#ifdef CUTAWAY
		albedo *= mix(0.2, 1.0, smoothstep(1.0, 1.07, peek_off(v_pos.xyz, low)));       // a dark rim, so that the window reads as one
#endif
		ALBEDO = to_output(albedo);
		ROUGHNESS = rough;
		if (dull > 0.0) SPECULAR = mix(0.12, 0.5, clamp(pw.x + pw.y, 0.0, 1.0));
		METALLIC = metal;
		vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		// In a tunnel: lamps every 10 m along the walls, and what they throw on the road.
		float along = (abs(n.y) < 0.5 ? UV.x : UV.y) * max(v_kind.z, 0.01), pool = 0.5 + 0.5 * cos(6.28318 * (along / 10.0 - 0.5));
		vec3 lamps = lx_lamp * (n.y < -0.5 ? 0.35 : 0.55 + 0.6 * pool * pool);
		vec3 above = covered ? lamps : hemisphere(n);
		bool painted = wx_paint.w > 0.0 && !covered && (kind == FACADE || kind == PANEL && v_kind.y < 7.5 || kind == ROOF || kind == TILES);
		vec3 coat = vec3(0.0);
		if (wx_deco.x > 0.5 && !painted && !covered) {
			bool ground = kind == GROUND || kind == LOOSE || kind >= SLABS;
			if (ground && v_pos.w > 0.8) {
				// Streets are two flat washes; what shows on them is the light.
				bool road = kind == SLABS || kind == SMOOTH || v_more.x > 2.5 && v_more.x < 4.5;
				float l = dot(albedo, vec3(0.3, 0.59, 0.11));
				albedo = mix(albedo, (wx_deco.x < 1.5 ? vec3(1.0) : vec3(0.62, 0.72, 1.15)) * (road ? 0.035 : paved ? 0.24 : 0.05), 0.72 * (1.0 - smoothstep(0.35, 0.5, l)));
				above *= 0.55;
			} else if (kind == PLAIN || kind == PROP) {
				// Stone, copper, posts: two tones, and light from the street on what looks down.
				float lit = pt_lit(face), u = dc_up(pos.y), foot = 0.4 * exp(-2.6 * u) + 0.6 * exp(-9.0 * u);
				coat = wx_deco.y * albedo * (face.y < -0.5 ? 0.75 : mix(0.035, mix(0.04, 0.45, foot), lit)) * (wx_deco.x < 1.5 ? vec3(0.8) : vec3(1.0, 0.84, 0.62));
				above *= 0.25;
			} else if (kind == WATER) { albedo *= 0.15; above *= 0.3; }
		}
		// In a dark film no lawn is green.
		if (wx_paint.z > 0.5 && !painted) albedo *= mix(vec3(1.0), vec3(0.55, 0.30, 0.50), wx_paint.w * smoothstep(0.01, 0.05, albedo.g - max(albedo.r, albedo.b)));
		// Snow lies on the paint as it is.
		float white = painted && wx_snow > 0.02 ? smoothstep(0.30, 0.55, dot(albedo, vec3(0.3, 0.59, 0.11))) * min(wx_snow * 4.0, 1.0) * smoothstep(0.2, 0.4, face.y) : 0.0;
		vec3 under_snow = albedo;
		if (painted) { coat = painting(kind, albedo, glass, face, pos, wall_at, vec4(wall_dx, wall_dy), cell, high, shop, (int(v_misc.w + 0.5) & 4) != 0, UV.y, whole) * (1.0 - white); albedo = mix(albedo, under_snow, white); if (wx_paint.z > 0.5) { albedo = mix(under_snow, albedo, wx_paint.w); coat *= wx_paint.w; white = mix(1.0, white, wx_paint.w); } ALBEDO = to_output(albedo); above *= white; }
		SKY_LIGHT(above);
		vec3 glow = albedo * (1.0 - metal) * above * SKY_PART + wx_reflect(pw, n, view, pos);
		glow += coat;
		if (glass > 0.0 || kind == WATER) {
			vec3 r = reflect(-view, n);
			glow += mix(wx_sky_h, wx_sky_m, clamp(r.y * 1.5, 0.0, 1.0)) * (0.05 + 0.6 * pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 4.0)) * (kind == WATER ? 0.8 : painted ? 0.25 * glass : glass) * smoothstep(-0.25, 0.15, r.y);
		}
		if (v_mode.z > 0.5 && !(painted && wx_paint.z < 0.5 && kind == FACADE && !shop)) {
			vec3 g = v_glow.rgb;
			if (v_mode.z < 1.5) g *= t.rgb;
			else if (v_mode.z < 2.5) {
				if (glass > 0.01 && v_glow.r > 0.001) {
					// Which way the bays count along the wall, as seen from the street.
					vec3 side = normalize(vec3(-n.z, 0.0, n.x));
					if (dot(dFdx(pos), side) * dFdx(UV.x) + dot(dFdy(pos), side) * dFdy(UV.x) < 0.0) side = -side;
					g = v_glow.r * glass * (0.4 + 2.4 * t.rgb) * room(cell, bay, int(v_mode.w + 0.5), shop, vec3(-dot(view, side), -view.y, max(dot(view, n), 0.05)));
					// In a dark film: fewer, in groups, and all of them warm.
					if (wx_paint.z > 0.5 && painted) g *= mix(vec3(1.0), (shop ? 1.0 : step(dice2(ivec3(stretch(cell, 3, 91), cell.y / 2, cell.z), 92).x, 0.42)) * vec3(1.35, 0.90, 0.48), wx_paint.w);
				} else g = vec3(0.0);
			}
			else if (kind == PANEL && v_kind.y > 4.5) g *= albedo * 1.6 * (0.75 + 0.5 * hash1(v_misc.z * 255.0 + 1.0));
			else if (v_mode.z < 3.5) g *= to_linear(look_up(2.0, v_mode.w, uv, dx, dy).rgb);
			glow += g;
		}
		EMISSION = to_output(glow);
	}
}
