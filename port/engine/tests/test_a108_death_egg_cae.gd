extends RefCounted
## Pruebas de A108: el Death Egg de The Doomsday cae de lado (en diagonal,
## nunca en línea recta), delante del planeta, con explosiones
## semitransparentes detrás de él, y sale entero de la vista; entonces pasa a
## "gone" y deja de crear explosiones. SOLO DIBUJO.

const SCENE_JSON := "res://assets/doomsday/escena.json"
const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const TICKS_TOTALES := 7200


func test_death_egg_cae_de_lado_y_sale_de_pantalla() -> Variant:
	for view in [VIEW_16_9, VIEW_16_10]:
		var err := _recorrer(view)
		if typeof(err) == TYPE_STRING and err != "":
			return "%s en %s" % [err, str(view)]
	return true


func _recorrer(view: Vector2i) -> String:
	var assets := FlightSceneAssets.load_from_json(SCENE_JSON)
	if not assets.is_valid():
		return "no se pudo cargar %s" % SCENE_JSON
	var dd := load("res://levels/the_doomsday/the_doomsday.gd") as GDScript
	var cfg: Dictionary = dd.call("backdrop_config")
	var bg := FlightBackdrop.new()
	if not bg.setup(assets, cfg, view, 93):
		bg.free()
		return "FlightBackdrop.setup falló"

	var x_inicio := bg.falling_pos.x
	var estado_30s := ""
	var visible_30s := false
	var explosiones_despues_30s := 0
	var salio := false
	var explosiones_al_salir := 0
	var explosiones_revisadas := false
	var estado_final := ""
	var visible_final := false
	var x_final := 0.0

	for t in TICKS_TOTALES:
		bg.tick()

		if t == 30 * 60 - 1:
			estado_30s = bg.falling_state
			visible_30s = bg.falling_sprite != null and bg.falling_sprite.visible
		if t == 30 * 60 + 5:
			explosiones_despues_30s = bg.explosions_spawned

		# Una explosión activa debe ser semitransparente, ir detrás del
		# Death Egg y éste delante del mar.
		if not explosiones_revisadas and not bg._active_explosions.is_empty():
			var ex := bg._active_explosions[0]
			var sp: Sprite2D = ex["sprite"]
			var mar_z := int(bg.sea_layers[0]["sprites"][0].z_index)
			if sp.modulate.a >= 1.0:
				bg.free()
				return "la explosión no es semitransparente (a=%f)" % sp.modulate.a
			if sp.z_index >= bg.falling_sprite.z_index:
				bg.free()
				return "la explosión no va detrás del Death Egg"
			if bg.falling_sprite.z_index <= mar_z:
				bg.free()
				return "el Death Egg no va delante del mar"
			explosiones_revisadas = true

		if not salio and bg.falling_state == "gone":
			salio = true
			explosiones_al_salir = bg.explosions_spawned
		elif salio and bg.explosions_spawned != explosiones_al_salir:
			bg.free()
			return "se crearon explosiones tras salir de pantalla"

		if t == TICKS_TOTALES - 1:
			estado_final = bg.falling_state
			visible_final = bg.falling_sprite != null and bg.falling_sprite.visible
			x_final = bg.falling_pos.x

	bg.free()

	if estado_30s != "falling":
		return "a los 30 s sigue cayendo: estado=%s" % estado_30s
	if not visible_30s:
		return "a los 30 s el Death Egg no sigue visible"
	if explosiones_despues_30s <= 0:
		return "a los 30 s no empezaron las explosiones (%d)" % explosiones_despues_30s
	if x_final == x_inicio:
		return "la X no cambia mientras cae (línea recta): x=%s" % str(x_final)
	if not salio:
		return "nunca sale de pantalla"
	if estado_final != "gone" or visible_final:
		return "sigue visible tras salir de pantalla: estado=%s" % estado_final
	if not explosiones_revisadas:
		return "no hubo ninguna explosión activa para inspeccionar"
	return ""
