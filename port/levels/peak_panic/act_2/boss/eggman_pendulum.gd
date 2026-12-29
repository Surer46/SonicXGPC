extends BossActor
## Eggman del final del Acto 2 de Peak Panic: nave con una roca de péndulo
## (bloque A398). Eventos: G232 (#2343-#2394), G231 (#2346-#2349, la roca) y G8
## (#269-#274, los restos que derrumban los puentes).
##
## x / y son el HOTSPOT de `Active 64`. La cámara de la arena y el letrero son de
## ActEnd (level.act_end).
##
## Defecto del original corregido: #2360 (golpe con la cabeza) exige Q > 120 y
## ningún evento cambia Q; aquí el golpe cuenta como en los demás jefes.

const BRIDGE := preload("res://levels/peak_panic/common/objects/collapsing_bridge.gd")

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []

const ENEMY_TYPE := "eggman_pendulum"
const ESCAPE_TYPE := "eggman_body"
const ROCK_OBJECT := "PP Boss Boulder Mask"
const CHAIN_OBJECTS: Array[String] = ["bosschain1", "bosschain 2"]
## #2344 destruye todas las 'Fire Ball' y nada vuelve a crearlas.
const DEAD_OBJECT := "Fire Ball"

## Restos: handle del objeto de Fusion que se dibuja.
const PLATE := 1690  # 'bossmash 2'
const HULL := 1608  # 'bossmash1'
const PLATE_PART_A := 1650  # 'bossmash3'
const PLATE_PART_B := 1728  # 'bossmash4'
const HULL_PART_A := 1719  # 'bossmash 4'
const HULL_PART_B := 1726  # 'bossmash 5'

var started := false
var visible := false
## Active 64 A, B y D: altura base, X central y píxeles bajados.
var base_y := 0
var base_x := 0
var descent := 0
## Active 64 C (balanceo vertical) e I (horizontal, en medios grados).
var bob := 0
var sway := 0
## Active 64 S, en décimas.
var sway_radius := C.PP_PEND_SWAY_TENTHS
## Active 64 O, N y T.
var hits_left := C.PP_PEND_HITS
var invuln := 0
var phase := 0
var anim := 0
var facing_left := false
## Active 64 P: cuenta de la derrota.
var defeat_ticks := 0
## Banderas 21, 22 y 23.
var floors_broken: Array[bool] = [false, false, false]
## A de 'PP Boss Boulder Mask' y posiciones de la roca y las cadenas.
var swing := 0
var rock := Vector2i.ZERO
var chains: Array[Vector2i] = [Vector2i.ZERO, Vector2i.ZERO]
var rock_shown := false
## Restos: {handle, x8, x, y, a10, vy10, step, angle, spin}.
var debris: Array[Dictionary] = []
var shake_ticks := 0
var shake := Vector2i.ZERO
## Lo que ha subido la vista para que la nave se vea entera.
var view_rise := 0
## Cuánto ha bajado la música del nivel (#2342: 1 por tick).
var music_fade := 0
var rock_id := -1
var chain_ids: Array[int] = []
var escape_id := -1
## Umbrales de golpes ya celebrados con restos (#2369 / #2370, una vez).
var _plates_thrown := 0


## Crea el jefe con sus piezas de `inert` y las quita de la lista; [] si no sale.
static func claim(inert: Array, params: Dictionary, _character: int) -> Array:
	var boss: BossActor = null
	for e: Dictionary in inert:
		if str(params.get(int(e["id"]), {}).get("enemy_type", "")) == ENEMY_TYPE:
			boss = new()
			boss.id = int(e["id"])
			boss.object_name = str(e["object"])
			boss.kind = "enemy"
			boss.x = int(e["x"])
			boss.y = int(e["y"])
			boss.spawn_x = boss.x
			boss.spawn_y = boss.y
	if boss == null:
		return []
	var keep: Array = []
	for e: Dictionary in inert:
		if not boss._take_piece(e, params.get(int(e["id"]), {})):
			keep.append(e)
	inert.assign(keep)
	return [boss]


func _take_piece(e: Dictionary, p: Dictionary) -> bool:
	var piece := int(e["id"])
	var object := str(e["object"])
	if object == ROCK_OBJECT:
		rock_id = piece
	elif object in CHAIN_OBJECTS:
		chain_ids.append(piece)
	elif str(p.get("enemy_type", "")) == ESCAPE_TYPE and bool(p.get("boss", false)):
		escape_id = piece
	elif piece != id and object != DEAD_OBJECT:
		return false
	return true


# --- Interfaz de jefe ---------------------------------------------------------

func is_defeated() -> bool:
	return started and hits_left <= 0


## Los puentes se derrumban y la pelea baja tres pisos.
func camera_follows_player() -> bool:
	return true


func restores_level_music_on_stop() -> bool:
	return true


func preload_track() -> String:
	return C.PP_PEND_MUSIC_BOSS


func shake_offset() -> Vector2i:
	return shake


func layout_ids() -> Array:
	return [id, rock_id, escape_id] + chain_ids


func extra_handles() -> Array[int]:
	return [PLATE, HULL, PLATE_PART_A, PLATE_PART_B, HULL_PART_A, HULL_PART_B]


func visible_parts() -> Array:
	if not started:
		return []
	var out: Array = []
	for i in chain_ids.size():
		out.append({"key": "pp_pend_chain%d" % i, "id": chain_ids[i], "x": chains[i].x,
			"y": chains[i].y, "shown": rock_shown, "front": rock_shown})
	out.append({"key": "pp_pend_rock", "id": rock_id, "x": rock.x, "y": rock.y,
		"shown": rock_shown, "front": rock_shown})
	out.append({"key": get_instance_id(), "id": id, "x": x, "y": y, "shown": visible, "anim": anim,
		"direction": DIR_LEFT if facing_left else DIR_RIGHT, "front": visible})
	out.append({"key": "pp_pend_escape", "id": escape_id, "x": escape_x, "y": escape_y,
		"shown": escape_active})
	return out


func effect_mirrors() -> Array:
	var out: Array = []
	for d: Dictionary in debris:
		out.append({"item": d, "handle": d["handle"], "direction": DIR_RIGHT, "x": d["x"],
			"y": d["y"], "angle": d["angle"]})
	return out


# --- Tick ---------------------------------------------------------------------

func step(level: Node) -> void:
	_step_view(level)
	if not started:
		_step_arrival(level)
		if not started:
			return
	var lead := _lead(level)
	_step_debris(level)
	_step_rock()
	_step_escape(level)
	_step_flight(lead)
	_step_hits(level)
	_step_rock_damage(level)
	_step_phase_debris(level)
	_step_anim()
	_step_defeat(level)
	_step_phase()
	_step_shake(level)


## Con el encuadre de la arena la nave queda cortada por arriba: la vista sube
## 1 px por tick mientras dura la pelea y baja igual al vencerlo.
func _step_view(level: Level) -> void:
	var goal := C.PP_PEND_VIEW_RISE if started and hits_left > 0 else 0
	if view_rise == goal:
		return
	view_rise += signi(goal - view_rise)
	if level.camera != null:
		level.camera.arena_offset_y = view_rise


func reset_fight() -> void:
	reset_spawn()
	started = false
	visible = false
	base_y = 0
	base_x = 0
	descent = 0
	bob = 0
	sway = 0
	sway_radius = C.PP_PEND_SWAY_TENTHS
	hits_left = C.PP_PEND_HITS
	invuln = 0
	phase = 0
	anim = 0
	facing_left = false
	defeat_ticks = 0
	floors_broken.assign([false, false, false])
	swing = 0
	rock = Vector2i.ZERO
	chains.assign([Vector2i.ZERO, Vector2i.ZERO])
	rock_shown = false
	debris.clear()
	shake_ticks = 0
	shake = Vector2i.ZERO
	music_fade = 0
	_plates_thrown = 0
	flash_on = false
	escape_active = false
	escape_x = 0
	escape_y = 0
	_escape_units = 0
	_escape_speed = 0


func on_player_respawn(p: Player, level: Level) -> void:
	if not respawn_starts(p, level, started):
		return
	if started and defeat_ticks < C.PP_PEND_DEFEAT_FLASH:
		music_requested.emit("stop", C.PP_PEND_MUSIC_BOSS, 0)
	if hits_left > 0:
		reset_fight()


func _lead(level: Level) -> Player:
	for p: Player in level.players:
		if _alive(p):
			return p
	return null


# --- Llegada (#2342, #2343, #2352) --------------------------------------------

## Como en los demás jefes (A270), no espera a que el jugador pise el suelo.
func _step_arrival(level: Level) -> void:
	var end := level.act_end
	if end == null or not end.boss_min_active or end.signpost != null or _lead(level) == null:
		return
	var track := level.zone.music_track
	var full := level.zone.music_volume
	if music_fade < full and end.boss_b > 0:
		music_fade += 1
		music_requested.emit("channel_volume", track, full - music_fade)
	if music_fade < full:
		return
	started = true
	visible = true
	rock_shown = true
	base_y = y
	base_x = x
	y += C.PP_PEND_BASE_DY
	rock = Vector2i(x, y)
	chains.assign([rock, rock])
	music_requested.emit("stop", track, 0)
	music_requested.emit("play", C.PP_PEND_MUSIC_BOSS, C.PP_PEND_MUSIC_BOSS_VOLUME)


# --- Roca (#2347-#2349) y vuelo (#2353-#2357, #2367, #2391-#2393) -------------

## Usa la posición de la nave del tick anterior: G231 va antes que G232.
func _step_rock() -> void:
	if not rock_shown:
		return
	swing = (swing + 1) % 360
	var angle := deg_to_rad(cos(deg_to_rad(swing)) * C.PP_PEND_SWING_DEGREES)
	var pivot_y := y + (C.PP_PEND_PIVOT_DY_PHASE_2 if phase >= 2 else C.PP_PEND_PIVOT_DY)
	# En doble precisión: Vector2 es de 32 bits y redondea a esta altura del mapa.
	rock = _hang(pivot_y, angle, C.PP_PEND_ROCK_RADIUS)
	for i in chains.size():
		chains[i] = _hang(pivot_y, angle, C.PP_PEND_CHAIN_RADII[i])


func _hang(pivot_y: int, angle: float, radius: int) -> Vector2i:
	return Vector2i(floori(x + sin(angle) * radius), floori(pivot_y + cos(angle) * radius))


func _step_flight(lead: Player) -> void:
	sway = (sway + 1) % C.PP_PEND_SWAY_HALF_DEGREES
	if descent < C.PP_PEND_DESCENT:
		base_y += 1
		descent += 1
	if hits_left > 0:
		y = floori(base_y + sin(deg_to_rad(bob)) * C.PP_PEND_BOB + C.PP_PEND_BASE_DY)
		var radius := sway_radius / 10.0
		x = floori(base_x + sin(deg_to_rad(sway / 2.0)) * radius)
	bob = (bob + C.PP_PEND_BOB_STEP) % 360
	if lead != null:
		facing_left = lead.pixel_x() < x


## #2389-#2393: fase, recorte del balanceo y bajada a la fase siguiente.
func _step_phase() -> void:
	if phase == 1 and hits_left < C.PP_PEND_PHASE_2_HITS:
		phase = 2
	if phase == 0 and hits_left >= C.PP_PEND_PHASE_2_HITS and hits_left < C.PP_PEND_PHASE_1_HITS:
		phase = 1
	if sway_radius > C.PP_PEND_SWAY_MIN_TENTHS and hits_left < C.PP_PEND_PHASE_1_HITS:
		sway_radius -= C.PP_PEND_SWAY_SHRINK_TENTHS
	# En el original #2392 y #2393 se suman en la fase 2 (2 px por tick); la
	# bajada es de 1 px por tick.
	var floor_y := 0
	if phase > 0:
		floor_y = C.PP_PEND_PHASE_2_Y if phase > 1 else C.PP_PEND_PHASE_1_Y
	if base_y < floor_y:
		base_y += 1


# --- Golpes y daño (#2360-#2365, #2371-#2376) ---------------------------------

func body_rect() -> Rect2i:
	var hot := C.PP_PEND_BODY_HOT_LEFT if facing_left else C.PP_PEND_BODY_HOT_RIGHT
	return Rect2i(Vector2i(x, y) - hot, C.PP_PEND_BODY_SIZE)


func rock_rect() -> Rect2i:
	return Rect2i(rock - C.PP_PEND_ROCK_HOT, C.PP_PEND_ROCK_SIZE)


func _step_hits(level: Level) -> void:
	for p: Player in level.players:
		if hits_left <= 0 or invuln != 0:
			return
		if _alive(p) and _hit_by(p):
			invuln = C.PP_PEND_HIT_INVULN
			hits_left -= 1
			sound_requested.emit(C.PP_PEND_SOUND_HIT)


## Aplica el rebote y devuelve true si p golpea la nave.
func _hit_by(p: Player) -> bool:
	var body := body_rect()
	if BossCombat.is_super(p):
		if not LevelTriggers.character_sensor_box(p).intersects(body):
			return false
		p.ysp = C.PP_PEND_BOUNCE_UP_Y
		return true
	if BossCombat.strike_from_below(p, body):
		return true
	if not BossCombat.is_attacking(p):
		return false
	if EggmanBoss.top_sensor(p).intersects(body):
		p.ysp = C.PP_PEND_BOUNCE_HEAD_Y
	elif BossCombat.side_sensor(p, 1).intersects(body):
		BossCombat.set_speed_x(p, -C.PP_PEND_BOUNCE_SIDE_X)
		p.ysp = C.PP_PEND_BOUNCE_SIDE_Y
	elif BossCombat.side_sensor(p, -1).intersects(body):
		BossCombat.set_speed_x(p, C.PP_PEND_BOUNCE_SIDE_X)
		p.ysp = C.PP_PEND_BOUNCE_SIDE_Y
	elif p.ysp > 0 and BossCombat.bottom_sensor(p).intersects(body):
		p.ysp = C.PP_PEND_BOUNCE_UP_Y
	else:
		return false
	return true


## La roca daña aunque el jugador ataque.
func _step_rock_damage(level: Level) -> void:
	if hits_left <= 0:
		return
	for p: Player in level.players:
		if _alive(p) and LevelTriggers.character_sensor_box(p).intersects(rock_rect()):
			PlayerHealth.touch_chk_hurt(p, rock.x, level)


func _step_anim() -> void:
	anim = phase * 2
	if invuln > 0:
		invuln -= 1
		anim += 1


# --- Restos y puentes (#253-#255, #266, #269-#274, #2369, #2370, #2377-#2379) -

## #2369 / #2370: una chapa al bajar de 6 golpes y otra al bajar de 3.
func _step_phase_debris(level: Level) -> void:
	var due := 0
	if hits_left < C.PP_PEND_PHASE_1_HITS:
		due = 1
	if hits_left < C.PP_PEND_PHASE_2_HITS:
		due = 2
	while _plates_thrown < due:
		_plates_thrown += 1
		_throw(level, PLATE, Vector2i(x, y))
		effect_requested.emit("Effects_Explosion01", Vector2i(x, y))


func _throw(level: Level, handle: int, at: Vector2i) -> void:
	var up := C.PP_PEND_DEBRIS_VY_BASE + level.next_random(C.PP_PEND_DEBRIS_VY_RAND) * 10
	var speed := C.PP_PEND_DEBRIS_SPEED_BASE + level.next_random(C.PP_PEND_DEBRIS_SPEED_RAND)
	var side := 1 if level.next_random(2) == 0 else -1
	var angle := level.next_random(360)
	if handle == PLATE:
		speed = C.PP_PEND_DEBRIS_PLATE_SPEED
		side = -1
	debris.append({"handle": handle, "x": at.x, "x8": at.x * C.PP_PEND_DEBRIS_SPEED_DIV,
		"y": at.y, "a10": at.y * 10, "vy10": -up, "step": side * speed, "angle": angle})


func _step_debris(level: Level) -> void:
	var falling: Array[Dictionary] = debris
	debris = []
	var limit := _view(level).end.y + C.PP_PEND_DEBRIS_GONE_MARGIN
	for d: Dictionary in falling:
		d["vy10"] += C.PP_PEND_DEBRIS_GRAVITY
		d["y"] = floori(d["a10"] / 10.0)
		d["a10"] += d["vy10"]
		d["x8"] += d["step"]
		d["x"] = floori(d["x8"] / float(C.PP_PEND_DEBRIS_SPEED_DIV))
		d["angle"] = (d["angle"] + C.PP_PEND_DEBRIS_SPIN) % 360
		if d["vy10"] > C.PP_PEND_DEBRIS_BREAK_VY and _breaks(level, d):
			continue
		if d["y"] <= limit:
			debris.append(d)


## true si d se rompe en este tick (y derrumba el piso de puentes que toque).
func _breaks(level: Level, d: Dictionary) -> bool:
	var at := Vector2i(d["x"], d["y"])
	var dead := hits_left <= 0
	if d["handle"] == PLATE:
		for i in floors_broken.size():
			var last := i == floors_broken.size() - 1
			if not floors_broken[i] and at.y > C.PP_PEND_DEBRIS_FLAG_Y[i] and (dead or not last):
				_shatter(level, at, [PLATE_PART_A, PLATE_PART_B])
				_break_floor(level, i)
				return true
		if dead and BossCombat.in_floor(level, at.x, at.y):
			_shatter(level, at, [PLATE_PART_A, PLATE_PART_B])
			return true
	elif d["handle"] == HULL and dead and _touches_bridge(level, at):
		_shatter(level, at, [HULL_PART_A, HULL_PART_B])
		_break_floor(level, floors_broken.size() - 1)
		return true
	return false


func _shatter(level: Level, at: Vector2i, parts: Array) -> void:
	effect_requested.emit("Effects_Explosion01", at)
	sound_requested.emit(C.PP_PEND_SOUND_BOOM)
	shake_ticks = C.PP_PEND_SHAKE_TICKS
	for handle: int in parts:
		_throw(level, handle, at)


## #2377-#2379: cada bandera derrumba una vez.
func _break_floor(level: Level, index: int) -> void:
	if floors_broken[index]:
		return
	floors_broken[index] = true
	match index:
		0:
			BRIDGE.collapse_above(level, C.PP_BRIDGE_BOSS_FLAG21_Y)
		1:
			BRIDGE.collapse_above(level, C.PP_BRIDGE_BOSS_FLAG22_Y)
		_:
			BRIDGE.collapse_all(level)


func _touches_bridge(level: Level, at: Vector2i) -> bool:
	var box := Rect2i(at - C.PP_PEND_DEBRIS_HULL_HOT, C.PP_PEND_DEBRIS_HULL_SIZE)
	return level.zone_objects.any(func(o: ZoneObject) -> bool:
		return o.get_script() == BRIDGE and o.active and box.intersects(o.call("rect")))


func _step_shake(level: Level) -> void:
	shake = Vector2i.ZERO
	if shake_ticks == 0:
		return
	shake_ticks -= 1
	shake.x = level.next_random(C.PP_PEND_SHAKE_RAND) - C.PP_PEND_SHAKE_OFFSET
	shake.y = level.next_random(C.PP_PEND_SHAKE_RAND) - C.PP_PEND_SHAKE_OFFSET


# --- Derrota (#241, #2380-#2387, #2394) ---------------------------------------

## true en el tick en que vence un reloj de `ms` contado desde la derrota.
func _every(ms: int) -> bool:
	var period := ms * 60
	return defeat_ticks * 1000 / period != (defeat_ticks - 1) * 1000 / period


func _step_defeat(level: Level) -> void:
	if hits_left > 0:
		return
	defeat_ticks += 1
	if defeat_ticks < C.PP_PEND_DEFEAT_FLASH:
		_step_explosions(level)
	if defeat_ticks == C.PP_PEND_DEFEAT_FLASH:
		sound_requested.emit(C.PP_PEND_SOUND_BOOM)
		music_requested.emit("stop", C.PP_PEND_MUSIC_BOSS, 0)
		flash_on = true
	if defeat_ticks == C.PP_PEND_DEFEAT_ESCAPE:
		_leave(level)


func _step_explosions(level: Level) -> void:
	if _every(C.PP_PEND_TIMER_LONG_MS):
		effect_requested.emit("Effects_Explosion01", Vector2i(x, y))
	if not _every(C.PP_PEND_TIMER_SHORT_MS):
		return
	sound_requested.emit(C.PP_PEND_SOUND_HIT)
	var spread := C.PP_PEND_EXPLOSION_RAND
	var ex: int = x + level.next_random(spread.x) - spread.x / 2
	var ey: int = y + C.PP_PEND_EXPLOSION_DY + level.next_random(spread.y) - spread.y / 2
	effect_requested.emit("Boss Explosion", Vector2i(ex, ey))


## #2386 y #241: la nave se rompe, Eggman huye y ActEnd suelta el letrero.
func _leave(level: Level) -> void:
	flash_on = false
	visible = false
	rock_shown = false
	escape_active = true
	escape_x = x
	escape_y = y
	_escape_units = x * C.EGGMAN_X_UNIT
	_escape_speed = 0
	_throw(level, PLATE, Vector2i(x, y) + C.PP_PEND_DEBRIS_CORE_OFFSET)
	_throw(level, HULL, Vector2i(x, y) + C.PP_PEND_DEBRIS_HULL_OFFSET)
	if level.act_end != null:
		level.act_end.boss_defeated()
