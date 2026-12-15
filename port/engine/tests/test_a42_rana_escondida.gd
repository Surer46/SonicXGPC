extends RefCounted
## A42: la rana escondida del Acto 1 se dibuja detrás del terreno de primer
## plano hasta que salta.
##
## Original: #1624 (inicio del cuadro) hace Mantis Badnik code=61 [1]
## (Move to Layer; los números de capa de los eventos de Fusion empiezan en 1,
## así que [1] es la capa 0 del layout, Level (Low)) y code=57 (Bring to
## Front); #1650, al empezar el salto, la mueve a [2] (capa 1 del layout,
## Middle) y la manda al fondo (code=58). El port dibuja los objetos sobre el
## decorado de su capa, así que sin el cambio la rana se veía en el césped
## desde el principio.

const SCENE := preload("res://levels/final_fall_1.tscn")
const ESCENA_TEST := preload("res://engine/tests/test_a13_escena.gd")
const SCREEN := Vector2i(400, 240)
## Rana real del Acto 1, sobre el césped de la capa Middle.
const FROG_ID := 175


func _scene() -> Node2D:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(SCREEN, true, ReplayInput.new())
	# Sin culling: la rana está fuera de la vista inicial y la prueba mira su
	# orden de dibujo, no que quepa en pantalla.
	sc.objects_view.culling = false
	sc.objects_view.tick()
	return sc


static func _tree_path(n: Node) -> Array[int]:
	var path: Array[int] = []
	var cur := n
	while cur != null and cur.get_parent() != null:
		path.append(cur.get_index())
		cur = cur.get_parent()
	path.reverse()
	return path


## true si a se dibuja detrás de b, con el mismo criterio que A13/A45: z
## efectivo y, a igual z, orden del árbol.
static func _draws_behind(a: Node, b: Node) -> bool:
	var za := ESCENA_TEST._effective_z(a)
	var zb := ESCENA_TEST._effective_z(b)
	if za != zb:
		return za < zb
	var pa := _tree_path(a)
	var pb := _tree_path(b)
	for i in mini(pa.size(), pb.size()):
		if pa[i] != pb[i]:
			return pa[i] < pb[i]
	return pa.size() < pb.size()


func _find_frog(level: Level) -> Frog:
	for b: Badnik in level.badniks:
		if b is Frog and b.id == FROG_ID:
			return b as Frog
	return null


func _find_motobug(level: Level) -> Motobug:
	for b: Badnik in level.badniks:
		if b is Motobug:
			return b as Motobug
	return null


func test_rana_escondida_detras_y_saltando_delante() -> Variant:
	var bad: Array = []
	var sc := _scene()
	var level: Level = sc.level
	var ov: LevelObjectsView = sc.objects_view
	var low := sc.decor.layer_nodes[0] as Node2D
	var middle := sc.decor.layer_nodes[1] as Node2D
	var fg := _find_frog(level)
	if fg == null or ov == null or low == null or middle == null:
		sc.free()
		return "faltan la rana %d, la vista o las capas Low/Middle" % FROG_ID
	var sprite := ov.sprite_of(fg.get_instance_id())
	if sprite == null:
		sc.free()
		return "la vista no dibuja la rana %d" % FROG_ID
	if fg.jumped:
		bad.append("la rana %d ya había saltado al cargar" % FROG_ID)
	# Sin saltar: capa Low (#1624), delante del decorado Low y detrás del
	# terreno Middle (el césped donde está metida).
	if sprite.z_index != low.z_index:
		bad.append("en reposo z=%d, se esperaba Low z=%d" % [sprite.z_index, low.z_index])
	if _draws_behind(sprite, low):
		bad.append("en reposo quedó detrás del decorado Low")
	if not _draws_behind(sprite, middle):
		bad.append("en reposo no quedó detrás del terreno Middle")

	# El jugador se acerca por delante: la rana salta en el siguiente tick.
	var p: Player = sc.player
	p.set_pixel_position(fg.x - 40, fg.y)
	p.grounded = true
	level.camera.reset_to_target()
	level.tick()
	if not fg.jumped:
		bad.append("la rana %d no saltó con el jugador a 40 px" % FROG_ID)
	# Al saltar (#1650, [2] = capa 1 del layout, Middle): mismo z que los
	# objetos de su capa y delante del terreno, como el resto de badniks.
	if sprite.z_index != middle.z_index:
		bad.append("saltando z=%d, se esperaba Middle z=%d" % [sprite.z_index, middle.z_index])
	if _draws_behind(sprite, middle):
		bad.append("saltando quedó detrás del terreno Middle")

	# Otro badnik de la capa Middle conserva su orden.
	var mb := _find_motobug(level)
	var mb_sprite := ov.sprite_of(mb.get_instance_id()) if mb != null else null
	if mb_sprite == null:
		bad.append("la vista no dibuja ningún Motobug")
	else:
		if mb_sprite.z_index != middle.z_index:
			bad.append("Motobug z=%d, se esperaba Middle z=%d" % [mb_sprite.z_index, middle.z_index])
		if _draws_behind(mb_sprite, middle):
			bad.append("Motobug quedó detrás del terreno Middle")
	sc.free()
	return true if bad.is_empty() else str(bad)
