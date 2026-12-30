extends RefCounted
## A568: las celdas de los tubos curvos se calculan fuera del juego
## (tools/wood_works/build_curved_tube.gd) y ningún acto puede congelar la
## entrada con su primer tick.

const TUBE := preload("res://levels/wood_works/act_2/objects/curved_tube.gd")
const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const CELLS := "res://assets/wood_works/collision/curved_tube_act2.json"
const BUILDER := "../tools/wood_works/build_curved_tube.gd"
## Margen amplio para que no falle por la carga del equipo (la meta son 12 ms).
const MAX_FIRST_TICK_MS := 100.0


static func _builder() -> GDScript:
	return load(ProjectSettings.globalize_path("res://").path_join(BUILDER).simplify_path())


static func _open(path: String) -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene.setup(Vector2i(427, 240), false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	return scene


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


func test_el_json_es_el_que_calcula_la_herramienta() -> Variant:
	var builder := _builder()
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(CELLS))
	if not saved is Dictionary:
		return "falta %s; ejecuta: %s" % [CELLS, TUBE.CELLS_TOOL]
	var fresh: Dictionary = JSON.parse_string(builder.encode(builder.build()))
	for key: String in ["schema_version", "source_hash", "tiles", "cells"]:
		if saved.get(key) != fresh[key]:
			return "%s no coincide en %s (cambió una imagen, una pieza o el mapa); ejecuta: %s" \
				% [key, CELLS.get_file(), TUBE.CELLS_TOOL]
	return true


func test_el_juego_pone_esas_celdas() -> Variant:
	var builder := _builder()
	var data: Dictionary = builder.build()
	var scene := _open(ACT_2)
	var level: Level = scene.level
	level.tick()
	var got: Array = []
	for o: ZoneObject in level.zone_objects:
		if o.get_script() != TUBE:
			continue
		for cell: Array in o._cells:
			var tile: TileCollision = level.collision_map.tiles[cell[3]]
			got.append([cell[0], cell[1], cell[2], Array(tile.heights), Array(tile.widths),
				tile.angle])
	_close(scene)
	var want: Array = []
	for cell: Array in data["cells"]:
		var tile: Dictionary = data["tiles"][cell[3]]
		want.append([cell[0], cell[1], cell[2], tile["heights"], tile["widths"], tile["angle"]])
	if want.is_empty() or got != want:
		return "el acto pone %d celdas y la herramienta calcula %d (o difieren)" \
			% [got.size(), want.size()]
	return true


func test_el_primer_tick_de_cada_acto_no_congela() -> Variant:
	var errors := ""
	var measured := 0
	for zone: Dictionary in ActCatalog.ZONES:
		for act: Dictionary in zone["actos"]:
			var path := str(act["escena"])
			if not ActCatalog.scene_exists(path):
				continue
			LevelDataCache.clear()
			var scene := _open(path)
			var level: Object = scene.get("level")
			if level == null:
				errors += "%s: sin nivel que medir; " % path.get_file()
			else:
				var start := Time.get_ticks_usec()
				level.call("tick")
				var ms := (Time.get_ticks_usec() - start) / 1000.0
				measured += 1
				if ms >= MAX_FIRST_TICK_MS:
					errors += "%s: primer tick de %.1f ms; " % [path.get_file(), ms]
			_close(scene)
	if measured == 0:
		errors += "no se midió ningún acto; "
	return true if errors == "" else errors
