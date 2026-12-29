extends RefCounted
## A478: escala vertical de piezas y destello de Wood Works Acto 1.

const EFFECTS := preload("res://engine/presentation/level/level_effects.gd")
const VIEW := Vector2i(427, 240)
const WW1 := "res://levels/wood_works/act_1/wood_works_1.tscn"


func test_scale_y_y_handle_del_destello() -> Variant:
	var scene: Node2D = (load(WW1) as PackedScene).instantiate()
	scene.setup(VIEW, true, InputSource.new())
	var view: LevelObjectsView = scene.objects_view
	if view == null:
		scene.free()
		return "Wood Works Acto 1 sin objects_view"
	var errors := ""
	var part := {"key": "a478_scale", "handle": 1176, "layer": 0, "x": 0, "y": 0,
			"scale_y": 3.0}
	var drawn: LevelObjectsView.Entry = view._put_part(part, true)
	if drawn == null or not is_equal_approx(drawn.sprite.scale.y, 3.0):
		errors += "scale_y 3 no aplicado; "
	part = {"key": "a478_plain", "handle": 1176, "layer": 0, "x": 0, "y": 0}
	drawn = view._put_part(part, true)
	if drawn == null or not is_equal_approx(drawn.sprite.scale.y, 1.0):
		errors += "pieza sin scale_y no conserva escala 1; "
	var eggman: BossActor = null
	for boss: BossActor in scene.level.bosses:
		if boss.get_script().resource_path == "res://levels/wood_works/act_1/boss/eggman_drill.gd":
			eggman = boss
			break
	if eggman == null:
		errors += "jefe ausente; "
	else:
		eggman.flash_on = true
		view.tick()
		var flash: ColorRect = view.effects.boss_flash_rect()
		if flash == null:
			errors += "destello del jefe no creado; "
	var animations: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/wood_works/animations.json"))
	for frame: int in [13, 14]:
		var found := false
		for obj: Dictionary in animations["objects"]:
			if int(obj.get("object_handle", -1)) == EFFECTS.BOSS_FLASH_HANDLES[frame]:
				found = obj.get("object_name", "") == "Boss Destroy" and float(frame) in obj.get("frames", [])
				break
		if not found:
			errors += "handle %d no es Boss Destroy en frame %d; " % [EFFECTS.BOSS_FLASH_HANDLES[frame], frame]
	scene.free()
	AudioCatalog.set_zone("")
	return true if errors == "" else errors
