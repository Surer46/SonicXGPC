extends RefCounted
## A391: columpio, corrientes con burbujas y lanzadera de Peak Panic (Acto 2).

const C := preload("res://engine/physics_constants.gd")
const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const SWING := preload("res://levels/peak_panic/act_2/objects/swing.gd")
const CURRENTS := preload("res://levels/peak_panic/act_2/objects/water_currents.gd")
const LAUNCHER := preload("res://levels/peak_panic/act_2/objects/launcher.gd")
const WATER := "res://assets/water/water.json"


func _level() -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(2)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_2, rules.start_position, rules.layout_path())
	return level


func _of(level: Level, script: Script) -> Array:
	return level.zone_objects.filter(func(o: ZoneObject) -> bool: return o.get_script() == script)


func _done(level: Level, bad: Array) -> Variant:
	var msg := str(bad)
	level.free()
	return true if bad.is_empty() else msg


func _expect(bad: Array, what: String, got: Variant, want: Variant) -> void:
	if got != want:
		bad.append("%s: %s y no %s" % [what, got, want])


## Jugador en el aire en (x, y) con la velocidad dada.
func _place(p: Player, x: int, y: int, xsp := 0, ysp := 0) -> void:
	p.set_pixel_position(x, y)
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.jumping = false
	p.xsp = xsp
	p.gsp = 0
	p.ysp = ysp


func test_claim_toma_sus_objetos_y_sus_piezas() -> Variant:
	var level := _level()
	var bad: Array = []
	_expect(bad, "columpios", _of(level, SWING).size(), 3)
	# Las 7 ascendentes (4 con hotspot bajo el mapa conservadas por keep_outside_map)
	# y las 3 laterales.
	_expect(bad, "corrientes", _of(level, CURRENTS).size(), 10)
	_expect(bad, "lanzaderas", _of(level, LAUNCHER).size(), 19)
	for o: ZoneObject in _of(level, SWING):
		_expect(bad, "piezas del columpio", o.layout_ids().size(), 4)
	var taken := ["Wrecking Ball 2", "Wrecking Ball 3", "Wrecking Ball 4", "Chain Link 4",
		"Chain Link 5", "Active 55", "Active 58", "Active 59"]
	for e: Dictionary in level.inert_objects:
		if str(e["object"]) in taken:
			bad.append("queda inerte %s %d" % [e["object"], e["id"]])
	return _done(level, bad)


## Centro del jugador de pie en el piso del cuenco.
func _floor_y(o: ZoneObject, p: Player) -> int:
	return o.y - C.PP_SWING_HALF_H + C.BOWL_DEPTH - p.height_radius


## Sube al jugador a la primera bola y da el tick que la pone en marcha.
func _board(level: Level, p: Player) -> ZoneObject:
	var o: ZoneObject = _of(level, SWING)[0]
	_place(p, o.x + 10, _floor_y(o, p), 300, 100)
	o.step(level)
	return o


func test_columpio_gira_baja_y_para() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var bad: Array = []
	var o := _board(level, p)
	var top := o.spawn_y * C.PP_SWING_UNIT
	_expect(bad, "sujeto", [o.is_held(p), p.pixel_x(), p.xsp, o.moving], [true, o.spawn_x, 0, true])
	_expect(bad, "tick 1", [o.angle, o.speed, o.height], [18050, 52, top])
	var stop := 0
	for k in range(2, 600):
		o.step(level)
		if o.is_held(p) and (p.pixel_x() != o.x or p.pixel_y() != _floor_y(o, p)):
			bad.append("tick %d: jugador en %d,%d y bola en %d,%d" % [k, p.pixel_x(), p.pixel_y(), o.x, o.y])
			break
		if k == 10:
			_expect(bad, "tick 10", [o.angle, o.speed, o.height], [18590, 70, top])
		if k == 26:
			_expect(bad, "tick 26", [o.angle, o.speed, o.height], [19950, 102, top + 2])
		if o.finished:
			stop = k
			break
	if stop < 345 or stop > 465:
		bad.append("para en el tick %d" % stop)
	o.step(level)
	# 320 ticks de bajada: 100 acelerando (10100) y 220 a D = 3 (44000).
	_expect(bad, "reposo", [o.angle, o.x, o.y], [0, o.spawn_x + 248, o.spawn_y + 541])
	_expect(bad, "sigue sujeto hasta saltar", o.is_held(p), true)
	p.grounded = false
	p.ysp = -0x680
	o.step(level)
	_expect(bad, "salta", [o.is_held(p), o.is_standing(p)], [false, false])
	_place(p, o.x, _floor_y(o, p), 0, 100)
	o.step(level)
	_expect(bad, "parada no sujeta", [o.is_held(p), o.is_standing(p), o.moving], [false, true, false])
	return _done(level, bad)


func test_columpio_vuelve_al_reaparecer() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var bad: Array = []
	var o := _board(level, p)
	for k in 60:
		o.step(level)
	level._respawn(p)
	_expect(bad, "suelta al reiniciar", p.held_still, false)
	_expect(bad, "reinicio", [o.x, o.y, o.angle, o.speed, o.moving, o.is_held(p)],
		[o.spawn_x, o.spawn_y, C.PP_SWING_START_ANGLE, C.PP_SWING_SPEED_START, false, false])
	return _done(level, bad)


func _current(level: Level, object_name: String) -> ZoneObject:
	for o: ZoneObject in _of(level, CURRENTS):
		if o.object_name == object_name:
			return o
	return null


func test_corrientes_empujan_hasta_su_tope() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var bad: Array = []
	var up := _current(level, CURRENTS.UPDRAFT)
	_place(p, up.x, up.y - 200)
	p.jumping = true
	up.step(level)
	_expect(bad, "subida, 1 tick", [p.ysp, p.jumping], [-102, false])
	for k in 20:
		up.step(level)
	_expect(bad, "tope de subida", p.ysp, -1122)
	p.ysp = 0
	p.grounded = true
	up.step(level)
	_expect(bad, "despega", [p.grounded, p.ysp], [false, -102])
	_place(p, up.x + 100, up.y - 200)
	up.step(level)
	_expect(bad, "fuera de la subida", p.ysp, 0)
	var side := _current(level, CURRENTS.SIDE)
	_place(p, side.x + 100, side.y)
	side.step(level)
	_expect(bad, "derecha, 1 tick", p.xsp, 51)
	for k in 40:
		side.step(level)
	_expect(bad, "tope a la derecha", p.xsp, 1326)
	p.xsp = 0
	p.gsp = 0
	p.grounded = true
	side.step(level)
	_expect(bad, "en el suelo", [p.xsp, p.gsp], [51, 51])
	return _done(level, bad)


func test_burbujas_limite_borrado_y_azar_propio() -> Variant:
	var level := _level()
	level.water_level = null
	var p := level.add_start_player(ReplayInput.new())
	var bad: Array = []
	var owner: ZoneObject = _of(level, CURRENTS)[0]
	var up := _current(level, CURRENTS.UPDRAFT)
	var pool: Variant = owner.bubbles.up
	_place(p, up.x, up.y - 200)
	level.camera.cam_x = up.x - 200
	level.camera.cam_y = up.y - 600
	var level_state: int = level._rng.state
	up.step(level)
	_expect(bad, "una por tick", pool.alive_count(), 1)
	var first: Vector2i = pool.bubbles[0].pos
	var view_end := level.camera.view_y() + level.camera.screen_size().y
	_expect(bad, "nace bajo la vista", first.y, view_end + C.PP_BUBBLE_EDGE)
	owner.step(level)
	var rise: int = first.y - pool.bubbles[0].pos.y
	if rise < 2 or rise > 6:
		bad.append("sube %d px" % rise)
	for k in 80:
		up.step(level)
	_expect(bad, "límite", pool.alive_count(), C.PP_BUBBLE_LIMIT)
	_expect(bad, "azar del nivel intacto", level._rng.state, level_state)
	_expect(bad, "una pieza por hueco", owner.visible_parts().size(), C.PP_BUBBLE_LIMIT)
	_place(p, 0, 0)
	level.tick_count = C.PP_BUBBLE_CLEAR_TICK
	owner.step(level)
	_expect(bad, "borrado a los 2 s", pool.alive_count(), 0)
	# Reaparecer reinicia la semilla: la primera burbuja sale igual.
	owner.reset_spawn()
	_place(p, up.x, up.y - 200)
	up.step(level)
	_expect(bad, "misma burbuja tras reiniciar", pool.bubbles[0].pos, first)
	return _done(level, bad)


func test_lanzadera_retiene_y_dispara() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var bad: Array = []
	var pad: ZoneObject = _of(level, LAUNCHER)[0]
	var sounds: Array = []
	level.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	var sound_ticks: Array[int] = []
	level.sound_requested.connect(func(_n: String) -> void: sound_ticks.append(level.tick_count))
	_place(p, pad.x, pad.y, 0, C.PP_LAUNCHER_MIN_YSP - 1)
	pad.step(level)
	_expect(bad, "despacio no la coge", pad.state.held.size(), 0)
	for c: Array in [[1000, 1500], [-1000, -1500], [-3000, -3840], [2000, 2560]]:
		level.tick_count += 100
		_place(p, pad.x, pad.y - 10, 500, c[0])
		pad.step(level)
		_expect(bad, "sonido en agarre %d" % c[0], sound_ticks.back(), level.tick_count)
		_expect(bad, "retenido %d" % c[0], [p.pixel_y(), p.xsp, p.ysp], [pad.y, 0, 0])
		for k in C.PP_LAUNCHER_HOLD_TICKS - 1:
			level.tick_count += 1
			pad.step(level)
		_expect(bad, "a los 24 ticks sigue %d" % c[0], p.ysp, 0)
		level.tick_count += 1
		pad.step(level)
		_expect(bad, "sale %d" % c[0], p.ysp, c[1])
	_expect(bad, "sonidos", sounds, [SampleNames.PP_LAUNCHER_GRAB, SampleNames.PP_LAUNCHER_GRAB,
		SampleNames.PP_LAUNCHER_GRAB, SampleNames.PP_LAUNCHER_GRAB])
	_expect(bad, "sin sonido al salir", sounds.size(), 4)
	var released := level.tick_count
	for t: int in [1, C.PP_LAUNCHER_COOLDOWN_TICKS, C.PP_LAUNCHER_COOLDOWN_TICKS + 1]:
		level.tick_count = released + t
		_place(p, pad.x, pad.y, 0, 1000)
		pad.step(level)
		_expect(bad, "recarga, tick %d" % t, pad.state.held.size(), 1 if t > 10 else 0)
	level._respawn(p)
	_expect(bad, "reinicio al reaparecer", [pad.state.held.size(), pad.state.cooldown.size()], [0, 0])
	return _done(level, bad)


## Con el tick entero del nivel: la física del jugador no lo saca de la lanzadera.
func test_lanzadera_en_el_tick_del_nivel() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var bad: Array = []
	var pad: ZoneObject = _of(level, LAUNCHER)[0]
	_place(p, pad.x, pad.y - 10, 0, 800)
	level.camera.reset_to_target()
	level.tick()
	var key := p.get_instance_id()
	if not pad.state.held.has(key):
		bad.append("no la coge")
		return _done(level, bad)
	var saved: int = pad.state.held[key]["ysp"]
	for k in C.PP_LAUNCHER_HOLD_TICKS - 1:
		level.tick()
		_expect(bad, "fijo en el tick %d" % (k + 2), p.pixel_y(), pad.y)
		if not bad.is_empty():
			return _done(level, bad)
	level.tick()
	_expect(bad, "sale", [pad.state.held.size(), p.ysp], [0, saved * 3 / 2])
	return _done(level, bad)
