class_name SpikedRam
extends LevelObject
## Arietes con pinchos de Final Fall (bloque A15): Active 67 (spiked_ram_right)
## y Active 69 (spiked_ram_left).
##
## Eventos del original (frame 9 G4 #69-#72; frame 10 G224 #2198-#2201):
## - Calificador [14] en ambos -> sólidos por todos lados (SolidObject).
## - #69 / #2198: al iniciar el frame, AltVal A = X inicial y AltVal C = 40.
## - #70 / #2199: cada tick, B = (B + 0.7) mod 360:
##     Active 69 (spiked_ram_left):  X = A + Cos(B) * 40 (phase_sign = +1)
##     Active 67 (spiked_ram_right): X = A - Cos(B) * 40 (phase_sign = -1)
##   B se guarda en décimas de grado enteras (+7 mod 3600) y Cos(B) * 40 se
##   calcula con tabla entera de cuarto de onda e interpolación lineal entera
##   con desplazamiento aritmético >> 12 (suelo con el signo dentro, igual que
##   int(A +- Cos(B) * 40) en Fusion para A positiva).
## - #71 / #2200: Player_SensorLeftBig solapa Active 67 -> daño (R = 1).
##   Equivale a choque lateral con el jugador a la derecha del ariete (lado de
##   los pinchos de Active 67).
## - #72 / #2201: Player_SensorRightBig solapa Active 69 -> daño (R = 1).
##   Equivale a choque lateral con el jugador a la izquierda del ariete (lado de
##   los pinchos de Active 69).

const C = preload("res://engine/physics_constants.gd")

const HAZARD_TYPES := ["spiked_ram_right", "spiked_ram_left"]

## +1 para Active 69 (X = A + cos*40), -1 para Active 67 (X = A - cos*40).
var phase_sign := -1
## +1 = pinchos a la derecha (Active 67), -1 = pinchos a la izquierda (Active 69).
var spike_side := 1
## AltVal B de Fusion en décimas de grado enteras [0, 3599].
var angle_tenths := 0


static func supports(hazard_type: String) -> bool:
	return hazard_type in HAZARD_TYPES


static func cos_offset(tenths: int, p_phase_sign: int = 1) -> int:
	var t := posmod(tenths, C.SPIKED_RAM_ANGLE_MOD_TENTHS)
	var sign := 1
	var u := t
	if t <= C.SPIKED_RAM_QUARTER_TENTHS:
		sign = 1
		u = t
	elif t <= C.SPIKED_RAM_HALF_TENTHS:
		sign = -1
		u = C.SPIKED_RAM_HALF_TENTHS - t
	elif t <= C.SPIKED_RAM_THREE_QUARTER_TENTHS:
		sign = -1
		u = t - C.SPIKED_RAM_HALF_TENTHS
	else:
		sign = 1
		u = C.SPIKED_RAM_ANGLE_MOD_TENTHS - t
	var deg: int = u / C.SPIKED_RAM_TENTHS_PER_DEG
	var rem: int = u % C.SPIKED_RAM_TENTHS_PER_DEG
	var scaled: int
	if rem == 0:
		scaled = int(C.SPIKED_RAM_COS_40_Q[deg])
	else:
		var a := int(C.SPIKED_RAM_COS_40_Q[deg])
		var b := int(C.SPIKED_RAM_COS_40_Q[deg + 1])
		scaled = (a * (C.SPIKED_RAM_TENTHS_PER_DEG - rem) + b * rem + (C.SPIKED_RAM_TENTHS_PER_DEG / 2)) / C.SPIKED_RAM_TENTHS_PER_DEG
	return (p_phase_sign * sign * scaled) >> C.SPIKED_RAM_COS_SHIFT


static func create(p_id: int, p_name: String, px: int, py: int, hazard_type: String) -> SpikedRam:
	var ram := SpikedRam.new()
	ram.id = p_id
	ram.object_name = p_name
	ram.kind = "hazard"
	ram.spawn_x = px
	ram.spawn_y = py
	ram.y = py
	ram.phase_sign = -1 if hazard_type == "spiked_ram_right" else 1
	ram.spike_side = -ram.phase_sign
	ram.angle_tenths = 0
	ram.x = px + cos_offset(0, ram.phase_sign)
	ram.width_pixels = C.SPIKED_RAM_WIDTH_PIXELS
	return ram


func reset_spawn() -> void:
	super.reset_spawn()
	angle_tenths = 0
	x = spawn_x + cos_offset(0, phase_sign)
	active = true


func gone_is_static() -> bool:
	return true


## El ciclo de ángulo corre siempre (como #70 en Fusion) para que pares de
## arietes separados >128 px mantengan la sincronización al entrar en cámara.
func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	var out := out_of_range(spawn_x, camera_x, view_width)
	if loaded and out:
		loaded = false
		_standing.clear()
		_pushing.clear()
	elif not loaded and not out:
		loaded = true


func step(level: Node) -> void:
	if not active:
		return

	# #70 / #2199: B = (B + 0.7) mod 360; X = A +- Cos(B) * 40.
	angle_tenths = (angle_tenths + C.SPIKED_RAM_ANGLE_STEP_TENTHS) % C.SPIKED_RAM_ANGLE_MOD_TENTHS
	var prev_x := x
	x = spawn_x + cos_offset(angle_tenths, phase_sign)
	var dx := x - prev_x

	if not loaded:
		return

	var map: LevelCollisionMap = level.collision_map
	if dx != 0:
		for p: Player in level.players:
			if not p.dead and not p.drowning and is_standing(p) and p.standing_on == self:
				if not _on_terrain_floor(map, p):
					_drag(p, dx)

	var d1 := width_pixels + C.SPIKED_RAM_SOLID_EXTRA_W
	var d2 := C.SPIKED_RAM_Y_RADIUS
	var d3 := C.SPIKED_RAM_Y_RADIUS + C.SPIKED_RAM_SOLID_EXTRA_D3
	for p: Player in level.players:
		var was_on_ram := is_standing(p) and p.standing_on == self
		var on_terrain := _on_terrain_floor(map, p)
		var prev_x_sub := p.x_sub
		var prev_xsp := p.xsp
		var prev_gsp := p.gsp
		var prev_pushing := p.pushing
		var r := SolidObject.solid_always(self, p, d1, d2, d3)
		if r == SolidObject.SIDE:
			# #71 (Active 67: jugador a la derecha toca con SensorLeftBig) y
			# #72 (Active 69: jugador a la izquierda toca con SensorRightBig).
			var on_spike_side := (spike_side > 0 and p.pixel_x() >= x) or (spike_side < 0 and p.pixel_x() <= x)
			if on_spike_side:
				PlayerHealth.touch_chk_hurt2(p, x, level as Level)
				set_pushing(p, false)
			elif on_terrain and not was_on_ram and not p.dead and not p.drowning:
				# A199: el lado sin pinchos de un ariete dentro del terreno no
				# empuja ni frena a un jugador apoyado en suelo fijo.
				p.x_sub = prev_x_sub
				p.xsp = prev_xsp
				p.gsp = prev_gsp
				p.pushing = prev_pushing
				set_pushing(p, false)
		elif was_on_ram and not p.grounded and not p.dead and not p.drowning and on_terrain:
			# A199: el ariete se retiró bajo un jugador apoyado en suelo fijo;
			# no queda en el aire ni un tick.
			p.grounded = true


## A199: true si bajo los pies del jugador hay suelo fijo del terreno a la
## altura en que está apoyado (mismo rango vertical que el enganche al suelo).
static func _on_terrain_floor(map: LevelCollisionMap, p: Player) -> bool:
	if map == null:
		return false
	var sy := p.pixel_y() + p.height_radius
	var px := p.pixel_x()
	var ang := [0]
	var d_left := TileSensor.find_floor(map, p.collision_layer_index, true, sy, px - p.width_radius, C.TILE_SIZE, false, true, ang)
	var d_right := TileSensor.find_floor(map, p.collision_layer_index, true, sy, px + p.width_radius, C.TILE_SIZE, false, true, ang)
	var dist := mini(d_left, d_right)
	return dist >= C.GROUND_SNAP_MIN_DISTANCE and dist <= 0


## A181: arrastra al jugador que va encima, pero el arrastre se corta en la
## pared con la misma distancia a la que se detiene caminando contra ella
## (Player.wall_room usa los sensores de empuje existentes). El ariete sigue
## deslizándose por debajo.
func _drag(p: Player, dx: int) -> void:
	var room := maxi(p.wall_room(signi(dx)), 0)
	p.x_sub += clampi(dx, -room, room) << C.SUBPIXEL_SHIFT
