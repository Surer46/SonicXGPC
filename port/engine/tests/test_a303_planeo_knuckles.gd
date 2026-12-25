extends RefCounted
## A303: Knuckles planea, cae y se desliza como en Sonic 3. Las cifras van
## escritas a mano, en subpíxeles por tick, para que un cambio de constante
## también falle.

const H := preload("res://engine/tests/helpers.gd")
const TailsNivel := preload("res://engine/tests/test_a298_tails_nivel.gd")
const C = preload("res://engine/physics_constants.gd")

const NONE := KnucklesGlide.State.NONE
const GLIDE := KnucklesGlide.State.GLIDE
const FALL := KnucklesGlide.State.FALL
const SLIDE := KnucklesGlide.State.SLIDE


## Entrada gobernada por la prueba: el salto es nuevo en el primer tick en que
## pasa a estar mantenido.
class Pad:
	extends InputSource
	var held := false
	var left := false
	var right := false
	var _was := false

	func poll() -> InputState:
		var s := InputState.make(left, right, false, false, held and not _was, held)
		_was = held
		return s


## Entradas al azar (con semilla): muchos saltos, para planear a menudo.
class RandomInput:
	extends InputSource
	var rng := RandomNumberGenerator.new()
	var dir := 0
	var held := false
	var dir_ticks := 0
	var jump_ticks := 0

	func _init(seed_value: int) -> void:
		rng.seed = seed_value

	func poll() -> InputState:
		var was := held
		if dir_ticks <= 0:
			dir_ticks = rng.randi_range(20, 120)
			dir = rng.randi_range(0, 9)
		if jump_ticks <= 0:
			held = not held
			jump_ticks = rng.randi_range(5, 70) if held else rng.randi_range(2, 25)
		dir_ticks -= 1
		jump_ticks -= 1
		return InputState.make(dir >= 7, dir < 7, false, false, held and not was, held)


## Knuckles en el aire de un salto, hecho bola.
static func _jumping(map: LevelCollisionMap = null, x := 1000, y := 1000) -> Player:
	var p := H.make_player(map if map != null else LevelCollisionMap.create(256, 2000), Pad.new())
	p.character = KnucklesMoves.new()
	p.set_pixel_position(x, y)
	p.grounded = false
	p.jumping = true
	p.rolling = true
	p.set_roll_radii()
	return p


static func _gliding(map: LevelCollisionMap = null, x := 1000, y := 1000) -> Player:
	var p := _jumping(map, x, y)
	_pad(p).held = true
	p.step()
	return p


static func _pad(p: Player) -> Pad:
	return p.input_source as Pad


static func _glide(p: Player) -> KnucklesGlide:
	return (p.character as KnucklesMoves).glide


static func _result(got: Array, want: Array) -> Variant:
	return true if got == want else "obtenido %s, esperado %s" % [str(got), str(want)]


## Un tick: [gsp, xsp, ysp, dx, dy].
static func _tick(p: Player) -> Array:
	var x := p.x_sub
	var y := p.y_sub
	p.step()
	return [p.gsp, p.xsp, p.ysp, p.x_sub - x, p.y_sub - y]


func test_empieza_al_pulsar() -> Variant:
	var p := _jumping()
	_pad(p).held = true
	var moved := _tick(p)
	var got := [moved, _glide(p).state, p.rolling, p.width_radius, p.height_radius,
			p.character.pose()]
	p.free()
	var q := _jumping()
	q.facing_left = true
	_pad(q).held = true
	q.step()
	got.append([q.xsp, _glide(q).turn])
	q.free()
	return _result(got, [[1024, 1024, 568, 1024, 512], GLIDE, false, 10, 10,
			CharacterMoves.Pose.GLIDE, [-1024, 128]])


func test_condiciones_para_empezar() -> Variant:
	var got := []
	# [jumping, ysp, bajo el agua]
	for c: Array in [[false, 0, false], [true, -1025, false], [true, -1024, false],
			[true, -513, true], [true, -512, true]]:
		var p := _jumping()
		p.jumping = c[0]
		p.ysp = c[1]
		p.underwater = c[2]
		_pad(p).held = true
		p.step()
		got.append(_glide(p).state == GLIDE)
		p.free()
	var q := _jumping()
	q.step()   # sin pulsación
	got.append(_glide(q).state == GLIDE)
	q.free()
	return _result(got, [false, false, true, false, true, false])


func test_planeo_caida_y_soltar_tick_a_tick() -> Variant:
	var p := _gliding()
	var got := [_tick(p), _tick(p), _tick(p)]
	_pad(p).held = false
	got.append(_tick(p))
	got.append([_glide(p).state, p.width_radius, p.height_radius, p.jumping])
	got.append(_tick(p))
	got.append(_tick(p))
	p.free()
	return _result(got, [
		[1028, 1028, 536, 1028, 536], [1032, 1032, 504, 1032, 504],
		[1036, 1036, 472, 1036, 472],
		[1040, 260, 440, 1040, 440], [FALL, 9, 19, false],
		[1040, 260, 496, 260, 440], [1040, 260, 552, 260, 496],
	])


func test_paracaidas_oscila_y_tope_de_velocidad() -> Variant:
	var p := _gliding()
	for i in 13:
		p.step()
	var got := []
	for i in 4:
		p.step()
		got.append(p.ysp)
	p.gsp = 0x1800 - 4
	p.step()
	got.append(p.gsp)
	p.step()
	got.append(p.gsp)
	p.free()
	return _result(got, [120, 152, 120, 152, 0x1800, 0x1800])


func test_giro_de_lado_a_lado() -> Variant:
	var p := _gliding()
	_pad(p).left = true
	var got := []
	for i in 32:
		p.step()
	got.append([_glide(p).turn, p.xsp, p.gsp])
	_pad(p).left = false   # la media vuelta empezada se completa sola
	for i in 32:
		p.step()
	got.append([_glide(p).turn, p.xsp, p.gsp, p.facing_left])
	p.step()
	got.append([_glide(p).turn, p.gsp])
	_pad(p).right = true
	p.step()
	got.append(_glide(p).turn)
	for i in 63:
		p.step()
	got.append([_glide(p).turn, p.xsp == p.gsp, p.facing_left, p.character.glide_angle()])
	p.free()
	return _result(got, [[64, 0, 1028], [128, -1028, 1028, true], [128, 1032], 130,
			[0, true, false, 0]])


func test_borde_superior() -> Variant:
	var p := _gliding()
	p.camera_top = p.pixel_y() - 8
	p.step()
	var got := [p.gsp, p.xsp]
	p.free()
	return _result(got, [514, 514])


func test_agua() -> Variant:
	var p := _jumping()
	p.underwater = true
	_pad(p).held = true
	var got := [_tick(p), _tick(p)]
	_pad(p).held = false
	p.step()
	got.append(_tick(p)[2])
	p.free()
	# El planeo no cambia bajo el agua; la caída suma $10.
	return _result(got, [[1024, 1024, 528, 1024, 512], [1028, 1028, 496, 1028, 496], 480])


func test_desliza_y_se_levanta() -> Variant:
	var p := _gliding(H.flat_floor_map(), 100, 100)
	for i in 200:
		p.step()
		if _glide(p).state != GLIDE:
			break
	var got := [_glide(p).state, p.grounded, p.pixel_y(), p.character.pose()]
	var speed := p.xsp
	p.step()
	got.append([speed - p.xsp, p.ysp, p.height_radius, p.character.hits_from_below(p, Vector2i.ZERO)])
	for i in 100:
		p.step()
		if _glide(p).state != SLIDE:
			break
	got.append([p.grounded, p.gsp, p.pixel_y(), p.height_radius, p.move_lock,
			p.character.pose()])
	_pad(p).held = false
	_pad(p).right = true
	var still := 0
	for i in 40:
		p.step()
		if p.gsp != 0:
			break
		still += 1
	got.append([still, p.character.pose()])
	p.free()
	return _result(got, [SLIDE, false, 149, CharacterMoves.Pose.SLIDE, [32, 0, 10, true],
			[true, 0, 140, 19, 15, CharacterMoves.Pose.GET_UP], [15, CharacterMoves.Pose.NONE]])


func test_soltar_deslizando_y_salir_del_borde() -> Variant:
	var p := _gliding(H.flat_floor_map(), 100, 140)
	for i in 60:
		p.step()
		if _glide(p).state == SLIDE:
			break
	_pad(p).held = false
	p.step()
	var got := [_glide(p).state, p.grounded, p.xsp, p.move_lock]
	p.free()
	var m := H.flat_floor_map()
	m.fill_rect(12, 10, 116, 6, LevelCollisionMap.EMPTY)
	var q := _gliding(m, 120, 140)
	var slid := false
	for i in 80:
		q.step()
		slid = slid or _glide(q).state == SLIDE
		if _glide(q).state == FALL:
			break
	got.append([slid, _glide(q).state, q.height_radius, q.xsp > 0])
	q.free()
	return _result(got, [NONE, true, 0, 15, [true, FALL, 19, true]])


func test_aterriza_tras_caer() -> Variant:
	var p := _gliding(H.flat_floor_map(), 100, 60)
	_pad(p).held = false
	for i in 200:
		p.step()
		if p.grounded:
			break
	var got := [p.grounded, p.gsp, p.xsp, p.pixel_y(), p.move_lock, p.character.pose(),
			_glide(p).state]
	p.free()
	return _result(got, [true, 0, 0, 140, 15, CharacterMoves.Pose.LAND, NONE])


func test_en_pendiente_aterriza_corriendo() -> Variant:
	var got := []
	for dir: int in [1, -1]:
		var p := _gliding()
		p.gsp = 1500
		p.xsp = 900 * dir
		p.ground_angle = 0xD0
		_glide(p)._hit_floor(p)
		got.append([p.grounded, p.gsp, p.height_radius, _glide(p).state])
		p.free()
	return _result(got, [[true, 1500, 19, NONE], [true, -1500, 19, NONE]])


## Una pared que acaba justo bajo el centro no deja agarrarse (A304).
func test_pared_sin_agarre_cae() -> Variant:
	var m := LevelCollisionMap.create(128, 128)
	m.fill_rect(70, 0, 4, 64, m.add_tile(TileCollision.make_full()))
	var p := _gliding(m, 1080, 1000)
	for i in 30:
		p.step()
		if _glide(p).state != GLIDE:
			break
	var got := [_glide(p).state, p.xsp, p.height_radius, p.pixel_x() + 10 < 1120,
			PlayerTerrain.center_in_solid(p)]
	p.free()
	return _result(got, [FALL, 0, 19, true, false])


## En un hueco donde de pie no cabe, al soltar queda en bola.
func test_en_hueco_bajo_se_hace_bola() -> Variant:
	var m := H.flat_floor_map()
	m.fill_rect(0, 0, 128, 8, m.add_tile(TileCollision.make_full()))
	var p := _gliding(m, 100, 143)
	_pad(p).held = false
	p.step()
	var got := [p.rolling, p.height_radius, PlayerTerrain.center_in_solid(p),
			p.pixel_y() - 14 >= 128, p.pixel_y() + 14 <= 160]
	p.free()
	return _result(got, [true, 14, false, true, true])


func test_cada_forma_de_terminar() -> Variant:
	var endings: Dictionary = {
		"daño": func(p: Player) -> void:
			p.rings = 1
			PlayerHealth.touch_chk_hurt(p, p.pixel_x() + 8, null)
			p.step(),
		"muerte": func(p: Player) -> void:
			PlayerHealth.kill(p)
			p.step(),
		"ahogo": func(p: Player) -> void:
			PlayerWater.drown(p)
			p.step(),
		"resorte": func(p: Player) -> void:
			p.cancel_shield_move(),
		"objeto": func(p: Player) -> void:
			SolidObject.ride(LevelObject.new(), p),
		"rampa": func(p: Player) -> void:
			p.ramp = CorkscrewRamp.new()
			p.character.cancel_lost_states(p),
		"barra": func(p: Player) -> void:
			p.hang_wheel = RotateWheel.new()
			p.character.cancel_lost_states(p),
		"túnel": func(p: Player) -> void:
			p.in_roll_tunnel = true
			p.character.cancel_lost_states(p),
		"recarga": func(p: Player) -> void:
			p.reset_abilities(),
	}
	var errors: Array[String] = []
	for name: String in endings:
		var p := _gliding()
		(endings[name] as Callable).call(p)
		if _glide(p).state != NONE or p.height_radius != 19 or p.width_radius != 9:
			errors.append("%s: estado %d, radios %d/%d" % [name, _glide(p).state,
					p.width_radius, p.height_radius])
		p.free()
	return true if errors.is_empty() else "; ".join(errors)


func test_el_escudo_no_lo_corta() -> Variant:
	var p := _gliding()
	p.shield = PlayerHealth.SHIELD_FIRE
	var got := [_glide(p).state]
	p.free()
	return _result(got, [GLIDE])


func test_golpea_badniks_y_rebota_en_jefes() -> Variant:
	var p := _gliding()
	var bot := ShooterBot.create(1, "bot", p.pixel_x(), p.pixel_y() + 8)
	var got := [bot.touch(p, null), bot.dead, _glide(p).state]
	var body := Rect2i(p.pixel_x() - 8, p.pixel_y() - 8, 16, 16)
	got.append(BossCombat.strike_from_below(p, body))
	var bounced := p.xsp
	p.step()
	got.append([bounced < 0, _glide(p).state, p.xsp == bounced, p.height_radius,
			p.character.hits_from_below(p, Vector2i.ZERO)])
	p.free()
	return _result(got, [true, true, GLIDE, true, [true, FALL, true, 19, false]])


func test_dos_jugadores_con_estado_propio() -> Variant:
	var a := _gliding()
	var b := _jumping()
	b.step()
	_pad(a).left = true
	a.step()
	b.step()
	var got := [_glide(a).state, _glide(a).turn, _glide(b).state, _glide(b).turn,
			a.height_radius, b.height_radius, a.character != b.character]
	a.free()
	b.free()
	return _result(got, [GLIDE, 2, NONE, 0, 10, 14, true])


func test_jugable_en_depuracion_y_publicacion() -> Variant:
	var got := []
	for debug: bool in [true, false]:
		GameProgress.force_debug_build = debug
		got.append(CharacterCatalog.is_ready(CharacterCatalog.ID_KNUCKLES))
	GameProgress.reset_overrides()
	return _result(got, [true, true])


func test_recorre_final_fall_1_sin_atravesar() -> Variant:
	TailsNivel._launch(TailsNivel.FF1, CharacterCatalog.ID_KNUCKLES)
	var scene := TailsNivel._scene(TailsNivel.FF1, RandomInput.new(303))
	if scene == null:
		TailsNivel._clean()
		return "no montó Final Fall 1"
	var p: Player = scene.player
	var err := ""
	var seen := {GLIDE: 0, FALL: 0, SLIDE: 0}
	for i in 3000:
		scene.level.tick()
		if p.dead or p.hurt or p.drowning or p.hang_wheel != null:
			continue
		var state := _glide(p).state
		if state != NONE:
			seen[state] += 1
		# Agarrado (A304) conserva la caja de planeo.
		var gliding := state == GLIDE or state == SLIDE \
				or (p.character as KnucklesMoves).climb.state != KnucklesClimb.State.NONE
		if PlayerTerrain.center_in_solid(p):
			err = "tick %d: centro dentro del terreno en (%d, %d)" % [i, p.pixel_x(), p.pixel_y()]
		elif gliding != (p.height_radius == 10):
			err = "tick %d: estado %d con radio %d" % [i, state, p.height_radius]
		if err != "":
			break
	if err == "" and (seen[GLIDE] == 0 or seen[FALL] == 0 or seen[SLIDE] == 0):
		err = "no pasó por los tres estados: %s" % str(seen)
	scene.free()
	TailsNivel._clean()
	return true if err == "" else err
