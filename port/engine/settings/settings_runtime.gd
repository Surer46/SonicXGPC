extends Node
## Autoload que carga y aplica los ajustes del usuario al arrancar (A77),
## también cuando se abre un nivel directamente, y monta la capa de
## scanlines y contador de FPS sobre todo el juego.

var overlay: ScreenOverlay = null


func _ready() -> void:
	var settings := UserSettings.active()
	settings.load_from(ScreenMode.config_path)
	settings.apply_all(get_window(), OS.get_cmdline_user_args(), OS.has_feature("mobile"))
	overlay = ScreenOverlay.new()
	overlay.name = "ScreenOverlay"
	add_child(overlay)


func _input(event: InputEvent) -> void:
	TouchAvailability.observe_input(event)
