extends RefCounted
## A562: escena de Eggman que rompe el puente (Wood Works 2, A2 #304-#321),
## sobre el acto de verdad. Los valores esperados salen de los eventos y del
## layout, no de las constantes.

const ACT := "res://levels/wood_works/act_2/wood_works_2.tscn"
const SCREEN := Vector2i(427, 240)
## Puente: seis 'Active 18' de 57 px desde x 9507, cara superior en y 781.
const BRIDGE_Y := 781
const BRIDGE_PROBES: Array[int] = [9508, 9600, 9700, 9848]


class Pad:
	extends InputSource
	var state := InputState.new()

	func poll() -> InputState:
		var out := state
		# El salto es un flanco.
		state = InputState.make(out.left, out.right, out.up, out.down, false, out.jump_held)
		return out


static func _open(pad: Pad) -> Node2D:
	var scene: Node2D = (load(ACT) as PackedScene).instantiate()
	scene.setup(SCREEN, false, pad)
	return scene


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _event(level: Level) -> ZoneObject:
	for o: ZoneObject in level.zone_objects:
		if o.object_name == "cutscebe":
			return o
	return null


static func _place(level: Level, p: Player, x: int, y := -1) -> void:
	p.set_pixel_position(x, BRIDGE_Y - p.height_radius - 1 if y < 0 else y)
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.grounded = y < 0
	level.camera.reset_to_target()


static func _ticks(level: Level, n: int) -> void:
	for i in n:
		level.tick()


static func _bridge_solid(level: Level) -> int:
	var count := 0
	for x: int in BRIDGE_PROBES:
		if level.collision_map.is_solid_at(x, BRIDGE_Y + 4):
			count += 1
	return count


## Llega corriendo, saltando o rodando y comprueba la escena entera.
static func _arrive(character: int, mode: String) -> String:
	var pad := Pad.new()
	var scene := _open(pad)
	var level: Level = scene.level
	var p: Player = level.players[0]
	p.character = CharacterFactory.create(character)
	_place(level, p, 9300)
	var ev := _event(level)
	var sounds: Array = []
	level.sound_requested.connect(func(s: String) -> void: sounds.append([s, ev.ticks]))
	var locked := 0
	var broke_at := -1
	var intact_until_break := true
	var fall_pose := false
	var jumped := false
	for t in 700:
		var jump := mode == "saltar" and not jumped and p.pixel_x() > 9570
		jumped = jumped or jump
		var down := mode == "rodar" and p.pixel_x() > 9520
		pad.state = InputState.make(false, t > 0 and not down, false, down, jump,
				jumped and p.ysp < 0)
		level.tick()
		if p.control_locked:
			locked += 1
		if broke_at < 0 and _bridge_solid(level) == 0:
			broke_at = ev.ticks
		if broke_at < 0 and _bridge_solid(level) != BRIDGE_PROBES.size():
			intact_until_break = false
		if ev.ticks == 230:
			fall_pose = p.board.pose == PlayerBoard.POSE_FALL and p.xsp == 4 * 256
		if ev.done and p.pixel_y() > BRIDGE_Y + 200:
			break
	var got := [locked, p.control_locked, broke_at, intact_until_break, fall_pose,
			p.pixel_y() > BRIDGE_Y + 200, p.dead,
			sounds.filter(func(s: Array) -> bool: return s[0] == "39lo"),
			sounds.filter(func(s: Array) -> bool: return s[0] == "Something is falling")]
	# Sin control con A de 1 a 240; el puente cae en A = 201.
	var want := [240, false, 201, true, true, true, false, [["39lo", 201]],
			[["Something is falling", 206]]]
	_close(scene)
	return "" if got == want else "%d %s: %s; " % [character, mode, str(got)]


func test_los_tres_corriendo_saltando_y_rodando() -> Variant:
	var bad := ""
	for character: int in [PhysicsConstants.CHARACTER_SONIC, PhysicsConstants.CHARACTER_TAILS,
			PhysicsConstants.CHARACTER_KNUCKLES]:
		for mode: String in ["correr", "saltar", "rodar"]:
			bad += _arrive(character, mode)
	return true if bad.is_empty() else bad


## Spin Dash, Boost, vuelo, planeo y Super: la escena arranca, nada hiere y el
## control vuelve.
func test_llegadas_raras_devuelven_el_control() -> Variant:
	var bad := ""
	var cases := {"spindash": PhysicsConstants.CHARACTER_SONIC,
		"boost": PhysicsConstants.CHARACTER_SONIC, "super": PhysicsConstants.CHARACTER_SONIC,
		"volar": PhysicsConstants.CHARACTER_TAILS, "planear": PhysicsConstants.CHARACTER_KNUCKLES}
	for mode: String in cases:
		var pad := Pad.new()
		var scene := _open(pad)
		var level: Level = scene.level
		var p: Player = level.players[0]
		p.character = CharacterFactory.create(cases[mode])
		var ev := _event(level)
		if mode in ["volar", "planear"]:
			_place(level, p, 9560)
			_ticks(level, 2)
			pad.state = InputState.make(false, true, false, false, true, true)
			_ticks(level, 12)
			pad.state = InputState.make(false, true, false, false, false, false)
			_ticks(level, 2)
			pad.state = InputState.make(false, true, false, false, true, true)
			_ticks(level, 2)
		else:
			_place(level, p, 9625)
			p.spindash = mode == "spindash"
			p.gsp = 16 * 256 if mode == "boost" else 0
			p.super_form.active = mode == "super"
			p.rings = 50
		var started := false
		var hurt := false
		for t in 700:
			level.tick()
			started = started or ev.active_scene
			if ev.active_scene and PlayerHealth.can_be_hurt(p):
				hurt = true
			if ev.done:
				break
		var got := [started, hurt, ev.done, p.control_locked, p.spindash, p.dead]
		if got != [true, false, true, false, false, false]:
			bad += "%s: %s; " % [mode, str(got)]
		_close(scene)
	return true if bad.is_empty() else bad


func test_el_puente_sostiene_antes_y_vuelve_al_morir() -> Variant:
	var pad := Pad.new()
	var scene := _open(pad)
	var level: Level = scene.level
	var p: Player = level.players[0]
	var ev := _event(level)
	var bad := ""
	for x: int in [9560, 9760]:
		_place(level, p, x)
		_ticks(level, 120)
		if p.pixel_y() != BRIDGE_Y - p.height_radius - 1 or not p.grounded or ev.active_scene:
			bad += "no sostiene en %d: y=%d; " % [x, p.pixel_y()]
	var lamp := LampPost.Checkpoint.new()
	lamp.x = 9300
	lamp.y = BRIDGE_Y - p.height_radius - 1
	level.checkpoints[p.get_instance_id()] = lamp
	# Reinicio a media escena, con el puente ya roto.
	_place(level, p, 9625)
	_ticks(level, 220)
	if _bridge_solid(level) != 0 or not p.control_locked:
		bad += "a media escena no está roto; "
	level.restart_from_checkpoint(p)
	_ticks(level, 2)
	if _bridge_solid(level) != BRIDGE_PROBES.size() or p.control_locked or ev.active_scene \
			or ev.done or ev.ticks != 0:
		bad += "al reaparecer antes no vuelve: %d %s; " % [_bridge_solid(level), p.control_locked]
	_place(level, p, 9625)
	_ticks(level, 260)
	if not ev.done or _bridge_solid(level) != 0:
		bad += "no se repite entera; "
	# Reaparición pasado el disparador: roto y sin escena.
	lamp.x = 9900
	level.restart_from_checkpoint(p)
	_place(level, p, 9625)
	level.tick()
	if _bridge_solid(level) != 0 or ev.active_scene or p.control_locked:
		bad += "pasado el punto: sólidos %d, escena %s; " % [_bridge_solid(level), ev.active_scene]
	_close(scene)
	return true if bad.is_empty() else bad


func test_el_segundo_jugador_no_la_rompe() -> Variant:
	var scene := _open(Pad.new())
	var level: Level = scene.level
	var ev := _event(level)
	_place(level, level.players[0], 9300)
	var second := level.add_player(InputSource.new(), 9625, BRIDGE_Y - 21)
	_ticks(level, 60)
	var got := [ev.active_scene, second.control_locked, _bridge_solid(level)]
	_close(scene)
	return true if got == [false, false, BRIDGE_PROBES.size()] else str(got)


## La nave: quieta hasta A = 61, sube, baja de 1 en 1 y se para en A = 206.
func test_la_nave_sigue_los_eventos() -> Variant:
	var scene := _open(Pad.new())
	var level: Level = scene.level
	var p: Player = level.players[0]
	var ev := _event(level)
	_place(level, p, 9625)
	var ys := {}
	var xs := {}
	for t in 260:
		level.tick()
		ys[ev.ticks] = ev.ship.y
		xs[ev.ticks] = ev.ship.x
	var got := [xs[1], xs[240], ys[61], ys[62], ys[176] - ys[175], ys[206] - ys[205],
			ys[207] - ys[206], ys[241] - ys[240]]
	var want := [9745, 9745, 732, 728, 1, 1, 0, 0]
	_close(scene)
	return true if got == want else str(got)
