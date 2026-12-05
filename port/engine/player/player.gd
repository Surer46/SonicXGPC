class_name Player
extends Node2D
## Jugador con física propia por sensores (reglas 6, 6c, 8 de AGENTS.md).
##
## - Posición y velocidades en SUBPÍXELES enteros (1 px = 256).
## - La entrada llega de input_source (regla 6d); nunca de Input.
## - El terreno se lee de collision_map (tablas de altura por celda, regla 6b).
## - step() avanza exactamente un tick; _physics_process solo lo llama una vez.
## - Sin autoload: puede haber varias instancias a la vez (regla 6c).
##
## Bloque A1: solo suelo plano (aceleración, frenado, fricción, velocidad
## máxima) y sensores de suelo A/B. Pendientes, salto y aire llegan en A2.

const C = preload("res://engine/physics_constants.gd")

## Fuente de entrada. Se puede cambiar en tiempo de ejecución.
var input_source: InputSource = null
## Mapa de colisión del nivel.
var collision_map: LevelCollisionMap = null
## Capa de colisión activa (LevelCollisionMap.Layer.A / B).
var collision_layer_index: int = LevelCollisionMap.Layer.A

## Posición del centro, en subpíxeles.
var x_sub := 0
var y_sub := 0
## Velocidad sobre el suelo (ground speed), en subpíxeles/frame.
var gsp := 0
## Velocidades en X e Y, en subpíxeles/frame.
var xsp := 0
var ysp := 0
## Ángulo del suelo (0..255, unidades Mega Drive; ver TileCollision).
var ground_angle := 0
var grounded := true

var width_radius := C.SONIC_WIDTH_RADIUS
var height_radius := C.SONIC_HEIGHT_RADIUS

## Entrada del último tick (para animación y depuración).
var last_input := InputState.new()
## Ticks simulados.
var frame_count := 0


func _physics_process(_delta: float) -> void:
	step()


## Coloca el centro del jugador en el píxel (px, py), con subpíxel 0.
func set_pixel_position(px: int, py: int) -> void:
	x_sub = px << C.SUBPIXEL_SHIFT
	y_sub = py << C.SUBPIXEL_SHIFT
	_sync_node_position()


func pixel_x() -> int:
	return x_sub >> C.SUBPIXEL_SHIFT


func pixel_y() -> int:
	return y_sub >> C.SUBPIXEL_SHIFT


## Avanza un tick de física. Orden según la SPG ("Main Game Loop", estado en
## suelo): [pendiente, salto: A2] -> input/fricción -> [paredes: A2] ->
## mover -> sensores de suelo.
func step() -> void:
	var input: InputState = input_source.poll() if input_source != null else InputState.new()
	last_input = input

	if grounded:
		_ground_input(input)
		_ground_speed_to_xy()
		x_sub += xsp
		y_sub += ysp
		_ground_sensors()
	else:
		# Estado en el aire: llega en A2 (gravedad, aceleración aérea, aterrizaje).
		x_sub += xsp
		y_sub += ysp

	_sync_node_position()
	frame_count += 1


## SPG Running: aceleración, frenado (con el "deceleration quirk") y fricción.
func _ground_input(input: InputState) -> void:
	if input.left:
		if gsp > 0:
			gsp -= C.DECEL
			if gsp <= 0:
				gsp = -C.DECEL_QUIRK_SPEED
		elif gsp > -C.TOP_SPEED:
			gsp -= C.ACCEL
			if gsp <= -C.TOP_SPEED:
				gsp = -C.TOP_SPEED
	if input.right:
		if gsp < 0:
			gsp += C.DECEL
			if gsp >= 0:
				gsp = C.DECEL_QUIRK_SPEED
		elif gsp < C.TOP_SPEED:
			gsp += C.ACCEL
			if gsp >= C.TOP_SPEED:
				gsp = C.TOP_SPEED
	if not input.left and not input.right:
		gsp -= mini(absi(gsp), C.FRICTION) * signi(gsp)


## xsp = gsp * cos(angle), ysp = gsp * -sin(angle).
## A1 solo tiene suelo plano: la tabla de senos de Mega Drive llega en A2.
func _ground_speed_to_xy() -> void:
	xsp = gsp
	ysp = 0


## Sensores de suelo A (izquierda) y B (derecha), modo suelo (SPG Solid Tiles).
func _ground_sensors() -> void:
	var px := pixel_x()
	var sy := pixel_y() + height_radius
	var a := _floor_probe(px - width_radius, sy)
	var b := _floor_probe(px + width_radius, sy)
	# Gana el sensor con la distancia menor; empate: A.
	var hit := b if b.x < a.x else a
	var dist := hit.x

	if dist < C.GROUND_SNAP_MIN_DISTANCE:
		return
	var limit := mini(absi(xsp >> C.SUBPIXEL_SHIFT) + C.GROUND_SNAP_SPEED_MARGIN, C.GROUND_SNAP_MAX_DISTANCE)
	if dist > limit:
		# Se queda sin suelo. La transición al aire se completa en A2.
		grounded = false
		return
	# Se ajusta solo la parte entera, como el original (el subpíxel se conserva).
	y_sub += dist << C.SUBPIXEL_SHIFT
	ground_angle = 0 if hit.y == TileCollision.FLAGGED_ANGLE else hit.y


## Distancia (en px) desde el sensor en (sx, sy) hasta la superficie de suelo
## y ángulo de esa celda, como Vector2i(distancia, ángulo).
## distancia 0: el sensor está en el último píxel libre encima del suelo.
## Negativa: dentro del sólido. Si la celda está vacía se mira la de abajo
## (extensión); si está llena, la de arriba (regresión).
func _floor_probe(sx: int, sy: int) -> Vector2i:
	var col := sx & C.TILE_MASK
	var tile_top := sy & ~C.TILE_MASK
	var h := _height(sx, sy)
	var surface: int
	var cell: TileCollision
	if h == 0:
		var below_top := tile_top + C.TILE_SIZE
		var hb := _height(sx, below_top)
		surface = below_top + C.TILE_SIZE - hb
		cell = _cell(sx, below_top)
	elif h == C.TILE_SIZE:
		var above_top := tile_top - C.TILE_SIZE
		var ha := _height(sx, above_top)
		if ha == 0:
			surface = tile_top
			cell = _cell(sx, sy)
		else:
			surface = above_top + C.TILE_SIZE - ha
			cell = _cell(sx, above_top)
	else:
		surface = tile_top + C.TILE_SIZE - h
		cell = _cell(sx, sy)
	var angle := cell.angle if cell != null else 0
	return Vector2i(surface - sy - 1, angle)


func _cell(px: int, py: int) -> TileCollision:
	if collision_map == null:
		return null
	return collision_map.get_cell_at(collision_layer_index, px, py)


func _height(px: int, py: int) -> int:
	if collision_map == null:
		return 0
	return collision_map.height_at(collision_layer_index, px, py)


func _sync_node_position() -> void:
	position = Vector2(pixel_x(), pixel_y())


## Placeholder visual hasta la Fase 3: rectángulo del tamaño de la caja de colisión.
func _draw() -> void:
	draw_rect(Rect2(-width_radius, -height_radius, width_radius * 2 + 1, height_radius * 2 + 1), Color(0.15, 0.35, 1.0))
