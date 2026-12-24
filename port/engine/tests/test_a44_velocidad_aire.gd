extends RefCounted
## Pruebas del bloque A44:
## - Velocidad en el aire por encima de TOP_SPEED (regla S3K/Mania en PlayerAir).
## - Persistencia del boost (chaos dash) en suelo, aire, bola y rolljump, sin doble disparo.
## - Regresión: por debajo de TOP_SPEED sigue recortando al tope; frenar en el aire no cambia.
## - Estela cian del boost en PlayerEffects (suelo, aire, bola, retraso y limpieza sin fugas).

const C := preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const PE := preload("res://engine/presentation/player/player_effects.gd")


class ScriptedInput:
	extends InputSource
	var state := InputState.new()

	func poll() -> InputState:
		var s := state
		state = InputState.make(s.left, s.right, s.up, s.down, false, s.jump_held)
		return s


## Plataforma plana (cx 0..19, filas 10..15 -> superficie y = 160) seguida de vacío (cx 20..63).
static func _ledge_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(64, 16)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 10, 20, 6, full)
	return m


## Plataforma plana en el centro (cx 40..59) con vacío a la izquierda (cx 0..39).
static func _left_ledge_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(64, 16)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(40, 10, 20, 6, full)
	return m


## Carga peel-out (81 ticks) y suelta arriba manteniendo la dirección.
static func _charge_and_launch_peelout(p: Player, inp: ScriptedInput, go_left: bool) -> void:
	p.facing_left = go_left
	inp.state = InputState.make(false, false, true, false, true, true)
	p.step()
	inp.state = InputState.make(false, false, true, false, false, false)
	for _i in range(C.PEELOUT_CHARGE_TICKS):
		p.step()
	inp.state = InputState.make(go_left, not go_left)
	p.step()


func test_peelout_salir_plataforma_conserva_velocidad() -> Variant:
	var inp := ScriptedInput.new()
	var p := H.make_player(_ledge_map(), inp)
	p.set_pixel_position(100, 140)
	_charge_and_launch_peelout(p, inp, false)
	if p.gsp != C.PEELOUT_SPEED:
		p.free()
		return "peel-out no salio a PEELOUT_SPEED: gsp=%d" % p.gsp
	var exit_xsp := 0
	var air_ticks := 0
	for _t in range(40):
		p.step()
		if not p.grounded:
			if air_ticks == 0:
				exit_xsp = p.xsp
			air_ticks += 1
			if p.xsp < exit_xsp:
				var got := p.xsp
				p.free()
				return "xsp bajo en el aire en tick %d: %d < %d" % [air_ticks, got, exit_xsp]
			if air_ticks >= 10:
				break
	p.free()
	if air_ticks < 10:
		return "no salio de la plataforma (air_ticks=%d)" % air_ticks
	if exit_xsp != C.PEELOUT_SPEED:
		return "velocidad al salir inesperada: %d != %d" % [exit_xsp, C.PEELOUT_SPEED]
	return true


func test_peelout_izquierda_salir_plataforma_conserva_velocidad() -> Variant:
	var inp := ScriptedInput.new()
	var p := H.make_player(_left_ledge_map(), inp)
	p.set_pixel_position(800, 140)
	_charge_and_launch_peelout(p, inp, true)
	if p.gsp != -C.PEELOUT_SPEED:
		p.free()
		return "peel-out izquierda no salio a -PEELOUT_SPEED: gsp=%d" % p.gsp
	var air_ticks := 0
	for _t in range(40):
		p.step()
		if not p.grounded:
			air_ticks += 1
			if p.xsp != -C.PEELOUT_SPEED:
				var got := p.xsp
				p.free()
				return "xsp izquierda cambio en el aire (tick %d): %d != %d" % [air_ticks, got, -C.PEELOUT_SPEED]
			if air_ticks >= 10:
				break
	p.free()
	if air_ticks < 10:
		return "no salio de la plataforma izquierda (air_ticks=%d)" % air_ticks
	return true


func test_boost_salto_conserva_velocidad_y_no_doble_disparo() -> Variant:
	var inp := ScriptedInput.new()
	var p := H.make_player(H.flat_floor_map(), inp)
	p.set_pixel_position(64, 140)
	p.gsp = C.TOP_SPEED
	p.xsp = C.TOP_SPEED
	p.character.chaos_dash.counter = C.CHAOS_DASH_TICKS
	var dash_count := [0]
	p.sound_requested.connect(func(n: String) -> void:
		if n == C.PEELOUT_DASH_SOUND:
			dash_count[0] += 1
	)
	inp.state = InputState.make(false, true)
	# Tick 1: dispara boost (counter -> 101, gsp/xsp -> CHAOS_DASH_SPEED).
	p.step()
	if not p.character.chaos_dash.fired or p.gsp != C.CHAOS_DASH_SPEED or p.xsp != C.CHAOS_DASH_SPEED:
		var msg := "boost no disparo o no sincronizo xsp: fired=%s gsp=%d xsp=%d" % [
			str(p.character.chaos_dash.fired), p.gsp, p.xsp
		]
		p.free()
		return msg
	# Tick 2: saltar en el tick inmediato al boost manteniendo derecha.
	inp.state = InputState.make(false, true, false, false, true, true)
	p.step()
	if p.grounded or p.xsp != C.CHAOS_DASH_SPEED:
		var msg := "salto tras boost perdio velocidad: gnd=%s xsp=%d" % [str(p.grounded), p.xsp]
		p.free()
		return msg
	# 10 ticks en el aire con ysp < -1024 (sin JumpPeakDecelerate): xsp debe mantenerse exacto.
	for t in range(1, 11):
		p.step()
		if p.xsp != C.CHAOS_DASH_SPEED:
			var msg := "tick aereo %d recorto xsp: %d != %d" % [t, p.xsp, C.CHAOS_DASH_SPEED]
			p.free()
			return msg
		if not p.character.chaos_dash.fired:
			p.free()
			return "se perdio chaos_dash_fired en tick aereo %d" % t
	if dash_count[0] != 1:
		var dc: int = dash_count[0]
		p.free()
		return "boost disparo %d veces, esperado 1" % dc
	p.free()
	return true


func test_boost_sigue_en_bola_y_rolljump() -> Variant:
	var inp := ScriptedInput.new()
	var p := H.make_player(H.flat_floor_map(), inp)
	p.set_pixel_position(64, 140)
	p.gsp = C.TOP_SPEED
	p.xsp = C.TOP_SPEED
	p.character.chaos_dash.counter = C.CHAOS_DASH_TICKS
	var dash_count := [0]
	p.sound_requested.connect(func(n: String) -> void:
		if n == C.PEELOUT_DASH_SOUND:
			dash_count[0] += 1
	)
	inp.state = InputState.make(false, true)
	p.step() # dispara boost
	var prev_cnt: int = p.character.chaos_dash.counter
	# Empezar a rodar (abajo sin derecha 1 tick).
	inp.state = InputState.make(false, false, false, true)
	p.step()
	if not p.rolling or not p.character.chaos_dash.fired or p.character.chaos_dash.counter != prev_cnt + 1:
		var msg := "fallo al entrar en bola: roll=%s fired=%s cnt=%d" % [
			str(p.rolling), str(p.character.chaos_dash.fired), p.character.chaos_dash.counter
		]
		p.free()
		return msg
	prev_cnt = p.character.chaos_dash.counter
	# Rodar 4 ticks manteniendo derecha.
	inp.state = InputState.make(false, true)
	for _i in range(4):
		p.step()
		if not p.rolling or not p.character.chaos_dash.fired or p.character.chaos_dash.counter != prev_cnt + 1:
			var msg := "se perdio racha rodando: roll=%s fired=%s cnt=%d" % [
				str(p.rolling), str(p.character.chaos_dash.fired), p.character.chaos_dash.counter
			]
			p.free()
			return msg
		prev_cnt = p.character.chaos_dash.counter
	var roll_xsp := p.xsp
	# Saltar desde bola (rolljump) manteniendo derecha.
	inp.state = InputState.make(false, true, false, false, true, true)
	p.step()
	if p.grounded or not p.rolljumping or not p.character.chaos_dash.fired:
		var msg := "fallo en rolljump: gnd=%s rj=%s fired=%s" % [
			str(p.grounded), str(p.rolljumping), str(p.character.chaos_dash.fired)
		]
		p.free()
		return msg
	prev_cnt = p.character.chaos_dash.counter
	for t in range(1, 9):
		p.step()
		if p.xsp != roll_xsp or not p.character.chaos_dash.fired or p.character.chaos_dash.counter != prev_cnt + 1:
			var msg := "fallo en aire tras rolljump tick %d: xsp=%d (esp %d) fired=%s cnt=%d" % [
				t, p.xsp, roll_xsp, str(p.character.chaos_dash.fired), p.character.chaos_dash.counter
			]
			p.free()
			return msg
		prev_cnt = p.character.chaos_dash.counter
	if dash_count[0] != 1:
		var dc: int = dash_count[0]
		p.free()
		return "boost disparo %d veces en bola/rolljump, esperado 1" % dc
	p.free()
	return true


func test_aire_bajo_tope_recorta_y_frenado_no_cambia() -> Variant:
	var map := H.flat_floor_map()
	# Derecha por debajo del tope: 1520 + 24 -> recortado a 1536.
	var p := H.make_air_player(map, H.hold(true, false, 5), 100 << 8, 80 << 8, C.TOP_SPEED - 16, 0)
	p.step()
	var rx := p.xsp
	p.free()
	if rx != C.TOP_SPEED:
		return "derecha bajo tope dio %d, esperado %d" % [rx, C.TOP_SPEED]
	# Izquierda por debajo del tope: -1520 - 24 -> recortado a -1536.
	p = H.make_air_player(map, H.hold(false, true, 5), 100 << 8, 80 << 8, -(C.TOP_SPEED - 16), 0)
	p.step()
	var lx := p.xsp
	p.free()
	if lx != -C.TOP_SPEED:
		return "izquierda bajo tope dio %d, esperado %d" % [lx, -C.TOP_SPEED]
	# Frenar en el aire por encima del tope (moviéndose a la derecha, pulsando izquierda):
	# 2560 - 24 = 2536.
	p = H.make_air_player(map, H.hold(false, true, 5), 100 << 8, 80 << 8, C.CHAOS_DASH_SPEED, 0)
	p.step()
	var bx := p.xsp
	p.free()
	if bx != C.CHAOS_DASH_SPEED - C.AIR_ACCEL:
		return "frenado aereo sobre tope dio %d, esperado %d" % [bx, C.CHAOS_DASH_SPEED - C.AIR_ACCEL]
	return true


func test_estela_cian_boost_suelo_aire_bola_y_limpieza() -> Variant:
	var level: Level = LEVEL_SCENE.instantiate()
	level.collision_map = H.flat_floor_map()
	level.loaded = true
	var inp := ScriptedInput.new()
	var p: Player = H.PLAYER_SCENE.instantiate()
	p.collision_map = level.collision_map
	p.input_source = inp
	p.driven_by_level = true
	p.set_pixel_position(64, 140)
	level.add_child(p)
	level.players.append(p)

	var animator := p.get_node("Animator") as PlayerAnimator
	var fx_node: PE = PE.new()
	level.add_child(fx_node)
	fx_node.setup(level)
	var view := Rect2i(0, 0, 2048, 256)
	var base_children := fx_node.get_child_count()

	# Sin boost: no hay estela.
	p.gsp = C.TOP_SPEED
	p.xsp = C.TOP_SPEED
	p.character.chaos_dash.counter = C.CHAOS_DASH_TICKS - 4
	inp.state = InputState.make(false, true)
	var pos_hist: Array[Vector2] = []
	for _i in range(4):
		p.step()
		animator.tick()
		pos_hist.append(Vector2(p.pixel_x(), p.pixel_y()) + animator.sprite.position)
		fx_node.tick(view, false)
	if not fx_node.boost_trail_of(p).is_empty():
		level.free()
		return "aparecio estela antes de activar boost"

	# Tick 5: se activa el boost en el suelo.
	p.step()
	animator.tick()
	pos_hist.append(Vector2(p.pixel_x(), p.pixel_y()) + animator.sprite.position)
	fx_node.tick(view, false)
	var trails := fx_node.boost_trail_of(p)
	if trails.is_empty():
		level.free()
		return "no se creo estela al activar boost en el suelo"
	var trail: PE.Fx = trails[0]
	var delay0: int = PE.BOOST_TRAIL_CLONES[0]["delay"]
	var alpha0: float = PE.BOOST_TRAIL_CLONES[0]["alpha"]
	var expected_pos := pos_hist[pos_hist.size() - 1 - delay0]
	if trail.sprite.position != expected_pos:
		var got := trail.sprite.position
		level.free()
		return "posicion de estela %s != esperada %s (retraso %d ticks)" % [
			str(got), str(expected_pos), delay0
		]
	if trail.sprite.z_index != PE.Z_BACK:
		var z := trail.sprite.z_index
		level.free()
		return "z_index de estela %d != Z_BACK (%d)" % [z, PE.Z_BACK]
	var expected_mod := Color(
		PE.BOOST_TRAIL_COLOR.r,
		PE.BOOST_TRAIL_COLOR.g,
		PE.BOOST_TRAIL_COLOR.b,
		alpha0
	)
	if not trail.sprite.modulate.is_equal_approx(expected_mod):
		var m := trail.sprite.modulate
		level.free()
		return "color/alfa de estela %s != %s" % [str(m), str(expected_mod)]

	# Entrar en bola (rodando) y avanzar delay0 ticks: estela sigue y muestra bola.
	inp.state = InputState.make(false, false, false, true)
	p.step()
	animator.tick()
	fx_node.tick(view, false)
	inp.state = InputState.make(false, true)
	for _i in range(delay0):
		p.step()
		animator.tick()
		fx_node.tick(view, false)
	trails = fx_node.boost_trail_of(p)
	if trails.is_empty() or trails[0].anim != PlayerAnimator.ANIM_ROLL:
		var msg := "estela en bola fallo: count=%d anim=%d" % [
			trails.size(), trails[0].anim if not trails.is_empty() else -1
		]
		level.free()
		return msg

	# Saltar (aire en bola): estela sigue activa y detrás de Sonic.
	inp.state = InputState.make(false, true, false, false, true, true)
	p.step()
	animator.tick()
	fx_node.tick(view, false)
	for _i in range(delay0 + 1):
		p.step()
		animator.tick()
		fx_node.tick(view, false)
	trails = fx_node.boost_trail_of(p)
	if p.grounded or trails.is_empty() or trails[0].sprite.position.x >= float(p.pixel_x()):
		var msg := "estela en aire fallo: gnd=%s count=%d tx=%s px=%d" % [
			str(p.grounded), trails.size(),
			str(trails[0].sprite.position.x) if not trails.is_empty() else "null", p.pixel_x()
		]
		level.free()
		return msg

	# Fin de la racha del boost: la estela desaparece sin fugas de nodos.
	p.xsp = 0
	p.gsp = 0
	p.step()
	animator.tick()
	fx_node.tick(view, false)
	if p.character.chaos_dash.fired or not fx_node.boost_trail_of(p).is_empty():
		level.free()
		return "estela no desaparecio al terminar el boost"
	# Esperar a que expiren las estrellitas starl 4 para comprobar que no quedan nodos huérfanos.
	for _i in range(40):
		fx_node.tick(view, false)
	var after_children := fx_node.get_child_count()
	level.free()
	if after_children != base_children:
		return "fuga de nodos en PlayerEffects: %d != %d" % [after_children, base_children]
	return true
