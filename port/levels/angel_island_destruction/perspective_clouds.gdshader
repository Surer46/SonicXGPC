shader_type canvas_item;
// Reproducción del Perspective object (863) de la demo de 2007.
// Deforma solo el cielo y las nubes (detrás de z_index -5), arqueándolos
// hacia arriba en los bordes; el Death Egg, islas y efectos quedan sin deformar.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float zoom : hint_range(0.0, 1.0) = 0.34;

void fragment() {
	float dx = (SCREEN_UV.x - 0.5) * 2.0;
	float factor = 1.0 + zoom * (dx * dx);
	float src_y = SCREEN_UV.y * factor;
	if (src_y > 1.0) {
		COLOR = texture(screen_tex, vec2(SCREEN_UV.x, 0.999));
	} else {
		COLOR = texture(screen_tex, vec2(SCREEN_UV.x, src_y));
	}
}
