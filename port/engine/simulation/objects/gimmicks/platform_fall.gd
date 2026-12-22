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
##   terreno -> A += 0,02 px/frame (1311 en 16.16).
## - #1901: A > 0, Flag 2 OFF, jugador en el aire sin pisarla -> A -= 0,01
##   px/frame (655 en 16.16).
## - #1902/#1903: al llegar a Y(agua) - 10 fija Flag 2 ON y se detiene allí.
## - #1904: Y = B.
##
## En el .mfa los 6 triggers "Platform End" tienen 0 eventos y 0 calificadores
## (ver docs/DECISIONES.md); la plataforma se detiene únicamente por terreno
## sólido (#1899/#1900) o por el nivel del agua (#1902/#1903).

const C = preload("res://engine/physics_constants.gd")

## Posición vertical en subpíxeles (1/256 px).
var y_sub := 0
## Velocidad vertical en punto fijo 16.16 (1/65536 px/tick).
var ysp_sub := 0
var triggered := false
var at_water := false


static func create(p_id: int, p_name: String, px: int, py: int) -> PlatformFall:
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
		# #1902/#1903 comparan Y del hotspot contra Y(agua) - 10; se compensa
		# +13 px (imagen 8239: 75x13, hotspot (-9, -6)) al trabajar con centro Y.
		water_limit = level.water_level.level_y - C.PLATFORM_FALL_WATER_OFFSET + C.PLATFORM_FALL_HOTSPOT_TO_CENTER_Y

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
			# Convierte velocidad 16.16 a subpíxeles 1/256 truncando los 8 bits bajos
			# (redondeo hacia cero / piso al ser ysp_sub >= 0).
			y_sub += ysp_sub >> C.PLATFORM_FALL_SPEED_TO_SUB_SHIFT
			var next_y := y_sub >> C.SUBPIXEL_SHIFT
			if has_water and next_y >= water_limit:
				at_water = true
				next_y = water_limit
				y_sub = water_limit << C.SUBPIXEL_SHIFT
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
		if not triggered:
			triggered = true
			request_sound(level, ObjectSampleNames.PLATFORM_FALL)
		if not at_water and not hit_floor and ysp_sub < C.PLATFORM_FALL_MAX_SPEED:
			ysp_sub = mini(ysp_sub + C.PLATFORM_FALL_ACCEL, C.PLATFORM_FALL_MAX_SPEED)
	elif not at_water and ysp_sub > 0 and any_air:
		ysp_sub = maxi(ysp_sub - C.PLATFORM_FALL_DECEL, 0)


func _touches_stop(level: Node) -> bool:
	var map: LevelCollisionMap = level.collision_map
	if map != null:
		var d := TileSensor.object_floor_dist(map, LevelCollisionMap.Layer.A, x, y, C.PLATFORM_FALL_Y_RADIUS)
		if d <= 0:
			return true
	return false
