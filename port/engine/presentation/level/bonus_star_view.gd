extends RefCounted
## Partículas de la estrella del bonus (A617): 8 'LampPostStar' en elipse, detrás
## del jugador por encima del centro y delante por debajo (PP1 #24, #25). SOLO
## DIBUJO: lee Level.bonus_star.

const C = preload("res://engine/physics_constants.gd")

## 'LampPostStar' (aditivo en BlendTable).
const HANDLE := 1056
## Capas 2 y 4 de Fusion, contadas desde 0 como en el layout.
const LAYER_BEHIND := 1
const LAYER_FRONT := 3
const KEYS: Array[String] = ["lampstar0", "lampstar1", "lampstar2", "lampstar3",
	"lampstar4", "lampstar5", "lampstar6", "lampstar7"]


static func put_all(view: LevelObjectsView, level: Level) -> void:
	var star := level.bonus_star
	# Sin postes (arena del jefe) nadie la avanza: no se dibuja.
	if star == null or level.lamp_posts.is_empty():
		return
	for i in C.BONUS_STAR_PARTICLES:
		var offset := star.particle_offset(i)
		var at := star.center + offset
		view._draw_entry(KEYS[i], -1, HANDLE,
				LAYER_BEHIND if offset.y < 0 else LAYER_FRONT, at.x, at.y, true, 0, 0)
