class_name LampPost
extends LevelObject
## Lamp Post de Final Fall (eventos #13, #1924-1928). Bloque A9.
##
## Original:
##   - #1926 / #1927: el jugador toca el poste -> A = 1 (encendido, anim12) y
##     globales E = 1 (hay checkpoint), F = X, G = Y - 16 (Y = pie del poste,
##     hotspot abajo) y J = General Time 2 (tiempo del acto).
##   - #6 / #8: al volver de la etapa especial (global I == 1) se borra el
##     checkpoint.
##   - #13: con 25 anillos o más, mientras gira (anim12, frames 12-14), crea la
##     estrella del bonus en (X, Y - 77).
##   - Los anillos no se guardan: al reaparecer el jugador empieza con 0
##     (igual que S2, que solo los restaura al volver de la etapa especial).
## Port:
##   - Caja de contacto de Obj79 de S2 (|dx| < 8, -$40 <= dy < $28).
##   - Checkpoint por jugador (regla 6c): Level.checkpoints[jugador] con x, y
##     (pie - 16), tiempo (Level.tick_count) y anillos (guardados para la
##     etapa especial; PlayerHealth.respawn los pone a 0). Level._respawn
##     usa la posición guardada.
##   - Cada jugador lo enciende una vez; tocar otro poste guarda ese (como el
##     original, sin el orden de postes de S2).
##   - La estrella del bonus es solo la señal bonus_star: el bonus no se porta.

const C = preload("res://engine/physics_constants.gd")

## Datos guardados para la reaparición.
class Checkpoint:
	extends RefCounted
	var lamp_id := 0
	var x := 0
	var y := 0
	var time := 0
	var rings := 0


## Encendido por el jugador p.
signal activated(lamp: LampPost, p: Player)
## #13: estrella del bonus en star_pos (no se porta el bonus).
signal bonus_star(lamp: LampPost, p: Player, star_pos: Vector2i)

var _lit := {}


static func create(p_id: int, p_name: String, px: int, py: int) -> LampPost:
	var lp := LampPost.new()
	lp.id = p_id
	lp.object_name = p_name
	lp.kind = "checkpoint"
	lp.x = px
	lp.y = py
	lp.spawn_x = px
	lp.spawn_y = py
	lp.width_pixels = C.LAMP_POST_TOUCH_X
	return lp


## Pie del poste (Y del hotspot en Fusion: cy = y_layout - 31 -> pie = cy + 31).
func foot_y() -> int:
	return y + C.LAMP_POST_HALF_HEIGHT - 1


func is_lit(p: Player) -> bool:
	return _lit.has(p.get_instance_id())


## Toca al jugador p (Obj79_Main de S2 con la caja de contacto).
func touches(p: Player) -> bool:
	var dx := p.pixel_x() - x
	var dy := p.pixel_y() - y
	return dx >= -C.LAMP_POST_TOUCH_X and dx < C.LAMP_POST_TOUCH_X \
		and dy >= -C.LAMP_POST_TOUCH_TOP and dy < C.LAMP_POST_TOUCH_BOTTOM


func step(level: Node) -> void:
	for p: Player in level.players:
		if p.dead or p.gone or is_lit(p) or not touches(p):
			continue
		activate(p, level)


## #1926: guarda el checkpoint del jugador p.
func activate(p: Player, level: Node) -> void:
	_lit[p.get_instance_id()] = true
	var cp := Checkpoint.new()
	cp.lamp_id = id
	cp.x = x
	cp.y = foot_y() - C.LAMP_POST_RESPAWN_RISE
	# Se guarda sin usar en _respawn: restauración de reloj pendiente de decisión de Zuy.
	cp.time = level.tick_count
	cp.rings = p.rings
	level.checkpoints[p.get_instance_id()] = cp
	activated.emit(self, p)
	# #13: GUI_Rings >= 25 y Timer > 3000 ms (180 ticks a 60 Hz). Faltan
	# condiciones aún no existentes en el motor: GlobalVal(7:H) > 0 (esmeraldas),
	# NewVolumeController.W == 0 (sin estrella activa) y frame 13 de anim12.
	if p.rings >= C.LAMP_POST_STAR_RINGS and level.tick_count > C.LAMP_POST_STAR_MIN_TICKS:
		bonus_star.emit(self, p, Vector2i(x, foot_y() - C.LAMP_POST_STAR_RISE))
