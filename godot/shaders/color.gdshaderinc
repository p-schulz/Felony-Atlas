// Shaders here compute in linear light. The Compatibility renderer samples colour textures
// undecoded and takes ALBEDO and EMISSION as sRGB; Forward+ and Mobile do neither.
global uniform float wx_inked;       // 1: the ink look (ink.gdshaderinc): plainer surfaces, a red sky
global uniform float wx_ink_ground;   // how far it pulls roads, pavements and paths apart
global uniform float wx_ink_moves;    // 1: only what moves is drawn in ink (ink_things.gdshader)
vec3 to_linear(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
#else
	return c;
#endif
}
vec3 to_output(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return max(1.055 * pow(max(c, vec3(0.0)), vec3(0.416666667)) - 0.055, vec3(0.0));
#else
	return c;
#endif
}
