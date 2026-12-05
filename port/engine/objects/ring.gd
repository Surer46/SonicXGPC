class_name Ring
extends LevelObject
## Anillo suelto del layout (bloque A6). En Sonic 2 los anillos del nivel no
## son objetos: los recorre Touch_Rings (s2.asm L32000) para cada jugador,
## justo después de que el jugador se mueve. Aquí igual: el anillo no tiene
## step propio; Level llama Ring.touch_rings(p, rings) tras p.step().
##
## Al tocarlo, el anillo queda inactivo para TODOS los jugadores en ese mismo
## instante ("move.w #$604,(a1)" y "tst.w (a1)" en el bucle), así que si dos
## jugadores lo tocan en el mismo tick lo recoge el que va primero en
## level.players. Un jugador puede recoger varios anillos en un tick.
## Sin animación de destello ni sonido (Fase 3).

const C = preload("res://engine/physics_constants.gd")


static func create(p_id: int, p_name: String, px: int, py: int) -> Ring:
	var r := Ring.new()
	r.id = p_id
	r.object_name = p_name
	r.kind = "ring"
	r.x = px
	r.y = py
	return r


## Touch_Rings para el jugador p. Devuelve cuántos anillos recogió. Se salta
## muerto o ahogándose (obj_control < 0: Obj01_Control no llega a la
## colisión). invulnerable_time >= $5A no existe todavía (Fase 3).
static func touch_rings(p: Player, rings: Array) -> int:
	if p.dead or p.drowning:
		return 0
	var left := p.pixel_x() - C.PLAYER_TOUCH_X_OFFSET
	var half := p.height_radius - C.PLAYER_TOUCH_Y_SHRINK
	var top := p.pixel_y() - half
	# Agachado: S2 mira mapping_frame $4D (último frame de Duck de Sonic);
	# aquí se aproxima con ducking (no hay animaciones todavía).
	if p.ducking:
		top += C.PLAYER_TOUCH_DUCK_TOP
		half = C.PLAYER_TOUCH_DUCK_HALF
	var w := C.PLAYER_TOUCH_WIDTH
	var h := half * 2
	var got := 0
	for r: Ring in rings:
		if not r.active:
			continue
		var dx := r.x - C.RING_TOUCH_OFFSET - left
		if dx < -C.RING_TOUCH_WIDTH or dx > w:
			continue
		var dy := r.y - C.RING_TOUCH_OFFSET - top
		if dy < -C.RING_TOUCH_WIDTH or dy > h:
			continue
		r.active = false
		p.rings += 1
		got += 1
	return got
