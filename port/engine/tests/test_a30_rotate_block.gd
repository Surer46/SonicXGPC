extends RefCounted
## A30: medio loop del Acto 1 y Rotate Block (docs/DECISIONES.md, A30). Los
## valores esperados salen de los eventos, del layout y de las imágenes, no de
## las constantes del motor.

const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const H := preload("res://engine/tests/helpers.gd")
const SCREEN := Vector2i(427, 240)

## [x del loop, x de salida de la carrera, y de reposo en esa x].
const LOOPS := [[3512, 3372, 2217], [5268, 5078, 1344], [8998, 8902, 866]]


func _scene(input: InputSource) -> Node2D:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(SCREEN, false, input)
	return sc


## Corre hacia la derecha con ReplayInput desde antes del loop, a `gsp`
## subpíxeles por tick. Devuelve {passed, ticks, ceiling_layers, max_pin}.
func _run_loop(loop: Array, gsp: int = 6 * 256) -> Dictionary:
	var sc := _scene(ReplayInput.new().add(InputState.make(false, true), 400))
	var level: Level = sc.level
	var p: Player = sc.player
	p.set_pixel_position(loop[1], loop[2])
	p.gsp = gsp
	level.camera.reset_to_target()
	var out := {"passed": false, "ticks": 400, "ceiling_layers": [], "max_pin": 0}
	var pin := 0
	var last := Vector2i.ZERO
	for t in 400:
		level.tick()
		var now := Vector2i(p.pixel_x(), p.pixel_y())
		pin = pin + 1 if now == last and p.grounded and absi(p.gsp) >= 640 else 0
		out["max_pin"] = maxi(out["max_pin"], pin)
		last = now
		# Techo: ángulo $80 +- $10.
		if p.grounded and absi(p.ground_angle - 0x80) <= 0x10 and not out["ceiling_layers"].has(p.collision_layer_index):
			out["ceiling_layers"].append(p.collision_layer_index)
		if p.pixel_x() > loop[0] + 420:
			out["passed"] = true
			out["ticks"] = t + 1
			break
	sc.free()
	return out


# 1. #516 miraba XSpeed (velocidad sobre el suelo): en el techo del loop el
# cambiador pone la capa B y el jugador baja por la izquierda y sale. Con la
# capa A se caía dentro y volvía a subir sin salir nunca. Se corre a 13 px/tick:
# con la corrección salen los tres y sin ella ninguno. Otras velocidades siguen
# fallando por ángulos de colisión erróneos (docs/DECISIONES.md, A30).
func test_medios_loops_se_recorren() -> Variant:
	var bad: Array = []
	for loop: Array in LOOPS:
		var r := _run_loop(loop, 13 * 256)
		if not r["passed"]:
			bad.append("loop %d: no sale en 400 ticks" % loop[0])
		if not r["ceiling_layers"].has(LevelCollisionMap.Layer.B):
			bad.append("loop %d: en el techo nunca en la capa B (%s)" % [loop[0], str(r["ceiling_layers"])])
		if r["max_pin"] >= 10:
			bad.append("loop %d: clavado %d ticks" % [loop[0], r["max_pin"]])
	return true if bad.is_empty() else str(bad)


# 1b. Player_MovementValues B: apoyado manda gsp (aunque xsp sea contraria,
# como en un techo, o gsp == 0 tras chocar con una pared); en el aire manda xsp.
func test_cambiador_usa_la_velocidad_sobre_el_suelo() -> Variant:
	var sw := LayerSwitcher.create(1, "LayerChange_Switch", Rect2i(100, 116, 16, 48), -1)
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	p.set_pixel_position(108, 140)
	var got: Array = []
	# [grounded, gsp, xsp]: los casos con gsp == 0 en el suelo no cambian de capa.
	for c: Array in [
		[true, 600, -600], [true, -600, 600], [true, 0, 600],
		[false, -600, 600], [true, 0, -600], [false, 600, -600],
	]:
		p.grounded = c[0]
		p.gsp = c[1]
		p.xsp = c[2]
		LayerSwitcher.apply_all(p, [sw])
		got.append(p.collision_layer_index)
	p.free()
	var a := LevelCollisionMap.Layer.A
	var b := LevelCollisionMap.Layer.B
	if got != [b, a, a, b, b, a]:
		return "capas: %s" % str(got)
	# En el suelo chocando contra una pared: gsp pasa a 0 mientras xsp != 0;
	# el cambiador no debe cambiar la capa.
	var m := H.flat_floor_map()
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(8, 6, 1, 4, full)
	var lv := Level.new()
	lv.screen_size_override = SCREEN
	lv.load_map(m, null, 9, Vector2i(100, 140))
	lv.set_objects([], [LayerSwitcher.create(1, "LayerChange_Switch", Rect2i(110, 116, 16, 48), -1)], [])
	var pw := lv.add_player(H.hold(true, false, 10), 115, 140)
	pw.gsp = 1024
	pw.collision_layer_index = a
	lv.tick()
	var ok := pw.grounded and pw.gsp == 0 and pw.xsp != 0 and pw.collision_layer_index == a
	var msg := "pared: grounded=%s gsp=%d xsp=%d layer=%d" % [
		str(pw.grounded), pw.gsp, pw.xsp, pw.collision_layer_index]
	lv.free()
	return true if ok else msg


# --- Rotate Block (G208 #1907-#1910, G167 #1398, G163 #1337, G96 #801-#808) ---
# Anclas del layout del acto 1: id 138 en (8222, 1311) e id 206 en (4420, 1726).
const A138 := Vector2i(8222, 1311)
const A206 := Vector2i(4420, 1726)


## Deja a p cayendo con el sensor superior (Y - 13) sobre la barra del brazo 0,
## que en el primer tick está a 62 px a la derecha del ancla.
func _drop_on_bar(p: Player, anchor: Vector2i) -> void:
	p.set_pixel_position(anchor.x + 62, anchor.y + 11)
	p.grounded = false
	p.xsp = 0
	p.ysp = 256


## Posición de colgado con la rueda a deg grados: barra a 62 px y 28 px debajo.
func _hang_point(anchor: Vector2i, deg: int) -> Vector2i:
	var a := deg_to_rad(deg)
	return Vector2i(int(anchor.x + cos(a) * 62), int(anchor.y + sin(a) * 62) + 28)


func _pos(p: Player) -> Vector2i:
	return Vector2i(p.pixel_x(), p.pixel_y())


# a) El medio loop de x = 3512 lanza a Sonic hasta la rueda de (4420, 1726):
# corriendo a 12 px/tick y sin saltar, se agarra sin haberse clavado antes.
func test_del_medio_loop_a_la_rueda() -> Variant:
	var sc := _scene(ReplayInput.new().add(InputState.make(false, true), 400))
	var level: Level = sc.level
	var p: Player = sc.player
	p.set_pixel_position(LOOPS[0][1], LOOPS[0][2])
	p.gsp = 12 * 256
	level.camera.reset_to_target()
	var pin := 0
	var max_pin := 0
	var last := Vector2i.ZERO
	var grab_tick := -1
	for t in 400:
		level.tick()
		if p.hang_wheel != null:
			grab_tick = t
			break
		pin = pin + 1 if _pos(p) == last else 0
		max_pin = maxi(max_pin, pin)
		last = _pos(p)
	var bad: Array = []
	if grab_tick < 0:
		bad.append("no se agarra (acaba en %s)" % str(_pos(p)))
	else:
		if p.hang_wheel.center != A206:
			bad.append("rueda %s" % str(p.hang_wheel.center))
		for t in 120:
			level.tick()
		if p.hang_wheel == null or p.dead or _pos(p).distance_to(A206 + Vector2i(0, 28)) > 63.5:
			bad.append("no sigue colgado: %s" % str(_pos(p)))
	if max_pin >= 10:
		bad.append("clavado %d ticks" % max_pin)
	sc.free()
	return true if bad.is_empty() else str(bad)


# b) #1398 agarra y #1337 lleva al jugador con la barra, 1 grado por tick.
func test_agarra_y_gira_con_la_rueda() -> Variant:
	var sc := _scene(ReplayInput.new())
	var level: Level = sc.level
	var p: Player = sc.player
	var sounds: Array = []
	p.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	_drop_on_bar(p, A138)
	var bad: Array = []
	for t in 360:
		level.tick()
		if p.hang_wheel == null or _pos(p) != _hang_point(A138, t) or p.grounded:
			bad.append("tick %d: colgado=%s pos=%s" % [t, str(p.hang_wheel != null), str(_pos(p))])
			break
	if sounds != ["25"]:
		bad.append("sonidos: %s" % str(sounds))
	sc.free()
	return true if bad.is_empty() else str(bad)


# b2. #1398: con "abajo" pulsado, subiendo o en el suelo no agarra.
func test_no_agarra_con_abajo_ni_subiendo() -> Variant:
	var bad: Array = []
	for c: Array in [["abajo", InputState.make(false, false, false, true), 256],
			["subiendo", InputState.make(), -256]]:
		var sc := _scene(ReplayInput.new().add(c[1], 1))
		var p: Player = sc.player
		_drop_on_bar(p, A138)
		p.ysp = c[2]
		sc.level.tick()
		if p.hang_wheel != null:
			bad.append(c[0])
		sc.free()
	# En el suelo: llamar directamente a RotateWheel.update_player con
	# grounded = true e ysp > 0 para probar el filtro de grounded sin pasar
	# antes por PlayerGround.ground_step().
	var w := RotateWheel.create(138, A138)
	var p_g := H.make_player(H.flat_floor_map(), ReplayInput.new())
	_drop_on_bar(p_g, A138)
	p_g.grounded = true
	p_g.ysp = 256
	RotateWheel.update_player(p_g, [w])
	if p_g.hang_wheel != null:
		bad.append("suelo")
	p_g.free()
	return true if bad.is_empty() else str(bad)


# c) #805 / #807 / #808: saltar suelta con ysp = -6 px/tick y xsp = 0 o ±2.
func test_al_saltar_se_suelta() -> Variant:
	var bad: Array = []
	# [izquierda, derecha, xsp esperada]
	for c: Array in [[false, false, 0], [false, true, 512], [true, false, -512], [true, true, -512]]:
		var input := ReplayInput.new().add(InputState.make(), 30)
		input.add(InputState.make(c[0], c[1], false, false, true, true), 1)
		input.add(InputState.make(false, false, false, false, false, true), 5)
		var sc := _scene(input)
		var level: Level = sc.level
		var p: Player = sc.player
		_drop_on_bar(p, A138)
		for t in 31:
			level.tick()
		if p.hang_wheel != null or p.xsp != c[2] or p.ysp != -1536 or not p.jumping or not p.rolling:
			bad.append("%s: colgado=%s xsp=%d ysp=%d" % [str(c), str(p.hang_wheel != null), p.xsp, p.ysp])
		var y := p.pixel_y()
		level.tick()
		if p.hang_wheel != null or p.pixel_y() != y - 6:
			bad.append("%s: tick siguiente y %d -> %d" % [str(c), y, p.pixel_y()])
		sc.free()
	return true if bad.is_empty() else str(bad)


# c2. #806: el daño suelta conservando su velocidad; muerte y ahogo también sueltan.
func test_el_dano_suelta() -> Variant:
	var bad: Array = []
	# Daño: conserva xsp/ysp del empuje (#806) y se aleja de la barra.
	var sc := _scene(ReplayInput.new())
	var level: Level = sc.level
	var p: Player = sc.player
	p.rings = 1
	_drop_on_bar(p, A138)
	level.tick()
	var grabbed := p.hang_wheel != null
	var pos0 := _pos(p)
	PlayerHealth.hurt(p, p.pixel_x() + 8, level)
	var hurt_xsp := p.xsp
	var hurt_ysp := p.ysp
	level.tick()
	if not grabbed or not p.hurt or p.hang_wheel != null \
			or p.xsp != hurt_xsp or p.ysp != hurt_ysp + 48 \
			or p.pixel_x() >= pos0.x or p.pixel_y() >= pos0.y:
		bad.append("daño: grab=%s hurt=%s hang=%s xsp=%d ysp=%d pos=%s->%s" % [
			str(grabbed), str(p.hurt), str(p.hang_wheel != null),
			p.xsp, p.ysp, str(pos0), str(_pos(p))])
	sc.free()
	# Muerte: suelta y aplica el rebote de muerte.
	var sc2 := _scene(ReplayInput.new())
	var lv2: Level = sc2.level
	var p2: Player = sc2.player
	_drop_on_bar(p2, A138)
	lv2.tick()
	var pos2 := _pos(p2)
	PlayerHealth.kill(p2)
	lv2.tick()
	if not p2.dead or p2.hang_wheel != null or p2.ysp >= 0 or p2.pixel_y() >= pos2.y:
		bad.append("muerte: dead=%s hang=%s ysp=%d y=%d->%d" % [
			str(p2.dead), str(p2.hang_wheel != null), p2.ysp, pos2.y, p2.pixel_y()])
	sc2.free()
	# Ahogo: bajo el agua se ahoga y suelta la rueda.
	var sc3 := _scene(ReplayInput.new())
	var lv3: Level = sc3.level
	var p3: Player = sc3.player
	var wl := WaterLevel.new()
	wl.level_y = 1000
	lv3.set_water(wl)
	_drop_on_bar(p3, A138)
	lv3.tick()
	p3.air_left = 0
	for t in 70:
		lv3.tick()
		if p3.drowning and p3.hang_wheel == null:
			break
	if not p3.drowning or p3.hang_wheel != null:
		bad.append("ahogo: drowning=%s hang=%s" % [str(p3.drowning), str(p3.hang_wheel != null)])
	sc3.free()
	return true if bad.is_empty() else str(bad)


# d) Sin jugador cerca las ruedas giran solas, una por ancla.
func test_la_rueda_gira_sola() -> Variant:
	var sc := _scene(ReplayInput.new())
	var level: Level = sc.level
	var bad: Array = []
	if level.wheels.size() != 6:
		bad.append("%d ruedas" % level.wheels.size())
	for t in 91:
		level.tick()
	for w: RotateWheel in level.wheels:
		if w.angle_deg != 90 or w.bar_position(0) != w.center + Vector2i(0, 62):
			bad.append("rueda %d: %d grados, barra %s" % [w.id, w.angle_deg, str(w.bar_position(0))])
	sc.free()
	return true if bad.is_empty() else str(bad)


# e) Dos jugadores en dos ruedas: cada uno con la suya; soltarse uno no suelta
# al otro.
func test_dos_jugadores_en_dos_ruedas() -> Variant:
	var sc := _scene(ReplayInput.new())
	var level: Level = sc.level
	var p1: Player = sc.player
	var input := ReplayInput.new().add(InputState.make(), 20)
	input.add(InputState.make(false, false, false, false, true, true), 1)
	var p2 := level.add_player(input, 0, 0)
	_drop_on_bar(p1, A138)
	_drop_on_bar(p2, A206)
	var bad: Array = []
	for t in 40:
		level.tick()
		if p1.hang_wheel == null or p1.hang_wheel.center != A138 or _pos(p1) != _hang_point(A138, t):
			bad.append("jugador 1 en el tick %d: %s" % [t, str(_pos(p1))])
			break
		if t < 20 and (p2.hang_wheel == null or p2.hang_wheel.center != A206 or _pos(p2) != _hang_point(A206, t)):
			bad.append("jugador 2 en el tick %d: %s" % [t, str(_pos(p2))])
			break
		if t == 20 and p2.hang_wheel != null:
			bad.append("el jugador 2 no se soltó")
	sc.free()
	return true if bad.is_empty() else str(bad)


# A30b (hallazgo 1): control_locked suelta y evita agarrar; captura de Special
# Stage y PlayerHealth.respawn dejan hang_wheel == null.
func test_control_locked_captura_y_respawn_sueltan() -> Variant:
	var bad: Array = []
	# Colgado con control_locked se suelta en el siguiente tick.
	var sc := _scene(ReplayInput.new())
	var lv: Level = sc.level
	var p: Player = sc.player
	_drop_on_bar(p, A138)
	lv.tick()
	if p.hang_wheel == null:
		bad.append("locked: no se agarró")
	p.control_locked = true
	lv.tick()
	if p.hang_wheel != null:
		bad.append("locked: sigue colgado")
	sc.free()
	# Cayendo con control_locked no se agarra.
	var sc2 := _scene(ReplayInput.new())
	var p2: Player = sc2.player
	_drop_on_bar(p2, A138)
	p2.control_locked = true
	sc2.level.tick()
	if p2.hang_wheel != null:
		bad.append("cayendo con control_locked se agarró")
	sc2.free()
	# Captura de Special Stage y posterior liberación dejan hang_wheel == null.
	var sc3 := _scene(ReplayInput.new())
	var lv3: Level = sc3.level
	var p3: Player = sc3.player
	_drop_on_bar(p3, A138)
	lv3.tick()
	lv3.capture_for_special_stage(p3, 1, 1)
	if p3.hang_wheel != null:
		bad.append("captura: hang_wheel no es null")
	p3.set_pixel_position(100, 100)
	lv3.release_captured_player(p3)
	lv3.tick()
	if p3.hang_wheel != null or _pos(p3).distance_to(A138) < 100:
		bad.append("tras liberar captura: hang=%s pos=%s" % [str(p3.hang_wheel != null), str(_pos(p3))])
	sc3.free()
	# PlayerHealth.respawn directo (reset_abilities) deja hang_wheel == null.
	var sc4 := _scene(ReplayInput.new())
	var p4: Player = sc4.player
	_drop_on_bar(p4, A138)
	sc4.level.tick()
	PlayerHealth.respawn(p4, 200, 200)
	if p4.hang_wheel != null:
		bad.append("respawn: hang_wheel no es null")
	sc4.free()
	return true if bad.is_empty() else str(bad)


# A30b (hallazgo 3): colgado, resortes y plataformas sólidas no apoyan ni
# corrompen al jugador, y el salto de salida conserva ysp = -6 px/tick.
func test_colgado_ignora_resorte_y_plataforma() -> Variant:
	var bad: Array = []
	# Resorte en la trayectoria de la rueda: no dispara ni altera ysp.
	var sc := _scene(ReplayInput.new())
	var lv: Level = sc.level
	var p: Player = sc.player
	var w: RotateWheel = lv.wheels[0]
	var bar0 := w.arm_point(0, 62)
	lv.springs.append(Spring.create(999, "YellowSpring_Up", bar0.x, bar0.y + 28 + 20, "yellow", "up"))
	_drop_on_bar(p, w.center)
	for t in 21:
		lv.tick()
		if p.spring_launched or p.hang_wheel == null or p.ysp != 0:
			bad.append("resorte tick %d: spring=%s hang=%s ysp=%d" % [
				t, str(p.spring_launched), str(p.hang_wheel != null), p.ysp])
			break
	sc.free()
	# Plataforma en la trayectoria + salto de salida con ysp = -6 px/tick.
	var inp := ReplayInput.new().add(InputState.make(), 12)
	inp.add(InputState.make(false, false, false, false, true, true), 1)
	inp.add(InputState.make(false, false, false, false, false, true), 3)
	var sc2 := _scene(inp)
	var lv2: Level = sc2.level
	var p2: Player = sc2.player
	var w2: RotateWheel = lv2.wheels[0]
	var a10 := deg_to_rad(10)
	var px10 := int(w2.center.x + cos(a10) * 62)
	var py10 := int(w2.center.y + sin(a10) * 62) + 28
	lv2.platforms.append(PlatformFall.create(999, "PlatformFall", px10, py10 + 19))
	_drop_on_bar(p2, w2.center)
	for t in 12:
		lv2.tick()
		if p2.grounded or p2.on_object or p2.hang_wheel == null:
			bad.append("plataforma tick %d: grounded=%s on_object=%s hang=%s" % [
				t, str(p2.grounded), str(p2.on_object), str(p2.hang_wheel != null)])
			break
	lv2.tick()
	var y_jump := p2.pixel_y()
	if p2.hang_wheel != null or p2.grounded or p2.on_object or p2.standing_on != null \
			or p2.spring_launched or p2.ysp != -1536:
		bad.append("salto: hang=%s grounded=%s on_obj=%s ysp=%d" % [
			str(p2.hang_wheel != null), str(p2.grounded), str(p2.on_object), p2.ysp])
	lv2.tick()
	if p2.pixel_y() != y_jump - 6 or p2.grounded:
		bad.append("tras salto: y %d -> %d grounded=%s ysp=%d" % [
			y_jump, p2.pixel_y(), str(p2.grounded), p2.ysp])
	sc2.free()
	return true if bad.is_empty() else str(bad)


# A30b (hallazgo 5): carry() no reinicia pos_record mientras cuelga.
func test_pos_record_avanza_colgado() -> Variant:
	var sc := _scene(ReplayInput.new())
	var lv: Level = sc.level
	var p: Player = sc.player
	_drop_on_bar(p, A138)
	for t in 30:
		lv.tick()
	var ok := p.hang_wheel != null and p.pos_record_index == 30 and p.recorded_x(0) != p.recorded_x(20)
	var msg := "hang=%s idx=%d x0=%d x20=%d" % [
		str(p.hang_wheel != null), p.pos_record_index, p.recorded_x(0), p.recorded_x(20)]
	sc.free()
	return true if ok else msg


# A30b (hallazgo 7): LevelEffects y RotateWheel coinciden en posición tras level.tick().
func test_efectos_sincronizados_con_rueda() -> Variant:
	var sc := _scene(ReplayInput.new())
	var lv: Level = sc.level
	var p: Player = sc.player
	var view := LevelObjectsView.new()
	view.culling = false
	view.setup(lv)
	var w: RotateWheel = lv.wheels[0]
	_drop_on_bar(p, w.center)
	lv.camera.reset_to_target()
	var bad: Array = []
	for t in 15:
		lv.tick()
		view.tick()
		var bars: Array = view.effects.of_handle(253)
		for arm in 4:
			var expected := w.bar_position(arm)
			var found := false
			for fx: RefCounted in bars:
				if Vector2i(fx.sprite.position) == expected:
					found = true
					break
			if not found:
				bad.append("tick %d brazo %d: falta %s" % [t, arm, str(expected)])
				break
		if not bad.is_empty():
			break
	view.free()
	sc.free()
	return true if bad.is_empty() else str(bad)
