class_name ActCard
extends CanvasLayer
## Tarjeta de presentación del acto (A70), como la de la demo original.
##
## SOLO DIBUJO: la zona le entrega los textos de su título (cada uno con su
## imagen y la posición de la esquina superior izquierda) y la imagen
## «ZONE n». El motor no nombra zonas. Avanza un tick por step(), sin Tween,
## para que sea determinista y probable; a los 195 ticks emite finished una vez
## y se libera.
##
## Medidas del video original en una vista de 320 x 240. Lo que no cubre el
## ancho completo se desplaza (ancho - 320) / 2 en x y (alto - 240) / 2 en y;
## el negro, el zigzag del fondo y la barra horizontal cubren el ancho
## entero (el fondo usa fondo_ancho.png a 427). Al dibujar se redondea a
## píxel entero.
##
## Tiempos: 0 a 30 aparece desde negro, 30 a 155 deriva y desde 155 sale con
## el telón. El nivel no avanza mientras la tarjeta está: lo pausa quien la
## monta (las escenas de la zona).

signal finished

const DIR := "res://assets/ui/tarjeta/"
const FONDO := DIR + "fondo.png"
const FONDO_ANCHO := DIR + "fondo_ancho.png"
const BARRA_HORIZONTAL := DIR + "barra_horizontal.png"
const BARRA_VERTICAL := DIR + "barra_vertical.png"
const CUADROS := DIR + "cuadros_%d.png"
const TIRA := DIR + "tira_%d.png"

## Vista de referencia del original y tiempos, en ticks de 60 Hz.
const VIEW := Vector2i(320, 240)
## Tick en el que se midieron las posiciones de abajo.
const BASE_TICK := 32
## Fin de la aparición desde negro.
const APPEAR_END := 30
## Fin de la deriva y comienzo de la salida.
const DRIFT_END := 155
## Fin de la tarjeta: emite finished y se libera.
const END_TICK := 195

## Encima del HUD (LevelHud.HUD_LAYER = 10).
const CARD_LAYER := 20

## Fondo (telón): su borde superior es el zigzag. En la vista de 320 se coloca
## 16 px por encima del borde; en la ancha, fondo_ancho.png ya mide 427 x 240.
const FONDO_POS := Vector2(0, -16)
const FONDO_ANCHO_POS := Vector2(0, 0)
const FONDO_EXIT := Vector2(0, 6.3)

## Barras semitransparentes: alfa 78/128.
const BARRA_ALFA := 78.0 / 128.0
const BARRA_VERTICAL_POS := Vector2(197, 0)
const BARRA_VERTICAL_DRIFT := Vector2(0.25, 0)
const BARRA_VERTICAL_EXIT := Vector2(20, 0)
const BARRA_HORIZONTAL_POS := Vector2(0, 106)
const BARRA_HORIZONTAL_DRIFT := Vector2(0, 0.245)
const BARRA_HORIZONTAL_EXIT := Vector2(0, 20)
## Ancho de barra_horizontal.png: se repite para cubrir vistas más anchas.
const BARRA_HORIZONTAL_ANCHO := 320

## Cuadros: una fila diagonal por sprite (cuadros_0..7, cada 4 ticks). La de
## arriba tiene su extremo derecho en (115, 0) y la de abajo en (320, 170);
## la imagen mide 337 x 152 y su diagonal baja 152 px cada 337.
const CUADROS_ANCHO := 337
const CUADROS_ALTO := 152
const CUADROS_ARRIBA_FIN := Vector2(115, 0)
const CUADROS_ABAJO_FIN := Vector2(320, 170)
const CUADROS_PENDIENTE := 152.0 / 337.0
const CUADROS_SALIDA_X := 20.0
const CUADROS_ARRIBA_EXIT := Vector2(-CUADROS_SALIDA_X, -CUADROS_SALIDA_X * CUADROS_PENDIENTE)
const CUADROS_ABAJO_EXIT := Vector2(CUADROS_SALIDA_X, CUADROS_SALIDA_X * CUADROS_PENDIENTE)

## Tira (tira_0..7, cada 4 ticks).
const TIRA_POS := Vector2(64, 0)
const TIRA_DRIFT := Vector2(-0.2, 0)
const TIRA_EXIT := Vector2(-20, 0)

## Título: cada parte usa su posición y las dos comparten deriva y salida.
const TITULO_DRIFT := Vector2(-0.09, -0.24)
const TITULO_EXIT := Vector2(-8, -14)

## «ZONE n».
const ZONA_POS := Vector2(177, 159)
const ZONA_DRIFT := Vector2(-0.15, 0.22)
const ZONA_EXIT := Vector2(0, 20)

## Cada cuántos ticks cambian los cuadros y la tira.
const FRAME_TICKS := 4
const FRAMES := 8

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
## true si el fondo es fondo_ancho.png (vistas más anchas de 320).
var fondo_ancho := false

var _done := false
var _art: Node2D = null
var _negro: ColorRect = null
var _fondo: Sprite2D = null
var _barra_vertical: Sprite2D = null
var _barras_horizontales: Array[Sprite2D] = []
var _cuadros: Array[Sprite2D] = []
var _tira: Sprite2D = null
var _titulos: Array[Sprite2D] = []
var _zona: Sprite2D = null
var _cuadros_frames: Array[Texture2D] = []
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

	fondo_ancho = screen_size.x > VIEW.x
	_fondo = _sprite("Fondo", _texture(FONDO_ANCHO if fondo_ancho else FONDO))
	_barra_vertical = _sprite("BarraVertical", _texture(BARRA_VERTICAL))
	_barra_vertical.modulate.a = BARRA_ALFA
	var copias := maxi(1, ceili(float(screen_size.x) / BARRA_HORIZONTAL_ANCHO))
	for i in copias:
		var barra := _sprite("BarraHorizontal%d" % i, _texture(BARRA_HORIZONTAL))
		barra.modulate.a = BARRA_ALFA
		_barras_horizontales.append(barra)

	for i in FRAMES:
		_cuadros_frames.append(_texture(CUADROS % i))
		_tira_frames.append(_texture(TIRA % i))
	_cuadros.append(_sprite("CuadrosArriba", _cuadros_frames[0]))
	_cuadros.append(_sprite("CuadrosAbajo", _cuadros_frames[0]))
	_tira = _sprite("Tira", _tira_frames[0])

	for i in title_parts.size():
		var part: Dictionary = title_parts[i]
		_titulos.append(_sprite("Titulo%d" % i, _texture(str(part.get("imagen", "")))))
	_zona = _sprite("Zona", _texture(zona_imagen))


func _sprite(node_name: String, texture: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture = texture
	_art.add_child(sprite)
	return sprite


func _texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		push_warning("ActCard: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D


func _apply(t: int) -> void:
	var appear := clampf(float(t) / float(APPEAR_END), 0.0, 1.0)
	_art.modulate.a = appear
	_negro.color.a = 1.0 - appear
	_negro.size = Vector2(screen_size)

	_place(_fondo, FONDO_ANCHO_POS if fondo_ancho else FONDO_POS,
			Vector2.ZERO, FONDO_EXIT, t, true)
	_place(_barra_vertical, BARRA_VERTICAL_POS, BARRA_VERTICAL_DRIFT,
			BARRA_VERTICAL_EXIT, t)
	for i in _barras_horizontales.size():
		var base := BARRA_HORIZONTAL_POS + Vector2(BARRA_HORIZONTAL_ANCHO * i, 0)
		_place(_barras_horizontales[i], base, BARRA_HORIZONTAL_DRIFT,
				BARRA_HORIZONTAL_EXIT, t, true)

	var arriba := CUADROS_ARRIBA_FIN - Vector2(CUADROS_ANCHO, 0)
	var abajo := CUADROS_ABAJO_FIN - Vector2(CUADROS_ANCHO, 0)
	_place(_cuadros[0], arriba, Vector2.ZERO, CUADROS_ARRIBA_EXIT, t)
	_place(_cuadros[1], abajo, Vector2.ZERO, CUADROS_ABAJO_EXIT, t)

	_place(_tira, TIRA_POS, TIRA_DRIFT, TIRA_EXIT, t)

	for i in _titulos.size():
		var part: Dictionary = title_parts[i]
		var base: Vector2 = part.get("posicion", Vector2.ZERO)
		_place(_titulos[i], base, TITULO_DRIFT, TITULO_EXIT, t)
	_place(_zona, ZONA_POS, ZONA_DRIFT, ZONA_EXIT, t)

	var frame := int(floorf(float(t) / float(FRAME_TICKS))) % FRAMES
	for cuadro in _cuadros:
		cuadro.texture = _cuadros_frames[frame]
	_tira.texture = _tira_frames[frame]


## Coloca un nodo en coordenadas del dibujo: base en el tick BASE_TICK, deriva
## por tick hasta DRIFT_END y salida con velocidad constante desde ahí. Las
## posiciones se redondean a píxel entero.
func _place(node: Node2D, base: Vector2, drift: Vector2, exit: Vector2, t: int,
		full_width := false) -> void:
	var drift_tick := clampi(t, APPEAR_END, DRIFT_END)
	var design := base + drift * float(drift_tick - BASE_TICK)
	if t > DRIFT_END:
		design += exit * float(t - DRIFT_END)
	node.position = _view_pos(design, full_width)


## Coordenadas del dibujo -> vista. Lo que cubre el ancho completo no se
## desplaza en x.
func _view_pos(design: Vector2, full_width := false) -> Vector2:
	var dx := 0.0 if full_width else float(screen_size.x - VIEW.x) / 2.0
	var dy := float(screen_size.y - VIEW.y) / 2.0
	return Vector2(roundi(design.x + dx), roundi(design.y + dy))
