extends "vuelca_jugador_terreno.gd"
# Vuelca lo que hacen los movimientos del jugador en GDScript (player/moves/,
# Player.level_bound y stand_up) sobre los mapas del juego: función a función con
# estados al azar y recorridos seguidos con entrada al azar.
# godot --headless --path SXGPC/port --script <este> -- <carpeta de salida>
# Formato (enteros de 32 bits): ancho, alto, celdas de paleta, casos; paleta y
# capas como en vuelca_jugador_terreno.gd; y por caso: función, 6 argumentos,
# entrada, ajustes (22), estado de entrada (39), cortes; por corte: tipo, si
# hay foto y, si la hay, estado antes (39), avisos, estado después (39) y
# ajustes (22); luego estado de salida (39), avisos y valor devuelto.
#
# Cómo se ven desde fuera los cortes de una función de GDScript: ACCION dentro
# de character.air_action, RAMPA dentro de ramp_query, y MATAR (que no tiene
# gancho) porque level_bound marca fell_out; el jugador va con dead = true para
# que PlayerHealth.kill no haga nada. ATERRIZA y CANCELA_CARGA se anotan en el
# personaje. Los avisos de mirada no se ven: CTest los aplica y compara el bias.

const POR_ACTO := 13000 # casos función a función
const TICKS_POR_ACTO := 9000 # de recorridos
const CUOTA := 60 # casos que se buscan por acto y rama rara
const MINIMO_RAMA := 200 # sumando los actos
const INTENTOS_RARA := 400
# Nombre y peso. El orden es el de prueba_movimiento.cpp.
const MOVIMIENTOS := [
	["ground_step", 8], ["roll_step", 5], ["air_step", 8], ["check_spindash", 5], ["jump", 3],
	["roll", 4], ["start_rolling", 1], ["start_rolling_on_surface", 2], ["roll_repel", 2], ["_roll_speed", 2],
	["roll_input_friction", 2], ["roll_stop_if_still", 3], ["enter_roll_tunnel", 1], ["exit_roll_tunnel", 1], ["_jump_angle", 1],
	["_jump_height", 2], ["chg_jump_dir", 3], ["jump_peak_decelerate", 2], ["do_level_collision", 10], ["_air_walls", 2],
	["_push_out_of_ceiling", 2], ["_hit_ceiling_or_floor", 4], ["land", 6], ["_slide_down_wall", 2], ["reset_on_floor", 3],
	["restore_radii", 2], ["follow_ground", 4], ["ground_substep_retry", 3], ["floor_under_wall", 6], ["body_clip_guard", 6],
	["_clips_body", 2], ["head_sink", 1], ["_move", 5], ["_update_skid", 2], ["slope_repel", 3],
	["slope_resist", 1], ["move_left", 3], ["move_right", 3], ["friction", 1], ["top_speed", 1],
	["accel", 1], ["decel", 1], ["friction_value", 1], ["air_accel", 1], ["roll_friction", 1],
	["air_gravity", 1], ["substep_count", 1], ["substep_delta", 1], ["level_bound", 3], ["stand_up", 1],
]
# Ramas con mínimo: nombre -> función en la que se buscan.
const RAMAS := {
	"saltar": "jump", "aterrizar en llano": "land", "aterrizar en cuesta": "land",
	"aterrizar en pared": "land", "golpear techo": "do_level_collision", "resbalar": "slope_repel",
	"spindash cargar": "check_spindash", "spindash soltar": "check_spindash", "rodar": "roll",
	"dejar de rodar": "roll_stop_if_still", "floor_under_wall": "floor_under_wall",
	"body_clip_guard": "body_clip_guard",
}
const NOMBRES_AVISO := [SampleNames.SKID, SampleNames.JUMP, SampleNames.SPIN, "",
	SampleNames.SPINDASH, "", SampleNames.SPINDASH_RELEASE, SampleNames.DASH]
const PARAR := {SampleNames.SPIN: 3, SampleNames.SPINDASH: 5}
const CANCELA := 8
const ATERRIZA := 9
const CORTE_MATAR := 2
const CORTE_RAMPA := 3
const CORTE_ACCION := 4


## Anota lo que el núcleo convierte en avisos o cortes. Los tres comparten esto
## a través del guion de volcado (registro).
class Registro:
	var activo := false
	var avisos: Array[int] = []
	var cortes: Array = [] # [tipo, antes, avisos, después, ajustes]
	var entrada := PackedInt32Array()
	var ajustes := PackedInt32Array()
	var foto: Callable # -> estado
	var foto_ajustes: Callable
	var tomado := false
	var inicio := 0 # lo que devolvió air_begin

	func anota(a: int) -> void:
		if activo:
			avisos.append(a)

	func empieza() -> void:
		avisos.clear()
		cortes.clear()
		tomado = false
		ajustes = foto_ajustes.call()
		entrada = foto.call()
		activo = true

	func antes_de_accion() -> Array:
		var antes: PackedInt32Array = foto.call()
		var hasta := avisos.duplicate()
		avisos.clear()
		activo = false
		return [antes, hasta]

	func corta(tipo: int, previo: Array) -> void:
		activo = true
		cortes.append([tipo, previo[0], previo[1], foto.call(), foto_ajustes.call()])


class SondaSonic extends SonicMoves:
	var registro: Registro
	func ground_action(p: Player, input: InputState) -> bool:
		registro.activo = false
		var tomado := super.ground_action(p, input)
		registro.tomado = tomado
		registro.ajustes = registro.foto_ajustes.call()
		registro.entrada = registro.foto.call()
		registro.activo = true
		return tomado
	func air_begin(p: Player, input: InputState) -> CharacterMoves.AirStep:
		registro.activo = false
		var inicio := super.air_begin(p, input)
		registro.inicio = inicio
		registro.tomado = inicio == CharacterMoves.AirStep.TAKEN
		registro.ajustes = registro.foto_ajustes.call()
		registro.entrada = registro.foto.call()
		registro.activo = true
		return inicio
	func air_action(p: Player, input: InputState) -> void:
		var previo := registro.antes_de_accion()
		super.air_action(p, input)
		registro.corta(4, previo)
	func land(p: Player) -> void:
		registro.anota(9)
		var activo := registro.activo
		registro.activo = false
		super.land(p)
		registro.activo = activo
	func cancel_charge() -> void:
		registro.anota(8)
		super.cancel_charge()


class SondaTails extends TailsMoves:
	var registro: Registro
	func air_begin(p: Player, input: InputState) -> CharacterMoves.AirStep:
		registro.activo = false
		var inicio := super.air_begin(p, input)
		registro.inicio = inicio
		registro.tomado = inicio == CharacterMoves.AirStep.TAKEN
		registro.ajustes = registro.foto_ajustes.call()
		registro.entrada = registro.foto.call()
		registro.activo = true
		return inicio
	func air_action(p: Player, input: InputState) -> void:
		var previo := registro.antes_de_accion()
		super.air_action(p, input)
		registro.corta(4, previo)
	func land(p: Player) -> void:
		registro.anota(9)
		var activo := registro.activo
		registro.activo = false
		super.land(p)
		registro.activo = activo
	func cancel_charge() -> void:
		registro.anota(8)
		super.cancel_charge()


class SondaKnuckles extends KnucklesMoves:
	var registro: Registro
	func air_begin(p: Player, input: InputState) -> CharacterMoves.AirStep:
		registro.activo = false
		var inicio := super.air_begin(p, input)
		registro.inicio = inicio
		registro.tomado = inicio == CharacterMoves.AirStep.TAKEN
		registro.ajustes = registro.foto_ajustes.call()
		registro.entrada = registro.foto.call()
		registro.activo = true
		return inicio
	func air_action(p: Player, input: InputState) -> void:
		var previo := registro.antes_de_accion()
		super.air_action(p, input)
		registro.corta(4, previo)
	func land(p: Player) -> void:
		registro.anota(9)
		var activo := registro.activo
		registro.activo = false
		super.land(p)
		registro.activo = activo
	func cancel_charge() -> void:
		registro.anota(8)
		super.cancel_charge()


var _registro := Registro.new()
var _tres_personajes: Array = []
var _objeto := LevelObject.new()
var _cuenta_ramas := {} # rama -> casos
var _cuota := {} # "acto/rama" -> casos
var _datos := PackedInt32Array()
var _escritos := 0
var _acto := ""
var _manda := {} # entrada de un recorrido


func _initialize() -> void:
	CosmicLink.enabled = false
	if LevelCollisionMap.create(1, 1).native_terrain() != null:
		push_error("la librería sigue encendida")
		quit(1)
		return
	_azar.seed = SEMILLA + 1
	_p = Player.new()
	_registro.foto = _estado_completo
	_registro.foto_ajustes = _ajustes
	_tres_personajes = [SondaSonic.new(), SondaTails.new(), SondaKnuckles.new()]
	for personaje in _tres_personajes:
		personaje.registro = _registro
	# _estado_al_azar() elige entre los dos primeros.
	_personajes.assign([_tres_personajes[0], _tres_personajes[1]])
	_p.sound_requested.connect(func(n: String) -> void:
		if NOMBRES_AVISO.has(n):
			_registro.anota(NOMBRES_AVISO.find(n)))
	_p.sound_stopped.connect(func(n: String) -> void:
		if PARAR.has(n):
			_registro.anota(PARAR[n]))
	# PlayerHealth.kill no hace nada con el jugador muerto.
	_p.dead = true
	var turno := PackedInt32Array()
	for f in MOVIMIENTOS.size():
		for i in int(MOVIMIENTOS[f][1]):
			turno.append(f)
	for nombre: String in MAPAS:
		_vuelca(nombre, turno)
	var bien := _resumen()
	_p.free()
	quit(0 if bien else 1)


func _vuelca(nombre: String, turno: PackedInt32Array) -> void:
	_acto = nombre
	_mapa = LevelCollisionMap.load_json("res://assets/%s.json" % MAPAS[nombre])
	_p.collision_map = _mapa
	_prepara_celdas()
	_jinete = PackedInt32Array()
	_datos = PackedInt32Array()
	_escritos = 0
	for n in POR_ACTO:
		_caso_de_funcion(turno[n % turno.size()])
	_recorridos()
	var d := PackedInt32Array([_mapa.width_cells, _mapa.height_cells, _mapa.tiles.size(), _escritos])
	for t in _mapa.tiles:
		d.append_array(t.heights)
		d.append_array(t.widths)
		d.append(t.angle)
		d.append(t.solidity)
	d.append_array(_mapa.cells_a)
	d.append_array(_mapa.cells_b)
	d.append_array(_datos)
	var archivo := FileAccess.open(OS.get_cmdline_user_args()[0].path_join("movimiento_%s.bin" % nombre), FileAccess.WRITE)
	if archivo == null:
		push_error("no se puede escribir el volcado")
		quit(1)
		return
	archivo.store_buffer(d.to_byte_array())
	archivo.close()
	print(nombre, " casos=", _escritos)


# --- Estado y ajustes -------------------------------------------------------------

func _estado_completo() -> PackedInt32Array:
	var p := _p
	var e := _lee_estado()
	e.append_array(PackedInt32Array([p.character.roll_width_radius, p.character.roll_height_radius,
		int(p.jumping), int(p.rolljumping), int(p.facing_left), int(p.skidding), int(p.ducking),
		p.spindash_counter, p.horiz_scroll_delay, int(p.in_roll_tunnel), p.chain_bonus,
		int(p.spring_launched), int(p.fell_out), p.camera_bias_offset, p.look_delay_counter]))
	return e


func _ajustes() -> PackedInt32Array:
	var p := _p
	var c := p.character
	var balance := 0
	var obj := p.standing_on as LevelObject
	if obj != null:
		var d1 := obj.width_pixels + p.pixel_x() - obj.x
		if d1 < C.BALANCE_OBJECT_MARGIN:
			balance = -1
		elif d1 >= obj.width_pixels * 2 - C.BALANCE_OBJECT_MARGIN:
			balance = 1
	var caja := false
	if c is KnucklesMoves:
		caja = c.glide.state != KnucklesGlide.State.NONE or c.climb.state != KnucklesClimb.State.NONE
	return PackedInt32Array([int(p.underwater), int(p.speed_shoes), int(p.super_form.active),
		c.super_top_speed, c.super_accel, c.super_decel, c.super_uw_top_speed, c.super_uw_accel,
		c.super_uw_decel, c.jump_force, c.uw_jump_force, c.super_jump_force(), int(p.feather),
		int(p.board.riding), balance, p.level_left,
		p.level_right if p.level_right >= 0 else _mapa.width_px,
		p.level_bottom if p.level_bottom >= 0 else _mapa.height_px,
		int(p.driven_by_level), int(p.ramp_query.is_valid()), int(caja), int(p.look_moves_camera)])


func _limpia_personaje(c: CharacterMoves) -> void:
	if c is SonicMoves:
		c.shield_moves.reset()
		c.peelout.cancel()
		c.wall_jump.reset()
		c.chaos_dash.reset()
	elif c is TailsMoves:
		c.flight.stop()
		c.flight.launched = false
	else:
		c.glide.state = KnucklesGlide.State.NONE
		c.climb.state = KnucklesClimb.State.NONE


func _rampa(_quien: Player) -> Array:
	var previo := _registro.antes_de_accion()
	_registro.activo = true
	_registro.cortes.append([CORTE_RAMPA, previo[0], previo[1], previo[0], _ajustes()])
	return []


## Condiciones del mundo y del personaje, sin mover al jugador.
func _mundo_al_azar() -> void:
	var p := _p
	p.underwater = _prob(0.2)
	p.speed_shoes = _prob(0.2)
	p.feather = _prob(0.15)
	p.super_form.active = _prob(0.15)
	p.invincible = _prob(0.1)
	p.shield = _rango(0, 3) if _prob(0.4) else 0
	p.board.riding = _prob(0.05)
	p.level_left = 0
	p.level_right = -1
	p.level_bottom = -1
	p.driven_by_level = _prob(0.7)
	p.ramp_query = _rampa if _prob(0.5) else Callable()
	p.look_moves_camera = _prob(0.9)


func _estado_de_movimiento(fun: String) -> void:
	var p := _p
	_registro.activo = false
	p.board.riding = false
	p.standing_on = null
	for c: CharacterMoves in _tres_personajes:
		_limpia_personaje(c)
	p.rolling = false
	_prepara_estado("angle_pos")
	if _prob(0.34):
		var rodando := p.rolling
		var radios_bola := p.height_radius == p.character.roll_height_radius
		p.rolling = false
		p.character = _tres_personajes[2]
		if radios_bola:
			p.set_roll_radii()
		p.rolling = rodando
	_mundo_al_azar()
	p.jumping = _prob(0.4)
	p.rolljumping = _prob(0.1)
	p.facing_left = _prob(0.5)
	p.skidding = _prob(0.1)
	p.ducking = _prob(0.15)
	p.spindash = p.spindash or _prob(0.05)
	p.spindash_counter = _rango(0, C.SPINDASH_CHARGE_MAX)
	p.horiz_scroll_delay = _rango(0, 100)
	p.in_roll_tunnel = _prob(0.06)
	p.chain_bonus = _rango(0, 5)
	p.spring_launched = _prob(0.1)
	p.fell_out = false
	p.camera_bias_offset = _rango(-44, 52) * 2
	p.look_delay_counter = _rango(0, C.LOOK_DELAY_FRAMES)
	if p.on_object and _prob(0.8):
		_objeto.width_pixels = _rango(8, 40)
		_objeto.x = p.pixel_x() + _rango(-40, 40)
		p.standing_on = _objeto
	if _prob(0.08):
		p.level_left = p.pixel_x() + _rango(-24, 8)
	if _prob(0.08):
		p.level_right = maxi(p.pixel_x() + _rango(-48, 8), 0)
	if _prob(0.08):
		p.level_bottom = maxi(p.pixel_y() - _rango(150, 300), 0)
	# Lo que necesita cada función para no salir siempre por la primera condición.
	if fun in ["ground_step", "_move", "roll", "check_spindash", "_update_skid"]:
		if _prob(0.7):
			p.grounded = true
		if _prob(0.35):
			p.gsp = 0 if _prob(0.6) else _rango(-300, 300)
			p.xsp = p.gsp
			p.ysp = 0
		if _prob(0.5):
			p.move_lock = 0
	if fun == "ground_step" and _prob(0.6):
		p.rolling = false
		p.set_stand_radii()
		p.spindash = _prob(0.15)
	if fun in ["roll_step", "_roll_speed", "roll_input_friction", "roll_stop_if_still", "floor_under_wall"] and _prob(0.7):
		p.rolling = true
		p.set_roll_radii()
		if _prob(0.4):
			p.gsp = 0 if _prob(0.7) else _rango(-200, 200)
	if fun == "check_spindash" and _prob(0.7):
		p.spindash = _prob(0.7)
		p.ducking = not p.spindash
	if fun in ["air_step", "do_level_collision", "land", "_hit_ceiling_or_floor", "_air_walls", "_jump_height",
			"chg_jump_dir", "jump_peak_decelerate"]:
		p.grounded = _prob(0.03)
		if _prob(0.6):
			p.xsp = _rango(-2048, 2048)
			p.ysp = _rango(-2048, 2048)
		if _prob(0.5):
			p.rolling = true
			p.jumping = _prob(0.8)
			p.set_roll_radii()
		if _prob(0.2):
			p.ysp = _rango(-1100, -1)
	_en_el_borde(fun)
	# Caja encogida por el planeo al aterrizar.
	if p.character is KnucklesMoves and fun in ["restore_radii", "reset_on_floor", "land", "do_level_collision",
			"_hit_ceiling_or_floor"] and _prob(0.5):
		p.character.glide.state = KnucklesGlide.State.GLIDE
		p.character.glide._player = p
		p.rolling = false
		p.width_radius = C.GLIDE_WIDTH_RADIUS
		p.height_radius = C.GLIDE_HEIGHT_RADIUS


## Valores justo en el límite de una comparación, que al azar no salen.
func _en_el_borde(fun: String) -> void:
	var p := _p
	if fun in ["move_left", "move_right", "_move", "ground_step"] and _prob(0.15):
		p.gsp = PlayerSpeeds.decel(p) * (1 if fun == "move_left" else (-1 if fun == "move_right" else _signo()))
	if fun in ["roll_input_friction", "_roll_speed", "roll_step"] and _prob(0.15):
		p.gsp = C.ROLL_DECEL * _signo()
	if fun == "level_bound" and _prob(0.3):
		var px := (p.x_sub + p.xsp) >> C.SUBPIXEL_SHIFT
		if _prob(0.5):
			p.level_left = px - C.LEVEL_BOUND_LEFT_MARGIN
		else:
			p.level_right = maxi(px - C.LEVEL_BOUND_RIGHT_MARGIN, 0)
	# Techo a la distancia justa para saltar.
	if fun == "jump" and _prob(0.6) and PlayerTerrain.round_quadrant(p.ground_angle) == 0:
		var sitio := PlayerTerrain.calc_room_over_head(p, (p.ground_angle + C.ANGLE_HALF_TURN) & 0xFF)
		if sitio < 32:
			p.y_sub -= (sitio - C.JUMP_MIN_CEILING_ROOM) << C.SUBPIXEL_SHIFT


func _signo() -> int:
	return 1 if _prob(0.5) else -1


func _entrada_al_azar() -> InputState:
	var lado := _azar.randf()
	return InputState.make(lado < 0.35 or lado > 0.95, lado > 0.65, _prob(0.15), _prob(0.3),
		_prob(0.3), _prob(0.5), _prob(0.05))


func _bits(e: InputState) -> int:
	return int(e.left) | int(e.right) << 1 | int(e.up) << 2 | int(e.down) << 3 \
		| int(e.jump_pressed) << 4 | int(e.jump_held) << 5


# --- Función a función ------------------------------------------------------------

func _argumentos_de(fun: String) -> PackedInt32Array:
	var p := _p
	var a := PackedInt32Array([0, 0, 0, 0, 0, 0])
	var lejos := 40 if _prob(0.7) else 6
	var x0 := p.x_sub - p.xsp + _rango(-lejos, lejos) * 64
	var y0 := p.y_sub - p.ysp + _rango(-lejos, lejos) * 64
	match fun:
		"do_level_collision", "_hit_ceiling_or_floor":
			a[0] = x0
		"_push_out_of_ceiling":
			a[0] = _rango(1, 30)
			a[1] = x0
		"land": # distancia, ángulo
			a[0] = _rango(-16, -1)
			var r := _azar.randf()
			if r < 0.3:
				a[1] = _rango(-10, 10) & 0xFF
			elif r < 0.55:
				a[1] = (_rango(20, 40) * (1 if _prob(0.5) else -1)) & 0xFF
			elif r < 0.85:
				a[1] = (_rango(48, 100) * (1 if _prob(0.5) else -1)) & 0xFF
			else:
				a[1] = _rango(0, 255)
		"follow_ground", "ground_substep_retry":
			# Como en el juego: se mueve y luego se ajusta.
			p.grounded = true
			if _prob(0.7):
				p.gsp = _rango(600, 8192) * (1 if _prob(0.5) else -1)
				PlayerGround.traction(p)
			a = PackedInt32Array([p.x_sub, p.y_sub, p.ground_angle, p.xsp, p.ysp, int(_prob(0.5))])
			p.x_sub += p.xsp
			p.y_sub += p.ysp
		"floor_under_wall":
			if _prob(0.8):
				p.ground_angle = ((64 if _prob(0.5) else 192) + _rango(-20, 20)) & 0xFF
				p.grounded = true
				p.gsp = _rango(1, 2048) * (-1 if p.ground_angle > 128 else 1)
			a = PackedInt32Array([x0, y0, p.ground_angle if _prob(0.8) else -1, 0, 0, 0])
		"body_clip_guard", "_clips_body":
			if _prob(0.8):
				p.grounded = true
				p.on_object = false
				p.ground_angle = _rango(-12, 12) & 0xFF
				p.y_sub += _rango(-16, 4) << 8
			var hundido := _rango(-30, 0) if _prob(0.7) else _rango(0, 30)
			if _prob(0.2):
				hundido = PlayerGround.head_sink(p)
			if fun == "_clips_body":
				a[0] = hundido
			else:
				a = PackedInt32Array([x0, y0, p.ground_angle, hundido, 0, 0])
		"substep_count":
			a[0] = _rango(-8192, 8192)
			a[1] = _rango(-8192, 8192) if _prob(0.6) else _rango(-1200, 1200)
		"substep_delta": # total, i, pasos
			a[2] = _rango(1, 9)
			a[0] = _rango(-8192, 8192)
			a[1] = _rango(0, a[2] - 1)
	return a


func _ejecuta(fun: String, a: PackedInt32Array, input: InputState) -> int:
	var p := _p
	match fun:
		"ground_step": PlayerGround.ground_step(p, input)
		"roll_step": PlayerRoll.roll_step(p, input)
		"air_step": PlayerAir.air_step(p, input)
		"check_spindash": return int(PlayerRoll.check_spindash(p, input))
		"jump": return int(PlayerAir.jump(p))
		"roll": PlayerRoll.roll(p, input)
		"start_rolling": PlayerRoll.start_rolling(p)
		"start_rolling_on_surface": PlayerRoll.start_rolling_on_surface(p)
		"roll_repel": PlayerRoll.roll_repel(p)
		"_roll_speed": PlayerRoll._roll_speed(p, input)
		"roll_input_friction": PlayerRoll.roll_input_friction(p, input)
		"roll_stop_if_still": PlayerRoll.roll_stop_if_still(p)
		"enter_roll_tunnel": PlayerRoll.enter_roll_tunnel(p)
		"exit_roll_tunnel": PlayerRoll.exit_roll_tunnel(p)
		"_jump_angle": PlayerAir._jump_angle(p)
		"_jump_height": PlayerAir._jump_height(p, input)
		"chg_jump_dir": PlayerAir.chg_jump_dir(p, input)
		"jump_peak_decelerate": PlayerAir.jump_peak_decelerate(p)
		"do_level_collision": PlayerAir.do_level_collision(p, a[0])
		"_air_walls": PlayerAir._air_walls(p)
		"_push_out_of_ceiling": PlayerAir._push_out_of_ceiling(p, a[0], a[1])
		"_hit_ceiling_or_floor": PlayerAir._hit_ceiling_or_floor(p, a[0])
		"land": PlayerAir.land(p, a[0], a[1])
		"_slide_down_wall": PlayerAir._slide_down_wall(p)
		"reset_on_floor": PlayerAir.reset_on_floor(p)
		"restore_radii": KnucklesBox.restore_radii(p, true)
		"follow_ground": PlayerGround.follow_ground(p, a[0], a[1], a[2], a[3], a[4], a[5] == 1)
		"ground_substep_retry": PlayerGround.ground_substep_retry(p, a[0], a[1], a[2], a[3], a[4], a[5] == 1)
		"floor_under_wall": PlayerGround.floor_under_wall(p, a[0], a[1], a[2])
		"body_clip_guard": PlayerGround.body_clip_guard(p, a[0], a[1], a[2], a[3])
		"_clips_body": return int(PlayerGround._clips_body(p, a[0]))
		"head_sink": return PlayerGround.head_sink(p)
		"_move": PlayerGround._move(p, input)
		"_update_skid": PlayerGround._update_skid(p, input)
		"slope_repel": PlayerGround.slope_repel(p)
		"slope_resist": PlayerGround.slope_resist(p)
		"move_left": PlayerGround.move_left(p)
		"move_right": PlayerGround.move_right(p)
		"friction": PlayerGround.friction(p)
		"top_speed": return PlayerSpeeds.top_speed(p)
		"accel": return PlayerSpeeds.accel(p)
		"decel": return PlayerSpeeds.decel(p)
		"friction_value": return PlayerSpeeds.friction_value(p)
		"air_accel": return PlayerSpeeds.air_accel(p)
		"roll_friction": return PlayerSpeeds.roll_friction(p)
		"air_gravity": return PlayerAir.air_gravity(p)
		"substep_count": return PlayerSubsteps.substep_count(a[0], a[1])
		"substep_delta": return PlayerSubsteps.substep_delta(a[0], a[1], a[2])
		"level_bound":
			p.level_bound()
			return int(p.fell_out and p.driven_by_level)
		"stand_up": p.stand_up()
	return 0


func _caso_de_funcion(f: int) -> void:
	var fun: String = MOVIMIENTOS[f][0]
	var buscada := ""
	for rama: String in RAMAS:
		if RAMAS[rama] == fun and int(_cuota.get(_acto + rama, 0)) < CUOTA:
			buscada = rama
			break
	for intento in (INTENTOS_RARA if buscada != "" else 1):
		_estado_de_movimiento(fun)
		var input := _entrada_al_azar()
		if buscada == "spindash cargar":
			input.down = true
			input.jump_pressed = true
		elif buscada == "spindash soltar":
			input.down = false
		elif buscada == "rodar":
			input = InputState.make(false, false, false, true)
		var a := _argumentos_de(fun)
		_p.last_input = input
		_registro.empieza()
		var r := _ejecuta(fun, a, input)
		_registro.activo = false
		if _registro.tomado:
			continue
		var ramas := _ramas(fun, r)
		if buscada != "" and not ramas.has(buscada) and intento < INTENTOS_RARA - 1:
			continue
		_anota_ramas(ramas)
		_clase(fun, a, r)
		_escribe(f, a, input, r)
		return


# --- Recorridos -------------------------------------------------------------------

func _recorridos() -> void:
	var p := _p
	var quieto := 0
	var duracion := 0
	for tick in TICKS_POR_ACTO:
		_registro.activo = false
		if tick % 300 == 0 or quieto > 90 or p.pixel_x() < 0 or p.pixel_x() >= _mapa.width_px \
				or p.pixel_y() < 0 or p.pixel_y() >= _mapa.height_px:
			_nace(tick / 300)
			quieto = 0
		if tick % 97 == 0:
			p.underwater = _prob(0.25)
			p.speed_shoes = _prob(0.25)
			p.feather = _prob(0.2)
			p.super_form.active = _prob(0.2)
		if duracion <= 0:
			_nuevo_mando()
			duracion = _rango(8, 70)
		duracion -= 1
		var input := _mando(duracion)
		p.last_input = input
		p.fell_out = false
		# Muerto, el personaje cancelaría el vuelo y el planeo.
		p.dead = false
		p.character.cancel_lost_states(p)
		p.dead = true
		var f := 0 if p.grounded and not p.rolling else (1 if p.grounded else 2)
		var from_x := p.x_sub
		var from_y := p.y_sub
		_registro.empieza()
		var r := _ejecuta(MOVIMIENTOS[f][0], PackedInt32Array([0, 0, 0, 0, 0, 0]), input)
		_registro.activo = false
		if not _registro.tomado:
			var inicio := PackedInt32Array([0, 0, 0, 0, 0, 0])
			_anota_ramas(_ramas(MOVIMIENTOS[f][0], r))
			_escribe(f, inicio, input, r)
		PlayerTerrain.keep_center_out(p, from_x, from_y)
		p.character.rebound_after_move(p)
		quieto = quieto + 1 if from_x == p.x_sub and from_y == p.y_sub else 0


func _nace(n: int) -> void:
	var p := _p
	for c: CharacterMoves in _tres_personajes:
		_limpia_personaje(c)
	p.rolling = false
	p.character = _tres_personajes[n % 3]
	p.board.riding = false
	p.standing_on = null
	p.on_object = false
	_mundo_al_azar()
	p.ramp_query = _rampa if _prob(0.5) else Callable()
	p.board.riding = _prob(0.05)
	var punto := _punto_del_terreno()
	p.collision_layer_index = punto[0]
	p.set_pixel_position(punto[1], int(punto[2]) - _rango(20, 90))
	p.ground_angle = 0
	p.grounded = false
	p.jumping = false
	p.rolljumping = false
	p.pushing = false
	p.spindash = false
	p.ducking = false
	p.skidding = false
	p.move_lock = 0
	p.gsp = 0
	p.xsp = _rango(-1024, 1024)
	p.ysp = 0


func _nuevo_mando() -> void:
	_manda = {"modo": _rango(0, 7), "salta": _prob(0.5)}


## 0 y 1 correr, 2 quieto, 3 spindash, 4 rodar, 5 saltar, 6 mirar, 7 al azar.
func _mando(quedan: int) -> InputState:
	var modo: int = _manda["modo"]
	var salta := _prob(0.04)
	match modo:
		0, 1:
			return InputState.make(modo == 0, modo == 1, false, false, salta, salta or _prob(0.7))
		2:
			return InputState.make()
		3:
			var abajo := quedan > 4
			var pulsa := abajo and quedan % 6 == 0
			return InputState.make(false, false, false, abajo, pulsa, pulsa)
		4:
			return InputState.make(_prob(0.05), _prob(0.05), false, true, salta, salta)
		5:
			var pulsa := quedan % 17 == 0
			return InputState.make(_manda["salta"], not _manda["salta"], false, false, pulsa, _prob(0.8), _prob(0.02))
		6:
			return InputState.make(false, false, _manda["salta"], not _manda["salta"])
	return _entrada_al_azar()


# --- Volcado y resumen ------------------------------------------------------------

func _escribe(f: int, a: PackedInt32Array, input: InputState, r: int) -> void:
	var p := _p
	var cortes: Array = _registro.cortes.duplicate()
	# MATAR va detrás de la acción en el aire y delante de la rampa.
	var mata := p.fell_out and p.driven_by_level and str(MOVIMIENTOS[f][0]) in \
			["ground_step", "roll_step", "air_step", "check_spindash"]
	if mata:
		var donde := 1 if not cortes.is_empty() and cortes[0][0] == CORTE_ACCION else 0
		cortes.insert(donde, [CORTE_MATAR])
	if str(MOVIMIENTOS[f][0]) == "air_step":
		a[0] = _registro.inicio
	var d := _datos
	d.append(f)
	d.append_array(a)
	d.append(_bits(input))
	d.append_array(_registro.ajustes)
	d.append_array(_registro.entrada)
	d.append(cortes.size())
	for corte: Array in cortes:
		d.append(corte[0])
		d.append(int(corte.size() > 1))
		if corte.size() == 1:
			continue
		d.append_array(corte[1])
		_pon_avisos(d, corte[2])
		d.append_array(corte[3])
		d.append_array(corte[4])
	d.append_array(_estado_completo())
	_pon_avisos(d, _registro.avisos)
	d.append(r)
	_datos = d
	_escritos += 1


func _pon_avisos(d: PackedInt32Array, avisos: Array) -> void:
	d.append(avisos.size())
	for x: int in avisos:
		d.append(x)


## Qué resultado salió, para que ninguna función se quede en uno solo.
func _clase(fun: String, a: PackedInt32Array, r: int) -> void:
	var e := _registro.entrada
	var s := _estado_completo()
	var clase := "cambia" if e != s or not _registro.avisos.is_empty() else "igual"
	if fun in ["top_speed", "accel", "decel", "friction_value", "air_accel", "roll_friction", "air_gravity"]:
		clase = str(r)
	elif fun in ["jump", "check_spindash", "_clips_body", "level_bound"]:
		clase = "true" if r == 1 else "false"
	elif fun in ["head_sink", "substep_delta"]:
		clase = "negativo" if r < 0 else "no negativo"
	elif fun == "substep_count":
		clase = "1" if r == 1 else "varios"
	elif fun in ["start_rolling", "enter_roll_tunnel"]:
		clase = "ya rodaba" if e[8] == 1 else "de pie"
	elif fun in ["ground_step", "roll_step", "air_step", "_roll_speed", "reset_on_floor"]:
		clase = ("suelo" if s[6] == 1 else "aire") + (" en bola" if s[8] == 1 else " de pie")
	elif fun == "land":
		clase = "ángulo 0" if s[5] == 0 else "inclinado"
	elif fun == "_move":
		clase = "parado" if s[4] == 0 else "andando"
	elif fun == "exit_roll_tunnel":
		clase = "estaba dentro" if e[33] == 1 else "fuera"
	elif fun == "_push_out_of_ceiling":
		clase = "es pared" if s[0] == a[1] and s[2] == 0 else "baja"
	elif fun == "start_rolling_on_surface":
		clase = "modo %d" % (PlayerTerrain.round_quadrant(e[5]) if e[6] == 1 else 0)
	var de_fun: Dictionary = _resultados.get_or_add(fun, {})
	de_fun[clase] = int(de_fun.get(clase, 0)) + 1


func _ramas(fun: String, r: int) -> Array:
	var e := _registro.entrada
	var s := _estado_completo()
	var ramas := []
	# Posiciones de _estado_completo: ver el orden en prueba_movimiento.cpp.
	var aterrizo := e[6] == 0 and s[6] == 1
	if aterrizo:
		var a := s[5]
		if (a + C.LANDING_STEEP_OFFSET) & C.LANDING_STEEP_MASK != 0:
			ramas.append("aterrizar en pared")
		elif (a + C.LANDING_SLOPE_OFFSET) & C.LANDING_SLOPE_MASK != 0:
			ramas.append("aterrizar en cuesta")
		else:
			ramas.append("aterrizar en llano")
	if _registro.avisos.has(1):
		ramas.append("saltar")
	if fun in ["do_level_collision", "air_step", "_hit_ceiling_or_floor"] and e[3] < 0 and s[3] == 0:
		ramas.append("golpear techo")
	if s[20] == C.MOVE_LOCK_FRAMES and e[20] == 0 and s[6] == 0:
		ramas.append("resbalar")
	if e[21] == 1 and _registro.avisos.has(4):
		ramas.append("spindash cargar")
	if _registro.avisos.has(6):
		ramas.append("spindash soltar")
	if e[8] == 0 and s[8] == 1 and e[6] == 1:
		ramas.append("rodar")
	if e[8] == 1 and s[8] == 0:
		ramas.append("dejar de rodar")
	if fun == "floor_under_wall" and e != s:
		ramas.append("floor_under_wall")
	if fun == "body_clip_guard" and e != s:
		ramas.append("body_clip_guard")
	return ramas


func _anota_ramas(ramas: Array) -> void:
	for rama: String in ramas:
		_cuenta_ramas[rama] = int(_cuenta_ramas.get(rama, 0)) + 1
		_cuota[_acto + rama] = int(_cuota.get(_acto + rama, 0)) + 1


func _resumen() -> bool:
	var bien := true
	for rama: String in RAMAS:
		var n := int(_cuenta_ramas.get(rama, 0))
		print(rama, ": ", n)
		if n < MINIMO_RAMA:
			push_error(rama + " no llega al mínimo")
			bien = false
	for fun: String in _resultados:
		var clases: Dictionary = _resultados[fun]
		print(fun, ": ", clases)
		if clases.size() < 2:
			push_error(fun + " tiene un solo resultado")
			bien = false
	if _resultados.size() != MOVIMIENTOS.size():
		push_error("hay funciones sin casos")
		bien = false
	return bien
