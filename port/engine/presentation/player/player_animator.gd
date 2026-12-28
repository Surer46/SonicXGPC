class_name PlayerAnimator
extends Node2D
## Animador del jugador (bloque A10): dibuja a un Player con los sprites
## originales de su personaje según su estado. Lo común está aquí; los objetos
## y las animaciones de cada uno, en su PlayerSkin (A300).
##
## - SOLO DIBUJO: lee el estado del target y nunca escribe en él ni en el
##   nivel. La física y los replays no cambian con o sin animador.
## - target asignable (regla 6c): cualquier Player; puede haber varios
##   animadores, cada uno con el suyo. Si es el padre, el nodo queda en el
##   origen; si no, se coloca en la posición del target. El sprite se aparta del
##   nodo solo para apoyar los pies (A23, foot_offset_for).
## - Los datos salen de animations.json/manifest.json (PlayerAnimationData);
##   nada de AnimationPlayer ni SpriteFrames.
## - Avanza un tick por _physics_process, con prioridad alta para correr
##   después del jugador y del nivel. tick() se puede llamar a mano (pruebas).
## - Antes del primer tick (tarjeta de acto, nivel en pausa) ya dibuja al
##   jugador apoyado en el suelo (show_initial_pose, A155), sin avanzar nada.
##
## Todos los valores de dibujo están aquí (no son física: no van en
## physics_constants.gd). La física se lee en subpíxeles (1 px = 256).

const C = preload("res://engine/physics_constants.gd")

# --- Estados de animación (docs/INVENTARIO.md) ------------------------------
# Numerados como PlayerSkin_Sonic: cada uno cita la fila de su tabla en
# INVENTARIO y el estado Y de Fusion que la elige (eventos a=17 de F9/F10).
# PlayerSkin.body_anim() los traduce a la animación de cada personaje.
const ANIM_IDLE := 0        # fila 0: Y==0 & R==0 & T==0 (espera, bucle @22)
const ANIM_WALK := 1        # fila 1: Y==1 & N==0
const ANIM_RUN := 2         # fila 2: N==0 & Int(B)<=7 & Y==2
const ANIM_DEATH := 4       # fila 4: N==0 & Y==10
const ANIM_DROWN := 5       # fila 5: N>0 & Y==10
const ANIM_ROLL := 7        # fila 7: N==1; O==0 & Y==3; Y∈{8,20,21,22,23}
const ANIM_HURT := 8        # fila 8: Y==9
const ANIM_DUCK := 10       # fila 10: Y==5
const ANIM_LOOK_UP := 11    # fila 11: Y==4
const ANIM_SPINDASH := 13   # fila 13: Y==7
const ANIM_SKID := 16       # fila 16: Y==6
const ANIM_PUSH_RIGHT := 23 # fila 23: Y==0 & R==1 & T==0
const ANIM_PUSH_LEFT := 24  # fila 24: Y==0 & R==-1 & T==0 (dibujada en dir 0)
const ANIM_VICTORY := 26    # fila 26: Y==90 (pose de fin de acto, #572; Player.victory_pose)
const ANIM_RUN_FAST := 29  # fila 29: N==0 & Int(B)>7 & Y==2
const ANIM_BAR_SPIN := 30  # fila 30: Y==50 (girando agarrado a la barra; Player.bar_spin)
const ANIM_SPRING_UP := 14    # fila 14: Y∈{39,40} & G<0 (Player.spring_launched, ysp < 0)
const ANIM_SPRING_FALL := 20  # fila 20: Y∈{39,40} & G>=0 (spring_launched, ysp >= 0)
const ANIM_BALANCE_RIGHT := 21  # fila 21: Y==0 & T==1 (Player.balance 1; solo dir 0)
const ANIM_BALANCE_LEFT := 22   # fila 22: Y==0 & T==-1 (Player.balance -1; solo dir 16)

const ANIM_WALL := 28           # fila 28: Y==49 (pegado a la pared; F9 #915, F10 #841)
## fila 15: colgado de un brazo del Rotate Block (A40; Player.hang_wheel). Una
## sola imagen por dirección (10226/10227) a velocidad 12.
const ANIM_HANG := 15
## Vuelo y nado (Y 20..23; CharacterMoves.Pose). PlayerSkin_Sonic no los tiene:
## van fuera de su rango de índices. Subiendo no hay imagen distinta.
const ANIM_FLY := 100
const ANIM_FLY_TIRED := 101
const ANIM_SWIM := 102
const ANIM_SWIM_TIRED := 103
## Planeo y pared (CharacterMoves.Pose), también fuera del rango de Sonic.
## GLIDE_TURN: a media vuelta; LAND y GET_UP: recuperación en el suelo.
const ANIM_GLIDE := 110
const ANIM_GLIDE_TURN := 111
const ANIM_GLIDE_FALL := 112
const ANIM_SLIDE := 113
const ANIM_LAND := 114
const ANIM_GET_UP := 115
const ANIM_CLIMB := 116
const ANIM_CLIMB_LEDGE := 117
## Transformación a Super (Y 45, #912): con la ficha normal; al acabar, SuperSkin.
const ANIM_TRANSFORM := 118

# --- Peel-out (A17; F9 G3 #42-#44, F10 G2 #44-#46: CS.G = CharacterMoves.pose_ticks) ---
## CS.G 1..40: anim 1 (caminar) con velocidad CS.G / 4 + 20; 41..80: anim 2
## (correr) con velocidad 70; > 80: anim 29. El original deja huecos en G == 40
## y G == 80 (no cambia de animación): ahí se queda la anterior.
## Las velocidades PEELOUT_*_SPEED* son la referencia del original; las
## piernas van al ritmo de anim_ticks (A31 / A31b). La secuencia no cambia.
const PEELOUT_ANIM_WALK_MAX := 40
const PEELOUT_ANIM_RUN_MAX := 80
const PEELOUT_WALK_SPEED_DIV := 4
const PEELOUT_WALK_SPEED_BASE := 20
const PEELOUT_RUN_SPEED := 70

## Truco en tabla: el evento baja la velocidad de la animación 37 (A2 #308).
const BOARD_TRICK_SPEED := 15

const SONIC_OBJECT_HANDLE := PlayerArt.SONIC_HANDLE

## Direcciones de Fusion (B7, sección 2): 0 = derecha, 16 = izquierda.
const DIR_RIGHT := 0
const DIR_LEFT := 16

# --- Selección por velocidad ------------------------------------------------
## Int(B) a partir del cual se corre en lugar de caminar.
## ESTIMADO: el corte Y==1 -> Y==2 del original no está en INVENTARIO ni en
## B7; se usa el de Sonic 2 (Sonic_Animate: correr desde $600 = 6 px/tick).
const RUN_MIN_PX := 6
## Int(B) máximo de la animación de correr (original: Int(B)<=7 correr,
## >7 carrera rápida; INVENTARIO filas 2 y 29).
const RUN_MAX_PX := 7

# --- Velocidad dinámica del original (acción a=19, F9 E#938..E#942) --------
## Velocidad = base + Int(B) * factor, con B = |gsp| en px/tick.
const WALK_SPEED_BASE := 7      # Y==1 (y Y==8): 7 + Int(B)*5
const WALK_SPEED_FACTOR := 5
const RUN_SPEED_BASE := 17      # Y==2: 17 + Int(B)*2 (también la anim 29)
const RUN_SPEED_FACTOR := 2
const ROLL_SPEED_BASE := 20     # Y==3: 20 + Int(B)*3
const ROLL_SPEED_FACTOR := 3
const SPINDASH_SPEED_FACTOR := 4  # Y==7: Int(J)*4
## J = byte alto de spindash_counter (0..8: cada salto suma $200, tope $800).
## ESTIMADO: la escala de J en Sonic Worlds no está documentada; con J = 0 la
## fórmula da velocidad 0 (spindash congelado), y entonces se usa la
## velocidad del JSON (anim 13: 20). Ver la entrega A10.

# --- Acumulador de imágenes (estilo Fusion) ---------------------------------
## ESTIMADO: fórmula del runtime de Fusion 2.5 no confirmada (B7, sección 2:
## «Fórmula exacta del runtime ... SIN CONFIRMAR»). Se usa: acum += velocidad
## cada tick; mientras acum >= 100, siguiente imagen y acum -= 100.
const FRAME_STEP := 100
## Velocidad máxima de una animación de Fusion (rango observado 0..100).
const SPEED_MAX := 100

# --- Ritmo de las animaciones (A31 / A31b / A285 / A286, docs/DECISIONES.md) --
## Mínimo entre el ritmo del original y Sonic_Animate de Sonic 3.
## Caminar, correr, carrera rápida y peel-out: (max(0, $800 - |gsp|) >> 8) + 1,
## con |gsp| entero en subpíxeles; el peel-out usa la velocidad de sus piernas
## pasada a subpíxeles. Bola: (max(0, $400 - |gsp|) >> 8) + 1.
## Spindash: 1 tick por imagen siempre.
## Cuando el original (anim_speed) es más rápido, anim_ticks devuelve 0 y se usa
## el acumulador de Fusion. Es el mismo ritmo en ANIMATION = SMOOTH y CLASSIC.
const PACE_BASE_TICKS := 8
const PACE_ROLL_BASE_TICKS := 4
const PACE_MIN_TICKS := 1
const PACED_ANIMS: Array[int] = [ANIM_WALK, ANIM_RUN, ANIM_RUN_FAST]
## Sonic 3 (AniSonic01) gasta 4 imágenes por ciclo de carrera; la nuestra
## (animación 2) tiene las que traiga el JSON. El ciclo completo dura lo mismo:
## 4 imágenes de Sonic 3 por la espera de sonic3_ticks.
const PACE_RUN_CYCLE_IMAGES := 4

# --- Rotación en pendientes (A27 / A285, docs/DECISIONES.md) ----------------
## Por defecto, fluida: el sprite toma el ángulo exacto del suelo (256 unidades
## = 360°). Con classic_rotation vuelve a los pasos de 45° de Sonic 3, con margen.
const CLASSIC_ROTATION_DEFAULT := false
## ESTIMADO (recuerdo de Mania): suelo casi plano, el sprite queda derecho con el
## ángulo a esta distancia de 0 o menos, en unidades de 256.
const FLAT_ANGLE_MAX := 4
## Animaciones que giran en modo fluido; las demás son poses derechas.
const ROTATING_ANIMS: Array[int] = [ANIM_WALK, ANIM_RUN, ANIM_SKID, ANIM_RUN_FAST]
const ANGLE_FULL := 0x100
## Distancia al múltiplo de 90° más cercano: ((a + $20) & $3F) - $20.
const QUADRANT_HALF := 0x20
const QUADRANT_MASK := 0x3F

## Modo clásico (ClassicTilt): solo giran caminar, correr y carrera rápida
## (también en el aire sin bola); las demás poses van rectas.
const CLASSIC_ROTATING_ANIMS: Array[int] = [ANIM_WALK, ANIM_RUN, ANIM_RUN_FAST]
const ANGLE_MASK := 0xFF
## Sectores de 45° de media vuelta (planeo).
const GLIDE_HALF_TURN_SECTORS := 4

# --- Parpadeo de invulnerabilidad (Sonic 2, Obj01_Display) -------------------
## "move.w invulnerable_time(a0),d0 / beq (dibuja) / subq.w #1 / lsr.w #3,d0 /
## bcc.s Obj01_ChkInvin": con el contador d0 (antes de restar) distinto de 0,
## se dibuja solo si el bit que sale por el carry (bit 2 de d0) vale 1:
## 4 ticks visible, 4 oculto. Player.blink_time es ese d0.
## Pies sobre el suelo (A23) ... -> wait, let's place CORKSCREW constants cleanly after BLINK_SHIFT
const BLINK_SHIFT := 3

# --- Sacacorchos detrás de la cinta (A45) -------------------------------------
## Active 53 (7667.png, 237x127, hotspot (-76, -59)) cubre el tramo desde
## xs[0] + 164 hasta el extremo derecho de 'Active 54' (F9 #2118 / F10 #2036).
## Con Level antes que Objects en el árbol, z_index = -1 deja al jugador
## delante de Middle (-2, Backdrop 34) y detrás de Active 53 (-1 en Objects).
const CORKSCREW_FRONT_OFFSET_X := 164
const CORKSCREW_BEHIND_Z := -1

# --- Pies sobre el suelo (A23) -----------------------------------------------
## Fusion pone el sprite en la X/Y del jugador (F9 #355), pero su física no usa
## los radios de Sonic 2. Aquí el dibujo baja (o sube) lo que haga falta para
## que el borde inferior opaco quede en el borde de la caja de colisión:
##   desplazamiento = height_radius + FLOOR_GAP - foot_line(dirección)
## FLOOR_GAP: de pie en un suelo cuya superficie es la fila S, el centro queda
## en S - height_radius - 1; el suelo está height_radius + 1 px bajo el centro.
const FLOOR_GAP := 1
## Pose inicial (A155): máxima distancia, en px, entre los pies y el suelo para
## dar por apoyado al jugador que aún no ha simulado ningún tick.
const INITIAL_FLOOR_TOLERANCE := 1

## Por encima de todos los nodos de prioridad 0 (Level, Player, cámara).
const PROCESS_PRIORITY := 100

## Jugador que se dibuja. Se puede cambiar en tiempo de ejecución. Si no es
## un Player, el animador se oculta.
@export var target: Node2D = null
## Objeto Active de Fusion con los sprites. Cambia con la ficha del jugador.
@export var object_handle := SONIC_OBJECT_HANDLE
## Personaje al que corresponden object_handle y skin.
var _art_character := C.CHARACTER_SONIC
var skin: PlayerSkin = PlayerArt.skin_for(C.CHARACTER_SONIC)
## Colas; null hasta que hay un personaje que las tenga.
var tail: PlayerTail = null

## Estado de la animación (solo lectura desde fuera).
var data: PlayerAnimationData = null
## Estado que se dibuja (ANIM_*); su índice en el objeto es skin.body_anim().
var anim := -1
var direction := DIR_RIGHT
var frame := 0
var accumulator := 0
## Duración en ticks de la imagen actual en el ritmo de Sonic 3 (A31); ahí
## accumulator cuenta ticks. 0: la animación va con el acumulador de Fusion.
var frame_hold := 0
## Pasadas completas (para repeat N > 0).
var loops := 0
## repeat N > 0 terminado: queda en la última imagen.
var finished := false
## Pasos de 45° de Sonic 2 en lugar de la rotación fluida (opción futura).
var classic_rotation := CLASSIC_ROTATION_DEFAULT
## Giro que se dibuja, en unidades de ángulo (0..255, horario en pantalla).
var rotation_angle := 0
## Postura de 45° del modo clásico, con su margen contra baches.
var _classic_tilt := ClassicTilt.new()
## Píxel donde se dibuja (el centro del target).
var draw_x := 0
var draw_y := 0
## Desplazamiento del sprite hacia los pies, en px, antes de girarlo (A23).
var foot_offset := 0
## Desplazamiento horizontal del sprite pegado a la pared, en px (A55).
var wall_offset := 0
## Ajuste de los pies en pendiente, en px sobre la normal (A27, slope_drop_for).
var slope_drop := 0.0

var sprite: Sprite2D

## Lo dibujado es la pose inicial: el primer tick elige la animación de cero.
var _initial_pose := false

## PlayerAnimationData.Direction -> foot_line() (compartida entre animadores).
static var _foot_lines := {}
## PlayerAnimationData.Direction -> Array de Vector2i(izq, der) para wall_reach().
static var _wall_reaches := {}


func _init() -> void:
	process_physics_priority = PROCESS_PRIORITY
	sprite = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)


func _ready() -> void:
	_apply_animation_from_settings()
	UserSettings.subscribe(self, _apply_animation_from_settings)
	show_initial_pose()
	# La escena aún puede orientar al jugador después de añadirlo al nivel
	# (add_player y luego facing_left): se repite al acabar el montaje.
	show_initial_pose.call_deferred()


func _apply_animation_from_settings() -> void:
	classic_rotation = UserSettings.is_classic_animation()


func _physics_process(_delta: float) -> void:
	tick()


## Un tick de dibujo: elige animación, avanza la imagen y coloca el sprite.
func tick() -> void:
	var p := _prepare_draw()
	if p == null:
		return
	var next := anim_for(p, -1 if _initial_pose else anim)
	var swapped := _sync_form(p, next)
	var changed := next != anim or _initial_pose or swapped
	_initial_pose = false
	if changed:
		set_animation(next)
	direction = direction_for(p, anim)
	var d := current_direction()
	if d == null:
		return
	# ESTIMADO (B7, sección 2: fórmula del runtime de Fusion SIN CONFIRMAR):
	# en el tick del cambio no se avanza, así la imagen 0 se dibuja al menos
	# un tick aunque la velocidad sea 100.
	var ticks := anim_ticks(p, anim, d.speed)
	if changed:
		frame_hold = 0 if anim == ANIM_RUN else ticks
	elif anim == ANIM_RUN:
		if frame_hold > 0:
			frame_hold = 0
			accumulator = 0
		advance(run_speed(p, d.speed, d.frame_count()))
	elif ticks > 0:
		advance_ticks(ticks)
	else:
		if frame_hold > 0:
			frame_hold = 0
			accumulator = 0
		advance(anim_speed(p, anim, d.speed))
	var held := skin.fixed_frame(p, anim)
	if held != PlayerSkin.NO_ANIM:
		frame = held
	# Quien va sujeto no espera ni se impacienta: la primera imagen, fija.
	if p.held_still and anim == ANIM_IDLE:
		frame = 0
		accumulator = 0
		frame_hold = 0
	rotation_angle = _update_rotation(p, anim)
	_place(p, current_direction())
	_draw_tail(p, true)


## Dibuja al jugador recién colocado sin esperar un tick (A155): solo si aún no
## ha simulado ninguno y tiene el suelo bajo los pies (quien entra por el aire
## aparece con su primer tick). Solo lee el jugador y no avanza la animación:
## el primer tick() da lo mismo que sin esta llamada.
func show_initial_pose() -> void:
	if anim != -1 and not _initial_pose:
		return
	var p := _prepare_draw()
	if p == null or p.frame_count != 0 or not _stands_on_floor(p):
		return
	# Apoyado aunque grounded aún sea false: sin cuadro suelto de aire.
	set_animation(anim_for(p, -1, true))
	_initial_pose = true
	direction = direction_for(p, anim)
	var d := current_direction()
	if d == null:
		return
	rotation_angle = _update_rotation(p, anim)
	_place(p, d)
	_draw_tail(p, false)


## Un tick de espera con el nivel detenido tras la tarjeta del acto: quien está de
## pie sigue animado (las colas de Tails). Repite solo el principio de la pose,
## sin llegar a la impaciencia, y al arrancar el nivel el primer tick() la
## empieza de cero. Solo dibujo.
func wait_tick() -> void:
	if anim != ANIM_IDLE or not target is Player:
		return
	var d := current_direction()
	if d == null:
		return
	advance(d.speed)
	if d.repeat_frame > 0:
		frame %= d.repeat_frame
	_initial_pose = true
	_place(target as Player, d)


## Cambia entre la ficha normal y la Super según el jugador. true si cambió.
## Los gráficos Super se cargan en cuanto la partida permite transformarse, para
## no parar el juego al hacerlo.
func _sync_form(p: Player, state: int) -> bool:
	var wanted := PlayerArt.skin_for(_art_character)
	if p.super_allowed or p.super_form.active:
		var form := SuperSkin.for_character(_art_character)
		for handle in form.handles():
			PlayerArt.keep(handle)
			PlayerAnimationData.for_object(handle)
		if SuperSkin.is_drawn(p) and form.covers(state):
			wanted = form
	if wanted == skin:
		return false
	skin = wanted
	object_handle = skin.body_handle
	data = PlayerAnimationData.for_object(object_handle)
	return true


## Las colas van con el cuerpo ya colocado.
func _draw_tail(p: Player, advance_tail: bool) -> void:
	if tail == null:
		if skin.tail_handle == 0:
			return
		tail = PlayerTail.new()
		add_child(tail)
		move_child(tail, 0)  # detrás del cuerpo
	tail.update(p, skin, anim, sprite.position, sprite.visible, classic_rotation, advance_tail)


## Parte común de tick() y show_initial_pose(): carga los datos y pone la
## visibilidad y la capa. null si no hay nada que dibujar.
func _prepare_draw() -> Player:
	# Sin target, o un target que no es un Player: no hay nada que dibujar.
	var p := target as Player
	if p != null and p.character_id != _art_character:
		_art_character = p.character_id
		skin = PlayerArt.skin_for(_art_character)
		object_handle = skin.body_handle
		data = null
		anim = -1
		if tail != null:
			tail.visible = false
	if p != null and data == null:
		for handle in skin.handles():
			PlayerArt.keep(handle)
		PlayerArt.keep(object_handle)
		data = PlayerAnimationData.for_object(object_handle)
	if p == null or data == null:
		visible = false
		z_index = 0
		return null
	visible = true
	z_index = CORKSCREW_BEHIND_Z if is_behind_corkscrew(p) else 0
	# Parpadeo: solo la visibilidad del sprite (Obj01_Display).
	# Herido o muerto: Obj01_Hurt / _Dead no pasan por Obj01_Display, siempre se ve.
	sprite.visible = p.hurt or p.dead or blink_visible(p.blink_time)
	return p


## Alguno de los dos sensores de los pies toca el terreno (solo lectura).
static func _stands_on_floor(p: Player) -> bool:
	if p.collision_map == null:
		return false
	var feet := p.pixel_y() + p.height_radius
	for side in [-1, 1]:
		var found := [null]
		var distance := TileSensor.find_floor(p.collision_map, p.collision_layer_index, true,
				feet, p.pixel_x() + side * p.width_radius, C.TILE_SIZE, false, true, found)
		if found[0] != null and absi(distance) <= INITIAL_FLOOR_TOLERANCE:
			return true
	return false


## Cambia de animación: imagen 0, acumulador 0.
func set_animation(index: int) -> void:
	anim = index
	frame = 0
	accumulator = 0
	frame_hold = 0
	loops = 0
	finished = false


## Datos de la dirección que se dibuja: la de facing; si la animación no la
## tiene, la 0 tal cual (anim 24: ya dibuja hacia la izquierda), sin voltear.
## null si la animación no existe en el objeto.
func current_direction() -> PlayerAnimationData.Direction:
	if data == null:
		return null
	var index := skin.body_anim(anim)
	var d := data.get_direction(index, direction)
	if d == null:
		d = data.get_direction(index, DIR_RIGHT)
	return d


## Dirección que realmente se dibuja (0 o 16).
func drawn_direction() -> int:
	var d := current_direction()
	return d.direction if d != null else -1


## Avanza la imagen un tick con la velocidad dada (0..100).
## ESTIMADO (B7, sección 2): acumulador al estilo de Fusion. Al pasar la
## última imagen: repeat 0 vuelve a repeat_frame; repeat N > 0 vuelve a
## repeat_frame hasta completar N pasadas y luego se queda en la última.
func advance(speed: int) -> void:
	var d := current_direction()
	if d == null or finished:
		return
	var count := d.frame_count()
	if frame >= count:
		frame = count - 1
	accumulator += clampi(speed, 0, SPEED_MAX)
	while accumulator >= FRAME_STEP:
		accumulator -= FRAME_STEP
		if frame + 1 < count:
			frame += 1
			continue
		if d.repeat > 0:
			loops += 1
			if loops >= d.repeat:
				finished = true
				accumulator = 0
				return
		frame = clampi(d.repeat_frame, 0, count - 1)


## Un tick del ritmo de Sonic 3. next_ticks es la duración que toma la imagen
## siguiente: como anim_frame_duration, no cambia a mitad de una imagen.
func advance_ticks(next_ticks: int) -> void:
	if frame_hold <= 0:
		frame_hold = next_ticks
		accumulator = 0
	accumulator += 1
	if accumulator >= frame_hold:
		accumulator = 0
		advance(FRAME_STEP)  # exactamente una imagen
		frame_hold = next_ticks


## Animación para el estado del jugador. Función pura: solo lee p (y la
## animación anterior, para que el frenado siga hasta cambiar de sentido).
## standing: se dibuja apoyado aunque p.grounded sea false (pose inicial).
static func anim_for(p: Player, previous := -1, standing := false) -> int:
	var grounded := p.grounded or standing
	# Colgado de un Rotate Block (A40) o de una barra (A480): la anim 15 de
	# PlayerSkin_Sonic, sea cual sea la velocidad.
	if p.is_hanging():
		return ANIM_HANG
	if p.drowning:
		return ANIM_DROWN
	if p.dead:
		return ANIM_DEATH
	if p.hurt or p.frozen:
		return ANIM_HURT
	if p.victory_pose and grounded:
		return ANIM_VICTORY
	var own_pose := _anim_for_pose(p)
	if own_pose != -1:
		return own_pose
	# Sacacorchos (A35; F9 #2124 pone N = 1 y #864 la anim 7, aunque no ruede;
	# #2120 exige apoyado: si un resorte despega en este tick, manda el resorte).
	# En las demás rampas manda el estado normal (rodando por #2123).
	if grounded and p.ramp != null and p.ramp.forces_ball():
		return ANIM_ROLL
	if not grounded:
		# Caída inicial de Final Fall 1 (A34; F9 E#2390 Active 5 -> Y=9 -> E#892
		# anim 8): mientras fall_intro_lock siga activo y el jugador esté en el aire.
		if _is_fall_intro(p):
			return ANIM_HURT
		# Resorte (filas 14/20, G = velocidad Y): gana a la bola, como en S2,
		# donde AniIDSonAni_Spring reemplaza la anim aunque siga rodando.
		if p.spring_launched:
			return ANIM_SPRING_UP if p.ysp < 0 else ANIM_SPRING_FALL
		if p.rolling or p.jumping:
			return ANIM_ROLL
		# Si el suelo desaparece cargando, la carga sigue (A366, como Sonic 2).
		if p.spindash:
			return ANIM_SPINDASH
		# Caída sin rodar (bajar de un borde): como Sonic 2, sigue con la
		# animación de moverse según la velocidad.
		return _anim_by_speed(p)
	if p.spindash:
		return ANIM_SPINDASH
	if p.rolling:
		return ANIM_ROLL
	if p.gsp != 0:
		# Con move_lock el jugador ignora izquierda/derecha (PlayerGround._move):
		# no frena aunque se pulse el lado contrario.
		var input := p.last_input
		var against := (p.gsp > 0 and input.left and not input.right) or (p.gsp < 0 and input.right and not input.left)
		if p.move_lock == 0 and against and (absi(p.gsp) >= C.SKID_MIN_SPEED or previous == ANIM_SKID):
			return ANIM_SKID
		if _is_pushing_toward_wall(p):
			return ANIM_PUSH_LEFT if p.facing_left else ANIM_PUSH_RIGHT
		return _anim_by_speed(p)
	# Empujar (INVENTARIO filas 23/24: Y==0, quieto) solo mientras se pulsa
	# hacia donde mira. Player.pushing puede quedar en true tras tocar la
	# pared (auditoría A10, hallazgo 1), así que no basta por sí solo.
	# Gana al equilibrio para que no parpadee al chocar contra una pared en un
	# borde (A189).
	if p.pushing and _pressing_forward(p):
		return ANIM_PUSH_LEFT if p.facing_left else ANIM_PUSH_RIGHT
	# Equilibrio (Sonic_Balance, Player.balance): en S2 Sonic_Move pone la
	# anim antes de Sonic_Lookup/Duck, así que gana a mirar arriba. Player
	# no da balance con move_lock; en el borde PlayerGround._move impide agacharse
	# (Sonic_Balance salta Sonic_Duck), así que balance y Duck no coinciden.
	if p.balance > 0:
		return ANIM_BALANCE_RIGHT
	if p.balance < 0:
		return ANIM_BALANCE_LEFT
	if p.ducking:
		return ANIM_DUCK
	# Mirar arriba: como PlayerGround._move, sin move_lock y en suelo plano.
	var flat := ((p.ground_angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK) == 0
	if p.move_lock == 0 and flat and p.last_input.up and not p.last_input.down:
		return ANIM_LOOK_UP
	return ANIM_IDLE


## Pose de la tabla (PlayerBoard) o de la habilidad propia en curso
## (CharacterMoves.pose), o -1. Las poses 33..37 son el índice de su animación;
## la caída es el estado Y = 9 del original, que dibuja la de daño.
static func _anim_for_pose(p: Player) -> int:
	if p.bar_spin:
		return ANIM_BAR_SPIN
	if p.super_form.transform_ticks > 0:
		return ANIM_TRANSFORM
	if p.board.pose == PlayerBoard.POSE_FALL:
		return ANIM_HURT
	if p.board.pose != PlayerBoard.POSE_NONE:
		return p.board.pose
	match p.character.pose():
		CharacterMoves.Pose.WALL_GRAB:
			return ANIM_WALL
		CharacterMoves.Pose.PEELOUT_CHARGE:
			return _peelout_anim(p.character.pose_ticks())
		CharacterMoves.Pose.FLY:
			return ANIM_FLY
		CharacterMoves.Pose.FLY_TIRED:
			return ANIM_FLY_TIRED
		CharacterMoves.Pose.SWIM:
			return ANIM_SWIM
		CharacterMoves.Pose.SWIM_TIRED:
			return ANIM_SWIM_TIRED
		CharacterMoves.Pose.GLIDE:
			return _glide_anim(p.character.glide_angle())
		CharacterMoves.Pose.GLIDE_FALL:
			return ANIM_GLIDE_FALL
		CharacterMoves.Pose.SLIDE:
			return ANIM_SLIDE
		CharacterMoves.Pose.LAND:
			return ANIM_LAND if _still_recovering(p) else -1
		CharacterMoves.Pose.GET_UP:
			return ANIM_GET_UP if _still_recovering(p) else -1
		CharacterMoves.Pose.CLIMB_HOLD, CharacterMoves.Pose.CLIMB_UP, CharacterMoves.Pose.CLIMB_DOWN:
			return ANIM_CLIMB
		CharacterMoves.Pose.CLIMB_LEDGE:
			return ANIM_CLIMB_LEDGE
	return -1


## Recto en los sectores de 45° de la derecha y la izquierda; entre medias, a
## media vuelta (S3K, RawAni_Knuckles_GlideTurn).
static func _glide_anim(angle: int) -> int:
	var sector := ((angle + ClassicTilt.SECTOR_BIAS) & ANGLE_MASK) >> ClassicTilt.SECTOR_SHIFT
	return ANIM_GLIDE if sector % GLIDE_HALF_TURN_SECTORS == 0 else ANIM_GLIDE_TURN


## La recuperación se ve mientras sigue en el suelo sin hacer otra cosa.
static func _still_recovering(p: Player) -> bool:
	return p.grounded and not p.rolling and not p.spindash


## Animación de la carga del peel-out según CS.G (ver PEELOUT_ANIM_*).
static func _peelout_anim(counter: int) -> int:
	if counter <= PEELOUT_ANIM_WALK_MAX:
		return ANIM_WALK
	if counter <= PEELOUT_ANIM_RUN_MAX:
		return ANIM_RUN
	return ANIM_RUN_FAST


## Obj01_Display: t es invulnerable_time antes de restarle 1 (Player.blink_time).
## Visible con t == 0 o con el carry de "lsr.w #3" (bit 2 de t) a 1.
static func blink_visible(t: int) -> bool:
	if t == 0:
		return true
	return ((t >> (BLINK_SHIFT - 1)) & 1) == 1


## Dirección pedida para la animación: la de facing, salvo el equilibrio, que
## mira siempre hacia el borde (INVENTARIO filas 21/22: la 21 solo tiene dir 0
## y la 22 solo dir 16), y el frenado (ANIM_SKID, F9 #850-#853), que mira en
## sentido contrario al avance. Como Sonic 1 (Sonic_Balance fuerza el bit 0 de
## status), pero aquí solo en el dibujo: facing_left no cambia.
## Al resbalar cuesta abajo (move_lock) camina hacia donde pulsa si gsp va a ese lado.
static func direction_for(p: Player, index: int) -> int:
	if index == ANIM_BALANCE_RIGHT:
		return DIR_RIGHT
	if index == ANIM_BALANCE_LEFT:
		return DIR_LEFT
	if index == ANIM_SKID:
		if p.gsp > 0:
			return DIR_LEFT
		if p.gsp < 0:
			return DIR_RIGHT
		return DIR_RIGHT if p.facing_left else DIR_LEFT
	var sliding := _sliding_direction(p, index)
	if sliding != -1:
		return sliding
	return DIR_LEFT if p.facing_left else DIR_RIGHT


## Dirección de la entrada al resbalar con move_lock (caminar/correr) o -1.
static func _sliding_direction(p: Player, index: int) -> int:
	if not p.grounded or p.move_lock <= 0 or not CLASSIC_ROTATING_ANIMS.has(index):
		return -1
	if p.last_input.left and not p.last_input.right and p.gsp < 0:
		return DIR_LEFT
	if p.last_input.right and not p.last_input.left and p.gsp > 0:
		return DIR_RIGHT
	return -1


## El jugador pulsa hacia donde mira (y no hacia el otro lado).
static func _pressing_forward(p: Player) -> bool:
	var input := p.last_input
	if p.facing_left:
		return input.left and not input.right
	return input.right and not input.left


## Empujar mientras gsp aún acumula subpíxeles entre dos choques contra la pared (A189).
static func _is_pushing_toward_wall(p: Player) -> bool:
	if not p.pushing or not _pressing_forward(p):
		return false
	var toward_wall := (p.facing_left and p.gsp < 0) or (not p.facing_left and p.gsp > 0)
	return toward_wall and absi(p.gsp) < C.PUSH_ANIM_MAX_SPEED


## true si el jugador está bajo el bloqueo de caída inicial del nivel
## (Active 5 / fall_intro_lock, F9 E#2390).
static func _is_fall_intro(p: Player) -> bool:
	var parent := p.get_parent()
	if parent == null:
		return false
	var triggers := parent.get("triggers") as LevelTriggers
	return triggers != null and triggers.is_player_intro_locked(p)


## Int(B) del original: |gsp| en píxeles por tick (entero).
static func speed_px(p: Player) -> int:
	return absi(p.gsp) >> C.SUBPIXEL_SHIFT


static func _anim_by_speed(p: Player) -> int:
	var b := speed_px(p)
	if b < RUN_MIN_PX:
		return ANIM_WALK
	if b <= RUN_MAX_PX:
		return ANIM_RUN
	return ANIM_RUN_FAST


## Espera de Sonic 3 (Animate_Sonic, loc_1275A y loc_12A5E) con la velocidad
## entera en subpíxeles: (max(0, base - |velocidad|) >> 8) + 1 ticks.
static func sonic3_ticks(base_px: int, speed_subpx: int) -> int:
	var base_subpx := base_px << C.SUBPIXEL_SHIFT
	return (maxi(0, base_subpx - absi(speed_subpx)) >> C.SUBPIXEL_SHIFT) + PACE_MIN_TICKS


## Ticks por imagen en el ritmo de Sonic 3 (A31 / A31b / A285 / A286); 0 si la
## animación va con la velocidad de anim_speed (una animación sin ese ritmo, o
## cuando el ritmo del original es más rápido que la fórmula). En ANIM_RUN es
## la espera de Sonic 3 (4 imágenes por ciclo): run_speed la reparte entre las
## imágenes reales de la animación.
static func anim_ticks(p: Player, index: int, data_speed := 0) -> int:
	if index == ANIM_SPINDASH:
		return PACE_MIN_TICKS
	if index == ANIM_ROLL:
		var roll_formula := sonic3_ticks(PACE_ROLL_BASE_TICKS, p.gsp)
		return _min_with_classic(roll_formula, p, index, data_speed)
	if not PACED_ANIMS.has(index):
		return 0
	var speed_subpx := p.gsp
	if _is_charging_peelout(p):
		speed_subpx = peelout_leg_speed_px(p.character.pose_ticks()) << C.SUBPIXEL_SHIFT
	var formula := sonic3_ticks(PACE_BASE_TICKS, speed_subpx)
	return _min_with_classic(formula, p, index, data_speed)


## Velocidad del acumulador para ANIM_RUN (A286): el ciclo completo de
## frame_count() imágenes nuestras dura lo mismo que el de Sonic 3, 4 imágenes
## de la espera de sonic3_ticks. Redondeada al entero más cercano y con tope
## SPEED_MAX; si queda por debajo del original de Fusion, manda el original.
static func run_speed(p: Player, data_speed: int, frame_count: int) -> int:
	var speed_subpx := p.gsp
	if _is_charging_peelout(p):
		speed_subpx = peelout_leg_speed_px(p.character.pose_ticks()) << C.SUBPIXEL_SHIFT
	var wait := sonic3_ticks(PACE_BASE_TICKS, speed_subpx)
	var speed := 0
	if wait > 0 and frame_count > 0:
		speed = roundi(float(FRAME_STEP) * float(frame_count) / float(PACE_RUN_CYCLE_IMAGES * wait))
	speed = clampi(speed, 0, SPEED_MAX)
	var classic_speed := clampi(anim_speed(p, ANIM_RUN, data_speed), 0, SPEED_MAX)
	return maxi(speed, classic_speed)


## Regla de Zuy (A31b): nunca más lento que el original. Devuelve formula si
## formula <= FRAME_STEP / velocidad_clásica, o 0 para usar el acumulador clásico.
static func _min_with_classic(formula: int, p: Player, index: int, data_speed: int) -> int:
	var classic_speed := clampi(anim_speed(p, index, data_speed), 0, SPEED_MAX)
	if classic_speed > 0 and formula * classic_speed > FRAME_STEP:
		return 0
	return formula


static func _is_charging_peelout(p: Player) -> bool:
	return p.character.pose() == CharacterMoves.Pose.PEELOUT_CHARGE


## Peel-out como Sonic CD (ESTIMADO): gsp es 0 durante la carga; las piernas
## siguen una velocidad que sube hasta la de salida con la carga llena. Int(px).
static func peelout_leg_speed_px(counter: int) -> int:
	var charge := mini(counter, C.PEELOUT_CHARGE_TICKS)
	return charge * (C.PEELOUT_SPEED >> C.SUBPIXEL_SHIFT) / C.PEELOUT_CHARGE_TICKS


## Velocidad de la animación este tick: la dinámica del original (a=19) en
## caminar, correr, rodar y spindash; la del JSON en las demás. En caminar y
## correr es la referencia con la que _min_with_classic decide si manda el
## acumulador de Fusion (ver anim_ticks).
static func anim_speed(p: Player, index: int, data_speed: int) -> int:
	if _is_charging_peelout(p):
		# Carga (gsp = 0): velocidad por CS.G (#42/#43); la anim 29 no la cambia.
		if index == ANIM_WALK:
			return p.character.pose_ticks() / PEELOUT_WALK_SPEED_DIV + PEELOUT_WALK_SPEED_BASE
		if index == ANIM_RUN:
			return PEELOUT_RUN_SPEED
		return data_speed
	var b := speed_px(p)
	match index:
		PlayerBoard.POSE_TRICK:
			return BOARD_TRICK_SPEED
		ANIM_WALK:
			return WALK_SPEED_BASE + b * WALK_SPEED_FACTOR
		ANIM_RUN, ANIM_RUN_FAST:
			return RUN_SPEED_BASE + b * RUN_SPEED_FACTOR
		ANIM_ROLL:
			return ROLL_SPEED_BASE + b * ROLL_SPEED_FACTOR
		ANIM_SPINDASH:
			var j := p.spindash_counter >> C.SPINDASH_CHARGE_INDEX_SHIFT
			var s := j * SPINDASH_SPEED_FACTOR
			return s if s > 0 else data_speed
	return data_speed


## true si el jugador recorre el tramo del sacacorchos que queda detrás de
## 'Active 53' (A45): solo dibujo, sin tocar la física.
static func is_behind_corkscrew(p: Player) -> bool:
	if p == null or not p.grounded or p.ramp == null:
		return false
	if p.ramp.behavior != "corkscrew_collision":
		return false
	var s := clampi(p.ramp_pos, 0, p.ramp.length())
	var sx := p.ramp.surface_at(s).x >> C.SUBPIXEL_SHIFT
	return sx >= p.ramp.xs[0] + CORKSCREW_FRONT_OFFSET_X


## Giro del sprite en unidades de ángulo (0..255). Fluido: solo las animaciones
## de ROTATING_ANIMS, con el ángulo exacto salvo en suelo casi plano. En el aire
## sin bola sigue a ground_angle, que la física lleva a 0 de 2 en 2
## (Sonic_JumpAngle). Clásico: el sector de 45° de rotation_sector_for.
static func rotation_angle_for(p: Player, index: int, classic := CLASSIC_ROTATION_DEFAULT) -> int:
	if classic:
		return rotation_sector_for(p, index) << ClassicTilt.SECTOR_SHIFT
	if not ROTATING_ANIMS.has(index):
		return 0
	var a := p.ground_angle & ANGLE_MASK
	if a <= FLAT_ANGLE_MAX or a >= ANGLE_FULL - FLAT_ANGLE_MAX:
		return 0
	return a


## Giro que se dibuja este tick. El clásico recuerda su postura (ClassicTilt);
## SMOOTH no tiene estado.
func _update_rotation(p: Player, index: int) -> int:
	if classic_rotation and classic_rotates(p, index):
		return _classic_tilt.update(p) << ClassicTilt.SECTOR_SHIFT
	_classic_tilt.reset()
	return 0 if classic_rotation else rotation_angle_for(p, index, false)


## true si la pose gira en modo clásico: caminar, correr y carrera rápida, en
## el suelo o en el aire sin bola (loc_126A4 no mira si está en el suelo).
static func classic_rotates(p: Player, index: int) -> bool:
	if not CLASSIC_ROTATING_ANIMS.has(index):
		return false
	return not p.rolling and index != ANIM_ROLL


## Sector del modo clásico (0..7). Las poses que no giran van rectas (0).
static func rotation_sector_for(p: Player, index: int) -> int:
	if not classic_rotates(p, index):
		return 0
	return ClassicTilt.sector_from_angle(p.ground_angle)


func _place(p: Player, d: PlayerAnimationData.Direction) -> void:
	draw_x = p.pixel_x()
	draw_y = p.pixel_y()
	if get_parent() == p:
		position = Vector2.ZERO
	elif is_inside_tree() and p.is_inside_tree():
		global_position = Vector2(draw_x, draw_y)
	else:
		position = Vector2(draw_x, draw_y)
	var f := clampi(frame, 0, d.frame_count() - 1)
	var hs := d.hotspots[f]
	sprite.texture = d.textures[f]
	# El sprite gira alrededor de su hotspot, que parte del centro del jugador y
	# se aparta de él hacia los pies (A23), siempre en píxeles enteros.
	sprite.offset = Vector2(-hs.x, -hs.y)
	# La ficha normal del personaje, también en Super.
	if p.grounded and PlayerArt.skin_for(p.character_id).rests_on_edge(anim):
		_place_on_edge(p, d)
		return
	var radians := rotation_angle * TAU / ANGLE_FULL
	sprite.rotation = radians
	foot_offset = foot_offset_for(p, anim, d, skin)
	wall_offset = wall_offset_for(p, anim, d, f if skin.wall_contact_per_frame() else -1)
	slope_drop = 0.0
	if not classic_rotation and p.grounded and rotation_angle != 0:
		slope_drop = slope_drop_for(p, rotation_angle)
	# El desplazamiento gira con el sprite: sigue la normal del suelo.
	sprite.position = Vector2(wall_offset, foot_offset + slope_drop).rotated(radians).round() \
			+ Vector2(skin.draw_shift(p, anim))


## Apoya la recta del borde inferior (PlayerSkin.edge_line) en el suelo (A483).
## Fluido: gira lo que falta entre la inclinación dibujada y la del suelo.
## Clásico: no gira, y la recta pasa por el punto de apoyo bajo el centro.
func _place_on_edge(p: Player, d: PlayerAnimationData.Direction) -> void:
	var line := PlayerSkin.edge_line(d)
	var drawn := atan(line.x)
	var ground := p.ground_angle * TAU / ANGLE_FULL
	rotation_angle = 0 if classic_rotation \
			else roundi((ground - drawn) * ANGLE_FULL / TAU) & ANGLE_MASK
	sprite.rotation = rotation_angle * TAU / ANGLE_FULL
	var slant := drawn + sprite.rotation  # inclinación con la que queda el borde
	var floor_distance := p.height_radius + FLOOR_GAP + slope_drop_for(p, p.ground_angle)
	var below := line.y * cos(drawn)  # del hotspot a la recta, sobre su normal
	var push := floor_distance * cos(ground - slant) - below
	wall_offset = 0
	foot_offset = roundi(p.height_radius + FLOOR_GAP - below)
	slope_drop = push - (p.height_radius + FLOOR_GAP - below)
	sprite.position = Vector2(0, push).rotated(slant).round() + Vector2(skin.draw_shift(p, anim))


## Desplazamiento del dibujo para la pose actual. Pegado a la pared no hay suelo
## que tocar: queda donde lo pone Fusion. Sin art, la ficha del personaje.
static func foot_offset_for(p: Player, index: int, d: PlayerAnimationData.Direction,
		art: PlayerSkin = null) -> int:
	if art == null:
		art = PlayerArt.skin_for(p.character_id)
	if not art.aligns_feet(index):
		return 0
	var line := art.foot_line_override(index)
	if line == PlayerSkin.NO_ANIM:
		line = foot_line(d)
	return p.height_radius + FLOOR_GAP - line


## En pendiente, la distancia del centro al suelo sobre la normal no es
## height_radius + FLOOR_GAP: los sensores de Sonic 2 miden en vertical (u
## horizontal) y a ± width_radius, así que apoya el sensor de arriba. Con phi =
## ángulo respecto al eje del modo (múltiplo de 90°), la distancia es
## (radio + 1) cos phi + width_radius sen |phi|. Devuelve la diferencia (hasta
## unos 2 px; 0 en múltiplos de 90°) para que los pies no floten.
static func slope_drop_for(p: Player, angle: int) -> float:
	var units := ((angle + QUADRANT_HALF) & QUADRANT_MASK) - QUADRANT_HALF
	var phi := absi(units) * TAU / ANGLE_FULL
	return (p.height_radius + FLOOR_GAP) * (cos(phi) - 1.0) + p.width_radius * sin(phi)


## Borde inferior opaco de la animación, en px bajo el hotspot (primera fila
## libre). Es la mediana de sus imágenes: así un cuadro con los pies en el aire
## (anim 1, imagen 7) o la bola, que cambia de alto, no hacen saltar el dibujo.
static func foot_line(d: PlayerAnimationData.Direction) -> int:
	if _foot_lines.has(d):
		return _foot_lines[d]
	var lines: Array[int] = []
	for i in d.frame_count():
		var image := d.textures[i].get_image()
		if image.is_compressed():
			image.decompress()
		lines.append(image.get_used_rect().end.y - d.hotspots[i].y)
	lines.sort()
	var line := lines[lines.size() / 2]
	_foot_lines[d] = line
	return line


## Desplazamiento horizontal pegado a la pared (A55): coloca la columna opaca
## más salida justo en el último píxel libre (centro + lado * (10 + wall_gap)).
static func wall_offset_for(p: Player, index: int, d: PlayerAnimationData.Direction,
		image_index := -1) -> int:
	var wall_side := p.character.wall_side()
	if wall_side == 0 or not PlayerArt.skin_for(p.character_id).hugs_wall(p, index):
		return 0
	var side := 1 if wall_side > 0 else -1
	return side * (C.PUSH_SENSOR_DISTANCE + p.character.wall_gap() - wall_reach(d, side, image_index))


## Alcance lateral opaco de la animación hacia side (-1 izquierda, 1 derecha),
## en px desde el hotspot hasta la columna opaca más salida. Sin image_index, el
## máximo de sus cuadros para que el dibujo no tiemble entre ellos.
static func wall_reach(d: PlayerAnimationData.Direction, side: int, image_index := -1) -> int:
	if not _wall_reaches.has(d):
		var reaches: Array[Vector2i] = []
		var most := Vector2i.ZERO
		for i in d.frame_count():
			var image := d.textures[i].get_image()
			if image.is_compressed():
				image.decompress()
			var used := image.get_used_rect()
			var hs := d.hotspots[i]
			var reach := Vector2i.ZERO
			if used.size != Vector2i.ZERO:
				reach = Vector2i(hs.x - used.position.x, used.end.x - 1 - hs.x)
			reaches.append(reach)
			most = most.max(reach)
		reaches.append(most)  # la última entrada (índice -1) es el máximo
		_wall_reaches[d] = reaches
	var pair: Vector2i = _wall_reaches[d][image_index]
	return pair.x if side < 0 else pair.y
