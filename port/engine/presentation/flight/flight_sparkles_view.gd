class_name FlightSparklesView
extends Node2D
## Vista de destellos del jugador en vuelo (A104 / A109 / A127 / A263). Solo
## decide cuál de las dos está activa:
## - Forma Hyper: estrellas de HyperStars alrededor de Sonic.
## - Forma Super (opcional, UserSettings.super_stars): la estrella de
##   SuperStars, que se queda atrás.
##
## SOLO DIBUJO: lee FlightPlayer y UserSettings, nunca modifica la simulación.

const DEFAULT_SPARKLE_HANDLE := SparkleTextures.STAR_HANDLE

const HYPER_CENTER_OFFSET := Vector2(-4.0, -6.0)
const SUPER_CENTER_OFFSET := Vector2(0.0, -6.0)

var player: FlightPlayer = null
var hyper_stars: HyperStars = null
var super_stars: SuperStars = null
var hyper_enabled: bool = true
var super_stars_enabled: bool = true


func setup(_p_assets: FlightSceneAssets, p_player: FlightPlayer, p_scene_json_path: String = "") -> bool:
	if p_player == null:
		return false
	player = p_player

	if hyper_stars == null:
		hyper_stars = HyperStars.new()
		hyper_stars.name = "HyperStars"
		add_child(hyper_stars)
	if super_stars == null:
		super_stars = SuperStars.new()
		super_stars.name = "SuperStars"
		add_child(super_stars)
	if not hyper_stars.setup(p_scene_json_path) or not super_stars.setup(p_scene_json_path):
		return false
	UserSettings.subscribe(self, _on_settings_changed)

	hyper_enabled = HyperPalette.is_hyper()
	super_stars_enabled = UserSettings.is_super_stars_enabled()

	hyper_stars.reset()
	super_stars.reset()
	_step_hyper()
	_step_super()
	return true


func _on_settings_changed() -> void:
	var new_hyper := HyperPalette.is_hyper()
	var form_changed := new_hyper != hyper_enabled
	hyper_enabled = new_hyper
	super_stars_enabled = UserSettings.is_super_stars_enabled()
	if form_changed:
		hyper_stars.reset()
		_step_hyper()
	if hyper_enabled or not super_stars_enabled:
		super_stars.reset()


## Avanza un tick de dibujo (60 Hz) leyendo el estado de FlightPlayer.
func tick() -> void:
	if not is_instance_valid(player) or super_stars == null:
		return
	_step_hyper()
	_step_super()


func _should_show_stars() -> bool:
	if not is_instance_valid(player) or player.gone:
		return false
	match player.state:
		FlightPlayer.State.ENTERING:
			return player.entry_phase != FlightPlayer.EntryPhase.WAITING_BOSS
		FlightPlayer.State.ACTIVE:
			return true
		FlightPlayer.State.VICTORY:
			return not player.victory_exited_screen
		_:
			return false


func _step_hyper() -> void:
	hyper_stars.tick(hyper_center(), hyper_enabled and _should_show_stars())


func _step_super() -> void:
	super_stars.tick(super_center(), not hyper_enabled and super_stars_enabled and _should_show_stars())


func hyper_center() -> Vector2:
	return _player_center(HYPER_CENTER_OFFSET)


func super_center() -> Vector2:
	return _player_center(SUPER_CENTER_OFFSET)


func _player_center(offset: Vector2) -> Vector2:
	if not is_instance_valid(player):
		return Vector2.ZERO
	return Vector2(roundi(player.x_px()), roundi(player.collision_y_px())) + offset


func visible_hyper_count() -> int:
	return hyper_stars.visible_count() if hyper_stars != null else 0


func visible_super_count() -> int:
	return super_stars.visible_count() if super_stars != null else 0
