extends SceneTree
# Vuelca lo que hacen los módulos de estado del jugador en GDScript
# (player/status/*.gd, player/moves/player_ramps.gd y player_hang.gd) sobre
# los seis actos: función a función con casos en los límites de cada comparación
# y recorridos seguidos. Apaga CosmicLink y falla si sigue encendido.
# godot --headless --path SXGPC/port --script <este> -- <carpeta de salida>

const C := preload("res://engine/physics_constants.gd")
const SEMILLA := 20261231
const MINIMO_RAMA := 200
const MAPAS := {
	"ff1": "final_fall/collision/act1", "ff2": "final_fall/collision/act2",
	"pp1": "peak_panic/collision/act1", "pp2": "peak_panic/collision/act2",
	"ww1": "wood_works/collision/act1", "ww2": "wood_works/collision/act2",
}

# Índices de función: coinciden con prueba_estado.cpp.
enum Fn {
	# salud (0..11)
	SALUD_PUEDE_HERIR = 0,
	SALUD_HIERE,
	SALUD_TOCA_HIERE2,
	SALUD_TOCA_HIERE,
	SALUD_MATA,
	SALUD_PASO_RUTINA,
	SALUD_TEMPORIZADORES,
	SALUD_DA_INVENCIBILIDAD,
	SALUD_DA_ZAPATILLAS,
	SALUD_DA_PLUMA,
	SALUD_REAPARECE,
	SALUD_GASTA_VIDA,
	SALUD_PASO_FUERA,
	SALUD_NECESITA_REAPARECER,
	# super (14..19)
	SUPER_USA_BOTON,
	SUPER_INTENTA_CANCELAR,
	SUPER_INTENTA_INICIAR,
	SUPER_SOSTIENE,
	SUPER_GASTA,
	SUPER_REVIERTE,
	# hielo (20..22)
	HIELO_CONGELA,
	HIELO_RETROCESO,
	HIELO_DESCONGELA,
	# tabla (23..31)
	TABLA_REINICIA,
	TABLA_MONTA,
	TABLA_FILTRA,
	TABLA_VELOCIDAD,
	TABLA_PON_VELOCIDAD,
	TABLA_GRADOS_PENDIENTE,
	TABLA_CONDUCE,
	TABLA_INICIA_TRUCO,
	TABLA_CAE,
	TABLA_AVANZA_TRUCO,
	# agua (33..37)
	AGUA_ACTUALIZA,
	AGUA_CUENTA_AIRE,
	AGUA_AHOGA,
	AGUA_PUEDE_RESPIRAR,
	AGUA_RESPIRA,
	# mirada (38..43)
	MIRADA_REINICIA_REGISTRO,
	MIRADA_X_REGISTRADA,
	MIRADA_REGISTRA,
	MIRADA_VUELVE,
	MIRADA_RESET,
	MIRADA_MIRA,
	# rampas (44..46)
	RAMPA_INTENTA,
	RAMPA_PASO,
	RAMPA_COLOCA,
	# barra (47..50)
	BARRA_AGARRA_RUEDA,
	BARRA_AGARRA,
	BARRA_SUELTA,
	BARRA_PASO,
}

# Índices de aviso: coinciden con cosmic::estado::AvisoEstado.
enum Av {
	SUENA_SKID = 0,
	SUENA_JUMP,
	SUENA_SPIN,
	PARA_SPIN,
	SUENA_SPINDASH,
	PARA_SPINDASH,
	SUENA_SPINDASH_RELEASE,
	SUENA_DASH,
	SUENA_HURT,
	SUENA_HURT_AGUA,
	SUENA_SALPICADURA,
	SUENA_ESCUDO_APAGADO,
	SUENA_AIRE_CAMPANAS,
	SUENA_AHOGO,
	SUENA_RESPIRAR,
	SUENA_TABLA_CAIDA,
	SUENA_BARRA_AGARRE,
	EFECTO_ESCUDO_APAGADO,
	SALPICADURA_ENTRA,
	SALPICADURA_SALE,
	AVISO_AIRE,
	CUENTA_AIRE,
	AHOGADO,
	SUPER_INICIO,
	SUPER_FIN,
	SUPER_REVIERTE,
	PIERDE_ANILLOS,
	CANCELA_CARGA,
	CANCELA_PERSONAJE,
	REINICIA_PERSONAJE,
	CANCELA_HABILIDAD_ESCUDO,
	REINICIA_HABILIDADES,
	SUELTA_OBJETO,
	ATERRIZA,
	REINICIA_TABLA,
	CAMBIA_ESCUDO,
}

# Niveles/objetos falsos para capturar acciones externas sin modificar port/.
class NivelFalso extends Level:
	var registro: Array
	func spill_rings(px: int, py: int, count: int) -> void:
		registro.append([Av.PIERDE_ANILLOS, count, px, py, 0])

class PersonajeFalso extends SonicMoves:
	var registro: Array
	var escudo_mov := 0
	func cancel_charge() -> void:
		registro.append([Av.CANCELA_CARGA, 0, 0, 0, 0])
	func cancel() -> void:
		registro.append([Av.CANCELA_PERSONAJE, 0, 0, 0, 0])
	func shield_changed() -> void:
		registro.append([Av.CAMBIA_ESCUDO, 0, 0, 0, 0])
	func reset(_p: Player) -> void:
		registro.append([Av.REINICIA_PERSONAJE, 0, 0, 0, 0])
	func land(_p: Player) -> void:
		registro.append([Av.ATERRIZA, 0, 0, 0, 0])

class JugadorPrueba extends Player:
	var registro: Array
	var escudo_mov_falso := 0
	func cancel_shield_move() -> void:
		registro.append([Av.CANCELA_HABILIDAD_ESCUDO, 0, 0, 0, 0])
	func reset_abilities() -> void:
		registro.append([Av.REINICIA_HABILIDADES, 0, 0, 0, 0])

class TablaPrueba extends PlayerBoard:
	var registro: Array
	func reset() -> void:
		super.reset()
		registro.append([Av.REINICIA_TABLA, 0, 0, 0, 0])

const TABLA_MUESTRA := "TablaCaida"

var _rng := RandomNumberGenerator.new()
var _mapa: LevelCollisionMap
var _nivel: NivelFalso
var _p: JugadorPrueba
var _ch: PersonajeFalso
var _tabla: TablaPrueba
var _agua := WaterLevel.new()
var _rampas: Array[CorkscrewRamp] = []
var _avisos: Array = []
var _escuchando := false
var _datos := PackedInt32Array()
var _casos := 0
var _ramas := {}
var _wheel_dummy: RotateWheel = null
var _bar_dummy: HangBar = null


func _initialize() -> void:
	CosmicLink.enabled = false
	if LevelCollisionMap.create(1, 1).native_terrain() != null:
		push_error("la librería sigue encendida")
		quit(1)
		return
	_rng.seed = SEMILLA
	_ch = PersonajeFalso.new()
	_nivel = NivelFalso.new()
	_p = JugadorPrueba.new()
	_tabla = TablaPrueba.new()
	_ch.registro = _avisos
	_nivel.registro = _avisos
	_p.registro = _avisos
	_tabla.registro = _avisos
	_p.board = _tabla
	_p.character = _ch
	_nivel.add_child(_p)
	_p.sound_requested.connect(func(n: String) -> void: _oye_sonido(n, false))
	_p.sound_stopped.connect(func(n: String) -> void: _oye_sonido(n, true))
	_p.effect_requested.connect(func(n: String, _off: Vector2i, izq: bool) -> void:
		if _escuchando and n == PlayerWater.EXTINGUISH_EFFECT:
			_avisos.append([Av.EFECTO_ESCUDO_APAGADO, 0, 0, 0, 1 if izq else 0])
	)
	_p.water_splash.connect(func(enter: bool) -> void:
		if _escuchando:
			_avisos.append([Av.SALPICADURA_ENTRA if enter else Av.SALPICADURA_SALE, 0, 0, 0, 0])
	)
	_p.air_warning.connect(func() -> void:
		if _escuchando:
			_avisos.append([Av.AVISO_AIRE, 0, 0, 0, 0])
	)
	_p.air_countdown.connect(func(n: int) -> void:
		if _escuchando:
			_avisos.append([Av.CUENTA_AIRE, n, 0, 0, 0])
	)
	_p.drowned.connect(func() -> void:
		if _escuchando:
			_avisos.append([Av.AHOGADO, 0, 0, 0, 0])
	)
	_p.super_form.transform_started.connect(func() -> void:
		if _escuchando:
			_avisos.append([Av.SUPER_INICIO, 0, 0, 0, 0])
	)
	_p.super_form.transform_finished.connect(func() -> void:
		if _escuchando:
			_avisos.append([Av.SUPER_FIN, 0, 0, 0, 0])
	)
	_p.super_form.reverted.connect(func() -> void:
		if _escuchando:
			_avisos.append([Av.SUPER_REVIERTE, 0, 0, 0, 0])
	)
	_wheel_dummy = RotateWheel.new()
	_bar_dummy = HangBar.new()
	_construye_rampas()
	var out_dir := OS.get_cmdline_user_args()[0]
	for nombre: String in MAPAS:
		_vuelca_acto(nombre, out_dir)
	var bien := _comprueba_ramas()
	_nivel.free()
	quit(0 if bien else 1)


func _construye_rampas() -> void:
	_rampas.clear()
	# 0: sacacorchos horizontal (corkscrew_collision)
	var r0 := CorkscrewRamp.new()
	r0.behavior = "corkscrew_collision"
	for i in 40:
		r0.xs.append(200 + i * 4)
		r0.ys.append(300 + int(sin(float(i) * 0.25) * 18.0))
	r0._measure()
	# 1: speed_ramp -> next = 2
	var r1 := CorkscrewRamp.new()
	r1.behavior = "speed_ramp"
	for i in 24:
		r1.xs.append(100 + i * 3)
		r1.ys.append(400 - i * 4)
	r1._measure()
	# 2: speed_ramp_mirror -> prev = 1
	var r2 := CorkscrewRamp.new()
	r2.behavior = "speed_ramp_mirror"
	for i in 24:
		r2.xs.append(172 + i * 3)
		r2.ys.append(304 + i * 4)
	r2._measure()
	# 3: speed_ramp_long (exige gsp >= RAMP_LONG_MIN_SPEED)
	var r3 := CorkscrewRamp.new()
	r3.behavior = "speed_ramp_long"
	for i in 20:
		r3.xs.append(500 + i * 4)
		r3.ys.append(350 - i * 2)
	r3._measure()
	r1.next = r2
	r2.prev = r1
	_rampas.assign([r0, r1, r2, r3])


func _oye_sonido(n: String, parar: bool) -> void:
	if not _escuchando:
		return
	var mapa := {
		SampleNames.SKID: [Av.SUENA_SKID, -1],
		SampleNames.JUMP: [Av.SUENA_JUMP, -1],
		SampleNames.SPIN: [Av.SUENA_SPIN, Av.PARA_SPIN],
		SampleNames.SPINDASH: [Av.SUENA_SPINDASH, Av.PARA_SPINDASH],
		SampleNames.SPINDASH_RELEASE: [Av.SUENA_SPINDASH_RELEASE, -1],
		SampleNames.DASH: [Av.SUENA_DASH, -1],
		SampleNames.HURT: [Av.SUENA_HURT, -1],
		SampleNames.HURT_UNDERWATER: [Av.SUENA_HURT_AGUA, -1],
		SampleNames.WATER_SPLASH: [Av.SUENA_SALPICADURA, -1],
		SampleNames.SHIELD_EXTINGUISH: [Av.SUENA_ESCUDO_APAGADO, -1],
		SampleNames.AIR_BELLS: [Av.SUENA_AIRE_CAMPANAS, -1],
		SampleNames.DROWN: [Av.SUENA_AHOGO, -1],
		PlayerWater.BREATHE_SOUND: [Av.SUENA_RESPIRAR, -1],
		TABLA_MUESTRA: [Av.SUENA_TABLA_CAIDA, -1],
		C.ROTATE_GRAB_SOUND: [Av.SUENA_BARRA_AGARRE, -1],
	}
	var par: Array = mapa.get(n, [-1, -1])
	var code: int = par[1 if parar else 0]
	if code < 0:
		push_error("sonido no mapeado: " + n)
		return
	_avisos.append([code, 0, 0, 0, 0])


func _marca(nombre: String) -> void:
	_ramas[nombre] = int(_ramas.get(nombre, 0)) + 1


func _limpia_avisos() -> void:
	_avisos.clear()


func _recoge_avisos() -> Array:
	var res: Array = []
	res.append_array(_avisos)
	res.append_array(_nivel.avisos)
	res.append_array(_ch.avisos)
	res.append_array(_p.avisos_extra)
	res.append_array(_tabla.avisos_extra)
	return res


# Nota: para conservar el ORDEN exacto de todos los avisos (sonidos, señales y
# acciones falsas), volcamos en un solo Array usando _avisos como lista única
# cuando el receptor se llama en orden. En _p._ready/_initialize las señales
# se conectan a _avisos; aquí los métodos falsos también añaden a _avisos.
func _vuelca_acto(nombre: String, out_dir: String) -> void:
	_mapa = LevelCollisionMap.load_json("res://assets/%s.json" % MAPAS[nombre])
	_p.collision_map = _mapa
	_p.level_left = 0
	_p.level_right = _mapa.width_px
	_p.level_bottom = _mapa.height_px
	_datos = PackedInt32Array()
	_casos = 0

	# Función a función (con casos de frontera en cada comparación).
	_volcar_salud()
	_volcar_super()
	_volcar_hielo()
	_volcar_tabla()
	_volcar_agua()
	_volcar_mirada()
	_volcar_rampas()
	_volcar_barra()
	_volcar_rampas_bordes()

	var d :=PackedInt32Array([_mapa.width_cells, _mapa.height_cells, _mapa.tiles.size(), _rampas.size(), _casos])
	for t in _mapa.tiles:
		d.append_array(t.heights)
		d.append_array(t.widths)
		d.append(t.angle)
		d.append(t.solidity)
	d.append_array(_mapa.cells_a)
	d.append_array(_mapa.cells_b)
	for ri in _rampas.size():
		var r := _rampas[ri]
		var tipo := 0
		match r.behavior:
			"corkscrew_collision": tipo = 0
			"speed_ramp": tipo = 1
			"speed_ramp_mirror": tipo = 2
			"speed_ramp_long": tipo = 3
		d.append(tipo)
		d.append(r.xs.size())
		d.append(_rampas.find(r.prev) if r.prev != null else -1)
		d.append(_rampas.find(r.next) if r.next != null else -1)
		d.append_array(r.xs)
		d.append_array(r.ys)
		d.append_array(r.cum)
		d.append_array(r.angles)
	d.append_array(_datos)

	var archivo := FileAccess.open(out_dir.path_join("estado_%s.bin" % nombre), FileAccess.WRITE)
	if archivo == null:
		push_error("no se puede escribir estado_%s.bin" % nombre)
		quit(1)
		return
	archivo.store_buffer(d.to_byte_array())
	archivo.close()
	print(nombre, " casos=", _casos)


# --- Serialización de estado ---------------------------------------------------

func _reset_jugador() -> void:
	_escuchando = false
	_nivel.presenting = false
	_p.collision_map = _mapa
	_p.level_left = 0
	_p.level_right = _mapa.width_px
	_p.level_bottom = _mapa.height_px
	_p.driven_by_level = true
	_p.death_view_bottom = -1
	_p.water_level = null
	_p.ramp = null
	_p.ramp_pos = 0
	_p.ramp_query = Callable()
	_p.hang_wheel = null
	_p.hang_arm = -1
	_p.hang_bar = null
	_p.standing_on = null
	_p.on_object = false
	_p.underwater = false
	_p.drowning = false
	_p.air_left = C.AIR_START
	_p._air_timer = 0
	_p._air_number_timer = 0
	_p._drown_timer = 0
	_p.breathing_ticks = 0
	_p.dead = false
	_p.hurt = false
	_p.frozen = false
	_p.ice_knocked = false
	_p.gone = false
	_p.game_over = false
	_p.time_over = false
	_p.lives = C.LIVES_START
	_p.restart_countdown = 0
	_p.rings = 0
	_p.shield = PlayerHealth.SHIELD_NONE
	_p.invulnerable_time = 0
	_p.invincible = false
	_p.invincibility_time = 0
	_p.speed_shoes = false
	_p.speedshoes_time = 0
	_p.feather = false
	_p.feather_time = 0
	_p.super_allowed = false
	_p.super_form.active = false
	_p.super_form.transform_ticks = 0
	_p.super_form.ring_ticks = 0
	_p.control_locked = false
	_p.collision_layer_index = 0
	_p.width_radius = _ch.width_radius
	_p.height_radius = _ch.height_radius
	_p.x_sub = 300 << C.SUBPIXEL_SHIFT
	_p.y_sub = 200 << C.SUBPIXEL_SHIFT
	_p.xsp = 0
	_p.ysp = 0
	_p.gsp = 0
	_p.ground_angle = 0
	_p.grounded = true
	_p.pushing = false
	_p.rolling = false
	_p.jumping = false
	_p.rolljumping = false
	_p.facing_left = false
	_p.skidding = false
	_p.ducking = false
	_p.spindash = false
	_p.spindash_counter = 0
	_p.move_lock = 0
	_p.balance = 0
	_p.horiz_scroll_delay = 0
	_p.in_roll_tunnel = false
	_p.chain_bonus = 0
	_p.spring_launched = false
	_p.fell_out = false
	_p.camera_bias_offset = 0
	_p.look_delay_counter = 0
	_p.look_moves_camera = true
	_p.pos_record_index = 0
	_p.pos_record.resize(C.POS_RECORD_ENTRIES * 2)
	for i in _p.pos_record.size():
		_p.pos_record[i] = 0
	_tabla.riding = false
	_tabla.fell = false
	_tabla.dropped = false
	_tabla.trick_ticks = 0
	_p.escudo_mov_falso = 0
	_p._angle_slots = [C.SENSOR_ANGLE_INIT, C.SENSOR_ANGLE_INIT]
	_p._sensors.crossed_angles = [C.FLAGGED_ANGLE, C.FLAGGED_ANGLE]
	_limpia_avisos()


func _foto_estado() -> PackedInt32Array:
	var f := PackedInt32Array()
	# Cuerpo (37 ints)
	f.append_array([
		_p.x_sub, _p.y_sub, _p.xsp, _p.ysp, _p.gsp, _p.ground_angle,
		int(_p.grounded), int(_p.pushing), int(_p.rolling), int(_p.on_object), _p.collision_layer_index,
		_p.width_radius, _p.height_radius, _ch.width_radius, _ch.height_radius, _p.stand_rise(),
		_p._angle_slots[0], _p._angle_slots[1], _p._sensors.crossed_angles[0], _p._sensors.crossed_angles[1],
		_p.move_lock, int(_p.spindash), int(_p.drowning), _p.balance,
		_ch.roll_width_radius, _ch.roll_height_radius,
		int(_p.jumping), int(_p.rolljumping), int(_p.facing_left), int(_p.skidding), int(_p.ducking),
		_p.spindash_counter, _p.horiz_scroll_delay, int(_p.in_roll_tunnel), _p.chain_bonus,
		int(_p.spring_launched), int(_p.fell_out),
	])
	# Salud (16)
	f.append_array([
		int(_p.hurt), int(_p.dead), int(_p.gone), int(_p.game_over), int(_p.time_over),
		_p.lives, _p.restart_countdown, _p.rings, _p.shield,
		_p.invulnerable_time, int(_p.invincible), _p.invincibility_time,
		int(_p.speed_shoes), _p.speedshoes_time, int(_p.feather), _p.feather_time,
	])
	# Super (3)
	f.append_array([int(_p.super_form.active), _p.super_form.transform_ticks, _p.super_form.ring_ticks])
	# Hielo (2)
	f.append_array([int(_p.frozen), int(_p.ice_knocked)])
	# Tabla (4)
	f.append_array([int(_tabla.riding), int(_tabla.fell), int(_tabla.dropped), _tabla.trick_ticks])
	# Agua (6)
	f.append_array([
		int(_p.underwater), int(_p.drowning), _p.air_left,
		_p._air_timer, _p._air_number_timer, _p._drown_timer,
	])
	# Mirada (4 + 128 pos_record)
	f.append_array([
		_p.pos_record_index, _p.camera_bias_offset, _p.look_delay_counter, int(_p.look_moves_camera),
	])
	for i in C.POS_RECORD_ENTRIES * 2:
		f.append(_p.pos_record[i] if i < _p.pos_record.size() else 0)
	# Rampa (2)
	var ridx := _rampas.find(_p.ramp) if _p.ramp != null else -1
	f.append_array([ridx, _p.ramp_pos])
	# Barra (3)
	f.append_array([
		1 if _p.hang_wheel != null else -1,
		_p.hang_arm,
		1 if _p.hang_bar != null else -1,
	])
	# Ajustes/datos extra (12)
	f.append_array([
		int(_nivel.presenting), _p.death_view_bottom,
		1 if _p.water_level != null else 0,
		_p.water_level.level_y if _p.water_level != null else 0,
		int(_p.super_allowed), int(_p.control_locked), _ch.super_transform_ticks,
		_p.escudo_mov_falso, int(_p.driven_by_level),
		_p.level_left, _p.level_right, _p.level_bottom,
	])
	return f


func _bits_entrada(inp: InputState) -> int:
	return (int(inp.left) | (int(inp.right) << 1) | (int(inp.up) << 2) | (int(inp.down) << 3)
			| (int(inp.jump_pressed) << 4) | (int(inp.jump_held) << 5) | (int(inp.swap_pressed) << 6)
			| (int(inp.super_pressed) << 7))


func _graba_caso(fn: int, args: Array, inp: InputState, antes: PackedInt32Array,
		despues: PackedInt32Array, retorno: int, avisos: Array) -> void:
	_datos.append(fn)
	for i in 4:
		_datos.append(int(args[i]) if i < args.size() else 0)
	_datos.append(_bits_entrada(inp))
	_datos.append_array(antes)
	_datos.append_array(despues)
	_datos.append(avisos.size())
	for av: Array in avisos:
		for k in 5:
			_datos.append(int(av[k]))
	_datos.append(retorno)
	_casos += 1


func _entrada_azar() -> InputState:
	var i := InputState.new()
	i.left = _rng.randi_range(0, 1) == 1
	i.right = _rng.randi_range(0, 1) == 1
	i.up = _rng.randi_range(0, 1) == 1
	i.down = _rng.randi_range(0, 1) == 1
	i.jump_pressed = _rng.randi_range(0, 3) == 0
	i.jump_held = _rng.randi_range(0, 1) == 1
	i.swap_pressed = _rng.randi_range(0, 3) == 0
	i.super_pressed = _rng.randi_range(0, 1) == 1
	return i


# Nota: algunas funciones de GDScript (p. ej. hurt/dead/drown) emiten señales y
# luego llaman a reset_on_floor/level_bound. Unificar avisos con la lista que
# graba en orden real nos evita divergencias de orden entre listas separadas.
func _captura_avisos(fn: int, args: Array, inp: InputState, accion: Callable) -> void:
	var antes := _foto_estado()
	_limpia_avisos()
	_escuchando = true
	var ret: int = int(accion.call())
	_escuchando = false
	var despues := _foto_estado()
	_graba_caso(fn, args, inp, antes, despues, ret, _avisos.duplicate())


# --- Volcado por módulo --------------------------------------------------------

func _volcar_salud() -> void:
	# can_be_hurt (todas las combinaciones y fronteras)
	for i in 120:
		_reset_jugador()
		_p.hurt = _rng.randi_range(0, 3) == 0
		_p.dead = _rng.randi_range(0, 3) == 0
		_p.invincible = _rng.randi_range(0, 3) == 0
		_p.super_form.active = _rng.randi_range(0, 3) == 0
		_p.invulnerable_time = [0, 1, -1, C.INVULNERABLE_TIME][_rng.randi_range(0, 3)]
		_nivel.presenting = _rng.randi_range(0, 3) == 0
		if i < 40:
			_p.hurt = false
			_p.dead = false
			_p.invincible = false
			_p.super_form.active = false
			_p.invulnerable_time = 0
			_nivel.presenting = false
		_captura_avisos(Fn.SALUD_PUEDE_HERIR, [], InputState.new(), func() -> int:
			var r := PlayerHealth.can_be_hurt(_p)
			_marca("can_be_hurt:" + str(r))
			return int(r)
		)

	# hurt (incluye congelado, escudo, 0 anillos -> kill, anillos > LOST_RINGS_MAX, agua, ambos lados de src_x)
	for i in 340:
		_reset_jugador()
		_p.dead = _rng.randi_range(0, 7) == 0
		_p.hurt = _rng.randi_range(0, 7) == 0
		if i < 40:
			_p.dead = true
			_p.hurt = true
		_p.super_form.active = _rng.randi_range(0, 7) == 0
		_nivel.presenting = _rng.randi_range(0, 7) == 0
		_p.frozen = _rng.randi_range(0, 5) == 0
		_p.shield = _rng.randi_range(0, 4)
		_p.rings = [0, 1, C.LOST_RINGS_MAX - 1, C.LOST_RINGS_MAX, C.LOST_RINGS_MAX + 5][_rng.randi_range(0, 4)]
		_p.underwater = _rng.randi_range(0, 1) == 1
		var px := 300
		_p.x_sub = (px << C.SUBPIXEL_SHIFT) + _rng.randi_range(0, 255)
		var src_x: int = px + [-1, 0, 1, -20, 20][_rng.randi_range(0, 4)]
		_p.rolling = _rng.randi_range(0, 1) == 1
		if _p.rolling:
			_p.set_roll_radii()
		_captura_avisos(Fn.SALUD_HIERE, [src_x], InputState.new(), func() -> int:
			PlayerHealth.hurt(_p, src_x, _nivel)
			_marca("hurt:" + str(_p.hurt) + ":" + str(_p.dead))
			return 0
		)

	# touch_chk_hurt2 y touch_chk_hurt
	for i in 140:
		_reset_jugador()
		_p.invulnerable_time = [0, 0, 1][_rng.randi_range(0, 2)]
		_p.rings = [0, 5][_rng.randi_range(0, 1)]
		_p.ysp = [-512, 0, 512][_rng.randi_range(0, 2)]
		var src_x: int = _p.pixel_x() + [-1, 0, 1][_rng.randi_range(0, 2)]
		var fn := Fn.SALUD_TOCA_HIERE2 if i % 2 == 0 else Fn.SALUD_TOCA_HIERE
		_captura_avisos(fn, [src_x], InputState.new(), func() -> int:
			var r := PlayerHealth.touch_chk_hurt2(_p, src_x, _nivel) if fn == Fn.SALUD_TOCA_HIERE2 \
					else PlayerHealth.touch_chk_hurt(_p, src_x, _nivel)
			_marca("touch_hurt:" + str(r))
			return int(r)
		)

	# kill
	for i in 100:
		_reset_jugador()
		_p.dead = _rng.randi_range(0, 4) == 0
		_nivel.presenting = true if i < 30 else (_rng.randi_range(0, 4) == 0)
		_p.drowning = _rng.randi_range(0, 3) == 0
		_p.underwater = _rng.randi_range(0, 1) == 1
		_p.shield = _rng.randi_range(0, 4)
		_p.invincible = true
		_p.speed_shoes = true
		_p.feather = true
		_p.super_form.active = _rng.randi_range(0, 1) == 1
		_captura_avisos(Fn.SALUD_MATA, [], InputState.new(), func() -> int:
			PlayerHealth.kill(_p)
			_marca("kill:" + str(_p.dead))
			return 0
		)

	# step_routine: hurt (aire, agua, aterrizar, ice_knocked, caer), dead (normal, bajo vista, bajo fondo), gone
	for i in 120:
		_reset_jugador()
		var modo := i % 3
		if modo == 0:
			_p.hurt = true
			_p.grounded = false
			_p.ice_knocked = _rng.randi_range(0, 1) == 1
			_p.underwater = _rng.randi_range(0, 1) == 1
			_p.x_sub = _rng.randi_range(32, _mapa.width_px - 32) << C.SUBPIXEL_SHIFT
			var py: int = _mapa.height_px + C.LEVEL_BOUND_BOTTOM_MARGIN + [-1, 0, 1][_rng.randi_range(0, 2)] \
					if i % 6 == 0 else _rng.randi_range(64, maxi(128, _mapa.height_px - 64))
			_p.y_sub = py << C.SUBPIXEL_SHIFT
			_p.xsp = _rng.randi_range(-512, 512)
			_p.ysp = _rng.randi_range(-1024, 1536)
		elif modo == 1:
			_p.dead = true
			_p.lives = [0, 1, 2, 3][_rng.randi_range(0, 3)]
			_p.death_view_bottom = [-1, 200, 400][_rng.randi_range(0, 2)]
			var base := _p.death_view_bottom if _p.death_view_bottom != -1 else _mapa.height_px
			_p.y_sub = (base + C.DEATH_GONE_MARGIN + [-2, -1, 0, 1, 2][_rng.randi_range(0, 4)]) << C.SUBPIXEL_SHIFT
			_p.ysp = _rng.randi_range(-1800, 500)
		else:
			_p.gone = true
			_p.restart_countdown = [0, 1, 2, C.RESTART_COUNTDOWN][_rng.randi_range(0, 3)]
		_captura_avisos(Fn.SALUD_PASO_RUTINA, [], InputState.new(), func() -> int:
			PlayerHealth.step_routine(_p)
			_marca("step_routine:" + str(modo))
			return 0
		)

	# Recorrido seguido de herido -> caída / aterrizaje
	_reset_jugador()
	_p.rings = 10
	_p.x_sub = 300 << C.SUBPIXEL_SHIFT
	_p.y_sub = 200 << C.SUBPIXEL_SHIFT
	PlayerHealth.hurt(_p, 290, _nivel)
	for t in 50:
		if not _p.hurt and not _p.dead and not _p.gone:
			break
		_captura_avisos(Fn.SALUD_PASO_RUTINA, [], InputState.new(), func() -> int:
			PlayerHealth.step_routine(_p)
			return 0
		)

	# display_timers
	for i in 60:
		_reset_jugador()
		_p.invulnerable_time = [0, 1, 2, 120][_rng.randi_range(0, 3)]
		_p.invincible = _rng.randi_range(0, 1) == 1
		_p.invincibility_time = [0, 1, 2, 60][_rng.randi_range(0, 3)]
		_p.speed_shoes = _rng.randi_range(0, 1) == 1
		_p.speedshoes_time = [0, 1, 2, 60][_rng.randi_range(0, 3)]
		_p.feather = _rng.randi_range(0, 1) == 1
		_p.feather_time = [0, 1, 2, 60][_rng.randi_range(0, 3)]
		_captura_avisos(Fn.SALUD_TEMPORIZADORES, [], InputState.new(), func() -> int:
			PlayerHealth.display_timers(_p)
			_marca("display_timers")
			return 0
		)

	# give_invincibility, give_speed_shoes, give_feather
	for fn in [Fn.SALUD_DA_INVENCIBILIDAD, Fn.SALUD_DA_ZAPATILLAS, Fn.SALUD_DA_PLUMA]:
		for i in 10:
			_reset_jugador()
			_captura_avisos(fn, [], InputState.new(), func() -> int:
				if fn == Fn.SALUD_DA_INVENCIBILIDAD:
					PlayerHealth.give_invincibility(_p)
				elif fn == Fn.SALUD_DA_ZAPATILLAS:
					PlayerHealth.give_speed_shoes(_p)
				else:
					PlayerHealth.give_feather(_p)
				return 0
			)

	# respawn
	for i in 40:
		_reset_jugador()
		_p.dead = true
		_p.gone = true
		_p.hurt = true
		_p.drowning = true
		_p.fell_out = true
		_p.time_over = true
		_p.rings = 35
		_p.shield = _rng.randi_range(0, 4)
		_p.underwater = true
		_p.rolling = i % 2 == 0
		if _p.rolling:
			_p.set_roll_radii()
		_p.lives = 2
		var rx := _rng.randi_range(100, 500)
		var ry := _rng.randi_range(100, 400)
		_captura_avisos(Fn.SALUD_REAPARECE, [rx, ry], InputState.new(), func() -> int:
			PlayerHealth.respawn(_p, rx, ry)
			_marca("respawn")
			return 0
		)

	# consume_life, step_gone, needs_respawn
	for i in 80:
		_reset_jugador()
		_p.lives = [0, 1, 2, 3][_rng.randi_range(0, 3)]
		_captura_avisos(Fn.SALUD_GASTA_VIDA, [], InputState.new(), func() -> int:
			PlayerHealth.consume_life(_p)
			_marca("consume_life:" + str(_p.game_over))
			return 0
		)
	for i in 40:
		_reset_jugador()
		_p.restart_countdown = [0, 1, 2, C.RESTART_COUNTDOWN][_rng.randi_range(0, 3)]
		_captura_avisos(Fn.SALUD_PASO_FUERA, [], InputState.new(), func() -> int:
			PlayerHealth.step_gone(_p)
			return 0
		)
	for i in 100:
		_reset_jugador()
		_p.gone = _rng.randi_range(0, 1) == 1 if i >= 40 else true
		_p.game_over = _rng.randi_range(0, 1) == 1 if i >= 40 else false
		_p.restart_countdown = [0, 1][_rng.randi_range(0, 1)] if i >= 40 else 0
		_captura_avisos(Fn.SALUD_NECESITA_REAPARECER, [], InputState.new(), func() -> int:
			var r := PlayerHealth.needs_respawn(_p)
			_marca("needs_respawn:" + str(r))
			return int(r)
		)


func _volcar_super() -> void:
	for i in 120:
		_reset_jugador()
		_p.super_form.active = _rng.randi_range(0, 2) == 0
		_p.super_form.transform_ticks = [0, 0, 1, 20][_rng.randi_range(0, 3)]
		_p.super_allowed = _rng.randi_range(0, 2) != 0
		_p.rings = [0, C.SUPER_MIN_RINGS - 1, C.SUPER_MIN_RINGS, C.SUPER_MIN_RINGS + 10][_rng.randi_range(0, 3)]
		_p.jumping = _rng.randi_range(0, 3) != 0
		_p.grounded = _rng.randi_range(0, 3) == 0
		_p.ysp = [-C.SUPER_MAX_RISE_SPEED - 1, -C.SUPER_MAX_RISE_SPEED, -C.SUPER_MAX_RISE_SPEED + 1, 0, 256][_rng.randi_range(0, 4)]
		_p.hurt = _rng.randi_range(0, 9) == 0
		_p.dead = _rng.randi_range(0, 9) == 0
		_p.drowning = _rng.randi_range(0, 9) == 0
		_p.frozen = _rng.randi_range(0, 9) == 0
		_p.control_locked = _rng.randi_range(0, 9) == 0
		var inp := InputState.new()
		inp.super_pressed = _rng.randi_range(0, 3) != 0
		var fn: int = [Fn.SUPER_USA_BOTON, Fn.SUPER_INTENTA_INICIAR, Fn.SUPER_INTENTA_CANCELAR][_rng.randi_range(0, 2)]
		_captura_avisos(fn, [], inp, func() -> int:
			if fn == Fn.SUPER_USA_BOTON:
				_p.super_form.use_button(_p, inp)
			elif fn == Fn.SUPER_INTENTA_INICIAR:
				_p.super_form.try_start(_p, inp)
			else:
				_p.super_form.try_cancel(_p, inp)
			_marca("super_active:" + str(_p.super_form.active))
			return 0
		)

	# hold, spend, revert
	for i in 100:
		_reset_jugador()
		_p.super_form.transform_ticks = [0, 0, 1, 2, 10][_rng.randi_range(0, 4)]
		_captura_avisos(Fn.SUPER_SOSTIENE, [], InputState.new(), func() -> int:
			var r := _p.super_form.hold()
			_marca("super_hold:" + str(r))
			return int(r)
		)
	for i in 120:
		_reset_jugador()
		_p.super_form.active = _rng.randi_range(0, 1) == 1 if i >= 30 else true
		_p.super_form.ring_ticks = [1, 2, C.SUPER_RING_TICKS][_rng.randi_range(0, 2)]
		_p.rings = [0, 1, 2, 50][_rng.randi_range(0, 3)] if i >= 30 else 50
		_captura_avisos(Fn.SUPER_GASTA, [], InputState.new(), func() -> int:
			_p.super_form.spend(_p)
			_marca("super_spend:" + str(_p.super_form.active))
			return 0
		)
	for i in 40:
		_reset_jugador()
		_p.super_form.active = i % 2 == 0
		_p.super_form.transform_ticks = 5
		_p.super_form.ring_ticks = 12
		_captura_avisos(Fn.SUPER_REVIERTE, [], InputState.new(), func() -> int:
			_p.super_form.revert()
			return 0
		)


func _volcar_hielo() -> void:
	for i in 120:
		_reset_jugador()
		_p.invulnerable_time = [0, 1][_rng.randi_range(0, 1)] if i >= 20 else 0
		_p.facing_left = _rng.randi_range(0, 1) == 1
		_p.hurt = _rng.randi_range(0, 5) == 0 if i >= 20 else false
		_p.dead = _rng.randi_range(0, 5) == 0 if i >= 20 else false
		_captura_avisos(Fn.HIELO_CONGELA, [], InputState.new(), func() -> int:
			PlayerFreeze.freeze(_p)
			_marca("freeze:" + str(_p.ice_knocked))
			return 0
		)
	for i in 40:
		_reset_jugador()
		_p.facing_left = _rng.randi_range(0, 1) == 1
		_p.dead = _rng.randi_range(0, 4) == 0
		_p.hurt = _rng.randi_range(0, 4) == 0
		_captura_avisos(Fn.HIELO_RETROCESO, [], InputState.new(), func() -> int:
			PlayerFreeze.knock_back(_p)
			return 0
		)
	for i in 40:
		_reset_jugador()
		_p.frozen = i % 2 == 0
		_captura_avisos(Fn.HIELO_DESCONGELA, [], InputState.new(), func() -> int:
			PlayerFreeze.thaw(_p)
			return 0
		)


func _volcar_tabla() -> void:
	for i in 40:
		_reset_jugador()
		_tabla.riding = true
		_tabla.fell = true
		_tabla.dropped = true
		_tabla.trick_ticks = 12
		_captura_avisos(Fn.TABLA_REINICIA, [], InputState.new(), func() -> int:
			_tabla.reset()
			_avisos.clear()
			return 0
		)
	for i in 50:
		_reset_jugador()
		_p.grounded = _rng.randi_range(0, 1) == 1
		_p.rolling = _rng.randi_range(0, 1) == 1
		if _p.rolling:
			_p.set_roll_radii()
		_p.spindash = true
		_p.ducking = true
		_p.skidding = true
		_p.facing_left = true
		_p.x_sub = _rng.randi_range(64, _mapa.width_px - 64) << C.SUBPIXEL_SHIFT
		_p.y_sub = _rng.randi_range(64, maxi(128, _mapa.height_px - 64)) << C.SUBPIXEL_SHIFT
		_captura_avisos(Fn.TABLA_MONTA, [], InputState.new(), func() -> int:
			_tabla.mount(_p)
			_marca("board_mount")
			return 0
		)
	for i in 40:
		_reset_jugador()
		var inp := _entrada_azar()
		_captura_avisos(Fn.TABLA_FILTRA, [], inp, func() -> int:
			var f := _tabla.filter(inp)
			return _bits_entrada(f)
		)
	for i in 60:
		_reset_jugador()
		_p.grounded = i % 2 == 0
		_p.gsp = _rng.randi_range(-2000, 4000)
		_p.xsp = _rng.randi_range(-2000, 4000)
		_p.ground_angle = [0, 1, 16, 64, 128, 200, 255][_rng.randi_range(0, 6)]
		_captura_avisos(Fn.TABLA_VELOCIDAD, [], InputState.new(), func() -> int:
			return PlayerBoard.speed_of(_p)
		)
		var val := _rng.randi_range(-1000, 3000)
		_captura_avisos(Fn.TABLA_PON_VELOCIDAD, [val], InputState.new(), func() -> int:
			PlayerBoard.set_speed(_p, val)
			return 0
		)
		_captura_avisos(Fn.TABLA_GRADOS_PENDIENTE, [], InputState.new(), func() -> int:
			return PlayerBoard.slope_degrees(_p)
		)
	# ride (fronteras exactas de velocidad y pendiente)
	for i in 120:
		_reset_jugador()
		_p.grounded = _rng.randi_range(0, 2) != 0
		var v: int = [
			0, C.PP_SNOW_MIN_SPEED - 1, C.PP_SNOW_MIN_SPEED, C.PP_SNOW_MIN_SPEED + 1,
			C.PP_SNOW_MAX_SPEED - 1, C.PP_SNOW_MAX_SPEED, C.PP_SNOW_MAX_SPEED + 1,
		][_rng.randi_range(0, 6)]
		_p.gsp = v
		_p.xsp = v
		_p.ground_angle = [0, 1, 10, 40, 64, 128, 192, 240, 255][_rng.randi_range(0, 8)]
		_captura_avisos(Fn.TABLA_CONDUCE, [], InputState.new(), func() -> int:
			_tabla.ride(_p)
			_marca("board_ride")
			return 0
		)
	# start_trick
	for i in 120:
		_reset_jugador()
		_tabla.riding = _rng.randi_range(0, 3) != 0 if i >= 40 else false
		_tabla.trick_ticks = [0, 0, 1, 5][_rng.randi_range(0, 3)]
		_p.grounded = _rng.randi_range(0, 1) == 1
		var v: int = [C.PP_SNOW_TRICK_MIN_SPEED - 1, C.PP_SNOW_TRICK_MIN_SPEED, C.PP_SNOW_TRICK_MIN_SPEED + 1, 2000][_rng.randi_range(0, 3)]
		_p.gsp = v
		_p.xsp = v
		_captura_avisos(Fn.TABLA_INICIA_TRUCO, [], InputState.new(), func() -> int:
			_tabla.start_trick(_p)
			_marca("board_trick:" + str(_tabla.trick_ticks > 0))
			return 0
		)
	# fall
	for i in 140:
		_reset_jugador()
		_tabla.riding = _rng.randi_range(0, 3) != 0 if i >= 20 else true
		_p.dead = _rng.randi_range(0, 4) == 0 if i >= 20 else false
		_p.grounded = _rng.randi_range(0, 1) == 1
		var v: int = [-100, 0, 1, 1000][_rng.randi_range(0, 3)] if i >= 20 else 1000
		_p.gsp = v
		_p.xsp = v
		_captura_avisos(Fn.TABLA_CAE, [], InputState.new(), func() -> int:
			var r := _tabla.fall(_p, TABLA_MUESTRA)
			_marca("board_fall:" + str(r))
			return int(r)
		)
	# trick_ticks en update_pose
	for i in 60:
		_reset_jugador()
		_tabla.riding = _rng.randi_range(0, 3) != 0
		_tabla.trick_ticks = [0, 1, 2, 15][_rng.randi_range(0, 3)]
		_p.grounded = _rng.randi_range(0, 1) == 1
		_p.ysp = [-100, 0, 100][_rng.randi_range(0, 2)]
		_captura_avisos(Fn.TABLA_AVANZA_TRUCO, [], InputState.new(), func() -> int:
			_tabla.update_pose(_p)
			return 0
		)


func _volcar_agua() -> void:
	# water
	for i in 120:
		_reset_jugador()
		var hay_agua := _rng.randi_range(0, 5) != 0
		if hay_agua:
			_agua.level_y = 250
			_p.water_level = _agua
		_p.underwater = _rng.randi_range(0, 1) == 1
		_p.y_sub = (250 + [-1, 0, 1, -20, 20][_rng.randi_range(0, 4)]) << C.SUBPIXEL_SHIFT
		_p.xsp = [-512, 0, 512][_rng.randi_range(0, 2)]
		_p.ysp = [-C.UW_EXIT_YSP_CAP, -1024, -1, 0, 1, 1024][_rng.randi_range(0, 5)]
		_p.shield = _rng.randi_range(0, 4)
		_p.facing_left = _rng.randi_range(0, 1) == 1
		_captura_avisos(Fn.AGUA_ACTUALIZA, [], InputState.new(), func() -> int:
			PlayerWater.water(_p)
			_marca("water:" + str(_p.underwater))
			return 0
		)
	# air_countdown (fronteras de aviso, números, ahogo y burbuja)
	for i in 140:
		_reset_jugador()
		_p.underwater = _rng.randi_range(0, 5) != 0
		_p.dead = _rng.randi_range(0, 7) == 0
		_p.shield = PlayerHealth.SHIELD_AQUA if _rng.randi_range(0, 5) == 0 else _rng.randi_range(0, 3)
		_p._drown_timer = [0, 0, 0, 1, 2, 30][_rng.randi_range(0, 5)]
		if _p._drown_timer != 0:
			_p.drowning = true
		_p._air_timer = [0, 1, -1][_rng.randi_range(0, 2)]
		_p._air_number_timer = [0, 1][_rng.randi_range(0, 1)]
		_p.air_left = [
			0, 1, 2, 11, C.AIR_COUNTDOWN_START, C.AIR_COUNTDOWN_START + 1,
			C.AIR_WARNING_3, C.AIR_WARNING_2, C.AIR_WARNING_1, C.AIR_START,
		][_rng.randi_range(0, 9)]
		_captura_avisos(Fn.AGUA_CUENTA_AIRE, [], InputState.new(), func() -> int:
			PlayerWater.air_countdown(_p)
			_marca("air_countdown:" + str(_p.drowning))
			return 0
		)
	# drown
	for i in 35:
		_reset_jugador()
		_p.underwater = true
		_p.pushing = true
		_p.jumping = true
		_p.rolljumping = true
		_p.grounded = true
		_p.xsp = 300
		_p.ysp = -200
		_p.gsp = 300
		_captura_avisos(Fn.AGUA_AHOGA, [], InputState.new(), func() -> int:
			PlayerWater.drown(_p)
			return 0
		)
	# can_breathe
	for i in 120:
		_reset_jugador()
		_p.dead = _rng.randi_range(0, 3) == 0 if i >= 40 else false
		_p.drowning = _rng.randi_range(0, 3) == 0 if i >= 40 else false
		_p.hurt = _rng.randi_range(0, 3) == 0 if i >= 40 else false
		_p.frozen = _rng.randi_range(0, 3) == 0 if i >= 40 else false
		_p.shield = (PlayerHealth.SHIELD_AQUA if _rng.randi_range(0, 2) == 0 else 0) if i >= 40 else 0
		_captura_avisos(Fn.AGUA_PUEDE_RESPIRAR, [], InputState.new(), func() -> int:
			var r := PlayerWater.can_breathe(_p)
			_marca("can_breathe:" + str(r))
			return int(r)
		)
	# breathe
	for i in 40:
		_reset_jugador()
		_p.underwater = true
		_p.rolling = i % 2 == 0
		if _p.rolling:
			_p.set_roll_radii()
		_p.jumping = true
		_p.spindash = true
		_p.on_object = true
		_p.xsp = [-1024, -1, 0, 1, 1024][_rng.randi_range(0, 4)]
		_p.air_left = 3
		_captura_avisos(Fn.AGUA_RESPIRA, [], InputState.new(), func() -> int:
			PlayerWater.breathe(_p)
			return 0
		)


func _volcar_mirada() -> void:
	for i in 40:
		_reset_jugador()
		_p.x_sub = _rng.randi_range(10, 900) << C.SUBPIXEL_SHIFT
		_p.y_sub = _rng.randi_range(10, 600) << C.SUBPIXEL_SHIFT
		_p.horiz_scroll_delay = 16
		_captura_avisos(Fn.MIRADA_REINICIA_REGISTRO, [], InputState.new(), func() -> int:
			PlayerLook.reset_pos_record(_p)
			return 0
		)
	# record_pos + recorded_x (con vuelta completa)
	_reset_jugador()
	PlayerLook.reset_pos_record(_p)
	for i in 80:
		_p.x_sub = (100 + i * 7) << C.SUBPIXEL_SHIFT
		_p.y_sub = (200 + i * 3) << C.SUBPIXEL_SHIFT
		_captura_avisos(Fn.MIRADA_REGISTRA, [], InputState.new(), func() -> int:
			PlayerLook.record_pos(_p)
			return 0
		)
		var back: int = [0, 1, 16, 63][_rng.randi_range(0, 3)]
		_captura_avisos(Fn.MIRADA_X_REGISTRADA, [back], InputState.new(), func() -> int:
			return PlayerLook.recorded_x(_p, back)
		)
	# reset_scr_part2, reset_scr, lookup
	for i in 120:
		_reset_jugador()
		_p.look_moves_camera = _rng.randi_range(0, 5) != 0
		_p.look_delay_counter = [0, C.LOOK_DELAY_FRAMES - 1, C.LOOK_DELAY_FRAMES, C.LOOK_DELAY_FRAMES + 1][_rng.randi_range(0, 3)]
		_p.camera_bias_offset = [
			C.LOOK_DOWN_MIN_OFFSET, C.LOOK_DOWN_MIN_OFFSET + 2, -2, 0, 2,
			C.LOOK_UP_MAX_OFFSET - 2, C.LOOK_UP_MAX_OFFSET,
		][_rng.randi_range(0, 6)]
		var inp := InputState.new()
		inp.up = _rng.randi_range(0, 2) == 0
		inp.down = _rng.randi_range(0, 2) == 0
		var fn: int = [Fn.MIRADA_VUELVE, Fn.MIRADA_RESET, Fn.MIRADA_MIRA][_rng.randi_range(0, 2)]
		_captura_avisos(fn, [], inp, func() -> int:
			if fn == Fn.MIRADA_VUELVE:
				PlayerLook.reset_scr_part2(_p)
			elif fn == Fn.MIRADA_RESET:
				PlayerLook.reset_scr(_p)
			else:
				PlayerLook.lookup(_p, inp)
				_marca("lookup")
			return 0
		)


func _volcar_rampas() -> void:
	# ramp_place
	for i in 160:
		_reset_jugador()
		var ridx := _rng.randi_range(0, _rampas.size() - 1)
		var r := _rampas[ridx]
		_p.ramp = r
		var max_len := r.horizontal_length() if r.is_horizontal_corkscrew() else r.length()
		_p.ramp_pos = [-100, 0, max_len / 2, max_len, max_len + 100][_rng.randi_range(0, 4)]
		_p.gsp = _rng.randi_range(-1500, 3000)
		_captura_avisos(Fn.RAMPA_COLOCA, [], InputState.new(), func() -> int:
			PlayerRamps.ramp_place(_p)
			_marca("ramp_place:" + str(ridx))
			return 0
		)

	# try_ramp (se pasa resultado de la consulta como args [indice, pos])
	for i in 100:
		_reset_jugador()
		_p.on_object = _rng.randi_range(0, 4) == 0
		var entra := _rng.randi_range(0, 3) != 0
		var ridx := _rng.randi_range(0, _rampas.size() - 1) if entra else -1
		var rpos := 500 if entra else 0
		_p.gsp = [0, C.SLOPE_REPEL_MIN_SPEED - 1, C.SLOPE_REPEL_MIN_SPEED, 1500, 2500][_rng.randi_range(0, 4)]
		_p.move_lock = [0, 1, 5][_rng.randi_range(0, 2)]
		if entra:
			_p.ramp_query = func(_pl: Player) -> Array: return [_rampas[ridx], rpos]
		else:
			_p.ramp_query = func(_pl: Player) -> Array: return []
		_captura_avisos(Fn.RAMPA_INTENTA, [ridx, rpos], InputState.new(), func() -> int:
			var r := PlayerRamps.try_ramp(_p)
			_marca("try_ramp:" + str(r))
			return int(r)
		)

	# ramp_step: función a función y recorridos sobre sacacorchos y rampas encadenadas
	for i in 120:
		_reset_jugador()
		var ridx := _rng.randi_range(0, _rampas.size() - 1)
		var r := _rampas[ridx]
		_p.ramp = r
		var max_len := r.horizontal_length() if r.is_horizontal_corkscrew() else r.length()
		_p.ramp_pos = [0, 100, max_len / 2, max_len - 100, max_len][_rng.randi_range(0, 4)]
		_p.gsp = [
			-2000, -C.CORKSCREW_MIN_SPEED, 0, C.SLOPE_REPEL_MIN_SPEED - 1,
			C.CORKSCREW_MIN_SPEED, C.RAMP_LONG_MIN_SPEED - 1, C.RAMP_LONG_MIN_SPEED, 2500,
		][_rng.randi_range(0, 7)]
		_p.rolling = _rng.randi_range(0, 1) == 1
		if _p.rolling:
			_p.set_roll_radii()
		_p.move_lock = [0, 1, 5][_rng.randi_range(0, 2)]
		var inp := _entrada_azar()
		_captura_avisos(Fn.RAMPA_PASO, [], inp, func() -> int:
			PlayerRamps.ramp_step(_p, inp)
			_marca("ramp_step:" + str(_p.ramp != null))
			return 0
		)


## ramp_step que acaba justo antes, en y justo después de cada extremo de la
## rampa. Devuelve el azar a como estaba: no cambia los casos de los demás.
func _volcar_rampas_bordes() -> void:
	var azar := _rng.state
	var quieto := InputState.new()
	for r: CorkscrewRamp in _rampas:
		var max_len := r.horizontal_length() if r.is_horizontal_corkscrew() else r.length()
		for sentido: int in [1, -1]:
			# Cuánto avanza de verdad en un tick, ya con pendiente y fricción.
			var medio := max_len / 2
			_pon_en_rampa(r, medio, sentido * 0xA00)
			PlayerRamps.ramp_step(_p, quieto)
			var avance := _p.ramp_pos - medio
			var extremo := max_len if sentido > 0 else 0
			for margen: int in [-1, 0, 1]:
				_pon_en_rampa(r, extremo + margen - avance, sentido * 0xA00)
				_captura_avisos(Fn.RAMPA_PASO, [], quieto, func() -> int:
					PlayerRamps.ramp_step(_p, quieto)
					_marca("ramp_step:" + str(_p.ramp != null))
					return 0
				)
	_rng.state = azar


func _pon_en_rampa(r: CorkscrewRamp, pos: int, gsp: int) -> void:
	_reset_jugador()
	_p.ramp = r
	_p.ramp_pos = pos
	_p.gsp = gsp


func _volcar_barra() -> void:
	for i in 80:
		_reset_jugador()
		_p.rolling = i % 2 == 0
		if _p.rolling:
			_p.set_roll_radii()
		_p.grounded = true
		_p.on_object = true
		_p.spindash = true
		_p.xsp = 500
		_p.ysp = -300
		_p.gsp = 500
		if i % 2 == 0:
			_captura_avisos(Fn.BARRA_AGARRA_RUEDA, [1, i % 4], InputState.new(), func() -> int:
				PlayerHang.grab_hang(_p, _wheel_dummy, i % 4)
				_marca("grab_hang")
				return 0
			)
		else:
			_captura_avisos(Fn.BARRA_AGARRA, [1], InputState.new(), func() -> int:
				PlayerHang.grab_bar(_p, _bar_dummy)
				_marca("grab_bar")
				return 0
			)
	for i in 30:
		_reset_jugador()
		_p.hang_wheel = _wheel_dummy
		_p.hang_arm = 2
		_p.hang_bar = _bar_dummy
		_captura_avisos(Fn.BARRA_SUELTA, [], InputState.new(), func() -> int:
			PlayerHang.release_hang(_p)
			return 0
		)
	for i in 80:
		_reset_jugador()
		_p.hang_bar = _bar_dummy
		_p.underwater = _rng.randi_range(0, 1) == 1
		var inp := InputState.new()
		inp.left = _rng.randi_range(0, 1) == 1
		inp.right = _rng.randi_range(0, 1) == 1
		inp.jump_pressed = _rng.randi_range(0, 1) == 1
		_captura_avisos(Fn.BARRA_PASO, [], inp, func() -> int:
			PlayerHang.hang_step(_p, inp)
			_marca("hang_step:" + str(inp.jump_pressed))
			return 0
		)


func _comprueba_ramas() -> bool:
	var bien := true
	var claves := _ramas.keys()
	claves.sort()
	for k: String in claves:
		var c := int(_ramas[k])
		print("rama ", k, "=", c)
		if c < MINIMO_RAMA:
			push_error("rama por debajo de %d: %s=%d" % [MINIMO_RAMA, k, c])
			bien = false
	return bien
