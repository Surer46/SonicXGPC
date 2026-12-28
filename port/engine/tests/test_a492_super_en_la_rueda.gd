extends RefCounted
## A492: agarrarse a una rueda o barra no cancela la forma Super.

const H := preload("res://engine/tests/helpers.gd")
const WHO: Array[int] = [PhysicsConstants.CHARACTER_SONIC,
	PhysicsConstants.CHARACTER_TAILS, PhysicsConstants.CHARACTER_KNUCKLES]


func test_super_se_conserva_y_gasta_anillos_en_rueda_y_barra() -> Variant:
	var bad := ""
	for who: int in WHO:
		for bar: bool in [false, true]:
			var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
			if who == PhysicsConstants.CHARACTER_TAILS:
				p.character = TailsMoves.new()
			elif who == PhysicsConstants.CHARACTER_KNUCKLES:
				p.character = KnucklesMoves.new()
			p.super_form.active = true
			p.super_form.ring_ticks = 1
			p.rings = 10
			if bar:
				var hang_bar := HangBar.new()
				PlayerHang.grab_bar(p, hang_bar)
			else:
				PlayerHang.grab_hang(p, RotateWheel.create(0, Vector2i(64, 100)), 0)
			p.super_form.spend(p)
			if not p.super_form.active or p.rings != 9:
				bad += "personaje=%d barra=%s super=%s anillos=%d; " % [
					who, bar, p.super_form.active, p.rings]
			p.free()
	return true if bad.is_empty() else bad


func test_sin_super_agarre_queda_igual() -> Variant:
	var bad := ""
	for who: int in WHO:
		for bar: bool in [false, true]:
			var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
			if who == PhysicsConstants.CHARACTER_TAILS:
				p.character = TailsMoves.new()
			elif who == PhysicsConstants.CHARACTER_KNUCKLES:
				p.character = KnucklesMoves.new()
			if bar:
				PlayerHang.grab_bar(p, HangBar.new())
			else:
				PlayerHang.grab_hang(p, RotateWheel.create(0, Vector2i(64, 100)), 0)
			if p.super_form.active or (p.hang_bar == null) != (not bar) \
					or (p.hang_wheel == null) != bar or p.grounded:
				bad += "personaje=%d barra=%s rueda=%s grounded=%s; " % [
					who, bar, p.hang_wheel != null, p.grounded]
			p.free()
	return true if bad.is_empty() else bad
