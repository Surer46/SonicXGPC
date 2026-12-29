class_name ActCard
extends CanvasLayer
## Tarjeta de presentación del acto (A70), como la de la demo original.
##
## SOLO DIBUJO: la zona le entrega los textos de su título (cada uno con su
## imagen y la posición de la esquina superior izquierda) y la imagen
## «ZONE n». El motor no nombra zonas. Avanza un tick por step(), sin Tween,
## para que sea determinista y probable; en LEVEL_START_TICK emite level_started,
## en DRIFT_END emite exit_started y a los 195 ticks emite finished una vez y se
## libera.
##
## Medidas del video original en una vista de 320 x 240. Lo que no cubre el
## ancho completo se desplaza (ancho - 320) / 2 en x y (alto - 240) / 2 en y;
## el negro y la barra horizontal cubren el ancho entero. El telón (fondo.png)
## se desplaza como las demás piezas y repite a sus lados su zigzag y su negro,
## sin repetir la cara, para que el borde del telón sea zigzag en todo el ancho.
## Al dibujar se redondea a píxel entero.
##
## Tiempos (ticks de 60 Hz): de 0 a 30 aparece desde negro (el negro sigue
## opaco detrás del arte durante toda la aparición y se quita en el tick 30,
## cuando el fondo ya tapa la vista); antes del 5 las piezas están fuera, del 5
## al 15 entran volando, del 15 al 155 derivan y desde el 155 salen con el
## telón. Quien la monta pausa el nivel hasta level_started: desde ahí corre por
## debajo (A513), antes de que el telón lo destape.

signal level_started
signal exit_started
signal finished

const DIR := "res://assets/ui/tarjeta/"
const FONDO := DIR + "fondo.png"
const BARRA_HORIZONTAL := DIR + "barra_horizontal.png"
const BARRA_VERTICAL := DIR + "barra_vertical.png"
const TIRA := DIR + "tira_%d.png"

## Vista de referencia del original y tiempos, en ticks de 60 Hz.
const VIEW := Vector2i(320, 240)
## Tick en el que se midieron las posiciones de abajo.
const BASE_TICK := 32
## Entrada de las piezas: empiezan a volar en el 5 y llegan en el 15.
const ENTRANCE_START := 5
const ENTRANCE_END := 15
## Fin de la deriva y comienzo de la salida.
const DRIFT_END := 155
## El nivel echa a andar aquí, 30 ticks antes de que se vea nada (A513).
const LEVEL_START_TICK := DRIFT_END - 30
## Fin de la tarjeta: emite finished y se libera.
const END_TICK := 195
## Fin de la aparición desde negro: en este tick el arte llega a alfa 1 y se
## quita el negro porque el fondo ya cubre la vista.
const APPEAR_END := 30

## Encima del HUD (LevelHud.HUD_LAYER = 10).
const CARD_LAYER := 20

## Fondo (telón): su borde superior es el zigzag. En la vista de 320 se coloca
## 16 px por encima del borde. fondo.png mide 320 x 256: su cara ocupa
## x 108..307 y el zigzag (periodo 16) las columnas 0..15, que es la tira que
## se repite a los lados.
const FONDO_POS := Vector2(0, -16)
const FONDO_EXIT := Vector2(0, 6.3)
const FONDO_ANCHO := 320
const ZIGZAG_PERIODO := 16
const ZIGZAG_TIRA := Rect2(0, 0, ZIGZAG_PERIODO, 256)

## Barras semitransparentes: alfa 78/128.
const BARRA_ALFA := 78.0 / 128.0
const BARRA_VERTICAL_POS := Vector2(197, 0)
const BARRA_VERTICAL_DRIFT := Vector2(0.25, 0)
const BARRA_VERTICAL_EXIT := Vector2(20, 0)
const BARRA_VERTICAL_ENTRADA := Vector2(-20, 0)
const BARRA_HORIZONTAL_POS := Vector2(0, 106)
const BARRA_HORIZONTAL_DRIFT := Vector2(0, 0.245)
const BARRA_HORIZONTAL_EXIT := Vector2(0, 20)
const BARRA_HORIZONTAL_ENTRADA := Vector2(0, -20)
## Ancho de barra_horizontal.png: se repite para cubrir vistas más anchas.
const BARRA_HORIZONTAL_ANCHO := 320

## Cuadros: dos cintas diagonales (CheckerRibbon, velocidad 88) con la posición
## de la imagen 0 en la vista de referencia. Se deslizan desde el tick 0,
## también durante la aparición y la salida; a partir de DRIFT_END se suma la
## salida hacia fuera por su diagonal.
const CUADROS_ARRIBA_POS := Vector2(-197, -8)
const CUADROS_ABAJO_POS := Vector2(-7, 166)
const CUADROS_PENDIENTE := 152.0 / 337.0
const CUADROS_SALIDA_X := 20.0
const CUADROS_ARRIBA_EXIT := Vector2(-CUADROS_SALIDA_X, -CUADROS_SALIDA_X * CUADROS_PENDIENTE)
const CUADROS_ABAJO_EXIT := Vector2(CUADROS_SALIDA_X, CUADROS_SALIDA_X * CUADROS_PENDIENTE)

## Tira (tira_0..7, velocidad 100: una imagen por tick): entra desde la derecha.
const TIRA_POS := Vector2(64, 0)
const TIRA_DRIFT := Vector2(-0.2, 0)
const TIRA_EXIT := Vector2(-20, 0)
const TIRA_ENTRADA := Vector2(20, 0)
const TIRA_FRAMES := 8

## Título: cada parte usa su posición y las dos comparten deriva, entrada desde
## abajo y salida.
const TITULO_DRIFT := Vector2(-0.09, -0.24)
const TITULO_EXIT := Vector2(-8, -14)
const TITULO_ENTRADA := Vector2(8, 19)

## «ZONE n»: entra desde arriba a la derecha.
const ZONA_POS := Vector2(177, 159)
const ZONA_DRIFT := Vector2(-0.15, 0.22)
const ZONA_EXIT := Vector2(0, 20)
const ZONA_ENTRADA := Vector2(11.5, -17)

## Vista de la tarjeta; la fija setup().
var screen_size := VIEW
## Tick actual; step() lo avanza de uno en uno.
var tick := 0
## false para que solo step() avance (pruebas y llamadas desde fuera).
var auto_step := true
## Textos del título de la zona: [{imagen, posicion}] desde atrás.
var title_parts: Array = []
## Imagen «ZONE n» de la zona.
var zona_imagen := ""
## Imágenes que no se pudieron cargar (vacío si están todas).
var missing_assets: Array[String] = []
## Telón: fondo.png y las tiras de zigzag que lo continúan a los lados.
var fondo_piezas: Array[Sprite2D] = []

var _done := false
var _art: Node2D = null
var _negro: ColorRect = null
var _fondo: Sprite2D = null
var _fondo_lados: Array[Sprite2D] = []
var _fondo_lados_dx: Array[float] = []
var _barra_vertical: Sprite2D = null
var _barras_horizontales: Array[Sprite2D] = []
var _tira: Sprite2D = null
var _cuadros: Array[CheckerRibbon] = []
var _titulos: Array[Sprite2D] = []
var _zona: Sprite2D = null
var _tira_frames: Array[Texture2D] = []


## Arma el dibujo. p_screen: tamaño de la vista (ZERO = 320 x 240).
func setup(p_title_parts: Array, p_zona_imagen: String, p_screen := Vector2i.ZERO) -> void:
	title_parts = p_title_parts
	zona_imagen = p_zona_imagen
	screen_size = p_screen if p_screen.x > 0 and p_screen.y > 0 else VIEW
	layer = CARD_LAYER
	_build()
	_apply(0)


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


## Avanza un tick de la tarjeta. Al llegar a END_TICK emite finished una vez y
## la libera.
func step() -> void:
	if _done:
		return
	tick += 1
	_apply(tick)
	if tick == LEVEL_START_TICK:
		level_started.emit()
	elif tick == DRIFT_END:
		exit_started.emit()
	if tick >= END_TICK:
		_done = true
		finished.emit()
		queue_free()


func _build() -> void:
	_negro = ColorRect.new()
	_negro.name = "Negro"
	_negro.color = Color.BLACK
	_negro.position = Vector2.ZERO
	_negro.size = Vector2(screen_size)
	_negro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_negro)

	_art = Node2D.new()
	_art.name = "Art"
	add_child(_art)

	var fondo_texture := _texture(FONDO)
	_fondo = _sprite("Fondo", fondo_texture)
	fondo_piezas.append(_fondo)
	_build_fondo_lados(fondo_texture)

	_barra_vertical = _sprite("BarraVertical", _texture(BARRA_VERTICAL))
	_barra_vertical.modulate.a = BARRA_ALFA
	var copias := maxi(1, ceili(float(screen_size.x) / BARRA_HORIZONTAL_ANCHO))
	for i in copias:
		var barra := _sprite("BarraHorizontal%d" % i, _texture(BARRA_HORIZONTAL))
		barra.modulate.a = BARRA_ALFA
		_barras_horizontales.append(barra)

	for i in TIRA_FRAMES:
		_tira_frames.append(_texture(TIRA % i))
	_tira = _sprite("Tira", _tira_frames[0])
	_cuadros.append(_ribbon("CuadrosArriba", CUADROS_ARRIBA_POS))
	_cuadros.append(_ribbon("CuadrosAbajo", CUADROS_ABAJO_POS))

	for i in title_parts.size():
		var part: Dictionary = title_parts[i]
		_titulos.append(_sprite("Titulo%d" % i, _texture(str(part.get("imagen", "")))))
	_zona = _sprite("Zona", _texture(zona_imagen))


## Tiras de zigzag y negro a los lados de la cara, para vistas más anchas de
## 320: repiten el periodo del borde superior de fondo.png (y su negro) sin
## repetir la cara. Se mueven con el telón.
func _build_fondo_lados(texture: Texture2D) -> void:
	if texture == null or screen_size.x <= VIEW.x:
		return
	var dx := roundi(float(screen_size.x - VIEW.x) / 2.0)
	var x := dx - ZIGZAG_PERIODO
	while x > -ZIGZAG_PERIODO:
		_add_fondo_lado(texture, x - dx, "FondoIzq")
		x -= ZIGZAG_PERIODO
	x = dx + FONDO_ANCHO
	while x < screen_size.x:
		_add_fondo_lado(texture, x - dx, "FondoDer")
		x += ZIGZAG_PERIODO


func _add_fondo_lado(texture: Texture2D, rel_x: int, base_name: String) -> void:
	var sprite := Sprite2D.new()
	sprite.name = "%s%d" % [base_name, _fondo_lados.size()]
	sprite.centered = false
	sprite.texture = texture
	sprite.region_enabled = true
	sprite.region_rect = ZIGZAG_TIRA
	_art.add_child(sprite)
	_fondo_lados.append(sprite)
	_fondo_lados_dx.append(float(rel_x))
	fondo_piezas.append(sprite)


func _sprite(node_name: String, texture: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture = texture
	_art.add_child(sprite)
	return sprite


func _ribbon(node_name: String, design_pos: Vector2) -> CheckerRibbon:
	var ribbon := CheckerRibbon.new()
	ribbon.name = node_name
	_art.add_child(ribbon)
	ribbon.setup(Vector2i(_view_pos(design_pos)), screen_size)
	for path in ribbon.missing_assets:
		if not missing_assets.has(path):
			missing_assets.append(path)
	return ribbon


func get_ribbons() -> Array[CheckerRibbon]:
	return _cuadros.duplicate()


func _texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("ActCard: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D


func _apply(t: int) -> void:
	# Aparece desde negro entre 0 y 30: el negro sigue opaco detrás del arte
	# durante toda la aparición para que nada del nivel se transparente, y se
	# quita en el tick 30 cuando el fondo ya tapa la vista.
	_art.modulate.a = clampf(float(t) / float(APPEAR_END), 0.0, 1.0)
	_negro.color.a = 1.0 if t < APPEAR_END else 0.0
	_negro.size = Vector2(screen_size)

	_place(_fondo, FONDO_POS, Vector2.ZERO, FONDO_EXIT, t)
	for i in _fondo_lados.size():
		_fondo_lados[i].position = _fondo.position + Vector2(_fondo_lados_dx[i], 0)

	_place(_barra_vertical, BARRA_VERTICAL_POS, BARRA_VERTICAL_DRIFT,
			BARRA_VERTICAL_EXIT, t, BARRA_VERTICAL_ENTRADA)
	for i in _barras_horizontales.size():
		var base := BARRA_HORIZONTAL_POS + Vector2(BARRA_HORIZONTAL_ANCHO * i, 0)
		_place(_barras_horizontales[i], base, BARRA_HORIZONTAL_DRIFT,
				BARRA_HORIZONTAL_EXIT, t, BARRA_HORIZONTAL_ENTRADA, true)

	_place(_tira, TIRA_POS, TIRA_DRIFT, TIRA_EXIT, t, TIRA_ENTRADA)
	_place_ribbon(_cuadros[0], CUADROS_ARRIBA_EXIT, t)
	_place_ribbon(_cuadros[1], CUADROS_ABAJO_EXIT, t)

	for i in _titulos.size():
		var part: Dictionary = title_parts[i]
		_place(_titulos[i], part.get("posicion", Vector2.ZERO), TITULO_DRIFT,
				TITULO_EXIT, t, TITULO_ENTRADA)
	_place(_zona, ZONA_POS, ZONA_DRIFT, ZONA_EXIT, t, ZONA_ENTRADA)

	_tira.texture = _tira_frames[t % TIRA_FRAMES]


func _place_ribbon(ribbon: CheckerRibbon, exit: Vector2, t: int) -> void:
	if t > DRIFT_END:
		var delta := exit * float(t - DRIFT_END)
		ribbon.position = Vector2(roundi(delta.x), roundi(delta.y))
	else:
		ribbon.position = Vector2.ZERO
	ribbon.apply_tick(t)


## Coloca un nodo en coordenadas del dibujo: base en el tick BASE_TICK, deriva
## por tick desde ENTRANCE_END hasta DRIFT_END y salida con velocidad constante
## desde ahí. Antes de ENTRANCE_END suma la entrada: (15 - t) pasos de p_entrada
## (los máximos, 10, antes de ENTRANCE_START). Se redondea a píxel entero.
func _place(node: Node2D, base: Vector2, drift: Vector2, exit: Vector2, t: int,
		p_entrada := Vector2.ZERO, full_width := false) -> void:
	var drift_tick := clampi(t, ENTRANCE_END, DRIFT_END)
	var design := base + drift * float(drift_tick - BASE_TICK)
	if t < ENTRANCE_END:
		var pasos := ENTRANCE_END - clampi(t, ENTRANCE_START, ENTRANCE_END)
		design += p_entrada * float(pasos)
	if t > DRIFT_END:
		design += exit * float(t - DRIFT_END)
	node.position = _view_pos(design, full_width)


## Coordenadas del dibujo -> vista. Lo que cubre el ancho completo no se
## desplaza en x.
func _view_pos(design: Vector2, full_width := false) -> Vector2:
	var dx := 0.0 if full_width else float(screen_size.x - VIEW.x) / 2.0
	var dy := float(screen_size.y - VIEW.y) / 2.0
	return Vector2(roundi(design.x + dx), roundi(design.y + dy))
