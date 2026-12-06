class_name PlatformFall
extends LevelObject
## Plataforma que se hunde al pisarla (PlatformFall de Final Fall 1, bloque A11).
##
## Eventos del original (frame 9, Grupo 207 #1897-#1904; calificadores [14, 16]
## -> sólida por todos lados):
## - #1897: guarda Y inicial en AltVal B.
## - #1898: jugador en el suelo encima y Flag 1 OFF -> Flag 1 ON (activa caída).
## - #1899: Flag 1 ON, Y < Y(agua) - 10 y sin tocar terreno -> B += A.
## - #1900: jugador encima, Flag 1 ON, A < 1,5, Y < Y(agua) - 10 y sin tocar
##   terreno -> A += 0,02 px/frame (5 subpíxeles/tick^2).
## - #1901: A > 0, Flag 2 OFF, jugador en el aire sin pisarla -> A -= 0,01
##   px/frame (3 subpíxeles/tick^2).
## - #1902/#1903: al llegar a Y(agua) - 10 fija Flag 2 ON y se detiene allí.
## - #1904: Y = B.
##
## En el .mfa los 6 triggers "Platform End" no tienen eventos ni calificadores
## (defecto registrado en docs/DECISIONES.md); se pasan como límite opcional
## stop_y además del terreno sólido y el nivel del agua.

const C = preload("res://engine/physics_constants.gd")

const NO_LIMIT := -1

var y_sub := 0
var ysp_sub := 0
var triggered := false
var at_water := false
## Límite inferior opcional (borde superior del trigger "Platform End" debajo).
## NO_LIMIT = solo terreno y agua.
var stop_y := NO_LIMIT


static func create(p_id: int, p_name: String, px: int, py: int, p_stop_y: int = NO_LIMIT) -> PlatformFall:
	var pf := PlatformFall.new()
	pf.id = p_id
	pf.object_name = p_name
	pf.kind = "platform"
	pf.x = px
	pf.y = py
	pf.spawn_x = px
	pf.spawn_y = py
	pf.y_sub = py << C.SUBPIXEL_SHIFT
	pf.width_pixels = C.PLATFORM_FALL_WIDTH_PIXELS
	pf.stop_y = p_stop_y
	return pf


func reset_spawn() -> void:
	super.reset_spawn()
	y_sub = spawn_y << C.SUBPIXEL_SHIFT
	ysp_sub = 0
	triggered = false
	at_water = false
	active = true


func step(level: Node) -> void:
	if not loaded or not active:
		return

	var has_water: bool = level.water_level != null
	var water_limit := 0
	if has_water:
		water_limit = level.water_level.current_y - C.PLATFORM_FALL_WATER_OFFSET

	var hit_floor := _touches_stop(level)

	# #1899, #1902, #1903, #1904: avanza Y antes de SolidObject para que
	# MvSonicOnPtfm arrastre al jugador en el mismo tick.
	if triggered:
		if has_water and y >= water_limit:
			at_water = true
		if at_water:
			y = water_limit
			y_sub = water_limit << C.SUBPIXEL_SHIFT
			ysp_sub = 0
		elif not hit_floor:
			y_sub += ysp_sub
			var next_y := y_sub >> C.SUBPIXEL_SHIFT
			if has_water and next_y >= water_limit:
				at_water = true
				next_y = water_limit
				y_sub = water_limit << C.SUBPIXEL_SHIFT
				ysp_sub = 0
			elif stop_y != NO_LIMIT and next_y + C.PLATFORM_FALL_Y_RADIUS >= stop_y:
				next_y = stop_y - C.PLATFORM_FALL_Y_RADIUS
				y_sub = next_y << C.SUBPIXEL_SHIFT
				ysp_sub = 0
			y = next_y
			hit_floor = _touches_stop(level)

	var d1 := width_pixels + C.PLATFORM_SOLID_EXTRA_W
	var d2 := C.PLATFORM_FALL_Y_RADIUS
	var d3 := C.PLATFORM_FALL_Y_RADIUS + C.PLATFORM_SOLID_EXTRA_D3
	for p: Player in level.players:
		SolidObject.solid_always(self, p, d1, d2, d3)

	# #1898, #1900, #1901: activación y aceleración/frenado (multipersonaje, regla 6c).
	var any_standing := false
	var any_air := false
	for p: Player in level.players:
		if is_standing(p) and p.grounded:
			any_standing = true
		if not p.grounded:
			any_air = true

	if any_standing:
		triggered = true
		if not at_water and not hit_floor and ysp_sub < C.PLATFORM_FALL_MAX_SPEED:
			ysp_sub = mini(ysp_sub + C.PLATFORM_FALL_ACCEL, C.PLATFORM_FALL_MAX_SPEED)
	elif not at_water and ysp_sub > 0 and any_air:
		ysp_sub = maxi(ysp_sub - C.PLATFORM_FALL_DECEL, 0)


func _touches_stop(level: Node) -> bool:
	if stop_y != NO_LIMIT and y + C.PLATFORM_FALL_Y_RADIUS >= stop_y:
		return true
	var map: LevelCollisionMap = level.collision_map
	if map != null:
		var d := TileSensor.object_floor_dist(map, LevelCollisionMap.Layer.A, x, y, C.PLATFORM_FALL_Y_RADIUS)
		if d <= 0:
			return true
	return false
