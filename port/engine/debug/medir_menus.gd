extends SceneTree
## Mide la apertura de cada menú (A136): título -> menú principal -> cada
## pantalla y vuelta, con el peor fotograma de cada paso. Menos de 30 s.
##
## Uso (desde la raíz del repo):
##   Godot --headless --path port --script res://engine/debug/medir_menus.gd -- --sin-precarga
##   Godot --headless --path port --script res://engine/debug/medir_menus.gd
##
## --sin-precarga mide el comportamiento sin ScenePreloader; sin el flag, arranca
## la precarga en el título, espera a que acabe y mide los pasos.
## El cambio de escena se mide de dos formas: lo que tarda la llamada y el peor
## delta de fotograma de los siguientes SETTLE_FRAMES (incluye instanciar y el
## _ready de la pantalla nueva).

const SETTLE_FRAMES := 12
const MAX_SECONDS := 25.0
const TEST_CONFIG := "user://medir_menus_settings.cfg"

var _preload := true
var _steps: Array[Dictionary] = []
var _step := -1
var _settle := 0
var _worst_ms := 0.0
var _change_ms := 0.0
var _rows: Array[Dictionary] = []
var _phase := "boot_settle"
var _clock := 0.0
var _preload_start_us := 0
var _preload_ms := 0.0
var _done := false


func _initialize() -> void:
	# No tocar la configuración real del usuario.
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	_preload = not OS.get_cmdline_user_args().has("--sin-precarga")
	_steps = [
		{"label": "TITULO -> MENU", "target": MenuRoutes.MAIN_MENU_SCENE},
		{"label": "MENU -> OPCIONES", "target": MenuRoutes.OPTIONS_SCENE},
		{"label": "OPCIONES -> MENU", "target": MenuRoutes.MAIN_MENU_SCENE},
		{"label": "MENU -> ACT SELECT", "target": MenuRoutes.ACT_SELECT_SCENE},
		{"label": "ACT SELECT -> MENU", "target": MenuRoutes.MAIN_MENU_SCENE},
		{"label": "MENU -> DATA SELECT", "target": MenuRoutes.DATA_SELECT_SCENE},
		{"label": "DATA SELECT -> MENU", "target": MenuRoutes.MAIN_MENU_SCENE},
		{"label": "MENU -> SOUND TEST", "target": MenuRoutes.SOUND_TEST_SCENE},
		{"label": "SOUND TEST -> MENU", "target": MenuRoutes.MAIN_MENU_SCENE},
	]
	change_scene_to_file(MenuRoutes.TITLE_SCENE)


func _process(delta: float) -> bool:
	if _done:
		return true
	_clock += delta
	if _clock > MAX_SECONDS:
		_print_table("TIEMPO AGOTADO")
		_finish(1)
		return true
	var dt_ms := delta * 1000.0
	match _phase:
		"boot_settle":
			_settle += 1
			if _settle >= SETTLE_FRAMES:
				if _preload:
					_preload_start_us = Time.get_ticks_usec()
					ScenePreloader.start([], true)
					_phase = "preload"
				else:
					_begin_step()
		"preload":
			ScenePreloader.advance()
			if ScenePreloader.is_finished():
				_preload_ms = (Time.get_ticks_usec() - _preload_start_us) / 1000.0
				_begin_step()
		"settle":
			_worst_ms = maxf(_worst_ms, dt_ms)
			_settle += 1
			if _settle >= SETTLE_FRAMES:
				_rows.append({
					"label": str(_steps[_step]["label"]),
					"change": _change_ms,
					"worst": maxf(_worst_ms, _change_ms),
				})
				_begin_step()
	return _done


func _begin_step() -> void:
	_step += 1
	if _step >= _steps.size():
		_print_table("")
		_finish(0)
		return
	_worst_ms = 0.0
	_settle = 0
	var t0 := Time.get_ticks_usec()
	var err := change_scene_to_file(str(_steps[_step]["target"]))
	_change_ms = (Time.get_ticks_usec() - t0) / 1000.0
	if err != OK:
		push_warning("medir_menus: no se pudo abrir %s (error %d)" % [_steps[_step]["target"], err])
	_phase = "settle"


func _print_table(note: String) -> void:
	print("")
	print("== Menús %s ==" % ("con precarga" if _preload else "sin precarga"))
	if note != "":
		print(note)
	print("%-24s %10s %18s" % ["paso", "cambio ms", "peor fotograma ms"])
	for row in _rows:
		print("%-24s %10.1f %18.1f" % [str(row["label"]), float(row["change"]), float(row["worst"])])
	if _preload:
		print("precarga: %.1f ms" % _preload_ms)
	print("")


func _finish(code: int) -> void:
	if _done:
		return
	_done = true
	DirAccess.remove_absolute(TEST_CONFIG)
	quit(code)
