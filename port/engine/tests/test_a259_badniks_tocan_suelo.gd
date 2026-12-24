extends RefCounted
## A259: la rana y el motobug apoyan en el césped la última fila de su dibujo
## (flotaban 1 px).

const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const TICKS := 260
const NEAR_X := 70


func test_la_rana_toca_el_suelo() -> Variant:
	return _check(func(b: Badnik) -> bool: return b is Frog and (b as Frog).landed)


func test_el_motobug_toca_el_suelo() -> Variant:
	return _check(func(b: Badnik) -> bool: return b is Motobug)


## Acerca al jugador al primer badnik que cumple el tipo y mide la
## separación entre su última fila opaca y el terreno.
func _check(ready_to_measure: Callable) -> Variant:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(Vector2i(426, 240), false, null)
	var level: Level = sc.level
	var view: LevelObjectsView = VIEW.new()
	view.culling = false
	level.add_child(view)
	view.setup(level)
	var measured := 0
	var err := ""
	for b: Badnik in level.badniks.duplicate():
		if measured > 0 or not (b is Frog or b is Motobug):
			continue
		for t in TICKS:
			sc.player.set_pixel_position(b.x - NEAR_X, b.y - 10)
			sc.player.invulnerable_time = 100
			level.tick()
			view.tick()
			if t < 120 or not b.active or not ready_to_measure.call(b):
				continue
			var gap := _gap(level, view, b)
			measured += 1
			if gap != 0:
				err = "%s en (%d, %d) queda a %d px del suelo" % [b.object_name, b.x, b.y, gap]
				break
	sc.free()
	if err != "":
		return err
	return true if measured > 0 else "no se midió ningún badnik"


func _gap(level: Level, view: LevelObjectsView, b: Badnik) -> int:
	var sprite: Sprite2D = view._entries[b.get_instance_id()].sprite
	var image := sprite.texture.get_image()
	if image.is_compressed():
		image.decompress()
	var bottom := int(sprite.position.y + sprite.offset.y) + image.get_used_rect().end.y - 1
	return TileSensor.object_floor_dist(level.collision_map, LevelCollisionMap.Layer.A, b.x, bottom, 0)
