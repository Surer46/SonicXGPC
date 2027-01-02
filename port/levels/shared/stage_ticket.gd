class_name StageTicket
extends RefCounted
## Lo común de los billetes que sacan al jugador de un acto a una fase y lo
## devuelven (anillo gigante y estrella del Lamp Post). Cada paso del viaje es una
## escena nueva: nada del acto queda en memoria.

## Píxeles bajo el punto de vuelta en los que se busca suelo.
const GROUND_SEARCH := 128

var act_scene := ""
var position := Vector2i.ZERO
var act_time := 0
## Fondo del acto (interior o exterior) donde estaba el jugador.
var background := 0
var score := 0
var lives := 0
var checkpoint: LampPost.Checkpoint = null
## Lamp Posts ya encendidos por el jugador.
var lit_lamps: Array[int] = []
var used_rings: Array = []
## Anillos gigantes que ya no estaban en el acto.
var gone_rings: Array[int] = []
## Ids de los jefes ya vencidos que quedan antes del punto de vuelta (A355).
var beaten_bosses: Array[int] = []
var emeralds: Array[bool] = []
var character_code := 0
var in_session := false
## true entre el final de la fase y la llegada al acto.
var returning := false


## Anota el estado del acto al salir; p volverá a 'at' con el reloj en 'time'.
func record(act_node: Node, level: Level, p: Player, at: Vector2i, time: int,
		p_in_session: bool) -> void:
	act_scene = act_node.scene_file_path
	position = at
	act_time = time
	background = level.triggers.background_state
	score = p.score
	lives = p.lives
	checkpoint = level.checkpoints.get(p.get_instance_id())
	for lamp: LampPost in level.lamp_posts:
		if lamp.is_lit(p):
			lit_lamps.append(lamp.id)
	used_rings = level.save_state.used_ring_ids(level.zone.act)
	for ring: GiantRing in level.giant_rings:
		if not ring.active:
			gone_rings.append(ring.id)
	for boss: BossActor in level.bosses:
		if boss.is_beaten_behind(at, level):
			beaten_bosses.append(boss.id)
	emeralds = level.save_state.emerald_flags.duplicate()
	character_code = level.character_id
	in_session = p_in_session


## Deja el acto recién cargado como estaba y a p de pie en 'at'. Antes del primer
## tick: lo que ya no está no se ve detrás de la tarjeta.
func restore(level: Level, p: Player, at: Vector2i) -> void:
	level.save_state.set_emerald_flags(emeralds)
	for id in used_rings:
		level.save_state.use_ring(level.zone.act, id)
	p.score = score
	p.lives = lives
	level.resume_player(p, at, act_time, checkpoint)
	level.triggers.resume_background(background)
	for boss: BossActor in level.bosses:
		if boss.id in beaten_bosses:
			boss.mark_beaten()
	for lamp: LampPost in level.lamp_posts:
		if lamp.id in lit_lamps:
			lamp.mark_lit(p)
	for ring: GiantRing in level.giant_rings:
		if ring.id in gone_rings:
			ring.remove()


## El punto de vuelta flota: el jugador aparece de pie en el suelo que haya
## debajo, para no verse en el aire mientras se abre la tarjeta. Sin suelo cerca,
## en el punto.
static func on_ground(level: Level, p: Player, pos: Vector2i) -> Vector2i:
	for drop in range(0, GROUND_SEARCH, PhysicsConstants.TILE_SIZE):
		var dist := TileSensor.object_floor_dist(level.collision_map, p.collision_layer_index,
				pos.x, pos.y + drop, p.height_radius)
		if dist < PhysicsConstants.TILE_SIZE:
			return pos + Vector2i(0, maxi(0, drop + dist))
	return pos


static func change_scene(from: Node, scene_path: String) -> void:
	if from.is_inside_tree():
		LevelGate.go(from.get_tree(), scene_path)
