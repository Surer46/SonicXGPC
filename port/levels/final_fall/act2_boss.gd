class_name FinalFallAct2Boss
extends LevelObject
## Jefe final del Acto 2 de Final Fall (bloque A157, frame 10).
##
## INCOMPLETO: solo está portada la llegada y la música (G208 #1876-#1878).
## Faltan la pelea (G209), los meteoritos (G210) y la derrota (#1937-#1946):
## sus eventos no están en el repositorio.
##
## Misma forma que EggmanBoss: datos + step(level), sin nodos. No reproduce
## audio: lo pide por señales. La cámara de la arena y el letrero son de ActEnd.

const C = preload("res://engine/physics_constants.gd")

## Sample de Fusion que hay que reproducir una vez.
@warning_ignore("unused_signal")
signal sound_requested(sample_name: String)
## Música: action es "channel_volume", "play" o "stop"; value es el volumen
## cuando aplica.
signal music_requested(action: String, sample_name: String, value: int)
## Efecto visual de Fusion en (x, y).
@warning_ignore("unused_signal")
signal effect_requested(effect_name: String, pos: Vector2i)

## Empezó la pelea (#1878).
var started := false
## El grupo 209 está activo (#1878). El fondo lo necesita (#1899).
var group_209_active := false
## Canal 32 (música del nivel) mientras se funde (#1876 / #1877).
var level_volume := C.FF2_BOSS_LEVEL_MUSIC_VOLUME


static func create(p_id: int, p_name: String, px: int, py: int) -> FinalFallAct2Boss:
	var e := FinalFallAct2Boss.new()
	e.id = p_id
	e.object_name = p_name
	e.kind = "enemy"
	e.x = px
	e.y = py
	e.spawn_x = px
	e.spawn_y = py
	return e


func step(level: Node) -> void:
	if not started:
		_step_arrival(level)


## Estado de la pelea, para comparar corridas tick a tick.
func snapshot() -> Array:
	return [started, group_209_active, level_volume, x, y]


## Estado recién cargado del layout.
func reset_fight() -> void:
	reset_spawn()
	started = false
	group_209_active = false
	level_volume = C.FF2_BOSS_LEVEL_MUSIC_VOLUME


## Reaparición de p: si no queda otro jugador vivo, se libera la cámara de la
## arena y la pelea vuelve al estado de carga.
func on_player_respawn(p: Player, level: Level) -> void:
	var end := level.act_end
	if end == null or not (started or end.boss_min_active or end.boss_lock_active):
		return
	for q: Player in level.players:
		if q != p and _alive(q):
			return
	end.reset_boss_camera(level.camera)
	if started:
		music_requested.emit("stop", C.FF2_BOSS_MUSIC, 0)
	reset_fight()


static func _alive(p: Player) -> bool:
	return p != null and is_instance_valid(p) and not p.dead and not p.gone


# --- Llegada (G208 #1876-#1878) -----------------------------------------------

func _step_arrival(level: Level) -> void:
	var end := level.act_end
	# #1878: cruzó el disparador min y no hay letrero ('Active 41' == 0).
	if end == null or not end.boss_min_active or end.signpost != null:
		return
	var alive: Array = level.players.filter(_alive)
	if alive.is_empty():
		return
	# #1876 / #1877: se funde la música del nivel; con Super suena otra.
	if level_volume > 0 and end.boss_b > 0:
		level_volume -= C.FF2_BOSS_MUSIC_FADE_STEP
		var theme := C.FF2_BOSS_MUSIC_LEVEL
		if alive.any(FangBoss.is_super):
			theme = C.FF2_BOSS_MUSIC_SUPER
		music_requested.emit("channel_volume", theme, level_volume)
	if level_volume > 0:
		return
	# #1878: con un jugador en el suelo.
	for p: Player in alive:
		if p.grounded:
			_start(alive.any(FangBoss.is_super))
			return


func _start(super_theme: bool) -> void:
	started = true
	group_209_active = true
	var theme := C.FF2_BOSS_MUSIC_SUPER if super_theme else C.FF2_BOSS_MUSIC_LEVEL
	music_requested.emit("stop", theme, 0)
	music_requested.emit("play", C.FF2_BOSS_MUSIC, C.FF2_BOSS_MUSIC_VOLUME)
