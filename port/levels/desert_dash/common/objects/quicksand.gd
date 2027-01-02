extends ZoneObject
## Arenas movedizas (`Quicksand`, handle 2460; A1 #789-#790, #1506-#1508;
## A2 #612-#613, #1330-#1332). Guía: docs/eventos/desert-dash-objetos.md §1.
##
## Frena la caída cuando vy > 3 px/tick (-0,3 px/tick) y permite saltar hacia
## arriba (vy = -4 px/tick) con el sonido `jump` (una vez por pulsación). A
## diferencia de `Oil Ocean`, el `.mfa` original no tiene daño ni temporizador
## de muerte para `Quicksand`.
##
## Correcciones sobre el original:
## - Aplica a los tres personajes (Sonic, Tails y Knuckles), Super Formas,
##   escudos y Boost (el volcado nombra `PlayerSkin_Sonic`).
## - Conserva la guarda de no reiniciar el salto durante el vuelo de Tails
##   (equivalente a `M != 20` de A1 #1506, omitida en A2 #1330).
## - Dibuja directamente en L2 (`code=61 [3]`) al frente (`code=57`), evitando
##   la contradicción con L3 del layout inicial.

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "Quicksand"


## Rectángulos compartidos de todas las arenas movedizas del acto.
class Sands:
	extends RefCounted
	var rects: Array[Rect2i] = []
	## instance_id de Player -> true mientras mantiene pulsado salto tras sonar.
	var jump_latched := {}


var sands: Sands
var _leader := false


static func claim(inert: Array, _params: Dictionary, _p_act := 1) -> Array:
	var shared := Sands.new()
	var seen_rects := {}
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		if str(e["object"]) != OBJECT_NAME:
			continue
		var o := new()
		o.id = int(e["id"])
		o.object_name = OBJECT_NAME
		o.kind = str(e["kind"])
		o.x = int(e["x"])
		o.y = int(e["y"])
		o.spawn_x = o.x
		o.spawn_y = o.y
		o.sands = shared
		var rect := Rect2i(Vector2i(o.x, o.y) + C.QUICKSAND_BOX.position, C.QUICKSAND_BOX.size)
		if not seen_rects.has(rect):
			seen_rects[rect] = true
			shared.rects.append(rect)
		inert.erase(e)
		out.append(o)
	if not out.is_empty():
		out[0]._leader = true
	return out


func is_quicksand_leader() -> bool:
	return _leader


## true si el jugador solapa algún volumen de arena movediza del acto.
func touches_sand(p: Player) -> bool:
	var body := LevelTriggers.player_box(p)
	for rect: Rect2i in sands.rects:
		if body.intersects(rect):
			return true
	return false


func gone_is_static() -> bool:
	return true


func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	update_near_view(camera_x, view_width)


func draw_range_x() -> Vector2i:
	return Vector2i(x + C.QUICKSAND_BOX.position.x, x + C.QUICKSAND_BOX.end.x)


func reset_spawn() -> void:
	super.reset_spawn()
	if _leader:
		sands.jump_latched.clear()


func step(level: Node) -> void:
	if not _leader:
		return
	var lv := level as Level
	for p: Player in lv.players:
		_step_player(lv, p)


func _step_player(level: Level, p: Player) -> void:
	var pid := p.get_instance_id()
	if not (p.last_input.jump_held or p.last_input.jump_pressed):
		sands.jump_latched.erase(pid)
	if p.dead or p.hurt or p.drowning or level.is_captured(p):
		sands.jump_latched.erase(pid)
		return
	if not touches_sand(p):
		return
	_apply_fall_brake(p)
	_try_sand_jump(level, p, pid)


## A1 #1507 / A2 #1331: si vy > 3 px/tick, resta 0,3 px/tick.
func _apply_fall_brake(p: Player) -> void:
	if not p.grounded and p.ysp > C.QUICKSAND_BRAKE_THRESHOLD:
		p.ysp -= C.QUICKSAND_BRAKE_STEP


## A1 #1506 / A2 #1330: botón de salto dentro de la arena -> vy = -4 px/tick
## y sonido `jump` (una vez por pulsación), respetando la guarda `M != 20` (no
## corta el vuelo de Tails).
## A1 #789-#790 / A2 #612-#613: impide iniciar vuelo o planeo dentro de la arena.
func _try_sand_jump(level: Level, p: Player, pid: int) -> void:
	var pose := p.character.pose()
	if pose == CharacterMoves.Pose.FLY or pose == CharacterMoves.Pose.FLY_TIRED:
		return
	if p.control_locked or not (p.last_input.jump_held or p.last_input.jump_pressed):
		return
	if p.on_object and p.standing_on != null:
		(p.standing_on as LevelObject).set_standing(p, false)
	p.standing_on = null
	p.on_object = false
	p.grounded = false
	p.spindash = false
	p.spindash_counter = 0
	p.ducking = false
	p.skidding = false
	p.pushing = false
	p.character.reset(p)
	p.cancel_shield_move()
	p.rolling = true
	p.set_roll_radii()
	p.jumping = true
	p.rolljumping = false
	p.spring_launched = false
	p.ysp = -C.QUICKSAND_JUMP_SPEED
	var should_sound := p.last_input.jump_pressed or not sands.jump_latched.has(pid)
	sands.jump_latched[pid] = true
	if should_sound:
		request_sound(level, C.SAND_OIL_JUMP_SOUND)


func layout_ids() -> Array:
	return []


func extra_handles() -> Array:
	return [C.QUICKSAND_HANDLE]


func visible_parts() -> Array:
	if not near_view:
		return []
	return [{"key": get_instance_id(), "handle": C.QUICKSAND_HANDLE,
		"layer": C.QUICKSAND_DRAW_LAYER, "front": true, "x": x, "y": y, "shown": active}]
