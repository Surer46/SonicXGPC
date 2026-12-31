class_name PixelCamera
extends Camera2D
## Cámara de píxeles enteros que sigue a un target asignable (regla 6e).
##
## Dos modos:
## - Libre (por defecto, como en A1): cada _process se clava en el píxel
##   entero del target. Sin nivel.
## - Nivel (A5, level_driven = true): la mueve Level.tick() una vez por tick
##   fijo, DESPUÉS de los jugadores, con la cámara de Sonic 2 (s2.asm
##   DeformBgLayer L15142 -> ScrollHoriz L18086 y ScrollVerti L18189).
##   cam_x / cam_y son la esquina superior izquierda en píxeles enteros.
##
## El tamaño de pantalla se lee del viewport en tiempo de ejecución (no hay
## 320 ni 224 aquí). El suavizado, el arrastre y los límites de Camera2D
## quedan desactivados: los límites se aplican a mano (Camera_Min/Max_X/Y).
##
## Target: cualquier Node2D. Si es un Player, además usa su estado (en el
## aire, rodando, inertia, bias de mirar arriba/abajo, retraso del spindash y
## registro de posiciones). Si no, se trata como un jugador en el suelo, de
## pie, con inertia 0 y bias normal (decisión registrada en la entrega A5).

const C = preload("res://engine/physics_constants.gd")
## Límites de Camera2D "desactivados" (valor por defecto de Godot).
const _NO_LIMIT := 10000000

@export var target: Node2D = null

## A5: true si la mueve un Level (tick()); entonces _process no la toca.
var level_driven := false
## Esquina superior izquierda de la vista, en píxeles (Camera_X_pos / Camera_Y_pos).
var cam_x := 0
var cam_y := 0
## Camera_Min_X_pos / Camera_Max_X_pos / Camera_Min_Y_pos / Camera_Max_Y_pos.
var min_x := 0
var max_x := 0
var min_y := 0
var max_y := 0
## Tamaño de pantalla forzado (solo pruebas sin árbol). (0, 0) = viewport.
var screen_size_override := Vector2i.ZERO
## A14 (G189 #1769): píxeles que la vista sube sobre cam_y en la cámara de jefe. Solo afecta a
## la posición dibujada (view_y()); cam_y y la lógica de la cámara no cambian.
var boss_offset_y := 0
## A19a (#1769, "- fangstart B"): píxeles que la vista sube además en la arena de Fang. Va
## aparte de boss_offset_y porque ActEnd reescribe aquel en cada tick.
var arena_offset_y := 0
## A573: píxeles que un objeto del nivel (un ascensor) sube además la vista. Su dueño lo
## escribe en cada tick; recolocar la cámara lo pone a 0.
var object_offset_y := 0
## Cámara de Sonic CD (A344): se adelanta al ir rápido, como en el original. La
## enciende quien monta el acto; apagada (replays y pruebas) es la de Sonic 2.
var speed_lead := false
## Adelanto horizontal en 1/256 px.
var _lead := 0
## Límites del mapa (los últimos de set_limits_from_map), para acotar los bloqueos de A14.
var _map_max_x := 0
var _map_max_y := 0
var _map_size := Vector2i.ZERO
var _locked_x := false
var _locked_y := false
## A167: con la X bloqueada y una vista más ancha que la arena, lo que la vista
## sobra a cada lado. min_x y max_x + ancho describen entonces la arena.
var _inset_x := 0
## A275: última Y dibujada con el target en pie; es la que se ve mientras está muerto.
var _held_view_y := 0


func _ready() -> void:
	_disable_builtin()
	if not level_driven:
		snap_to_target()


func _process(_delta: float) -> void:
	if level_driven:
		return
	snap_to_target()


func snap_to_target() -> void:
	if target == null or not is_instance_valid(target):
		return
	global_position = target.global_position.floor()


## Tamaño de la pantalla en píxeles, leído del viewport (o del override).
func screen_size() -> Vector2i:
	if screen_size_override != Vector2i.ZERO:
		return screen_size_override
	if is_inside_tree():
		var s := get_viewport_rect().size
		return Vector2i(int(s.x), int(s.y))
	return Vector2i.ZERO


## Verdadero si el ancho de la vista supera el de 4:3 (formato ancho, p. ej. 16:9).
func is_wide_view() -> bool:
	return screen_size().x > C.VIEW_4_3_MAX_WIDTH


## Límites a partir del tamaño del mapa: la vista queda dentro de
## [0, w] x [0, h] (LevelSize: Min 0, Max = tamaño - pantalla).
func set_limits_from_map(map_w: int, map_h: int) -> void:
	var s := screen_size()
	min_x = 0
	min_y = 0
	max_x = maxi(map_w - s.x, 0)
	max_y = maxi(map_h - s.y, 0)
	_map_max_x = max_x
	_map_max_y = max_y
	_map_size = Vector2i(map_w, map_h)
	_locked_x = false
	_locked_y = false
	_inset_x = 0
	boss_offset_y = 0
	arena_offset_y = 0
	object_offset_y = 0


## A275 (Scroll_lock de S3, loc_123AA): con el target muerto la vista se queda quieta:
## ni lo sigue ni la mueven las cámaras de jefe (las sacudidas van por Camera2D.offset).
func is_target_down() -> bool:
	if target == null or not is_instance_valid(target):
		return false
	var p := target as Player
	return p != null and (p.dead or p.gone)


## A167: la vista cambia de tamaño a mitad de nivel (ventana, giro). Conserva el
## centro, los bloqueos y los desplazamientos. Entre ticks.
func resize(new_size: Vector2i) -> void:
	var old := screen_size()
	screen_size_override = new_size
	if _map_size == Vector2i.ZERO:
		return
	_map_max_x = maxi(_map_size.x - new_size.x, 0)
	_map_max_y = maxi(_map_size.y - new_size.y, 0)
	var x := cam_x + (old.x - new_size.x) / 2
	var y := cam_y + (old.y - new_size.y) / 2
	if _locked_x:
		_place_lock_x(x)
	else:
		max_x = _map_max_x
		cam_x = clampi(x, 0, max_x)
	if _locked_y:
		_place_hold_y(y, y)
	else:
		max_y = _map_max_y
		cam_y = clampi(y, 0, max_y)
	_hold_view()
	_apply()


## A19a: abre otra vez los límites tras lock_x() / lock_y(), sin tocar los desplazamientos.
func unlock() -> void:
	_locked_x = false
	_locked_y = false
	_inset_x = 0
	min_x = 0
	min_y = 0
	max_x = _map_max_x
	max_y = _map_max_y


## Tope de cam_x y cam_y según el mapa (no cambia con los bloqueos).
func map_max_x() -> int:
	return _map_max_x


func map_max_y() -> int:
	return _map_max_y


## Margen horizontal entre el borde izquierdo de la vista y la arena cuando la X está bloqueada.
func inset_x() -> int:
	return _inset_x


## Píxel del target (A19a: lo usa el paneo de Fang).
func target_pixel() -> Vector2i:
	if target == null or not is_instance_valid(target):
		return Vector2i(cam_x, cam_y)
	return _target_pixel()


## A14 (cámara de jefe): clava la X en v (acotada al mapa) y cierra min_x = max_x = v para que
## tick() no la mueva. Un nuevo set_limits_from_map() abre los límites otra vez.
## A167: con una vista más ancha que C.BOSS_ARENA_MAX_VIEW_WIDTH, la arena no
## crece: min_x sube y max_x baja lo que sobra por cada lado.
## A275: con el target muerto cierra los límites donde ya está la vista.
func lock_x(v: int) -> void:
	_place_lock_x(cam_x if is_target_down() else v)


func _place_lock_x(v: int) -> void:
	cam_x = clampi(v, 0, _map_max_x)
	_locked_x = true
	_inset_x = maxi(screen_size().x - C.BOSS_ARENA_MAX_VIEW_WIDTH, 0) / 2
	min_x = cam_x + _inset_x
	max_x = cam_x - _inset_x
	_apply()


## A14: clava la Y como lock_x().
func lock_y(v: int) -> void:
	hold_y(v, v)


## A270: pone la Y en v y deja de seguir al target en vertical. min_y = max_y = bound
## desde ya, aunque v aún vaya de camino: el límite inferior del jugador sale de max_y y
## no debe quedar más arriba que el suelo de la arena.
func hold_y(v: int, bound: int) -> void:
	_place_hold_y(cam_y if is_target_down() else v, bound)


func _place_hold_y(v: int, bound: int) -> void:
	_locked_y = true
	cam_y = clampi(v, 0, _map_max_y)
	min_y = clampi(bound, 0, _map_max_y)
	max_y = min_y
	_apply()


## A270: la Y vuelve a seguir al target; la X no cambia.
func unlock_y() -> void:
	_locked_y = false
	min_y = 0
	max_y = _map_max_y


## Y que se dibuja: cam_y menos los desplazamientos (jefes y objetos).
## A275: con el target muerto, la que había.
func view_y() -> int:
	if is_target_down():
		return _held_view_y
	return _offset_view_y()


func _offset_view_y() -> int:
	return cam_y - boss_offset_y - arena_offset_y - object_offset_y


func _hold_view() -> void:
	_held_view_y = _offset_view_y()


## Coloca la cámara sobre el target como LevelSizeLoad (s2.asm L14837):
## camX = x - w/2, camY = y - (h/2 - 16); si queda negativa, 0; tope Max.
## (S2 resta sin signo: una y negativa daría una cámara negativa; aquí se
## resta con signo, porque Final Fall empieza por encima del mapa.)
func reset_to_target() -> void:
	_disable_builtin()
	level_driven = true
	if target == null or not is_instance_valid(target):
		return
	var s := screen_size()
	var t := _target_pixel()
	cam_x = mini(maxi(t.x - s.x / 2, 0), max_x + _inset_x)
	cam_y = mini(maxi(t.y - (s.y / 2 - C.CAMERA_Y_BIAS_OFFSET), 0), max_y)
	_lead = 0
	object_offset_y = 0
	_hold_view()
	_apply()


## Cambia el target en tiempo de ejecución. La cámara no salta: sigue desde
## donde está con sus topes de velocidad.
func set_target(t: Node2D) -> void:
	target = t


## Un tick de cámara (DeformBgLayer: ScrollHoriz y luego ScrollVerti).
func tick() -> void:
	level_driven = true
	if target == null or not is_instance_valid(target) or is_target_down():
		_apply()
		return
	var s := screen_size()
	_scroll_horiz(s.x)
	if not _locked_y:
		_scroll_verti(s.y)
	_apply()


## Píxel del target: el del Player (x_pos/y_pos) o el piso de su posición.
func _target_pixel() -> Vector2i:
	var p := target as Player
	if p != null:
		return Vector2i(p.pixel_x(), p.pixel_y())
	var g := target.global_position.floor()
	return Vector2i(int(g.x), int(g.y))


## ScrollHoriz (s2.asm L18086, rama original sin fixBugs). Con retraso de
## spindash: val -= $100 y se usa la x de hace (byte alto de val) frames del
## registro de posiciones. Zona muerta x - camX en [w/2 - 16, w/2); fuera, se
## mueve lo que falte con tope 16, sin pasar Min/Max.
func _scroll_horiz(w: int) -> void:
	var x := _target_pixel().x
	var p := target as Player
	if p != null and p.horiz_scroll_delay != 0:
		p.horiz_scroll_delay -= C.CAMERA_DELAY_STEP
		# La de Sonic CD no se queda atrás al soltar el spindash.
		if not speed_lead:
			x = p.recorded_x((p.horiz_scroll_delay >> 8) & 0xFF)
	_step_lead(p)
	x += _lead / C.SUBPIXELS_PER_PIXEL
	if _inset_x > 0:
		cam_x = min_x - _inset_x
		return
	var d := x - cam_x - (w / 2 - C.CAMERA_X_DEADZONE_OFFSET)
	if d < 0:
		d = maxi(d, -C.CAMERA_X_MAX_SPEED)
		var nx := cam_x + d
		cam_x = nx if nx > min_x else min_x
		return
	d -= C.CAMERA_X_DEADZONE_WIDTH
	if d < 0:
		return
	d = mini(d, C.CAMERA_X_MAX_SPEED)
	var nx2 := cam_x + d
	cam_x = nx2 if nx2 < max_x else max_x


## G189 #1752-#1761. Con la X bloqueada (jefes) o la opción apagada solo se
## deshace. Cargando el spindash o el Super Peel Out mira hacia delante.
func _step_lead(p: Player) -> void:
	var speed := 0
	var charging := false
	if p != null and speed_lead and not _locked_x:
		speed = p.gsp if p.grounded else p.xsp
		charging = p.spindash or p.character.pose() == CharacterMoves.Pose.PEELOUT_CHARGE
	if charging:
		_push_lead(-1 if p.facing_left else 1, C.CAMERA_LEAD_FAST_MAX)
		return
	var dir := signi(speed)
	if absi(speed) >= C.CAMERA_LEAD_SLOW_SPEED:
		_push_lead(dir, C.CAMERA_LEAD_SLOW_MAX)
	if absi(speed) >= C.CAMERA_LEAD_FAST_SPEED:
		_push_lead(dir, C.CAMERA_LEAD_FAST_MAX)
	if _lead != 0 and (signi(_lead) != dir or absi(speed) < C.CAMERA_LEAD_SLOW_SPEED):
		_lead -= _lead * C.CAMERA_LEAD_DECAY_PCT / 100


func _push_lead(dir: int, limit: int) -> void:
	if _lead * dir < limit * C.SUBPIXELS_PER_PIXEL:
		_lead += (dir * C.CAMERA_LEAD_GOAL * C.SUBPIXELS_PER_PIXEL - _lead) \
				* C.CAMERA_LEAD_GROW_PCT / 100


## ScrollVerti (s2.asm L18189). d = y - camY (rodando, menos lo que baja el
## centro al rodar, Player.roll_y_shift(): 5 en Sonic).
## Aire: u = d + $20; si u >= 0 y u < bias, sube con u - bias; si
## 0 <= u - bias < $40, no se mueve; si no, con u - bias - $40 (es la
## semántica sin signo de "sub.w d3,d0 / bcs" y "subi.w #$40,d0 / bcc").
## Tope 16.
## Suelo: d - bias; 0 = no se mueve. Tope 2 si el bias no es el normal, 16 si
## |inertia| >= $800, 6 si no.
## Límites: arriba Min_Y; abajo Max_Y. (S2, al pasar Max_Y, resta $800 si la
## nueva posición es >= $800: es el envoltorio vertical de niveles de 2048 px
## de alto; aquí los mapas son más altos y se clava en Max_Y. Adaptación.)
func _scroll_verti(h: int) -> void:
	var t := _target_pixel()
	var p := target as Player
	var in_air := false
	var rolling := false
	var inertia := 0
	var bias_offset := 0
	if p != null:
		in_air = not p.grounded
		rolling = p.rolling
		inertia = p.gsp
		bias_offset = p.camera_bias_offset
	var bias := h / 2 - C.CAMERA_Y_BIAS_OFFSET + bias_offset
	var dy := t.y - cam_y
	if rolling:
		dy -= p.roll_y_shift()
	var d := 0
	var cap := C.CAMERA_Y_SPEED_FAST
	if in_air:
		var u := dy + C.CAMERA_Y_AIR_WINDOW_TOP
		var a := u - bias
		if u >= 0 and a < 0:
			d = a
		elif u >= 0 and a < C.CAMERA_Y_AIR_WINDOW_HEIGHT:
			return
		else:
			d = a - C.CAMERA_Y_AIR_WINDOW_HEIGHT
	else:
		d = dy - bias
		if d == 0:
			return
		if bias_offset != 0:
			cap = C.CAMERA_Y_SPEED_SLOW
		elif absi(inertia) < C.CAMERA_Y_FAST_INERTIA:
			cap = C.CAMERA_Y_SPEED_MEDIUM
	d = clampi(d, -cap, cap)
	var ny := cam_y + d
	if d >= 0:
		cam_y = ny if ny < max_y else max_y
	else:
		cam_y = ny if ny > min_y else min_y


func _apply() -> void:
	anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	if not is_target_down():
		_hold_view()
	global_position = Vector2(cam_x, view_y())


## Suavizado, arrastre y límites de Camera2D desactivados (los hace tick()).
func _disable_builtin() -> void:
	position_smoothing_enabled = false
	rotation_smoothing_enabled = false
	drag_horizontal_enabled = false
	drag_vertical_enabled = false
	limit_smoothed = false
	limit_left = -_NO_LIMIT
	limit_top = -_NO_LIMIT
	limit_right = _NO_LIMIT
	limit_bottom = _NO_LIMIT
	if "limit_enabled" in self:
		set("limit_enabled", false)
