class_name LostRing
extends LevelObject
## Anillo perdido al recibir daño (Obj37 de Sonic 2, bloque A7).
##
## Level.spill_rings los crea en la posición del jugador herido con la
## velocidad i de SpillRingData (C.LOST_RING_VELS). Cada tick (Obj37_Main):
##   1. ObjectMove: posición += velocidad (en subpíxeles).
##   2. y_vel += $18.
##   3. Si y_vel >= 0 y (tick + índice) & 7 == 0: RingCheckFloorDist con
##      y_radius 8; si da negativo (dentro del suelo) sube la diferencia,
##      pierde 1/4 de y_vel y la invierte (rebote).
##   4. Obj37_ChkDel: se borra si Ring_spill_anim_counter llegó a 0 (todos los
##      anillos perdidos del nivel comparten ese contador, ver Level) o si
##      y > level_bottom.
## Se recoge por TouchResponse (TouchResponse.gd), no por Touch_Rings.
##
## Diferencias con S2: el (Vint_runcount + d7) de S2 usa el número de objeto
## del bucle (d7); aquí, el índice del anillo en el derrame. Sin colisión con
## paredes ni techos (S2 tampoco la tiene).

const C = preload("res://engine/physics_constants.gd")

## Posición en subpíxeles (1/256 de píxel). x / y (LevelObject) es la palabra
## de píxeles, que actualiza step().
var x_sub := 0
var y_sub := 0
var xsp := 0
var ysp := 0
## Orden en el derrame (0 = primero).
var index := 0


static func create(px: int, py: int, p_index: int) -> LostRing:
	var r := LostRing.new()
	r.kind = "lost_ring"
	r.object_name = "lost_ring"
	r.index = p_index
	# Obj37_Init copia la palabra de píxeles (x_pos / y_pos): subpíxel 0.
	r.x_sub = px << C.SUBPIXEL_SHIFT
	r.y_sub = py << C.SUBPIXEL_SHIFT
	r.x = px
	r.y = py
	var v: Array = C.LOST_RING_VELS[p_index]
	r.xsp = int(v[0])
	r.ysp = int(v[1])
	return r


## Obj37_Main. map / layer: mapa y capa del nivel; tick: Level.tick_count;
## spill_timer: Ring_spill_anim_counter actual; bottom: level_bottom.
func step_ring(map: LevelCollisionMap, layer: int, tick: int, spill_timer: int, bottom: int) -> void:
	if not active:
		return
	x_sub += xsp
	y_sub += ysp
	x = x_sub >> C.SUBPIXEL_SHIFT
	y = y_sub >> C.SUBPIXEL_SHIFT
	ysp += C.LOST_RING_GRAVITY
	if ysp >= 0 and map != null and ((tick + index) & C.LOST_RING_FLOOR_MASK) == 0:
		var d := TileSensor.object_floor_dist(map, layer, x, y, C.LOST_RING_Y_RADIUS)
		if d < 0:
			# "add.w d1,y_pos(a0)": mueve la palabra de píxeles, conserva el subpíxel.
			y_sub += d << C.SUBPIXEL_SHIFT
			y = y_sub >> C.SUBPIXEL_SHIFT
			ysp -= ysp >> C.LOST_RING_BOUNCE_SHIFT
			ysp = -ysp
	if spill_timer == 0 or y > bottom + C.LOST_RING_BOTTOM_MARGIN:
		active = false
