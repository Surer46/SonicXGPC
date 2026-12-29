extends RefCounted
## A519: las corrientes y objetos que toman o lanzan al jugador limpian
## rolljumping (regla de Sonic 3: bclr #Status_RollJump); los resortes y el
## salto rodando libre lo conservan.

const C := preload("res://engine/physics_constants.gd")
const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const WATER := "res://assets/water/water.json"
const CURRENTS := preload("res://levels/peak_panic/act_2/objects/water_currents.gd")
const EGGMAN_CYCLONE := preload("res://levels/peak_panic/act_1/boss/eggman_cyclone.gd")
const UPDRAFT := preload("res://levels/wood_works/common/objects/updraft.gd")
const SPIN_WHEEL := preload("res://levels/wood_works/common/objects/spin_wheel.gd")
const ARROW_LAUNCHER := preload("res://levels/wood_works/common/objects/arrow_launcher.gd")
const LIFT_CHAMBER := preload("res://levels/wood_works/act_2/objects/lift_chamber.gd")
const WOOD_ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const WOOD_ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const VIEW := Vector2i(533, 240)
const CURRENT_SPOTS: Array[Vector2i] = [
	Vector2i(16967, 5838),
	Vector2i(21168, 5864),
	Vector2i(26664, 5928),
]


class _HoldInput extends InputSource:
	var left := false
	var right := false
	var jump_held := false
	var tick := 0

	func poll() -> InputState:
		tick += 1
		var press := jump_held and tick % 20 == 0
		return InputState.make(left, right, false, false, press, jump_held and tick % 20 < 10)


static func _level_pp2() -> Level:
	var lv := Level.new()
	var rules := PEAK_PANIC.new(2)
	lv.zone = rules
	lv.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_2, rules.start_position, rules.layout_path())
	lv.camera.resize(VIEW)
	return lv


static func _open_scene(path: String, input: InputSource) -> Node2D:
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	if scene.setup(VIEW, false, input):
		return scene
	scene.free()
	AudioCatalog.set_zone("")
	return null


static func _close_scene(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _set_rolljump(p: Player, at: Vector2i, grounded: bool) -> void:
	p.board.reset()
	p.reset_abilities()
	p.dead = false
	p.hurt = false
	p.drowning = false
	p.control_locked = false
	p.move_lock = 0
	p.grounded = grounded
	p.on_object = false
	p.standing_on = null
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.rolling = true
	p.set_roll_radii()
	p.jumping = true
	p.rolljumping = true
	p.set_pixel_position(at.x, at.y)


static func _find_object(lv: Level, script_ref: Script) -> ZoneObject:
	for o: ZoneObject in lv.zone_objects:
		if o.get_script() == script_ref:
			return o
	return null


## Peak Panic Acto 2: en las tres corrientes (16967, 5838), (21168, 5864) y
## (26664, 5928), entrar con salto rodando y mantener izquierda permite salir
## de la caja de la corriente y tocar suelo en 420 ticks.
func test_corrientes_pp2_liberan_salto_rodando() -> Variant:
	var inp := _HoldInput.new()
	var lv := _level_pp2()
	var p := lv.add_start_player(inp)
	for _i in 130:
		lv.tick()
	var bad: Array[String] = []
	for spot: Vector2i in CURRENT_SPOTS:
		inp.left = false
		inp.jump_held = false
		inp.tick = 0
		_set_rolljump(p, Vector2i(spot.x, spot.y - 300), false)
		lv.camera.set_target(p)
		lv.camera.reset_to_target()
		inp.left = true
		inp.jump_held = true
		var box := Rect2i(spot + C.PP_UPDRAFT_BOX.position, C.PP_UPDRAFT_BOX.size)
		var landed := -1
		var entered := false
		var exited := false
		for i in 420:
			p.invulnerable_time = 100
			p.air_left = 30
			lv.tick()
			var inside := box.has_point(Vector2i(p.pixel_x(), p.pixel_y()))
			if inside:
				entered = true
			elif entered:
				exited = true
			if landed < 0 and p.grounded:
				landed = i
			if exited and landed >= 0:
				break
		if not entered or not exited or landed < 0 or p.rolljumping:
			bad.append("%s entered=%s exited=%s landed=%d rolljumping=%s x=%d" % [
				str(spot), str(entered), str(exited), landed, str(p.rolljumping), p.pixel_x()])
	lv.free()
	return true if bad.is_empty() else "; ".join(bad)


## La corriente lateral de Peak Panic Acto 2 también limpia rolljumping.
func test_corriente_lateral_pp2_limpia_salto_rodando() -> Variant:
	var lv := _level_pp2()
	var p := lv.add_start_player(InputSource.new())
	var side: ZoneObject = null
	for o: ZoneObject in lv.zone_objects:
		if o.get_script() == CURRENTS and o.object_name == CURRENTS.SIDE:
			side = o
			break
	if side == null:
		lv.free()
		return "no se encontró corriente lateral Active 59"
	_set_rolljump(p, Vector2i(side.x, side.y) + C.PP_SIDE_CURRENT_BOX.get_center(), false)
	side.step(lv)
	var still_locked := p.rolljumping
	var pushed := p.xsp > 0
	lv.free()
	if not pushed:
		return "la corriente lateral no empujó al jugador"
	return true if not still_locked else "la corriente lateral dejó rolljumping en true"


## Ciclón de Eggman (Peak Panic Acto 1): al lanzar al jugador con
## PP_CYCLONE_LAUNCH limpia rolljumping.
func test_ciclon_eggman_limpia_salto_rodando() -> Variant:
	var lv := _level_pp2()
	var p := lv.add_start_player(InputSource.new())
	_set_rolljump(p, Vector2i(p.pixel_x(), p.pixel_y()), true)
	var boss := EGGMAN_CYCLONE.new()
	boss.cyclone = {
		"x": p.pixel_x(),
		"y": p.pixel_y(),
		"a": 100,
		"b": C.PP_CYCLONE_CATCH_FROM + 1,
	}
	boss._step_contact(lv)
	var launched := p.ysp == C.PP_CYCLONE_LAUNCH and p.float_spin
	var still_locked := p.rolljumping
	lv.free()
	if not launched:
		return "el ciclón no lanzó al jugador"
	return true if not still_locked else "el ciclón dejó rolljumping en true"


## Wood Works updraft: al tocar la corriente limpia rolljumping.
func test_updraft_wood_works_limpia_salto_rodando() -> Variant:
	var scene := _open_scene(WOOD_ACT_1, InputSource.new())
	if scene == null:
		return "no cargó wood_works_1.tscn"
	var lv: Level = scene.level
	var up := _find_object(lv, UPDRAFT)
	if up == null:
		_close_scene(scene)
		return "no se encontró updraft en Wood Works 1"
	var p := lv.players[0] as Player
	_set_rolljump(p, Vector2i(up.x, up.y) + C.UPDRAFT_BOX.get_center(), false)
	up.loaded = true
	up.step(lv)
	var lifted := p.ysp == C.UPDRAFT_YSP and p.float_spin
	var still_locked := p.rolljumping
	_close_scene(scene)
	if not lifted:
		return "updraft no alzó al jugador"
	return true if not still_locked else "updraft dejó rolljumping en true"


## Wood Works spin_wheel: al lanzar al jugador limpia rolljumping.
func test_spin_wheel_limpia_salto_rodando() -> Variant:
	var scene := _open_scene(WOOD_ACT_1, InputSource.new())
	if scene == null:
		return "no cargó wood_works_1.tscn"
	var lv: Level = scene.level
	var wheel: ZoneObject = null
	for o: ZoneObject in lv.zone_objects:
		if o.get_script() == SPIN_WHEEL and SPIN_WHEEL.LAUNCHERS.has(o.object_name):
			wheel = o
			break
	if wheel == null:
		_close_scene(scene)
		return "no se encontró spin_wheel lanzadora en Wood Works 1"
	var p := lv.players[0] as Player
	_set_rolljump(p, Vector2i(wheel.x, wheel.y), false)
	wheel.loaded = true
	wheel.step(lv)
	var launched: bool = wheel.cooldown_of(p) > 0
	var still_locked := p.rolljumping
	_close_scene(scene)
	if not launched:
		return "spin_wheel no lanzó al jugador"
	return true if not still_locked else "spin_wheel dejó rolljumping en true"


## Wood Works arrow_launcher (flecha clavada) y lift_chamber: al apoyar al
## jugador como sólido, SolidObject.ride -> reset_on_floor limpia rolljumping.
func test_flecha_y_ascensor_limpian_al_apoyar() -> Variant:
	var scene := _open_scene(WOOD_ACT_2, InputSource.new())
	if scene == null:
		return "no cargó wood_works_2.tscn"
	var lv: Level = scene.level
	var p := lv.players[0] as Player
	var bad: Array[String] = []
	var launcher := _find_object(lv, ARROW_LAUNCHER)
	if launcher == null:
		bad.append("sin arrow_launcher")
	else:
		var arrow: LevelObject = ARROW_LAUNCHER.Arrow.new()
		arrow.setup(1, 1, launcher.x, launcher.y)
		arrow.stuck = true
		arrow.d_tenths = arrow.hotspot_y() * C.ARROW_FALL_TENTHS_SCALE
		_set_rolljump(p, Vector2i.ZERO, false)
		p.set_pixel_position(arrow.x, arrow.y - C.ARROW_HALF_H - p.height_radius)
		p.ysp = C.SUBPIXELS_PER_PIXEL
		arrow._step_stuck(lv, launcher)
		if not p.grounded or p.rolljumping:
			bad.append("flecha grounded=%s rolljumping=%s" % [str(p.grounded), str(p.rolljumping)])
	var lift := _find_object(lv, LIFT_CHAMBER)
	if lift == null:
		bad.append("sin lift_chamber")
	else:
		_set_rolljump(p, Vector2i.ZERO, false)
		p.set_pixel_position(lift.x, lift.y - C.LIFT_CHAMBER_HALF_H - p.height_radius)
		p.ysp = C.SUBPIXELS_PER_PIXEL
		lift.step(lv)
		if not p.grounded or p.rolljumping:
			bad.append("ascensor grounded=%s rolljumping=%s" % [str(p.grounded), str(p.rolljumping)])
	_close_scene(scene)
	return true if bad.is_empty() else "; ".join(bad)


## Fuera de las corrientes: un salto rodando sigue sin cambiar xsp con la
## dirección, y un resorte normal (abajo, sin aterrizar) conserva rolljumping.
func test_salto_rodando_libre_y_resorte_conservan_rolljumping() -> Variant:
	var inp := _HoldInput.new()
	var lv := _level_pp2()
	var p := lv.add_start_player(inp)
	_set_rolljump(p, Vector2i(p.pixel_x(), p.pixel_y() - 120), false)
	var xsp0 := p.xsp
	inp.left = true
	p.step()
	var air_changed := p.xsp != xsp0 or not p.rolljumping
	p.board.reset()
	p.rolling = true
	p.set_roll_radii()
	p.jumping = true
	p.rolljumping = true
	p.grounded = false
	p.on_object = false
	p.ysp = -C.SUBPIXELS_PER_PIXEL
	var sp := Spring.create(999, "spring_down", p.pixel_x(), p.pixel_y() - C.SPRING_V_D2 - p.height_radius + C.SOLID_Y_MARGIN + 1, "yellow", "down")
	sp.step(lv)
	var spring_kept := p.rolljumping and p.ysp == -sp.force
	var spring_msg := "el resorte normal no conservó rolljumping (ysp=%d rolljumping=%s)" % [p.ysp, str(p.rolljumping)]
	lv.free()
	if air_changed:
		return "un salto rodando libre cambió xsp o perdió rolljumping"
	return true if spring_kept else spring_msg
