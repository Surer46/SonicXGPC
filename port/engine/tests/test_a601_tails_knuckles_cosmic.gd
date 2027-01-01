extends RefCounted
## A601: Cosmic Engine — Tails y Knuckles en el tick completo. Los ocho cortes de
## A600 en mitad de cada habilidad suya, con la librería y sin ella, iguales tick
## por tick, y los pasos de la subida al borde que recibe el núcleo.
## El mapa es inventado: un suelo y una pared que acaba en un borde.
## Las trazas también se comparan con las guardadas (referencia_cosmic.gd).

const Reference := preload("res://engine/tests/referencia_cosmic.gd")
const A600 := preload("res://engine/tests/test_a600_jugador_cosmic_completo.gd")
const C = preload("res://engine/physics_constants.gd")
const FLOOR_Y := 1600
const WALL_X := 1120
const WALL_TOP := 960
## Ticks en la habilidad antes del corte, tope para alcanzarla y ticks después.
const HOLD_TICKS := 2
const LIMIT := 200
const TAIL := 60
## Habilidad: [personaje, x, y de partida en el aire].
const ABILITIES := {
	"vuelo": [C.CHARACTER_TAILS, 400, 1400],
	"cansado": [C.CHARACTER_TAILS, 400, 1400],
	"nado": [C.CHARACTER_TAILS, 400, 1400],
	"nado_cansado": [C.CHARACTER_TAILS, 400, 1400],
	"planeo": [C.CHARACTER_KNUCKLES, 400, 1300],
	"giro": [C.CHARACTER_KNUCKLES, 400, 1300],
	"caida": [C.CHARACTER_KNUCKLES, 400, 1300],
	"desliz": [C.CHARACTER_KNUCKLES, 400, FLOOR_Y - 40],
	"aterriza": [C.CHARACTER_KNUCKLES, 400, FLOOR_Y - 60],
	"levanta": [C.CHARACTER_KNUCKLES, 400, FLOOR_Y - 40],
	"pared": [C.CHARACTER_KNUCKLES, WALL_X - 45, 1200],
	"sube": [C.CHARACTER_KNUCKLES, WALL_X - 45, 1200],
	"baja": [C.CHARACTER_KNUCKLES, WALL_X - 45, 1200],
	"borde": [C.CHARACTER_KNUCKLES, WALL_X - 45, WALL_TOP + 15],
}


class Pad extends InputSource:
	var held := false
	var left := false
	var up := false
	var down := false
	var _was := false

	func poll() -> InputState:
		var s := InputState.make(left, false, up, down, held and not _was, held)
		_was = held
		return s


func test_a_cortes_iguales() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available() or not ClassDB.class_exists(CosmicTick.PLAYER_CLASS):
		return "CosmicPlayer no está cargado"
	var helper := A600.new()
	var reference := Reference.new("a601_cortes")
	var seen := {}
	for ability: String in ABILITIES:
		for cut: String in helper.CUTS:
			var native_trace := _run(helper, ability, cut, true, seen)
			var script_trace := _run(helper, ability, cut, false, {})
			CosmicLink.enabled = true
			var err: String = helper._first_difference(native_trace, script_trace)
			if err == "":
				err = reference.check(ability + "/" + cut, native_trace, script_trace)
			if err != "":
				return "%s/%s %s" % [ability, cut, err]
			if not seen.has(ability + "/" + cut):
				return "nunca ocurrió: %s durante %s con el núcleo" % [cut, ability]
	var rest := reference.finish()
	return true if rest == "" else rest


func test_b_pasos_del_borde() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available():
		return "CosmicTerrain no está cargado"
	var lv := _level()
	var p: Player = lv.add_player(Pad.new(), 400, 1400, C.CHARACTER_KNUCKLES)
	lv.tick()
	var native: RefCounted = p.character.native_tick
	var got: PackedInt64Array = PackedInt64Array() if native == null else native.da_pasos_borde()
	lv.free()
	var want := PackedInt64Array()
	for step: Vector2i in C.CLIMB_LEDGE_STEPS:
		want.append(step.x)
		want.append(step.y)
	if want.is_empty() or got != want:
		return "pasos del borde en el núcleo: %s, esperado %s" % [str(got), str(want)]
	return true


func _level() -> Level:
	var map := LevelCollisionMap.create(128, 128)
	var tile := map.add_tile(TileCollision.make_full())
	map.fill_rect(0, FLOOR_Y / 16, 128, 4, tile)
	map.fill_rect(WALL_X / 16, WALL_TOP / 16, 4, (FLOOR_Y - WALL_TOP) / 16, tile)
	var lv := Level.new()
	lv.load_map(map)
	return lv


## Un caso entero en un nivel nuevo. seen solo se apunta si cruzó de verdad.
func _run(helper: RefCounted, ability: String, cut: String, use_cosmic: bool, seen: Dictionary) -> Array:
	CosmicLink.enabled = use_cosmic
	var spec: Array = ABILITIES[ability]
	var lv := _level()
	var pad := Pad.new()
	var p: Player = lv.add_player(pad, spec[1], spec[2], spec[0])
	p.grounded = false
	p.jumping = true
	p.rolling = true
	p.set_roll_radii()
	if ability.begins_with("nado"):
		p.water_level = WaterLevel.create(int(spec[2]) - 300)
		lv.water_level = p.water_level
		p.underwater = true
	# El agua apaga el escudo de fuego dentro del tick: cambio de escudo sin cancelar.
	if cut == "agua":
		p.shield = PlayerHealth.SHIELD_FIRE
	var events: Array = helper._listen(p)
	var bar := HangBar.new()
	var trace: Array = []
	var active_ticks := 0
	var after := 0
	for i in LIMIT:
		if active_ticks == HOLD_TICKS and after == 0:
			bar.x = p.pixel_x()
			bar.y = p.pixel_y() - 8
			helper._cut(lv, p, bar, cut)
			if p.character.native_tick != null:
				seen[ability + "/" + cut] = true
			after = 1
		_drive(p, pad, ability, i)
		lv.tick()
		trace.append(["%d" % i] + helper._snapshot(lv, p, events))
		if after > 0:
			after += 1
			if after > TAIL:
				break
		elif _doing(p, ability):
			active_ticks += 1
	lv.free()
	return trace


## Los botones de este tick. Solo depende del tick y del estado del jugador, que
## es igual en las dos corridas.
func _drive(p: Player, pad: Pad, ability: String, i: int) -> void:
	var tails := p.character as TailsMoves
	if tails != null:
		# Pulsaciones: la primera abre el vuelo y las demás aletean.
		pad.held = i % 16 < 4
		if ability.ends_with("cansado") and tails.flight.active and tails.flight.ticks_left > 1:
			tails.flight.ticks_left = 1
		return
	var knuckles := p.character as KnucklesMoves
	var climbing := knuckles.climb.state != KnucklesClimb.State.NONE
	match ability:
		"caida":
			pad.held = i < 6
		"aterriza":
			pad.held = i < 4
		"levanta":
			pad.held = knuckles.glide.state != KnucklesGlide.State.SLIDE and knuckles.glide.recover == CharacterMoves.Pose.NONE
		_:
			pad.held = true
	pad.left = ability == "giro" and i > 0
	pad.up = climbing and (ability == "sube" or ability == "borde")
	pad.down = climbing and ability == "baja"


func _doing(p: Player, ability: String) -> bool:
	var pose := p.character.pose()
	var knuckles := p.character as KnucklesMoves
	match ability:
		"vuelo":
			return pose == CharacterMoves.Pose.FLY
		"cansado":
			return pose == CharacterMoves.Pose.FLY_TIRED
		"nado":
			return pose == CharacterMoves.Pose.SWIM
		"nado_cansado":
			return pose == CharacterMoves.Pose.SWIM_TIRED
		"planeo":
			return pose == CharacterMoves.Pose.GLIDE and knuckles.glide.turn == 0
		"giro":
			return pose == CharacterMoves.Pose.GLIDE and knuckles.glide.turn != 0 \
					and knuckles.glide.turn != C.GLIDE_TURN_LEFT
		"caida":
			return pose == CharacterMoves.Pose.GLIDE_FALL
		"desliz":
			return pose == CharacterMoves.Pose.SLIDE
		"aterriza":
			return pose == CharacterMoves.Pose.LAND
		"levanta":
			return pose == CharacterMoves.Pose.GET_UP
		"pared":
			return pose == CharacterMoves.Pose.CLIMB_HOLD
		"sube":
			return pose == CharacterMoves.Pose.CLIMB_UP
		"baja":
			return pose == CharacterMoves.Pose.CLIMB_DOWN
		_:
			return pose == CharacterMoves.Pose.CLIMB_LEDGE
