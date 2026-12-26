class_name HudPanelArt
extends RefCounted
## Retoque del rótulo SCORE / TIME / RINGS. Las púas vienen pintadas en la
## imagen, y la de TIME está donde acababan los segundos: el original no mostraba
## centésimas. Aquí se lleva al final del número, como las otras dos.

## Sitio de la púa de TIME en la imagen del rótulo.
const TIME_EMBLEM := Rect2i(100, 17, 30, 16)
## La de SCORE, que está entera: SCORE le tapa la punta a la de TIME.
const WHOLE_EMBLEM := Rect2i(100, 0, 30, 17)
## Distancia entre una fila y la siguiente.
const ROW_STEP := 16


## Copia de `texture` con la púa de TIME `shift` píxeles más a la derecha.
static func with_time_emblem_shifted(texture: Texture2D, shift: int) -> Texture2D:
	var source := texture.get_image().duplicate() as Image
	source.convert(Image.FORMAT_RGBA8)
	var out := Image.create(source.get_width() + maxi(shift, 0), source.get_height(), false, Image.FORMAT_RGBA8)
	out.blit_rect(source, Rect2i(Vector2i.ZERO, source.get_size()), Vector2i.ZERO)
	out.fill_rect(TIME_EMBLEM, Color.TRANSPARENT)
	out.blend_rect(source, WHOLE_EMBLEM, WHOLE_EMBLEM.position + Vector2i(shift, ROW_STEP))
	return ImageTexture.create_from_image(out)
