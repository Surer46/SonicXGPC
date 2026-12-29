extends RefCounted
## A480: barras para colgarse de Peak Panic (F11 #1359, #1369, #1430, G97). Los
## valores esperados salen de los eventos y del layout, no de las constantes.

const H := preload("res://engine/tests/helpers.gd")
const SCREEN := Vector2i(427, 240)
## Barra suelta en el aire, sobre un suelo que empieza en y = 160.
const BAR := Vector2i(400, 40)
const WHO: Array[int] = [PhysicsConstants.CHARACTER_SONIC,
	PhysicsConstants.CHARACTER_TAILS, PhysicsConstants.CHARACTER_KNUCKLES]


class Pad:
	extends InputSource
	var state := InputState.new()

	func poll() -> InputState:
		var out := state
		# El salto es un flanco.
		state = InputState.make(out.left, out.right, out.up, out.down, false, out.jump_held)
		return out


func _level() -> Level:
	var lv := Level.new()
	lv.screen_size_override = SCREEN
	lv.load_map(H.flat_floor_map(), null, 9, Vector2i(100, 140))
	var inert: Array = [{"id": 7, "object": "Sensor", "kind": "trigger", "x": BAR.x, "y": BAR.y}]
	lv.zone_objects = HangBar.claim(inert, {7: {"trigger_type": "hanging_idle"}})
	lv.has_layout = true
	return lv


## Jugador en el aire con el sensor superior (Y - 13) sobre la barra.
func _drop(lv: Level, pad: Pad, x: int, ysp := 256, who := -1) -> Player:
	var p := lv.add_player(pad, x, BAR.y + 14, who)
	p.grounded = false
	p.ysp = ysp
	return p


func _pos(p: Player) -> Vector2i:
	return Vector2i(p.pixel_x(), p.pixel_y())


func test_agarre_solo_cayendo_y_sin_abajo() -> Variant:
	var bad := ""
	# [ysp, abajo, debe agarrar]
	for c: Array in [[256, false, true], [-768, false, false], [256, true, false]]:
		var lv := _level()
		var pad := Pad.new()
		pad.state = InputState.make(false, false, false, c[1])
		var p := _drop(lv, pad, 420, c[0])
		lv.tick()
		if (p.hang_bar != null) != c[2]:
			bad += "ysp=%d abajo=%s: colgado=%s; " % [c[0], c[1], p.hang_bar != null]
		lv.free()
	return true if bad.is_empty() else bad


func test_alcance_de_puntas() -> Variant:
	var bad := ""
	for c: Array in [[-6, true], [56, true], [-20, false], [70, false]]:
		var lv := _level()
		var pad := Pad.new()
		var p := _drop(lv, pad, BAR.x + c[0])
		lv.tick()
		if (p.hang_bar != null) != c[1]:
			bad += "x=%d agarrado=%s; " % [c[0], p.hang_bar != null]
		lv.free()
	return true if bad.is_empty() else bad


func test_colgado_queda_a_28_y_no_avanza() -> Variant:
	var lv := _level()
	var pad := Pad.new()
	var p := _drop(lv, pad, 420)
	var sounds: Array = []
	p.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	lv.tick()
	var got: Array = [_pos(p)]
	for dir: Array in [[false, true], [false, true], [true, false], [false, false]]:
		pad.state = InputState.make(dir[0], dir[1])
		lv.tick()
		got.append(_pos(p))
	for i in 30:
		lv.tick()
	got.append(_pos(p))
	var anim := PlayerAnimator.anim_for(p)
	lv.free()
	var want: Array = [Vector2i(420, 68), Vector2i(420, 68), Vector2i(420, 68),
		Vector2i(420, 68), Vector2i(420, 68), Vector2i(420, 68)]
	if got != want or sounds != ["25"] or anim != PlayerAnimator.ANIM_HANG:
		return "pos %s, sonidos %s, anim %d" % [str(got), str(sounds), anim]
	return true


func test_saltar_suelta_en_bola() -> Variant:
	var lv := _level()
	var pad := Pad.new()
	var p := _drop(lv, pad, 420)
	lv.tick()
	pad.state = InputState.make(false, false, false, false, true, true)
	lv.tick()
	var ok := p.hang_bar == null and p.ysp == -6 * 256 and p.jumping and p.rolling
	var msg := "colgado=%s ysp=%d bola=%s" % [p.hang_bar != null, p.ysp, p.rolling]
	lv.free()
	return true if ok else msg


## Izquierda y derecha no desplazan al jugador ni lo sueltan por el extremo.
func test_no_se_suelta_en_los_extremos() -> Variant:
	var bad := ""
	for right: bool in [true, false]:
		var lv := _level()
		var pad := Pad.new()
		var p := _drop(lv, pad, 440 if right else 410)
		lv.tick()
		pad.state = InputState.make(not right, right)
		var last := p.pixel_x()
		for i in 60:
			if p.hang_bar == null:
				break
			last = p.pixel_x()
			lv.tick()
		var released := p.pixel_x()
		for i in 10:
			lv.tick()
		if p.hang_bar == null or released != last or p.pixel_y() != 68 or p.rolling:
			bad += "derecha=%s: %d -> %d, y=%d colgado=%s; " % [right, last, released,
				p.pixel_y(), p.hang_bar != null]
		lv.free()
	return true if bad.is_empty() else bad


func test_tres_personajes_a_la_vez() -> Variant:
	var lv := _level()
	var players: Array = []
	for i in WHO.size():
		players.append(_drop(lv, Pad.new(), 410 + i * 15, 256, WHO[i]))
	lv.tick()
	lv.tick()
	var bad := ""
	for p: Player in players:
		if p.hang_bar == null or p.pixel_y() != 68 or PlayerAnimator.anim_for(p) != PlayerAnimator.ANIM_HANG:
			bad += "colgado=%s y=%d; " % [p.hang_bar != null, p.pixel_y()]
	lv.free()
	return true if bad.is_empty() else bad


## Tails deja de volar y Knuckles de planear; agarrarse no quita la forma Super.
func test_corta_vuelo_y_planeo() -> Variant:
	var lv := _level()
	var tails := _drop(lv, Pad.new(), 420, 256, PhysicsConstants.CHARACTER_TAILS)
	var knux := _drop(lv, Pad.new(), 430, 256, PhysicsConstants.CHARACTER_KNUCKLES)
	var flight: TailsMoves = tails.character
	flight.flight.active = true
	(knux.character as KnucklesMoves).glide.state = KnucklesGlide.State.GLIDE
	tails.super_form.active = true
	PlayerHang.grab_bar(tails, lv.zone_objects[0])
	PlayerHang.grab_bar(knux, lv.zone_objects[0])
	var bad := ""
	if flight.flight.active:
		bad += "Tails sigue volando; "
	if (knux.character as KnucklesMoves).glide.state != KnucklesGlide.State.NONE:
		bad += "Knuckles sigue planeando; "
	if not tails.super_form.active:
		bad += "pierde la forma Super; "
	lv.free()
	return true if bad.is_empty() else bad


func test_dano_y_muerte_sueltan() -> Variant:
	var bad := ""
	for field: String in ["hurt", "dead", "control_locked"]:
		var lv := _level()
		var p := _drop(lv, Pad.new(), 420)
		lv.tick()
		var grabbed := p.hang_bar != null
		p.set(field, true)
		lv.tick()
		if not grabbed or p.hang_bar != null:
			bad += "%s: agarrado=%s sigue=%s; " % [field, grabbed, p.hang_bar != null]
		lv.free()
	return true if bad.is_empty() else bad


## Las 18 y 6 barras de los dos actos, en el sitio de su layout.
func test_barras_de_peak_panic() -> Variant:
	var bad := ""
	for act: Array in [[1, 18], [2, 6]]:
		var file := "res://assets/peak_panic/layout/act%d.json" % act[0]
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
		var want := {}
		for e: Dictionary in data["objects"]:
			if str(e["object"]) == "Gimmick_HangingIdle_Sensor":
				want[int(e["id"])] = Vector2i(int(e["x"]), int(e["y"]))
		var scene: Node2D = (load("res://levels/peak_panic/act_%d/peak_panic_%d.tscn"
			% [act[0], act[0]]) as PackedScene).instantiate()
		if not scene.setup(SCREEN, false, InputSource.new()):
			scene.free()
			return "el acto %d no carga" % act[0]
		var got := {}
		for o: ZoneObject in scene.level.zone_objects:
			if o is HangBar:
				got[o.id] = Vector2i(o.x, o.y)
		scene.free()
		AudioCatalog.set_zone("")
		if want.size() != act[1] or got != want:
			bad += "acto %d: %d en el layout, %d en el nivel; " % [act[0], want.size(), got.size()]
	return true if bad.is_empty() else bad
