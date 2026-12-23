class_name OptionRows
extends RefCounted
## Definición de pestañas y filas de OPTIONS, común a OptionsScreen y a las
## opciones de la pausa (A218), y qué filas salen en cada vista. Una sola
## fuente: no se duplican en las pantallas ni en las vistas.

## Fila INTERFACE (A221): solo en móvil con mando, la primera de la pestaña.
const ROW_INTERFACE := "interface"
const LABEL_INTERFACE := "INTERFACE"
const WIDEST_INTERFACE := "CLASSIC"
const LABEL_MOVE_HUD := "MOVE HUD"
## Texto de la celda del mando mientras espera un botón.
const TEXT_PRESS_BUTTON := "PRESS BUTTON"


## En móvil el teclado no se configura.
static func show_keyboard(mobile: bool) -> bool:
	return not mobile


## La vista táctil solo enseña la tabla del mando si hay uno conectado; la
## clásica la enseña siempre.
static func show_gamepad_table(touch_view: bool) -> bool:
	return TouchAvailability.has_gamepad() if touch_view else true


## Filas clásicas de CONTROLS.
static func build_row_definitions(
	include_move_hud: bool, include_back: bool = true, include_table: bool = true
) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if TouchAvailability.has_interface_option():
		rows.append({"id": ROW_INTERFACE, "label": LABEL_INTERFACE, "type": "value"})
	if include_table:
		for slot_def in UserSettings.CONTROL_SLOTS:
			rows.append({
				"id": str(slot_def["id"]),
				"label": str(slot_def["label"]),
				"type": "bind",
			})
	if include_move_hud:
		rows.append({"id": "move_hud", "label": LABEL_MOVE_HUD, "type": "move_hud"})
	if include_table:
		rows.append({"id": "reset", "label": "RESET", "type": "reset"})
	if include_back:
		rows.append({"id": "back", "label": "BACK", "type": "back"})
	return rows


## Antepone la fila INTERFACE a las filas táctiles de la pestaña CONTROLS.
static func with_interface_row(
	rows: Array[Dictionary], page: String, settings: UserSettings
) -> Array[Dictionary]:
	if page == "controls" and TouchAvailability.has_interface_option():
		rows.push_front({
			"id": ROW_INTERFACE, "label": LABEL_INTERFACE, "type": "arrows",
			"value": OptionValues.label(settings, ROW_INTERFACE), "widest": WIDEST_INTERFACE,
		})
	return rows


## Lista plana GENERAL de la pausa clásica.
static func build_pause_rows(mobile: bool, include_back: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not mobile:
		out.append({"id": "fullscreen", "label": "FULLSCREEN"})
	out.append({"id": "scaling", "label": "SCALING"})
	out.append({"id": "scanlines", "label": "SCANLINES"})
	out.append({"id": "fps_counter", "label": "FPS COUNTER"})
	if UserSettings.has_multiple_playable_characters():
		out.append({"id": "hud_style", "label": "HUD STYLE"})
	out.append({"id": "animation", "label": "ANIMATION"})
	out.append({"id": "music_volume", "label": "MUSIC"})
	out.append({"id": "sfx_volume", "label": "SFX"})
	out.append({"id": "controls", "label": "CONTROLS"})
	if include_back:
		out.append({"id": "back", "label": "BACK"})
	return out


## Pestañas y sus filas en el orden estándar (VIDEO, CONTROLS, GAME, ENGINE).
static func build_tabs(
	mobile: bool, has_touch: bool, include_back: bool = true
) -> Array[Dictionary]:
	var video_rows: Array[Dictionary] = [
		{"id": "screen_size", "label": "SCREEN SIZE", "type": "cycle"},
	]
	if not mobile:
		video_rows.append({"id": "fullscreen", "label": "FULLSCREEN", "type": "cycle"})
	video_rows.append({"id": "scaling", "label": "SCALING", "type": "cycle"})
	video_rows.append({"id": "scanlines", "label": "SCANLINES", "type": "cycle"})
	video_rows.append({"id": "fps_counter", "label": "FPS COUNTER", "type": "cycle"})
	if UserSettings.has_multiple_playable_characters():
		video_rows.append({"id": "hud_style", "label": "HUD STYLE", "type": "cycle"})
	if include_back:
		video_rows.append({"id": "back", "label": "BACK", "type": "back"})

	# MOVE HUD: el único ajuste de la subpágina táctil que también está aquí.
	var control_rows := build_row_definitions(has_touch, include_back)

	var game_rows: Array[Dictionary] = [
		{"id": "doomsday_form", "label": "DOOMSDAY FORM", "type": "cycle"},
		{"id": "super_stars", "label": "SUPER STARS", "type": "cycle"},
		{"id": "animation", "label": "ANIMATION", "type": "cycle"},
		{"id": "music_volume", "label": "MUSIC", "type": "cycle"},
		{"id": "sfx_volume", "label": "SFX", "type": "cycle"},
	]
	if include_back:
		game_rows.append({"id": "back", "label": "BACK", "type": "back"})

	var engine_rows: Array[Dictionary] = []
	if include_back:
		engine_rows.append({"id": "back", "label": "BACK", "type": "back"})

	return [
		{"id": "video", "label": "VIDEO", "rows": video_rows},
		{"id": "controls", "label": "CONTROLS", "rows": control_rows},
		{"id": "game", "label": "GAME", "rows": game_rows},
		{"id": "engine", "label": "ENGINE", "rows": engine_rows},
	]


## true si la vista táctil enseña los ajustes táctiles: en su subpágina o, sin
## mando, directamente en CONTROLS. Decide también qué restaura RESET.
static func shows_touch_settings(in_touch_page: bool) -> bool:
	return in_touch_page or not show_gamepad_table(true)


## Filas de la vista táctil (formato de OptionsTouchView) para la pestaña abierta.
static func build_touch_rows(
	tab_id: String,
	tab_rows: Array[Dictionary],
	in_touch_page: bool,
	settings: UserSettings,
	capturing_slot: String = ""
) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if in_touch_page or (tab_id == "controls" and shows_touch_settings(false)):
		rows.append(_button_row("move_controls", "MOVE CONTROLS"))
		rows.append(_button_row("move_hud", LABEL_MOVE_HUD))
		rows.append(_bar_row(settings, "button_size", "BUTTON SIZE"))
		rows.append(_bar_row(settings, "opacity", "OPACITY"))
		rows.append(_value_row(settings, "stick_mode", "STICK"))
		rows.append(_button_row("reset", "RESET"))
		return rows
	if tab_id == "controls":
		rows.append(_button_row("touch_controls", "TOUCH CONTROLS"))
		var brand := OptionsControlsTab.detect_brand()
		for slot_def in UserSettings.CONTROL_SLOTS:
			var slot_id := str(slot_def["id"])
			rows.append(_cell_row(
				settings, slot_id, str(slot_def["label"]), brand, slot_id == capturing_slot
			))
		rows.append(_button_row("reset", "RESET"))
		return rows
	for row_def in tab_rows:
		var id := str(row_def["id"])
		if str(row_def["type"]) != "cycle":
			continue
		if OptionValues.bar_spec(id) != Vector3i.ZERO:
			rows.append(_bar_row(settings, id, str(row_def["label"])))
		else:
			rows.append(_value_row(settings, id, str(row_def["label"])))
	return rows


static func _button_row(id: String, label: String) -> Dictionary:
	return {"id": id, "label": label, "type": "button"}


## Interruptor si el ajuste es ON / OFF; si no, valor con flechas.
static func _value_row(settings: UserSettings, id: String, label: String) -> Dictionary:
	var value := OptionValues.label(settings, id)
	if MenuAudio.TOGGLE_LABELS.has(value):
		return {"id": id, "label": label, "type": "switch", "value": value == "ON"}
	var widest := "DIRECTIONAL" if id == "stick_mode" else "CLASSIC"
	return {"id": id, "label": label, "type": "arrows", "value": value, "widest": widest}


static func _bar_row(settings: UserSettings, id: String, label: String) -> Dictionary:
	var spec := OptionValues.bar_spec(id)
	return {
		"id": id, "label": label, "type": "bar", "value": OptionValues.number(settings, id),
		"min": spec.x, "max": spec.y, "step": spec.z,
	}


static func _cell_row(
	settings: UserSettings,
	id: String,
	label: String,
	brand: OptionsControlsTab.GamepadBrand,
	waiting: bool
) -> Dictionary:
	var button := int(settings.joy_bindings.get(id, JOY_BUTTON_INVALID))
	var icon := "" if waiting else OptionsControlsTab.icon_path_for_button(button, brand)
	return {
		"id": id, "label": label, "type": "cell", "icon": icon, "capturing": waiting,
		"value": TEXT_PRESS_BUTTON if waiting else UserSettings.joy_display_name(button),
	}
