class_name ActEnd
extends RefCounted
## Fin de acto de Final Fall (bloque A14): variables EvenMoreValues del fin de acto, cámara de
## jefe (G213 sin el jefe G214), letrero (G215), cápsula (G216) y cuenta de bonos (G217).
## Eventos: docs/eventos/final-fall-fin-de-acto.txt. Cada método cita su evento.
##
## Variables de EvenMoreValues que usan estos grupos:
##   D = finished        fin de acto (#2048 letrero, #2064 cápsula)
##   F = tally_frames    contador de la cuenta de bonos (#2088)
##   G = final_frames    contador final (#2109 / #2110)
##   H = end_kind        1 = letrero, 2 = cápsula (inicial por frame, ver ACT_END_KIND_BY_FRAME)
##   I = boss_is_defeated  jefe derrotado (#2026, lo pone boss_defeated())
##   J = capsule_ready   cápsula lista (#2061: I == 1 y H == 2)
##
## Sin autoload ni singleton (regla 6c): lo crea y lo avanza un Level. No reproduce audio: pide
## los samples por sound_requested(name) con el nombre del sample de Fusion. El letrero y la
## cápsula emiten esta misma señal a través de level.act_end: conectar lambdas de ActEnd a señales
## de sus hijos creaba un ciclo de RefCounted que no se liberaba.

const C = preload("res://engine/physics_constants.gd")

## Sample de Fusion que hay que reproducir ('boss', 'zoneend', 'Blip', 'Jingle', ...).
signal sound_requested(sample_name: String)

## G217 #2112: terminó la cuenta; el que lleva el juego carga el frame next_frame (6 desde el
## frame 9; 51 desde el 10). El port no cambia de escena.
signal act_finished(next_frame: int)
## G217 #2111: Ring Flash 2 en la esquina superior izquierda de la vista.
signal ring_flash_requested(position: Vector2i)
## Gancho del jefe (#1961 / #1962 activan el grupo 214): el jugador está en la arena y no hay
## letrero. El bloque del jefe se conecta aquí.
signal boss_fight_requested

var finished := 0
var tally_frames := 0
var final_frames := 0
var end_kind := C.ACT_END_KIND_DEFAULT
var boss_is_defeated := 0
var capsule_ready := 0
## Frame al que se pasa al terminar la cuenta.
var next_frame := C.BONUS_NEXT_FRAME

## --- Cámara de jefe (G213 / G189) ---
## X de los disparadores "Activate boss camera" y "Activate boss camera min" (-1 = no hay).
var boss_lock_x := -1
var boss_min_x := -1
## Activate boss camera A (entre los dos disparadores) y Activate boss camera min A (cruzó el 2º).
var boss_lock_active := false
var boss_min_active := false
## Activate boss camera B (0..100): la vista sube B / 2 px (#1769).
var boss_b := 0
## Activate boss camera min Z: la vista ya llegó a la Y fija de la arena.
var boss_z := false
## Master_Camera M (#1743): X del centro de la vista con J == 1 (#1771, como Master_Camera A en #1768).
var camera_m := 0
## X de la cápsula (Active object 18); -1 = no hay.
var capsule_x := -1
var _boss_requested := false
## arena_stand_y() ya calculada (-1 = todavía no).
var _arena_stand_y := -1

## --- Letrero (G215) ---
## Letrero creado por #2030 (null hasta que I == 1 y H == 1).
var signpost: Signpost = null
## GlobalVal B: personaje del jugador (0 = Sonic). El port solo tiene a Sonic.
var character := 0
var _signpost_made := false

## --- Cuenta de bonos (G217) ---
## TimeBonus, RingBonus y TotalBonus (contadores de Fusion).
var time_bonus := 0
var ring_bonus := 0
var total_bonus := 0
## Desplazamiento x de los paneles Active 36..40 respecto a su sitio (#2087: -300 y +300).
var panel_offsets := [-C.BONUS_PANEL_SLIDE, C.BONUS_PANEL_SLIDE, C.BONUS_PANEL_SLIDE,
	C.BONUS_PANEL_SLIDE, C.BONUS_PANEL_SLIDE]
## Los contadores visibles (#2102 - #2104).
var time_bonus_shown := false
var ring_bonus_shown := false
var total_bonus_shown := false
## Animación de "Act N" (Active 37 y Act): H - 1 (#2113 / #2114), o
## act_number - 1 si la zona pone el número.
var act_text_anim := 0
## Número de acto del panel cuando no coincide con H (0 = el de H).
var act_number := 0
## Piezas de fin de acto del layout, por si la zona cambia el tipo de fin.
var _goal_parts: Array = []
## GlobalVal I = 1 al terminar (#2112): vuelta de la etapa especial; borra el checkpoint.
var global_i := 0
var _tally_started := false
var _jingle_done := false

## --- Cápsula (G216) ---
## null si H == 1 (acto 1: contenido muerto, ver DECISIONES.md) o si el layout no la trae.
var capsule: Capsule = null
## Piezas de cápsula del layout que el port no carga por ser H == 1.
var unused_capsule_parts := 0
## El acto tiene jefe (lo pone Level): el botón de la cápsula no funciona hasta
## derrotarlo. En el original #2062 no miraba J (DECISIONES.md).
var boss_required := false


## H inicial del frame (9 -> 1, 10 -> 2; otro -> letrero).
static func end_kind_for_frame(frame_index: int) -> int:
	return int(C.ACT_END_KIND_BY_FRAME.get(frame_index, C.ACT_END_KIND_DEFAULT))


static func create(frame_index: int) -> ActEnd:
	var a := ActEnd.new()
	a.end_kind = end_kind_for_frame(frame_index)
	a.next_frame = int(C.BONUS_NEXT_FRAME_BY_FRAME.get(frame_index, C.BONUS_NEXT_FRAME))
	return a


## Coloca los disparadores de la cámara de jefe (#1743: M = X del disparador min).
func set_boss_camera(lock_x: int, min_x: int) -> void:
	boss_lock_x = lock_x
	boss_min_x = min_x
	camera_m = min_x
	_arena_stand_y = -1


## Y en píxeles del personaje del nivel de pie en el suelo de la arena, en la X del
## disparador min; -1 si no hay. El suelo es la superficie más baja de la columna (encima puede haber techo).
func arena_stand_y(level: Level) -> int:
	if _arena_stand_y < 0 and boss_min_x >= 0:
		var map := level.collision_map
		var y := map.height_px - 1
		while y >= 0 and not _solid(map, boss_min_x, y):
			y -= 1
		while y >= 0 and _solid(map, boss_min_x, y):
			y -= 1
		if y >= 0:
			_arena_stand_y = y - CharacterFactory.create(level.character_id).height_radius
	return _arena_stand_y


static func _solid(map: LevelCollisionMap, x: int, y: int) -> bool:
	return TileSensor.object_floor_dist(map, LevelCollisionMap.Layer.A, x, y, 0) < 0


## Un tick, antes de la cámara del nivel (Level.tick).
## Piezas del fin de acto del layout (ObjectLoader.Result.goal_parts). Con H == 1 la cápsula no se
## carga: en el acto 1 es contenido muerto (en el original el botón no depende de J ni de H, pero el
## acto termina por el letrero; ver DECISIONES.md).
func set_goal_parts(parts: Array) -> void:
	_goal_parts = parts
	capsule = null
	unused_capsule_parts = 0
	var caps: Array = []
	for e: Dictionary in parts:
		if str(e["part"]) != "signpost":
			caps.append(e)
	if end_kind != C.ACT_END_KIND_CAPSULE:
		unused_capsule_parts = caps.size()
		return
	capsule = Capsule.create(caps)
	if capsule != null:
		capsule_x = capsule.x


## Para las zonas cuyo tipo de fin o número de acto no salen del frame: se
## llama después de cargar el nivel.
func set_ending(kind: int, number: int) -> void:
	end_kind = kind
	act_number = number
	set_goal_parts(_goal_parts)


func signpost_landed() -> bool:
	return signpost != null and not signpost.airborne


func step(level: Level) -> void:
	_step_boss_camera(level)
	_step_signpost(level)
	_step_capsule(level)
	_step_bonus_tally(level)


## G217 #2086-#2116. Los contadores de anillos y puntaje son los del primer jugador (Fusion tiene
## uno solo); GUI_Rings = 0 al final se aplica a todos. La velocidad de los paneles depende del
## modo de pantalla (Ini 'stats','aspect'): G217 en 4:3 y G258 en 16:9, con las mismas ventanas.
func _step_bonus_tally(level: Level) -> void:
	act_text_anim = (act_number if act_number > 0 else end_kind) - 1
	_step_victory_pose(level)
	if finished != 1:
		return
	var p: Player = level.players[0] if not level.players.is_empty() else null
	# #2088: todos los jugadores dejan de recibir entrada.
	for q in level.players:
		q.control_locked = true
	tally_frames += 1
	if not _tally_started:
		_tally_started = true
		# #2089 y #2093 - #2097 (una vez: "-7").
		sound_requested.emit("zoneend")
		ring_bonus = (p.rings if p != null else 0) * C.BONUS_RING_VALUE
		var t := p.act_time if p != null else 0
		time_bonus = C.BONUS_TIME_DEFAULT
		for i in C.BONUS_TIME_LIMITS.size():
			if t <= int(C.BONUS_TIME_LIMITS[i]):
				time_bonus = int(C.BONUS_TIME_VALUES[i])
				break
	# #2098 - #2101 (4:3): 20 px por tick. G258 #2394 - #2397 (16:9): 23 y 17.
	var first_step := C.BONUS_PANEL_STEP
	var step_px := C.BONUS_PANEL_STEP
	if level.camera.is_wide_view():
		first_step = C.BONUS_PANEL_STEP_WIDE_FIRST
		step_px = C.BONUS_PANEL_STEP_WIDE
	var f := tally_frames
	if f > C.BONUS_PANEL_WINDOWS[0][0] and f < C.BONUS_PANEL_WINDOWS[0][1]:
		panel_offsets[0] += first_step
		panel_offsets[1] -= step_px
	for i in range(1, C.BONUS_PANEL_WINDOWS.size()):
		if f > C.BONUS_PANEL_WINDOWS[i][0] and f < C.BONUS_PANEL_WINDOWS[i][1]:
			panel_offsets[i + 1] -= step_px
	# #2102 - #2104.
	if f == C.BONUS_SHOW_TIME_F:
		time_bonus_shown = true
	if f == C.BONUS_SHOW_RING_F:
		ring_bonus_shown = true
	if f == C.BONUS_SHOW_TOTAL_F:
		total_bonus_shown = true
	# #2105 - #2108: con F > 300, 100 por tick; primero TimeBonus y luego RingBonus.
	var blink: bool = level.tick_count % C.ACT_END_BLIP_TICKS == 0
	if f > C.BONUS_TALLY_START_F:
		if time_bonus > 0 and blink:
			sound_requested.emit("Blip")
		if time_bonus > 0:
			time_bonus -= C.BONUS_TALLY_STEP
			total_bonus += C.BONUS_TALLY_STEP
			if p != null:
				p.score += C.BONUS_TALLY_STEP
		if ring_bonus > 0 and time_bonus == 0 and blink:
			sound_requested.emit("Blip")
		if ring_bonus > 0 and time_bonus == 0:
			total_bonus += C.BONUS_TALLY_STEP
			ring_bonus -= C.BONUS_TALLY_STEP
			if p != null:
				p.score += C.BONUS_TALLY_STEP
		# #2109 (una vez): terminó la transferencia.
		if not _jingle_done and ring_bonus == 0 and time_bonus == 0:
			_jingle_done = true
			sound_requested.emit("Jingle")
			final_frames = 1
	# #2110 - #2112.
	if final_frames > 0:
		final_frames += 1
	if final_frames == C.BONUS_FLASH_G:
		ring_flash_requested.emit(Vector2i(level.camera.cam_x, level.camera.view_y()))
	if final_frames == C.BONUS_END_G:
		for q in level.players:
			q.rings = 0
		global_i = 1
		level.lamp_posts = []
		act_finished.emit(next_frame)


## G216 #2061: J = 1 con I == 1 y H == 2; después avanza la cápsula.
func _step_capsule(level: Level) -> void:
	if boss_is_defeated == 1 and end_kind == C.ACT_END_KIND_CAPSULE:
		capsule_ready = 1
	if capsule == null:
		return
	# A202: sólida siempre; el botón solo funciona tras el jefe.
	capsule.step_solid(level)
	if not boss_required or boss_is_defeated == 1:
		capsule.step(level)


## G215 #2030: con I == 1 y H == 1 aparece el letrero 32 px sobre la vista. X provisional: el
## centro de la vista (el Create "at 0,-500" no trae el padre en el volcado; DECISIONES.md).
func _step_signpost(level: Level) -> void:
	if not _signpost_made and boss_is_defeated == 1 and end_kind == C.ACT_END_KIND_SIGNPOST:
		_signpost_made = true
		var cam := level.camera
		signpost = Signpost.create(cam.cam_x + cam.screen_size().x / 2, cam.view_y() - C.SIGNPOST_SPAWN_ABOVE)
	if signpost != null:
		signpost.step(level)


## G213 #1954-#1959, #1963/#1964, #1961/#1962 y G189 #1768-#1772. La cámara sigue a su target (regla
## 6e) con las reglas de S2; aquí solo se le ponen los topes que dan los eventos.
func _step_boss_camera(level: Level) -> void:
	if boss_min_x < 0 or level.camera == null:
		return
	var cam := level.camera
	var p: Player = level.players[0] if not level.players.is_empty() else null
	var center := cam.cam_x + cam.screen_size().x / 2  # Master_Camera A
	# #1954: cruzó el disparador "lock" y aún no el "min".
	# A344 (Zuy): si retrocede antes de cruzar el "min", se suelta.
	if not boss_min_active and boss_lock_x >= 0:
		boss_lock_active = center > boss_lock_x
	# #1955: cruzó el disparador "min": la X de la cámara se congela (G189 #1768 deja de actuar).
	if not boss_min_active and center > boss_min_x:
		boss_min_active = true
		boss_lock_active = false
		cam.lock_x(cam.cam_x)
	# #1956 - #1958.
	if boss_b > 0 and capsule_ready == 1:
		boss_b -= C.BOSS_CAM_B_DOWN
	if boss_b < C.BOSS_CAM_B_MAX and capsule_ready == 0 and (boss_lock_active or boss_min_active):
		boss_b += C.BOSS_CAM_B_UP
	if boss_b > 0 and capsule_ready == 0 and not boss_lock_active and not boss_min_active:
		boss_b -= C.BOSS_CAM_B_UP
		tally_frames = 0
	# #1959.
	if boss_b == C.BOSS_CAM_B_MAX and boss_lock_active:
		tally_frames = C.BOSS_CAM_F_START
	# #1769: la vista sube B / 2, con la división entera de Fusion (el Ceil del evento se
	# aplica a Master_Camera B, no a este cociente).
	var view_before := cam.view_y()
	cam.boss_offset_y = maxi(boss_b / C.BOSS_CAM_Y_DIVISOR, 0)
	if capsule_ready == 1:
		# Acto 2 con la cápsula lista: la vista vuelve a seguir al jugador y baja con B.
		cam.unlock_y()
		cam._apply()
	elif boss_min_active and not _follows_player(level):
		_step_arena_view(level, view_before)
	else:
		cam._apply()
	# Frame 10 #1870 (sin equivalente en el 9): antes de la cápsula, M sigue al centro de la vista
	# mientras está a la izquierda del disparador min.
	if end_kind == C.ACT_END_KIND_CAPSULE and capsule_ready == 0 and center < boss_min_x:
		camera_m = center
	# #1770 - #1772: con J == 1 la vista avanza hacia la cápsula.
	if capsule_ready == 1 and p != null:
		var px := p.pixel_x()
		if px < boss_min_x:
			camera_m = boss_min_x
		elif px > boss_min_x:
			if px > camera_m and capsule_x >= 0 and camera_m < capsule_x:
				camera_m += C.BOSS_CAM_CAPSULE_STEP
			cam.lock_x(camera_m - cam.screen_size().x / 2)  # M es el centro de la vista
	# #1961 / #1962: el combate se pide al cruzar el disparador min. Decisión de Zuy (A270):
	# no espera a que el jugador pise el suelo, como pedía el original.
	if not _boss_requested and boss_min_active and boss_is_defeated == 0:
		_boss_requested = true
		sound_requested.emit("boss")
		if not level.boss_platforms.is_empty():
			sound_requested.emit(C.BOSS_PLATFORMS_SOUND)
		boss_fight_requested.emit()


func _follows_player(level: Level) -> bool:
	return level.bosses.any(func(b: BossActor) -> bool: return b.ends_act() and b.camera_follows_player())


## Decisión de Zuy (A270), manda sobre #1963 / #1964: desde el disparador min la vista va a
## la Y que tiene con el jugador de pie en el suelo de la arena y B al máximo, a paso
## constante, y no sigue saltos ni plataformas. view_before es la Y dibujada del tick anterior.
func _step_arena_view(level: Level, view_before: int) -> void:
	var cam := level.camera
	var stand := arena_stand_y(level)
	if stand < 0:
		cam._apply()
		return
	var ground := clampi(stand - (cam.screen_size().y / 2 - C.CAMERA_Y_BIAS_OFFSET),
		0, cam.map_max_y())
	var goal := ground - C.BOSS_CAM_B_MAX / C.BOSS_CAM_Y_DIVISOR
	var view := view_before + clampi(goal - view_before, -C.BOSS_CAM_VIEW_SPEED,
		C.BOSS_CAM_VIEW_SPEED)
	boss_z = boss_z or view == goal
	cam.hold_y(view + cam.boss_offset_y + cam.arena_offset_y, ground)


## A39: la cámara de la arena vuelve al estado de carga (el original reinicia el
## frame al morir). La usa el guarda común de reaparición de los jefes.
func reset_boss_camera(cam: PixelCamera) -> void:
	boss_lock_active = false
	boss_min_active = false
	boss_b = 0
	boss_z = false
	camera_m = boss_min_x
	tally_frames = 0
	_boss_requested = false
	if cam != null:
		cam.unlock()
		cam.boss_offset_y = 0
		cam._apply()


## G74 #572 / #573: con el jugador en el suelo y B == 0 (Int de |velocidad| = 0), Y = 90 si D == 1
## y Y = 0 si D == 0. Con B != 0 no cambia (el jugador se frena solo con la fricción).
func _step_victory_pose(level: Level) -> void:
	for q in level.players:
		if q.grounded and (absi(q.gsp) >> C.SUBPIXEL_SHIFT) == 0:
			q.victory_pose = finished == 1


## Gancho público (#2026): el jefe fue derrotado. Solo cambia I; el letrero y la cápsula lo leen.
func boss_defeated() -> void:
	boss_is_defeated = 1
