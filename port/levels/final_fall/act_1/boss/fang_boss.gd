class_name FangBoss
extends BossActor
## Minijefe Fang the Sniper del Acto 1 de Final Fall (bloque A19a, frame 9).
## Eventos: G5 (entrada y música), G6 (combate y derrota), G7 (frase), G10
## (restos) y G189 (cámara). Cada método cita su evento.
##
## x / y son el HOTSPOT de `Active 8` (la posición de Fusion), no el centro.
## Datos + step(level), sin nodos ni física de Godot (regla 6). No guarda
## referencias al nivel. No reproduce audio: lo pide por señales, como ActEnd.
##
## `lead` es el jugador que tocó `fangstart`: a él se le quita el control, se
## le hace caminar y su estado (en el suelo o no) decide la velocidad de Fang.
## Los demás jugadores conservan el control (regla 6c).

## params del layout: el cuerpo y las plantillas que Fang crea él mismo.
const ENEMY_TYPE := "fang_drill"
const ESCAPE_TYPE := "fang_escape"
const PROJECTILE_TYPE := "fang_projectile"
## Disparadores del layout que solo evalúa este jefe (con rect_of()).
const TRIGGER_TYPES: Array[String] = [
	C.FANG_TRIGGER_START,
	C.FANG_TRIGGER_STOP,
	C.FANG_TRIGGER_LIMIT_LEFT,
	C.FANG_TRIGGER_LIMIT_RIGHT,
	C.FANG_TRIGGER_FLOOR,
	"fang_hitbox",
]
## debris[].object (el N de 'Active N', #167 y #185) -> object_handle.
const DEBRIS_HANDLES := {76: 983, 77: 1007, 78: 1000, 79: 996, 80: 1042}

## Banderas 0..4 de `fangstart`.
var entry_started := false   # 0 (#75)
var stop_reached := false    # 1 (#76)
var fight_on := false        # 2 (#82; la quita #148)
var returning := false       # 3 (#148; la quita #92)
var consumed := false        # 4 (#148)
## fangstart B: píxeles que sube la vista (#77 / #93, #1769).
var camera_rise := 0
## fangstart G: volumen de la música del nivel al entrar (#75).
var entry_volume := C.FANG_LEVEL_MUSIC_VOLUME
## Volumen actual del canal 32 (música del nivel).
var level_volume := C.FANG_LEVEL_MUSIC_VOLUME
## Active 8 E: cuenta de la derrota (#137).
var defeat_ticks := 0
## Jugador que lleva la pelea.
var lead: Player = null
## Dirección de Active 8 (la imagen del layout mira a la derecha).
var facing_left := false
## Active 8 A: ticks desde que empezó la pelea (#106).
var wait_ticks := 0
## Bandera 0 de Active 8 (#107): la patrulla corre.
var patrol_on := false
## Active 8 B: contador de la patrulla (#108-#117).
var patrol := 0
## Active 8 C: golpes que le quedan.
var hits_left := C.FANG_HITS
## Active 8 D: ticks sin recibir golpes.
var invuln := 0
## Active 8 K: la frase ya sonó en este salto.
var taunted := false
## Bandera 2 de Active 8 (#125): ya disparó.
var shot_done := false
## Animación de Active 8.
var anim := C.FANG_ANIM_NORMAL
## Active object 3: bala (posición del hotspot).
var bullet_active := false
var bullet_x := 0
var bullet_y := 0
var bullet_left := false
## false desde E == 120 (#143). La huida (Active object 14) va en escape_*.
var visible := true
## Restos de G10: {object, x, y, x_sub, y_5, vx, vy_5, angle}.
var debris: Array = []
## Player_Others M, N y O: temblor de pantalla (solo se exponen).
var shake_ticks := 0
var shake := Vector2i.ZERO

## Jugadores a los que este objeto quitó el control (instance_id -> Player).
var _locked := {}
var _boss_music_started := false
var _level_capped := false
var _camera_locked := false
## #115 / #116 solo actúan al empezar el solape ("una vez").
var _on_left_limit := false
var _on_right_limit := false
var _bullet_x_sub := 0
var _timer_short := 0
var _timer_long := 0
## Active object 14 A y C en quintos de píxel.
var _escape_x_5 := 0
var _escape_speed_5 := 0
var _initial_hits := C.FANG_HITS


static func create(p_id: int, p_name: String, px: int, py: int, p_hits := C.FANG_HITS) -> FangBoss:
	var f := FangBoss.new()
	f.hits_left = p_hits
	f._initial_hits = p_hits
	f.id = p_id
	f.object_name = p_name
	f.kind = "enemy"
	f.x = px
	f.y = py
	f.spawn_x = px
	f.spawn_y = py
	return f


# --- Interfaz de jefe ----------------------------------------------------------

func steps_early() -> bool:
	return true


## Minijefe: el acto sigue tras vencerlo.
func ends_act() -> bool:
	return false


func preload_track() -> String:
	return C.FANG_MUSIC_BOSS


func shake_offset() -> Vector2i:
	return shake


func layout_ids() -> Array:
	return [id]


func layout_parts() -> Array:
	return [PROJECTILE_TYPE, ESCAPE_TYPE]


## Cuerpo, bala y huida. La animación ya está calculada (#121, #122, #135, #136).
func visible_parts() -> Array:
	return [
		{"key": get_instance_id(), "id": id, "x": x, "y": y, "shown": active and visible,
			"anim": anim, "direction": DIR_LEFT if facing_left else DIR_RIGHT},
		{"key": "fang_bullet", "part": PROJECTILE_TYPE, "x": bullet_x, "y": bullet_y,
			"shown": bullet_active, "direction": DIR_LEFT if bullet_left else DIR_RIGHT},
		{"key": "fang_escape", "part": ESCAPE_TYPE, "x": escape_x, "y": escape_y,
			"shown": escape_active},
	]


## Restos de G10, con su giro.
func effect_mirrors() -> Array:
	var out: Array = []
	for d: Dictionary in debris:
		var handle: int = DEBRIS_HANDLES.get(d["object"], -1)
		if handle < 0:
			continue
		out.append({"item": d, "handle": handle, "direction": DIR_LEFT if int(d["vx"]) < 0 else DIR_RIGHT,
			"x": int(d["x"]), "y": int(d["y"]), "angle": int(d["angle"])})
	return out


# --- Tick -----------------------------------------------------------------------

## Un tick, después de los jugadores y antes de la cámara (Level.tick).
func step(level: Node) -> void:
	_pick_lead(level)
	_step_entry(level)
	_step_camera(level)
	_step_music()
	_step_taunt()
	_step_bullet(level)
	_step_patrol(level)
	_step_animation()
	_step_shot()
	_step_contacts(level)
	_step_hit_timer()
	_step_defeat(level)
	_step_debris(level)
	_step_shake(level)


## Estado de la pelea, para comparar corridas tick a tick.
func snapshot() -> Array:
	var bits := [entry_started, stop_reached, fight_on, returning, consumed]
	var rest := debris.map(func(d: Dictionary) -> Array:
		return [d["object"], d["x"], d["y"], d["angle"]])
	return [x, y, facing_left, patrol, hits_left, invuln, defeat_ticks, anim, bits, camera_rise,
		level_volume, bullet_active, bullet_x, visible, escape_active, escape_x, rest, shake_ticks, shake]


## Libera el control y la cámara (nivel descargado o pelea reiniciada).
func release(camera: PixelCamera) -> void:
	_unlock_all()
	_release_camera(camera)
	if camera != null:
		camera.arena_offset_y = 0


## Reaparición de p (Level._respawn, antes de fijar sus límites). El original
## reinicia el frame al morir: si la pelea no ha terminado y no queda otro
## jugador vivo, todo vuelve al estado de carga (Fang, golpes, música y
## cámara). Con otro jugador vivo la pelea sigue. Una pelea ya terminada
## (bandera 4) no se repite (ver DECISIONES.md).
func on_player_respawn(p: Player, level: Level) -> void:
	_unlock(p)
	if not entry_started:
		return
	if consumed:
		if returning:
			returning = false
			camera_rise = 0
			level.camera.arena_offset_y = 0
			_release_camera(level.camera)
			_unlock_all()
		return
	for q: Player in level.players:
		if q != p and _alive(q):
			return
	reset_fight(level.camera)


## A355 (defecto del original que no se migra): el anillo gigante de después de
## la pelea recarga el acto y Fang salía otra vez al retroceder.
func is_beaten_behind(pos: Vector2i, level: Level) -> bool:
	var start: Rect2i = level.triggers.rect_of(C.FANG_TRIGGER_START)
	return hits_left <= 0 and start.has_area() and pos.x >= start.position.x


func mark_beaten() -> void:
	consumed = true
	visible = false
	hits_left = 0
	defeat_ticks = C.FANG_DEFEAT_ESCAPE_E


## Estado recién cargado del layout.
func reset_fight(camera: PixelCamera) -> void:
	release(camera)
	if _boss_music_started:
		music_requested.emit("stop", C.FANG_MUSIC_BOSS, 0)
	if level_volume != entry_volume:
		_set_level_volume(entry_volume)
	reset_spawn()
	lead = null
	entry_started = false
	stop_reached = false
	fight_on = false
	returning = false
	consumed = false
	camera_rise = 0
	defeat_ticks = 0
	facing_left = false
	wait_ticks = 0
	patrol_on = false
	patrol = 0
	hits_left = _initial_hits
	invuln = 0
	reject_wait = 0
	taunted = false
	shot_done = false
	anim = C.FANG_ANIM_NORMAL
	bullet_active = false
	bullet_x = 0
	bullet_y = 0
	bullet_left = false
	visible = true
	flash_on = false
	escape_active = false
	escape_x = 0
	escape_y = 0
	debris = []
	shake_ticks = 0
	shake = Vector2i.ZERO
	_boss_music_started = false
	_level_capped = false
	_on_left_limit = false
	_on_right_limit = false
	_bullet_x_sub = 0
	_timer_short = 0
	_timer_long = 0
	_escape_x_5 = 0
	_escape_speed_5 = 0


## El jugador p sale del nivel.
func on_player_removed(p: Player) -> void:
	_unlock(p)
	if lead == p:
		lead = null


## Si el jugador que llevaba la pelea muere o sale, la hereda el primero vivo.
func _pick_lead(level: Node) -> void:
	if not entry_started:
		return
	if lead != null and _alive(lead) and level.players.has(lead):
		return
	_unlock_all()
	lead = null
	for p: Player in level.players:
		if _alive(p):
			lead = p
			return


# --- Entrada (G5 #75-#82, #92, #93) -------------------------------------------

func _step_entry(level: Node) -> void:
	_step_intro(level)
	# Aquí y no en _step_contacts, que las variantes de Fang sustituyen: así
	# todas heredan los golpes rechazados (A439).
	_step_rejections(level)


## Golpes durante la presentación (A439), con Fang a la vista.
func _step_rejections(level: Node) -> void:
	var fighting := is_vulnerable()
	_step_reject_wait(fighting)
	if fighting or not visible:
		return
	for p: Player in level.players:
		if not _takes_strikes(hits_left, invuln, fighting):
			return
		if not _alive(p):
			continue
		var body := body_rect()
		var touching := LevelTriggers.character_sensor_box(p).intersects(body)
		# En el suelo la pelea no tiene rebote (hiere): rodando hacia él, sale
		# hacia atrás. Cargando el Spin Dash no pasa nada.
		if p.grounded and not p.invincible and not BossCombat.is_super(p):
			var side := signi(p.pixel_x() - body.get_center().x)
			if side == 0:
				side = -signi(p.gsp)
			if touching and p.rolling and not p.spindash and p.gsp != 0 and signi(p.gsp) == -side:
				p.gsp = side * C.FANG_BOUNCE_SIDE_X
				_take_strike()
		else:
			_check_hit(p, body, touching)


func _step_intro(level: Node) -> void:
	var start: Rect2i = level.triggers.rect_of(C.FANG_TRIGGER_START)
	var stop: Rect2i = level.triggers.rect_of(C.FANG_TRIGGER_STOP)
	# #75: bandera 0, Ignore Control, M = 0. Corrección del port: saltar por
	# encima de fangstart también cuenta (ver DECISIONES.md).
	if not entry_started and not fight_on and not consumed and start.has_area():
		for p: Player in level.players:
			if _alive(p) and crosses_start(LevelTriggers.player_box(p), start):
				entry_started = true
				lead = p
				entry_volume = level_volume
				_lock(p)
				_stand(p)
				break
	if lead == null:
		return
	# #76 (con la corrección de DECISIONES.md: exige la bandera 0).
	if entry_started and not stop_reached and not consumed and stop.has_area() \
			and crosses_start(LevelTriggers.player_box(lead), stop):
		stop_reached = true
		_stand(lead)
	# #77.
	if entry_started and not returning and not consumed and camera_rise < camera_rise_cap():
		camera_rise += 1
	# #78 - #80: caminata hacia la derecha.
	if entry_started and not stop_reached and not consumed:
		var v := BossCombat.speed_x(lead)
		if v < C.FANG_WALK_MIN_SPEED:
			v += C.FANG_WALK_ACCEL_SUPER if BossCombat.is_super(lead) else C.FANG_WALK_ACCEL
			lead.facing_left = false
		if v > C.FANG_WALK_MAX_SPEED:
			v -= C.FANG_WALK_BRAKE
		BossCombat.set_speed_x(lead, v)
	# #81: frenado.
	if stop_reached and not fight_on and not consumed:
		var v := BossCombat.speed_x(lead)
		if v > 0:
			_stand(lead)
			BossCombat.set_speed_x(lead, v - C.FANG_STOP_BRAKE)
	# #82: devuelve el control y empieza la pelea. (#83 es código muerto.)
	if entry_started and stop_reached and not fight_on and not returning and not consumed \
			and BossCombat.speed_x(lead) <= C.FANG_STOP_SPEED:
		fight_on = true
		BossCombat.set_speed_x(lead, 0)
		_unlock(lead)


## Tope de camera_rise (A611: quien reutiliza esta cámara puede dar el suyo).
func camera_rise_cap() -> int:
	return C.FANG_CAMERA_RISE_MAX


## true si la caja del jugador cruza la franja horizontal de fangstart / fangboss
## a la altura de la arena: solapándola o hasta FANG_TRIGGER_HEADROOM px por
## encima de su borde superior (mantiene el arreglo de #75/#76 contra saltarse
## la pelea sin dispararla desde rutas superiores como el sacacorchos id 170;
## ver docs/DECISIONES.md, A37).
static func crosses_start(box: Rect2i, start: Rect2i) -> bool:
	return box.position.x < start.end.x and box.end.x > start.position.x \
		and box.position.y < start.end.y \
		and box.end.y > start.position.y - C.FANG_TRIGGER_HEADROOM


# --- Cámara (G189 #1762-#1769; G5 #84-#93) -----------------------------------

## Con la bandera 2 la cámara deja de seguir al jugador (#1762-#1766). Tras la
## derrota (bandera 3) panea hacia el target a 2 px por tick y, a menos de 2 px
## y con B == 0, vuelve a la cámara normal y devuelve el control (#92). B baja
## después de esa comprobación (#93), como en el orden de eventos del original.
func _step_camera(level: Node) -> void:
	var cam: PixelCamera = level.camera
	if cam == null or not entry_started:
		return
	if fight_on:
		if not _camera_locked:
			_camera_locked = true
			cam.lock_x(cam.cam_x)
			cam.lock_y(cam.cam_y)
	elif returning:
		var goal := _camera_goal(cam)
		var s := C.FANG_CAMERA_PAN_SPEED
		_camera_locked = true
		cam.lock_x(cam.cam_x + clampi(goal.x - cam.cam_x, -s, s))
		cam.lock_y(cam.cam_y + clampi(goal.y - cam.cam_y, -s, s))
		if camera_rise == 0 and absi(goal.x - cam.cam_x) < C.FANG_CAMERA_PAN_THRESHOLD \
				and absi(goal.y - cam.cam_y) < C.FANG_CAMERA_PAN_THRESHOLD:
			returning = false
			_release_camera(cam)
			_unlock_all()
		# #93.
		if returning and camera_rise > 0:
			camera_rise -= 1
	# #1769 (G189) corre después de G5: la vista usa B ya actualizado.
	cam.arena_offset_y = camera_rise
	cam._apply()


## Posición de cámara que corresponde al target (como PixelCamera.reset_to_target).
func _camera_goal(cam: PixelCamera) -> Vector2i:
	var t := cam.target_pixel()
	var s := cam.screen_size()
	return Vector2i(clampi(t.x - s.x / 2, 0, cam.map_max_x()),
		clampi(t.y - (s.y / 2 - C.CAMERA_Y_BIAS_OFFSET), 0, cam.map_max_y()))


func confines_players() -> bool:
	return _camera_locked


func _release_camera(cam: PixelCamera) -> void:
	if cam == null or not _camera_locked:
		return
	_camera_locked = false
	cam.unlock()


# --- Música (G5 #94-#98) ------------------------------------------------------

func _step_music() -> void:
	# #94: fundido de la música del nivel.
	if entry_started and defeat_ticks < C.FANG_MUSIC_RETURN_E and level_volume > 0:
		_set_level_volume(level_volume - C.FANG_MUSIC_FADE_STEP)
	# #95 / #96 (una vez).
	if entry_started and not _boss_music_started and level_volume == 0:
		_boss_music_started = true
		music_requested.emit("play", C.FANG_MUSIC_BOSS, C.FANG_MUSIC_BOSS_VOLUME)
		if BossCombat.is_super(lead):
			music_requested.emit("pause", C.FANG_MUSIC_SUPER, 0)
	# #97.
	if defeat_ticks > C.FANG_MUSIC_RETURN_E and level_volume < entry_volume:
		_set_level_volume(level_volume + C.FANG_MUSIC_FADE_STEP)
	# #98 (el evento se repite; la petición es idempotente y se emite una vez).
	if defeat_ticks > C.FANG_MUSIC_RETURN_E and level_volume > C.FANG_MUSIC_LEVEL_CAP \
			and not _level_capped:
		_level_capped = true
		music_requested.emit("sample_volume", C.FANG_MUSIC_SUPER, C.FANG_MUSIC_SUPER_VOLUME)
		music_requested.emit("sample_volume", C.FANG_MUSIC_LEVEL, C.FANG_MUSIC_LEVEL_CAP)


func _set_level_volume(v: int) -> void:
	level_volume = v
	music_requested.emit("channel_volume", C.FANG_MUSIC_LEVEL, v)


# --- Cajas ----------------------------------------------------------------------

## Cuerpo de Active 8.
func body_rect() -> Rect2i:
	var hot := C.FANG_BODY_HOT_X_LEFT if facing_left else C.FANG_BODY_HOT_X_RIGHT
	return Rect2i(x - hot, y - C.FANG_BODY_HOT_Y, C.FANG_BODY_W, C.FANG_BODY_H)


## Active 9: hitbox de ataque delante de Fang (#123 / #124).
func hitbox_rect() -> Rect2i:
	var hx := x + (-C.FANG_HITBOX_DX if facing_left else C.FANG_HITBOX_DX)
	return Rect2i(hx - C.FANG_HITBOX_HOT_X, y + C.FANG_HITBOX_DY - C.FANG_HITBOX_HOT_Y,
		C.FANG_HITBOX_W, C.FANG_HITBOX_H)


func bullet_rect() -> Rect2i:
	return Rect2i(bullet_x, bullet_y - C.FANG_BULLET_HOT_Y, C.FANG_BULLET_W, C.FANG_BULLET_H)


# --- Frase (G7 #101-#103; #118) -----------------------------------------------

func _step_taunt() -> void:
	if lead == null:
		return
	if not lead.grounded and not taunted and hits_left > 0 and _segment() != 0:
		taunted = true
		sound_requested.emit(C.FANG_SOUND_TAUNT)
	# #118: se rearma al volver al suelo.
	if lead.grounded:
		taunted = false


# --- Patrulla y disparo (G6 #106-#126) ----------------------------------------

## Sentido del tramo actual de B (0 = pausa).
func _segment() -> int:
	for s: Array in C.FANG_PATROL_SEGMENTS:
		if patrol > int(s[0]) and patrol < int(s[1]):
			return int(s[2])
	return 0


func _step_patrol(level: Node) -> void:
	var left: Rect2i = level.triggers.rect_of(C.FANG_TRIGGER_LIMIT_LEFT)
	var right: Rect2i = level.triggers.rect_of(C.FANG_TRIGGER_LIMIT_RIGHT)
	# A344 (Zuy): en vistas anchas los límites quedan dentro de la pantalla; se
	# alejan hasta que el cuerpo sale entero.
	if fight_on:
		var cam: PixelCamera = level.camera
		# Lo que mide el cuerpo más lo que se corre al voltearse.
		var out := C.FANG_BODY_W + C.FANG_BODY_HOT_X_LEFT - C.FANG_BODY_HOT_X_RIGHT
		var view_right := cam.cam_x + cam.screen_size().x
		left.position.x = mini(left.position.x, cam.cam_x - out - left.size.x)
		right.position.x = maxi(right.position.x, view_right + out)
	# #106 / #107.
	if fight_on:
		wait_ticks += 1
	if wait_ticks > C.FANG_START_DELAY:
		patrol_on = true
	# #108.
	if hits_left > 0 and patrol_on:
		patrol += 1
		_hold_until_out(left.has_area(), right.has_area())
	# #109 - #114.
	var dir := _segment()
	if hits_left > 0 and dir != 0 and lead != null:
		var v := C.FANG_SPEED_PLAYER_GROUNDED if lead.grounded else C.FANG_SPEED_PLAYER_AIRBORNE
		x += dir * v
		facing_left = dir < 0
	# #115 / #116.
	var body := body_rect()
	var on_left := left.has_area() and body.intersects(left)
	var on_right := right.has_area() and body.intersects(right)
	if on_left and not _on_left_limit:
		patrol = C.FANG_PATROL_AT_LEFT_LIMIT
		facing_left = false
	if on_right and not _on_right_limit:
		patrol = C.FANG_PATROL_AT_RIGHT_LIMIT
		facing_left = true
	_on_left_limit = on_left
	_on_right_limit = on_right
	# #117.
	if patrol > C.FANG_PATROL_END:
		patrol = C.FANG_PATROL_RESTART


## A344 (Zuy): el original acaba cada tramo por tiempo y Fang se volteaba a media
## arena. Aquí sigue recto hasta su límite, fuera de la vista.
func _hold_until_out(has_left: bool, has_right: bool) -> void:
	for s: Array in C.FANG_PATROL_SEGMENTS:
		if patrol == int(s[1]) and (has_left if int(s[2]) < 0 else has_right):
			patrol -= 1


## #121 / #122: animación sin golpe reciente.
func _step_animation() -> void:
	if invuln == 0:
		anim = C.FANG_ANIM_LOW if hits_left <= C.FANG_LOW_HITS else C.FANG_ANIM_NORMAL


## #125 / #126: una sola bala, con C <= 1.
func _step_shot() -> void:
	if shot_done or hits_left > C.FANG_LOW_HITS:
		return
	shot_done = true
	bullet_active = true
	bullet_left = facing_left
	bullet_x = x + (-C.FANG_BULLET_DX if facing_left else C.FANG_BULLET_DX)
	bullet_y = y + C.FANG_BULLET_DY
	_bullet_x_sub = bullet_x << C.SUBPIXEL_SHIFT
	sound_requested.emit(C.FANG_SOUND_SHOT)


## Movimiento de la bala; #149 la borra pasado el borde derecho de la vista. El
## port también la borra al salir del mapa (hacia la izquierda no hay evento).
func _step_bullet(level: Node) -> void:
	if not bullet_active:
		return
	_bullet_x_sub += -C.FANG_BULLET_SPEED if bullet_left else C.FANG_BULLET_SPEED
	bullet_x = _bullet_x_sub >> C.SUBPIXEL_SHIFT
	var width: int = level.collision_map.width_px
	if bullet_x > _view_right(level) + C.FANG_OFFSCREEN_MARGIN or bullet_x < -C.FANG_BULLET_W \
			or bullet_x >= width:
		bullet_active = false


## Storyboard.expr_3: borde derecho de la vista.
func _view_right(level: Node) -> int:
	var cam: PixelCamera = level.camera
	return cam.cam_x + cam.screen_size().x


# --- Golpes (G6 #127-#136) ----------------------------------------------------

## Decisión de Zuy (A439), manda sobre G6: antes de fight_on los golpes rebotan sin
## quitarle vida y tocarlo sin atacar no hace nada.
func is_vulnerable() -> bool:
	return fight_on


## Cada jugador se evalúa por separado, en el orden de level.players. El primer
## golpe del tick pone D = 40: los siguientes ya no golpean ni reciben daño del
## cuerpo. Como en Fusion, el daño (R = 1) se resuelve después del rebote.
func _step_contacts(level: Node) -> void:
	for p: Player in level.players:
		if not _alive(p):
			continue
		var body := body_rect()
		var sensor := LevelTriggers.character_sensor_box(p)
		var touching := is_vulnerable() and sensor.intersects(body)
		var grounded := p.grounded
		var ready := is_vulnerable() and invuln == 0 and hits_left > 0
		var hurt_x := 0
		var hurt := false
		# #127 (sin atacar) y #130 (en el suelo).
		if ready and touching and (not BossCombat.is_attacking(p) or grounded):
			hurt = true
			hurt_x = body.get_center().x
		# #128: Active 9, aunque ataque.
		if invuln == 0 and hits_left >= C.FANG_HITBOX_MIN_HITS and touching \
				and sensor.intersects(hitbox_rect()):
			hurt = true
			hurt_x = body.get_center().x
		# #129: la bala solo daña en el suelo.
		if bullet_active and grounded and sensor.intersects(bullet_rect()):
			hurt = true
			hurt_x = bullet_rect().get_center().x
		if ready:
			_check_hit(p, body, touching)
		if hurt:
			PlayerHealth.touch_chk_hurt(p, hurt_x, level as Level)


## #131 (invencible) y #132-#134 (atacando, con SensorBottomBig).
func _check_hit(p: Player, body: Rect2i, touching: bool) -> void:
	if p.invincible and touching:
		_take_hit(p, C.FANG_BOUNCE_INVINCIBLE)
		return
	if not BossCombat.is_attacking(p) or not BossCombat.bottom_sensor(p).intersects(body):
		return
	var v := BossCombat.speed_x(p)
	var from_left := BossCombat.side_sensor(p, -1).intersects(body)
	var from_right := BossCombat.side_sensor(p, 1).intersects(body)
	_take_hit(p, C.FANG_BOUNCE)
	# #132: toca por la izquierda del jugador -> sale hacia la derecha.
	if from_left:
		BossCombat.set_speed_x(p, maxi(C.FANG_BOUNCE_SIDE_X, -v))
	elif from_right:
		BossCombat.set_speed_x(p, mini(-C.FANG_BOUNCE_SIDE_X, -v))


func _take_hit(p: Player, bounce: int) -> void:
	p.ysp = mini(bounce, -p.ysp)
	_take_strike()


## El golpe en sí: solo cuenta en la pelea (A439).
func _take_strike() -> void:
	if is_vulnerable():
		invuln = C.FANG_HIT_INVULN
		hits_left -= 1
	else:
		reject_wait = C.FANG_HIT_INVULN
	sound_requested.emit(C.FANG_SOUND_HIT)


## #135 / #136.
func _step_hit_timer() -> void:
	if invuln > 0:
		invuln -= 1
		anim = C.FANG_ANIM_HURT_LOW if hits_left <= C.FANG_LOW_HITS else C.FANG_ANIM_HURT


# --- Derrota (G6 #137-#148) ---------------------------------------------------

func _step_defeat(level: Node) -> void:
	# "Every": corren siempre, desde la carga del acto.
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
	# #137.
	defeat_ticks += 1
	var exploding := defeat_ticks < C.FANG_DEFEAT_EXPLOSIONS_END
	# #138.
	if exploding and short_fired:
		sound_requested.emit(C.FANG_SOUND_HIT)
		_lock(lead)
	# #139.
	if exploding and long_fired:
		effect_requested.emit("Effects_Explosion01", Vector2i(x, y))
	# #140 / #144.
	if exploding and short_fired:
		var ex: int = x + level.next_random(C.FANG_EXPLOSION_RAND_X) - C.FANG_EXPLOSION_RAND_X / 2
		var ey: int = y + C.FANG_EXPLOSION_DY + level.next_random(C.FANG_EXPLOSION_RAND_Y) \
			- C.FANG_EXPLOSION_RAND_Y / 2
		effect_requested.emit("crabexplode1", Vector2i(ex, ey))
	# #141 / #142.
	if defeat_ticks == C.FANG_DEFEAT_FLASH_E:
		sound_requested.emit(C.FANG_SOUND_BOOM)
		flash_on = true
		if BossCombat.is_super(lead):
			music_requested.emit("resume", C.FANG_MUSIC_SUPER, 0)
		music_requested.emit("stop", C.FANG_MUSIC_BOSS, 0)
	# #143 y #167.
	if defeat_ticks == C.FANG_DEFEAT_ESCAPE_E:
		sound_requested.emit(C.FANG_SOUND_BOOM)
		flash_on = false
		visible = false
		escape_active = true
		escape_x = x + C.FANG_ESCAPE_DX
		escape_y = y + C.FANG_ESCAPE_DY
		_escape_x_5 = escape_x * C.FANG_FIFTHS
		_escape_speed_5 = 0
		for d: Array in C.FANG_DEBRIS:
			debris.append(_make_debris(d[0], x + int(d[1]), y + int(d[2])))
		_init_debris(level, debris)
	if defeat_ticks <= C.FANG_DEFEAT_ESCAPE_E or not escape_active:
		return
	# #146 / #147.
	escape_x = _escape_x_5 / C.FANG_FIFTHS
	_escape_x_5 += _escape_speed_5
	if _escape_speed_5 < C.FANG_ESCAPE_MAX_SPEED_5:
		_escape_speed_5 += C.FANG_ESCAPE_ACCEL_5
	# #148: fuera de la vista, la cámara vuelve (banderas 2 -> 3 y 4).
	if escape_x > _view_right(level) + C.FANG_OFFSCREEN_MARGIN:
		escape_active = false
		if fight_on and not returning and not consumed:
			fight_on = false
			returning = true
			consumed = true


# --- Restos y temblor (G10 #167-#185; #2322) -----------------------------------

static func _make_debris(object: int, px: int, py: int) -> Dictionary:
	return {"object": object, "x": px, "y": py, "x_sub": px << C.SUBPIXEL_SHIFT,
		"y_5": py * C.FANG_FIFTHS, "vx": 0, "vy_5": 0, "angle": 0}


## #170-#174: ángulo, dirección y velocidades de los restos recién creados.
func _init_debris(level: Node, created: Array) -> void:
	for object: int in C.FANG_DEBRIS_SPIN_ORDER:
		for d: Dictionary in created:
			if d["object"] == object:
				d["angle"] = level.next_random(C.FANG_DEBRIS_ANGLE_MOD)
	for d: Dictionary in created:
		var left: bool = level.next_random(C.FANG_DEBRIS_DIR_COUNT) == 1
		var speed: int = C.FANG_DEBRIS_SPEED_BASE + level.next_random(C.FANG_DEBRIS_SPEED_RAND)
		d["vx"] = (-speed if left else speed) * C.FANG_DEBRIS_SPEED_UNIT
		d["vy_5"] = -(C.FANG_DEBRIS_VY_BASE + level.next_random(C.FANG_DEBRIS_VY_RAND)) * C.FANG_FIFTHS


func _step_debris(level: Node) -> void:
	if debris.is_empty():
		return
	var cam: PixelCamera = level.camera
	var bottom := cam.view_y() + cam.screen_size().y + C.FANG_DEBRIS_BOTTOM_MARGIN
	var floor_rect: Rect2i = level.triggers.rect_of(C.FANG_TRIGGER_FLOOR)
	var keep: Array = []
	var split: Array = []
	for d: Dictionary in debris:
		# Movimiento horizontal de Fusion y #177.
		d["x_sub"] += d["vx"]
		d["x"] = d["x_sub"] >> C.SUBPIXEL_SHIFT
		d["vy_5"] += C.FANG_DEBRIS_GRAVITY_5
		d["y"] = floori(float(d["y_5"]) / C.FANG_FIFTHS)
		d["y_5"] += d["vy_5"]
		# #178.
		if d["y"] > bottom:
			continue
		# #179-#184.
		if d["object"] in C.FANG_DEBRIS_SPIN_ORDER:
			d["angle"] = (d["angle"] + C.FANG_DEBRIS_SPIN) % C.FANG_DEBRIS_ANGLE_MOD
		# #185.
		if d["object"] == C.FANG_DEBRIS_BIG_OBJECT and d["vy_5"] > C.FANG_DEBRIS_IMPACT_VY_5 and floor_rect.has_area() \
				and floor_rect.intersects(Rect2i(d["x"] - C.FANG_DEBRIS_BIG_HOT_X,
					d["y"] - C.FANG_DEBRIS_BIG_HOT_Y, C.FANG_DEBRIS_BIG_W, C.FANG_DEBRIS_BIG_H)):
			effect_requested.emit("Effects_Explosion01", Vector2i(d["x"], d["y"]))
			for s: Array in C.FANG_DEBRIS_SPLIT:
				split.append(_make_debris(s[0], d["x"] + int(s[1]), d["y"] + int(s[2])))
			shake_ticks = C.FANG_SHAKE_TICKS
			sound_requested.emit(C.FANG_SOUND_BOOM)
			continue
		keep.append(d)
	_init_debris(level, split)
	debris = keep + split


## #2322 / #2323.
func _step_shake(level: Node) -> void:
	if shake_ticks == 0:
		shake = Vector2i.ZERO
		return
	shake_ticks -= 1
	var n: int = level.next_random(C.FANG_SHAKE_RAND) - C.FANG_SHAKE_OFFSET
	var o: int = level.next_random(C.FANG_SHAKE_RAND) - C.FANG_SHAKE_OFFSET
	shake = Vector2i(n, o)


# --- Control del jugador -------------------------------------------------------

func _lock(p: Player) -> void:
	if p == null or p.control_locked:
		return
	p.control_locked = true
	_locked[p.get_instance_id()] = p


## Devuelve el control solo si lo quitó este objeto.
func _unlock(p: Player) -> void:
	if p == null or not _locked.has(p.get_instance_id()):
		return
	_locked.erase(p.get_instance_id())
	if is_instance_valid(p):
		p.control_locked = false


func _unlock_all() -> void:
	for pid: int in _locked:
		var p: Variant = _locked[pid]
		if is_instance_valid(p):
			p.control_locked = false
	_locked = {}


## Player_MovementValues M = 0: estado normal (sin rodar ni cargar).
func _stand(p: Player) -> void:
	p.spindash = false
	p.spindash_counter = 0
	if p.grounded and p.rolling:
		p.reset_on_floor()
