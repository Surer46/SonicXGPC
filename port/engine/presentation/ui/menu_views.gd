class_name MenuViews
extends RefCounted
## Montaje y cambio de vista comunes de las pantallas de menú (A226).
##
## La pantalla guarda el estado y las reglas. Aquí están las piezas que comparten
## las dos vistas (fondo y encabezado) y la vista clásica y la táctil, que tienen
## el mismo contrato: set_layout(), set_active(), handle_input() y
## occupied_rects(), más missing_assets.

var background: MenuBackground = null
var header: MenuHeader = null
var classic: Node2D = null
var touch: Node2D = null
## Área segura con la que está dispuesta la pantalla.
var safe := Rect2i()

var _missing: Array[String] = []
## TouchAvailability.view_state() con el que está montada la pantalla.
var _state: Array = []
var _touch_was_visible := false
var _refused := false


## missing: la lista de imágenes que faltan de la pantalla.
func _init(missing: Array[String] = []) -> void:
	_missing = missing


## Arranque de una pantalla abierta como escena.
static func boot(screen: Node2D) -> void:
	var s := UserSettings.active()
	var size := ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
	screen.call("setup", size, null, s)
	ScreenMode.apply_display(screen.get_window(), size, s.fullscreen, s.scaling, TouchAvailability.is_mobile())


static func clear(screen: Node) -> void:
	for child in screen.get_children():
		screen.remove_child(child)
		child.free()


func add_background(screen: Node, view_size: Vector2i) -> void:
	background = MenuBackground.new()
	background.name = "Background"
	background.auto_step = false
	screen.add_child(background)
	background.setup(view_size)
	collect_missing(background.missing_assets)


func add_header(screen: Node, texture_path: String, view_size: Vector2i) -> void:
	header = MenuHeader.new()
	header.name = "Header"
	screen.add_child(header)
	header.setup(texture_path, view_size)
	collect_missing(header.missing_assets)


func add_classic(screen: Node, view: Node2D) -> void:
	classic = view
	classic.name = "ClassicView"
	screen.add_child(classic)
	collect_missing(classic.get("missing_assets"))


func add_touch(screen: Node, view: Node2D) -> void:
	touch = view
	touch.name = "TouchView"
	touch.visible = false
	screen.add_child(touch)


func collect_missing(paths: Array) -> void:
	for path: String in paths:
		if not _missing.has(path):
			_missing.append(path)


func resize(view_size: Vector2i) -> void:
	if background != null:
		background.view_size = view_size


## Un paso de la pantalla: sigue el tamaño de la ventana y mueve el fondo.
func step(screen: Node2D) -> void:
	var size: Vector2i = screen.get("view_size")
	var next := ScreenMode.follow_menu(screen.get_window() if screen.is_inside_tree() else null, size, safe)
	if next != Vector2i.ZERO:
		screen.set("view_size", next)
	if background != null:
		background.step()


func layout(view_size: Vector2i) -> void:
	safe = ScreenMode.safe_rect(view_size)
	header.layout(view_size)
	classic.set("header_rect", header.rect())
	classic.call("set_layout", view_size, header.bottom_y())
	touch.call("set_layout", view_size, header.bottom_y())


## Si cambió la vista sin que llegara ninguna entrada (mando).
func changed() -> bool:
	return TouchAvailability.view_state() != _state


## Enseña la vista que toca y devuelve si es la táctil. before_touch se llama
## justo antes de que la táctil reaparezca.
func sync(before_touch := Callable()) -> bool:
	var shown := TouchAvailability.use_touch_view()
	_state = TouchAvailability.view_state()
	touch.set("show_cursor", TouchAvailability.show_cursor())
	if shown and not touch.visible and before_touch.is_valid():
		before_touch.call()
	touch.call("set_active", shown)
	classic.call("set_active", not shown)
	return shown


## Anota la entrada, cambia de vista si toca (resync) y la devuelve como puntero.
func observe(event: InputEvent, resync: Callable) -> InputEvent:
	_touch_was_visible = touch.visible
	TouchAvailability.observe_input(event)
	UiInputHints.observe_input(event)
	resync.call()
	return TouchAvailability.as_pointer(event)


## Dedo real: lo atiende la vista táctil. El toque que cambia de vista no activa
## nada.
func take_touch(event: InputEvent) -> bool:
	if _touch_was_visible:
		touch.call("handle_input", event)
	return touch.visible


## Entrada de teclado, mando o ratón para la vista clásica. Devuelve false si la
## vista no la usa o si la pantalla la rechazó con refuse().
func classic_input(event: InputEvent) -> bool:
	_refused = false
	var used: bool = classic.call("handle_input", event)
	return used and not _refused


## La pantalla no pudo hacer lo que pidió la vista clásica.
func refuse() -> void:
	_refused = true
