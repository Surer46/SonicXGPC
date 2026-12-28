extends RefCounted
## A470: las corrientes de agua de Wood Works se comportan como el aceite de Oil
## Ocean (decisión de Zuy, 2026-12-27), con los niveles reales.

const ACT := "res://levels/wood_works/act_%d/wood_works_%d.tscn"
const SLIDE := preload("res://levels/wood_works/common/objects/water_slide.gd")
const CHARACTERS: Array[String] = ["sonic", "tails", "knuckles"]
## Tramos (piezas seguidas del mismo sentido) de cada acto.
const RUNS := {1: 6, 2: 12}
const SLIDE_TICKS := 300
const LAND_TICKS := 300


class Pad:
	extends InputSource
	var state := InputState.new()

	func poll() -> InputState:
		var out := state.duplicate_state()
		state.jump_pressed = false
		return out


static func _open(act: int, pad: InputSource, character := "sonic") -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(ACT % [act, act]) as PackedScene).instantiate()
	var ok: bool = scene.setup(Vector2i(427, 240), false, pad)
	MenuRoutes.launched_character_id = previous
	if ok:
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _slides(level: Level) -> Array:
	return level.zone_objects.filter(func(o: LevelObject) -> bool: return o.get_script() == SLIDE)


## Cada tramo: {side, span, top} con la pieza por donde se entra.
static func _runs(level: Level) -> Array:
	var runs: Array = []
	for zone: Array in _slides(level)[0].slides.zones:
		var side := 1 if zone[0] == SLIDE.Piece.RIGHT else -1
		var run := {"side": side, "rects": [zone[1]]}
		for other: Dictionary in runs.duplicate():
			if other["side"] != side:
				continue
			if other["rects"].any(func(r: Rect2i) -> bool: return r.grow(2).intersects(zone[1])):
				run["rects"].append_array(other["rects"])
				runs.erase(other)
		runs.append(run)
	for run: Dictionary in runs:
		var span: Rect2i = run["rects"][0]
		var top: Rect2i = span
		for r: Rect2i in run["rects"]:
			span = span.merge(r)
			if r.position.x * run["side"] < top.position.x * run["side"]:
				top = r
		run["span"] = span
		run["top"] = top
	return runs


## Suelta al jugador, de pie y quieto, sobre el principio del tramo.
static func _drop(level: Level, p: Player, run: Dictionary) -> void:
	var top: Rect2i = run["top"]
	p.set_pixel_position(top.position.x + 20 if run["side"] > 0 else top.end.x - 20,
			top.position.y + 10)
	p.rolling = false
	p.jumping = false
	p.set_stand_radii()
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	# Un bit de apoyo del tramo anterior lo despegaría en el primer tick.
	for o: LevelObject in level.platforms + level.zone_objects:
		o.set_standing(p, false)
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.move_lock = 0
	level.camera.reset_to_target()


## Avanza hasta que la corriente lo coge.
static func _until_sliding(level: Level, p: Player) -> bool:
	var slide: LevelObject = _slides(level)[0]
	for i in 90:
		level.tick()
		if slide.is_sliding(p):
			return true
	return false


func _check_runs(act: int) -> Variant:
	var scene := _open(act, InputSource.new())
	if scene == null:
		return "el acto %d no carga" % act
	var level: Level = scene.level
	var p: Player = scene.player
	var slide: LevelObject = _slides(level)[0]
	var runs := _runs(level)
	var errors := ""
	if runs.size() != RUNS[act]:
		errors += "%d tramos; " % runs.size()
	p.invincible = true
	for run: Dictionary in runs:
		var side: int = run["side"]
		var span: Rect2i = run["span"]
		var where := "A%d %s lado %d" % [act, span.position, side]
		_drop(level, p, run)
		if not _until_sliding(level, p):
			errors += "%s: no entra; " % where
			continue
		var top_speed := 0
		for i in SLIDE_TICKS:
			top_speed = maxi(top_speed, p.gsp * side)
			level.tick()
			if not slide.is_sliding(p):
				break
		if top_speed < PhysicsConstants.SLIDE_PUSH_SPEED:
			errors += "%s: solo llega a %d; " % [where, top_speed]
		# Ha salido por el final: dentro del tramo no se ha despegado.
		var past := p.pixel_x() >= span.end.x if side > 0 else p.pixel_x() <= span.position.x
		if slide.is_sliding(p) or not past or p.ysp < 0:
			errors += "%s: sale en (%d,%d) con ysp %d; " % [where, p.pixel_x(), p.pixel_y(), p.ysp]
		var landed := false
		for i in LAND_TICKS:
			level.tick()
			if p.dead or p.grounded:
				landed = p.grounded and not p.dead
				break
		if not landed:
			errors += "%s: no acaba en el suelo (%d,%d), muerto=%s; " % [where,
					p.pixel_x(), p.pixel_y(), p.dead]
	_close(scene)
	return true if errors == "" else errors


func test_cada_tramo_del_acto_1() -> Variant:
	return _check_runs(1)


func test_cada_tramo_del_acto_2() -> Variant:
	return _check_runs(2)


func test_el_salto_saca_de_la_corriente() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var pad := Pad.new()
		var scene := _open(1, pad, character)
		var level: Level = scene.level
		var p: Player = scene.player
		var slide: LevelObject = _slides(level)[0]
		p.invincible = true
		var run: Dictionary = _runs(level).filter(
				func(r: Dictionary) -> bool: return r["span"].size.x > 600)[0]
		_drop(level, p, run)
		_until_sliding(level, p)
		for i in 30:
			level.tick()
		# Abajo + salto: sin agacharse no hay Spin Dash, salta.
		pad.state.down = true
		pad.state.jump_pressed = true
		pad.state.jump_held = true
		var before := p.gsp
		level.tick()
		if p.grounded or not p.jumping or p.spindash or p.xsp * run["side"] < before / 2:
			errors += "%s: no salta (%s); " % [character, [p.grounded, p.jumping, p.spindash, p.xsp]]
		if slide.is_sliding(p) or p.input_source != pad:
			errors += "%s: sigue deslizándose o sin devolver la entrada; " % character
		if p.move_lock != PhysicsConstants.SLIDE_MOVE_LOCK:
			errors += "%s: move_lock %d; " % [character, p.move_lock]
		_close(scene)
	return true if errors == "" else errors


func test_dentro_no_se_frena_ni_se_rueda() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var pad := Pad.new()
		var scene := _open(1, pad, character)
		var level: Level = scene.level
		var p: Player = scene.player
		var slide: LevelObject = _slides(level)[0]
		p.invincible = true
		var run: Dictionary = _runs(level).filter(
				func(r: Dictionary) -> bool: return r["span"].size.x > 600)[0]
		var sounds: Array = []
		p.sound_requested.connect(func(s: String) -> void: sounds.append(s))
		_drop(level, p, run)
		_until_sliding(level, p)
		pad.state.down = true
		pad.state.left = run["side"] > 0
		pad.state.right = run["side"] < 0
		for i in 40:
			level.tick()
			if p.rolling or p.ducking or p.spindash or not slide.is_sliding(p):
				errors += "%s tick %d: %s; " % [character, i,
						[p.rolling, p.ducking, p.spindash, slide.is_sliding(p)]]
				break
		# Con solo abajo tampoco.
		pad.state.left = false
		pad.state.right = false
		for i in 10:
			level.tick()
			if p.rolling or p.ducking:
				errors += "%s: rueda con abajo; " % character
				break
		if p.gsp * run["side"] < PhysicsConstants.SLIDE_PUSH_SPEED:
			errors += "%s: la dirección contraria lo frena (%d); " % [character, p.gsp]
		if SampleNames.SPIN in sounds:
			errors += "%s: suena rodar; " % character
		# Al reaparecer se le devuelve su entrada.
		slide.reset_spawn()
		if p.input_source != pad or slide.is_sliding(p):
			errors += "%s: reset_spawn no devuelve la entrada; " % character
		_close(scene)
	return true if errors == "" else errors
