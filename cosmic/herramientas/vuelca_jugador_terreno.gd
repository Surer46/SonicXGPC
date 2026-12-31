extends SceneTree
# Vuelca lo que hace el jugador sobre el terreno en GDScript (player/terrain/ y
# PlayerGround.traction) sobre los mapas del juego.
# godot --headless --path SXGPC/port --script <este> -- <carpeta de salida>
# Formato (enteros de 32 bits): ancho, alto, celdas de paleta, casos; paleta
# (34 por celda); capas A y B; y por caso: función, 5 argumentos, estado de
# entrada (24), estado de salida (24) y 3 valores devueltos.
const C := preload("res://engine/physics_constants.gd")
const SEMILLA := 20261230
const CASOS := 21000 # por acto
const CUOTA_RARA := 60 # casos "true" que se buscan, por acto y función rara
const INTENTOS := 300
const MINIMO_RARO := 200 # de cada resultado, sumando los actos
const MAPAS := {"ff1": "final_fall/collision/act1", "ff2": "final_fall/collision/act2",
	"pp1": "peak_panic/collision/act1", "pp2": "peak_panic/collision/act2",
	"ww1": "wood_works/collision/act1", "ww2": "wood_works/collision/act2"}
# Nombre y peso de cada función. El orden es el de prueba_jugador_terreno.cpp.
const FUNCIONES := [
	["check_floor", 2], ["check_ceiling", 2], ["check_right_ceiling_dist", 2], ["check_left_ceiling_dist", 2],
	["check_right_wall_dist", 1], ["check_left_wall_dist", 1], ["sense_floor", 2], ["sense_ceiling", 2],
	["sense_right_wall", 2], ["sense_left_wall", 2], ["find_floor", 3], ["nearest", 2],
	["runnable", 6], ["is_steep", 1], ["_cast", 2], ["update_balance", 5],
	["_probe_floor", 1], ["center_in_solid", 1], ["solid_at", 2], ["can_stand", 4],
	["push_down", 4], ["keep_center_out", 5], ["push_off_wall_ledge", 6], ["_wall_dist_at", 1],
	["wall_dist", 2], ["check_walls_on_ground", 14], ["_floor_reaches_push_sensor", 5], ["_hit_wall", 1],
	["_calc_room_in_front", 4], ["_push_sensor_point", 1], ["wall_room", 3], ["round_quadrant", 1],
	["angle_pos", 14], ["_try_other_quadrant", 3], ["_angle_pos_in", 5], ["_sonic_angle", 4],
	["_angle_gap", 1], ["calc_room_over_head", 3], ["PlayerTerrain.check_floor", 1], ["sbyte", 1],
	["traction", 2], ["keep_on_track", 8], ["curves_ahead", 6], ["curves_to_floor", 6],
	["_walk_to_floor_curve", 3], ["_step_count", 1], ["_count_steps", 1], ["_walk_fine_inward", 3],
	["_walk", 3], ["_set_speed", 2], ["_is_inward", 1], ["_ends_steep", 1],
]
const RARAS := ["runnable", "push_off_wall_ledge", "keep_on_track", "curves_ahead", "curves_to_floor"]

var _azar := RandomNumberGenerator.new()
var _p: Player
var _mapa: LevelCollisionMap
var _personajes: Array[CharacterMoves] = []
var _llenas: Array[PackedInt32Array] = []
var _curvas: Array[PackedInt32Array] = []
var _jinete := PackedInt32Array() # estado de un recorrido jugando
var _jinete_ticks := 0
var _resultados := {} # función -> resultado -> casos


func _initialize() -> void:
	# Lo que se vuelca es el GDScript: con la librería puesta se compararía el
	# C++ consigo mismo.
	CosmicLink.enabled = false
	if LevelCollisionMap.create(1, 1).native_terrain() != null:
		push_error("la librería sigue encendida")
		quit(1)
		return
	_azar.seed = SEMILLA
	_p = Player.new()
	_personajes = [CharacterFactory.create(C.CHARACTER_SONIC), CharacterFactory.create(C.CHARACTER_TAILS)]
	var turno := PackedInt32Array()
	for f in FUNCIONES.size():
		for i in int(FUNCIONES[f][1]):
			turno.append(f)
	for nombre: String in MAPAS:
		_vuelca_acto(nombre, turno)
	_p.free()
	quit(0 if _informa() else 1)


func _vuelca_acto(nombre: String, turno: PackedInt32Array) -> void:
	_mapa = LevelCollisionMap.load_json("res://assets/%s.json" % MAPAS[nombre])
	_p.collision_map = _mapa
	_prepara_celdas()
	_jinete = PackedInt32Array()
	var d := PackedInt32Array([_mapa.width_cells, _mapa.height_cells, _mapa.tiles.size(), CASOS])
	for t in _mapa.tiles:
		d.append_array(t.heights)
		d.append_array(t.widths)
		d.append(t.angle)
		d.append(t.solidity)
	d.append_array(_mapa.cells_a)
	d.append_array(_mapa.cells_b)
	var cuota := {}
	for n in CASOS:
		var f := turno[n % turno.size()]
		var fun: String = FUNCIONES[f][0]
		var rara := RARAS.has(fun) and int(cuota.get(fun, 0)) < CUOTA_RARA
		var entrada: PackedInt32Array
		var a: PackedInt32Array
		var r: PackedInt32Array
		for intento in (INTENTOS if rara else 1):
			_prepara_estado(fun)
			a = _argumentos(fun)
			entrada = _lee_estado()
			r = _llama(fun, a)
			if rara and r[0] == 1:
				cuota[fun] = int(cuota.get(fun, 0)) + 1
				break
		var salida := _lee_estado()
		_cuenta(fun, a, r, entrada, salida)
		d.append(f)
		d.append_array(a)
		d.append_array(entrada)
		d.append_array(salida)
		d.append_array(r)
	var archivo := FileAccess.open(OS.get_cmdline_user_args()[0].path_join("jugador_%s.bin" % nombre), FileAccess.WRITE)
	if archivo == null:
		push_error("no se puede escribir el volcado")
		quit(1)
		return
	archivo.store_buffer(d.to_byte_array())
	archivo.close()
	print(nombre, " casos=", CASOS)


func _prepara_celdas() -> void:
	_llenas = [PackedInt32Array(), PackedInt32Array()]
	_curvas = [PackedInt32Array(), PackedInt32Array()]
	for capa in 2:
		var celdas := _mapa.cells_a if capa == 0 else _mapa.cells_b
		for i in celdas.size():
			if celdas[i] == -1 or not _es_de_superficie(celdas, i):
				continue
			_llenas[capa].append(i)
			var angulo: int = _mapa.tiles[celdas[i]].angle
			if angulo != C.FLAGGED_ANGLE and angulo % 64 != 0:
				_curvas[capa].append(i)


## Las celdas del interior del terreno no sirven: el jugador quedaría enterrado.
func _es_de_superficie(celdas: PackedInt32Array, i: int) -> bool:
	for h: int in _mapa.tiles[celdas[i]].heights:
		if h != 16:
			return true
	var w := _mapa.width_cells
	for vecina: int in [i - 1, i + 1, i - w, i + w]:
		if vecina >= 0 and vecina < celdas.size() and celdas[vecina] == -1:
			return true
	return false


# --- Estado ---------------------------------------------------------------------

func _lee_estado() -> PackedInt32Array:
	var p := _p
	return PackedInt32Array([p.x_sub, p.y_sub, p.xsp, p.ysp, p.gsp, p.ground_angle,
		int(p.grounded), int(p.pushing), int(p.rolling), int(p.on_object), p.collision_layer_index,
		p.width_radius, p.height_radius, p.character.width_radius, p.character.height_radius, p.stand_rise(),
		p._angle_slots[0], p._angle_slots[1], p._sensors.crossed_angles[0], p._sensors.crossed_angles[1],
		p.move_lock, int(p.spindash), int(p.drowning), p.balance])


func _pon_estado(e: PackedInt32Array) -> void:
	var p := _p
	p.rolling = false
	p.character = _personajes[0] if e[14] == _personajes[0].height_radius else _personajes[1]
	p.x_sub = e[0]
	p.y_sub = e[1]
	p.xsp = e[2]
	p.ysp = e[3]
	p.gsp = e[4]
	p.ground_angle = e[5]
	p.grounded = e[6] == 1
	p.pushing = e[7] == 1
	p.rolling = e[8] == 1
	p.on_object = e[9] == 1
	p.collision_layer_index = e[10]
	p.width_radius = e[11]
	p.height_radius = e[12]
	p._angle_slots[0] = e[16]
	p._angle_slots[1] = e[17]
	p._sensors.crossed_angles[0] = e[18]
	p._sensors.crossed_angles[1] = e[19]
	p.move_lock = e[20]
	p.spindash = e[21] == 1
	p.drowning = e[22] == 1
	p.balance = e[23]


func _prob(x: float) -> bool:
	return _azar.randf() < x


func _rango(a: int, b: int) -> int:
	return _azar.randi_range(a, b)


## Ángulo cualquiera, con preferencia por los que se dan en esa celda.
func _angulo_al_azar(angulo_celda: int) -> int:
	var r := _azar.randf()
	if r < 0.45 and angulo_celda != C.FLAGGED_ANGLE:
		return (angulo_celda + (_rango(-12, 12) if _prob(0.5) else 0)) & 0xFF
	if r < 0.65:
		return (_rango(0, 3) * 64 + (_rango(-6, 6) if _prob(0.4) else 0)) & 0xFF
	if r < 0.72:
		return _rango(0, 3) * 64 + 32
	return _rango(0, 255)


func _ranura_al_azar(angulo_celda: int) -> int:
	match _rango(0, 3):
		0: return 0
		1: return C.FLAGGED_ANGLE
		2: return angulo_celda
	return _rango(0, 255)


## [capa, x, y, ángulo de la celda] de un píxel en una celda llena o curva.
func _punto_del_terreno() -> Array:
	var capa := _rango(0, 1)
	if _llenas[capa].is_empty():
		capa = 1 - capa
	var lista := _curvas[capa] if _prob(0.45) and not _curvas[capa].is_empty() else _llenas[capa]
	var i := lista[_azar.randi() % lista.size()]
	var celda: int = (_mapa.cells_a if capa == 0 else _mapa.cells_b)[i]
	return [capa, (i % _mapa.width_cells) * 16 + _rango(0, 15), (i / _mapa.width_cells) * 16 + _rango(0, 15), _mapa.tiles[celda].angle]


## Deja el cuerpo pegado a una superficie (o cerca), con todo lo demás al azar.
func _estado_al_azar() -> void:
	var p := _p
	var punto := _punto_del_terreno()
	var personaje := _personajes[_rango(0, 1)]
	p.rolling = false
	p.character = personaje
	var talla := _azar.randf()
	if talla < 0.3:
		p.set_roll_radii()
	elif talla < 0.4:
		p.width_radius = C.GLIDE_WIDTH_RADIUS
		p.height_radius = C.GLIDE_HEIGHT_RADIUS
	p.collision_layer_index = punto[0]
	var angulo := _angulo_al_azar(punto[3])
	var lejos := p.height_radius + (_rango(-6, 6) if _prob(0.8) else _rango(-20, 30))
	p.x_sub = ((int(punto[1]) + ((MdTrig.sin_md(angulo) * lejos) >> 8)) << 8) + _rango(0, 255)
	p.y_sub = ((int(punto[2]) - ((MdTrig.cos_md(angulo) * lejos) >> 8)) << 8) + _rango(0, 255)
	p.ground_angle = angulo
	var r := _azar.randf()
	p.gsp = 0 if r < 0.08 else (_rango(-1536, 1536) if r < 0.45 else _rango(-8192, 8192))
	if _prob(0.7):
		PlayerGround.traction(p)
	else:
		p.xsp = _rango(-8192, 8192)
		p.ysp = _rango(-8192, 8192)
	p.grounded = _prob(0.85)
	p.pushing = _prob(0.1)
	p.rolling = _prob(0.3)
	p.on_object = _prob(0.04)
	p._angle_slots[0] = _ranura_al_azar(punto[3])
	p._angle_slots[1] = _ranura_al_azar(punto[3])
	for i in 2:
		p._sensors.crossed_angles[i] = C.FLAGGED_ANGLE if _prob(0.7) else _rango(0, 255)
	p.move_lock = _rango(1, 30) if _prob(0.08) else 0
	p.spindash = _prob(0.03)
	p.drowning = _prob(0.03)
	p.balance = _rango(-1, 1)


## Un estado que se da jugando: se deja caer al jugador y avanza con AnglePos y
## la tracción. Cada llamada avanza un tick del mismo recorrido.
func _estado_jugando() -> void:
	var p := _p
	if not _jinete.is_empty() and _jinete_ticks < 90:
		_pon_estado(_jinete)
		_jinete_ticks += 1
	else:
		_estado_al_azar()
		var punto := _punto_del_terreno()
		p.collision_layer_index = punto[0]
		p.set_pixel_position(punto[1], int(punto[2]) - _rango(20, 90))
		p.ground_angle = 0
		p.on_object = false
		p.grounded = false
		p.xsp = 0
		p.ysp = 0
		for tick in 40:
			p.ysp += 56
			p.y_sub += p.ysp
			var suelo := PlayerTerrain.check_floor(p)
			if suelo.x < 0:
				p.y_sub += suelo.x << 8
				p.ground_angle = suelo.z
				p.grounded = true
				break
		p.gsp = _rango(-6144, 6144)
		_jinete_ticks = 0
	PlayerGround.traction(p)
	p.x_sub += p.xsp
	p.y_sub += p.ysp
	PlayerTerrain.angle_pos(p)
	PlayerTerrain.check_walls_on_ground(p)
	_jinete = _lee_estado() if p.grounded else PackedInt32Array()


func _prepara_estado(fun: String) -> void:
	var p := _p
	if _prob(0.35):
		_estado_jugando()
	else:
		_estado_al_azar()
		if _prob(0.3):
			PlayerTerrain.angle_pos(p)
	# Lo que necesita cada función para no salir siempre por la primera condición.
	if fun == "update_balance" and _prob(0.95):
		p.grounded = true
		p.rolling = false
		p.spindash = false
		p.drowning = false
		p.move_lock = 0
		p.gsp = 0
		p.ground_angle = _rango(-20, 20) & 0xFF
		var suelo := PlayerTerrain.check_floor(p)
		if absi(suelo.x) < 32:
			p.y_sub += suelo.x << 8
		# Fuera del borde: el centro se corre hacia un lado.
		if _prob(0.5):
			p.x_sub += _rango(-16, 16) << 8
	elif fun in ["check_walls_on_ground", "_floor_reaches_push_sensor", "_calc_room_in_front"]:
		if _prob(0.6):
			p.ground_angle = _rango(-48, 48) & 0xFF
			if _prob(0.5):
				PlayerGround.traction(p)
	elif fun == "_try_other_quadrant" or (fun == "angle_pos" and _prob(0.15)):
		p.ground_angle = _rango(0, 3) * 64 + 32
		p.on_object = false


# --- Llamadas -------------------------------------------------------------------

func _argumentos(fun: String) -> PackedInt32Array:
	var p := _p
	var a := PackedInt32Array([0, 0, 0, 0, 0])
	var px := p.pixel_x()
	var py := p.pixel_y()
	var cerca_x := px + _rango(-24, 24)
	var cerca_y := py + _rango(-24, 24)
	match fun:
		"check_floor", "check_ceiling", "check_right_ceiling_dist", "check_left_ceiling_dist":
			a = PackedInt32Array([px + _rango(-4, 4), py + _rango(-4, 4), p.width_radius, p.height_radius, 0])
		"check_right_wall_dist", "check_left_wall_dist", "solid_at":
			a[0] = cerca_x
			a[1] = cerca_y
		"sense_floor", "sense_ceiling", "sense_right_wall", "sense_left_wall":
			a = PackedInt32Array([cerca_x, cerca_y, _rango(0, 1), _rango(0, 1), 0])
		"find_floor": # a lo largo, a través, opciones, ranura
			var op := _rango(0, 15)
			a = PackedInt32Array([cerca_y if op & 1 else cerca_x, cerca_x if op & 1 else cerca_y, op, _rango(0, 1), 0])
		"nearest":
			a = PackedInt32Array([_rango(-20, 20), _rango(-20, 20), _rango(0, 3) * 64, 0, 0])
		"runnable", "is_steep", "calc_room_over_head":
			a[0] = p.ground_angle if _prob(0.5) else _angulo_al_azar(C.FLAGGED_ANGLE)
		"_cast": # cx, cy, ángulo, s, alcance
			a = PackedInt32Array([cerca_x, cerca_y, _angulo_al_azar(p.ground_angle), _rango(-32, 32), _rango(20, 45)])
		"_probe_floor":
			a[0] = py + p.height_radius + _rango(-8, 8)
			a[1] = cerca_x
		"push_down":
			a[0] = _rango(-3, 24)
		"keep_center_out":
			var lejos := 40 if _prob(0.8) else 4
			a[0] = p.x_sub + _rango(-lejos, lejos) * 256 + _rango(0, 255)
			a[1] = p.y_sub + _rango(-lejos, lejos) * 256 + _rango(0, 255)
		"_wall_dist_at":
			a[0] = 1 if _prob(0.5) else -1
			a[1] = cerca_y
		"wall_dist", "wall_room":
			a[0] = 1 if _prob(0.5) else -1
		"_floor_reaches_push_sensor":
			var lado := 1 if _prob(0.5) else -1
			a[0] = px + lado * _rango(0, 16)
			a[1] = py + p.height_radius + _rango(-24, 4)
		"_calc_room_in_front":
			var giro := 192 if p.gsp > 0 else 64
			a[0] = ((p.ground_angle + giro) & 0xFF) if _prob(0.6) else _angulo_al_azar(p.ground_angle)
			a[1] = _rango(0, 1)
		"_push_sensor_point":
			a = PackedInt32Array([_rango(0, 255), p.x_sub, p.y_sub, 0, 0])
		"round_quadrant":
			a[0] = _rango(0, 255)
		"_try_other_quadrant":
			a[0] = p.ground_angle
			a[1] = PlayerTerrain.round_quadrant(p.ground_angle)
		"_angle_pos_in":
			a[0] = PlayerTerrain.round_quadrant(p.ground_angle) if _prob(0.7) else _rango(0, 3) * 64
		"_sonic_angle":
			a[0] = _rango(-16, 16)
			a[1] = _rango(-16, 16)
			if _prob(0.4):
				p._angle_slots[_rango(0, 1)] = C.FLAGGED_ANGLE
		"_angle_gap", "sbyte":
			a[0] = _rango(-512, 512)
		"keep_on_track":
			# Sale de este estado; el cuerpo queda como tras el paso normal.
			p.gsp = _rango(600, 8192) * (1 if _prob(0.5) else -1)
			a = PackedInt32Array([p.x_sub, p.y_sub, p.ground_angle, p.gsp, 0])
			p.grounded = true
			PlayerGround.traction(p)
			p.x_sub += p.xsp
			p.y_sub += p.ysp
			PlayerTerrain.angle_pos(p)
		"curves_ahead":
			if _prob(0.8):
				p.gsp = _rango(600, 8192) * (1 if _prob(0.5) else -1)
				p.on_object = false
		"curves_to_floor":
			var gsp := _rango(300, 8192) * (1 if _prob(0.5) else -1)
			a = PackedInt32Array([p.x_sub, p.y_sub, p.ground_angle, gsp, py + _rango(0, 160)])
		"_walk_to_floor_curve": # pasos, máximo, ángulo inicial, suelo
			var pasos := _rango(1, 16)
			a = PackedInt32Array([pasos, pasos + _rango(0, 60), p.ground_angle, py + _rango(0, 120), 0])
		"_count_steps":
			a[0] = C.TRACK_STEP_SUB if _prob(0.5) else C.TRACK_FINE_STEP_SUB
			if _prob(0.5):
				p.gsp = _rango(-1100, 1100)
		"_walk_fine_inward":
			a[0] = p.ground_angle if _prob(0.7) else _angulo_al_azar(p.ground_angle)
			a[1] = _rango(0, 1)
			# El juego solo la llama con velocidad: sin ella no hay pasos.
			if p.gsp == 0:
				p.gsp = _rango(1, 8192)
		"_walk":
			a[0] = _rango(1, 16)
			a[1] = a[0] + _rango(0, 1)
		"_is_inward":
			a[0] = (p.ground_angle + _rango(-64, 64)) & 0xFF
		"_ends_steep":
			a[0] = _rango(0, 255)
			a[1] = _angulo_al_azar(a[0])
	return a


func _tres(x: int, y := 0, z := 0) -> PackedInt32Array:
	return PackedInt32Array([x, y, z])


func _par(v: Vector3i) -> PackedInt32Array:
	return _tres(v.x, v.y, v.z)


func _llama(fun: String, a: PackedInt32Array) -> PackedInt32Array:
	var p := _p
	var s := p._sensors
	var ranuras := p._angle_slots
	var capa := p.collision_layer_index
	match fun:
		"check_floor": return _par(s.check_floor(_mapa, capa, a[0], a[1], a[2], a[3], ranuras))
		"check_ceiling": return _par(s.check_ceiling(_mapa, capa, a[0], a[1], a[2], a[3], ranuras))
		"check_right_ceiling_dist": return _par(s.check_right_ceiling_dist(_mapa, capa, a[0], a[1], a[2], a[3], ranuras))
		"check_left_ceiling_dist": return _par(s.check_left_ceiling_dist(_mapa, capa, a[0], a[1], a[2], a[3], ranuras))
		"check_right_wall_dist": return _tres(s.check_right_wall_dist(_mapa, capa, a[0], a[1], ranuras))
		"check_left_wall_dist": return _tres(s.check_left_wall_dist(_mapa, capa, a[0], a[1], ranuras))
		"sense_floor": return _tres(s.sense_floor(_mapa, capa, a[0], a[1], a[2], a[3] == 1, ranuras))
		"sense_ceiling": return _tres(s.sense_ceiling(_mapa, capa, a[0], a[1], a[2], a[3] == 1, ranuras))
		"sense_right_wall": return _tres(s.sense_right_wall(_mapa, capa, a[0], a[1], a[2], a[3] == 1, ranuras))
		"sense_left_wall": return _tres(s.sense_left_wall(_mapa, capa, a[0], a[1], a[2], a[3] == 1, ranuras))
		"find_floor":
			var op := a[2]
			return _tres(s.find_floor(_mapa, capa, op & 1 != 0, a[0], a[1], 16 if op & 2 else -16, op & 4 != 0, a[3], op & 8 != 0, ranuras))
		"nearest": return _par(PlayerSensors.nearest(a[0], a[1], a[2], ranuras))
		"runnable": return _tres(int(PlayerSurface.runnable(p, a[0])))
		"is_steep": return _tres(int(PlayerSurface.is_steep(a[0])))
		"_cast": return _tres(PlayerSurface._cast(p, a[0], a[1], MdTrig.cos_md(a[2]), MdTrig.sin_md(a[2]), a[3], a[4]))
		"update_balance": PlayerTerrain.update_balance(p)
		"_probe_floor":
			var sonda := PlayerTerrain._probe_floor(p, a[0], a[1])
			return _tres(sonda[0], int(sonda[1]))
		"center_in_solid": return _tres(int(PlayerTerrain.center_in_solid(p)))
		"solid_at": return _tres(int(PlayerTerrain.solid_at(p, a[0], a[1])))
		"can_stand": return _tres(int(PlayerTerrain.can_stand(p)))
		"push_down": return _tres(int(PlayerTerrain.push_down(p, a[0])))
		"keep_center_out": return _tres(int(PlayerTerrain.keep_center_out(p, a[0], a[1])))
		"push_off_wall_ledge": return _tres(int(PlayerTerrain.push_off_wall_ledge(p)))
		"_wall_dist_at": return _tres(PlayerTerrain._wall_dist_at(p, a[0], a[1]))
		"wall_dist": return _tres(PlayerTerrain.wall_dist(p, a[0]))
		"check_walls_on_ground": PlayerTerrain.check_walls_on_ground(p)
		"_floor_reaches_push_sensor":
			return _tres(int(PlayerTerrain._floor_reaches_push_sensor(p, Vector2i(a[0], a[1]))))
		"_hit_wall": PlayerTerrain._hit_wall(p)
		"_calc_room_in_front": return _tres(PlayerTerrain._calc_room_in_front(p, a[0], a[1] == 1))
		"_push_sensor_point":
			var punto := PlayerTerrain._push_sensor_point(a[0], a[1], a[2])
			return _tres(punto.x, punto.y)
		"wall_room": return _tres(PlayerTerrain.wall_room(p, a[0]))
		"round_quadrant": return _tres(PlayerTerrain.round_quadrant(a[0]))
		"angle_pos": return _tres(int(PlayerTerrain.angle_pos(p)))
		"_try_other_quadrant": PlayerTerrain._try_other_quadrant(p, a[0], a[1])
		"_angle_pos_in": return _tres(int(PlayerTerrain._angle_pos_in(p, a[0])))
		"_sonic_angle": return _tres(PlayerTerrain._sonic_angle(p, a[0], a[1]))
		"_angle_gap": return _tres(PlayerTerrain._angle_gap(p, a[0]))
		"calc_room_over_head": return _tres(PlayerTerrain.calc_room_over_head(p, a[0]))
		"PlayerTerrain.check_floor": return _par(PlayerTerrain.check_floor(p))
		"sbyte": return _tres(PlayerTerrain.sbyte(a[0]))
		"traction": PlayerGround.traction(p)
		"keep_on_track": return _tres(int(TrackFollow.keep_on_track(p, a[0], a[1], a[2], a[3])))
		"curves_ahead": return _tres(int(TrackFollow.curves_ahead(p)))
		"curves_to_floor": return _tres(int(TrackFollow.curves_to_floor(p, a[0], a[1], a[2], a[3], a[4])))
		"_walk_to_floor_curve": return _tres(int(TrackFollow._walk_to_floor_curve(p, a[0], a[1], a[2], a[3])))
		"_step_count": return _tres(TrackFollow._step_count(p))
		"_count_steps": return _tres(TrackFollow._count_steps(p, a[0]))
		"_walk_fine_inward": return _tres(int(TrackFollow._walk_fine_inward(p, a[0], a[1])))
		"_walk": return _tres(int(TrackFollow._walk(p, a[0], a[1])))
		"_set_speed": TrackFollow._set_speed(p)
		"_is_inward": return _tres(int(TrackFollow._is_inward(p, a[0])))
		"_ends_steep": return _tres(int(TrackFollow._ends_steep(a[0], a[1])))
	return _tres(0)


# --- Resumen --------------------------------------------------------------------

func _cuenta(fun: String, a: PackedInt32Array, r: PackedInt32Array, entrada: PackedInt32Array, salida: PackedInt32Array) -> void:
	var clase := ""
	match fun:
		"runnable", "is_steep", "center_in_solid", "solid_at", "can_stand", "push_down", "keep_center_out", \
		"push_off_wall_ledge", "_floor_reaches_push_sensor", "keep_on_track", "curves_ahead", "curves_to_floor", \
		"_walk_to_floor_curve", "_walk_fine_inward", "_walk", "_is_inward", "_ends_steep":
			clase = "true" if r[0] == 1 else "false"
		"angle_pos", "_angle_pos_in":
			clase = "hundido" if r[0] == 1 else ("ajusta" if salida[6] == 1 else "se suelta")
		"_try_other_quadrant":
			clase = "ajusta" if salida[6] == 1 else "se suelta"
		"update_balance": clase = str(salida[23])
		"_probe_floor": clase = "con celda" if r[1] == 1 else "sin celda"
		"_cast": clase = "sin suelo" if r[0] == -1 else "suelo"
		"round_quadrant": clase = str(r[0])
		"_step_count", "_count_steps": clase = "más de 1" if r[0] > 1 else "0 o 1"
		"_angle_gap": clase = "más de 90" if r[0] > 64 else "hasta 90"
		"_push_sensor_point": clase = "izquierda" if r[0] < (a[1] >> 8) else "derecha"
		"check_walls_on_ground", "_hit_wall", "traction", "_set_speed", "_sonic_angle":
			clase = "igual" if entrada == salida else "cambia"
		_: clase = "negativo" if r[0] < 0 else "no negativo"
	var de_fun: Dictionary = _resultados.get_or_add(fun, {})
	de_fun[clase] = int(de_fun.get(clase, 0)) + 1


func _informa() -> bool:
	var bien := true
	for par: Array in FUNCIONES:
		var fun: String = par[0]
		var clases: Dictionary = _resultados.get(fun, {})
		print(fun, ": ", clases)
		if clases.size() < 2:
			push_error(fun + " tiene un solo resultado")
			bien = false
		if RARAS.has(fun) and (int(clases.get("true", 0)) < MINIMO_RARO or int(clases.get("false", 0)) < MINIMO_RARO):
			push_error(fun + " no llega al mínimo de cada resultado")
			bien = false
	return bien
