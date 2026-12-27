class_name BossActor
extends LevelObject
## Interfaz común de los jefes. Los crea cada acto (ZoneRules.create_bosses) y el
## motor (nivel, música, dibujo y efectos) los trata solo por lo que se declara
## aquí, sin preguntar por clase ni por nombre.
##
## Reúne además lo que varios jefes repiten: las señales hacia la presentación,
## la huida del jefe derrotado ('Active object 12'), las ayudas de jugador y
## cámara, y el guarda de la reaparición. Las reglas de golpes y rebotes están en
## BossCombat.

const C = preload("res://engine/physics_constants.gd")

## Direcciones de Fusion de las piezas que se dibujan.
const DIR_RIGHT := 0
const DIR_LEFT := 16

## Sample de Fusion que hay que reproducir una vez.
signal sound_requested(sample_name: String)
## Sample que hay que cortar.
signal sound_stopped(sample_name: String)
## Música: action es "channel_volume" (música del nivel), "play", "pause",
## "resume", "stop", "sample_volume" o "restore" (la pelea se reinicia: vuelve la
## música del nivel); value es el volumen cuando aplica.
signal music_requested(action: String, sample_name: String, value: int)
## Efecto visual de Fusion en (x, y).
signal effect_requested(effect_name: String, pos: Vector2i)

## 'Boss Destroy' (destello de la derrota) en pantalla.
var flash_on := false
## Huida del jefe derrotado: hotspot del objeto que huye.
var escape_active := false
var escape_x := 0
var escape_y := 0
var _escape_units := 0
var _escape_speed := 0
## A439: ticks que faltan para rechazar otro golpe mientras el jefe se presenta. Va
## aparte de la invulnerabilidad de cada jefe: la pelea empieza sin ella.
var reject_wait := 0


# --- Interfaz -----------------------------------------------------------------

## true = el nivel lo avanza tras las plataformas de arena, antes de los relojes
## de acto y los Lamp Post; false = tras los anillos gigantes, antes de ActEnd.
func steps_early() -> bool:
	return false


## Reaparición de p, antes de fijar sus límites.
func on_player_respawn(_p: Player, _level: Level) -> void:
	pass


## El jugador p sale del nivel.
func on_player_removed(_p: Player) -> void:
	pass


## El nivel se descarga: soltar jugadores y cámara.
func release(_camera: PixelCamera) -> void:
	pass


## true si su derrota termina el acto (la música calla hasta 'zoneend').
func ends_act() -> bool:
	return true


## true mientras su pelea tiene la cámara fija: el nivel no deja que los
## jugadores salgan de la vista (A360).
func confines_players() -> bool:
	return false


## true si su arena tiene varios suelos: la vista sigue al jugador en vertical en
## vez de quedarse en el suelo de la arena.
func camera_follows_player() -> bool:
	return false


## true ya derrotado.
func is_defeated() -> bool:
	return false


## true si ya fue vencido y pos queda más adelante que su pelea: al volver a pos
## con el acto recargado no debe aparecer otra vez (A355).
func is_beaten_behind(_pos: Vector2i, _level: Level) -> bool:
	return false


## El acto se recargó y este jefe ya estaba vencido.
func mark_beaten() -> void:
	pass


## true si al cortar su música sin haberlo vencido vuelve la del nivel a su
## volumen (deshace el fundido).
func restores_level_music_on_stop() -> bool:
	return false


## Pista de su pelea, para precargarla.
func preload_track() -> String:
	return ""


## Desplazamiento de la sacudida de pantalla en este tick (solo dibujo).
func shake_offset() -> Vector2i:
	return Vector2i.ZERO


## Ids del layout que hay que tener cargados al montar la vista.
func layout_ids() -> Array:
	return []


## params.part / enemy_type / hazard_type de las piezas del layout que dibuja,
## para cargarlas al montar la vista.
func layout_parts() -> Array:
	return []


## Lo que se dibuja, de atrás hacia delante: {key (del sprite), id (del layout)
## o part (todos los del layout con ese params), x, y (hotspot), y opcionales
## shown (true), anim (0), direction (DIR_*), front (false; true = pasa delante
## de lo dibujado antes)}.
func visible_parts() -> Array:
	return []


## Elementos propios que copian los efectos: {item (identidad), handle,
## direction, x, y, y opcionales anim, age (ticks; anima), z, angle (grados,
## sentido antihorario de Fusion)}.
func effect_mirrors() -> Array:
	return []


# --- Ayudas -------------------------------------------------------------------

static func _alive(p: Player) -> bool:
	return p != null and is_instance_valid(p) and not p.dead and not p.gone


static func _view(level: Level) -> Rect2i:
	var cam := level.camera
	return Rect2i(Vector2i(cam.cam_x, cam.cam_y), cam.screen_size())


## Guarda común de la reaparición: solo actúa para el último jugador vivo y
## libera la cámara de la arena. Devuelve true si el jefe debe decidir después
## si reinicia la pelea.
static func respawn_starts(p: Player, level: Level, started: bool) -> bool:
	var end := level.act_end
	if end == null or not (started or end.boss_min_active or end.boss_lock_active):
		return false
	for q: Player in level.players:
		if q != p and _alive(q):
			return false
	end.reset_boss_camera(level.camera)
	return true


## Decisión de Zuy (A439): en la pelea (fighting) un golpe quita vida y antes de
## ella solo rebota y suena. true si un jefe con `hits` de vida admite otro ahora,
## según la espera que toca: `invuln` en la pelea, reject_wait antes.
func _takes_strikes(hits: int, invuln: int, fighting: bool) -> bool:
	return hits > 0 and (invuln if fighting else reject_wait) == 0


## Avanza la espera del rechazo; al empezar la pelea queda a cero.
func _step_reject_wait(fighting: bool) -> void:
	reject_wait = 0 if fighting else maxi(reject_wait - 1, 0)


## #1901 / #1902 / #1968 / #1969: el jefe derrotado huye hacia la derecha.
func _step_escape(level: Level) -> void:
	if not escape_active:
		return
	escape_x = floori(float(_escape_units) / C.EGGMAN_X_UNIT)
	escape_y -= C.EGGMAN_ESCAPE_RISE
	_escape_units += _escape_speed
	if _escape_speed < C.EGGMAN_ESCAPE_MAX:
		_escape_speed += C.EGGMAN_ESCAPE_ACCEL
	var cam := level.camera
	if cam != null and escape_x > cam.cam_x + cam.screen_size().x + C.EGGMAN_ESCAPE_MARGIN:
		escape_active = false
