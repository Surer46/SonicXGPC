extends Node2D
## Vista de depuración del nivel (A5). SOLO para el editor: ábrela con
## "Ejecutar escena actual" (F6) sobre level_debug_view.tscn. En un export
## (sin la feature "editor") se borra sola y no hace nada.
##
## Instancia la escena jugable res://levels/final_fall/act_1/final_fall_1.tscn (Final Fall acto
## 1, frame 9, jugador humano en el punto de inicio) y dibuja con _draw, en coordenadas de mundo (la cámara del nivel ya
## está en píxeles enteros):
## - las celdas de la capa activa del jugador visibles en pantalla, columna por
##   columna según su tabla de alturas: azul = sólida por todos lados (FULL),
##   naranja = solo por arriba (TOP_ONLY);
## - la línea del agua (cian);
## - el rectángulo de cada jugador (radios de ancho y alto), verde en el
##   suelo y rojo en el aire, con su centro;
## - los objetos del layout (A6): anillos activos (amarillo, su caja de toque
##   de 12x12 alrededor de x-6, y-6), cambiadores de capa (magenta; relleno
##   si es To0/To1, solo borde si es Switch) y resortes (rojo o amarillo, su
##   caja sólida 2*d1 x 2*d2).
## Sin nodos de física de Godot: solo dibujo.

const FINAL_FALL_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const C = preload("res://engine/physics_constants.gd")

const COLOR_FULL := Color(0.25, 0.45, 0.95, 0.75)
const COLOR_TOP_ONLY := Color(1.0, 0.6, 0.1, 0.75)
const COLOR_WATER := Color(0.2, 0.9, 1.0, 0.9)
const COLOR_GROUND := Color(0.2, 1.0, 0.3)
const COLOR_AIR := Color(1.0, 0.25, 0.25)
const COLOR_RING := Color(1.0, 0.9, 0.1)
const COLOR_SWITCHER := Color(1.0, 0.2, 1.0, 0.8)
const COLOR_SPRING_RED := Color(1.0, 0.1, 0.1)
const COLOR_SPRING_YELLOW := Color(1.0, 0.85, 0.0)

var level: Level = null


func _ready() -> void:
	if not OS.has_feature("editor"):
		queue_free()
		return
	# A13: la carga del nivel vive en la escena jugable; aquí solo se le pone
	# encima el overlay (con el decorado dibujado debajo).
	var scene: Node2D = FINAL_FALL_1.instantiate()
	add_child(scene)
	level = scene.level
	if level == null or not level.loaded:
		return
	# El dibujo va encima del nivel: este nodo se dibuja antes que sus hijos,
	# así que el overlay es un hijo aparte, al final, y por encima de la capa
	# High del decorado.
	var overlay := Node2D.new()
	overlay.name = "Overlay"
	overlay.z_index = 100
	overlay.draw.connect(_draw_overlay.bind(overlay))
	add_child(overlay)
	set_meta("overlay", overlay)


func _process(_delta: float) -> void:
	if has_meta("overlay"):
		(get_meta("overlay") as Node2D).queue_redraw()


func _draw_overlay(o: Node2D) -> void:
	if level == null or not level.loaded:
		return
	var cam := level.camera
	var s := cam.screen_size()
	var m := level.collision_map
	var layer := LevelCollisionMap.Layer.A
	if not level.players.is_empty():
		layer = level.players[0].collision_layer_index
	var cx0 := maxi(cam.cam_x >> 4, 0)
	var cy0 := maxi(cam.cam_y >> 4, 0)
	var cx1 := mini((cam.cam_x + s.x) >> 4, m.width_cells - 1)
	var cy1 := mini((cam.cam_y + s.y) >> 4, m.height_cells - 1)
	for cy in range(cy0, cy1 + 1):
		for cx in range(cx0, cx1 + 1):
			var t := m.get_cell(layer, cx, cy)
			if t == null:
				continue
			var col := COLOR_FULL if t.is_solid_all_sides() else COLOR_TOP_ONLY
			for c in TileCollision.SIZE:
				var h := t.height_at(c)
				if h == 0:
					continue
				var x := cx * TileCollision.SIZE + c
				var y := cy * TileCollision.SIZE
				if h > 0:
					o.draw_rect(Rect2(x, y + TileCollision.SIZE - h, 1, h), col)
				else:
					o.draw_rect(Rect2(x, y, 1, -h), col)
	if level.water_level != null:
		var wy := level.water_level.level_y
		o.draw_line(Vector2(cam.cam_x, wy), Vector2(cam.cam_x + s.x, wy), COLOR_WATER, 1.0)
	for sw: LayerSwitcher in level.switchers:
		o.draw_rect(Rect2(sw.rect), COLOR_SWITCHER, sw.to_layer != -1, 1.0)
	for r: Ring in level.rings:
		if r.active:
			o.draw_rect(Rect2(r.x - C.RING_TOUCH_OFFSET, r.y - C.RING_TOUCH_OFFSET,
				C.RING_TOUCH_WIDTH, C.RING_TOUCH_WIDTH), COLOR_RING, false, 1.0)
	for sp: Spring in level.springs:
		var hw := C.SPRING_V_D1
		var hh := C.SPRING_V_D2
		if sp.dir == Spring.Dir.HORIZONTAL:
			hw = C.SPRING_H_D1
			hh = C.SPRING_H_D2
		elif sp.dir == Spring.Dir.DIAGONAL_UP:
			hw = C.SPRING_D_D1
			hh = C.SPRING_D_D2
		var sc := COLOR_SPRING_RED if sp.color == "red" else COLOR_SPRING_YELLOW
		o.draw_rect(Rect2(sp.x - hw, sp.y - hh, hw * 2, hh * 2), sc, false, 1.0)
	for p in level.players:
		var c := COLOR_GROUND if p.grounded else COLOR_AIR
		var r := Rect2(p.pixel_x() - p.width_radius, p.pixel_y() - p.height_radius,
			p.width_radius * 2 + 1, p.height_radius * 2 + 1)
		o.draw_rect(r, c, false, 1.0)
		o.draw_rect(Rect2(p.pixel_x(), p.pixel_y(), 1, 1), c)
