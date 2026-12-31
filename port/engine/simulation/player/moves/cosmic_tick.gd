class_name CosmicTick
extends RefCounted
## El tick del jugador en Cosmic Engine: todo lo que hace Player.step() después
## de leer la entrada, en un solo cruce (cosmic/nucleo/personajes/paso.h). El
## estado sigue en Player y en la ficha del personaje: va y vuelve en cada cruce
## (también en las funciones sueltas, CosmicOrders). Aquí va lo común a los tres;
## lo propio de cada uno, en CosmicSonic, CosmicTails y CosmicKnuckles, lo que
## llega una vez, en CosmicLevelData, y lo que suena o se señala, en
## CosmicEvents. Quedan aquí los objetos y lo que solo es dibujo.
##
## Siguen por el GDScript las fichas que no son las tres, los jugadores sin mapa
## y los que van en una pieza que su nivel no tiene (consultas de rampa propias).

const C = preload("res://engine/physics_constants.gd")
const PLAYER_CLASS := &"CosmicPlayer"

## Orden de enum CampoJugador (cosmic/godot/registro_jugador.h). Desde QUIEN
## solo se leen. Detrás de TOTAL va el bloque propio del personaje.
enum Field {
	HERIDO = 0,
	MUERTO,
	FUERA,
	SIN_VIDAS,
	VIDAS,
	CUENTA_REINICIO,
	ANILLOS,
	ESCUDO,
	INVULNERABLE,
	INVENCIBLE,
	TIEMPO_INVENCIBLE,
	ZAPATILLAS_PUESTAS,
	TIEMPO_ZAPATILLAS,
	PLUMA_PUESTA,
	TIEMPO_PLUMA,
	SUPER,
	SUPER_TRANSFORMA,
	SUPER_ANILLO,
	BAJO_EL_AGUA,
	AHOGANDOSE,
	AIRE,
	RELOJ_AIRE,
	RELOJ_NUMERO,
	RELOJ_AHOGO,
	CONGELADO,
	HIELO_RETROCEDE,
	SESGO_CAMARA,
	RETRASO_MIRAR,
	MIRAR_MUEVE,
	GIRA_BARRA,
	ARRASTRADO,
	RESPIRANDO,
	PARPADEO,
	DESDE_X,
	DESDE_Y,
	RAMPA,
	RAMPA_POS,
	COLGADO,
	TABLA_MONTADA,
	TABLA_CAIDO,
	TABLA_SOLTADA,
	TABLA_TRUCO,
	QUIEN,
	PRESENTANDO,
	BORDE_VISTA,
	SUPER_PERMITIDO,
	CONTROL_QUITADO,
	TICKS_TRANSFORMA,
	BOTON_SUPER,
	HAY_AGUA,
	NIVEL_AGUA,
	HAY_OBJETO,
	OBJETO_X,
	OBJETO_ANCHO,
	CAMARA_ARRIBA,
	TICK,
	RAMPAS_PROPIAS,
	TOTAL,
}
## cosmic::Entrar.
enum Enter { INICIO, SIN_RAMPA, EN_RAMPA }
## cosmic::Salir.
enum Leave { FIN = 1, RAMPA = 3, RUTINA = 5 }
## Donde empieza el bloque del jugador en la vuelta: detrás de los 16 avisos y de
## los 9 campos del tramo.
const BLOCK: int = CosmicBody.Field.AVISOS + 16 + 9
## Detrás de los dos bloques: registra, x, y y cuántos sucesos.
const RECORD_SIZE := 4

static var _available := ClassDB.class_exists(PLAYER_CLASS)
## Ticks que han seguido por el GDScript (las pruebas exigen cero en los actos).
static var script_ticks := 0


## Avanza el tick desde que Player.step() ya tiene la entrada. false, sin tocar
## nada: sigue el GDScript.
static func step(p: Player, input: InputState) -> bool:
	var own := prepare(p)
	var level := CosmicLevelData.ramp_level(p)
	# Con una consulta de rampa propia, la pieza solo la conoce el GDScript.
	if own == null or (p.ramp != null and CosmicLevelData.ramp_index(p, level) < 0):
		script_ticks += 1
		return false
	var terrain := p.collision_map.native_terrain()
	if level != null:
		CosmicLevelData.load_ramps(terrain, level)
	var inside := CosmicLevelData.switchers(p, terrain)
	var who := p.character
	var state := who.native_state
	pack(p, who, own, input, state, level)
	var bits := CosmicMoves.bits(input)
	var out := PackedInt64Array()
	var enter := Enter.INICIO
	while true:
		out = who.native_tick.paso(terrain, CosmicBody.pack_moves(p), state, bits,
				CosmicMoves.settings(p), enter, out, inside)
		var end := apply(p, who, own, input, out, level)
		for i in inside.size():
			p._switcher_inside[i] = out[end + i]
		if out[CosmicBody.Field.CORTE] != Leave.RAMPA:
			break
		# Consulta de rampa propia: la atiende el GDScript.
		enter = Enter.EN_RAMPA if PlayerRamps.try_ramp(p) else Enter.SIN_RAMPA
		pack(p, who, own, input, state, level)
		state[Field.DESDE_X] = out[BLOCK + Field.DESDE_X]
		state[Field.DESDE_Y] = out[BLOCK + Field.DESDE_Y]
	# Solo dibujo.
	if out[CosmicBody.Field.CORTE] != Leave.RUTINA:
		p.board.choose_pose(p)
	p._drop_float_spin()
	p.sync_position()
	p.frame_count += 1
	return true


## El guion del estado propio de p, con su CosmicPlayer listo. null: no cruza.
static func prepare(p: Player) -> GDScript:
	if p.collision_map == null or not _available:
		return null
	var who := p.character
	var own := _own(who)
	if own == null or p.collision_map.native_terrain() == null:
		return null
	if who.native_tick == null:
		who.native_tick = ClassDB.instantiate(PLAYER_CLASS)
		who.native_state.resize(Field.TOTAL + own.SIZE)
		own.prepare(who.native_tick)
	return own


## El guion del estado propio de who; null: su ficha no cruza. Las subclases de
## prueba tampoco.
static func _own(who: CharacterMoves) -> GDScript:
	match who.get_script():
		SonicMoves:
			return CosmicSonic
		TailsMoves:
			return CosmicTails
		KnucklesMoves:
			return CosmicKnuckles
	return null


## El bloque común y el del personaje en b. level: el de ramp_level().
static func pack(p: Player, who: CharacterMoves, own: GDScript, input: InputState, b: PackedInt64Array,
		level: Level) -> void:
	b[Field.HERIDO] = int(p.hurt)
	b[Field.MUERTO] = int(p.dead)
	b[Field.FUERA] = int(p.gone)
	b[Field.SIN_VIDAS] = int(p.game_over)
	b[Field.VIDAS] = p.lives
	b[Field.CUENTA_REINICIO] = p.restart_countdown
	b[Field.ANILLOS] = p.rings
	b[Field.ESCUDO] = p.shield
	b[Field.INVULNERABLE] = p.invulnerable_time
	b[Field.INVENCIBLE] = int(p.invincible)
	b[Field.TIEMPO_INVENCIBLE] = p.invincibility_time
	b[Field.ZAPATILLAS_PUESTAS] = int(p.speed_shoes)
	b[Field.TIEMPO_ZAPATILLAS] = p.speedshoes_time
	b[Field.PLUMA_PUESTA] = int(p.feather)
	b[Field.TIEMPO_PLUMA] = p.feather_time
	var super_form := p.super_form
	b[Field.SUPER] = int(super_form.active)
	b[Field.SUPER_TRANSFORMA] = super_form.transform_ticks
	b[Field.SUPER_ANILLO] = super_form.ring_ticks
	b[Field.BAJO_EL_AGUA] = int(p.underwater)
	b[Field.AHOGANDOSE] = int(p.drowning)
	b[Field.AIRE] = p.air_left
	b[Field.RELOJ_AIRE] = p._air_timer
	b[Field.RELOJ_NUMERO] = p._air_number_timer
	b[Field.RELOJ_AHOGO] = p._drown_timer
	b[Field.CONGELADO] = int(p.frozen)
	b[Field.HIELO_RETROCEDE] = int(p.ice_knocked)
	b[Field.SESGO_CAMARA] = p.camera_bias_offset
	b[Field.RETRASO_MIRAR] = p.look_delay_counter
	b[Field.MIRAR_MUEVE] = int(p.look_moves_camera)
	b[Field.GIRA_BARRA] = int(p.bar_spin)
	b[Field.ARRASTRADO] = int(p.sliding)
	b[Field.RESPIRANDO] = p.breathing_ticks
	b[Field.PARPADEO] = p.blink_time
	# DESDE_X y DESDE_Y los pone el núcleo al empezar el tick.
	b[Field.RAMPA] = CosmicLevelData.ramp_index(p, level)
	b[Field.RAMPA_POS] = p.ramp_pos
	b[Field.COLGADO] = int(p.is_hanging())
	var board := p.board
	b[Field.TABLA_MONTADA] = int(board.riding)
	b[Field.TABLA_CAIDO] = int(board.fell)
	b[Field.TABLA_SOLTADA] = int(board.dropped)
	b[Field.TABLA_TRUCO] = board.trick_ticks
	b[Field.QUIEN] = who.id
	var parent := p.get_parent() as Level
	b[Field.PRESENTANDO] = int(parent != null and parent.presenting)
	b[Field.BORDE_VISTA] = p.death_view_bottom
	b[Field.SUPER_PERMITIDO] = int(p.super_allowed)
	b[Field.CONTROL_QUITADO] = int(p.control_locked)
	b[Field.TICKS_TRANSFORMA] = who.super_transform_ticks
	b[Field.BOTON_SUPER] = int(input.super_pressed)
	var water := p.water_level
	b[Field.HAY_AGUA] = int(water != null)
	b[Field.NIVEL_AGUA] = water.level_y if water != null else 0
	var obj := p.standing_on as LevelObject
	b[Field.HAY_OBJETO] = int(obj != null)
	b[Field.OBJETO_X] = obj.x if obj != null else 0
	b[Field.OBJETO_ANCHO] = obj.width_pixels if obj != null else 0
	b[Field.CAMARA_ARRIBA] = p.camera_top
	b[Field.TICK] = p.frame_count
	b[Field.RAMPAS_PROPIAS] = int(level != null)
	own.pack(p, who, input, b, Field.TOTAL)


## Copia la vuelta, luego emite los sucesos en orden y apunta el registro.
## level: el de ramp_level(); spill: el que recibe los anillos perdidos. Devuelve
## dónde acaban los sucesos.
static func apply(p: Player, who: CharacterMoves, own: GDScript, input: InputState, out: PackedInt64Array,
		level: Level, spill: Level = null) -> int:
	CosmicBody.write_moves(p, out)
	p.on_object = out[CosmicBody.Field.ON_OBJECT] != 0
	p.collision_layer_index = out[CosmicBody.Field.CAPA]
	_write(p, out, level)
	own.write(p, who, out, BLOCK + Field.TOTAL)
	var record: int = BLOCK + who.native_state.size()
	var count := out[record + 3]
	var at := record + RECORD_SIZE
	for i in count:
		CosmicEvents.dispatch(p, input, out, at, spill)
		at += CosmicEvents.SIZE
	if out[record] != 0:
		PlayerLook.record_at(p, out[record + 1], out[record + 2])
	return at


static func _write(p: Player, out: PackedInt64Array, level: Level) -> void:
	p.mirroring_state = true
	p.drowning = out[BLOCK + Field.AHOGANDOSE] != 0
	p.hurt = out[BLOCK + Field.HERIDO] != 0
	p.dead = out[BLOCK + Field.MUERTO] != 0
	p.shield = out[BLOCK + Field.ESCUDO]
	p.mirroring_state = false
	p.gone = out[BLOCK + Field.FUERA] != 0
	p.game_over = out[BLOCK + Field.SIN_VIDAS] != 0
	p.lives = out[BLOCK + Field.VIDAS]
	p.restart_countdown = out[BLOCK + Field.CUENTA_REINICIO]
	p.rings = out[BLOCK + Field.ANILLOS]
	p.invulnerable_time = out[BLOCK + Field.INVULNERABLE]
	p.invincible = out[BLOCK + Field.INVENCIBLE] != 0
	p.invincibility_time = out[BLOCK + Field.TIEMPO_INVENCIBLE]
	p.speed_shoes = out[BLOCK + Field.ZAPATILLAS_PUESTAS] != 0
	p.speedshoes_time = out[BLOCK + Field.TIEMPO_ZAPATILLAS]
	p.feather = out[BLOCK + Field.PLUMA_PUESTA] != 0
	p.feather_time = out[BLOCK + Field.TIEMPO_PLUMA]
	var super_form := p.super_form
	super_form.active = out[BLOCK + Field.SUPER] != 0
	super_form.transform_ticks = out[BLOCK + Field.SUPER_TRANSFORMA]
	super_form.ring_ticks = out[BLOCK + Field.SUPER_ANILLO]
	p.underwater = out[BLOCK + Field.BAJO_EL_AGUA] != 0
	p.air_left = out[BLOCK + Field.AIRE]
	p._air_timer = out[BLOCK + Field.RELOJ_AIRE]
	p._air_number_timer = out[BLOCK + Field.RELOJ_NUMERO]
	p._drown_timer = out[BLOCK + Field.RELOJ_AHOGO]
	p.frozen = out[BLOCK + Field.CONGELADO] != 0
	p.ice_knocked = out[BLOCK + Field.HIELO_RETROCEDE] != 0
	p.camera_bias_offset = out[BLOCK + Field.SESGO_CAMARA]
	p.look_delay_counter = out[BLOCK + Field.RETRASO_MIRAR]
	p.bar_spin = out[BLOCK + Field.GIRA_BARRA] != 0
	p.sliding = out[BLOCK + Field.ARRASTRADO] != 0
	p.breathing_ticks = out[BLOCK + Field.RESPIRANDO]
	p.blink_time = out[BLOCK + Field.PARPADEO]
	var ramp := out[BLOCK + Field.RAMPA]
	p.ramp_pos = out[BLOCK + Field.RAMPA_POS]
	if ramp == -1:
		p.ramp = null
	elif ramp >= 0:
		p.ramp = level.ramps[ramp]
	if out[BLOCK + Field.COLGADO] == 0 and p.is_hanging():
		PlayerHang.release_hang(p)
	var board := p.board
	board.riding = out[BLOCK + Field.TABLA_MONTADA] != 0
	board.fell = out[BLOCK + Field.TABLA_CAIDO] != 0
	board.dropped = out[BLOCK + Field.TABLA_SOLTADA] != 0
	board.trick_ticks = out[BLOCK + Field.TABLA_TRUCO]
