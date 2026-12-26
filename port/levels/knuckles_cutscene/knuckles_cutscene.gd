class_name KnucklesCutscene
extends CutsceneScene
## Escena de la cinemática de Knuckles antes de Final Fall 1 (A348).
##
## Conecta KnucklesCutsceneSim con KnucklesCutsceneView, el audio (música
## Knuckles Cutscene al 64 % y efecto Eggmobile) y el aviso SKIP adaptable.

const SCENE_PATH := "res://levels/knuckles_cutscene/knuckles_cutscene.tscn"
const FINAL_FALL_1_SCENE := "res://levels/final_fall/act_1/final_fall_1.tscn"

var _seed: int = KnucklesCutsceneSim.DEFAULT_SEED
var _main_assets: FlightSceneAssets = null
var _de_assets: FlightSceneAssets = null


func prewarm_paths() -> Dictionary:
	return {
		"collision": "",
		"json": [KnucklesCutsceneSim.ESCENA_JSON_PATH,
				KnucklesCutsceneSim.DEATH_EGG_JSON_PATH],
		"textures": KnucklesCutsceneView.texture_paths,
		"audio": [KnucklesCutsceneSim.MUSIC_ID, KnucklesCutsceneSim.SFX_EGGMOBILE],
	}


func setup(
	p_size: Vector2i = Vector2i.ZERO,
	_p_mobile: Variant = null,
	p_audio: GameAudio = null,
	p_seed: int = KnucklesCutsceneSim.DEFAULT_SEED
) -> bool:
	if not _setup_done and _mount == null:
		_seed = p_seed
	return _setup_scene(p_size, p_audio)


func sim() -> KnucklesCutsceneSim:
	return _sim as KnucklesCutsceneSim


func view() -> KnucklesCutsceneView:
	return _view as KnucklesCutsceneView


func _scene_path() -> String:
	return SCENE_PATH


func _mount_warmup_frames() -> int:
	return 0


func _music_id() -> String:
	return KnucklesCutsceneSim.MUSIC_ID


func _prepare_scene() -> void:
	var s := KnucklesCutsceneSim.new()
	s.reset(_seed)
	s.set_view_width(float(view_size.x))
	s.finished.connect(_finish)
	_sim = s
	_main_assets = FlightSceneAssets.load_from_json(KnucklesCutsceneSim.ESCENA_JSON_PATH)
	_de_assets = FlightSceneAssets.load_from_json(KnucklesCutsceneSim.DEATH_EGG_JSON_PATH)


func _build_view() -> void:
	var v := KnucklesCutsceneView.new()
	v.name = "CutsceneView"
	add_child(v)
	_view = v
	if not v.setup(sim(), view_size, _main_assets, _de_assets):
		push_warning("knuckles_cutscene: no se pudo construir la vista")


func _next_scene_path() -> String:
	var next_path := FINAL_FALL_1_SCENE
	if MenuRoutes.launched_act_scene == scene_file_path:
		MenuRoutes.launched_act_scene = next_path
	return next_path


func _layout_scene() -> void:
	var s := sim()
	if s != null:
		s.set_view_width(float(view_size.x))
