extends RefCounted
## A420/A427: cuestas y rizos de Peak Panic. El terreno son barandas finas con
## aire debajo; si el generador las descarta quedan huecos y nadie pasa.

const SCENES := {1: "res://levels/peak_panic/act_1/peak_panic_1.tscn",
		2: "res://levels/peak_panic/act_2/peak_panic_2.tscn"}
const VIEW := Vector2i(427, 240)
const CHARACTERS: Array[String] = ["sonic", "tails", "knuckles"]
const AT_START := Vector2i.ZERO
## Inicio del Acto 1 a ras de suelo, con la altura de cada personaje.
const ACT_1_START := {"sonic": Vector2i(410, 801), "tails": Vector2i(410, 805)}
## Un bucle da la vuelta entera: en su techo el ángulo ronda 128.
const CEILING_MIN := 112
const CEILING_MAX := 144


class RightInput extends InputSource:
	func poll() -> InputState:
		return InputState.make(false, true)


## Corre solo con la derecha pulsada. Devuelve si llegó a goal_x, si pisó un
## techo entre loop_from y loop_to y los ticks en el aire antes de ground_to.
static func _run(act: int, character: String, from: Vector2i, gsp: int, goal_x: int, ticks: int,
		loop := Vector2i.ZERO, ground_to := 0) -> Dictionary:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(SCENES[act]) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, false, RightInput.new())
	MenuRoutes.launched_character_id = previous
	var out := {"reached": false, "ceiling": false, "air": 0, "x": 0, "y": 0}
	if ok:
		var level: Level = scene.level
		var p: Player = level.players[0]
		p.invincible = true
		if from != AT_START:
			p.set_pixel_position(from.x, from.y)
			p.gsp = gsp
			p.xsp = gsp
			level.camera.reset_to_target()
		for i in ticks:
			level.tick()
			if not p.grounded and p.pixel_x() < ground_to:
				out["air"] += 1
			if p.grounded and p.pixel_x() > loop.x and p.pixel_x() < loop.y \
					and p.ground_angle >= CEILING_MIN and p.ground_angle <= CEILING_MAX:
				out["ceiling"] = true
			if p.pixel_x() >= goal_x:
				out["reached"] = true
				break
		out["x"] = p.pixel_x()
		out["y"] = p.pixel_y()
	scene.free()
	AudioCatalog.set_zone("")
	return out


func test_acto_1_desde_el_inicio_se_baja_la_cuesta_y_se_pasa_el_primer_rizo() -> Variant:
	for character: String in ["sonic", "tails"]:
		var r := _run(1, character, ACT_1_START[character], 0, 2300, 500, Vector2i(1950, 2190), 900)
		if not r["reached"] or not r["ceiling"] or r["air"] > 0:
			return "%s: %s" % [character, r]
	return true


func test_knuckles_pasa_el_primer_rizo_con_la_carrera_de_la_cuesta() -> Variant:
	var r := _run(1, "knuckles", Vector2i(1500, 920), 0, 2300, 400, Vector2i(1950, 2190))
	return true if r["reached"] and r["ceiling"] else str(r)


func test_segundo_y_tercer_rizo_del_acto_1() -> Variant:
	for character in CHARACTERS:
		var second := _run(1, character, Vector2i(4700, 1400), 0, 5150, 400, Vector2i(4900, 5110))
		var third := _run(1, character, Vector2i(8640, 1418), 0xA00, 8880, 300, Vector2i(8640, 8830))
		if not second["reached"] or not second["ceiling"] or not third["reached"] or not third["ceiling"]:
			return "%s: segundo %s, tercero %s" % [character, second, third]
	return true


func test_acto_2_se_baja_la_pendiente_sin_quedarse_flotando() -> Variant:
	for character: String in ["sonic", "tails"]:
		var r := _run(2, character, AT_START, 0, 9000, 1500)
		if not r["reached"]:
			return "%s: %s" % [character, r]
	return true


## El puente fino del foso de la pendiente se pisa (x 14322-14706, y 5777).
func test_el_puente_del_foso_del_acto_2_aguanta() -> Variant:
	var r := _run(2, "sonic", Vector2i(14470, 5720), 0, 14540, 200)
	return true if r["reached"] and r["y"] < 5777 else str(r)
