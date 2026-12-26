extends RefCounted
## A332: el fondo que se ve detrás de la tarjeta es el mismo con el que empieza
## el juego; Knuckles arranca dentro de Hidden Palace en el Acto 1.


func test_fondo_no_cambia_al_empezar() -> Variant:
	var saved := MenuRoutes.launched_character_id
	var wrong: Array[String] = []
	var inside := 0
	for id: String in ["sonic", "tails", "knuckles"]:
		for act: int in [1, 2]:
			MenuRoutes.launched_character_id = id
			var scene: Node = load("res://levels/final_fall/act_%d/final_fall_%d.tscn" % [act, act]).instantiate()
			scene.setup(Vector2i(427, 240), true, InputSource.new())
			var before: int = scene.level.triggers.background_state
			scene.level.tick()
			var after: int = scene.level.triggers.background_state
			if before != after:
				wrong.append("%s acto %d: de %d a %d" % [id, act, before, after])
			if id == "knuckles" and act == 1:
				inside = before
			scene.free()
	MenuRoutes.launched_character_id = saved
	if inside != FinalFallRules.BG_STATE_FF1_INSIDE:
		wrong.append("Knuckles no empieza dentro (%d)" % inside)
	return true if wrong.is_empty() else "; ".join(wrong)
