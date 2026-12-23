// What the skins of vehicles have in common: paint over the drawing, dirt and rust from the mask,
// and the sky in what is clean. wear: x dirt 0..1 (above 1.5 burnt out), y rust.
vec3 worn_paint(vec3 det, vec3 msk, vec3 paint, vec2 wear, out float dirt, out float rust) {
	vec3 base = mix(det, det * paint, msk.r);
	dirt = clamp(msk.g * min(wear.x, 1.0), 0.0, 1.0);
	rust = clamp(msk.b * wear.y * 1.4, 0.0, 1.0);
	base *= mix(vec3(1.0), vec3(0.6, 0.53, 0.43), dirt);
	base = mix(base, vec3(0.30, 0.15, 0.07) * (0.55 + det), rust * msk.r + rust * 0.35 * (1.0 - msk.r));
	return wear.x > 1.5 ? base * 0.22 + vec3(0.02) : base;
}
vec3 sky_in(float gloss, vec3 n, vec3 view) {
	vec3 ref = reflect(-view, n);
	float fres = pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 4.0);
	// The horizon is a soft edge: bright above, the street below.
	return gloss * (0.05 + 0.5 * fres) * smoothstep(-0.1, 0.35, ref.y) * mix(wx_sky_h, wx_sky_z, clamp(ref.y, 0.0, 1.0)) * (1.0 - wx_snow);
}
