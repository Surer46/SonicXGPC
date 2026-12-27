class_name Capsule
extends LevelObject
## Cápsula de animales de fin de acto (G216 #2059-#2083). Bloque A14.
##
## Un solo objeto agrupa las piezas del layout: la cápsula (Active object 18, esta posición), el botón
## (Active 44), la base (Active 43), las puertas (Active 45 / 46) y los 10 animales
## (Active 47). Las puertas del layout se destruyen al empezar (#2065); las que caen las crea el botón.
## Active 43 y 44 son rectángulos de colisión en el original: no se dibujan. La cápsula es sólida
## (A202) con dos cajas medidas en su dibujo: el cuerpo y el botón de arriba.
##
## Flujo: un jugador pisa el botón (#2062: sensor inferior) -> animación 12, 'Sound_Destroy', nacen
## las puertas y los animales se sueltan (#2063). El contador del botón (A) sube 1 por tick; con
## A == 120 y L == 0 (L = AnimNum de los animales, #2060) D = 1 (#2064). Cada animal sale cuando su
## retraso A (Random(60) + 60) <= contador, salta (C = -4) y corre hasta salir de la vista.
##
## Posiciones: hotspot de cada imagen (layout). Y de Fusion es entera: Y + C / 2 se trunca.

const C = preload("res://engine/physics_constants.gd")

## Botón: esquina superior izquierda (hotspot (0, 0), 26 x 4).
var button_x := 0
var button_y := 0
## Flag 0 del botón apagado = pisado (#2062).
var pressed := false
## Contador del botón (A, #2063).
var button_a := 0
## Animación de la cápsula (#2062: 12).
var anim := 0
## L = AnimNum('Active 47') leído al empezar (#2060): la animación inicial de los animales (0).
var animal_l := 0
## Puertas creadas por el botón: {x, y, a (solo la 45), dir}; vacío antes de pisar.
var doors: Array = []
var doors_destroyed := false
## Animales: {x, y, fx, a, c, d, released, running, speed, dir, moving, alive, ready, anim}.
var animals: Array = []
## Cajas sólidas (A202). Cada una lleva sus propios bits de standing y empuje.
var body := LevelObject.new()
var knob := LevelObject.new()


## parts: goal_parts del layout (ObjectLoader.Result.goal_parts). null si no hay cápsula.
static func create(parts: Array) -> Capsule:
	var cap: Capsule = null
	for e: Dictionary in parts:
		if str(e["part"]) == "capsule":
			cap = Capsule.new()
			cap.id = int(e["id"])
			cap.object_name = str(e["object"])
			cap.kind = "goal"
			cap.x = int(e["x"])
			cap.y = int(e["y"])
			cap.spawn_x = cap.x
			cap.spawn_y = cap.y
			_place_box(cap.body, cap, C.CAPSULE_BODY_TOP, C.CAPSULE_BODY_HALF_WIDTH,
				C.CAPSULE_BODY_HALF_HEIGHT)
			_place_box(cap.knob, cap, C.CAPSULE_KNOB_TOP, C.CAPSULE_KNOB_HALF_WIDTH,
				C.CAPSULE_KNOB_HALF_HEIGHT)
	if cap == null:
		return null
	for e: Dictionary in parts:
		match str(e["part"]):
			"capsule_button":
				cap.button_x = int(e["x"])
				cap.button_y = int(e["y"])
			"capsule_animal":
				cap.animals.append({"x": int(e["x"]), "y": int(e["y"]), "fx": float(int(e["x"])),
					"a": 0, "c": 0.0, "d": 0, "released": false, "running": false, "speed": 0, "dir": 1,
					"moving": false, "alive": true, "ready": false, "anim": 0})
	return cap


## Caja centrada en el hotspot de la cápsula cuya cara superior queda a top px.
static func _place_box(box: LevelObject, cap: Capsule, top: int, half_width: int, half_height: int) -> void:
	box.x = cap.x
	box.y = cap.y + top + half_height
	box.width_pixels = half_width


## SolidObject de las dos cajas, con la cápsula cerrada o abierta. Va antes que step(): quien
## cae sobre el botón queda arriba y lo pisa en el mismo tick.
func step_solid(level: Node) -> void:
	for p: Player in (level as Level).players:
		_solid(body, p, C.CAPSULE_BODY_HALF_HEIGHT)
		_solid(knob, p, C.CAPSULE_KNOB_HALF_HEIGHT)


func _solid(box: LevelObject, p: Player, half_height: int) -> void:
	SolidObject.solid_always(box, p, box.width_pixels + C.CAPSULE_SOLID_SIDE_MARGIN,
		half_height, half_height + 1)


## true si el sensor inferior grande del jugador toca el botón (#2062).
func _on_button(p: Player) -> bool:
	if p.dead or p.gone:
		return false
	var feet := p.pixel_y() + p.height_radius
	var dx := p.pixel_x() - button_x
	return dx >= -p.width_radius and dx <= C.CAPSULE_BUTTON_WIDTH + p.width_radius \
		and feet + C.CAPSULE_SENSOR_DEPTH >= button_y and feet <= button_y + C.CAPSULE_BUTTON_HEIGHT


func step(p_level: Node) -> void:
	var level: Level = p_level
	var cam := level.camera
	var left := cam.cam_x
	var right := cam.cam_x + cam.screen_size().x
	var bottom := cam.view_y() + cam.screen_size().y
	# #2062.
	if not pressed:
		for p: Player in level.players:
			if _on_button(p):
				_press(level)
				break
	# #2063.
	if pressed:
		button_a += 1
		for an: Dictionary in animals:
			an["released"] = true
	# #2064.
	if button_a == C.CAPSULE_BUTTON_TICKS and animal_l == 0 and level.act_end != null:
		level.act_end.finished = 1
	# #2066 - #2068.
	_step_doors(bottom)
	# #2069: A = Random(60) + 60 y D = Random(3), una vez por animal al soltarse.
	for an: Dictionary in animals:
		if an["alive"] and an["released"] and not an["ready"]:
			an["ready"] = true
			an["a"] = level.next_random(C.CAPSULE_ANIMAL_DELAY_RANGE) + C.CAPSULE_ANIMAL_DELAY_BASE
			an["d"] = level.next_random(C.CAPSULE_ANIMAL_KINDS)
	# #2070.
	for an: Dictionary in animals:
		if _active(an) and int(an["a"]) == button_a:
			an["c"] = C.CAPSULE_ANIMAL_RELEASE_C
	# #2071.
	for an: Dictionary in animals:
		if _active(an) and int(an["a"]) <= button_a:
			an["c"] = float(an["c"]) + C.CAPSULE_ANIMAL_GRAVITY
	# #2072: primer contacto con el suelo.
	for an: Dictionary in animals:
		if _active(an) and int(an["a"]) > 0 and not an["running"] and _on_ground(level, an):
			an["running"] = true
			an["speed"] = C.CAPSULE_ANIMAL_RUN_BASE + level.next_random(C.CAPSULE_ANIMAL_RUN_RANGE)
			an["dir"] = -1 if level.next_random(2) == 1 else 1
			an["moving"] = true
			an["fx"] = float(an["x"])
			an["c"] = C.CAPSULE_ANIMAL_FIRST_HOP - level.next_random(C.CAPSULE_ANIMAL_FIRST_HOP_RANGE)
	# #2073: contactos con el suelo con el flag 1 apagado (también el del primer contacto, que
	# #2072 acaba de apagar: los eventos se evalúan en orden con los valores ya cambiados).
	for an: Dictionary in animals:
		if _active(an) and int(an["a"]) > 0 and an["running"] and _on_ground(level, an):
			an["c"] = C.CAPSULE_ANIMAL_HOP - level.next_random(C.CAPSULE_ANIMAL_HOP_RANGE)
	# #2074.
	for an: Dictionary in animals:
		if _active(an):
			an["y"] = int(int(an["y"]) + float(an["c"]) / C.CAPSULE_ANIMAL_DIVISOR)
	# #2075 / #2076.
	for an: Dictionary in animals:
		if _active(an) and an["running"]:
			if int(an["x"]) < left - C.CAPSULE_ANIMAL_OFFSCREEN_MARGIN \
					or int(an["x"]) > right + C.CAPSULE_ANIMAL_OFFSCREEN_MARGIN:
				an["alive"] = false
	# #2077 - #2082 y movimiento de Fusion.
	for an: Dictionary in animals:
		if not an["alive"]:
			continue
		var table: Array = C.CAPSULE_ANIMAL_ANIM_RUN if an["running"] else C.CAPSULE_ANIMAL_ANIM_FALL
		an["anim"] = int(table[clampi(int(an["d"]), 0, 2)])
		if an["moving"]:
			an["fx"] = float(an["fx"]) + int(an["dir"]) * int(an["speed"]) / C.ACT_END_FUSION_SPEED_DIV
			an["x"] = int(floorf(float(an["fx"])))


## Animal suelto y vivo (flag 0 apagado).
func _active(an: Dictionary) -> bool:
	return an["alive"] and an["released"]


func _on_ground(level: Level, an: Dictionary) -> bool:
	return level.collision_map != null and level.collision_map.is_solid_at(int(an["x"]), int(an["y"]) + C.CAPSULE_ANIMAL_FOOT)


## #2062: apaga el flag del botón, abre la cápsula y crea las puertas.
func _press(level: Level) -> void:
	pressed = true
	anim = C.CAPSULE_OPEN_ANIM
	# El botón se hunde en el dibujo abierto; quien está encima baja con él.
	knob.y += C.CAPSULE_KNOB_SINK
	if level.act_end != null:
		level.act_end.sound_requested.emit("Sound_Destroy")
	doors = [
		{"x": x + C.CAPSULE_DOOR_A_OFFSET.x, "y": y + C.CAPSULE_DOOR_A_OFFSET.y, "a": C.CAPSULE_DOOR_A_START,
			"dir": -1, "fx": float(x + C.CAPSULE_DOOR_A_OFFSET.x)},
		{"x": x + C.CAPSULE_DOOR_B_OFFSET.x, "y": y + C.CAPSULE_DOOR_B_OFFSET.y, "a": 0.0,
			"dir": 1, "fx": float(x + C.CAPSULE_DOOR_B_OFFSET.x)},
	]


## #2066 - #2068: caen juntas (la puerta 46 copia la Y de la 45) y se destruyen bajo la vista.
func _step_doors(view_bottom: int) -> void:
	if doors.is_empty() or doors_destroyed:
		return
	var da: Dictionary = doors[0]
	var db: Dictionary = doors[1]
	if float(da["a"]) < C.CAPSULE_DOOR_A_LIMIT:
		da["a"] = float(da["a"]) + C.CAPSULE_DOOR_GRAVITY
	da["y"] = int(int(da["y"]) + float(da["a"]) / C.CAPSULE_DOOR_DIVISOR)
	db["y"] = da["y"]
	for d: Dictionary in doors:
		d["fx"] = float(d["fx"]) + int(d["dir"]) * C.CAPSULE_DOOR_SPEED / C.ACT_END_FUSION_SPEED_DIV
		d["x"] = int(floorf(float(d["fx"])))
	if int(da["y"]) > view_bottom + C.CAPSULE_DOOR_DESTROY_MARGIN:
		doors_destroyed = true
		doors = []


## Animales todavía vivos.
func animals_alive() -> int:
	var n := 0
	for an: Dictionary in animals:
		if an["alive"]:
			n += 1
	return n
