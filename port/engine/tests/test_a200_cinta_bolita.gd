extends RefCounted
## A200: en todas las cintas a cuadros Sonic va hecho bolita (decisión de Zuy).
## Escena real de Final Fall 2; los topes salen de las máscaras del nivel.

const SCENE := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const SCREEN := Vector2i(427, 240)
## Salida del peel-out (0x0C00) y del spindash al máximo (0x800 + 8 * 0x80).
const DASH := 12 * 256


func _scene(x: int, y: int, gsp: int, rolling := false) -> Node2D:
	var input := ReplayInput.new().add(InputState.make(gsp < 0, gsp > 0), 300)
	var sc: Node2D = SCENE.instantiate()
	sc.setup(SCREEN, false, input)
	var p: Player = sc.player
	p.set_pixel_position(x, y)
	p.grounded = true
	p.gsp = gsp
	p.facing_left = gsp < 0
	if rolling:
		PlayerRoll.start_rolling(p)
	sc.level.camera.reset_to_target()
	return sc


func _ramp(sc: Node2D, id: int) -> CorkscrewRamp:
	for r: CorkscrewRamp in sc.level.ramps:
		if r.id == id:
			return r
	return null


## Recorre hasta `ticks` y devuelve las piezas pisadas, los ticks sin rodar, la
## cima alcanzada y el estado en el primer tick sin rampa tras la última.
func _ride(sc: Node2D, ticks: int) -> Dictionary:
	var p: Player = sc.player
	var out := {"ids": [], "unrolled": [], "min_y": 1 << 30, "exit": {}}
	for t in ticks:
		sc.level.tick()
		if p.ramp != null:
			out["min_y"] = mini(out["min_y"], p.pixel_y())
			if not p.rolling:
				out["unrolled"].append(t)
			if out["ids"].is_empty() or out["ids"].back() != p.ramp.id:
				out["ids"].append(p.ramp.id)
		elif not out["ids"].is_empty():
			out["exit"] = {"x": p.pixel_x(), "y": p.pixel_y(), "grounded": p.grounded,
				"ysp": p.ysp}
			break
	return out


## Tope (menor y) de la máscara de la pieza.
func _top(sc: Node2D, id: int) -> int:
	var top := 1 << 30
	for y in _ramp(sc, id).ys:
		top = mini(top, y)
	return top


# a) Subiendo 'Active 71' en espejo, de derecha a izquierda desde la media
# tubería: con la velocidad del peel-out (de pie) y con la del spindash (ya
# rodando), Sonic rueda en todos los ticks y sale por arriba.
func test_espejo_subiendo_rueda() -> Variant:
	var bad: Array = []
	for rolling: bool in [false, true]:
		var sc := _scene(11240, 1630, -DASH, rolling)
		var top := _top(sc, 207)
		var r := _ride(sc, 200)
		sc.free()
		var e: Dictionary = r["exit"]
		var name := "spindash" if rolling else "peel-out"
		if r["ids"] != [207]:
			bad.append("%s: piezas %s" % [name, str(r["ids"])])
		elif not r["unrolled"].is_empty():
			bad.append("%s: sin rodar en %s" % [name, str(r["unrolled"])])
		elif e.is_empty() or e["grounded"] or e["y"] > top + 2 or r["min_y"] > top + 2:
			bad.append("%s: sale %s, cima %d, tope %d" % [name, str(e), r["min_y"], top])
	return true if bad.is_empty() else str(bad)


# a) Subiendo 'Active 71' a 8 px/tick: no llega a la cima (se suelta por lento),
# pero rueda en todos los ticks mientras está en la cinta.
func test_espejo_a_8px_rueda_sin_llegar_a_la_cima() -> Variant:
	var sc := _scene(11240, 1630, -8 * 256)
	var top := _top(sc, 207)
	var r := _ride(sc, 200)
	sc.free()
	if r["ids"] != [207]:
		return "piezas %s" % str(r["ids"])
	if not r["unrolled"].is_empty():
		return "sin rodar en %s" % str(r["unrolled"])
	if r["min_y"] <= top + 2:
		return "llegó a la cima: %d, tope %d" % [r["min_y"], top]
	return true


# a) Subiendo 'Active 23' de izquierda a derecha a 8 px/tick (la 14 aún no la
# acepta): rueda todo el recorrido y sale por arriba, en el aire.
func test_active_23_derecha_rueda_y_sale_por_arriba() -> Variant:
	var sc := _scene(9950, 1636, 8 * 256)
	var r := _ride(sc, 200)
	sc.free()
	var e: Dictionary = r["exit"]
	if r["ids"] != [205]:
		return "piezas %s" % str(r["ids"])
	if not r["unrolled"].is_empty():
		return "sin rodar en %s" % str(r["unrolled"])
	if e.is_empty() or e["grounded"] or e["y"] > 1500 or e["ysp"] >= 0:
		return "sale %s" % str(e)
	return true


# Encadenar piezas también deja a Sonic rodando, en next y en prev.
func test_encadenado_next_y_prev_fuerza_bola() -> Variant:
	var bad: Array = []
	for c: Array in [[205, -1, "next"], [207, -6000, "prev"]]:
		var sc := _scene(0, 0, DASH)
		var p: Player = sc.player
		var ramp := _ramp(sc, c[0])
		p.ramp = ramp
		p.ramp_pos = ramp.length() if c[1] == -1 else c[1]
		p.grounded = true
		PlayerRamps.ramp_place(p)
		sc.level.tick()
		var got := [p.ramp.id if p.ramp != null else -1, p.rolling]
		sc.free()
		if got != [164, true]:
			bad.append("%s desde %d: %s" % [c[2], c[0], str(got)])
	return true if bad.is_empty() else str(bad)
