extends "huellas.gd"
## Caídas rápidas hacia celdas empinadas (semilla fija por parte): aterriza y
## sigue 14 ticks. Cubre lo que huellas.gd no mide: llegar al suelo desde el aire.
## Uso (godot --headless --path port --script <ruta>/tools/giros/caidas.gd -- ...):
##   caidas <acto> <parte> <partes> <carpeta>/caidas_<lo que sea>.jsonl
## Cada línea: [acto, intento, x, y, capa, dir, vx, rodando, huella, resultado,
## x, y, gsp, ángulo, ticks desde que aterriza].

const FALLS_PER_PART := 2500
const MAX_TRIES := 6000
const FALL_TICKS := 40
const TICKS_AFTER_LANDING := 14


func _run_floor(act: String, part: int, _parts: int, out: FileAccess) -> void:
	var cells := _steep_cells()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + part
	var p := _level.add_player(_pilot, 400, 200)
	p.invincible = true
	var falls := 0
	var landed := 0
	for attempt in MAX_TRIES:
		if falls >= FALLS_PER_PART or cells[0].is_empty():
			break
		var layer := rng.randi_range(0, 1)
		if cells[layer].is_empty():
			continue
		var c: Vector2i = cells[layer][rng.randi_range(0, cells[layer].size() - 1)]
		var dir := 1 if rng.randf() < 0.5 else -1
		var rolling := rng.randf() < 0.5
		var vx := rng.randi_range(0x200, 0x1000)
		var vy := rng.randi_range(0, 0xA00)
		# Ticks de vuelo antes de llegar a la celda.
		var back := rng.randi_range(3, 9)
		var x := c.x * 16 + rng.randi_range(0, 15) - dir * (vx * back >> 8)
		var y := c.y * 16 - 12 - (vy * back >> 8)
		if x < 60 or y < 60 or x > _map.width_px - 60:
			continue
		p.collision_layer_index = layer
		p.set_pixel_position(x, y)
		if [-18, -9, 0, 9, 18].any(func(o: int) -> bool: return PlayerTerrain.solid_at(p, x, y + o)):
			continue
		falls += 1
		_throw(p, Vector2i(x, y), layer, dir, vx, vy, rolling)
		var fall := _follow_fall(p)
		if fall[1][0] != "":
			landed += 1
		var line := [act, "c%d" % attempt, x, y, layer, dir, vx, int(rolling), str(fall[0])]
		out.store_line(JSON.stringify(line + fall[1]))
	print("COMPLETO caidas ", act, " ", part, " n ", falls, " aterrizan ", landed,
			" ms ", Time.get_ticks_msec() - _t0)


## Celdas empinadas que no son de pared exacta, por capa.
func _steep_cells() -> Array:
	var cells := [[], []]
	for layer in 2:
		for cy in range(6, _map.height_cells - 4):
			for cx in range(12, _map.width_cells - 12):
				var t := _map.get_cell(layer, cx, cy)
				if t != null and not t.angle in [255, 64, 192] and PlayerSurface.is_steep(t.angle):
					cells[layer].append(Vector2i(cx, cy))
	return cells


func _throw(p: Player, at: Vector2i, layer: int, dir: int, vx: int, vy: int, rolling: bool) -> void:
	_restore({"p": p, "x": at.x << 8, "y": at.y << 8, "a": 0, "l": layer, "s": p._switcher_inside},
			dir, vx, rolling)
	p.dead = false
	p.hurt = false
	p.control_locked = false
	p.grounded = false
	p.ysp = vy
	p.x_sub = at.x << 8
	p.y_sub = at.y << 8


## [huella, [resultado, x, y, gsp, ángulo, ticks]]; resultado "" si no aterriza.
func _follow_fall(p: Player) -> Array:
	var trail := 17
	var land := -1
	var res := ["", 0, 0, 0, 0, 0]
	for i in FALL_TICKS:
		var from := Vector2i(p.x_sub, p.y_sub)
		var gsp0 := p.gsp
		var angle0 := p.ground_angle
		p.step()
		if p.dead:
			break
		trail = hash([trail, p.x_sub, p.y_sub, p.gsp, p.ground_angle, p.grounded])
		if land < 0:
			if p.grounded:
				land = i
				res = ["aterriza", p.pixel_x(), p.pixel_y(), p.gsp, p.ground_angle, 0]
			continue
		if i > land + TICKS_AFTER_LANDING:
			res[0] = "corre"
			break
		var kind := _judge(p, from, gsp0)
		if kind == "":
			continue
		if kind != "fin" and kind != "atraviesa":
			kind = _excuse(p, kind, from, gsp0, angle0)
		res = [kind, from.x >> 8, from.y >> 8, gsp0, angle0, i - land]
		break
	return [trail, res]
