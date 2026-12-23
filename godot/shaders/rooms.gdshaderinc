// Who is at home: what stands behind the windows of a wall and when its lights burn. A cell is a
// bay, a storey and a number for the wall. People live in flats of a few bays, go to bed at their
// own time and wander from room to room; offices are lit by the stretch, halls as a whole.
uvec3 stir(uvec3 v) {
	v = v * 1664525u + 1013904223u;
	v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
	v ^= v >> 16u;
	v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
	return v;
}
vec3 dice(ivec3 c) { return vec3(stir(uvec3(c + 4096)) >> 8u) / 16777216.0; }
vec3 dice2(ivec3 c, int salt) { return dice(ivec3(c.x + salt * 131, c.y + salt * 17, c.z)); }

float hash_t(float n) { return fract(sin(n * 91.3458) * 47453.5453); }

// Bays in stretches of about `n`, with uneven borders: the number of the stretch.
int stretch(ivec3 c, int n, int salt) {
	int x = c.x + 4096 + int(dice2(ivec3(0, c.y, c.z), salt).x * float(n)), k = x / n, r = x - k * n;
	float a = dice2(ivec3(k, c.y, c.z), salt + 1).x;
	return r == n - 1 && a < 0.4 ? k + 1 : r == n - 2 && a < 0.15 && n > 3 ? k + 1 : k;
}

// Roller blinds: most are up, some half down, a few shut; more of them at night. How far down.
float drop(ivec3 c) {
	vec3 r = dice2(c, 5);
	float shut = mix(0.05, 0.17, lx_night);
	return r.x < shut ? 1.0 : r.x < shut + 0.16 ? 0.12 + 0.6 * r.y : 0.0;
}
float blind(ivec3 c, float y, float w) { float d = 0.95 - 0.95 * drop(c); return d > 0.94 ? 0.0 : smoothstep(d - w, d + w, y + 0.001); }
vec3 slats(ivec3 c, float y, float w) {
	vec3 r = dice2(ivec3(0, 0, c.z & 255), 6);
	vec3 paint = r.x < 0.5 ? vec3(0.5, 0.49, 0.46) : r.x < 0.8 ? vec3(0.3, 0.29, 0.27) : vec3(0.24, 0.17, 0.11);
	return paint * (0.85 + 0.3 * dice2(c, 7).y) * mix(0.55 + 0.6 * fract(y * 48.0), 0.85, smoothstep(0.006, 0.02, w));
}

vec3 bulb(float k) {               // what people screw in: candles, warm white, white, cold
	return k < 0.3 ? vec3(1.0, 0.52, 0.2) : k < 0.68 ? vec3(1.0, 0.66, 0.34) : k < 0.88 ? vec3(1.0, 0.8, 0.56) : k < 0.96 ? vec3(0.86, 0.95, 1.05) : k < 0.98 ? vec3(0.9, 0.25, 0.75) : vec3(0.25, 0.7, 0.95);
}
// The light that comes out of a window at `p` (0 .. 1 in the bay); `ray`: along the wall, up, inward.
vec3 room(ivec3 c, vec2 p, int wall, bool shop, vec3 ray) {
	float late = lx_hour < 12.0 ? lx_hour + 24.0 : lx_hour, on = 0.0, tele = 0.0, strips = 0.0, deep = 4.0, first = 0.0, bays = 1.0;
	vec3 r = dice2(c, 11), tint, paper = vec3(0.85, 0.8, 0.72);
	if (shop) {                    // open until late, then only the window display
		int s = stretch(c, 3, 21);
		vec3 q = dice2(ivec3(s, 0, c.z), 22);
		on = late < 20.0 + 4.0 * q.x || late > 30.5 + q.x ? 1.25 : q.y < 0.7 ? 0.35 : 0.04;
		tint = mix(bulb(0.4 + 0.5 * q.z), vec3(1.0), 0.3); deep = 6.0; strips = 1.0;
	} else if (wall == 3) {        // offices: by the stretch, fewer as it gets late, and some lonely desk
		int s = stretch(c, 5, 31);
		vec3 q = dice2(ivec3(s, c.y, c.z), 32), whole = dice2(ivec3(0, c.y, c.z), 33);
		float share = mix(0.55, 0.13, smoothstep(17.5, 24.0, late)) + 0.4 * smoothstep(29.5, 31.5, late);
		on = whole.x < share * 0.4 || q.x < share * 0.8 ? step(0.07, r.x) * (0.75 + 0.3 * q.y) : r.x < 0.03 ? 0.5 : 0.0;
		tint = mix(vec3(1.0, 0.85, 0.64), vec3(0.8, 0.95, 1.05), step(0.45, whole.y)); deep = 6.5; strips = 1.0; paper = vec3(0.8);
	} else if (wall == 2) {        // a hall: all of it or nothing
		vec3 q = dice2(ivec3(stretch(ivec3(c.x, 0, c.z), 9, 41), 0, c.z), 42);
		on = q.x < 0.42 ? (0.4 + 0.3 * q.y) * (0.85 + 0.3 * r.y) : 0.0;
		tint = q.z < 0.4 ? vec3(1.0, 0.6, 0.25) : vec3(0.8, 1.0, 0.92); deep = 9.0;
	} else {
		// Stairs: one column of a house, dim, all storeys at once and only while someone climbs them.
		int s = stretch(ivec3(c.x, 0, c.z), 7, 51);
		vec3 q = dice2(ivec3(s, 0, c.z), 52);
		if (((c.x % 7) + 7) % 7 == int(q.x * 7.0)) {
			on = dice2(ivec3(s, int(late * 6.0 + q.y * 8.0), c.z), 53).x < 0.3 ? 0.42 : 0.0;
			tint = vec3(1.0, 0.86, 0.6); deep = 2.2; paper = vec3(0.7, 0.72, 0.68);
		} else {
			ivec3 flat_ = ivec3(stretch(c, 3, 61), c.y, c.z);
			vec3 who = dice2(flat_, 62), how = dice2(flat_, 63);
			float up = smoothstep(16.0, 17.0, late) * step(16.0 + 3.5 * who.x, late) * step(late, 21.6 + 4.6 * who.y * (0.4 + 0.6 * who.y)) + step(29.2 + 3.0 * who.z, late);
			// Two bays may be one room.
			ivec3 a = c;
			int pair = c.x + int(how.z * 2.0);
			if (dice2(ivec3(pair >> 1, c.y, c.z), 64).x < 0.4 && stretch(ivec3((pair ^ 1) - int(how.z * 2.0), c.y, c.z), 3, 61) == flat_.x) { a.x = pair >> 1; a.y += 512; first = float(pair & 1); bays = 2.0; }
			vec3 q = dice2(a, 65), now = dice2(ivec3(a.x, a.y, c.z), 66 + int(late * 1.5 + q.x * 3.0));
			on = up > 0.5 ? step(now.x, 0.56) * (0.28 + 0.95 * q.y * q.y) : how.x < 0.05 && now.x < 0.4 ? 0.35 : 0.0;
			tint = bulb(fract(how.y + (q.z < 0.25 ? q.z * 3.0 : 0.0)));
			if (up > 0.5 && now.y < 0.09) {       // the television
				float t = wx_time * 1.7 + 40.0 * q.x;
				tele = 0.25 + 0.3 * mix(hash_t(floor(t)), hash_t(floor(t) + 1.0), smoothstep(0.0, 0.25, fract(t))); on *= 0.12;
			}
			deep = 3.2 + 1.6 * q.z;
			paper = mix(vec3(0.95, 0.88, 0.76), q.x < 0.5 ? vec3(0.9, 0.9, 0.86) : how.x < 0.4 ? vec3(0.8, 0.5, 0.36) : how.x < 0.7 ? vec3(0.55, 0.7, 0.6) : vec3(0.86, 0.72, 0.42), 0.65);
		}
	}
	if (on + tele <= 0.0) return vec3(0.0);
	// Follow the look into the room to the wall, floor or ceiling it meets (m).
	vec3 size = vec3(3.0 * bays, 2.8, deep), o = vec3((first + p.x) * 3.0, clamp(p.y, 0.02, 0.98) * 2.8, 0.0);
	vec3 d = normalize(ray); d += vec3(lessThan(abs(d), vec3(1e-4))) * 1e-4;
	vec3 far = (mix(vec3(0.0), size, step(0.0, d)) - o) / d;
	float t = min(far.x, min(far.y, far.z));
	vec3 at = o + d * t, lamp = vec3(size.x * (0.3 + 0.4 * r.y), 2.3, deep * (0.3 + 0.35 * r.z));
	vec3 col = far.y <= t && d.y < 0.0 ? mix(vec3(0.42, 0.27, 0.16), vec3(0.4, 0.4, 0.42), step(0.5, r.x)) : far.y <= t ? vec3(0.95) : paper;
	// Cupboards, beds, tables: blocks that stand in the way of the light.
	vec3 thing = dice2(ivec3(ivec2(floor(at.xz / vec2(0.9, 1.1))), c.x * 7 + c.y * 131 + c.z), 71);
	if (far.y <= t && d.y < 0.0) col = thing.x < 0.45 ? mix(vec3(0.16, 0.12, 0.09), thing.y < 0.5 ? vec3(0.75, 0.7, 0.62) : vec3(0.4, 0.2, 0.18), thing.z) : col;
	else if (far.y > t && at.y < 0.6 + 1.5 * thing.y && thing.x < 0.5) col *= 0.3 + 0.35 * thing.z;
	vec3 v = at - lamp;
	float shine = strips > 0.5 ? (0.3 + 0.3 * at.y / 2.8) * (0.75 + 0.5 * smoothstep(1.2, 0.2, abs(fract(at.x / 3.0) * 3.0 - 1.5))) : 2.1 / (1.1 + dot(v, v));
	vec3 light = col * tint * on * shine * 1.7;
	// The lamp itself, or the tubes along the ceiling.
	if (strips < 0.5) { vec3 e = o - lamp; float b = dot(e, d), q = dot(e, e) - b * b; if (b < 0.0) light += tint * on * 2.2 * smoothstep(0.05, 0.02, q); }
	light += tele * vec3(0.35, 0.6, 1.2) * col * (0.5 + 0.8 * at.y / 2.8);
	// Curtains drawn to the sides or all the way glow in their own colour.
	if (wall < 2 && !shop) {
		vec3 q = dice2(c, 81);
		float edge = q.x < 0.3 ? 0.0 : q.x < 0.75 ? 0.16 + 0.1 * q.y : 0.5, x = min(p.x, 1.0 - p.x) - 0.3 * step(edge, 0.4) * step(0.01, edge);
		float cloth = edge > 0.0 ? 1.0 - smoothstep(edge - 0.01, edge, x) : 0.0;
		vec3 dye = q.z < 0.45 ? vec3(0.95, 0.9, 0.8) : q.z < 0.6 ? vec3(0.95, 0.5, 0.3) : q.z < 0.75 ? vec3(0.9, 0.75, 0.3) : q.z < 0.87 ? vec3(0.5, 0.65, 0.85) : vec3(0.6, 0.8, 0.5);
		light = mix(light, (tint * on + tele * vec3(0.3, 0.5, 1.0)) * dye * (0.42 + 0.16 * sin(p.x * 95.0 + 4.0 * q.y)) * (0.7 + 0.5 * p.y), cloth * 0.92);
	}
	return light;
}
