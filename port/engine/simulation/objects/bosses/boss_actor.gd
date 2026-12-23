class_name BossActor
extends LevelObject
## Base común de los jefes con cuerpo Active 64 (EggmanBoss y FinalFallAct2Boss).
##
## Comparte lo que los dos repetían: las señales hacia la presentación, el
## estado de la huida del jefe derrotado ('Active object 12'), las ayudas de
## jugador y cámara, y el guarda de la reaparición. Cada jefe conserva sus
## eventos, su pelea y su música en su archivo.

const C = preload("res://engine/physics_constants.gd")

## Sample de Fusion que hay que reproducir una vez.
signal sound_requested(sample_name: String)
## Música: action es "channel_volume", "play", "stop" o "restore" (la pelea se
## reinicia: vuelve la música del nivel); value es el volumen cuando aplica.
signal music_requested(action: String, sample_name: String, value: int)
## Efecto visual de Fusion en (x, y).
signal effect_requested(effect_name: String, pos: Vector2i)

## Huida del jefe derrotado: hotspot de 'Active object 12'.
var escape_active := false
var escape_x := 0
var escape_y := 0
var _escape_units := 0
var _escape_speed := 0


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
