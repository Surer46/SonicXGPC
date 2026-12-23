extends RefCounted
## A39c: el fuego de Eggman (F9 G214 #1988-#1997 y #2014-#2016, G8 #153-#158).
## Solo dibujo: 'Fire Ball' (#153) y 'Active 65' (#158) se ocultan cada tick
## (code=26); lo visible del fuego son 'Active 81' (1040, bola) y 'Active 82'
## (1048, llamas). Ambos van detrás del Eggmobile y de sus cañones (capa Middle,
## delante del decorado Middle) y con mezcla aditiva (ADD 0x9 en el .mfa). Los
## demás efectos no cambian de material. Los valores esperados salen de los
## eventos y del layout, no de las constantes de la vista.

const ESCENA_TEST := preload("res://engine/tests/test_a13_escena.gd")
const H := preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const DECOR := preload("res://engine/presentation/level/level_decor.gd")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const FF1 := "res://assets/final_fall/collision/act1.json"
const WATER := "res://assets/water/water.json"
const LAYOUT := "res://assets/final_fall/layout/act1.json"
const FRAME := 9
const BALL := 890
const SPARK := 895
const FLAME := 1048
const TRAIL := 1040
const BOSS_EXPLOSION := 645
## Arena del Acto 1 (DECISIONES.md, A39): suelo en y = 1328; el centro del
## jugador de pie queda 19 px encima.
const ARENA_X := 11420
const STAND_Y := 1309


static func _tree_path(n: Node) -> Array[int]:
	var path: Array[int] = []
	var cur := n
	while cur != null and cur.get_parent() != null:
		path.append(cur.get_index())
		cur = cur.get_parent()
	path.reverse()
	return path


## true si a se dibuja detrás de b, con el criterio de A13/A42: z efectivo y, a
## igual z, orden del árbol.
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


static func _additive(sprite: Sprite2D) -> bool:
	var mat := sprite.material as CanvasItemMaterial
	return mat != null and mat.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD


## Raíz con el mismo orden que la escena: decorado, nivel y vista de objetos.
## Sin culling: la prueba mira el orden de dibujo, no que todo quepa en pantalla.
func _scene() -> Array:
	var root := Node2D.new()
	root.name = "Root"
	var decor: Node2D = DECOR.new()
	decor.name = "Decor"
	root.add_child(decor)
	if not decor.build(LAYOUT):
		return []
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.name = "Level"
	lv.screen_size_override = Vector2i(427, 240)
	root.add_child(lv)
	if not lv.load_level(FF1, WATER, FRAME, H.apply_ff_zone(lv, 1), LAYOUT):
		return []
	lv.add_player(ReplayInput.new(), ARENA_X, STAND_Y)
	var view: LevelObjectsView = VIEW.new()
	view.name = "View"
	view.culling = false
	root.add_child(view)
	if not view.setup(lv):
		return []
	return [root, lv, view, decor]


## n ticks con el jugador de pie y sin heridas en x.
func _hold(lv: Level, view: LevelObjectsView, p: Player, x: int, n: int) -> void:
	for i in n:
		p.set_pixel_position(x, STAND_Y)
		p.grounded = true
		p.rolling = false
		p.hurt = false
		p.invulnerable_time = 0
		p.rings = 20
		p.xsp = 0
		p.ysp = 0
		p.gsp = 0
		lv.tick()
		view.tick()


## Nivel real ya con Eggman abajo y visible (música, aparición y bajada).
func _fighting() -> Array:
	var s := _scene()
	if s.is_empty():
		return []
	var lv: Level = s[1]
	var view: LevelObjectsView = s[2]
	var p: Player = lv.players[0]
	for i in 400:
		_hold(lv, view, p, ARENA_X, 1)
		if lv.eggman != null and lv.eggman.visible:
			break
	return s


func test_fuego_detras_de_eggman_y_mezcla_aditiva() -> Variant:
	var s := _fighting()
	if s.is_empty():
		return "no se pudo armar el nivel"
	var root: Node2D = s[0]
	var lv: Level = s[1]
	var ov: LevelObjectsView = s[2]
	var decor: Node2D = s[3]
	var e: EggmanBoss = lv.eggman
	if e == null or not e.visible:
		root.free()
		return "sin jefe visible"
	var bad: Array = []
	var middle := decor.layer_nodes[1] as Node2D
	var body := ov.sprite_of(e.get_instance_id())
	var cannon_r := ov.sprite_of("cannon_r")
	var cannon_l := ov.sprite_of("cannon_l")
	if middle == null or body == null or cannon_r == null or cannon_l == null:
		root.free()
		return "faltan decorado Middle, cuerpo %s o cañones %s/%s" % [
			str(body), str(cannon_r), str(cannon_l)]
	# Plena pelea: bola, chispas, llamas, destello y una explosión a la vez.
	# lv.tick() genera Active 81 desde balls y Active 82 desde sparks (#153/#158).
	e.balls = [{"x": e.x, "y": e.y}]
	e.sparks = [{"x": e.x, "y": e.y + 40, "vy10": 0, "vx": 0}]
	e.flames = [{"x": e.x, "y": e.y + 60, "age": 0}]
	e.trail = [{"x": e.x, "y": e.y + 80, "age": 0}]
	e.flash_on = true
	e.effect_requested.emit("Boss Explosion", Vector2i(e.x, e.y))
	lv.tick()
	ov.tick()
	var balls: Array = ov.effects.of_handle(BALL)
	var sparks: Array = ov.effects.of_handle(SPARK)
	var trails: Array = ov.effects.of_handle(TRAIL)
	var flames: Array = ov.effects.of_handle(FLAME)
	var flash: ColorRect = ov.effects.boss_flash_rect()
	var explosions: Array = ov.effects.of_handle(BOSS_EXPLOSION)
	if not balls.is_empty() or not sparks.is_empty():
		bad.append("Fire Ball (%d) o Active 65 (%d) visibles pese a #153/#158" % [
			balls.size(), sparks.size()])
	var counts := [trails.size(), flames.size(), 1 if flash != null else 0, explosions.size()]
	if trails.is_empty() or flames.is_empty() or flash == null or explosions.is_empty():
		root.free()
		return "efectos vivos (estela, llama, destello, explosión): %s" % str(counts)
	for fx in trails + flames:
		if not fx.sprite.visible:
			bad.append("efecto %d invisible" % fx.handle)
	# Orden: detrás del cuerpo y de los dos cañones; delante del decorado Middle.
	for fx in trails + flames:
		for other: Sprite2D in [body, cannon_r, cannon_l]:
			if not _draws_behind(fx.sprite, other):
				bad.append("%d no queda detrás de un sprite del jefe" % fx.handle)
		if not _draws_behind(middle, fx.sprite):
			bad.append("%d queda detrás del terreno Middle" % fx.handle)
	# Mezcla: aditiva (ADD 0x9 en .mfa) en Active 81 y Active 82; los demás no cambian.
	for fx in trails + flames:
		if not _additive(fx.sprite):
			bad.append("%d sin mezcla aditiva" % fx.handle)
	if not flash.visible or flash.material != null:
		bad.append("el destello no está visible o cambió de material (vis=%s, mat=%s)" % [
			str(flash.visible), str(flash.material)])
	if explosions[0].sprite.material != null:
		bad.append("Boss Explosion cambió de material")
	root.free()
	return true if bad.is_empty() else "fallan: %s" % ", ".join(PackedStringArray(bad))
