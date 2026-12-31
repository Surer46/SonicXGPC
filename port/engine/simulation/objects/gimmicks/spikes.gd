class_name Spikes
extends LevelObject
## Pinchos (Obj36 de Sonic 2, bloque A7). Final Fall solo usa el grupo de dos
## pinchos (subtipo 0: width_pixels = y_radius = $10) en cuatro direcciones:
## Hazard_Spikes_Up 3 (arriba), Up 4 (derecha), Up 5 (abajo) y Up 6
## (izquierda); la dirección viene en params.direction del layout.
##
## Todas las direcciones son un SolidObject con d1 = width_pixels + $B,
## d2 = y_radius, d3 = y_radius + 1 (Obj36_Upright / _Sideways /
## _Upsidedown). Después, por jugador:
## - arriba: hace daño si el jugador quedó de pie encima (bit de standing);
## - izquierda / derecha: hace daño si el choque fue de lado (bit touch_side;
##   SolidObject devuelve SIDE) y borra el bit de empuje del objeto. Como en
##   S2, el lado de atrás del pincho también hace daño;
## - abajo: hace daño si el choque fue por debajo (touch_bottom; BOTTOM).
## El daño es Touch_ChkHurt2 (PlayerHealth.touch_chk_hurt2).
## Caminar contra el costado de unos pinchos hacia arriba solo empuja.
##
## Diferencias con S2: Obj36_Move (pinchos que se mueven) no se usa en Final
## Fall. S2 hace SolidObject para los dos jugadores y luego el daño a cada
## uno; aquí, sólido y daño jugador por jugador (son independientes).

const C = preload("res://engine/physics_constants.gd")

const DIRECTIONS := ["up", "down", "left", "right"]

var direction := "up"
var y_radius := C.SPIKES_Y_RADIUS


static func supports(dir: String) -> bool:
	return dir in DIRECTIONS


static func create(p_id: int, p_name: String, px: int, py: int, dir: String) -> Spikes:
	var s := Spikes.new()
	s.id = p_id
	s.object_name = p_name
	s.kind = "spikes"
	s.x = px
	s.y = py
	s.spawn_x = px
	s.spawn_y = py
	s.direction = dir
	s.width_pixels = C.SPIKES_WIDTH_PIXELS
	return s


func gone_is_static() -> bool:
	return true


func step(level: Node) -> void:
	if not loaded:
		return
	var d1 := width_pixels + C.SPIKES_SOLID_EXTRA_W
	var d2 := y_radius
	var d3 := y_radius + C.SPIKES_SOLID_EXTRA_D3
	for p: Player in level.players:
		var r := SolidObject.solid_always(self, p, d1, d2, d3)
		match direction:
			"up":
				if is_standing(p):
					PlayerHealth.touch_chk_hurt2(p, x, level)
			"down":
				if r == SolidObject.BOTTOM:
					PlayerHealth.touch_chk_hurt2(p, x, level)
			_:
				if r == SolidObject.SIDE:
					PlayerHealth.touch_chk_hurt2(p, x, level)
					set_pushing(p, false)
