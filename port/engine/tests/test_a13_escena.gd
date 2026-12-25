extends RefCounted
## A13: decorado de Final Fall acto 1 y escena jugable final_fall_1.tscn.

const DECOR_SCRIPT := preload("res://engine/presentation/level/level_decor.gd")
const H := preload("res://engine/tests/helpers.gd")
const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const LAYOUT := "res://assets/final_fall/layout/act1.json"
const SCREEN := Vector2i(320, 224)


static func _layout() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))


## Posición de la entrada e entre los hijos de su capa: cuántas entradas de la
## misma capa tienen un draw_order menor (A29).
static func _child_index(decor: Array, e: Dictionary) -> int:
	var n := 0
	for other in decor:
		if int(other["layer"]) == int(e["layer"]) and int(other["draw_order"]) < int(e["draw_order"]):
			n += 1
	return n


## Z efectivo de un CanvasItem: suma de z_index relativos hacia la raíz.
static func _effective_z(n: Node) -> int:
	var z := 0
	var cur := n
	while cur != null:
		if cur is CanvasItem:
			z += cur.z_index
			if not cur.z_as_relative:
				break
		cur = cur.get_parent()
	return z


# a) Un sprite por entrada de decor de capa exportada (leída del JSON),
# excluyendo las capas con exported == false.
func test_sprites_por_capa() -> Variant:
	var data := _layout()
	var want := {}
	var excluded: Array[int] = []
	for l in data["layers"]:
		var idx := int(l["index"])
		if not bool(l.get("exported", false)):
			excluded.append(idx)
		elif DECOR_SCRIPT.LAYER_SPEC.has(str(l.get("name", ""))):
			want[idx] = 0
	for e in data["decor"]:
		var idx := int(e["layer"])
		if want.has(idx):
			want[idx] += 1
	var d: Node2D = DECOR_SCRIPT.new()
	if not d.build(LAYOUT):
		d.free()
		return "build falló"
	var got := {}
	for idx in want:
		got[idx] = d.layer_nodes[idx].get_child_count()
	var excluded_present: Array[int] = []
	for idx in excluded:
		if d.layer_nodes.has(idx):
			excluded_present.append(idx)
	var total: int = d.sprite_count
	d.free()
	var sum := 0
	for idx in want:
		sum += want[idx]
	if excluded.is_empty() or not excluded_present.is_empty():
		return "capas exported=false: declaradas %s, creadas %s" % [str(excluded), str(excluded_present)]
	if got != want or total != sum or sum == 0:
		return "capas: %s esperado %s (total %d)" % [str(got), str(want), total]
	return true


# b) Primer sprite de decor: Backdrop 45, esquina superior izquierda (entrega B2).
func test_primer_sprite_posicion() -> Variant:
	var decor: Array = _layout()["decor"]
	var first: Dictionary = decor[0]
	var d: Node2D = DECOR_SCRIPT.new()
	d.build(LAYOUT)
	# AUD-A29 hallazgo 4: el hijo sale por draw_order, no por el índice del array.
	var s: Sprite2D = d.layer_nodes[int(first["layer"])].get_child(_child_index(decor, first))
	var r := [s.position, s.texture != null, s.texture_filter, s.centered]
	d.free()
	var want := [Vector2(first["x"], first["y"]), true, CanvasItem.TEXTURE_FILTER_NEAREST, false]
	if first["type"] != "Backdrop" or r != want:
		return "primer sprite: %s esperado %s" % [str(r), str(want)]
	return true


# b2) Active resta el hotspot del manifiesto; Backdrop NO resta el hotspot.
func test_active_menos_hotspot() -> Variant:
	var data := _layout()
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PlayerAnimationData.MANIFEST_PATH))
	var d: Node2D = DECOR_SCRIPT.new()
	d.build(LAYOUT)
	# Busca en el orden de decor el primer Active y el primer Backdrop con
	# hotspot distinto de [0, 0].
	var active_ok := false
	var backdrop_ok := false
	for e in data["decor"]:
		var idx := int(e["layer"])
		var hs: Array = manifest["images"][str(int(e["image"]))]["hotspot"]
		if int(hs[0]) == 0 and int(hs[1]) == 0:
			continue
		var s: Sprite2D = d.layer_nodes[idx].get_child(_child_index(data["decor"], e))
		if e["type"] == "Active" and not active_ok:
			var want := Vector2(int(e["x"]) - int(hs[0]), int(e["y"]) - int(hs[1]))
			if e["object"] != "Active object 7" or want != Vector2(4974, 2005) or s.position != want:
				var got := s.position
				d.free()
				return "Active %s: %s esperado %s" % [e["object"], str(got), str(want)]
			active_ok = true
		elif e["type"] == "Backdrop" and not backdrop_ok:
			var want := Vector2(int(e["x"]), int(e["y"]))
			if e["object"] != "Backdrop 33" or want != Vector2(-657, -498) or s.position != want:
				var got := s.position
				d.free()
				return "Backdrop %s: %s esperado %s" % [e["object"], str(got), str(want)]
			backdrop_ok = true
		if active_ok and backdrop_ok:
			break
	d.free()
	if not active_ok:
		return "el layout no trae Active con hotspot distinto de [0, 0]"
	if not backdrop_ok:
		return "el layout no trae Backdrop con hotspot distinto de [0, 0]"
	return true


# c) Una carga por id de imagen.
func test_cache_una_carga_por_id() -> Variant:
	var ids := {}
	for e in _layout()["decor"]:
		ids[int(e["image"])] = true
	var d: Node2D = DECOR_SCRIPT.new()
	d.build(LAYOUT)
	var loads: int = d.texture_loads
	d.free()
	if loads != ids.size():
		return "cargas %d, ids distintos %d" % [loads, ids.size()]
	return true


# d) Orden de dibujo: Low < Middle < MiddleFront < jugador < High.
func test_orden_de_dibujo() -> Variant:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(SCREEN)
	var z: Array = []
	for idx in [0, 1, 2]:
		z.append(_effective_z(sc.decor.layer_nodes[idx]))
	var zp := _effective_z(sc.player)
	var zh := _effective_z(sc.decor.layer_nodes[3])
	var anim_ok := true
	for c in sc.player.get_children():
		if c is CanvasItem and _effective_z(c) != zp:
			anim_ok = false
	sc.free()
	if not (z[0] < z[1] and z[1] < z[2] and z[2] < zp and zp < zh and anim_ok):
		return "z: capas %s jugador %d High %d (hijos del jugador en su z: %s)" % [str(z), zp, zh, str(anim_ok)]
	return true


static func _make_replay() -> ReplayInput:
	var rp := ReplayInput.new()
	rp.add(InputState.make(false, true), 40)
	rp.add(InputState.make(false, true, false, false, true, true), 1)
	rp.add(InputState.make(false, true, false, false, false, true), 20)
	rp.add(InputState.make(false, true), 59)
	return rp


static func _tick_until_landed(lv: Level, p: Player, max_ticks := 400) -> bool:
	var fell := false
	for i in max_ticks:
		lv.tick()
		if not p.grounded:
			fell = true
		elif fell:
			return true
	return false


# e) Escena en árbol (_ready()): nivel cargado, jugador con HumanInput por defecto,
# cámara con target; tras aterrizar, 120 ticks con ReplayInput (derecha + salto)
# cambian X y dan posición y cámara idénticas con y sin decorado.
func test_escena_carga_y_no_cambia_la_fisica() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree activo"
	var sc: Node2D = SCENE.instantiate()
	tree.root.add_child(sc)
	if not sc.is_node_ready():
		sc._ready()
	var r := [sc.get_parent() == tree.root, sc.level != null and sc.level.loaded, sc.player != null,
		sc.player != null and sc.player.input_source is HumanInput,
		sc.level != null and sc.level.camera.target == sc.player,
		sc.level.players.size() if sc.level != null else 0]
	if r != [true, true, true, true, true, 1]:
		tree.root.remove_child(sc)
		sc.free()
		return "estado tras _ready: %s" % str(r)

	sc.level.screen_size_override = SCREEN
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = SCREEN
	lv.load_level(sc.COLLISION, sc.WATER, sc.FRAME, H.apply_ff_zone(lv, 1), sc.LAYOUT)
	var p := lv.add_start_player(HumanInput.new())

	var landed_sc := _tick_until_landed(sc.level, sc.player)
	var landed_lv := _tick_until_landed(lv, p)
	if not landed_sc or not landed_lv:
		tree.root.remove_child(sc)
		sc.free()
		lv.free()
		return "no aterrizó: con decorado=%s, sin decorado=%s" % [str(landed_sc), str(landed_lv)]

	var start_x: int = sc.player.pixel_x()
	sc.player.input_source = _make_replay()
	p.input_source = _make_replay()
	var jumped := false
	for i in 120:
		sc.level.tick()
		lv.tick()
		if not sc.player.grounded:
			jumped = true
	var pos := Vector2i(sc.player.pixel_x(), sc.player.pixel_y())
	var pos2 := Vector2i(p.pixel_x(), p.pixel_y())
	var cam := Vector2i(sc.level.camera.cam_x, sc.level.camera.cam_y)
	var cam2 := Vector2i(lv.camera.cam_x, lv.camera.cam_y)
	tree.root.remove_child(sc)
	sc.free()
	lv.free()
	if pos.x == start_x or not jumped:
		return "sin movimiento/salto real: x %d -> %d, jumped=%s" % [start_x, pos.x, str(jumped)]
	if pos != pos2 or cam != cam2:
		return "con decorado %s/%s, sin decorado %s/%s" % [str(pos), str(cam), str(pos2), str(cam2)]
	return true


static func _write_temp_layout(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()


static func _remove_temp(path: String) -> void:
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_path)


# g) Capas resueltas por nombre y exported (default false para ausentes);
# capas en otro orden toman el z_index de su nombre; nombre desconocido no se dibuja.
func test_capas_por_nombre_y_exported() -> Variant:
	var p1 := "user://a13b_capas_exp.json"
	_write_temp_layout(p1, {
		"schema_version": 1,
		"background_color": [0, 0, 0],
		"layers": [
			{"index": 0, "name": "Level (Low) Layer", "exported": true},
			{"index": 1, "name": "Level (Middle) Layer", "exported": false},
		],
		"decor": [
			{"layer": 0, "type": "Backdrop", "object": "B0", "image": 869, "x": 10, "y": 20},
			{"layer": 1, "type": "Backdrop", "object": "B1", "image": 869, "x": 30, "y": 40},
			{"layer": 2, "type": "Backdrop", "object": "B2", "image": 869, "x": 50, "y": 60},
		],
	})
	var d: Node2D = DECOR_SCRIPT.new()
	var ok1: bool = d.build(p1)
	var keys1: Array = d.layer_nodes.keys()
	var count1: int = d.sprite_count
	d.free()
	_remove_temp(p1)
	if not ok1 or keys1 != [0] or count1 != 1:
		return "capas exp: ok=%s keys=%s count=%d" % [str(ok1), str(keys1), count1]

	var p2 := "user://a13b_capas_orden.json"
	_write_temp_layout(p2, {
		"schema_version": 1,
		"background_color": [0, 0, 0],
		"layers": [
			{"index": 0, "name": "Level (High) Layer", "exported": true},
			{"index": 1, "name": "Level (Low) Layer", "exported": true},
			{"index": 2, "name": "Level (MiddleFront) Layer", "exported": true},
			{"index": 3, "name": "Level (Middle) Layer", "exported": true},
			{"index": 4, "name": "Capa Desconocida", "exported": true},
		],
		"decor": [
			{"layer": 0, "type": "Backdrop", "object": "BH", "image": 869, "x": 0, "y": 0},
			{"layer": 1, "type": "Backdrop", "object": "BL", "image": 869, "x": 0, "y": 0},
			{"layer": 4, "type": "Backdrop", "object": "BU1", "image": 869, "x": 0, "y": 0},
			{"layer": 4, "type": "Backdrop", "object": "BU2", "image": 869, "x": 16, "y": 0},
		],
	})
	var d2: Node2D = DECOR_SCRIPT.new()
	var ok2: bool = d2.build(p2)
	var got_z := {}
	for idx in d2.layer_nodes:
		got_z[idx] = d2.layer_nodes[idx].z_index
	var has_unknown: bool = d2.layer_nodes.has(4)
	var warned_unknown: bool = d2._warned_layers.has(4)
	var count2: int = d2.sprite_count
	d2.free()
	_remove_temp(p2)
	var want_z := {0: 1, 1: -3, 2: -1, 3: -2}
	if not ok2 or got_z != want_z or has_unknown or not warned_unknown or count2 != 2:
		return "capas orden: ok=%s z=%s has4=%s warned4=%s count=%d" % [
			str(ok2), str(got_z), str(has_unknown), str(warned_unknown), count2]
	return true


# h) Quick Backdrop (img 1369 en (4582, -745)): region_enabled, region_rect y texture_repeat.
func test_quick_backdrop_region_y_repeat() -> Variant:
	var data := _layout()
	var d: Node2D = DECOR_SCRIPT.new()
	if not d.build(LAYOUT):
		d.free()
		return "build falló"
	for e in data["decor"]:
		var idx := int(e["layer"])
		if int(e["image"]) != 1369 or int(e["x"]) != 4582 or int(e["y"]) != -745:
			continue
		var q: Dictionary = e["quick"]
		var s: Sprite2D = d.layer_nodes[idx].get_child(_child_index(data["decor"], e))
		var got := [s.position, s.region_enabled, s.region_rect, s.texture_repeat]
		d.free()
		var want := [Vector2(4582, -745), true, Rect2(0, 0, int(q["width"]), int(q["height"])),
			CanvasItem.TEXTURE_REPEAT_ENABLED]
		if got != want:
			return "Quick Backdrop 1369: %s esperado %s" % [str(got), str(want)]
		return true
	d.free()
	return "no se encontró Quick Backdrop img 1369 en (4582, -745)"


# i) Id de imagen faltante: push_warning una sola vez aunque aparezca repetido.
func test_id_faltante_avisa_una_vez() -> Variant:
	var p := "user://a13b_id_faltante.json"
	_write_temp_layout(p, {
		"schema_version": 1,
		"background_color": [0, 0, 0],
		"layers": [
			{"index": 0, "name": "Level (Low) Layer", "exported": true},
		],
		"decor": [
			{"layer": 0, "type": "Backdrop", "object": "M1", "image": 999999, "x": 0, "y": 0},
			{"layer": 0, "type": "Backdrop", "object": "M2", "image": 999999, "x": 16, "y": 0},
			{"layer": 0, "type": "Backdrop", "object": "M3", "image": 999999, "x": 32, "y": 0},
			{"layer": 0, "type": "Backdrop", "object": "OK", "image": 869, "x": 48, "y": 0},
		],
	})
	var d: Node2D = DECOR_SCRIPT.new()
	var ok: bool = d.build(p)
	var res := [ok, d.sprite_count, d.missing_warnings, d.texture_loads, d._missing.has(999999)]
	d.free()
	_remove_temp(p)
	if res != [true, 1, 1, 1, true]:
		return "id faltante: %s esperado [true, 1, 1, 1, true]" % str(res)
	return true


# j) background_color y CanvasLayer de fondo.
func test_fondo_background_color() -> Variant:
	var data := _layout()
	var bg: Array = data["background_color"]
	var want_color := Color8(int(bg[0]), int(bg[1]), int(bg[2]))
	var d: Node2D = DECOR_SCRIPT.new()
	if not d.build(LAYOUT):
		d.free()
		return "build falló"
	var rect: ColorRect = d.background
	var cl: Node = rect.get_parent() if rect != null else null
	var ok: bool = (d.background_color == want_color and rect != null and rect.color == want_color
		and rect.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and cl is CanvasLayer and cl.name == "Background" and (cl as CanvasLayer).layer == -100
		and cl.get_parent() == d)
	d.free()
	if not ok:
		return "fondo inválido (color esperado %s)" % str(want_color)
	return true


# f) project.godot: escena principal y resolución.
func test_project_main_scene_y_resolucion() -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load("res://project.godot") != OK:
		return "no abre project.godot"
	var r := [cfg.get_value("application", "run/main_scene", ""),
		cfg.get_value("display", "window/size/viewport_width", 0),
		cfg.get_value("display", "window/size/viewport_height", 0)]
	# A24 (decisión #3): la referencia pasa a 16:9; A24b: 427 x 240; A139: se arranca en la presentación.
	if r != ["res://menus/intro/intro_screen.tscn", 427, 240]:
		return "project.godot: %s" % str(r)
	return true
