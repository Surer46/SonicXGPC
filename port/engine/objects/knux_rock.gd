class_name KnuxRock
extends LevelObject
## Rocas rompibles por Knuckles (Knux Rocks de Final Fall, bloque A15).
##
## Eventos del original (frame 9 G222 #2160-#2166; frame 10 G218 #2087-#2093):
## - Calificador 14: sólido por todos lados mientras Flag 0 está OFF
##   (Calificador 33 corresponde a superficies escalables por Knuckles, G90).
## - #2160 / #2087: con Player_MovementValues A == 2 (Knuckles) y Special
##   code=-7 («Only one action when event loops»), pone Flag 0 ON en Knux Rocks
##   (apaga la solidez para que sus sensores puedan entrar en contacto). Para
##   Sonic/Tails (A != 2) sigue sólida.
##   En el port la comprobación es por jugador (regla 6c): los jugadores con
##   A != 2 chocan contra SolidObject y los jugadores con A == 2 la rompen.
## - #2161 / #2162: Knuckles tocando con Player_SensorLeftBig o RightBig
##   crea los 10 trozos Knux Rocks 2, destruye la roca y pide Sample('39lo').
## - #2163: Knuckles tocando con Player_SensorBottomBig hace lo mismo y además
##   aplica G = -5 (-$500 subpx/tick), L = 0 (en el aire) y M = 1 (bola).
## - #2164-#2166: trozos Knux Rocks 2 (decorado sin colisión; en Fusion
##   encienden Flag 0 al nacer): dirección izquierda/derecha (65537), velocidad
##   Random(20), A = -(Random(20) + 10), B = 1 + Random(2), C = Random(360);
##   cada tick A += 1, Y += A / 4, C += B; se destruyen al pasar
##   Y > borde inferior de cámara + 50 (Storyboard.expr_5 + 50).

const C = preload("res://engine/physics_constants.gd")

signal sound_requested(name: String)


class Chunk:
	extends RefCounted
	var x := 0
	var y := 0
	var x_sub := 0
	var xsp_sub := 0
	## AltVal A (velocidad vertical entera; Y += A / 4 cada tick).
	var vel_a := 0
	## AltVal B (velocidad angular en grados/tick: 1 o 2).
	var spin_b := 0
	## AltVal C (ángulo de giro en grados [0, 359]).
	var angle_c := 0
	var active := true

	static func create(px: int, py: int, level: Node) -> Chunk:
		var ch := Chunk.new()
		ch.x = px
		ch.y = py
		ch.x_sub = px << C.SUBPIXEL_SHIFT
		# #2164: orden exacto de aleatorios (direction 65537, speed, A, B, C).
		var dir_sign := 1 if level.next_random(C.KNUX_ROCK_CHUNK_DIR_COUNT) == 0 else -1
		var spd: int = level.next_random(C.KNUX_ROCK_CHUNK_SPEED_RAND)
		ch.xsp_sub = dir_sign * spd * C.KNUX_ROCK_CHUNK_SPEED_UNIT
		ch.vel_a = -(level.next_random(C.KNUX_ROCK_CHUNK_Y_VEL_RAND) + C.KNUX_ROCK_CHUNK_Y_VEL_BASE)
		ch.spin_b = C.KNUX_ROCK_CHUNK_SPIN_BASE + level.next_random(C.KNUX_ROCK_CHUNK_SPIN_RAND)
		ch.angle_c = level.next_random(C.KNUX_ROCK_CHUNK_ANGLE_RAND)
		return ch

	func step(level: Node) -> void:
		if not active:
			return
		# #2165: A += 1, Y += A / 4 (truncado hacia cero), C = (C + B) mod 360.
		vel_a += C.KNUX_ROCK_CHUNK_Y_ACCEL
		y += vel_a / C.KNUX_ROCK_CHUNK_Y_DIV
		angle_c = (angle_c + spin_b) % C.KNUX_ROCK_CHUNK_ANGLE_MOD
		x_sub += xsp_sub
		x = x_sub >> C.SUBPIXEL_SHIFT
		# #2166: destruir si Y > Storyboard.expr_5 + 50.
		if level.camera != null:
			var bottom: int = level.camera.cam_y + level.camera.screen_size().y + C.KNUX_ROCK_CHUNK_DESTROY_MARGIN
			if y > bottom:
				active = false


var broken := false
var chunks: Array = []


static func create(p_id: int, p_name: String, px: int, py: int) -> KnuxRock:
	var kr := KnuxRock.new()
	kr.id = p_id
	kr.object_name = p_name
	kr.kind = "platform"
	kr.x = px
	kr.y = py
	kr.spawn_x = px
	kr.spawn_y = py
	kr.width_pixels = C.KNUX_ROCK_WIDTH_PIXELS
	return kr


## Comprueba Player_MovementValues A == 2 (Knuckles). Player aún no declara
## character_id; lee la propiedad si existiera y si no metadata "character_id".
static func is_knuckles(p: Player) -> bool:
	if "character_id" in p:
		return int(p.get("character_id")) == C.CHARACTER_KNUCKLES
	return int(p.get_meta("character_id", C.CHARACTER_SONIC)) == C.CHARACTER_KNUCKLES


func reset_spawn() -> void:
	super.reset_spawn()
	broken = false
	active = true
	chunks.clear()


## Una roca rota no reaparece al volver a entrar en cámara; solo en reset_spawn.
func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	var out := out_of_range(spawn_x, camera_x, view_width)
	if loaded and out:
		loaded = false
		_standing.clear()
		_pushing.clear()
	elif not loaded and not out:
		loaded = true


func step(level: Node) -> void:
	if loaded and active and not broken:
		var d1 := width_pixels + C.KNUX_ROCK_SOLID_EXTRA_W
		var d2 := C.KNUX_ROCK_Y_RADIUS
		var d3 := C.KNUX_ROCK_Y_RADIUS + C.KNUX_ROCK_SOLID_EXTRA_D3
		for p: Player in level.players:
			if is_knuckles(p):
				if p.dead or p.gone:
					continue
				var contact := _knuckles_contact(p)
				if contact != 0:
					_break_rock(p, contact == 2, level)
					break
			else:
				SolidObject.solid_always(self, p, d1, d2, d3)

	# #2165-#2166 corren después de #2161-#2164 en el mismo tick.
	if not chunks.is_empty():
		for ch: Chunk in chunks:
			ch.step(level)
		chunks = chunks.filter(func(ch: Chunk) -> bool: return ch.active)


## 0 = sin contacto, 1 = sensor lateral izquierdo/derecho (#2161/#2162),
## 2 = sensor inferior pisando desde arriba (#2163).
func _knuckles_contact(p: Player) -> int:
	var px := p.pixel_x()
	var py := p.pixel_y()
	var hw := width_pixels + p.width_radius + C.KNUX_ROCK_SENSOR_MARGIN
	var hh := C.KNUX_ROCK_Y_RADIUS + p.height_radius + C.KNUX_ROCK_SENSOR_MARGIN
	var dx := absi(px - x)
	var dy := absi(py - y)
	if dx > hw or dy > hh:
		return 0
	var overlap_x := hw - dx
	var overlap_y := hh - dy
	if py < y and overlap_y <= overlap_x:
		return 2
	return 1


func _break_rock(p: Player, from_bottom_sensor: bool, level: Node) -> void:
	_release_all(level)
	var origin_x := x - C.KNUX_ROCK_HOTSPOT_TO_CENTER_X
	var origin_y := y - C.KNUX_ROCK_HOTSPOT_TO_CENTER_Y
	for off: Array in C.KNUX_ROCK_CHUNK_OFFSETS:
		chunks.append(Chunk.create(origin_x + int(off[0]), origin_y + int(off[1]), level))
	if from_bottom_sensor:
		# #2163 / #2090: G = -5, L = 0 (en el aire), M = 1 (bola).
		p.ysp = C.KNUX_ROCK_BOUNCE_Y
		p.grounded = false
		p.on_object = false
		if p.standing_on == self:
			p.standing_on = null
		if not p.rolling:
			p.rolling = true
			p.width_radius = C.SONIC_ROLL_WIDTH_RADIUS
			p.height_radius = C.SONIC_ROLL_HEIGHT_RADIUS
			p.y_sub += (C.SONIC_HEIGHT_RADIUS - C.SONIC_ROLL_HEIGHT_RADIUS) << C.SUBPIXEL_SHIFT
	broken = true
	active = false
	sound_requested.emit(C.KNUX_ROCK_BREAK_SOUND)


func _release_all(level: Node) -> void:
	for q: Player in level.players:
		if is_standing(q) and q.standing_on == self:
			q.on_object = false
			q.standing_on = null
			q.grounded = false
		if is_pushing(q):
			q.pushing = false
	_standing.clear()
	_pushing.clear()
