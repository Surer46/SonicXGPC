extends ZoneObject
## A610 / A613: la ruta obligatoria hasta el Fang del Acto 2 de Peak Panic. Solo
## existe con el jefe (Knuckles). Hasta vencerlo:
## - una pared de hielo cierra el paso antes del jefe, y junto a ella falta un
##   trozo de suelo: se baja a la arena y se entra por la izquierda;
## - dos tablones ayudan a bajar (se quedan al vencer);
## - el hueco de la derecha de la arena no deja salir por abajo;
## - el resorte rojo de la arena no está;
## - el monitor que queda pegado a la pared no se ve ni se puede romper;
## - el túnel de abajo también está cerrado, y un resorte rojo bajo el pozo
##   izquierdo devuelve desde él.
## Al vencerlo, la pared se rompe y vuelven el suelo y el resorte de la arena.

## Copia propia del mapa de colisión, compartida con el terreno dinámico.
const OWN_GROUND := preload("res://levels/wood_works/common/objects/one_way_ground.gd")
## Puentecito: 'Active 70' / 'Active 71'.
const BRIDGES: Array[String] = ["Active 70", "Active 71"]
const LAYERS := [LevelCollisionMap.Layer.A, LevelCollisionMap.Layer.B]


## Resorte que, apagado, no choca (y su vista no lo dibuja). No se puede apartar:
## la vista fija la posición de un resorte al enlazarlo.
class GatedSpring:
	extends Spring

	func step(level: Node) -> void:
		if active:
			super.step(level)


## Monitor que, apagado, no se toca ni choca (y su vista no lo dibuja).
class GatedMonitor:
	extends Monitor

	func touchable() -> bool:
		return active and super.touchable()

	func step(level: Node) -> void:
		if active:
			super.step(level)


var closed := false
var return_spring: Spring = null
## Sube cada vez que cambia el decorado que pide la ruta (lo lee LevelDecor).
var decor_version := 0

var _boss: BossActor = null
var _bridges: Array = []
var _arena_spring: Spring = null
var _wall_monitor: Monitor = null
var _map: LevelCollisionMap = null
## Celdas que cambian al cerrar: [capa, cx, cy, índice abierto, índice cerrado].
var _cells: Array = []
## Celdas de los tablones: [capa, cx, cy, índice]; se ponen una vez y se quedan.
var _step_cells: Array = []
var _steps_placed := false


## Crea la ruta de `boss` y se queda con el puentecito, que sale de `objects`.
static func create(objects: Array, boss: BossActor) -> ZoneObject:
	var route: ZoneObject = load("res://levels/peak_panic/act_2/boss/fang_route.gd").new()
	route.call("_setup", objects, boss)
	return route


func _setup(objects: Array, boss: BossActor) -> void:
	_boss = boss
	id = boss.id
	object_name = "fang_route"
	kind = "platform"
	spawn_x = C.PP_FANG2_WALLS[0].position.x
	x = spawn_x
	for o: ZoneObject in objects.duplicate():
		if o.object_name in BRIDGES and C.PP_FANG2_BRIDGE_AREA.has_point(Vector2i(o.x, o.y)):
			_bridges.append(o)
			objects.erase(o)


func gone_is_static() -> bool:
	return true


## La simulación no se descarga: la pared y los resortes dependen solo de la pelea.
func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	update_near_view(camera_x, view_width)


func draw_range_x() -> Vector2i:
	return Vector2i(C.PP_FANG2_RETURN_SPRING.x, C.PP_FANG2_WALLS[1].end.x)


func layout_ids() -> Array:
	return _bridges.map(func(o: ZoneObject) -> int: return o.id)


func step(level: Node) -> void:
	var lv := level as Level
	_boot(lv)
	var want: bool = not _boss.wrecked and lv.players.any(
		func(p: Player) -> bool: return KnuxRock.is_knuckles(p))
	if want != closed:
		closed = want
		decor_version += 1
		_apply_cells()
		if not closed and _boss.defeat_ticks == C.PP_FANG2_DEFEAT_END:
			_break_wall(lv)
	if _arena_spring != null:
		_arena_spring.active = not closed
	if _wall_monitor != null:
		_wall_monitor.active = not closed
	return_spring.active = closed
	if closed:
		_hold_top(lv)
		_aim_return(lv)
	for bridge: ZoneObject in _bridges:
		bridge.step(level)


## Decorado que no se ve ahora, por su 'draw_order'.
func hidden_decor() -> Array:
	return C.PP_FANG2_HIDDEN_DECOR if closed else []


## Decorado propio de la ruta, como entradas "decor" del layout.
func added_decor() -> Array:
	var out: Array = []
	if closed:
		for piece: Array in C.PP_FANG2_HOLE_CAPS:
			out.append(_decor_entry(piece[0], piece[1], piece[2], piece[3]))
		for column: Array in C.PP_FANG2_ICE_COLUMNS:
			var at_y: int = column[1]
			while at_y >= column[2]:
				out.append(_decor_entry(C.PP_FANG2_ICE_IMAGE, column[0], at_y, column[3]))
				at_y -= C.PP_FANG2_ICE_STEP
	if _steps_placed:
		for piece: Array in C.PP_FANG2_STEP_DECOR:
			out.append(_decor_entry(piece[0], piece[1], piece[2], piece[3]))
	return out


static func _decor_entry(image: int, at_x: int, at_y: int, layer: int) -> Dictionary:
	return {"type": "Backdrop", "image": image, "x": at_x, "y": at_y, "layer": layer}


func _boot(level: Level) -> void:
	if return_spring != null:
		return
	for i in level.springs.size():
		var s: Spring = level.springs[i]
		if C.PP_FANG2_ARENA_SPRING_AREA.has_point(Vector2i(s.x, s.y)):
			_arena_spring = _gated(s.id, s.object_name, Vector2i(s.x, s.y), s.force)
			level.springs[i] = _arena_spring
	# Con el id del resorte de la arena, la vista lo dibuja con su mismo arte.
	return_spring = _gated(_arena_spring.id, "fang_return_spring",
		C.PP_FANG2_RETURN_SPRING, C.PP_FANG2_RETURN_FORCE)
	level.springs.append(return_spring)
	# El resorte añadido hace que la vista se vuelva a enlazar y tome el monitor.
	for i in level.monitors.size():
		var m: Monitor = level.monitors[i]
		if C.PP_FANG2_MONITOR_AREA.has_point(Vector2i(m.x, m.y)):
			_wall_monitor = _gated_monitor(m)
			level.monitors[i] = _wall_monitor
	_map = OWN_GROUND.own_map(level)
	var tile := TileCollision.new()
	tile.heights.resize(C.TILE_SIZE)
	tile.heights.fill(C.TILE_SIZE)
	tile.widths.resize(C.TILE_SIZE)
	tile.widths.fill(C.TILE_SIZE)
	tile.angle = TileCollision.FLAGGED_ANGLE
	var solid := _map.add_tile(tile)
	for wall: Rect2i in C.PP_FANG2_WALLS:
		_record(wall, solid)
	_record(C.PP_FANG2_BRIDGE_SEAL, solid)
	_record(C.PP_FANG2_HOLE, LevelCollisionMap.EMPTY)
	_record(C.PP_FANG2_UPPER_HOLE, LevelCollisionMap.EMPTY)
	_record_steps()


## Apunta las celdas de `area` que al cerrar pasan a `tile`.
func _record(area: Rect2i, tile: int) -> void:
	for cy in range(area.position.y >> C.TILE_SHIFT, area.end.y >> C.TILE_SHIFT):
		for cx in range(area.position.x >> C.TILE_SHIFT, area.end.x >> C.TILE_SHIFT):
			for layer: int in LAYERS:
				_cells.append([layer, cx, cy, _cell(layer, cx, cy), tile])


func _record_steps() -> void:
	var area := C.PP_FANG2_STEP_TEMPLATE
	for offset: Vector2i in C.PP_FANG2_STEP_OFFSETS:
		var shift := Vector2i(offset.x >> C.TILE_SHIFT, offset.y >> C.TILE_SHIFT)
		for cy in range(area.position.y >> C.TILE_SHIFT, area.end.y >> C.TILE_SHIFT):
			for cx in range(area.position.x >> C.TILE_SHIFT, area.end.x >> C.TILE_SHIFT):
				for layer: int in LAYERS:
					var tile := _cell(layer, cx, cy)
					if tile != LevelCollisionMap.EMPTY:
						_step_cells.append([layer, cx + shift.x, cy + shift.y, tile])


func _cell(layer: int, cx: int, cy: int) -> int:
	var cells := _map.cells_a if layer == LevelCollisionMap.Layer.A else _map.cells_b
	return cells[cy * _map.width_cells + cx]


## Resorte rojo hacia arriba que la ruta puede apagar.
static func _gated(p_id: int, p_name: String, at: Vector2i, p_force: int) -> Spring:
	var s := GatedSpring.new()
	s.id = p_id
	s.object_name = p_name
	s.kind = "spring"
	s.x = at.x
	s.y = at.y
	s.color = "red"
	s.dir = Spring.Dir.UP
	s.width_pixels = C.SPRING_V_WIDTH_PIXELS
	s.force = p_force
	return s


## Copia de `m` que la ruta puede apagar.
static func _gated_monitor(m: Monitor) -> Monitor:
	var out := GatedMonitor.new()
	for property: Dictionary in m.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out.set(property["name"], m.get(property["name"]))
	return out


func _apply_cells() -> void:
	for cell: Array in _cells:
		_map.set_cell(cell[0], cell[1], cell[2], cell[4] if closed else cell[3])
	if closed and not _steps_placed:
		_steps_placed = true
		for cell: Array in _step_cells:
			_map.set_cell(cell[0], cell[1], cell[2], cell[3])


## El resorte de vuelta lanza recto: con la carrera que traía, quien lo pisa
## daría contra el techo antes de subir por el pozo.
func _aim_return(level: Level) -> void:
	for p: Player in level.players:
		if p.spring_launched and p.ysp == return_spring.force \
				and absi(p.pixel_x() - return_spring.x) <= C.SPRING_V_D1:
			p.xsp = 0
			p.gsp = 0


## La pared llega al borde superior del mapa: trepando por ella se podría rodear
## por encima, así que ahí arriba nadie pasa de su cara.
func _hold_top(level: Level) -> void:
	var face: int = C.PP_FANG2_WALLS[0].position.x
	for p: Player in level.players:
		if p.pixel_y() < C.PP_FANG2_WALL_TOP_GUARD and p.pixel_x() >= face - p.width_radius \
				and p.pixel_x() < C.PP_FANG2_WALLS[0].end.x:
			p.x_sub = (face - p.width_radius - 1) << C.SUBPIXEL_SHIFT
			p.xsp = mini(p.xsp, 0)
			p.gsp = mini(p.gsp, 0)


func _break_wall(level: Level) -> void:
	for at: Vector2i in C.PP_FANG2_WALL_BLASTS:
		effect_requested.emit("Effects_Explosion01", at)
	request_sound(level, C.PP_FANG2_SOUND_BOOM)


func visible_parts() -> Array:
	if not near_view:
		return []
	var out: Array = []
	for bridge: ZoneObject in _bridges:
		out.append_array(bridge.visible_parts())
	return out
