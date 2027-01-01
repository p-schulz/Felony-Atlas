// Wet surfaces, puddles with ripples and sky reflections, snow (port of web/src/weather.js).
// Puddles form where a tileable noise lies below a water level; the level comes from the noise
// distribution (materials.json, puddle_levels), so wx_puddle stands for a covered fraction.
global uniform float wx_grit;              // 1: the gritty style, streets are damp, patched and littered
global uniform float wx_wet;
global uniform float wx_puddle;
global uniform float wx_soak;              // 0 .. 1: after long rain the puddles join to a thin sheet of water
global uniform float wx_rain;
global uniform float wx_time;
global uniform float wx_snow;
global uniform float wx_fall;              // how much snow is falling
global uniform vec3 wx_sky_z;
global uniform vec3 wx_sky_m;
global uniform vec3 wx_sky_h;
global uniform vec3 wx_glow;
global uniform vec4 wx_trail_box;          // middle x, z, 1 / span, half of what is valid (0: none) of the map of tracks
global uniform vec3 wx_track_box;          // x0, z0, 1 / size of the track mask
uniform sampler2D wx_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D wx_macro : filter_linear_mipmap_anisotropic, repeat_enable;     // shares of large patches, stains, grit, flaking paint
uniform sampler2D wx_trail : filter_linear, repeat_enable, hint_default_black;     // pressed down, pushed up, blown away
uniform sampler2D wx_track : filter_linear_mipmap, repeat_disable, hint_default_black;

float wx_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// Drops on the ground: the slope of their rings, and in z the splash itself.
vec3 wx_ripple(vec2 p, float t) {
	vec3 g = vec3(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 q = p * (k == 0 ? 2.7 : 4.1) + float(k) * 17.3;
		vec2 id = floor(q), f = fract(q) - 0.5;
		float h = wx_hash(id + float(k) * 5.1), beat = t * 0.9 + h, ph = fract(beat);
		id += floor(beat) * 7.0;                          // the next drop falls somewhere else
		vec2 d = f - (vec2(wx_hash(id + 3.7), wx_hash(id + 9.1)) - 0.5) * 0.5;
		float r = length(d), w = r - ph * 0.45;
		float ring = sin(w * 40.0) * exp(-w * w * 400.0) * (1.0 - ph);
		g.xy += (r > 1e-4 ? d / r : vec2(0.0)) * ring;
		float crown = r - 0.03 - ph * 0.5;
		g.z += (exp(-r * r * 2500.0) + 0.5 * exp(-crown * crown * 6000.0)) * (1.0 - smoothstep(0.05, 0.2, ph));
	}
	return g;
}

// The snow as it lies: drifts, ruts where wheels run, banks beside them, footprints where people
// walk. Returns its height (m); path: how deep in a rut, how close to the lane, how trodden.
// kind: windblown ripples, powder (x) and an icy crust (y) take turns.
vec2 wx_kind(vec2 p) {
	float a = texture(wx_noise, p.yx / 37.0 + 0.4).r, b = texture(wx_noise, p / 23.0 + 0.7).r;
	return vec2(smoothstep(0.50, 0.62, a), smoothstep(0.54, 0.66, b));
}
vec3 wx_steps(vec2 p) {
	vec2 d = abs(p - wx_trail_box.xy);
	return wx_trail_box.w > 0.0 && max(d.x, d.y) < wx_trail_box.w ? texture(wx_trail, p * wx_trail_box.z).rgb : vec3(0.0);
}
float wx_bed(vec2 p, float track, vec2 kind, out vec3 path) {
	float a = texture(wx_noise, p / 9.3).r, b = texture(wx_noise, p.yx / 2.1 + 0.3).r, c = texture(wx_noise, p / 0.55).r;
	float h = 0.16 * a + mix(0.045, 0.02, kind.y) * b + mix(0.011, 0.002, kind.y) * c;
	// The wind lays it in ridges, steep on one side.
	vec2 w = vec2(p.x * 0.88 + p.y * 0.47, p.y * 0.88 - p.x * 0.47);
	float r1 = fract(w.x * 1.15 + 2.6 * a + 1.1 * b + 0.25 * sin(w.y * 0.9));
	h += 0.034 * kind.x * smoothstep(0.0, 0.72, r1) * (1.0 - smoothstep(0.72, 1.0, r1)) * smoothstep(0.25, 0.6, b);
	// The crust breaks into plates.
	h += 0.014 * kind.y * smoothstep(0.47, 0.51, texture(wx_noise, p / 3.7 + 0.15).r);
	vec3 steps = wx_steps(p);
	h += 0.03 * steps.g - 0.075 * steps.r;
	path = vec3(0.0);
	if (track > 0.0) {
		vec2 t = texture(wx_track, (p - wx_track_box.xy) * wx_track_box.z).rg;
		// Red falls from 1 in the middle of a lane to 0 at 1.6 m.
		float d = (1.0 - t.r) * 1.6 + (b - 0.5) * 0.22, on = smoothstep(0.03, 0.12, t.r) * track;
		path.x = (1.0 - smoothstep(0.13, 0.36, abs(d - 0.74))) * on * smoothstep(0.12, 0.3, b + 0.25 * a);
		path.y = smoothstep(0.0, 0.45, t.r) * track;
		h += (0.05 * smoothstep(0.0, 0.1, t.r) * (1.0 - smoothstep(0.12, 0.34, t.r)) - 0.075 * path.x - 0.02 * path.y) * track;
		path.z = smoothstep(0.1, 0.7, t.g) * track * (1.0 - path.y);
		if (path.z > 0.01) {
			vec2 q = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) * 1.9, id = floor(q);
			vec2 f = fract(q) - 0.5 - 0.5 * (vec2(wx_hash(id + 1.3), wx_hash(id + 8.1)) - 0.5);
			float w = 6.28 * wx_hash(id + 4.4);
			f = vec2(f.x * cos(w) - f.y * sin(w), f.x * sin(w) + f.y * cos(w));
			h -= 0.012 * (1.0 - smoothstep(0.4, 1.1, length(f / vec2(0.32, 0.2)))) * path.z + 0.012 * path.z;       // many feet, long ago: only trodden
		}
	}
	return h;
}

// What traffic does to a road over the years: two dark, polished wheel paths in every lane, drops of
// oil between them, dust and grit where nobody drives. on: 1 for the road, less for its markings.
void wx_wear(inout vec3 albedo, inout float rough, vec2 p, float h, float on, bool paint) {
	float a = texture(wx_noise, p / 23.0).r, b = texture(wx_noise, p.yx / 5.1 + 0.2).r, c = texture(wx_noise, p / 0.83).r;
	float r = texture(wx_track, (p - wx_track_box.xy) * wx_track_box.z).r, d = (1.0 - r) * 1.6 + (b - 0.5) * 0.16, lane = smoothstep(0.02, 0.14, r) * on;
	float wheel = exp(-pow((d - 0.76) / 0.3, 2.0)) * lane * (0.55 + 0.9 * a), oil = exp(-d * d / 0.09) * lane * smoothstep(0.38, 0.72, b * 0.65 + a * 0.45);
	if (paint) {
		// Some streets were painted last year, others are due: that decides how far it has come off.
		vec4 far = texture(wx_macro, p / 41.0), m = texture(wx_macro, p / 2.7), q = texture(wx_macro, p.yx / 1.13 + 0.4);
		float old = 0.10 + 0.42 * far.r * far.r + 0.34 * wheel, px = length(fwidth(p));
		// It flakes along cracks and in chips, down to the asphalt; far away only the share of it is left.
		float chips = 0.55 * m.a + 0.45 * q.a, gone = mix(smoothstep(chips - 0.05, chips + 0.05, old), smoothstep(0.1, 0.9, old), smoothstep(0.04, 0.14, px));
		float dirt = smoothstep(0.62, 0.98, m.g) * 0.5 + smoothstep(0.7, 1.0, far.g) * 0.25, grey = 0.16 + 0.2 * q.b;
		// Smeared rubber along the wheel paths and where someone braked.
		albedo *= 1.0 - 0.45 * dirt; albedo = mix(albedo, albedo * vec3(0.82, 0.76, 0.66), grey);
		albedo *= 1.0 - 0.38 * wheel * smoothstep(0.25, 0.8, m.r);
		albedo = mix(albedo, vec3(0.105, 0.106, 0.108) * (0.8 + 0.4 * q.b), 0.93 * gone);
		rough = mix(rough, 0.93, gone);
		return;
	}
	float dust = (1.0 - smoothstep(0.0, 0.3, r)) * on * smoothstep(0.25, 0.7, 0.6 * b + 0.45 * a);
	albedo *= 1.0 - clamp(0.44 * wheel, 0.0, 0.55);
	albedo *= 1.0 - 0.42 * oil - 0.5 * smoothstep(0.6, 0.78, c) * exp(-d * d / 0.16) * lane * smoothstep(0.35, 0.6, a);
	albedo = mix(albedo, vec3(0.235, 0.205, 0.16) * (0.75 + 0.5 * c), 0.42 * dust * (1.15 - 0.6 * h));
	rough = clamp(rough - 0.22 * wheel - 0.25 * oil + 0.05 * dust, 0.05, 1.0);
}

// The gritty style: what a street collects beyond wear. Seams of tar, patches where someone dug and
// filled it again, grime, scraps of paper. road: 1 on the carriageway, 0 on pavements and yards.
void wx_street(inout vec3 albedo, inout float rough, vec2 p, bool road) {
	float px = max(length(dFdx(p)), length(dFdy(p)));
	vec4 far = texture(wx_macro, p.yx / 67.0 + 0.2), near = texture(wx_macro, p / 9.7 + 0.6);
	float grime = smoothstep(0.35, 0.95, 0.55 * far.g + 0.45 * near.r);
	albedo *= mix(1.10, road ? 0.62 : 0.56, grime); if (road) rough = clamp(rough - 0.12 * grime, 0.05, 1.0);
	if (road) {
		vec2 id = floor(p / 7.0);
		if (wx_hash(id + 2.2) < 0.34) {
			// Along the lane: that is the way the track mask does not change.
			vec2 c = (id + 0.5 + 0.3 * (vec2(wx_hash(id + 5.5), wx_hash(id + 8.8)) - 0.5)) * 7.0, u = (c - wx_track_box.xy) * wx_track_box.z, e = vec2(0.7 * wx_track_box.z, 0.0);
			vec2 g = vec2(textureLod(wx_track, u + e, 0.0).r - textureLod(wx_track, u - e, 0.0).r, textureLod(wx_track, u + e.yx, 0.0).r - textureLod(wx_track, u - e.yx, 0.0).r);
			if (dot(g, g) > 0.004) {
				g = normalize(g);
				vec2 d = p - c, half_ = vec2(0.5 + 0.7 * wx_hash(id + 3.1), 0.8 + 1.8 * wx_hash(id + 6.4));
				vec2 q = abs(vec2(dot(d, g), dot(d, vec2(-g.y, g.x)))) - half_;
				float edge = max(q.x, q.y) + 0.05 * (near.b - 0.5), in_ = 1.0 - smoothstep(-px, px, edge), seam = 1.0 - smoothstep(0.035, 0.035 + max(px, 0.02), abs(edge));
				albedo = mix(albedo, vec3(wx_hash(id + 1.7) < 0.7 ? 0.058 : 0.17) * (0.8 + 0.4 * near.b), 0.72 * in_);
				albedo = mix(albedo, vec3(0.018), 0.75 * seam); rough = mix(rough, 0.45, 0.7 * seam);
			}
		}
		// Two families of wandering lines, there only in some streets.
		vec2 u = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8);
		vec2 w = vec2(u.x + 2.3 * sin(u.y * 0.23) + 0.8 * sin(u.y * 0.61 + 1.7) + 0.2 * sin(u.y * 2.3), u.y + 1.9 * sin(u.x * 0.27 + 0.6) + 0.7 * sin(u.x * 0.73) + 0.2 * sin(u.x * 2.1 + 0.4));
		vec2 off = abs(mod(w, vec2(23.0, 31.0)) - vec2(11.5, 15.5)) * 0.8 + 0.03 * near.b;
		float tar = (1.0 - smoothstep(0.045, 0.045 + max(px, 0.015), min(off.x, off.y))) * smoothstep(0.55, 0.62, far.r + 0.15 * (near.r - 0.5));
		albedo = mix(albedo, vec3(0.016, 0.016, 0.018), 0.85 * tar); rough = mix(rough, 0.35, tar);
	}
	// Paper, cups, whatever was in someone's hand.
	if (px < 0.12) {
		vec2 q = p / 1.15, id = floor(q); float a = 6.28 * wx_hash(id + 0.9);
		if (wx_hash(id + 7.7) < (road ? 0.018 : 0.05) + 0.10 * smoothstep(0.6, 0.95, far.b)) {
			vec2 d = (fract(q) - 0.5 - 0.5 * (vec2(wx_hash(id + 4.1), wx_hash(id + 6.6)) - 0.5)) * 1.15;
			d = vec2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a));
			vec2 s = vec2(0.05, 0.07) + 0.09 * vec2(wx_hash(id + 11.0), wx_hash(id + 12.0));
			float in_ = 1.0 - smoothstep(-px * 0.5, px * 0.5, max(abs(d.x) - s.x, abs(d.y) - s.y) + 0.03 * (near.a - 0.5)), k = wx_hash(id + 13.0);
			vec3 c = k < 0.5 ? vec3(0.50, 0.48, 0.42) : k < 0.72 ? vec3(0.30, 0.21, 0.12) : k < 0.86 ? vec3(0.36, 0.06, 0.04) : vec3(0.07, 0.16, 0.30);
			albedo = mix(albedo, c * (0.65 + 0.6 * smoothstep(-0.05, 0.05, d.x + d.y)), in_); rough = mix(rough, 0.85, in_);
		}
	}
}

// k: how much it darkens when wet, puddle: puddles on flat parts, bias: fills earlier, snow:
// how much settles, track: wheel tracks keep it slushy (below 0: something that moves). up: how
// far the face looks up. seep: how damp the low spots stay in dry weather; paving only keeps the stain. Returns (puddle, wetness) for wx_reflect.
vec2 wx_surface(inout vec3 albedo, inout float rough, inout float metal, inout vec3 n, vec3 pos, float up, float k, float puddle, float bias, float snow, float track, float seep) {
	vec2 res = vec2(0.0), p = pos.xz;
	float px = max(length(dFdx(pos)), length(dFdy(pos)));       // m per pixel
	// Gritty streets never quite dry: damp patches in the low spots and along the seams.
	float damp = wx_grit > 0.5 && track >= 0.0 && up > 0.9 ? 0.85 * smoothstep(0.50, 0.72, 0.6 * texture(wx_noise, p.yx / 27.0 + 0.15).r + 0.4 * texture(wx_noise, p / 6.1).r) : 0.0;
	albedo *= 1.0 - 0.26 * damp * (1.0 - seep) * (1.0 - wx_wet);
	damp *= seep;
	if (k > 0.0 && wx_wet + wx_puddle + wx_soak + damp > 0.0005) {
		float flat_k = smoothstep(0.9, 0.985, up);
		float v = 0.7 * texture(wx_noise, p / 15.0).r + 0.3 * texture(wx_noise, vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) / 5.5).r - bias;
		float lev = wx_puddle * puddle, on = flat_k * step(0.0005, lev);
		float pud = (1.0 - smoothstep(lev - 0.016, lev + 0.004, v)) * on, deep = (1.0 - smoothstep(lev - 0.11, lev, v)) * on;
		float rim = (1.0 - smoothstep(lev, lev + 0.09, v)) * on;
		float w = clamp(max(max(wx_wet, damp), rim) * k, 0.0, 1.0);
		// Deeper water hides more of the ground and turns murky.
		albedo *= mix(1.0, 0.56, w) * mix(1.0, mix(0.52, 0.2, deep), pud);
		albedo += vec3(0.010, 0.011, 0.009) * pud * deep;
		rough = mix(mix(rough, 0.26 + 0.12 * v, w * 0.9), 0.045, pud);
		// The sheet: nearly all of a road, about half of what lies beside it. Puddles stay deeper.
		float sheet = 0.0;
		if (wx_soak > 0.001 && puddle > 0.0) {
			float top = mix(0.26, track > 0.5 ? 0.66 : 0.50, wx_soak);
			sheet = (1.0 - smoothstep(top - 0.10, top, v)) * flat_k * min(1.0, wx_soak * 4.0) * min(puddle, 1.0);
			// The grain of the asphalt stands out of it, and the light catches on it.
			rough = mix(rough, 0.20, 0.9 * sheet); albedo *= 1.0 - 0.45 * sheet * (1.0 - pud);
			n = normalize(vec3(n.x, n.y / (1.0 + 1.3 * sheet), n.z));
			float grain = sheet * (1.0 - pud) * (1.0 - smoothstep(0.012, 0.045, px));
			if (grain > 0.01) {
				vec2 q = p / 0.9; float a = texture(wx_noise, q).r;
				vec2 g = vec2(texture(wx_noise, q + vec2(0.008, 0.0)).r, texture(wx_noise, q + vec2(0.0, 0.008)).r) - a;
				n = normalize(n - vec3(g.x, 0.0, g.y) * 2.2 * grain);
				albedo *= 1.0 + (a - 0.5) * 0.9 * grain; rough = mix(rough, 0.34 - 0.24 * a, grain);
			}
		}
		n = normalize(mix(n, vec3(0.0, 1.0, 0.0), 0.85 * pud));       // a puddle covers the grain
		if (pud > 0.01 && px < 0.08) {                          // the wind on the water
			vec2 q = p / 1.7 + vec2(0.05, 0.03) * wx_time;
			float a = texture(wx_noise, q).r;
			n = normalize(n + vec3(texture(wx_noise, q + vec2(0.012, 0.0)).r - a, 0.0, texture(wx_noise, q + vec2(0.0, 0.012)).r - a) * pud * (0.12 + 0.35 * wx_rain));
		}
		float rip = sqrt(wx_rain) * (0.9 * max(pud, sheet) + 0.45 * w * flat_k * (1.0 - max(pud, sheet)));
		if (rip > 0.01 && px < 0.12) {
			vec3 g = wx_ripple(p, wx_time) * (1.0 - smoothstep(0.04, 0.12, px));
			n = normalize(n + vec3(g.x, 0.0, g.y) * rip * 0.6);
			albedo += vec3(0.4, 0.42, 0.45) * min(g.z, 1.0) * sqrt(wx_rain) * w * smoothstep(0.6, 0.95, up);
		}
		res = vec2(max(pud * (1.0 - 0.45 * wx_soak), 0.34 * sheet), w);
	}
	if (wx_snow > 0.001 && snow > 0.0 && pos.y > -40.0) {      // none in the stations (Below.EDGE)
		float v = 0.6 * texture(wx_noise, p * 0.09).r + 0.4 * texture(wx_noise, p * 0.41).r;
		float c = clamp(wx_snow * 1.45 - v * 0.6 + bias * 1.5, 0.0, 1.0);
		// Ragged where a face gets too steep to hold it.
		float s = smoothstep(0.04, 0.32, c) * smoothstep(0.3, 0.72, up + (v - 0.5) * 0.7 * (1.0 - smoothstep(0.8, 0.97, up))) * snow;
		vec3 path = vec3(0.0), steps = vec3(0.0);
		vec2 kind = vec2(0.0);
		if (track >= 0.0) { kind = wx_kind(p); steps = wx_steps(p); }
		float h = track < 0.0 ? 0.1 : wx_bed(p, track, kind, path), fresh = smoothstep(0.8, 1.0, wx_snow);
		vec3 white = mix(vec3(0.62, 0.70, 0.84), vec3(0.90, 0.92, 0.95), smoothstep(0.03, 0.17, h));
		if (track >= 0.0) {
			// Blue in the hollows, bright on the crests, a glassy crust here, grit and old leaves there.
			vec4 m = texture(wx_macro, p / 13.0), g = texture(wx_macro, p.yx / 3.1 + 0.3);
			white = mix(vec3(0.50, 0.60, 0.79), vec3(0.93, 0.95, 0.98), smoothstep(0.045, 0.165, h));
			white = mix(white, vec3(0.60, 0.73, 0.86), 0.45 * kind.y);
			white *= 1.0 - 0.16 * smoothstep(0.55, 0.95, m.g) - 0.22 * smoothstep(0.86, 0.97, g.b) * (1.0 - kind.x);
			// Where the wind took it, the ground shows.
			float bare = smoothstep(0.70, 0.88, 0.6 * m.r + 0.4 * g.a) * (1.0 - smoothstep(0.05, 0.13, h)) * (1.0 - 0.45 * fresh);
			s *= 1.0 - 0.8 * bare;
			// Pressed snow is dense and blue; under a wheel or a blast it is down to the ground.
			white = mix(white, vec3(0.40, 0.50, 0.68), 0.75 * steps.r);
			s *= 1.0 - max(0.9 * steps.b, 0.35 * steps.r * (1.0 - 0.6 * fresh));
		}
		if (path.y > 0.0) {
			float some = smoothstep(0.02, 0.25, wx_snow);
			vec3 slush = albedo * 0.5 + vec3(0.055, 0.057, 0.06);
			float cut = path.x * (0.95 - 0.35 * fresh), thin = path.y * (0.38 - 0.3 * fresh) * smoothstep(0.35, 0.7, v + 0.15);
			albedo = mix(albedo, slush, max(path.x, 0.6 * path.y) * some);
			rough = mix(rough, 0.2, path.x * some);
			res.y = max(res.y, 0.8 * path.x * some);
			s *= 1.0 - max(cut, thin);
			// What the wheels throw up makes it grey beside them.
			white = mix(white, vec3(0.50, 0.47, 0.44), smoothstep(0.0, 0.3, path.y) * (0.5 - 0.35 * fresh) * (0.5 + v));
		}
		white = mix(white, white * vec3(0.80, 0.81, 0.84), 0.6 * path.z);
		if (track >= 0.0 && px < 0.35) {
			float e = max(0.05, px * 1.5), near = 1.0 - smoothstep(0.12, 0.35, px);
			vec3 other;
			vec2 g = vec2(wx_bed(p + vec2(e, 0.0), track, kind, other), wx_bed(p + vec2(0.0, e), track, kind, other)) - h;
			n = normalize(n - vec3(g.x, 0.0, g.y) / e * 1.6 * s * near * smoothstep(0.5, 0.9, up));
			// Crystals that catch the light.
			vec2 id = floor(p * 38.0);
			float r = wx_hash(id), spark = step(0.988, r) * (1.0 - smoothstep(0.012, 0.03, px)) * (0.5 + 0.5 * sin(wx_time * 1.3 + r * 9000.0));
			white += spark * 0.9;
		}
		albedo = mix(albedo, white, s);
		rough = mix(rough, mix(0.88, 0.42, kind.y * (1.0 - path.y)), s);
		metal *= 1.0 - s;
		res *= 1.0 - s;
	}
	return res;
}
// The sky (and at night the glow of the street) in puddles and on wet ground.
vec3 wx_reflect(vec2 pw, vec3 n, vec3 view_world, vec3 pos) {
	if (pw.x + pw.y < 0.001) return vec3(0.0);
	vec3 r = reflect(-view_world, n);
	float up = clamp(r.y, 0.0, 1.0);
	vec3 sky = up < 0.5 ? mix(wx_sky_h, wx_sky_m, up * 2.0) : mix(wx_sky_m, wx_sky_z, up * 2.0 - 1.0);
	sky += wx_glow * (0.55 + 0.45 * (1.0 - up)) * (0.6 + 0.4 * wx_hash(floor(pos.xz * 0.12)));
	float f = 0.06 + 0.94 * pow(1.0 - clamp(dot(n, view_world), 0.0, 1.0), 5.0);
	return sky * f * (0.44 * pw.x + 0.16 * pw.y);
}
