extends RefCounted
## A191: los túneles de Final Fall 2 hacen rodar a Sonic y lo llevan hacia la
## derecha (RollTunnel, F10 #2042-#2046), con la escena real del acto.

const SCENE := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const C = preload("res://engine/physics_constants.gd")
const LAYOUT := "res://assets/final_fall/layout/act2.json"
const MANIFEST := "res://assets/final_fall/images/manifest.json"
const IMAGE_PATH := "res://assets/final_fall/images/%s.png"
const TUBE_LAYER := 3
const MAX_TICKS := 400

## Recorrido de cada túnel: punto de caída antes de la boca, X desde la que se
## entra despacio, punto llano del interior y condición de salida (su extremo).
const TUNNELS := [
	{"drop": Vector2i(7060, 390), "near": 7112, "inside": Vector2i(7340, 423),
		"exit_min": Vector2i(7915, 0)},
	{"drop": Vector2i(8430, 1100), "near": 8476, "inside": Vector2i(8700, 1122),
		"exit_min": Vector2i(9300, 1250)},
]


class Pad extends InputSource:
	var left := false
	var right := false
	var jump := false
	var _was_jump := false

	func poll() -> InputState:
		var s := InputState.make(left, right, false, false, jump and not _was_jump, jump)
		_was_jump = jump
		return s


static func _open(pad: Pad) -> Node2D:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(Vector2i(320, 224), false, pad)
	return sc


## Coloca a p apoyado en (x, y) o sobre el suelo que haya debajo.
static func _place(sc: Node2D, p: Player, at: Vector2i) -> void:
	p.set_pixel_position(at.x, at.y)
	p.grounded = false
	p.gsp = 0
	p.xsp = 0
	p.ysp = 0
	sc.level.camera.reset_to_target()
	for i in 60:
		sc.level.tick()
		if p.grounded:
			return


## Recorre el túnel t desde fuera. Devuelve "" o el fallo.
static func _run(t: Dictionary, start_x: int, speed: int, after_entry: Callable) -> String:
	var pad := Pad.new()
	var sc := _open(pad)
	var p: Player = sc.player
	_place(sc, p, t["drop"])
	p.set_pixel_x_keep_sub(start_x)
	p.gsp = speed
	pad.right = true
	var sounds: Array = []
	p.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	# El chaos dash (racha de velocidad, aparte del túnel) también pide "dash".
	var chaos := 0
	var entered := -1
	var left_at := -1
	var fail := ""
	for i in MAX_TICKS:
		var was := Vector2i(p.x_sub, p.y_sub)
		if entered >= 0 and left_at < 0:
			after_entry.call(pad, i - entered)
		var fired: bool = p.character.chaos_dash.fired
		sc.level.tick()
		if p.character.chaos_dash.fired and not fired:
			chaos += 1
		if p.in_roll_tunnel:
			if entered < 0:
				entered = i
			if not p.rolling:
				fail = "tick %d dentro sin rodar en (%d,%d)" % [i, p.pixel_x(), p.pixel_y()]
			# El tick de entrada leyó la entrada antes de saberse dentro.
			elif i > entered and (p.last_input.left or p.last_input.right or p.last_input.jump_pressed or p.jumping):
				fail = "tick %d: la entrada llegó dentro del túnel" % i
			elif i > entered and was == Vector2i(p.x_sub, p.y_sub):
				fail = "tick %d parado en (%d,%d)" % [i, p.pixel_x(), p.pixel_y()]
		elif entered >= 0:
			left_at = i
		if fail != "" or left_at >= 0:
			break
	if fail == "":
		var exit_min: Vector2i = t["exit_min"]
		if entered < 0 or left_at < 0:
			fail = "no entró y salió (entra %d, sale %d, (%d,%d))" % [entered, left_at, p.pixel_x(), p.pixel_y()]
		elif p.pixel_x() < exit_min.x or p.pixel_y() < exit_min.y:
			fail = "salió por (%d,%d), antes del extremo" % [p.pixel_x(), p.pixel_y()]
	if fail == "":
		pad.right = false
		pad.left = true
		pad.jump = false
		# Bajo el segundo túnel una escena del acto quita el control un rato
		# (control_locked, ajeno al túnel): se espera a que lo devuelva.
		var back := false
		for i in 400:
			var fired: bool = p.character.chaos_dash.fired
			sc.level.tick()
			if p.character.chaos_dash.fired and not fired:
				chaos += 1
			back = back or p.last_input.left
		if not back or p.in_roll_tunnel:
			fail = "al salir no recuperó el control (%d,%d)" % [p.pixel_x(), p.pixel_y()]
		var n := [sounds.count(SampleNames.SPINDASH), sounds.count(SampleNames.DASH) - chaos]
		if fail == "" and n != [1, 1]:
			fail = "sonidos de entrada y salida %s, esperado [1, 1]" % str(n)
	sc.free()
	return fail


static func _both(start: Callable, speed: int, after_entry: Callable) -> Variant:
	for i in TUNNELS.size():
		var fail := _run(TUNNELS[i], start.call(TUNNELS[i]), speed, after_entry)
		if fail != "":
			return "túnel %d: %s" % [i + 1, fail]
	return true


func test_entrar_corriendo() -> Variant:
	return _both(func(t: Dictionary) -> int: return (t["drop"] as Vector2i).x, 0x600,
			func(_pad: Pad, _n: int) -> void: pass)


func test_entrar_andando_despacio() -> Variant:
	return _both(func(t: Dictionary) -> int: return t["near"], 0x100,
			func(_pad: Pad, _n: int) -> void: pass)


func test_entrar_y_soltar() -> Variant:
	return _both(func(t: Dictionary) -> int: return t["near"], 0x300,
			func(pad: Pad, _n: int) -> void: pad.right = false)


func test_izquierda_y_salto_dentro_no_hacen_nada() -> Variant:
	return _both(func(t: Dictionary) -> int: return t["near"], 0x300,
			func(pad: Pad, n: int) -> void:
				pad.right = false
				pad.left = true
				pad.jump = n % 8 < 4)


func test_entrar_hacia_la_izquierda_sale_hacia_la_derecha() -> Variant:
	for i in TUNNELS.size():
		var pad := Pad.new()
		var sc := _open(pad)
		var p: Player = sc.player
		var at: Vector2i = TUNNELS[i]["inside"]
		p.set_pixel_position(at.x, at.y)
		sc.level.camera.reset_to_target()
		p.grounded = true
		p.gsp = -0x500
		pad.left = true
		var fail := ""
		var turned := false
		var left_at := -1
		for k in MAX_TICKS:
			sc.level.tick()
			if not p.in_roll_tunnel:
				left_at = k
				break
			if not p.rolling:
				fail = "tick %d dentro sin rodar" % k
				break
			turned = turned or p.gsp > 0
		var exit_min: Vector2i = TUNNELS[i]["exit_min"]
		if fail == "" and (left_at < 0 or not turned or p.pixel_x() < exit_min.x or p.pixel_y() < exit_min.y):
			fail = "no salió por la derecha: (%d,%d)" % [p.pixel_x(), p.pixel_y()]
		sc.free()
		if fail != "":
			return "túnel %d: %s" % [i + 1, fail]
	return true


func test_con_velocidad_cero_sigue_rodando() -> Variant:
	var pad := Pad.new()
	var sc := _open(pad)
	var p: Player = sc.player
	_place(sc, p, TUNNELS[0]["inside"])
	sc.level.tick()
	p.gsp = 0
	p.xsp = 0
	pad.jump = true
	sc.level.tick()
	var got := [p.in_roll_tunnel, p.rolling, p.grounded, p.gsp]
	sc.free()
	var want := [true, true, true, C.ROLL_TUNNEL_ACCEL]
	return true if got == want else "con B = 0: %s esperado %s" % [str(got), str(want)]


func test_morir_dano_y_reaparecer_devuelven_el_control() -> Variant:
	for how in ["muerte", "daño", "reaparición"]:
		var pad := Pad.new()
		var sc := _open(pad)
		var p: Player = sc.player
		_place(sc, p, TUNNELS[0]["inside"])
		sc.level.tick()
		var inside := p.in_roll_tunnel
		match how:
			"muerte":
				PlayerHealth.kill(p)
				sc.level.tick()
			"daño":
				p.rings = 5
				PlayerHealth.hurt(p, p.pixel_x() + 16, sc.level)
				sc.level.tick()
			"reaparición":
				sc.level._respawn(p)
		var got := [inside, p.in_roll_tunnel, p.control_locked]
		sc.free()
		if got != [true, false, false]:
			return "%s: [dentro antes, dentro después, control_locked] = %s" % [how, str(got)]
	return true


func test_cada_jugador_lleva_el_suyo() -> Variant:
	var pad := Pad.new()
	var other_pad := Pad.new()
	var sc := _open(pad)
	var p: Player = sc.player
	var drop: Vector2i = TUNNELS[0]["drop"]
	var q: Player = sc.level.add_player(other_pad, drop.x, drop.y)
	_place(sc, p, TUNNELS[0]["inside"])
	for i in 20:
		sc.level.tick()
	other_pad.left = true
	sc.level.tick()
	var got := [p.in_roll_tunnel, q.in_roll_tunnel, q.last_input.left, p.last_input.left]
	sc.free()
	var want := [true, false, true, false]
	return true if got == want else "dos jugadores: %s esperado %s" % [str(got), str(want)]


## Píxeles del cuerpo rodando que quedan por encima del dibujo del tubo (capa 3),
## desde que Sonic entero ha cruzado la boca.
func test_el_cuerpo_no_asoma_por_encima_del_tubo() -> Variant:
	var images: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))["images"]
	var art: Array = []
	for e: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))["decor"]:
		if int(e["layer"]) != TUBE_LAYER or e["image"] == null or not bool(e.get("visible_at_start", true)):
			continue
		var key := str(int(e["image"]))
		var hs: Array = images[key]["hotspot"]
		art.append({"at": Vector2i(int(e["x"]) - int(hs[0]), int(e["y"]) - int(hs[1])),
			"size": Vector2i(int(images[key]["width"]), int(images[key]["height"])), "key": key})
	for i in TUNNELS.size():
		var pad := Pad.new()
		var sc := _open(pad)
		var p: Player = sc.player
		_place(sc, p, TUNNELS[i]["drop"])
		pad.right = true
		var animator: PlayerAnimator = p.get_node("Animator")
		var worst := 0
		var measured := 0
		var past_mouth := false
		for k in MAX_TICKS:
			sc.level.tick()
			animator.tick()
			if not p.in_roll_tunnel:
				continue
			var r := _above_tube(p, animator.sprite, art)
			past_mouth = past_mouth or r.y == 0
			if past_mouth:
				measured += 1
				worst = maxi(worst, r.x)
		sc.free()
		if measured < 60 or worst > 0:
			return "túnel %d: asoma %d px en %d ticks medidos" % [i + 1, worst, measured]
	return true


## (píxeles que asoma, columnas del sprite sin tubo encima ni debajo).
static func _above_tube(p: Player, sprite: Sprite2D, art: Array) -> Vector2i:
	var img := sprite.texture.get_image()
	var origin := Vector2i(p.pixel_x(), p.pixel_y()) + Vector2i(sprite.position + sprite.offset)
	var over := 0
	var bare := 0
	for x in img.get_width():
		var top := -1
		for y in img.get_height():
			if img.get_pixel(x, y).a > 0.0:
				top = origin.y + y
				break
		if top < 0:
			continue
		var wx := origin.x + x
		var cover := _first_tube_pixel(art, wx, top - 120, top + 120)
		if cover > top + 120:
			bare += 1
		else:
			over = maxi(over, cover - top)
	return Vector2i(over, bare)


## Y del primer píxel del tubo en la columna wx dentro de [from, to]; to + 1 si no hay.
static func _first_tube_pixel(art: Array, wx: int, from: int, to: int) -> int:
	var best := to + 1
	for a: Dictionary in art:
		var at: Vector2i = a["at"]
		var size: Vector2i = a["size"]
		if wx < at.x or wx >= at.x + size.x:
			continue
		var img := LevelDataCache.get_mask_image(IMAGE_PATH % a["key"])
		for y in range(maxi(from - at.y, 0), mini(best - at.y, size.y)):
			if img.get_pixel(wx - at.x, y).a > 0.0:
				best = at.y + y
				break
	return best
