extends "vuelca_movimiento.gd"
# Vuelca lo que hacen las habilidades de Knuckles en GDScript (player/characters/
# knuckles_*.gd) y el tick de suelo, rodar y aire completo con ellas: función a
# función con estados preparados y recorridos seguidos.
# godot --headless --path SXGPC/port --script <este> -- <carpeta de salida>
# Formato (enteros de 32 bits): ancho, alto, celdas de paleta, casos; paleta y
# capas como en vuelca_jugador_terreno.gd; pasos de la subida al borde (número y
# pares x, y); y por caso: función, argumento, entrada, ajustes (22), datos (5),
# estado de entrada (51), estado de salida (51), avisos y dos valores devueltos.
# El orden es el de prueba_knuckles.cpp.

const CASOS_POR_ACTO := 16000 # función a función
const TICKS_DE_RECORRIDO := 6000 # por acto
const MINIMO := 200 # de cada rama, sumando los actos
const SIN_PLANEAR := 5 # giro impar que try_start cambia por 0 u $80
const AVISO_AGARRE := 31 # cosmic::SUENA_AGARRE
# Nombre, preparación y peso.
const FUNCIONES_K := [
	["ground_step", "suelo", 2], ["roll_step", "suelo", 1], ["air_step", "aire", 12], ["air_begin", "aire", 4],
	["air_action", "empezar", 3], ["land", "cualquiera", 3], ["cancel", "cualquiera", 2],
	["cancel_lost_states", "perder", 5], ["reset", "cualquiera", 2], ["shield_changed", "cualquiera", 1],
	["pose", "cualquiera", 2], ["pose_frame", "cualquiera", 1], ["pose_offset", "cualquiera", 2],
	["wall_side", "cualquiera", 1], ["glide_angle", "cualquiera", 1], ["hits_from_below", "cualquiera", 1],
	["breaks_monitors", "cualquiera", 1], ["glide.try_start", "empezar", 4], ["glide.step", "planeo", 26],
	["climb.try_grab", "agarre", 7], ["climb.step", "pared", 20], ["glide.fall", "cualquiera", 2],
	["glide.stop", "cualquiera", 2], ["climb.stop", "cualquiera", 2], ["glide.expire_recover", "perder", 3],
	["restore_radii", "caja", 8],
]
# Con level_bound dentro: muerto, para que PlayerHealth.kill no haga nada.
const MUEVEN := ["ground_step", "roll_step", "air_step", "air_begin", "glide.step", "climb.step"]

var _k := KnucklesMoves.new()
var _oidos: Array[int] = []
var _escuchando := false
var _sumas := {} # rama -> casos
var _estrechos: Array = [] # [capa, x, y] donde de pie no se cabe


func _initialize() -> void:
	CosmicLink.enabled = false
	if LevelCollisionMap.create(1, 1).native_terrain() != null:
		push_error("la librería sigue encendida")
		quit(1)
		return
	_azar.seed = SEMILLA + 3
	_p = Player.new()
	_registro.foto = _estado_completo
	_registro.foto_ajustes = _ajustes
	_tres_personajes = [SonicMoves.new(), TailsMoves.new(), _k]
	_personajes.assign([_tres_personajes[0], _tres_personajes[1]])
	_p.sound_requested.connect(func(n: String) -> void: _oye_sonido(n, false))
	_p.sound_stopped.connect(func(n: String) -> void: _oye_sonido(n, true))
	var turno := PackedInt32Array()
	for f in FUNCIONES_K.size():
		for i in int(FUNCIONES_K[f][2]):
			turno.append(f)
	for nombre: String in MAPAS:
		_vuelca_knuckles(nombre, turno)
	var bien := _informa_ramas()
	_p.free()
	quit(0 if bien else 1)


func _vuelca_knuckles(nombre: String, turno: PackedInt32Array) -> void:
	_mapa = LevelCollisionMap.load_json("res://assets/%s.json" % MAPAS[nombre])
	_p.collision_map = _mapa
	_prepara_celdas()
	_jinete = PackedInt32Array()
	_datos = PackedInt32Array()
	_escritos = 0
	_busca_estrechos()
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
	d.append(C.CLIMB_LEDGE_STEPS.size())
	for paso: Vector2i in C.CLIMB_LEDGE_STEPS:
		d.append_array(PackedInt32Array([paso.x, paso.y]))
	d.append_array(_datos)
	var archivo := FileAccess.open(OS.get_cmdline_user_args()[0].path_join("knuckles_%s.bin" % nombre), FileAccess.WRITE)
	if archivo == null:
		push_error("no se puede escribir el volcado")
		quit(1)
		return
	archivo.store_buffer(d.to_byte_array())
	archivo.close()
	print(nombre, " casos=", _escritos)


func _oye_sonido(n: String, parar: bool) -> void:
	# Al preparar el estado, dead y hurt suenan solos: solo vale lo de la llamada.
	if not _escuchando:
		return
	var sonidos := {
		SampleNames.SKID: [0, -1], SampleNames.JUMP: [1, -1], SampleNames.SPIN: [2, 3],
		SampleNames.SPINDASH: [4, 5], SampleNames.SPINDASH_RELEASE: [6, -1], SampleNames.DASH: [7, -1],
		C.CLIMB_GRAB_SOUND: [AVISO_AGARRE, -1],
	}
	var par: Array = sonidos.get(n, [-1, -1])
	var codigo: int = par[1 if parar else 0]
	if codigo < 0:
		push_error("sonido sin aviso: " + n)
		quit(1)
	_oidos.append(codigo)


# --- Estado ----------------------------------------------------------------------

func _estado_de_knuckles() -> PackedInt32Array:
	var g := _k.glide
	var c := _k.climb
	var e := _estado_completo()
	e.append_array(PackedInt32Array([g.state, g.turn, g.recover, c.state, c.side, c.frame, c.moving, c.ledge_step,
		c._latch_x, c._anim_timer, c._ledge_ticks, c._ledge_fix]))
	return e


func _datos_del_jugador() -> PackedInt32Array:
	var p := _p
	return PackedInt32Array([int(p.dead), int(p.hurt), int(p.is_hanging()), int(p.ramp != null), p.camera_top])


func _uno_de(valores: Array) -> int:
	return valores[_rango(0, valores.size() - 1)]


func _busca_estrechos() -> void:
	var p := _p
	_estrechos = []
	_pon_knuckles()
	for intento in 60000:
		var punto := _punto_del_terreno()
		p.collision_layer_index = punto[0]
		p.set_stand_radii()
		p.x_sub = int(punto[1]) << 8
		p.y_sub = (int(punto[2]) - p.height_radius) << 8
		var suelo := PlayerTerrain.check_floor(p).x
		if absi(suelo) > 14:
			continue
		p.y_sub += suelo << 8
		if KnucklesBox.ceiling_dist(p) < 0:
			_estrechos.append([p.collision_layer_index, p.pixel_x(), p.pixel_y()])
			if _estrechos.size() >= 400:
				break


func _pon_knuckles() -> void:
	var p := _p
	if p.character == _k:
		return
	var rodando := p.rolling
	var bola := p.height_radius == p.character.roll_height_radius
	p.rolling = false
	p.character = _k
	if bola:
		p.set_roll_radii()
	p.rolling = rodando


func _radios_de_planeo() -> void:
	var p := _p
	p.rolling = false
	p.width_radius = C.GLIDE_WIDTH_RADIUS
	p.height_radius = C.GLIDE_HEIGHT_RADIUS


func _radios_al_azar() -> void:
	var p := _p
	p.rolling = false
	if _prob(0.5):
		p.set_stand_radii()
	else:
		p.set_roll_radii()
		p.rolling = _prob(0.8)


# --- Sitios ----------------------------------------------------------------------

## Deja los pies a la distancia pedida del suelo, si lo hay cerca.
func _al_suelo(distancia: int) -> void:
	var p := _p
	var f := PlayerTerrain.check_floor(p).x
	if absi(f) < 32:
		p.y_sub += (f - distancia) << 8


## Cayendo a punto de tocar una celda inclinada.
func _sobre_cuesta() -> void:
	var p := _p
	for intento in 20:
		var punto := _punto_del_terreno()
		var angulo: int = punto[3]
		if angulo == C.FLAGGED_ANGLE or absi(PlayerTerrain.sbyte(angulo)) < 24 or absi(PlayerTerrain.sbyte(angulo)) > 48:
			continue
		p.collision_layer_index = punto[0]
		p.x_sub = int(punto[1]) << 8
		p.y_sub = (int(punto[2]) - p.height_radius - 8) << 8
		var f := PlayerTerrain.check_floor(p).x
		if absi(f) < 32:
			p.y_sub += (f - _rango(-1, 3)) << 8
			p.xsp = _rango(-500, 500)
			p.ysp = _rango(300, 900)
			return


func _al_techo(distancia: int) -> void:
	var p := _p
	var c := KnucklesBox.ceiling_dist(p)
	if absi(c) < 32:
		p.y_sub -= (c - distancia) << 8


## Lo lleva junto a una pared del lado pedido, a la distancia dada.
func _junto_a_pared(lado: int, distancia: int) -> bool:
	var p := _p
	for intento in 40:
		var punto := _punto_del_terreno()
		p.collision_layer_index = punto[0]
		p.set_pixel_position(int(punto[1]) - lado * _rango(10, 18), int(punto[2]) + _rango(-10, 10))
		if PlayerTerrain.center_in_solid(p):
			continue
		var d := KnucklesClimb._wall_dist(p, lado, 0)
		if absi(d) < 14:
			p.x_sub += lado * (d - distancia) * 256
			return true
	return false


## Sube pegado a la pared hasta que el sensor de arriba deja de tocarla.
func _sube_al_borde(lado: int) -> bool:
	var p := _p
	for i in 160:
		if KnucklesClimb._wall_dist(p, lado, -C.CLIMB_WALL_PROBE_Y) != 0:
			return true
		p.y_sub -= 256
	return false


func _baja_al_final(lado: int) -> void:
	var p := _p
	for i in 160:
		if KnucklesClimb._wall_dist(p, lado, C.CLIMB_WALL_PROBE_Y) != 0:
			return
		p.y_sub += 256


# --- Preparación -----------------------------------------------------------------

func _empezar(input: InputState) -> void:
	var p := _p
	_radios_al_azar()
	p.jumping = _prob(0.9)
	p.grounded = false
	var tope := C.UW_JUMP_RELEASE_CAP if p.underwater else C.JUMP_RELEASE_CAP
	p.ysp = _uno_de([-tope - 1, -tope, -tope + 1, _rango(-1800, 900), _rango(-tope, 900), _rango(0, 1200)])
	_k.glide.turn = SIN_PLANEAR
	input.jump_pressed = _prob(0.9)
	if _prob(0.6):
		_al_suelo(_rango(-2, 4))
	elif _prob(0.2):
		_junto_a_pared(_signo(), _rango(-2, 2))


func _planeo(input: InputState) -> void:
	var p := _p
	var g := _k.glide
	g.state = KnucklesGlide.State.GLIDE
	_radios_de_planeo()
	p.grounded = false
	p.jumping = true
	g.turn = _uno_de([0, 0, C.GLIDE_TURN_LEFT, C.GLIDE_TURN_LEFT, C.GLIDE_TURN_LEFT - C.GLIDE_TURN_STEP,
		C.GLIDE_TURN_LEFT + C.GLIDE_TURN_STEP, C.GLIDE_TURN_STEP, 256 - C.GLIDE_TURN_STEP, _rango(0, 127) * 2])
	p.gsp = _uno_de([C.GLIDE_LOW_SPEED_LIMIT - 1, C.GLIDE_LOW_SPEED_LIMIT, C.GLIDE_MAX_SPEED - 1,
		C.GLIDE_MAX_SPEED, C.GLIDE_MAX_SPEED - C.GLIDE_ACCEL, 0, _rango(0, C.GLIDE_MAX_SPEED),
		_rango(0x200, 0x900), _rango(0x200, 0x900)])
	if _prob(0.06):
		p.gsp = _uno_de([-1, -_rango(1, 0x800)])
	p.xsp = (MdTrig.cos_md(g.turn) * p.gsp) >> C.SUBPIXEL_SHIFT
	if _prob(0.1):
		p.xsp = _rango(-2048, 2048)
	p.ysp = _uno_de([C.GLIDE_SINK_SPEED - 1, C.GLIDE_SINK_SPEED, C.GLIDE_SINK_SPEED + 1, 0, -0x100,
		_rango(-600, 900), _rango(-2048, 2048)])
	p.facing_left = p.xsp < 0
	input.jump_held = _prob(0.78)
	var lado := 1 if (g.turn + C.ANGLE_RIGHT_ANGLE) & 0xFF < C.ANGLE_HALF_TURN else -1
	var r := _azar.randf()
	if r < 0.3:
		_al_suelo(_rango(-4, 6))
	elif r < 0.65:
		_junto_a_pared(lado, _rango(-3, 4))
	elif r < 0.75:
		_al_techo(_rango(-8, 3))


func _caida(input: InputState) -> void:
	var p := _p
	_k.glide.state = KnucklesGlide.State.FALL
	_radios_al_azar()
	p.grounded = false
	p.jumping = false
	p.xsp = _rango(-1600, 1600)
	p.ysp = _uno_de([C.MAX_FALL_SPEED - 1, C.MAX_FALL_SPEED, 0, -1, _rango(-800, 2000), _rango(0, 900)])
	input.jump_pressed = _prob(0.2)
	if _prob(0.35):
		_sobre_cuesta()
	elif _prob(0.6):
		_al_suelo(_rango(-2, 5))


func _desliza(input: InputState) -> void:
	var p := _p
	var d := C.GLIDE_SLIDE_DECEL
	_k.glide.state = KnucklesGlide.State.SLIDE
	_radios_de_planeo()
	p.grounded = _prob(0.2)
	p.jumping = _prob(0.5)
	p.xsp = _uno_de([0, 1, -1, d - 1, d, d + 1, -d + 1, -d, -d - 1, _rango(-1600, 1600), _rango(-1600, 1600),
		_rango(-1600, 1600)])
	p.ysp = 0 if _prob(0.85) else _rango(-200, 200)
	input.jump_held = _prob(0.75)
	_al_suelo(0)
	if _prob(0.3):
		var limite := C.GLIDE_SLIDE_MAX_FLOOR_DIST
		p.y_sub -= _uno_de([limite - 1, limite, limite + 1, _rango(1, 30)]) << 8


func _pared(input: InputState) -> void:
	var p := _p
	var c := _k.climb
	var lado := _signo()
	c.state = KnucklesClimb.State.CLIMB
	c.side = lado
	c.frame = _uno_de([0, C.CLIMB_ANIM_FRAMES - 1, _rango(0, C.CLIMB_ANIM_FRAMES - 1)])
	c.moving = _rango(-1, 1)
	c._anim_timer = _rango(0, C.CLIMB_ANIM_RELOAD)
	_radios_de_planeo()
	p.grounded = false
	p.jumping = false
	p.facing_left = lado < 0
	input.up = false
	input.down = false
	input.jump_pressed = _prob(0.12)
	var mando := _azar.randf()
	input.up = mando < 0.45
	input.down = mando >= 0.45 and mando < 0.75
	var hay := _junto_a_pared(lado, 0 if _prob(0.85) else _rango(-2, 5))
	var sitio := _azar.randf()
	if hay and sitio < 0.3 and input.up:
		if _sube_al_borde(lado):
			p.y_sub += _uno_de([0, 0, 0, 1, _rango(-2, 3)]) << 8
	elif hay and sitio < 0.3 and input.down:
		_baja_al_final(lado)
		p.y_sub += _rango(-2, 1) << 8
	elif sitio < 0.55 and not input.up:
		var f := KnucklesClimb._floor_dist(p, p.pixel_x(), p.pixel_y() + C.CLIMB_FLOOR_PROBE_Y)
		if absi(f) < 40:
			p.y_sub += (f + _rango(-2, 2)) << 8
	elif sitio < 0.6 and input.up:
		var techo := PlayerTerrain.sense_ceiling(p, p.pixel_x(), p.pixel_y() - C.CLIMB_CEILING_PROBE_Y,
				PlayerSensors.SLOT_PRIMARY, false)
		if absi(techo) < 48:
			p.y_sub -= (techo - _rango(-2, 2)) << 8
	c._latch_x = p.pixel_x() + (_signo() if _prob(0.07) else 0)
	p.camera_top = p.pixel_y() - C.CLIMB_TOP_MARGIN_PX + _rango(-2, 2) if _prob(0.25) else 0


func _borde() -> void:
	var p := _p
	var c := _k.climb
	c.state = KnucklesClimb.State.LEDGE
	c.side = _signo()
	c.ledge_step = _rango(0, C.CLIMB_LEDGE_STEPS.size() - 2)
	c._ledge_ticks = _uno_de([1, 1, 2, _rango(1, C.CLIMB_LEDGE_STEP_TICKS)])
	c._ledge_fix = _rango(-C.CLIMB_LEDGE_FIT_PX, C.CLIMB_LEDGE_FIT_PX)
	c._latch_x = p.pixel_x()
	_radios_de_planeo()
	p.grounded = false


func _agarre() -> void:
	var p := _p
	_radios_de_planeo()
	p.grounded = false
	p.jumping = true
	p.on_object = _prob(0.05)
	var lado := _signo()
	if not _junto_a_pared(lado, 0 if _prob(0.85) else _rango(-2, 2)):
		return
	if _prob(0.6) and _sube_al_borde(lado):
		# El borde a la distancia justa por debajo del sensor de arriba.
		var limite := C.CLIMB_LEDGE_SNAP_MAX
		p.y_sub -= _uno_de([0, 1, limite - 2, limite - 1, limite, _rango(0, limite + 2)]) << 8


func _caja() -> void:
	var p := _p
	if _prob(0.55) and not _estrechos.is_empty():
		var sitio: Array = _estrechos[_rango(0, _estrechos.size() - 1)]
		p.collision_layer_index = sitio[0]
		p.set_pixel_position(int(sitio[1]) + _rango(-2, 2), int(sitio[2]) + _rango(-4, 10))
	_radios_de_planeo()
	if _prob(0.1):
		p.set_stand_radii()
	p.grounded = _prob(0.5)
	if _prob(0.4):
		_al_suelo(_rango(-10, 2))


## Un estado cualquiera de las dos piezas.
func _cualquiera() -> void:
	var p := _p
	var g := _k.glide
	var c := _k.climb
	var cual := _rango(0, 5)
	p.grounded = _prob(0.45)
	if cual in [1, 2, 3]:
		g.state = cual
	elif cual > 3:
		c.state = cual - 3
		c.side = _signo()
		c.moving = _rango(-1, 1)
		c.frame = _rango(0, C.CLIMB_ANIM_FRAMES - 1)
		c.ledge_step = _rango(0, C.CLIMB_LEDGE_STEPS.size() - 2)
		c._ledge_fix = _rango(-C.CLIMB_LEDGE_FIT_PX, C.CLIMB_LEDGE_FIT_PX)
	g.turn = _rango(0, 255)
	g.recover = _uno_de([CharacterMoves.Pose.NONE, CharacterMoves.Pose.LAND, CharacterMoves.Pose.GET_UP])
	if g.state == KnucklesGlide.State.GLIDE or g.state == KnucklesGlide.State.SLIDE or c.state != 0:
		_radios_de_planeo()
		if _prob(0.4):
			_al_suelo(_rango(-10, 2))
	else:
		_radios_al_azar()


func _perder() -> void:
	var p := _p
	_cualquiera()
	p.dead = _prob(0.06)
	p.hurt = _prob(0.06)
	p.drowning = _prob(0.06)
	p.grounded = _prob(0.4)
	p.on_object = _prob(0.06)
	p.in_roll_tunnel = _prob(0.06)
	p.ramp = CorkscrewRamp.new() if _prob(0.06) else null
	p.hang_bar = HangBar.new() if _prob(0.06) else null
	p.move_lock = _uno_de([0, 1, C.GLIDE_LAND_LOCK_FRAMES])


func _prepara(preparacion: String, input: InputState) -> void:
	var p := _p
	match preparacion:
		"suelo":
			p.grounded = _prob(0.85)
			if _prob(0.3):
				_k.glide.recover = CharacterMoves.Pose.LAND
		"empezar": _empezar(input)
		"planeo":
			var r := _azar.randf()
			if r < 0.62:
				_planeo(input)
			elif r < 0.8:
				_caida(input)
			else:
				_desliza(input)
		"pared":
			if _prob(0.82):
				_pared(input)
			else:
				_borde()
		"aire":
			var r := _azar.randf()
			p.grounded = false
			if r < 0.3:
				_empezar(input)
			elif r < 0.45:
				_planeo(input)
			elif r < 0.55:
				_caida(input)
			elif r < 0.65:
				_desliza(input)
			elif r < 0.82:
				_pared(input)
			elif r < 0.86:
				_borde()
		"agarre": _agarre()
		"caja": _caja()
		"perder": _perder()
		_: _cualquiera()


func _llama_knuckles(fun: String, argumento: int, input: InputState) -> Vector2i:
	var p := _p
	var k := _k
	var valor := 0
	match fun:
		"ground_step": PlayerGround.ground_step(p, input)
		"roll_step": PlayerRoll.roll_step(p, input)
		"air_step": PlayerAir.air_step(p, input)
		"air_begin": valor = k.air_begin(p, input)
		"air_action": k.air_action(p, input)
		"land": k.land(p)
		"cancel": k.cancel()
		"cancel_lost_states": k.cancel_lost_states(p)
		"reset": k.reset(p)
		"shield_changed": k.shield_changed()
		"pose": valor = k.pose()
		"pose_frame": valor = k.pose_frame()
		"pose_offset": return k.pose_offset()
		"wall_side": valor = k.wall_side()
		"glide_angle": valor = k.glide_angle()
		"hits_from_below": valor = int(k.hits_from_below(p, Vector2i.ZERO))
		"breaks_monitors": valor = int(k.breaks_monitors())
		"glide.try_start": k.glide.try_start(p)
		"glide.step": k.glide.step(p, input)
		"climb.try_grab": valor = int(k.climb.try_grab(p, argumento))
		"climb.step": valor = k.climb.step(p, input)
		"glide.fall": k.glide.fall(p)
		"glide.stop": k.glide.stop(p)
		"climb.stop": k.climb.stop(p)
		"glide.expire_recover": k.glide.expire_recover(p)
		"restore_radii": KnucklesBox.restore_radii(p, argumento != 0)
	return Vector2i(valor, 0)


func _caso(f: int) -> void:
	var fun: String = FUNCIONES_K[f][0]
	var preparacion: String = FUNCIONES_K[f][1]
	var p := _p
	p.standing_on = null
	p.board.riding = false
	p.ramp = null
	p.hang_bar = null
	p.shield = 0
	_estado_de_movimiento("ground_step" if preparacion == "suelo" else "air_step")
	_pon_knuckles()
	p.board.riding = false
	p.dead = false
	p.hurt = false
	p.drowning = false
	p.ramp_query = Callable()
	p.camera_top = _rango(0, 200)
	_k.reset(p)
	_k.glide.turn = _rango(0, 255)
	_k.glide._player = p
	_k.climb._player = p
	_k.climb.frame = 0
	_k.climb.moving = 0
	_k.climb.ledge_step = 0
	_k.climb._latch_x = 0
	_k.climb._anim_timer = 0
	_k.climb._ledge_ticks = 0
	_k.climb._ledge_fix = 0
	var input := _entrada_al_azar()
	_prepara(preparacion, input)
	if fun == "climb.step" and _k.climb.state == KnucklesClimb.State.NONE:
		_pared(input)
	if preparacion == "pared" or preparacion == "planeo":
		p.camera_top = p.camera_top if _k.climb.state != 0 else (p.pixel_y() - C.GLIDE_TOP_MARGIN_PX + _rango(-2, 2) \
				if _prob(0.2) else 0)
	if fun in MUEVEN:
		p.dead = true
		if _prob(0.06):
			p.driven_by_level = true
			p.level_bottom = maxi(p.pixel_y() - _rango(230, 400), 0)
	var argumento := 0
	if fun == "climb.try_grab":
		var derecha := KnucklesClimb._wall_dist(p, 1, 0)
		argumento = 1 if derecha <= KnucklesClimb._wall_dist(p, -1, 0) else -1
		if _prob(0.05):
			argumento = -argumento
	elif fun == "restore_radii":
		argumento = _rango(0, 1)
	p.last_input = input
	p.fell_out = false
	_anota(f, argumento, input)


## Ejecuta la función sobre el estado actual y la añade al volcado.
func _anota(f: int, argumento: int, input: InputState, solo_si_cambia := false) -> void:
	var p := _p
	var fun: String = FUNCIONES_K[f][0]
	var ajustes := _ajustes()
	var datos := _datos_del_jugador()
	var antes := _estado_de_knuckles()
	_oidos.clear()
	_escuchando = true
	var r := _llama_knuckles(fun, argumento, input)
	_escuchando = false
	var despues := _estado_de_knuckles()
	if solo_si_cambia and antes == despues and _oidos.is_empty() and _escritos % 8 != 0:
		return
	var d := _datos
	d.append(f)
	d.append(argumento)
	d.append(_bits(input))
	d.append_array(ajustes)
	d.append_array(datos)
	d.append_array(antes)
	d.append_array(despues)
	_pon_avisos(d, _oidos)
	d.append(r.x)
	d.append(r.y)
	_datos = d
	_escritos += 1
	_cuenta_knuckles(fun, argumento, ajustes, datos, antes, despues, input, r.x)


# --- Recorridos ------------------------------------------------------------------

func _indice(fun: String) -> int:
	for f in FUNCIONES_K.size():
		if FUNCIONES_K[f][0] == fun:
			return f
	return -1


func _nace_knuckles() -> void:
	var p := _p
	p.standing_on = null
	_estado_de_movimiento("air_step")
	_pon_knuckles()
	_k.reset(p)
	_k.glide._player = p
	_k.climb._player = p
	p.standing_on = null
	p.board.riding = false
	p.dead = false
	p.hurt = false
	p.drowning = false
	p.ramp = null
	p.hang_bar = null
	p.ramp_query = Callable()
	p.level_left = 0
	p.level_right = -1
	p.level_bottom = -1
	var punto := _punto_del_terreno()
	p.collision_layer_index = punto[0]
	p.rolling = false
	p.set_stand_radii()
	p.set_pixel_position(punto[1], int(punto[2]) - _rango(20, 120))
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


## Knuckles jugando: corre, salta, planea, trepa y se suelta.
func _recorre() -> void:
	var p := _p
	var quieto := 0
	var quedan := 0
	var izquierda := false
	var sentido := 0 # en la pared: -1 baja, 0 quieto, 1 sube
	var f_pierde := _indice("cancel_lost_states")
	for tick in TICKS_DE_RECORRIDO:
		if tick % 300 == 0 or quieto > 150 or p.pixel_x() < 0 or p.pixel_x() >= _mapa.width_px \
				or p.pixel_y() < 0 or p.pixel_y() >= _mapa.height_px:
			_nace_knuckles()
			quieto = 0
		if tick % 97 == 0:
			p.underwater = _prob(0.2)
			p.super_form.active = _prob(0.15)
		if quedan <= 0:
			quedan = _rango(20, 90)
			izquierda = _prob(0.5)
			sentido = _rango(-1, 1)
		quedan -= 1
		var salta := false
		var mantiene := true
		if _k.climb.state != KnucklesClimb.State.NONE:
			salta = _prob(0.015)
		elif p.grounded:
			salta = _prob(0.08)
			mantiene = salta or _prob(0.5)
		elif _k.glide.state == KnucklesGlide.State.NONE:
			salta = _prob(0.15)
		else:
			mantiene = _prob(0.985)
		var trepa := _k.climb.state != KnucklesClimb.State.NONE
		var mando := InputState.make(not trepa and izquierda, not trepa and not izquierda, trepa and sentido > 0,
				(trepa and sentido < 0) or (not trepa and p.grounded and _prob(0.04)), salta, salta or mantiene)
		p.last_input = mando
		p.fell_out = false
		p.camera_top = maxi(p.pixel_y() - _rango(14, 160), 0)
		p.dead = _prob(0.002)
		p.hurt = _prob(0.004)
		_anota(f_pierde, 0, mando, true)
		p.hurt = false
		p.dead = true
		var desde_x := p.x_sub
		var desde_y := p.y_sub
		var movimiento := 2 if not p.grounded else (1 if p.rolling else 0)
		_anota(movimiento, 0, mando)
		p.dead = false
		PlayerTerrain.keep_center_out(p, desde_x, desde_y)
		quieto = quieto + 1 if desde_x == p.x_sub and desde_y == p.y_sub else 0


# --- Ramas -----------------------------------------------------------------------

func _suma(nombre: String, si: bool) -> void:
	_sumas[nombre] = int(_sumas.get(nombre, 0)) + int(si)


func _cuenta_knuckles(fun: String, argumento: int,ajustes: PackedInt32Array, datos: PackedInt32Array, e: PackedInt32Array,
		s: PackedInt32Array, input: InputState, r: int) -> void:
	# Posiciones: ver _estado_completo y _estado_de_knuckles.
	var agua := ajustes[0] == 1
	var g0 := e[39]
	var g1 := s[39]
	var c0 := e[42]
	var c1 := s[42]
	var tick := fun in ["air_step", "air_begin"]
	var paso := tick or fun == "glide.step"
	var trepa := tick or fun == "climb.step"
	var empieza := g0 == 0 and g1 == 1
	_suma("planeo empieza", empieza)
	_suma("planeo empieza en agua", empieza and agua)
	_suma("planeo no empieza por subir", fun == "glide.try_start" and e[26] == 1 and g0 == 0 and g1 == 0)
	_suma("planeo empieza y aterriza en el tick", fun == "air_step" and g0 == 0 and e[40] == SIN_PLANEAR \
			and s[40] != SIN_PLANEAR and s[6] == 1)
	var planea := paso and g0 == 1
	_suma("planeo sigue", planea and g1 == 1)
	_suma("planeo gira", planea and s[40] != e[40])
	_suma("planeo acaba media vuelta", planea and s[40] != e[40] and s[40] % C.GLIDE_TURN_LEFT == 0)
	_suma("planeo en el tope de la cámara", planea and e[4] >= 0 \
			and (s[1] >> 8) < datos[4] + C.GLIDE_TOP_MARGIN_PX)
	_suma("planeo se suelta", planea and g1 == 2 and not input.jump_held and e[4] >= 0)
	_suma("planeo invertido", planea and e[4] < 0 and g1 != 1)
	_suma("planeo aterriza y desliza", planea and g1 == 3)
	_suma("planeo aterriza corriendo", planea and g1 == 0 and c1 == 0 and s[6] == 1)
	_suma("planeo se agarra", planea and c1 == 1)
	_suma("planeo choca y cae", planea and g1 == 2 and input.jump_held and e[4] >= 0)
	var cae := paso and g0 == 2
	_suma("caída sigue", cae and g1 == 2)
	_suma("caída aterriza de pie", cae and g1 == 0 and s[41] == CharacterMoves.Pose.LAND)
	_suma("caída aterriza en cuesta", cae and g1 == 0 and s[6] == 1 and s[41] != CharacterMoves.Pose.LAND)
	var desliza := paso and g0 == 3
	_suma("desliza sigue", desliza and g1 == 3)
	_suma("desliza se levanta frenado", desliza and s[41] == CharacterMoves.Pose.GET_UP and input.jump_held)
	_suma("desliza se levanta al soltar", desliza and s[41] == CharacterMoves.Pose.GET_UP and not input.jump_held)
	_suma("desliza se sale del borde", desliza and g1 == 2)
	var agarra := fun == "climb.try_grab"
	_suma("agarre", agarra and r == 1)
	_suma("agarre bajando al borde", agarra and r == 1 and s[1] != e[1])
	_suma("agarre falla", agarra and r == 0)
	_suma("agarre a la izquierda", agarra and r == 1 and argumento < 0)
	var trepando := trepa and c0 == 1
	_suma("trepa quieto", trepando and c1 == 1 and s[45] == 0)
	_suma("trepa sube", trepando and c1 == 1 and s[45] == 1 and s[1] < e[1])
	_suma("trepa baja", trepando and c1 == 1 and s[45] == -1)
	_suma("trepa con techo encima", trepando and c1 == 1 and s[45] == 1 and s[1] >= e[1])
	_suma("trepa en el tope de la cámara", trepando and s[45] == 1 \
			and (s[1] >> 8) == datos[4] + C.CLIMB_TOP_MARGIN_PX)
	_suma("trepa cambia de cuadro", trepando and s[44] != e[44])
	_suma("trepa aterriza", trepando and c1 == 0 and s[6] == 1)
	_suma("trepa salta", trepando and c1 == 0 and s[26] == 1 and s[3] == C.CLIMB_JUMP_YSP)
	_suma("trepa empujado fuera", trepando and c1 == 0 and (e[0] >> 8) != e[47])
	_suma("trepa sin terreno abajo", trepando and c1 == 0 and input.down and not input.up and s[6] == 0 \
			and s[26] == 0 and (e[0] >> 8) == e[47])
	_suma("borde empieza", trepando and c1 == 2)
	_suma("borde no cabe", trepando and input.up and c1 == 1 and e[11] == C.GLIDE_WIDTH_RADIUS and s[45] == 0 \
			and s[1] == e[1])
	var borde := trepa and c0 == 2
	_suma("borde espera", borde and c1 == 2 and s[46] == e[46])
	_suma("borde paso", borde and c1 == 2 and s[46] == e[46] + 1)
	_suma("borde termina", borde and c1 == 0)
	var cortable := fun in MUEVEN and s[36] == 1 and ajustes[18] == 1
	_suma("corte en planeo", cortable and paso and g0 == 1 and e[4] >= 0)
	_suma("corte en caída o deslizamiento", cortable and paso and g0 >= 2)
	_suma("corte en pared", cortable and trepando and (e[0] >> 8) == e[47])
	var pierde := fun == "cancel_lost_states"
	_suma("planeo perdido", pierde and g0 != 0 and g1 == 0)
	_suma("pared perdida", pierde and c0 != 0 and c1 == 0)
	_suma("nada perdido", pierde and (g0 != 0 and g1 != 0 or c0 != 0 and c1 != 0))
	_suma("recuperación caduca", e[41] != 0 and s[41] == 0 and fun in ["cancel_lost_states", "glide.expire_recover"])
	_suma("aterriza por otro camino", fun == "land" and (g0 != 0 and g1 == 0 or c0 != 0 and c1 == 0))
	_suma("cancelado", fun in ["cancel", "reset"] and (g0 != 0 or c0 != 0))
	var caja := fun == "restore_radii"
	_suma("caja en el suelo", caja and argumento == 1 and s[12] != e[12])
	_suma("caja en el aire", caja and argumento == 0 and s[12] != e[12])
	_suma("caja en bola en el suelo", caja and argumento == 1 and e[8] == 0 and s[8] == 1)
	_suma("caja en bola en el aire", caja and argumento == 0 and e[8] == 0 and s[8] == 1)


func _informa_ramas() -> bool:
	var bien := true
	for nombre: String in _sumas:
		print(nombre, ": ", _sumas[nombre])
		if int(_sumas[nombre]) < MINIMO:
			push_error(nombre + " no llega al mínimo")
			bien = false
	return bien
