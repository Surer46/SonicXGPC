extends RefCounted
## Datos de colisión por celda, mapa de nivel y cámara.


func test_tile_full_y_flat() -> Variant:
	var f := TileCollision.make_full()
	var h5 := TileCollision.make_flat(5)
	if not f.is_valid() or not h5.is_valid():
		return "datos inválidos"
	if f.height_at(0) != 16 or f.width_at(15) != 16:
		return "celda llena mal"
	# Altura 5: filas 11..15 llenas, 0..10 vacías.
	if h5.height_at(7) != 5 or h5.width_at(10) != 0 or h5.width_at(11) != 16:
		return "celda de altura 5 mal"
	return true


func test_mapa_capas_a_y_b() -> Variant:
	var m := LevelCollisionMap.create(4, 4)
	var full := m.add_tile(TileCollision.make_full())
	m.set_cell(LevelCollisionMap.Layer.A, 1, 2, full)
	if m.get_cell_at(LevelCollisionMap.Layer.A, 16, 32) == null:
		return "A en (16,32) debería tener celda"
	if m.get_cell_at(LevelCollisionMap.Layer.A, 31, 47) == null:
		return "A en (31,47) debería tener celda"
	if m.get_cell_at(LevelCollisionMap.Layer.B, 16, 32) != null:
		return "B debería estar vacía"
	if m.get_cell_at(LevelCollisionMap.Layer.A, 32, 32) != null:
		return "A en (32,32) debería estar vacía"
	if m.get_cell_at(LevelCollisionMap.Layer.A, -1, 32) != null or m.get_cell(LevelCollisionMap.Layer.A, 4, 0) != null:
		return "fuera del mapa debe ser null"
	return true


func test_camara_sigue_target_en_entero() -> Variant:
	var root := (Engine.get_main_loop() as SceneTree).root
	var target := Node2D.new()
	var other := Node2D.new()
	var cam := PixelCamera.new()
	root.add_child(target)
	root.add_child(other)
	root.add_child(cam)
	target.position = Vector2(10.75, 20.25)
	other.position = Vector2(-3.5, 7.0)
	cam.target = target
	cam.snap_to_target()
	var p1 := cam.global_position
	cam.target = other
	cam.snap_to_target()
	var p2 := cam.global_position
	cam.free()
	target.free()
	other.free()
	if p1 != Vector2(10, 20) or p2 != Vector2(-4, 7):
		return "p1 %s, p2 %s" % [p1, p2]
	return true
