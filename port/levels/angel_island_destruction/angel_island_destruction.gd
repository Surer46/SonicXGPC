class_name AngelIslandDestruction
extends CutsceneScene
## Escena de la cinemática The Destruction of Angel Island (A228).
##
## Va tras Final Fall Acto 2. Conecta AngelIslandDestructionSim con
## AngelIslandDestructionView, el audio (sin música, solo efectos de la demo y
## boom del Tornado) y el aviso SKIP adaptable (SkipHint).

const SCENE_PATH := "res://levels/angel_island_destruction/angel_island_destruction.tscn"
const FINAL_FALL_2_SCENE := "res://levels/final_fall/act_2/final_fall_2.tscn"

var _seed: int = AngelIslandDestructionData.DEFAULT_SEED
var _demo_assets: FlightSceneAssets = null
var _complete_assets: FlightSceneAssets = null


## Lo que LevelGate carga en hilo antes de que haga falta (A245).
func prewarm_paths() -> Dictionary:
	return {
		"collision": "",
		"json": [AngelIslandDestructionData.DEMO_ESCENA_JSON,
				AngelIslandDestructionData.COMPLETE_ESCENA_JSON],
		"textures": AngelIslandDestructionView.texture_paths,
		"audio": [SampleNames.AID_GLOW, SampleNames.AID_FINAL_FLASH,
				SampleNames.AID_FRAGMENT, SampleNames.AID_TORNADO_BOOM],
	}


func setup(
	p_size: Vector2i = Vector2i.ZERO,
	_p_mobile: Variant = null,
	p_audio: GameAudio = null,
	p_seed: int = AngelIslandDestructionData.DEFAULT_SEED
) -> bool:
	if not _setup_done and _mount == null:
		_seed = p_seed
	return _setup_scene(p_size, p_audio)


func sim() -> AngelIslandDestructionSim:
	return _sim as AngelIslandDestructionSim


func view() -> AngelIslandDestructionView:
	return _view as AngelIslandDestructionView


func _scene_path() -> String:
	return SCENE_PATH


func _entry_fade_color() -> Color:
	return Color.WHITE


func _prepare_scene() -> void:
	var s := AngelIslandDestructionSim.new()
	s.reset(_seed)
	s.finished.connect(_finish)
	_sim = s
	_demo_assets = FlightSceneAssets.load_from_json(AngelIslandDestructionData.DEMO_ESCENA_JSON)
	_complete_assets = FlightSceneAssets.load_from_json(
			AngelIslandDestructionData.COMPLETE_ESCENA_JSON)
	if _audio != null and is_instance_valid(_audio):
		_audio.stop_music()


func _build_view() -> void:
	var v := AngelIslandDestructionView.new()
	v.name = "CutsceneView"
	add_child(v)
	_view = v
	if not v.setup(sim(), view_size, _demo_assets, _complete_assets):
		push_warning("angel_island_destruction: no se pudo construir la vista")


func _next_scene_path() -> String:
	return MenuRoutes.consume_cutscene_return()
