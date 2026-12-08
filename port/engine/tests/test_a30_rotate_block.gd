extends RefCounted
## A30: medio loop del Acto 1 y Rotate Block (docs/DECISIONES.md, A30). Los
## valores esperados salen de los eventos, del layout y de las imágenes, no de
## las constantes del motor.

const SCENE := preload("res://levels/final_fall_1.tscn")
const H := preload("res://engine/tests/helpers.gd")
const SCREEN := Vector2i(427, 240)

## [x del loop, x de salida de la carrera, y de reposo en esa x].
const LOOPS := [[3512, 3372, 2217], [5268, 5078, 1344], [8998, 8902, 866]]


func _scene(input: InputSource) -> Node2D:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(SCREEN, false, input)
	return sc


## Corre hacia la derecha con ReplayInput desde antes del loop, a `gsp`
## subpíxeles por tick. Devuelve {passed, ticks, ceiling_layers, max_pin}.
func _run_loop(loop: Array, gsp: int = 6 * 256) -> Dictionary:
	var sc := _scene(ReplayInput.new().add(InputState.make(false, true), 400))
	var level: Level = sc.level
	var p: Player = sc.player
	p.set_pixel_position(loop[1], loop[2])
	p.gsp = gsp
	level.camera.reset_to_target()
	var out := {"passed": false, "ticks": 400, "ceiling_layers": [], "max_pin": 0}
	var pin := 0
	var last := Vector2i.ZERO
	for t in 400:
		level.tick()
		var now := Vector2i(p.pixel_x(), p.pixel_y())
		pin = pin + 1 if now == last and p.grounded and absi(p.gsp) >= 640 else 0
		out["max_pin"] = maxi(out["max_pin"], pin)
		last = now
		# Techo: ángulo $80 +- $10.
		if p.grounded and absi(p.ground_angle - 0x80) <= 0x10 and not out["ceiling_layers"].has(p.collision_layer_index):
			out["ceiling_layers"].append(p.collision_layer_index)
		if p.pixel_x() > loop[0] + 420:
			out["passed"] = true
			out["ticks"] = t + 1
			break
	sc.free()
	return out


# 1. #516 miraba XSpeed (velocidad sobre el suelo): en el techo del loop el
# cambiador pone la capa B y el jugador baja por la izquierda y sale. Con la
# capa A se caía dentro y volvía a subir sin salir nunca. Se corre a 13 px/tick:
# con la corrección salen los tres y sin ella ninguno. Otras velocidades siguen
# fallando por ángulos de colisión erróneos (docs/DECISIONES.md, A30).
func test_medios_loops_se_recorren() -> Variant:
	var bad: Array = []
	for loop: Array in LOOPS:
		var r := _run_loop(loop, 13 * 256)
		if not r["passed"]:
			bad.append("loop %d: no sale en 400 ticks" % loop[0])
		if not r["ceiling_layers"].has(LevelCollisionMap.Layer.B):
			bad.append("loop %d: en el techo nunca en la capa B (%s)" % [loop[0], str(r["ceiling_layers"])])
	return true if bad.is_empty() else str(bad)


# 1b. Player_MovementValues B: apoyado manda gsp (aunque xsp sea contraria,
# como en un techo); en el aire manda xsp.
func test_cambiador_usa_la_velocidad_sobre_el_suelo() -> Variant:
	var sw := LayerSwitcher.create(1, "LayerChange_Switch", Rect2i(100, 116, 16, 48), -1)
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	p.set_pixel_position(108, 140)
	var got: Array = []
	# [grounded, gsp, xsp]
	for c: Array in [[true, 600, -600], [true, -600, 600], [false, -600, 600], [false, 600, -600]]:
		p.grounded = c[0]
		p.gsp = c[1]
		p.xsp = c[2]
		LayerSwitcher.apply_all(p, [sw])
		got.append(p.collision_layer_index)
	p.free()
	var a := LevelCollisionMap.Layer.A
	var b := LevelCollisionMap.Layer.B
	return true if got == [b, a, b, a] else "capas: %s" % str(got)
