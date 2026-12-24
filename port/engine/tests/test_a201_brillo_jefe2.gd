extends RefCounted
## A201: brillo del fuego de los meteoritos y de los láseres de Eggman en Final
## Fall 2 (F10). 1274 (Active 73, ADD 0x9), 1172 y 1310 (Active object 11 / 10,
## OR 0x5) se dibujan con el material aditivo compartido de BlendTable; la roca
## (Meteor Debri 2) y el cuerpo de Eggman (Active 64) siguen sin material.

const H := preload("res://engine/tests/helpers.gd")
const SCENE_2 :=preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const SCREEN := Vector2i(426, 240)
const EPS := 0.0001


static func _scene() -> Node:
	var s: Node = SCENE_2.instantiate()
	s.setup(SCREEN, true, ReplayInput.new())
	return s


static func _is_add(sprite: Sprite2D, shared: CanvasItemMaterial) -> bool:
	if sprite == null or sprite.material == null:
		return false
	var mat := sprite.material as CanvasItemMaterial
	return mat != null and mat.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD \
		and is_same(sprite.material, shared) and absf(sprite.modulate.a - 1.0) <= EPS


static func _is_normal(sprite: Sprite2D) -> bool:
	return sprite != null and sprite.material == null \
		and absf(sprite.modulate.a - 1.0) <= EPS


func test_jefe2_fuego_y_lasers_brillan_roca_y_cuerpo_no() -> Variant:
	var s := _scene()
	var lv: Level = s.level
	var boss: FinalFallAct2Boss = H.zone_boss(lv)
	var view: LevelObjectsView = s.objects_view
	if boss == null:
		s.free()
		return "Final Fall 2 sin jefe de zona"
	view.culling = false
	boss.started = true
	boss.visible = true
	# Piezas mínimas para que visible_parts() dibuje cada handle por su camino real.
	boss.dust = [{"x": 13700, "y": 1300, "age": 0, "n": 101}]
	boss.rocks = [{"x": 13720, "y": 1300, "x_sub": 13720 << 8, "y_sub": 1300 << 8,
		"vx": 0, "vy": 0, "dir": 0, "n": 102}]
	boss.shots = [
		{"x": 13740, "y": 1300, "x_sub": 13740 << 8, "dir": 1, "n": 103},
		{"x": 13760, "y": 1300, "x_sub": 13760 << 8, "dir": -1, "n": 104},
	]
	view.tick()
	var shared := BlendTable.shared_add_material()
	var fire: Sprite2D = view.sprite_of("zboss_101")
	var rock: Sprite2D = view.sprite_of("zboss_102")
	var laser_r: Sprite2D = view.sprite_of("zboss_103")
	var laser_l: Sprite2D = view.sprite_of("zboss_104")
	var body: Sprite2D = view.sprite_of("zboss_body")
	var errors: Array = []
	if not _is_add(fire, shared):
		errors.append("fuego 1274 sin BLEND_MODE_ADD compartido")
	if not _is_add(laser_r, shared):
		errors.append("láser derecho 1310 sin BLEND_MODE_ADD compartido")
	if not _is_add(laser_l, shared):
		errors.append("láser izquierdo 1172 sin BLEND_MODE_ADD compartido")
	if not _is_normal(rock):
		errors.append("roca 1281 con material o alfa cambiada")
	if not _is_normal(body):
		errors.append("cuerpo de Eggman 1254 con material o alfa cambiada")
	for par: Array in [[fire, "fuego"], [rock, "roca"], [laser_r, "láser derecho"],
			[laser_l, "láser izquierdo"], [body, "cuerpo"]]:
		var sp: Sprite2D = par[0]
		if sp == null or not sp.visible or sp.texture == null:
			errors.append("%s no se dibuja" % par[1])
	s.free()
	return true if errors.is_empty() else "; ".join(errors)
