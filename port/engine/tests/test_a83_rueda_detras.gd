extends RefCounted
## A83: la rueda de Rotate Block va detrás de Sonic (F9 #1908 y #1909).
## 'Active 4', 'Active 6', 'Active 7' y 'Rotate Block' reciben code=58 (al fondo
## de su capa); el Rotate Block está en la capa 1 (Middle, z -2) y Sonic en z 0.
## Cada pieza queda por delante del decorado Middle y por detrás de Sonic. Los
## valores esperados salen de los eventos, del layout y de la escena real.

const C := preload("res://engine/physics_constants.gd")
const ESCENA_TEST := preload("res://engine/tests/test_a13_escena.gd")
const SCENES := {
	1: preload("res://levels/final_fall/act_1/final_fall_1.tscn"),
	2: preload("res://levels/final_fall/act_2/final_fall_2.tscn"),
}
const SCREEN := Vector2i(427, 240)
## Piezas de la rueda: Active 7, Active 6, Active 4 y Rotate Block.
const WHEEL_HANDLES := [273, 264, 253, 1022]
## Radio de cada juego de radios (Active 7, Active 6, Active 4; #1909).
const SPOKE_RADII := {273: 32, 264: 48, 253: 62}
const EXPLOSION := 424
## [acto, ancla 'Rotate Hang Position' del layout].
const ANCHORS := [
	[1, Vector2i(8222, 1311)],
	[2, Vector2i(8046, 356)],
]


static func _tree_path(n: Node) -> Array[int]:
	var path: Array[int] = []
	var cur := n
	while cur != null and cur.get_parent() != null:
		path.append(cur.get_index())
		cur = cur.get_parent()
	path.reverse()
	return path


## true si a se dibuja detrás de b: z efectivo y, a igual z, orden del árbol.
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


## Escena real con decorado y vista de objetos (culling de la vista activo).
func _scene(act: int) -> Node2D:
	var sc: Node2D = SCENES[act].instantiate()
	sc.setup(SCREEN, true, ReplayInput.new())
	return sc


func _wheel_at(lv: Level, anchor: Vector2i) -> RotateWheel:
	for w: RotateWheel in lv.wheels:
		if w.center == anchor:
			return w
	return null


## Cuelga al jugador de la rueda del ancla (y deja que el nivel lo coloque).
func _hang(sc: Node2D, anchor: Vector2i) -> RotateWheel:
	var lv: Level = sc.level
	var w := _wheel_at(lv, anchor)
	if w == null:
		return null
	var p: Player = sc.player
	p.set_pixel_position(anchor.x, anchor.y)
	p.grab_hang(w, 0)
	lv.camera.reset_to_target()
	lv.tick()
	return w


## Piezas dibujadas de la rueda w en sus posiciones actuales.
func _pieces_of(sc: Node2D, w: RotateWheel) -> Array:
	var ov: LevelObjectsView = sc.objects_view
	var spots: Array[Vector2i] = [w.center]
	for h: int in SPOKE_RADII:
		for i in C.ROTATE_ARMS:
			spots.append(w.arm_point(i, int(SPOKE_RADII[h])))
	var out: Array = []
	for h: int in WHEEL_HANDLES:
		for fx in ov.effects.of_handle(h):
			if spots.has(Vector2i(fx.sprite.position)):
				out.append(fx)
	return out


## Cada pieza de la rueda: z menor que el del jugador y no menor que el del
## decorado Middle; además se dibuja delante del Middle y detrás de Sonic.
func _check_pieces(sc: Node2D, where: String, bad: Array) -> void:
	var ov: LevelObjectsView = sc.objects_view
	var p: Player = sc.player
	var middle: Node2D = sc.decor.layer_nodes[1]
	if middle == null:
		bad.append("%s: sin decorado Middle" % where)
		return
	var zp := ESCENA_TEST._effective_z(p)
	var zm := ESCENA_TEST._effective_z(middle)
	for h: int in WHEEL_HANDLES:
		var fxs: Array = ov.effects.of_handle(h)
		if fxs.is_empty():
			bad.append("%s: sin piezas de %d" % [where, h])
		for fx in fxs:
			var s: Sprite2D = fx.sprite
			var z := ESCENA_TEST._effective_z(s)
			if z >= zp:
				bad.append("%s: pieza %d con z %d >= jugador %d" % [where, h, z, zp])
			if z < zm:
				bad.append("%s: pieza %d con z %d < Middle %d" % [where, h, z, zm])
			if not _draws_behind(middle, s):
				bad.append("%s: pieza %d delante del Middle" % [where, h])
			if not _draws_behind(s, p):
				bad.append("%s: pieza %d no queda detrás de Sonic" % [where, h])


# 1. En ambos actos, colgado y con la rueda girando (varios ángulos), todas las
# piezas quedan detrás del jugador y no por detrás del decorado Middle.
func test_rueda_detras_en_ambos_actos() -> Variant:
	var bad: Array = []
	for c: Array in ANCHORS:
		var act: int = c[0]
		var anchor: Vector2i = c[1]
		var sc := _scene(act)
		var w := _hang(sc, anchor)
		if w == null:
			bad.append("acto %d: sin rueda en %s" % [act, str(anchor)])
			sc.free()
			continue
		var p: Player = sc.player
		if p.hang_wheel == null:
			bad.append("acto %d: el jugador no quedó colgado" % act)
		for t in 12:
			_check_pieces(sc, "acto %d tick %d" % [act, t], bad)
			sc.level.tick()
			if p.hang_wheel == null:
				bad.append("acto %d tick %d: se soltó" % [act, t])
				break
		sc.free()
	return true if bad.is_empty() else str(bad)


# 2. Al salir de la vista (culling) las piezas se liberan y, al volver, las
# nuevas vuelven a quedar detrás de Sonic.
func test_z_se_mantiene_al_salir_y_volver() -> Variant:
	var bad: Array = []
	var anchor: Vector2i = ANCHORS[0][1]
	var sc := _scene(1)
	var lv: Level = sc.level
	var p: Player = sc.player
	var w := _hang(sc, anchor)
	if w == null:
		sc.free()
		return "sin rueda en %s" % str(anchor)
	if _pieces_of(sc, w).is_empty():
		bad.append("antes de salir no hay piezas de la rueda")
	_check_pieces(sc, "colgado", bad)
	# Salir de la vista: el jugador se suelta y se aleja más de WHEEL_RANGE.
	p.release_hang()
	p.set_pixel_position(anchor.x + 1000, anchor.y)
	lv.camera.reset_to_target()
	lv.tick()
	if not _pieces_of(sc, w).is_empty():
		bad.append("las piezas de la rueda no se liberaron al salir de la vista")
	# Volver a la vista y colgarse de nuevo.
	p.set_pixel_position(anchor.x, anchor.y)
	p.grab_hang(w, 0)
	lv.camera.reset_to_target()
	lv.tick()
	if _pieces_of(sc, w).is_empty():
		bad.append("al volver no se crearon las piezas de la rueda")
	for t in 4:
		_check_pieces(sc, "vuelta tick %d" % t, bad)
		lv.tick()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 3. Los demás efectos no cambian de z: una explosión sigue en el de Sonic (0).
func test_explosion_conserva_z() -> Variant:
	var sc := _scene(1)
	var lv: Level = sc.level
	var p: Player = sc.player
	var ov: LevelObjectsView = sc.objects_view
	lv.badniks[0].kill_by(p, lv)
	lv.tick()
	var boom: Array = ov.effects.of_handle(EXPLOSION)
	if boom.is_empty():
		sc.free()
		return "no se creó la explosión %d" % EXPLOSION
	var bad: Array = []
	for fx in boom:
		var s: Sprite2D = fx.sprite
		if s.z_index != 0:
			bad.append("explosión con z_index %d (esperado 0)" % s.z_index)
		if ESCENA_TEST._effective_z(s) != 0:
			bad.append("explosión con z efectivo %d (esperado 0)" % ESCENA_TEST._effective_z(s))
	sc.free()
	return true if bad.is_empty() else str(bad)
