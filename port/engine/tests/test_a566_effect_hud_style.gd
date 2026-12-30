extends RefCounted
## A566: efectos del HUD en CLASSIC, COMPACT y NO HUD.

const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const VIEWS := [Vector2i(320, 224), Vector2i(427, 240), Vector2i(533, 240)]
const TEST_CONFIG := "user://test_a566_settings.cfg"
const STYLE := UserSettings.EffectHudStyle
const SIDE := UserSettings.EffectHudSide


static func _isolate(mobile := false) -> Dictionary:
	var state := {"config": ScreenMode.config_path, "args": LevelHud.cmdline_args_override}
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = mobile
	LevelHud.cmdline_args_override = PackedStringArray()
	ScreenOverlay.shown_rect = Rect2()
	UserSettings.active().reset_to_defaults()
	return state


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config"])
	LevelHud.cmdline_args_override = state["args"]
	TouchAvailability.reset_runtime_state()
	ScreenOverlay.shown_rect = Rect2()
	UserSettings.active().reset_to_defaults()


static func _scene(view: Vector2i, layout: String) -> Node2D:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(view, true, ReplayInput.new())
	sc.hud.set_layout(layout)
	sc.hud.tick()
	return sc


static func _set_style(sc: Node2D, style: int, side: int = SIDE.TOP_RIGHT) -> void:
	var s := UserSettings.active()
	s.effect_hud_style = style as UserSettings.EffectHudStyle
	s.effect_hud_side = side as UserSettings.EffectHudSide
	sc.hud.tick()


func test_classic_igual_que_antes() -> Variant:
	var state := _isolate()
	var error := ""
	for layout: String in ["pc", "movil"]:
		var sc := _scene(Vector2i(427, 240), layout)
		var hud: LevelHud = sc.hud
		# pc: x = 427 - 29, y = 120 - 76; movil: (427 - 29, 44).
		var at := Vector2i(398, 44)
		var want := Rect2i(at, Vector2i(24, 152))
		if hud.effect_bar.rect != want or hud.group_rect("effects") != want:
			error = "%s: barra %s" % [layout, hud.effect_bar.rect]
		var slot := 0
		for id: String in hud.effect_icons:
			var sprite: Sprite2D = hud.effect_icons[id]
			var pos := Vector2(at + Vector2i(4, 13 + slot * 18 + 2))
			if not sprite.visible or sprite.position != pos:
				error = "%s: %s en %s, esperado %s" % [layout, id, sprite.position, pos]
			slot += 1
		if hud.effects.compact_plate.visible or hud.effects.spike.visible:
			error = "%s: CLASSIC dibuja la fila compacta" % layout
		sc.free()
	_restore(state)
	return true if error == "" else error


## Id de la textura de un icono si está encendido, "-id" si apagado, "" si no se ve.
static func _shown(sprite: Sprite2D) -> String:
	if not sprite.visible:
		return ""
	var id := sprite.texture.resource_path.get_file().get_basename()
	return id if sprite.modulate.a > 0.9 else "-" + id


func test_compacta_cada_efecto_en_su_hueco() -> Variant:
	var state := _isolate()
	var sc := _scene(Vector2i(427, 240), "pc")
	_set_style(sc, STYLE.COMPACT)
	var hud: LevelHud = sc.hud
	var p: Player = sc.player
	var cases := [
		[{}, ["-escudo", "-zapatillas", "", "-invencible"]],
		[{"shield": PlayerHealth.SHIELD_NORMAL}, ["escudo", "-zapatillas", "", "-invencible"]],
		[{"shield": PlayerHealth.SHIELD_FIRE}, ["escudo_fuego", "-zapatillas", "", "-invencible"]],
		[{"shield": PlayerHealth.SHIELD_AQUA}, ["escudo_agua", "-zapatillas", "", "-invencible"]],
		[{"shield": PlayerHealth.SHIELD_LIGHTNING}, ["escudo_rayo", "-zapatillas", "", "-invencible"]],
		[{"invincible": true}, ["-escudo", "-zapatillas", "", "invencible"]],
		[{"speed_shoes": true}, ["-escudo", "zapatillas", "", "-invencible"]],
		[{"feather": true}, ["-escudo", "", "pluma", "-invencible"]],
		[{"speed_shoes": true, "feather": true}, ["-escudo", "zapatillas", "pluma", "-invencible"]],
	]
	var error := ""
	var fx := hud.effects
	for c: Array in cases:
		p.shield = PlayerHealth.SHIELD_NONE
		p.invincible = false
		p.speed_shoes = false
		p.feather = false
		for key: String in c[0]:
			p.set(key, c[0][key])
		hud.tick()
		var got := [_shown(fx.shield_icon), _shown(fx.shoes_icon), _shown(fx.feather_icon),
				_shown(fx.invincible_icon)]
		var plate := Vector2(fx.compact_plate.rect.position)
		var halves: bool = c[0].has("speed_shoes") and c[0].has("feather")
		var at := [fx.shield_icon.position - plate, fx.shoes_icon.position - plate,
				fx.feather_icon.position - plate, fx.invincible_icon.position - plate]
		var want_at := [Vector2(7, 0), Vector2(25, 0), Vector2(33 if halves else 25, 0), Vector2(43, 0)]
		if got != c[1] or at != want_at:
			error = "%s: %s en %s" % [c[0], got, at]
		if halves and (fx.shoes_icon.region_rect != Rect2(0, 0, 8, 14) or not fx.shoes_icon.region_enabled
				or fx.feather_icon.region_rect != Rect2(8, 0, 8, 14) or not fx.feather_icon.region_enabled):
			error = "medias: %s %s" % [fx.shoes_icon.region_rect, fx.feather_icon.region_rect]
		if not halves and (fx.shoes_icon.region_enabled or fx.feather_icon.region_enabled):
			error = "%s: icono recortado" % str(c[0])
		if fx.bar.visible or (hud.effect_icons["escudo"] as Sprite2D).visible:
			error = "COMPACT dibuja la barra"
	var rect := fx.compact_plate.rect
	if rect.size != Vector2i(86, 14) or fx.spike.position != Vector2(rect.position + Vector2i(60, -4)):
		error = "placa %s, púa %s" % [rect, fx.spike.position]
	if hud.group_rect("effects") != Rect2i(rect.position - Vector2i(0, 4), Vector2i(86, 18)):
		error = "grupo %s" % hud.group_rect("effects")
	sc.free()
	_restore(state)
	return true if error == "" else error


func test_sitios_de_fabrica() -> Variant:
	var state := _isolate()
	var error := ""
	var sc := _scene(Vector2i(427, 240), "pc")
	var hud: LevelHud = sc.hud
	_set_style(sc, STYLE.COMPACT, SIDE.TOP_LEFT)
	var rings: Rect2i = (hud.plates["anillos"] as HudPlate).rect
	if hud.effects.compact_plate.rect.position != Vector2i(4, rings.position.y + 16):
		error = "izquierda: %s" % hud.effects.compact_plate.rect
	_set_style(sc, STYLE.COMPACT, SIDE.TOP_RIGHT)
	var score: Rect2i = (hud.plates["score"] as HudPlate).rect
	if hud.effects.compact_plate.rect.position != Vector2i(427 - 4 - 86, score.position.y):
		error = "derecha sin pausa: %s" % hud.effects.compact_plate.rect
	hud.set_layout("movil")
	var pause := hud.pause_button.rect
	var plate := hud.effects.compact_plate.rect
	if plate.end.x != pause.position.x - 4 or absi(plate.get_center().y - pause.get_center().y) > 1:
		error = "pausa del HUD %s, placa %s" % [pause, plate]
	sc.free()
	_restore(state)
	return true if error == "" else error


func test_no_hud_no_dibuja_y_cambia_al_momento() -> Variant:
	var state := _isolate()
	var sc := _scene(Vector2i(427, 240), "pc")
	var hud: LevelHud = sc.hud
	var s := UserSettings.active()
	var error := ""
	for style: int in [STYLE.NO_HUD, STYLE.COMPACT, STYLE.CLASSIC, STYLE.NO_HUD]:
		# Sin tick: basta el aviso de los ajustes.
		s.effect_hud_style = style as UserSettings.EffectHudStyle
		UserSettings.notify_subscribers()
		var seen := 0
		for node: CanvasItem in hud.effects.get_children():
			seen += 1 if node.visible else 0
		var empty := hud.group_rect("effects").size == Vector2i.ZERO
		if (style == STYLE.NO_HUD) != (seen == 0) or (style == STYLE.NO_HUD) != empty:
			error = "estilo %d: %d nodos a la vista, grupo %s" % [style, seen, hud.group_rect("effects")]
	sc.free()
	_restore(state)
	return true if error == "" else error


## "" si la fila está dentro de la vista y no pisa pausa, vidas, FPS ni placas.
static func _overlap(sc: Node2D, view: Vector2i) -> String:
	var hud: LevelHud = sc.hud
	var row := hud.group_rect("effects")
	if not Rect2i(Vector2i.ZERO, view).encloses(row):
		return "fuera de la vista: %s" % row
	var others := {"vidas": hud.group_rect("lives"), "fps": Rect2i(ScreenOverlay.shown_rect)}
	for id: String in hud.plates:
		others["placa " + id] = (hud.plates[id] as HudPlate).rect
	if hud.pause_button.visible:
		others["pausa"] = hud.pause_button.rect
	var touch: TouchControls = sc.touch_controls
	if touch != null and touch.visible and touch.is_button_visible("pause"):
		others["pausa táctil"] = touch.piece_rect("pause")
	for id: String in others:
		# La púa monta sobre la fila de encima: con las placas cuenta la placa.
		var mine := hud.effects.compact_plate.rect if id.begins_with("placa") else row
		if mine.intersects(others[id]):
			return "pisa %s: %s y %s" % [id, mine, others[id]]
	return ""


func test_sin_solapes() -> Variant:
	var error := ""
	for mobile: bool in [false, true]:
		var state := _isolate(mobile)
		for view: Vector2i in VIEWS:
			var layout := "movil" if mobile else "pc"
			var sc := _scene(view, layout)
			var hud: LevelHud = sc.hud
			if mobile and (sc.touch_controls == null or not sc.touch_controls.is_button_visible("pause")):
				error = "sin pausa táctil"
			for side: int in [SIDE.TOP_LEFT, SIDE.TOP_RIGHT]:
				ScreenOverlay.shown_rect = Rect2()
				hud.set_override_offsets({})
				_set_style(sc, STYLE.COMPACT, side)
				var home := hud.group_rect("effects")
				# Cada obstáculo, encima del sitio que tenía la fila.
				for case: String in ["de fábrica", "fps", "vidas", "pausa"]:
					ScreenOverlay.shown_rect = Rect2()
					hud.set_override_offsets({})
					if case == "fps":
						ScreenOverlay.shown_rect = Rect2(home.position + Vector2i(20, 2), Vector2(40, 10))
					elif case == "vidas":
						var lives := hud.group_rect("lives")
						hud.set_override_offsets({"lives": home.position + Vector2i(20, 0) - lives.position})
					elif case == "pausa":
						if sc.touch_controls == null:
							continue
						sc.touch_controls.set_piece_anchor("pause", "arriba_derecha",
								Vector2i(view.x - home.position.x - 50, home.position.y + 4))
					hud.tick()
					var why := _overlap(sc, view)
					if why != "" and error == "":
						error = "%s %s lado %d, %s: %s" % [layout, view, side, case, why]
			sc.free()
		_restore(state)
	return true if error == "" else error


func test_colocar() -> Variant:
	var view := Rect2i(0, 0, 320, 224)
	var size := Vector2i(86, 18)
	var none: Array[Rect2i] = []
	if EffectHud.place(view, size, Vector2i(230, 5), none, true) != Vector2i(230, 5):
		return "sin obstáculos se movió"
	var right: Array[Rect2i] = [Rect2i(260, 0, 40, 30)]
	if EffectHud.place(view, size, Vector2i(230, 5), right, true) != Vector2i(172, 5):
		return "en horizontal: %s" % EffectHud.place(view, size, Vector2i(230, 5), right, true)
	var full: Array[Rect2i] = [Rect2i(0, 0, 320, 30)]
	if EffectHud.place(view, size, Vector2i(230, 5), full, true) != Vector2i(230, 32):
		return "hacia abajo: %s" % EffectHud.place(view, size, Vector2i(230, 5), full, true)
	return true


func test_guardar_y_cargar() -> Variant:
	var state := _isolate()
	var error := ""
	var s := UserSettings.new()
	if s.effect_hud_style != STYLE.CLASSIC or s.effect_hud_side != SIDE.TOP_RIGHT:
		error = "de fábrica %d %d" % [s.effect_hud_style, s.effect_hud_side]
	for style: int in UserSettings.EFFECT_HUD_STYLE_NAMES.values():
		for side: int in UserSettings.EFFECT_HUD_SIDE_NAMES.values():
			s.effect_hud_style = style as UserSettings.EffectHudStyle
			s.effect_hud_side = side as UserSettings.EffectHudSide
			s.save_to(TEST_CONFIG)
			var loaded := UserSettings.new()
			loaded.load_from(TEST_CONFIG)
			if loaded.effect_hud_style != style or loaded.effect_hud_side != side:
				error = "guardado %d %d, cargado %d %d" % [style, side,
						loaded.effect_hud_style, loaded.effect_hud_side]
	var cfg := ConfigFile.new()
	cfg.set_value("video", "effect_hud_style", "grande")
	cfg.set_value("video", "effect_hud_side", 3)
	cfg.save(TEST_CONFIG)
	var bad := UserSettings.new()
	bad.load_from(TEST_CONFIG)
	if bad.effect_hud_style != STYLE.CLASSIC or bad.effect_hud_side != SIDE.TOP_RIGHT:
		error = "inválido cargó %d %d" % [bad.effect_hud_style, bad.effect_hud_side]
	_restore(state)
	return true if error == "" else error
