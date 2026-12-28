extends RefCounted
## A481: las estalactitas de Peak Panic se dibujan dentro de la capa del decorado,
## delante de la pared y detrás de la plataforma de la que cuelgan.

const C := preload("res://engine/physics_constants.gd")
const ACTS := {
	"res://levels/peak_panic/act_1/peak_panic_1.tscn": 10,
	"res://levels/peak_panic/act_2/peak_panic_2.tscn": 15,
}


static func _open(path: String) -> Node2D:
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	if not scene.setup(Vector2i(427, 240), true, InputSource.new()):
		scene.free()
		return null
	scene.flush_staged_setup()
	scene.objects_view.culling = false
	return scene


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _icicles(scene: Node2D) -> Array:
	return scene.level.zone_objects.filter(func(o: ZoneObject) -> bool: return o.object_name == "Spike")


static func _draw_icicles(scene: Node2D, list: Array) -> void:
	for o: ZoneObject in list:
		o.loaded = true
		o.near_view = true
	scene.objects_view.tick()


## "" si el sprite está entre la pared y la plataforma.
static func _order_error(scene: Node2D, o: ZoneObject) -> String:
	var s: Sprite2D = scene.objects_view.sprite_of(o.get_instance_id())
	if s == null or not s.visible:
		return "no se dibuja"
	var layer: Node2D = scene.decor.layer_nodes[1]
	var slot := s.get_parent() as Node2D
	if slot == null or slot.get_parent() != layer:
		return "fuera de la capa del decorado"
	if s.z_as_relative or s.z_index != layer.z_index:
		return "z %d distinto del de la capa" % s.z_index
	var body := Rect2(o.spawn_x, o.spawn_y, C.PP_ICICLE_WIDTH, C.PP_ICICLE_HEIGHT)
	var root := Rect2(o.spawn_x, o.spawn_y, C.PP_ICICLE_WIDTH, 1)
	var covers := 0
	for piece: Node in layer.get_children():
		if not piece is Sprite2D:
			continue
		var rect := LevelDecor.sprite_rect(piece)
		if piece.has_meta("solid") and rect.intersects(root):
			covers += 1
			if piece.get_index() < slot.get_index():
				return "delante de su plataforma"
		elif not piece.has_meta("solid") and rect.intersects(body) \
				and piece.get_index() > slot.get_index():
			return "detrás de la pared"
	return "" if covers > 0 else "sin plataforma encima"


func test_las_estalactitas_cuelgan_entre_la_pared_y_la_plataforma() -> Variant:
	var errors := ""
	for path: String in ACTS:
		var scene := _open(path)
		if scene == null:
			return "%s no carga" % path
		var list := _icicles(scene)
		if list.size() != ACTS[path]:
			errors += "%s: %d estalactitas; " % [path.get_file(), list.size()]
		_draw_icicles(scene, list)
		for o: ZoneObject in list:
			var error := _order_error(scene, o)
			if error != "":
				errors += "%s id %d: %s; " % [path.get_file(), o.id, error]
		_close(scene)
	return true if errors == "" else errors


func test_al_caer_clavarse_y_recargar_no_cambia_de_sitio() -> Variant:
	var scene := _open(ACTS.keys()[1])
	if scene == null:
		return "no carga"
	var list := _icicles(scene)
	var o: ZoneObject = list[0]
	var errors := ""
	_draw_icicles(scene, [o])
	var view: LevelObjectsView = scene.objects_view
	var s: Sprite2D = view.sprite_of(o.get_instance_id())
	var slot := s.get_parent()
	o.y += 100
	_draw_icicles(scene, [o])
	if s.get_parent() != slot or s.position != Vector2(o.x, o.y):
		errors += "al caer: %s en %s; " % [s.position, s.get_parent().name]
	o.loaded = false
	view.tick()
	if s.visible:
		errors += "descargada sigue visible; "
	o.reset_spawn()
	_draw_icicles(scene, [o])
	if s.get_parent() != slot or not s.visible:
		errors += "al recargar cambia de sitio; "
	# Ordenar la vista no toca las metidas en el decorado.
	view._sort_children()
	if s.get_parent() != slot:
		errors += "_sort_children la saca; "
	view.clear()
	if is_instance_valid(s):
		errors += "clear() deja el sprite en el decorado; "
	_close(scene)
	return true if errors == "" else errors


func test_sin_pieza_encima_se_dibuja_como_antes() -> Variant:
	var scene := _open(ACTS.keys()[0])
	if scene == null:
		return "no carga"
	var o: ZoneObject = _icicles(scene)[0]
	o.spawn_y = -10000
	# El hueco se busca una vez por entrada: la vista se rehace para buscarlo.
	scene.objects_view.setup(scene.level)
	scene.objects_view.culling = false
	_draw_icicles(scene, [o])
	var s: Sprite2D = scene.objects_view.sprite_of(o.get_instance_id())
	var result: Variant = true
	if s == null or not s.visible or s.get_parent() != scene.objects_view:
		result = "la estalactita sin plataforma se pierde: %s" % [
				"sin sprite" if s == null else "visible=%s padre=%s" % [s.visible, s.get_parent().name]]
	_close(scene)
	return result
