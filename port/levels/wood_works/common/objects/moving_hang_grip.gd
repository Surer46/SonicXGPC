extends HangBar
## Agarre que sube y baja por una barra vertical (A555): `Active 4` sobre los
## marcadores `Start Hang Down *` (A1 #2074-#2087). Colgarse, soltarse y el
## sonido son los de HangBar; aquí solo cambia la posición.
##
## (x, y) es el hotspot; spawn_y, el centro del recorrido. La posición sale de
## Level.tick_count, así que un agarre descargado vuelve a estar donde le toca.

## `Active 4` y la capa de los marcadores.
const HANDLE := 253

var amplitude := 0
var start_tick := 0
var layer := 1
## Último tick del nivel que avanzó el objeto, cargado o no.
var _tick := 0


static func claim(inert: Array, params: Dictionary) -> Array:
	var out: Array = []
	var keep: Array = []
	for e: Dictionary in inert:
		var behavior := str(params.get(int(e["id"]), {}).get("behavior", ""))
		if not C.MOVING_GRIPS.has(behavior):
			keep.append(e)
			continue
		var grip := new()
		grip.id = int(e["id"])
		grip.object_name = str(e["object"])
		grip.kind = str(e["kind"])
		grip.x = int(e["x"])
		grip.y = int(e["y"])
		grip.spawn_x = grip.x
		grip.spawn_y = grip.y
		grip.layer = int(e.get("layer", grip.layer))
		grip.amplitude = C.MOVING_GRIPS[behavior].x
		grip.start_tick = C.MOVING_GRIPS[behavior].y
		out.append(grip)
	inert.assign(keep)
	return out


## Y del agarre en el tick tick del nivel.
func y_at(tick: int) -> int:
	var degrees := posmod(tick - start_tick, C.MOVING_GRIP_PERIOD)
	return spawn_y + roundi(cos(deg_to_rad(float(degrees))) * amplitude)


func rect() -> Rect2i:
	return Rect2i(Vector2i(x, y) - C.MOVING_GRIP_HOT, C.MOVING_GRIP_SIZE)


func step(level: Node) -> void:
	_tick = level.tick_count
	if not loaded or not active:
		return
	y = y_at(_tick)
	super.step(level)


## El colgado se coloca antes del step() de este tick: se adelanta a la Y de
## este, la misma que se dibujará, y así no va un cuadro por detrás.
func _carry(p: Player) -> void:
	y = y_at(_tick + 1)
	_keep_height(p)


## #810: además de la altura, el colgado queda centrado en el agarre.
func _keep_height(p: Player) -> void:
	p.x_sub = x << C.SUBPIXEL_SHIFT
	super._keep_height(p)


func gone_is_static() -> bool:
	return false


func draw_range_x() -> Vector2i:
	return Vector2i(x - C.MOVING_GRIP_HOT.x, x - C.MOVING_GRIP_HOT.x + C.MOVING_GRIP_SIZE.x)


func extra_handles() -> Array:
	return [HANDLE]


func visible_parts() -> Array:
	if not near_view:
		return []
	return [{"key": get_instance_id(), "handle": HANDLE, "layer": layer, "x": x, "y": y,
		"shown": active}]
