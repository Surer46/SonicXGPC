extends RefCounted
## A498: pared sin sonido, barras quietas y sonidos de agarre en el tick correcto.

const C := preload("res://engine/physics_constants.gd")
const BASE := preload("res://engine/tests/test_a480_barras_de_colgarse.gd")


func test_salto_colgado_conserva_impulso_lateral() -> Variant:
	var bad := ""
	for dir: Array in [[true, false, -C.ROTATE_JUMP_XSP], [false, true, C.ROTATE_JUMP_XSP]]:
		var lv: Level = BASE.new()._level()
		var pad := BASE.Pad.new()
		var p := BASE.new()._drop(lv, pad, 420)
		PlayerHang.grab_bar(p, lv.zone_objects[0] as HangBar)
		pad.state = InputState.make(dir[0], dir[1], false, false, true, true)
		lv.tick()
		if p.hang_bar != null or p.xsp != dir[2]:
			bad += "%s: hang=%s xsp=%d; " % [str(dir), str(p.hang_bar != null), p.xsp]
		lv.free()
	return true if bad.is_empty() else bad
