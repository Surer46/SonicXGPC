class_name DeathEggFall
extends CutsceneScene
## Escena de la cinemática Death Egg Fall (A101, A114).
##
## Va entre The Doomsday y Final Fall Acto 1. Conecta DeathEggFallSim con
## DeathEggFallView, el audio (música sin bucle, volumen y efectos) y el aviso
## SKIP adaptable (SkipHint).

const SCENE_PATH := "res://levels/the_doomsday/death_egg_fall/death_egg_fall.tscn"
const THE_DOOMSDAY_SCENE := "res://levels/the_doomsday/flight/the_doomsday.tscn"
const BACKGROUND_COLOR := Color8(64, 64, 224)
const Z_BACKGROUND := -100
## Fundidos lentos a negro al enlazar con una segunda cinemática (A352).
const SECOND_CUTSCENE_FADE_OUT_TICKS := 60
const SECOND_CUTSCENE_END_DARKEN_FRAMES := 10
const SECOND_CUTSCENE_SKIP_DARKEN_FRAMES := 45

var _tick: int = 0
var _background: ColorRect = null
var _assets: FlightSceneAssets = null
var _to_second_cutscene: bool = false


## Lo que LevelGate carga en hilo antes de que haga falta (A245).
func prewarm_paths() -> Dictionary:
	return {
		"collision": "",
		"json": [DeathEggFallSim.ESCENA_JSON_PATH],
		"textures": DeathEggFallView.texture_paths,
		"audio": [DeathEggFallSim.MUSIC_ID, DeathEggFallSim.SFX_METAL_ENTRY,
				DeathEggFallSim.SFX_LASER_1, DeathEggFallSim.SFX_LASER_2],
	}


## Arma la escena. Idempotente: si ya está armada no repite la configuración.
func setup(
	p_size: Vector2i = Vector2i.ZERO,
	_p_mobile: Variant = null,
	p_audio: GameAudio = null
) -> bool:
	return _setup_scene(p_size, p_audio)


func tick_count() -> int:
	return _tick


func background_rect() -> ColorRect:
	return _background


func sim() -> DeathEggFallSim:
	return _sim as DeathEggFallSim


func view() -> DeathEggFallView:
	return _view as DeathEggFallView


func _scene_path() -> String:
	return SCENE_PATH


func _entry_fade_color() -> Color:
	return DeathEggFallSim.FADE_COLOR


func _music_id() -> String:
	return DeathEggFallSim.MUSIC_ID


func _prepare_scene() -> void:
	_background = ColorRect.new()
	_background.name = "Background"
	_background.color = BACKGROUND_COLOR
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.z_index = Z_BACKGROUND
	add_child(_background)
	_sim = DeathEggFallSim.new()
	_to_second_cutscene = _has_second_cutscene()
	if _to_second_cutscene:
		sim().set_fade_out_ticks(SECOND_CUTSCENE_FADE_OUT_TICKS)
	_assets = FlightSceneAssets.load_from_json(DeathEggFallSim.ESCENA_JSON_PATH)


func _build_view() -> void:
	var v := DeathEggFallView.new()
	v.name = "CutsceneView"
	add_child(v)
	_view = v
	if not v.setup(sim(), view_size, _assets):
		push_warning("death_egg_fall: no se pudo construir la vista")
		return
	v.preload_textures()


func _step_sim() -> int:
	var s := sim()
	if s == null:
		return -1
	s.step()
	_apply_music_volume(s.music_volume())
	_tick += 1
	return s.real_tick()


func _cutscene_done() -> bool:
	var s := sim()
	return s != null and s.is_finished()


func _has_second_cutscene() -> bool:
	return scene_file_path != "" \
			and MenuRoutes.launched_act_scene == scene_file_path \
			and CharacterCatalog.second_cutscene(MenuRoutes.launched_character_id) != ""


func _exit_darken_frames(skipped: bool) -> int:
	if not _to_second_cutscene:
		return 0
	return SECOND_CUTSCENE_SKIP_DARKEN_FRAMES if skipped else SECOND_CUTSCENE_END_DARKEN_FRAMES


func _next_scene_path() -> String:
	var next_path := ActCatalog.next_act_scene(THE_DOOMSDAY_SCENE)
	# Como comienzo de una partida, la cinemática es lo que lanzó el menú: si el
	# personaje tiene segunda cinemática pasa por ella; si no, el acto hereda la
	# partida.
	if MenuRoutes.launched_act_scene == scene_file_path:
		var second := CharacterCatalog.second_cutscene(MenuRoutes.launched_character_id)
		if second != "":
			next_path = second
		MenuRoutes.launched_act_scene = next_path
	return next_path


func _layout_scene() -> void:
	if _background != null:
		_background.position = Vector2.ZERO
		_background.size = Vector2(view_size)
	# Las nubes, el Tornado y Metal Sonic entran desde fuera de la vista.
	var s := sim()
	if s != null:
		s.set_side_band(DeathEggFallView.side_band(view_size.x))
