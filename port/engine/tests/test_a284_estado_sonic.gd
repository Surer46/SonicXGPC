extends RefCounted
## A284: el peel-out y el chaos dash son de Sonic (#37, #717 y #718 exigen
## GlobalVal(1:B) == 0). Con la ficha base (CharacterMoves) no hay ninguno. El
## primer valor de cada par (Sonic) demuestra que el caso llega.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")


## Arriba + salto desde reposo: [pose de carga, saltó].
static func _peelout_case(moves: CharacterMoves) -> Array:
	var r := ReplayInput.new().add(InputState.make(false, false, true, false, true, true), 1)
	var p := H.make_player(H.flat_floor_map(), r)
	p.character = moves
	p.step()
	var got := [p.character.pose() == CharacterMoves.Pose.PEELOUT_CHARGE, p.jumping]
	p.free()
	return got


## Más ticks de los necesarios a velocidad de chaos dash: [boost activo, gsp subido].
static func _chaos_case(moves: CharacterMoves) -> Array:
	var ticks := C.CHAOS_DASH_TICKS + 1
	var p := H.make_player(H.flat_floor_map(), H.hold(true, false, ticks))
	p.character = moves
	for i in ticks:
		p.gsp = C.CHAOS_DASH_MIN_SPEED
		p.step()
	var got := [p.is_boosting(), p.gsp >= C.CHAOS_DASH_SPEED]
	p.free()
	return got


func test_a_sin_peelout_con_la_ficha_base() -> Variant:
	var got := [_peelout_case(SonicMoves.new()), _peelout_case(CharacterMoves.new())]
	var want := [[true, false], [false, true]]
	return true if got == want else "%s, esperado %s" % [got, want]


func test_b_sin_chaos_dash_con_la_ficha_base() -> Variant:
	var got := [_chaos_case(SonicMoves.new()), _chaos_case(CharacterMoves.new())]
	var want := [[true, true], [false, false]]
	return true if got == want else "%s, esperado %s" % [got, want]
