extends RefCounted
## A447: sierras y cuchillas oscilantes de Wood Works
## (docs/eventos/wood-works-objetos.md §6, A1 #95-#100, A2 #180-#186).

const ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const BLADES := preload("res://levels/wood_works/common/objects/blades.gd")
const CHARACTERS: Array[String] = ["sonic", "tails", "knuckles"]

const EXPECTED_COUNTS := {
	ACT_1: {
		"movingup": 10, "movingdown": 14, "movingsawup": 4, "movingsawdown": 5,
		"razor1": 5, "razor 2": 4, "razorleft": 0, "razorright": 0,
	},
	ACT_2: {
		"movingup": 5, "movingdown": 10, "movingsawup": 2, "movingsawdown": 3,
		"razor1": 7, "razor 2": 1, "razorleft": 4, "razorright": 3,
	},
}


static func _open(path: String, character := "sonic") -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(Vector2i(427, 240), false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok:
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _of(level: Level) -> Array:
	return level.zone_objects.filter(func(o: LevelObject) -> bool: return o.get_script() == BLADES)


static func _first(objs: Array, obj_name: String) -> LevelObject:
	for o: LevelObject in objs:
		if o.object_name == obj_name:
			return o
	return null


static func _place_player_at_blade(p: Player, blade: LevelObject) -> void:
	var box: Rect2i = blade.blade_box()
	p.set_pixel_position(box.position.x + box.size.x / 2, box.position.y + box.size.y / 2)
	p.grounded = false
	p.hurt = false
	p.dead = false
	p.invincible = false
	p.invulnerable_time = 0
	p.rings = 10
	p.shield = PlayerHealth.SHIELD_NONE
	p.xsp = 0
	p.ysp = 0


func test_toma_todos_los_objetos_y_respeta_orden() -> Variant:
	var errors := ""
	for path: String in EXPECTED_COUNTS:
		var scene := _open(path)
		if scene == null:
			return "%s no carga" % path
		var objs := _of(scene.level)
		var counts := {}
		var seen_saw := false
		for o: LevelObject in objs:
			counts[o.object_name] = int(counts.get(o.object_name, 0)) + 1
			if o.hurts:
				seen_saw = true
			elif seen_saw:
				errors += "%s: barra %s tras sierra; " % [path.get_file(), o.object_name]
		var want: Dictionary = EXPECTED_COUNTS[path]
		for name: String in want:
			var got := int(counts.get(name, 0))
			if got != int(want[name]):
				errors += "%s %s: %d (esperados %d); " % [path.get_file(), name, got, int(want[name])]
		for e: Dictionary in scene.level.inert_objects:
			if want.has(str(e["object"])):
				errors += "%s: %s sigue inerte; " % [path.get_file(), e["object"]]
		_close(scene)
	return true if errors == "" else errors


func test_movimiento_tick_a_tick_segun_guia() -> Variant:
	var scene := _open(ACT_2)
	var level: Level = scene.level
	var objs := _of(level)
	var errors := ""
	var r1 := _first(objs, "razor1")
	var r2 := _first(objs, "razor 2")
	var mup := _first(objs, "movingup")
	var msup := _first(objs, "movingsawup")
	var mdn := _first(objs, "movingdown")
	var msdn := _first(objs, "movingsawdown")
	var rl := _first(objs, "razorleft")
	var rr := _first(objs, "razorright")
	var tracked: Array[LevelObject] = [r1, r2, mup, msup, mdn, msdn, rl, rr]
	for t: int in range(1, 182):
		for o: LevelObject in tracked:
			o.step(level)
		if t == 1:
			if r1.angle_deg != 2 or r1.y != r1.spawn_y + roundi(sin(deg_to_rad(2.0)) * 10):
				errors += "razor1 t=1: ang=%d dy=%d; " % [r1.angle_deg, r1.y - r1.spawn_y]
			if r2.angle_deg != 2 or r2.y != r2.spawn_y - roundi(sin(deg_to_rad(2.0)) * 10):
				errors += "razor 2 t=1: ang=%d dy=%d; " % [r2.angle_deg, r2.y - r2.spawn_y]
			if mup.angle_deg != 1 or mup.y != mup.spawn_y + 32 or msup.y != msup.spawn_y + 32:
				errors += "Q55 t=1: ang=%d dy=%d/%d; " % [mup.angle_deg, mup.y - mup.spawn_y, msup.y - msup.spawn_y]
			if mdn.angle_deg != 1 or mdn.y != mdn.spawn_y - 32 or msdn.y != msdn.spawn_y - 32:
				errors += "Q56 t=1: ang=%d dy=%d/%d; " % [mdn.angle_deg, mdn.y - mdn.spawn_y, msdn.y - msdn.spawn_y]
			if rr.angle_deg != 1 or rr.y != rr.spawn_y + roundi(cos(deg_to_rad(1.0)) * 64):
				errors += "razorright t=1: ang=%d dy=%d; " % [rr.angle_deg, rr.y - rr.spawn_y]
			if rl.angle_deg != 1 or rl.y != rl.spawn_y - roundi(cos(deg_to_rad(1.0)) * 64):
				errors += "razorleft t=1: ang=%d dy=%d; " % [rl.angle_deg, rl.y - rl.spawn_y]
		elif t == 45:
			if r1.y != r1.spawn_y + 10 or r2.y != r2.spawn_y - 10:
				errors += "razor t=45: dy=%d/%d; " % [r1.y - r1.spawn_y, r2.y - r2.spawn_y]
		elif t == 90:
			if rr.y != rr.spawn_y or rl.y != rl.spawn_y:
				errors += "razorleft/right t=90: dy=%d/%d; " % [rl.y - rl.spawn_y, rr.y - rr.spawn_y]
		elif t == 91:
			if mup.y != mup.spawn_y or mdn.y != mdn.spawn_y:
				errors += "Q55/Q56 t=91: dy=%d/%d; " % [mup.y - mup.spawn_y, mdn.y - mdn.spawn_y]
		elif t == 180:
			if r1.angle_deg != 0 or r1.y != r1.spawn_y or r2.y != r2.spawn_y:
				errors += "razor t=180: ang=%d dy=%d/%d; " % [r1.angle_deg, r1.y - r1.spawn_y, r2.y - r2.spawn_y]
			if rr.y != rr.spawn_y - 64 or rl.y != rl.spawn_y + 64:
				errors += "razorleft/right t=180: dy=%d/%d; " % [rl.y - rl.spawn_y, rr.y - rr.spawn_y]
		elif t == 181:
			if mup.y != mup.spawn_y - 32 or mdn.y != mdn.spawn_y + 32:
				errors += "Q55/Q56 t=181: dy=%d/%d; " % [mup.y - mup.spawn_y, mdn.y - mdn.spawn_y]
	_close(scene)
	return true if errors == "" else errors


func test_contacto_dana_sierra_y_no_barra() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var scene := _open(ACT_2, character)
		var level: Level = scene.level
		var p: Player = scene.player
		var objs := _of(level)
		for name: String in ["movingup", "movingdown", "movingsawup", "movingsawdown", "razor1", "razor 2", "razorleft", "razorright"]:
			var b := _first(objs, name)
			b.loaded = true
			b.step(level)
			_place_player_at_blade(p, b)
			b.step(level)
			var want_hurt: bool = b.hurts
			if p.hurt != want_hurt:
				errors += "%s %s: hurt=%s (esperado %s); " % [character, name, p.hurt, want_hurt]
		# En forma Super no daña.
		var saw := _first(objs, "movingsawup")
		_place_player_at_blade(p, saw)
		p.set_meta("super", true)
		saw.step(level)
		p.remove_meta("super")
		if p.hurt:
			errors += "%s Super recibió daño; " % character
		_close(scene)
	return true if errors == "" else errors


func test_fase_fuera_de_camara_y_reset_spawn() -> Variant:
	var scene := _open(ACT_1)
	var level: Level = scene.level
	var p: Player = scene.player
	var errors := ""
	var saw := _first(_of(level), "movingsawup")
	saw.mark_obj_gone(saw.spawn_x + 2000)
	if saw.loaded:
		errors += "no se descargó lejos de cámara; "
	_place_player_at_blade(p, saw)
	for i in 10:
		saw.step(level)
	if saw.angle_deg != 10:
		errors += "ángulo no avanzó descargado: %d; " % saw.angle_deg
	if p.hurt:
		errors += "dañó estando descargada; "
	saw.reset_spawn()
	if saw.angle_deg != 0 or saw.y != saw.spawn_y or not saw.active:
		errors += "reset_spawn no restauró estado: ang=%d y=%d active=%s; " % [
			saw.angle_deg, saw.y, saw.active]
	_close(scene)
	return true if errors == "" else errors
