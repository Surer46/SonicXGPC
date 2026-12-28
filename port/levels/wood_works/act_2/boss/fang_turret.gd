extends FangBoss
## Fang del Acto 2 (`Active 98`, solo Knuckles). Guía: wood-works-jefes.md §8.
##
## La entrada, la cámara, el control del jugador, la reaparición, la sacudida y los
## rebotes (#239-#242 repiten #131-#134) son los de FangBoss (Final Fall); aquí van
## la torreta móvil, los satélites, los rayos, la derrota y los restos.
##
## x / y son el hotspot de `Active 98`, que no se mueve. Los disparadores son los de
## FangBoss (TRIGGER_TYPES heredado).

const BODY := "Active 98"
const CORE := "Active 99"
const SPIKE := "Active 61"
const FIXED_RAY := "Active object 30"
const FLOOR_RAY := "Active object 35"
## Piezas del layout que este jefe crea y dibuja él mismo, o que el original destruye
## sin Knuckles (#197). `Active 102` se queda: es el suelo de Eggman (guía §9).
const PIECES: Array[String] = [BODY, CORE, SPIKE, FIXED_RAY, FLOOR_RAY,
	"Active object 32", "Active object 33", "Active object 34",
	"Active 100", "Active 101", "Active 103", "fangescape"]

## object_handle del frame 14.
const HANDLE_BODY := 2028
const HANDLE_CORE := 2098
const HANDLE_SPIKE := 2230
const HANDLE_ESCAPE := 1376
## `Active 100`, `101` y `103`, en el orden de C.FANG_TURRET_ORBIT_PHASES.
const HANDLE_ORBITERS: Array[int] = [2121, 2018, 2064]
## Rayos en el orden de ray_rects(): `Active object 30, 32, 33, 34, 35`.
const HANDLE_RAYS: Array[int] = [2030, 2022, 2013, 2023, 2029]
## `bossmash N` -> object_handle.
const TURRET_DEBRIS_HANDLES := {6: 2033, 7: 2111, 8: 2037, 9: 2045, 10: 2196,
	11: 2216, 12: 2067, 13: 2074}

## `Active 99` X y A (#220, #222).
var core_x := 0
var core_goal := 0
var core_y := 0
## `Active 99` E y D (#220), en medios grados.
var orbit2 := 0
var spin2 := C.FANG_TURRET_SPIN_MIN_2
## `Active 99` B y C (#219-#226).
var phase_ticks := 0
var phase_extra := 0
var rays_on := false

var _core_home := Vector2i.ZERO
var _spike := Vector2i.ZERO
var _fixed_ray := Vector2i.ZERO
var _floor_ray := Vector2i.ZERO
var _level_track := ""
var _booted := false
## false con la arena lejos de la vista: no entrega piezas de dibujo.
var _near_view := false


## Crea el jefe (solo con Knuckles) y quita sus piezas de `inert` siempre.
static func claim(inert: Array, _params: Dictionary, character: int) -> Array:
	var found := {}
	var keep: Array = []
	for e: Dictionary in inert:
		var piece := str(e["object"])
		if piece not in PIECES:
			keep.append(e)
		# `Active 61` tiene otra copia fuera del mapa: vale la de la arena.
		elif int(e["y"]) > 0:
			found[piece] = e
	inert.assign(keep)
	if character != C.CHARACTER_KNUCKLES or not found.has_all([BODY, CORE, SPIKE,
			FIXED_RAY, FLOOR_RAY]):
		return []
	var boss = load("res://levels/wood_works/act_2/boss/fang_turret.gd").new()
	boss._setup(found)
	return [boss]


static func _pos(e: Dictionary) -> Vector2i:
	return Vector2i(int(e["x"]), int(e["y"]))


func _setup(found: Dictionary) -> void:
	id = int(found[BODY]["id"])
	object_name = BODY
	kind = "enemy"
	x = int(found[BODY]["x"])
	y = int(found[BODY]["y"])
	spawn_x = x
	spawn_y = y
	_core_home = _pos(found[CORE])
	_spike = _pos(found[SPIKE])
	_fixed_ray = _pos(found[FIXED_RAY])
	_floor_ray = _pos(found[FLOOR_RAY])
	facing_left = true
	hits_left = C.FANG_TURRET_HITS
	_initial_hits = C.FANG_TURRET_HITS
	_reset_machine()


func _reset_machine() -> void:
	core_x = _core_home.x
	core_goal = _core_home.x
	core_y = _core_home.y
	orbit2 = 0
	spin2 = C.FANG_TURRET_SPIN_MIN_2
	phase_ticks = 0
	phase_extra = 0
	rays_on = false
	facing_left = true
	_booted = false


# --- Interfaz de jefe ----------------------------------------------------------

func is_defeated() -> bool:
	return hits_left <= 0


func layout_ids() -> Array:
	return []


func layout_parts() -> Array:
	return []


# --- Tick y reinicio -------------------------------------------------------------

func step(level: Node) -> void:
	var lv := level as Level
	_boot(lv)
	_pick_lead(lv)
	_step_entry(lv)
	_step_camera(lv)
	_step_music()
	_step_machine(lv)
	_step_contacts(lv)
	_step_hit_timer()
	_step_defeat(lv)
	_step_debris(lv)
	_step_shake(lv)
	_near_view = absi(lv.camera.cam_x + lv.camera.screen_size().x / 2 - x) \
		< lv.camera.screen_size().x / 2 + C.FANG_TURRET_DRAW_MARGIN


func reset_fight(camera: PixelCamera) -> void:
	super.reset_fight(camera)
	_reset_machine()


## Estado de la pelea, para comparar corridas tick a tick.
func snapshot() -> Array:
	return [core_x, core_goal, orbit2, spin2, phase_ticks, phase_extra, rays_on, hits_left,
		invuln, defeat_ticks, level_volume, escape_x, shake,
		debris.map(func(d: Dictionary) -> Array: return [d["object"], d["x"], d["y"]])]


## #219 y el volumen de la música del acto.
func _boot(level: Level) -> void:
	if _booted:
		return
	_booted = true
	phase_extra = level.next_random(C.FANG_TURRET_PHASE_RAND)
	entry_volume = level.zone.music_volume
	level_volume = entry_volume
	_level_track = level.zone.music_track


# --- Entrada y música (#200-#206, #262-#264) ----------------------------------

## La entrada de FangBoss con la aceleración de caminata de este acto (#203).
func _step_intro(level: Node) -> void:
	var known := lead != null
	var before := BossCombat.speed_x(lead) if known else 0
	super._step_intro(level)
	if lead == null or not entry_started or stop_reached or consumed or BossCombat.is_super(lead):
		return
	if not known:
		before = BossCombat.speed_x(lead) - C.FANG_WALK_ACCEL
	if before < C.FANG_WALK_MIN_SPEED:
		BossCombat.set_speed_x(lead, before + C.FANG_TURRET_WALK_ACCEL)


func _step_music() -> void:
	if not entry_started:
		return
	if defeat_ticks < C.FANG_MUSIC_RETURN_E and level_volume > 0:
		_set_level_volume(level_volume - C.FANG_MUSIC_FADE_STEP)
	if not _boss_music_started and level_volume == 0:
		_boss_music_started = true
		music_requested.emit("play", C.FANG_MUSIC_BOSS, C.FANG_TURRET_MUSIC_VOLUME)
	if defeat_ticks > C.FANG_MUSIC_RETURN_E and level_volume < entry_volume:
		_set_level_volume(level_volume + C.FANG_MUSIC_FADE_STEP)


func _set_level_volume(v: int) -> void:
	level_volume = v
	music_requested.emit("channel_volume", _level_track, v)


# --- Torreta y rayos (#220-#229) ----------------------------------------------

func _step_machine(level: Level) -> void:
	core_x = core_goal
	orbit2 = (orbit2 + spin2) % C.FANG_TURRET_TURN_2
	if hits_left <= 0:
		rays_on = false
		return
	if not fight_on:
		return
	phase_ticks += 1
	# #222 / #223.
	if phase_ticks < C.FANG_TURRET_FOLLOW_END + phase_extra and lead != null:
		var dx := lead.pixel_x() - core_goal
		if absi(dx) > C.FANG_TURRET_FOLLOW_DEAD:
			core_goal += signi(dx) * C.FANG_TURRET_FOLLOW_SPEED
	# #224.
	if phase_ticks > C.FANG_TURRET_SPIN_UP_START + phase_extra \
			and phase_ticks < C.FANG_TURRET_SPIN_DOWN_START + phase_extra:
		spin2 = mini(spin2 + C.FANG_TURRET_SPIN_STEP_2, C.FANG_TURRET_SPIN_MAX_2)
	# #225.
	if phase_ticks > C.FANG_TURRET_SPIN_DOWN_START + phase_extra:
		spin2 = maxi(spin2 - C.FANG_TURRET_SPIN_STEP_2, C.FANG_TURRET_SPIN_MIN_2)
	# #226.
	if spin2 == C.FANG_TURRET_SPIN_MIN_2 and phase_ticks > C.FANG_TURRET_CYCLE_END + phase_extra:
		phase_ticks = 0
		phase_extra = level.next_random(C.FANG_TURRET_PHASE_RAND)
	# #227-#229.
	var charged := spin2 == C.FANG_TURRET_SPIN_MAX_2
	if charged and not rays_on:
		sound_requested.emit(C.FANG_TURRET_SOUND_RAY)
	rays_on = charged


## Cajas de los rayos, en el orden de HANDLE_RAYS.
func ray_rects() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var at := _ray_positions()
	for i in at.size():
		var box: Rect2i = C.FANG_TURRET_RAY_BOXES[i]
		out.append(Rect2i(at[i] + box.position, box.size))
	return out


func _ray_positions() -> Array[Vector2i]:
	var core := Vector2i(core_x, core_y)
	return [_fixed_ray, core + C.FANG_TURRET_RAY_MID, core + C.FANG_TURRET_RAY_LEFT,
		core + C.FANG_TURRET_RAY_RIGHT, _floor_ray]


# --- Contactos y parpadeo (#232-#245) -----------------------------------------

func body_rect() -> Rect2i:
	return Rect2i(Vector2i(x, y) + C.FANG_TURRET_BODY_BOX.position, C.FANG_TURRET_BODY_BOX.size)


func spike_rect() -> Rect2i:
	return Rect2i(_spike + C.FANG_TURRET_SPIKE_BOX.position, C.FANG_TURRET_SPIKE_BOX.size)


func _step_contacts(level: Node) -> void:
	if not fight_on or hits_left <= 0:
		return
	var body := body_rect()
	var rays: Array[Rect2i] = []
	if rays_on:
		rays = ray_rects()
	for p: Player in level.players:
		if not _alive(p) or hits_left <= 0:
			continue
		var sensor := LevelTriggers.character_sensor_box(p)
		var touching := sensor.intersects(body)
		# #237 y #238: lo que hiere se decide antes del golpe.
		var hurt_x := body.get_center().x
		var hurt := touching and invuln == 0 and not BossCombat.is_attacking(p)
		if sensor.intersects(spike_rect()):
			hurt = true
		# #232-#236: el escudo eléctrico protege de los rayos.
		if p.shield != PlayerHealth.SHIELD_LIGHTNING:
			for r: Rect2i in rays:
				if sensor.intersects(r):
					hurt = true
					hurt_x = r.get_center().x
		if invuln == 0:
			_check_hit(p, body, touching)
		if hurt:
			PlayerHealth.touch_chk_hurt(p, hurt_x, level as Level)


## #244 / #245.
func _step_hit_timer() -> void:
	if invuln > 0:
		invuln -= 1
		anim = C.FANG_TURRET_ANIM_HURT
	else:
		anim = C.FANG_ANIM_NORMAL


# --- Derrota (#243, #252-#261) ------------------------------------------------

func _step_defeat(level: Node) -> void:
	_timer_short += C.FANG_TIMER_PER_TICK
	_timer_long += C.FANG_TIMER_PER_TICK
	var short_limit := C.FANG_TIMER_SHORT_MS * C.FANG_TICKS_PER_SECOND
	var long_limit := C.FANG_TIMER_LONG_MS * C.FANG_TICKS_PER_SECOND
	var short_fired := _timer_short >= short_limit
	var long_fired := _timer_long >= long_limit
	if short_fired:
		_timer_short -= short_limit
	if long_fired:
		_timer_long -= long_limit
	if hits_left > 0:
		return
	defeat_ticks += 1
	var exploding := defeat_ticks < C.FANG_DEFEAT_EXPLOSIONS_END
	var center := Vector2i(x, y + C.FANG_TURRET_EXPLOSION_DY)
	if exploding and short_fired:
		sound_requested.emit(C.FANG_SOUND_HIT)
		_lock(lead)
		var rand: int = C.FANG_TURRET_EXPLOSION_RAND
		var dx: int = level.next_random(rand) - rand / 2
		var dy: int = level.next_random(rand) - rand / 2
		effect_requested.emit("crabexplode1", center + Vector2i(dx, dy))
	if exploding and long_fired:
		effect_requested.emit("Effects_Explosion01", center)
	if defeat_ticks == C.FANG_DEFEAT_FLASH_E:
		sound_requested.emit(C.FANG_SOUND_BOOM)
		flash_on = true
		music_requested.emit("stop", C.FANG_MUSIC_BOSS, 0)
	if defeat_ticks == C.FANG_DEFEAT_ESCAPE_E:
		_wreck(level)
	_step_turret_escape(level)


## #258: la máquina se rompe en restos y sale `fangescape`.
func _wreck(level: Node) -> void:
	flash_on = false
	visible = false
	escape_active = true
	escape_x = x
	escape_y = y + C.FANG_TURRET_ESCAPE_DY
	_escape_x_5 = escape_x * C.FANG_FIFTHS
	_escape_speed_5 = 0
	for d: Array in C.FANG_TURRET_DEBRIS:
		debris.append(_make_debris(d[0], x + int(d[1]), y + int(d[2])))
	_init_debris(level, debris)


## #259-#261: la huida y, fuera de la vista, el regreso de la cámara.
func _step_turret_escape(level: Node) -> void:
	if defeat_ticks <= C.FANG_DEFEAT_ESCAPE_E or not escape_active:
		return
	escape_x = _escape_x_5 / C.FANG_FIFTHS
	_escape_x_5 += _escape_speed_5
	if _escape_speed_5 < C.FANG_ESCAPE_MAX_SPEED_5:
		_escape_speed_5 += C.FANG_ESCAPE_ACCEL_5
	if escape_x > _view_right(level) + C.FANG_OFFSCREEN_MARGIN:
		escape_active = false
		if fight_on and not returning and not consumed:
			fight_on = false
			returning = true
			consumed = true


## #338-#355.
func _step_debris(level: Node) -> void:
	if debris.is_empty():
		return
	var cam: PixelCamera = level.camera
	var bottom := cam.view_y() + cam.screen_size().y + C.FANG_DEBRIS_BOTTOM_MARGIN
	var floor_rect: Rect2i = level.triggers.rect_of(C.FANG_TRIGGER_FLOOR)
	var keep: Array = []
	var split: Array = []
	for d: Dictionary in debris:
		d["x_sub"] += d["vx"]
		d["x"] = d["x_sub"] >> C.SUBPIXEL_SHIFT
		d["vy_5"] += C.FANG_DEBRIS_GRAVITY_5
		if d["object"] == C.FANG_TURRET_HEAVY_DEBRIS:
			d["vy_5"] = maxi(d["vy_5"], C.FANG_TURRET_HEAVY_MIN_VY_5)
		d["y"] = floori(float(d["y_5"]) / C.FANG_FIFTHS)
		d["y_5"] += d["vy_5"]
		if d["y"] > bottom:
			continue
		d["angle"] = (d["angle"] + C.FANG_DEBRIS_SPIN) % C.FANG_DEBRIS_ANGLE_MOD
		if _try_split(d, floor_rect, split):
			continue
		keep.append(d)
	_init_debris(level, split)
	debris = keep + split


## #352 / #353.
func _try_split(d: Dictionary, floor_rect: Rect2i, split: Array) -> bool:
	if not C.FANG_TURRET_SPLITS.has(d["object"]) or d["vy_5"] <= C.FANG_DEBRIS_IMPACT_VY_5:
		return false
	var rule: Array = C.FANG_TURRET_SPLITS[d["object"]]
	var box: Rect2i = rule[0]
	var at := Vector2i(d["x"], d["y"])
	if not floor_rect.intersects(Rect2i(at + box.position, box.size)):
		return false
	effect_requested.emit("Effects_Explosion01", at)
	sound_requested.emit(C.FANG_SOUND_BOOM)
	shake_ticks = C.FANG_SHAKE_TICKS
	for object: int in rule[1]:
		split.append(_make_debris(object, at.x, at.y))
	return true


# --- Dibujo ---------------------------------------------------------------------

func _piece(key: String, handle: int, pos: Vector2i, shown: bool, p_anim := 0,
		direction := DIR_RIGHT) -> Dictionary:
	return {"key": "fang_turret_" + key, "handle": handle, "layer": C.FANG_TURRET_LAYER,
		"x": pos.x, "y": pos.y, "shown": shown, "anim": p_anim, "direction": direction}


## Satélites de un lado del cuerpo (#230, #231, #246-#251).
func _orbiter_parts(behind: bool) -> Array:
	var out: Array = []
	var degrees := orbit2 / 2.0
	for i in HANDLE_ORBITERS.size():
		var arc: Vector2i = C.FANG_TURRET_ORBIT_BEHIND[i]
		var is_behind := degrees >= arc.x and degrees <= arc.y \
			if arc.x < arc.y else degrees >= arc.x or degrees <= arc.y
		out.append(_piece("orb%d%s" % [i, "b" if behind else "f"], HANDLE_ORBITERS[i],
			orbiter_position(i), visible and is_behind == behind))
	return out


func orbiter_position(i: int) -> Vector2i:
	var angle: float = orbit2 / 2.0 - C.FANG_TURRET_ORBIT_PHASES[i]
	return Vector2i(x + C.FANG_TURRET_ORBIT_DX
		+ floori(cos(deg_to_rad(angle)) * C.FANG_TURRET_ORBIT_RADIUS), y + C.FANG_TURRET_ORBIT_DY)


## De atrás hacia delante. Cada satélite tiene una copia detrás del cuerpo y otra
## delante, porque la vista fija el orden al crear cada pieza.
func visible_parts() -> Array:
	if not _near_view:
		return []
	var out := _orbiter_parts(true)
	out.append(_piece("body", HANDLE_BODY, Vector2i(x, y), visible, anim, DIR_LEFT))
	out.append(_piece("core", HANDLE_CORE, Vector2i(core_x, core_y), visible, anim))
	out.append(_piece("spike", HANDLE_SPIKE, _spike, visible))
	out.append_array(_orbiter_parts(false))
	var rays := _ray_positions()
	for i in rays.size():
		out.append(_piece("ray%d" % i, HANDLE_RAYS[i], rays[i], rays_on))
	out.append(_piece("escape", HANDLE_ESCAPE, Vector2i(escape_x, escape_y), escape_active))
	return out


func effect_mirrors() -> Array:
	var out: Array = []
	for d: Dictionary in debris:
		out.append({"item": d, "handle": TURRET_DEBRIS_HANDLES[d["object"]],
			"direction": DIR_LEFT if int(d["vx"]) < 0 else DIR_RIGHT,
			"x": int(d["x"]), "y": int(d["y"]), "angle": int(d["angle"])})
	return out
