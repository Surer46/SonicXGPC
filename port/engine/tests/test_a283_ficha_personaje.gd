extends RefCounted
## A283: medidas, fuerza de salto e identidad del personaje salen de su ficha
## (CharacterMoves).

const C := preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")

const TEST_W := 8
const TEST_H := 15
const TEST_RW := 6
const TEST_RH := 11
const TEST_JUMP := 1400
const TEST_UW_JUMP := 750
const FLOOR_Y := 160


static func _custom_sheet(char_id: int = C.CHARACTER_TAILS) -> CharacterMoves:
	var m := CharacterMoves.new()
	m.id = char_id
	m.width_radius = TEST_W
	m.height_radius = TEST_H
	m.roll_width_radius = TEST_RW
	m.roll_height_radius = TEST_RH
	m.jump_force = TEST_JUMP
	m.uw_jump_force = TEST_UW_JUMP
	return m


static func _player_on_floor(source: InputSource, sheet: CharacterMoves) -> Player:
	var map := H.flat_floor_map()
	var p := H.make_player(map, source)
	p.character = sheet
	p.set_pixel_position(64, FLOOR_Y - sheet.height_radius - 1)
	return p


static func _run(p: Player, ticks: int) -> void:
	for i in ticks:
		p.step()


func test_a_sonic_conserva_valores_de_fabrica() -> Variant:
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	var m := p.character
	var got := [
		p.character_id,
		m.width_radius, m.height_radius,
		m.roll_width_radius, m.roll_height_radius,
		m.jump_force, m.uw_jump_force,
		p.width_radius, p.height_radius,
		p.roll_y_shift(),
	]
	p.free()
	var want := [
		C.CHARACTER_SONIC,
		C.SONIC_WIDTH_RADIUS, C.SONIC_HEIGHT_RADIUS,
		C.SONIC_ROLL_WIDTH_RADIUS, C.SONIC_ROLL_HEIGHT_RADIUS,
		C.JUMP_FORCE, C.UW_JUMP_FORCE,
		C.SONIC_WIDTH_RADIUS, C.SONIC_HEIGHT_RADIUS,
		C.ROLL_Y_SHIFT,
	]
	return true if got == want else "Sonic %s, esperado %s" % [got, want]


func test_b_ficha_propia_para_rodar_y_frenar() -> Variant:
	var input := H.hold(true, false, 40)
	input.add(InputState.make(false, false, false, true), 1)
	input.add(InputState.make(), 120)
	var p := _player_on_floor(input, _custom_sheet())
	_run(p, 1)
	var stand_ok := [p.width_radius, p.height_radius, p.pixel_y() + p.height_radius]
	_run(p, 39)
	var y_before_roll := p.pixel_y()
	_run(p, 1)
	var rolling_ok := [
		p.rolling, p.width_radius, p.height_radius,
		p.pixel_y() - y_before_roll,
		p.pixel_y() + p.height_radius,
	]
	_run(p, 120)
	var stopped_ok := [p.rolling, p.width_radius, p.height_radius, p.pixel_y() + p.height_radius]
	p.free()
	var expected_foot := FLOOR_Y - 1
	var got := [stand_ok, rolling_ok, stopped_ok]
	var want := [
		[TEST_W, TEST_H, expected_foot],
		[true, TEST_RW, TEST_RH, TEST_H - TEST_RH, expected_foot],
		[false, TEST_W, TEST_H, expected_foot],
	]
	return true if got == want else "rodar %s, esperado %s" % [got, want]


func test_c_ficha_propia_salta_y_aterriza_sin_hundirse() -> Variant:
	for uw: bool in [false, true]:
		var p := _player_on_floor(H.jump_input(10, 120), _custom_sheet())
		p.underwater = uw
		_run(p, 1)
		var expected_ysp := -TEST_UW_JUMP if uw else -TEST_JUMP
		var jump_ok := [p.ysp, p.rolling, p.width_radius, p.height_radius]
		var landed := false
		for i in 120:
			p.step()
			if p.grounded:
				landed = true
				break
		var land_ok := [landed, p.rolling, p.width_radius, p.height_radius, p.pixel_y() + p.height_radius]
		p.free()
		var want_jump := [expected_ysp, true, TEST_RW, TEST_RH]
		var want_land := [true, false, TEST_W, TEST_H, FLOOR_Y - 1]
		if jump_ok != want_jump or land_ok != want_land:
			return "agua=%s salto=%s (esperado %s) aterrizaje=%s (esperado %s)" % [uw, jump_ok, want_jump, land_ok, want_land]
	return true


func test_d_identidad_sale_de_la_ficha_sin_metadata() -> Variant:
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	# La metadata antigua ya no manda.
	p.set_meta("character_id", C.CHARACTER_KNUCKLES)
	var sonic_id := p.character_id
	var sonic_is_knux := KnuxRock.is_knuckles(p)
	p.character = _custom_sheet(C.CHARACTER_KNUCKLES)
	var knux_id := p.character_id
	var knux_is_knux := KnuxRock.is_knuckles(p)
	var box_stand := LevelTriggers.character_sensor_box(p)
	p.rolling = true
	var box_roll := LevelTriggers.character_sensor_box(p)
	p.free()
	var got := [
		sonic_id, sonic_is_knux,
		knux_id, knux_is_knux,
		box_stand.size.y, box_roll.size.y,
	]
	var want := [
		C.CHARACTER_SONIC, false,
		C.CHARACTER_KNUCKLES, true,
		C.FUSION_CHAR_SENSOR_TOP + maxi(C.FUSION_CHAR_SENSOR_BOTTOM, TEST_H + C.FUSION_CHAR_SENSOR_FLOOR_MARGIN),
		C.FUSION_CHAR_SENSOR_TOP + maxi(C.FUSION_CHAR_SENSOR_BOTTOM, TEST_RH + C.FUSION_CHAR_SENSOR_FLOOR_MARGIN),
	]
	return true if got == want else "identidad/sensor %s, esperado %s" % [got, want]
