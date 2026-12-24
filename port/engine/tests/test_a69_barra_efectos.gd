extends RefCounted
## A69: la barra de efectos usa los iconos originales (y la pluma en el último
## hueco), con una sola textura por efecto y alfa 56/128 al estar apagado.

const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCREEN_16_9 := Vector2i(427, 240)
const EXPECTED_OFF_ALPHA := 56.0 / 128.0
const EXPECTED_PATHS := {
	"escudo": "res://assets/ui/efectos/escudo.png",
	"escudo_fuego": "res://assets/ui/efectos/escudo_fuego.png",
	"escudo_agua": "res://assets/ui/efectos/escudo_agua.png",
	"escudo_rayo": "res://assets/ui/efectos/escudo_rayo.png",
	"invencible": "res://assets/ui/efectos/invencible.png",
	"zapatillas": "res://assets/ui/efectos/zapatillas.png",
	"pluma": "res://assets/ui/efectos/pluma.png",
}


static func _scene() -> Node2D:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(SCREEN_16_9, true, ReplayInput.new())
	sc.hud.set_layout("pc")
	return sc


static func _is_white_with_alpha(c: Color, alpha: float) -> bool:
	return is_equal_approx(c.r, 1.0) and is_equal_approx(c.g, 1.0) \
			and is_equal_approx(c.b, 1.0) and is_equal_approx(c.a, alpha)


# Cada efecto usa su imagen esperada y conserva el orden.
func test_cada_efecto_usa_su_imagen() -> Variant:
	var sc := _scene()
	var hud: LevelHud = sc.hud
	var error := ""
	var ids := hud.effect_icons.keys()
	var want_ids := EXPECTED_PATHS.keys()
	if ids != want_ids:
		error = "orden de iconos %s, esperado %s" % [str(ids), str(want_ids)]
	for id: String in want_ids:
		if error != "":
			break
		var sprite: Sprite2D = hud.effect_icons[id]
		var path := sprite.texture.resource_path if sprite.texture != null else ""
		if path != EXPECTED_PATHS[id]:
			error = "%s usa %s, esperado %s" % [id, path, EXPECTED_PATHS[id]]
	sc.free()
	return true if error == "" else error


# Apagado = alfa 56/128 con la misma textura; encendido = opaco; al perder el
# efecto vuelve a apagado.
func test_apagado_encendido_y_vuelta_a_apagado() -> Variant:
	var cases := [
		["escudo", func(p: Player, on: bool) -> void: p.shield = PlayerHealth.SHIELD_NORMAL if on else PlayerHealth.SHIELD_NONE],
		["escudo_fuego", func(p: Player, on: bool) -> void: p.shield = PlayerHealth.SHIELD_FIRE if on else PlayerHealth.SHIELD_NONE],
		["escudo_agua", func(p: Player, on: bool) -> void: p.shield = PlayerHealth.SHIELD_AQUA if on else PlayerHealth.SHIELD_NONE],
		["escudo_rayo", func(p: Player, on: bool) -> void: p.shield = PlayerHealth.SHIELD_LIGHTNING if on else PlayerHealth.SHIELD_NONE],
		["invencible", func(p: Player, on: bool) -> void: p.invincible = on],
		["zapatillas", func(p: Player, on: bool) -> void: p.speed_shoes = on],
		["pluma", func(p: Player, on: bool) -> void: p.feather = on],
	]
	var sc := _scene()
	var hud: LevelHud = sc.hud
	var p: Player = sc.player
	var error := ""
	# Estado inicial: todos apagados con alfa 56/128.
	hud.tick()
	var off_textures := {}
	for id: String in EXPECTED_PATHS:
		var sprite: Sprite2D = hud.effect_icons[id]
		off_textures[id] = sprite.texture
		if not _is_white_with_alpha(sprite.modulate, EXPECTED_OFF_ALPHA):
			error = "%s apagado inicial: modulate %s, alfa esperado %f" % [id, str(sprite.modulate), EXPECTED_OFF_ALPHA]
			break
	for c: Array in cases:
		if error != "":
			break
		var target_id: String = c[0]
		var toggle: Callable = c[1]
		toggle.call(p, true)
		hud.tick()
		for id: String in EXPECTED_PATHS:
			var sprite: Sprite2D = hud.effect_icons[id]
			if sprite.texture != off_textures[id]:
				error = "%s cambió de textura al encender %s" % [id, target_id]
				break
			var want_alpha := 1.0 if id == target_id else EXPECTED_OFF_ALPHA
			if not _is_white_with_alpha(sprite.modulate, want_alpha):
				error = "con %s activo, %s tiene modulate %s (alfa esperado %f)" % [
					target_id, id, str(sprite.modulate), want_alpha]
				break
		if error != "":
			break
		toggle.call(p, false)
		hud.tick()
		var returned: Sprite2D = hud.effect_icons[target_id]
		if returned.texture != off_textures[target_id]:
			error = "%s cambió de textura al apagarse" % target_id
		elif not _is_white_with_alpha(returned.modulate, EXPECTED_OFF_ALPHA):
			error = "%s no volvió a apagado: modulate %s" % [target_id, str(returned.modulate)]
	# Ser Super no enciende ningún icono de la barra.
	if error == "":
		p.set_meta("super", true)
		hud.tick()
		for id: String in EXPECTED_PATHS:
			var sprite: Sprite2D = hud.effect_icons[id]
			if sprite.texture != off_textures[id]:
				error = "%s cambió de textura siendo Super" % id
				break
			if not _is_white_with_alpha(sprite.modulate, EXPECTED_OFF_ALPHA):
				error = "siendo Super, %s tiene modulate %s (esperado apagado)" % [id, str(sprite.modulate)]
				break
	sc.free()
	return true if error == "" else error
