// The static world. One shader for all materials of a render pass: CUSTOM0 of a vertex holds
// the material index (r, low bits of b), the class index (g), flags for facades (b) and a hash
// of the building, tree and so on (a); the look of a material is one row of `looks` (see
// scripts/world/materials.gd for the columns). Painted surfaces have several looks, picked per
// building or blended over the ground, and their height in alpha: it gives relief, tells glass
// from wall and lets water stand in the joints.
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
#include "rooms.gdshaderinc"

uniform sampler2D looks : filter_nearest, repeat_disable;
uniform sampler2D classes : filter_nearest, repeat_disable;
uniform sampler2DArray fine : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray mid : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float relief = 1.0;
uniform vec3 verge_box = vec3(0.0);     // x0, z0, 1 / size of it
uniform sampler2D verges : filter_linear, repeat_disable, hint_default_white;    // 5 m to the border of the grass = 1

const int PLAIN = 0, GROUND = 1, FACADE = 2, ROOF = 3, TILES = 4, LEAVES = 5, WATER = 6, PROP = 7, LOOSE = 8;

varying flat vec4 v_mode;     // map (0 none, 1 fine, 2 mid, 3 atlas), layer, glow (0 none, 1 map, 2 windows, 3 mid, 4 flat), glow layer (facades: the kind of wall)
varying flat vec4 v_albedo;   // colour, roughness
varying flat vec4 v_wet;      // k, puddle, bias, snow
varying flat vec4 v_glow;     // colour x strength, track
varying flat vec4 v_misc;     // metal, unit, hash, flags
varying flat vec4 v_kind;     // kind, relief in m, m per tile, macro variation
varying flat vec4 v_more;     // tint of the walls (x = 2: grass, 3: road, 4: its markings, 5: steel stairs, 6: steps), second layer (or the ground floor's, -1 none)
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
	vec4 b = texelFetch(looks, ivec2(4, m), 0);            // glow colour, flags: 1 unit, 2 lift, 4 spin, 8 grass, 16 road, 32 its markings, 64 steel stairs, 128 steps
	int flags = int(b.a + 0.5);
	v_glow = vec4(b.rgb * (a.x + a.y * lx_night), a.w);
	v_misc = vec4(a.z, float(flags & 1), CUSTOM0.a, float(code >> 2));
	v_kind = texelFetch(looks, ivec2(5, m), 0);
	v_more = vec4(1.0, 1.0, 1.0, -1.0);
	int kind = int(v_kind.x + 0.5);
	if (kind != PROP) {
		vec4 l0 = texelFetch(looks, ivec2(6, m), 0), l1 = texelFetch(looks, ivec2(7, m), 0);
		int h = int(hash1(CUSTOM0.a * 255.0) * 8.0);
		if (v_mode.x > 0.5 && v_mode.x < 2.5) v_mode.y = l0.x;
		if (kind == GROUND || kind == LOOSE) { v_more.w = l0.y; if ((flags & 8) != 0) v_more.x = 2.0; }
		else if (kind == LEAVES) {
			if (l0.y + l0.z > 0.5) v_mode.y = pick(l0, h & 3);
			v_albedo.rgb *= mix(vec3(0.8, 0.86, 0.85), vec3(1.2, 1.08, 0.95), hash1(CUSTOM0.a * 255.0 + 5.0)) ;
		} else if (kind == ROOF || kind == TILES) { v_mode.y = h < 4 ? pick(l0, h) : pick(l1, h - 4); v_more.rgb = vec3(0.82 + 0.32 * hash1(CUSTOM0.a * 255.0 + 9.0)); }
		else if (kind == FACADE) {
			int f = code >> 2, wall = int(l1.w + 0.5);
			v_mode.y = pick(l0, h & 3); v_mode.w = l1.w;
			v_more.rgb = paint(wall, CUSTOM0.a);
			// The ground floor: shops under a shop sign and in offices, else a house entrance.
			bool shop = (f & 2) != 0;
			if ((f & 1) == 0 && wall != 2) v_more.w = shop ? ((h & 4) != 0 ? l1.y : l1.z) : l1.x;
		}
	}
	if ((flags & 240) != 0) v_more.x = (flags & 16) != 0 ? 3.0 : (flags & 32) != 0 ? 4.0 : (flags & 64) != 0 ? 5.0 : 6.0;
	if ((flags & 4) != 0) {
		float t = wx_time * 7.0, c = cos(t), s = sin(t);
		vec2 q = UV - 0.5;
		UV = vec2(q.x * c - q.y * s, q.x * s + q.y * c) + 0.5;
	}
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
// Height of a pixel: alpha, or for props (alpha is their opacity) how bright it is.
float height_of(vec4 t, bool prop) { return prop ? sqrt(dot(t.rgb, vec3(0.3, 0.6, 0.1))) : t.a; }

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

void fragment() {
	int kind = int(v_kind.x + 0.5);
	bool prop = kind == PROP, covered = int(v_misc.w + 0.5) >= 8;
#ifdef CUTAWAY
	if (!IN_SHADOW_PASS && cut_away(v_pos.xyz, FRAGCOORD.xy, covered ? 3.4 : 2.6)) discard;
#endif
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), pos = v_pos.xyz;
	vec2 uv = UV, uv2;
	float layer = v_mode.y, layer2 = -1.0;
	ivec3 cell = ivec3(0); vec2 bay = vec2(0.0); bool shop = false;
	if (kind == TILES) {
		// Rows across the slope, whichever way the roof faces.
		vec2 d = length(n.xz) > 0.02 ? normalize(n.xz) : vec2(0.0, 1.0);
		uv = vec2(dot(pos.xz, vec2(-d.y, d.x)), dot(pos.xz, d) / max(n.y, 0.2)) / v_kind.z;
	} else if (kind == LEAVES) {
		vec3 a = abs(n);
		uv = (a.y > a.x && a.y > a.z ? pos.xz : a.x > a.z ? vec2(pos.z, -pos.y) : vec2(pos.x, -pos.y)) / v_kind.z;
	}
	vec2 dx = dFdx(uv), dy = dFdy(uv), dx2 = dx, dy2 = dy;
	if (v_misc.y > 0.5 && v_mode.x < 2.5) uv = clamp(uv, vec2(0.004), vec2(0.996));
	if (kind == FACADE) {
		// Bays and floors: each shows one of the four of its layer.
		vec2 q = vec2(uv.x, max(-uv.y - 0.1, 0.004)), c = floor(q), f = q - c;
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
	} else if (kind == GROUND) { uv2 = uv; layer2 = v_more.w; }
	else if (kind == LOOSE) {        // turned, so that the pattern does not repeat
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
	float h = height_of(t, prop), bump = v_kind.y * relief;
	if (bump > 0.0 && v_mode.x > 0.5 && v_mode.x < 2.5 && lx_semantic < 0.5) {
		// Relief from the height, while its pixels are larger than those of the screen.
		float e = v_mode.x < 1.5 ? 1.0 / 1024.0 : 1.0 / 512.0, near = 1.0 - smoothstep(1.5, 5.0, max(length(dx), length(dy)) / e);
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
				n = normalize(n - grad / max(1.0, length(grad) / 1.2));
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
		vec3 albedo = v_albedo.rgb * t.rgb;
		float rough = v_albedo.a, metal = v_misc.x, glass = 0.0, bias = v_wet.z;
		if (v_kind.w > 0.0) albedo *= 1.0 + v_kind.w * 1.6 * (0.5 * texture(wx_noise, pos.xz / 97.0 + pos.y / 71.0).r + 0.5 * texture(wx_noise, pos.zx / 29.0 + pos.y / 23.0).r - 0.5);
		if (kind == FACADE) {
			glass = 1.0 - smoothstep(0.1, 0.2, h);
			// Roller blinds, down as far as someone cared to pull them.
			if (glass > 0.0 && int(v_mode.w + 0.5) < 2 && !shop) {
				float shut = glass * blind(cell, bay.y, fwidth(bay.y));
				albedo = mix(albedo, slats(cell, bay.y, fwidth(bay.y)), shut); glass -= shut;
			}
			albedo *= mix(vec3(1.0), v_more.rgb, smoothstep(0.42, 0.47, h) * (1.0 - smoothstep(0.74, 0.8, h)));
			rough = mix(max(rough, 0.75), 0.12, glass); metal *= 0.3 * (1.0 - glass);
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
		if (v_more.x > 4.5) stairs(albedo, rough, uv * v_kind.z, t.rgb);
		else if (v_more.x > 2.5 && v_pos.w > 0.8 && !covered) wx_wear(albedo, rough, pos.xz, h, v_glow.a, v_more.x > 3.5);
		vec2 pw = covered ? vec2(0.0) : wx_surface(albedo, rough, metal, n, pos, v_pos.w, v_wet.x, v_wet.y, bias, v_wet.w * (1.0 - glass), v_glow.a);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ALBEDO = to_output(albedo);
		ROUGHNESS = rough;
		METALLIC = metal;
		vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		// In a tunnel: lamps every 10 m along the walls, and what they throw on the road.
		float along = (abs(n.y) < 0.5 ? UV.x : UV.y) * max(v_kind.z, 0.01), pool = 0.5 + 0.5 * cos(6.28318 * (along / 10.0 - 0.5));
		vec3 lamps = lx_lamp * (n.y < -0.5 ? 0.35 : 0.55 + 0.6 * pool * pool);
		vec3 glow = albedo * (1.0 - metal) * (covered ? lamps : hemisphere(n)) + wx_reflect(pw, n, view, pos);
		if (glass > 0.0 || kind == WATER) {
			vec3 r = reflect(-view, n);
			glow += mix(wx_sky_h, wx_sky_m, clamp(r.y * 1.5, 0.0, 1.0)) * (0.05 + 0.6 * pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 4.0)) * (kind == WATER ? 0.8 : glass) * smoothstep(-0.25, 0.15, r.y);
		}
		if (v_mode.z > 0.5) {
			vec3 g = v_glow.rgb;
			if (v_mode.z < 1.5) g *= t.rgb;
			else if (v_mode.z < 2.5) {
				if (glass > 0.01 && v_glow.r > 0.001) {
					// Which way the bays count along the wall, as seen from the street.
					vec3 side = normalize(vec3(-n.z, 0.0, n.x));
					if (dot(dFdx(pos), side) * dFdx(UV.x) + dot(dFdy(pos), side) * dFdy(UV.x) < 0.0) side = -side;
					g = v_glow.r * glass * (0.4 + 2.4 * t.rgb) * room(cell, bay, int(v_mode.w + 0.5), shop, vec3(-dot(view, side), -view.y, max(dot(view, n), 0.05)));
				} else g = vec3(0.0);
			}
			else if (v_mode.z < 3.5) g *= to_linear(look_up(2.0, v_mode.w, uv, dx, dy).rgb);
			glow += g;
		}
		EMISSION = to_output(glow);
	}
}
