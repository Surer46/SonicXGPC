extends RefCounted
## A608: puntas planas de plataforma en Peak Panic 2 no deben dar ángulo >= 8
## al caer recto cerca de la punta (de -16 a +13 px).

const H := preload("res://engine/tests/helpers.gd")

const PP2_COLLISION := "res://assets/peak_panic/collision/act2.json"
const SNOW_TIPS := [
	Vector2i(19811, 4319),
	Vector2i(20191, 4030),
	Vector2i(21342, 4287),
]
const MAX_TILT := 8
const DROP_HEIGHT := 48
const MAX_TICKS := 60


static func _angle_tilt(angle: int) -> int:
	var a := angle & 0xFF
	return mini(a, 256 - a)


static func test_puntas_nieve_no_inclinan() -> Variant:
	var map := LevelCollisionMap.load_json(PP2_COLLISION)
	if map == null:
		return "no se pudo cargar " + PP2_COLLISION
	var level := Level.new()
	if not level.load_map(map):
		level.free()
		return "no se pudo montar " + PP2_COLLISION
	var p := level.add_player(InputSource.new(), 0, 0)
	p.invincible = true
	p.collision_layer_index = LevelCollisionMap.Layer.A
	level.camera.set_target(p)

	var failures: PackedStringArray = []
	for tip: Vector2i in SNOW_TIPS:
		for dx in range(-16, 14):
			var start_x := tip.x + dx
			var start_y := tip.y - DROP_HEIGHT
			p.set_stand_radii()
			p.set_pixel_position(start_x, start_y)
			p.xsp = 0
			p.ysp = 0
			p.gsp = 0
			p.grounded = false
			p.ground_angle = 0
			p.rolling = false
			p.move_lock = 0
			level.camera.reset_to_target()
			for t in MAX_TICKS:
				level.tick()
				if p.grounded:
					var tilt := _angle_tilt(p.ground_angle)
					if tilt >= MAX_TILT:
						failures.append("punta (%d,%d) dx=%d tick=%d pos=(%d,%d) angle=%d" % [
							tip.x, tip.y, dx, t, p.pixel_x(), p.pixel_y(), p.ground_angle
						])
					break
				if p.pixel_y() > tip.y + 32:
					break
	level.free()
	if failures.is_empty():
		return true
	return "%d fallos: %s" % [failures.size(), "; ".join(failures.slice(0, 6))]
