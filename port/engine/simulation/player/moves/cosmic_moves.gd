class_name CosmicMoves
extends RefCounted
## Movimientos de Cosmic Engine (cosmic/nucleo/movimiento_*.h): rellena los
## ajustes, hace la llamada, ejecuta los avisos en orden y atiende los cortes.
## El estado lo pasa CosmicBody.
##
## Cada función devuelve false, sin tocar nada, si no hay librería: quien llama
## sigue entonces con el GDScript.

const C = preload("res://engine/physics_constants.gd")

## Orden de cosmic::Ajustes: igual que enum Ajuste en cosmic/godot/registro.cpp.
enum Setting {
	BAJO_AGUA = 0,
	ZAPATILLAS,
	SUPER_ACTIVO,
	SUPER_TOPE,
	SUPER_ACEL,
	SUPER_FRENO,
	SUPER_TOPE_AGUA,
	SUPER_ACEL_AGUA,
	SUPER_FRENO_AGUA,
	FUERZA_SALTO,
	FUERZA_SALTO_AGUA,
	FUERZA_SALTO_SUPER,
	PLUMA,
	TABLA,
	BALANCE_OBJETO,
	LIMITE_IZQUIERDO,
	BORDE_DERECHO,
	BORDE_INFERIOR,
	MATA_AL_CAER,
	MIRA_RAMPAS,
	CAJA_AL_ATERRIZAR,
	TOTAL,
}
## cosmic::Aviso, en su orden (avisos.h).
enum Notice {
	SUENA_SKID,
	SUENA_JUMP,
	SUENA_SPIN,
	PARA_SPIN,
	SUENA_SPINDASH,
	PARA_SPINDASH,
	SUENA_SPINDASH_RELEASE,
	SUENA_DASH,
	CANCELA_CARGA,
	ATERRIZA,
	MIRADA_RESET,
	MIRADA_VUELVE,
	MIRADA_MIRA,
	## De aquí en adelante, las habilidades (CosmicEvents).
	SUENA_PEELOUT,
	PARA_PEELOUT,
	SUENA_PARED,
	SUENA_VUELO,
	PARA_VUELO,
	SUENA_CANSADO,
	PARA_CANSADO,
	SUENA_ESCUDO_FUEGO,
	SUENA_ESCUDO_RAYO,
	SUENA_ESCUDO_BURBUJA,
	EFECTO_ESTALLIDO,
	EFECTO_POLVO,
	EFECTO_ESTRELLA,
	EFECTO_FUEGO,
	EFECTO_RAYO,
	EFECTO_BURBUJA,
	REINICIA_RASTRO,
	SUELTA_OBJETO,
	SUENA_AGARRE,
}
## cosmic::Corte.
enum Cut { SIGUE, FIN, MATAR, RAMPA, ACCION }
## cosmic::Entrada, un bit por botón (enum BitEntrada en registro.cpp).
enum Pad { LEFT = 1, RIGHT = 2, UP = 4, DOWN = 8, JUMP_PRESSED = 16, JUMP_HELD = 32, SWAP_PRESSED = 64 }

static var _settings_buf: PackedInt64Array = _make_settings()


static func ground_step(p: Player, input: InputState) -> bool:
	var native := _native(p)
	if native == null:
		return false
	_finish_ground(native, p, input, native.suelo_paso(CosmicBody.pack_moves(p), bits(input), settings(p)))
	return true


static func roll_step(p: Player, input: InputState) -> bool:
	var native := _native(p)
	if native == null:
		return false
	_finish_ground(native, p, input, native.rodar_paso(CosmicBody.pack_moves(p), bits(input), settings(p)))
	return true


## Desde air_begin(), ya ejecutado, con su resultado. El núcleo tiene una sola
## entrada: si input no es la del tick (llamada suelta), sigue el GDScript, que
## al aterrizar lee p.last_input.
static func air_step(p: Player, input: InputState, start: CharacterMoves.AirStep) -> bool:
	var native := _native(p)
	if native == null or input != p.last_input:
		return false
	var out: PackedInt64Array = native.aire_paso(CosmicBody.pack_moves(p), bits(input), settings(p), start)
	while true:
		_apply(p, input, out)
		match out[CosmicBody.Field.CORTE]:
			Cut.ACCION:
				p.character.air_action(p, input)
			Cut.MATAR:
				PlayerHealth.kill(p)
			_:
				break
		out = native.aire_sigue(CosmicBody.pack_moves(p), bits(input), settings(p), out)
	return true


## PlayerAir.do_level_collision suelta (también la del jugador herido).
static func level_collision(p: Player, x0: int) -> bool:
	var native := _native(p)
	if native == null:
		return false
	_apply(p, p.last_input, native.choca_en_aire(CosmicBody.pack_moves(p), bits(p.last_input), settings(p), x0))
	return true


static func _finish_ground(native: RefCounted, p: Player, input: InputState, out: PackedInt64Array) -> void:
	while true:
		_apply(p, input, out)
		match out[CosmicBody.Field.CORTE]:
			Cut.MATAR:
				PlayerHealth.kill(p)
			Cut.RAMPA:
				if PlayerRamps.try_ramp(p):
					return
			_:
				return
		out = native.suelo_sigue(CosmicBody.pack_moves(p), settings(p), out)


static func _native(p: Player) -> RefCounted:
	return p.collision_map.native_terrain() if p.collision_map != null else null


## La entrada en un entero, como la lee el núcleo.
static func bits(input: InputState) -> int:
	return (Pad.LEFT if input.left else 0) | (Pad.RIGHT if input.right else 0) \
			| (Pad.UP if input.up else 0) | (Pad.DOWN if input.down else 0) \
			| (Pad.JUMP_PRESSED if input.jump_pressed else 0) \
			| (Pad.JUMP_HELD if input.jump_held else 0) \
			| (Pad.SWAP_PRESSED if input.swap_pressed else 0)


static func _make_settings() -> PackedInt64Array:
	var b := PackedInt64Array()
	b.resize(Setting.TOTAL)
	return b


## cosmic::Ajustes con lo que hay ahora en el jugador.
static func settings(p: Player) -> PackedInt64Array:
	var b := _settings_buf
	var who := p.character
	b[Setting.BAJO_AGUA] = 1 if p.underwater else 0
	b[Setting.ZAPATILLAS] = 1 if p.speed_shoes else 0
	b[Setting.SUPER_ACTIVO] = 1 if p.super_form.active else 0
	b[Setting.SUPER_TOPE] = who.super_top_speed
	b[Setting.SUPER_ACEL] = who.super_accel
	b[Setting.SUPER_FRENO] = who.super_decel
	b[Setting.SUPER_TOPE_AGUA] = who.super_uw_top_speed
	b[Setting.SUPER_ACEL_AGUA] = who.super_uw_accel
	b[Setting.SUPER_FRENO_AGUA] = who.super_uw_decel
	b[Setting.FUERZA_SALTO] = who.jump_force
	b[Setting.FUERZA_SALTO_AGUA] = who.uw_jump_force
	b[Setting.FUERZA_SALTO_SUPER] = who.super_jump_force()
	b[Setting.PLUMA] = 1 if p.feather else 0
	b[Setting.TABLA] = 1 if p.board.riding else 0
	b[Setting.BALANCE_OBJETO] = _object_balance(p)
	b[Setting.LIMITE_IZQUIERDO] = p.level_left
	b[Setting.BORDE_DERECHO] = p.level_right if p.level_right >= 0 else p.collision_map.width_px
	b[Setting.BORDE_INFERIOR] = p.level_bottom if p.level_bottom >= 0 else p.collision_map.height_px
	b[Setting.MATA_AL_CAER] = 1 if p.driven_by_level else 0
	b[Setting.MIRA_RAMPAS] = 1 if p.ramp_query.is_valid() else 0
	b[Setting.CAJA_AL_ATERRIZAR] = 1 if _shrunk_until_landing(who) else 0
	return b


## La rama "sobre un objeto" de PlayerTerrain.update_balance: el núcleo no conoce
## los objetos.
static func _object_balance(p: Player) -> int:
	if not p.on_object:
		return 0
	var obj := p.standing_on as LevelObject
	if obj == null:
		return 0
	var d1 := obj.width_pixels + p.pixel_x() - obj.x
	if d1 < C.BALANCE_OBJECT_MARGIN:
		return -1
	return 1 if d1 >= obj.width_pixels * 2 - C.BALANCE_OBJECT_MARGIN else 0


## Planeo o pared de Knuckles: su land() restaura la caja.
static func _shrunk_until_landing(who: CharacterMoves) -> bool:
	var knuckles := who as KnucklesMoves
	return knuckles != null and (knuckles.glide.state != KnucklesGlide.State.NONE
			or knuckles.climb.state != KnucklesClimb.State.NONE)


## Copia la vuelta al jugador y ejecuta sus avisos en orden.
static func _apply(p: Player, input: InputState, out: PackedInt64Array) -> void:
	CosmicBody.write_moves(p, out)
	for i in out[CosmicBody.Field.CUANTOS_AVISOS]:
		notice(p, input, out[CosmicBody.Field.AVISOS + i])


## Un aviso de movimiento (de SUENA_SKID a MIRADA_MIRA).
static func notice(p: Player, input: InputState, code: int) -> void:
	match code:
		Notice.SUENA_SKID:
			p.sound_requested.emit(SampleNames.SKID)
		Notice.SUENA_JUMP:
			p.sound_requested.emit(SampleNames.JUMP)
		Notice.SUENA_SPIN:
			p.sound_requested.emit(SampleNames.SPIN)
		Notice.PARA_SPIN:
			p.sound_stopped.emit(SampleNames.SPIN)
		Notice.SUENA_SPINDASH:
			p.sound_requested.emit(SampleNames.SPINDASH)
		Notice.PARA_SPINDASH:
			p.sound_stopped.emit(SampleNames.SPINDASH)
		Notice.SUENA_SPINDASH_RELEASE:
			p.sound_requested.emit(SampleNames.SPINDASH_RELEASE)
		Notice.SUENA_DASH:
			p.sound_requested.emit(SampleNames.DASH)
		Notice.CANCELA_CARGA:
			p.character.cancel_charge()
		Notice.ATERRIZA:
			p.character.land(p)
		Notice.MIRADA_RESET:
			PlayerLook.reset_scr(p)
		Notice.MIRADA_VUELVE:
			PlayerLook.reset_scr_part2(p)
		Notice.MIRADA_MIRA:
			PlayerLook.lookup(p, input)
