extends RefCounted
## A198 (T190): rodando muy rápido, el sensor de empuje de la posición predicha
## se hunde en la curva por la que Sonic va a subir y lo frenaba en seco. Escena
## real de Final Fall 2: las dos curvas de la media tubería no frenan, y un muro
## vertical sigue parando a Sonic. Una sola función de prueba: armar la escena
## es lo más lento y se arma una vez para todo.

const C := preload("res://engine/physics_constants.gd")
const SCENE := preload("res://levels/final_fall/act_2/final_fall_2.tscn")

const MIN_SPEED_PX := 4
const MAX_SPEED_PX := 24
const OFFSETS := 16
const SUBPIXEL_STRIDE := 37
const CURVE_TICKS := 60
const WALL_TICKS := 30
## Media tubería: centro de Sonic de pie en el fondo plano.
const PIPE_X := 11240
const PIPE_Y := 1656
## Por debajo de esta velocidad (subpíxeles) la subida ya se está agotando.
const MIN_CHECKED_GSP := 0x300
## Lo que tiene que subir alguna corrida para dar por probada la curva.
const MIN_CLIMB := 32
## Muros verticales de la escena según la dirección: suelo, x de salida y x del
## centro de Sonic cuando su sensor de empuje toca la cara.
const WALLS := {
	-1: {"floor": 1888, "start": 5000, "stop": 4990},
	1: {"floor": 1056, "start": 11605, "stop": 11631},
}


## Pone a Sonic en el suelo, en (x, y de pie), lanzado a gsp.
static func _launch(p: Player, x: int, y: int, off: int, rolling: bool, gsp: int) -> void:
	p.rolling = false
	p.width_radius = C.SONIC_WIDTH_RADIUS
	p.height_radius = C.SONIC_HEIGHT_RADIUS
	p.set_pixel_position(x, y)
	p.x_sub += (off * SUBPIXEL_STRIDE) % (1 << C.SUBPIXEL_SHIFT)
	p.grounded = true
	p.on_object = false
	p.standing_on = null
	p.pushing = false
	p.ground_angle = 0
	p.move_lock = 0
	p.xsp = 0
	p.ysp = 0
	p.gsp = gsp
	if rolling:
		PlayerRoll.start_rolling(p)


static func _run_curve(p: Player, dir: int, rolling: bool) -> String:
	var climb := 0
	for v in range(MIN_SPEED_PX, MAX_SPEED_PX + 1):
		for off in OFFSETS:
			_launch(p, PIPE_X + off, PIPE_Y, off, rolling, (v << C.SUBPIXEL_SHIFT) * dir)
			var start_y := p.pixel_y()
			for i in CURVE_TICKS:
				var before := p.gsp
				p.step()
				if not p.grounded:
					break
				climb = maxi(climb, start_y - p.pixel_y())
				if signi(before) == dir and absi(before) >= MIN_CHECKED_GSP and p.gsp * dir < absi(before) / 2:
					return "curva dir %d rodando %s v %d off %d tick %d: gsp %d -> %d en %d,%d ángulo %d" % [
							dir, rolling, v, off, i, before, p.gsp, p.pixel_x(), p.pixel_y(), p.ground_angle]
				# Subida agotada: ya no queda nada que medir en esta corrida.
				if p.gsp * dir < MIN_CHECKED_GSP:
					break
	if climb < MIN_CLIMB:
		return "curva dir %d rodando %s: Sonic no llegó a subir (%d px)" % [dir, rolling, climb]
	return ""


static func _run_wall(p: Player, dir: int, rolling: bool) -> String:
	var wall: Dictionary = WALLS[dir]
	var stop: int = wall["stop"]
	for v in range(MIN_SPEED_PX, MAX_SPEED_PX + 1):
		for off in OFFSETS:
			_launch(p, int(wall["start"]) + off, int(wall["floor"]) - C.SONIC_HEIGHT_RADIUS - 1,
					off, rolling, (v << C.SUBPIXEL_SHIFT) * dir)
			for i in WALL_TICKS:
				p.step()
				if (p.pixel_x() - stop) * dir > 0:
					return "muro dir %d rodando %s v %d off %d tick %d: lo atraviesa (x %d)" % [
							dir, rolling, v, off, i, p.pixel_x()]
			# Empujando, gsp no pasa de unos pocos pasos de aceleración.
			if p.pixel_x() != stop or absi(p.gsp) >= MIN_CHECKED_GSP:
				return "muro dir %d rodando %s v %d off %d: no se paró (x %d, gsp %d)" % [
						dir, rolling, v, off, p.pixel_x(), p.gsp]
	return ""


func test_curvas_no_frenan_y_muros_paran() -> Variant:
	var sc: Node2D = SCENE.instantiate()
	if not sc.setup(Vector2i(320, 224), false, ReplayInput.new()):
		sc.free()
		return "no se armó Final Fall 2"
	var p: Player = sc.player
	var errors := PackedStringArray()
	for dir: int in [1, -1]:
		p.input_source = ReplayInput.new().add(InputState.make(dir < 0, dir > 0), 1000000)
		for rolling: bool in [true, false]:
			for err: String in [_run_curve(p, dir, rolling), _run_wall(p, dir, rolling)]:
				if err != "":
					errors.append(err)
	sc.free()
	return true if errors.is_empty() else "; ".join(errors)
