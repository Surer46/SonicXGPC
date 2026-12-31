extends ZoneObject
## Tabla de nieve. Acto 2: un jinete (Rider) que monta a Sonic y lleva la estela
## y la tabla despedida, las rampas de truco (Ramp) y los obstáculos (Obstacle).
## Acto 1: la escena de la tabla que cae y se clava (Drop). Lo que cambia en el
## jugador está en PlayerBoard.

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []

const RAMP_BEHAVIOR := "snowboard_trick_ramp"
## Active 20 también es la esfera del jefe del Acto 1: se distingue por su tipo.
const OBSTACLE_HAZARD := "snowboard_obstacle"
const DROP_BEHAVIOR := "snowboard_drop"
const EMBEDDED_BEHAVIOR := "embedded_snowboard"

const SOUND_CRASH := "Impact1"
const SOUND_FALLING := "Something is falling"
const SOUND_STUCK := "S3K_6B"
const MUSIC := "Snowboard"

## 'snowtrail' y el 'Active 19' del Acto 2 (el 1375 es el del Acto 1).
const HANDLE_TRAIL := 1697
const HANDLE_THROWN := 1584
## Índice de capa del layout: "Level (MiddleFront) Layer".
const LAYER_BEHIND_PLAYER := 2


## Sustituye a SnowValues, que no está en el layout.
class Rider:
	extends ZoneObject
	## {key, x, y, fade}: estela, de la más vieja a la más nueva.
	var trail: Array[Dictionary] = []
	## {key, x, y_sub, ysp, angle}: tablas despedidas.
	var thrown: Array[Dictionary] = []
	## Cuántas marcas y tablas se han creado: da la clave de dibujo de cada una.
	var _made := 0
	var _music_on := false
	## Ticks desde que nadie va en la tabla con la música puesta.
	var _fade_ticks := 0

	func step(level: Node) -> void:
		var lv := level as Level
		for p: Player in lv.players:
			if p.board.dropped:
				p.board.dropped = false
				_throw(lv, p)
			_leave_trail(p)
		_step_trail()
		_step_thrown(lv)
		_step_music(lv)

	## #281: Sonic aparece ya montado, y con él la música.
	func on_player_placed(level: Node, placed: Node) -> void:
		var p := placed as Player
		if p.character_id == C.CHARACTER_SONIC and p.pixel_x() < C.PP_SNOW_START_MAX_X:
			p.board.mount(p)
		var lv := level as Level
		if _anyone_riding(lv):
			_start_music(lv)
		elif _music_on:
			_stop_music()

	func announce_music() -> void:
		if _music_on:
			music_requested.emit("replace", MUSIC, _music_volume())

	## #2204: suena mientras alguien va en la tabla; no empieza con la cámara de
	## jefe. #305, #306: sin nadie encima se apaga y vuelve la del nivel.
	func _step_music(lv: Level) -> void:
		if _anyone_riding(lv):
			_start_music(lv)
		elif _music_on:
			_fade_ticks += 1
			if _fade_ticks >= C.PP_SNOW_MUSIC_OFF_TICKS:
				_stop_music()
			else:
				music_requested.emit("channel_volume", MUSIC, _music_volume())

	func _anyone_riding(lv: Level) -> bool:
		return lv.players.any(func(p: Player) -> bool: return p.board.riding and not p.dead)

	func _start_music(lv: Level) -> void:
		if (not _music_on or _fade_ticks > 0) and not _boss_camera(lv):
			_music_on = true
			_fade_ticks = 0
			music_requested.emit("replace", MUSIC, _music_volume())

	func _music_volume() -> int:
		return maxi(0, C.PP_SNOW_MUSIC_VOLUME - C.PP_SNOW_MUSIC_FADE_STEP * _fade_ticks)

	func _boss_camera(lv: Level) -> bool:
		return (lv.act_end != null and lv.act_end.boss_min_active) \
				or lv.bosses.any(func(b: BossActor) -> bool: return b.confines_players())

	func _stop_music() -> void:
		_music_on = false
		_fade_ticks = 0
		music_requested.emit("restore", MUSIC, 0)

	func preload_track() -> String:
		return MUSIC

	func _leave_trail(p: Player) -> void:
		if p.board.riding and p.grounded and p.ground_angle == 0 \
				and p.gsp > C.PP_SNOW_TRAIL_MIN_SPEED:
			trail.append({"key": _next_key(), "x": p.pixel_x(),
				"y": p.pixel_y() + p.height_radius + C.PP_SNOW_TRAIL_BELOW_FEET,
				"fade": C.PP_SNOW_TRAIL_FADE_START})

	func _step_trail() -> void:
		for t: Dictionary in trail:
			t["fade"] += C.PP_SNOW_TRAIL_FADE_STEP
		while not trail.is_empty() and trail[0]["fade"] >= C.PP_SNOW_TRAIL_FADE_END:
			trail.pop_front()

	func _throw(lv: Level, p: Player) -> void:
		var speed := C.PP_SNOW_THROWN_SPEED_BASE + lv.next_random(C.PP_SNOW_THROWN_SPEED_RAND)
		thrown.append({"key": _next_key(), "x": p.pixel_x(), "angle": 0,
			"ysp": -(speed << C.SUBPIXEL_SHIFT),
			"y_sub": p.y_sub + ((p.height_radius + C.PP_SNOW_TRAIL_BELOW_FEET) << C.SUBPIXEL_SHIFT)})

	func _step_thrown(lv: Level) -> void:
		var bottom := lv.camera.view_y() + lv.camera.screen_size().y + C.PP_SNOW_THROWN_MARGIN
		for t: Dictionary in thrown:
			t["y_sub"] += t["ysp"]
			t["ysp"] += C.PP_SNOW_THROWN_GRAVITY
			t["angle"] = (t["angle"] + C.PP_SNOW_THROWN_SPIN_DEG) % 360
		thrown = thrown.filter(func(t: Dictionary) -> bool:
			return t["ysp"] < 0 or (t["y_sub"] >> C.SUBPIXEL_SHIFT) <= bottom)

	func gone_is_static() -> bool:
		return true

	## Sigue al jugador: la cámara no lo descarga.
	func mark_obj_gone(_camera_x: int, _view_width := 0) -> void:
		loaded = true

	func _next_key() -> String:
		_made += 1
		return "board%d_%d" % [get_instance_id(), _made]

	## La música la decide on_player_placed, que viene después: cortarla aquí
	## dejaría asomar la del acto.
	func reset_spawn() -> void:
		trail.clear()
		thrown.clear()

	func layout_ids() -> Array:
		return []

	func extra_handles() -> Array:
		return [HANDLE_TRAIL, HANDLE_THROWN]

	func visible_parts() -> Array:
		var out: Array = []
		for t: Dictionary in trail:
			out.append({"key": t["key"], "handle": HANDLE_TRAIL, "layer": LAYER_BEHIND_PLAYER,
				"x": t["x"], "y": t["y"],
				"alpha": 1.0 - float(t["fade"]) / C.PP_SNOW_TRAIL_FADE_END})
		for t: Dictionary in thrown:
			out.append({"key": t["key"], "handle": HANDLE_THROWN, "layer": LAYER_BEHIND_PLAYER,
				"x": t["x"], "y": t["y_sub"] >> C.SUBPIXEL_SHIFT, "angle": t["angle"]})
		return out


## Objeto invisible: solo se toca.
class Marker:
	extends ZoneObject

	func gone_is_static() -> bool:
		return true

	func layout_ids() -> Array:
		return []

	func visible_parts() -> Array:
		return []


class Ramp:
	extends Marker

	func step(level: Node) -> void:
		var area := Rect2i(x, y, C.PP_SNOW_RAMP_SIZE, C.PP_SNOW_RAMP_SIZE)
		for p: Player in (level as Level).players:
			if p.board.riding and p.last_input.jump_pressed and area.intersects(Rect2i(
					p.pixel_x() - p.width_radius, p.pixel_y() - p.height_radius,
					p.width_radius * 2, p.height_radius * 2)):
				p.board.start_trick(p)


class Obstacle:
	extends Marker

	## De frente: lo toca la mitad delantera del jugador.
	func step(level: Node) -> void:
		var area := Rect2i(x - C.PP_SNOW_OBSTACLE_HALF_W, y - C.PP_SNOW_OBSTACLE_HALF_H,
				C.PP_SNOW_OBSTACLE_HALF_W * 2, C.PP_SNOW_OBSTACLE_HALF_H * 2)
		for p: Player in (level as Level).players:
			if p.board.riding and area.intersects(Rect2i(p.pixel_x(),
					p.pixel_y() - p.height_radius, p.width_radius + 1, p.height_radius * 2)):
				p.board.fall(p, SOUND_CRASH)


## #35-#38: tras el jefe, con Sonic, la tabla cae y queda clavada. La pieza que
## se dibuja es Embedded Snowboard, también mientras cae (el objeto Snowboard
## está fuera del mapa y el layout no lo entrega).
class Drop:
	extends ZoneObject
	enum State { WAITING, FALLING, STUCK }
	var state := State.WAITING
	var target := Vector2i.ZERO
	var _ysp := 0
	var _y_sub := 0

	func step(level: Node) -> void:
		var lv := level as Level
		match state:
			State.WAITING:
				if lv.character_id == C.CHARACTER_SONIC and _boss_beaten(lv):
					state = State.FALLING
					_y_sub = y << C.SUBPIXEL_SHIFT
					request_sound(lv, SOUND_FALLING)
			State.FALLING:
				_y_sub += _ysp
				_ysp += C.PP_SNOW_DROP_GRAVITY
				y = _y_sub >> C.SUBPIXEL_SHIFT
				if y >= target.y - C.PP_SNOW_DROP_LAND_ABOVE:
					state = State.STUCK
					x = target.x
					y = target.y
					request_sound(lv, SOUND_STUCK)

	func _boss_beaten(lv: Level) -> bool:
		return lv.bosses.any(func(b: BossActor) -> bool: return b.ends_act() and b.is_defeated())

	func gone_is_static() -> bool:
		return true

	func mark_obj_gone(_camera_x: int, _view_width := 0) -> void:
		loaded = true

	func reset_spawn() -> void:
		x = spawn_x
		y = spawn_y
		state = State.WAITING
		_ysp = 0

	func visible_parts() -> Array:
		return [{"key": get_instance_id(), "id": id, "x": x, "y": y,
			"shown": state != State.WAITING}]


## Crea los objetos de este tipo que haya en `inert` y los quita de la lista.
static func claim(inert: Array, params: Dictionary) -> Array:
	var out: Array = []
	var drop_from := {}
	var embedded := {}
	for e: Dictionary in inert.duplicate():
		var data: Dictionary = params.get(e["id"], {})
		var behavior := str(data.get("behavior", ""))
		var item: ZoneObject = null
		if behavior == RAMP_BEHAVIOR:
			item = Ramp.new()
		elif str(data.get("hazard_type", "")) == OBSTACLE_HAZARD:
			item = Obstacle.new()
		elif behavior == DROP_BEHAVIOR:
			drop_from = e
		elif behavior == EMBEDDED_BEHAVIOR:
			embedded = e
		if item != null:
			_place(item, e)
			out.append(item)
			inert.erase(e)
	if not out.is_empty():
		var rider := Rider.new()
		rider.object_name = "SnowValues"
		rider.id = -1
		out.append(rider)
	if not drop_from.is_empty() and not embedded.is_empty():
		var drop := Drop.new()
		_place(drop, drop_from)
		drop.id = int(embedded["id"])
		drop.target = Vector2i(int(embedded["x"]), int(embedded["y"]))
		inert.erase(drop_from)
		inert.erase(embedded)
		out.append(drop)
	return out


static func _place(item: ZoneObject, e: Dictionary) -> void:
	item.id = int(e["id"])
	item.object_name = str(e["object"])
	item.x = int(e["x"])
	item.y = int(e["y"])
	item.spawn_x = item.x
	item.spawn_y = item.y
