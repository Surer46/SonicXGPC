extends RefCounted
## A384: la pausa anclada arriba al centro (Special Stages) queda en el centro de
## la pantalla aunque la muesca del teléfono ocupe un solo lado.

const VIEW := Vector2i(520, 240)
const NOTCH := 24
const PHONE := Vector2i(2772, 1280)


static func _center_x(notch_left: int, notch_right: int) -> Vector2:
	var scale := PHONE.x / float(VIEW.x)
	ScreenMode.safe_area_override = Rect2i(
		roundi(notch_left * scale), 0,
		PHONE.x - roundi((notch_left + notch_right) * scale), PHONE.y)
	var tc := TouchControls.new()
	tc.setup(VIEW, UserSettings.active(), false)
	tc.set_piece_anchor("pause", TouchLayout.ANCHOR_TOP_CENTER, Vector2i(0, 8))
	var out := Vector2(Rect2(tc.piece_rect("pause")).get_center().x,
		float(ScreenMode.safe_rect(VIEW).get_center().x))
	tc.free()
	return out


func test_centro_de_la_pantalla_con_muesca() -> Variant:
	var selected := ScreenMode.selected
	var area := ScreenMode.safe_area_override
	var screen := ScreenMode.screen_size_override
	ScreenMode.selected = ScreenMode.Aspect.ASPECT_AUTO
	ScreenMode.screen_size_override = PHONE
	var none := _center_x(0, 0)
	var left := _center_x(NOTCH, 0)
	var right := _center_x(0, NOTCH)
	ScreenMode.selected = selected
	ScreenMode.safe_area_override = area
	ScreenMode.screen_size_override = screen
	if absf(left.y - right.y) < NOTCH * 0.5:
		return "la muesca simulada no mueve el área segura: %s / %s" % [left, right]
	for c: Vector2 in [none, left, right]:
		if absf(c.x - VIEW.x * 0.5) > 0.5:
			return "pausa en x = %.1f; esperado %.1f" % [c.x, VIEW.x * 0.5]
	return true
