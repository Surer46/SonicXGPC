class_name Player
extends Node2D
## Jugador con física propia por sensores (reglas 6, 6c, 8 de AGENTS.md).
##
## - Posición y velocidades en SUBPÍXELES enteros (1 px = 256).
## - La entrada llega de input_source (regla 6d); nunca de Input.
## - El terreno se lee de collision_map (tablas de altura/ancho por celda, regla 6b).
## - step() avanza exactamente un tick; _physics_process solo lo llama una vez.
## - Sin autoload: puede haber varias instancias a la vez (regla 6c).
##
## Aquí están el estado, las señales, la posición, los límites del nivel, el
## orden del tick (step) y la API que usan objetos, nivel, dibujo y pruebas.
##
## Carpetas:
## - moves/: movimientos comunes, funciones estáticas sobre un Player.
## - characters/: lo propio de cada personaje (character, un CharacterMoves).
## - terrain/: sensores, superficie y sólidos.
## - status/: vida, agua y mirada.
##
## Bloques A2 y A3: suelo en pendientes, salto, aire, paredes, techos,
## aterrizaje (A2); rodar, spindash, modos de 360° (suelo, pared derecha,
## techo, pared izquierda), control lock (SlopeRepel), aterrizar en techos,
## Sonic_LevelBound y cambiadores de capa (A3). Cada rutina es un port de
## Sonic 2 (s2disasm, s2.asm) cuyo nombre se cita en el comentario; el orden de
## operaciones es el del original (Obj01_MdNormal, Obj01_MdRoll,
## Obj01_MdAir/Obj01_MdJump). Ángulos en unidades Mega Drive (md_trig.gd).
##
## Objetos (A6): el jugador no conoce a los objetos; ellos lo empujan desde
## su step() (SolidObject) o en el tick del nivel (anillos, cambiadores de
## capa). Lleva el estado que S2 guarda en él: rings (por jugador), on_object
## (bit 3 de status) y standing_on (interact). Con on_object, Sonic_AnglePos
## no toca el suelo del mapa: el objeto fija la y (MvSonicOnPtfm).
##
## Fuera de alcance: stick_to_convex, pinball_mode y animaciones.
##
## Estado de solo dibujo (A12): balance (Sonic_Balance), spring_launched
## (AniIDSonAni_Spring) y blink_time (Obj01_Display). Se calculan sin escribir
## ninguna variable de física; los lee PlayerAnimator. Salvedad: balance
## también se calcula en PlayerGround, antes de arriba/abajo, porque en S2
## Sonic_Balance salta Sonic_Lookup / Sonic_Duck (no se agacha, no hay
## spindash y la cámara no se mueve en el borde).

const C = preload("res://engine/physics_constants.gd")

## Fuente de entrada. Se puede cambiar en tiempo de ejecución.
var input_source: InputSource = null
## A14 (#2088 "Player" action 2): el fin de acto le quita la entrada; la fuente se sigue leyendo
## pero el jugador actúa como si no pulsara nada. Lo pone ActEnd.
var control_locked := false
## A191: dentro de un túnel de rodar (RollTunnel): sin dirección ni botones y sin
## dejar de rodar. Es aparte de control_locked, que ponen y quitan las escenas.
var in_roll_tunnel := false
## A14 (#572 / #573): Player_Others Y == 90, pose de victoria. Solo dibujo; lo pone ActEnd.
var victory_pose := false
## Mapa de colisión del nivel.
var collision_map: LevelCollisionMap = null
## Capa de colisión activa (LevelCollisionMap.Layer.A / B).
var collision_layer_index: int = LevelCollisionMap.Layer.A

## Posición del centro, en subpíxeles.
var x_sub := 0
var y_sub := 0
## Velocidad sobre el suelo (ground speed / inertia), en subpíxeles/frame.
var gsp := 0
## Velocidades en X e Y, en subpíxeles/frame.
var xsp := 0
var ysp := 0
## Ángulo del suelo (0..255, unidades Mega Drive; ver MdTrig).
var ground_angle := 0
## false = en el aire (bit 1 de status en S2).
var grounded := true
## En un salto (jumping de S2): habilita el tope al soltar el botón.
var jumping := false
## Empujando una pared (bit 5 de status). Solo informativo (animación).
var pushing := false
## Rodando (bit 2 de status): radios 14/7. Lo activan el salto, Sonic_Roll
## y el spindash. En el suelo cambia el modo a Obj01_MdRoll.
var rolling := false
## Salto desde rodar (bit 4 de status): sin control en el aire.
var rolljumping := false
## Frenando en el suelo (solo para pedir el sonido del frenazo una vez).
var skidding := false
## Mirando a la izquierda (bit 0 de status). Decide la dirección del spindash.
var facing_left := false
## Control lock (move_lock): frames sin input de izquierda/derecha en el suelo.
var move_lock := 0
## Agachado (anim == Duck en S2): habilita el spindash el frame siguiente.
var ducking := false
## Cargando spindash (spindash_flag) y su contador (spindash_counter).
var spindash := false
var spindash_counter := 0
## Equilibrio en el borde (Sonic_Balance de S2): 0 = no; 1 = borde a la
## derecha; -1 = borde a la izquierda. Lo calcula PlayerTerrain.update_balance() en
## PlayerGround (antes de arriba/abajo, para impedir agacharse, el spindash y
## mover la cámara en el borde) y al final del tick. No toca posición,
## velocidades, ángulo ni sensores.
var balance := 0
## Lanzado por un resorte hacia arriba (SOLO DIBUJO, A12): Obj41_Up pone
## "move.b #AniIDSonAni_Spring,anim(a1)" (el diagonal también lo marca; ver
## spring.gd). Lo marca Spring; se borra al tocar el suelo, al recibir daño o
## al morir.
var spring_launched := false
## invulnerable_time tal como lo leyó Obj01_Display este tick, antes de
## restarle 1 (SOLO DIBUJO, A12). 0 = sin parpadeo; herido o muerto, 0 (S2
## dibuja siempre en Obj01_Hurt / _Dead). Lo usa PlayerAnimator.
var blink_time := 0
## Se salió por debajo del nivel (Sonic_LevelBound -> KillCharacter). Sin
## muerte todavía: solo se marca.
var fell_out := false

## Anillos recogidos (A6). Por jugador: en S2 Ring_count es de P1 y
## Ring_count_2P de P2.
var rings := 0
## Puntos (A9, Score de S2) y cadena de badniks (Chain_Bonus_counter de S2):
## Badnik.touch suma la cadena; se reinicia al tocar el suelo.
var score := 0
var chain_bonus := 0
## Reloj del acto por jugador en ticks a 60 Hz (A9e, General Time 2 en #1860).
## Sube 1 por tick en Level.tick() mientras el jugador no está muerto.
var act_time := 0
## Marcado al morir por Time Over (act_time >= TIME_OVER_TICKS): _respawn
## reinicia act_time a 0 en lugar de restaurar el tiempo del checkpoint.
var time_over := false
## De pie sobre un objeto (bit 3 de status, on_object). Lo ponen y lo quitan
## los objetos (SolidObject.ride / _release y los resortes al disparar).
var on_object := false
## Objeto sobre el que está de pie (interact(a0) de S2). null = ninguno.
var standing_on: Object = null
## Ver step_off_side: frame_count y fila de los pies de la última salida.
var _step_off_frame := -1
var _step_off_feet := 0
## true = usa los cambiadores de capa del mapa de colisión (PlayerTerrain.layer_switchers,
## A3). Un Level con layout lo pone en false: entonces los cambiadores son
## objetos del layout (LayerSwitcher) y no se aplican dos veces.
var use_map_switchers := true

## Límites del nivel en píxeles (Camera_Min_X_pos, ancho y alto del nivel).
## -1 = usar el tamaño del mapa de colisión.
var level_left := 0
var level_right := -1
var level_bottom := -1
## A275: borde inferior de la vista, en píxeles del nivel, para quien la cámara sigue.
## Lo pone el Level en cada tick. -1 = sin vista: la muerte solo usa level_bottom.
var death_view_bottom := -1
## Camera_Min_Y_pos en píxeles: el vuelo no sube por encima. 0 = borde del nivel.
var camera_top := 0

## Agua del nivel (A4). null = el acto no tiene agua: nunca bajo el agua.
var water_level: WaterLevel = null
## Bajo el agua (bit 6 de status en S2).
var underwater := false
## A393: montado en una tabla (PlayerBoard).
var board := PlayerBoard.new()
## A467: forma Super (PlayerSuper). La vista se conecta a sus señales.
var super_form := PlayerSuper.new()
## La partida permite transformarse (las siete esmeraldas). Lo pone el Level; un
## jugador suelto no puede hasta que alguien lo ponga.
var super_allowed := false
## Segundos de aire (air_left). Se repone a AIR_START al entrar, al salir y al
## ahogarse (ResumeMusic).
var air_left := C.AIR_START
## Ahogándose: input y modos bloqueados (obj_control = $81), el jugador cae
## sin colisión durante DROWN_FREEZE_FRAMES frames.
var drowning := false
## Ticks restantes de la pose de respirar tras tomar una burbuja de aire (A491).
var breathing_ticks := 0
## Mientras se copia el estado que calculó Cosmic Engine (CosmicTick), dead, hurt
## y shield no repiten sonidos ni ganchos: el núcleo ya los avisó.
var mirroring_state := false
## Muerto (rutinas 6 y 8). Lo ponen el ahogo y PlayerHealth.kill (A7).
var dead := false:
	set(v):
		var died := v and not dead and not mirroring_state
		dead = v
		# El ahogo tiene su propio sonido.
		if died and not drowning:
			sound_requested.emit(SampleNames.HURT_UNDERWATER if underwater else SampleNames.HURT)

## Daño, muerte y vidas (A7). La lógica vive en player_health.gd; aquí solo
## el estado por jugador (status_secondary y timers de S2).
## Herido (rutina 4, Obj01_Hurt).
var hurt := false:
	set(v):
		var was_hit := v and not hurt and not ice_knocked and not mirroring_state
		hurt = v
		if was_hit:
			sound_requested.emit(SampleNames.HURT)
## Encerrado en hielo (player_freeze.gd).
var frozen := false
## En el retroceso del hielo: ni suena a daño ni deja invulnerabilidad.
var ice_knocked := false
## Girando agarrado a una barra que lanza (solo dibujo: la barra lo activa y lo suelta).
var bar_spin := false
## Girando horizontal en una corriente de aire (solo dibujo).
var float_spin := false
## Arrastrado por una corriente de agua (solo dibujo: la corriente lo activa y lo suelta).
var sliding := false
## Un objeto lo lleva: va quieto de pie y solo puede saltar. El objeto lo pone y
## lo quita.
var held_still := false
## Fuera de pantalla tras morir (rutina 8, Obj01_Gone).
var gone := false
## Sin vidas: queda en la rutina 8 sin reaparecer.
var game_over := false
var lives := C.LIVES_START
var restart_countdown := 0
var invulnerable_time := 0
var invincible := false
var invincibility_time := 0
var speed_shoes := false
var speedshoes_time := 0
var feather := false
var feather_time := 0
## Escudo (PlayerHealth.SHIELD_*). Todos protegen de un golpe. Perderlo o
## cambiarlo termina su habilidad.
var shield := 0:
	set(v):
		if v != shield and not mirroring_state:
			character.shield_changed()
		shield = v
## Movimientos propios y ficha del personaje (A282, A283). Una instancia por jugador.
var character: CharacterMoves = SonicMoves.new():
	set(v):
		character = v
		if rolling:
			set_roll_radii()
		else:
			set_stand_radii()
## Identificador del personaje según su ficha (C.CHARACTER_*). Solo lectura.
var character_id: int:
	get:
		return character.id
## Habilidad de escudo en curso (CharacterMoves.shield_move). Solo lectura.
var shield_move: int:
	get:
		return character.shield_move()
## Las habilidades de escudo del personaje, o null si no tiene (las pruebas de
## dibujo las disparan sin entrada).
var _shield_moves: RefCounted:
	get:
		return character.get("shield_moves")

## Se cruzó la superficie con y_vel != 0 (salpicadura; el objeto es Fase 3).
signal water_splash(entering: bool)
## Aviso de poco aire (air_left 25, 20 y 15; en S2 suena SndID_WaterWarning).
signal air_warning
## Número de la cuenta regresiva (5..0; en S2 sale una burbuja con el número).
signal air_countdown(n: int)
## Se acabó el aire (frame del ahogo).
signal drowned

## Sonido pedido o que hay que parar (nombre de la muestra de Fusion). Se emite
## al cambiar de estado, nunca en cada tick.
signal sound_requested(name: String)
signal sound_stopped(name: String)
## Efecto pedido (nombre del objeto de Fusion), con el desfase desde el centro
## del jugador y hacia dónde mira. No hay mecanismo de efectos todavía.
signal effect_requested(name: String, offset: Vector2i, facing_left: bool)

## Consulta del borde de cámara: Callable(Rect2i) -> bool. Lo pone el Level
## (Level.touches_camera_edge). Sin función (jugador sin nivel) no hay bordes.
var wall_edge_query := Callable()
## Colgado de un Rotate Block (M == 41; A30): rueda y brazo, o null y -1. Lo
## mueve RotateWheel; aquí no corre la física de movimiento.
var hang_wheel: RotateWheel = null
var hang_arm := -1
## Colgado de una barra horizontal (A480), o null. Lo mueve HangBar.
var hang_bar: HangBar = null
## En un sacacorchos o rampa (A35): la pieza y la distancia recorrida sobre ella
## en subpíxeles. null = no. Mientras, la superficie sale de la rampa y no del
## mapa (PlayerRamps.ramp_step).
var ramp: CorkscrewRamp = null
var ramp_pos := 0
## Consulta de entrada a una rampa: Callable(Player) -> [rampa, distancia] o [].
## La pone el Level. Sin función no hay rampas.
var ramp_query := Callable()

var width_radius := C.SONIC_WIDTH_RADIUS
var height_radius := C.SONIC_HEIGHT_RADIUS

## Entrada del último tick (para animación y depuración).
var last_input := InputState.new()
## Ticks simulados.
var frame_count := 0

var _angle_slots: Array[int] = [C.SENSOR_ANGLE_INIT, C.SENSOR_ANGLE_INIT]
var _sensors := PlayerSensors.new()
## Por cambiador de capa: 1 si el centro estaba dentro el frame anterior.
var _switcher_inside := PackedByteArray()
## Estado del objeto Obj0A de la cuenta de aire (por jugador). En S2 el
## objeto no se borra al salir del agua: Sonic_Water solo reescribe id y
## subtipo al volver a entrar, así que los temporizadores CONSERVAN su fase
## entre inmersiones (se porta tal cual; ver la entrega A4).
var _air_timer := 0           # obj0a_timer (word)
var _air_number_timer := 0    # obj0a_seconds_between_numbers_timer (byte)
var _drown_timer := 0         # obj0a_time_until_freeze

## A5: true cuando un Level avanza a este jugador en su tick (Level.tick()).
## Entonces _physics_process no llama a step() (sin doble paso). Fuera de un
## nivel queda en false y el jugador se avanza solo, como antes.
var driven_by_level := false

## Estado de cámara del jugador (A5). En S2 son RAM global de Sonic; aquí son
## por jugador (regla 6c) y la cámara los lee del target.
## Desplazamiento de Camera_Y_pos_bias respecto al de defecto (h/2 - 16):
## + mira arriba, - mira abajo. 0 = bias normal.
var camera_bias_offset := 0
## false mientras algo externo dirige la mirada: mirar arriba o abajo no mueve
## la cámara y el bias vuelve al normal.
var look_moves_camera := true
## Sonic_Look_delay_counter.
var look_delay_counter := 0
## Horiz_scroll_delay_val (palabra): lo pone el spindash al soltar y lo
## descuenta la cámara (ScrollHoriz).
var horiz_scroll_delay := 0
## Sonic_Pos_Record_Buf / Sonic_Pos_Record_Index: x, y de los últimos 64
## frames. El índice apunta a la entrada que se escribe en el próximo frame.
var pos_record := PackedInt32Array()
var pos_record_index := 0


func _physics_process(_delta: float) -> void:
	if driven_by_level:
		return
	step()


## Diferencia entre el alto de pie y rodando de la ficha del personaje.
func roll_y_shift() -> int:
	return character.height_radius - character.roll_height_radius


## Aplica los radios de pie de la ficha del personaje (sin mover y_sub).
func set_stand_radii() -> void:
	width_radius = character.width_radius
	height_radius = character.height_radius


## Lo que sube el centro al ponerse de pie con los pies en su sitio: 0 si la caja
## ya era la de pie, como tras saltar rodando (A362, Sonic_ResetOnFloor de Sonic 3).
func stand_rise() -> int:
	return character.height_radius - height_radius


## Deja de rodar sin mover los pies.
func stand_up() -> void:
	var rise := stand_rise()
	rolling = false
	set_stand_radii()
	y_sub -= rise << C.SUBPIXEL_SHIFT


## Aplica los radios de rodar de la ficha del personaje (sin mover y_sub).
func set_roll_radii() -> void:
	width_radius = character.roll_width_radius
	height_radius = character.roll_height_radius


## Coloca el centro del jugador en el píxel (px, py), con subpíxel 0.
func set_pixel_position(px: int, py: int) -> void:
	x_sub = px << C.SUBPIXEL_SHIFT
	y_sub = py << C.SUBPIXEL_SHIFT
	ramp = null
	in_roll_tunnel = false
	reset_pos_record()
	_sync_node_position()


## Ver PlayerLook.reset_pos_record.
func reset_pos_record() -> void:
	PlayerLook.reset_pos_record(self)


## Ver PlayerLook.recorded_x.
func recorded_x(n: int) -> int:
	return PlayerLook.recorded_x(self, n)


func pixel_x() -> int:
	return x_sub >> C.SUBPIXEL_SHIFT


func pixel_y() -> int:
	return y_sub >> C.SUBPIXEL_SHIFT


## La entrada del tick, ya filtrada por lo que anula o cambia cada estado.
func _read_input() -> InputState:
	var input: InputState = input_source.poll() if input_source != null else InputState.new()
	if dead or hurt or drowning:
		in_roll_tunnel = false
	if control_locked or in_roll_tunnel or frozen:
		# A14 (#2088): durante la cuenta de bonos el jugador no recibe entrada.
		# A191 (#2045): tampoco dentro de un túnel.
		# A488 (#48): tampoco mientras está congelado.
		input = InputState.new()
	elif held_still:
		input = InputState.make(false, false, false, false, input.jump_pressed, input.jump_held)
	if board.riding:
		input = board.filter(input)
	return input


## Avanza un tick de física.
func step() -> void:
	var input := _read_input()
	last_input = input
	var was_grounded := grounded
	_move_tick(input)
	# A607: el terreno se acabó andando; un sólido a la altura de los pies puede
	# seguir (continues_step).
	if was_grounded and not grounded and not jumping and ysp >= 0:
		_mark_step_off()


func _move_tick(input: InputState) -> void:
	# Cosmic Engine: el resto del tick en un solo cruce, si puede.
	if CosmicTick.step(self, input):
		return
	_cancel_lost_states()
	if dead or hurt:
		balance = 0
		spring_launched = false
		blink_time = 0
		breathing_ticks = 0
		# Rutinas 4, 6 y 8 (Obj01_Hurt / _Dead / _Gone): player_health.gd.
		PlayerHealth.step_routine(self)
		_drop_float_spin()
		_sync_node_position()
		frame_count += 1
		return
	# Rebote de burbuja sobre un objeto sólido: el aterrizaje fue después del
	# step() anterior.
	character.rebound_before_move(self)
	super_form.use_button(self, input)
	# Transformándose queda quieto en el aire: ni modos ni gravedad.
	var transforming := super_form.hold()
	# obj_control $81 (ahogándose): Obj01_Control salta los modos pero
	# Sonic_Water sigue corriendo.
	if is_hanging():
		PlayerHang.hang_step(self, input)
	elif not drowning and not transforming:
		var from_x := x_sub
		var from_y := y_sub
		var on_ramp := ramp != null
		if board.riding:
			board.ride(self)
		if not grounded:
			PlayerAir.air_step(self, input)
		elif ramp != null:
			PlayerRamps.ramp_step(self, input)
		elif rolling:
			PlayerRoll.roll_step(self, input)
		else:
			PlayerGround.ground_step(self, input)
		# A257: las rampas mueven por su propio camino.
		if not on_ramp and ramp == null:
			PlayerTerrain.keep_center_out(self, from_x, from_y)
		# Rebote de burbuja sobre el terreno, en el mismo tick.
		character.rebound_after_move(self)
		character.speed_after_move(self)
	# Obj01_Display solo corre vivo y sin daño (dead puede activarse en el tick).
	blink_time = 0 if (dead or hurt) else invulnerable_time
	PlayerHealth.display_timers(self)
	super_form.spend(self)
	PlayerTerrain.layer_switchers(self)
	PlayerLook.record_pos(self)
	PlayerWater.water(self)
	PlayerWater.air_countdown(self)
	# Al aterrizar, S2 cambia la anim (Sonic_ResetOnFloor: Walk): el resorte
	# deja de dibujarse. Solo dibujo.
	if grounded:
		spring_launched = false
	if not grounded or rolling or spindash or gsp == 0:
		skidding = false
	PlayerTerrain.update_balance(self)
	board.update_pose(self)
	_drop_float_spin()
	_sync_node_position()
	frame_count += 1


## Lo propio del personaje, el agarre a la barra y la rampa se cancelan sin
## velocidad si el estado que los permite desaparece. Corre antes de cualquier
## movimiento del tick.
func _cancel_lost_states() -> void:
	character.cancel_lost_states(self)
	# El ahogo pone dead sin pasar por PlayerHealth.kill.
	if dead or drowning:
		super_form.revert()
	# #806: el daño suelta de la barra sin cambiar la velocidad; control_locked
	# (fin de acto, jefe) también suelta para no quedar atrapado.
	if is_hanging() and (dead or hurt or drowning or control_locked):
		release_hang()
	if bar_spin and (dead or hurt or drowning):
		bar_spin = false
	if sliding and (dead or drowning):
		sliding = false
	# Daño, un resorte o un objeto sacan de la rampa.
	if ramp != null and (dead or hurt or drowning or not grounded or on_object):
		ramp = null


func _drop_float_spin() -> void:
	if not float_spin:
		return
	if grounded or on_object or dead or hurt or drowning or frozen or is_hanging() \
			or spring_launched or bar_spin or character.pose() != CharacterMoves.Pose.NONE \
			or shield_move != PlayerShieldMoves.Move.NONE:
		float_spin = false


## Muestras que el original corta y relanza: no se apilan copias.
func _restart_sound(sample: String) -> void:
	sound_stopped.emit(sample)
	sound_requested.emit(sample)


## Estado de las habilidades como en un jugador recién creado (recarga del nivel
## y reaparición). No toca wall_edge_query: es el enlace con el Level.
func reset_abilities() -> void:
	if CosmicOrders.run(self, CosmicOrders.Kind.REINICIA) != CosmicOrders.NONE:
		float_spin = false
		held_still = false
		board.pose = PlayerBoard.POSE_NONE
		return
	ramp = null
	ramp_pos = 0
	in_roll_tunnel = false
	board.reset()
	super_form.revert()
	character.reset(self)
	release_hang()
	PlayerFreeze.thaw(self)
	ice_knocked = false
	bar_spin = false
	float_spin = false
	sliding = false
	held_still = false


## Ver PlayerRoll.enter_roll_tunnel.
func enter_roll_tunnel() -> void:
	PlayerRoll.enter_roll_tunnel(self)


## Ver PlayerRoll.exit_roll_tunnel.
func exit_roll_tunnel() -> void:
	PlayerRoll.exit_roll_tunnel(self)


## Los resortes terminan la habilidad de escudo en curso.
func cancel_shield_move() -> void:
	if CosmicOrders.run(self, CosmicOrders.Kind.CANCELA) == CosmicOrders.NONE:
		character.cancel()


## Colgado de una rueda o de una barra: no corre la física de movimiento.
func is_hanging() -> bool:
	return hang_wheel != null or hang_bar != null


## Ver PlayerHang.grab_hang.
func grab_hang(wheel: RotateWheel, arm: int) -> void:
	PlayerHang.grab_hang(self, wheel, arm)


## Ver PlayerHang.release_hang.
func release_hang() -> void:
	PlayerHang.release_hang(self)


## true si destruye badniks con solo tocarlos: forma Super o un impulso propio
## (CharacterMoves.is_boosting).
func is_boosting() -> bool:
	return super_form.active or character.is_boosting(self)


## Sonic_LevelBound: con la x del frame siguiente ((x + xsp) >> 8) fuera de
## [izquierda + 16, derecha + 40) se clava en el límite (subpíxel 0, xsp = 0,
## gsp = 0). Por debajo del nivel se marca fell_out y, dentro de un Level,
## KillCharacter (A7).
## El original compara sin signo; aquí con signo (x negativas no existen en
## un nivel bien armado).
func level_bound() -> void:
	if collision_map == null:
		return
	var px := (x_sub + xsp) >> C.SUBPIXEL_SHIFT
	var left := level_left + C.LEVEL_BOUND_LEFT_MARGIN
	var right_edge := level_right if level_right >= 0 else collision_map.width_px
	var right := right_edge + C.LEVEL_BOUND_RIGHT_MARGIN
	if px < left or px >= right:
		x_sub = (left if px < left else right) << C.SUBPIXEL_SHIFT
		xsp = 0
		gsp = 0
	var bottom_edge := level_bottom if level_bottom >= 0 else collision_map.height_px
	if pixel_y() > bottom_edge + C.LEVEL_BOUND_BOTTOM_MARGIN:
		fell_out = true
		# KillCharacter solo dentro de un Level (A7): las vidas y la
		# reaparición son suyas. Suelto (pruebas de física) solo se marca.
		if driven_by_level:
			PlayerHealth.kill(self)


## Ver PlayerTerrain.wall_room.
func wall_room(dir: int) -> int:
	return PlayerTerrain.wall_room(self, dir)


func _sync_node_position() -> void:
	position = Vector2(pixel_x(), pixel_y())


# --- API para objetos (A6) ----------------------------------------------------

## Copia la posición de física al nodo. El Level la llama después de los
## objetos, que pueden mover al jugador tras su step().
func sync_position() -> void:
	_sync_node_position()


## Fija el píxel x y conserva el subpíxel ("move.w d0,x_pos(a1)" de S2 solo
## escribe la palabra de píxeles).
func set_pixel_x_keep_sub(px: int) -> void:
	x_sub = (px << C.SUBPIXEL_SHIFT) | (x_sub & C.SUBPIXEL_MASK)


## Igual que set_pixel_x_keep_sub, para y.
func set_pixel_y_keep_sub(py: int) -> void:
	y_sub = (py << C.SUBPIXEL_SHIFT) | (y_sub & C.SUBPIXEL_MASK)


## A607: acaba de salir andando por el lado de un sólido. Con terreno a la
## altura de los pies sigue en el suelo; si no, queda anotado para que otro
## sólido a esa altura lo recoja en este mismo tick (continues_step).
func step_off_side() -> void:
	_mark_step_off()
	if collision_map == null:
		return
	for sx: int in [pixel_x() - width_radius, pixel_x() + width_radius]:
		var probe := PlayerTerrain._probe_floor(self, _step_off_feet, sx)
		if probe[1] and absi(probe[0]) <= C.SOLID_Y_MARGIN:
			grounded = true


func _mark_step_off() -> void:
	_step_off_frame = frame_count
	_step_off_feet = pixel_y() + height_radius


## true si los pies siguen a la altura a la que salió de un sólido en este tick.
func continues_step() -> bool:
	return _step_off_frame == frame_count \
			and absi(pixel_y() + height_radius - _step_off_feet) <= C.SOLID_Y_MARGIN


## Sonic_ResetOnFloor para objetos (RideObject_SetRide al aterrizar).
func reset_on_floor() -> void:
	PlayerAir.reset_on_floor(self)


# --- API para player_health.gd (A7) -------------------------------------------

## y > borde inferior del nivel + margin (Camera_Max_Y_pos + $E0 + margin).
## Sin mapa de colisión no hay borde.
func below_bottom(margin: int) -> bool:
	if collision_map == null:
		return false
	var bottom_edge := level_bottom if level_bottom >= 0 else collision_map.height_px
	return pixel_y() > bottom_edge + margin


## A275: y > borde inferior de la vista + margin. Sin vista (-1) nunca.
func below_view(margin: int) -> bool:
	return death_view_bottom != -1 and pixel_y() > death_view_bottom + margin


## Placeholder visual hasta la Fase 3: rectángulo del tamaño de la caja de colisión.
func _draw() -> void:
	draw_rect(Rect2(-width_radius, -height_radius, width_radius * 2 + 1, height_radius * 2 + 1), Color(0.15, 0.35, 1.0))
