extends RefCounted
## Sólido hueco (cuenco): abierto por arriba, con dos paredes y un piso dentro.
## Fuera de la boca es un sólido normal de SolidObject (o, con one_way, solo su
## cara superior); quien cae por la boca queda entre las paredes, se apoya en el
## piso y sale saltando. El centro del objeto es el de su caja y su width_pixels,
## el medio ancho por fuera. Cada objeto tiene el suyo: el estado es por jugador.

const C = preload("res://engine/physics_constants.gd")

## Grosor de cada pared y distancia del borde superior al piso, en píxeles.
var _wall: int
var _depth: int
## Sin lados ni cara inferior por fuera.
var _one_way: bool
## Jugadores dentro (get_instance_id()) -> X del objeto en su último tick.
var _inside := {}


func _init(wall: int, depth: int, one_way := false) -> void:
	_wall = wall
	_depth = depth
	_one_way = one_way


func is_inside(p: Player) -> bool:
	return _inside.has(p.get_instance_id())


func reset() -> void:
	_inside.clear()


## Un tick para un jugador. d1, d2 y d3 como en SolidObject.solid_always.
func solid(obj: LevelObject, p: Player, d1: int, d2: int, d3: int) -> void:
	var key := p.get_instance_id()
	if SolidObject.is_helpless(p):
		_inside.erase(key)
		if obj.is_standing(p):
			SolidObject.release(obj, p)
		return
	var rim := obj.y - d2
	var feet := p.pixel_y() + p.height_radius
	var floor_feet := obj.y - (d3 - _depth)
	if _inside.has(key):
		if feet > rim and absi(p.pixel_x() - obj.x) <= d1:
			_contain(obj, p, d3)
			return
		_inside.erase(key)
	# Boca: los dos sensores de los pies caben entre las paredes.
	if absi(p.pixel_x() - obj.x) < obj.width_pixels - _wall - p.width_radius \
			and feet <= floor_feet + C.TOP_SOLID_TOLERANCE:
		# Desde el borde hacia el hueco: deja de apoyarse y cae.
		if obj.is_standing(p):
			SolidObject.release(obj, p)
			return
		# Desde abajo solo se cruza un cuenco de una sola cara, subiendo.
		if feet > rim and (p.ysp >= 0 or not _one_way):
			_inside[key] = obj.x
			_contain(obj, p, d3)
			return
		if feet <= floor_feet:
			return
	if _one_way:
		SolidObject.top_solid(obj, p, d1, d2, d3)
	else:
		SolidObject.solid_always(obj, p, d1, d2, d3)


## Mantiene al jugador dentro: lo lleva consigo, lo frena en las paredes y lo
## apoya en el piso.
func _contain(obj: LevelObject, p: Player, d3: int) -> void:
	var key := p.get_instance_id()
	if obj.is_standing(p) and not p.grounded:
		SolidObject.release(obj, p)
	if obj.is_standing(p):
		p.set_pixel_x_keep_sub(p.pixel_x() + obj.x - int(_inside[key]))
	_inside[key] = obj.x
	var limit := obj.width_pixels - _wall - C.PLATFORM_SOLID_EXTRA_W
	var dx := p.pixel_x() - obj.x
	if absi(dx) > limit:
		var side := signi(dx)
		p.set_pixel_x_keep_sub(obj.x + side * limit)
		if signi(p.xsp) == side:
			p.xsp = 0
		if signi(p.gsp) == side:
			p.gsp = 0
	var floor_feet := obj.y - (d3 - _depth)
	if obj.is_standing(p):
		p.set_pixel_y_keep_sub(floor_feet - p.height_radius)
	elif p.pixel_y() + p.height_radius >= floor_feet:
		if p.ysp >= 0:
			# Aterrizar puede cambiar los radios: la Y va después.
			SolidObject.ride(obj, p)
		p.set_pixel_y_keep_sub(floor_feet - p.height_radius)
