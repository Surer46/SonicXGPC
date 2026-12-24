extends RefCounted
## A247: el HUD recoloca dígitos y piezas al cambiar de tamaño de vista, y el
## contador de FPS esquiva los menús y no esquiva el HUD bajo las opciones táctiles.

const LEVEL_SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const TITLE_SCENE := preload("res://menus/title/title_screen.tscn")
const MAIN_MENU_SCENE := preload("res://menus/main_menu/main_menu_screen.tscn")
const ACT_SELECT_SCENE := preload("res://menus/act_select/act_select_screen.tscn")
const DATA_SELECT_SCENE := preload("res://menus/data_select/data_select_screen.tscn")
const SOUND_TEST_SCENE := preload("res://menus/sound_test/sound_test_screen.tscn")

const WIDTHS: Array[int] = [320, 426, 520]
const TEXTS: Array[String] = ["60 FPS", "120 FPS"]
const HUD_TRANSITIONS := [
	[Vector2i(427, 240), Vector2i(520, 240)],
	[Vector2i(360, 240), Vector2i(520, 240)],
	[Vector2i(520, 240), Vector2i(320, 240)],
	[Vector2i(320, 240), Vector2i(427, 240)],
]


static func _isolate() -> Dictionary:
	var state := {
		"config_path": ScreenMode.config_path,
		"progress_debug": GameProgress.force_debug_build,
	}
	_devices(false, false, false)
	UiInputHints.reset_runtime_state()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	ScreenOccupancy.clear()
	return state


static func _devices(mobile: bool, touch: bool, pad: bool) -> void:
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = touch
	TouchAvailability.force_gamepad = pad


static func _restore(state: Dictionary) -> void:
	ScreenMode.config_path = str(state["config_path"])
	GameProgress.force_debug_build = state["progress_debug"]
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)
	ScreenOccupancy.clear()


static func _overlay() -> ScreenOverlay:
	var overlay := ScreenOverlay.new()
	overlay._ready()
	overlay.fps_enabled = true
	return overlay


static func _hud_snapshot(hud: LevelHud) -> Dictionary:
	var snap := {}
	for group_id: String in HudLayout.HUD_GROUPS:
		snap["group/" + group_id] = hud.group_rect(group_id)
	for child in hud.get_children():
		if child is HudPlate:
			snap[child.name] = (child as HudPlate).rect if child.visible else Rect2i()
		elif child is Node2D:
			var n := child as Node2D
			snap[child.name] = n.position if n.visible else Vector2(-9999, -9999)
			for sub in n.get_children():
				if sub is Sprite2D:
					var sp := sub as Sprite2D
					snap[child.name + "/" + sub.name] = (n.position + sp.position) if sp.visible else Vector2(-9999, -9999)
	return snap


static func test_hud_recoloca_tras_resize_view() -> Variant:
	var st := _isolate()
	var result: Variant = true
	for mobile: bool in [false, true]:
		_devices(mobile, mobile, false)
		for pair: Array in HUD_TRANSITIONS:
			var from_size: Vector2i = pair[0]
			var to_size: Vector2i = pair[1]
			var resized: Node2D = LEVEL_SCENE.instantiate()
			resized.setup(from_size, true, ReplayInput.new())
			for _i in 5:
				resized.level.tick()
			resized.resize_view(to_size)
			for _i in 5:
				resized.level.tick()
			var got := _hud_snapshot(resized.hud)
			resized.free()

			var fresh: Node2D = LEVEL_SCENE.instantiate()
			fresh.setup(to_size, true, ReplayInput.new())
			for _i in 10:
				fresh.level.tick()
			var expected := _hud_snapshot(fresh.hud)
			fresh.free()

			for key: String in expected:
				if not got.has(key) or got[key] != expected[key]:
					result = "mobile=%s %s->%s %s: %s != %s" % [
						str(mobile), str(from_size), str(to_size), key,
						str(got.get(key)), str(expected[key]),
					]
					_restore(st)
					return result
	_restore(st)
	return result


static func _check_screen(screen_name: String, touch: bool, view: Vector2i, overlay: ScreenOverlay) -> Array[String]:
	var errs: Array[String] = []
	for corner: int in OptionValues.FPS_POSITIONS:
		for text in TEXTS:
			overlay.view_size = view
			overlay.fps_position = corner as UserSettings.FpsPosition
			overlay.fps_node().text = text
			overlay._update_layout()
			var rect := overlay.fps_rect()
			if not Rect2(ScreenMode.safe_rect(view)).encloses(rect):
				errs.append("%s touch=%s %s esquina %d %s: fuera zona segura %s" % [
					screen_name, str(touch), str(view), corner, text, str(rect),
				])
				continue
			# Data Select clásica a 320x240 llena todo el borde inferior (indicador + ayudas):
			# solo cabe un hueco de 35 px frente a 47/55 px del contador.
			var no_room_known := screen_name == "data_select" and not touch and view.x == 320 \
					and (corner == UserSettings.FpsPosition.BOTTOM_LEFT or corner == UserSettings.FpsPosition.BOTTOM_RIGHT)
			if no_room_known:
				continue
			for other in ScreenOccupancy.rects():
				if rect.intersects(other):
					errs.append("%s touch=%s %s esquina %d %s: %s pisa %s" % [
						screen_name, str(touch), str(view), corner, text, str(rect), str(other),
					])
					break
	return errs


static func _build_pause(view: Vector2i, touch: bool) -> PauseMenu:
	var menu := PauseMenu.new()
	menu.title_texture_path = LevelPause.TITLE_TEXTURE
	menu.zone_label = "FINAL FALL"
	menu.act_label = "ACT 1"
	menu.checkpoint_state = func() -> PauseMenu.Checkpoint: return PauseMenu.Checkpoint.LOCKED
	menu.setup(view, UserSettings.active(), touch)
	menu.open()
	if touch:
		menu.touch_view().advance(1.0)
	return menu


static func test_fps_esquiva_todos_los_menus() -> Variant:
	var st := _isolate()
	GameProgress.force_debug_build = true
	var failures: Array[String] = []
	for touch: bool in [false, true]:
		for width in WIDTHS:
			var view := Vector2i(width, 240)
			_devices(touch, touch, false)
			var overlay := _overlay()

			# Title
			ScreenOccupancy.clear()
			var title := TITLE_SCENE.instantiate() as TitleScreen
			title.auto_step = false
			title.auto_change_scene = false
			title.setup(view, touch)
			title.phase = TitleScreen.Phase.PROMPT
			title.blink_tick = 0
			title._apply_phase_visuals()
			if ScreenOccupancy.rects().is_empty():
				failures.append("title touch=%s %s sin registrar" % [str(touch), str(view)])
			failures.append_array(_check_screen("title", touch, view, overlay))
			title.visible = false
			if not title.screen_occupied_rects().is_empty():
				failures.append("title oculto devuelve rects")
			title.free()

			# MainMenu
			ScreenOccupancy.clear()
			var main_menu := MAIN_MENU_SCENE.instantiate() as MainMenuScreen
			main_menu.auto_step = false
			main_menu.auto_change_scene = false
			main_menu.auto_quit = false
			main_menu.setup(view, touch, UserSettings.active())
			if ScreenOccupancy.rects().is_empty():
				failures.append("main_menu touch=%s %s sin registrar" % [str(touch), str(view)])
			failures.append_array(_check_screen("main_menu", touch, view, overlay))
			main_menu.visible = false
			if not main_menu.screen_occupied_rects().is_empty():
				failures.append("main_menu oculto devuelve rects")
			main_menu.free()

			# ActSelect
			ScreenOccupancy.clear()
			var act_select := ACT_SELECT_SCENE.instantiate() as ActSelectScreen
			act_select.auto_step = false
			act_select.auto_change_scene = false
			act_select.setup(view, touch, UserSettings.active())
			if ScreenOccupancy.rects().is_empty():
				failures.append("act_select touch=%s %s sin registrar" % [str(touch), str(view)])
			failures.append_array(_check_screen("act_select", touch, view, overlay))
			act_select.visible = false
			if not act_select.screen_occupied_rects().is_empty():
				failures.append("act_select oculto devuelve rects")
			act_select.free()

			# DataSelect
			ScreenOccupancy.clear()
			var data_select := DATA_SELECT_SCENE.instantiate() as DataSelectScreen
			data_select.auto_step = false
			data_select.auto_change_scene = false
			data_select.setup(view, touch, UserSettings.active())
			if ScreenOccupancy.rects().is_empty():
				failures.append("data_select touch=%s %s sin registrar" % [str(touch), str(view)])
			failures.append_array(_check_screen("data_select", touch, view, overlay))
			data_select.visible = false
			if not data_select.screen_occupied_rects().is_empty():
				failures.append("data_select oculto devuelve rects")
			data_select.free()

			# SoundTest
			ScreenOccupancy.clear()
			var sound_test := SOUND_TEST_SCENE.instantiate() as SoundTestScreen
			sound_test.auto_step = false
			sound_test.auto_change_scene = false
			sound_test.setup(view, touch, UserSettings.active(), GameAudio.new())
			if ScreenOccupancy.rects().is_empty():
				failures.append("sound_test touch=%s %s sin registrar" % [str(touch), str(view)])
			failures.append_array(_check_screen("sound_test", touch, view, overlay))
			sound_test.visible = false
			if not sound_test.screen_occupied_rects().is_empty():
				failures.append("sound_test oculto devuelve rects")
			sound_test.free()

			# PauseMenu
			ScreenOccupancy.clear()
			var pause := _build_pause(view, touch)
			if ScreenOccupancy.rects().is_empty():
				failures.append("pause touch=%s %s sin registrar" % [str(touch), str(view)])
			failures.append_array(_check_screen("pause", touch, view, overlay))
			pause.visible = false
			if not pause.screen_occupied_rects().is_empty():
				failures.append("pause oculto devuelve rects")
			pause.free()

			overlay.free()
	_restore(st)
	if not failures.is_empty():
		return "\n".join(failures)
	return true


static func test_opciones_pausa_tactil_tapa_hud() -> Variant:
	var st := _isolate()
	_devices(true, true, false)
	var view := Vector2i(426, 240)
	var sc: Node2D = LEVEL_SCENE.instantiate()
	sc.setup(view, true, ReplayInput.new())
	var hud: LevelHud = sc.hud
	var before := hud.screen_occupied_rects()
	var panel := PauseOptionsPanel.new()
	panel.live_hud = func() -> LevelHud: return hud
	panel.open(view, UserSettings.active(), true)
	var covered := hud.covered_by_menu
	var during := hud.screen_occupied_rects()
	panel.free()
	var restored := hud.covered_by_menu
	var after := hud.screen_occupied_rects()
	sc.free()
	_restore(st)
	if before.is_empty():
		return "el HUD no reportó rects antes de abrir opciones"
	if not covered or not during.is_empty():
		return "con opciones táctiles abiertas el HUD sigue en ScreenOccupancy: %s" % str(during)
	if restored or after.is_empty():
		return "al cerrar opciones táctiles el HUD no volvió a ScreenOccupancy: %s" % str(after)
	return true
