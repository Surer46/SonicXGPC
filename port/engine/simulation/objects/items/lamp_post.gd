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
##     (pie - 16), tiempo (Player.act_time) y anillos (guardados para la
##     etapa especial; PlayerHealth.respawn los pone a 0). Level._respawn
##     usa la posición y el tiempo guardados (o 0 tras Time Over).
##   - Cada jugador lo enciende una vez; tocar otro poste guarda ese (como el
##     original, sin el orden de postes de S2).
##   - La estrella del bonus (A617, BonusStar) la lleva su poste: se crea al
##     encenderlo y quien atiende bonus_entered hace el viaje.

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
## #13: ha salido la estrella del bonus en star_pos.
signal bonus_star(lamp: LampPost, p: Player, star_pos: Vector2i)
## #26: p ha tocado la estrella y queda captado.
signal bonus_entered(lamp: LampPost, p: Player)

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


## Enciende el poste para p sin tocar el checkpoint (vuelta de un viaje).
func mark_lit(p: Player) -> void:
	_lit[p.get_instance_id()] = true


func step(level: Node) -> void:
	var star: BonusStar = (level as Level).bonus_star
	if star != null and star.lamp_id == id:
		_step_star(level as Level, star)
	for p: Player in level.players:
		if p.dead or p.gone or is_lit(p) or not touches(p):
			continue
		activate(p, level)


## #1926: guarda el checkpoint del jugador p.
func activate(p: Player, level: Node) -> void:
	_lit[p.get_instance_id()] = true
	request_sound(level, ObjectSampleNames.LAMP_POST)
	var cp := Checkpoint.new()
	cp.lamp_id = id
	cp.x = x
	cp.y = foot_y() - C.LAMP_POST_RESPAWN_RISE
	cp.time = p.act_time
	cp.rings = p.rings
	level.checkpoints[p.get_instance_id()] = cp
	activated.emit(self, p)
	# #13: alguna esmeralda, GUI_Rings >= 25, Timer > 3000 ms (180 ticks a
	# 60 Hz) y ninguna otra estrella activa.
	if (level as Level).save_state.emeralds > 0 and p.rings >= C.LAMP_POST_STAR_RINGS \
			and level.tick_count > C.LAMP_POST_STAR_MIN_TICKS \
			and (level as Level).bonus_star == null:
		var star := BonusStar.new(Vector2i(x, foot_y() - C.LAMP_POST_STAR_RISE), id)
		(level as Level).bonus_star = star
		bonus_star.emit(self, p, star.center)


## Sin nadie que atienda el viaje, la estrella no capta (como el anillo, A274).
func _step_star(level: Level, star: BonusStar) -> void:
	if not star.advance():
		level.bonus_star = null
		return
	if not bonus_entered.has_connections():
		return
	for p: Player in level.players:
		if not level.is_captured(p) and star.catches(p):
			level.bonus_star = null
			level.capture_player(p)
			bonus_entered.emit(self, p)
			return
