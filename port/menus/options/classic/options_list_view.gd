class_name OptionsListView
extends Node2D
## Base de las vistas clásicas de opciones (pantalla y pausa): la lista de filas
## o la tabla de CONTROLS, su desplazamiento y el mantener pulsado.
##
## Cada vista pone sus filas, las coloca y reparte la entrada.

## Cursor: dx y dy valen -1, 0 o 1.
signal cursor_requested(dx: int, dy: int)
signal accept_requested
signal back_requested
signal row_clicked(row: int)
signal arrow_clicked(row: int, delta: int)
## Clic en la tabla de CONTROLS. activated: hay que actuar sobre la fila; si no,
## empezó una captura.
signal controls_clicked(activated: bool)
## Peticiones de la tabla de CONTROLS.
signal controls_settings_changed
signal move_hud_requested
signal controls_back_requested

var _view := UiStyle.MENU_VIEW_WIDE
var _rows: Array[Dictionary] = []
var _option_rows: Array[UiOptionRow] = []
var _controls: OptionsControlsTab = null
var _list_scroll_active := false
var _visible_count := 0
var _retired: Array[Node] = []
var _hold := UiHoldRepeat.new()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		flush_retired()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_hold.stop()


## Libera las filas retiradas (no se hace al retirarlas: pueden estar avisando).
func flush_retired() -> void:
	var pending := _retired.duplicate()
	_retired.clear()
	for node in pending:
		if is_instance_valid(node):
			node.free()


func set_layout(view_size: Vector2i, _header_bottom: int = 0) -> void:
	_view = view_size


## La fila elegida ha quedado fuera de la parte desplazada que se ve.
func needs_scroll_to(selected_row: int, scroll_offset: int) -> bool:
	if not _list_scroll_active or _option_rows.is_empty():
		return false
	var sel := clampi(selected_row, 0, _option_rows.size() - 1)
	return sel < scroll_offset or sel >= scroll_offset + _visible_count


## Un tick: con una barra elegida, mantener pulsado sigue cambiándola.
func step() -> void:
	var delta := _hold.step()
	if delta != 0 and _option_rows.any(func(r: UiOptionRow) -> bool:
			return r.visible and r.selected and r.has_bar()):
		cursor_requested.emit(delta, 0)


func controls_tab() -> OptionsControlsTab:
	return _controls


func row_count() -> int:
	return _controls.row_count() if _controls != null else _rows.size()


func option_row(row_id: String) -> UiOptionRow:
	for i in _option_rows.size():
		if str(_rows[i]["id"]) == row_id:
			return _option_rows[i]
	return null
