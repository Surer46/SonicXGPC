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
	extends RefCounted
	var act_scene := ""
	var position := Vector2i.ZERO
	var act_time := 0
	## Fondo del acto (interior o exterior) donde estaba el anillo.
	var background := 0
	var score := 0
	var lives := 0
	var checkpoint: LampPost.Checkpoint = null
	var used_rings: Array = []
	## Ids de los jefes ya vencidos que quedan antes del anillo (A355).
	var beaten_bosses: Array[int] = []
	var emeralds: Array[bool] = []
	var character_code := 0
	var stage := 1
	var in_session := false
	## true entre el final de la fase y la llegada al acto.
	var returning := false
	var won := false


const PALACE_SCENE := "res://levels/hidden_palace/hidden_palace.tscn"
const STAGE_SCENE := SpecialStageConstants.SCENE_PATH
const PalaceData := preload("res://levels/hidden_palace/hidden_palace_data.gd")

## Píxeles bajo el anillo en los que se busca suelo al volver.
const GROUND_SEARCH := 128

static var ticket: Ticket = null
## Las pruebas lo apagan y leen requested_scene.
static var auto_change_scene := true
static var requested_scene := ""


static func reset() -> void:
	ticket = null
	auto_change_scene = true
	requested_scene = ""


static func travel(from: Node, scene_path: String) -> void:
	requested_scene = scene_path
	if auto_change_scene and from.is_inside_tree():
		LevelGate.go(from.get_tree(), scene_path)


## Anota la salida desde el acto. La posición y el reloj son los que guardó el
## anillo (SaveState.store_return). En una partida, el anillo queda usado ya
## (#1939), aunque se salga desde la pausa.
static func depart(act_scene: Node, level: Level, p: Player, in_session: bool) -> Ticket:
	var save := level.save_state
	var t := Ticket.new()
	t.act_scene = act_scene.scene_file_path
	t.position = Vector2i(save.return_x, save.return_y)
	t.act_time = save.return_time
	t.background = level.triggers.background_state
	t.score = p.score
	t.lives = p.lives
	t.checkpoint = level.checkpoints.get(p.get_instance_id())
	t.used_rings = save.used_ring_ids(level.zone.act)
	for boss: BossActor in level.bosses:
		if boss.is_beaten_behind(t.position, level):
			t.beaten_bosses.append(boss.id)
	t.emeralds = save.emerald_flags.duplicate()
	t.character_code = level.character_id
	t.stage = EmeraldCatalog.next_stage(t.emeralds)
	t.in_session = in_session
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


## Monta la fase: con billete, la del viaje; sin él, la de la escena o la de los
## argumentos --stage y --character (solo depuración).
static func enter_stage(stage: SpecialStage, view_size: Vector2i, args: PackedStringArray) -> void:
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
	var save := level.save_state
	save.set_emerald_flags(t.emeralds)
	for id in t.used_rings:
		save.use_ring(level.zone.act, id)
	# #1932: con la séptima se quita el anillo junto al que se reaparece.
	save.seventh_emerald_return = t.won and save.has_all_emeralds()
	p.score = t.score
	p.lives = t.lives
	level.resume_player(p, _on_ground(level, p, t.position), t.act_time, t.checkpoint)
	level.triggers.resume_background(t.background)
	for boss: BossActor in level.bosses:
		if boss.id in t.beaten_bosses:
			boss.mark_beaten()
	# El anillo usado no se ve detrás de la tarjeta: se quita antes del primer tick.
	for ring: GiantRing in level.giant_rings:
		if Vector2i(ring.x, ring.y).distance_to(t.position) < PhysicsConstants.GIANT_RING_ID_RANGE:
			ring.remove()
	return true


## El anillo flota: el jugador vuelve de pie en el suelo que haya debajo, para no
## verse en el aire mientras se abre la tarjeta. Sin suelo cerca, en el anillo.
static func _on_ground(level: Level, p: Player, pos: Vector2i) -> Vector2i:
	for drop in range(0, GROUND_SEARCH, PhysicsConstants.TILE_SIZE):
		var dist := TileSensor.object_floor_dist(level.collision_map, p.collision_layer_index,
				pos.x, pos.y + drop, p.height_radius)
		if dist < PhysicsConstants.TILE_SIZE:
			return pos + Vector2i(0, maxi(0, drop + dist))
	return pos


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
