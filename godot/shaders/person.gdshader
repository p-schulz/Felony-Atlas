// Skin and clothes of people, see person.gdshaderinc. What the sheets show and where on the body it
// is: tools/paint-people.py. The alpha of a sheet says where the colour of this person applies.
shader_type spatial;
render_mode diffuse_lambert;
stencil_mode write, compare_always, 1;      // it moves: ink_things.gdshader
#include "light.gdshaderinc"
#include "person.gdshaderinc"
#include "paint.gdshaderinc"
uniform sampler2D faces : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tops : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap, repeat_disable;      // of head and hands close by, baked by tools/sculpt-people.py
uniform sampler2D limbs : source_color, filter_linear_mipmap, repeat_disable;
const vec3 IRIS[6] = { vec3(0.10, 0.045, 0.018), vec3(0.055, 0.024, 0.012), vec3(0.13, 0.24, 0.36), vec3(0.10, 0.19, 0.10), vec3(0.17, 0.11, 0.035), vec3(0.20, 0.25, 0.27) };
global uniform float lx_neon;      // share of people with light in their clothes (eras)
varying flat int v_row;
varying flat int v_kind;
varying vec3 v_rest;               // the place on the body, m
varying vec3 v_out;                // the normal there
varying vec2 v_bump;               // the place on it, 0: none
varying vec3 v_part;               // arm, corners in the shade, nails

void vertex() {
	v_row = int(INSTANCE_CUSTOM.x + 0.5); v_kind = int(round(CUSTOM0.w * 255.0));
	if (v_kind == 1 && INSTANCE_CUSTOM.y > 0.5) v_kind = 4;                                // tails of a coat
	v_rest = VERTEX; v_out = NORMAL; v_bump = CUSTOM1.xy;
	float arm;
	embody(VERTEX, NORMAL, CUSTOM0, UV, v_row, arm);
	v_part = vec3(arm, UV2);
}

uniform sampler2DArray fabrics : filter_linear_mipmap_anisotropic, repeat_enable;      // threads: tools/weave-fabrics.py
const float TILE[8] = { 0.045, 0.055, 0.050, 0.040, 0.060, 0.070, 0.060, 0.090 };      // m
// n leans as the picture b says, in the frame its place (dx, dy: the gradients) has on the surface.
vec3 lean(vec3 n, vec3 face, vec3 along, vec3 over, vec2 dx, vec2 dy, vec2 b) {
	vec3 p = cross(over, face), q = cross(face, along), t = p * dx.x + q * dy.x, u = -(p * dx.y + q * dy.y);
	float size = max(dot(t, t), dot(u, u));
	return size > 0.0 ? normalize((t * b.x + u * b.y) * inversesqrt(size) * sign(dot(cross(along, over), face)) + n * sqrt(max(1.0 - dot(b, b), 0.05))) : n;
}
float dice(vec2 p) { return fract(sin(dot(floor(p), vec2(12.9, 78.2))) * 4375.5); }
// A picture on a sheet; the gradients of what runs through it without a break, as cells must not bleed at their borders.
vec4 cell(sampler2D s, vec2 uv, vec2 at, vec2 n, vec2 inset) { vec2 dx = dFdx(uv) / n, dy = dFdy(uv) / n; vec4 t = textureGrad(s, (at + clamp(uv, inset, 1.0 - inset)) / n, dx, dy); t.rgb = to_linear(t.rgb); return t; }
// Woven, printed and knitted patterns. p: place on the piece, h: what the person likes.
vec3 pattern(vec3 dye, vec2 p, float h, int top, inout float gloss) {
	vec3 other = h * 7.0 - floor(h * 7.0) < 0.5 ? dye * 0.35 : mix(dye, vec3(0.75), 0.6);
	if (top == 5) { if (h < 0.4) { gloss = 0.40; dye *= 0.55 + 0.25 * dice(p * vec2(90.0, 60.0)); } else if (h < 0.55) dye = mix(dye, other, step(0.60, 1.0 - p.y) * 0.85); return dye; }
	if (top == 6) { if (h < 0.4) { vec2 q = abs(fract(p * vec2(10.0, 6.0)) - 0.5); dye = mix(dye * (1.0 - 0.30 * step(0.36, q.x)), other, 0.45 * max(step(0.46, q.x), step(0.46, q.y))); } return dye; }
	if (top == 4 || top == 7) return dye;
	if (h < 0.14) { vec2 q = step(vec2(0.5), fract(p * vec2(16.0, 9.0))); dye = mix(dye, other, 0.4 * (q.x + q.y)); }                 // checked
	else if (h < 0.24 && top == 0) dye = mix(dye, other, step(0.6, fract(p.y * 8.0)));                                               // hoops
	else if (h < 0.32) dye = mix(dye, other, step(0.8, fract(p.x * 24.0)) * 0.8);                                                    // pinstripes
	else if (h < 0.40 && top != 1) dye = mix(dye, other, step(0.62, p.y) * 0.9);                                                     // two halves
	else if (h < 0.46) { float k = dice(p * vec2(9.0, 6.0) + 0.35 * sin(p.yx * 23.0)); dye = mix(dye, other, step(0.6, k)); dye *= 1.0 - 0.45 * step(0.85, k); }      // camouflage
	else if (h < 0.56) { vec2 q = abs(fract(p * vec2(10.0, 6.0)) - 0.5); dye = mix(dye * (1.0 - 0.35 * step(0.36, q.x)), other, 0.75 * max(step(0.45, q.x), step(0.45, q.y))); }      // tartan
	return dye;
}
// How far p is from the line between two points.
float stroke_(vec2 p, vec2 a, vec2 b) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)); }
void fragment() {
	vec3 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!IN_SHADOW_PASS && cut_away(at, FRAGCOORD.xy, 4.6)) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(COLOR.rgb); }
	else {
		vec4 shirt = look_up(LOOKS, v_row), legs = look_up(LOOKS + 1, v_row), skin = look_up(LOOKS + 2, v_row), hair = look_up(LOOKS + 3, v_row), shoe = look_up(LOOKS + 4, v_row), mood = look_up(LOOKS + 5, v_row), cut = look_up(LOOKS + 6, v_row), under = look_up(LOOKS + 13, v_row);
		// Ink knows few tones: no skin is so dark there, by day or by night, that a face is lost in it.
		float pen = max(wx_inked, wx_ink_moves);
		skin.rgb *= mix(1.0, max(1.0, 0.11 / max(dot(skin.rgb, vec3(0.3, 0.59, 0.11)), 0.01)), pen);
		vec3 p = v_rest, albedo = skin.rgb;
		// The fine form: what tools/sculpt-people.py baked, here for its gradients.
		vec3 form = texture(bumps, v_bump).xyz * 2.0 - 1.0, along = dFdx(VERTEX), over = dFdy(VERTEX);
		vec2 bx = dFdx(v_bump), by = dFdy(v_bump);
		float gloss = 0.9, shine = 0.25, side = p.z > 0.0 ? 1.0 : -1.0, h = fract(mood.y);
		int top = int(shirt.w + 0.5);
		bool bare = false;
		int stuff = -1;                                                                      // which fabric
		vec2 place = vec2(0.0); float round_m = 1.0;                                          // where on it: part of the way round, m along; how far round is
		float throat = 0.0, stroke = -1.0;                                                   // of a face in ink: 0 drawn, 1 hinted at, 2 teeth
		float thread = 0.0, worn = floor(look_up(LOOKS + 8, v_row).z + 0.5);                 // 1 a quilted jacket, 2 gloves, 4 tights
		// All sheets are looked up here, outside of branches, for their gradients.
		vec3 q = p - vec3(0.03, 1.63, 0.0);                                                  // from the middle of the head
		vec2 fu = vec2(0.5 - q.z / 0.2, (0.10 - q.y) / 0.22);
		vec4 face = cell(faces, fu, vec2(mod(skin.w, 4.0), floor(skin.w / 4.0 + 0.01)), vec2(4.0, 8.0), vec2(0.004));
		float out_ = abs(p.z), reach = dot(vec2(out_ - 0.19, p.y - SHOULDER), vec2(0.643, -0.766)), across = dot(vec2(out_ - 0.19, p.y - SHOULDER), vec2(0.766, 0.643));
		float turn = atan(across, p.x) / TAU + 0.25;                                         // round the arm, 0.25 is ahead
		vec2 tu = vec2(0.5 - p.z / 0.42, (1.54 - p.y) / 0.70), lu = vec2((out_ + 0.018) / 0.22, (1.04 - p.y) / 1.0), su = vec2((reach + 0.08) / 0.64, clamp(turn, 0.0, 1.0));
		vec4 torso = cell(tops, tu, vec2(shirt.w, v_out.x > 0.0 ? 0.0 : 1.0), vec2(8.0, 2.0), vec2(0.004));
		float sleeve_kind = top == 1 || top == 2 ? 1.0 : top == 3 || top == 5 ? 2.0 : top == 7 ? 3.0 : 0.0;
		vec4 arm = cell(limbs, su, vec2(sleeve_kind, 1.0), vec2(4.0, 2.0), vec2(0.004)), leg = cell(limbs, lu, vec2(legs.w * 2.0 + (v_out.x > 0.0 ? 0.0 : 1.0), 0.0), vec2(8.0, 2.0), vec2(0.008, 0.002));
		if (v_kind == 2) {
			bare = true;
			vec3 t = mix(face.rgb, face.rgb * skin.rgb, face.a);
			float front = smoothstep(0.012, 0.035, q.x) * smoothstep(0.10, 0.42, v_out.x + 0.5 * smoothstep(0.062, 0.040, abs(q.z)));
			albedo = mix(skin.rgb * vec3(0.94, 0.90, 0.89), t, front);
			// Below the chin the picture runs out into the skin of the neck.
			throat = smoothstep(-0.076, -0.100, q.y + 0.25 * max(q.x - 0.05, 0.0) - 0.30 * max(0.02 - q.x, 0.0));
			albedo = mix(albedo, skin.rgb * (0.96 + 0.08 * dice(p.yz * 300.0 + p.x * 90.0)), throat);
			// Eyes: the iris looks around, the lid comes down over it.
			vec2 e = vec2(abs(q.z) - 0.0315, q.y - 0.004); float hand = q.z > 0.0 ? -1.0 : 1.0;
			if (front > 0.5 && abs(e.x) < 0.021 && abs(e.y) < 0.013) {
				float white = smoothstep(0.75, 0.35, face.a), px = clamp(fwidth(q.y), 2e-4, 7e-4);
				vec2 g = e - vec2(mood.w * hand * 0.0050, 0.0010 + 0.0003);
				float d = length(g), ring = smoothstep(0.0061 + px, 0.0061 - px, d) * white;
				vec3 tone = IRIS[int(cut.w + 0.5)];
				tone = tone * (0.55 + 0.9 * smoothstep(0.0022, 0.0055, d)) * (0.8 + 0.4 * sin(atan(g.y, g.x) * 23.0) * smoothstep(0.0015, 0.004, d));
				tone *= 1.0 - 0.75 * smoothstep(0.0046, 0.0061, d); tone *= smoothstep(0.0024 - px, 0.0024 + px, d);
				tone *= 1.0 - 0.45 * smoothstep(0.0015, 0.006, e.y);
				albedo = mix(albedo, tone, ring);
				float lid = 0.0085 - 0.0135 * mood.z - 0.10 * abs(e.x) * mood.z, in_ = 1.0 - smoothstep(0.9, 1.08, length(e / vec2(0.0158, 0.0088)));
				float shut = in_ * smoothstep(lid - px, lid + px, e.y) * step(0.02, mood.z);
				albedo = mix(albedo, skin.rgb * vec3(0.86, 0.76, 0.74), shut);
				albedo = mix(albedo, vec3(0.02, 0.013, 0.01), in_ * smoothstep(0.0012 + px, 0.0003, abs(e.y - lid)) * step(0.02, mood.z) * 0.9);
				float glint = smoothstep(0.0013 + px, 0.0007, length(q.yz - vec2(0.0070, sign(q.z) * 0.0315 - 0.0022))) * white * (1.0 - shut);
				albedo += glint * 0.8; gloss = mix(gloss, 0.15, white * (1.0 - shut)); shine = 0.5;
			}
			// The mouth, when it is open: dark, and teeth at the top.
			vec4 says = look_up(LOOKS + 12, v_row);
			float grim = snarl(says), open = mix(says.x, 0.78, grim);
			if (open > 0.02 && front > 0.5 && abs(q.z) < 0.0215) {
				float gap = smoothstep(-0.0645, -0.0685, q.y + 0.0017 - 6.9 * q.z * q.z), in_ = smoothstep(0.10, 0.18, gap) * smoothstep(0.92, 0.84, gap) * smoothstep(0.0215, 0.0190, abs(q.z)) * smoothstep(0.02, 0.10, open);
				vec3 deep = mix(vec3(0.055, 0.012, 0.012), vec3(0.34, 0.31, 0.26) * (1.0 - 0.5 * smoothstep(0.35, 0.5, abs(fract(q.z / 0.0068) - 0.5))), smoothstep(0.46, 0.40, gap) * smoothstep(0.017, 0.013, abs(q.z)));
				// Of whoever attacks one sees both rows, closed.
				float rows = smoothstep(0.07, 0.03, abs(gap - 0.52)), gaps = smoothstep(0.38, 0.5, abs(fract(q.z / 0.0062) - 0.5));
				deep = mix(deep, vec3(0.74, 0.70, 0.60) * (1.0 - 0.75 * rows) * (1.0 - 0.55 * gaps) * (1.0 - 0.5 * smoothstep(0.012, 0.021, abs(q.z))), grim);
				albedo = mix(albedo, deep, in_); gloss = mix(gloss, 0.35, in_);
			}
			// In ink a face is a draft in pencil, as the filter leaves nothing of the painted one: lids, brows, the foot of the
			// nose, a mouth, and close enough the lines one starts with. Thin, but never less than a pixel. Nearer still it
			// keeps the face above.
			float wide = max(length(vec2(dFdx(q.y), dFdy(q.y))), length(vec2(dFdx(q.z), dFdy(q.z))));
			float drawn = pen * smoothstep(0.0009, 0.0016, wide) * front * (1.0 - throat);
			if (drawn > 0.01) {
				float fine = 0.6 * wide, mood_ = fract(h * 9.7) - 0.3, lids = smoothstep(0.3, 0.8, mood.z), slip = 0.0007 * sin(q.z * 310.0 + h * 40.0) + 0.0005 * sin(q.y * 270.0 + h * 90.0);
				vec2 o = vec2(abs(q.z), q.y + slip), e = vec2(o.x - 0.031, o.y - 0.0045);
				float hard = 1.0, faint = 1.0;
				// The upper lid, long and nearly straight, with the iris half under it; the lower one only hinted at.
				float lid = 0.0030 * (1.0 - e.x * e.x / 0.00026) + 0.10 * e.x - 0.0055 * lids;
				hard = min(hard, max(abs(e.y - lid) - max(0.0009, fine), abs(e.x) - 0.0165));
				if (lids < 0.5) hard = min(hard, max(length(e - vec2(mood.w * (q.z > 0.0 ? -1.0 : 1.0) * 0.004, 0.0002)) - max(0.0034, 0.8 * wide), e.y - lid));
				if (wide < 0.006) {
					faint = min(faint, max(abs(e.y + 0.0048 - 0.05 * e.x) - max(0.0006, fine), abs(e.x - 0.002) - 0.010));
					// Brows with a corner in them, thick inside and thin outside.
					float in_ = 0.0165 - 0.006 * mood_;
					hard = min(hard, min(stroke_(o, vec2(0.012, in_), vec2(0.040, 0.0255)) - max(0.0018 - 0.03 * max(o.x - 0.012, 0.0), fine), stroke_(o, vec2(0.040, 0.0255), vec2(0.052, 0.0195)) - max(0.0007, fine)));
				}
				if (wide < 0.009) hard = min(hard, stroke_(o, vec2(0.0, -0.0385), vec2(0.0095, -0.0345)) - max(0.0007, fine));
				// The mouth: a line that is not quite straight, or a hole when it is open.
				float bow = o.y + 0.0665 - (fract(h * 5.3) - 0.45) * 9.0 * q.z * q.z;
				float teeth = 1.0;
				if (grim > 0.5) {
					// A box with corners, the teeth in it: a line between the rows, near by also some between the teeth.
					float tall = max(0.0046, 1.7 * wide) * (1.0 - 8.0 * o.x), box = max(abs(bow) - tall, o.x - 0.0245);
					teeth = box; hard = min(hard, abs(box) - 0.8 * fine);
					if (wide < 0.0040) faint = min(faint, max(box, abs(bow) - 0.5 * fine));
					if (wide < 0.0024) faint = min(faint, max(box, 0.0062 * (0.5 - abs(fract(q.z / 0.0062) - 0.5)) - 0.5 * fine));
				} else hard = min(hard, max(abs(bow) - max(0.0008, fine), o.x - 0.0235));
				if (open > 0.02 && grim <= 0.5) faint = min(faint, max(abs(bow) - 0.015 * open * (1.0 - o.x * o.x / 0.0005), o.x - 0.022));
				if (wide < 0.0048) {
					// The side of the nose, the shade under the lip, and what was there first: the middle, the height of the brows, the planes of the cheeks.
					faint = min(faint, stroke_(q.zy, vec2(0.0075, 0.004), vec2(0.0105, -0.030)) - max(0.0006, fine));
					faint = min(faint, stroke_(o, vec2(0.0, -0.0790), vec2(0.0065, -0.0785)) - max(0.0009, fine));
					faint = min(faint, abs(q.z + slip) - max(0.0004, fine * 0.9));
					faint = min(faint, max(abs(o.y - 0.0310) - max(0.0004, fine * 0.9), o.x - 0.062));
					faint = min(faint, min(stroke_(o, vec2(0.060, -0.012), vec2(0.047, -0.034)), stroke_(o, vec2(0.047, -0.034), vec2(0.041, -0.072))) - max(0.0004, fine * 0.9));
				}
				stroke = hard < 0.0 ? 0.0 : faint < 0.0 ? 1.0 : teeth < 0.0 ? 2.0 : -1.0;
				albedo = mix(albedo, stroke > 1.5 ? vec3(0.75, 0.72, 0.64) : skin.rgb * (stroke < 0.0 ? 1.1 : stroke > 0.5 ? 0.75 : 0.35), drawn);
				gloss = mix(gloss, 0.9, drawn); shine = mix(shine, 0.1, drawn);
				// Once it is all ink, that draws the lines: here they get the colour it knows them by (ink_sign).
				if (drawn < 0.5 || max(step(0.999, wx_inked), wx_ink_moves) < 0.5) stroke = -1.0;
			}
			// A turtleneck.
			float roll = under.w > 1.5 ? smoothstep(-0.112, -0.114, q.y + 0.55 * max(q.x - 0.015, 0.0)) * step(q.x, 0.036) : 0.0;
			// Under the hair the skin has its colour; who has none keeps a shadow of it.
			float line = smoothstep(-0.004, 0.006, q.y - (q.x > 0.02 ? 0.045 + 0.35 * (q.x - 0.03) + 0.016 * smoothstep(0.02, 0.07, q.x) * (1.0 - min(q.z * q.z / 0.0049, 1.0)) : q.x > -0.02 ? 0.03 : -0.045 - 0.3 * (q.x + 0.02)));
			albedo = mix(albedo, hair.rgb * (0.7 + 0.5 * dice(q.yz * 900.0)), line * look_up(LOOKS + 8, v_row).w);
			if (roll > 0.0) { albedo = mix(albedo, under.rgb * (0.62 + 0.38 * smoothstep(-0.4, 0.5, sin(atan(q.z, q.x + 0.03) * 52.0))) * (1.0 - 0.45 * hump(q.y + 0.128, 0.0025)), roll); bare = roll < 0.5; thread = roll; gloss = 0.9; }
		} else if (v_kind == 3) {
			if (mod(worn, 4.0) > 1.5) { albedo = shoe.rgb * 0.45 + 0.006; stuff = 7; place = vec2(turn, reach); round_m = 0.27; }                  // gloves
			else { bare = true; albedo = skin.rgb * vec3(0.98, 0.91, 0.89); albedo = mix(albedo, albedo * vec3(1.10, 1.02, 1.0) + vec3(0.045, 0.030, 0.026), v_part.z); albedo *= mix(vec3(1.0), vec3(0.80, 0.62, 0.58), smoothstep(0.86, 0.45, v_part.y)); }
		}
		else if (v_kind == 1 || v_kind == 4) {
			bool coat = v_kind == 4;
			vec3 dye = coat ? shirt.rgb : legs.rgb;
			if (mood.x < 0.99 && mood.y < 1.0) { float dull = 0.9; dye = pattern(dye, vec2(0.5 - p.z / 0.42, (1.54 - p.y) / 0.7), coat ? h : fract(h * 3.7), coat ? 6 : 1, dull); }
			float round_ = atan(p.z, p.x);
			stuff = coat ? 4 : 3; place = vec2(round_ / TAU, p.y); round_m = 1.08;
			albedo = dye * (0.84 + 0.16 * sin(round_ * 11.0 + 1.57) * smoothstep(1.0, 0.7, p.y));
			if (coat) albedo *= 1.0 - 0.7 * hump(p.z + 0.012, 0.0022) * step(0.0, p.x) - 0.6 * hump(p.z, 0.0022) * step(p.x, 0.0);
			albedo *= 1.0 - 0.4 * hump(p.y - (coat ? 0.485 : 0.515), 0.002);
			thread = 1.0;
		} else {
			// Neck of the shirt: a ring that dips in front.
			float ring = p.y > 1.40 ? 0.069 + 0.010 * smoothstep(-0.05, 0.02, p.x) - length(p.xz + vec2(0.024, 0.0)) : -1.0, vee = p.x > 0.0 && out_ < 0.062 ? (p.y - (1.462 - cut.z * (1.0 - min(out_ / 0.062, 1.0)))) * 0.6 : -1.0, collar = max(min(ring, p.y - mix(1.482, 1.44, smoothstep(-0.05, 0.03, p.x))), vee);
			bool sleeve = v_part.x > 0.5;
			int cloth_ = top == 0 || top == 4 ? 0 : top == 7 ? 1 : top == 3 ? 5 : top == 6 ? 4 : top == 5 ? (h < 0.4 && mood.y < 1.0 ? 7 : 6) : 3;
			float about = atan(p.z, p.x + 0.004) / TAU;
			vec2 wound = vec2(p.x > -0.004 ? 0.5 - about * 2.2 : tu.x, tu.y);                    // patterns go round the body, not through it
			if (sleeve) {
				if (reach > hair.w) { bare = true; albedo = skin.rgb; }
				else {
					vec3 dye = shirt.rgb;
					if (mood.y < 1.0 && top != 0) dye = pattern(dye, vec2(turn * 1.1, 0.2 + reach * 1.4), h, top, gloss);
					else if (mood.y < 1.0) dye = pattern(dye, vec2(turn * 1.1, 0.13 + reach), h, top, gloss);
					albedo = mix(arm.rgb, arm.rgb * dye, arm.a);
					albedo *= 1.0 - 0.55 * hump(reach - hair.w + 0.006, 0.0025) - 0.3 * smoothstep(hair.w - 0.004, hair.w, reach);
					stuff = cloth_; place = vec2(turn, reach); round_m = 0.28;
				}
			} else if (collar > 0.0) {
				float dim = 1.0 - 0.45 * smoothstep(0.014, 0.0, collar);
				bool wool = under.w > 1.5 || (under.w > 0.5 && ring < 0.004 && p.y < 1.470);
				if (wool) { albedo = under.rgb * dim * (under.w > 1.5 ? 0.62 + 0.38 * smoothstep(-0.4, 0.5, sin(atan(p.z, p.x + 0.024) * 52.0)) : 1.0 - 0.4 * hump(p.y - 1.468, 0.002)); stuff = 0; place = vec2(about, p.y); round_m = 0.40; }
				else { bare = true; albedo = skin.rgb * dim; }
			}
			else if (p.y > cut.y) {
				vec3 dye = shirt.rgb;
				if (mood.y < 1.0) dye = pattern(dye, wound, h, top, gloss);
				albedo = mix(torso.rgb, torso.rgb * dye, torso.a);
				if (top != 1 && top != 6 && top != 2) albedo *= 1.0 - 0.35 * step(-0.013, collar) * (0.6 + 0.4 * sin(atan(p.z, p.x + 0.022) * 90.0)) - 0.4 * hump(collar + 0.014, 0.0015);
				albedo *= 1.0 - 0.45 * smoothstep(cut.y + 0.006, cut.y, p.y);
				// On the back a cross, or the bar with the word.
				vec4 badge = look_up(LOOKS + 10, v_row);
				if (badge.w > 0.5 && p.x < 0.0) {
					vec2 b = abs(vec2(p.z, p.y - 1.33));
					bool on_ = badge.w < 1.5 ? (max(b.x, b.y) < 0.075 && min(b.x, b.y) < 0.025) : (b.x < 0.115 && b.y < 0.028 && !(b.x < 0.095 && b.y < 0.014 && fract(p.z * 42.0) > 0.3 && dice(vec2(p.z * 42.0, 3.0 + step(0.0, p.y - 1.33))) > 0.25));
					if (on_) { albedo = badge.rgb; gloss = 0.5; }
				}
				stuff = cloth_; place = vec2(about, p.y); round_m = 0.86;
			} else if (p.y < shoe.w && p.y > -0.1) {
				// Shoes: a sole, laces, a toecap.
				float white = step(0.35, max(shoe.r, shoe.g)), ankle = p.x;
				albedo = shoe.rgb; gloss = shoe.w > 0.13 ? 0.45 : 0.6; shine = 0.4;
				albedo *= 1.0 - 0.55 * hump(p.y - 0.021, 0.0022);
				if (p.y < 0.020) albedo = shoe.w > 0.13 ? vec3(0.02) : mix(vec3(0.55, 0.53, 0.50), vec3(0.03), step(shoe.r + shoe.g, 0.12) * (1.0 - white));
				float f = out_ - 0.092 - 0.3 * max(p.x - 0.02, 0.0) * 0.06;
				if (p.x > 0.025 && p.x < 0.095 && abs(f) < 0.017 && v_out.y > 0.35) albedo = mix(albedo * 0.6, mix(vec3(0.75), vec3(0.06), white), smoothstep(0.3, 0.6, abs(fract(p.x * 75.0 + f * 9.0 * sign(f)) - 0.5) * 2.0));
				albedo *= 1.0 - 0.4 * hump(p.x - 0.115 - 1.8 * f * f * 9.0, 0.0016) * step(0.02, p.y);
			} else if (p.y < cut.x && worn > 3.5) { albedo = mix(skin.rgb, vec3(0.012, 0.012, 0.016), 0.93); gloss = 0.8; }
			else if (p.y < cut.x) { bare = true; albedo = skin.rgb * (legs.w > 7.5 ? 0.8 : 1.0); }
			else {
				vec3 dye = legs.rgb;
				if (mood.y < 1.0 && legs.w > 1.5 && legs.w < 2.5 && h > 0.5) dye = mix(dye, vec3(0.75), step(abs(p.x + 0.004), 0.008) * step(0.092, out_));        // stripe down the side
				albedo = mix(leg.rgb, leg.rgb * dye, leg.a);
				float belt = step(cut.y - 0.0, p.y + 0.045);
				albedo *= 1.0 - 0.45 * smoothstep(0.02, 0.0, cut.y - p.y);
				albedo *= 1.0 - 0.5 * hump(p.y - cut.x - 0.008, 0.002);
				stuff = legs.w > 2.5 ? 2 : legs.w > 1.5 ? 0 : legs.w > 0.5 ? 3 : 2; place = vec2(atan(out_ - 0.092, p.x) / TAU, p.y); round_m = 0.44;
			}
			// Seams of a quilted jacket: fat rolls of down between them.
			if (mod(worn, 2.0) > 0.5 && !bare && (sleeve || collar <= 0.0) && (sleeve || p.y > cut.y)) {
				float roll = fract(sleeve ? reach / 0.075 : p.y / 0.078), fine = 1.0 - smoothstep(0.35, 0.8, fwidth(sleeve ? reach / 0.075 : p.y / 0.078));
				albedo = mix(albedo, shirt.rgb * mix(0.85, mix(1.18, 0.62, smoothstep(0.15, 1.0, sleeve ? roll : 1.0 - roll)) * (1.0 - 0.65 * smoothstep(0.90, 0.97, roll) - 0.65 * smoothstep(0.10, 0.03, roll)), fine), 0.85);
				gloss = 0.42; shine = 0.45; stuff = 6;
			}
			// Bright bands of the services: round the chest, the sleeves and below the knees.
			vec4 band = look_up(LOOKS + 9, v_row);
			if (band.w > 0.0 && !bare) {
				float k = sleeve ? hump(reach - 0.42, 0.017) : p.y > cut.y ? hump(p.y - 1.13, 0.021) : p.y > shoe.w ? hump(p.y - 0.30, 0.021) : 0.0;
				k = smoothstep(0.32, 0.40, k); albedo = mix(albedo, k > 0.0 ? mix(band.rgb, vec3(0.72, 0.74, 0.75), smoothstep(0.62, 0.72, sleeve ? hump(reach - 0.42, 0.017) : p.y > cut.y ? hump(p.y - 1.13, 0.021) : hump(p.y - 0.30, 0.021))) : albedo, k);
				gloss = mix(gloss, 0.35, k);
			}
		}
		// Folds and threads. The way round has a seam: there the gradient is that of its fraction, whichever is smaller.
		vec2 tile = vec2(1.0), t1 = vec2(0.0), t2 = vec2(0.0);
		vec2 g1 = dFdx(place), g2 = dFdy(place), k1 = dFdx(vec2(fract(place.x + 0.5), 0.0)), k2 = dFdy(vec2(fract(place.x + 0.5), 0.0));
		vec3 face_ = NORMAL;
		if (v_bump.x > 0.0) {
			float much = v_kind != 0 ? 1.0 : bare || stuff < 0 ? 0.0 : stuff == 1 || stuff == 5 ? 0.85 : stuff == 0 ? 0.75 : 1.0;
			NORMAL = lean(NORMAL, face_, along, over, bx, by, form.xy * much * (v_kind == 0 ? 1.25 : 1.0));
			// What a fold turns away from the sky is darker, its back lighter; drawn a little stronger than light alone would.
			if (v_kind == 0) { vec3 turned = (INV_VIEW_MATRIX * vec4(NORMAL - face_, 0.0)).xyz; albedo *= clamp(1.0 + 0.95 * turned.y + 0.35 * turned.x, 0.45, 1.35) * (1.0 - 0.35 * much * dot(form.xy, form.xy)); }
		}
		if (stuff >= 0) {
			if (abs(k1.x) < abs(g1.x)) g1.x = k1.x;
			if (abs(k2.x) < abs(g2.x)) g2.x = k2.x;
			tile = vec2(max(round(round_m / TILE[stuff]), 1.0), -1.0 / TILE[stuff]); t1 = g1 * tile; t2 = g2 * tile;
			float plain_ = v_kind != 0 ? 1.0 : smoothstep(0.88, 0.62, v_out.y) * (v_part.x > 0.5 ? smoothstep(0.03, 0.10, reach) : 1.0);                 // over the shoulder the way round has no meaning
			vec3 weave = textureGrad(fabrics, vec3(place * tile, float(stuff)), t1, t2).xyz;
			NORMAL = lean(NORMAL, face_, along, over, t1, t2, (weave.xy * 2.0 - 1.0) * 0.55 * plain_);
			albedo *= mix(1.0, 0.72 + 0.56 * weave.z, plain_);
		}
		if (thread > 0.0) albedo *= 0.94 + 0.12 * dice(vec2(p.x + p.z * 1.3, p.y + p.z * 0.3) * 420.0);
		if (bare && v_kind != 2) { albedo *= 0.96 + 0.08 * dice(p.yz * 300.0 + p.x * 90.0); gloss = 0.6; }
		else if (v_kind == 2 && gloss > 0.5) gloss = 0.58;
		if (mood.x > 0.0) {
			float ash = dice(vec2(p.x + p.z, p.y) * 60.0);
			albedo = mix(albedo, vec3(0.009, 0.008, 0.0075) * (0.6 + 1.6 * ash * ash), clamp(mood.x * 1.5 - 0.5 * ash, 0.0, 1.0));
		}
		float open_ = mix(v_part.y, 1.0, throat * smoothstep(-0.100, -0.118, q.y));
		ALBEDO = to_output(albedo * mix(1.0, open_, 0.45));
		ROUGHNESS = gloss; SPECULAR = shine;
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), sky = light_in(n, at) * open_;
		// Light that goes under the skin comes out red around the edges.
		if (bare && mood.x < 0.5) sky *= vec3(1.10, 0.99, 0.96);
		SKY_LIGHT(sky); vec3 neon = bare ? albedo * 0.26 * pen : vec3(0.0);
		if (lx_neon > 0.0 && !bare && mood.y < 1.0 && fract(mood.y * 13.7) < lx_neon) {
			float c = fract(mood.y * 57.3), line = v_part.x > 0.5 ? hump(reach - 0.30, 0.007) + hump(reach - 0.10, 0.005) : hump(p.y - 1.20, 0.009) + hump(abs(p.z) - 0.13, 0.006) * step(1.20, p.y) + hump(p.y - 0.18, 0.009);
			neon += (c < 0.3 ? vec3(0.1, 0.8, 1.0) : c < 0.6 ? vec3(1.0, 0.1, 0.45) : c < 0.8 ? vec3(1.0, 0.45, 0.08) : vec3(0.45, 0.2, 1.0)) * min(line, 1.0) * (0.5 + 2.2 * lx_night);
		}
		if (wx_paint.w > 0.0) neon += pt_figure(albedo, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, dot(NORMAL, VIEW));
		EMISSION = to_output(albedo * sky * SKY_PART + neon);
		if (stroke >= 0.0) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(stroke > 1.5 ? vec3(0.0, 0.25, 0.125) : stroke > 0.5 ? vec3(0.0, 0.25, 0.25) : vec3(0.25, 0.0, 0.25)); }
	}
}
