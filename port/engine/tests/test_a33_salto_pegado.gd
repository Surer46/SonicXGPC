extends RefCounted
## A33: saltar estando pegado a una pared (docs/DECISIONES.md, A33). Los valores
## esperados salen de la geometría de los mapas y de las reglas de Sonic 2 (techo
## a menos de 6 px; sensores C/D a x ± 9 y E/F a x ± 10), no del motor.

const H := preload("res://engine/tests/helpers.gd")
const ACT1 := "res://assets/final_fall/collision/act1.json"
## Ticks empujando la pared antes de pulsar salto.
const PUSH_TICKS := 90
## Ticks con el salto sostenido que se observan.
const HELD_TICKS := 20
## Lugar de la captura: [x de partida, y de reposo, x pegado a la pared].
const CAPTURE := [1575, 2207, 1554]


## Suelo plano (superficie y = 160) con un escalón de height_px (múltiplo de 16)
## a un lado: side 1 = sólido desde x = 128; side -1 = sólido hasta x = 63.
static func _step_map(side: int, height_px: int) -> LevelCollisionMap:
	var m := H.flat_floor_map()
	var full := m.add_tile(TileCollision.make_full())
	var rows := height_px / 16
	if side > 0:
		m.fill_rect(8, 10 - rows, 8, rows, full)
	else:
		m.fill_rect(0, 10 - rows, 4, rows, full)
	return m


## Anda contra la pared del lado side durante push_ticks y pulsa salto; hold_dir
## mantiene la dirección durante el salto. Devuelve las medidas del momento del
## salto y de los HELD_TICKS siguientes.
static func _push_and_jump(m: LevelCollisionMap, start: Vector2i, side: int, push_ticks := PUSH_TICKS, hold_dir := true) -> Dictionary:
	var l := side < 0
	var r := side > 0
	var src := ReplayInput.new().add(InputState.make(l, r), push_ticks)
	src.add(InputState.make(l and hold_dir, r and hold_dir, false, false, true, true), 1)
	src.add(InputState.make(l and hold_dir, r and hold_dir, false, false, false, true), HELD_TICKS - 1)
	var p := H.make_player(m, src)
	p.use_map_switchers = false
	p.set_pixel_position(start.x, start.y)
	for t in push_ticks:
		p.step()
	var x := p.pixel_x()
	var y := p.pixel_y()
	var out := {
		"x": x, "y": y, "pushing": p.pushing, "grounded": p.grounded,
		"room": PlayerTerrain.calc_room_over_head(p,(p.ground_angle + 0x80) & 0xFF),
		"sensors": "A/B x=%d,%d y=%d; C/D x=%d,%d y=%d; E/F x=%d,%d y=%d" % [
			x - p.width_radius, x + p.width_radius, y + p.height_radius,
			x - p.width_radius, x + p.width_radius, y - p.height_radius,
			x - 10, x + 10, y + 8],
	}
	var feet := y + p.height_radius
	var rise := 0
	var stuck := false
	var trace: Array = []
	for t in HELD_TICKS:
		p.step()
		rise = maxi(rise, feet - (p.pixel_y() + p.height_radius))
		stuck = stuck or p.character.wall_jump.stuck
		if t < 3:
			trace.append("(%d,%d g=%s stuck=%s ysp=%d)" % [p.pixel_x(), p.pixel_y(), p.grounded, p.character.wall_jump.stuck, p.ysp])
	out["rise"] = rise
	out["stuck"] = stuck
	out["trace"] = " ".join(trace)
	p.free()
	return out


static func _report(name: String, r: Dictionary) -> void:
	print("       A33 %s: pegado en (%d, %d) pushing=%s; CalcRoomOverHead=%d; %s; sube %d px, pegado a la pared=%s; ticks 1-3: %s" % [
		name, r["x"], r["y"], r["pushing"], r["room"], r["sensors"], r["rise"], r["stuck"], r["trace"]])


# 1. Estado al pulsar salto junto a un escalón: de pie, empujando, con sitio
# encima. La x sale de la geometría: sensor E/F a 10 px y pared en el píxel
# siguiente (128 - 11 = 117; 63 + 11 = 74).
func test_pegado_a_escalon_hay_sitio_encima() -> Variant:
	var bad: Array = []
	for c: Array in [[1, 117], [-1, 74]]:
		for h: int in [16, 32, 48]:
			var side: int = c[0]
			var r := _push_and_jump(_step_map(side, h), Vector2i(96, 140), side)
			_report("escalón %d px, lado %d" % [h, side], r)
			if r["x"] != c[1] or r["y"] != 140 or not r["grounded"] or r["room"] < 6:
				bad.append("lado %d alto %d: (%d, %d) grounded=%s room=%d" % [side, h, r["x"], r["y"], r["grounded"], r["room"]])
	var m := LevelCollisionMap.load_json(ACT1)
	var cap := _push_and_jump(m, Vector2i(CAPTURE[0], CAPTURE[1]), -1)
	_report("captura (acto 1)", cap)
	if cap["x"] != CAPTURE[2] or cap["y"] != CAPTURE[1] or not cap["grounded"] or cap["room"] < 6:
		bad.append("captura: (%d, %d) grounded=%s room=%d" % [cap["x"], cap["y"], cap["grounded"], cap["room"]])
	return true if bad.is_empty() else str(bad)


# a) Sube por encima del escalón sin pegarse, a los dos lados, con y sin la
# dirección pulsada. Se barren 16 ticks de empuje seguidos porque el empuje
# alterna entre avanzar y retroceder (el retroceso deja xsp hacia fuera).
func test_a_salta_pegado_a_un_escalon() -> Variant:
	var bad: Array = []
	for side: int in [1, -1]:
		for h: int in [16, 32, 48]:
			for hold: bool in [true, false]:
				for n in range(PUSH_TICKS, PUSH_TICKS + 16):
					var r := _push_and_jump(_step_map(side, h), Vector2i(96, 140), side, n, hold)
					if r["rise"] <= h or r["stuck"]:
						bad.append("lado %d alto %d dir=%s ticks=%d: sube %d, pegado=%s" % [side, h, hold, n, r["rise"], r["stuck"]])
	return true if bad.is_empty() else "%d casos, el primero: %s" % [bad.size(), bad[0]]


## Escalón de 16 px y, en la fila y 112..127, un techo que baja `depth` px.
static func _ceiling_map(side: int, depth: int) -> LevelCollisionMap:
	var m := _step_map(side, 16)
	var t := TileCollision.new()
	for i in 16:
		t.heights[i] = -depth
		t.widths[i] = 16 if i < depth else 0
	t.angle = 0x80
	m.fill_rect(0, 7, 16, 1, m.add_tile(t))
	return m


# b) La regla de Sonic 2 se mantiene. Cabeza en y = 140 - 19 = 121: un techo que
# acaba en y = 115 deja 5 px (no salta); en y = 114, 6 px (salta).
func test_b_techo_a_menos_de_6_px_no_salta() -> Variant:
	var bad: Array = []
	for side: int in [1, -1]:
		var low := _push_and_jump(_ceiling_map(side, 4), Vector2i(96, 140), side)
		if low["room"] != 5 or low["rise"] != 0:
			bad.append("lado %d, 5 px: room=%d sube %d" % [side, low["room"], low["rise"]])
		var ok := _push_and_jump(_ceiling_map(side, 3), Vector2i(96, 140), side)
		if ok["room"] != 6 or ok["rise"] <= 0 or ok["stuck"]:
			bad.append("lado %d, 6 px: room=%d sube %d pegado=%s" % [side, ok["room"], ok["rise"], ok["stuck"]])
	return true if bad.is_empty() else str(bad)


## Pared de 160 px (sin escalón que superar) al lado side.
static func _tall_map(side: int) -> LevelCollisionMap:
	return _step_map(side, 160)


# c) Pegado a una pared alta el salto es el normal: con el botón sostenido sube
# más de 80 px en 20 ticks (6,5 px/tick menos la gravedad) y no se pega.
func test_c_salta_pegado_a_una_pared_alta() -> Variant:
	var bad: Array = []
	for side: int in [1, -1]:
		var r := _push_and_jump(_tall_map(side), Vector2i(96, 140), side)
		if r["rise"] <= 80 or r["stuck"]:
			bad.append("lado %d: sube %d, pegado=%s" % [side, r["rise"], r["stuck"]])
	return true if bad.is_empty() else str(bad)


# d) Lugar de la captura: salta y acaba de pie en la repisa de arriba (superficie
# y = 2191: centro en 2191 - 20 = 2171), a la izquierda de la pared (x 1543).
func test_d_lugar_de_la_captura() -> Variant:
	var src := ReplayInput.new().add(InputState.make(true, false), PUSH_TICKS)
	src.add(InputState.make(true, false, false, false, true, true), 1)
	src.add(InputState.make(true, false, false, false, false, true), 29)
	src.add(InputState.make(), 90)
	var p := H.make_player(LevelCollisionMap.load_json(ACT1), src)
	p.use_map_switchers = false
	p.set_pixel_position(CAPTURE[0], CAPTURE[1])
	var landed := Vector2i.ZERO
	for t in PUSH_TICKS + 120:
		p.step()
		if t > PUSH_TICKS and p.grounded:
			landed = Vector2i(p.pixel_x(), p.pixel_y())
			break
	p.free()
	return true if landed.y == 2171 and landed.x < 1543 else "aterriza en %s" % str(landed)


# El salto de pared sigue: tras soltar y volver a pulsar en el aire, junto a la
# misma pared, se pega.
func test_pulsar_de_nuevo_en_el_aire_se_pega() -> Variant:
	var bad: Array = []
	for side: int in [1, -1]:
		var src := ReplayInput.new().add(InputState.make(side < 0, side > 0), PUSH_TICKS)
		src.add(InputState.make(false, false, false, false, true, true), 1)
		src.add(InputState.make(false, false, false, false, false, true), 5)
		src.add(InputState.make(), 1)
		src.add(InputState.make(false, false, false, false, true, true), 1)
		var p := H.make_player(_tall_map(side), src)
		p.set_pixel_position(96, 140)
		var early := false
		for t in PUSH_TICKS + 7:
			p.step()
			early = early or p.character.wall_jump.stuck
		# La dirección va suelta: se acerca a la pared para el segundo toque.
		p.set_pixel_x_keep_sub(117 if side > 0 else 74)
		p.step()
		if early or not p.character.wall_jump.stuck or p.character.wall_jump.side != side:
			bad.append("lado %d: antes=%s, al volver a pulsar pegado=%s lado=%d" % [side, early, p.character.wall_jump.stuck, p.character.wall_jump.side])
		p.free()
	return true if bad.is_empty() else str(bad)
