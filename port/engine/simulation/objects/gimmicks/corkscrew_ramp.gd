class_name CorkscrewRamp
extends RefCounted
## Sacacorchos y rampas a cuadros de Final Fall (A35).
##   'Active 54' (corkscrew_collision)  montículo sobre un foso;
##   'Active 23' (speed_ramp)           continúa una pared derecha hacia arriba;
##   'Active 14' (speed_ramp_long)      domo que sigue a una 'Active 23';
##   'Active 71' (speed_ramp_mirror)    espejo de la 23, tras el domo.
## En el original son máscaras sólidas que los eventos encienden y apagan (F9
## G218, F10 G214). Aquí cada máscara es una trayectoria: su fila o columna
## exterior, ordenada en el sentido de gsp > 0. El jugador la recorre por
## longitud de arco (PlayerRamps.ramp_step) y guarda su propio estado (Player.ramp,
## Player.ramp_pos; regla 6c). El objeto no cambia durante el juego.

const C = preload("res://engine/physics_constants.gd")

## Cara de la máscara que se recorre: de arriba (de izquierda a derecha), la
## izquierda (de abajo arriba) o la derecha (de arriba abajo).
enum Face { TOP, LEFT, RIGHT }

var id := 0
var object_name := ""
var behavior := ""
var face := Face.TOP
## Píxeles sólidos exteriores, en coordenadas del nivel.
var xs := PackedInt32Array()
var ys := PackedInt32Array()
## Longitud de arco hasta cada punto, en subpíxeles.
var cum := PackedInt32Array()
## Ángulo de la superficie en cada punto (unidades Mega Drive).
var angles := PackedInt32Array()
## Pieza encadenada tras el final y antes del principio (null = ninguna).
## _prev usa WeakRef para no formar ciclos de referencias en RefCounted.
var next: CorkscrewRamp = null
var _prev: WeakRef = null
var prev: CorkscrewRamp:
	get:
		return _prev.get_ref() as CorkscrewRamp if _prev != null else null
	set(value):
		_prev = weakref(value) if value != null else null


## mask: imagen del objeto; top_left: esquina de la imagen en el nivel. Devuelve
## null si la máscara no da al menos dos puntos.
static func create(p_id: int, p_name: String, p_behavior: String, mask: Image, top_left: Vector2i) -> CorkscrewRamp:
	var r := CorkscrewRamp.new()
	r.id = p_id
	r.object_name = p_name
	r.behavior = p_behavior
	if p_behavior == "speed_ramp":
		r.face = Face.LEFT
	elif p_behavior == "speed_ramp_mirror":
		r.face = Face.RIGHT
	r._trace(mask, top_left)
	if r.xs.size() < 2:
		return null
	r._measure()
	return r


func _trace(mask: Image, top_left: Vector2i) -> void:
	var w := mask.get_width()
	var h := mask.get_height()
	if face == Face.TOP:
		var first := 0
		var last := w - 1
		if behavior == "speed_ramp_long":
			first = C.RAMP_LONG_FIRST_COLUMN
			last = mini(C.RAMP_LONG_LAST_COLUMN, w - 1)
		for x in range(first, last + 1):
			for y in h:
				if mask.get_pixel(x, y).a > 0.0:
					_add(top_left + Vector2i(x, y))
					break
		return
	# Caras laterales: una fila por punto.
	for i in h:
		var y := h - 1 - i if face == Face.LEFT else i
		for j in w:
			var x := j if face == Face.LEFT else w - 1 - j
			if mask.get_pixel(x, y).a > 0.0:
				_add(top_left + Vector2i(x, y))
				break


func _add(point: Vector2i) -> void:
	xs.append(point.x)
	ys.append(point.y)


func _measure() -> void:
	var n := xs.size()
	cum.resize(n)
	angles.resize(n)
	cum[0] = 0
	for i in range(1, n):
		var dx := (xs[i] - xs[i - 1]) << C.SUBPIXEL_SHIFT
		var dy := (ys[i] - ys[i - 1]) << C.SUBPIXEL_SHIFT
		cum[i] = cum[i - 1] + maxi(int(sqrt(float(dx * dx + dy * dy))), 1)
	for i in n:
		var a := maxi(i - C.RAMP_TANGENT_WINDOW, 0)
		var b := mini(i + C.RAMP_TANGENT_WINDOW, n - 1)
		angles[i] = MdTrig.calc_angle(xs[b] - xs[a], ys[b] - ys[a])


## Ancho horizontal total en subpíxeles (para el sacacorchos horizontal).
func horizontal_length() -> int:
	return (xs[xs.size() - 1] - xs[0]) << C.SUBPIXEL_SHIFT


## En el sacacorchos horizontal ('Active 54') Sonic avanza en X a su velocidad
## (sin pendiente ni fricción) y la altura sigue la máscara; las rampas curvas
## siguen por longitud de arco (A45b).
func is_horizontal_corkscrew() -> bool:
	return behavior == "corkscrew_collision"


## Longitud total en subpíxeles.
func length() -> int:
	return cum[cum.size() - 1]


## La pieza admite a un jugador con esta velocidad sobre el suelo (flag 0
## apagado = sólida).
func accepts(gsp: int) -> bool:
	match behavior:
		"corkscrew_collision":
			return absi(gsp) >= C.CORKSCREW_MIN_SPEED
		"speed_ramp_long":
			return gsp >= C.RAMP_LONG_MIN_SPEED
	return true


## G71 #510 / G77 #565 (F10): no se salta sobre 'Active 23', '71' ni '14'.
func allows_jump() -> bool:
	return behavior == "corkscrew_collision"


## F9 #2123 / F10 #2041: sobre 'Active 23' Sonic pasa a rodar (M = 6).
## El original solo lo hace en 'Active 23'; rodar también en 'Active 14' y
## 'Active 71' es decisión de Zuy (A200): en todas las cintas a cuadros va
## hecho bolita, se entre por donde se entre.
func forces_roll() -> bool:
	return behavior == "speed_ramp" or behavior == "speed_ramp_mirror" or behavior == "speed_ramp_long"


## F9 #2124 y #864: sobre 'Active 54', N = 1 y animación 7.
func forces_ball() -> bool:
	return behavior == "corkscrew_collision"


## En 'Active 23' y 'Active 71' Sonic se suelta por debajo de SLOPE_REPEL_MIN_SPEED
## incluso en el tramo superior donde el ángulo cae en el cuadrante de suelo.
func detaches_when_slow() -> bool:
	return behavior == "speed_ramp" or behavior == "speed_ramp_mirror"


## El extremo continúa en el terreno (si no, se sale al aire).
func start_is_ground() -> bool:
	return behavior == "corkscrew_collision" or behavior == "speed_ramp"


func end_is_ground() -> bool:
	return behavior == "corkscrew_collision" or behavior == "speed_ramp_mirror"


## Índice del tramo que contiene la distancia s.
func segment_at(s: int) -> int:
	return clampi(cum.bsearch(s, false) - 1, 0, cum.size() - 2)


## Punto de la superficie a la distancia s, en subpíxeles.
func surface_at(s: int) -> Vector2i:
	var i := segment_at(s)
	var from := Vector2i(xs[i], ys[i]) * (1 << C.SUBPIXEL_SHIFT)
	var step := Vector2i(xs[i + 1] - xs[i], ys[i + 1] - ys[i]) * (1 << C.SUBPIXEL_SHIFT)
	var t := clampi(s - cum[i], 0, cum[i + 1] - cum[i])
	return from + step * t / (cum[i + 1] - cum[i])


func angle_at(s: int) -> int:
	var i := segment_at(s)
	return angles[i + 1] if s - cum[i] > cum[i + 1] - s else angles[i]


## Punto de la superficie a distancia horizontal x_rel desde xs[0], en subpíxeles.
func surface_at_x(x_rel: int) -> Vector2i:
	var s := clampi(x_rel, 0, horizontal_length())
	var x_sub := (xs[0] << C.SUBPIXEL_SHIFT) + s
	var i := clampi(xs.bsearch(x_sub >> C.SUBPIXEL_SHIFT, false) - 1, 0, xs.size() - 2)
	var x0 := xs[i] << C.SUBPIXEL_SHIFT
	var x1 := xs[i + 1] << C.SUBPIXEL_SHIFT
	var t := clampi(x_sub - x0, 0, x1 - x0)
	var y_sub := (ys[i] << C.SUBPIXEL_SHIFT) + ((ys[i + 1] - ys[i]) << C.SUBPIXEL_SHIFT) * t / (x1 - x0)
	return Vector2i(x_sub, y_sub)


## Ángulo de la superficie a distancia horizontal x_rel desde xs[0], en subpíxeles.
func angle_at_x(x_rel: int) -> int:
	var s := clampi(x_rel, 0, horizontal_length())
	var x_sub := (xs[0] << C.SUBPIXEL_SHIFT) + s
	var i := clampi(xs.bsearch(x_sub >> C.SUBPIXEL_SHIFT, false) - 1, 0, xs.size() - 2)
	var x0 := xs[i] << C.SUBPIXEL_SHIFT
	var x1 := xs[i + 1] << C.SUBPIXEL_SHIFT
	return angles[i + 1] if x_sub - x0 > x1 - x_sub else angles[i]


## Entrada desde el terreno (apoyado, ya movido en este tick). Devuelve la
## distancia sobre la trayectoria, o -1 si no entra. Los extremos quedan fuera
## para no volver a entrar al salir. 'Active 14' solo se alcanza encadenado.
func entry_for(p: Player) -> int:
	var along := -1   # índice del punto a la altura (o columna) del jugador
	var radius := p.height_radius + 1
	if behavior == "corkscrew_collision":
		if not accepts(p.gsp):
			return -1
		if ((p.ground_angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK) != 0:
			return -1
		along = p.pixel_x() - xs[0]
		# El extremo de salida queda fuera para no volver a entrar al salir (A45: ambos sentidos).
		if p.gsp >= 0:
			if along < 0 or along >= xs.size() - 1:
				return -1
		elif along <= 0 or along > xs.size() - 1:
			return -1
		if absi(p.pixel_y() - (ys[along] - radius)) > C.RAMP_ENTRY_TOLERANCE:
			return -1
		return clampi(p.x_sub - (xs[0] << C.SUBPIXEL_SHIFT), 0, horizontal_length())
	var wall := 0
	var side := 0
	if behavior == "speed_ramp" and p.gsp > 0:
		wall = C.RAMP_RIGHT_WALL_ANGLE
		side = -1
		along = ys[0] - p.pixel_y()
	elif behavior == "speed_ramp_mirror" and p.gsp < 0:
		wall = C.RAMP_LEFT_WALL_ANGLE
		side = 1
		along = p.pixel_y() - ys[0]
	else:
		return -1
	if absi(((p.ground_angle - wall + C.ANGLE_HALF_TURN) & 0xFF) - C.ANGLE_HALF_TURN) > C.RAMP_WALL_ANGLE_SPREAD:
		return -1
	if along < 0 or along >= xs.size() - 1:
		return -1
	# Solo por el extremo que toca el terreno.
	var from_ground := along if behavior == "speed_ramp" else xs.size() - 1 - along
	if from_ground > xs.size() / C.RAMP_SIDE_ENTRY_DIVISOR or from_ground == 0:
		return -1
	if absi(p.pixel_x() - (xs[along] + side * radius)) > C.RAMP_ENTRY_TOLERANCE:
		return -1
	return cum[along]


## Primera rampa en la que entra p: [rampa, distancia], o [] si ninguna.
static func find_entry(p: Player, ramps: Array) -> Array:
	for r: CorkscrewRamp in ramps:
		var s := r.entry_for(p)
		if s >= 0:
			return [r, s]
	return []


## Encadena las piezas cuyo final toca el principio de otra.
static func link(ramps: Array) -> void:
	for a: CorkscrewRamp in ramps:
		a.next = null
		a.prev = null
	for a: CorkscrewRamp in ramps:
		for b: CorkscrewRamp in ramps:
			if a == b:
				continue
			var last := a.xs.size() - 1
			if absi(a.xs[last] - b.xs[0]) <= C.RAMP_LINK_TOLERANCE \
					and absi(a.ys[last] - b.ys[0]) <= C.RAMP_LINK_TOLERANCE:
				a.next = b
				b.prev = a
