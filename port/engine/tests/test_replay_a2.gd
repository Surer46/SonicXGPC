extends RefCounted
## Replay determinista del bloque A2: caminar, salto corto, aterrizar en una
## rampa de 45° (0xE0), subir a una meseta y empujar una pared. El hash fija el
## estado de los 200 frames: si cambia, cambió la física (o el redondeo de una
## versión nueva de Godot, regla 8b). Es un candado de regresión, no un cálculo
## a mano: los eventos sí se comprueban con valores a mano.

const H := preload("res://engine/tests/helpers.gd")
const M := 1000000007


static func _map() -> LevelCollisionMap:
	# Suelo plano (filas 10..15, superficie 160); rampa 0xE0 en cx 11..14
	# (T(x) = 335 - x, de 159 en x = 176 a 96 en x = 239); meseta cx >= 15,
	# filas 6..9 (superficie 96); pared en cx = 24, filas 0..5 (cara en x = 384).
	var m := LevelCollisionMap.create(32, 16)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 10, 32, 6, full)
	H.add_ramp_45(m, 11, 14)
	m.fill_rect(15, 6, 17, 4, full)
	m.fill_rect(24, 0, 1, 6, full)
	return m


static func _input() -> ReplayInput:
	# Derecha todo el tiempo; salto presionado en el frame 51 y soltado en el 53.
	var r := ReplayInput.new()
	r.add(InputState.make(false, true), 50)
	r.add(InputState.make(false, true, false, false, true, true), 1)
	r.add(InputState.make(false, true, false, false, false, true), 1)
	r.add(InputState.make(false, true), 148)
	return r


static func _run() -> Dictionary:
	var p := H.make_player(_map(), _input())
	p.set_pixel_position(40, 140)
	var h := 0
	var jump_frame := -1
	var land := []
	for f in range(1, 201):
		var was := p.grounded
		p.step()
		if was and not p.grounded and jump_frame < 0:
			jump_frame = f
		if not was and p.grounded and land.is_empty():
			land = [f, p.ground_angle]
		for v in [p.x_sub, p.y_sub, p.gsp, p.xsp, p.ysp, p.ground_angle, 1 if p.grounded else 0]:
			h = (h * 31 + ((v % M) + M) % M) % M
	var r := {"hash": h, "jump": jump_frame, "land": land, "px": p.pixel_x(), "py": p.pixel_y(), "push": p.pushing}
	p.free()
	return r


func test_replay_rampa_y_pared() -> Variant:
	var a := _run()
	var b := _run()
	if a != b:
		return "dos corridas distintas: %s / %s" % [str(a), str(b)]
	# Eventos: sale del suelo en el frame del salto (51); aterriza sobre la
	# rampa con ángulo 0xE0; termina sobre la meseta (y = 96 - 20 = 76) contra
	# la pared: sensor x + 10 = 383 = último píxel libre -> x = 373, empujando.
	if a["jump"] != 51:
		return "salto en frame %d, esperado 51" % a["jump"]
	if a["land"].size() != 2 or a["land"][1] != 0xE0:
		return "aterrizaje: %s, esperado ángulo 224" % str(a["land"])
	if [a["px"], a["py"], a["push"]] != [373, 76, true]:
		return "final: %s, esperado [373, 76, true]" % str([a["px"], a["py"], a["push"]])
	if a["hash"] != 173196387:
		return "hash %d, esperado 173196387 (aterrizó en frame %d)" % [a["hash"], a["land"][0]]
	return true
