extends RefCounted
## A18b: parallax de Final Fall (level_parallax.gd) y su integración.

const PARALLAX_SCRIPT := preload("res://engine/presentation/level/level_parallax.gd")
const DECOR_SCRIPT := preload("res://engine/presentation/level/level_decor.gd")
const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const C = preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const LAYOUT_1 := "res://assets/final_fall/layout/act1.json"
const LAYOUT_2 := "res://assets/final_fall/layout/act2.json"
const SCREEN := Vector2i(320, 224)
## A24: la vista de 16:9, la del original. Las pruebas de posición y de caja la
## usan: la cámara es el borde izquierdo de la vista.
const WIDE := Vector2i(427, 224)


## Nivel sin mapa ni jugadores: solo la cámara (que se coloca a mano) y los
## disparadores (para fijar `background`). step() no usa nada más.
static func _level(cam_x := 0, cam_y := 0, screen := SCREEN) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = screen
	lv._ensure_camera()
	lv.camera.cam_x = cam_x
	lv.camera.cam_y = cam_y
	return lv


static func _parallax(act: int) -> Node2D:
	var px: Node2D = PARALLAX_SCRIPT.new()
	if act == 1:
		px.build(LAYOUT_1, C.FRAME_FINAL_FALL_1)
	else:
		px.build(LAYOUT_2, C.FRAME_FINAL_FALL_2)
	return px


static func _free(px: Node2D, lv: Level) -> void:
	px.free()
	lv.free()


# a) 12 y 19 piezas; ancho de caja = ((H / A) + 2) * A con H = 428 (la vista de
# 427 px más 1).
func test_piezas_y_ancho_de_caja() -> Variant:
	for act in [1, 2]:
		var layout: String = LAYOUT_1 if act == 1 else LAYOUT_2
		var entries: Array = JSON.parse_string(FileAccess.get_file_as_string(layout))["parallax"]
		var px := _parallax(act)
		var lv := _level(0, 0, WIDE)
		px.step(lv)
		var want_count: int = 12 if act == 1 else 19
		var error := ""
		if px.pieces.size() != want_count or px.get_child_count() != want_count:
			error = "acto %d: %d piezas, %d hijos" % [act, px.pieces.size(), px.get_child_count()]
		else:
			for i in want_count:
				var p = px.pieces[i]
				var tex: Texture2D = p.sprite.texture
				var a := tex.get_width()
				var want_h := int(entries[i]["height"])
				var want_y := 0
				if act == 2 and p.object == "hp1.3":
					want_h = maxi(want_h, int(C.PARALLAX_FF2_HP1_3_LIMIT) + WIDE.y)
					want_y = -int(entries[i]["y"])
				var want := Rect2(0, want_y, (428 / a + 2) * a, want_h)
				var want_repeat := CanvasItem.TEXTURE_REPEAT_ENABLED
				# Las piezas CENTERED no forman mosaico: la caja es la textura.
				if p.h_edge == PARALLAX_SCRIPT.HEdge.CENTERED:
					want = Rect2(Vector2.ZERO, tex.get_size())
					want_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
				if p.object != entries[i]["object"] or p.sprite != px.get_child(i) \
						or p.sprite.region_rect != want or p.box_width != int(want.size.x) \
						or not p.sprite.region_enabled \
						or p.sprite.texture_repeat != want_repeat:
					error = "acto %d pieza %d %s: %s esperado %s" % [act, i, p.object, str(p.sprite.region_rect), str(want)]
					break
		# Casos a mano: A = 320, 640 y 284.
		if error == "" and act == 1:
			var got := [px.piece("hp1.4").box_width, px.piece("Level_Parallax_Piece 4").box_width,
				px.piece("Level_Parallax_Piece 15").box_width]
			if got != [960, 1280, 852]:
				error = "anchos a mano: %s" % str(got)
		_free(px, lv)
		if error != "":
			return error
	return true


# b) hp1.4 del acto 1: D 0.95, F 0, G 0, C 0, A 320; cam (947, 500) en 16:9.
# izq = 947. J = 899.65; J - 947 = -47.35;
# fmod(-47.35, 320) = -47.35; X = int(899.65) = 899. K = 500 * 1 + 0.
func test_formula_hp1_4() -> Variant:
	var px := _parallax(1)
	var lv := _level(947, 500, WIDE)
	px.step(lv)
	var pos: Vector2 = px.piece("hp1.4").sprite.position
	_free(px, lv)
	if pos != Vector2(899, 500):
		return "hp1.4: %s esperado (899, 500)" % str(pos)
	return true


# c) "Level_Parallax_Piece 2": D 0.88, G -0.1, A 320; cámara quieta en x 947 (16:9).
# izq = 947, J = 833.36 + F.
# Tras 53 ticks F = -5.3: J - 947 = -118.94, X = int(828.06) = 828.
# Tras 2503 ticks F = -250.3: J - 947 = -363.94, fmod = -43.94, X = 903.
func test_desplazamiento_con_g() -> Variant:
	var px := _parallax(1)
	var lv := _level(947, 500, WIDE)
	var p = px.piece("Level_Parallax_Piece 2")
	var done := 0
	var error := ""
	for c in [[53, -5.3, 828], [2503, -250.3, 903]]:
		while done < c[0]:
			px.step(lv)
			done += 1
		if not is_equal_approx(p.f, c[1]) or p.sprite.position.x != float(c[2]):
			error = "tick %d: F %f X %f, esperado F %f X %d" % [done, p.f, p.sprite.position.x, c[1], c[2]]
			break
	_free(px, lv)
	return true if error == "" else error


# d) X entre izq - A e izq en los dos actos, también con J - izq negativo, y la
# caja cubre la vista. El extremo izq - A solo sale del truncado a entero.
# A24: en 16:9 izq es la cámara. Las posiciones son las de la vista de 427 px:
# la última del acto 1 es 12000 - 427 = 11573 y la del acto 2, 15000 - 427 =
# 14573 (AUD-A23, hallazgo 3).
func test_x_dentro_del_rango() -> Variant:
	var error := ""
	var negatives := 0
	for act in [1, 2]:
		var px := _parallax(act)
		var lv := _level(0, 0, WIDE)
		var lefts := [0, 1, 7, 266, 267, 947, 4044, 11573 if act == 1 else 11627]
		if act == 2:
			lefts.append(14573)
		for left: int in lefts:
			lv.camera.cam_x = left
			for i in 40:
				px.step(lv)
				for p in px.pieces:
					var x: float = p.sprite.position.x
					if left * p.d + p.f - left < 0.0:
						negatives += 1
					if x != floorf(x) or x > left or x < left - p.a \
							or x + p.box_width < left + WIDE.x:
						error = "acto %d %s cam_x %d: X %f, A %d, caja %d" % [act, p.object, left, x, p.a, p.box_width]
		_free(px, lv)
	if error != "":
		return error
	if negatives == 0:
		return "no se probó J - izq negativo"
	return true


## Compara la visibilidad de varias piezas con background = state tras un step.
static func _check_visible(px: Node2D, lv: Level, state: int, want: Dictionary) -> String:
	lv.triggers.background_state = state
	px.step(lv)
	for object in want:
		if px.piece(object).sprite.visible != want[object]:
			return "background %d, %s visible=%s" % [state, object, str(not want[object])]
	return ""


# e) Visibilidad por background en los dos actos.
func test_visibilidad_por_background() -> Variant:
	var px := _parallax(1)
	var lv := _level()
	var error := _check_visible(px, lv, 0, {"Level_Parallax_Piece0": true, "Level_Parallax_Piece 5": true, "hp1.1": false, "hp1.4": false})
	if error == "":
		error = _check_visible(px, lv, 1, {"Level_Parallax_Piece0": false, "Level_Parallax_Piece 5": false, "hp1.1": true, "hp1.4": true})
	if error == "":
		error = _check_visible(px, lv, 0, {"Level_Parallax_Piece0": true, "hp1.1": false})
	_free(px, lv)
	if error != "":
		return "acto 1: " + error
	px = _parallax(2)
	lv = _level()
	error = _check_visible(px, lv, 0, {"Level_Parallax_Piece 4": true, "hp1.2": false, "ff2. 6": false, "hp1. 5": false, "hp1. 7": false, "hp1. 2": true})
	if error == "":
		error = _check_visible(px, lv, 1, {"Level_Parallax_Piece 4": false, "hp1.2": true, "ff2. 6": true, "hp1. 5": false, "hp1. 7": false, "hp1. 2": true})
	if error == "":
		error = _check_visible(px, lv, 2, {"Level_Parallax_Piece 4": false, "hp1.2": false, "ff2. 6": false, "hp1. 5": true, "hp1. 6": true, "hp1. 7": false, "hp1. 2": true})
	_free(px, lv)
	if error != "":
		return "acto 2: " + error
	return true


# f) Acto 1: hp1.3 (C -240) suma 5 por tick con background 1, Y = K + AltY, y
# vuelve a 0 en el tick 48 (Z > 47). La posición usa la AltY del tick anterior.
func test_y_animada_acto_1() -> Variant:
	var px := _parallax(1)
	var lv := _level(0, 500)
	var p = px.piece("hp1.3")
	px.step(lv)
	if p.alt_y != 0.0 or p.sprite.position.y != 260.0:
		_free(px, lv)
		return "con background 0 se animó: AltY %f, Y %f" % [p.alt_y, p.sprite.position.y]
	lv.triggers.background_state = H.FF_RULES.BG_STATE_FF1_INSIDE
	for i in 47:
		px.step(lv)
	var before := [p.alt_y, p.alt_z, p.sprite.position.y]
	px.step(lv)
	var after := [p.alt_y, p.alt_z, p.sprite.position.y]
	px.step(lv)
	var next := [p.alt_y, p.alt_z, p.sprite.position.y]
	_free(px, lv)
	if before != [235.0, 47, 490.0] or after != [0.0, 0, 495.0] or next != [5.0, 1, 260.0]:
		return "hp1.3: %s %s %s" % [str(before), str(after), str(next)]
	return true


# f) Acto 2: Y = K - AltY, con los pasos y topes de F10 #2179-#2185.
func test_y_animada_acto_2() -> Variant:
	var px := _parallax(2)
	var lv := _level(0, 500)
	lv.triggers.background_state = H.FF_RULES.BG_STATE_FF2_OUTSIDE
	px.step(lv)
	px.step(lv)
	# hp1.3: C = 1, AltY del tick anterior = 5. hp1.1: C = -240, AltY = -0.5.
	var got := [px.piece("hp1.3").sprite.position.y, px.piece("hp1.1").sprite.position.y]
	if got != [496.0, 260.0]:
		_free(px, lv)
		return "signo del acto 2: %s esperado [496, 260]" % str(got)
	# Ticks hasta que cada pieza vuelve a 0: 480 / 5, 240 / 0.25, 240 / 0.5 y
	# ceil(240 / 1.3). "hp1. 7" vuelve a 0 con hp1.2.
	var first := {}
	for tick in range(3, 961):
		px.step(lv)
		for object in ["hp1.3", "hp1.2", "hp1.1", "hp1. 2", "hp1. 7"]:
			if px.piece(object).alt_y == 0.0 and not first.has(object):
				first[object] = tick
	var want := {"hp1.3": 96, "hp1. 2": 185, "hp1.1": 480, "hp1.2": 960, "hp1. 7": 960}
	if first != want or px.piece("hp1. 4").alt_y != 0.0:
		_free(px, lv)
		return "vueltas a 0: %s esperado %s" % [str(first), str(want)]
	lv.triggers.background_state = H.FF_RULES.BG_STATE_FF2_INSIDE
	var p = px.piece("hp1. 4")
	for i in 47:
		px.step(lv)
	var before := [p.alt_y, p.alt_z]
	px.step(lv)
	var after := [p.alt_y, p.alt_z]
	_free(px, lv)
	if before != [-235.0, 47] or after != [0.0, 0]:
		return "hp1. 4: %s %s" % [str(before), str(after)]
	return true


# Layout inexistente, frame sin parallax: false y sin piezas.
func test_build_invalido() -> Variant:
	var px := _parallax(1)
	var r1: bool = px.build("res://assets/final_fall/layout/no_existe.json", C.FRAME_FINAL_FALL_1)
	var n1: int = px.pieces.size() + px.get_child_count()
	var r2: bool = px.build(LAYOUT_1, 3)
	var n2: int = px.pieces.size() + px.get_child_count()
	px.free()
	if r1 or r2 or n1 != 0 or n2 != 0:
		return "build inválido: %s %d, %s %d" % [str(r1), n1, str(r2), n2]
	return true


# La escena crea el parallax detrás del decorado, con el primer paso ya dado, y
# cada tick del nivel lo avanza una vez.
func test_escena_integra_el_parallax() -> Variant:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(WIDE)
	var p = sc.parallax.piece("Level_Parallax_Piece0")
	var low_z: int = DECOR_SCRIPT.LAYER_SPEC["Level (Low) Layer"]["z"]
	var behind: bool = sc.parallax.z_index < low_z
	var f0: float = p.f
	var width: int = p.box_width
	var ticks := [0]
	sc.level.ticked.connect(func() -> void: ticks[0] += 1)
	for i in 10:
		sc.level.tick()
	var f10: float = p.f
	# A24: en 16:9 el borde izquierdo de la vista del original es la cámara.
	var left: int = sc.level.camera.cam_x
	var x: float = p.sprite.position.x
	var want_x := float(int(left + fmod(left * p.d + p.f - left, float(p.a))))
	sc.free()
	if not behind or width != 960 or ticks[0] != 10 or not is_equal_approx(f0, -0.2) \
			or not is_equal_approx(f10, -2.2) or x != want_x:
		return "behind=%s caja=%d ticks=%d F %f -> %f X %f/%f" % [str(behind), width, ticks[0], f0, f10, x, want_x]
	return true


# g) Sin decorado no se crea el parallax; level.tscn solo tampoco falla.
func test_sin_decorado_no_hay_parallax() -> Variant:
	var sc: Node2D = SCENE.instantiate()
	var ok: bool = sc.setup(SCREEN, false)
	var none: bool = sc.parallax == null and sc.get_node_or_null("Parallax") == null
	var connections: int = sc.level.ticked.get_connections().size()
	sc.level.tick()
	sc.free()
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = SCREEN
	var loaded := lv.load_level("res://assets/final_fall/collision/act1.json",
		"res://assets/water/water.json", C.FRAME_FINAL_FALL_1, H.apply_ff_zone(lv, 1), LAYOUT_1)
	lv.tick()
	var count := lv.tick_count
	lv.free()
	if not ok or not none or connections != 0 or not loaded or count != 1:
		return "ok=%s sin parallax=%s conexiones=%d loaded=%s ticks=%d" % [str(ok), str(none), connections, str(loaded), count]
	return true


# h) En el árbol y fuera de él, al liberar la escena no quedan nodos.
func test_sin_fugas() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree activo"
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var sc: Node2D = SCENE.instantiate()
	tree.root.add_child(sc)
	if not sc.is_node_ready():
		sc._ready()
	sc.flush_staged_setup()
	sc.level.tick()
	var has_parallax: bool = sc.parallax != null and sc.parallax.pieces.size() == 12
	tree.root.remove_child(sc)
	sc.free()
	var px := _parallax(2)
	px.free()
	var got := [int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) - orphans,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - nodes]
	if not has_parallax or got != [0, 0]:
		return "parallax=%s, huérfanos/nodos de más: %s" % [str(has_parallax), str(got)]
	return true
