extends RefCounted
## A70: la tarjeta de presentación del acto, como en la demo original.
##
## Valores esperados tomados del video (vista de 320 x 240, ticks de 60 Hz),
## no del código: posiciones de la deriva en los ticks 32, 100 y 154, entrada
## en el 10 y el 15, negro opaco hasta el 30, telón desde 155, finished una vez
## y liberación.
##
## Las imágenes de port/assets/ui/tarjeta son imprescindibles: si falta alguna,
## la prueba de assets FALLA (no avisa ni se salta).

const CARD := preload("res://engine/presentation/screen/act_card.gd")
const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const SCREEN := Vector2i(320, 240)
const SCREEN_ANCHO := Vector2i(427, 240)

const TITULO := [
	{"imagen": "res://assets/ui/tarjeta/titulo/final_fall_1.png", "posicion": Vector2(101, 43)},
	{"imagen": "res://assets/ui/tarjeta/titulo/final_fall_2.png", "posicion": Vector2(101, 43)},
]
const ZONA_1 := "res://assets/ui/tarjeta/zona_1.png"
const ZONA_2 := "res://assets/ui/tarjeta/zona_2.png"

## Cara de fondo.png: empieza en esta columna (las anteriores son solo zigzag y
## negro).
const CARA_X0 := 108
const FONDO_ANCHO := 320


static func _card(screen := SCREEN, zona := ZONA_1) -> ActCard:
	var card: ActCard = CARD.new()
	card.auto_step = false
	card.setup(TITULO, zona, screen)
	return card


static func _pos(card: ActCard, node_path: String) -> Vector2:
	var node := card.get_node("Art/" + node_path)
	if node is CheckerRibbon:
		return (node as CheckerRibbon).primary_position()
	return (node as Node2D).position


static func _cuadros_desplazamiento(t: int) -> Vector2:
	var ribbon := CheckerRibbon.new()
	ribbon.setup(Vector2i.ZERO, SCREEN)
	var hs := ribbon.hotspots()
	ribbon.free()
	if hs.is_empty():
		return Vector2.ZERO
	return Vector2(hs[0] - hs[CheckerRibbon.frame_for_tick(t)])


## Posiciones del video en el tick t: base en el 32, entrada de (15 - t) pasos
## entre el 5 y el 15, deriva por tick hasta el 155; las cintas de cuadros se
## deslizan por hotspot desde el tick 0.
static func _esperadas(t: int) -> Dictionary:
	var dt := clampi(t, 15, 155) - 32
	var pasos := maxi(0, 15 - clampi(t, 5, 15))
	var cuadros_delta := _cuadros_desplazamiento(t)
	return {
		"Fondo": Vector2(0, -16),
		"BarraVertical": Vector2(roundi(197.0 + 0.25 * dt - 20.0 * pasos), 0),
		"BarraHorizontal0": Vector2(0, roundi(106.0 + 0.245 * dt - 20.0 * pasos)),
		"CuadrosArriba": Vector2(-197, -8) + cuadros_delta,
		"CuadrosAbajo": Vector2(-7, 166) + cuadros_delta,
		"Tira": Vector2(roundi(64.0 - 0.2 * dt + 20.0 * pasos), 0),
		"Titulo0": Vector2(roundi(101.0 - 0.09 * dt + 8.0 * pasos),
				roundi(43.0 - 0.24 * dt + 19.0 * pasos)),
		"Titulo1": Vector2(roundi(101.0 - 0.09 * dt + 8.0 * pasos),
				roundi(43.0 - 0.24 * dt + 19.0 * pasos)),
		"Zona": Vector2(roundi(177.0 - 0.15 * dt + 11.5 * pasos),
				roundi(159.0 + 0.22 * dt - 17.0 * pasos)),
	}


static func _avanzar(card: ActCard, n: int) -> void:
	for i in n:
		card.step()


static func _comprobar_posiciones(card: ActCard, targets: Array) -> Variant:
	var fallos: Array[String] = []
	for target: int in targets:
		while card.tick < target:
			card.step()
		var esperadas := _esperadas(target)
		for node_path: String in esperadas:
			var got := _pos(card, node_path)
			var exp: Vector2 = esperadas[node_path]
			if absf(got.x - exp.x) > 1.0 or absf(got.y - exp.y) > 1.0:
				fallos.append("tick %d %s: %s, esperado %s" % [target, node_path, str(got), str(exp)])
	if not fallos.is_empty():
		return ", ".join(fallos)
	return true


# a) Posiciones de la deriva en los ticks 32, 100 y 154, con 1 px de margen.
func test_a_posiciones_de_la_deriva() -> Variant:
	var card := _card()
	var r: Variant = _comprobar_posiciones(card, [32, 100, 154])
	card.free()
	return r


# b) Entrada: posiciones en los ticks 10 y 15 (vuelan del 5 al 15).
func test_b_posiciones_de_la_entrada() -> Variant:
	var card := _card()
	var r: Variant = _comprobar_posiciones(card, [10, 15])
	card.free()
	return r


# c) Fundido desde negro (0 a 30): el arte va de alfa 0 en el tick 0 a 1 en el
#    30; el negro sigue opaco detrás durante toda la aparición (ticks 1, 10 y
#    29) para que nada del nivel se transparente, y se quita en el 30.
func test_c_negro_opaco_hasta_el_30() -> Variant:
	var card := _card()
	var fallos: Array[String] = []
	var negro_node := card.get_node("Negro") as ColorRect
	var art_node := card.get_node("Art") as CanvasItem
	if negro_node.get_index() >= art_node.get_index():
		fallos.append("Negro no va detrás de Art")
	if not is_equal_approx(art_node.modulate.a, 0.0):
		fallos.append("arte %f en el tick 0, esperado 0" % art_node.modulate.a)
	if not is_equal_approx(negro_node.color.a, 1.0):
		fallos.append("negro %f en el tick 0, esperado 1" % negro_node.color.a)
	for t: int in [1, 10, 29]:
		while card.tick < t:
			card.step()
		var negro := negro_node.color.a
		var arte := art_node.modulate.a
		if not is_equal_approx(negro, 1.0):
			fallos.append("negro %f en el tick %d" % [negro, t])
		if not is_equal_approx(arte, float(t) / 30.0):
			fallos.append("arte %f en el tick %d, esperado %f" % [arte, t, float(t) / 30.0])
	while card.tick < 30:
		card.step()
	var negro30 := negro_node.color.a
	var arte30 := art_node.modulate.a
	card.free()
	if not is_equal_approx(negro30, 0.0):
		fallos.append("negro %f en el tick 30" % negro30)
	if not is_equal_approx(arte30, 1.0):
		fallos.append("arte %f en el tick 30, esperado 1" % arte30)
	if not fallos.is_empty():
		return ", ".join(fallos)
	return true


# d) Telón: a 155 sigue en su sitio y cada tick baja 6,3 (20 ticks = 126 px).
func test_d_telon() -> Variant:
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


# e) Al final emite finished una sola vez y queda liberada.
func test_e_finished_y_liberacion() -> Variant:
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


# f) Vista de 427: el zigzag del telón cubre de 0 a 427 y la cara sale una sola
#    vez; la barra horizontal cubre el ancho con dos copias.
func test_f_vista_ancha() -> Variant:
	var card := _card(SCREEN_ANCHO)
	var piezas: Array[Sprite2D] = []
	var caras := 0
	for pieza in card.fondo_piezas:
		if not pieza.region_enabled:
			caras += 1
		elif pieza.region_rect.position.x + pieza.region_rect.size.x > CARA_X0:
			caras += 1
		piezas.append(pieza)
	piezas.sort_custom(func(a: Sprite2D, b: Sprite2D) -> bool:
		return a.position.x < b.position.x)
	var fallos: Array[String] = []
	var fin := 0.0
	for pieza in piezas:
		var ancho := int(pieza.region_rect.size.x) if pieza.region_enabled else FONDO_ANCHO
		if pieza.position.x > fin:
			fallos.append("hueco en x %f (pieza en %f)" % [fin, pieza.position.x])
		fin = maxf(fin, pieza.position.x + float(ancho))
	if fin < 427.0:
		fallos.append("el zigzag llega a %f, esperado 427" % fin)
	if caras != 1:
		fallos.append("la cara sale %d veces, esperado 1" % caras)
	var xs: Array[float] = []
	for child in card.get_node("Art").get_children():
		if str(child.name).begins_with("BarraHorizontal"):
			xs.append((child as Node2D).position.x)
	xs.sort()
	if xs.size() != 2 or xs[0] > 1.0 or absf(xs[1] - 320.0) > 1.0:
		fallos.append("copias de la barra horizontal en %s" % str(xs))
	var copias_320 := 0
	var estrecha := _card(SCREEN)
	for child in estrecha.get_node("Art").get_children():
		if str(child.name).begins_with("BarraHorizontal"):
			copias_320 += 1
	estrecha.free()
	card.free()
	if copias_320 != 1:
		fallos.append("en 320: %d copias de la barra horizontal" % copias_320)
	if not fallos.is_empty():
		return ", ".join(fallos)
	return true


# g) Orden del dibujo: tira, cuadros (delante de la tira) y título.
func test_g_orden_tira_cuadros_titulo() -> Variant:
	var card := _card()
	var orden: Array[String] = []
	for child in card.get_node("Art").get_children():
		orden.append(str(child.name))
	var i_tira := orden.find("Tira")
	var i_arriba := orden.find("CuadrosArriba")
	var i_abajo := orden.find("CuadrosAbajo")
	var i_titulo := orden.find("Titulo0")
	var i_zona := orden.find("Zona")
	card.free()
	if i_tira < 0 or i_arriba < 0 or i_abajo < 0 or i_titulo < 0 or i_zona < 0:
		return "faltan piezas en el orden: %s" % str(orden)
	if not (i_tira < i_arriba and i_arriba < i_titulo and i_abajo < i_titulo):
		return "orden incorrecto: %s" % str(orden)
	if i_titulo > i_zona:
		return "ZONE no va delante del título: %s" % str(orden)
	return true


# h) Todas las imágenes de la tarjeta cargan: si falta una, esta prueba FALLA.
func test_h_assets_completos() -> Variant:
	var faltan: Array[String] = []
	var sin_textura: Array[String] = []
	for zona in [ZONA_1, ZONA_2]:
		var card := _card(SCREEN_ANCHO, zona)
		for path in card.missing_assets:
			if not faltan.has(path):
				faltan.append(path)
		for child in card.get_node("Art").get_children():
			if child is Sprite2D and (child as Sprite2D).texture == null:
				sin_textura.append(str(child.name))
			elif child is CheckerRibbon and (child as CheckerRibbon).ribbon_texture() == null:
				sin_textura.append(str(child.name))
		card.free()
	if not faltan.is_empty():
		return "faltan imágenes: %s" % ", ".join(faltan)
	if not sin_textura.is_empty():
		return "sprites sin textura: %s" % ", ".join(sin_textura)
	return true


# i) La escena que se juega sola pausa el nivel mientras dura; después avanza.
func test_i_el_nivel_no_avanza_mientras_dura() -> Variant:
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


# j) Con setup() desde fuera (replays, pruebas) no hay tarjeta ni pausa.
func test_j_setup_externo_sin_tarjeta() -> Variant:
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


# k) Cada acto monta su «ZONE» y los dos comparten la tarjeta.
func test_k_zona_de_cada_acto() -> Variant:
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
