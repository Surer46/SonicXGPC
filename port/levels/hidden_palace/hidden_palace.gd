extends "res://levels/shared/act_scene.gd"
## Escena jugable de Hidden Palace (frame 4 del .mfa, A314).
##
## Monta la sala sobre ActScene con HiddenPalaceRules (sin tarjeta de acto,
## agua, HUD ni reloj), cámara con target de #1283 ((X(Player) + 521) / 2,
## Y - 30), pedestales y esmeraldas en HYPER/SUPER y salida con EnterSS y
## fundido a blanco hasta emitir stage_chosen(fase).

signal stage_chosen(stage: int)

const Data := preload("res://levels/hidden_palace/hidden_palace_data.gd")
const Room := preload("res://levels/hidden_palace/hidden_palace_room.gd")
const View := preload("res://levels/hidden_palace/hidden_palace_view.gd")

## Fase activa (1..7) cuyo pedestal brilla y entra a la fase especial.
var target_stage: int = 1
## Fases ya ganadas (números 1..7).
var won_stages: Array[int] = []
## Simulación de la sala (level.zone_scenes).
var room: Room = null
## Vista de pedestales, esmeraldas, brillos y fundidos (null sin decorado).
var room_view: View = null
## Nodo target de la cámara (#1283).
var camera_target: Node2D = null


## true cuando la sala se juega sola: se presenta la llegada con el rayo.
var plays_arrival := false


func _init() -> void:
	_declare("hidden_palace", Data.FRAME)


func _ready() -> void:
	if level == null:
		EmeraldTrip.enter_palace(self)
		plays_arrival = true
	super._ready()


## Fija desde fuera la fase que toca y las fases ganadas (lista de enteros 1..7).
func configure(p_target_stage: int, p_won_stages: Array = []) -> void:
	target_stage = p_target_stage
	won_stages = Data.normalize_won_stages(p_won_stages)
	if room != null:
		room.configure(target_stage, won_stages)


## Variante para pasar el array de 7 booleanos de SaveStore.
func set_won_flags(flags: Array) -> void:
	won_stages = Data.stages_from_flags(flags)
	if room != null:
		room.configure(target_stage, won_stages)


func _create_zone() -> ZoneRules:
	return HiddenPalaceRules.create(target_stage, won_stages)


func _start_act_card() -> ActCard:
	return null


func _build_level(p_screen: Vector2i, p_decor: bool, p_input: InputSource,
		character: int) -> bool:
	if not super._build_level(p_screen, p_decor, p_input, character):
		return false
	room = level.zone_scenes as Room
	if room != null:
		camera_target = Node2D.new()
		camera_target.name = "CameraAnchor"
		add_child(camera_target)
		room.camera_target = camera_target
		room.sync_camera_target(player)
		level.camera.set_target(camera_target)
		level.camera.reset_to_target()
		room.pedestal_activated.connect(_on_pedestal_activated)
		room.stage_chosen.connect(_on_stage_chosen)
		if p_decor:
			room_view = View.new()
			room_view.name = "HiddenPalaceView"
			add_child(room_view)
			room_view.setup(room, true)
		if plays_arrival:
			room.begin_arrival([player])
	return true


func _after_level_tick() -> void:
	super._after_level_tick()
	if room_view != null:
		room_view.tick()


func _on_pedestal_activated(_stage: int) -> void:
	GameAudio.shared().stop_music()
	if is_instance_valid(touch_controls):
		touch_controls.suppressed = true


func _on_stage_chosen(stage: int) -> void:
	stage_chosen.emit(stage)
