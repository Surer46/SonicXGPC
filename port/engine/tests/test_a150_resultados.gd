extends RefCounted
## A150: cartel de fin de acto. Se mide lo que se ve: posición, textura y
## visibilidad de los nodos.

const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const SCREEN_4_3 := Vector2i(320, 224)
const SCREEN_16_9 := Vector2i(427, 240)
## Puntos de apoyo finales: personaje, ACT y los tres rótulos.
const FINAL_4_3 := [Vector2i(159, 93), Vector2i(216, 86), Vector2i(168, 147),
		Vector2i(168, 147), Vector2i(168, 147)]
## En 427x240 el centro está 53 px a la derecha y 8 px más abajo.
const FINAL_16_9 := [Vector2i(212, 101), Vector2i(269, 94), Vector2i(221, 155),
		Vector2i(221, 155), Vector2i(221, 155)]
## Tick de la cuenta en que entra cada panel y x de su apoyo en ese tick.
const ENTER_TICKS := [131, 131, 176, 191, 206]
const ENTER_X_4_3 := [-121, 496, 448, 448, 448]
const ENTER_X_16_9 := [-110, 507, 459, 459, 459]
## Tick en que aparece cada contador (RING, TIME, TOTAL).
const COUNTER_TICKS := [245, 230, 260]
const RINGS := 37
## Columna de cifras: 1 px a la derecha y cada renglón 1 px más arriba que en A150.
const COUNTER_RIGHT := 69
const COUNTER_Y := [-25, -6, 13]


static func _scene(screen: Vector2i, packed: PackedScene) -> Node2D:
	var sc: Node2D = packed.instantiate()
	sc.setup(screen, true, ReplayInput.new())
	return sc


static func _texture_name(sprite: Sprite2D) -> String:
	return sprite.texture.resource_path.get_file().get_basename()


static func _hotspot(view: ActResultsView, i: int) -> Vector2i:
	if i == 0:
		return Vector2i(103, 21) if _texture_name(view.panels[0]) != "got_sonic" else Vector2i(108, 21)
	return Vector2i(-11, 0) if i == 1 else Vector2i(84, 26)


static func _anchor(view: ActResultsView, i: int) -> Vector2i:
	return Vector2i(view.panels[i].position) + _hotspot(view, i)


## Índice de la textura `sprite` dentro de las cifras del marcador; -1 si no es una.
static func _digit_value(sprite: Sprite2D, digits: Array) -> int:
	for i in digits.size():
		if sprite.texture == digits[i]:
			return i
	return -1


## El número que se lee en las cifras visibles, de izquierda a derecha, con las
## texturas del marcador. "?" si alguna no es suya.
static func _read(counter: Node2D, digits: Array) -> String:
	var shown: Array = []
	for digit: Sprite2D in counter.get_children():
		if digit.visible:
			shown.append(digit)
	shown.sort_custom(func(a: Sprite2D, b: Sprite2D) -> bool: return a.position.x < b.position.x)
	var out := ""
	for digit: Sprite2D in shown:
		var value := _digit_value(digit, digits)
		if value < 0:
			return "?"
		out += str(value)
	return out


## Fuerza el fin de acto y comprueba cada tick hasta el final de la cuenta.
static func _run(sc: Node2D, screen: Vector2i, act: String, final: Array, enter_x: Array) -> String:
	var level: Level = sc.level
	var view: ActResultsView = sc.hud.results
	var digits: Array = sc.hud._digits.get("score", [])
	if digits.size() != 10:
		return "el marcador no tiene diez cifras de SCORE"
	if Vector2i(digits[0].get_size()) != Vector2i(LevelHud.DIGIT_WIDTH, LevelHud.DIGIT_HEIGHT):
		return "cifras de %s, esperado (%d, %d)" % [digits[0].get_size(),
				LevelHud.DIGIT_WIDTH, LevelHud.DIGIT_HEIGHT]
	for i in 5:
		level.tick()
	if view.visible:
		return "se ve antes de terminar"
	var end: ActEnd = level.act_end
	sc.player.rings = RINGS
	end.finished = 1
	var seen_counting := false
	var time_total := 0
	for i in 2000:
		level.tick()
		var f := end.tally_frames
		if f == 1:
			time_total = end.time_bonus
		if not view.visible:
			return "tick %d: oculto" % f
		for p in 5:
			var visible_from: int = ENTER_TICKS[p]
			if view.panels[p].visible != (f >= visible_from):
				return "tick %d: panel %d visible=%s" % [f, p, view.panels[p].visible]
			if f == visible_from and _anchor(view, p).x != enter_x[p]:
				return "tick %d: panel %d entra en x=%d" % [f, p, _anchor(view, p).x]
			if f >= 221 and _anchor(view, p) != final[p]:
				return "tick %d: panel %d en %s, esperado %s" % [f, p, _anchor(view, p), final[p]]
		var values := [end.ring_bonus, end.time_bonus, end.total_bonus]
		for c in 3:
			var counter := view.counters[c]
			if counter.visible !=(f >= COUNTER_TICKS[c]):
				return "tick %d: contador %d visible=%s" % [f, c, counter.visible]
			if not counter.visible:
				continue
			if _read(counter, digits) != str(values[c]):
				return "tick %d: contador %d dibuja %s, vale %d" % [f, c, _read(counter, digits), values[c]]
		if f == 320 and end.total_bonus > 0 and end.total_bonus < time_total + RINGS * 100:
			seen_counting = true
		if end.final_frames > 160:
			break
	if not seen_counting or end.final_frames <= 160:
		return "la cuenta no se recorrió entera (%d)" % end.final_frames
	if _read(view.counters[0], digits) != "0" or _read(view.counters[1], digits) != "0" \
			or _read(view.counters[2], digits) != str(time_total + RINGS * 100):
		return "final: %s %s %s" % [_read(view.counters[0], digits),
				_read(view.counters[1], digits), _read(view.counters[2], digits)]
	if _texture_name(view.panels[1]) != act:
		return "acto %s, esperado %s" % [_texture_name(view.panels[1]), act]
	var names := []
	for p in [2, 3, 4]:
		names.append(_texture_name(view.panels[p]))
	if names != ["ring_bonus", "time_bonus", "total"]:
		return "rótulos %s" % str(names)
	# Columna común a la derecha, cada cifra centrada con su renglón.
	for c in 3:
		var at := Vector2i(view.panels[2 + c].position + view.counters[c].position)
		var anchor: Vector2i = final[2 + c]
		var want := anchor + Vector2i(COUNTER_RIGHT, COUNTER_Y[c])
		if at != want:
			return "contador %d en %s, esperado %s" % [c, at, want]
		for j in ActResultsView.COUNTER_DIGITS:
			var digit := view.counters[c].get_child(j) as Sprite2D
			var want_pos := Vector2(-(j + 1) * LevelHud.DIGIT_WIDTH, 0)
			if digit.position != want_pos:
				return "contador %d cifra %d en %s, esperado %s" % [c, j, digit.position, want_pos]
	# Cambiar las cifras con el cartel a la vista redibuja los números al momento.
	var before := _read(view.counters[2], digits)
	var last := before[before.length() - 1].to_int()
	var other := (last + 1) % 10
	var swapped: Array[Texture2D] = []
	swapped.assign(digits)
	var tmp := swapped[last]
	swapped[last] = swapped[other]
	swapped[other] = tmp
	view.set_digits(swapped)
	if _read(view.counters[2], swapped) != before:
		return "no se redibuja al cambiar las cifras"
	view.set_digits(digits)
	if _read(view.counters[2], digits) != before:
		return "no vuelve a las cifras del marcador"
	if view.get_index() != 0 or view.get_parent() != sc.hud:
		return "el cartel tapa piezas del HUD"
	if view.panels[0].position.x + screen.x < 0:
		return "personaje fuera de la vista"
	return ""


func test_entran_cuentan_y_quedan_centrados() -> Variant:
	for packed: PackedScene in [SCENE_1, SCENE_2]:
		var act := "act1" if packed == SCENE_1 else "act2"
		for wide: bool in [false, true]:
			var screen := SCREEN_16_9 if wide else SCREEN_4_3
			var sc := _scene(screen, packed)
			var error := _run(sc, screen, act, FINAL_16_9 if wide else FINAL_4_3,
					ENTER_X_16_9 if wide else ENTER_X_4_3)
			sc.free()
			if error != "":
				return "%s %s: %s" % [act, screen, error]
	return true


func test_los_tres_personajes() -> Variant:
	var sc := _scene(SCREEN_4_3, SCENE_1)
	var view: ActResultsView = sc.hud.results
	sc.level.act_end.finished = 1
	var error := ""
	var expected := ["got_sonic", "got_tails", "got_knuckles"]
	for who in 3:
		sc.level.act_end.character = who
		sc.level.tick()
		if _texture_name(view.panels[0]) != expected[who]:
			error = "personaje %d: %s" % [who, _texture_name(view.panels[0])]
			break
	sc.free()
	return true if error == "" else error


func test_sin_act_end_no_se_ve() -> Variant:
	var sc := _scene(SCREEN_4_3, SCENE_1)
	sc.level.act_end.finished = 1
	sc.level.tick()
	var view: ActResultsView = sc.hud.results
	var before := view.visible
	sc.level.act_end = null
	sc.hud.tick()
	var after := view.visible
	sc.free()
	if not before or after:
		return "con act_end %s, sin act_end %s" % [before, after]
	return true
