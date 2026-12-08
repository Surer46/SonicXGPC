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


## Anda contra la pared del lado side y pulsa salto sin soltar la dirección.
## Devuelve las medidas del momento del salto y de los HELD_TICKS siguientes.
static func _push_and_jump(m: LevelCollisionMap, start: Vector2i, side: int) -> Dictionary:
	var l := side < 0
	var r := side > 0
	var src := ReplayInput.new().add(InputState.make(l, r), PUSH_TICKS)
	src.add(InputState.make(l, r, false, false, true, true), 1)
	src.add(InputState.make(l, r, false, false, false, true), HELD_TICKS - 1)
	var p := H.make_player(m, src)
	p.use_map_switchers = false
	p.set_pixel_position(start.x, start.y)
	for t in PUSH_TICKS:
		p.step()
	var x := p.pixel_x()
	var y := p.pixel_y()
	var out := {
		"x": x, "y": y, "pushing": p.pushing, "grounded": p.grounded,
		"room": p._calc_room_over_head((p.ground_angle + 0x80) & 0xFF),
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
		stuck = stuck or p.wall_stuck
		if t < 3:
			trace.append("(%d,%d g=%s stuck=%s ysp=%d)" % [p.pixel_x(), p.pixel_y(), p.grounded, p.wall_stuck, p.ysp])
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
