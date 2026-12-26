class_name TouchResponse
extends RefCounted
## TouchResponse de Sonic 2 para los objetos con collision_flags (bloque A7):
## monitores (Touch_Monitor) y anillos perdidos (clase $40, Touch_ChkValue).
## A9: badniks (Touch_Enemy, ver Badnik.touch) y sus proyectiles (Touch_Hurt),
## entre los monitores y los anillos perdidos.
## Los anillos del layout van por Touch_Rings (Ring.touch_rings), que S2
## llama al principio de TouchResponse.
##
## - Caja del jugador: la del original (PLAYER_TOUCH_*); con los monitores, la
##   de Sonic 2 (MONITOR_PLAYER_*). Agachado, como en Touch_Rings.
## - Choque con un objeto de medio ancho hw: d0 = xo - hw - izquierda; hay
##   choque si -2 * hw <= d0 <= ancho (igual en y).
## - Solo el PRIMER objeto que choca cuenta en el frame (Touch_Loop termina
##   ahí), aunque no haga nada (un monitor tocado sin rodar).
## - No corre herido, muerto ni ahogándose (Obj01_Hurt / _Dead no la llaman;
##   obj_control < 0 la salta).
##
## Orden de los objetos: S2 recorre la RAM de objetos por slot; aquí primero
## los monitores (por id del layout) y luego los anillos perdidos (por orden
## de derrame). Diferencia anotada en la entrega A7.

const C = preload("res://engine/physics_constants.gd")


## Caja de contacto del jugador: Rect2i(izquierda, arriba, ancho, alto).
static func player_box(p: Player, half_width := C.PLAYER_TOUCH_X_OFFSET,
		y_shrink := C.PLAYER_TOUCH_Y_SHRINK) -> Rect2i:
	var left := p.pixel_x() - half_width
	var half := p.height_radius - y_shrink
	var top := p.pixel_y() - half
	# Agachado: S2 mira mapping_frame $4D (último frame de Duck de Sonic);
	# aquí se aproxima con ducking (no hay animaciones todavía).
	if p.ducking:
		top = p.pixel_y() - p.height_radius + C.MONITOR_PLAYER_Y_SHRINK + C.PLAYER_TOUCH_DUCK_TOP
		half = C.PLAYER_TOUCH_DUCK_HALF
	return Rect2i(left, top, half_width * 2, half * 2)


## Prueba de choque de Touch_Loop entre la caja del jugador y un objeto con
## centro (ox, oy) y medio ancho / medio alto hw / hh.
static func hits(box: Rect2i, ox: int, oy: int, hw: int, hh: int) -> bool:
	var dx := ox - hw - box.position.x
	if dx < -hw * 2 or dx > box.size.x:
		return false
	var dy := oy - hh - box.position.y
	return dy >= -hh * 2 and dy <= box.size.y


## TouchResponse del jugador p (después de Touch_Rings). Devuelve el objeto
## tocado o null.
static func run(p: Player, monitors: Array, lost_rings: Array, badniks: Array = [],
		projectiles: Array = [], level: Node = null) -> LevelObject:
	if p.dead or p.hurt or p.drowning:
		return null
	var monitor_box := player_box(p, C.MONITOR_PLAYER_HALF_WIDTH, C.MONITOR_PLAYER_Y_SHRINK)
	for m: Monitor in monitors:
		if not m.touchable():
			continue
		if hits(monitor_box, m.x, m.y, C.MONITOR_TOUCH_HALF, C.MONITOR_TOUCH_HALF):
			m.touch(p)
			return m
	var box := player_box(p)
	# A9: Touch_Enemy (badniks) y Touch_Hurt (proyectiles).
	for b: Badnik in badniks:
		if not b.touchable():
			continue
		if hits(box, b.x, b.y, b.touch_hw, b.touch_hh):
			b.touch(p, level)
			return b
	for s: BadnikProjectile in projectiles:
		if not s.touchable():
			continue
		if hits(box, s.x, s.y, s.half_w, s.half_h):
			s.touch(p, level)
			return s
	for r: LostRing in lost_rings:
		if not r.active:
			continue
		if hits(box, r.x, r.y, C.LOST_RING_TOUCH_HALF, C.LOST_RING_TOUCH_HALF):
			# Touch_ChkValue: "cmpi.w #90,invulnerable_time(a0) / bhs" (no
			# recoge recién golpeado, pero el toque cuenta igual).
			if p.invulnerable_time < C.TOUCH_INVULNERABLE_LIMIT:
				r.active = false
				p.rings += 1
				if level is Level:
					(level as Level).sound_requested.emit(SampleNames.RING)
					(level as Level).lost_ring_collected.emit(r.x, r.y)
			return r
	return null
