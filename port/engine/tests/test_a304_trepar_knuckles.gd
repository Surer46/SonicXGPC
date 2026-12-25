extends RefCounted
## A304: Knuckles se agarra, trepa, sube al borde y salta de la pared como en
## Sonic 3. Las cifras van escritas a mano para que un cambio de constante
## también falle.

const H := preload("res://engine/tests/helpers.gd")
const Puntas := preload("res://engine/tests/test_a257_puntas.gd")
const TailsNivel := preload("res://engine/tests/test_a298_tails_nivel.gd")
const C = preload("res://engine/physics_constants.gd")

const NONE := KnucklesClimb.State.NONE
const CLIMB := KnucklesClimb.State.CLIMB
const LEDGE := KnucklesClimb.State.LEDGE

## Cara de la pared de los mapas de prueba (px) y x del centro agarrado.
const FACE := 1120
const X_RIGHT := 1109
const X_LEFT := 1130


class Pad:
	extends InputSource
	var held := false
	var up := false
	var down := false
	var _was := false

	func poll() -> InputState:
		var s := InputState.make(false, false, up, down, held and not _was, held)
		_was = held
		return s


## Azar con semilla: salto casi siempre mantenido (planea), arriba y abajo.
class RandomClimb:
	extends InputSource
	var rng := RandomNumberGenerator.new()
	var state := InputState.new()
	var ticks := 0

	func _init(seed_value: int) -> void:
		rng.seed = seed_value

	func poll() -> InputState:
		var was := state.jump_held
		if ticks <= 0:
			ticks = rng.randi_range(4, 60)
			var next := InputState.new()
			var dir := rng.randi_range(0, 9)
			next.right = dir < 4
			next.left = dir >= 4 and dir < 8
			var vertical := rng.randi_range(0, 9)
			next.up = vertical < 6
			next.down = vertical >= 6 and vertical < 8
			next.jump_held = rng.randi_range(0, 9) < 4
			state = next
		ticks -= 1
		var out := InputState.make(state.left, state.right, state.up, state.down,
				state.jump_held and not was, state.jump_held)
		return out


## Mapa de 128x128 celdas con una pared del lado side cuyas filas van de top a
## bottom (en celdas, sin incluir bottom).
static func _wall_map(side: int, top := 0, bottom := 128) -> LevelCollisionMap:
	var m := LevelCollisionMap.create(128, 128)
	m.fill_rect(70 if side > 0 else 66, top, 4, bottom - top, m.add_tile(TileCollision.make_full()))
	return m


## Knuckles en el aire con la caja de planeo, pegado a la pared en la altura y.
static func _at_wall(m: LevelCollisionMap, side: int, y: int) -> Player:
	var p := H.make_player(m, Pad.new())
	p.character = KnucklesMoves.new()
	p.set_pixel_position(X_RIGHT if side > 0 else X_LEFT, y)
	p.grounded = false
	p.width_radius = 10
	p.height_radius = 10
	return p


static func _climbing(m: LevelCollisionMap, side: int, y := 1012) -> Player:
	var p := _at_wall(m, side, y)
	_climb(p).try_grab(p, side)
	return p


static func _climb(p: Player) -> KnucklesClimb:
	return (p.character as KnucklesMoves).climb


static func _pad(p: Player) -> Pad:
	return p.input_source as Pad


static func _result(got: Array, want: Array) -> Variant:
	return true if got == want else "obtenido %s, esperado %s" % [str(got), str(want)]


static func _ticks(p: Player, n: int) -> void:
	for i in n:
		p.step()


func test_planeando_se_agarra_en_los_dos_lados() -> Variant:
	var got := []
	for side: int in [1, -1]:
		var p := H.make_player(_wall_map(side), Pad.new())
		p.character = KnucklesMoves.new()
		p.set_pixel_position(1125 - side * 45, 1000)
		p.grounded = false
		p.jumping = true
		p.rolling = true
		p.set_roll_radii()
		p.facing_left = side < 0
		var sounds: Array[String] = []
		p.sound_requested.connect(func(s: String) -> void: sounds.append(s))
		_pad(p).held = true
		for i in 30:
			p.step()
			if _climb(p).state != NONE:
				break
		got.append([_climb(p).state, p.pixel_x(), p.facing_left, p.character.wall_side(),
				p.width_radius, p.height_radius, p.xsp, p.ysp, p.gsp, p.jumping,
				p.character.pose(), (p.character as KnucklesMoves).glide.state, sounds])
		var y := p.y_sub
		_ticks(p, 30)
		got.append([p.y_sub == y, _climb(p).state])
		p.free()
	var hold := CharacterMoves.Pose.CLIMB_HOLD
	var free := KnucklesGlide.State.NONE
	return _result(got, [
		[CLIMB, X_RIGHT, false, 1, 10, 10, 0, 0, 0, false, hold, free, ["impact1"]], [true, CLIMB],
		[CLIMB, X_LEFT, true, -1, 10, 10, 0, 0, 0, false, hold, free, ["impact1"]], [true, CLIMB],
	])


func test_trepa_un_pixel_por_tick_con_su_fase() -> Variant:
	var p := _climbing(_wall_map(1), 1, 1100)
	var got := []
	_pad(p).up = true
	var frames := []
	for i in 12:
		p.step()
		frames.append(p.character.pose_frame())
	got.append([p.pixel_y(), frames, p.character.pose()])
	_pad(p).up = false
	_ticks(p, 5)
	got.append([p.pixel_y(), p.character.pose_frame(), p.character.pose()])
	_pad(p).down = true
	_ticks(p, 16)
	got.append([p.pixel_y(), p.character.pose_frame(), p.character.pose()])
	p.free()
	return _result(got, [
		[1088, [0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3], CharacterMoves.Pose.CLIMB_UP],
		[1088, 3, CharacterMoves.Pose.CLIMB_HOLD],
		[1104, 5, CharacterMoves.Pose.CLIMB_DOWN],
	])


func test_techo_y_tope_de_la_camara() -> Variant:
	var m := _wall_map(1)
	m.fill_rect(64, 0, 6, 62, m.add_tile(TileCollision.make_full()))
	var p := _climbing(m, 1, 1030)
	_pad(p).up = true
	var top := p.pixel_y()
	for i in 60:
		p.step()
		top = mini(top, p.pixel_y())
	var got := [top, p.pixel_y() <= 1010, _climb(p).state]
	p.free()
	var q := _climbing(_wall_map(-1), -1, 1100)
	q.camera_top = 1060
	_pad(q).up = true
	_ticks(q, 60)
	got.append(q.pixel_y())
	q.free()
	return _result(got, [1009, true, CLIMB, 1076])


func test_baja_hasta_el_suelo() -> Variant:
	var got := []
	for side: int in [1, -1]:
		var m := _wall_map(side)
		m.fill_rect(64, 65, 12, 3, m.add_tile(TileCollision.make_full()))
		var p := _climbing(m, side, 1000)
		_pad(p).down = true
		for i in 60:
			p.step()
			if p.grounded:
				break
		got.append([p.grounded, p.pixel_y(), p.width_radius, p.height_radius, _climb(p).state,
				p.character.pose()])
		p.free()
	var want := [true, 1020, 9, 19, NONE, CharacterMoves.Pose.NONE]
	return _result(got, [want, want])


func test_suelo_que_llega_sin_pulsar() -> Variant:
	var m := _wall_map(1)
	var p := _climbing(m, 1, 1024)
	m.fill_rect(64, 65, 6, 3, m.add_tile(TileCollision.make_full()))
	p.step()
	var got := [p.grounded, p.pixel_y(), _climb(p).state]
	p.free()
	return _result(got, [true, 1020, NONE])


func test_se_suelta_por_abajo_y_al_empujarlo() -> Variant:
	var p := _climbing(_wall_map(1, 0, 65), 1, 1000)
	_pad(p).down = true
	for i in 60:
		p.step()
		if _climb(p).state == NONE:
			break
	var glide := (p.character as KnucklesMoves).glide
	var got := [p.pixel_y(), glide.state, p.width_radius, p.height_radius, p.character.pose()]
	p.free()
	var q := _climbing(_wall_map(-1), -1)
	q.x_sub += 256
	q.step()
	got.append([_climb(q).state, (q.character as KnucklesMoves).glide.state, q.height_radius])
	q.free()
	var r := _climbing(_wall_map(1), 1)
	SolidObject.ride(LevelObject.new(), r)
	got.append([_climb(r).state, r.height_radius, r.grounded])
	r.free()
	var fall := KnucklesGlide.State.FALL
	return _result(got, [1029, fall, 9, 19, CharacterMoves.Pose.GLIDE_FALL, [NONE, fall, 19],
			[NONE, 19, true]])


func test_sube_al_borde_en_cuatro_pasos() -> Variant:
	var got := []
	for side: int in [1, -1]:
		var p := _climbing(_wall_map(side, 62), side, 1012)
		_pad(p).up = true
		for i in 40:
			p.step()
			if _climb(p).state == LEDGE:
				break
		_pad(p).up = false
		var x0 := X_RIGHT if side > 0 else X_LEFT
		var path := [[0, side * (p.pixel_x() - x0), p.pixel_y(), p.character.pose_frame()]]
		var last := Vector2i(p.pixel_x(), p.pixel_y())
		for t in range(1, 30):
			p.step()
			var at := Vector2i(p.pixel_x(), p.pixel_y())
			if at != last:
				path.append([t, side * (at.x - x0), at.y, p.character.pose_frame()])
				last = at
			if _climb(p).state == NONE:
				break
		got.append([path, p.grounded, p.height_radius, PlayerTerrain.check_floor(p).x,
				p.gsp, p.xsp, p.character.pose()])
		p.free()
	var want := [[[0, 3, 999, 0], [6, 11, 989, 1], [12, 3, 977, 2], [18, 11, 972, 0]], true, 19,
			0, 0, 0, CharacterMoves.Pose.NONE]
	return _result(got, [want, want])


## Con techo sobre el borde no cabe de pie: se queda en la pared.
func test_no_sube_si_no_cabe() -> Variant:
	var m := _wall_map(1, 62)
	m.fill_rect(70, 58, 4, 2, m.add_tile(TileCollision.make_full()))
	var p := _climbing(m, 1, 1012)
	_pad(p).up = true
	_ticks(p, 40)
	var got := [_climb(p).state, p.pixel_x(), p.pixel_y(), p.height_radius]
	p.free()
	return _result(got, [CLIMB, X_RIGHT, 1002, 10])


func test_al_agarrarse_baja_hasta_el_borde() -> Variant:
	var got := []
	for side: int in [1, -1]:
		for y: int in [998, 991, 990]:
			var p := _at_wall(_wall_map(side, 62), side, y)
			got.append([_climb(p).try_grab(p, side), p.pixel_y()])
			p.free()
	var want := [[true, 1002], [true, 1002], [false, 990]]
	return _result(got, want + want)


func test_salto_desde_la_pared() -> Variant:
	var got := []
	for side: int in [1, -1]:
		for water: bool in [false, true]:
			var p := _climbing(_wall_map(side), side)
			p.underwater = water
			_pad(p).up = true
			p.step()
			var y := p.pixel_y()
			_pad(p).up = false
			_pad(p).held = true
			p.step()
			got.append([y, p.pixel_y(), p.xsp, p.ysp, p.facing_left, p.jumping, p.rolling,
					p.width_radius, p.height_radius, _climb(p).state])
			_pad(p).held = false
			p.step()
			_pad(p).held = true
			p.step()
			got.append((p.character as KnucklesMoves).glide.state == KnucklesGlide.State.GLIDE)
			p.free()
	var right := [1011, 1011, -1024, -896, true, true, true, 7, 14, NONE]
	var left := [1011, 1011, 1024, -896, false, true, true, 7, 14, NONE]
	# Mismas cifras bajo el agua, y al soltar y volver a pulsar puede planear.
	return _result(got, [right, true, right, true, left, true, left, true])


func test_dano_agarrado_y_en_el_borde() -> Variant:
	var got := []
	for ledge: bool in [false, true]:
		var p := _climbing(_wall_map(1, 62), 1, 1012)
		if ledge:
			_pad(p).up = true
			for i in 40:
				p.step()
				if _climb(p).state == LEDGE:
					break
		p.rings = 1
		PlayerHealth.touch_chk_hurt(p, p.pixel_x() + 8, null)
		p.step()
		got.append([_climb(p).state, p.hurt, p.height_radius, PlayerTerrain.center_in_solid(p)])
		p.free()
	var want := [NONE, true, 19, false]
	return _result(got, [want, want])


func test_resorte_y_recarga_lo_sueltan() -> Variant:
	var got := []
	var p := _climbing(_wall_map(1), 1)
	p.cancel_shield_move()
	got.append([_climb(p).state, p.height_radius])
	p.free()
	var q := _climbing(_wall_map(1), 1)
	q.reset_abilities()
	got.append([_climb(q).state, q.height_radius, q.character.wall_side()])
	q.free()
	return _result(got, [[NONE, 19], [NONE, 19, 0]])


func test_el_costado_de_un_loop_no_se_agarra() -> Variant:
	var loop := Puntas._map_of(func(x: int, y: int) -> bool:
		return (x - 256) * (x - 256) + (y - 256) * (y - 256) >= 96 * 96)
	var got := []
	for side: int in [1, -1]:
		var p := H.make_player(loop, Pad.new())
		p.character = KnucklesMoves.new()
		p.set_pixel_position(256 + side * 30, 250)
		p.grounded = false
		p.jumping = true
		p.facing_left = side < 0
		_pad(p).held = true
		var grabbed := false
		for i in 40:
			p.step()
			grabbed = grabbed or _climb(p).state != NONE
		got.append([grabbed, (p.character as KnucklesMoves).glide.state != KnucklesGlide.State.GLIDE])
		p.free()
	return _result(got, [[false, true], [false, true]])


## Un tubo ancho es casi recto junto a él (los dos sensores tocan), pero se corre.
func test_el_costado_de_un_tubo_no_se_agarra() -> Variant:
	var tube := Puntas._map_of(func(x: int, y: int) -> bool:
		return x >= 200 - (y - 240) * (y - 240) / 440)
	var p := H.make_player(tube, Pad.new())
	p.character = KnucklesMoves.new()
	p.set_pixel_position(189, 240)
	p.grounded = false
	p.width_radius = 10
	p.height_radius = 10
	var got := [PlayerTerrain.wall_dist(p, 1), _climb(p).try_grab(p, 1)]
	p.free()
	return _result(got, [0, false])


## Planeando o deslizándose el monitor no es sólido y se rompe al tocarlo;
## cayendo tras el planeo, con Sonic sin bola y con Tails, no.
func test_rompe_monitores_planeando_y_deslizando() -> Variant:
	var got := []
	for moves: Array in [[KnucklesMoves, KnucklesGlide.State.GLIDE],
			[KnucklesMoves, KnucklesGlide.State.SLIDE], [KnucklesMoves, KnucklesGlide.State.FALL],
			[SonicMoves, KnucklesGlide.State.NONE], [TailsMoves, KnucklesGlide.State.NONE]]:
		var p := H.make_player(LevelCollisionMap.create(64, 64), Pad.new())
		p.character = moves[0].new()
		if p.character is KnucklesMoves:
			(p.character as KnucklesMoves).glide.state = moves[1]
		p.set_pixel_position(486, 500)
		p.grounded = false
		p.xsp = 0x400
		var monitor := Monitor.create(1, "m", 500, 500, "10rings")
		monitor.touch(p)
		var level := Level.new()
		level.players.assign([p])
		monitor.break_pending = false
		var x := p.pixel_x()
		monitor.step(level)
		var passed := p.pixel_x() == x
		monitor.touch(p)
		got.append([passed, monitor.break_pending])
		level.free()
		p.free()
	return _result(got, [[true, true], [true, true], [false, false], [false, false],
			[false, false]])


## Sitios de un acto donde hay una cara vertical de 3 celdas con aire al lado:
## [x del centro agarrado, y, lado].
static func _wall_spots(m: LevelCollisionMap) -> Array:
	var p := Player.new()
	p.collision_map = m
	var spots := []
	for cx in range(4, m.width_px / 16 - 4):
		for cy in range(4, m.height_px / 16 - 4):
			for side: int in [1, -1]:
				var face := cx * 16 + (0 if side > 0 else 15)
				var clear := true
				for dy: int in [-20, 0, 20]:
					var y := cy * 16 + 8 + dy
					clear = clear and PlayerTerrain.solid_at(p, face, y) \
							and not PlayerTerrain.solid_at(p, face - side, y) \
							and not PlayerTerrain.solid_at(p, face - side * 24, y)
				if clear:
					spots.append([face - side * 11, cy * 16 + 8, side])
	p.free()
	return spots


static func _near_solid(level: Object, x: int, y: int) -> bool:
	for list: String in ["springs", "spikes", "monitors", "spiked_rams", "knux_rocks",
			"platforms", "boss_platforms"]:
		for o: LevelObject in level.get(list):
			if absi(o.x - x) < 64 and absi(o.y - y) < 64:
				return true
	return false


func test_al_azar_en_los_dos_actos() -> Variant:
	var errors: Array[String] = []
	for act: String in [TailsNivel.FF1, TailsNivel.FF2]:
		TailsNivel._launch(act, CharacterCatalog.ID_KNUCKLES)
		var input := RandomClimb.new(304)
		var scene := TailsNivel._scene(act, input)
		if scene == null:
			TailsNivel._clean()
			return "no montó %s" % act
		var err := _random_run(scene, input.rng)
		if err != "":
			errors.append("%s %s" % [act.get_file(), err])
		scene.free()
		TailsNivel._clean()
	return true if errors.is_empty() else "; ".join(errors)


## 5000 ticks; cada 100 sin estar en la pared, lo lanza planeando contra una
## (una de cada dos veces, cerca de un borde).
static func _random_run(scene: Node, rng: RandomNumberGenerator) -> String:
	var p: Player = scene.player
	var climb := _climb(p)
	# Sin las que tienen un objeto sólido encima: lanzarlo dentro de uno no es
	# algo que pueda pasar jugando.
	var spots := _wall_spots(p.collision_map).filter(func(s: Array) -> bool:
		return not _near_solid(scene.level, s[0], s[1]))
	var edges := spots.filter(func(s: Array) -> bool:
		var x: int = s[0] + s[2] * 11
		return not PlayerTerrain.solid_at(p, x, s[1] - 32) \
				or not PlayerTerrain.solid_at(p, x, s[1] - 48))
	if spots.size() < 20 or edges.size() < 5:
		return "solo %d paredes y %d bordes" % [spots.size(), edges.size()]
	var seen := {CLIMB: 0, LEDGE: 0}
	var was := NONE
	for i in 5000:
		if i % 100 == 0 and climb.state == NONE and not p.dead and not p.hurt:
			var from: Array = edges if i % 200 == 0 else spots
			var spot: Array = from[rng.randi_range(0, from.size() - 1)]
			# Detrás del borde izquierdo actual (arena del jefe) no se puede llegar.
			if spot[0] < p.level_left + 32:
				spot = [p.pixel_x() + spot[2] * 6, p.pixel_y(), spot[2]]
			p.reset_abilities()
			p.set_pixel_position(spot[0] - spot[2] * 6, spot[1])
			p.grounded = false
			p.on_object = false
			p.standing_on = null
			p.drowning = false
			p.jumping = true
			p.rolling = true
			p.set_roll_radii()
			p.facing_left = spot[2] < 0
			p.xsp = 0
			p.ysp = 0
			(p.character as KnucklesMoves).glide.try_start(p)
		scene.level.tick()
		if p.dead or p.hurt or p.drowning:
			was = NONE
			continue
		var state := climb.state
		if state != NONE:
			seen[state] += 1
		var at := "tick %d en (%d, %d)" % [i, p.pixel_x(), p.pixel_y()]
		if PlayerTerrain.center_in_solid(p):
			return "%s: centro dentro del terreno (estado %d)" % [at, state]
		# La salida de Final Fall 1 está por encima del mapa (y < 0).
		# Sonic_LevelBound deja pasar 40 px del borde derecho.
		if p.pixel_x() < p.level_left or p.pixel_x() > p.collision_map.width_px + 40 \
				or (state != NONE and p.pixel_y() < 0):
			return "%s: fuera del nivel" % at
		if was == LEDGE and state == NONE and p.grounded and not p.on_object:
			var floor_dist := PlayerTerrain.check_floor(p).x
			if floor_dist != 0 or KnucklesBox.ceiling_dist(p) < 0:
				return "%s: acaba el borde a %d del suelo" % [at, floor_dist]
		was = state
	if seen[CLIMB] == 0 or seen[LEDGE] == 0:
		return "no trepó o no subió al borde: %s" % str(seen)
	return ""
