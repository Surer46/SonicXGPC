extends BossActor
## Fang del Acto 2 de Peak Panic, con vehículo (A396). Eventos #144-#236 y
## #244-#261 del frame 12; cada método cita los suyos.
##
## x / y son el hotspot de 'Active 21'. La entrada, la cámara y la reaparición son
## las del Fang de Final Fall (#144-#161 repiten sus eventos), así que las lleva
## un FangBoss interno (`arena`); aquí va solo el vehículo.

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = [C.FANG_TRIGGER_START, C.FANG_TRIGGER_STOP]

## Objetos del layout que toma.
const BODY := "Active 21"
const PILOT := "fangvehicle"
const ANCHORS := ["clawL", "clawR"]
const ARMS := ["LclawL", "LclawR", "RclawL", "RclawR"]
const SHOTS := ["crab bullet", "crab bullet 2"]


## 'clawL' / 'clawR': ancla invisible de una pinza. side es 1 (izquierda) o -1.
class Claw:
	extends RefCounted
	var side := 1
	var home := Vector2i.ZERO   # A y F
	var base5 := 0              # B en quintos
	var x := 0
	var y := 0
	var swing := 0              # C, grados
	var lift := 0               # D, medios grados
	var opening := 0            # E
	var recoil5 := 0            # G en quintos
	var fired := false          # H
	var shooting := false       # #185 ya disparó en esta carga
	var charge := 0             # I
	var wait := 0               # G / H de 'Active 21'


## La cámara de Final Fall con el tope de subida que pide esta pantalla (A611).
class ViewArena:
	extends FangBoss
	var rise_cap := C.FANG_CAMERA_RISE_MAX

	func camera_rise_cap() -> int:
		return rise_cap


## FangBoss que lleva fangstart / fangboss y la cámara.
var arena: ViewArena = null
var claws: Array[Claw] = []
## 'Active 21' O: golpes que le quedan.
var hits_left := C.PP_FANG2_HITS
var invuln := 0              # P
var defeat_ticks := 0        # Q
## true desde el primer salto (#169): antes está enterrado bajo el suelo.
var emerged := false
## true desde #228: solo quedan los restos.
var wrecked := false
var pilot_x := 0
var pilot_y := 0
var pilot_gone := false
var level_volume := 0
var entry_volume := 0
var shake_ticks := 0
var shake := Vector2i.ZERO
## Balas invisibles: {side, x, y_sub, y, falling}.
var shots: Array = []
## Chispas que dañan: {kind, x, y, age}.
var sparks: Array = []
## 'Explosion 2' de las balas, de donde salen las ondas: {x_sub, x, y, vx, a}.
var waves: Array = []
## 'bossmash 6/7/8/9/10': {handle, x_sub, x, y, y5, vx, vy5, angle, n}.
var chunks: Array = []

var _home := Vector2i.ZERO
var _pilot_home := Vector2i.ZERO
var _claw_homes: Array[Vector2i] = []
var _pilot_id := 0
var _booted := false
var _speed5 := 0             # A en quintos
var _cool := 0               # C
var _rest := 0               # D
var _period := 0             # E
var _delay := 0              # F
var _jump_armed := true
var _pilot_speed5 := 0
var _pilot_base5 := 0
var _pilot_angle := 0
var _music_started := false
## Pista del acto, la que se funde.
var _level_track := ""
## Acumuladores de los 'every' de la derrota (#219-#223), por periodo en ms.
var _timers := {}
## A610, solo dibujo: ticks de la entrada y cuánto faltaban las pinzas por subir
## y la navecilla por bajar al empezar.
var _entry_ticks := 0
var _claw_rise := 0
var _pilot_drop := 0
## true mientras quien entró por la derecha camina hasta 'fangboss'.
var _walking_back := false
## A611, solo cámara: alto de la vista en el tick anterior.
var _view_height := 0
## Número de la siguiente chispa o resto (clave de su dibujo).
var _serial := 0


## Quita siempre sus piezas de `inert` y crea el jefe solo con Knuckles (A610).
static func claim(inert: Array, _params: Dictionary, character: int) -> Array:
	var found := {}
	for e: Dictionary in inert:
		var name := str(e["object"])
		if name == BODY or name == PILOT or name in ANCHORS or name in ARMS or name in SHOTS:
			found[name] = e
	for e: Dictionary in found.values():
		inert.erase(e)
	if character != C.CHARACTER_KNUCKLES or not found.has(BODY) or not found.has(PILOT) \
			or not found.has_all(ANCHORS):
		return []
	var boss: BossActor = load("res://levels/peak_panic/act_2/boss/fang_vehicle.gd").new()
	boss.call("_setup", found)
	return [boss]


func _setup(found: Dictionary) -> void:
	var body: Dictionary = found[BODY]
	id = int(body["id"])
	object_name = BODY
	kind = "enemy"
	spawn_x = int(body["x"])
	spawn_y = int(body["y"])
	_home = Vector2i(spawn_x, spawn_y)
	_pilot_id = int(found[PILOT]["id"])
	_pilot_home = Vector2i(int(found[PILOT]["x"]), int(found[PILOT]["y"]))
	for anchor: String in ANCHORS:
		_claw_homes.append(Vector2i(int(found[anchor]["x"]), int(found[anchor]["y"])))
	arena = ViewArena.new()
	arena.id = -1
	arena.object_name = "fangstart"
	arena.kind = "enemy"
	_load_state()


## #163 / #164: estado recién cargado.
func _load_state() -> void:
	x = _home.x
	y = _home.y
	claws.clear()
	for i in _claw_homes.size():
		var c := Claw.new()
		c.side = 1 if i == 0 else -1
		c.home = _claw_homes[i]
		c.base5 = c.home.y * C.PP_FANG2_FIFTHS
		c.x = c.home.x
		c.y = c.home.y
		claws.append(c)
	hits_left = C.PP_FANG2_HITS
	invuln = 0
	defeat_ticks = 0
	emerged = false
	wrecked = false
	flash_on = false
	pilot_x = _pilot_home.x
	pilot_y = _pilot_home.y
	pilot_gone = false
	shake_ticks = 0
	shake = Vector2i.ZERO
	shots = []
	sparks = []
	waves = []
	chunks = []
	_booted = false
	_speed5 = 0
	_cool = 0
	_rest = 0
	_delay = 0
	_jump_armed = true
	_pilot_speed5 = 0
	_pilot_base5 = _pilot_home.y * C.PP_FANG2_FIFTHS
	_pilot_angle = 0
	_music_started = false
	_timers = {}
	_entry_ticks = 0
	_claw_rise = 0
	_pilot_drop = 0
	_walking_back = false
	_view_height = 0


# --- Interfaz de jefe ----------------------------------------------------------

func steps_early() -> bool:
	return true


func ends_act() -> bool:
	return false


func preload_track() -> String:
	return C.PP_FANG2_MUSIC


func shake_offset() -> Vector2i:
	return shake


func confines_players() -> bool:
	return arena.confines_players()


func is_defeated() -> bool:
	return hits_left <= 0


func is_beaten_behind(pos: Vector2i, level: Level) -> bool:
	var start: Rect2i = level.triggers.rect_of(C.FANG_TRIGGER_START)
	return hits_left <= 0 and start.has_area() and pos.x >= start.position.x


func mark_beaten() -> void:
	arena.consumed = true
	hits_left = 0
	defeat_ticks = C.PP_FANG2_DEFEAT_END
	wrecked = true
	pilot_gone = true


func release(camera: PixelCamera) -> void:
	arena.release(camera)


func on_player_removed(p: Player) -> void:
	arena.on_player_removed(p)


## La arena decide si la pelea se reinicia; si lo hace, aquí también.
func on_player_respawn(p: Player, level: Level) -> void:
	var was_started := arena.entry_started
	arena.on_player_respawn(p, level)
	if was_started and not arena.entry_started:
		if _music_started:
			music_requested.emit("stop", C.PP_FANG2_MUSIC, 0)
		if level_volume != entry_volume:
			_set_level_volume(entry_volume)
		_load_state()


func layout_ids() -> Array:
	return [id, _pilot_id]


func extra_handles() -> Array[int]:
	var handles: Array[int] = [
		C.PP_FANG2_HANDLE_LCLAW_L,
		C.PP_FANG2_HANDLE_LCLAW_R,
		C.PP_FANG2_HANDLE_RCLAW_L,
		C.PP_FANG2_HANDLE_RCLAW_R,
	]
	for h: int in C.PP_FANG2_HANDLE_BALLS:
		handles.append(h)
	for h: int in C.PP_FANG2_SPARK_HANDLES.values():
		handles.append(h)
	for piece: Array in C.PP_FANG2_CHUNKS:
		handles.append(int(piece[0]))
	for piece: Array in C.PP_FANG2_CHUNK_7_SPLIT:
		handles.append(int(piece[0]))
	return handles


# --- Tick -----------------------------------------------------------------------

## Un tick, en el orden de los eventos.
func step(level: Node) -> void:
	var lv := level as Level
	_boot(lv)
	arena._pick_lead(lv)
	# Solo la entrada: los golpes rechazados de Fang (A439) irían contra el FangBoss
	# interno, que no se ve; el vehículo no asoma hasta que empieza la pelea.
	_step_side_entry(lv)
	_step_view_rise(lv)
	if not _walking_back:
		arena._step_intro(lv)
	arena._step_camera(lv)
	_step_claw_positions()
	_step_entry_view(lv)
	_step_pilot(lv)
	_step_slam()
	_step_sink(lv)
	_step_claw(lv, claws[0], claws[1])
	_step_claw(lv, claws[1], claws[0])
	_step_shots(lv)
	_step_sparks(lv)
	_step_contacts(lv)
	if invuln > 0:  # #216
		invuln -= 1
	_step_defeat(lv)
	_step_music()
	_step_chunks(lv)
	_step_shake(lv)


## Estado de la pelea, para comparar corridas tick a tick.
func snapshot() -> Array:
	return [x, y, hits_left, invuln, defeat_ticks, _speed5, _cool, _rest, _period, _delay,
		claws.map(func(c: Claw) -> Array: return [c.x, c.y, c.opening, c.charge, c.wait]),
		shots.map(func(s: Dictionary) -> Array: return [s["x"], s["y"], s["falling"]]),
		sparks.size(), waves.size(), chunks.size(), level_volume, shake, pilot_y]


## #163: valores que dependen del nivel.
func _boot(level: Level) -> void:
	if _booted:
		return
	_booted = true
	_period = C.PP_FANG2_FIRST_WAIT + level.next_random(C.PP_FANG2_FIRST_WAIT_RAND)
	entry_volume = level.zone.music_volume
	level_volume = entry_volume
	_level_track = level.zone.music_track


# --- Entrada (A610) --------------------------------------------------------------

## A610: desde el pozo se cae a la arena por la derecha de 'fangstart', que así no
## se cruza. Al pisar allí empieza la misma entrada; quien queda pasado 'fangboss'
## camina hacia la izquierda hasta él.
func _step_side_entry(level: Level) -> void:
	var stop: Rect2i = level.triggers.rect_of(C.FANG_TRIGGER_STOP)
	if _walking_back:
		var lead := arena.lead
		if lead.pixel_x() > stop.end.x:
			lead.facing_left = true
			BossCombat.set_speed_x(lead, -C.FANG_WALK_MIN_SPEED)
		else:
			_walking_back = false
			arena.stop_reached = true
			BossCombat.set_speed_x(lead, 0)
		return
	if arena.entry_started or arena.consumed:
		return
	var start: Rect2i = level.triggers.rect_of(C.FANG_TRIGGER_START)
	for p: Player in level.players:
		var box := LevelTriggers.player_box(p)
		if not _alive(p) or not KnuxRock.is_knuckles(p) or not p.grounded \
				or box.position.x < start.end.x \
				or not C.PP_FANG2_ARENA.has_point(Vector2i(p.pixel_x(), p.pixel_y())):
			continue
		arena.entry_started = true
		arena.lead = p
		arena.entry_volume = arena.level_volume
		arena._lock(p)
		arena._stand(p)
		_walking_back = p.pixel_x() > stop.end.x
		return


## A611: cuánto sube la vista en esta pantalla para que su borde de abajo corte el
## casco y las pinzas en reposo. Solo cámara.
func _step_view_rise(level: Level) -> void:
	var height := level.camera.screen_size().y
	var rise := maxi(0, _unrisen_view_end(level.camera) - _cut_y())
	var held := arena.entry_started and not arena.returning and not arena.consumed
	if held:
		# Si la vista cambia de tamaño, la subida ya hecha se corrige de golpe.
		if _view_height > 0 and height != _view_height:
			arena.camera_rise += rise - arena.rise_cap
		arena.camera_rise = clampi(arena.camera_rise, 0, rise)
	_view_height = height
	arena.rise_cap = rise


## Borde de abajo de la vista sin la subida de la pelea.
static func _unrisen_view_end(cam: PixelCamera) -> int:
	return cam.cam_y - cam.boss_offset_y - cam.object_offset_y + cam.screen_size().y


## y de mundo del borde de abajo de la vista en la pelea.
func _cut_y() -> int:
	var hull := _home.y - _jump_height() + C.PP_FANG2_BODY_H - C.PP_FANG2_BODY_HOT_Y
	var claw := mini(_claw_homes[0].y, _claw_homes[1].y) + C.PP_FANG2_CLAW_BOTTOM
	return mini(hull, claw) - C.PP_FANG2_CUT_MARGIN


## Píxeles que sube el cuerpo en lo más alto de un salto (#169-#172).
static func _jump_height() -> int:
	var at := 0
	var top := 0
	for speed5: int in range(C.PP_FANG2_JUMP_SPEED5 + 1, C.PP_FANG2_JUMP_END5):
		at += floori(float(speed5) / C.PP_FANG2_FIFTHS)
		top = mini(top, at)
	return -top


## Lo que a la vista le falta por subir: las pinzas se dibujan esos px más abajo,
## donde quedarán en pantalla.
func _rise_left() -> int:
	if arena.returning or arena.consumed:
		return 0
	return maxi(0, arena.rise_cap - arena.camera_rise)


## Solo dibujo: mide una vez cuánto hay que apartar las piezas para que salgan de
## fuera de la vista.
func _step_entry_view(level: Level) -> void:
	if not arena.entry_started:
		return
	if _entry_ticks == 0:
		var view := _view(level)
		var end := _unrisen_view_end(level.camera) - arena.rise_cap
		# El primer dibujo ya ha subido un paso.
		_claw_rise = maxi(0, end - mini(claws[0].y, claws[1].y) + C.PP_FANG2_CLAW_TOP
			+ C.PP_FANG2_ENTRY_SPEED)
		_pilot_drop = maxi(0, pilot_y - view.position.y + C.PP_FANG2_ENTRY_MARGIN)
	_entry_ticks += 1


func _entry_left(distance: int) -> int:
	return maxi(0, distance - _entry_ticks * C.PP_FANG2_ENTRY_SPEED)


# --- Vehículo (#165-#178) -------------------------------------------------------

## #165 / #166: balanceo de las anclas.
func _step_claw_positions() -> void:
	for c: Claw in claws:
		if hits_left > 0:
			c.x = c.home.x + c.side * int(_cos(c.swing) * C.PP_FANG2_SWING_X)
			c.y = int(float(c.base5) / C.PP_FANG2_FIFTHS
				+ c.side * _sin(c.lift / 2.0) * C.PP_FANG2_SWING_Y)
		c.swing = (c.swing + C.PP_FANG2_SWING_STEP) % 360
		c.lift = (c.lift + C.PP_FANG2_LIFT_STEP_HALF) % 720


## #166-#168: Fang flota en su navecilla y se va hacia arriba al empezar.
func _step_pilot(level: Level) -> void:
	if pilot_gone:
		return
	_pilot_base5 -= _pilot_speed5
	pilot_y = int(float(_pilot_base5) / C.PP_FANG2_FIFTHS + _cos(_pilot_angle) * C.PP_FANG2_PILOT_BOB)
	_pilot_angle = (_pilot_angle + C.PP_FANG2_PILOT_STEP) % 360
	if not arena.fight_on:
		return
	if pilot_y < _view(level).position.y - C.PP_FANG2_PILOT_GONE_ABOVE:
		pilot_gone = true
	elif _pilot_speed5 < C.PP_FANG2_PILOT_MAX5:
		_pilot_speed5 += 1


## #169-#173 y #178: el salto del cuerpo y el golpe al tocar fondo.
func _step_slam() -> void:
	var alive := hits_left > 0
	var fighting := arena.fight_on
	var jump := alive and fighting and _delay >= C.PP_FANG2_EMERGE_DELAY and _cool == 0
	if jump and _jump_armed:  # #169 (una vez)
		_speed5 = C.PP_FANG2_JUMP_SPEED5
		emerged = true
	_jump_armed = not jump
	if not fighting or not alive:
		return
	var slammed := _cool > 0  # bandera 1
	if _delay >= C.PP_FANG2_EMERGE_DELAY and not slammed and _speed5 < C.PP_FANG2_JUMP_END5:
		_speed5 += 1
	if not slammed and _speed5 >= C.PP_FANG2_JUMP_END5:  # #171
		_cool = 1
		_speed5 = 0
		_impact()
	elif slammed:  # #173
		_cool += 1
	else:  # #172
		y += floori(float(_speed5) / C.PP_FANG2_FIFTHS)
		for c: Claw in claws:
			c.base5 += _speed5 * C.PP_FANG2_CLAW_JUMP_SCALE
	if _delay < C.PP_FANG2_EMERGE_DELAY:
		_delay += 1


## #171: sonido y sacudida del golpe.
func _impact() -> void:
	sound_requested.emit(C.PP_FANG2_SOUND_IMPACT)
	shake_ticks = C.PP_FANG2_SHAKE_TICKS


## #174-#177: vuelta al reposo y espera hasta el siguiente salto.
func _step_sink(level: Level) -> void:
	if hits_left <= 0:
		return
	if _cool > C.PP_FANG2_SINK_AFTER:
		if claws[0].y < claws[0].home.y:
			for c: Claw in claws:
				c.base5 += C.PP_FANG2_FIFTHS
		if y < _home.y:
			y += 1
	if y >= _home.y:
		_rest += 1
	if _rest > _period:
		_speed5 = 0
		_rest = 0
		_cool = 0
		_period = C.PP_FANG2_WAIT + level.next_random(C.PP_FANG2_WAIT_RAND)


# --- Pinzas (#179-#196) ---------------------------------------------------------

## #179-#196: la pinza se abre mientras está arriba y, abierta del todo,
## dispara y retrocede.
func _step_claw(level: Level, c: Claw, other: Claw) -> void:
	var floor_y := c.home.y
	if hits_left > 0 and arena.fight_on and other.y > floor_y and c.y < floor_y:
		c.wait += 1
	if c.y > floor_y:
		c.wait = 0
		c.fired = false
	if c.opening < C.PP_FANG2_OPEN_MAX and c.wait > C.PP_FANG2_OPEN_AFTER:
		c.opening += C.PP_FANG2_OPEN_STEP
	if c.opening > 0 and c.wait == 0:
		c.opening -= C.PP_FANG2_OPEN_STEP
	if not c.fired and c.opening == C.PP_FANG2_OPEN_MAX:
		c.charge += 1
	if c.charge <= C.PP_FANG2_CHARGE:
		return
	c.base5 += c.recoil5
	if hits_left > 0 and not c.shooting:
		c.shooting = true
		c.recoil5 = C.PP_FANG2_RECOIL5
		var sy := c.y + C.PP_FANG2_SHOT_DY
		shots.append({"side": c.side, "x": c.x, "y_sub": sy << C.SUBPIXEL_SHIFT, "y": sy, "falling": false})
		sound_requested.emit(C.PP_FANG2_SOUND_SHOT)
	if c.recoil5 > -C.PP_FANG2_RECOIL5:
		c.recoil5 -= 1
	if c.recoil5 <= -C.PP_FANG2_RECOIL5:
		c.fired = true
		c.charge = 0
		c.recoil5 = 0
		c.shooting = false


# --- Balas, chispas y ondas (#197-#207, #2511-#2517) ----------------------------

## Suben hasta salir por arriba y vuelven a caer cerca del jefe (#201-#204).
func _step_shots(level: Level) -> void:
	var view := _view(level)
	var keep: Array = []
	for s: Dictionary in shots:
		var dy_sub: int = C.PP_FANG2_SHOT_SPEED if s["falling"] else -C.PP_FANG2_SHOT_SPEED
		var y_sub: int = int(s.get("y_sub", int(s["y"]) << C.SUBPIXEL_SHIFT)) + dy_sub
		s["y_sub"] = y_sub
		s["y"] = y_sub >> C.SUBPIXEL_SHIFT
		if not s["falling"] and s["y"] < view.position.y - C.PP_FANG2_SHOT_TURN_ABOVE:
			s["x"] = x - C.PP_FANG2_DROP_STEP + level.next_random(C.PP_FANG2_DROP_SLOTS) \
				* C.PP_FANG2_DROP_STEP
			s["falling"] = true
		elif s["falling"] and BossCombat.in_floor(level, s["x"], s["y"]):
			_explode_shot(level, s)
			continue
		elif s["y"] > level.collision_map.height_px:
			continue
		keep.append(s)
	shots = keep


## #203 / #204 y #2511 / #2513: explosión y sus tres 'Explosion 2'.
func _explode_shot(level: Level, s: Dictionary) -> void:
	effect_requested.emit("Effects_Explosion01", Vector2i(s["x"], s["y"]))
	shake_ticks = C.PP_FANG2_SHAKE_TICKS
	sound_requested.emit(C.PP_FANG2_SOUND_BOOM)
	for i in C.PP_FANG2_WAVE_COUNT:
		var speed: int = C.PP_FANG2_WAVE_SPEED_BASE + level.next_random(C.PP_FANG2_WAVE_SPEED_RAND)
		var left := level.next_random(2) == 1
		waves.append({"x_sub": int(s["x"]) << C.SUBPIXEL_SHIFT, "x": s["x"], "y": s["y"],
			"vx": (-speed if left else speed) * C.PP_FANG2_SPEED_UNIT,
			"a": -(C.PP_FANG2_WAVE_VY_BASE + level.next_random(C.PP_FANG2_WAVE_VY_RAND))})


func _next_serial() -> int:
	_serial += 1
	return _serial


## #197-#200 y #207: una chispa por bala y por onda cada tick; se acaban con su
## animación.
func _step_sparks(level: Level) -> void:
	var keep: Array = []
	for s: Dictionary in sparks:
		s["age"] += 1
		if s["age"] < C.PP_FANG2_SPARK_TICKS:
			keep.append(s)
	sparks = keep
	for s: Dictionary in shots:
		var dx: int = level.next_random(C.PP_FANG2_SPARK_SPREAD) - C.PP_FANG2_SPARK_SPREAD / 2
		var dy: int = level.next_random(C.PP_FANG2_SPARK_SPREAD) - C.PP_FANG2_SPARK_SPREAD / 2
		sparks.append({"kind": "shot_l" if s["side"] > 0 else "shot_r",
			"x": int(s["x"]) + dx, "y": int(s["y"]) + dy, "age": 0, "n": _next_serial()})
	var bottom := _view(level).end.y + C.PP_FANG2_WAVE_BOTTOM_MARGIN
	var alive: Array = []
	for w: Dictionary in waves:
		if arena.fight_on and hits_left > 0:
			sparks.append({"kind": "wave", "x": w["x"], "y": w["y"], "age": 0, "n": _next_serial()})
		w["x_sub"] += w["vx"]
		w["x"] = int(w["x_sub"]) >> C.SUBPIXEL_SHIFT
		w["a"] += 1
		w["y"] += int(w["a"]) / C.PP_FANG2_WAVE_VY_DIV
		if w["y"] <= bottom:
			alive.append(w)
	waves = alive


# --- Contactos (#208-#215) ------------------------------------------------------

func body_rect() -> Rect2i:
	return Rect2i(x - C.PP_FANG2_BODY_HOT_X, y - C.PP_FANG2_BODY_HOT_Y,
		C.PP_FANG2_BODY_W, C.PP_FANG2_BODY_H)


func spark_rect(s: Dictionary) -> Rect2i:
	var half: int = C.PP_FANG2_WAVE_HALF if s["kind"] == "wave" else C.PP_FANG2_SPARK_HALF
	return Rect2i(int(s["x"]) - half, int(s["y"]) - half, half * 2 + 1, half * 2 + 1)


func _step_contacts(level: Level) -> void:
	if not arena.fight_on or hits_left <= 0:
		return
	for p: Player in level.players:
		if not _alive(p):
			continue
		var sensor := LevelTriggers.character_sensor_box(p)
		for s: Dictionary in sparks:
			if sensor.intersects(spark_rect(s)):
				PlayerHealth.touch_chk_hurt(p, int(s["x"]), level)
				break
		var body := body_rect()
		if not emerged or not sensor.intersects(body):
			continue
		if not BossCombat.is_attacking(p):  # #211
			PlayerHealth.touch_chk_hurt(p, body.get_center().x, level)
		elif invuln == 0 and hits_left > 0:
			_take_hit(p, body)


## #212-#215. En el aire el original solo llega a #213 (#214 / #215 quedan
## muertos porque #213 ya puso P): aquí el rebote sale además según el lado.
func _take_hit(p: Player, body: Rect2i) -> void:
	if p.grounded:
		BossCombat.set_speed_x(p, -BossCombat.speed_x(p) * C.PP_FANG2_BOUNCE_GROUND_TENTHS / 10)
	else:
		var from_left := BossCombat.side_sensor(p, -1).intersects(body)
		var from_right := BossCombat.side_sensor(p, 1).intersects(body)
		p.ysp = mini(-p.ysp, C.PP_FANG2_BOUNCE_Y)
		if from_left:
			p.xsp = C.PP_FANG2_BOUNCE_X
		elif from_right:
			p.xsp = -C.PP_FANG2_BOUNCE_X
	hits_left -= 1
	invuln = C.PP_FANG2_HIT_INVULN
	sound_requested.emit(C.PP_FANG2_SOUND_HIT)


# --- Derrota (#218-#234) --------------------------------------------------------

func _step_defeat(level: Level) -> void:
	var fired := {}
	for ms: int in C.PP_FANG2_EVERY_MS:
		var limit := ms * C.FANG_TICKS_PER_SECOND
		var acc: int = int(_timers.get(ms, 0)) + C.FANG_TIMER_PER_TICK
		fired[ms] = acc >= limit
		_timers[ms] = acc - limit if acc >= limit else acc
	if hits_left > 0:
		return
	defeat_ticks += 1
	if defeat_ticks < C.PP_FANG2_DEFEAT_FLASH:
		_defeat_explosions(level, fired)
	elif defeat_ticks == C.PP_FANG2_DEFEAT_FLASH:  # #227
		sound_requested.emit(C.PP_FANG2_SOUND_BOOM)
		music_requested.emit("stop", C.PP_FANG2_MUSIC, 0)
		flash_on = true
	elif defeat_ticks == C.PP_FANG2_DEFEAT_END:
		_wreck(level)


## #219-#223 y #229-#234.
func _defeat_explosions(level: Level, fired: Dictionary) -> void:
	if fired[C.PP_FANG2_EVERY_MS[0]]:
		sound_requested.emit(C.PP_FANG2_SOUND_HIT)
		for anchor: Vector2i in [Vector2i(x, y + 3), Vector2i(claws[1].x, claws[1].y - 30),
				Vector2i(claws[0].x, claws[0].y - 30)]:
			var dx: int = level.next_random(C.PP_FANG2_BURST_W) - C.PP_FANG2_BURST_W / 2
			var dy: int = level.next_random(C.PP_FANG2_BURST_H) - C.PP_FANG2_BURST_H / 2
			effect_requested.emit("crabexplode1", anchor + Vector2i(dx, dy))
	for i in C.PP_FANG2_BLASTS.size():
		if fired[C.PP_FANG2_EVERY_MS[i + 1]]:
			effect_requested.emit("Effects_Explosion01", Vector2i(x, y) + C.PP_FANG2_BLASTS[i])


## #228 y #253: el vehículo se rompe y la cámara vuelve.
func _wreck(level: Level) -> void:
	flash_on = false
	wrecked = true
	var parents := _claw_spots(Vector2i.ZERO)
	for piece: Array in C.PP_FANG2_CHUNKS:
		chunks.append(_make_chunk(level, piece[0], parents[piece[1]] + Vector2i(piece[2], piece[3])))
	if arena.fight_on and not arena.consumed:
		arena.fight_on = false
		arena.returning = true
		arena.consumed = true


func _make_chunk(level: Level, handle: int, at: Vector2i) -> Dictionary:
	var speed: int = C.PP_FANG2_CHUNK_SPEED_BASE + level.next_random(C.PP_FANG2_CHUNK_SPEED_RAND)
	var left := level.next_random(2) == 1
	return {"handle": handle, "x_sub": at.x << C.SUBPIXEL_SHIFT, "x": at.x, "y": at.y,
		"y5": at.y * C.PP_FANG2_FIFTHS,
		"vx": (-speed if left else speed) * C.PP_FANG2_SPEED_UNIT,
		"vy5": -(C.PP_FANG2_CHUNK_VY_BASE + level.next_random(C.PP_FANG2_CHUNK_VY_RAND))
			* C.PP_FANG2_FIFTHS,
		"angle": level.next_random(360), "n": _next_serial()}


## #254, #255, #257-#261 y #269.
func _step_chunks(level: Level) -> void:
	if chunks.is_empty():
		return
	var bottom := _view(level).end.y + C.PP_FANG2_CHUNK_BOTTOM_MARGIN
	var keep: Array = []
	var split: Array = []
	for d: Dictionary in chunks:
		d["x_sub"] += d["vx"]
		d["x"] = int(d["x_sub"]) >> C.SUBPIXEL_SHIFT
		d["vy5"] += 1
		d["y"] = floori(float(d["y5"]) / C.PP_FANG2_FIFTHS)
		d["y5"] += d["vy5"]
		d["angle"] = (int(d["angle"]) + C.PP_FANG2_CHUNK_SPIN) % 360
		if d["y"] > bottom:
			continue
		if _try_split_chunk(level, d, split):
			continue
		keep.append(d)
	chunks = keep + split


## #269: 'bossmash 7' se parte en 'bossmash 9' y 'bossmash 10' al caer contra terreno.
func _try_split_chunk(level: Level, d: Dictionary, split: Array) -> bool:
	if int(d["handle"]) != C.PP_FANG2_CHUNK_7_HANDLE or int(d["vy5"]) <= C.PP_FANG2_CHUNK_SPLIT_VY5:
		return false
	if not BossCombat.in_floor(level, int(d["x"]), int(d["y"]) + C.PP_FANG2_CHUNK_7_BOTTOM_DY):
		return false
	var at := Vector2i(int(d["x"]), int(d["y"]))
	effect_requested.emit("Effects_Explosion01", at)
	shake_ticks = C.PP_FANG2_CHUNK_SPLIT_SHAKE
	sound_requested.emit(C.PP_FANG2_SOUND_BOOM)
	for piece: Array in C.PP_FANG2_CHUNK_7_SPLIT:
		split.append(_make_chunk(level, piece[0], at + Vector2i(piece[1], piece[2])))
	return true


# --- Música y sacudida ----------------------------------------------------------

## #224-#226: funde la música del nivel, pone la del jefe y la devuelve.
func _step_music() -> void:
	if not arena.entry_started:
		return
	if defeat_ticks < C.PP_FANG2_DEFEAT_END and level_volume > 0:
		_set_level_volume(level_volume - 1)
	if level_volume == 0 and not _music_started:
		_music_started = true
		music_requested.emit("play", C.PP_FANG2_MUSIC, C.PP_FANG2_MUSIC_VOLUME)
	if defeat_ticks > C.PP_FANG2_DEFEAT_END and level_volume < entry_volume:
		_set_level_volume(level_volume + 1)


func _set_level_volume(v: int) -> void:
	level_volume = v
	music_requested.emit("channel_volume", _level_track, v)


func _step_shake(level: Level) -> void:
	if shake_ticks == 0:
		shake = Vector2i.ZERO
		return
	shake_ticks -= 1
	shake = Vector2i(level.next_random(C.FANG_SHAKE_RAND) - C.FANG_SHAKE_OFFSET,
		level.next_random(C.FANG_SHAKE_RAND) - C.FANG_SHAKE_OFFSET)


# --- Dibujo ---------------------------------------------------------------------

## #216 / #217.
func _anim() -> int:
	return 1 if invuln > 0 else 0


## Pieza que no está en el layout: la dibuja la vista por handle, en la capa del
## vehículo. 'angle' va en grados de Fusion; 'order', si se da, es su número de
## instancia del .mfa y la coloca entre el decorado de la capa.
func _piece(key: String, handle: int, pos: Vector2i, anim := 0, angle := 0.0,
		order := -1) -> Dictionary:
	var part := {"key": "pp_fang2_" + key, "handle": handle, "layer": C.PP_FANG2_LAYER,
		"x": pos.x, "y": pos.y, "anim": anim, "angle": angle}
	if order >= 0:
		part["draw_order"] = order
	return part


## Hotspot de cada pieza de tenaza, por handle; `rise` las baja solo en el dibujo.
func _claw_spots(rise: Vector2i) -> Dictionary:
	var at_l := Vector2i(claws[0].x, claws[0].y) + rise
	var at_r := Vector2i(claws[1].x, claws[1].y) + rise
	var jaw := C.PP_FANG2_JAW_OFFSET
	return {
		C.PP_FANG2_HANDLE_LCLAW_L: at_l + jaw,
		C.PP_FANG2_HANDLE_LCLAW_R: at_l,
		C.PP_FANG2_HANDLE_RCLAW_L: at_r,
		C.PP_FANG2_HANDLE_RCLAW_R: at_r + jaw * Vector2i(-1, 1),
	}


## #165 / #166: LclawL y RclawR detrás, RclawL y LclawR (las de la bisagra)
## delante.
func _arm_parts(spots: Dictionary) -> Array:
	var left := claws[0]
	var right := claws[1]
	var sway_l := _cos(left.swing) * C.PP_FANG2_SWING_X
	var sway_r := _cos(right.swing) * C.PP_FANG2_SWING_X
	return [
		_piece("lclaw_l", C.PP_FANG2_HANDLE_LCLAW_L, spots[C.PP_FANG2_HANDLE_LCLAW_L], _anim(),
			left.opening - sway_l, C.PP_FANG2_DRAW_LCLAW_L),
		_piece("rclaw_r", C.PP_FANG2_HANDLE_RCLAW_R, spots[C.PP_FANG2_HANDLE_RCLAW_R], _anim(),
			-right.opening + sway_r, C.PP_FANG2_DRAW_RCLAW_R),
		_piece("rclaw_l", C.PP_FANG2_HANDLE_RCLAW_L, spots[C.PP_FANG2_HANDLE_RCLAW_L], _anim(),
			right.opening + sway_r, C.PP_FANG2_DRAW_RCLAW_L),
		_piece("lclaw_r", C.PP_FANG2_HANDLE_LCLAW_R, spots[C.PP_FANG2_HANDLE_LCLAW_R], _anim(),
			-left.opening - sway_l, C.PP_FANG2_DRAW_LCLAW_R),
	]


## #143: las bolas de metal que cuelgan de las tenazas.
func _ball_parts(spots: Dictionary) -> Array:
	var at := C.PP_FANG2_BALL_OFFSET
	return [
		_piece("ball_l", C.PP_FANG2_HANDLE_BALLS[0], spots[C.PP_FANG2_HANDLE_LCLAW_R] + at,
			0, 0.0, C.PP_FANG2_DRAW_BALL),
		_piece("ball_r", C.PP_FANG2_HANDLE_BALLS[1],
			spots[C.PP_FANG2_HANDLE_RCLAW_L] + at * Vector2i(-1, 1), 0, 0.0, C.PP_FANG2_DRAW_BALL),
	]


## De atrás hacia delante: bolas, cuerpo, tenazas, navecilla, chispas y restos.
## Las tres primeras van además detrás del puente (A612).
func visible_parts() -> Array:
	var out: Array = []
	# A610: antes de la entrada no se ve nada.
	var out_yet := arena.entry_started or arena.consumed
	var whole := out_yet and not wrecked
	var spots := _claw_spots(Vector2i(0, _entry_left(_claw_rise) + _rise_left())) if whole else {}
	if whole:
		out.append_array(_ball_parts(spots))
	out.append({"key": "pp_fang2_body", "id": id, "x": x, "y": y, "shown": emerged and whole,
		"anim": _anim(), "draw_order": C.PP_FANG2_DRAW_BODY})
	if whole:
		out.append_array(_arm_parts(spots))
	# A611: lo que la vista sube de más sobre la de Final Fall se le resta a la
	# navecilla, que así se va por arriba como antes.
	var extra_rise := maxi(0, arena.camera_rise - C.FANG_CAMERA_RISE_MAX)
	out.append({"key": "pp_fang2_pilot", "id": _pilot_id, "x": pilot_x,
		"y": pilot_y - _entry_left(_pilot_drop) - extra_rise,
		"shown": out_yet and not pilot_gone, "direction": DIR_LEFT})
	for s: Dictionary in sparks:
		out.append(_piece("s%d" % s["n"], C.PP_FANG2_SPARK_HANDLES[s["kind"]],
			Vector2i(s["x"], s["y"]), C.PP_FANG2_SPARK_ANIM))
	for d: Dictionary in chunks:
		out.append(_piece("c%d" % d["n"], d["handle"], Vector2i(d["x"], d["y"]), 0, d["angle"]))
	return out


static func _cos(deg: float) -> float:
	return cos(deg_to_rad(deg))


static func _sin(deg: float) -> float:
	return sin(deg_to_rad(deg))
