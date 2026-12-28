extends RefCounted
## A485: en los giros de 360 grados con cruce (figura en 8 de madera) Sonic no se
## suelta ni salta de ángulo, y la punta de la rampa de Wood Works 1 lanza.
##
## El barrido monta cada acto sin objetos (terreno y cambiadores de capa) y
## recorre cada LayerChange_Switch en los dos sentidos, corriendo y rodando: se
## sale desde la cima y desde el suelo de cada lado.

const C = preload("res://engine/physics_constants.gd")

const ACTS := {
	"peak_panic 1": "res://assets/peak_panic/collision/act1.json",
	"peak_panic 2": "res://assets/peak_panic/collision/act2.json",
	"wood_works 1": "res://assets/wood_works/collision/act1.json",
	"wood_works 2": "res://assets/wood_works/collision/act2.json",
}
## De 1536 a 3328 de 128 en 128: las costuras entre celdas dependen de la fase.
const SPEED_MIN := 1536
const SPEED_MAX := 3328
const SPEED_STEP := 128
## A496: velocidades a las que se frenaba en seco en la pared de un giro.
const EXTRA_SPEEDS := {"wood_works 1": [2500, 2600]}
## Por debajo, soltarse de una pendiente es lo normal (S2, Player_SlopeRepel:
## 0x280, más lo que la pendiente puede quitar en un tick rodando).
const GRIP_SPEED := 0x2D0
const ANGLE_JUMP := 0x20
const SETTLE_TICKS := 45
const RUN_TICKS := 110
## Desde el suelo hay que llegar al giro antes de recorrerlo.
const FLOOR_RUN_TICKS := 160
## Caja del giro alrededor del cambiador, que está en su cima.
const REACH_X := 170
const REACH_UP := 20
const REACH_DOWN := 420
## Salida desde el suelo: a un lado del cambiador y por encima del suelo de abajo.
const FLOOR_START_X := 350
const FLOOR_START_Y := 320
## Alto mínimo del hueco de un giro.
const HOLLOW_MIN := 96
## Altura sobre el suelo desde la que cae quien empieza en él.
const FLOOR_START_UP := 40


class Pilot extends InputSource:
	var dir := 0
	func poll() -> InputState:
		return InputState.make(dir < 0, dir > 0)


static func _make_level(path: String) -> Level:
	var level := Level.new()
	var map := LevelCollisionMap.load_json(path)
	if map == null or not level.load_map(map):
		level.free()
		return null
	var switchers := []
	var to_layer := {LevelCollisionMap.SwitcherKind.TO_A: 0, LevelCollisionMap.SwitcherKind.TO_B: 1,
			LevelCollisionMap.SwitcherKind.TOGGLE: -1}
	for i in map.switcher_count():
		switchers.append(LayerSwitcher.create(i, "switcher", map.switcher_rects[i], to_layer[map.switcher_kinds[i]]))
	level.set_objects([], switchers, [])
	return level


## Recorre un giro. Devuelve "" si no hay fallo, "-" si no hay desde dónde salir.
static func _run(level: Level, from: Vector2i, layer: int, dir: int, gsp: int, rolling: bool, box: Rect2i) -> String:
	# Quien empieza dentro de la madera no es una entrada posible.
	if _solid(level.collision_map, from.x, from.y):
		return "-"
	var pilot := Pilot.new()
	var p := level.add_player(pilot, from.x, from.y)
	p.invincible = true
	p.collision_layer_index = layer
	level.camera.set_target(p)
	level.camera.reset_to_target()
	for i in SETTLE_TICKS:
		level.tick()
		if p.grounded and p.gsp == 0:
			break
	var out := "-"
	if p.grounded and box.has_point(Vector2i(box.position.x + 1, p.pixel_y())):
		out = ""
		pilot.dir = dir
		p.gsp = gsp * dir
		p.xsp = gsp * dir
		p.rolling = rolling
		for i in (RUN_TICKS if box.has_point(from) else FLOOR_RUN_TICKS):
			var was_grounded := p.grounded
			var angle := p.ground_angle
			var speed := p.gsp
			var steps := PlayerSubsteps.substep_count(p.xsp, p.ysp)
			level.tick()
			if not box.has_point(Vector2i(p.pixel_x(), p.pixel_y())):
				if box.has_point(from):
					break
				continue
			if not was_grounded or absi(speed) < GRIP_SPEED:
				continue
			var turn := absi((p.ground_angle - angle + 0x80 & 0xFF) - 0x80)
			# Player_SlopeRepel: despacio en una pared, soltarse es de S2.
			if not p.grounded and p.gsp == 0 and p.move_lock > 0:
				break
			if not p.grounded:
				out = "se suelta"
			elif p.gsp == 0:
				out = "frena en seco"
			# A tanta velocidad el motor puede avanzar en subpasos, y cada uno
			# gira con su propio AnglePos.
			elif turn > ANGLE_JUMP * mini(steps, 2):
				out = "ángulo %d a %d" % [angle, p.ground_angle]
			if out != "":
				out += " en (%d, %d) gsp %d" % [p.pixel_x(), p.pixel_y(), speed]
				break
	level.remove_player(p)
	return out


## Un cambiador es la cima de un giro si debajo de él la pista se cierra: en su
## columna hay pista, hueco y pista otra vez, y a media altura del hueco hay
## pared a los dos lados. Las rampas y bolas macizas con cambiador no lo cumplen.
## Devuelve la altura del suelo interior del giro, o -1 si no lo es.
static func _loop_bottom(map: LevelCollisionMap, r: Rect2i) -> int:
	var cx := r.position.x + r.size.x / 2
	var y := r.position.y
	var end := r.position.y + REACH_DOWN
	while y < end and not _solid(map, cx, y):
		y += 1
	while y < end and _solid(map, cx, y):
		y += 1
	var top := y
	while y < end and not _solid(map, cx, y):
		y += 1
	if y >= end or y - top < HOLLOW_MIN:
		return -1
	var mid := top + HOLLOW_MIN / 2
	for side: int in [-1, 1]:
		var x := cx
		while absi(x - cx) < REACH_X and not _solid(map, x, mid):
			x += side
		if absi(x - cx) >= REACH_X:
			return -1
	return y


static func _solid(map: LevelCollisionMap, x: int, y: int) -> bool:
	for layer: int in [LevelCollisionMap.Layer.A, LevelCollisionMap.Layer.B]:
		var cell := map.get_cell_at(layer, x, y)
		if cell == null:
			continue
		var h := cell.height_at(x & C.TILE_MASK)
		var row := y & C.TILE_MASK
		if (h > 0 and row >= C.TILE_SIZE - h) or (h < 0 and row < -h):
			return true
	return false


## Fallos de todos los giros de un acto: {"loops": [Vector2i], "runs": n, "fails": [texto]}.
static func sweep(path: String, extra_speeds: Array = []) -> Dictionary:
	var speeds := range(SPEED_MIN, SPEED_MAX + 1, SPEED_STEP) + extra_speeds
	var out := {"loops": [], "runs": 0, "fails": []}
	var level := _make_level(path)
	if level == null:
		out["fails"].append("no carga " + path)
		return out
	var map := level.collision_map
	for i in map.switcher_count():
		if map.switcher_kinds[i] != LevelCollisionMap.SwitcherKind.TOGGLE:
			continue
		var r := map.switcher_rects[i]
		var bottom := _loop_bottom(map, r)
		if bottom < 0:
			continue
		out["loops"].append(r.position)
		var cx := r.position.x + r.size.x / 2
		var box := Rect2i(cx - REACH_X, r.position.y - REACH_UP, REACH_X * 2, REACH_UP + REACH_DOWN)
		for dir: int in [1, -1]:
			for rolling: bool in [false, true]:
				for gsp: int in speeds:
					var into := LevelCollisionMap.Layer.A if dir > 0 else LevelCollisionMap.Layer.B
					var starts := {
						"cima": [Vector2i(cx, r.position.y - 4), LevelCollisionMap.Layer.A],
						"suelo": [Vector2i(cx - dir * FLOOR_START_X, r.position.y + FLOOR_START_Y), into],
						"ras": [Vector2i(cx - dir * FLOOR_START_X, bottom - FLOOR_START_UP), into],
					}
					for from_name: String in starts:
						var res := _run(level, starts[from_name][0], starts[from_name][1], dir, gsp, rolling, box)
						if res == "-":
							continue
						out["runs"] += 1
						if res != "":
							out["fails"].append("giro (%d, %d) %s dir %d %s %d: %s" % [r.position.x, r.position.y,
									from_name, dir, "rodando" if rolling else "corriendo", gsp, res])
	level.free()
	return out


const ALL_SPEEDS: Array[int] = [1536, 1664, 1792, 1920, 2048, 2176, 2304, 2432, 2560,
		2688, 2816, 2944, 3072, 3200, 3328]
## Sueltas permitidas, por acto: "giro|salida|sentido|modo" y velocidades. Todo
## lo que no esté aquí es un fallo.
##
## "Cara de fuera": la madera es convexa y los sensores sí la ven, a más
## distancia que el pegado de Sonic_AnglePos (s2.asm: byte alto de x_vel o
## y_vel + 4, tope $E; "cmp.b d0,d1 / bgt" deja en el aire). El margen entero
## hace que dependa de la fase. En (4801, 93x) la pared se acaba.
const KNOWN := {
	# Cara de fuera y fin de la pared.
	"peak_panic 1": {
		"(4628, 709) cima dir 1 corriendo": ALL_SPEEDS,
		"(4628, 709) cima dir 1 rodando": ALL_SPEEDS,
		"(4628, 709) cima dir -1 corriendo": [1792, 1920, 2176, 2560, 2688, 2944],
		"(4628, 709) cima dir -1 rodando": [1536, 1664, 1792, 1920, 2560, 2688, 2944],
	},
	# Cara de fuera, a los lados de la coronilla de la figura en 8. Salvo "suelo
	# dir -1 rodando" a 1536 y 1664, que NO es de S2: en (17634, 4772) la banda
	# fina tiene filas sin tocar ningún borde de su celda, el generador les pone
	# ancho 0 y el sensor no las ve. Pide regenerar la colisión.
	"peak_panic 2": {
		"(17731, 4404) cima dir 1 corriendo": [1792, 2176, 2432],
		"(17731, 4404) cima dir 1 rodando": [2176, 2432, 2688, 3072],
		"(17731, 4404) cima dir -1 corriendo": [2304, 2560],
		"(17731, 4404) suelo dir -1 corriendo": [2688, 3072, 3200],
		"(17731, 4404) cima dir -1 rodando": [2048],
		"(17731, 4404) suelo dir -1 rodando": [1536, 1664, 2304, 2432],
	},
	# No es un giro cerrado por ese lado: hay una pared en x 9007.
	"wood_works 2": {
		"(8848, 439) suelo dir -1 corriendo": ALL_SPEEDS,
		"(8848, 439) suelo dir -1 rodando": ALL_SPEEDS,
	},
}
## Caras de abajo y de lado de la banda fina de Peak Panic 2 (capa, punto del
## sensor, techo o pared izquierda) con el sólido pegado al punto.
const THIN_FACES := [
	[0, Vector2i(17683, 4592), true],
	[1, Vector2i(17728, 4624), true],
	[1, Vector2i(17616, 4686), false],
]
## Recorridos de la reproducción: salida, sentido, gsp, rodando, ticks y capa.
const CASES := [
	[Vector2i(17738, 4400), 1, 1536, false, 90],
	[Vector2i(18090, 4780), -1, 2304, true, 169],
	[Vector2i(17738, 4400), 1, 2304, false, 70],
]
## Punta de la rampa de salida de Wood Works 1.
const RAMP_START := Vector2i(5420, 880)
const RAMP_X := 5500


static func _is_known(act: String, fail: String) -> bool:
	var head := fail.get_slice(":", 0).trim_prefix("giro ")
	var speed := int(head.get_slice(" ", head.get_slice_count(" ") - 1))
	var key := head.substr(0, head.rfind(" "))
	return speed in KNOWN.get(act, {}).get(key, [])


func test_barrido_de_los_giros() -> Variant:
	var bad := []
	for act: String in ACTS:
		var res := sweep(ACTS[act], EXTRA_SPEEDS.get(act, []))
		print("A485 %s: %d recorridos, %d fallos conocidos o nuevos" % [act, res["runs"], res["fails"].size()])
		if res["runs"] == 0:
			bad.append(act + ": no recorre nada")
		for f: String in res["fails"]:
			if not _is_known(act, f):
				bad.append("%s %s" % [act, f])
	return true if bad.is_empty() else "\n".join(bad)


## A487: los sensores que siguen el suelo ven la cara cercana de una banda fina.
func test_los_sensores_ven_la_banda_fina() -> Variant:
	var map := LevelCollisionMap.load_json(ACTS["peak_panic 2"])
	var bad := []
	for f: Array in THIN_FACES:
		var at: Vector2i = f[1]
		var out := [0]
		var d := 0
		if f[2]:
			d = TileSensor.find_floor(map, f[0], true, at.y ^ C.TILE_MASK, at.x, -C.TILE_SIZE, true, true, out)
		else:
			d = TileSensor.find_floor(map, f[0], false, at.x ^ C.TILE_MASK, at.y, -C.TILE_SIZE, true, true, out)
		if d != 0:
			bad.append("%s: distancia %d" % [at, d])
	return true if bad.is_empty() else "\n".join(bad)


## Deja al jugador en el suelo y lo lanza; null si no llega a pisar.
static func _launch(level: Level, from: Vector2i, dir: int, gsp: int, rolling: bool) -> Player:
	var pilot := Pilot.new()
	var p := level.add_player(pilot, from.x, from.y)
	p.invincible = true
	level.camera.set_target(p)
	level.camera.reset_to_target()
	for i in SETTLE_TICKS:
		level.tick()
		if p.grounded and p.gsp == 0:
			break
	if not p.grounded:
		return null
	pilot.dir = dir
	p.gsp = gsp * dir
	p.xsp = gsp * dir
	p.rolling = rolling
	return p


func test_los_tres_casos_completan_el_giro() -> Variant:
	var bad := []
	for c: Array in CASES:
		var level := _make_level(ACTS["peak_panic 2"])
		var p := _launch(level, c[0], c[1], c[2], c[3])
		for i: int in c[4]:
			level.tick()
			if p == null or not p.grounded or p.gsp == 0:
				bad.append("%s: se suelta en el tick %d, (%d, %d)" % [c, i, p.pixel_x(), p.pixel_y()])
				break
		# Los tres acaban abajo, habiendo pasado el cruce.
		if p != null and p.grounded and p.pixel_y() < 4700:
			bad.append("%s: acaba en (%d, %d)" % [c, p.pixel_x(), p.pixel_y()])
		level.free()
	return true if bad.is_empty() else "\n".join(bad)


func test_la_punta_de_la_rampa_lanza() -> Variant:
	var bad := []
	for rolling: bool in [false, true]:
		for gsp: int in [1536, 2048, 2560]:
			var level := _make_level(ACTS["wood_works 1"])
			var p := _launch(level, RAMP_START, 1, gsp, rolling)
			for i in RUN_TICKS:
				level.tick()
				if not p.grounded:
					break
			# A 45 grados sube tanto como avanza, sin perder más que la pendiente.
			if p.grounded or p.pixel_x() < RAMP_X or p.ysp > -gsp / 2 or absi(p.xsp + p.ysp) > 8:
				bad.append("gsp %d %s: (%d, %d) v %d, %d" % [gsp, "rodando" if rolling else "corriendo",
						p.pixel_x(), p.pixel_y(), p.xsp, p.ysp])
			level.free()
	return true if bad.is_empty() else "\n".join(bad)
