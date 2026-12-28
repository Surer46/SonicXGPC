extends ZoneObject
## Sierras y cuchillas oscilantes (`movingup`, `movingdown`, `movingsawup`,
## `movingsawdown`, `razor1`, `razor 2`, `razorleft` y `razorright`).
## Guía: wood-works-objetos.md §6 (A1 #95-#100; A2 #180-#186).
##
## - `razor1` / `razor 2`: A = (A + 2) mod 360; Y = y0 +- sin(A°) * 10.
## - `movingup` / `movingsawup` / `movingdown` / `movingsawdown`:
##   Y = y0 +- cos(B°) * 32; B = (B + 1) mod 360.
## - `razorright` / `razorleft`: B = (B + 1) mod 360; Y = y0 +- cos(B°) * 64.
## - Dañan todas salvo las barras `movingup` y `movingdown`. A2 omite el evento
##   de daño de `movingsawup`; aquí se aplica en ambos actos como en A1 #100.
## - Las barras se devuelven antes que las sierras para quedar detrás (code=58
##   frente a code=57). El ángulo avanza aunque la cámara esté lejos.

const TRIGGER_TYPES: Array[String] = []

var use_sin := false
var phase_sign := 1
var angle_step := 1
var amplitude := 0
var angle_first := false
var hurts := false
var box_size := Vector2i.ZERO
var hotspot := Vector2i.ZERO
## AltVal A/B de Fusion en grados enteros [0, 359].
var angle_deg := 0


static func claim(inert: Array, _params: Dictionary) -> Array:
	var bars: Array = []
	var saws: Array = []
	for e: Dictionary in inert.duplicate():
		var name := str(e["object"])
		if not C.OSCILLATING_BLADE_SPECS.has(name):
			continue
		var spec: Array = C.OSCILLATING_BLADE_SPECS[name]
		var o := new()
		o.id = int(e["id"])
		o.object_name = name
		o.kind = str(e["kind"])
		o.x = int(e["x"])
		o.y = int(e["y"])
		o.spawn_x = o.x
		o.spawn_y = o.y
		o.use_sin = spec[0] == 1
		o.phase_sign = int(spec[1])
		o.angle_step = int(spec[2])
		o.amplitude = int(spec[3])
		o.angle_first = spec[4] == 1
		o.hurts = spec[5] == 1
		o.box_size = Vector2i(int(spec[6]), int(spec[7]))
		o.hotspot = Vector2i(int(spec[8]), int(spec[9]))
		o.width_pixels = o.box_size.x
		if o.hurts:
			saws.append(o)
		else:
			bars.append(o)
		inert.erase(e)
	return bars + saws


static func offset(deg: int, p_use_sin: bool, sign: int, amp: int) -> int:
	var rad := deg_to_rad(float(deg))
	var wave := sin(rad) if p_use_sin else cos(rad)
	return roundi(sign * wave * amp)


func reset_spawn() -> void:
	super.reset_spawn()
	angle_deg = 0
	active = true


## El ciclo de ángulo corre siempre para conservar la fase al volver en cámara.
func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	var out := out_of_range(spawn_x, camera_x, view_width)
	if loaded and out:
		loaded = false
		_standing.clear()
		_pushing.clear()
	elif not loaded and not out:
		loaded = true
	update_near_view(camera_x, view_width)


func blade_box() -> Rect2i:
	return Rect2i(x - hotspot.x, y - hotspot.y, box_size.x, box_size.y)


func step(level: Node) -> void:
	if not active:
		return
	if angle_first:
		angle_deg = (angle_deg + angle_step) % C.OSCILLATING_BLADE_ANGLE_MOD
		y = spawn_y + offset(angle_deg, use_sin, phase_sign, amplitude)
	else:
		y = spawn_y + offset(angle_deg, use_sin, phase_sign, amplitude)
		angle_deg = (angle_deg + angle_step) % C.OSCILLATING_BLADE_ANGLE_MOD
	if not loaded or not hurts:
		return
	var box := blade_box()
	var center_x := box.position.x + box.size.x / 2
	for p: Player in level.players:
		if BossCombat.is_super(p):
			continue
		if LevelTriggers.player_box(p).intersects(box):
			PlayerHealth.touch_chk_hurt2(p, center_x, level as Level)
