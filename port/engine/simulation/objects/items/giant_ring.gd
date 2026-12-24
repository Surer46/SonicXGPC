class_name GiantRing
extends LevelObject
## Anillo gigante (Active 28) de Final Fall (A19b).
##
## Frame 9: destellos G9 #161-#163; G211 #1932-#1936 (cuándo se quita).
## Frame 10: G6 #95-#97 y G206 #1847-#1851 (igual, con las claves '3'..'5').
## Toque (F9 #1937-#1943 / F10 #1852-#1858), solo pasados 1000 ms:
## - con 7 esmeraldas: quita el escudo, +50 anillos y el anillo desaparece;
## - con menos: marca el identificador en SaveState, guarda la vuelta, quita el
##   escudo, el anillo desaparece y el nivel captura al jugador y pide la
##   Special Stage.
## A274: si nadie atiende special_stage_requested (level.special_stages_available()
## es false), da el premio de anillos y desaparece sin quitar el escudo, marcar
## el anillo, guardar la vuelta ni capturar al jugador.
## El primer jugador que lo toca, en el orden de level.players, decide.
## #1942 (segundo +50) es código muerto y no se porta.
##
## x, y son el hotspot del layout (X('Active 28') / Y('Active 28')). El nivel
## llama a step_all() una vez por tick con todos sus anillos. Un anillo quitado
## (active = false) sigue en la lista: sus destellos terminan solos.
## MarkObjGone no se aplica (en Fusion el objeto no se descarga).
##
## Sin dibujo ni sonido: los destellos son estado (sparkles) y se piden por
## effect_requested / sound_requested.

signal effect_requested(effect_name: String, pos: Vector2i)
signal sound_requested(sample_name: String)

const C = preload("res://engine/physics_constants.gd")

## 0, 1 o 2 según Active 31, 32 o 33 (-1 = ninguno a menos de 200 px).
var ring_id := -1
## Caja de la imagen, para el toque.
var rect := Rect2i()
## Destellos vivos: {x, y, age}.
var sparkles: Array = []

## true tras la comprobación de "ya usado" del primer tick.
var _checked := false


## Rectángulo por defecto: el de la imagen 2525 alrededor del hotspot.
static func default_rect(px: int, py: int) -> Rect2i:
	return Rect2i(px - C.GIANT_RING_HOT_X, py - C.GIANT_RING_HOT_Y, C.GIANT_RING_W, C.GIANT_RING_H)


static func create(p_id: int, p_name: String, px: int, py: int, p_ring_id: int, p_rect := Rect2i()) -> GiantRing:
	var r := GiantRing.new()
	r.id = p_id
	r.object_name = p_name
	r.kind = "trigger"
	r.x = px
	r.y = py
	r.spawn_x = px
	r.spawn_y = py
	r.ring_id = p_ring_id
	r.rect = p_rect if p_rect.has_area() else default_rect(px, py)
	return r


## #1933-#1935 / #1939-#1941: identificador del anillo en x = ring_x.
## marker_xs son las X de Active 31, 32 y 33 (null = el acto no lo tiene). Se
## mira primero Active 33, como el orden de #1939-#1941.
static func ring_id_for(ring_x: int, marker_xs: Array) -> int:
	for i in range(marker_xs.size() - 1, -1, -1):
		if marker_xs[i] != null and absi(ring_x - int(marker_xs[i])) < C.GIANT_RING_ID_RANGE:
			return i
	return -1


## Quita el anillo (B = 1 y #1936).
func remove() -> void:
	active = false


## Un tick de todos los anillos del nivel.
static func step_all(level: Level, giant_rings: Array) -> void:
	if giant_rings.is_empty():
		return
	var save := level.save_state
	var act := level.zone.act
	var total := 0
	for r: GiantRing in giant_rings:
		r._check_used(save, act)
		r._step_sparkles()
		total += r.sparkles.size()
	_step_seventh_return(level, giant_rings)
	var t := level.tick_count
	if t > 0 and t % C.GIANT_RING_SPARKLE_TICKS == 0:
		for r: GiantRing in giant_rings:
			if total < C.GIANT_RING_SPARKLE_MAX and r.active and r._player_near(level, C.GIANT_RING_SPARKLE_RANGE):
				r._add_sparkle(level)
				total += 1
	if t > C.GIANT_RING_TOUCH_AFTER_TICKS:
		for r: GiantRing in giant_rings:
			r._step_touch(level, act)


## El jugador toca la caja de la imagen (caja de 28x28 de Player).
func touches(p: Player) -> bool:
	return rect.intersects(LevelTriggers.player_box(p))


## #1937 y #1938-#1943: lo resuelve el primer jugador que lo toca.
func _step_touch(level: Level, act: int) -> void:
	if not active:
		return
	var save := level.save_state
	var available := level.special_stages_available()
	var bonus := save.has_all_emeralds()
	# Con fases disponibles y menos de 7 hace falta identificador y que no haya otra petición.
	if available and not bonus and (ring_id < 0 or level.has_captured_players()):
		return
	for p: Player in level.players:
		if p.dead or p.gone or level.is_captured(p) or not touches(p):
			continue
		sound_requested.emit(C.GIANT_RING_SOUND)
		remove()
		if not available:
			p.rings += C.GIANT_RING_BONUS_RINGS
		elif bonus:
			p.shield = PlayerHealth.SHIELD_NONE
			p.rings += C.GIANT_RING_BONUS_RINGS
		else:
			p.shield = PlayerHealth.SHIELD_NONE
			save.use_ring(act, ring_id)
			save.store_return(level.frame_index, p.act_time, x, y)
			level.capture_for_special_stage(p, act, ring_id)
		return


## #1933-#1936: con menos de 7 esmeraldas, el anillo ya usado se quita.
func _check_used(save: SaveState, act: int) -> void:
	if _checked:
		return
	_checked = true
	if not save.has_all_emeralds() and ring_id >= 0 and save.is_ring_used(act, ring_id):
		remove()


## #1932: de vuelta con las 7 esmeraldas (X == 1), se quitan los anillos a
## menos de 200 px del jugador, entre 500 y 1000 ms. X vuelve a 0.
static func _step_seventh_return(level: Level, giant_rings: Array) -> void:
	var save := level.save_state
	var t := level.tick_count
	if not save.seventh_emerald_return or not save.has_all_emeralds() \
			or t <= C.GIANT_RING_REMOVE_AFTER_TICKS or t >= C.GIANT_RING_REMOVE_BEFORE_TICKS:
		return
	var removed := false
	for r: GiantRing in giant_rings:
		if r.active and r._player_near(level, C.GIANT_RING_ID_RANGE):
			r.remove()
			removed = true
	if removed:
		save.seventh_emerald_return = false


## Algún jugador vivo con |X del anillo - X del jugador| < reach.
func _player_near(level: Level, reach: int) -> bool:
	for p: Player in level.players:
		if not p.dead and not p.gone and absi(x - p.pixel_x()) < reach:
			return true
	return false


## #161 y #162: bajan 1 px y desaparecen al acabar la animación.
func _step_sparkles() -> void:
	if sparkles.is_empty():
		return
	for s: Dictionary in sparkles:
		s["y"] += C.GIANT_RING_SPARKLE_FALL
		s["age"] += 1
	sparkles = sparkles.filter(func(s: Dictionary) -> bool: return s["age"] < C.GIANT_RING_SPARKLE_LIFE)


## #163: primero se sortea la Y y después la X, como las acciones.
func _add_sparkle(level: Level) -> void:
	var sy := y - C.GIANT_RING_SPARKLE_OFFSET + level.next_random(C.GIANT_RING_SPARKLE_SPREAD)
	var sx := x - C.GIANT_RING_SPARKLE_OFFSET + level.next_random(C.GIANT_RING_SPARKLE_SPREAD)
	sparkles.append({"x": sx, "y": sy, "age": 0})
	effect_requested.emit(C.GIANT_RING_SPARKLE_EFFECT, Vector2i(sx, sy))
