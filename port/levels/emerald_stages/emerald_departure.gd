class_name EmeraldDeparture
extends Node
## Atiende al anillo gigante en el acto: anota el billete, lanza el destello y
## EnterSS y, al cabo, pasa a Hidden Palace. La música del acto sigue hasta entonces.

const NODE_NAME := "EmeraldDeparture"

var tick := -1
var _flash: TextureRect = null
var _scene: Node = null
var _level: Level = null


## Solo se conecta si queda una fase que jugar (o con las siete, que no la
## piden): sin nadie escuchando, el anillo da su premio (A274).
static func attach(act_scene: Node) -> EmeraldDeparture:
	var level: Level = act_scene.level
	var flags := level.save_state.emerald_flags
	if level.giant_rings.is_empty() \
			or (EmeraldCatalog.next_stage(flags) == 0 and not level.save_state.has_all_emeralds()):
		return null
	var node := EmeraldDeparture.new()
	node.name = NODE_NAME
	node._scene = act_scene
	node._level = level
	act_scene.add_child(node)
	level.special_stage_requested.connect(node._on_requested)
	return node


func _on_requested(_act: int, _ring_id: int) -> void:
	if tick >= 0:
		return
	var session := _scene.get_node_or_null(LevelSession.NODE_NAME) as LevelSession
	for p: Player in _level.players:
		if _level.is_captured(p):
			EmeraldTrip.depart(_scene, _level, p, session != null and session.in_session)
			break
	_start()


## Empieza la salida: destello, EnterSS y, al cabo, _leave().
func _start() -> void:
	tick = 0
	if is_instance_valid(_scene.touch_controls):
		_scene.touch_controls.suppressed = true


func _physics_process(_delta: float) -> void:
	step()


func step() -> void:
	if tick < 0 or tick >= SpecialStageConstants.DEPART_CHANGE_TICK:
		return
	tick += 1
	if tick == SpecialStageConstants.DEPART_FLASH_TICK:
		GameAudio.shared().play_effect(SampleNames.SPECIAL_STAGE_ENTER)
		_show_flash()
	if _flash != null:
		_flash.modulate.a = minf(1.0, float(tick - SpecialStageConstants.DEPART_FLASH_TICK)
				/ SpecialStageConstants.DEPART_FLASH_FADE_TICKS)
	if tick == SpecialStageConstants.DEPART_CHANGE_TICK:
		_leave()


func _leave() -> void:
	EmeraldTrip.travel(self, EmeraldTrip.PALACE_SCENE)


func _show_flash() -> void:
	var layer := CanvasLayer.new()
	layer.name = "FlashLayer"
	layer.layer = SpecialStageConstants.DEPART_LAYER
	add_child(layer)
	_flash = TextureRect.new()
	_flash.name = "RingFlash"
	_flash.texture = load(SpecialStageConstants.DEPART_FLASH_TEXTURE)
	_flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_flash)
