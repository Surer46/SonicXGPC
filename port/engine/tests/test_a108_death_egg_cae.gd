extends RefCounted
## Pruebas de A108/A122: el Death Egg de The Doomsday cae en línea recta hacia
## abajo a la izquierda (dirección 21 de 32, 0,1 px/tick), delante del planeta,
## con explosiones semitransparentes delante de él que empiezan a los 30 s, y
## sale entero de la vista; entonces pasa a "gone" y deja de crear explosiones.
## SOLO DIBUJO.

const SCENE_JSON := "res://assets/doomsday/escena.json"
const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const TICKS_TOTALES := 7200
## Dirección 21 de 32 a 0,1 px/tick: (-0,0556, +0,0831) px/tick; a los 30 s
## (1800 ticks) se ha movido (-100, +150) px.
const DESPLAZAMIENTO_30S := Vector2(-100.0, 150.0)
const TOLERANCIA_30S := 2.0


func test_death_egg_cae_en_linea_recta_y_sale_de_pantalla() -> Variant:
	for view in [VIEW_16_9, VIEW_16_10]:
		var err := _recorrer(view)
		if typeof(err) == TYPE_STRING and err != "":
			return "%s en %s" % [err, str(view)]
	return true


func _recorrer(view: Vector2i) -> String:
	var assets := FlightSceneAssets.load_from_json(SCENE_JSON)
	if not assets.is_valid():
		return "no se pudo cargar %s" % SCENE_JSON
	var dd := load("res://levels/the_doomsday/flight/the_doomsday.gd") as GDScript
	var cfg: Dictionary = dd.call("backdrop_config")
	var bg := FlightBackdrop.new()
	if not bg.setup(assets, cfg, view, 93):
		bg.free()
		return "FlightBackdrop.setup falló"

	var pos_inicio := bg.falling_pos
	var x_prev := pos_inicio.x
	var x_siempre_baja := true
	var desplazamiento_15s := Vector2.ZERO
	var desplazamiento_30s := Vector2.ZERO
	var estado_30s := ""
	var visible_30s := false
	var explosiones_30s := 0
	var explosiones_despues_30s := 0
	var salio := false
	var explosiones_al_salir := 0
	var explosiones_revisadas := false
	var estado_final := ""
	var visible_final := false

	for t in TICKS_TOTALES:
		bg.tick()

		if bg.falling_state == "falling":
			if bg.falling_pos.x >= x_prev:
				x_siempre_baja = false
			x_prev = bg.falling_pos.x

		if t == 15 * 60 - 1:
			desplazamiento_15s = bg.falling_pos - pos_inicio
		if t == 30 * 60 - 1:
			desplazamiento_30s = bg.falling_pos - pos_inicio
			estado_30s = bg.falling_state
			visible_30s = bg.falling_sprite != null and bg.falling_sprite.visible
			explosiones_30s = bg.explosions_spawned
		if t == 30 * 60 + 5:
			explosiones_despues_30s = bg.explosions_spawned

		# Una explosión activa debe ser semitransparente, ir delante del
		# Death Egg (con z < 0) y éste delante del mar.
		if not explosiones_revisadas and not bg._active_explosions.is_empty():
			var ex := bg._active_explosions[0]
			var sp: Sprite2D = ex["sprite"]
			var mar_z := int(bg.sea_layers[0]["sprites"][0].z_index)
			if sp.modulate.a >= 1.0:
				bg.free()
				return "la explosión no es semitransparente (a=%f)" % sp.modulate.a
			if sp.z_index <= bg.falling_sprite.z_index:
				bg.free()
				return "la explosión no va delante del Death Egg"
			if sp.z_index >= 0:
				bg.free()
				return "la explosión no queda detrás de lo jugable (z=%d)" % sp.z_index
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

	bg.free()

	if not x_siempre_baja:
		return "la X no disminuye en cada tick mientras cae"
	if absf(desplazamiento_30s.x - DESPLAZAMIENTO_30S.x) > TOLERANCIA_30S \
			or absf(desplazamiento_30s.y - DESPLAZAMIENTO_30S.y) > TOLERANCIA_30S:
		return "a los 30 s se movió %s, esperado %s ±%d px" % [
			str(desplazamiento_30s), str(DESPLAZAMIENTO_30S), int(TOLERANCIA_30S)]
	if (desplazamiento_15s * 2.0).distance_to(desplazamiento_30s) > 1.0:
		return "la trayectoria no es recta: 15s=%s 30s=%s" % [
			str(desplazamiento_15s), str(desplazamiento_30s)]
	if explosiones_30s != 0:
		return "hubo explosiones antes de los 30 s (%d)" % explosiones_30s
	if estado_30s != "falling":
		return "a los 30 s sigue cayendo: estado=%s" % estado_30s
	if not visible_30s:
		return "a los 30 s el Death Egg no sigue visible"
	if explosiones_despues_30s <= 0:
		return "a los 30 s no empezaron las explosiones (%d)" % explosiones_despues_30s
	if not salio:
		return "nunca sale de pantalla"
	if estado_final != "gone" or visible_final:
		return "sigue visible tras salir de pantalla: estado=%s" % estado_final
	if not explosiones_revisadas:
		return "no hubo ninguna explosión activa para inspeccionar"
	return ""
