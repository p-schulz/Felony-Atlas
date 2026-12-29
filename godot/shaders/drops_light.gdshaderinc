// The lights around rain and snow (CityLights.around): lamps, headlights, brake lights, sirens. Worked out once per
// drop, with the falloff of the engine's own lights, so that they match what is lit below. Nothing casts a shadow here.
const int LAMPS = 32;
uniform int lamp_n = 0;
uniform float glint = 1.6;         // how much more solid light makes them
uniform vec4 lamp_at[LAMPS];       // where, how far it reaches
uniform vec4 lamp_to[LAMPS];       // which way, cosine of its angle (-2: all round)
uniform vec4 lamp_rgb[LAMPS];      // linear colour x energy, falloff
uniform vec2 lamp_edge[LAMPS];     // falloff towards the edge of the cone, share
// How much of a drop is seen: in the light more, and those between the others there only.
float shown(vec3 lit) { float l = max(lit.r, max(lit.g, lit.b)); return fine < 1.0 ? smoothstep(0.12, 1.4, l) * glint : 1.0 + (glint - 1.0) * 0.6 * min(l, 1.0); }
vec3 lamplight(vec3 p, vec3 eye) {
	vec3 sum = vec3(0.0), look = normalize(p - eye);
	for (int i = 0; i < lamp_n; i++) {
		vec3 d = p - lamp_at[i].xyz;
		float r = length(d), far = r / lamp_at[i].w;
		if (far >= 1.0) continue;
		d /= max(r, 0.01);
		float k = 1.0 - far * far * far * far;
		// As bright as on the ground below, and more the closer to the lamp: those of the engine are made even for the street.
		k *= k * pow(max(r, 1.0), -lamp_rgb[i].w) * lamp_edge[i].y * clamp(lamp_at[i].w * 0.31 / max(r, 0.5), 0.35, 5.0);
		if (lamp_to[i].w > -1.5) {
			float c = dot(d, lamp_to[i].xyz);
			if (c <= lamp_to[i].w) continue;
			k *= 1.0 - pow(max(1e-4, (1.0 - c) / (1.0 - lamp_to[i].w)), lamp_edge[i].x);
		}
		// Water and ice pass most of it on: brightest against the light.
		float on = max(0.0, -dot(d, look));
		sum += lamp_rgb[i].rgb * k * (0.7 + 1.6 * on * on * on);
	}
	return sum / (1.0 + 0.3 * max(sum.r, max(sum.g, sum.b)));       // near a lamp they shine, they do not burn out
}
