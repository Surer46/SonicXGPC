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
## Bloques A2 y A3: suelo en pendientes, salto, aire, paredes, techos,
## aterrizaje (A2); rodar, spindash, modos de 360° (suelo, pared derecha,
## techo, pared izquierda), control lock (SlopeRepel), aterrizar en techos,
## Sonic_LevelBound y cambiadores de capa (A3). Cada rutina es un port de
## Sonic 2 (s2disasm, s2.asm) cuyo nombre se cita en el comentario; el orden de
## operaciones es el del original (Obj01_MdNormal, Obj01_MdRoll,
## Obj01_MdAir/Obj01_MdJump). Ángulos en unidades Mega Drive (md_trig.gd).
##
## Sólido por lado (A3): los sensores de suelo (Sonic_CheckFloor, AnglePos en
## sus 4 modos, ChkFloorEdge) usan el bit top_solid y ven celdas FULL y
## TOP_ONLY; paredes, techos y CalcRoomInFront usan lrb_solid y solo ven FULL.
## Una celda que no es sólida para el sensor cuenta como vacía y no escribe su
## ángulo (FindFloor: btst d5,d4).
##
## Agua (A4): water_level es del nivel (WaterLevel, o null si el acto no tiene
## agua). Sonic_Water corre al final del frame (Obj01_Control, tras el modo):
## cambia el bit underwater y aplica las velocidades de entrada/salida. Con
## underwater, cada rutina usa los valores de Sonic 2 bajo el agua (en S2 son
## la RAM Sonic_top_speed/acceleration/deceleration; aquí se eligen por el
## bit, por jugador). Después corre la cuenta de aire (Obj0A, subtipo $81) y,
## al ahogarse, Obj0A_PlayerHasDrowned. Señales sin sonido ni gráficos.
##
## Nivel y cámara (A5): dentro de un Level, driven_by_level = true y solo el
## tick del nivel llama a step() (agua -> jugadores -> cámara). El jugador
## lleva el estado de cámara de S2 que es suyo: Sonic_RecordPos (pos_record),
## Camera_Y_pos_bias (camera_bias_offset) con Sonic_Lookup / Sonic_Duck /
## Obj01_ResetScr, y Horiz_scroll_delay_val del spindash.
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
## también se calcula en _move(), antes de arriba/abajo, porque en S2
## Sonic_Balance salta Sonic_Lookup / Sonic_Duck (no se agacha, no hay
## spindash y la cámara no se mueve en el borde).

const C = preload("res://engine/physics_constants.gd")

## Ranuras de ángulo de los sensores (Primary_Angle / Secondary_Angle de S2).
## Son por jugador (regla 6c): en S2 son RAM global.
const SLOT_PRIMARY := PlayerSensors.SLOT_PRIMARY
const SLOT_SECONDARY := PlayerSensors.SLOT_SECONDARY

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
## derecha; -1 = borde a la izquierda. Lo calcula _update_balance() en _move()
## (antes de arriba/abajo, para impedir agacharse, el spindash y mover la
## cámara en el borde) y al final del tick. No toca posición, velocidades,
## ángulo ni sensores.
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
## true = usa los cambiadores de capa del mapa de colisión (_layer_switchers,
## A3). Un Level con layout lo pone en false: entonces los cambiadores son
## objetos del layout (LayerSwitcher) y no se aplican dos veces.
var use_map_switchers := true

## Límites del nivel en píxeles (Camera_Min_X_pos, ancho y alto del nivel).
## -1 = usar el tamaño del mapa de colisión.
var level_left := 0
var level_right := -1
var level_bottom := -1

## Agua del nivel (A4). null = el acto no tiene agua: nunca bajo el agua.
var water_level: WaterLevel = null
## Bajo el agua (bit 6 de status en S2).
var underwater := false
## Segundos de aire (air_left). Se repone a AIR_START al entrar, al salir y al
## ahogarse (ResumeMusic).
var air_left := C.AIR_START
## Ahogándose: input y modos bloqueados (obj_control = $81), el jugador cae
## sin colisión durante DROWN_FREEZE_FRAMES frames.
var drowning := false
## Muerto (rutinas 6 y 8). Lo ponen el ahogo y PlayerHealth.kill (A7).
var dead := false:
	set(v):
		var died := v and not dead
		dead = v
		# El ahogo tiene su propio sonido.
		if died and not drowning:
			sound_requested.emit(SampleNames.HURT_UNDERWATER if underwater else SampleNames.HURT)

## Daño, muerte y vidas (A7). La lógica vive en player_health.gd; aquí solo
## el estado por jugador (status_secondary y timers de S2).
## Herido (rutina 4, Obj01_Hurt).
var hurt := false:
	set(v):
		var was_hit := v and not hurt
		hurt = v
		if was_hit:
			sound_requested.emit(SampleNames.HURT)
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
## Escudo (PlayerHealth.SHIELD_*). Todos protegen de un golpe. Perderlo o
## cambiarlo termina su habilidad.
var shield := 0:
	set(v):
		if v != shield:
			cancel_shield_move()
		shield = v
## Habilidad de escudo en curso (PlayerShieldMoves.Move). Solo lectura.
var shield_move: PlayerShieldMoves.Move:
	get:
		return _shield_moves.move
var _shield_moves := PlayerShieldMoves.new()

## Se cruzó la superficie con y_vel != 0 (salpicadura; el objeto es Fase 3).
signal water_splash(entering: bool)
## Aviso de poco aire (air_left 25, 20 y 15; en S2 suena SndID_WaterWarning).
signal air_warning
## Número de la cuenta regresiva (5..0; en S2 sale una burbuja con el número).
signal air_countdown(n: int)
## Se acabó el aire (frame del ahogo).
signal drowned

## Habilidades propias de Sonic (A17). Todo el estado es de la instancia (6c).
## Sonido pedido o que hay que parar (nombre de la muestra de Fusion). Se emite
## al cambiar de estado, nunca en cada tick.
signal sound_requested(name: String)
signal sound_stopped(name: String)
## Efecto pedido (nombre del objeto de Fusion), con el desfase desde el centro
## del jugador y hacia dónde mira. No hay mecanismo de efectos todavía.
signal effect_requested(name: String, offset: Vector2i, facing_left: bool)

## Cargando el peel-out (M == 199 en Fusion) y su contador (CS.G).
var peelout := false
var peelout_counter := 0
## Pegado a una pared de salto (M == 49) y contador "walljump" (30 -> 0).
var wall_stuck := false
var walljump_counter := 0
## Lado de la pared a la que está pegado: -1 izquierda, 1 derecha.
var wall_side := 0
## Distancia en px del sensor lateral a la pared agarrada (solo lectura para dibujo).
var wall_gap := 0
## Consulta del borde de cámara: Callable(Rect2i) -> bool. Lo pone el Level
## (Level.touches_camera_edge). Sin función (jugador sin nivel) no hay bordes.
var wall_edge_query := Callable()
## Contador "chaos dash" y bandera de "una vez por racha" (Special -7).
var chaos_dash_counter := 0
var chaos_dash_fired := false
## Colgado de un Rotate Block (M == 41; A30): rueda y brazo, o null y -1. Lo
## mueve RotateWheel; aquí no corre la física de movimiento.
var hang_wheel: RotateWheel = null
var hang_arm := -1
## En un sacacorchos o rampa (A35): la pieza y la distancia recorrida sobre ella
## en subpíxeles. null = no. Mientras, la superficie sale de la rampa y no del
## mapa (_ramp_step).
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


## Coloca el centro del jugador en el píxel (px, py), con subpíxel 0.
func set_pixel_position(px: int, py: int) -> void:
	x_sub = px << C.SUBPIXEL_SHIFT
	y_sub = py << C.SUBPIXEL_SHIFT
	ramp = null
	in_roll_tunnel = false
	reset_pos_record()
	_sync_node_position()


## Llena el registro de posiciones con la posición actual e índice 0, como
## Obj01_Init (s2.asm: "move.w #0,(Sonic_Pos_Record_Index)" y 64 llamadas a
## Sonic_RecordPos). Se llama al colocar al jugador (aparecer o teletransporte).
func reset_pos_record() -> void:
	pos_record.resize(C.POS_RECORD_ENTRIES * 2)
	for i in C.POS_RECORD_ENTRIES:
		pos_record[i * 2] = pixel_x()
		pos_record[i * 2 + 1] = pixel_y()
	pos_record_index = 0
	horiz_scroll_delay = 0


## x del registro de hace n frames (0 = la de este frame). Solo válida
## después del step() del frame.
func recorded_x(n: int) -> int:
	var i := (pos_record_index - 1 - n) & (C.POS_RECORD_ENTRIES - 1)
	return pos_record[i * 2]


func pixel_x() -> int:
	return x_sub >> C.SUBPIXEL_SHIFT


func pixel_y() -> int:
	return y_sub >> C.SUBPIXEL_SHIFT


## Avanza un tick de física.
func step() -> void:
	var input: InputState = input_source.poll() if input_source != null else InputState.new()
	if dead or hurt or drowning:
		in_roll_tunnel = false
	if control_locked or in_roll_tunnel:
		# A14 (#2088): durante la cuenta de bonos el jugador no recibe entrada.
		# A191 (#2045): tampoco dentro de un túnel.
		input = InputState.new()
	last_input = input
	# Las habilidades de A17 se cancelan sin velocidad si el estado que las
	# permite desaparece (daño, muerte, ahogo, perder el suelo, rodar).
	if peelout and (dead or hurt or drowning or not grounded or rolling):
		_cancel_peelout()
	if wall_stuck and (dead or hurt or drowning or grounded):
		_release_wall()
	# #806: el daño suelta de la barra sin cambiar la velocidad; control_locked
	# (fin de acto, jefe) también suelta para no quedar atrapado.
	if hang_wheel != null and (dead or hurt or drowning or control_locked):
		release_hang()
	# Daño, un resorte o un objeto sacan de la rampa.
	if ramp != null and (dead or hurt or drowning or not grounded or on_object):
		ramp = null
	if dead or hurt:
		balance = 0
		spring_launched = false
		blink_time = 0
		chaos_dash_counter = 0
		chaos_dash_fired = false
		# Rutinas 4, 6 y 8 (Obj01_Hurt / _Dead / _Gone): player_health.gd.
		PlayerHealth.step_routine(self)
		_sync_node_position()
		frame_count += 1
		return
	# Rebote de burbuja sobre un objeto sólido: el aterrizaje fue después del
	# step() anterior.
	_shield_moves.bounce(self)
	_shield_moves.check_external_bounce(self)
	# obj_control $81 (ahogándose): Obj01_Control salta los modos pero
	# Sonic_Water sigue corriendo.
	if hang_wheel != null:
		_hang_step(input)
	elif not drowning:
		if not grounded:
			_air_step(input)
		elif ramp != null:
			PlayerRamps.ramp_step(self, input)
		elif rolling:
			_roll_step(input)
		else:
			_ground_step(input)
		# Rebote de burbuja sobre el terreno, en el mismo tick.
		_shield_moves.bounce(self)
		_chaos_dash()
	# Obj01_Display solo corre vivo y sin daño (dead puede activarse en el tick).
	blink_time = 0 if (dead or hurt) else invulnerable_time
	PlayerHealth.display_timers(self)
	_layer_switchers()
	_record_pos()
	_water()
	_air_countdown()
	# Al aterrizar, S2 cambia la anim (Sonic_ResetOnFloor: Walk): el resorte
	# deja de dibujarse. Solo dibujo.
	if grounded:
		spring_launched = false
	if not grounded or rolling or spindash or gsp == 0:
		skidding = false
	_update_balance()
	_sync_node_position()
	frame_count += 1


## Sonic_Balance (s2.asm, Sonic_Move; SPG: Balancing). Solo escribe balance:
## no toca posición, velocidades, ángulo, grounded ni las ranuras de ángulo
## (los sensores usan su propia salida de ángulo). Corre dos veces por tick:
## en _move(), antes de arriba/abajo, con la posición previa al movimiento
## (en S2 Sonic_Balance salta Sonic_Lookup / Sonic_Duck y llama a
## Obj01_ResetScr, así que impide agacharse, el spindash y mover la cámara
## en el borde), y al final del tick con el estado ya movido (lo que lee el
## dibujo); con gsp == 0 la posición solo cambia por el ajuste de AnglePos.
## Condiciones de Sonic_Move para llegar a Sonic_Balance: Obj01_MdNormal (en
## el suelo, sin rodar), sin move_lock, suelo plano ((ángulo + $20) & $C0 ==
## 0) e inertia == 0. Además, sin rodar ni cargar spindash. No se excluye
## ducking: Sonic_Balance corre antes de Sonic_Duck y lo impide (_move).
## - Sobre un objeto (bit 3 de status): d1 = width_pixels + x - x_obj; borde
##   a la izquierda si d1 < 2, a la derecha si d1 >= width_pixels*2 - 2.
##   El "tst.b status(a1) / bmi" de S2 (objeto marcado) no se porta.
## - En el terreno: ChkFloorEdge (sensor en x, y + radio_y) debe dar $C o más.
##   Luego "cmpi.b #3,next_tilt": el sensor A/B de la derecha (x + radio_x)
##   no encontró celda (su ángulo sigue en el valor inicial) -> borde a la
##   derecha; si no, el de la izquierda (tilt) -> borde a la izquierda.
func _update_balance() -> void:
	balance = 0
	if not grounded or rolling or spindash or drowning:
		return
	if move_lock != 0 or gsp != 0:
		return
	if ((ground_angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK) != 0:
		return
	if on_object:
		var obj := standing_on as LevelObject
		if obj == null:
			return
		var d1 := obj.width_pixels + pixel_x() - obj.x
		if d1 < C.BALANCE_OBJECT_MARGIN:
			balance = -1
		elif d1 >= obj.width_pixels * 2 - C.BALANCE_OBJECT_MARGIN:
			balance = 1
		return
	if collision_map == null:
		return
	var feet := pixel_y() + height_radius
	var px := pixel_x()
	if _probe_floor(feet, px)[0] < C.BALANCE_MIN_FLOOR_DISTANCE:
		return
	if not _probe_floor(feet, px + width_radius)[1]:
		balance = 1
	elif not _probe_floor(feet, px - width_radius)[1]:
		balance = -1


## Sensor de suelo de solo lectura (FindFloor con top_solid, hacia abajo):
## [distancia, encontró celda]. No toca _angle_slots.
func _probe_floor(sy: int, sx: int) -> Array:
	var out := [null]
	var d := TileSensor.find_floor(collision_map, collision_layer_index, true, sy, sx, C.TILE_SIZE, false, true, out)
	return [d, out[0] != null]


## Sonic_RecordPos (s2.asm L36409): Obj01_Control la llama después del modo y
## antes de Sonic_Water, también ahogándose (obj_control solo salta el modo).
func _record_pos() -> void:
	if pos_record.size() != C.POS_RECORD_ENTRIES * 2:
		reset_pos_record()
	pos_record[pos_record_index * 2] = pixel_x()
	pos_record[pos_record_index * 2 + 1] = pixel_y()
	pos_record_index = (pos_record_index + 1) & (C.POS_RECORD_ENTRIES - 1)


# --- Bias de cámara (Sonic_Lookup / Sonic_Duck / *_ResetScr) -----------------

## Obj01_ResetScr_Part2 (y Roll_/Jump_/Spindash_ResetScr): el bias vuelve 2 px
## por frame hacia el de defecto. No toca el contador.
func _reset_scr_part2() -> void:
	if camera_bias_offset > 0:
		camera_bias_offset -= C.LOOK_BIAS_STEP
	elif camera_bias_offset < 0:
		camera_bias_offset += C.LOOK_BIAS_STEP


## Obj01_ResetScr: contador a 0 y bias hacia el de defecto.
func _reset_scr() -> void:
	look_delay_counter = 0
	_reset_scr_part2()


## Sonic_Lookup / Sonic_Duck (s2.asm L36797 / L36811): con arriba (o abajo)
## sostenido cuenta hasta $78 frames y luego mueve el bias 2 px por frame
## hasta +104 (o -88). Antes de llegar a $78 el bias sigue volviendo
## (ResetScr_Part2). Sin arriba ni abajo: Obj01_ResetScr.
func _lookup(input: InputState) -> void:
	if not look_moves_camera or (not input.up and not input.down):
		_reset_scr()
		return
	look_delay_counter += 1
	if look_delay_counter < C.LOOK_DELAY_FRAMES:
		_reset_scr_part2()
		return
	look_delay_counter = C.LOOK_DELAY_FRAMES
	if input.up:
		if camera_bias_offset != C.LOOK_UP_MAX_OFFSET:
			camera_bias_offset += C.LOOK_BIAS_STEP
	elif camera_bias_offset != C.LOOK_DOWN_MIN_OFFSET:
		camera_bias_offset -= C.LOOK_BIAS_STEP


# --- Suelo (Obj01_MdNormal) ---------------------------------------------------

## Orden de Obj01_MdNormal: Sonic_CheckSpindash (si carga o suelta, termina
## el frame) -> Sonic_Jump (si salta, termina el frame) -> Sonic_SlopeResist ->
## Sonic_Move (MoveLeft, MoveRight, fricción, Traction, CheckWallsOnGround) ->
## Sonic_Roll -> Sonic_LevelBound -> ObjectMove -> AnglePos -> SlopeRepel.
func _ground_step(input: InputState) -> void:
	if peelout or _try_peelout(input):
		_peelout_step(input)
		return
	if _check_spindash(input):
		return
	if input.jump_pressed and _jump():
		return
	_slope_resist()
	_move(input)
	_roll(input)
	_level_bound()
	var x0 := x_sub
	var y0 := y_sub
	var angle0 := ground_angle
	var sink0 := _head_sink()
	var dx := xsp
	var dy := ysp
	x_sub += dx
	y_sub += dy
	if PlayerRamps.try_ramp(self):
		return
	if _angle_pos():
		_ground_substep_retry(x0, y0, angle0, dx, dy, false)
	_body_clip_guard(x0, y0, angle0, sink0)
	_slope_repel()


## Orden de Obj01_MdRoll: Sonic_Jump -> Sonic_RollRepel -> Sonic_RollSpeed
## (frenado, fricción, desenrollar, SetRollSpeeds, CheckWallsOnGround) ->
## Sonic_LevelBound -> ObjectMove -> AnglePos -> SlopeRepel.
func _roll_step(input: InputState) -> void:
	if input.jump_pressed and _jump():
		return
	_roll_repel()
	_roll_speed(input)
	_level_bound()
	var x0 := x_sub
	var y0 := y_sub
	var angle0 := ground_angle
	var sink0 := _head_sink()
	var dx := xsp
	var dy := ysp
	x_sub += dx
	y_sub += dy
	if PlayerRamps.try_ramp(self):
		return
	if _angle_pos():
		_ground_substep_retry(x0, y0, angle0, dx, dy, true)
	_body_clip_guard(x0, y0, angle0, sink0)
	_slope_repel()


## A51: si _angle_pos descartó el ajuste por dist < GROUND_SNAP_MIN_DISTANCE
## (Sonic quedó hundido tras un paso grande, p. ej. al pasar de rampa rápida a
## suelo plano), repite el desplazamiento desde (x0, y0, angle0) en subpasos de
## a lo sumo SUBSTEP_MAX_PX, recalculando xsp/ysp desde gsp si cambia el ángulo.
func _ground_substep_retry(x0: int, y0: int, angle0: int, dx: int, dy: int, cap_roll_xsp: bool) -> void:
	var steps := _substep_count(dx, dy)
	x_sub = x0
	y_sub = y0
	ground_angle = angle0
	var cur_dx := dx
	var cur_dy := dy
	for i in steps:
		var good_x := x_sub
		var good_y := y_sub
		var good_angle := ground_angle
		x_sub += _substep_delta(cur_dx, i, steps)
		y_sub += _substep_delta(cur_dy, i, steps)
		var prev_angle := ground_angle
		if _angle_pos():
			if _center_in_solid():
				x_sub = good_x
				y_sub = good_y
				ground_angle = good_angle
				gsp = 0
				xsp = 0
				ysp = 0
				return
			continue
		if not grounded:
			return
		if ground_angle != prev_angle:
			_traction()
			if cap_roll_xsp:
				xsp = clampi(xsp, -C.ROLL_X_SPEED_CAP, C.ROLL_X_SPEED_CAP)
			cur_dx = xsp
			cur_dy = ysp


## True si el centro (pixel_x, pixel_y) cae dentro de una celda sólida FULL.
func _center_in_solid() -> bool:
	if collision_map == null:
		return false
	var px := pixel_x()
	var py := pixel_y()
	var t := collision_map.get_cell_at(collision_layer_index, px, py)
	if t == null or not t.is_solid_all_sides():
		return false
	var h := t.heights[px & C.TILE_MASK]
	var ry := py & C.TILE_MASK
	if h > 0:
		return ry >= C.TILE_SIZE - h
	if h < 0:
		return ry < -h
	return false


## A50: defecto del original que no se migra (S2 no mira el techo en el suelo).
## Si tras moverse y ajustarse al suelo (modo suelo) un techo o saliente deja el
## centro del cuerpo dentro del sólido, se deshace el avance de este tick y se
## detiene como contra una pared. Una cabeza que apenas roza un techo bajo (menos
## de height_radius - BODY_CLIP_MARGIN px) sigue permitida, como en S2.
func _body_clip_guard(x0: int, y0: int, angle0: int, sink0: int) -> void:
	if not grounded or on_object or _round_quadrant(ground_angle) != 0:
		return
	var sink := _head_sink()
	# Solo si se hunde más que antes de moverse: así, ya dentro, puede salir.
	if sink < height_radius - C.BODY_CLIP_MARGIN or sink <= sink0:
		return
	x_sub = x0
	y_sub = y0
	ground_angle = angle0
	grounded = true
	xsp = 0
	ysp = 0
	gsp = 0
	pushing = true


## Píxeles que la cabeza está hundida en el sólido (<= 0 si no). No toca _angle_slots.
func _head_sink() -> int:
	var saved := _angle_slots.duplicate()
	var c := _sensors.check_ceiling(collision_map, collision_layer_index, pixel_x(), pixel_y(), width_radius, height_radius, _angle_slots)
	_angle_slots = saved
	return -c.x


## Número de subpasos para un desplazamiento (vx, vy) en subpíxeles (A47).
## Por debajo o igual a SUBSTEP_MAX_SUB devuelve 1 (sin cambios).
static func _substep_count(vx: int, vy: int) -> int:
	var max_v := maxi(absi(vx), absi(vy))
	if max_v <= C.SUBSTEP_MAX_SUB:
		return 1
	return (max_v + C.SUBSTEP_MAX_SUB - 1) / C.SUBSTEP_MAX_SUB


## Reparto entero exacto de total en steps subpasos (la suma es siempre total).
static func _substep_delta(total: int, i: int, steps: int) -> int:
	return (total * (i + 1)) / steps - (total * i) / steps


# --- Sacacorchos y rampas (delegado a player_ramps.gd, A53) -------------------

func _ramp_place() -> void:
	PlayerRamps.ramp_place(self)


## Sonic_Move. Con move_lock no se lee izquierda/derecha ni se agacha, pero la
## fricción sí mira los botones sostenidos (Obj01_UpdateSpeedOnGround usa
## Ctrl_1_Held_Logical sin mirar move_lock).
## Bias de cámara (A5): move_lock, pendiente o gsp != 0 -> Obj01_ResetScr;
## quieto en plano -> Sonic_Lookup / Sonic_Duck.
func _move(input: InputState) -> void:
	_update_skid(input)
	if move_lock != 0:
		_reset_scr()
	else:
		if input.left:
			_move_left()
		if input.right:
			_move_right()
		if input.left or input.right:
			ducking = false
		# Quieto en suelo plano: anim Wait; con abajo (y sin arriba), Duck
		# (Sonic_Lookup / Sonic_Duck). Sonic_Balance (s2.asm, Sonic_Move)
		# corre ANTES, con la posición previa al movimiento, igual que en
		# S2: en el borde (balance != 0) salta Sonic_Lookup / Sonic_Duck y
		# llama a Obj01_ResetScr, así que no se agacha (sin ducking no hay
		# spindash) y la cámara no se mueve con arriba/abajo. El equilibrio
		# sigue siendo solo dibujo; lo único que afecta a la física es ese
		# salto de Lookup/Duck.
		if ((ground_angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK) == 0 and gsp == 0:
			_update_balance()
			if balance != 0:
				ducking = false
				_reset_scr()
			else:
				ducking = input.down and not input.up
				_lookup(input)
		else:
			_reset_scr()
	if not input.left and not input.right:
		_friction()
	_traction()
	_check_walls_on_ground()


## Empieza a frenar al pulsar contra el movimiento a velocidad alta y sigue
## mientras se mantenga.
func _update_skid(input: InputState) -> void:
	var against := (gsp > 0 and input.left and not input.right) or (gsp < 0 and input.right and not input.left)
	var now := move_lock == 0 and against and (skidding or absi(gsp) >= C.SKID_MIN_SPEED)
	if now and not skidding:
		sound_requested.emit(SampleNames.SKID)
	skidding = now


## Sonic_Roll: con |gsp| >= $80, sin izquierda/derecha y con abajo, empieza a
## rodar (radios 14/7, y += 5). El "gsp = $200 si gsp == 0" de Obj01_DoRoll
## no se alcanza desde aquí (exige |gsp| >= $80) y no se porta.
func _roll(input: InputState) -> void:
	if absi(gsp) < C.ROLL_MIN_SPEED:
		return
	if input.left or input.right or not input.down:
		return
	if rolling:
		return
	_start_rolling()
	_restart_sound(SampleNames.SPIN)


## Muestras que el original corta y relanza: no se apilan copias.
func _restart_sound(sample: String) -> void:
	sound_stopped.emit(sample)
	sound_requested.emit(sample)


func _start_rolling() -> void:
	rolling = true
	ducking = false
	width_radius = C.SONIC_ROLL_WIDTH_RADIUS
	height_radius = C.SONIC_ROLL_HEIGHT_RADIUS
	y_sub += C.ROLL_Y_SHIFT << C.SUBPIXEL_SHIFT


## Sonic_RollRepel: d0 = (sin * $50) >> 8; si va contra el movimiento
## (cuesta arriba) se divide con asr 2. No actúa en techos. No mira gsp == 0.
func _roll_repel() -> void:
	if ((ground_angle + C.SLOPE_RESIST_OFFSET) & 0xFF) >= C.SLOPE_RESIST_LIMIT:
		return
	var d := (MdTrig.sin_md(ground_angle) * C.SLOPE_FACTOR_ROLL_DOWN) >> C.SUBPIXEL_SHIFT
	if gsp >= 0:
		if d < 0:
			d >>= C.ROLL_REPEL_UP_SHIFT
	elif d >= 0:
		d >>= C.ROLL_REPEL_UP_SHIFT
	gsp += d


## Sonic_RollSpeed + Sonic_SetRollSpeeds.
func _roll_speed(input: InputState) -> void:
	_roll_input_friction(input)
	_roll_stop_if_still()
	_reset_scr_part2()   # Obj01_Roll_ResetScr, antes de Sonic_SetRollSpeeds
	ysp = (gsp * MdTrig.sin_md(ground_angle)) >> C.SUBPIXEL_SHIFT
	xsp = clampi((gsp * MdTrig.cos_md(ground_angle)) >> C.SUBPIXEL_SHIFT, -C.ROLL_X_SPEED_CAP, C.ROLL_X_SPEED_CAP)
	_check_walls_on_ground()


## Frenado con la dirección contraria y fricción de rodar.
func _roll_input_friction(input: InputState) -> void:
	if move_lock == 0:
		if input.left:
			_roll_left()
		if input.right:
			_roll_right()
	# Fricción de rodar ($6 = aceleración / 2; bajo el agua 3) hacia 0, siempre.
	var rf := C.UW_ROLL_FRICTION if underwater else (C.SHOES_ROLL_FRICTION if speed_shoes else C.ROLL_FRICTION)
	if gsp > 0:
		gsp = maxi(gsp - rf, 0)
	elif gsp < 0:
		gsp = mini(gsp + rf, 0)


func _roll_stop_if_still() -> void:
	if gsp == 0 and not in_roll_tunnel:
		# Sonic_CheckRollStop: se desenrolla (radios 19/9, y -= 5).
		rolling = false
		width_radius = C.SONIC_WIDTH_RADIUS
		height_radius = C.SONIC_HEIGHT_RADIUS
		y_sub -= C.ROLL_Y_SHIFT << C.SUBPIXEL_SHIFT


## Sonic_RollLeft: rodando a la derecha, frena $20; si gsp < $20 (sub.w con
## acarreo) pasa a -$80. Quieto o a la izquierda: solo mira a la izquierda.
func _roll_left() -> void:
	if gsp <= 0:
		facing_left = true
		return
	if gsp < C.ROLL_DECEL:
		gsp = -C.ROLL_DECEL_QUIRK_SPEED
	else:
		gsp -= C.ROLL_DECEL


## Sonic_RollRight: rodando a la izquierda, frena $20; si gsp >= -$20 (add.w
## con acarreo) pasa a +$80. Quieto o a la derecha: solo mira a la derecha.
func _roll_right() -> void:
	if gsp >= 0:
		facing_left = false
		return
	if gsp >= -C.ROLL_DECEL:
		gsp = C.ROLL_DECEL_QUIRK_SPEED
	else:
		gsp += C.ROLL_DECEL


## Sonic_CheckSpindash / Sonic_UpdateSpindash. Devuelve true si el frame
## termina aquí (addq.l #4,sp): solo corren Sonic_LevelBound y AnglePos.
## Al soltar pone el retraso de cámara de la rama original (sin fixBugs):
## Horiz_scroll_delay_val = $2000 - (((gsp - $800) * 2) & $1F00), con gsp
## antes de negarlo. Cargando y soltando corre Obj01_Spindash_ResetScr; al
## empezar a cargar no.
func _check_spindash(input: InputState) -> bool:
	if spindash:
		if not input.down:
			# Soltar: radios de rodar, y += 5, gsp de SpindashSpeeds.
			spindash = false
			_start_rolling()
			gsp = C.SPINDASH_BASE_SPEED + C.SPINDASH_SPEED_STEP * (spindash_counter >> C.SPINDASH_CHARGE_INDEX_SHIFT)
			horiz_scroll_delay = C.SPINDASH_CAMERA_DELAY_BASE - (((gsp - C.SPINDASH_BASE_SPEED) * 2) & C.SPINDASH_CAMERA_DELAY_MASK)
			if facing_left:
				gsp = -gsp
			sound_stopped.emit(SampleNames.SPINDASH)
			sound_requested.emit(SampleNames.SPINDASH_RELEASE)
		else:
			# Cargando: decae (lsr #5) y cada salto suma $200 (tope $800).
			if spindash_counter != 0:
				spindash_counter -= spindash_counter >> C.SPINDASH_DECAY_SHIFT
			if input.jump_pressed:
				spindash_counter = mini(spindash_counter + C.SPINDASH_CHARGE_ADD, C.SPINDASH_CHARGE_MAX)
				_restart_sound(SampleNames.SPINDASH)
		_reset_scr_part2()   # Obj01_Spindash_ResetScr
	else:
		if not ducking or not input.jump_pressed:
			return false
		spindash = true
		spindash_counter = 0
		ducking = false
		_restart_sound(SampleNames.SPINDASH)
	_level_bound()
	_angle_pos()
	return true


# --- Peel-out (A17; G3 #37-#48 de Final Fall, docs/eventos/final-fall-a17.txt) -----

## Estado de las tres habilidades como en un jugador recién creado (recarga del
## nivel y reaparición). No toca wall_edge_query: es el enlace con el Level.
func reset_abilities() -> void:
	peelout = false
	peelout_counter = 0
	wall_stuck = false
	walljump_counter = 0
	wall_side = 0
	wall_gap = 0
	chaos_dash_counter = 0
	chaos_dash_fired = false
	ramp = null
	ramp_pos = 0
	in_roll_tunnel = false
	_shield_moves.reset()
	release_hang()


## A191 (#2043/#2045/#2046): entra en un túnel. Se cancela la carga en curso y
## queda rodando.
func enter_roll_tunnel() -> void:
	in_roll_tunnel = true
	_cancel_peelout()
	spindash = false
	spindash_counter = 0
	ducking = false
	skidding = false
	if not rolling:
		_start_rolling()
	sound_requested.emit(SampleNames.SPINDASH)


## A191 (#2042): sale del túnel y recupera el control; sigue rodando.
func exit_roll_tunnel() -> void:
	in_roll_tunnel = false
	sound_requested.emit(SampleNames.DASH)


## Los resortes terminan la habilidad de escudo en curso.
func cancel_shield_move() -> void:
	_shield_moves.cancel()


## Mirando arriba (M == 2): como _move(), quieto en suelo plano, sin move_lock,
## sin equilibrio, con arriba (y sin abajo, izquierda ni derecha).
func _looking_up(input: InputState) -> bool:
	if input.left or input.right:
		return false
	if not grounded or rolling or spindash or ducking or move_lock != 0 or gsp != 0 or balance != 0:
		return false
	if ((ground_angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK) != 0:
		return false
	return input.up and not input.down


## #37: salto pulsado mirando arriba en el suelo -> carga (M = 199) y suena.
## Va antes del spindash: abajo + salto (ducking) sigue siendo el spindash.
func _try_peelout(input: InputState) -> bool:
	if not input.jump_pressed or not _looking_up(input):
		return false
	peelout = true
	peelout_counter = 0
	_restart_sound(C.PEELOUT_CHARGE_SOUND)
	return true


## #38-#48. Cada tick de carga: CS.G += 1, B = 0 (sin caminar). Con el contador
## ya sumado: al pasar de PEELOUT_CHARGE_TICKS suena "dash" y sale "Peel Out
## Boom" (#45, una vez); al soltar arriba, > 80 sale con B = Q * 12 (#39) y si
## no se cancela (#40; el hueco de G == 80 se cancela, ver DECISIONES.md).
## El tick de inicio ya cuenta (#37 y #38 corren en el mismo tick).
## Como el spindash, el tick termina en Sonic_LevelBound y AnglePos.
func _peelout_step(input: InputState) -> void:
	peelout_counter += 1
	gsp = 0
	xsp = 0
	if peelout_counter == C.PEELOUT_CHARGE_TICKS + 1:
		sound_requested.emit(C.PEELOUT_DASH_SOUND)
		effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, facing_left)
	if not input.up:
		var launch := peelout_counter > C.PEELOUT_CHARGE_TICKS
		peelout = false
		peelout_counter = 0
		if launch:
			gsp = -C.PEELOUT_SPEED if facing_left else C.PEELOUT_SPEED
	elif peelout_counter > C.PEELOUT_DUST_MIN_TICKS:
		effect_requested.emit(C.PEELOUT_DUST_EFFECT, Vector2i(0, C.PEELOUT_DUST_OFFSET_Y), facing_left)
	# Cargando no se mira arriba (M == 199, no 2): el bias vuelve, como en el
	# spindash.
	_reset_scr_part2()
	_level_bound()
	_angle_pos()


## Cancela la carga sin velocidad (se perdió el suelo, daño, muerte...).
func _cancel_peelout() -> void:
	peelout = false
	peelout_counter = 0


# --- Salto de pared (A17; G75 #595/#596 y G85 #707-#714) ---------------------------

## Distancia del sensor lateral del lado side (-1 izquierda, 1 derecha) a la
## pared (0 = último píxel libre; negativa = dentro del sólido). Restaura la
## ranura de ángulo primaria: la consulta no debe cambiar la física.
func _wall_dist(side: int) -> int:
	var saved: int = _angle_slots[SLOT_PRIMARY]
	var d := _sensors.check_left_wall_dist(collision_map, collision_layer_index, pixel_x(), pixel_y(), _angle_slots) if side < 0 else _sensors.check_right_wall_dist(collision_map, collision_layer_index, pixel_x(), pixel_y(), _angle_slots)
	_angle_slots[SLOT_PRIMARY] = saved
	return d


## Rectángulo del sensor grande del lado side, en píxeles, para la consulta del
## borde (SensorLeftBig / SensorRightBig contra Obj('Active 27')).
func _wall_sensor_rect(side: int) -> Rect2i:
	var m := C.WALLJUMP_SENSOR_MARGIN
	var sx := pixel_x() + side * C.PUSH_SENSOR_DISTANCE
	var x0 := sx if side > 0 else sx - m
	return Rect2i(x0, pixel_y() - height_radius, m + 1, height_radius * 2)


## El sensor del lado side toca el borde izquierdo o derecho de la cámara, donde
## el original recorta los sensores (#365, #375) y está el marco "Active 27".
func _at_camera_edge(side: int) -> bool:
	return wall_edge_query.is_valid() and bool(wall_edge_query.call(_wall_sensor_rect(side)))


## #595/#596 (decisión de Zuy, 2026-12-08, A32): en el aire, en salto, con una
## pulsación nueva del salto (jump_pressed) y un sensor lateral tocando una
## pared fuera del borde de cámara (!overlapping Active 27): se pega
## (B = G = 0, M = 49) y el contador "walljump" = 30. El original no filtra el
## ángulo de la pared.
func _try_wall_stick(input: InputState) -> bool:
	if not jumping or not input.jump_pressed:
		return false
	var dl := _wall_dist(-1)
	var dr := _wall_dist(1)
	var left := dl <= C.WALLJUMP_SENSOR_MARGIN and not _at_camera_edge(-1)
	var right := dr <= C.WALLJUMP_SENSOR_MARGIN and not _at_camera_edge(1)
	if not (left or right):
		return false
	# Mira a la pared desde este tick (#708/#709; con las dos, gana la derecha).
	wall_side = 1 if right else -1
	wall_gap = dr if right else dl
	facing_left = not right
	wall_stuck = true
	walljump_counter = C.WALLJUMP_STICK_TICKS
	xsp = 0
	ysp = 0
	gsp = 0
	sound_requested.emit(C.WALLJUMP_STICK_SOUND)
	return true


## #707-#714, un tick pegado. Devuelve true si el tick termina aquí (sigue pegado
## sin gravedad, o resbaló hasta el suelo y aterrizó); false si saltó o se soltó
## en el aire (el resto del tick es el aire normal). Orden del original:
## B = G = 0; Q según el lado (#708/#709); salto con el contador en 1..28 (#710
## derecha, #711 izquierda); contador - 1 y resbala 1 px (#712); contador 0 ->
## cae (#713); sin pared en ningún lado -> cae (#714).
func _wall_stuck_step(input: InputState) -> bool:
	xsp = 0
	ysp = 0
	gsp = 0
	var dl := _wall_dist(-1)
	var dr := _wall_dist(1)
	var left := dl <= C.WALLJUMP_SENSOR_MARGIN
	var right := dr <= C.WALLJUMP_SENSOR_MARGIN
	if left:
		wall_side = -1
		wall_gap = dl
		facing_left = true
	if right:
		wall_side = 1
		wall_gap = dr
		facing_left = false
	var c := walljump_counter
	if c >= 1 and c <= C.WALLJUMP_LEAP_MAX_COUNTER and input.jump_pressed and (left or right):
		_wall_leap(-1 if right else 1)
		return false
	if c > 0:
		walljump_counter -= 1
		y_sub += C.WALLJUMP_SLIDE_SPEED
		var f := _sensors.check_floor(collision_map, collision_layer_index, pixel_x(), pixel_y(), width_radius, height_radius, _angle_slots)
		if f.x < 0:
			_release_wall()
			_land(f.x, f.z)
			return true
	if walljump_counter == 0 or (not left and not right):
		_release_wall()
		return false
	_reset_scr_part2()
	return true


## #710/#711: G = -5, B = ±3 alejándose de la pared, estado de salto (rodando,
## sin rolljump), Sound_Jump.
func _wall_leap(away: int) -> void:
	_release_wall()
	xsp = away * C.WALLJUMP_LEAP_XSP
	ysp = C.WALLJUMP_LEAP_YSP
	jumping = true
	rolljumping = false
	if not rolling:
		rolling = true
		width_radius = C.SONIC_ROLL_WIDTH_RADIUS
		height_radius = C.SONIC_ROLL_HEIGHT_RADIUS
		y_sub += C.ROLL_Y_SHIFT << C.SUBPIXEL_SHIFT
	sound_requested.emit(C.WALLJUMP_LEAP_SOUND)


## Deja de estar pegado (cae con gravedad normal: M = 39, #713/#714). Como
## M deja de ser 1 (salto), no puede volver a pegarse (#595/#596) hasta tocar
## el suelo y saltar de nuevo. _wall_leap() vuelve a marcar el salto.
func _release_wall() -> void:
	jumping = false
	wall_stuck = false
	walljump_counter = 0
	wall_side = 0
	wall_gap = 0


# --- Colgado de un Rotate Block (A30; G96 #801-#808) --------------------------

## #1398: queda colgado del brazo arm de wheel.
func grab_hang(wheel: RotateWheel, arm: int) -> void:
	reset_abilities()
	hang_wheel = wheel
	hang_arm = arm
	grounded = false
	on_object = false
	standing_on = null
	pushing = false
	jumping = false
	rolling = false
	rolljumping = false
	ducking = false
	spindash = false
	spring_launched = false
	gsp = 0
	xsp = 0
	ysp = 0
	ground_angle = 0
	width_radius = C.SONIC_WIDTH_RADIUS
	height_radius = C.SONIC_HEIGHT_RADIUS
	sound_requested.emit(C.ROTATE_GRAB_SOUND)


## Deja la barra sin tocar las velocidades.
func release_hang() -> void:
	hang_wheel = null
	hang_arm = -1


## #804, #807, #808: xsp sigue a la dirección pulsada (izquierda gana). #805:
## saltar suelta en bola con ysp = -6 px/tick; el movimiento empieza en el tick
## siguiente.
func _hang_step(input: InputState) -> void:
	xsp = 0
	if input.right:
		xsp = C.ROTATE_JUMP_XSP
		facing_left = false
	if input.left:
		xsp = -C.ROTATE_JUMP_XSP
		facing_left = true
	if not input.jump_pressed:
		return
	release_hang()
	grounded = false
	on_object = false
	standing_on = null
	spring_launched = false
	ysp = C.ROTATE_JUMP_YSP
	sound_requested.emit(SampleNames.JUMP)
	jumping = true
	rolling = true
	width_radius = C.SONIC_ROLL_WIDTH_RADIUS
	height_radius = C.SONIC_ROLL_HEIGHT_RADIUS


# --- Chaos dash (A17; G86 #717-#722) ----------------------------------------------

## B del original: gsp en el suelo, xsp en el aire.
func _chaos_speed() -> int:
	return gsp if grounded else xsp


## true mientras dura el boost (chaos dash) y el jugador sigue activo.
## Lo usan el dibujo (estela) y los badniks (destrucción por contacto).
func is_boosting() -> bool:
	return chaos_dash_fired and not (dead or hurt or drowning)


## Cuenta ticks con |B| >= 5 px/frame (#717-#718; sin condición de suelo ni de
## rodar) y vuelve a 0 por debajo (#719). Al pasar de CHAOS_DASH_TICKS, una vez
## por racha (Special -7): "dash", "Peel Out Boom" y B * 6/5 con un mínimo de
## CHAOS_DASH_SPEED (PROVISIONAL, adaptación de Zuy). Cada
## CHAOS_DASH_STAR_INTERVAL_TICKS ticks con el contador > 100 pide "starl 4".
func _chaos_dash() -> void:
	var b := _chaos_speed()
	if absi(b) >= C.CHAOS_DASH_MIN_SPEED:
		chaos_dash_counter += 1
	else:
		chaos_dash_counter = 0
		chaos_dash_fired = false
	if chaos_dash_counter <= C.CHAOS_DASH_TICKS:
		return
	if not chaos_dash_fired:
		chaos_dash_fired = true
		var boosted := maxi(absi(b) * C.CHAOS_DASH_MULT_NUM / C.CHAOS_DASH_MULT_DEN, C.CHAOS_DASH_SPEED)
		var boosted_b := boosted if b >= 0 else -boosted
		if grounded:
			gsp = boosted_b
			_traction()
			if rolling:
				xsp = clampi(xsp, -C.ROLL_X_SPEED_CAP, C.ROLL_X_SPEED_CAP)
		else:
			xsp = boosted_b
		sound_requested.emit(C.PEELOUT_DASH_SOUND)
		effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, facing_left)
	if frame_count % C.CHAOS_DASH_STAR_INTERVAL_TICKS == 0:
		# Desfase cero: el reparto aleatorio de #723 (CHAOS_DASH_STAR_SPREAD y
		# _OFFSET) le toca al sistema de efectos, no a la simulación.
		effect_requested.emit(C.CHAOS_DASH_STAR_EFFECT, Vector2i.ZERO, facing_left)


## Sonic_SlopeRepel: con move_lock activo solo lo descuenta. Si no, en pared o
## techo ((ángulo + $20) & $C0 != 0) con |gsp| < $280 se suelta del suelo:
## gsp = 0, en el aire, move_lock = 30. Corre aunque AnglePos ya lo haya
## soltado (como el original).
func _slope_repel() -> void:
	if move_lock != 0:
		move_lock -= 1
		return
	if ((ground_angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK) == 0:
		return
	if absi(gsp) >= C.SLOPE_REPEL_MIN_SPEED:
		return
	gsp = 0
	grounded = false
	move_lock = C.MOVE_LOCK_FRAMES


## Sonic_LevelBound: con la x del frame siguiente ((x + xsp) >> 8) fuera de
## [izquierda + 16, derecha + 40) se clava en el límite (subpíxel 0, xsp = 0,
## gsp = 0). Por debajo del nivel se marca fell_out y, dentro de un Level,
## KillCharacter (A7).
## El original compara sin signo; aquí con signo (x negativas no existen en
## un nivel bien armado).
func _level_bound() -> void:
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


## Sonic_SlopeResist: gsp += (sin(ángulo) * 0x20) >> 8. No actúa en techos
## (((ángulo + 0x60) & 0xFF) >= 0xC0) ni con gsp == 0 (quieto).
func _slope_resist() -> void:
	if ((ground_angle + C.SLOPE_RESIST_OFFSET) & 0xFF) >= C.SLOPE_RESIST_LIMIT:
		return
	if gsp == 0:
		return
	gsp += (MdTrig.sin_md(ground_angle) * C.SLOPE_FACTOR_NORMAL) >> C.SUBPIXEL_SHIFT


## Sonic_MoveLeft / Sonic_TurnLeft.
func _move_left() -> void:
	if gsp > 0:
		# TurnLeft: sub.w d4,d0 / bcc: solo si el resultado es < 0 pasa a -0x80.
		gsp -= _decel()
		if gsp < 0:
			gsp = -C.DECEL_QUIRK_SPEED
		return
	if not facing_left:
		facing_left = true
		pushing = false
	var g := gsp - _accel()
	if g <= -_top_speed():
		# Por encima de la velocidad máxima se conserva (no se acelera más).
		g += _accel()
		if g > -_top_speed():
			g = -_top_speed()
	gsp = g


## Sonic_MoveRight / Sonic_TurnRight.
func _move_right() -> void:
	if gsp < 0:
		# TurnRight: add.w d4,d0 / bcc: si el resultado es >= 0 pasa a +0x80.
		gsp += _decel()
		if gsp >= 0:
			gsp = C.DECEL_QUIRK_SPEED
		return
	if facing_left:
		facing_left = false
		pushing = false
	var g := gsp + _accel()
	if g >= _top_speed():
		g -= _accel()
		if g < _top_speed():
			g = _top_speed()
	gsp = g


## Sonic_Move sin izquierda ni derecha: fricción hacia 0 sin cruzarlo.
func _friction() -> void:
	if gsp > 0:
		gsp = maxi(gsp - _friction_value(), 0)
	elif gsp < 0:
		gsp = mini(gsp + _friction_value(), 0)


## Obj01_Traction: xsp = (gsp * cos) >> 8, ysp = (gsp * sin) >> 8 (asr.l #8).
func _traction() -> void:
	xsp = (gsp * MdTrig.cos_md(ground_angle)) >> C.SUBPIXEL_SHIFT
	ysp = (gsp * MdTrig.sin_md(ground_angle)) >> C.SUBPIXEL_SHIFT


## Obj01_CheckWallsOnGround: sensor de empuje en la posición del frame
## siguiente; si hay pared, recorta la velocidad para quedar justo al borde.
func _check_walls_on_ground() -> void:
	if ((ground_angle + C.GROUND_WALL_CHECK_OFFSET) & C.ANGLE_HALF_TURN) != 0:
		return
	if gsp == 0:
		return
	var offset := (C.ANGLE_FULL_TURN - C.ANGLE_RIGHT_ANGLE) if gsp > 0 else C.ANGLE_RIGHT_ANGLE
	var test := (ground_angle + offset) & 0xFF
	var d := _calc_room_in_front(test)
	if d >= 0:
		return
	d <<= C.SUBPIXEL_SHIFT
	var max_push := C.WALL_PUSH_OUT_MAX_PX << C.SUBPIXEL_SHIFT
	var q := (test + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	# Solo si d viene del sensor lateral (a 45° exactos puede venir del de suelo).
	var side_sensor := q == _round_quadrant(test) and (q == C.ANGLE_RIGHT_ANGLE or q == C.ANGLE_QUADRANT_MASK)
	if side_sensor and _floor_reaches_push_sensor(test):
		return
	if q == 0:
		ysp += d
	elif q == C.ANGLE_RIGHT_ANGLE:
		var prev_xsp := xsp
		xsp -= d
		if prev_xsp < 0 and xsp > max_push:
			xsp = 0
		_hit_wall()
	elif q == C.ANGLE_HALF_TURN:
		ysp -= d
	else:
		var prev_xsp := xsp
		xsp += d
		if prev_xsp > 0 and xsp < -max_push:
			xsp = 0
		_hit_wall()


## A198 (se aparta de S2): el sensor de empuje de la posición predicha también
## se hunde en la curva por la que Sonic va a subir (rápido y, sobre todo, con
## el radio de rodar), y eso no es una pared. Recorre el suelo columna a columna
## desde los pies hasta la del sensor: true si sube sin escalones de más de
## MAX_CLIMB_PER_COLUMN píxeles y llega por encima del sensor, o sea, si lo que
## el sensor toca es ese mismo suelo. Un muro o un escalón cortan el recorrido,
## y un saliente queda con el suelo por debajo del sensor. No toca las ranuras
## de ángulo.
func _floor_reaches_push_sensor(test: int) -> bool:
	var sensor := _push_sensor_point(test, x_sub + xsp, y_sub + ysp)
	var x := pixel_x()
	var foot := pixel_y() + height_radius
	var step := signi(sensor.x - x)
	var saved := _angle_slots.duplicate()
	var continuous := true
	while continuous and x != sensor.x:
		x += step
		var rise := -_sensors.sense_floor(collision_map, collision_layer_index, x, foot, SLOT_PRIMARY, true, _angle_slots)
		continuous = rise <= C.MAX_CLIMB_PER_COLUMN
		foot -= rise
	_angle_slots = saved
	return continuous and foot < sensor.y


## La pared corta la carrera. Suena solo al chocar rápido, no al seguir
## empujando.
func _hit_wall() -> void:
	if not pushing and absi(gsp) >= C.SKID_MIN_SPEED:
		sound_requested.emit(SampleNames.WALL_HIT)
	gsp = 0
	pushing = true


## CalcRoomInFront: distancia a la pared en la dirección test, medida desde la
## posición predicha (posición + velocidad), o desde la posición actual si
## use_speed es false.
func _calc_room_in_front(test: int, use_speed := true) -> int:
	var px := x_sub
	var py := y_sub
	if use_speed:
		px += xsp
		py += ysp
	px >>= C.SUBPIXEL_SHIFT
	py >>= C.SUBPIXEL_SHIFT
	_angle_slots[SLOT_PRIMARY] = test
	_angle_slots[SLOT_SECONDARY] = test
	var q := _round_quadrant(test)
	# CalcRoomInFront usa lrb_solid en las cuatro direcciones.
	if q == 0:
		return _sensors.sense_floor(collision_map, collision_layer_index, px, py + C.FRONT_SENSOR_DISTANCE, SLOT_PRIMARY, false, _angle_slots)
	if q == C.ANGLE_HALF_TURN:
		return _sensors.sense_ceiling(collision_map, collision_layer_index, px, py - C.FRONT_SENSOR_DISTANCE, SLOT_PRIMARY, false, _angle_slots)
	var sensor := _push_sensor_point(test, x_sub + (xsp if use_speed else 0), y_sub + (ysp if use_speed else 0))
	if q == C.ANGLE_RIGHT_ANGLE:
		return _sensors.sense_left_wall(collision_map, collision_layer_index, sensor.x, sensor.y, SLOT_PRIMARY, false, _angle_slots)
	return _sensors.sense_right_wall(collision_map, collision_layer_index, sensor.x, sensor.y, SLOT_PRIMARY, false, _angle_slots)


## Píxel del sensor de empuje lateral en la dirección test (cuadrante de una
## pared), con el jugador en (at_x_sub, at_y_sub).
func _push_sensor_point(test: int, at_x_sub: int, at_y_sub: int) -> Vector2i:
	var side := -1 if _round_quadrant(test) == C.ANGLE_RIGHT_ANGLE else 1
	var y := at_y_sub >> C.SUBPIXEL_SHIFT
	if (test & C.PUSH_SENSOR_FLAT_MASK) == 0:
		y += C.PUSH_SENSOR_FLAT_Y_OFFSET
	return Vector2i((at_x_sub >> C.SUBPIXEL_SHIFT) + side * C.PUSH_SENSOR_DISTANCE, y)


## Píxeles libres hacia dir (+1 derecha, -1 izquierda) antes de que el sensor de
## empuje toque una pared, medido desde la posición actual (sin velocidad).
## Misma convención que CalcRoomInFront: 0 = sensor en el último píxel libre,
## negativo = ya dentro de la pared. La usa SpikedRam para no arrastrar al
## jugador dentro del muro (A181); no toca las ranuras de ángulo.
func wall_room(dir: int) -> int:
	var offset := (C.ANGLE_FULL_TURN - C.ANGLE_RIGHT_ANGLE) if dir > 0 else C.ANGLE_RIGHT_ANGLE
	var saved := _angle_slots.duplicate()
	var d := _calc_room_in_front((ground_angle + offset) & 0xFF, false)
	_angle_slots = saved
	return d


## Redondeo a cuadrante de CalcRoomInFront y AnglePos: los 45° exactos se
## reparten con 0x1F/0x20 según el signo del ángulo.
static func _round_quadrant(a: int) -> int:
	var neg := 1 if a >= C.ANGLE_HALF_TURN else 0
	var t: int
	if ((a + C.ANGLE_QUADRANT_ROUND) & 0xFF) < C.ANGLE_HALF_TURN:
		t = a + neg + C.ANGLE_QUADRANT_ROUND_LOW
	else:
		t = a - neg + C.ANGLE_QUADRANT_ROUND
	return t & C.ANGLE_QUADRANT_MASK


## AnglePos (Sonic_AnglePos): elige el modo por el cuadrante del ángulo
## (_round_quadrant) y mira dos sensores con top_solid:
## - suelo ($00): A/B a (x -/+ radio_x, y + radio_y), FindFloor hacia abajo;
##   ajusta y += d. Velocidad para soltarse: |xsp|.
## - pared derecha ($C0, WalkVertR): (x + radio_y, y -/+ radio_x), FindWall
##   hacia la derecha; x += d. Velocidad: |ysp|.
## - techo ($80, WalkCeiling): (x +/- radio_x, y - radio_y), FindFloor hacia
##   arriba (eori #$F, volteo); y -= d. Velocidad: |xsp|.
## - pared izquierda ($40, WalkVertL): (x - radio_y, y -/+ radio_x), FindWall
##   hacia la izquierda (eori #$F, volteo); x -= d. Velocidad: |ysp|.
## Primary es el sensor de +radio_x en suelo/techo y el de -radio_x (arriba)
## en las paredes, como en el original.
func _angle_pos() -> bool:
	# "btst #3,status(a0) / beq.s +": de pie sobre un objeto, ángulos a 0 y
	# sin sensores de suelo (s2.asm, Sonic_AnglePos).
	if on_object:
		_angle_slots[SLOT_PRIMARY] = 0
		_angle_slots[SLOT_SECONDARY] = 0
		return false
	_angle_slots[SLOT_PRIMARY] = C.SENSOR_ANGLE_INIT
	_angle_slots[SLOT_SECONDARY] = C.SENSOR_ANGLE_INIT
	var px := pixel_x()
	var py := pixel_y()
	var mode := _round_quadrant(ground_angle)
	var d_p: int
	var d_s: int
	var speed: int
	if mode == C.ANGLE_QUADRANT_MASK:
		d_p = _sensors.sense_right_wall(collision_map, collision_layer_index, px + height_radius, py - width_radius, SLOT_PRIMARY, true, _angle_slots)
		d_s = _sensors.sense_right_wall(collision_map, collision_layer_index, px + height_radius, py + width_radius, SLOT_SECONDARY, true, _angle_slots)
		speed = ysp
	elif mode == C.ANGLE_HALF_TURN:
		d_p = _sensors.sense_ceiling(collision_map, collision_layer_index, px + width_radius, py - height_radius, SLOT_PRIMARY, true, _angle_slots)
		d_s = _sensors.sense_ceiling(collision_map, collision_layer_index, px - width_radius, py - height_radius, SLOT_SECONDARY, true, _angle_slots)
		speed = xsp
	elif mode == C.ANGLE_RIGHT_ANGLE:
		d_p = _sensors.sense_left_wall(collision_map, collision_layer_index, px - height_radius, py - width_radius, SLOT_PRIMARY, true, _angle_slots)
		d_s = _sensors.sense_left_wall(collision_map, collision_layer_index, px - height_radius, py + width_radius, SLOT_SECONDARY, true, _angle_slots)
		speed = ysp
	else:
		d_p = _sensors.sense_floor(collision_map, collision_layer_index, px + width_radius, py + height_radius, SLOT_PRIMARY, true, _angle_slots)
		d_s = _sensors.sense_floor(collision_map, collision_layer_index, px - width_radius, py + height_radius, SLOT_SECONDARY, true, _angle_slots)
		speed = xsp
	var dist := _sonic_angle(d_p, d_s)
	if dist == 0:
		return false
	if dist > 0:
		# mvabs.b del byte alto de la velocidad + 4, tope 14.
		var limit := mini(absi(speed >> C.SUBPIXEL_SHIFT) + C.GROUND_SNAP_SPEED_MARGIN, C.GROUND_SNAP_MAX_DISTANCE)
		if dist > limit:
			grounded = false
			pushing = false
			return false
	elif dist < C.GROUND_SNAP_MIN_DISTANCE:
		return true
	# Se ajusta solo la parte entera, como el original (el subpíxel se conserva).
	var d := dist << C.SUBPIXEL_SHIFT
	if mode == C.ANGLE_QUADRANT_MASK:
		x_sub += d
	elif mode == C.ANGLE_HALF_TURN:
		y_sub -= d
	elif mode == C.ANGLE_RIGHT_ANGLE:
		x_sub -= d
	else:
		y_sub += d
	return false


## Sonic_Angle: gana el sensor más cercano (empate: Secondary). Si su ángulo
## está marcado (255) o difiere 0x20 o más del actual, el ángulo actual se
## redondea al cuadrante. Devuelve la distancia elegida.
##
## A130 (se aparta de S2): si el 255 viene de un bloque lleno alcanzado tras
## cruzar una celda sin superficie en esa línea, y el ángulo de esa celda queda
## más cerca del actual que el cuadrante, vale el de la celda (con la misma
## regla de los 0x20). En los loops de Fusion la superficie pasa a ras de
## bloques llenos, que no tienen ángulo propio.
func _sonic_angle(d_primary: int, d_secondary: int) -> int:
	var slot := SLOT_SECONDARY
	var dist := d_secondary
	if d_secondary > d_primary:
		slot = SLOT_PRIMARY
		dist = d_primary
	var chosen: int = _angle_slots[slot]
	var cardinal := (ground_angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	if chosen == C.FLAGGED_ANGLE:
		var crossed: int = _sensors.crossed_angles[slot]
		if _angle_gap(crossed) < _angle_gap(cardinal):
			chosen = crossed
	if chosen == C.FLAGGED_ANGLE or _angle_gap(chosen) >= C.ANGLE_SNAP_THRESHOLD:
		ground_angle = cardinal
	else:
		ground_angle = chosen
	return dist


## Distancia (0..0x80) entre un ángulo y el actual, por el camino corto.
func _angle_gap(angle: int) -> int:
	var diff := (angle - ground_angle) & 0xFF
	if diff >= C.ANGLE_HALF_TURN:
		diff = (-diff) & 0xFF
	return diff


## Sonic_Jump. Devuelve false si no salta (techo a menos de 6 px).
func _jump() -> bool:
	var room := _calc_room_over_head((ground_angle + C.ANGLE_HALF_TURN) & 0xFF)
	if room < C.JUMP_MIN_CEILING_ROOM:
		return false
	var a := (ground_angle - C.ANGLE_RIGHT_ANGLE) & 0xFF
	# Se SUMA a la velocidad que ya tenía (add.w d1,x_vel / add.w d0,y_vel).
	# Sonic_Jump: d2 = $680; bajo el agua $380 ("btst #6,status / move.w #$380,d2").
	var force := C.UW_JUMP_FORCE if underwater else C.JUMP_FORCE
	xsp += (MdTrig.cos_md(a) * force) >> C.SUBPIXEL_SHIFT
	ysp += (MdTrig.sin_md(a) * force) >> C.SUBPIXEL_SHIFT
	grounded = false
	pushing = false
	jumping = true
	ducking = false
	sound_requested.emit(SampleNames.JUMP)
	# Sonic_Jump pone primero los radios de pie (19/9). Si ya rodaba solo marca
	# rolljumping (Sonic_RollJump) y CONSERVA 19/9 sin y += 5: rareza de
	# Sonic 2 que se porta tal cual (decisión pendiente para Zuy, ver entrega A3).
	width_radius = C.SONIC_WIDTH_RADIUS
	height_radius = C.SONIC_HEIGHT_RADIUS
	if rolling:
		rolljumping = true
		return true
	rolling = true
	width_radius = C.SONIC_ROLL_WIDTH_RADIUS
	height_radius = C.SONIC_ROLL_HEIGHT_RADIUS
	y_sub += C.ROLL_Y_SHIFT << C.SUBPIXEL_SHIFT
	return true


## CalcRoomOverHead: distancia al techo en la dirección a (ángulo + 0x80).
func _calc_room_over_head(a: int) -> int:
	_angle_slots[SLOT_PRIMARY] = a
	_angle_slots[SLOT_SECONDARY] = a
	var q := (a + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	if q == C.ANGLE_RIGHT_ANGLE:
		return _sensors.check_left_ceiling_dist(collision_map, collision_layer_index, pixel_x(), pixel_y(), width_radius, height_radius, _angle_slots).x
	if q == C.ANGLE_HALF_TURN:
		return _sensors.check_ceiling(collision_map, collision_layer_index, pixel_x(), pixel_y(), width_radius, height_radius, _angle_slots).x
	if q == C.ANGLE_QUADRANT_MASK:
		return _sensors.check_right_ceiling_dist(collision_map, collision_layer_index, pixel_x(), pixel_y(), width_radius, height_radius, _angle_slots).x
	return _sensors.check_floor(collision_map, collision_layer_index, pixel_x(), pixel_y(), width_radius, height_radius, _angle_slots).x


# --- Aire (Obj01_MdJump / Obj01_MdAir) ----------------------------------------

## Orden: Sonic_JumpHeight -> Sonic_ChgJumpDir (con JumpPeakDecelerate al
## final) -> Sonic_LevelBound -> ObjectMoveAndFall (+ tope MAX_FALL_SPEED) ->
## Sonic_JumpAngle -> DoLevelCollision.
func _air_step(input: InputState) -> void:
	var leapt := false
	if wall_stuck:
		if _wall_stuck_step(input):
			return   # pegado: sin gravedad ni movimiento (M == 49)
		leapt = jumping   # soltarse sin saltar deja jumping = false
	elif _try_wall_stick(input):
		return
	_jump_height(input)
	# Sonic_JumpHeight llama aquí a Sonic_ShieldMoves; el salto de pared va antes.
	if not leapt:
		_shield_moves.try_start(self, input)
	_chg_jump_dir(input)
	_reset_scr_part2()   # Obj01_Jump_ResetScr (también tras rolljumping)
	_jump_peak_decelerate()
	_level_bound()
	# ObjectMoveAndFall: mueve con la velocidad vieja y luego suma gravedad.
	var dx := xsp
	var dy := ysp
	var steps := _substep_count(dx, dy)
	# Bajo el agua S2 suma $38 y luego resta $28 ("btst #6,status / subi.w
	# #$28,y_vel" en Obj01_MdAir/MdJump): neto UW_GRAVITY = $10.
	ysp += C.UW_GRAVITY if underwater else C.GRAVITY
	if ysp > C.MAX_FALL_SPEED:
		ysp = C.MAX_FALL_SPEED
	_jump_angle()
	if steps == 1:
		x_sub += dx
		y_sub += dy
		_do_level_collision()
		return
	for i in steps:
		if dx != 0:
			x_sub += _substep_delta(dx, i, steps)
		if dy != 0:
			y_sub += _substep_delta(dy, i, steps)
		_do_level_collision()
		if grounded:
			break
		if xsp == 0:
			dx = 0
		if ysp == 0:
			dy = 0
		if dx == 0 and dy == 0:
			break


## Sonic_JumpAngle: el ángulo vuelve hacia 0 de 2 en 2 ($01..$7F baja,
## $80..$FF sube; si cruza 0 queda en 0).
func _jump_angle() -> void:
	if ground_angle == 0:
		return
	if ground_angle < C.ANGLE_HALF_TURN:
		ground_angle = maxi(ground_angle - C.JUMP_ANGLE_STEP, 0)
	else:
		ground_angle += C.JUMP_ANGLE_STEP
		if ground_angle > 0xFF:
			ground_angle = 0


## Sonic_JumpHeight / Sonic_UpVelCap. d1 = -$400; bajo el agua -$200.
func _jump_height(input: InputState) -> void:
	if jumping:
		var cap := C.UW_JUMP_RELEASE_CAP if underwater else C.JUMP_RELEASE_CAP
		if ysp < -cap and not input.jump_held:
			ysp = -cap
	elif ysp < -C.UP_VEL_CAP:
		ysp = -C.UP_VEL_CAP


## Sonic_ChgJumpDir: aceleración en el aire con regla S3K/Mania (decisión de
## Zuy, 2026-12-08, docs/DECISIONES.md, A44). En la dirección del movimiento:
## si xsp ya está en o por encima de _top_speed(), no se acelera ni se recorta;
## si está por debajo, se suma acc y se recorta al tope. La aceleración
## contraria (frenar en el aire) no cambia. Tras un salto desde rodar
## (rolljumping) no hay control (bne.s Obj01_Jump_ResetScr); JumpPeakDecelerate
## sí corre. d6 = Sonic_top_speed, d5 = Sonic_acceleration asl 1 ($300 y $C
## bajo el agua).
func _chg_jump_dir(input: InputState) -> void:
	if rolljumping:
		return
	var acc := C.UW_AIR_ACCEL if underwater else (C.SHOES_AIR_ACCEL if speed_shoes else C.AIR_ACCEL)
	var top := _top_speed()
	if input.left:
		facing_left = true
		if xsp > -top:
			xsp = maxi(xsp - acc, -top)
	if input.right:
		facing_left = false
		if xsp < top:
			xsp = mini(xsp + acc, top)


## Sonic_JumpPeakDecelerate: con -1024 <= ysp <= -1, xsp -= xsp asr 5 sin
## cruzar 0.
func _jump_peak_decelerate() -> void:
	if ysp < -C.AIR_DRAG_YSP_LIMIT or ysp >= 0:
		return
	var d := xsp >> C.AIR_DRAG_SHIFT
	if d == 0:
		return
	if xsp > 0:
		xsp = maxi(xsp - d, 0)
	else:
		var r := xsp - d
		xsp = r if r < 0 else 0


## Sonic_DoLevelCollision: elige qué sensores mirar según la dirección de
## movimiento ((CalcAngle(xsp, ysp) - 0x20) & 0xC0).
func _do_level_collision() -> void:
	var q := (MdTrig.calc_angle(xsp, ysp) - C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	if q == C.ANGLE_RIGHT_ANGLE:
		var dl := _sensors.check_left_wall_dist(collision_map, collision_layer_index, pixel_x(), pixel_y(), _angle_slots)
		if dl < 0:
			x_sub -= dl << C.SUBPIXEL_SHIFT
			xsp = 0
			gsp = ysp
			return
		_hit_ceiling_or_floor()
	elif q == C.ANGLE_HALF_TURN:
		_air_walls()
		var c := _sensors.check_ceiling(collision_map, collision_layer_index, pixel_x(), pixel_y(), width_radius, height_radius, _angle_slots)
		if c.x < 0:
			y_sub -= c.x << C.SUBPIXEL_SHIFT
			if ((c.z + C.LANDING_STEEP_OFFSET) & C.LANDING_STEEP_MASK) == 0:
				ysp = 0
			else:
				# Sonic_HitCeiling2: techo empinado -> aterriza en él.
				ground_angle = c.z
				_reset_on_floor()
				gsp = ysp if c.z < C.ANGLE_HALF_TURN else -ysp
	elif q == C.ANGLE_QUADRANT_MASK:
		var dr := _sensors.check_right_wall_dist(collision_map, collision_layer_index, pixel_x(), pixel_y(), _angle_slots)
		if dr < 0:
			x_sub += dr << C.SUBPIXEL_SHIFT
			xsp = 0
			gsp = ysp
			return
		_hit_ceiling_or_floor()
	else:
		_air_walls()
		var f := _sensors.check_floor(collision_map, collision_layer_index, pixel_x(), pixel_y(), width_radius, height_radius, _angle_slots)
		if f.x >= 0:
			return
		var lim := _sbyte(-(_sbyte(ysp >> C.SUBPIXEL_SHIFT) + C.LANDING_SANITY_MARGIN))
		if _sbyte(f.x) < lim and _sbyte(f.y) < lim:
			return
		_land(f.x, f.z)


## Paredes izquierda y derecha en el aire (caída o subida).
func _air_walls() -> void:
	var dl := _sensors.check_left_wall_dist(collision_map, collision_layer_index, pixel_x(), pixel_y(), _angle_slots)
	if dl < 0:
		x_sub -= dl << C.SUBPIXEL_SHIFT
		xsp = 0
	var dr := _sensors.check_right_wall_dist(collision_map, collision_layer_index, pixel_x(), pixel_y(), _angle_slots)
	if dr < 0:
		x_sub += dr << C.SUBPIXEL_SHIFT
		xsp = 0


## Sonic_HitCeiling / Sonic_HitFloor (movimiento casi horizontal).
func _hit_ceiling_or_floor() -> void:
	var c := _sensors.check_ceiling(collision_map, collision_layer_index, pixel_x(), pixel_y(), width_radius, height_radius, _angle_slots)
	if c.x < 0:
		y_sub -= c.x << C.SUBPIXEL_SHIFT
		if ysp < 0:
			ysp = 0
		return
	if ysp < 0:
		return
	var f := _sensors.check_floor(collision_map, collision_layer_index, pixel_x(), pixel_y(), width_radius, height_radius, _angle_slots)
	if f.x >= 0:
		return
	y_sub += f.x << C.SUBPIXEL_SHIFT
	ground_angle = f.z
	_reset_on_floor()
	ysp = 0
	gsp = xsp


## Aterrizaje (rama de caída de DoLevelCollision): gsp según el rango del ángulo.
func _land(dist: int, angle: int) -> void:
	y_sub += dist << C.SUBPIXEL_SHIFT
	ground_angle = angle
	_reset_on_floor()
	if ((angle + C.LANDING_STEEP_OFFSET) & C.LANDING_STEEP_MASK) != 0:
		xsp = 0
		if ysp > C.LANDING_STEEP_YSP_CAP:
			ysp = C.LANDING_STEEP_YSP_CAP
		gsp = ysp if angle < C.ANGLE_HALF_TURN else -ysp
	elif ((angle + C.LANDING_SLOPE_OFFSET) & C.LANDING_SLOPE_MASK) != 0:
		ysp >>= 1
		gsp = ysp if angle < C.ANGLE_HALF_TURN else -ysp
	else:
		ysp = 0
		gsp = xsp


## Sonic_ResetOnFloor: vuelve a los radios de pie y limpia el estado de salto.
func _reset_on_floor() -> void:
	if rolling and not in_roll_tunnel:
		rolling = false
		width_radius = C.SONIC_WIDTH_RADIUS
		height_radius = C.SONIC_HEIGHT_RADIUS
		y_sub -= C.ROLL_Y_SHIFT << C.SUBPIXEL_SHIFT
	grounded = true
	pushing = false
	jumping = false
	rolljumping = false
	chain_bonus = 0
	# Sonic_ResetOnFloor reinicia la animación (Walk) al aterrizar, también
	# sobre un objeto: el resorte deja de dibujarse. Solo dibujo.
	spring_launched = false
	_shield_moves.land()


# --- Agua (Sonic_Water, Obj0A; bloque A4) -------------------------------------

## Valores de Sonic_Move y Sonic_ChgJumpDir según el bit underwater. En S2 son
## RAM (Sonic_top_speed / Sonic_acceleration / Sonic_deceleration) que
## Obj01_InWater y Obj01_OutWater reescriben; aquí son por jugador.
## Con zapatillas (A7, speed_shoes) fuera del agua: los valores de Obj2E
## (ver SHOES_* en physics_constants.gd). Bajo el agua mandan los del agua.
func _top_speed() -> int:
	return C.UW_TOP_SPEED if underwater else (C.SHOES_TOP_SPEED if speed_shoes else C.TOP_SPEED)


func _accel() -> int:
	return C.UW_ACCEL if underwater else (C.SHOES_ACCEL if speed_shoes else C.ACCEL)


func _decel() -> int:
	return C.UW_DECEL if underwater else (C.SHOES_DECEL if speed_shoes else C.DECEL)


## Sonic_Move frena con d5 (= aceleración) cuando no se pulsa izquierda/derecha.
func _friction_value() -> int:
	return C.UW_FRICTION if underwater else (C.SHOES_FRICTION if speed_shoes else C.FRICTION)


## Sonic_Water (al final de Obj01_Control, después del modo):
##   move.w (Water_Level_1).w,d0 / cmp.w y_pos(a0),d0 / bge.s Obj01_OutWater
## Bajo el agua solo si y_pos > Water_Level_1 (píxeles enteros). El .mfa usa
## Player.Y >= nivel; se sigue S2 (ver la entrega A4).
## Obj01_InWater: bset #6 (si ya estaba, rts), ResumeMusic (air_left = 30),
##   velocidades bajo el agua, "asr.w x_vel", "asr.w y_vel" dos veces; con
##   y_vel != 0, salpicadura. inertia (gsp) no se toca.
## Obj01_OutWater: bclr #6 (si no estaba, rts), ResumeMusic, velocidades
##   normales; salvo herido (rutina 4, todavía no existe en el port) "asl
##   y_vel"; con y_vel != 0, salpicadura y tope "cmpi.w #-$1000,y_vel / bgt /
##   move.w #-$1000,y_vel". inertia no se toca.
func _water() -> void:
	if water_level == null:
		return
	if water_level.level_y >= pixel_y():
		if not underwater:
			return
		underwater = false
		air_left = C.AIR_START
		ysp <<= C.UW_EXIT_YSP_SHIFT
		if ysp != 0:
			if ysp <= -C.UW_EXIT_YSP_CAP:
				ysp = -C.UW_EXIT_YSP_CAP
			water_splash.emit(false)
			sound_requested.emit(SampleNames.WATER_SPLASH)
		return
	if underwater:
		return
	underwater = true
	# Zuy: el fuego y el eléctrico se apagan al entrar al agua; el normal y el de burbuja se conservan.
	if shield == PlayerHealth.SHIELD_FIRE or shield == PlayerHealth.SHIELD_LIGHTNING:
		shield = PlayerHealth.SHIELD_NONE
		# F10 #937 y #944.
		sound_requested.emit(SampleNames.SHIELD_EXTINGUISH)
		effect_requested.emit(PlayerShieldMoves.EXTINGUISH_EFFECT, Vector2i.ZERO, facing_left)
	air_left = C.AIR_START
	xsp >>= C.UW_ENTRY_XSP_SHIFT
	ysp >>= C.UW_ENTRY_YSP_SHIFT
	if ysp != 0:
		water_splash.emit(true)
		sound_requested.emit(SampleNames.WATER_SPLASH)


## Obj0A_Countdown (subtipo $81, un objeto por jugador; corre después del
## jugador en el mismo frame, así que el primer segundo se descuenta el frame
## de entrar):
## - obj0a_time_until_freeze != 0 -> Obj0A_PlayerHasDrowned.
## - Nada si el jugador está muerto (rutina >= 6) o fuera del agua.
## - "subq.w #1,obj0a_timer / bpl": solo cada 60 frames (recarga #59).
## - air_left 25, 20, 15: aviso (sonido solo del jugador 1 en S2).
## - air_left > 12: solo ReduceAir. air_left 12: música de ahogo (Fase 3).
## - air_left <= 12: "subq.b #1,seconds_between_numbers_timer / bpl"; al
##   pasar de 0 se recarga con 1 y toca número (cada 2 segundos).
## - ReduceAir: "subq.b #1,air_left / bcc": con préstamo (0 -> $FF) se ahoga.
##   El número es air_left >> 1, ya descontado, si air_left < 12.
func _air_countdown() -> void:
	if _drown_timer != 0:
		_drowned_motion()
		return
	if dead or not underwater:
		return
	_air_timer -= 1
	if _air_timer >= 0:
		return
	_air_timer = C.AIR_SECOND_RELOAD
	var a := air_left
	var number := false
	if a == C.AIR_WARNING_1 or a == C.AIR_WARNING_2 or a == C.AIR_WARNING_3:
		air_warning.emit()
		sound_requested.emit(SampleNames.AIR_BELLS)
	elif a <= C.AIR_COUNTDOWN_START:
		_air_number_timer -= 1
		if _air_number_timer < 0:
			_air_number_timer = C.AIR_NUMBER_INTERVAL
			number = true
	air_left = a - 1
	if air_left < 0:
		_drown()
		return
	if number and air_left < C.AIR_COUNTDOWN_START:
		air_countdown.emit(air_left >> 1)


## Rama del ahogo de Obj0A_Countdown: obj_control = $81 (sin input ni modos),
## obj0a_time_until_freeze = 120, ResumeMusic (air_left = 30),
## Sonic_ResetOnFloor_Part2 (limpia pushing, rolljump y jumping; NO cambia
## radios ni rolling), bset in_air, y_vel = x_vel = inertia = 0. El jugador 1
## además pone Deform_lock (el agua deja de moverse: WaterLevel.update).
func _drown() -> void:
	drowning = true
	cancel_shield_move()
	_drown_timer = C.DROWN_FREEZE_FRAMES
	air_left = C.AIR_START
	pushing = false
	rolljumping = false
	jumping = false
	grounded = false
	xsp = 0
	ysp = 0
	gsp = 0
	drowned.emit()
	sound_requested.emit(SampleNames.DROWN)


## Obj0A_PlayerHasDrowned (frames siguientes): "subq.w #1,time_until_freeze";
## al llegar a 0, rutina 6 (muerto). Si no, ObjectMove sobre el jugador (sin
## colisión) y "addi.w #$10,y_vel".
func _drowned_motion() -> void:
	_drown_timer -= 1
	if _drown_timer == 0:
		dead = true
		return
	x_sub += xsp
	y_sub += ysp
	ysp += C.DROWN_GRAVITY


# --- Sensores (delegados a player_sensors.gd, A53) -----------------------------

func _check_floor() -> Vector3i:
	return _sensors.check_floor(collision_map, collision_layer_index, pixel_x(), pixel_y(), width_radius, height_radius, _angle_slots)


func _sense_ceiling(sx: int, sy: int, slot: int, top: bool) -> int:
	return _sensors.sense_ceiling(collision_map, collision_layer_index, sx, sy, slot, top, _angle_slots)


func _sense_left_wall(sx: int, sy: int, slot: int, top: bool) -> int:
	return _sensors.sense_left_wall(collision_map, collision_layer_index, sx, sy, slot, top, _angle_slots)


## Byte con signo (comparaciones cmp.b del original).
static func _sbyte(v: int) -> int:
	return ((v & 0xFF) ^ 0x80) - 0x80


## Cambiadores de capa (objetos "path swapper"; corren después del jugador,
## como los objetos de Sonic 2). Se prueba el píxel del centro:
## - TO_A / TO_B: fijan la capa mientras el centro esté dentro.
## - TOGGLE: invierte la capa una sola vez al ENTRAR (fuera el frame anterior,
##   dentro ahora). Al crear el jugador se considera que estaba fuera de todos.
## La capa es estado del jugador, no del mapa (regla 6c).
func _layer_switchers() -> void:
	if collision_map == null or not use_map_switchers:
		return
	var n := collision_map.switcher_count()
	if _switcher_inside.size() != n:
		_switcher_inside.resize(n)
		_switcher_inside.fill(0)
	var px := pixel_x()
	var py := pixel_y()
	for i in n:
		var r := collision_map.switcher_rects[i]
		var inside := px >= r.position.x and px < r.end.x and py >= r.position.y and py < r.end.y
		var kind := collision_map.switcher_kinds[i]
		if inside:
			if kind == LevelCollisionMap.SwitcherKind.TO_A:
				collision_layer_index = LevelCollisionMap.Layer.A
			elif kind == LevelCollisionMap.SwitcherKind.TO_B:
				collision_layer_index = LevelCollisionMap.Layer.B
			elif _switcher_inside[i] == 0:
				collision_layer_index = LevelCollisionMap.Layer.B if collision_layer_index == LevelCollisionMap.Layer.A else LevelCollisionMap.Layer.A
		_switcher_inside[i] = 1 if inside else 0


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


## Sonic_ResetOnFloor para objetos (RideObject_SetRide al aterrizar).
func reset_on_floor() -> void:
	_reset_on_floor()


# --- API para player_health.gd (A7) -------------------------------------------

## Sonic_DoLevelCollision, Sonic_LevelBound y Sonic_RecordPos para Obj01_Hurt.
func do_level_collision() -> void:
	_do_level_collision()


func level_bound() -> void:
	_level_bound()


func record_pos() -> void:
	_record_pos()


## y > borde inferior del nivel + margin (Camera_Max_Y_pos + $E0 + margin).
## Sin mapa de colisión no hay borde.
func below_bottom(margin: int) -> bool:
	if collision_map == null:
		return false
	var bottom_edge := level_bottom if level_bottom >= 0 else collision_map.height_px
	return pixel_y() > bottom_edge + margin


## Placeholder visual hasta la Fase 3: rectángulo del tamaño de la caja de colisión.
func _draw() -> void:
	draw_rect(Rect2(-width_radius, -height_radius, width_radius * 2 + 1, height_radius * 2 + 1), Color(0.15, 0.35, 1.0))
