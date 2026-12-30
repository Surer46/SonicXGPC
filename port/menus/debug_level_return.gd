class_name DebugLevelReturn
extends Node
## Retorno rápido con F1 a Act Select desde niveles abiertos por el menú (A88).
##
## Solo existe y actúa en compilaciones de depuración (GameProgress.is_debug_build()).
## No se arma en replays ni en pruebas de simulación porque solo lo activan los
## menús al lanzar un nivel. Vive fuera de port/engine/simulation.

signal return_requested(scene_path: String)

const NODE_NAME := "DebugLevelReturn"
## El registro vive en engine/debug, que las demos no exportan: se carga por ruta
## y nunca por su nombre de clase, o los menús no cargarían donde falta.
const RECORDER_SCRIPT := "res://engine/debug/play_recorder.gd"
const RECORDER_NODE_NAME := "PlayRecorder"

static var _instance: DebugLevelReturn = null

var armed: bool = false
var auto_change_scene: bool = true
var target_scene_path: String = MenuRoutes.ACT_SELECT_SCENE


static func arm_for_level(tree: SceneTree) -> DebugLevelReturn:
	if not GameProgress.is_debug_build():
		disarm()
		return null
	if tree == null or tree.root == null:
		return null
	var inst := active_instance()
	if inst == null:
		var existing := tree.root.get_node_or_null(NODE_NAME)
		if existing is DebugLevelReturn:
			inst = existing as DebugLevelReturn
		else:
			inst = DebugLevelReturn.new()
			inst.name = NODE_NAME
			tree.root.add_child(inst)
		_instance = inst
	inst.armed = true
	inst.target_scene_path = MenuRoutes.ACT_SELECT_SCENE
	if not tree.scene_changed.is_connected(inst._on_scene_changed):
		tree.scene_changed.connect(inst._on_scene_changed)
	inst._on_scene_changed()
	return inst


## Monta PlayRecorder sobre la escena del nivel si es una compilación de
## depuración que lo incluye y la escena tiene un Level normal (A561).
static func mount_recorder_for_scene(scene: Node) -> Node:
	if not GameProgress.is_debug_build():
		return null
	if scene == null:
		return null
	var lv := scene.get("level") as Level
	if lv == null:
		return null
	var existing := scene.get_node_or_null(RECORDER_NODE_NAME)
	if existing != null:
		return existing
	if not ResourceLoader.exists(RECORDER_SCRIPT):
		return null
	var recorder: Node = (load(RECORDER_SCRIPT) as GDScript).new()
	recorder.name = RECORDER_NODE_NAME
	var path := scene.scene_file_path
	var scene_name := path.get_file().get_basename() if path != "" else str(scene.name)
	if scene_name == "":
		scene_name = "escena"
	var view_size := Vector2i(427, 240)
	if lv.camera != null:
		view_size = lv.camera.screen_size()
	scene.add_child(recorder)
	recorder.call("attach_level", lv, scene_name, view_size)
	return recorder


static func disarm() -> void:
	var inst := active_instance()
	if inst != null:
		inst.armed = false


static func active_instance() -> DebugLevelReturn:
	if _instance != null and is_instance_valid(_instance):
		return _instance
	_instance = null
	return null


static func cleanup_for_tests() -> void:
	var inst := active_instance()
	if inst != null:
		inst.armed = false
		var parent := inst.get_parent()
		if parent != null:
			parent.remove_child(inst)
		inst.free()
		_instance = null


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


func _on_scene_changed() -> void:
	if not armed or not GameProgress.is_debug_build():
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return
	mount_recorder_for_scene(tree.current_scene)


func _input(event: InputEvent) -> void:
	if handle_input(event):
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func handle_input(event: InputEvent) -> bool:
	if not armed or not GameProgress.is_debug_build() or event == null:
		return false
	if not _is_f1_pressed(event):
		return false
	if is_inside_tree():
		var tree := get_tree()
		if tree != null and tree.current_scene != null:
			var cur_path := tree.current_scene.scene_file_path
			if cur_path.begins_with("res://menus/"):
				armed = false
				return false
	armed = false
	var target := target_scene_path
	return_requested.emit(target)
	if auto_change_scene and target != "" and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(target)
	return true


static func _is_f1_pressed(event: InputEvent) -> bool:
	if not (event is InputEventKey):
		return false
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return false
	return k.physical_keycode == KEY_F1 or k.keycode == KEY_F1
