extends "comparar_giros.gd"
## Huella de cada recorrido con el motor actual, para comparar antes y después de
## un cambio en el seguimiento del suelo (comparar_huellas.py).
## Uso (godot --headless --path port --script <ruta>/tools/giros/huellas.gd -- ...):
##   giros <acto> <parte> <partes> <salida.jsonl>   recorridos de los giros
##   suelo <acto> <parte> <partes> <salida.jsonl>   cuestas fuera de los giros
## Actos: ff1 ff2 pp1 pp2 ww1 ww2. La salida tiene que llamarse
## <carpeta>/<giros|suelo>_<lo que sea>.jsonl (ruta absoluta).
## Cada línea: [acto, giro, x, y, capa, dir, v, rodando, huella, fallo, x, y,
## gsp, ángulo, tick]. Los ocho primeros campos identifican el recorrido.
## "INCOMPLETO" en la consola: se acabó el tiempo, hay que repartir en más partes.

## Separación entre salidas del modo "suelo".
const FLOOR_STEP := 80
## Ya fuera del giro, el recorrido se corta a esta distancia de su caja.
const LEAVE_MARGIN := 200


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[a.size() - 1].get_base_dir())
	super()


## Un recorrido: [huella, [fallo, x, y, gsp, ángulo, tick], entró en el giro].
## Sin caja (size.x == 0) los fallos cuentan en cualquier sitio.
func _hash_ride(s: Dictionary, dir: int, gsp: int, rolling: bool, box: Rect2i, ticks: int) -> Array:
	var p := _restore(s, dir, gsp, rolling)
	var zone := box.grow(MARGIN)
	var trail := 17
	var failure := ["", 0, 0, 0, 0, 0]
	var entered := false
	for i in ticks:
		var from := Vector2i(p.x_sub, p.y_sub)
		var gsp0 := p.gsp
		var angle0 := p.ground_angle
		p.step()
		trail = hash([trail, p.x_sub, p.y_sub, p.gsp, p.ground_angle, p.grounded])
		var at := Vector2i(from.x >> 8, from.y >> 8)
		var inside := box.size.x == 0 or zone.has_point(at)
		if inside and mini(_gap(angle0, 0), _gap(angle0, 128)) >= STEEP:
			entered = true
		var kind := _judge(p, from, gsp0)
		if kind == "":
			var here := Vector2i(p.pixel_x(), p.pixel_y())
			if box.size.x > 0 and entered and not box.grow(LEAVE_MARGIN).has_point(here):
				break
			continue
		if kind != "fin" and kind != "atraviesa":
			kind = _excuse(p, kind, from, gsp0, angle0)
		if kind != "fin" and inside:
			failure = [kind, at.x, at.y, gsp0, angle0, i]
		break
	return [trail, failure, entered]


func _run_loops(act: String, part: int, parts: int, out: FileAccess) -> void:
	var boxes := _loops()
	var runs := 0
	for index in boxes.size():
		if index % parts != part:
			continue
		if Time.get_ticks_msec() - _t0 > BUDGET_MS:
			print("INCOMPLETO ", act, " ", part, " desde ", index)
			return
		var box := boxes[index]
		var tries := []
		for d: int in [96, 240]:
			tries.append([box.position.x - d, [1]])
			tries.append([box.end.x + d, [-1]])
		tries.append([box.position.x + box.size.x / 2, [1, -1]])
		var seen := {}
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
								var ride := _hash_ride(s, dir, gsp, rolling, box, RUN_TICKS)
								if not ride[2] and ride[1][0] == "":
									continue
								runs += 1
								_store(out, [act, index], s, dir, gsp, rolling, ride)
					_free_start(s)
	print("COMPLETO ", act, " ", part, " giros ", boxes.size(), " recorridos ", runs,
			" ms ", Time.get_ticks_msec() - _t0)


func _run_floor(act: String, part: int, parts: int, out: FileAccess) -> void:
	var boxes := _loops()
	var runs := 0
	var x := 160 + part * FLOOR_STEP
	while x < _map.width_px - 100:
		if Time.get_ticks_msec() - _t0 > BUDGET_MS:
			print("INCOMPLETO suelo ", act, " ", part, " x ", x)
			return
		for y in _surfaces(x, 48, _map.height_px):
			if boxes.any(func(b: Rect2i) -> bool: return b.grow(LEAVE_MARGIN).has_point(Vector2i(x, y))):
				continue
			var s := _settle(x, y, 0)
			if s.is_empty():
				continue
			for dir: int in [1, -1]:
				for rolling: bool in [false, true]:
					for gsp: int in FLOOR_SPEEDS:
						var ride := _hash_ride(s, dir, gsp, rolling, Rect2i(), FLOOR_TICKS)
						runs += 1
						_store(out, [act, "s"], s, dir, gsp, rolling, ride)
			_free_start(s)
		x += FLOOR_STEP * parts
	print("COMPLETO suelo ", act, " ", part, " recorridos ", runs, " ms ", Time.get_ticks_msec() - _t0)


func _store(out: FileAccess, head: Array, s: Dictionary, dir: int, gsp: int, rolling: bool,
		ride: Array) -> void:
	var line := head + [s.x >> 8, s.y >> 8, s.l, dir, gsp, int(rolling), str(ride[0])]
	out.store_line(JSON.stringify(line + ride[1]))
