extends RefCounted
## A555: agarres que suben y bajan por las barras verticales de Wood Works
## (A1 #2074-#2087), sobre los dos actos de verdad. Los valores esperados salen
## de los eventos y del layout, no de las constantes.

const ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const GRIP := preload("res://levels/wood_works/common/objects/moving_hang_grip.gd")
const SCREEN := Vector2i(427, 240)
## Barras de los dos largos: Backdrop -> alto. Miden 13 px de ancho.
const BARS := {"Backdrop 71": 136, "Backdrop 73": 259}
const AMPLITUDE := {"Start Hang Down 50 Cos": 55, "Start Hang Down 50 Sin": 55,
	"Start Hang Down 100 Cos": 110, "Start Hang Down 100 Sin": 110}


class Pad:
	extends InputSource
	var state := InputState.new()

	func poll() -> InputState:
		var out := state
		# El salto es un flanco.
		state = InputState.make(out.left, out.right, out.up, out.down, false, out.jump_held)
		return out


static func _open(path: String, input: InputSource = null) -> Node2D:
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene.setup(SCREEN, false, input if input != null else InputSource.new())
	return scene


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _grips(level: Level) -> Array:
	return level.zone_objects.filter(func(o: ZoneObject) -> bool:
		return o.get_script() == GRIP)


func test_cada_marcador_recorre_su_barra() -> Variant:
	var bad := ""
	for act: Array in [[ACT_1, 1, 14], [ACT_2, 2, 7]]:
		var file := "res://assets/wood_works/layout/act%d.json" % act[1]
		var text := FileAccess.get_file_as_string(file)
		var data: Dictionary = JSON.parse_string(text)
		var bars: Array = []
		for list: Variant in data.values():
			if list is Array:
				for e: Variant in list:
					if e is Dictionary and BARS.has(str(e.get("object", ""))):
						bars.append(Rect2i(int(e["x"]), int(e["y"]), 13, BARS[str(e["object"])]))
		var scene := _open(act[0])
		var grips := _grips(scene.level)
		if grips.size() != act[2]:
			bad += "acto %d: %d agarres; " % [act[1], grips.size()]
		for grip: ZoneObject in grips:
			var amp: int = AMPLITUDE[grip.object_name]
			var low: int = grip.y_at(0)
			var high := low
			var biggest := 0
			for tick in range(1, 361):
				var y: int = grip.y_at(tick)
				low = mini(low, y)
				high = maxi(high, y)
				biggest = maxi(biggest, absi(y - grip.y_at(tick - 1)))
			var travel := Rect2i(grip.x - 15, low - 4, 30, high - low + 9)
			var inside := bars.any(func(b: Rect2i) -> bool:
				return absi(b.position.x + 6 - grip.x) <= 1 \
					and travel.position.y >= b.position.y and travel.end.y <= b.end.y)
			if low != grip.spawn_y - amp or high != grip.spawn_y + amp or biggest > 2 \
					or grip.y_at(7) != grip.y_at(367) or not inside:
				bad += "acto %d %s (%d, %d): %d..%d en barra=%s; " % [act[1],
					grip.object_name, grip.x, grip.spawn_y, low, high, inside]
		_close(scene)
	return true if bad.is_empty() else bad


## Signo y fase de cada tipo, desde su tick de creación (#2079-#2082).
func test_fase_de_cada_tipo() -> Variant:
	var want := {"hang_down_start_50_cos": [60, 55], "hang_down_start_50_sin": [66, -55],
		"hang_down_start_100_cos": [72, 110], "hang_down_start_100_sin": [78, -110]}
	var bad := ""
	for behavior: String in want:
		var inert: Array = [{"id": 3, "object": "M", "kind": "trigger", "x": 100, "y": 500}]
		var grip: ZoneObject = GRIP.claim(inert, {3: {"behavior": behavior}})[0]
		var t: int = want[behavior][0]
		var a: int = want[behavior][1]
		var got := [grip.y_at(t), grip.y_at(t + 90), grip.y_at(t + 180)]
		if got != [500 + a, 500, 500 - a]:
			bad += "%s: %s; " % [behavior, str(got)]
	return true if bad.is_empty() else bad


func test_los_tres_cuelgan_siguen_y_saltan() -> Variant:
	var bad := ""
	for act: String in [ACT_1, ACT_2]:
		var pads: Array = [Pad.new(), Pad.new(), Pad.new()]
		var scene := _open(act, pads[0])
		var level: Level = scene.level
		var grip: ZoneObject = _grips(level).filter(func(o: ZoneObject) -> bool:
			return o.object_name == "Start Hang Down 100 Sin")[0]
		var players: Array = [level.players[0]]
		for i in [1, 2]:
			players.append(level.add_player(pads[i], grip.x, grip.spawn_y,
				[PhysicsConstants.CHARACTER_TAILS, PhysicsConstants.CHARACTER_KNUCKLES][i - 1]))
		var sounds: Array = []
		for p: Player in players:
			p.sound_requested.connect(func(n: String) -> void: sounds.append(n))
		# Subiendo no agarra; el nivel carga el agarre con la cámara ya encima.
		for i in players.size():
			_place(players[i], grip.x - 6 + i * 6, grip.y_at(level.tick_count) + 14, -256)
		level.camera.reset_to_target()
		grip.mark_obj_gone(level.camera.cam_x)
		level.tick()
		if players.any(func(p: Player) -> bool: return p.hang_bar != null):
			bad += "agarra subiendo; "
		for i in players.size():
			_place(players[i], grip.x - 6 + i * 6, grip.y_at(level.tick_count) + 14, 256)
		sounds.clear()
		level.tick()
		var lag := 0
		var moved := {}
		for i in 360:
			level.tick()
			moved[grip.y] = true
			for p: Player in players:
				if p.hang_bar != grip or p.pixel_x() != grip.x or p.pixel_y() != grip.y + 28:
					lag += 1
		if lag != 0 or moved.size() < 140 or sounds.count("25") != 3:
			bad += "%s: fuera de sitio %d, alturas %d, sonidos %s; " % [act.get_file(), lag,
				moved.size(), str(sounds)]
		for pad: Pad in pads:
			pad.state = InputState.make(false, false, false, false, true, true)
		level.tick()
		for p: Player in players:
			if p.hang_bar != null or p.ysp >= 0 or not p.jumping:
				bad += "%s: no salta (%d); " % [act.get_file(), p.ysp]
		_close(scene)
	return true if bad.is_empty() else bad


static func _place(p: Player, x: int, y: int, ysp: int) -> void:
	p.set_pixel_position(x, y)
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.rolling = false
	p.set_stand_radii()
	p.xsp = 0
	p.ysp = ysp
	p.gsp = 0


## #805: bajo el agua el salto desde el agarre es de -3,6 px/tick.
func test_salto_bajo_el_agua() -> Variant:
	var got: Array = []
	for wet: bool in [false, true]:
		var p := Player.new()
		p.hang_bar = HangBar.new()
		p.underwater = wet
		PlayerHang.hang_step(p, InputState.make(false, false, false, false, true, true))
		got.append(p.ysp)
		p.free()
	return true if got == [-1536, -922] else "ysp %s" % str(got)


## La vista recibe la imagen 146 (`Active 4`) centrada en la barra; lejos, nada.
func test_dibujo() -> Variant:
	var scene: Node2D = (load(ACT_1) as PackedScene).instantiate()
	scene.setup(SCREEN, true, InputSource.new())
	scene.flush_staged_setup()
	var level: Level = scene.level
	var grip: ZoneObject = _grips(level)[0]
	_place(level.players[0], grip.x - 100, grip.spawn_y, 0)
	level.camera.reset_to_target()
	for i in 3:
		level.tick()
	scene.objects_view.tick()
	var at := Vector2(grip.x, grip.y)
	var drawn: Array = scene.objects_view.get_children().filter(func(n: Node) -> bool:
		return n is Sprite2D and n.visible and n.position == at and n.texture != null \
			and n.texture.get_size() == Vector2(30, 9))
	grip.mark_obj_gone(grip.x + 5000)
	var far := grip.visible_parts().size()
	var ok := drawn.size() == 1 and far == 0
	var msg := "sprites en %s: %d, piezas lejos %d" % [str(at), drawn.size(), far]
	_close(scene)
	return true if ok else msg
