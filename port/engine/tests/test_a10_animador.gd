extends RefCounted
## A10: datos de animación y animador de Sonic (PlayerSkin_Sonic, h=372).
## Los valores esperados salen de docs/INVENTARIO.md (tabla de PlayerSkin_Sonic)
## y de port/assets/final_fall/animations.json.

const SONIC := 372


# a) Cargador.
func test_cargador_objeto_372() -> Variant:
	var d := PlayerAnimationData.for_object(SONIC)
	if d == null:
		return "no cargó el objeto 372"
	if d.animation_count() != 39:
		return "animaciones: %d, esperado 39" % d.animation_count()
	var idle := d.get_direction(0, 0)
	if idle == null or idle.frame_count() != 31 or idle.repeat_frame != 22 or idle.repeat != 0:
		return "anim 0 dir 0 incorrecta"
	if idle.textures.size() != 31 or idle.textures[0] == null:
		return "anim 0 sin texturas"
	# 10326.png: 60x60, hotspot (30, 30) en manifest.json.
	if idle.hotspots[0] != Vector2i(30, 30):
		return "hotspot de 10326: %s" % str(idle.hotspots[0])
	if d.directions(24) != [0]:
		return "anim 24 debe tener solo dir 0: %s" % str(d.directions(24))
	if d.directions(1) != [0, 16]:
		return "anim 1 debe tener dir 0 y 16: %s" % str(d.directions(1))
	if PlayerAnimationData.for_object(SONIC) != d:
		return "la caché debe devolver la misma instancia"
	return true
