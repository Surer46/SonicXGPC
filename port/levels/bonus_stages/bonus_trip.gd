class_name BonusTrip
extends RefCounted
## El viaje de la estrella del Lamp Post (A617): acto, selector, fase y vuelta al
## acto. Guía: docs/eventos/bonus-stages.md, §1.

## Vuelven al acto los anillos y el escudo con los que se sale de la fase, se gane
## o se pierda; puntos y vidas, los ganados en ella.
class Ticket:
	extends StageTicket
	var phase := 0
	var rings := 0
	var shield := 0
	## Récords por fase (SaveStore, KEY_BONUS_RECORDS).
	var records := {}


const SELECT_SCENE := "res://levels/bonus_stages/bonus_select_screen.tscn"
const STAGE_SCENE := "res://levels/bonus_stages/bonus_stage.tscn"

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
	if auto_change_scene:
		StageTicket.change_scene(from, scene_path)


## Anota la salida desde el acto: p volverá junto a 'lamp'.
static func depart(act_scene: Node, level: Level, p: Player, lamp: LampPost,
		in_session: bool) -> Ticket:
	var t := Ticket.new()
	t.record(act_scene, level, p, Vector2i(lamp.x, lamp.y), p.act_time, in_session)
	t.rings = p.rings
	t.shield = p.shield
	if in_session:
		t.records = SaveStore.get_slot(SaveStore.active_slot).get(SaveStore.KEY_BONUS_RECORDS, {})
		SaveStore.update_progress({"score": t.score, "lives": t.lives})
	ticket = t
	return t


## Monta el selector con las esmeraldas y los récords del viaje. false sin billete.
static func enter_select(screen: BonusSelectScreen, view_size: Vector2i,
		audio: GameAudio = null) -> bool:
	if ticket == null:
		return false
	var records: Array = []
	for slot in BonusSelect.SLOT_COUNT:
		records.append(ticket.records.get(str(slot + 1), {}))
	screen.setup(ticket.character_code, ticket.emeralds, records, view_size, audio)
	screen.chosen.connect(_on_phase_chosen.bind(screen))
	return true


## Monta la fase elegida con los anillos y el escudo del viaje. false sin billete.
static func enter_stage(stage: BonusStage, view_size: Vector2i, input: InputSource,
		audio: GameAudio = null) -> bool:
	if ticket == null or ticket.phase == 0:
		return false
	stage.setup(ticket.phase, ticket.character_code, view_size, input,
			ticket.rings, ticket.shield, audio)
	stage.finished.connect(_on_stage_finished.bind(stage))
	stage.exit_requested.connect(_on_stage_exit.bind(stage))
	return true


## Al volver al acto: coloca al jugador del billete y lo consume. false si esta
## escena no es la vuelta de ningún viaje. Antes del primer tick.
static func arrive(act_scene: Node, level: Level, p: Player) -> bool:
	var t := ticket
	if t == null or not t.returning or t.act_scene != act_scene.scene_file_path:
		return false
	ticket = null
	t.restore(level, p, StageTicket.on_ground(level, p, t.position))
	p.rings = t.rings
	p.shield = t.shield
	return true


static func _on_phase_chosen(phase: int, screen: Node) -> void:
	ticket.phase = phase
	travel(screen, STAGE_SCENE)


static func _on_stage_finished(result: Dictionary, stage: BonusStage) -> void:
	if ticket == null:
		travel(stage, MenuRoutes.exit_scene())
		return
	ticket.rings = result["exit_rings"]
	ticket.shield = result["exit_shield"]
	ticket.score += int(result["score"]) + int(result["prize"])
	ticket.lives += int(result["lives"])
	if ticket.in_session:
		var progress := {"score": ticket.score, "lives": ticket.lives}
		var records: Dictionary = result["records"]
		if not records.is_empty():
			progress[SaveStore.KEY_BONUS_RECORDS] = {str(result["phase"]): {
				"best_orbs": records["orbs"],
				"best_link": records["link"],
				"best_score": records["score"],
			}}
		SaveStore.update_progress(progress)
	ticket.returning = true
	travel(stage, ticket.act_scene)


static func _on_stage_exit(stage: BonusStage) -> void:
	ticket = null
	travel(stage, MenuRoutes.exit_scene())
