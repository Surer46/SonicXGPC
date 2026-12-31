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
##
## A171: la caja y las condiciones de Touch_Rings se comparten con los anillos
## atraídos por el escudo eléctrico (AttractedRing): can_collect, touches,
## collect y touch_list.

const C = preload("res://engine/physics_constants.gd")


static func create(p_id: int, p_name: String, px: int, py: int) -> Ring:
	var r := Ring.new()
	r.id = p_id
	r.object_name = p_name
	r.kind = "ring"
	r.x = px
	r.y = py
	return r


## Touch_Rings para el jugador p. Devuelve cuántos anillos recogió.
static func touch_rings(p: Player, rings: Array) -> int:
	return touch_list(p, rings)


## Touch_Rings usando un NearIndex ordenado por x (sin recorrer anillos lejanos).
## Mantiene el mismo orden de recogida que touch_list sobre la lista original.
static func touch_rings_indexed(p: Player, index: NearIndex) -> int:
	if not can_collect(p) or index == null or index.size() == 0:
		return 0
	var box := TouchResponse.player_box(p)
	var min_x := box.position.x - C.RING_TOUCH_OFFSET
	var max_x := box.end.x + C.RING_TOUCH_OFFSET
	var near := index.query(min_x, max_x)
	if near.is_empty():
		return 0
	var got := 0
	for o: LevelObject in near:
		if not o.active:
			continue
		if not touches(box, o.x, o.y):
			continue
		o.active = false
		collect(p)
		got += 1
	return got


## ¿Puede p recoger anillos? Touch_Rings se salta muerto, herido (Obj01_Hurt
## no llama a TouchResponse) o ahogándose (obj_control < 0: Obj01_Control no
## llega a la colisión), y con invulnerable_time >= $5A ("cmpi.b
## #$5A,invulnerable_time(a0) / bhs").
static func can_collect(p: Player) -> bool:
	if p.dead or p.hurt or p.drowning:
		return false
	return p.invulnerable_time < C.RING_INVULNERABLE_LIMIT


## Touch_Loop de Touch_Rings: choque de la caja del jugador con un anillo
## centrado en (px, py) (medio ancho y medio alto RING_TOUCH_OFFSET).
static func touches(box: Rect2i, px: int, py: int) -> bool:
	return TouchResponse.hits(box, px, py, C.RING_TOUCH_OFFSET, C.RING_TOUCH_OFFSET)


## Un anillo recogido: suma 1 y pide Sound_Ring.
static func collect(p: Player) -> void:
	p.rings += 1
	p.sound_requested.emit(SampleNames.RING)


## Recoge de una lista de objetos con active / x / y (los anillos del layout o
## los atraídos, A171). Devuelve cuántos. Igual que Touch_Rings, el primer
## jugador de level.players que toca un anillo se lo queda.
static func touch_list(p: Player, list: Array) -> int:
	if not can_collect(p):
		return 0
	var box := TouchResponse.player_box(p)
	var got := 0
	for o: LevelObject in list:
		if not o.active:
			continue
		if not touches(box, o.x, o.y):
			continue
		o.active = false
		collect(p)
		got += 1
	return got
