extends "comparar_giros.gd"
## A539 (estudio): de los recorridos que fallan en seis curvas cuya colisión
## coincide con el dibujo, cuáles le pasan a un jugador en el nivel completo.
## Uso (godot --headless --path port --script <este archivo> -- ...):
##   medidos <sitio>               recorridos con fallo del método actual (sin objetos)
##   real <sitio>                  llegadas desde 300 px o más en el nivel completo
##   traza <sitio> <x> <y> <capa> <dir> <v> <rodando> [desde] [hasta]
##                                 tick a tick en el nivel completo
##   mapa <sitio> <x> <y> <ancho> <alto> <png>
##                                 dibujo con la colisión encima (A roja, B azul)
## "traza" admite un último número: ese tick se reparte en pasos de tantos px.
## "medidos" y "real" admiten "probar" al final (correcciones propuestas).
## Sitios: ff2a ff2b pp1 pp2 ww1 ww2.

const SITES := {
	"ff2a": ["ff2", 7536, 336],
	"ff2b": ["ff2", 8880, 1008],
	"pp1": ["pp1", 7664, 1264],
	"pp2": ["pp2", 17712, 4560],
	"ww1": ["ww1", 5232, 784],
	"ww2": ["ww2", 6960, 1744],
}
const SCENES := {
	"ff2": "res://levels/final_fall/act_2/final_fall_2.tscn",
	"pp1": "res://levels/peak_panic/act_1/peak_panic_1.tscn",
	"pp2": "res://levels/peak_panic/act_2/peak_panic_2.tscn",
	"ww1": "res://levels/wood_works/act_1/wood_works_1.tscn",
	"ww2": "res://levels/wood_works/act_2/wood_works_2.tscn",
}
## Distancias de salida antes de la caja del giro.
const RUN_UPS := [300, 450, 700, 1000]
const REAL_TICKS := 500

var _scene: Node2D = null
## Con "probar" al final, imita desde fuera del motor las tres correcciones
## propuestas en docs/giros-360.md, para ver qué recorridos cambian.
var _try := false
var _last_mode := 0
var _was_air := false


func _before(p: Player) -> Dictionary:
	var b := {"x": p.x_sub, "y": p.y_sub, "a": p.ground_angle, "g": p.gsp,
			"grounded": p.grounded, "rolling": p.rolling, "landed": p.grounded and _was_air}
	_was_air = not p.grounded
	if not _try or not p.grounded:
		return b
	# Diagonal exacta: se queda en el modo del tick anterior.
	if p.ground_angle & 0x3F == 0x20 and PlayerTerrain.round_quadrant(p.ground_angle) != _last_mode:
		for d: int in [1, -1]:
			if PlayerTerrain.round_quadrant((p.ground_angle + d) & 0xFF) == _last_mode:
				p.ground_angle = (p.ground_angle + d) & 0xFF
				break
	_last_mode = PlayerTerrain.round_quadrant(p.ground_angle)
	return b


func _after(p: Player, b: Dictionary) -> void:
	if not _try or not b.grounded:
		return
	# Un objeto lo hace bola en una pared (el piloto nunca pulsa abajo): el
	# centro va hacia el suelo, no hacia abajo.
	if p.rolling and not b.rolling:
		var mode := PlayerTerrain.round_quadrant(p.ground_angle)
		var shift := p.roll_y_shift() << C.SUBPIXEL_SHIFT
		if mode == C.ANGLE_RIGHT_ANGLE:
			p.x_sub -= shift
			p.y_sub -= shift
		elif mode == C.ANGLE_QUADRANT_MASK:
			p.x_sub += shift
			p.y_sub -= shift
	# Parada en seco (el sensor de empuje toma la cuesta por un muro), o primer
	# tick tras aterrizar (el paso entero cruza una banda fina por debajo): el
	# mismo tick en pasos de 2 px, si sube sin hundirse ni saltar más de 5 px de
	# golpe.
	var stopped_dead: bool = p.gsp == 0
	if p.grounded and absi(b.g) >= GRIP and (stopped_dead or b.landed):
		var engine := [p.x_sub, p.y_sub, p.ground_angle, p.gsp, p.xsp, p.ysp, p.pushing]
		p.x_sub = b.x
		p.y_sub = b.y
		p.ground_angle = b.a
		p.gsp = b.g
		var steps := ceili(float(absi(b.g)) / C.TRACK_FINE_STEP_SUB)
		for i in steps:
			PlayerGround.traction(p)
			p.x_sub += p.xsp / steps
			p.y_sub += p.ysp / steps
			var y0 := p.pixel_y()
			if PlayerTerrain.angle_pos(p) or not p.grounded or absi(p.pixel_y() - y0) > 5:
				p.x_sub = engine[0]
				p.y_sub = engine[1]
				p.ground_angle = engine[2]
				p.gsp = engine[3]
				p.xsp = engine[4]
				p.ysp = engine[5]
				p.pushing = engine[6]
				p.grounded = true
				return
		p.pushing = false


func _restore(s: Dictionary, dir: int, gsp: int, rolling: bool) -> Player:
	_was_air = false
	_last_mode = PlayerTerrain.round_quadrant(s.a)
	return super(s, dir, gsp, rolling)


func _advance(p: Player, method: String) -> void:
	var b := _before(p)
	super(p, method)
	_after(p, b)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_t0 = Time.get_ticks_msec()
	_try = a[a.size() - 1] == "probar"
	var site: Array = SITES[a[1]]
	_load(site[0])
	var box := _box_of(site[1], site[2])
	print("SITIO ", a[1], " caja ", box)
	match a[0]:
		"medidos":
			_print_switchers(box)
			_measured(box)
		"real":
			_real(site[0], box, _measured(box, false))
		"traza":
			_open_scene(site[0])
			_print_trace(box, a)
		"mapa":
			_save_map(site[0], Rect2i(int(a[2]), int(a[3]), int(a[4]), int(a[5])), a[6])
	_close_scene()
	quit()


func _box_of(x: int, y: int) -> Rect2i:
	for box in _loops():
		if box.grow(MARGIN).has_point(Vector2i(x, y)):
			return box
	push_error("sin giro en %d,%d" % [x, y])
	return Rect2i(x - 96, y - 96, 192, 192)


func _print_switchers(box: Rect2i) -> void:
	for i in _map.switcher_count():
		var r := _map.switcher_rects[i]
		if r.intersects(box.grow(400)):
			print("CAMBIADOR ", r, " tipo ", LevelCollisionMap.SwitcherKind.keys()[_map.switcher_kinds[i]])


## Los mismos recorridos que comparar_giros en este giro, solo los que hoy fallan.
func _measured(box: Rect2i, verbose := true) -> Array:
	var tries := []
	for d: int in [96, 240]:
		tries.append([box.position.x - d, [1]])
		tries.append([box.end.x + d, [-1]])
	tries.append([box.position.x + box.size.x / 2, [1, -1]])
	var seen := {}
	var failures := []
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
							var res := _ride(s, "n", dir, gsp, rolling, box)
							if not res["in"]:
								continue
							runs += 1
							if res.k == "" or res.k in EXCUSED:
								continue
							var f := {"sx": s.x >> 8, "sy": s.y >> 8, "l": s.l, "dir": dir,
									"v": gsp >> 8, "r": int(rolling)}
							f.merge(res)
							failures.append(f)
				_free_start(s)
	print("MEDIDOS recorridos ", runs, " fallos ", failures.size())
	if verbose:
		for f: Dictionary in failures:
			print("FALLO salida %d,%d capa %s dir %d v %d rueda %d: %s en %d,%d g %d a %d t %d" % [
					f.sx, f.sy, "AB"[f.l], f.dir, f.v, f.r, f.k, f.x, f.y, f.g, f.a, f.t])
	return failures


# --- Nivel completo -------------------------------------------------------------

func _close_scene() -> void:
	if _scene != null:
		_scene.free()
		_scene = null
	if _level != null and not _level.is_inside_tree() and _level.get_parent() == null:
		_level.free()
	_level = null


## Los puntos pendientes guardan al jugador: se vacían antes de liberarlo.
func _free_start(s: Dictionary) -> void:
	_level.pending_scores.clear()
	super(s)


## Escena nueva del acto, con sus objetos y sin dibujo; el jugador es el piloto.
func _open_scene(act: String) -> void:
	_close_scene()
	_scene = load(SCENES[act]).instantiate()
	_pilot.dir = 0
	_scene.setup(Vector2i(426, 240), false, _pilot)
	_level = _scene.level
	_map = _level.collision_map
	_level.remove_player(_scene.player)
	_scene.player.free()


## Como _settle, pero vale estar de pie sobre un objeto o en una cuesta: es una
## salida normal del nivel.
func _stand(x: int, y: int, layer: int) -> Dictionary:
	_pilot.dir = 0
	var p := _level.add_player(_pilot, x, y - 26)
	p.invincible = true
	p.collision_layer_index = layer
	_level.camera.set_target(p)
	_level.camera.reset_to_target()
	for i in 30:
		_level.tick()
		if p.grounded and p.gsp == 0:
			if _gap(p.ground_angle, 0) >= 0x30:
				break
			return {"p": p, "x": p.x_sub, "y": p.y_sub, "a": p.ground_angle,
					"l": p.collision_layer_index, "s": p._switcher_inside.duplicate()}
	_level.pending_scores.clear()
	_level.remove_player(p)
	p.free()
	return {}


## Llega corriendo desde (x, y) y devuelve el recorrido visto en el nivel.
func _approach(x: int, y: int, layer: int, dir: int, gsp: int, rolling: bool, box: Rect2i) -> Dictionary:
	var s := _stand(x, y, layer)
	if s.is_empty():
		return {}
	var p := _restore(s, dir, gsp, rolling)
	var zone := box.grow(MARGIN)
	var res := {"k": "", "in": false, "path": []}
	for i in REAL_TICKS:
		var from := Vector2i(p.x_sub, p.y_sub)
		var gsp0 := p.gsp
		var angle0 := p.ground_angle
		var layer0 := p.collision_layer_index
		var was_grounded := p.grounded
		var b := _before(p)
		_level.tick()
		_after(p, b)
		var at := Vector2i(from.x >> 8, from.y >> 8)
		var inside := zone.has_point(at)
		if inside:
			res.path.append([at, layer0, signi(gsp0), angle0])
			if mini(_gap(angle0, 0), _gap(angle0, 128)) >= STEEP:
				res["in"] = true
		elif res["in"] and not box.grow(200).has_point(at):
			break
		# En el aire no se juzga: se sigue hasta que aterrice.
		if not was_grounded or p.dead or p.hurt:
			if p.dead or p.hurt:
				break
			continue
		var kind := _judge(p, from, gsp0)
		if kind == "":
			continue
		if kind != "fin" and kind != "atraviesa":
			kind = _excuse(p, kind, from, gsp0, angle0)
		if kind == "fin":
			if absi(p.gsp) < 0x80 and p.grounded:
				break
			continue
		if not kind in EXCUSED and inside:
			res.merge({"k": kind, "x": at.x, "y": at.y, "g": gsp0, "a": angle0, "t": i,
					"l": layer0, "obj": p.on_object}, true)
			break
		if kind in EXCUSED and p.grounded:
			break
	_free_start(s)
	return res


func _real(act: String, box: Rect2i, measured: Array) -> void:
	var dirs := {}
	for f: Dictionary in measured:
		dirs[f.dir] = true
	_open_scene(act)
	var starts := []
	var seen := {}
	for dir: int in dirs:
		for d: int in RUN_UPS:
			var x := box.position.x - d if dir > 0 else box.end.x + d
			for y in _surfaces(x, box.position.y - 200, box.end.y + 300):
				for layer in 2:
					var s := _stand(x, y, layer)
					if s.is_empty():
						continue
					var key := "%d,%d,%d,%d" % [s.x >> 8, s.y >> 8, s.l, dir]
					if not seen.has(key):
						seen[key] = true
						starts.append([x, y, layer, dir])
					_free_start(s)
	# placed: se pasa por el punto; reached: además, con el ángulo medido.
	var placed := {}
	var reached := {}
	var total := 0
	var entered := 0
	var failed := 0
	for st: Array in starts:
		if Time.get_ticks_msec() - _t0 > BUDGET_MS * 4:
			print("INCOMPLETO en ", st)
			break
		# Escena nueva por salida: los objetos rotos o caídos no pasan a la siguiente.
		_open_scene(act)
		var count := [0, 0, 0]
		for rolling: bool in [false, true]:
			for gsp: int in SPEEDS:
				var res := _approach(st[0], st[1], st[2], st[3], gsp, rolling, box)
				if res.is_empty():
					continue
				count[0] += 1
				count[1] += int(res["in"])
				for i in measured.size():
					var f: Dictionary = measured[i]
					for q: Array in res.path:
						if q[1] == f.l and q[2] == f.dir and absi(q[0].x - f.x) <= 16 and absi(q[0].y - f.y) <= 8:
							placed[i] = true
							if _gap(q[3], f.a) <= 0x10:
								reached[i] = true
								break
				if res.k != "":
					count[2] += 1
					print("REAL salida %d,%d capa %s dir %d v %d rueda %d: %s en %d,%d capa %s g %d a %d t %d objeto %s" % [
							st[0], st[1], "AB"[st[2]], st[3], gsp >> 8, int(rolling), res.k,
							res.x, res.y, "AB"[res.l], res.g, res.a, res.t, res.obj])
		total += count[0]
		entered += count[1]
		failed += count[2]
		print("SALIDA %d,%d capa %s dir %d: %d llegadas, %d entran, %d fallan" % [
				st[0], st[1], "AB"[st[2]], st[3], count[0], count[1], count[2]])
	var points := {}
	for i in measured.size():
		var f: Dictionary = measured[i]
		var key := "%d,%d capa %s dir %d" % [f.x, f.y, "AB"[f.l], f.dir]
		var n: Array = points.get_or_add(key, [0, 0])
		n[0] += 1
		n[1] += int(reached.has(i))
	for key: String in points:
		print("PUNTO ", key, ": medidos ", points[key][0], " alcanzados ", points[key][1])
	print("TOTAL llegadas ", total, " entran ", entered, " fallan ", failed,
			" medidos ", measured.size(), " en el punto ", placed.size(),
			" alcanzados ", reached.size())


func _save_map(act: String, rect: Rect2i, path: String) -> void:
	var layout: String = ACTS[act].replace("/collision/", "/layout/")
	var img: Image = load(get_script().resource_path.get_base_dir().path_join("dibujo.gd")) \
			.new(layout).compose(rect)
	for y in rect.size.y:
		for x in rect.size.x:
			var at := rect.position + Vector2i(x, y)
			var c := img.get_pixel(x, y)
			for layer in 2:
				var t := _map.get_cell_at(layer, at.x, at.y)
				if t == null:
					continue
				var h := t.heights[at.x & 15]
				if (h > 0 and (at.y & 15) >= 16 - h) or (h < 0 and (at.y & 15) < -h):
					c = c.blend(Color(1, 0, 0, 0.45) if layer == 0 else Color(0, 0.4, 1, 0.45))
			# Rejilla cada 64 px para leer coordenadas.
			if at.x % 64 == 0 or at.y % 64 == 0:
				c = c.blend(Color(1, 1, 1, 0.35))
			img.set_pixel(x, y, c)
	img.resize(rect.size.x * 2, rect.size.y * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(path)


## Los dos sensores de AnglePos en la posición a la que lleva el paso entero.
func _print_sensors(p: Player) -> void:
	var at := Vector2i((p.x_sub + p.xsp) >> 8, (p.y_sub + p.ysp) >> 8)
	var mode := PlayerTerrain.round_quadrant(p.ground_angle)
	var w := p.width_radius
	var h := p.height_radius
	var slots := p._angle_slots.duplicate()
	var out := ""
	for side: int in [0, 1]:
		var s := w if side == 0 else -w
		var q: Vector2i
		var d: int
		match mode:
			0xC0:
				q = at + Vector2i(h, -s)
				d = p._sensors.sense_right_wall(p.collision_map, p.collision_layer_index, q.x, q.y, side, true, slots)
			0x80:
				q = at + Vector2i(s, -h)
				d = p._sensors.sense_ceiling(p.collision_map, p.collision_layer_index, q.x, q.y, side, true, slots)
			0x40:
				q = at + Vector2i(-h, -s)
				d = p._sensors.sense_left_wall(p.collision_map, p.collision_layer_index, q.x, q.y, side, true, slots)
			_:
				q = at + Vector2i(s, h)
				d = p._sensors.sense_floor(p.collision_map, p.collision_layer_index, q.x, q.y, side, true, slots)
		out += " [%d,%d d %d a %d]" % [q.x, q.y, d, slots[side]]
	print("  sondas modo %d en %d,%d:%s" % [mode, at.x, at.y, out])


## El tick siguiente repartido en pasos de px píxeles, con AnglePos en cada uno.
func _print_steps(p: Player, px: int) -> void:
	for i in ceili(float(absi(p.gsp)) / (px << 8)):
		PlayerGround.traction(p)
		p.x_sub += p.xsp * (px << 8) / absi(p.gsp)
		p.y_sub += p.ysp * (px << 8) / absi(p.gsp)
		var sunk := PlayerTerrain.angle_pos(p)
		print("paso %d: %d,%d a %d suelo %d hundido %s centro en solido %s" % [i, p.pixel_x(),
				p.pixel_y(), p.ground_angle, int(p.grounded), sunk, PlayerTerrain.center_in_solid(p)])
		if not p.grounded:
			return


func _print_trace(box: Rect2i, a: PackedStringArray) -> void:
	var s := _stand(int(a[2]), int(a[3]), int(a[4]))
	if s.is_empty():
		print("sin salida")
		return
	var p := _restore(s, int(a[5]), int(a[6]) << 8, int(a[7]) == 1)
	var from_tick := int(a[8]) if a.size() > 8 else 0
	var to_tick := int(a[9]) if a.size() > 9 else REAL_TICKS
	for i in to_tick:
		var from := Vector2i(p.pixel_x(), p.pixel_y())
		if i == from_tick and a.size() > 10:
			_print_steps(p, int(a[10]))
			return
		if i >= from_tick and p.grounded:
			_print_sensors(p)
		_level.tick()
		if i >= from_tick:
			print("t %d de %d,%d a %d,%d g %d v %d,%d a %d capa %s suelo %d objeto %s radios %d,%d" % [
					i, from.x, from.y, p.pixel_x(), p.pixel_y(), p.gsp, p.xsp, p.ysp,
					p.ground_angle, "AB"[p.collision_layer_index], int(p.grounded), p.on_object,
					p.width_radius, p.height_radius])
