extends "res://levels/wood_works/common/objects/one_way_ground.gd"
## Tubos curvos (`tubeupleft`, `tubeupleft 2`/`3`). Guía:
## wood-works-objetos.md §11 (A2 #140-#145).
##
## Son invisibles: solo su máscara de píxeles. En el aire se atraviesan y en el
## suelo son terreno (celdas en la copia del mapa del nivel). Sobre ellos el
## jugador rueda en pendiente, o en llano si va deprisa; en llano y despacio se
## cuela. Un solo objeto lleva la bandera y el terreno de todos; los demás solo
## sacan su entrada de la lista de inertes. La bandera es por jugador y el
## terreno solo desaparece cuando todos lo atraviesan.

const TRIGGER_TYPES: Array[String] = []

## Dentro de los assets de la zona.
const CELLS_FILE := "collision/curved_tube_act2.json"
const CELLS_SCHEMA := 1
const CELLS_TOOL := "godot --headless --path port --script <repo>/tools/wood_works/build_curved_tube.gd"

## Piezas {id, image, origin, only_a}; solo las tiene el objeto principal.
var pieces: Array[Dictionary] = []
## Máscaras de todas las piezas, para el sensor de abajo.
var _sensor := RollTunnel.new()
## Último ángulo y gsp de quien va dentro (A564).
var _inside := {}


static func claim(inert: Array, _params: Dictionary) -> Array:
	var main: ZoneObject = null
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		var name := str(e["object"])
		if not C.CURVED_TUBE_SPECS.has(name):
			continue
		if main == null:
			main = new()
			main.id = int(e["id"])
			main.object_name = name
			main.kind = str(e["kind"])
			main.x = int(e["x"])
			main.y = int(e["y"])
			main.spawn_x = main.x
			main.spawn_y = main.y
			out.append(main)
		main.add_piece(int(e["id"]), name, Vector2i(int(e["x"]), int(e["y"])))
		inert.erase(e)
	return out


func add_piece(piece_id: int, piece_name: String, hotspot: Vector2i) -> void:
	var spec: Array = C.CURVED_TUBE_SPECS[piece_name]
	pieces.append({"id": piece_id, "image": int(spec[0]),
		"origin": hotspot + (spec[1] as Vector2i), "only_a": bool(spec[2])})


func gone_is_static() -> bool:
	return true


func mark_obj_gone(_camera_x: int, _view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	pass


func layout_ids() -> Array:
	return []


## A2 #145: todo el calificador 61 está oculto.
func visible_parts() -> Array:
	return []


func reset_spawn() -> void:
	super.reset_spawn()
	_inside.clear()


func step(level: Node) -> void:
	if _map != level.collision_map:
		_prepare(level as Level)
	var solid: bool = level.players.is_empty()
	for p: Player in level.players:
		_update_player(p)
		solid = solid or not is_through(p)
	if not _inside.is_empty():
		var active := {}
		for p: Player in level.players:
			active[p.get_instance_id()] = true
		for key: int in _inside.keys():
			if not active.has(key):
				_inside.erase(key)
	_apply_cells(solid)


## A2 #140-#144 y A564 (quien pierde velocidad dentro sigue pegado y rueda
## de vuelta en dirección contraria en vez de atravesar el tubo).
func _update_player(p: Player) -> void:
	var key := p.get_instance_id()
	if not p.grounded:
		if _inside.has(key) and p.move_lock > 0 and not (p.jumping or p.hurt or p.dead):
			var last: Vector2i = _inside[key]
			p.grounded = true
			p.ground_angle = last.x
			p.gsp = -signi(last.y) * C.SLOPE_REPEL_MIN_SPEED
			p.move_lock = 0
			_inside.erase(key)
			return
		_inside.erase(key)
		_set_through(p, true)
		return
	_set_through(p, false)
	_inside.erase(key)
	if p.dead or p.hurt or not _sensor.touches(RollTunnel.sensor_rect(p)):
		return
	if p.ground_angle == 0 and p.xsp <= C.CURVED_TUBE_ROLL_SPEED:
		_set_through(p, true)
		return
	_inside[key] = Vector2i(p.ground_angle, p.gsp)
	if not p.rolling and not p.spindash:
		PlayerRoll.start_rolling_on_surface(p)


## Carga las máscaras del sensor y pone las celdas ya calculadas sobre la copia
## propia del mapa (A568: calcularlas en marcha congelaba la entrada al acto).
func _prepare(level: Level) -> void:
	_map = own_map(level)
	_solid = false
	_cells.clear()
	_sensor = RollTunnel.new()
	for piece: Dictionary in pieces:
		var path := "%s/images/%d.png" % [level.zone.assets_dir, piece["image"]]
		_sensor.add_piece(piece["origin"], LevelDataCache.get_mask_image(path))
	_add_cells(level.zone.assets_dir.path_join(CELLS_FILE))


## Celdas de tools/wood_works/build_curved_tube.gd: la máscara de los tubos unida
## al terreno fijo.
func _add_cells(path: String) -> void:
	var data: Variant = LevelDataCache.get_json(path)
	if not data is Dictionary or int(data.get("schema_version", 0)) != CELLS_SCHEMA \
			or not data.get("tiles") is Array or not data.get("cells") is Array:
		push_error("curved_tube: falta %s o no es válido; créalo con %s" % [path, CELLS_TOOL])
		return
	var added := PackedInt32Array()
	for entry: Dictionary in data["tiles"]:
		var tile := TileCollision.new()
		tile.heights = PackedInt32Array(entry["heights"])
		tile.widths = PackedInt32Array(entry["widths"])
		tile.angle = int(entry["angle"])
		tile.widths_exact = false
		added.append(_map.add_tile(tile))
	# [capa, cx, cy, tile]
	for cell: Array in data["cells"]:
		var layer := int(cell[0])
		var cx := int(cell[1])
		var cy := int(cell[2])
		var indices := _map.cells_a if layer == LevelCollisionMap.Layer.A else _map.cells_b
		_cells.append([layer, cx, cy, added[int(cell[3])], indices[cy * _map.width_cells + cx]])
