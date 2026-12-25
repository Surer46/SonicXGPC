class_name KnucklesBox
extends RefCounted
## La caja de Knuckles al salir del planeo o de la pared (A303, A304): vuelta a
## los radios de pie sin meterse en el terreno. Funciones sobre un Player.

const C = preload("res://engine/physics_constants.gd")


## Vuelve a los radios de pie sin meterse en el terreno. on_floor: los pies se
## quedan donde están; si no, se queda el centro y sale del suelo o del techo que
## alcance la caja mayor. Donde no cabe de pie, se hace bola.
static func restore_radii(p: Player, on_floor: bool) -> void:
	var grow := p.character.height_radius - p.height_radius
	if grow <= 0:
		return
	p.set_stand_radii()
	if on_floor:
		p.y_sub -= grow << C.SUBPIXEL_SHIFT
		if p.collision_map != null and ceiling_dist(p) < 0:
			p.rolling = true
			p.set_roll_radii()
			p.y_sub += p.roll_y_shift() << C.SUBPIXEL_SHIFT
		return
	if p.collision_map == null or _fit(p, grow):
		return
	p.rolling = true
	p.set_roll_radii()
	_fit(p, grow)


static func ceiling_dist(p: Player) -> int:
	return p._sensors.check_ceiling(p.collision_map, p.collision_layer_index, p.pixel_x(),
			p.pixel_y(), p.width_radius, p.height_radius, p._angle_slots).x


## Saca la caja del suelo y del techo en los que se haya hundido reach px como
## mucho. false si sigue dentro de alguno.
static func _fit(p: Player, reach: int) -> bool:
	var f := PlayerTerrain.check_floor(p).x
	if f < 0 and f >= -reach:
		p.y_sub += f << C.SUBPIXEL_SHIFT
	var c := ceiling_dist(p)
	if c < 0 and c >= -reach:
		PlayerTerrain.push_down(p, -c)
	f = PlayerTerrain.check_floor(p).x
	c = ceiling_dist(p)
	return (f >= 0 or f < -reach) and (c >= 0 or c < -reach)
