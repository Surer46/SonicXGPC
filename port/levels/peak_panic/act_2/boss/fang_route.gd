extends ZoneObject
## A610: la ruta obligatoria hasta el Fang del Acto 2 de Peak Panic. Solo existe con
## el jefe (Knuckles). Hasta vencerlo:
## - una pared de bloques de hielo cierra los tres pasos a la derecha del jefe;
## - el puentecito del hueco no está, así que el camino principal cae a la arena;
## - el resorte rojo de la arena no está;
## - un resorte rojo bajo el pozo izquierdo devuelve desde el túnel de abajo.
## Al vencerlo, la pared se rompe y vuelven el puentecito y el resorte de la arena.

## Copia propia del mapa de colisión, compartida con el terreno dinámico.
const OWN_GROUND := preload("res://levels/wood_works/common/objects/one_way_ground.gd")
## Puentecito: 'Active 70' / 'Active 71'.
const BRIDGES: Array[String] = ["Active 70", "Active 71"]
## 'freezeblock', el bloque de hielo del Icer.
const BLOCK_HANDLE := 1482
const LAYERS := [LevelCollisionMap.Layer.A, LevelCollisionMap.Layer.B]


## Resorte que, apagado, no choca (y su vista no lo dibuja). No se puede apartar:
## la vista fija la posición de un resorte al enlazarlo.
class GatedSpring:
	extends Spring

	func step(level: Node) -> void:
		if active:
			super.step(level)


var closed := false
var return_spring: Spring = null

var _boss: BossActor = null
var _bridges: Array = []
var _arena_spring: Spring = null
var _map: LevelCollisionMap = null
## Celdas de la pared: [capa, cx, cy, índice original].
var _cells: Array = []
var _solid_tile := 0
var _view := Rect2i()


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
	return Vector2i(C.PP_FANG2_RETURN_SPRING.x, C.PP_FANG2_WALLS[0].end.x)


func layout_ids() -> Array:
	return _bridges.map(func(o: ZoneObject) -> int: return o.id)


func extra_handles() -> Array:
	return [BLOCK_HANDLE]


func step(level: Node) -> void:
	var lv := level as Level
	_boot(lv)
	_view = Rect2i(Vector2i(lv.camera.cam_x, lv.camera.view_y()), lv.camera.screen_size())
	var want: bool = not _boss.wrecked and lv.players.any(
		func(p: Player) -> bool: return KnuxRock.is_knuckles(p))
	if want != closed:
		closed = want
		_apply_wall()
		if not closed and _boss.defeat_ticks == C.PP_FANG2_DEFEAT_END:
			_break_wall(lv)
	if _arena_spring != null:
		_arena_spring.active = not closed
	return_spring.active = closed
	if closed:
		_hold_top(lv)
		_aim_return(lv)
		return
	for bridge: ZoneObject in _bridges:
		bridge.step(level)


func _boot(level: Level) -> void:
	if return_spring != null:
		return
	for i in level.springs.size():
		var s: Spring = level.springs[i]
		if C.PP_FANG2_BRIDGE_AREA.position.x <= s.x and s.x < C.PP_FANG2_WALLS[0].position.x \
				and C.PP_FANG2_ARENA.has_point(Vector2i(s.x, s.y)):
			_arena_spring = _gated(s.id, s.object_name, Vector2i(s.x, s.y), s.force)
			level.springs[i] = _arena_spring
	# Con el id del resorte de la arena, la vista lo dibuja con su mismo arte.
	return_spring = _gated(_arena_spring.id, "fang_return_spring",
		C.PP_FANG2_RETURN_SPRING, C.PP_FANG2_RETURN_FORCE)
	level.springs.append(return_spring)
	_map = OWN_GROUND.own_map(level)
	var tile := TileCollision.new()
	tile.heights.resize(C.TILE_SIZE)
	tile.heights.fill(C.TILE_SIZE)
	tile.widths.resize(C.TILE_SIZE)
	tile.widths.fill(C.TILE_SIZE)
	tile.angle = TileCollision.FLAGGED_ANGLE
	_solid_tile = _map.add_tile(tile)
	for wall: Rect2i in C.PP_FANG2_WALLS:
		for cy in range(wall.position.y >> C.TILE_SHIFT, wall.end.y >> C.TILE_SHIFT):
			for cx in range(wall.position.x >> C.TILE_SHIFT, wall.end.x >> C.TILE_SHIFT):
				for layer: int in LAYERS:
					var cells := _map.cells_a if layer == LevelCollisionMap.Layer.A else _map.cells_b
					_cells.append([layer, cx, cy, cells[cy * _map.width_cells + cx]])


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


func _apply_wall() -> void:
	for cell: Array in _cells:
		_map.set_cell(cell[0], cell[1], cell[2], _solid_tile if closed else cell[3])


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
		for part: Dictionary in bridge.visible_parts():
			part["shown"] = part["shown"] and not closed
			out.append(part)
	if not closed:
		return out
	var size := C.PP_FANG2_BLOCK_SIZE
	for wall: Rect2i in C.PP_FANG2_WALLS:
		var first := maxi(0, (_view.position.y - wall.position.y) / size.y - 1)
		var last := mini(wall.size.y / size.y, (_view.end.y - wall.position.y) / size.y + 2)
		for i in range(first, last):
			var at := wall.position + Vector2i(0, i * size.y)
			out.append({"key": "pp_route_%d" % at.y, "handle": BLOCK_HANDLE,
				"layer": C.PP_FANG2_LAYER, "x": at.x + C.PP_FANG2_BLOCK_HOT.x,
				"y": at.y + C.PP_FANG2_BLOCK_HOT.y})
	return out
