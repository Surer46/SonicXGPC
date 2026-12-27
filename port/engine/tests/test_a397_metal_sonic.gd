extends RefCounted
## A397: Metal Sonic del Acto 2 de Peak Panic (eventos #109-#140, #296, #297,
## #313-#318): qué toma del layout, persecución y bomba tick a tick, onda,
## embestida, disparadores que lo apagan y reinicio al reaparecer.

const C := preload("res://engine/physics_constants.gd")
const ACT_2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const METAL := preload("res://levels/peak_panic/act_2/boss/metal_sonic.gd")
const VIEW := Vector2i(427, 240)
const FAR := Vector2i(100, 9000)


static func _open(character: String) -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(ACT_2) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok:
		return scene
	scene.free()
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _metal(lv: Level) -> BossActor:
	for b: BossActor in lv.bosses:
		if b.get_script() == METAL:
			return b
	return null


static func _move(p: Player, at: Vector2i) -> void:
	p.set_pixel_position(at.x, at.y)


static func _steps(boss: BossActor, lv: Level, n: int) -> void:
	for i in n:
		boss.step(lv)


## Suelo liso bajo `from` (con hueco encima); devuelve la y de su cara superior.
static func _floor(map: LevelCollisionMap, from: Vector2i) -> int:
	var full := -1
	for i in map.tiles.size():
		var t: TileCollision = map.tiles[i]
		if range(16).all(func(col: int) -> bool: return t.height_at(col) == 16):
			full = i
			break
	var cx := maxi((from.x >> C.TILE_SHIFT) - 20, 0)
	var top := ((from.y + 100) >> C.TILE_SHIFT)
	map.fill_rect(cx, (from.y >> C.TILE_SHIFT) - 12, 40, top - (from.y >> C.TILE_SHIFT) + 12,
			LevelCollisionMap.EMPTY)
	map.fill_rect(cx, top, 40, 3, full)
	return top << C.TILE_SHIFT


func test_toma_sus_objetos_y_solo_con_sonic() -> Variant:
	var scene := _open("sonic")
	if scene == null:
		return "el acto no carga"
	var boss: Variant = _metal(scene.level)
	var errors := ""
	if boss == null:
		errors = "no sale Metal Sonic"
	else:
		var counts := [boss.spawn_rects.size(), boss.off_rects.size(), boss.charge_rects.size()]
		if counts != [4, 2, 1]:
			errors += "disparadores %s (se espera [4, 2, 1]); " % [counts]
		if boss.layout_ids().size() != 2:
			errors += "piezas %s; " % [boss.layout_ids()]
		if boss.ends_act() or boss.is_defeated():
			errors += "no es un jefe que se venza; "
		for e: Dictionary in scene.level.inert_objects:
			if str(e["object"]).to_lower().contains("metal"):
				errors += "queda inerte %s; " % e["object"]
	_close(scene)
	var tails := _open("tails")
	if tails == null:
		return "el acto no carga con Tails"
	if _metal(tails.level) != null:
		errors += "con Tails no debe salir; "
	_close(tails)
	return true if errors == "" else errors


func test_persecucion_bomba_y_retirada_tick_a_tick() -> Variant:
	var scene := _open("sonic")
	if scene == null:
		return "el acto no carga"
	var lv: Level = scene.level
	var p: Player = scene.player
	var boss: Variant = _metal(lv)
	var sounds: Array = []
	boss.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	var view := Vector2i(lv.camera.cam_x, lv.camera.view_y())
	_move(p, boss.spawn_rects[0].get_center())
	boss.step(lv)
	_move(p, FAR)
	var errors := ""
	var entry: Vector2i = C.METAL_ENTRY_OFFSET
	if boss.rel != entry + Vector2i(2, 1) or boss.spawn_rects.size() != 3 or sounds != ["dash"]:
		errors += "tick 1: rel %s, sonidos %s; " % [boss.rel, sounds]
	_steps(boss, lv, 199)
	if boss.rel != entry + Vector2i(400, 200):
		errors += "tick 200: rel %s; " % [boss.rel]
	_steps(boss, lv, 70)
	var placed := entry + Vector2i(330, 200)
	if boss.rel != placed:
		errors += "tick 270: rel %s; " % [boss.rel]
	_steps(boss, lv, 39)
	if not boss.bomb.is_empty() or boss.rel != placed:
		errors += "tick 309: ya hay bomba o se movió; "
	boss.step(lv)
	var from: Vector2i = view + placed
	if boss.bomb.is_empty() or Vector2i(boss.bomb["x"], boss.bomb["y"]) != from \
			or sounds.back() != "Something is falling":
		_close(scene)
		return errors + "tick 310: sin bomba en %s" % [from]
	var floor_y := _floor(lv.collision_map, from)
	boss.step(lv)
	if boss.bomb["x"] != from.x - 1 or boss.bomb["y_10"] != from.y * 10 - 15 or boss.bomb["vy_5"] != -14:
		errors += "bomba tick 1: %s; " % [boss.bomb]
	boss.step(lv)
	if boss.bomb["y_10"] != from.y * 10 - 29 or boss.bomb["angle_5"] != 3:
		errors += "bomba tick 2: %s; " % [boss.bomb]
	var last := {}
	for i in 200:
		if boss.bomb.is_empty():
			break
		last = boss.bomb.duplicate()
		boss.step(lv)
	if last.is_empty() or not boss.bomb.is_empty():
		_close(scene)
		return errors + "la bomba no explota"
	if last["y"] + C.METAL_BOMB_FOOT < floor_y or last["vy_5"] > 50 or last["spin_5"] > 40:
		errors += "explota en %s con suelo %d; " % [last, floor_y]
	if boss.shake_ticks != 149 or boss.debris.size() != 5 or boss.blast.is_empty() \
			or sounds.back() != "S3K_4E":
		errors += "impacto: sacudida %d, restos %d, sonidos %s; " % [boss.shake_ticks,
				boss.debris.size(), sounds]
	# La onda lanza una sola vez.
	_move(p, Vector2i(boss.blast["x"], boss.blast["y"]))
	p.grounded = true
	var left: int = boss.rel.x
	boss.step(lv)
	if p.ysp != -0xA00 or p.grounded:
		errors += "onda: ysp %d; " % p.ysp
	p.ysp = 0
	boss.step(lv)
	if p.ysp != 0:
		errors += "la onda lanza dos veces; "
	if boss.rel.x != left - 8:
		errors += "retirada: rel.x %d desde %d; " % [boss.rel.x, left]
	_move(p, FAR)
	_steps(boss, lv, 77)
	if not boss.visible_parts()[0]["shown"]:
		errors += "se va antes de 80 ticks; "
	boss.step(lv)
	if boss.visible_parts()[0]["shown"]:
		errors += "sigue a la vista tras 80 ticks; "
	_close(scene)
	return true if errors == "" else errors


func test_embestida_apagado_y_reaparicion() -> Variant:
	var scene := _open("sonic")
	if scene == null:
		return "el acto no carga"
	var lv: Level = scene.level
	var p: Player = scene.player
	var boss: Variant = _metal(lv)
	var sounds: Array = []
	boss.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	var view := Vector2i(lv.camera.cam_x, lv.camera.view_y())
	var errors := ""
	_move(p, boss.charge_rects[0].get_center())
	boss.step(lv)
	_move(p, FAR)
	var start := view + Vector2i(-29 + 8, 50)
	if boss.charge.is_empty() or Vector2i(boss.charge["x"], boss.charge["y"]) != start:
		_close(scene)
		return "embestida: %s (se espera %s)" % [boss.charge, start]
	_move(p, start + Vector2i(8, 0))
	p.invulnerable_time = 0
	p.grounded = true
	boss.step(lv)
	if boss.charge["x"] != start.x + 8 or p.xsp != -0x200 or p.ysp != -0x400 or p.grounded \
			or sounds != ["Sound_Hurt"]:
		errors += "choque: v (%d, %d), sonidos %s; " % [p.xsp, p.ysp, sounds]
	_move(p, FAR)
	_steps(boss, lv, 60)
	if not boss.charge.is_empty():
		errors += "la embestida no sale de la vista; "
	_move(p, boss.off_rects[0].get_center())
	boss.step(lv)
	_move(p, boss.spawn_rects[0].get_center())
	boss.step(lv)
	if boss.visible_parts()[0]["shown"]:
		errors += "entra con los disparadores apagados; "
	_move(p, FAR)
	boss.on_player_respawn(p, lv)
	if boss.spawns_off or boss.spawn_rects.size() != 4 or boss.charge_rects.size() != 1:
		errors += "la reaparición no rearma los disparadores; "
	_move(p, boss.spawn_rects[0].get_center())
	boss.step(lv)
	if not boss.visible_parts()[0]["shown"]:
		errors += "tras reaparecer no vuelve a entrar; "
	_close(scene)
	return true if errors == "" else errors
