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
## los samples por sound_requested(name) con el nombre del sample de Fusion.

const C = preload("res://engine/physics_constants.gd")

## Sample de Fusion que hay que reproducir ('boss', 'zoneend', 'Blip', 'Jingle', ...).
signal sound_requested(sample_name: String)

## Gancho del jefe (#1961 / #1962 activan el grupo 214): el jugador está en la arena y no hay
## letrero. El bloque del jefe se conecta aquí.
signal boss_fight_requested

var finished := 0
var tally_frames := 0
var final_frames := 0
var end_kind := C.ACT_END_KIND_DEFAULT
var boss_is_defeated := 0
var capsule_ready := 0

## --- Cámara de jefe (G213 / G189) ---
## X de los disparadores "Activate boss camera" y "Activate boss camera min" (-1 = no hay).
var boss_lock_x := -1
var boss_min_x := -1
## Activate boss camera A (entre los dos disparadores) y Activate boss camera min A (cruzó el 2º).
var boss_lock_active := false
var boss_min_active := false
## Activate boss camera B (0..100): la vista sube B / 2 px (#1769).
var boss_b := 0
## Activate boss camera min Z (#1963 / #1964): Y de la vista congelada.
var boss_z := false
## Master_Camera M (#1743): X izquierda de la vista con J == 1.
var camera_m := 0
## X de la cápsula (Active object 18); -1 = no hay.
var capsule_x := -1
var _boss_requested := false

## --- Letrero (G215) ---
## Letrero creado por #2030 (null hasta que I == 1 y H == 1).
var signpost: Signpost = null
## GlobalVal B: personaje del jugador (0 = Sonic). El port solo tiene a Sonic.
var character := 0
var _signpost_made := false

## --- Cápsula (G216) ---
## null si H == 1 (acto 1: contenido muerto, ver DECISIONES.md) o si el layout no la trae.
var capsule: Capsule = null
## Piezas de cápsula del layout que el port no carga por ser H == 1.
var unused_capsule_parts := 0


## H inicial del frame (9 -> 1, 10 -> 2; otro -> letrero).
static func end_kind_for_frame(frame_index: int) -> int:
	return int(C.ACT_END_KIND_BY_FRAME.get(frame_index, C.ACT_END_KIND_DEFAULT))


static func create(frame_index: int) -> ActEnd:
	var a := ActEnd.new()
	a.end_kind = end_kind_for_frame(frame_index)
	return a


## Coloca los disparadores de la cámara de jefe (#1743: M = X del disparador min).
func set_boss_camera(lock_x: int, min_x: int) -> void:
	boss_lock_x = lock_x
	boss_min_x = min_x
	camera_m = min_x


## Un tick, antes de la cámara del nivel (Level.tick).
## Piezas del fin de acto del layout (ObjectLoader.Result.goal_parts). Con H == 1 la cápsula no se
## carga: en el acto 1 es contenido muerto (el botón no depende de J ni de H, pero el acto termina
## por el letrero; ver DECISIONES.md).
func set_goal_parts(parts: Array) -> void:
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
		capsule.sound_requested.connect(func(n: String) -> void: sound_requested.emit(n))


func step(level: Level) -> void:
	_step_boss_camera(level)
	_step_signpost(level)
	_step_capsule(level)


## G216 #2061: J = 1 con I == 1 y H == 2; después avanza la cápsula.
func _step_capsule(level: Level) -> void:
	if boss_is_defeated == 1 and end_kind == C.ACT_END_KIND_CAPSULE:
		capsule_ready = 1
	if capsule != null:
		capsule.step(level)


## G215 #2030: con I == 1 y H == 1 aparece el letrero 32 px sobre la vista. X provisional: el
## centro de la vista (el Create "at 0,-500" no trae el padre en el volcado; DECISIONES.md).
func _step_signpost(level: Level) -> void:
	if not _signpost_made and boss_is_defeated == 1 and end_kind == C.ACT_END_KIND_SIGNPOST:
		_signpost_made = true
		var cam := level.camera
		signpost = Signpost.create(cam.cam_x + cam.screen_size().x / 2, cam.view_y() - C.SIGNPOST_SPAWN_ABOVE)
		signpost.sound_requested.connect(func(n: String) -> void: sound_requested.emit(n))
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
	if not boss_min_active and boss_lock_x >= 0 and center > boss_lock_x:
		boss_lock_active = true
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
	# #1959.
	if boss_b == C.BOSS_CAM_B_MAX and boss_lock_active:
		tally_frames = C.BOSS_CAM_F_START
	var grounded := p != null and p.grounded
	# #1964: con B == 100 y el jugador en el suelo, la Y de la vista se congela (#1769 deja de actuar).
	if not boss_z and grounded and boss_b == C.BOSS_CAM_B_MAX and boss_min_active:
		boss_z = true
		cam.boss_offset_y = (boss_b + C.BOSS_CAM_Y_DIVISOR - 1) / C.BOSS_CAM_Y_DIVISOR
		cam.lock_y(cam.cam_y)
	elif not boss_z and boss_min_active:
		# #1769: la vista sube B / 2 (Ceil).
		cam.boss_offset_y = maxi((boss_b + C.BOSS_CAM_Y_DIVISOR - 1) / C.BOSS_CAM_Y_DIVISOR, 0)
		cam._apply()
	# #1770 - #1772: con J == 1 la vista avanza hacia la cápsula.
	if capsule_ready == 1 and p != null:
		var px := p.pixel_x()
		if px < boss_min_x:
			camera_m = boss_min_x
		elif px > boss_min_x:
			if px > camera_m and capsule_x >= 0 and camera_m < capsule_x:
				camera_m += C.BOSS_CAM_CAPSULE_STEP
			cam.lock_x(camera_m)
	# #1961 / #1962: el combate empieza con el jugador en el suelo tras el disparador min.
	if not _boss_requested and boss_min_active and grounded and boss_is_defeated == 0:
		_boss_requested = true
		sound_requested.emit("boss")
		boss_fight_requested.emit()


## Gancho público (#2026): el jefe fue derrotado. Solo cambia I; el letrero y la cápsula lo leen.
func boss_defeated() -> void:
	boss_is_defeated = 1
