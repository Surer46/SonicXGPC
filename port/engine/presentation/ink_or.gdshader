shader_type canvas_item;
render_mode blend_mix;

// Tinta OR bit a bit de Clickteam Fusion (ink effect 5) entre el sprite y la pantalla.
// Requiere un BackBufferCopy a pantalla completa antes de cada grupo de sprites
// que deban ver lo ya dibujado por debajo en el mismo fotograma.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	if (src.a <= 0.0) {
		discard;
	}
	vec4 dst = texture(screen_tex, SCREEN_UV);
	ivec3 s = ivec3(round(clamp(src.rgb, 0.0, 1.0) * 255.0));
	ivec3 d = ivec3(round(clamp(dst.rgb, 0.0, 1.0) * 255.0));
	ivec3 o = ivec3(s.r | d.r, s.g | d.g, s.b | d.b);
	COLOR = vec4(vec3(o) / 255.0, src.a);
}
