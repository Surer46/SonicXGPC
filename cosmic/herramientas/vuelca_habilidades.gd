extends "vuelca_movimiento.gd"
# Vuelca lo que hacen las habilidades de Sonic, Tails y los escudos en GDScript
# (player/characters/) y el tick de suelo, rodar y aire completo con ellas:
# función a función con estados preparados y recorridos seguidos.
# godot --headless --path SXGPC/port --script <este> -- <carpeta de salida>
# Formato (enteros de 32 bits): ancho, alto, celdas de paleta, casos; paleta y
# capas como en vuelca_jugador_terreno.gd; y por caso: función, 4 argumentos,
# entrada, personaje, ajustes (22), datos (11), estado de entrada (59), estado de
# salida (59), avisos y valor devuelto. El orden es el de
# prueba_habilidades.cpp.

const CASOS_POR_ACTO := 15000 # función a función
const TICKS_DE_RECORRIDO := 6000 # por acto
const MINIMO := 200 # de cada rama, sumando los actos
const LEJOS := -999999 # rastro sin reiniciar
# Nombre, personaje (0 Sonic, 1 Tails, -1 cualquiera), estado del que parte y peso.
const HABILIDADES := [
	["ground_step", -1, "ground_step", 8], ["roll_step", -1, "roll_step", 2], ["air_step", -1, "air_step", 14],
	["ground_action", -1, "ground_step", 5], ["air_begin", -1, "air_step", 6], ["air_action", -1, "air_step", 6],
	["swap_action", -1, "air_step", 2], ["land", -1, "land", 3], ["rebound_before_move", 0, "air_step", 3],
	["rebound_after_move", 0, "air_step", 2], ["speed_after_move", 0, "ground_step", 8],
	["cancel_lost_states", -1, "ground_step", 8], ["cancel_charge", -1, "ground_step", 1], ["cancel", -1, "air_step", 2],
	["shield_changed", -1, "air_step", 1], ["reset", -1, "air_step", 1], ["shield_move", -1, "air_step", 1],
	["is_boosting", -1, "ground_step", 2], ["hits_from_below", 1, "air_step", 5], ["pose", -1, "air_step", 3],
	["rising", -1, "air_step", 1], ["pose_ticks", -1, "ground_step", 1], ["wall_side", -1, "air_step", 1],
	["wall_gap", -1, "air_step", 1], ["swap_use", -1, "air_step", 1], ["has_swap_use", -1, "air_step", 1],
	["peelout.try_start", 0, "ground_step", 4], ["peelout.step", 0, "ground_step", 7],
	["wall.try_wall_stick", 0, "air_step", 7], ["wall.wall_stuck_step", 0, "air_step", 9],
	["shield.try_start", 0, "air_step", 8], ["shield.land", 0, "air_step", 2],
	["shield.check_external_bounce", 0, "air_step", 4], ["shield.bounce", 0, "air_step", 4],
	["flight.step", 1, "air_step", 7], ["flight.drop_into_ball", 1, "air_step", 3], ["flight.stop", 1, "air_step", 2],
]
# Con level_bound dentro: muerto, para que PlayerHealth.kill no haga nada.
const MUEVEN := ["ground_step", "roll_step", "air_step", "ground_action", "peelout.step"]

var _sonic := SonicMoves.new()
var _tails := TailsMoves.new()
var _knuckles := KnucklesMoves.new()
var _oidos: Array[int] = []
var _escuchando := false
var _bordes := [false, false]
var _sumas := {} # rama de una habilidad -> casos


func _initialize() -> void:
	CosmicLink.enabled = false
	if LevelCollisionMap.create(1, 1).native_terrain() != null:
		push_error("la librería sigue encendida")
		quit(1)
		return
	_azar.seed = SEMILLA + 2
	_p = Player.new()
	_registro.foto = _estado_completo
	_registro.foto_ajustes = _ajustes
	# El tercero es otra vez Sonic: aquí Knuckles solo sale donde se pide.
	_tres_personajes = [_sonic, _tails, _sonic]
	_personajes.assign([_sonic, _tails])
	_p.sound_requested.connect(func(n: String) -> void: _oye_sonido(n, false))
	_p.sound_stopped.connect(func(n: String) -> void: _oye_sonido(n, true))
	_p.effect_requested.connect(_oye_efecto)
	var turno := PackedInt32Array()
	for f in HABILIDADES.size():
		for i in int(HABILIDADES[f][3]):
			turno.append(f)
	for nombre: String in MAPAS:
		_vuelca_habilidades(nombre, turno)
	var bien := _informa_ramas()
	_p.free()
	quit(0 if bien else 1)


func _vuelca_habilidades(nombre: String, turno: PackedInt32Array) -> void:
	_mapa = LevelCollisionMap.load_json("res://assets/%s.json" % MAPAS[nombre])
	_p.collision_map = _mapa
	_prepara_celdas()
	_jinete = PackedInt32Array()
	_datos = PackedInt32Array()
	_escritos = 0
	for n in CASOS_POR_ACTO:
		_caso(turno[n % turno.size()])
	_recorre()
	var d := PackedInt32Array([_mapa.width_cells, _mapa.height_cells, _mapa.tiles.size(), _escritos])
	for t in _mapa.tiles:
		d.append_array(t.heights)
		d.append_array(t.widths)
		d.append(t.angle)
		d.append(t.solidity)
	d.append_array(_mapa.cells_a)
	d.append_array(_mapa.cells_b)
	d.append_array(_datos)
	var archivo := FileAccess.open(OS.get_cmdline_user_args()[0].path_join("habilidades_%s.bin" % nombre), FileAccess.WRITE)
	if archivo == null:
		push_error("no se puede escribir el volcado")
		quit(1)
		return
	archivo.store_buffer(d.to_byte_array())
	archivo.close()
	print(nombre, " casos=", _escritos)


# --- Avisos ----------------------------------------------------------------------

## Los códigos son los de cosmic::Aviso (avisos.h).
func _oye_sonido(n: String, parar: bool) -> void:
	# Al preparar el estado, dead y hurt suenan solos: solo vale lo de la llamada.
	if not _escuchando:
		return
	var sonidos := {
		SampleNames.SKID: [0, -1], SampleNames.JUMP: [1, -1], SampleNames.SPIN: [2, 3],
		SampleNames.SPINDASH: [4, 5], SampleNames.SPINDASH_RELEASE: [6, -1], SampleNames.DASH: [7, -1],
		C.PEELOUT_CHARGE_SOUND: [13, 14], C.WALLJUMP_STICK_SOUND: [15, -1], TailsFlight.SOUND_FLY: [16, 17],
		TailsFlight.SOUND_TIRED: [18, 19], SampleNames.SHIELD_FIRE_DASH: [20, -1],
		SampleNames.SHIELD_LIGHTNING_JUMP: [21, -1], SampleNames.SHIELD_BUBBLE_BOUNCE: [22, -1],
	}
	var par: Array = sonidos.get(n, [-1, -1])
	var codigo: int = par[1 if parar else 0]
	if codigo < 0:
		push_error("sonido sin aviso: " + n)
		quit(1)
	_oidos.append(codigo)


func _oye_efecto(nombre: String, desfase: Vector2i, izquierda: bool) -> void:
	var efectos := {
		C.PEELOUT_BOOM_EFFECT: 23, C.PEELOUT_DUST_EFFECT: 24, C.CHAOS_DASH_STAR_EFFECT: 25,
		PlayerShieldMoves.FIRE_EFFECT: 26, PlayerShieldMoves.LIGHTNING_EFFECT: 27,
		PlayerShieldMoves.BUBBLE_EFFECT: 28,
	}
	var esperado := Vector2i(0, C.PEELOUT_DUST_OFFSET_Y) if nombre == C.PEELOUT_DUST_EFFECT else Vector2i.ZERO
	if not efectos.has(nombre) or desfase != esperado:
		push_error("efecto sin aviso: " + nombre)
		quit(1)
		return
	_oidos.append(int(efectos[nombre]) | (256 if izquierda else 0))


func _rampa(_quien: Player) -> Array:
	return []


func _borde(r: Rect2i) -> bool:
	return _bordes[0] if r.position.x < _p.pixel_x() else _bordes[1]


# --- Estado ----------------------------------------------------------------------

func _estado_de_habilidades() -> PackedInt32Array:
	var p := _p
	var s := _sonic
	var t := _tails.flight
	var e := _estado_completo()
	var muestra := 0 if t._sound == "" else (1 if t._sound == TailsFlight.SOUND_FLY else 2)
	e.append_array(PackedInt32Array([int(s.peelout.active), s.peelout.counter, s.chaos_dash.counter,
		int(s.chaos_dash.fired), int(s.wall_jump.stuck), s.wall_jump.counter, s.wall_jump.side, s.wall_jump.gap,
		s.shield_moves.move, int(s.shield_moves.used), int(s.shield_moves.bounce_pending), int(t.active),
		t.ticks_left, t.flap_ticks, int(t.launched), muestra, p.pos_record[0], p.pos_record[1],
		int(p.standing_on != null), int(p.pos_record[0] != LEJOS)]))
	return e


func _datos_del_jugador() -> PackedInt32Array:
	var p := _p
	var escudo := p.shield
	return PackedInt32Array([int(p.dead), int(p.hurt), int(p.invincible), int(p.is_hanging()), int(p.ramp != null),
		int(KnuxRock.is_knuckles(p)), int(_bordes[0]), int(_bordes[1]), escudo, p.camera_top, p.frame_count])


func _uno_de(valores: Array) -> int:
	return valores[_rango(0, valores.size() - 1)]


func _muestra_al_azar() -> String:
	return ["", TailsFlight.SOUND_FLY, TailsFlight.SOUND_TIRED][_rango(0, 2)]


## Mundo y estado de las habilidades al azar, con los valores de cada límite.
func _habilidades_al_azar() -> void:
	var p := _p
	var s := _sonic
	p.dead = false
	p.hurt = false
	p.drowning = false
	p.ramp = null
	p.hang_bar = null
	p.underwater = _prob(0.25)
	p.super_form.active = _prob(0.22)
	p.invincible = _prob(0.1)
	p.shield = _rango(0, 4)
	p.wall_edge_query = _borde if _prob(0.9) else Callable()
	_bordes = [_prob(0.2), _prob(0.2)] if p.wall_edge_query.is_valid() else [false, false]
	p.frame_count = _rango(0, 600) * 16 + C.TAILS_FLY_SFX_PHASE if _prob(0.5) else _rango(0, 10000)
	p.camera_top = p.pixel_y() - C.TAILS_FLY_TOP_MARGIN_PX + _rango(-2, 2) if _prob(0.35) else _rango(0, 200)
	# El cambio de escudo termina la habilidad: el estado va después.
	s.peelout.active = _prob(0.35)
	s.peelout.counter = _uno_de([0, 1, C.PEELOUT_DUST_MIN_TICKS - 1, C.PEELOUT_DUST_MIN_TICKS,
		C.PEELOUT_DUST_MIN_TICKS + 1, C.PEELOUT_CHARGE_TICKS - 1, C.PEELOUT_CHARGE_TICKS,
		C.PEELOUT_CHARGE_TICKS + 1, _rango(0, 200)])
	s.chaos_dash.counter = _uno_de([0, C.CHAOS_DASH_TICKS - 1, C.CHAOS_DASH_TICKS, C.CHAOS_DASH_TICKS + 1,
		_rango(0, 150)])
	s.chaos_dash.fired = s.chaos_dash.counter > C.CHAOS_DASH_TICKS and _prob(0.4)
	s.wall_jump.stuck = _prob(0.3)
	s.wall_jump.counter = _uno_de([0, 1, 2, C.WALLJUMP_LEAP_MAX_COUNTER, C.WALLJUMP_LEAP_MAX_COUNTER + 1,
		C.WALLJUMP_STICK_TICKS, _rango(0, C.WALLJUMP_STICK_TICKS)])
	s.wall_jump.side = _signo()
	s.wall_jump.gap = _rango(-8, 2)
	s.shield_moves.move = _rango(1, 3) if _prob(0.5) else 0
	s.shield_moves.used = _prob(0.2)
	s.shield_moves.bounce_pending = s.shield_moves.move == PlayerShieldMoves.Move.BUBBLE and _prob(0.5)
	var t := _tails.flight
	t._player = p
	t.active = _prob(0.5)
	t.ticks_left = _uno_de([0, 1, 2, C.TAILS_FLY_DURATION_TICKS, _rango(0, C.TAILS_FLY_DURATION_TICKS)])
	t.flap_ticks = _uno_de([-1, -1, 0, C.TAILS_FLY_ASCEND_MAX_TICKS - 1, C.TAILS_FLY_ASCEND_MAX_TICKS - 2,
		_rango(0, C.TAILS_FLY_ASCEND_MAX_TICKS - 1)])
	t.launched = _prob(0.12)
	t._sound = _muestra_al_azar() if t.active else ""


func _velocidad_chaos() -> int:
	return _uno_de([0, C.CHAOS_DASH_MIN_SPEED - 1, C.CHAOS_DASH_MIN_SPEED, C.CHAOS_DASH_MIN_SPEED + 1,
		C.CHAOS_DASH_SPEED, _rango(0, 4096), _rango(C.CHAOS_DASH_MIN_SPEED, 4096)]) * _signo()


## Quieto en suelo llano y con arriba y salto: lo que pide el peel-out.
func _para_peelout(input: InputState) -> void:
	var p := _p
	p.grounded = true
	p.rolling = false
	p.set_stand_radii()
	p.gsp = 0
	p.xsp = 0
	p.ysp = 0
	p.ground_angle = _uno_de([0, 0, 0, C.ANGLE_QUADRANT_ROUND - 1, C.ANGLE_QUADRANT_ROUND,
		256 - C.ANGLE_QUADRANT_ROUND, 255 - C.ANGLE_QUADRANT_ROUND, _rango(0, 255)])
	p.move_lock = 0 if _prob(0.95) else 3
	p.balance = 0 if _prob(0.95) else 1
	p.spindash = _prob(0.03)
	p.ducking = _prob(0.03)
	input.up = _prob(0.95)
	input.down = _prob(0.05)
	input.left = _prob(0.04)
	input.right = _prob(0.04)
	input.jump_pressed = _prob(0.9)


## Lo deja junto a una pared, a la distancia justa del margen.
func _junto_a_pared() -> void:
	var p := _p
	var lado := _signo()
	for intento in 25:
		var punto := _punto_del_terreno()
		p.collision_layer_index = punto[0]
		p.set_pixel_position(int(punto[1]) - lado * _rango(8, 16), int(punto[2]) + _rango(-10, 10))
		var d := PlayerTerrain.wall_dist(p, lado)
		if absi(d) < 14:
			p.x_sub += lado * (d - _rango(-3, C.WALLJUMP_SENSOR_MARGIN + 2)) * 256
			break
	p.horiz_scroll_delay = _rango(0, 100)


## Prepara lo que hace falta para que la función no salga siempre por lo mismo.
func _prepara_habilidad(fun: String, input: InputState) -> void:
	var p := _p
	var s := _sonic
	var t := _tails.flight
	var sonic := p.character == _sonic
	if fun in ["peelout.try_start", "peelout.step", "ground_action", "ground_step"] and sonic and _prob(0.7):
		_para_peelout(input)
	if fun == "peelout.try_start" or (fun in ["ground_action", "ground_step"] and _prob(0.5)):
		s.peelout.active = false
	if fun == "peelout.step":
		s.peelout.active = true
		input.up = _prob(0.65)
	if fun in ["speed_after_move", "is_boosting"]:
		p.grounded = _prob(0.6)
		p.gsp = _velocidad_chaos()
		p.xsp = _velocidad_chaos()
		p.board.riding = _prob(0.08)
	if fun in ["wall.try_wall_stick", "wall.wall_stuck_step"] or (sonic and fun in ["air_step", "air_begin"] and _prob(0.6)):
		if _prob(0.85):
			_junto_a_pared()
		p.grounded = false
		p.jumping = _prob(0.92)
		input.jump_pressed = _prob(0.55)
		s.wall_jump.stuck = fun == "wall.wall_stuck_step" or (fun != "wall.try_wall_stick" and _prob(0.5))
		# Resbala y aterriza.
		if s.wall_jump.stuck and _prob(0.35):
			var suelo := PlayerTerrain.check_floor(p)
			if absi(suelo.x) < 32:
				p.y_sub += suelo.x << 8
		p.camera_top = 0
	if fun == "shield.try_start" or (sonic and fun in ["air_action", "air_step"] and _prob(0.6)):
		p.jumping = _prob(0.9)
		input.jump_pressed = _prob(0.9)
		s.shield_moves.used = _prob(0.12)
		s.wall_jump.stuck = s.wall_jump.stuck and fun != "air_step"
		if fun == "shield.try_start":
			p.underwater = _prob(0.4)
		if fun == "shield.try_start" and _prob(0.08):
			var rodando := p.rolling
			p.rolling = false
			p.character = _knuckles
			p.rolling = rodando
	if fun in ["shield.bounce", "rebound_before_move", "rebound_after_move"]:
		s.shield_moves.move = PlayerShieldMoves.Move.BUBBLE if _prob(0.85) else _rango(0, 2)
		s.shield_moves.bounce_pending = _prob(0.7)
		p.ground_angle = _rango(-48, 48) & 0xFF if _prob(0.8) else _rango(0, 255)
		if _prob(0.5):
			p.ysp = _uno_de([-1, 0, _rango(-2000, 2000)])
	if fun == "shield.check_external_bounce":
		s.shield_moves.move = PlayerShieldMoves.Move.BUBBLE if _prob(0.8) else _rango(0, 2)
		s.shield_moves.bounce_pending = _prob(0.2)
		p.ysp = _uno_de([-1, 0, 1, -600, _rango(-2000, 2000)])
	if fun in ["shield.land", "land"] and _prob(0.7):
		s.shield_moves.move = _rango(1, 3)
		t.active = true
		t._sound = _muestra_al_azar()
	if not sonic and fun in ["air_action", "air_step"] and _prob(0.55):
		t.active = false
		t.launched = _prob(0.1)
		p.jumping = _prob(0.9)
		input.jump_pressed = _prob(0.9)
		var tope := C.UW_JUMP_RELEASE_CAP if p.underwater else C.JUMP_RELEASE_CAP
		p.ysp = _uno_de([-tope - 1, -tope, -tope + 1, _rango(-1600, 600), _rango(-tope, 600)])
		if _prob(0.6):
			p.rolling = true
			p.set_roll_radii()
	if fun in ["flight.step", "flight.stop", "flight.drop_into_ball"] or (not sonic and fun in ["air_step", "air_begin"] and t.active):
		if fun != "flight.stop" or _prob(0.7):
			t.active = true
		if t.active and t._sound == "":
			t._sound = _muestra_al_azar()
		p.grounded = false
		input.jump_pressed = _prob(0.5)
		input.swap_pressed = _prob(0.15) if fun == "air_step" else false
		p.ysp = _uno_de([C.TAILS_FLY_ASCEND_Y_LIMIT - 1, C.TAILS_FLY_ASCEND_Y_LIMIT, C.TAILS_FLY_ASCEND_Y_LIMIT + 1,
			-1, 0, _rango(-1200, 1200)])
		if fun == "flight.drop_into_ball" and _prob(0.5):
			p.rolling = false
			p.set_stand_radii()
	if fun == "swap_action" and not sonic:
		t.active = _prob(0.6)
	if fun in ["cancel_lost_states", "is_boosting"]:
		p.dead = _prob(0.1)
		p.hurt = _prob(0.1)
		p.drowning = _prob(0.1)
		p.grounded = _prob(0.5)
		p.on_object = _prob(0.1)
		p.in_roll_tunnel = _prob(0.1)
		p.ramp = CorkscrewRamp.new() if _prob(0.1) else null
		p.hang_bar = HangBar.new() if _prob(0.1) else null


func _argumentos_de_habilidad(fun: String) -> PackedInt32Array:
	var a := PackedInt32Array([0, 0, 0, 0])
	if fun == "hits_from_below":
		var angulo := _uno_de([C.TAILS_HIT_SECTOR_START - 1, C.TAILS_HIT_SECTOR_START, C.TAILS_HIT_SECTOR_START + 1,
			C.TAILS_HIT_SECTOR_START + C.TAILS_HIT_SECTOR_WIDTH - 1,
			C.TAILS_HIT_SECTOR_START + C.TAILS_HIT_SECTOR_WIDTH, _rango(0, 255)])
		a[0] = _p.pixel_x() - (MdTrig.cos_md(angulo) >> 2) + (_rango(-1, 1) if _prob(0.3) else 0)
		a[1] = _p.pixel_y() - (MdTrig.sin_md(angulo) >> 2) + (_rango(-1, 1) if _prob(0.3) else 0)
	return a


func _llama_habilidad(fun: String, a: PackedInt32Array, input: InputState) -> int:
	var p := _p
	var c := p.character
	var s := _sonic
	var t := _tails.flight
	match fun:
		"ground_step": PlayerGround.ground_step(p, input)
		"roll_step": PlayerRoll.roll_step(p, input)
		"air_step": PlayerAir.air_step(p, input)
		"ground_action": return int(c.ground_action(p, input))
		"air_begin": return c.air_begin(p, input)
		"air_action": c.air_action(p, input)
		"swap_action": c.swap_action(p)
		"land": c.land(p)
		"rebound_before_move": c.rebound_before_move(p)
		"rebound_after_move": c.rebound_after_move(p)
		"speed_after_move": c.speed_after_move(p)
		"cancel_lost_states": c.cancel_lost_states(p)
		"cancel_charge": c.cancel_charge()
		"cancel": c.cancel()
		"shield_changed": c.shield_changed()
		"reset": c.reset(p)
		"shield_move": return c.shield_move()
		"is_boosting": return int(c.is_boosting(p))
		"hits_from_below": return int(c.hits_from_below(p, Vector2i(a[0], a[1])))
		"pose": return c.pose()
		"rising": return int(c.rising())
		"pose_ticks": return c.pose_ticks()
		"wall_side": return c.wall_side()
		"wall_gap": return c.wall_gap()
		"swap_use": return c.swap_use()
		"has_swap_use": return int(c.has_swap_use())
		"peelout.try_start": return int(s.peelout.try_start(p, input))
		"peelout.step": s.peelout.step(p, input)
		"wall.try_wall_stick": return int(s.wall_jump.try_wall_stick(p, input))
		"wall.wall_stuck_step": return int(s.wall_jump.wall_stuck_step(p, input))
		"shield.try_start": s.shield_moves.try_start(p, input)
		"shield.land": s.shield_moves.land()
		"shield.check_external_bounce": s.shield_moves.check_external_bounce(p)
		"shield.bounce": s.shield_moves.bounce(p)
		"flight.step": t.step(p, input)
		"flight.drop_into_ball": t.drop_into_ball(p)
		"flight.stop": t.stop()
	return 0


func _entrada_con_cambio() -> InputState:
	var e := _entrada_al_azar()
	e.swap_pressed = _prob(0.04)
	return e


func _caso(f: int) -> void:
	var fun: String = HABILIDADES[f][0]
	var p := _p
	_mundo_limpio()
	_estado_de_movimiento(HABILIDADES[f][2])
	var quien: int = HABILIDADES[f][1]
	if quien < 0:
		quien = _rango(0, 1)
	var rodando := p.rolling
	p.rolling = false
	p.character = _sonic if quien == 0 else _tails
	if rodando:
		p.rolling = true
		p.set_roll_radii()
	p.board.riding = false
	_habilidades_al_azar()
	var input := _entrada_con_cambio()
	_prepara_habilidad(fun, input)
	if fun in MUEVEN:
		p.dead = true
	p.last_input = input
	p.fell_out = false
	_anota(f, _argumentos_de_habilidad(fun), input)


## Lo que deja el caso anterior y _estado_de_movimiento no toca.
func _mundo_limpio() -> void:
	var p := _p
	p.standing_on = null
	p.board.riding = false
	p.ramp = null
	p.hang_bar = null
	p.shield = 0


## Ejecuta la función sobre el estado actual y la añade al volcado.
func _anota(f: int, a: PackedInt32Array, input: InputState, solo_si_cambia := false) -> void:
	var p := _p
	var fun: String = HABILIDADES[f][0]
	p.pos_record.resize(C.POS_RECORD_ENTRIES * 2)
	p.pos_record.fill(LEJOS)
	var quien := 1 if p.character == _tails else 0
	var ajustes := _ajustes()
	var datos := _datos_del_jugador()
	var antes := _estado_de_habilidades()
	_oidos.clear()
	_escuchando = true
	var r := _llama_habilidad(fun, a, input)
	_escuchando = false
	var despues := _estado_de_habilidades()
	if solo_si_cambia and antes == despues and _oidos.is_empty() and _escritos % 8 != 0:
		return
	var d := _datos
	d.append(f)
	d.append_array(a)
	d.append(_bits(input) | (64 if input.swap_pressed else 0))
	d.append(quien)
	d.append_array(ajustes)
	d.append_array(datos)
	d.append_array(antes)
	d.append_array(despues)
	_pon_avisos(d, _oidos)
	d.append(r)
	_datos = d
	_escritos += 1
	_cuenta_habilidad(fun, quien, ajustes, datos, antes, despues, input, r)


# --- Recorridos ------------------------------------------------------------------

func _indice(fun: String) -> int:
	for f in HABILIDADES.size():
		if HABILIDADES[f][0] == fun:
			return f
	return -1


## Sonic y Tails jugando: cada gancho del tick en el orden de Player.step.
func _recorre() -> void:
	var p := _p
	var mando := InputState.new()
	var modo := 0
	var quedan := 0
	var cargando := 0
	var quieto := 0
	var nada := PackedInt32Array([0, 0, 0, 0])
	var f_cancela := _indice("cancel_lost_states")
	var f_antes := _indice("rebound_before_move")
	var f_despues := _indice("rebound_after_move")
	var f_velocidad := _indice("speed_after_move")
	for tick in TICKS_DE_RECORRIDO:
		if tick % 400 == 0 or quieto > 100 or p.pixel_x() < 0 or p.pixel_x() >= _mapa.width_px \
				or p.pixel_y() < 0 or p.pixel_y() >= _mapa.height_px:
			_nace_con_habilidades(tick / 400)
			quieto = 0
		if tick % 97 == 0:
			p.underwater = _prob(0.25)
			p.super_form.active = _prob(0.2)
			p.shield = _rango(0, 4)
			p.invincible = _prob(0.05)
		if quedan <= 0:
			modo = _rango(0, 4)
			quedan = _rango(30, 180)
			cargando = 0
		quedan -= 1
		match modo:
			0, 1: # correr y saltar, con pulsaciones en el aire
				var salta := _prob(0.08)
				mando = InputState.make(modo == 0, modo == 1, false, false, salta, salta or _prob(0.8), _prob(0.01))
				if _prob(0.02) and p.grounded:
					p.gsp = _rango(1600, 3000) * (-1 if modo == 0 else 1)
			2: # peel-out
				if p.grounded and p.gsp == 0 and cargando == 0 and _prob(0.3):
					cargando = _rango(10, 130)
					mando = InputState.make(false, false, true, false, true, true)
				elif cargando > 0:
					cargando -= 1
					mando = InputState.make(false, false, cargando > 0)
				else:
					mando = InputState.make()
			3: # saltos repetidos: escudo, vuelo y pared
				var pulsa := quedan % 9 == 0
				mando = InputState.make(_prob(0.4), _prob(0.3), false, false, pulsa, pulsa or _prob(0.6), _prob(0.015))
			4: # rodar
				var salta := _prob(0.03)
				mando = InputState.make(_prob(0.05), _prob(0.05), false, true, salta, salta)
		p.last_input = mando
		p.fell_out = false
		p.frame_count = tick
		p.camera_top = maxi(p.pixel_y() - _rango(14, 120), 0)
		p.dead = _prob(0.002)
		p.hurt = _prob(0.004)
		_anota(f_cancela, nada, mando, true)
		p.dead = false
		p.hurt = false
		_anota(f_antes, nada, mando, true)
		var desde_x := p.x_sub
		var desde_y := p.y_sub
		p.dead = true
		var movimiento := 2 if not p.grounded else (1 if p.rolling else 0)
		_anota(movimiento, nada, mando)
		p.dead = false
		PlayerTerrain.keep_center_out(p, desde_x, desde_y)
		_anota(f_despues, nada, mando, true)
		_anota(f_velocidad, nada, mando, true)
		quieto = quieto + 1 if desde_x == p.x_sub and desde_y == p.y_sub else 0


func _nace_con_habilidades(n: int) -> void:
	var p := _p
	_mundo_limpio()
	_estado_de_movimiento("air_step")
	_mundo_limpio()
	p.rolling = false
	p.character = _sonic if n % 3 != 2 else _tails
	_limpia_personaje(_sonic)
	_limpia_personaje(_tails)
	_tails.flight._player = p
	_tails.flight._sound = ""
	p.wall_edge_query = _borde
	_bordes = [false, false]
	p.dead = false
	p.hurt = false
	p.drowning = false
	p.invincible = false
	p.ramp_query = Callable()
	p.level_left = 0
	p.level_right = -1
	p.level_bottom = -1
	var punto := _punto_del_terreno()
	p.collision_layer_index = punto[0]
	p.set_pixel_position(punto[1], int(punto[2]) - _rango(20, 90))
	p.ground_angle = 0
	p.grounded = false
	p.on_object = false
	p.jumping = false
	p.rolljumping = false
	p.spindash = false
	p.ducking = false
	p.move_lock = 0
	p.gsp = 0
	p.xsp = _rango(-1024, 1024)
	p.ysp = 0


# --- Ramas -----------------------------------------------------------------------

func _suma(nombre: String, si: bool) -> void:
	_sumas[nombre] = int(_sumas.get(nombre, 0)) + int(si)


func _cuenta_habilidad(fun: String, quien: int, ajustes: PackedInt32Array, datos: PackedInt32Array,
		e: PackedInt32Array, s: PackedInt32Array, input: InputState, r: int) -> void:
	var agua := ajustes[0] == 1
	var super_activo := ajustes[2] == 1
	var avisos := _oidos.map(func(x: int) -> int: return x & 255)
	# Posiciones del estado: ver _estado_completo y _estado_de_habilidades.
	var mueve := fun in ["ground_step", "roll_step", "air_step", "ground_action", "peelout.step"]
	var de_paso: bool = fun in ["ground_step", "ground_action", "peelout.step"] and e[39] == 1
	var empieza: bool = avisos.has(13)
	_suma("peelout empieza", empieza)
	_suma("peelout empieza en agua", empieza and agua)
	_suma("peelout empieza en super", empieza and super_activo)
	_suma("peelout se mantiene", de_paso and s[39] == 1)
	_suma("peelout polvo", avisos.has(24))
	_suma("peelout estallido", de_paso and avisos.has(23))
	_suma("peelout sale disparado", de_paso and s[39] == 0 and s[4] != 0)
	_suma("peelout soltado sin carga", de_paso and s[39] == 0 and s[4] == 0)
	_suma("peelout cancelado", fun in ["cancel_lost_states", "cancel_charge", "reset"] and e[39] == 1 and s[39] == 0)
	var corre := fun == "speed_after_move" and quien == 0
	_suma("chaos cuenta", corre and s[41] == e[41] + 1)
	_suma("chaos se reinicia", corre and e[41] > 0 and s[41] == 0)
	_suma("chaos dispara en suelo", corre and e[42] == 0 and s[42] == 1 and e[6] == 1)
	_suma("chaos dispara en el aire", corre and e[42] == 0 and s[42] == 1 and e[6] == 0)
	_suma("chaos dispara en agua", corre and e[42] == 0 and s[42] == 1 and agua)
	_suma("chaos dispara en super", corre and e[42] == 0 and s[42] == 1 and super_activo)
	_suma("chaos estrella", avisos.has(25))
	_suma("chaos cancelado", fun == "cancel_lost_states" and e[41] > 0 and s[41] == 0)
	var pega: bool = avisos.has(15)
	_suma("pared se pega", pega)
	_suma("pared se pega en agua", pega and agua)
	_suma("pared se pega en super", pega and super_activo)
	_suma("pared no pega en el borde", fun == "wall.try_wall_stick" and r == 0 and e[26] == 1 and input.jump_pressed \
			and (datos[6] == 1 or datos[7] == 1))
	var pegado: bool = e[43] == 1 and fun in ["wall.wall_stuck_step", "air_step", "air_begin"]
	_suma("pared resbala", pegado and s[43] == 1)
	_suma("pared salta", pegado and s[43] == 0 and avisos.has(1))
	_suma("pared aterriza", pegado and s[43] == 0 and s[6] == 1 and e[6] == 0)
	_suma("pared se suelta", pegado and s[43] == 0 and s[6] == 0 and not avisos.has(1))
	_suma("pared soltada por estado", fun == "cancel_lost_states" and e[43] == 1 and s[43] == 0)
	_suma("escudo fuego", avisos.has(20))
	_suma("escudo fuego en agua", avisos.has(20) and agua)
	_suma("escudo rayo", avisos.has(21))
	_suma("escudo burbuja", e[47] != 3 and s[47] == 3)
	_suma("escudo burbuja en agua", e[47] != 3 and s[47] == 3 and agua)
	_suma("escudo bloqueado en super", fun == "shield.try_start" and super_activo and e[26] == 1 \
			and input.jump_pressed and e[48] == 0 and s[47] == e[47])
	_suma("escudo bloqueado a knuckles", fun == "shield.try_start" and datos[5] == 1 and e[26] == 1 \
			and input.jump_pressed and e[48] == 0)
	_suma("burbuja rebota", avisos.has(22))
	_suma("burbuja rebota en agua", avisos.has(22) and agua)
	_suma("burbuja rebota en super", avisos.has(22) and super_activo)
	_suma("rebote de fuera", fun == "shield.check_external_bounce" and e[47] == 3 and s[47] == 0)
	_suma("escudo termina al aterrizar", fun in ["shield.land", "land"] and e[47] in [1, 2] and s[47] == 0)
	_suma("burbuja aterriza", e[49] == 0 and s[49] == 1)
	_suma("escudo cancelado", fun in ["cancel", "shield_changed", "reset"] and e[47] != 0 and s[47] == 0)
	_suma("escudo termina aterrizando en el tick", mueve and e[6] == 0 and s[6] == 1 and e[47] != 0 and quien == 0)
	var volar: bool = e[50] == 0 and s[50] == 1
	_suma("vuelo empieza", volar)
	_suma("vuelo empieza en agua", volar and agua)
	_suma("vuelo empieza en super", volar and super_activo)
	_suma("vuelo empieza saliendo de bola", volar and e[8] == 1)
	var volando: bool = e[50] == 1 and fun in ["flight.step", "air_step", "air_begin"] and quien == 1
	_suma("vuelo se mantiene", volando and s[50] == 1)
	_suma("vuelo inicia impulso", volando and e[52] == -1 and s[52] == 0)
	_suma("vuelo acaba el impulso", volando and e[52] >= 0 and s[52] == -1)
	_suma("vuelo en el tope de la cámara", volando and s[3] == 0 and e[3] < 0)
	_suma("vuelo se cansa", volando and e[51] == 1 and s[51] == 0)
	_suma("vuelo suena", avisos.has(16))
	_suma("vuelo cansado suena", avisos.has(18))
	_suma("vuelo cancelado en bola", e[50] == 1 and s[50] == 0 and s[53] == 1 and fun in ["flight.drop_into_ball", "swap_action", "air_step"])
	_suma("vuelo cancelado por estado", fun in ["cancel_lost_states", "cancel", "reset", "flight.stop"] and e[50] == 1 and s[50] == 0)
	_suma("vuelo termina al aterrizar", fun in ["land", "air_step"] and quien == 1 and e[50] == 1 and s[50] == 0 and (fun == "land" or s[6] == 1))
	_suma("golpea desde abajo", fun == "hits_from_below" and r == 1)
	_suma("no golpea desde abajo", fun == "hits_from_below" and r == 0)


func _informa_ramas() -> bool:
	var bien := true
	for nombre: String in _sumas:
		print(nombre, ": ", _sumas[nombre])
		if int(_sumas[nombre]) < MINIMO:
			push_error(nombre + " no llega al mínimo")
			bien = false
	return bien
