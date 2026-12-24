extends RefCounted
## A287: en Final Fall 2 el Monitor_SuperForm id 148 pasa a ser la pluma
## (Monitor_Feather 2): contenido, caja (imagen 1773), estática, rota y efecto.

const C := preload("res://engine/physics_constants.gd")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const LAYOUT_1 := "res://assets/final_fall/layout/act1.json"
const LAYOUT_2 := "res://assets/final_fall/layout/act2.json"
const SCREEN := Vector2i(400, 240)

const FEATHER_POS := Vector2i(4644, 858)
const FEATHER_BOX_PATH := "res://assets/final_fall/images/1773.png"
const FEATHER_STATIC_PATH := "res://assets/final_fall/images/2294.png"
const BROKEN_PATH := "res://assets/final_fall/images/79.png"
const SUPER_BOX_PATH := "res://assets/ui/hud/caja_super.png"
const SUPER_FRAME_PATH := "res://assets/final_fall/images/712.png"


static func _scene() -> Node2D:
	var sc: Node2D = SCENE_2.instantiate()
	sc.setup(SCREEN, false, ReplayInput.new())
	return sc


static func _tex_path(sprite: Sprite2D) -> String:
	return sprite.texture.resource_path if sprite != null and sprite.texture != null else ""


func test_acto2_pluma_y_acto1_intacto() -> Variant:
	if C.MONITOR_CONTENT_FIXES != {10: {148: "feather"}}:
		return "MONITOR_CONTENT_FIXES: %s" % str(C.MONITOR_CONTENT_FIXES)
	var res2 := ObjectLoader.load_layout(LAYOUT_2)
	if not res2.ok:
		return "el Acto 2 no carga"
	var feathers: Array = []
	for m: Monitor in res2.monitors:
		if m.x < 0:
			continue
		if m.content == "super_form":
			return "Acto 2: super_form dentro del mapa (id=%d, %d,%d)" % [m.id, m.x, m.y]
		if m.content == "feather":
			feathers.append(m)
	if feathers.size() != 1:
		return "Acto 2: monitores feather dentro del mapa=%d, esperado 1" % feathers.size()
	var f: Monitor = feathers[0]
	if Vector2i(f.x, f.y) != FEATHER_POS:
		return "Acto 2: feather en (%d,%d), esperado %s" % [f.x, f.y, str(FEATHER_POS)]
	var res1 := ObjectLoader.load_layout(LAYOUT_1)
	if not res1.ok:
		return "el Acto 1 no carga"
	var data1: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_1))
	var expected := {}
	for e: Dictionary in data1["objects"]:
		if str(e["kind"]) == "monitor":
			expected[int(e["id"])] = str((e["params"] as Dictionary)["content"])
	for m: Monitor in res1.monitors:
		if str(expected.get(m.id, "")) != m.content:
			return "Acto 1: monitor id=%d cambió a %s (layout %s)" % [
				m.id, m.content, str(expected.get(m.id, ""))]
	return true


func test_caja_pluma_estatica_y_rota() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var m: Monitor = null
	for mon: Monitor in level.monitors:
		if mon.x >= 0 and mon.content == "feather":
			m = mon
			break
	if m == null:
		sc.free()
		return "Acto 2: no hay monitor feather dentro del mapa"
	var v: LevelObjectsView = VIEW.new()
	v.culling = false
	v.effects_enabled = false
	v.setup(level)
	var error := ""
	var path0 := _tex_path(v.sprite_of(m.get_instance_id()))
	if path0 != FEATHER_BOX_PATH:
		error = "caja feather usa %s, esperado %s" % [path0, FEATHER_BOX_PATH]
	elif path0 == SUPER_BOX_PATH or path0 == SUPER_FRAME_PATH:
		error = "caja feather dibuja la de Super: %s" % path0
	if error == "":
		for _i in 14:
			v.tick()
		var static_path := _tex_path(v.sprite_of(m.get_instance_id()))
		if static_path != FEATHER_STATIC_PATH:
			error = "cuadro estático de la pluma usa %s, esperado %s" % [
				static_path, FEATHER_STATIC_PATH]
	if error == "":
		m.broken = true
		v.tick()
		var broken_path := _tex_path(v.sprite_of(m.get_instance_id()))
		if broken_path != BROKEN_PATH:
			error = "caja rota usa %s, esperado %s" % [broken_path, BROKEN_PATH]
	v.free()
	sc.free()
	return true if error == "" else error


func test_romper_monitor_acto2_da_pluma() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var m: Monitor = null
	for mon: Monitor in level.monitors:
		if mon.x >= 0 and mon.content == "feather":
			m = mon
			break
	if m == null:
		sc.free()
		return "Acto 2: no hay monitor feather dentro del mapa"
	var anchor := Node2D.new()
	anchor.position = Vector2(m.x, m.y)
	sc.add_child(anchor)
	level.camera.target = anchor
	level.camera.reset_to_target()
	p.invulnerable_time = 1000
	p.feather = false
	p.feather_time = 0
	m.breaker = p
	m.break_pending = true
	var n := 0
	while not m.effect_done and n < 100:
		level.tick()
		n += 1
	var got := [m.broken, m.effect_done, p.feather, p.feather_time]
	var err := ""
	if got != [true, true, true, C.FEATHER_TIME]:
		err = "romper feather (%d ticks): %s, esperado [true, true, true, %d]" % [
			n, str(got), C.FEATHER_TIME]
	sc.free()
	return true if err == "" else err
