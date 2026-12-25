class_name Motobug
extends Badnik
## Motobug de Final Fall (HazardEnemy_Test 2, eventos #2169-2188). Bloque A9.
##
## Original, cada frame:
##   - Mientras E < 40: D = (D + 2) mod 360 y x = C + cos(D) * 30 truncado (C =
##     x del layout): va y viene 30 px a cada lado, una vuelta cada 180 frames.
##   - Jugador en +-100 x / +-60 y: E += 1. Con E == 40 se para (anim1).
##   - Parado (E >= 40) y jugador fuera de rango: F += 1; con F >= 60, E = F =
##     0 y vuelve a moverse. F no se reinicia si el jugador vuelve a entrar.
## Port: lo mismo con el jugador más cercano, pegado al suelo con TileSensor
## (el original no mira el suelo; la y del layout queda igual en suelo plano).
##
## Reglas de contacto del original (#2170-2174):
##   - #2170: solo daña con el jugador en el suelo (L == 1), sin atacar (Z == 0)
##     y sin invencibilidad (C == 0). En el aire sin atacar no daña.
##   - #2171: invencible lo destruye en cualquier estado (+100, G = min(-5, -G)).
##   - #2172-2173: parado (anim1), sin destruir al Motobug: con Z == 1 y L == 1
##     invierte la velocidad horizontal (B = -B, #2172); con G >= 0 hace de
##     bumper (G = -4, #2173).
##   - #2174 (!animation(1) negada): en movimiento y atacando (Z == 1, R == 0)
##     lo destruye (+100, G = min(-5, -G)).

var center_x := 0
var phase := 0
var near_count := 0
var far_count := 0


static func create(p_id: int, p_name: String, px: int, py: int) -> Motobug:
	var m := Motobug.new()
	m.setup(p_id, p_name, px, py, C.MOTOBUG_TOUCH_HW, C.MOTOBUG_TOUCH_HH)
	m.center_x = px
	return m


func stopped() -> bool:
	return near_count >= C.MOTOBUG_STOP_COUNT


## #2171, #2174: el Motobug da 100 puntos fijos sin entrar en la cadena.
func uses_chain_score() -> bool:
	return false


## #2170-2174: contacto del Motobug original (y boost como #2171, A73).
func touch(p: Player, level: Node) -> bool:
	if p.invincible or p.is_boosting():
		kill_by(p, level)
		return true
	var attacking := p.rolling or p.spindash or p.character.hits_from_below(p, Vector2i(x, y))
	if p.grounded and not attacking:
		PlayerHealth.touch_chk_hurt(p, x, level as Level)
		return false
	if not stopped():
		if attacking:
			kill_by(p, level)
			return true
		return false
	if attacking and p.grounded:
		p.xsp = -p.xsp
		p.gsp = -p.gsp
	if p.ysp >= 0:
		p.ysp = C.MOTOBUG_BUMPER_Y
		request_sound(level, ObjectSampleNames.BUMPER)
	return false


func _think(level: Node) -> void:
	if not stopped():
		phase = (phase + 1) % C.MOTOBUG_SWAY_OFFSETS.size()
		var nx := center_x + int(C.MOTOBUG_SWAY_OFFSETS[phase])
		if nx != x:
			facing_left = nx < x
		x = nx
		x_sub = x << C.SUBPIXEL_SHIFT
		stick_to_floor(level, C.MOTOBUG_Y_RADIUS)
	var p := nearest_player(level)
	if in_range(p, C.MOTOBUG_RANGE_X, C.MOTOBUG_RANGE_Y):
		near_count += 1
	elif stopped():
		# #2184-2187: cuatro eventos separados, +1 por cada eje fuera de rango.
		if p == null:
			far_count += 1
		else:
			if absi(x - p.pixel_x()) >= C.MOTOBUG_RANGE_X:
				far_count += 1
			if absi(y - p.pixel_y()) >= C.MOTOBUG_RANGE_Y:
				far_count += 1
		if far_count >= C.MOTOBUG_RESUME_COUNT:
			near_count = 0
			far_count = 0


func _reset_state() -> void:
	phase = 0
	near_count = 0
	far_count = 0
