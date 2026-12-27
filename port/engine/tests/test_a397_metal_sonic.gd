extends RefCounted
## A397: Metal Sonic del Acto 2 de Peak Panic (eventos #109-#140, #296, #297,
## #313-#318): qué toma del layout, persecución y bomba tick a tick, onda,
## embestida, disparadores que lo apagan y reinicio al reaparecer.

const C := preload("res://engine/physics_constants.gd")
const ACT_2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const METAL := preload("res://levels/peak_panic/act_2/boss/metal_sonic.gd")
const VIEW := Vector2i(427, 240)
const FAR := Vector2i(100, 9000)

## Celdas del mapa antes de la prueba: _floor() pinta en el mapa en caché, que
## comparten las demás pruebas del acto, y _close() las devuelve.
static var _cells: Array[PackedInt32Array] = []


static func _open(character: String) -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(ACT_2) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok:
		var map: LevelCollisionMap = scene.level.collision_map
		_cells = [map.cells_a.duplicate(), map.cells_b.duplicate()]
		return scene
	scene.free()
	return null


static func _close(scene: Node2D) -> void:
	var map: LevelCollisionMap = scene.level.collision_map
	map.cells_a = _cells[0]
	map.cells_b = _cells[1]
	scene.free()
	AudioCatalog.set_zone("")


static func _metal(lv: Level) -> BossActor:
	for b: BossActor in lv.bosses:
		if b.get_script() == METAL:
			return b
	return null


static func _move(p: Player, at: Vector2i) -> void:
	p.set_pixel_position(at.x, at.y)


## Avanza n ticks; en `seen` queda lo que había en el tick del impacto.
static func _steps(boss: BossActor, lv: Level, n: int, seen: Array = []) -> void:
	for i in n:
		var before: Dictionary = boss.bomb.duplicate()
		boss.step(lv)
		if seen.is_empty() and not boss.blast.is_empty():
			seen.append({"bomb": before, "shake": boss.shake_ticks, "debris": boss.debris.size()})


## Suelo liso en la fila de `top_y` (con 768 px de hueco encima); devuelve la y de
## su cara superior.
static func _floor(map: LevelCollisionMap, center_x: int, top_y: int) -> int:
	var full := -1
	for i in map.tiles.size():
		var t: TileCollision = map.tiles[i]
		if range(16).all(func(col: int) -> bool: return t.height_at(col) == 16):
			full = i
			break
	var cx := maxi((center_x >> C.TILE_SHIFT) - 30, 0)
	var top := top_y >> C.TILE_SHIFT
	map.fill_rect(cx, maxi(top - 48, 0), 60, top - maxi(top - 48, 0), LevelCollisionMap.EMPTY)
	map.fill_rect(cx, top, 60, 3, full)
	return top << C.TILE_SHIFT


static func _bob_y(boss: BossActor, base: int) -> int:
	return floori(base + cos(deg_to_rad(boss.bob_angle)) * 4.0)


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
	var from := view + Vector2i(185, -40)
	if boss.entry.is_empty() or Vector2i(boss.entry["x"], boss.entry["y"]) != from + Vector2i(2, 1) \
			or boss.spawn_rects.size() != 3 or sounds != ["dash"] or boss.visible_parts()[0]["shown"]:
		errors += "tick 1: entrada %s, sonidos %s; " % [boss.entry, sounds]
	_steps(boss, lv, 198)
	if boss.entry.is_empty() or Vector2i(boss.entry["x"], boss.entry["y"]) != from + Vector2i(398, 199):
		errors += "tick 199: entrada %s; " % [boss.entry]
	boss.step(lv)
	# Sale a 50 px del borde derecho con la bomba a 16 px.
	if not boss.entry.is_empty() or not boss.visible_parts()[0]["shown"] or boss.rel.x != VIEW.x + 50 \
			or boss.bomb.is_empty() or boss.bomb["rel_x"] != VIEW.x + 34:
		errors += "tick 200: rel %s, bomba %s; " % [boss.rel, boss.bomb]
	_steps(boss, lv, 70)
	var placed := VIEW.x - 20
	if boss.rel.x != placed or boss.bomb["rel_x"] != placed - 16:
		errors += "tick 270: rel %s; " % [boss.rel]
	if boss.rel.y != _bob_y(boss, 40) or boss.bomb["rel_y"] != _bob_y(boss, 30):
		errors += "vaivén: rel %s, bomba %d, ángulo %d; " % [boss.rel, boss.bomb["rel_y"], boss.bob_angle]
	_steps(boss, lv, 39)
	if boss.bomb["dropped"] or boss.rel.x != placed:
		errors += "tick 309: ya soltó la bomba o se movió; "
	var held: int = boss.bomb["rel_y"]
	boss.step(lv)
	# Tick 310: la suelta y ya cae (-1,5 px truncado a -2).
	if not boss.bomb["dropped"] or boss.bomb["rel_x"] != placed - 17 or boss.bomb["rel_y"] != held - 2 \
			or boss.bomb["vy_5"] != -14 or sounds.back() != "Something is falling":
		_close(scene)
		return errors + "tick 310: bomba %s desde %d" % [boss.bomb, held]
	var floor_y := _floor(lv.collision_map, view.x + placed, view.y + 200)
	var seen: Array = []
	_steps(boss, lv, 1, seen)
	if boss.bomb["rel_y"] != held - 4 or boss.bomb["angle_5"] != 3 or boss.bomb["angle"] != 0:
		errors += "bomba tick 2: %s; " % [boss.bomb]
	# Se gira cuando la bomba cae, 30 ticks, y se va en 40.
	var turn := 0
	while boss.phase == METAL.Phase.BOMB and turn < 60:
		turn += 1
		_steps(boss, lv, 1, seen)
	if turn != 15 or boss.visible_parts()[0]["anim"] != 1 or boss.bomb["angle"] <= 180:
		errors += "giro a los %d ticks, bomba %s; " % [turn, boss.bomb]
	_steps(boss, lv, 29, seen)
	if boss.phase != METAL.Phase.TURN or boss.rel.x != placed:
		errors += "se va antes de 30 ticks; "
	_steps(boss, lv, 2, seen)
	if boss.visible_parts()[0]["anim"] != 2 or boss.rel.x != placed - 4 \
			or boss.rel.y != _bob_y(boss, 40) - 2:
		errors += "retirada: rel %s; " % [boss.rel]
	_steps(boss, lv, 38, seen)
	if not boss.visible_parts()[0]["shown"]:
		errors += "se va antes de 40 ticks; "
	_steps(boss, lv, 1, seen)
	if boss.visible_parts()[0]["shown"]:
		errors += "sigue a la vista tras 40 ticks; "
	_steps(boss, lv, 100, seen)
	if seen.is_empty() or not boss.bomb.is_empty():
		_close(scene)
		return errors + "la bomba no explota"
	var last: Dictionary = seen[0]["bomb"]
	if last["y"] + C.METAL_BOMB_FOOT + 5 < floor_y or last["vy_5"] > 50 or last["spin_5"] > 40:
		errors += "explota en %s con suelo %d; " % [last, floor_y]
	if seen[0]["shake"] != 149 or seen[0]["debris"] != 5 or not sounds.has("S3K_4E"):
		errors += "impacto: %s, sonidos %s; " % [seen[0], sounds]
	# La onda espera a que la toquen y lanza una sola vez.
	_steps(boss, lv, 60)
	if boss.blast.is_empty():
		_close(scene)
		return errors + "la onda desaparece sola"
	_move(p, Vector2i(boss.blast["x"], boss.blast["y"]))
	p.grounded = true
	boss.step(lv)
	if p.ysp != -0xA00 or p.grounded or not boss.blast.is_empty():
		errors += "onda: ysp %d; " % p.ysp
	_close(scene)
	return true if errors == "" else errors


func test_embestida_sube_desde_abajo() -> Variant:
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
	p.xsp = 0
	boss.step(lv)
	if not boss.charge.is_empty():
		errors += "embiste a un jugador parado; "
	p.xsp = 0x300
	boss.step(lv)
	var at := Vector2i(view.x + 200, view.y + VIEW.y + 50)
	if boss.charge.is_empty() or boss.charge["y"] != at.y - 8 or sounds != ["dash"]:
		_close(scene)
		return errors + "embestida: %s, sonidos %s" % [boss.charge, sounds]
	_move(p, Vector2i(at.x, view.y + 100))
	p.invulnerable_time = 0
	p.grounded = true
	var ticks := 1
	while p.xsp > 0 and ticks < 40:
		ticks += 1
		boss.step(lv)
	if boss.charge["x"] != at.x or boss.charge["y"] != at.y - 8 * ticks or p.xsp != -0x200 \
			or p.ysp != -0x400 or p.grounded or sounds != ["dash", "Sound_Hurt"]:
		errors += "choque en el tick %d: %s, v (%d, %d), sonidos %s; " % [ticks, boss.charge, p.xsp,
				p.ysp, sounds]
	_move(p, FAR)
	# 240 + 50 + 100 = 390 px: desaparece en el tick 49.
	_steps(boss, lv, 48 - ticks)
	if boss.charge.is_empty():
		errors += "la embestida desaparece antes de tiempo; "
	boss.step(lv)
	if not boss.charge.is_empty():
		errors += "la embestida no sale de la vista; "
	_close(scene)
	return true if errors == "" else errors


func test_apagado_y_reaparicion() -> Variant:
	var scene := _open("sonic")
	if scene == null:
		return "el acto no carga"
	var lv: Level = scene.level
	var p: Player = scene.player
	var boss: Variant = _metal(lv)
	var errors := ""
	_move(p, boss.spawn_rects[0].get_center())
	boss.step(lv)
	_move(p, boss.off_rects[0].get_center())
	boss.step(lv)
	if not boss.entry.is_empty() or boss.phase != METAL.Phase.IDLE or not boss.spawn_rects.is_empty():
		errors += "el apagado no cancela la entrada; "
	_move(p, FAR)
	boss.on_player_respawn(p, lv)
	if boss.spawn_rects.size() != 4 or boss.off_rects.size() != 2 or boss.charge_rects.size() != 1:
		errors += "la reaparición no rearma los disparadores; "
	_move(p, boss.spawn_rects[0].get_center())
	boss.step(lv)
	_move(p, boss.spawn_rects[0].get_center())
	boss.step(lv)
	# #109: el segundo disparador se gasta sin reiniciar la entrada.
	if boss.spawn_rects.size() != 2 or boss.phase_ticks != 2:
		errors += "disparador en marcha: quedan %d, tick %d; " % [boss.spawn_rects.size(),
				boss.phase_ticks]
	_close(scene)
	return true if errors == "" else errors
