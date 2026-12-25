class_name TailsFlight
extends RefCounted
## Vuelo y nado de Tails (A299; Sonic 3: Tails_Test_For_Flight y
## Tails_Move_FlySwim). Bajo el agua es la misma rutina: solo cambian la pose y
## el sonido. El estado es de la instancia (una por TailsMoves).

const C = preload("res://engine/physics_constants.gd")

## Muestras en bucle (SampleNames.LOOPED).
const SOUND_FLY := "Sound_TailsFly"
const SOUND_TIRED := "Sound_TailsFlyTired"

## En vuelo (double_jump_flag != 0).
var active := false
## Ticks de fuerza que quedan (double_jump_property). 0 = cansado.
var ticks_left := 0
## Ticks del impulso en curso (double_jump_flag - 2). -1 = sin impulso.
var flap_ticks := -1
## Sin vuelo hasta aterrizar: un resorte quitó el salto (S3K: clr.b jumping) o se
## canceló el vuelo.
var launched := false
## El que vuela: cancel() y la pose no reciben jugador.
var _player: Player = null
## Muestra en bucle que está sonando. "" = ninguna.
var _sound := ""


## Tails_Test_For_Flight, con una pulsación nueva en el aire: solo durante un
## salto y sin subir más deprisa que el tope al soltar. Sale de bola.
func try_start(p: Player) -> void:
	if active or launched or not p.jumping:
		return
	var cap := C.UW_JUMP_RELEASE_CAP if p.underwater else C.JUMP_RELEASE_CAP
	if p.ysp < -cap:
		return
	if p.rolling:
		var lift := p.height_radius - p.character.height_radius
		p.rolling = false
		p.set_stand_radii()
		p.y_sub += lift << C.SUBPIXEL_SHIFT
	p.rolljumping = false
	_player = p
	active = true
	ticks_left = C.TAILS_FLY_DURATION_TICKS
	flap_ticks = -1
	_update_sound(p)


## Tails_Move_FlySwim: un tick de velocidad vertical. El movimiento usa la ysp
## que sale de aquí, sin más gravedad.
func step(p: Player, input: InputState) -> void:
	if ticks_left > 0:
		ticks_left -= 1
	if flap_ticks < 0:
		if input.jump_pressed and p.ysp >= C.TAILS_FLY_ASCEND_Y_LIMIT and ticks_left > 0:
			flap_ticks = 0
		# El tick de la pulsación todavía suma gravedad.
		p.ysp += C.TAILS_FLY_GRAVITY
	elif p.ysp >= C.TAILS_FLY_ASCEND_Y_LIMIT:
		p.ysp -= C.TAILS_FLY_ASCEND_ACCEL
		flap_ticks += 1
		if flap_ticks == C.TAILS_FLY_ASCEND_MAX_TICKS:
			flap_ticks = -1
	else:
		flap_ticks = -1
	if p.ysp < 0 and p.pixel_y() <= p.camera_top + C.TAILS_FLY_TOP_MARGIN_PX:
		p.ysp = 0
	_update_sound(p)


## Cancela el vuelo (#2356 a #2358): bola del salto con la xsp intacta y sin
## velocidad vertical. La caja de bola cabe dentro de la de pie con los mismos
## pies, así que no entra en el terreno.
func drop_into_ball(p: Player) -> void:
	stop()
	launched = true
	if not p.rolling:
		PlayerRoll.start_rolling(p)
	p.ysp = 0


## Termina el vuelo y corta su sonido. Sin vuelo no hace nada.
func stop() -> void:
	if not active:
		return
	active = false
	ticks_left = 0
	flap_ticks = -1
	_stop_sound()


func pose() -> CharacterMoves.Pose:
	if not active:
		return CharacterMoves.Pose.NONE
	if _player.underwater:
		return CharacterMoves.Pose.SWIM if ticks_left > 0 else CharacterMoves.Pose.SWIM_TIRED
	return CharacterMoves.Pose.FLY if ticks_left > 0 else CharacterMoves.Pose.FLY_TIRED


func rising() -> bool:
	return active and _player.ysp < 0


## Tails_Set_Flying_Animation: la muestra se relanza cada
## TAILS_FLY_SFX_INTERVAL ticks; bajo el agua no suena.
func _update_sound(p: Player) -> void:
	if p.underwater:
		_stop_sound()
		return
	var sample := SOUND_FLY if ticks_left > 0 else SOUND_TIRED
	if _sound != sample:
		_stop_sound()
	if (p.frame_count + C.TAILS_FLY_SFX_PHASE) % C.TAILS_FLY_SFX_INTERVAL == 0:
		_sound = sample
		p._restart_sound(sample)


func _stop_sound() -> void:
	if _sound == "":
		return
	_player.sound_stopped.emit(_sound)
	_sound = ""
