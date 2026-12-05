extends RefCounted
## Comprueba physics_constants.gd contra los valores de docs/PLAN.md sección 3,
## convertidos a mano a subpíxeles (x256).

const C = preload("res://engine/physics_constants.gd")


func test_suelo() -> Variant:
	return [C.SUBPIXELS_PER_PIXEL, C.ACCEL, C.DECEL, C.FRICTION, C.TOP_SPEED, C.DECEL_QUIRK_SPEED] == [256, 12, 128, 12, 1536, 128]


func test_aire() -> Variant:
	return [C.AIR_ACCEL, C.GRAVITY, C.JUMP_FORCE, C.JUMP_FORCE_KNUCKLES, C.JUMP_RELEASE_CAP, C.MAX_FALL_SPEED] == [24, 56, 1664, 1536, 1024, 4096]


func test_pendientes_y_rodar() -> Variant:
	return [C.SLOPE_FACTOR_NORMAL, C.SLOPE_FACTOR_ROLL_UP, C.SLOPE_FACTOR_ROLL_DOWN, C.ROLL_FRICTION, C.ROLL_DECEL] == [32, 20, 80, 6, 32]


func test_bajo_el_agua() -> Variant:
	return [C.UW_ACCEL, C.UW_DECEL, C.UW_FRICTION, C.UW_TOP_SPEED, C.UW_GRAVITY, C.UW_JUMP_FORCE] == [6, 64, 6, 768, 16, 896]


func test_tails_ai_delay() -> Variant:
	return C.TAILS_AI_DELAY_FRAMES == 16
