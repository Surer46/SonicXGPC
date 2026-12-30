extends RefCounted
## A556: bajar por una pared que acaba en piso plano detiene a Sonic (gsp, xsp y
## ysp a 0) y lo deja de pie (si iba rodando, se desenrolla). En una curva que
## continúa hacia el suelo (cuarto de tubo, giro de 360) conserva la velocidad,
## también a 16 px/tick.

const C := preload("res://engine/physics_constants.gd")
const A257 := preload("res://engine/tests/test_a257_puntas.gd")
const A3 := preload("res://engine/tests/test_a3_modos.gd")

const SPEEDS := [1536, 2560, 3584] # 6, 10, 14 px/tick
## Tres ruedas/tambores distintos de Wood Works Acto 1.
## [acto, capa, x, y, lado (1 pared derecha / -1 pared izquierda)]
const WW_SPOTS := [
	["act1", 0, 1627, 1790, 1],
	["act1", 0, 619, 1550, -1],
	["act1", 0, 3010, 1780, 1],
]


static func _make_wall_player(m: LevelCollisionMap, layer: int, x: int, y: int, side: int, speed: int, rolling: bool) -> Player:
	var p := Player.new()
	p.collision_map = m
	p.collision_layer_index = layer
	p.use_map_switchers = false
	p.level_bottom = 99999
	p.invincible = true
	p.input_source = InputSource.new()
	p.set_pixel_position(x, y)
	p.grounded = true
	p.ground_angle = 64 if side == 1 else 192
	p.gsp = speed * side
	p.xsp = 0
	p.ysp = speed
	if rolling:
		PlayerRoll.start_rolling_on_surface(p)
	return p


func test_esquinas_reales_wood_works_frenan() -> Variant:
	var maps := {}
	for act_name: String in ["act1", "act2"]:
		maps[act_name] = LevelCollisionMap.load_json("res://assets/wood_works/collision/%s.json" % act_name)
	var checked := 0
	for s: Array in WW_SPOTS:
		var m: LevelCollisionMap = maps[s[0]]
		for rolling: bool in [false, true]:
			for speed: int in SPEEDS:
				var p := _make_wall_player(m, s[1], s[2], s[3], s[4], speed, rolling)
				var reached := false
				for i in 16:
					var a0 := p.ground_angle
					p.step()
					var md := PlayerTerrain.round_quadrant(a0)
					if (md == 64 or md == 192) and p.ground_angle == 0:
						reached = true
						break
					if not p.grounded:
						break
				var err := ""
				if not reached:
					err = "%s roll=%s v=%d: no llegó al piso (pos=%d,%d gnd=%s a=%d gsp=%d)" % [
						str(s), rolling, speed, p.pixel_x(), p.pixel_y(), p.grounded, p.ground_angle, p.gsp]
				elif p.gsp != 0 or p.xsp != 0 or p.ysp != 0:
					err = "%s roll=%s v=%d: no frenó (gsp=%d xsp=%d ysp=%d)" % [
						str(s), rolling, speed, p.gsp, p.xsp, p.ysp]
				elif p.rolling:
					err = "%s roll=%s v=%d: siguió rodando tras parar" % [str(s), rolling, speed]
				elif PlayerTerrain.center_in_solid(p):
					err = "%s roll=%s v=%d: quedó dentro del sólido (%d,%d)" % [
						str(s), rolling, speed, p.pixel_x(), p.pixel_y()]
				p.free()
				if err != "":
					return err
				checked += 1
	if checked != WW_SPOTS.size() * 2 * SPEEDS.size():
		return "solo %d casos" % checked
	return true


func test_esquina_sintetica_para_y_desenrolla() -> Variant:
	# Pared a la derecha (x >= 300) y a la izquierda (x <= 100), piso en y >= 320.
	var m := A257._map_of(func(x: int, y: int) -> bool: return y >= 320 or x >= 300 or x <= 100)
	for side: int in [-1, 1]:
		var x := 120 if side == -1 else 280
		for rolling: bool in [false, true]:
			for speed: int in [1536, 2560, 3584, 4096]:
				var p := _make_wall_player(m, 0, x, 270, side, speed, rolling)
				var reached := false
				for i in 16:
					var a0 := p.ground_angle
					p.step()
					if PlayerTerrain.round_quadrant(a0) in [64, 192] and p.ground_angle == 0:
						reached = true
						break
				var ok := reached and p.gsp == 0 and p.xsp == 0 and p.ysp == 0 and not p.rolling \
					and not PlayerTerrain.center_in_solid(p) and p.pixel_y() == 319 - p.character.height_radius
				var msg := "side=%d roll=%s v=%d: reached=%s pos=(%d,%d) gsp=%d xsp=%d ysp=%d roll_end=%s" % [
					side, rolling, speed, reached, p.pixel_x(), p.pixel_y(), p.gsp, p.xsp, p.ysp, p.rolling]
				p.free()
				if not ok:
					return msg
	return true


func test_cuarto_de_tubo_conserva_velocidad_a_16_px() -> Variant:
	var m := A3.circle_map()
	for side: int in [-1, 1]:
		var x := 621 if side == -1 else 403
		var p := _make_wall_player(m, 0, x, 512, side, 4096, false)
		var reached_floor := false
		for i in 24:
			p.step()
			if not p.grounded:
				break
			if PlayerTerrain.round_quadrant(p.ground_angle) == 0:
				reached_floor = true
				break
		var ok := reached_floor and absi(p.gsp) > 3000
		var msg := "cuarto de tubo side=%d: floor=%s pos=(%d,%d) a=%d gsp=%d" % [
			side, reached_floor, p.pixel_x(), p.pixel_y(), p.ground_angle, p.gsp]
		p.free()
		if not ok:
			return msg
	return true
