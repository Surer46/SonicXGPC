extends RefCounted
## A315: el motor monta cualquier zona. Las rutas de sus datos y lo que tiene
## (agua, HUD, tiempo, tarjeta, muerte por tiempo, audio) lo dice ZoneRules.

const C := preload("res://engine/physics_constants.gd")
const SCREEN := Vector2i(427, 240)

const MINI_DIR := "user://a315_zona"
const MINI_FLOOR_Y := 320
const MINI_FRAME := 999

const HP_DIR := "res://assets/hidden_palace"
const HP_FRAME := 4
## El inicio del original es (532, 571), pero en el port (radio vertical 19) ahí
## el jugador queda hundido 16 px: como en Final Fall 2 (A20), la zona usa la Y de
## reposo sobre ese mismo suelo.
const HP_START := Vector2i(532, 555)
const HP_FLOOR_Y := 574
const SETTLE_TICKS := 60


class _Rules extends ZoneRules:
	pass


## Escena de acto armada con unas reglas dadas; cuenta las tarjetas pedidas.
class _Scene extends "res://levels/shared/act_scene.gd":
	var rules_to_use: ZoneRules = null
	var cards_asked := 0

	func _init(p_rules: ZoneRules = null, p_frame := 0) -> void:
		rules_to_use = p_rules
		_declare("a315", p_frame)

	func _create_zone() -> ZoneRules:
		return rules_to_use

	func _start_act_card() -> ActCard:
		cards_asked += 1
		return null


static func _write_json(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()


## Un suelo llano de bloques enteros, sin decorado ni objetos.
static func _write_mini_zone() -> void:
	DirAccess.make_dir_recursive_absolute(MINI_DIR + "/images")
	var full: Array = []
	full.resize(16)
	full.fill(16)
	var rows: Array = []
	for y in 30:
		var row: Array = []
		row.resize(40)
		row.fill(0 if y >= MINI_FLOOR_Y / 16 else -1)
		rows.append(row)
	_write_json(MINI_DIR + "/collision.json", {
		"schema_version": 1, "tile_size": 16, "width_px": 640, "height_px": 480,
		"width_cells": 40, "height_cells": 30, "empty_index": -1, "flagged_angle": 255,
		"tiles": [{"heights": full, "widths": full, "angle": 0, "solidity": "full"}],
		"layers": {"A": rows, "B": rows}, "layer_switchers": [],
	})
	_write_json(MINI_DIR + "/layout.json", {
		"schema_version": 1, "width_px": 640, "height_px": 480, "background_color": [0, 0, 0],
		"layers": [], "decor": [], "objects": [], "parallax": [],
	})
	_write_json(MINI_DIR + "/images/manifest.json", {"images": {}})


static func _mini_rules() -> ZoneRules:
	_write_mini_zone()
	var r := _Rules.new()
	r.assets_dir = MINI_DIR
	r.start_position = Vector2i(100, MINI_FLOOR_Y - 30)
	r.has_water = false
	r.has_hud = false
	r.has_time = false
	r.has_act_card = false
	r.has_time_over = false
	r.plain_parallax = true
	return r


static func _hp_rules() -> ZoneRules:
	var r := _Rules.new()
	r.assets_dir = HP_DIR
	r.start_position = HP_START
	r.has_water = false
	r.plain_parallax = true
	r.music_track = "Hidden Palace"
	return r


static func _tick(sc: Node, ticks: int) -> void:
	for i in ticks:
		sc.level.tick()


static func _stands_on(p: Player, floor_y: int) -> String:
	if not p.grounded:
		return "el jugador no quedó de pie (y = %d)" % p.pixel_y()
	var feet := p.pixel_y() + p.height_radius
	if absi(feet - floor_y) > 1:
		return "pies en y = %d; el suelo está en %d" % [feet, floor_y]
	return ""


func test_rutas_salen_de_la_carpeta() -> Variant:
	var r := _Rules.new()
	r.assets_dir = "res://assets/x"
	if r.layout_path() != "res://assets/x/layout.json" \
			or r.collision_path() != "res://assets/x/collision.json":
		return "rutas de la zona: %s, %s" % [r.layout_path(), r.collision_path()]
	for layout: String in [r.layout_path(), "res://assets/x/layout/act1.json"]:
		if ObjectLoader.manifest_path_for(layout) != "res://assets/x/images/manifest.json":
			return "manifiesto de %s: %s" % [layout, ObjectLoader.manifest_path_for(layout)]
	return true


func test_zona_minima_carga_y_se_juega() -> Variant:
	var sc := _Scene.new(_mini_rules(), MINI_FRAME)
	var err := _check_mini(sc)
	sc.free()
	return true if err == "" else err


func _check_mini(sc: _Scene) -> String:
	if not sc.setup(SCREEN):
		return "la zona mínima no cargó"
	if sc.level.water_level != null:
		return "una zona sin agua cargó con agua"
	if sc.hud != null or sc.has_node("Hud"):
		return "una zona sin HUD creó el HUD"
	if sc.touch_controls == null:
		return "faltan los controles táctiles"
	sc.present_act()
	if sc.cards_asked != 0 or sc.act_card != null:
		return "una zona sin tarjeta la pidió"
	_tick(sc, SETTLE_TICKS)
	var err := _stands_on(sc.player, MINI_FLOOR_Y)
	if err != "":
		return err
	if sc.player.act_time != 0:
		return "sin reloj, act_time avanzó a %d" % sc.player.act_time
	# Con reloj y sin muerte por tiempo, el tope no mata.
	sc.level.zone.has_time = true
	sc.player.act_time = C.TIME_OVER_TICKS
	_tick(sc, 1)
	if sc.player.dead:
		return "sin muerte por tiempo, el jugador murió"
	sc.level.zone.has_time_over = true
	_tick(sc, 1)
	if not sc.player.dead:
		return "con muerte por tiempo, el jugador no murió"
	return ""


func test_sin_declararlo_la_falta_de_agua_es_error() -> Variant:
	var r := _mini_rules()
	r.has_water = true
	var lv: Level = preload("res://engine/simulation/level/level.tscn").instantiate()
	lv.zone = r
	var loaded := lv.load_level(r.collision_path(), "res://assets/water/water.json", MINI_FRAME,
			r.start_position, r.layout_path())
	lv.free()
	return true if not loaded else "cargó un frame sin agua en water.json sin declararse seca"


func test_hud_sin_reloj_no_muestra_el_tiempo() -> Variant:
	var r := _mini_rules()
	r.has_hud = true
	var sc := _Scene.new(r, MINI_FRAME)
	var err := ""
	if not sc.setup(SCREEN) or sc.hud == null:
		err = "no se creó el HUD"
	else:
		_tick(sc, 1)
		if sc.hud.time_node.visible or (sc.hud.plates["tiempo"] as CanvasItem).visible:
			err = "el HUD muestra el tiempo en una zona sin reloj"
	sc.free()
	return true if err == "" else err


func test_hidden_palace_carga_y_no_deja_cache() -> Variant:
	LevelZoneCache.enter("a315-antes")
	var sc := _Scene.new(_hp_rules(), HP_FRAME)
	var err := _check_hidden_palace(sc)
	sc.free()
	if err == "":
		err = _check_left_zone()
	LevelZoneCache.enter("a315-despues")
	return true if err == "" else err


func _check_hidden_palace(sc: _Scene) -> String:
	if not sc.setup(SCREEN):
		return "Hidden Palace no cargó"
	if sc.level.collision_map != LevelDataCache.get_collision_map(HP_DIR + "/collision.json"):
		return "el terreno no es el de Hidden Palace"
	if sc.decor.sprite_count == 0 or sc.decor.missing_warnings != 0:
		return "decorado: %d sprites, %d imágenes sin cargar" \
				% [sc.decor.sprite_count, sc.decor.missing_warnings]
	if sc.parallax.pieces.is_empty():
		return "no hay parallax"
	for piece: LevelParallax.Piece in sc.parallax.pieces:
		if not piece.sprite.texture.resource_path.begins_with(HP_DIR + "/"):
			return "parallax con una imagen de fuera: %s" % piece.sprite.texture.resource_path
	if sc.objects_view == null or sc.objects_view.sprite_count == 0:
		return "no se dibujan las esmeraldas"
	for child in sc.objects_view.get_children():
		var sprite := child as Sprite2D
		if sprite != null and sprite.visible and sprite.texture != null \
				and not sprite.texture.resource_path.begins_with(HP_DIR + "/"):
			return "objeto con una imagen de fuera: %s" % sprite.texture.resource_path
	if AudioCatalog.find_id("Hidden Palace") != "hidden_palace" \
			or AudioCatalog.load_stream("Hidden Palace", true) == null:
		return "la música de la zona no está en el catálogo"
	var audio := sc.get_node_or_null("LevelAudio") as LevelAudio
	if audio == null or audio.music == null or audio.music._active_track != "Hidden Palace":
		return "no suena la música de la zona"
	_tick(sc, SETTLE_TICKS)
	var err := _stands_on(sc.player, HP_FLOOR_Y)
	if err != "":
		return err
	if absi(sc.player.pixel_x() - HP_START.x) > 1:
		return "el jugador no está en su inicio: x = %d" % sc.player.pixel_x()
	return ""


func _check_left_zone() -> String:
	LevelZoneCache.enter("a315-otra")
	if AudioCatalog.has_id("hidden_palace"):
		return "el audio de la zona sigue en el catálogo"
	if not AudioCatalog.has_id("enterss"):
		return "se borró un audio común que la zona solo citaba"
	if LevelDataCache.has_json(HP_DIR + "/layout.json") \
			or LevelDataCache.has_collision_map(HP_DIR + "/collision.json"):
		return "quedan datos de la zona en LevelDataCache"
	for cache: Dictionary in [LevelDecor._shared_textures, LevelParallax._dedither_cache,
			LevelParallax._edge_cache, PlayerAnimationData._cache,
			PlayerAnimationData._json_cache]:
		for key: Variant in cache:
			if str(key).contains(HP_DIR + "/"):
				return "queda en caché: %s" % str(key)
	return ""
