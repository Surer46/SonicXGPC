shader_type canvas_item;
// Reproducción del Perspective object (863) de la demo de 2007.
// Deforma solo el cielo y las nubes (detrás de z_index -5), agrandándolos en
// vertical desde la línea central (center_y) más cuanto más cerca del borde:
// destino = c + (origen - c) * f(x), inversa origen = c + (y - c) / f(x).
// Así la nube superior sube y la inferior baja en los bordes, sin huecos.
// El Death Egg, islas y efectos quedan sin deformar.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float zoom : hint_range(0.0, 2.0) = 0.85;
uniform float center_y : hint_range(0.0, 1.0) = 0.5416667;

void fragment() {
	float dx = (SCREEN_UV.x - 0.5) * 2.0;
	float factor = 1.0 + zoom * (dx * dx);
	float src_y = clamp(center_y + (SCREEN_UV.y - center_y) / factor, 0.0, 1.0);
	COLOR = texture(screen_tex, vec2(SCREEN_UV.x, src_y));
}
