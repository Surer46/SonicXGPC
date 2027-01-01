extends RefCounted
## A585: Cosmic Engine — el juego usa el terreno en C++ (CosmicTerrain).
## Comprueba:
## a) En los 6 actos, 3000 consultas por acto a find_floor, tile_h y
##    object_floor_dist dan lo mismo con la librería y apagada, ángulo incluido.
## b) Lo mismo tras set_cell y add_tile, al reasignar cells_a/cells_b y en un
##    mapa copiado como OneWayGround.own_map (cambiar la copia no cambia el
##    original).
## c) Un tramo de tests/replays/ff1-ejemplo.sxr da las mismas posiciones tick
##    a tick con la librería encendida y apagada.
## d) Falla si la librería no está cargada.

const SESSION := preload("res://engine/replay/replay_session.tscn")
const Reference := preload("res://engine/tests/referencia_cosmic.gd")
const ACTS := [
	"res://assets/final_fall/collision/act1.json",
	"res://assets/final_fall/collision/act2.json",
	"res://assets/peak_panic/collision/act1.json",
	"res://assets/peak_panic/collision/act2.json",
	"res://assets/wood_works/collision/act1.json",
	"res://assets/wood_works/collision/act2.json",
]
const QUERIES_PER_ACT := 3000
const REPLAY_TICKS := 180


func test_d_libreria_cargada() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available():
		return "CosmicTerrain no está cargado: no se puede probar Cosmic Engine"
	var map := LevelCollisionMap.create(2, 2)
	for p in map.get_property_list():
		if p["name"] == "_native" and (int(p["usage"]) & PROPERTY_USAGE_STORAGE) != 0:
			return "_native no debe guardarse con el recurso"
	return true


func test_a_seis_actos_iguales_con_y_sin_cosmic() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available():
		return "CosmicTerrain no está cargado"
	var rng := RandomNumberGenerator.new()
	rng.seed = 58501
	for act_path in ACTS:
		CosmicLink.enabled = true
		var map := LevelCollisionMap.load_json(act_path)
		if map == null:
			return "no se pudo cargar %s" % act_path
		if map.native_terrain() == null:
			return "load_json no creó terreno nativo para %s" % act_path
		var err := _compare_queries(map, rng, QUERIES_PER_ACT, act_path)
		if err != "":
			CosmicLink.enabled = true
			return err
	CosmicLink.enabled = true
	return true


func test_b_mutaciones_y_copia_propia() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available():
		return "CosmicTerrain no está cargado"
	var orig := LevelCollisionMap.create(8, 8)
	var flat := TileCollision.make_flat(8)
	var idx_flat := orig.add_tile(flat)
	orig.set_cell(LevelCollisionMap.Layer.A, 2, 3, idx_flat)
	orig.set_cell(LevelCollisionMap.Layer.B, 4, 5, idx_flat)
	# Fuerza la creación perezosa del nativo en un mapa hecho a mano.
	if orig.native_terrain() == null:
		return "mapa manual no creó terreno nativo"

	# Copia como en OneWayGround.own_map.
	var copy := LevelCollisionMap.new()
	copy.width_cells = orig.width_cells
	copy.height_cells = orig.height_cells
	copy.width_px = orig.width_px
	copy.height_px = orig.height_px
	copy.tiles.assign(orig.tiles)
	copy.cells_a = orig.cells_a.duplicate()
	copy.cells_b = orig.cells_b.duplicate()

	# Añade un tile nuevo y modifica celdas solo en la copia.
	var slope := TileCollision.new()
	for i in TileCollision.SIZE:
		slope.heights[i] = i + 1
		slope.widths[i] = 16 - i
	slope.angle = 32
	slope.solidity = TileCollision.Solidity.TOP_ONLY
	var idx_slope := copy.add_tile(slope)
	copy.set_cell(LevelCollisionMap.Layer.A, 2, 3, idx_slope)
	copy.set_cell(LevelCollisionMap.Layer.A, 1, 1, idx_slope)
	copy.set_cell(LevelCollisionMap.Layer.B, 4, 5, LevelCollisionMap.EMPTY)

	# El original no debe haber cambiado.
	if orig.tiles.size() != 1:
		return "cambiar la copia alteró orig.tiles.size()"
	if orig.get_cell(LevelCollisionMap.Layer.A, 2, 3) != flat:
		return "cambiar la copia alteró orig (A, 2, 3)"
	if orig.get_cell(LevelCollisionMap.Layer.A, 1, 1) != null:
		return "cambiar la copia alteró orig (A, 1, 1)"
	if orig.get_cell(LevelCollisionMap.Layer.B, 4, 5) != flat:
		return "cambiar la copia alteró orig (B, 4, 5)"

	var rng := RandomNumberGenerator.new()
	rng.seed = 58502
	var reference := Reference.new("a585_mutaciones")
	var err := _compare_queries(orig, rng, 200, "orig tras copia", reference)
	if err != "":
		CosmicLink.enabled = true
		return err
	err = _compare_queries(copy, rng, 200, "copy tras mutaciones", reference)
	if err != "":
		CosmicLink.enabled = true
		return err

	# Reasignación directa de cells_a (como hace test_a397_metal_sonic.gd).
	var saved_a := copy.cells_a.duplicate()
	var cleared_a := copy.cells_a.duplicate()
	cleared_a.fill(LevelCollisionMap.EMPTY)
	copy.cells_a = cleared_a
	err = _compare_queries(copy, rng, 150, "copy tras cells_a vacío", reference)
	if err != "":
		CosmicLink.enabled = true
		return err
	copy.cells_a = saved_a
	err = _compare_queries(copy, rng, 150, "copy tras restaurar cells_a", reference)
	if err == "":
		err = reference.finish()
	CosmicLink.enabled = true
	return err if err != "" else true


func test_c_tramo_replay_identico() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available():
		return "CosmicTerrain no está cargado"
	var pos_cosmic := _run_replay_segment(true, REPLAY_TICKS)
	var pos_gd := _run_replay_segment(false, REPLAY_TICKS)
	CosmicLink.enabled = true
	if pos_cosmic.size() != REPLAY_TICKS + 1:
		return "replay con Cosmic falló: %s" % str(pos_cosmic)
	if pos_gd.size() != REPLAY_TICKS + 1:
		return "replay sin Cosmic falló: %s" % str(pos_gd)
	for i in pos_cosmic.size():
		if pos_cosmic[i] != pos_gd[i]:
			return "tick %d difiere: cosmic=%s gd=%s" % [i, str(pos_cosmic[i]), str(pos_gd[i])]
	return true


func _run_replay_segment(use_cosmic: bool, ticks: int) -> Array:
	CosmicLink.enabled = use_cosmic
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr")
	var s: Node = SESSION.instantiate()
	if not s.start(PackedStringArray(["--replay", path]), true):
		var why: String = s.error_message
		s.free()
		AudioCatalog.set_zone("")
		return [why]
	var out := [[s.player.x_sub, s.player.y_sub]]
	for i in ticks:
		s.level.tick()
		out.append([s.player.x_sub, s.player.y_sub])
	s.free()
	AudioCatalog.set_zone("")
	return out


## Con reference, las consultas también se comparan con las guardadas, como caso
## label.
func _compare_queries(map: LevelCollisionMap, rng: RandomNumberGenerator, count: int, label: String,
		reference: Reference = null) -> String:
	var w := map.width_px
	var h := map.height_px
	var native_rows: Array = []
	var script_rows: Array = []
	for i in count:
		var layer := rng.randi_range(0, 1)
		var vertical := rng.randi_range(0, 1) == 0
		var flip := rng.randi_range(0, 1) == 0
		var top := rng.randi_range(0, 1) == 0
		var dir := 16 if rng.randi_range(0, 1) == 0 else -16
		var along := rng.randi_range(-16, (h if vertical else w) + 15)
		var across := rng.randi_range(-16, (w if vertical else h) + 15)
		var init_ang: Variant = null if (i & 1) == 0 else -7

		CosmicLink.enabled = true
		var ang_c: Array = [init_ang]
		var ff_c := TileSensor.find_floor(map, layer, vertical, along, across, dir, flip, top, ang_c)
		var th_ang_c: Array = [init_ang]
		var th_c := TileSensor.tile_h(map, layer, vertical, along, across, flip, top, th_ang_c)
		var ox := across if vertical else along
		var oy := along if vertical else across
		var od_c := TileSensor.object_floor_dist(map, layer, ox, oy, 9)

		CosmicLink.enabled = false
		var ang_g: Array = [init_ang]
		var ff_g := TileSensor.find_floor(map, layer, vertical, along, across, dir, flip, top, ang_g)
		var th_ang_g: Array = [init_ang]
		var th_g := TileSensor.tile_h(map, layer, vertical, along, across, flip, top, th_ang_g)
		var od_g := TileSensor.object_floor_dist(map, layer, ox, oy, 9)

		if ff_c != ff_g or typeof(ang_c[0]) != typeof(ang_g[0]) or ang_c[0] != ang_g[0]:
			return "%s find_floor #%d (%d,%s,%d,%d,%d,%s,%s): cosmic=%d/%s gd=%d/%s" % [
				label, i, layer, str(vertical), along, across, dir, str(flip), str(top), ff_c, str(ang_c[0]), ff_g, str(ang_g[0])
			]
		if th_c != th_g or typeof(th_ang_c[0]) != typeof(th_ang_g[0]) or th_ang_c[0] != th_ang_g[0]:
			return "%s tile_h #%d (%d,%s,%d,%d,%s,%s): cosmic=%d/%s gd=%d/%s" % [
				label, i, layer, str(vertical), along, across, str(flip), str(top), th_c, str(th_ang_c[0]), th_g, str(th_ang_g[0])
			]
		if od_c != od_g:
			return "%s object_floor_dist #%d (%d,%d,%d): cosmic=%d gd=%d" % [
				label, i, layer, ox, oy, od_c, od_g
			]
		native_rows.append([ff_c, ang_c[0], th_c, th_ang_c[0], od_c])
		script_rows.append([ff_g, ang_g[0], th_g, th_ang_g[0], od_g])
	return "" if reference == null else reference.check(label, native_rows, script_rows)
