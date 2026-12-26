class_name FinalFallAct2Scenes
extends RefCounted
## Orquestador de las tres escenas de Final Fall Acto 2 (frame 10 del .mfa,
## A158/A230): Eggman, Fang y Metal Sonic, una por archivo.
##
## No conoce el dibujo ni el audio: avisa con señales (las reenvía de cada
## escena) y expone `get_pieces()` con las piezas visibles (object, x, y, anim,
## direction, front) y `visible_parts()` con las mismas piezas en orden de
## dibujo (A160). Aquí viven lo común del acto: el reparto de piezas del
## layout, la mirada del jugador (#2138), los disparadores de fondo (#2160) y
## los bloqueos de control.

signal sound_requested(sample_name: String)
signal music_requested(action: String, sample_name: String, value: int)
signal effect_requested(effect_name: String, pos: Vector2i)
signal shake_requested(amount: int)
signal background_requested(state: int)

## Factor entero de la escena (ver FinalFallAct2SceneCommon).
const SCALE := FinalFallAct2SceneCommon.SCALE

## --- Objetos del .mfa que las escenas mueven (A160) ---
## Salen de lo inerte: la vista los dibuja desde visible_parts().
const PIECE_NAMES: Array[String] = [
	"eggman chase big", "Active object 13", "Active object 14", "Active 16",
	"Active object 8", "Master Emerald", "Active 19",
]
## 'fangbomb' del layout: su entrada solo presta el objeto a las creadas (#83).
const BOMB_NAME := "fangbomb"
## Piezas que pueden no tener entrada en el nivel: nombre -> object_handle y capa
## del .mfa. 'Active 8' (frame 10) lo crean #2142-#2145; 'Master Emerald' y las
## 'Active 19' esperan bajo el borde del mapa y el cargador las descarta.
const OFF_MAP_PARTS := {
	"Active 8": {"handle": 1222, "layer": 1},
	"Master Emerald": {"handle": 334, "layer": 1},
	"Active 19": {"handle": 1290, "layer": 1},
}
## Puesto de la Master Emerald al dibujar: justo detrás de Metal Sonic ('Active
## object 8', 351). En el .mfa (365) lo tapaba; decisión de Zuy (2026-12-25).
const MASTER_EMERALD_RANK := 350
## Disparadores de fondo que #2160 destruye ('outside 2' e 'inside 2').
const BG_TRIGGERS_REMOVED: Array[String] = ["bg_outside_2", "bg_inside_2"]


## #2138 (Player_Input A = 1): sustituye la entrada por «arriba». Sigue leyendo
## la fuente original para que un replay no se desfase.
class _LookUpInput:
	extends InputSource
	var inner: InputSource

	func _init(p_inner: InputSource = null) -> void:
		inner = p_inner

	func poll() -> InputState:
		if inner != null:
			inner.poll()
		var s := InputState.new()
		s.up = true
		return s


## Nombre de pieza -> ids del layout, en orden.
var _layout_ids := {}
## Jugador con la entrada sustituida por _LookUpInput (null si ninguno).
var _looker: Player = null
## true si los disparadores BG_TRIGGERS_REMOVED están desactivados.
var _bg_triggers_off := false

## Bloqueo de control compartido por las tres escenas.
var _locks := FinalFallAct2SceneCommon.Locks.new()

var _eggman := FinalFallAct2SceneEggman.new()
var _fang := FinalFallAct2SceneFang.new()
var _metal := FinalFallAct2SceneMetal.new()


func _init() -> void:
	for scene: FinalFallAct2SceneCommon in [_eggman, _fang, _metal]:
		scene.sound_requested.connect(func(n: String) -> void: sound_requested.emit(n))
		scene.music_requested.connect(func(a: String, n: String, v: int) -> void: music_requested.emit(a, n, v))
		scene.effect_requested.connect(func(n: String, pos: Vector2i) -> void: effect_requested.emit(n, pos))
		scene.shake_requested.connect(func(amt: int) -> void: shake_requested.emit(amt))
		scene.background_requested.connect(func(st: int) -> void: background_requested.emit(st))
	reset()


## Las escenas del nivel: se queda con las entradas inertes que mueve (las quita
## de la lista) y anota sus ids.
## metal_emeralds: si Metal Sonic se lleva también las siete esmeraldas.
static func create(inert: Array, metal_emeralds := true) -> FinalFallAct2Scenes:
	var scenes := FinalFallAct2Scenes.new()
	scenes._metal.carries_emeralds = metal_emeralds
	var keep: Array = []
	for e: Dictionary in inert:
		var oname := str(e["object"])
		if oname in PIECE_NAMES or oname == BOMB_NAME:
			if not scenes._layout_ids.has(oname):
				scenes._layout_ids[oname] = []
			scenes._layout_ids[oname].append(int(e["id"]))
		if not oname in PIECE_NAMES:
			keep.append(e)
	inert.assign(keep)
	return scenes


## Ids del layout que pueden salir en visible_parts().
func layout_ids() -> Array[int]:
	var ids: Array[int] = []
	for list: Array in _layout_ids.values():
		ids.append_array(list)
	return ids


## Objetos que se dibujan sin entrada en el layout.
func extra_handles() -> Array[int]:
	var handles: Array[int] = []
	for spec: Dictionary in OFF_MAP_PARTS.values():
		handles.append(int(spec["handle"]))
	return handles


## Piezas visibles de atrás hacia delante: {key, id (-1 sin layout), handle y
## layer (solo si id es -1), x, y, anim, direction}. El orden sigue los ids del
## layout; #2142 (Eggman) y #2164 / #2165 (esmeraldas) mandan al frente o al fondo.
func visible_parts() -> Array[Dictionary]:
	var back: Array[Dictionary] = []
	var ranked: Array = []
	var front: Array[Dictionary] = []
	var count := {}
	for piece: Dictionary in get_pieces():
		var oname := str(piece["object"])
		var n := int(count.get(oname, 0))
		count[oname] = n + 1
		var ids: Array = _layout_ids.get(oname, [])
		var part := piece.duplicate()
		part["key"] = "%s#%d" % [oname, n]
		part["id"] = -1 if ids.is_empty() else int(ids[n % ids.size()])
		if ids.is_empty():
			if not OFF_MAP_PARTS.has(oname):
				push_warning("FinalFallAct2Scenes: '%s' sin objeto conocido, no se dibuja" % oname)
				continue
			part.merge(OFF_MAP_PARTS[oname])
		if oname == "Active 19":
			(front if piece["front"] else back).append(part)
			continue
		# Disparos y bombas se crean en juego: encima de lo que ya estaba.
		var rank: int = part["id"]
		if oname == "Master Emerald":
			rank = MASTER_EMERALD_RANK
		elif oname == "Active 8" or oname == BOMB_NAME:
			rank = 1 << 20
		if oname == "eggman chase big" and piece["front"]:
			rank = 1 << 21
		ranked.append([rank, ranked.size(), part])
	ranked.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for r: Array in ranked:
		back.append(r[2])
	back.append_array(front)
	return back


## p reaparece. Si no queda otro jugador en juego, el frame vuelve a empezar como
## en el original y solo se consumen las escenas anteriores al punto de reaparición.
func on_player_respawn(p: Player, level: Level) -> void:
	for q: Player in level.players:
		if q != p and not q.dead and not q.gone:
			return
	reset()
	mark_passed_checkpoint(p.pixel_x())
	if _eggman.egg_bg_removed:
		background_requested.emit(FinalFallAct2SceneEggman.EGG_BG_AFTER_CHASE)


## p sale del nivel: se le devuelve la entrada y el control.
func on_player_removed(p: Player) -> void:
	if p == _looker:
		_release_look_up()
	if _locks.erase(p.get_instance_id()):
		p.control_locked = false


## Reinicia las tres escenas al estado inicial del frame (#71, #2162) y libera
## cualquier bloqueo de control pendiente.
func reset() -> void:
	_release_look_up()
	_locks.unlock_all()
	_eggman.reset()
	_fang.reset()
	_metal.reset()


## Marca como consumidas las escenas cuyo disparador quedó atrás de un punto
## de control, para que no se repitan al reaparecer en ese checkpoint.
func mark_passed_checkpoint(checkpoint_x: int) -> void:
	_eggman.mark_passed_checkpoint(checkpoint_x)
	_metal.mark_passed_checkpoint(checkpoint_x)
	_fang.mark_passed_checkpoint(checkpoint_x)


## Avanza un tick (60 Hz) las tres escenas.
## `view_rect` representa Storyboard.expr_2..5 (izquierda, arriba, ancho, alto).
func step(level: Level, players: Array, view_rect: Rect2i) -> void:
	_locks.prune(players)
	_eggman.step(players, view_rect, _locks)
	_fang.step(level, players, view_rect, _locks)
	_metal.step(players, _locks)
	# Sin nivel (pruebas de la escena) no hay a quién darle entrada ni fondo.
	if level != null:
		_sync_look_up(players)
		_sync_bg_triggers(level)


func _sync_look_up(players: Array) -> void:
	var p := _eggman.looking_up_player(players)
	if p != _looker:
		_release_look_up()
		if p != null:
			p.input_source = _LookUpInput.new(p.input_source)
			p.look_moves_camera = false
			_looker = p
	# La entrada ya está sustituida; control_locked la dejaría vacía.
	if _looker != null:
		_looker.control_locked = false


func _release_look_up() -> void:
	if is_instance_valid(_looker):
		_looker.look_moves_camera = true
	if is_instance_valid(_looker) and _looker.input_source is _LookUpInput:
		_looker.input_source = (_looker.input_source as _LookUpInput).inner
		_looker.control_locked = _locks.has(_looker.get_instance_id())
	_looker = null


## #2160 destruye 'outside 2' e 'inside 2'; al reiniciar la escena vuelven.
func _sync_bg_triggers(level: Level) -> void:
	if _bg_triggers_off == _eggman.egg_bg_removed:
		return
	_bg_triggers_off = _eggman.egg_bg_removed
	for t: LevelTriggers.Trigger in level.triggers.triggers:
		if t.trigger_type in BG_TRIGGERS_REMOVED:
			t.active = not _bg_triggers_off


## Piezas visibles de las tres escenas, en el orden en que las dibuja la vista.
func get_pieces() -> Array[Dictionary]:
	var pieces: Array[Dictionary] = []
	pieces.append_array(_eggman.pieces())
	pieces.append_array(_fang.pieces())
	pieces.append_array(_metal.pieces())
	return pieces


## Estado completo de las tres escenas en este tick (A230), para comparar
## corridas. No incluye referencias a jugadores ni bloqueos (no son valores).
func snapshot() -> Array:
	return _eggman.snapshot() + _fang.snapshot() + _metal.snapshot()


# --- Reenvíos que las pruebas y la vista leen en el orquestador ------------

## true mientras el acto conserva la música de entrada (#2160).
func is_intro_music_pending() -> bool:
	return _eggman.is_intro_music_pending()


## true si la escena de Eggman se consumió sin reproducirse (punto de control).
func is_intro_skipped() -> bool:
	return _eggman.is_intro_skipped()


## true mientras la escena de introducción de Eggman está activa.
func is_intro_scene_active() -> bool:
	return _eggman.is_intro_scene_active()


## ID del jugador que debe mirar hacia arriba, o -1.
func looking_up_player_id() -> int:
	return _eggman.looking_up_player_id()


## Avisa que terminó una pista musical (para #2161).
func notify_music_finished(sample_name: String) -> void:
	_eggman.notify_music_finished(sample_name)


# --- Estado de la escena de Eggman expuesto como antes --------------------
# Las pruebas de los bloques anteriores leen estos nombres en el orquestador.
var egg_flag0: bool:
	get: return _eggman.egg_flag0
	set(value): _eggman.egg_flag0 = value
var egg_done: bool:
	get: return _eggman.egg_done
	set(value): _eggman.egg_done = value
var egg_a: int:
	get: return _eggman.egg_a
	set(value): _eggman.egg_a = value
var egg_x: int:
	get: return _eggman.egg_x
	set(value): _eggman.egg_x = value
var egg_y40: int:
	get: return _eggman.egg_y40
	set(value): _eggman.egg_y40 = value
var egg_visible: bool:
	get: return _eggman.egg_visible
	set(value): _eggman.egg_visible = value
var egg_transition_started: bool:
	get: return _eggman.egg_transition_started
	set(value): _eggman.egg_transition_started = value


# --- Estado de la escena de Fang expuesto como antes ----------------------
var fang_started: bool:
	get: return _fang.fang_started
	set(value): _fang.fang_started = value
var fang_bombs: Array[Dictionary]:
	get: return _fang.fang_bombs


# --- Estado de la escena de Metal Sonic expuesto como antes ---------------
var metal_started: bool:
	get: return _metal.metal_started
	set(value): _metal.metal_started = value
var metal_alive: bool:
	get: return _metal.metal_alive
	set(value): _metal.metal_alive = value
var metal_emeralds_alive: bool:
	get: return _metal.metal_emeralds_alive
	set(value): _metal.metal_emeralds_alive = value
var m11_alive: bool:
	get: return _metal.m11_alive
	set(value): _metal.m11_alive = value
