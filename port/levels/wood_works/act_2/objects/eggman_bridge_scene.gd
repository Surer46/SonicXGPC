extends "res://levels/wood_works/common/objects/one_way_ground.gd"
## Escena de Eggman que rompe el puente (Acto 2, A2 #304-#321, A562). Reclama el
## disparador `cutscebe`, la nave (`eggman chase big`), su doble quieto
## (`Active 8`) y los trozos de puente `Active 18`.
##
## Hasta romperse, el puente son celdas del mapa de colisión (copia propia de la
## base). La escena solo la activa y la sufre el primer jugador del nivel.

const TRIGGER_TYPES: Array[String] = []
const TRIGGER_NAME := "cutscebe"
const SHIP_NAME := "eggman chase big"
const STANDIN_NAME := "Active 8"
const PIECE_NAME := "Active 18"

var active_scene := false
## Ya se vio (o quedó atrás de un punto de control): no se repite.
var done := false
var broken := false
## Contador A de la escena.
var ticks := 0

var _ship_id := -1
var _standin_id := -1
var _ship_home := Vector2i.ZERO
var _standin_home := Vector2i.ZERO
var ship := Vector2i.ZERO
var _ship_vy := 0
## Trozos: {id, x, y, home_y, a, b, angle, key}; a y b en décimas.
var pieces: Array[Dictionary] = []

var _leader: Player = null
## Jugador al que la escena tiene sin control, o null.
var _held: Player = null


static func claim(inert: Array, params: Dictionary) -> Array:
	var o: ZoneObject = null
	for e: Dictionary in inert:
		var p: Dictionary = params.get(int(e["id"]), {})
		if str(e["object"]) == TRIGGER_NAME and str(p.get("trigger_type", "")) == "cutscene_eggman":
			o = new()
			o.id = int(e["id"])
			o.object_name = TRIGGER_NAME
			o.kind = str(e["kind"])
			o.x = int(e["x"])
			o.y = int(e["y"])
			o.spawn_x = o.x
			o.spawn_y = o.y
			break
	if o == null:
		return []
	var keep: Array = []
	for e: Dictionary in inert:
		var name := str(e["object"])
		var id := int(e["id"])
		var at := Vector2i(int(e["x"]), int(e["y"]))
		if name == SHIP_NAME:
			o._ship_id = id
			o._ship_home = at
		elif name == STANDIN_NAME:
			o._standin_id = id
			o._standin_home = at
		elif name == PIECE_NAME:
			o.pieces.append({"id": id, "x": at.x, "y": at.y, "home_y": at.y,
				"a": 0, "b": 0, "angle": 0, "key": "bridge_piece_%d" % id})
		elif id != o.id:
			keep.append(e)
	inert.assign(keep)
	o.reset_spawn()
	return [o]


## La escena no se descarga ni se reinicia al alejarse la cámara.
func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	update_near_view(camera_x, view_width)


func draw_range_x() -> Vector2i:
	if pieces.is_empty():
		return Vector2i(spawn_x, spawn_x)
	return Vector2i(int(pieces[0]["x"]), int(pieces[-1]["x"]) + C.EGG_BRIDGE_PIECE_SIZE.x)


func layout_ids() -> Array:
	var out: Array = [_ship_id, _standin_id]
	for piece: Dictionary in pieces:
		out.append(piece["id"])
	return out


func reset_spawn() -> void:
	super.reset_spawn()
	_release()
	active_scene = false
	done = false
	broken = false
	ticks = 0
	ship = _ship_home
	_ship_vy = 0
	for piece: Dictionary in pieces:
		piece["y"] = piece["home_y"]
		piece["angle"] = 0
	if _map != null:
		_apply_cells(true)


## Quien reaparece pasado el disparador encuentra el puente ya roto.
func on_player_placed(level: Node, player: Node) -> void:
	if (player as Player).pixel_x() > x + C.EGG_BRIDGE_TRIGGER_SIZE.x:
		done = true
		broken = true
	_apply_bridge(level)


func step(level: Node) -> void:
	_apply_bridge(level)
	var lv := level as Level
	if not is_instance_valid(_leader) and not lv.players.is_empty():
		_leader = lv.players[0]
	if not done and not active_scene:
		_try_start()
	if active_scene:
		_step_scene(lv)
	if broken:
		_step_debris(lv)


func _try_start() -> void:
	var p := _leader
	if p == null or p.dead or p.drowning:
		return
	if not LevelTriggers.character_sensor_box(p).intersects(
			Rect2i(Vector2i(x, y), C.EGG_BRIDGE_TRIGGER_SIZE)):
		return
	active_scene = true
	ticks = 0
	_held = p
	p.control_locked = true
	p.spindash = false
	p.character.cancel()


## #305-#319 en el orden de los eventos.
func _step_scene(level: Level) -> void:
	var p := _held
	if not is_instance_valid(p) or p.dead or p.drowning:
		_release()
		active_scene = false
		return
	p.control_locked = true
	p.invulnerable_time = C.EGG_BRIDGE_SHIELD_TICKS
	if ticks < C.EGG_BRIDGE_BRAKE_END:
		_brake(p)
	ticks += 1
	# Las posiciones de Fusion son enteras: se redondea hacia abajo cada tick.
	ship.y = floori((ship.y * 10 + _ship_vy) / 10.0)
	if ticks == 1:
		ship.x = p.pixel_x() + C.EGG_BRIDGE_SHIP_DX
	_step_ship_speed()
	if ticks > C.EGG_BRIDGE_BREAK_AFTER and not broken:
		_break_bridge(level)
	if ticks == C.EGG_BRIDGE_HALT:
		level.sound_requested.emit(C.EGG_BRIDGE_FALL_SOUND)
	if ticks > C.EGG_BRIDGE_FALL_AFTER and ticks < C.EGG_BRIDGE_FALL_END:
		_make_fall(p)
	if ticks > C.EGG_BRIDGE_END:
		active_scene = false
		done = true
		p.invulnerable_time = 0
		_release()


func _step_ship_speed() -> void:
	if ticks > C.EGG_BRIDGE_LIFT_AFTER and ticks <= C.EGG_BRIDGE_LIFT_END:
		_ship_vy = C.EGG_BRIDGE_LIFT_VY
	if ticks < C.EGG_BRIDGE_GRAVITY_END and _ship_vy < 0:
		_ship_vy += C.EGG_BRIDGE_GRAVITY
	if ticks > C.EGG_BRIDGE_DROP_AFTER and ticks < C.EGG_BRIDGE_DROP_END:
		_ship_vy = C.EGG_BRIDGE_DROP_VY
	if ticks == C.EGG_BRIDGE_HALT:
		_ship_vy = 0
	if ticks > C.EGG_BRIDGE_END:
		_ship_vy = C.EGG_BRIDGE_LIFT_VY


static func _brake(p: Player) -> void:
	var speed := p.gsp if p.grounded else p.xsp
	var amount := C.EGG_BRIDGE_BRAKE_FAST if absi(speed) > C.EGG_BRIDGE_BRAKE_THRESHOLD \
			else C.EGG_BRIDGE_BRAKE_SLOW
	speed = signi(speed) * maxi(absi(speed) - amount, 0)
	if p.grounded:
		p.gsp = speed
	else:
		p.xsp = speed


## #315 y #319: velocidad hacia delante y la pose de caída (estado Y = 9).
static func _make_fall(p: Player) -> void:
	if p.grounded:
		p.gsp = C.EGG_BRIDGE_FALL_SPEED
	else:
		p.xsp = C.EGG_BRIDGE_FALL_SPEED
	p.board.pose = PlayerBoard.POSE_FALL


func _release() -> void:
	if is_instance_valid(_held):
		_held.control_locked = false
	_held = null


## #320: cada trozo salta con su velocidad; todos dejan de sostener a la vez.
func _break_bridge(level: Level) -> void:
	broken = true
	for piece: Dictionary in pieces:
		piece["a"] = int(piece["y"]) * 10
		piece["b"] = -(level.next_random(C.EGG_BRIDGE_DEBRIS_VY_RAND) + C.EGG_BRIDGE_DEBRIS_VY_MIN) * 10
		piece["angle"] = level.next_random(C.EGG_BRIDGE_DEBRIS_ANGLE_RAND) \
				- C.EGG_BRIDGE_DEBRIS_ANGLE_HALF
	level.sound_requested.emit(C.EGG_BRIDGE_BREAK_SOUND)
	_apply_bridge(level)


## #321. Los trozos que ya salieron del mapa no se siguen calculando; los de un
## puente roto antes de reaparecer (b = 0) no llegaron a saltar.
func _step_debris(level: Level) -> void:
	var bottom := level.collision_map.height_px
	for piece: Dictionary in pieces:
		if int(piece["b"]) == 0 and int(piece["a"]) == 0 or int(piece["y"]) > bottom:
			continue
		piece["y"] = floori(int(piece["a"]) / 10.0)
		piece["b"] = int(piece["b"]) + C.EGG_BRIDGE_DEBRIS_GRAVITY
		piece["a"] = int(piece["a"]) + int(piece["b"])


func _apply_bridge(level: Node) -> void:
	if level.collision_map == null:
		return
	if _map != level.collision_map:
		_map = own_map(level)
		_build_cells()
		_solid = false
	_apply_cells(not broken)


## Celdas de una sola cara bajo los trozos, sumadas al terreno fijo que ya haya.
func _build_cells() -> void:
	_cells.clear()
	if pieces.is_empty():
		return
	var span := draw_range_x()
	var top := int(pieces[0]["home_y"])
	var bottom := top + C.EGG_BRIDGE_PIECE_SIZE.y
	for cx in range(span.x >> C.TILE_SHIFT, ((span.y - 1) >> C.TILE_SHIFT) + 1):
		for cy in range(top >> C.TILE_SHIFT, bottom >> C.TILE_SHIFT):
			for layer: int in [LevelCollisionMap.Layer.A, LevelCollisionMap.Layer.B]:
				var old := _map.get_cell(layer, cx, cy)
				var index := (_map.cells_a if layer == LevelCollisionMap.Layer.A \
						else _map.cells_b)[cy * _map.width_cells + cx]
				_cells.append([layer, cx, cy, _map.add_tile(_tile_at(cx, cy, span, top, old)), index])


func _tile_at(cx: int, cy: int, span: Vector2i, top: int, old: TileCollision) -> TileCollision:
	var tile := TileCollision.new()
	tile.solidity = TileCollision.Solidity.TOP_ONLY
	tile.widths_exact = false
	if old != null:
		tile.heights = old.heights.duplicate()
		tile.widths = old.widths.duplicate()
		tile.angle = old.angle
		tile.solidity = old.solidity
	var height := clampi((cy + 1) * C.TILE_SIZE - top, 0, C.TILE_SIZE)
	for col in C.TILE_SIZE:
		var wx := cx * C.TILE_SIZE + col
		if wx >= span.x and wx < span.y and height > tile.heights[col]:
			tile.heights[col] = height
			tile.angle = 0
	return tile


func visible_parts() -> Array:
	var out: Array = []
	if not near_view:
		return out
	var started := active_scene or ticks > 0
	# Doble quieto hasta que empieza; desde entonces, la nave que se mueve.
	out.append({"key": _standin_id, "id": _standin_id, "x": _standin_home.x,
		"y": _standin_home.y, "shown": not started and not broken})
	out.append({"key": _ship_id, "id": _ship_id, "x": ship.x, "y": ship.y,
		"shown": started, "front": ticks > C.EGG_BRIDGE_FRONT_AFTER})
	# Roto antes de reaparecer: los trozos no llegaron a saltar y no se ven.
	var gone := broken and ticks == 0
	for piece: Dictionary in pieces:
		out.append({"key": piece["key"], "id": piece["id"], "x": piece["x"], "y": piece["y"],
			"shown": not gone, "anim": 0, "direction": DIR_RIGHT, "angle": piece["angle"]})
	return out
