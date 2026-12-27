extends ZoneObject
## Nieve que cae (#361-#370): copos 'Snow' que nacen sobre la vista, bajan con
## vaivén, reaparecen al salir de ella y mueren bajo el agua. Es decoración: su
## azar es propio, así no mueve el del nivel.

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []

const HANDLE_SNOW := 1625
## Índice de capa del layout: "Level (High) Layer".
const LAYER_FRONT := 3

## {key, x, y, base_x, next_y, radius, angle, turn, fall, anim}.
var flakes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _age := 0
var _made := 0


func _init() -> void:
	_rng.seed = C.PP_SNOWFALL_SEED


## El layout no trae copos (el original destruye el de muestra, #361).
static func claim(_inert: Array, _params: Dictionary) -> Array:
	var snow := new()
	snow.object_name = "Snow"
	snow.id = -1
	return [snow]


func step(level: Node) -> void:
	var lv := level as Level
	_age += 1
	var view := Rect2i(Vector2i(lv.camera.cam_x, lv.camera.view_y()), lv.camera.screen_size())
	if _age % C.PP_SNOWFALL_EVERY_TICKS == 0 and flakes.size() < C.PP_SNOWFALL_MAX \
			and _player_above_water(lv):
		_add(view)
	for f: Dictionary in flakes:
		_move(f)
		_recycle(f, view)
	if lv.water_level != null:
		var water := lv.water_level.level_y
		flakes = flakes.filter(func(f: Dictionary) -> bool: return f["y"] <= water)


func _player_above_water(lv: Level) -> bool:
	return lv.players.any(func(p: Player) -> bool:
		return not p.dead and (lv.water_level == null
				or p.pixel_y() < lv.water_level.level_y + C.PP_SNOWFALL_WATER_MARGIN))


func _add(view: Rect2i) -> void:
	_made += 1
	var f := {"key": "snow%d_%d" % [get_instance_id(), _made]}
	f["base_x"] = view.position.x + _random(view.size.x)
	f["next_y"] = view.position.y - C.PP_SNOWFALL_SPAWN_ABOVE \
			+ _random(C.PP_SNOWFALL_SPAWN_SPREAD)
	f["x"] = f["base_x"]
	f["y"] = f["next_y"]
	_shuffle(f)
	flakes.append(f)


func _shuffle(f: Dictionary) -> void:
	f["radius"] = C.PP_SNOWFALL_RADIUS_BASE + _random(C.PP_SNOWFALL_RADIUS_RAND)
	f["angle"] = _random(360)
	f["turn"] = C.PP_SNOWFALL_TURN_BASE + _random(C.PP_SNOWFALL_TURN_RAND)
	f["anim"] = _random(C.PP_SNOWFALL_ANIMS)
	f["fall"] = C.PP_SNOWFALL_FALL_BASE + _random(C.PP_SNOWFALL_FALL_RAND)


func _move(f: Dictionary) -> void:
	f["angle"] = (f["angle"] + f["turn"]) % 360
	f["x"] = floori(f["base_x"] + cos(deg_to_rad(f["angle"])) * f["radius"])
	f["y"] = f["next_y"]
	f["next_y"] += f["fall"]


## Con cualquier ancho de pantalla: los bordes son los de la vista.
func _recycle(f: Dictionary, view: Rect2i) -> void:
	var out := C.PP_SNOWFALL_OUT_MARGIN
	var back := C.PP_SNOWFALL_BACK_MARGIN
	if f["x"] > view.end.x + out:
		_shuffle(f)
		f["base_x"] = view.position.x - back
	if f["x"] < view.position.x - out:
		_shuffle(f)
		f["base_x"] = view.end.x + back
	if f["y"] < view.position.y - out:
		_shuffle(f)
		f["next_y"] = view.end.y + back
		f["base_x"] = view.position.x + _random(view.size.x)
	if f["y"] > view.end.y + out:
		_shuffle(f)
		f["next_y"] = view.position.y - back
		f["base_x"] = view.position.x + _random(view.size.x)


## Entero en [0, limit - 1] (0 si limit <= 0), como Random() de Fusion.
func _random(limit: int) -> int:
	return 0 if limit <= 0 else int(_rng.randi() % limit)


## Sigue a la vista: la cámara no la descarga.
func mark_obj_gone(_camera_x: int, _view_width := 0) -> void:
	loaded = true


func reset_spawn() -> void:
	flakes.clear()
	_rng.seed = C.PP_SNOWFALL_SEED
	_age = 0


func layout_ids() -> Array:
	return []


func extra_handles() -> Array:
	return [HANDLE_SNOW]


func visible_parts() -> Array:
	return flakes.map(func(f: Dictionary) -> Dictionary:
		return {"key": f["key"], "handle": HANDLE_SNOW, "layer": LAYER_FRONT,
			"x": f["x"], "y": f["y"], "anim": f["anim"]})
