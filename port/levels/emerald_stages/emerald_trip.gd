class_name EmeraldTrip
extends RefCounted
## El viaje de un anillo gigante: acto, Hidden Palace, fase especial y vuelta al
## acto (F9 #1946, frame 4 #1434, frame 6 #45 y #505).
##
## Cada paso es una escena nueva, como en el original: nada del acto queda en
## memoria. Lo único que viaja es el billete.

## Lo que el acto necesita para recolocar al jugador junto al anillo usado. Los
## anillos y el escudo no viajan: el original reinicia el frame (#1938).
class Ticket:
	extends StageTicket
	var stage := 1
	var won := false


## Petición de jugar una fase suelta (Act Select, depuración): sin billete ni
## partida, y al salir se vuelve a return_scene.
class Request:
	var stage := 1
	var character_code := 0
	var return_scene := ""


const PALACE_SCENE :="res://levels/hidden_palace/hidden_palace.tscn"
const STAGE_SCENE := SpecialStageConstants.SCENE_PATH
const PalaceData := preload("res://levels/hidden_palace/hidden_palace_data.gd")

static var ticket: Ticket = null
static var request: Request = null
## Las pruebas lo apagan y leen requested_scene.
static var auto_change_scene := true
static var requested_scene := ""


static func reset() -> void:
	ticket = null
	request = null
	auto_change_scene = true
	requested_scene = ""


## Lo consume enter_stage() al abrirse la escena de la fase.
static func request_stage(stage: int, character_code: int, return_scene: String) -> void:
	request = Request.new()
	request.stage = stage
	request.character_code = character_code
	request.return_scene = return_scene


static func travel(from: Node, scene_path: String) -> void:
	requested_scene = scene_path
	if auto_change_scene:
		StageTicket.change_scene(from, scene_path)


## Anota la salida desde el acto. La posición y el reloj son los que guardó el
## anillo (SaveState.store_return). En una partida, el anillo queda usado ya
## (#1939), aunque se salga desde la pausa.
static func depart(act_scene: Node, level: Level, p: Player, in_session: bool) -> Ticket:
	var save := level.save_state
	var t := Ticket.new()
	t.record(act_scene, level, p, Vector2i(save.return_x, save.return_y), save.return_time,
			in_session)
	t.stage = EmeraldCatalog.next_stage(t.emeralds)
	ticket = t
	if in_session:
		var rings: Dictionary = SaveStore.get_slot(SaveStore.active_slot).get("special_rings_used", {})
		rings[t.act_scene] = t.used_rings
		SaveStore.update_progress({"score": t.score, "lives": t.lives, "special_rings_used": rings})
	return t


## Antes de montar Hidden Palace: su pedestal y las esmeraldas ya ganadas.
static func enter_palace(palace: Node) -> void:
	if ticket == null:
		return
	palace.configure(ticket.stage, PalaceData.stages_from_flags(ticket.emeralds))
	palace.stage_chosen.connect(_on_stage_chosen.bind(palace))


## Monta la fase: la de una petición suelta; con billete, la del viaje; sin nada,
## la de la escena o la de los argumentos --stage y --character (solo depuración).
static func enter_stage(stage: SpecialStage, view_size: Vector2i, args: PackedStringArray) -> void:
	if request != null:
		_enter_requested(stage, view_size)
		return
	var t := ticket
	if t == null:
		_read_args(stage, args)
		stage.setup(stage.stage_number, stage.character_id, stage.input_source, view_size)
	else:
		stage.persist_to_save_store = t.in_session
		stage.setup(t.stage, t.character_code, stage.input_source, view_size, 1,
				t.emeralds, t.score)
	stage.stage_completed.connect(_on_stage_completed.bind(stage))
	stage.pause_controller.exit_requested.connect(_on_stage_exit.bind(stage))


## Sin partida: nada se guarda. Un billete que quedara a medias se descarta.
static func _enter_requested(stage: SpecialStage, view_size: Vector2i) -> void:
	var r := request
	request = null
	ticket = null
	stage.persist_to_save_store = false
	stage.setup(r.stage, r.character_code, stage.input_source, view_size)
	stage.stage_completed.connect(
			func(_outcome: String, _earned: int, _emeralds: Array) -> void:
				_leave_requested(stage, r.return_scene))
	stage.pause_controller.exit_requested.connect(_leave_requested.bind(stage, r.return_scene))


static func _leave_requested(stage: SpecialStage, return_scene: String) -> void:
	stage.audio_controller.stop_all_stage_audio()
	travel(stage, return_scene)


static func _read_args(stage: SpecialStage, args: PackedStringArray) -> void:
	if not GameProgress.is_debug_build():
		return
	for arg in args:
		if arg.begins_with(SpecialStageConstants.ARG_STAGE):
			stage.stage_number = clampi(arg.trim_prefix(SpecialStageConstants.ARG_STAGE).to_int(),
					1, SpecialStageConstants.STAGE_COUNT)
		elif arg.begins_with(SpecialStageConstants.ARG_CHARACTER):
			stage.character_id = CharacterCatalog.code_of(
					arg.trim_prefix(SpecialStageConstants.ARG_CHARACTER))


## Al volver al acto: coloca al jugador del billete y lo consume. false si esta
## escena no es la vuelta de ningún viaje. Antes del primer tick.
static func arrive(act_scene: Node, level: Level, p: Player) -> bool:
	var t := ticket
	if t == null or not t.returning or t.act_scene != act_scene.scene_file_path:
		return false
	ticket = null
	t.restore(level, p, StageTicket.on_ground(level, p, t.position))
	var save := level.save_state
	# #1932: con la séptima se quita el anillo junto al que se reaparece.
	save.seventh_emerald_return = t.won and save.has_all_emeralds()
	# El anillo usado no se ve detrás de la tarjeta: se quita antes del primer tick.
	for ring: GiantRing in level.giant_rings:
		if Vector2i(ring.x, ring.y).distance_to(t.position) < PhysicsConstants.GIANT_RING_ID_RANGE:
			ring.remove()
	return true


static func _on_stage_chosen(_chosen: int, palace: Node) -> void:
	travel(palace, STAGE_SCENE)


static func _on_stage_completed(outcome: String, _earned: int, emeralds: Array,
		stage: SpecialStage) -> void:
	stage.audio_controller.stop_all_stage_audio()
	if ticket == null:
		travel(stage, MenuRoutes.exit_scene())
		return
	ticket.emeralds.assign(emeralds)
	ticket.score = stage.score_total
	ticket.won = outcome == "win"
	ticket.returning = true
	travel(stage, ticket.act_scene)


static func _on_stage_exit(stage: SpecialStage) -> void:
	ticket = null
	travel(stage, MenuRoutes.exit_scene())
