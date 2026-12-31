extends ZoneObject
## Puertas verticales (`door`, `door 2`) de Wood Works (A446; guía §4).
## A1 #1602, #1605-#1606; A2 #288, #1779, #1782-#1783.
##
## Imágenes 6532 / 3359: 49 x 96, hotspot (24, 0). En `LevelObject`, `x` e `y`
## guardan el centro de la caja sólida (`SolidObject.solid_always`);
## `visible_parts()` resta `VERTICAL_DOOR_HALF_H` en Y para volver al hotspot.
##
## - `door`: arranca subida 100 px (`spawn_y - 100`). Cuando algún jugador la
##   rebasa hacia la derecha (`x < player.x - 50`), baja 5 px/tick durante 20
##   ticks hasta volver a `spawn_y`.
## - `door 2`: arranca cerrada en `spawn_y`. El mini-jefe del Acto 2 llama a
##   `open()` (sube 5 px/tick durante 19 ticks, 95 px) y `close()` (vuelve a
##   `spawn_y` a 5 px/tick).

const TRIGGER_TYPES: Array[String] = []
const DOOR_NAME := "door"
const DOOR_TWO_NAME := "door 2"

var is_door_two := false
## `door`: bandera 1 (cerrándose) y contador A (0..20).
var closing := false
var elapsed := 0
## `door 2`: dirección actual (-1 abriendo, +1 cerrando, 0 quieta).
var _two_dir := 0


static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	var keep: Array = []
	for e: Dictionary in inert:
		var name := str(e["object"])
		if name == DOOR_NAME or name == DOOR_TWO_NAME:
			var o: ZoneObject = new()
			o.id = int(e["id"])
			o.object_name = name
			o.kind = str(e.get("kind", "active"))
			o.spawn_x = int(e["x"])
			o.spawn_y = int(e["y"]) + C.VERTICAL_DOOR_HALF_H
			o.width_pixels = C.VERTICAL_DOOR_HALF_W
			o.is_door_two = name == DOOR_TWO_NAME
			o.reset_spawn()
			out.append(o)
		else:
			keep.append(e)
	inert.assign(keep)
	return out


func gone_is_static() -> bool:
	return true


func visible_parts() -> Array:
	return [{
		"key": get_instance_id(),
		"id": id,
		"x": x,
		"y": y - C.VERTICAL_DOOR_HALF_H,
		"shown": active,
	}]


func reset_spawn() -> void:
	super.reset_spawn()
	closing = false
	elapsed = 0
	_two_dir = 0
	if not is_door_two:
		y = spawn_y - C.VERTICAL_DOOR_OPEN_OFFSET


## Abre `door 2` subiendo 5 px/tick hasta 95 px (A2 #288: 19 ticks).
func open() -> void:
	_two_dir = -1


## Cierra `door 2` bajando 5 px/tick hasta `spawn_y`.
func close() -> void:
	_two_dir = 1


func step(level: Node) -> void:
	if not loaded or not active:
		return
	if is_door_two:
		_step_door_two()
	else:
		_step_door(level)
	for p: Player in level.players:
		SolidObject.solid_always(
			self, p,
			C.VERTICAL_DOOR_HALF_W + C.PLATFORM_SOLID_EXTRA_W,
			C.VERTICAL_DOOR_HALF_H,
			C.VERTICAL_DOOR_HALF_H + C.PLATFORM_SOLID_EXTRA_D3
		)


func _step_door(level: Node) -> void:
	if not closing:
		for p: Player in level.players:
			if not p.dead and x < p.pixel_x() - C.VERTICAL_DOOR_TRIGGER_DX:
				closing = true
				break
	if closing and elapsed < C.VERTICAL_DOOR_CLOSE_TICKS:
		elapsed += 1
		y += C.VERTICAL_DOOR_STEP


func _step_door_two() -> void:
	if _two_dir < 0:
		var target_y := spawn_y - C.VERTICAL_DOOR_TWO_OPEN_OFFSET
		if y > target_y:
			y = maxi(target_y, y - C.VERTICAL_DOOR_STEP)
		if y <= target_y:
			_two_dir = 0
	elif _two_dir > 0:
		if y < spawn_y:
			y = mini(spawn_y, y + C.VERTICAL_DOOR_STEP)
		if y >= spawn_y:
			_two_dir = 0
