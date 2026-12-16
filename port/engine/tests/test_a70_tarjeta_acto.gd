extends RefCounted
## A70: la tarjeta de presentación del acto, como en la demo original.
##
## Valores esperados tomados del video (vista de 320 x 240, ticks de 60 Hz),
## no del código: posiciones en los ticks 32, 100 y 154 con deriva por tick,
## alfa 0 a 1 en la aparición, telón desde 155, finished una vez y liberación.
##
## Las imágenes de port/assets/ui/tarjeta pueden faltar en un worktree (las
## extrae otra tarea): las pruebas comprueban el montaje y la cobertura sin
## exigir que la textura esté cargada.

const CARD := preload("res://engine/presentation/screen/act_card.gd")
const SCENE_1 := preload("res://levels/final_fall/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/final_fall_2.tscn")
const SCREEN := Vector2i(320, 240)
const SCREEN_ANCHO := Vector2i(427, 240)

const TITULO := [
	{"imagen": "res://assets/ui/tarjeta/titulo/final_fall_1.png", "posicion": Vector2(101, 43)},
	{"imagen": "res://assets/ui/tarjeta/titulo/final_fall_2.png", "posicion": Vector2(101, 43)},
]
const ZONA_1 := "res://assets/ui/tarjeta/zona_1.png"
const ZONA_2 := "res://assets/ui/tarjeta/zona_2.png"


static func _card(screen := SCREEN, zona := ZONA_1) -> ActCard:
	var card: ActCard = CARD.new()
	card.auto_step = false
	card.setup(TITULO, zona, screen)
	return card


static func _pos(card: ActCard, node_path: String) -> Vector2:
	return (card.get_node("Art/" + node_path) as Node2D).position


## Posiciones del video en el tick t: base en el 32 y deriva por tick.
static func _esperadas(t: int) -> Dictionary:
	var dt := clampi(t, 30, 155) - 32
	return {
		"Fondo": Vector2(0, -16),
		"BarraVertical": Vector2(roundi(197.0 + 0.25 * dt), 0),
		"BarraHorizontal0": Vector2(0, roundi(106.0 + 0.245 * dt)),
		"CuadrosArriba": Vector2(roundi(115.0 - 337.0), 0),
		"CuadrosAbajo": Vector2(roundi(320.0 - 337.0), 170),
		"Tira": Vector2(roundi(64.0 - 0.2 * dt), 0),
		"Titulo0": Vector2(roundi(101.0 - 0.09 * dt), roundi(43.0 - 0.24 * dt)),
		"Titulo1": Vector2(roundi(101.0 - 0.09 * dt), roundi(43.0 - 0.24 * dt)),
		"Zona": Vector2(roundi(177.0 - 0.15 * dt), roundi(159.0 + 0.22 * dt)),
	}


static func _avanzar(card: ActCard, n: int) -> void:
	for i in n:
		card.step()


# a) Posiciones de la deriva en los ticks 32, 100 y 154, con 1 px de margen.
func test_a_posiciones_de_la_deriva() -> Variant:
	var card := _card()
	var fallos: Array[String] = []
	for target: int in [32, 100, 154]:
		while card.tick < target:
			card.step()
		var esperadas := _esperadas(target)
		for node_path: String in esperadas:
			var got := _pos(card, node_path)
			var exp: Vector2 = esperadas[node_path]
			if absf(got.x - exp.x) > 1.0 or absf(got.y - exp.y) > 1.0:
				fallos.append("tick %d %s: %s, esperado %s" % [target, node_path, str(got), str(exp)])
	card.free()
	if not fallos.is_empty():
		return ", ".join(fallos)
	return true


# b) Aparece desde negro: el dibujo va de alfa 0 a 1 y el negro de 1 a 0.
func test_b_aparicion_desde_negro() -> Variant:
	var card := _card()
	var art0 := (card.get_node("Art") as CanvasItem).modulate.a
	var negro0 := (card.get_node("Negro") as ColorRect).color.a
	_avanzar(card, 30)
	var art30 := (card.get_node("Art") as CanvasItem).modulate.a
	var negro30 := (card.get_node("Negro") as ColorRect).color.a
	card.free()
	if not is_equal_approx(art0, 0.0) or not is_equal_approx(art30, 1.0):
		return "alfa del dibujo %f en 0 y %f en 30" % [art0, art30]
	if not is_equal_approx(negro0, 1.0) or not is_equal_approx(negro30, 0.0):
		return "alfa del negro %f en 0 y %f en 30" % [negro0, negro30]
	return true


# c) Telón: a 155 sigue en su sitio y cada tick baja 6,3 (20 ticks = 126 px).
func test_c_telon() -> Variant:
	var card := _card()
	_avanzar(card, 155)
	var y155 := _pos(card, "Fondo").y
	_avanzar(card, 20)
	var y175 := _pos(card, "Fondo").y
	card.free()
	if not is_equal_approx(y155, -16.0):
		return "telón en 155: y %f, esperado -16" % y155
	if absf(y175 - (y155 + 20.0 * 6.3)) > 1.0:
		return "telón en 175: y %f, esperado %f" % [y175, y155 + 20.0 * 6.3]
	return true


# d) Al final emite finished una sola vez y queda liberada.
func test_d_finished_y_liberacion() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree"
	var card := _card()
	var cuenta := [0]
	card.finished.connect(func() -> void: cuenta[0] += 1)
	tree.root.add_child(card)
	_avanzar(card, 194)
	var antes: int = cuenta[0]
	card.step()
	var despues: int = cuenta[0]
	var liberada := card.is_queued_for_deletion()
	card.step()
	var luego: int = cuenta[0]
	tree.root.remove_child(card)
	if antes != 0 or despues != 1 or luego != 1:
		return "finished: %d en 194, %d en 195, %d después" % [antes, despues, luego]
	if not liberada:
		return "no quedó liberada al terminar"
	return true


# e) Vista de 427: fondo_ancho y barra horizontal cubren el ancho completo.
func test_e_vista_ancha() -> Variant:
	var card := _card(SCREEN_ANCHO)
	var fondo := card.get_node("Art/Fondo") as Sprite2D
	var ancho_fondo := 0 if fondo.texture == null else fondo.texture.get_width()
	var copias := 0
	var xs: Array[float] = []
	for child in card.get_node("Art").get_children():
		if str(child.name).begins_with("BarraHorizontal"):
			copias += 1
			xs.append((child as Node2D).position.x)
	xs.sort()
	var usa_fondo_ancho: bool = card.fondo_ancho
	var fondo_x := fondo.position.x
	var estrecha := _card(SCREEN)
	var copias_320 := 0
	for child in estrecha.get_node("Art").get_children():
		if str(child.name).begins_with("BarraHorizontal"):
			copias_320 += 1
	var fondo_ancho_320: bool = estrecha.fondo_ancho
	estrecha.free()
	card.free()
	if not usa_fondo_ancho or fondo_x != 0.0:
		return "fondo: ancho=%s x=%f" % [str(usa_fondo_ancho), fondo_x]
	if ancho_fondo != 0 and ancho_fondo < 427:
		return "fondo de %d px, esperado al menos 427" % ancho_fondo
	if copias * 320 < 427:
		return "%d copias de la barra horizontal no cubren 427" % copias
	if xs.size() != 2 or xs[0] > 1.0 or absf(xs[1] - 320.0) > 1.0:
		return "copias de la barra horizontal en %s" % str(xs)
	if copias_320 != 1 or fondo_ancho_320:
		return "en 320: %d copias y fondo_ancho=%s" % [copias_320, str(fondo_ancho_320)]
	return true


# f) La escena que se juega sola pausa el nivel mientras dura; después avanza.
func test_f_el_nivel_no_avanza_mientras_dura() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree"
	var sc: Node2D = SCENE_1.instantiate()
	tree.root.add_child(sc)
	if not sc.is_node_ready():
		sc._ready()
	var card: ActCard = sc.act_card
	if card == null or sc.level == null:
		tree.root.remove_child(sc)
		sc.free()
		return "sin tarjeta al jugar sola"
	var pausado: bool = sc.level.process_mode == Node.PROCESS_MODE_DISABLED
	var ticks0: int = sc.level.tick_count
	var tiempo0: int = sc.player.act_time
	_avanzar(card, 195)
	var ticks_tras_tarjeta: int = sc.level.tick_count
	var reanudado: bool = sc.level.process_mode != Node.PROCESS_MODE_DISABLED
	sc.level.tick()
	var avanzado: bool = sc.level.tick_count == ticks_tras_tarjeta + 1
	tree.root.remove_child(sc)
	sc.free()
	if not pausado:
		return "el nivel no quedó pausado"
	if ticks0 != 0 or tiempo0 != 0 or ticks_tras_tarjeta != 0:
		return "el nivel avanzó mientras la tarjeta: %d -> %d, tiempo %d" % [ticks0, ticks_tras_tarjeta, tiempo0]
	if not reanudado:
		return "el nivel no se reanudó al terminar la tarjeta"
	if not avanzado:
		return "el nivel no avanzó después de la tarjeta"
	return true


# g) Con setup() desde fuera (replays, pruebas) no hay tarjeta ni pausa.
func test_g_setup_externo_sin_tarjeta() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree"
	var sc: Node2D = SCENE_1.instantiate()
	if not sc.setup(SCREEN, false, ReplayInput.new()):
		sc.free()
		return "el setup externo falló"
	tree.root.add_child(sc)
	if not sc.is_node_ready():
		sc._ready()
	var card: ActCard = sc.act_card
	var hay := sc.get_node_or_null("ActCard") != null
	var pausado: bool = sc.level.process_mode == Node.PROCESS_MODE_DISABLED
	tree.root.remove_child(sc)
	sc.free()
	if card != null or hay:
		return "hay tarjeta con setup() externo"
	if pausado:
		return "el nivel quedó pausado con setup() externo"
	return true


# h) Cada acto monta su «ZONE» y los dos comparten la tarjeta.
func test_h_zona_de_cada_acto() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree"
	var fallos: Array[String] = []
	for caso in [[1, SCENE_1, ZONA_1], [2, SCENE_2, ZONA_2]]:
		var sc: Node2D = caso[1].instantiate()
		tree.root.add_child(sc)
		if not sc.is_node_ready():
			sc._ready()
		var card: ActCard = sc.act_card
		if card == null:
			fallos.append("acto %d sin tarjeta" % caso[0])
		elif card.zona_imagen != caso[2]:
			fallos.append("acto %d usa %s, esperado %s" % [caso[0], card.zona_imagen, caso[2]])
		tree.root.remove_child(sc)
		sc.free()
	if not fallos.is_empty():
		return ", ".join(fallos)
	return true
