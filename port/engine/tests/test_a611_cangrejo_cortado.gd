extends RefCounted
## A611: en la pelea del cangrejo la pantalla corta siempre el casco por abajo, en
## cualquier tamaño de vista, sin cambiar la pelea.

const C := preload("res://engine/physics_constants.gd")
const FANG := preload("res://levels/peak_panic/act_2/boss/fang_vehicle.gd")
const T := preload("res://engine/tests/test_a610_fang_obligatorio.gd")
const LAYOUT := "res://assets/peak_panic/layout/act2.json"
const VIEWS: Array[Vector2i] = [Vector2i(320, 224), Vector2i(427, 240), Vector2i(533, 240),
	Vector2i(570, 240)]
const START := Vector2i(20915, 4761)
## px de cada imagen por debajo de su ancla (manifest.json: 5520, 5522, 5521, 5517).
const CLAW_BOTTOMS := {"pp_fang2_lclaw_r": 14, "pp_fang2_lclaw_l": 17,
	"pp_fang2_rclaw_l": 14, "pp_fang2_rclaw_r": 17}
## px de las bolas (imagen 5553) por encima de su hotspot.
const BALL_TOP := 8
const CLAW_TOPS := {"pp_fang2_lclaw_r": 65, "pp_fang2_lclaw_l": 66,
	"pp_fang2_rclaw_l": 65, "pp_fang2_rclaw_r": 66}


## La pelea sin la subida de A611: la de antes.
class NoRise:
	extends "res://levels/peak_panic/act_2/boss/fang_vehicle.gd"

	func _step_view_rise(_level: Level) -> void:
		pass


static func _enter(scene: Node2D) -> BossActor:
	var level: Level = scene.level
	var p := T._place(level, START)
	p.grounded = true
	p.gsp = 0x300
	return T._boss(level)


static func _view_end(level: Level, boss: BossActor) -> int:
	return level.camera.view_y() + level.camera.screen_size().y + boss.shake_offset().y


## Comprueba un tick de la entrada o de la pelea; devuelve el primer fallo.
static func _check(level: Level, boss: BossActor) -> String:
	var cam := level.camera
	var end := _view_end(level, boss)
	var final_end: int = cam.cam_y + cam.screen_size().y - boss.arena.camera_rise_cap()
	var claw_ends := [-100000, -100000]
	for d: Dictionary in boss.visible_parts():
		var key := str(d["key"])
		if not d.get("shown", true):
			continue
		if key == "pp_fang2_body" and boss.body_rect().end.y <= end:
			return "casco flotando: %d, vista %d (boss.y %d)" % [boss.body_rect().end.y, end, boss.y]
		if CLAW_BOTTOMS.has(key):
			var side := 0 if key.begins_with("pp_fang2_l") else 1
			claw_ends[side] = maxi(claw_ends[side], int(d["y"]) + CLAW_BOTTOMS[key])
	for i in 2:
		# En pantalla nunca más arriba que donde quedará, y en reposo queda cortada.
		var c: Variant = boss.claws[i]
		var screen: int = claw_ends[i] - (cam.view_y() + cam.screen_size().y)
		if claw_ends[i] > -100000 and screen < c.y + 14 - final_end:
			return "pinza %d alta: %d < %d" % [i, screen, c.y + 14 - final_end]
		if c.home.y + C.PP_FANG2_BALL_OFFSET.y - BALL_TOP < final_end:
			return "bola %d en reposo se ve (vista %d)" % [i, final_end]
		if c.home.y + 14 <= final_end:
			return "pinza %d en reposo se ve entera (%d, vista %d)" % [i, c.home.y + 14, final_end]
	var p: Player = level.players[0]
	if p.pixel_y() - p.height_radius < cam.view_y() or p.pixel_y() + p.height_radius > end + 3:
		return "Knuckles fuera: %d, vista %d..%d" % [p.pixel_y(), cam.view_y(), end]
	return ""


## Entrada y pelea hasta la derrota; en `resizes` (tick -> vista) cambia la pantalla.
static func _play(view: Vector2i, resizes := {}) -> String:
	var scene := T._open("knuckles", view)
	var level: Level = scene.level
	var boss := _enter(scene)
	var pad := level.players[0].input_source as T.Pad
	var error := ""
	var emerged := 0
	var first := true
	for i in 900:
		if resizes.has(i):
			level.camera.resize(resizes[i])
		if boss.arena.fight_on and i % 90 == 0:
			pad.state.jump_pressed = true
		pad.state.jump_held = boss.arena.fight_on and i % 90 < 40
		T._run(level, 1)
		if not boss.arena.entry_started:
			continue
		if first:
			first = false
			for d: Dictionary in boss.visible_parts():
				if CLAW_TOPS.has(str(d["key"])) \
						and int(d["y"]) - CLAW_TOPS[str(d["key"])] < _view_end(level, boss) - 3:
					error = "la pinza no sale de fuera: %d, vista %d" % [d["y"], _view_end(level, boss)]
		if boss.emerged:
			emerged += 1
		if error == "":
			error = _check(level, boss)
			if error != "":
				error = "tick %d: %s" % [i, error]
	if emerged < 400:
		error += " casco fuera solo %d ticks" % emerged
	T._close(scene)
	return "" if error == "" else "%s: %s; " % [view, error]


func test_el_casco_se_corta_en_las_cuatro_vistas() -> Variant:
	var got := ""
	for view: Vector2i in VIEWS:
		got += _play(view)
	return true if got == "" else got


func test_la_vista_cambia_de_tamano() -> Variant:
	var got := _play(Vector2i(427, 240), {40: Vector2i(320, 224), 200: Vector2i(570, 240),
		330: Vector2i(320, 224), 500: Vector2i(533, 240)})
	got += _play(Vector2i(320, 224), {30: Vector2i(427, 240), 300: Vector2i(427, 270),
		450: Vector2i(320, 224)})
	return true if got == "" else got


func test_al_vencer_vuelve_sin_saltos() -> Variant:
	var got := ""
	for view: Vector2i in VIEWS:
		var scene := T._open("knuckles", view)
		var level: Level = scene.level
		var boss := _enter(scene)
		var last := 0
		var pilot_bottom := 100000
		for i in 700:
			if i == 300:
				boss.hits_left = 0
			T._run(level, 1)
			var view_y := level.camera.view_y()
			if i > 300 and absi(view_y - last) > 3:
				got += "%s: salto de %d en el tick %d; " % [view, view_y - last, i]
			last = view_y
			for d: Dictionary in boss.visible_parts():
				if str(d["key"]) == "pp_fang2_pilot" and d["shown"] and boss.arena.fight_on:
					pilot_bottom = int(d["y"]) + 23 - view_y
			if boss.pilot_gone and pilot_bottom != 100000:
				if pilot_bottom > 3:
					got += "%s: Fang desaparece a la vista (%d px); " % [view, pilot_bottom]
				pilot_bottom = 100000
		if level.camera.arena_offset_y != 0 or boss.arena.returning:
			got += "%s: la vista no vuelve (%d); " % [view, level.camera.arena_offset_y]
		T._close(scene)
	return true if got == "" else got


## Las mismas posiciones, golpes, tiempos y disparos que sin la subida.
func test_la_pelea_no_cambia() -> Variant:
	var with_rise := _trace(false)
	var before := _trace(true)
	if with_rise.size() != before.size():
		return "tamaños %d / %d" % [with_rise.size(), before.size()]
	for i in before.size():
		if with_rise[i] != before[i]:
			return "tick %d: %s / antes %s" % [i, with_rise[i], before[i]]
	return true


static func _trace(old: bool) -> Array:
	var scene := T._open("knuckles")
	var level: Level = scene.level
	if old:
		var found := {}
		for e: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))["objects"]:
			found[str(e["object"])] = e
		var boss := NoRise.new()
		boss.call("_setup", found)
		level.bosses[level.bosses.find(T._boss(level))] = boss
	var fang: BossActor = level.bosses.filter(
		func(b: BossActor) -> bool: return b is NoRise or b.get_script() == FANG)[0]
	var p := T._place(level, START)
	p.grounded = true
	p.gsp = 0x300
	var trace: Array = []
	for i in 900:
		if i == 700:
			fang.hits_left = 0
		T._run(level, 1)
		trace.append([fang.snapshot(), p.pixel_x(), p.pixel_y()])
	T._close(scene)
	return trace


func test_final_fall_mantiene_su_subida() -> Variant:
	var fang := FangBoss.create(-1, "fangstart", 0, 0)
	var rise := fang.camera_rise_cap()
	return true if rise == C.FANG_CAMERA_RISE_MAX and rise == 50 else "tope %d" % rise
