extends SceneTree
## A531 (estudio): recorre los giros y curvas empinadas de seis actos con el
## seguimiento del suelo actual ("n"), con el del original ("o") y con el del
## original mejorado ("m"), desde los mismos estados.
## No son fallos, para ningún método y medido solo sobre la máscara: "borde"
## (se suelta donde delante ya no hay suelo) y "pared" (se para contra una cara
## vertical lisa estando en suelo). Se cuentan aparte.
## Uso (godot --headless --path port --script <este archivo> -- ...):
##   giros <acto> <parte> <partes> <salida>   recorridos de los giros
##   suelo <acto> <parte> <partes> <salida>   cuestas y bordes fuera de los giros
##   resumen <carpeta>                        tablas de las salidas *.jsonl
##   ver <acto> <x> <y> <capa>                colisión alrededor de un punto
##   dibujo                                    colisión contra dibujo (A534)
## Actos: ff1 ff2 pp1 pp2 ww1 ww2. Al final: "sinparche" quita la corrección de
## A524 en pp2; "borde=N" cambia el medio alto de los sensores de suelo del
## original (HIPÓTESIS; por defecto 2, 0 = puntos).

const O = preload("seguidor_original.gd")
const C = preload("res://engine/physics_constants.gd")
const LOOPS = preload("res://engine/tests/test_a485_giros_360.gd")
const PP2_PATCH = preload("res://levels/peak_panic/act_2/loop_interior.gd")

const ACTS := {
	"ff1": "res://assets/final_fall/collision/act1.json",
	"ff2": "res://assets/final_fall/collision/act2.json",
	"pp1": "res://assets/peak_panic/collision/act1.json",
	"pp2": "res://assets/peak_panic/collision/act2.json",
	"ww1": "res://assets/wood_works/collision/act1.json",
	"ww2": "res://assets/wood_works/collision/act2.json",
}
const SPEEDS := [1536, 2048, 2560, 3072, 3584, 4096]
const FLOOR_SPEEDS := [1536, 2560, 3584]
## Por debajo, soltarse de una pendiente es lo normal (como en A485).
const GRIP := 0x2D0
## Inclinación a partir de la cual una celda curva cuenta como empinada.
const STEEP := 0x28
const RUN_TICKS := 150
const FLOOR_TICKS := 60
## Margen alrededor de la caja del giro en el que se cuentan los fallos.
const MARGIN := 48
## Se deja de escribir antes del límite de la orden.
const BUDGET_MS := 105000
const METHODS := ["n", "o", "m"]
const EXCUSED := ["borde", "pared"]
## Cara de pared: franja que se mira (desde el centro; de 27 a 51 px sobre los
## pies) y lo que puede variar (las caras de muro del original tienen dientes de
## 1 a 2 px). Deja fuera el pie redondeado de un muro; un giro de radio 48 px o
## más varía más de 4 px en esa franja.
const WALL_TOP := -32
const WALL_BOTTOM := -8
const WALL_FLAT := 3


class Pilot extends InputSource:
	var dir := 0
	func poll() -> InputState:
		return InputState.make(dir < 0, dir > 0)


var _level: Level
var _map: LevelCollisionMap
var _pilot := Pilot.new()
var _t0 := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_t0 = Time.get_ticks_msec()
	for arg: String in a:
		if arg.begins_with("borde="):
			O.edge_half = int(arg.trim_prefix("borde="))
	match a[0]:
		"dibujo":
			load(get_script().resource_path.get_base_dir().path_join("medir_dibujo.gd")).run()
		"resumen":
			_summary(a[1])
		"ver":
			_load(a[1])
			_dump(int(a[2]), int(a[3]), int(a[4]))
		_:
			_load(a[1])
			var out := FileAccess.open(a[4], FileAccess.WRITE)
			if a[0] == "giros":
				_run_loops(a[1], int(a[2]), int(a[3]), out)
			else:
				_run_floor(a[1], int(a[2]), int(a[3]), out)
			out.close()
	if _level != null:
		_level.free()
	quit()


func _load(act: String) -> void:
	_level = Level.new()
	_map = LevelCollisionMap.load_json(ACTS[act])
	# El mapa que juega hoy: PP2 lleva la corrección de A524 al cargar el acto.
	if act == "pp2" and not "sinparche" in OS.get_cmdline_user_args():
		PP2_PATCH.apply(_map)
	_level.load_map(_map)


# --- Giros ----------------------------------------------------------------------

## Cajas (píxeles) de los grupos de celdas curvas y empinadas, más los giros con
## cambiador de A485. Se unen las que están a menos de 64 px.
func _loops() -> Array[Rect2i]:
	var steep := {}
	for layer in 2:
		for cy in _map.height_cells:
			for cx in _map.width_cells:
				var t := _map.get_cell(layer, cx, cy)
				if t == null or t.angle == 255 or t.angle % 64 == 0:
					continue
				var from_flat := mini(_gap(t.angle, 0), _gap(t.angle, 128))
				if from_flat >= STEEP:
					steep[Vector2i(cx, cy)] = t.angle
	var boxes: Array[Rect2i] = []
	var seen := {}
	for start: Vector2i in steep:
		if seen.has(start):
			continue
		seen[start] = true
		var queue: Array[Vector2i] = [start]
		var box := Rect2i(start * C.TILE_SIZE, Vector2i.ONE * C.TILE_SIZE)
		var angles := {}
		while not queue.is_empty():
			var at: Vector2i = queue.pop_back()
			angles[steep[at]] = true
			box = box.merge(Rect2i(at * C.TILE_SIZE, Vector2i.ONE * C.TILE_SIZE))
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					var next := at + Vector2i(dx, dy)
					if steep.has(next) and not seen.has(next):
						seen[next] = true
						queue.append(next)
		# Una rampa recta tiene un solo ángulo; una curva, varios.
		if angles.size() >= 3:
			boxes.append(box)
	for i in _map.switcher_count():
		if _map.switcher_kinds[i] != LevelCollisionMap.SwitcherKind.TOGGLE:
			continue
		var r := _map.switcher_rects[i]
		var bottom: int = LOOPS._loop_bottom(_map, r)
		if bottom >= 0:
			var cx := r.position.x + r.size.x / 2
			boxes.append(Rect2i(cx - 96, r.position.y, 192, bottom - r.position.y))
	var merged := true
	while merged:
		merged = false
		for i in boxes.size():
			for j in range(boxes.size() - 1, i, -1):
				if boxes[i].grow(32).intersects(boxes[j].grow(32)):
					boxes[i] = boxes[i].merge(boxes[j])
					boxes.remove_at(j)
					merged = true
	boxes.sort_custom(func(x: Rect2i, y: Rect2i) -> bool: return x.position < y.position)
	return boxes


## Puntos de suelo de la columna x entre y0 e y1, con hueco para Sonic encima.
func _surfaces(x: int, y0: int, y1: int) -> Array[int]:
	var found: Array[int] = []
	if x < 24 or x >= _map.width_px - 24:
		return found
	for y in range(maxi(y0, 48), mini(y1, _map.height_px - 1)):
		if LOOPS._solid(_map, x, y) and not LOOPS._solid(_map, x, y - 1) \
				and not LOOPS._solid(_map, x, y - 24) and not LOOPS._solid(_map, x, y - 40):
			found.append(y)
	return found


## Deja caer al jugador sobre el suelo llano; devuelve su estado o {}.
func _settle(x: int, y: int, layer: int) -> Dictionary:
	_pilot.dir = 0
	var p := _level.add_player(_pilot, x, y - 26)
	p.invincible = true
	p.collision_layer_index = layer
	_level.camera.set_target(p)
	_level.camera.reset_to_target()
	var ok := false
	for i in 30:
		_level.tick()
		if p.grounded and p.gsp == 0:
			ok = true
			break
	var state := {}
	if ok and _gap(p.ground_angle, 0) < 0x18 and not p.on_object:
		state = {"p": p, "x": p.x_sub, "y": p.y_sub, "a": p.ground_angle,
				"l": p.collision_layer_index, "s": p._switcher_inside.duplicate()}
	else:
		_level.remove_player(p)
		p.free()
	return state


func _restore(s: Dictionary, dir: int, gsp: int, rolling: bool) -> Player:
	var p: Player = s.p
	p.set_stand_radii()
	p.rolling = false
	p.x_sub = s.x
	p.y_sub = s.y
	p.ground_angle = s.a
	p.collision_layer_index = s.l
	p._switcher_inside = s.s.duplicate()
	p.grounded = true
	p.pushing = false
	p.move_lock = 0
	p.facing_left = dir < 0
	p.gsp = gsp * dir
	p.xsp = gsp * dir
	p.ysp = 0
	_pilot.dir = dir
	if rolling:
		PlayerRoll.start_rolling(p)
	return p


func _free_start(s: Dictionary) -> void:
	_level.remove_player(s.p)
	s.p.free()


## Qué ha fallado en el tick que acaba de pasar, "" si nada, "fin" si el
## recorrido termina sin fallo.
func _judge(p: Player, from: Vector2i, gsp0: int) -> String:
	var to := Vector2i(p.x_sub, p.y_sub)
	if _crosses(p, from, to):
		return "atraviesa"
	if not p.grounded:
		# Sonic_SlopeRepel: despacio en una pared, soltarse es lo normal.
		if absi(gsp0) < GRIP or (p.gsp == 0 and p.move_lock > 0):
			return "fin"
		return "suelta"
	if absi(gsp0) >= GRIP:
		if p.gsp == 0 or Vector2(to - from).length() < absi(gsp0) * 0.35:
			return "clava"
		if absi(gsp0) - absi(p.gsp) > 0x100:
			return "frena"
	if absi(p.gsp) < 0x80:
		return "fin"
	return ""


## Cambia "suelta" por "borde" y "clava"/"frena" por "pared" cuando la máscara lo
## explica. from, gsp y angle son los de antes del tick.
func _excuse(p: Player, kind: String, from: Vector2i, gsp0: int, angle0: int) -> String:
	var at := Vector2i(from.x >> 8, from.y >> 8)
	var px := absi(gsp0) >> 8
	var dir := signi(gsp0)
	if kind == "suelta":
		var t := Vector2.from_angle(angle0 * TAU / C.ANGLE_FULL_TURN)
		var down := t.orthogonal() * -1.0
		for d in range(8, px + 13):
			var ground := false
			for b in range(p.height_radius - 16, p.height_radius + 17):
				var q := Vector2(at) + t * d * dir + down * b
				if PlayerTerrain.solid_at(p, floori(q.x), floori(q.y)):
					ground = true
					break
			if not ground:
				return "borde"
	elif (kind == "clava" or kind == "frena") and _gap(angle0, 0) < 0x30:
		var near := 1 << 20
		var far := -(1 << 20)
		for y in range(at.y + WALL_TOP, at.y + WALL_BOTTOM + 1, 4):
			var face := -1
			for d in px + 15:
				if PlayerTerrain.solid_at(p, at.x + d * dir, y):
					face = d
					break
			if face < 0:
				return kind
			near = mini(near, face)
			far = maxi(far, face)
		if far - near <= WALL_FLAT:
			return "pared"
	return kind


## ¿El centro ha pasado por sólido FULL entre los dos puntos?
func _crosses(p: Player, from: Vector2i, to: Vector2i) -> bool:
	var a := Vector2(from) / C.SUBPIXELS_PER_PIXEL
	var b := Vector2(to) / C.SUBPIXELS_PER_PIXEL
	if PlayerTerrain.solid_at(p, floori(a.x), floori(a.y)):
		return false
	var n := ceili(a.distance_to(b))
	for i in range(1, n + 1):
		var at := a.lerp(b, float(i) / n)
		if PlayerTerrain.solid_at(p, floori(at.x), floori(at.y)):
			return true
	return false


func _advance(p: Player, method: String) -> void:
	match method:
		"n":
			p.step()
		"o":
			O.step(p, _pilot.poll())
		"m":
			O.step_improved(p, _pilot.poll())


## Un recorrido: {"k": fallo, "x", "y", "g", "a", "in": entró en el giro}.
func _ride(s: Dictionary, method: String, dir: int, gsp: int, rolling: bool, box: Rect2i) -> Dictionary:
	var p := _restore(s, dir, gsp, rolling)
	var zone := box.grow(MARGIN)
	var res := {"k": "", "in": false, "x": 0, "y": 0, "g": 0, "a": 0}
	for i in RUN_TICKS:
		var from := Vector2i(p.x_sub, p.y_sub)
		var gsp0 := p.gsp
		var angle0 := p.ground_angle
		_advance(p, method)
		var inside := zone.has_point(Vector2i(from.x >> 8, from.y >> 8))
		if inside and mini(_gap(angle0, 0), _gap(angle0, 128)) >= STEEP:
			res["in"] = true
		var kind := _judge(p, from, gsp0)
		if kind == "":
			if res["in"] and not box.grow(200).has_point(Vector2i(p.pixel_x(), p.pixel_y())):
				break
			continue
		if kind != "fin" and kind != "atraviesa":
			kind = _excuse(p, kind, from, gsp0, angle0)
		if kind != "fin" and inside:
			res.merge({"k": kind, "in": true, "x": from.x >> 8, "y": from.y >> 8,
					"g": gsp0, "a": angle0, "t": i}, true)
		break
	return res


func _run_loops(act: String, part: int, parts: int, out: FileAccess) -> void:
	var boxes := _loops()
	for index in boxes.size():
		if index % parts != part:
			continue
		if Time.get_ticks_msec() - _t0 > BUDGET_MS:
			out.store_line(JSON.stringify({"incompleto": act, "parte": part, "desde": index}))
			print("INCOMPLETO ", act, " ", part, " desde ", index)
			return
		var box := boxes[index]
		var tries := []
		for d: int in [96, 240]:
			tries.append([box.position.x - d, [1]])
			tries.append([box.end.x + d, [-1]])
		tries.append([box.position.x + box.size.x / 2, [1, -1]])
		var seen := {}
		var runs := 0
		for t: Array in tries:
			for y in _surfaces(t[0], box.position.y - 48, box.end.y + 160):
				for layer in 2:
					var s := _settle(t[0], y, layer)
					if s.is_empty():
						continue
					var key := "%d,%d,%d" % [s.x >> 8, s.y >> 8, s.l]
					if seen.has(key):
						_free_start(s)
						continue
					seen[key] = true
					for dir: int in t[1]:
						for rolling: bool in [false, true]:
							for gsp: int in SPEEDS:
								var line := {"act": act, "giro": index, "s": [s.x >> 8, s.y >> 8, s.l],
										"dir": dir, "v": gsp, "r": int(rolling)}
								var entered := false
								var failed := false
								for m: String in METHODS:
									var res := _ride(s, m, dir, gsp, rolling, box)
									entered = entered or res["in"]
									failed = failed or res.k != ""
									line[m] = res
								# Salida imposible (pegada a una pared): los tres se
								# paran en el primer tick.
								var stuck := METHODS.all(func(m: String) -> bool:
									return line[m].k in ["clava", "pared"] and line[m].t == 0)
								if not entered or stuck:
									continue
								runs += 1
								if not failed:
									continue
								if line.n.k != "":
									line["esc"] = _staircase(line.n.x, line.n.y)
								out.store_line(JSON.stringify(line))
					_free_start(s)
		out.store_line(JSON.stringify({"act": act, "giro": index, "runs": runs,
				"box": [box.position.x, box.position.y, box.end.x, box.end.y]}))
		out.flush()
	out.store_line(JSON.stringify({"completo": act, "parte": part, "giros": boxes.size()}))
	print("COMPLETO ", act, " ", part, " giros ", boxes.size(), " ms ", Time.get_ticks_msec() - _t0)


## Indicio de colisión mal hecha cerca del punto: junto a celdas curvas hay dos
## celdas de superficie con ángulo de pared o de suelo (o sin ángulo) en diagonal,
## como la escalera de A524.
func _staircase(x: int, y: int) -> bool:
	for layer in 2:
		var flat := {}
		var curved := false
		for cy in range((y >> 4) - 2, (y >> 4) + 3):
			for cx in range((x >> 4) - 2, (x >> 4) + 3):
				var t := _map.get_cell(layer, cx, cy)
				if t == null:
					continue
				if t.angle != 255 and t.angle % 64 != 0:
					curved = true
				elif _open_side(layer, cx, cy):
					flat[Vector2i(cx, cy)] = true
		if not curved:
			continue
		for at: Vector2i in flat:
			for d: Vector2i in [Vector2i(1, 1), Vector2i(1, -1)]:
				if flat.has(at + d):
					return true
	return false


func _open_side(layer: int, cx: int, cy: int) -> bool:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if _map.get_cell(layer, cx + d.x, cy + d.y) == null:
			return true
	return false


# --- Cuestas normales y bordes --------------------------------------------------

## Salidas cada 160 px fuera de las cajas de giro: compara las trayectorias.
func _run_floor(act: String, part: int, parts: int, out: FileAccess) -> void:
	var boxes := _loops()
	var tally := {"act": act, "suelo": 0}
	var x := 160 + part * 160
	while x < _map.width_px - 100:
		if Time.get_ticks_msec() - _t0 > BUDGET_MS:
			tally["hasta_x"] = x
			break
		for y in _surfaces(x, 48, _map.height_px):
			if boxes.any(func(b: Rect2i) -> bool: return b.grow(200).has_point(Vector2i(x, y))):
				continue
			var s := _settle(x, y, 0)
			if s.is_empty():
				continue
			for dir: int in [1, -1]:
				for rolling: bool in [false, true]:
					for gsp: int in FLOOR_SPEEDS:
						_compare(s, dir, gsp, rolling, tally)
			_free_start(s)
		x += 160 * parts
	out.store_line(JSON.stringify(tally))
	print("SUELO ", tally)


func _trace(s: Dictionary, method: String, dir: int, gsp: int, rolling: bool) -> Dictionary:
	var p := _restore(s, dir, gsp, rolling)
	var path: Array[Vector2i] = []
	var end := ""
	for i in FLOOR_TICKS:
		var from := Vector2i(p.x_sub, p.y_sub)
		var gsp0 := p.gsp
		var angle0 := p.ground_angle
		_advance(p, method)
		path.append(Vector2i(p.x_sub, p.y_sub))
		var kind := _judge(p, from, gsp0)
		if kind == "suelta" or kind == "clava":
			end = _excuse(p, kind, from, gsp0, angle0)
		if kind == "atraviesa":
			end = kind
		if kind != "" and kind != "frena" or not p.grounded:
			break
	return {"path": path, "end": end}


func _compare(s: Dictionary, dir: int, gsp: int, rolling: bool, tally: Dictionary) -> void:
	var now := _trace(s, "n", dir, gsp, rolling)
	tally.suelo += 1
	_count(tally, "n_" + now.end)
	for m: String in ["o", "m"]:
		var other := _trace(s, m, dir, gsp, rolling)
		_count(tally, m + "_" + other.end)
		var worst := 0
		for i in mini(now.path.size(), other.path.size()):
			var d: Vector2i = (now.path[i] - other.path[i]).abs()
			worst = maxi(worst, maxi(d.x, d.y))
		if worst == 0 and now.path.size() == other.path.size():
			_count(tally, m + "=igual")
		elif worst <= 2 * C.SUBPIXELS_PER_PIXEL and now.end == other.end:
			_count(tally, m + "=hasta2")
		else:
			_count(tally, m + "=distinto")


func _count(tally: Dictionary, key: String) -> void:
	tally[key] = tally.get(key, 0) + 1


# --- Resumen y vista ------------------------------------------------------------

func _summary(dir: String) -> void:
	var acts := {}
	var floors := {}
	var boxes := {}
	var sites := {}
	for file in DirAccess.get_files_at(dir):
		if not file.ends_with(".jsonl"):
			continue
		for text in FileAccess.get_file_as_string(dir.path_join(file)).split("\n", false):
			var d: Dictionary = JSON.parse_string(text)
			if d.has("incompleto"):
				print("INCOMPLETO ", text)
			if not d.has("act"):
				continue
			var act: String = d.act
			if d.has("suelo"):
				var f: Dictionary = floors.get_or_add(act, {})
				for k: String in d:
					if k != "act":
						f[k] = f.get(k, 0) + d[k]
				continue
			var t: Dictionary = acts.get_or_add(act, {"giros": 0, "runs": 0})
			if d.has("runs"):
				t.giros += 1
				t.runs += d.runs
				boxes["%s %02d" % [act, d.giro]] = d.box
				continue
			var id := "%s %02d" % [act, d.giro]
			var passes := {}
			for m: String in METHODS:
				var k: String = d[m].k
				passes[m] = k == "" or k in EXCUSED
				if k != "":
					_count(t, m + "_" + k)
				if not passes[m]:
					_count(t, m + "_fallos")
					var loops: Dictionary = t.get_or_add(m + "_giros", {})
					loops[id] = true
			if not passes.m and passes.n:
				_count(t, "m_rompe")
			if passes.n:
				continue
			_count(t, "n_solo_metodo" if passes.o or passes.m else "n_nadie_pasa")
			_count(t, "n_pasa_m" if passes.m else "n_no_m")
			t["n_esc"] = t.get("n_esc", 0) + int(d.get("esc", false))
			var r: Dictionary = d.n
			var s: Dictionary = sites.get_or_add(id, {"c": 0, "o": 0, "m": 0, "esc": 0, "k": {}, "at": {}})
			s.c += 1
			s.o += int(passes.o)
			s.m += int(passes.m)
			s.esc += int(d.get("esc", false))
			_count(s.k, r.k)
			_count(s.at, "%d,%d" % [int(r.x) / 32 * 32 + 16, int(r.y) / 32 * 32 + 16])
	for act: String in acts:
		var t: Dictionary = acts[act]
		for m: String in METHODS:
			t[m + "_giros"] = t.get(m + "_giros", {}).size()
		print("ACTO ", act, " ", JSON.stringify(t))
	for act: String in floors:
		print("SUELO ", act, " ", JSON.stringify(floors[act]))
	var ids := sites.keys()
	ids.sort()
	for id: String in ids:
		var s: Dictionary = sites[id]
		var at: Array = s.at.keys()
		at.sort_custom(func(a: String, b: String) -> bool: return s.at[a] > s.at[b])
		var where := " ".join(at.slice(0, 3).map(func(a: String) -> String: return "(%s)x%d" % [a, s.at[a]]))
		var b: Array = boxes.get(id, [0, 0, 0, 0])
		print("GIRO ", id, " caja %d,%d-%d,%d" % [b[0], b[1], b[2], b[3]], " fallos ", s.c,
				" pasa_o ", s.o, " pasa_m ", s.m, " esc ", s.esc, " ", JSON.stringify(s.k), " ", where)


## Sólido de la capa en 96x80 px, un carácter cada 2 px, y los ángulos de celda.
func _dump(x: int, y: int, layer: int) -> void:
	for py in range(y - 40, y + 40, 4):
		var row := ""
		for px in range(x - 48, x + 48, 2):
			var t := _map.get_cell_at(layer, px, py)
			var on := false
			if t != null:
				var h := t.heights[px & 15]
				on = (h > 0 and (py & 15) >= 16 - h) or (h < 0 and (py & 15) < -h)
			row += "#" if on else "."
		print("%5d %s" % [py, row])
	for cy in range((y - 40) >> 4, ((y + 39) >> 4) + 1):
		var cells := ""
		for cx in range((x - 48) >> 4, ((x + 47) >> 4) + 1):
			var t := _map.get_cell(layer, cx, cy)
			cells += "  -" if t == null else " %3d" % t.angle
		print("fila ", cy * 16, ":", cells)


static func _gap(a: int, b: int) -> int:
	return absi(((a - b + 0x80) & 0xFF) - 0x80)
