extends RefCounted
## A496: en el giro de Wood Works 1, la pared que se va poniendo vertical no es un
## choque de frente (el sensor de empuje la ve antes de que Sonic suba por ella).

const H := preload("res://engine/tests/helpers.gd")
const A := preload("res://engine/tests/test_a485_giros_360.gd")
const C := preload("res://engine/physics_constants.gd")

const ACT := "wood_works 1"
const START := Vector2i(1045, 1540)
## Velocidades a las que frenaba en seco.
const CASES: Array[int] = [2500, 2600]
const SETTLE_TICKS := 75
const RUN_TICKS := 110
## Pasada esta x y por encima de esta altura ya ha subido por la pared del
## segundo giro (acaba poco más arriba).
const WALL_X_FROM := 1310
const WALL_TOP_Y := 1450
## Lo más que pueden quitar en un tick la pendiente y la fricción.
const MAX_LOSS := 128
## Por debajo, pararse en la subida es normal.
const FAST := 0x2D0
## Muro recto: columna de tiles desde x 160 sobre el suelo llano.
const WALL_X := 160


## Deja al jugador en el suelo y lo lanza hacia la derecha; null si no pisa.
static func _launch(level: Level, gsp: int, rolling: bool) -> Player:
	var pilot := A.Pilot.new()
	var p := level.add_player(pilot, START.x, START.y)
	p.invincible = true
	level.camera.set_target(p)
	level.camera.reset_to_target()
	for i in SETTLE_TICKS:
		level.tick()
		if p.grounded and p.gsp == 0:
			break
	if not p.grounded:
		return null
	pilot.dir = 1
	p.gsp = gsp
	p.xsp = gsp
	if rolling:
		p.rolling = true
		p.set_roll_radii()
	return p


func test_sube_por_la_pared_sin_perder_la_velocidad() -> Variant:
	var bad := []
	for gsp: int in CASES:
		var level := A._make_level(A.ACTS[ACT])
		var p := _launch(level, gsp, true)
		var climbed := false
		for i in RUN_TICKS:
			if p == null:
				break
			var speed := p.gsp
			level.tick()
			if not p.grounded or speed - p.gsp > MAX_LOSS:
				bad.append("gsp %d: tick %d en (%d, %d), de %d a %d, apoyado %s" % [gsp, i,
						p.pixel_x(), p.pixel_y(), speed, p.gsp, p.grounded])
				break
			if p.pixel_x() > WALL_X_FROM and p.pixel_y() < WALL_TOP_Y:
				climbed = true
				break
		if not climbed:
			bad.append("gsp %d: no sube por la pared" % gsp)
		level.free()
	return true if bad.is_empty() else "\n".join(bad)


func test_ninguna_velocidad_frena_en_seco() -> Variant:
	var bad := []
	var level := A._make_level(A.ACTS[ACT])
	for gsp in range(1800, 3401, 50):
		var p := _launch(level, gsp, true)
		if p == null:
			bad.append("gsp %d: no pisa el suelo" % gsp)
			break
		for i in RUN_TICKS:
			var speed := p.gsp
			level.tick()
			if speed >= FAST and p.gsp == 0:
				bad.append("gsp %d: frena en (%d, %d), tick %d" % [gsp, p.pixel_x(), p.pixel_y(), i])
				break
		level.remove_player(p)
	level.free()
	return true if bad.is_empty() else "\n".join(bad)


func test_un_muro_recto_sigue_parando() -> Variant:
	var bad := []
	for rolling: bool in [false, true]:
		for gsp: int in [1024, 2048, 3072]:
			var map := H.flat_floor_map()
			map.fill_rect(WALL_X / C.TILE_SIZE, 0, 2, 10, map.add_tile(TileCollision.make_full()))
			var p := H.make_player(map, ReplayInput.new())
			p.set_pixel_position(60, 160 - p.height_radius)
			p.grounded = true
			if rolling:
				p.rolling = true
				p.set_roll_radii()
				p.set_pixel_position(60, 160 - p.height_radius)
			p.gsp = gsp
			var stopped := false
			for i in 40:
				p.step()
				if p.gsp == 0:
					stopped = true
					break
			if not stopped or p.pixel_x() >= WALL_X or p.pixel_x() < WALL_X - 16 or absi(p.pixel_y() - (160 - p.height_radius)) > 1:
				bad.append("gsp %d rodando %s: (%d, %d) gsp %d" % [gsp, rolling, p.pixel_x(), p.pixel_y(), p.gsp])
			p.free()
	return true if bad.is_empty() else "\n".join(bad)
