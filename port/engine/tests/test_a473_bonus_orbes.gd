extends RefCounted
## A473: orbes, anillos, escudos, vida, peligro y combo de las fases de bonus.
## Guía: docs/eventos/bonus-stages.md, §2.1, §2.2 y §5.2.

const AREA := Rect2i(0, 0, 4000, 2000)
const AT := Vector2i(1000, 900)
const ORB_BOX := Rect2i(-8, -8, 17, 17)
const HAZARD_BOX := Rect2i(-29, -29, 58, 58)
const SHIELD_BOX := Rect2i(-13, -13, 26, 26)


static func _flight(at := AT, speed := 300) -> BonusFlight:
	var f := BonusFlight.new(AREA, at, 6)
	f.ticks = 240
	f.speed = speed
	return f


func test_recogibles_y_senales() -> Variant:
	var combo := BonusCombo.new(60)
	var items := BonusItems.new(combo)
	var log: Array = []
	items.blue_orb_collected.connect(func(pts: int, p: Vector2i) -> void:
		log.append(["blue", pts, p]))
	items.red_orb_hit.connect(func(p: Vector2i) -> void:
		log.append(["red", p]))
	items.green_orb_collected.connect(func(s: int, p: Vector2i) -> void:
		log.append(["green", s, p]))
	items.ring_collected.connect(func(n: int, p: Vector2i) -> void:
		log.append(["ring", n, p]))
	items.shield_collected.connect(func(t: int, p: Vector2i) -> void:
		log.append(["shield", t, p]))
	items.life_collected.connect(func(p: Vector2i) -> void:
		log.append(["life", p]))

	# 1) Orbe azul: 10 pts, combo sube a 1 (linkchain 0).
	items.add_item("blue_orb", AT, ORB_BOX)
	items.step(_flight(AT))
	if log.size() != 1 or log[0] != ["blue", 10, AT] or combo.count != 1:
		return "1er orbe azul: log=%s combo=%d" % [log, combo.count]
	# Repetir en la misma posición no recoge dos veces.
	items.step(_flight(AT))
	if log.size() != 1:
		return "orbe azul recogido dos veces: %s" % [log]

	# 2) Anillo: +1 anillo, no suma al combo.
	var p_ring := AT + Vector2i(300, 0)
	items.add_item("ring", p_ring, Rect2i(-8, -8, 16, 16))
	var before_ring := combo.count
	items.step(_flight(p_ring))
	if log.back() != ["ring", 1, p_ring] or combo.count != before_ring:
		return "anillo: log=%s combo=%d (antes %d)" % [log, combo.count, before_ring]

	# 3) Orbe verde: +5 s, suma al combo.
	var p_green := AT + Vector2i(600, 0)
	items.add_item("green_orb", p_green, ORB_BOX)
	items.step(_flight(p_green))
	if log.back() != ["green", 5, p_green] or combo.count != 2 or combo.link_chain() != 1:
		return "orbe verde: log=%s combo=%d link=%d" % [log, combo.count, combo.link_chain()]

	# 4) Segundo orbe azul con linkchain=1: 10 * (1 + 1) = 20 pts.
	var p_blue2 := AT + Vector2i(900, 0)
	items.add_item("blue_orb", p_blue2, ORB_BOX)
	items.step(_flight(p_blue2))
	if log.back() != ["blue", 20, p_blue2] or combo.count != 3:
		return "2o orbe azul: log=%s combo=%d" % [log, combo.count]

	# 5) Escudos (fuego=2, agua=4, magnético=3) y vida.
	var shields := [
		["shield_fire", BonusItems.SHIELD_FIRE],
		["shield_water", BonusItems.SHIELD_WATER],
		["shield_magnetic", BonusItems.SHIELD_MAGNETIC],
	]
	for i in shields.size():
		var pair: Array = shields[i]
		var sp := AT + Vector2i(1200 + i * 200, 0)
		items.add_item(pair[0], sp, SHIELD_BOX)
		var prev_c := combo.count
		items.step(_flight(sp))
		if items.shield != pair[1] or log.back() != ["shield", pair[1], sp] or combo.count != prev_c + 1:
			return "escudo %s: shield=%d log=%s combo=%d" % [pair[0], items.shield, log, combo.count]

	var p_life := AT + Vector2i(1900, 0)
	items.add_item("life", p_life, SHIELD_BOX)
	var prev_life_c := combo.count
	items.step(_flight(p_life))
	if log.back() != ["life", p_life] or combo.count != prev_life_c + 1:
		return "vida: log=%s combo=%d" % [log, combo.count]

	# 6) Orbe rojo: ignora escudo, emite red_orb_hit y no suma al combo.
	var p_red := AT + Vector2i(2100, 0)
	items.add_item("red_orb", p_red, ORB_BOX)
	var prev_red_c := combo.count
	items.step(_flight(p_red))
	if log.back() != ["red", p_red] or combo.count != prev_red_c:
		return "orbe rojo: log=%s combo=%d" % [log, combo.count]
	return true


func test_combo_duracion_corte_y_maximo() -> Variant:
	var combo := BonusCombo.new(60)
	var items := BonusItems.new(combo)
	items.add_combo()
	items.add_combo()
	items.add_combo()
	if combo.count != 3 or combo.link_chain() != 2 or combo.timer != 60 or combo.max_link_chain != 2:
		return "tras 3 add_combo: count=%d link=%d timer=%d max=%d" % [
				combo.count, combo.link_chain(), combo.timer, combo.max_link_chain]

	# Durante el lanzamiento el reloj del combo no baja.
	for i in 10:
		combo.step(true)
	if combo.timer != 60 or combo.count != 3:
		return "durante lanzamiento bajo el timer: timer=%d count=%d" % [combo.timer, combo.count]

	# Tras 59 ticks sigue vivo con timer=1.
	for i in 59:
		combo.step(false)
	if combo.timer != 1 or combo.count != 3:
		return "en tick 59: timer=%d count=%d" % [combo.timer, combo.count]

	# En el tick 60 se corta, pero max_link_chain se conserva.
	combo.step(false)
	if combo.timer != 0 or combo.count != 0 or combo.link_chain() != 0 or combo.max_link_chain != 2:
		return "en tick 60: timer=%d count=%d link=%d max=%d" % [
				combo.timer, combo.count, combo.link_chain(), combo.max_link_chain]
	return true


func test_combo_aceleron() -> Variant:
	var combo := BonusCombo.new(60)
	# Sin combo activo (count <= 1), el acelerón no cuenta.
	combo.add()
	if combo.on_boost() or combo.count != 1:
		return "acelerón con count=1 no debe contar"

	# Con combo activo (count > 1), solo el primer acelerón tras una recogida cuenta.
	combo.add()
	combo.step(false)
	combo.step(false)
	if not combo.on_boost() or combo.count != 3 or combo.timer != 60:
		return "1er acelerón con combo: count=%d timer=%d" % [combo.count, combo.timer]
	if combo.on_boost() or combo.count != 3:
		return "2o acelerón seguido no debe contar: count=%d" % [combo.count]

	# Otra recogida vuelve a habilitar el acelerón.
	combo.add()
	if not combo.on_boost() or combo.count != 5:
		return "acelerón tras nueva recogida: count=%d" % [combo.count]
	return true


func test_peligro_con_y_sin_escudo_y_parpadeo() -> Variant:
	# Sin escudo.
	var combo := BonusCombo.new(60)
	var items := BonusItems.new(combo, BonusItems.SHIELD_NONE)
	items.add_combo()
	items.add_combo()
	items.add_item("hazard", AT, HAZARD_BOX)
	var hits: Array = []
	items.hazard_hit.connect(func(rings: int, had_shield: bool, p: Vector2i) -> void:
		hits.append([rings, had_shield, p]))
	var f := _flight(AT, 500)
	items.step(f)
	if hits.size() != 1 or hits[0] != [10, false, AT]:
		return "peligro sin escudo: hits=%s" % [hits]
	if f.speed != 200 or combo.count != 0 or combo.timer != 0 or items.blink_ticks != 50:
		return "tras peligro: v=%d combo=%d timer=%d blink=%d" % [
				f.speed, combo.count, combo.timer, items.blink_ticks]
	if not items.is_blinking():
		return "debe estar parpadeando"

	# Avanzar 49 ticks: sigue parpadeando. En el tick 50 termina.
	var away := _flight(AT + Vector2i(500, 0), 200)
	for i in 49:
		items.step(away)
	if not items.is_blinking() or items.blink_ticks != 1:
		return "tick 49 de parpadeo: blink=%d" % [items.blink_ticks]
	items.step(away)
	if items.is_blinking() or items.blink_ticks != 0:
		return "tick 50 de parpadeo: blink=%d" % [items.blink_ticks]

	# Con escudo: lo pierde y had_shield=true.
	var combo2 := BonusCombo.new(60)
	var items2 := BonusItems.new(combo2, BonusItems.SHIELD_FIRE)
	items2.add_item("hazard", AT, HAZARD_BOX)
	var hits2: Array = []
	items2.hazard_hit.connect(func(rings: int, had_shield: bool, p: Vector2i) -> void:
		hits2.append([rings, had_shield, p]))
	items2.step(_flight(AT, 400))
	if hits2.size() != 1 or hits2[0] != [10, true, AT] or items2.shield != BonusItems.SHIELD_NONE:
		return "peligro con escudo: hits=%s shield=%d" % [hits2, items2.shield]

	# Durante lanzamiento no daña.
	var combo3 := BonusCombo.new(60)
	var items3 := BonusItems.new(combo3, BonusItems.SHIELD_WATER)
	items3.add_item("hazard", AT, HAZARD_BOX)
	var launch := BonusLaunch.new()
	launch.active = true
	var hits3: Array = []
	items3.hazard_hit.connect(func(_r: int, _s: bool, _p: Vector2i) -> void:
		hits3.append(true))
	items3.step(_flight(AT, 600), launch)
	if not hits3.is_empty() or items3.shield != BonusItems.SHIELD_WATER:
		return "peligro durante lanzamiento no debe dañar"
	return true


func test_caja_jugador_solape_y_borde_de_casilla() -> Variant:
	# Caja del jugador (-14, -14, 28, 28) contra ORB_BOX (-8, -8, 17, 17):
	# [desplazamiento del jugador, toca con al menos 1 px de solape]
	for row: Array in [[Vector2i(-21, 0), true], [Vector2i(-22, 0), false],
			[Vector2i(22, 0), true], [Vector2i(23, 0), false],
			[Vector2i(0, -21), true], [Vector2i(0, -22), false],
			[Vector2i(0, 22), true], [Vector2i(0, 23), false]]:
		var items := BonusItems.new(BonusCombo.new(60))
		var got := [0]
		items.blue_orb_collected.connect(func(_pts: int, _p: Vector2i) -> void: got[0] += 1)
		items.add_item("blue_orb", AT, ORB_BOX)
		items.step(_flight(AT + row[0]))
		var expected := 1 if row[1] else 0
		if got[0] != expected:
			return "en %s: recogidos=%d esperado=%d" % [row[0], got[0], expected]

	# Orbe en la casilla vecina (x=1280 es borde de casilla de 128 px).
	var items_border := BonusItems.new(BonusCombo.new(60))
	var border_got := [0]
	items_border.blue_orb_collected.connect(func(_pts: int, _p: Vector2i) -> void:
		border_got[0] += 1)
	items_border.add_item("blue_orb", Vector2i(1290, 900), Rect2i(-8, -8, 16, 16))
	# Centro del jugador en casilla 9 (1270), su caja pisa [1256, 1284) en casilla 10.
	items_border.step(_flight(Vector2i(1270, 900)))
	if border_got[0] != 1:
		return "orbe al otro lado del borde de casilla no recogido: %d" % border_got[0]

	# Objeto en dos casillas (x=1280): solo se revisa y recoge una vez.
	var items_span := BonusItems.new(BonusCombo.new(60))
	var span_got := [0]
	items_span.hazard_hit.connect(func(_r: int, _s: bool, _p: Vector2i) -> void:
		span_got[0] += 1)
	items_span.add_item("hazard", Vector2i(1280, 900), HAZARD_BOX)
	var launch := BonusLaunch.new()
	launch.active = true
	items_span.step(_flight(Vector2i(1280, 900)), launch)
	if items_span.last_tick_checked != 1:
		return "objeto en dos casillas revisado %d veces (esperado 1)" % items_span.last_tick_checked
	launch.active = false
	items_span.step(_flight(Vector2i(1280, 900)), launch)
	if span_got[0] != 1:
		return "objeto en dos casillas golpeo %d veces (esperado 1)" % span_got[0]
	return true


func test_coste_fase_con_mas_objetos() -> Variant:
	var stages_text := FileAccess.get_file_as_string("res://assets/bonus_stages/stages.json")
	var manifest_text := FileAccess.get_file_as_string("res://assets/bonus_stages/images/manifest.json")
	if stages_text.is_empty() or manifest_text.is_empty():
		return "faltan stages.json o manifest.json"
	var stages: Dictionary = JSON.parse_string(stages_text)
	var manifest: Dictionary = JSON.parse_string(manifest_text)
	var biggest: Dictionary = stages["phases"][0]
	for phase: Dictionary in stages["phases"]:
		if phase["objects"].size() > biggest["objects"].size():
			biggest = phase
	var boxes := BonusItems.boxes_from_manifest(biggest, manifest)
	var items := BonusItems.from_phase(biggest, boxes)
	if items.item_count() < 800:
		return "esperaba >800 objetos en %s, hay %d" % [biggest["id"], items.item_count()]

	var area_d: Dictionary = biggest["area"]
	var area := Rect2i(
		int(area_d["left"]), int(area_d["top"]),
		int(area_d["right"]) - int(area_d["left"]),
		int(area_d["bottom"]) - int(area_d["top"])
	)
	var start_d: Dictionary = biggest["start"]["sonic"]
	var f := BonusFlight.new(area, Vector2i(int(start_d["x"]), int(start_d["y"])), 6)
	var max_checked := 0
	var start_us := Time.get_ticks_usec()
	for i in 600:
		f.step(InputState.new())
		items.step(f)
		max_checked = maxi(max_checked, items.last_tick_checked)
	var elapsed_us := Time.get_ticks_usec() - start_us
	if max_checked >= items.item_count() / 10:
		return "la rejilla revisa demasiados objetos por tick: %d de %d" % [
				max_checked, items.item_count()]
	if elapsed_us > 500000:
		return "600 ticks tardaron demasiado: %d us" % elapsed_us
	return true
