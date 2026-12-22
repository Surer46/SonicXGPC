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
## Sin animación de destello (Fase 3). A143: cada anillo recogido pide
## Sound_Ring por la señal del jugador que lo recoge (Level la reenvía a su
## sound_requested); touch_rings no recibe el nivel.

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
## muerto, herido (Obj01_Hurt no llama a TouchResponse) o ahogándose
## (obj_control < 0: Obj01_Control no llega a la colisión), y con
## invulnerable_time >= $5A ("cmpi.b #$5A,invulnerable_time(a0) / bhs").
static func touch_rings(p: Player, rings: Array) -> int:
	if p.dead or p.hurt or p.drowning:
		return 0
	if p.invulnerable_time >= C.RING_INVULNERABLE_LIMIT:
		return 0
	var box := TouchResponse.player_box(p)
	var got := 0
	for r: Ring in rings:
		if not r.active:
			continue
		if not TouchResponse.hits(box, r.x, r.y, C.RING_TOUCH_OFFSET, C.RING_TOUCH_OFFSET):
			continue
		r.active = false
		p.rings += 1
		p.sound_requested.emit(SampleNames.RING)
		got += 1
	return got
