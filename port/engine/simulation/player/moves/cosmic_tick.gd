class_name CosmicTick
extends RefCounted
## El tick del jugador en Cosmic Engine: todo lo que hace Player.step() después
## de leer la entrada, en un solo cruce (cosmic/nucleo/personajes/paso.h). El
## estado sigue en Player y en la ficha del personaje: va y vuelve en cada tick.
## Aquí va lo común a los tres; lo propio de cada uno, en CosmicSonic,
## CosmicTails y CosmicKnuckles, y lo que suena o se señala, en CosmicEvents.
## Quedan aquí los objetos, las rampas y lo que solo es dibujo.
##
## Siguen por el GDScript los ticks colgado o en una rampa, los mapas con
## cambiadores de capa propios y las fichas que no son las tres.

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


## Avanza el tick desde que Player.step() ya tiene la entrada. false, sin tocar
## nada: sigue el GDScript.
static func step(p: Player, input: InputState) -> bool:
	if p.ramp != null or p.is_hanging() or p.collision_map == null or not _available:
		return false
	var who := p.character
	var own := _own(who)
	if own == null:
		return false
	if p.use_map_switchers and p.collision_map.switcher_count() > 0:
		return false
	var terrain := p.collision_map.native_terrain()
	if terrain == null:
		return false
	if who.native_tick == null:
		who.native_tick = ClassDB.instantiate(PLAYER_CLASS)
		who.native_state.resize(Field.TOTAL + own.SIZE)
		own.prepare(who.native_tick)
	var state := who.native_state
	_pack(p, who, input, state)
	own.pack(p, who, input, state, Field.TOTAL)
	var bits := CosmicMoves.bits(input)
	var out := PackedInt64Array()
	var enter := Enter.INICIO
	while true:
		out = who.native_tick.paso(terrain, CosmicBody.pack_moves(p), state, bits,
				CosmicMoves.settings(p), enter, out)
		_apply(p, who, own, input, out)
		if out[CosmicBody.Field.CORTE] != Leave.RAMPA:
			break
		enter = Enter.EN_RAMPA if PlayerRamps.try_ramp(p) else Enter.SIN_RAMPA
		_pack(p, who, input, state)
		own.pack(p, who, input, state, Field.TOTAL)
		state[Field.DESDE_X] = out[BLOCK + Field.DESDE_X]
		state[Field.DESDE_Y] = out[BLOCK + Field.DESDE_Y]
	# Solo dibujo.
	if out[CosmicBody.Field.CORTE] != Leave.RUTINA:
		p.board.update_pose(p)
	p._drop_float_spin()
	p.sync_position()
	p.frame_count += 1
	return true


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


static func _pack(p: Player, who: CharacterMoves, input: InputState, b: PackedInt64Array) -> void:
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
	b[Field.QUIEN] = who.id
	var level := p.get_parent() as Level
	b[Field.PRESENTANDO] = int(level != null and level.presenting)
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


## Copia la vuelta, luego emite los sucesos en orden y apunta el registro.
static func _apply(p: Player, who: CharacterMoves, own: GDScript, input: InputState, out: PackedInt64Array) -> void:
	CosmicBody.write_moves(p, out)
	p.on_object = out[CosmicBody.Field.ON_OBJECT] != 0
	_write(p, out)
	own.write(p, who, out, BLOCK + Field.TOTAL)
	var record: int = BLOCK + who.native_state.size()
	var count := out[record + 3]
	var at := record + RECORD_SIZE
	for i in count:
		CosmicEvents.dispatch(p, input, out, at)
		at += CosmicEvents.SIZE
	if out[record] != 0:
		PlayerLook.record_at(p, out[record + 1], out[record + 2])


static func _write(p: Player, out: PackedInt64Array) -> void:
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
