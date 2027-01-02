class_name OptionRows
extends RefCounted
## Definición de pestañas y filas de OPTIONS, común a OptionsScreen y a las
## opciones de la pausa (A218), y qué filas salen en cada vista. Una sola
## fuente: no se duplican en las pantallas ni en las vistas.

## Fila INTERFACE (A221): solo en móvil con mando, la última de vídeo.
const ROW_INTERFACE := "interface"
const LABEL_INTERFACE := "INTERFACE"
const LABEL_MOVE_HUD := "MOVE HUD"
## Texto de la celda del mando mientras espera un botón.
const TEXT_PRESS_BUTTON := "PRESS BUTTON"
const ROW_FPS_COUNTER := "fps_counter"
const ROW_GLOBAL_HUD := "global_hud_style"
const ROW_HUD_LEVELS := "hud_levels"
const ROW_HUD_SPECIAL := "hud_special"
const ROW_HUD_BONUS := "hud_bonus"
const ROW_HUD_STYLE := "hud_style"
const ROW_EFFECT_HUD := "effect_hud_style"
const ROW_EFFECT_HUD_SIDE := "effect_hud_side"
const ROW_MOVE_HUD := "move_hud"
## Abre el editor con el contador (A343).
const ROW_MOVE_FPS := "move_fps"
## Sangría de una subopción ("sub": true) en todas las vistas.
const SUB_INDENT := 12


static func indent_of(row: Dictionary) -> int:
	return SUB_INDENT if bool(row.get("sub", false)) else 0


## POSITION y MOVE solo existen con FPS COUNTER encendido (A243, A343).
static func _append_fps_rows(rows: Array[Dictionary], settings: UserSettings) -> void:
	rows.append({"id": ROW_FPS_COUNTER, "label": "FPS COUNTER", "type": "cycle"})
	var current := settings if settings != null else UserSettings.active()
	if current.fps_counter:
		rows.append({"id": "fps_position", "label": "POSITION", "type": "cycle", "sub": true})
		rows.append({"id": ROW_MOVE_FPS, "label": "MOVE", "type": "move_fps", "sub": true})


## HUD STYLE (varios personajes y LEVELS distinto de CLASSIC) y EFFECT HUD
## STYLE (A567) con su POSITION si está en modo compacto.
static func _append_hud_rows(rows: Array[Dictionary], settings: UserSettings) -> void:
	var current := settings if settings != null else UserSettings.active()
	if UserSettings.has_multiple_playable_characters() \
			and current.hud_levels != UserSettings.HudTheme.CLASSIC:
		rows.append({"id": ROW_HUD_STYLE, "label": "HUD STYLE", "type": "cycle"})
	rows.append({"id": ROW_EFFECT_HUD, "label": "EFFECT HUD STYLE", "type": "cycle"})
	if current.effect_hud_style == UserSettings.EffectHudStyle.COMPACT:
		rows.append({"id": ROW_EFFECT_HUD_SIDE, "label": "POSITION", "type": "cycle", "sub": true})


## Filas de la pestaña HUD en el orden estándar.
static func _build_hud_tab_rows(
	has_touch: bool, include_back: bool, settings: UserSettings
) -> Array[Dictionary]:
	var rows: Array[Dictionary] = [
		{"id": ROW_GLOBAL_HUD, "label": "GLOBAL HUD STYLE", "type": "cycle"},
		{"id": ROW_HUD_LEVELS, "label": "LEVELS", "type": "cycle", "sub": true},
		{"id": ROW_HUD_SPECIAL, "label": "SPECIAL STAGES", "type": "cycle", "sub": true},
		{"id": ROW_HUD_BONUS, "label": "BONUS STAGES", "type": "cycle", "sub": true},
	]
	_append_hud_rows(rows, settings)
	if has_touch:
		rows.append({"id": ROW_MOVE_HUD, "label": LABEL_MOVE_HUD, "type": "move_hud"})
	if include_back:
		rows.append({"id": "back", "label": "BACK", "type": "back"})
	return rows


## En móvil el teclado no se configura.
static func show_keyboard(mobile: bool) -> bool:
	return not mobile


## La vista táctil solo enseña la tabla del mando si hay uno conectado; la
## clásica la enseña siempre.
static func show_gamepad_table(touch_view: bool) -> bool:
	return TouchAvailability.has_gamepad() if touch_view else true


## ¿Algún personaje elegible usa el botón de cambio?
static func _swap_used(characters: Array) -> bool:
	for entry in CharacterCatalog.all_characters(characters):
		if bool(entry["jugable"]) and CharacterFactory.create(
				CharacterCatalog.code_of(str(entry["id"]), characters)).has_swap_use():
			return true
	return false


## Casillas reasignables que se enseñan: la de cambio solo si algún personaje
## elegible la usa.
static func control_slots(characters: Array = CharacterCatalog.CHARACTERS) -> Array[Dictionary]:
	var swap_used := _swap_used(characters)
	var out: Array[Dictionary] = []
	for slot_def: Dictionary in UserSettings.CONTROL_SLOTS:
		if swap_used or not bool(slot_def.get("swap", false)):
			out.append(slot_def)
	return out


## Filas clásicas de CONTROLS.
static func build_row_definitions(
	include_move_hud: bool, include_back: bool = true, include_table: bool = true
) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if include_table:
		for slot_def in control_slots():
			rows.append({
				"id": str(slot_def["id"]),
				"label": str(slot_def["label"]),
				"type": "bind",
			})
	if include_move_hud:
		rows.append({"id": ROW_MOVE_HUD, "label": LABEL_MOVE_HUD, "type": "move_hud"})
	if include_table:
		rows.append({"id": "reset", "label": "RESET", "type": "reset"})
	if include_back:
		rows.append({"id": "back", "label": "BACK", "type": "back"})
	return rows


## Lista plana GENERAL de la pausa clásica.
static func build_pause_rows(
	mobile: bool, include_back: bool, settings: UserSettings = null
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not mobile:
		out.append({"id": "fullscreen", "label": "FULLSCREEN"})
	out.append({"id": "scaling", "label": "SCALING"})
	out.append({"id": "scanlines", "label": "SCANLINES"})
	_append_fps_rows(out, settings)
	out.append({"id": ROW_GLOBAL_HUD, "label": "GLOBAL HUD STYLE"})
	out.append({"id": ROW_EFFECT_HUD, "label": "EFFECT HUD STYLE"})
	var current := settings if settings != null else UserSettings.active()
	if current.effect_hud_style == UserSettings.EffectHudStyle.COMPACT:
		out.append({"id": ROW_EFFECT_HUD_SIDE, "label": "POSITION", "sub": true})
	if TouchAvailability.has_interface_option():
		out.append({"id": ROW_INTERFACE, "label": LABEL_INTERFACE})
	out.append({"id": "animation", "label": "ANIMATION"})
	out.append({"id": "camera", "label": "CAMERA"})
	out.append({"id": "music_volume", "label": "MUSIC"})
	out.append({"id": "sfx_volume", "label": "SFX"})
	out.append({"id": "controls", "label": "CONTROLS"})
	if include_back:
		out.append({"id": "back", "label": "BACK"})
	return out


## ¿Peak Panic (o la zona indicada) se puede jugar en esta versión?
static func _zone_playable(zone_id: String) -> bool:
	for zone: Dictionary in ActCatalog.available_zones(
			ActCatalog.ZONES, true, GameProgress.is_debug_build()):
		if str(zone["id"]) == zone_id:
			return true
	return false


## Pestañas y sus filas en el orden estándar (VIDEO, HUD, CONTROLS, GAME, ENGINE).
static func build_tabs(
	mobile: bool,
	has_touch: bool,
	include_back: bool = true,
	settings: UserSettings = null,
	in_game: bool = false
) -> Array[Dictionary]:
	var video_rows: Array[Dictionary] = [
		{"id": "screen_size", "label": "SCREEN SIZE", "type": "cycle"},
	]
	if not mobile:
		video_rows.append({"id": "fullscreen", "label": "FULLSCREEN", "type": "cycle"})
	video_rows.append({"id": "scaling", "label": "SCALING", "type": "cycle"})
	video_rows.append({"id": "scanlines", "label": "SCANLINES", "type": "cycle"})
	_append_fps_rows(video_rows, settings)
	if TouchAvailability.has_interface_option():
		video_rows.append({"id": ROW_INTERFACE, "label": LABEL_INTERFACE, "type": "cycle"})
	if include_back:
		video_rows.append({"id": "back", "label": "BACK", "type": "back"})

	var hud_rows := _build_hud_tab_rows(has_touch, include_back, settings)

	# MOVE HUD: el único ajuste de la subpágina táctil que también está aquí.
	var control_rows := build_row_definitions(has_touch, include_back)

	var game_rows: Array[Dictionary] = [
		{"id": "super_stars", "label": "SUPER STARS", "type": "cycle"},
		{"id": "super_cancel", "label": "SUPER CANCEL", "type": "cycle"},
	]
	if _swap_used(CharacterCatalog.CHARACTERS):
		game_rows.append(
				{"id": "tails_flight_cancel", "label": "TAILS FLIGHT CANCEL", "type": "cycle"})
	game_rows.append_array([
		{"id": "animation", "label": "ANIMATION", "type": "cycle"},
		{"id": "camera", "label": "CAMERA", "type": "cycle"},
	])
	if not in_game:
		if _zone_playable("peak_panic"):
			game_rows.append(
					{"id": "background_style", "label": "PEAK PANIC BG", "type": "cycle"})
		game_rows.append(
				{"id": "sprite_style", "label": "SPRITES", "type": "cycle"})
		game_rows.append(
				{"id": "jump_style", "label": "JUMP STYLE", "type": "cycle"})
	game_rows.append_array([
		{"id": "music_volume", "label": "MUSIC", "type": "cycle"},
		{"id": "sfx_volume", "label": "SFX", "type": "cycle"},
	])
	if include_back:
		game_rows.append({"id": "back", "label": "BACK", "type": "back"})

	var engine_rows: Array[Dictionary] = []
	if include_back:
		engine_rows.append({"id": "back", "label": "BACK", "type": "back"})

	return [
		{"id": "video", "label": "VIDEO", "rows": video_rows},
		{"id": "hud", "label": "HUD", "rows": hud_rows},
		{"id": "controls", "label": "CONTROLS", "rows": control_rows},
		{"id": "game", "label": "GAME", "rows": game_rows},
		{"id": "engine", "label": "ENGINE", "rows": engine_rows},
	]


## Filas de la vista táctil (formato de OptionsTouchView) para la pestaña abierta.
static func build_touch_rows(
	tab_id: String,
	tab_rows: Array[Dictionary],
	settings: UserSettings,
	capturing_slot: String = ""
) -> Array[Dictionary]:
	if tab_id == "controls":
		return _touch_control_rows(settings, capturing_slot)
	var rows: Array[Dictionary] = []
	for row_def in tab_rows:
		var id := str(row_def["id"])
		if id == ROW_MOVE_FPS or id == ROW_MOVE_HUD:
			rows.append(_button_row(id, str(row_def["label"])))
		elif str(row_def["type"]) != "cycle":
			continue
		elif OptionValues.bar_spec(id) != Vector3i.ZERO:
			rows.append(_bar_row(settings, id, str(row_def["label"])))
		else:
			rows.append(_value_row(settings, id, str(row_def["label"])))
		rows[-1]["sub"] = bool(row_def.get("sub", false))
	return rows


## CONTROLS táctil: los ajustes táctiles y, con mando, su tabla. Manejando con el
## mando la tabla va primero. Con las dos partes hay un RESET por cada una:
## "reset" restaura lo táctil y "reset_pad" el mando.
static func _touch_control_rows(
	settings: UserSettings, capturing_slot: String
) -> Array[Dictionary]:
	var has_table := show_gamepad_table(true)
	var rows: Array[Dictionary] = [
		_button_row("move_controls", "MOVE CONTROLS"),
		_button_row("move_hud", LABEL_MOVE_HUD),
		_bar_row(settings, "button_size", "BUTTON SIZE"),
		_bar_row(settings, "opacity", "OPACITY"),
		_value_row(settings, "control_style", "CONTROLS STYLE"),
		_value_row(settings, "stick_mode", "STICK"),
		_button_row("reset", "RESET TOUCH" if has_table else "RESET"),
	]
	if not has_table:
		return rows
	var table: Array[Dictionary] = []
	var brand := GamepadIcons.detect_brand()
	for slot_def in control_slots():
		var slot_id := str(slot_def["id"])
		table.append(_cell_row(
			settings, slot_id, str(slot_def["label"]), brand, slot_id == capturing_slot
		))
	table.append(_button_row("reset_pad", "RESET GAMEPAD"))
	if TouchAvailability.show_cursor():
		return table + rows
	return rows + table


static func _button_row(id: String, label: String) -> Dictionary:
	return {"id": id, "label": label, "type": "button"}


## Interruptor si el ajuste es ON / OFF; si no, valor con flechas.
static func _value_row(settings: UserSettings, id: String, label: String) -> Dictionary:
	var value := OptionValues.label(settings, id)
	if MenuAudio.TOGGLE_LABELS.has(value):
		return {"id": id, "label": label, "type": "switch", "value": value == "ON"}
	var widest := "CLASSIC"
	if id == "stick_mode":
		widest = "DIRECTIONAL"
	elif id == "fps_position":
		widest = "BOTTOM RIGHT"
	elif id == "control_style":
		for style: Dictionary in TouchStyle.STYLES.values():
			if str(style["label"]).length() > widest.length():
				widest = str(style["label"])
	elif id == "background_style":
		widest = "ORIGINAL"
	elif id == ROW_GLOBAL_HUD or id in UserSettings.HUD_MODE_PROPERTIES:
		widest = "CUSTOM" if id == ROW_GLOBAL_HUD else "CLASSIC"
		for theme_name: String in UserSettings.HUD_THEME_NAMES.keys():
			var upper := theme_name.to_upper()
			if upper.length() > widest.length():
				widest = upper
	elif id == ROW_EFFECT_HUD:
		widest = "COMPACT"
	elif id == ROW_EFFECT_HUD_SIDE:
		widest = "TOP RIGHT"
	return {"id": id, "label": label, "type": "arrows", "value": value, "widest": widest}


static func _bar_row(settings: UserSettings, id: String, label: String) -> Dictionary:
	var spec := OptionValues.bar_spec(id)
	return {
		"id": id, "label": label, "type": "bar", "value": OptionValues.number(settings, id),
		"min": spec.x, "max": spec.y, "step": spec.z,
		# El volumen se oye mientras se arrastra; lo demás, al soltar.
		"live": id == "music_volume" or id == "sfx_volume",
	}


static func _cell_row(
	settings: UserSettings,
	id: String,
	label: String,
	brand: GamepadIcons.Brand,
	waiting: bool
) -> Dictionary:
	var button := int(settings.joy_bindings.get(id, JOY_BUTTON_INVALID))
	var icon := "" if waiting else GamepadIcons.icon_path_for_button(button, brand)
	return {
		"id": id, "label": label, "type": "cell", "icon": icon, "capturing": waiting,
		"value": TEXT_PRESS_BUTTON if waiting else UserSettings.joy_display_name(button),
	}
