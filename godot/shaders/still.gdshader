// A picture of the city for the story pages (scripts/game/stills.gd), made to look painted like the drawn places: what is
// small melts into flat areas whose edges stay sharp, and there are only a few tones.
shader_type canvas_item;
render_mode unshaded;
uniform float reach = 6.0;       // px: how large a brush
uniform float tones = 7.0;
uniform float lift = 1.0;
void fragment() {
	vec2 px = 1.0 / vec2(textureSize(TEXTURE, 0));
	// Kuwahara: of the four squares around a point, the one that is most of one colour.
	vec3 best = vec3(0.0); float least = 1e9;
	for (int s = 0; s < 4; s++) {
		vec2 way = vec2(s % 2 == 0 ? -1.0 : 1.0, s < 2 ? -1.0 : 1.0);
		vec3 sum = vec3(0.0), sq = vec3(0.0); float n = 0.001;
		for (int y = 0; y < 7; y++) for (int x = 0; x < 7; x++) {
			vec4 c = textureLod(TEXTURE, UV + way * vec2(float(x), float(y)) * reach / 6.0 * px, 0.0);
			sum += c.rgb * c.a; sq += c.rgb * c.rgb * c.a; n += c.a;          // around a cut-out person there is nothing
		}
		sum /= n; sq = sq / n - sum * sum;
		float v = sq.r + sq.g + sq.b + (n < 6.0 ? 1e6 : 0.0);
		if (v < least) { least = v; best = sum; }
	}
	best = mix(best, pow(best, vec3(0.80)) * 1.12, lift);      // those pages are lighter than a night is
	float l = dot(best, vec3(0.3, 0.59, 0.11)), k = sqrt(max(l, 0.0)) * tones;
	float q = (floor(k) + smoothstep(0.35, 0.65, fract(k))) / tones;
	q *= q;
	vec3 c = best * mix(1.0, q / max(l, 0.004), 0.6);
	// The dark is never black on those pages but violet, and colour is colour.
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	c = max(mix(vec3(g), c, 1.25), vec3(0.0));
	COLOR = vec4(max(c, vec3(0.030, 0.026, 0.050)), textureLod(TEXTURE, UV, 0.0).a);
}
