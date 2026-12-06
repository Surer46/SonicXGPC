class_name Signpost
extends LevelObject
## Letrero de fin de acto (Active 41, G215 #2029-#2058 y #2115). Bloque A14.
##
## Nace cuando I == 1 y H == 1 (#2030), cae con gravedad 0,06 (flag 1) o 0,1 hasta A = 6
## (#2031-#2033), aterriza (#2034), se sube si queda dentro del terreno (#2036-#2041), gira al
## tocarlo un jugador que sube (#2042 / #2043), rebota en los bordes de la vista (#2044 / #2045) y,
## tras 61 ticks quieto (C > 60), pone D = 1 (#2047 / #2048).
##
## Variables de Fusion: A = a (velocidad vertical), C = rest, D = hits; flag 0 = airborne
## (en movimiento), flag 1 = slow_gravity, flag 2 = pending_chime (#2115).
## Fusion mueve el objeto con una velocidad 0..100 y una dirección; aquí px/tick = velocidad /
## ACT_END_FUSION_SPEED_DIV (ESTIMADO).
## Posición (x, y): hotspot de la imagen 2437 (48 x 49, hotspot (24, 48)): el pie del poste.
## Y de Fusion es entera: Y + A / 2 se trunca (ESTIMADO, el volcado no dice el redondeo).

const C = preload("res://engine/physics_constants.gd")

var a := 0.0
var airborne := true
var slow_gravity := true
var pending_chime := true
var speed := 0
var direction := 0
var moving := false
var hits := 1
var rest := 0
## Animación (#2049-#2054 por GlobalVal B, el personaje).
var anim := 0
## Destellos Active 42: {x, y, life}.
var sparkles: Array = []
var _fx := 0.0


## Nace en (px, py) (#2030). La X del Create no está en el volcado (ver DECISIONES.md).
static func create(px: int, py: int) -> Signpost:
	var s := Signpost.new()
	s.object_name = "Active 41"
	s.kind = "goal"
	s.x = px
	s.y = py
	s.spawn_x = px
	s.spawn_y = py
	s._fx = float(px)
	s.width_pixels = C.SIGNPOST_HALF_WIDTH
	return s


## Animación por personaje (GlobalVal B: 0 Sonic, 1, 2) y flag 0 (#2049-#2054).
static func anim_for(character: int, in_motion: bool) -> int:
	var row: Array = C.SIGNPOST_ANIMS[clampi(character, 0, C.SIGNPOST_ANIMS.size() - 1)]
	return int(row[0 if in_motion else 1])


## true si el píxel (px, py) está dentro de una celda sólida de la capa A.
static func solid_at(map: LevelCollisionMap, px: int, py: int) -> bool:
	if map == null:
		return false
	var t := map.get_cell_at(LevelCollisionMap.Layer.A, px, py)
	if t == null:
		return false
	var h := t.height_at(px & C.TILE_MASK)
	var r := py & C.TILE_MASK
	if h > 0:
		return r >= C.TILE_SIZE - h
	if h < 0:
		return r < -h
	return false


## Caja del letrero (pie en y) contra el cuerpo del jugador.
func overlaps(p: Player) -> bool:
	var dx := absi(p.pixel_x() - x)
	if dx > C.SIGNPOST_HALF_WIDTH + p.width_radius:
		return false
	var dy := p.pixel_y() - y
	return dy >= -C.SIGNPOST_HEIGHT - p.height_radius and dy <= p.height_radius


func step(p_level: Node) -> void:
	var level: Level = p_level
	var cam := level.camera
	var left := cam.cam_x
	var right := cam.cam_x + cam.screen_size().x
	var tick := level.tick_count
	# #2031 / #2032.
	if airborne and a < C.SIGNPOST_FALL_LIMIT:
		a += C.SIGNPOST_GRAVITY_SLOW if slow_gravity else C.SIGNPOST_GRAVITY_FAST
	# #2033.
	y = int(y + a / C.SIGNPOST_FALL_DIVISOR)
	# #2034.
	if solid_at(level.collision_map, x, y):
		airborne = false
		moving = false
		speed = 0
	# #2036 - #2041.
	if not airborne:
		for i in C.SIGNPOST_EMBED_PUSH_MAX:
			if solid_at(level.collision_map, x, y):
				y -= 1
	# #2042 / #2043.
	if a > 0.0 and airborne:
		for p: Player in level.players:
			if p.ysp < 0 and overlaps(p):
				_hit(level, p)
				break
	# #2044 / #2045.
	if airborne and x < left:
		direction = 1
	elif airborne and x > right:
		direction = -1
	# #2046.
	if airborne and speed > 0 and tick % C.ACT_END_DECEL_TICKS == 0:
		speed -= C.SIGNPOST_DECEL_STEP
	# #2047 / #2048.
	if not airborne:
		rest += 1
		# #2048 lleva "Only one action when event loops": D = 1 una sola vez.
		if rest == C.SIGNPOST_REST_TICKS + 1 and level.act_end != null:
			level.act_end.finished = 1
	# #2049 - #2054.
	anim = anim_for(level.act_end.character if level.act_end != null else 0, airborne)
	# #2055 - #2057.
	var live := []
	for s: Dictionary in sparkles:
		s["life"] = int(s["life"]) - 1
		if int(s["life"]) > 0:
			live.append(s)
	sparkles = live
	if airborne and tick % C.ACT_END_SPARKLE_TICKS == 0:
		var sx := x + level.next_random(C.SIGNPOST_SPARKLE_RANGE_X) - C.SIGNPOST_SPARKLE_RANGE_X / 2
		var sy := (y - C.SIGNPOST_SPARKLE_RISE) + level.next_random(C.SIGNPOST_SPARKLE_RANGE_Y) \
			- C.SIGNPOST_SPARKLE_RANGE_Y / 2
		sparkles.append({"x": sx, "y": sy, "life": C.SIGNPOST_SPARKLE_LIFE})
	# #2115: suena al entrar en la vista.
	if pending_chime and y > cam.view_y():
		pending_chime = false
		_play(level, "twinkie star")
	# Movimiento de Fusion (después de los eventos).
	if moving:
		_fx += direction * speed / C.ACT_END_FUSION_SPEED_DIV
		x = int(floorf(_fx))


## #2042 / #2043: el jugador p golpea el letrero hacia arriba.
func _hit(level: Level, p: Player) -> void:
	a = C.SIGNPOST_HIT_A
	direction = -1 if p.facing_left else 1
	moving = true
	# B de Fusion es la velocidad horizontal también en el aire; ahí el port solo actualiza xsp.
	speed = (absi(p.xsp) >> C.SUBPIXEL_SHIFT) * C.SIGNPOST_HIT_SPEED_FACTOR
	_fx = float(x)
	slow_gravity = false
	_play(level, "twinkie star")
	p.score += mini(C.SIGNPOST_POINTS_STEP * hits, C.SIGNPOST_POINTS_MAX)
	hits += 1


## Pide un sample por la señal de ActEnd.
static func _play(level: Level, sample_name: String) -> void:
	if level.act_end != null:
		level.act_end.sound_requested.emit(sample_name)
