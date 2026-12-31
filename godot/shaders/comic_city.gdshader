// The city itself in a panel of a comic page: what the camera of the game sees just now (ComicPages.Frame).
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
void fragment() { COLOR = vec4(textureLod(screen, clamp(UV, vec2(0.001), vec2(0.999)), 0.0).rgb, COLOR.a); }
