class_name LevelRings
extends RefCounted
## Anillos sueltos de un nivel: los perdidos al recibir daño (LostRing, A7) y
## los atraídos por el escudo eléctrico (AttractedRing, A171). Cada Level tiene
## el suyo y lo avanza desde su tick.

const C = preload("res://engine/physics_constants.gd")

## Anillos perdidos activos (LostRing, A7) y Ring_spill_anim_counter: lo
## pone en $FF cada derrame y baja 1 por tick tras los objetos; con 0 los
## anillos perdidos se borran. Uno por nivel, compartido por los jugadores.
var lost_rings: Array = []
var lost_ring_timer := 0
## A171: anillos atraídos por el escudo eléctrico (AttractedRing). Se vacían al
## reaparecer o al recargar el nivel.
var attracted_rings: Array = []
## A171: anillos perdidos que salieron de un anillo atraído, para retirarlos al
## reaparecer (su anillo del layout vuelve a estar activo).
var _magnet_lost_rings: Array = []


## Borra todo (al descargar el nivel).
func clear() -> void:
	lost_rings = []
	lost_ring_timer = 0
	clear_attracted()


## Borra los atraídos sin tocar los perdidos (objetos asignados de nuevo).
func clear_attracted() -> void:
	attracted_rings = []
	_magnet_lost_rings = []


## A171: al reaparecer se vacían los atraídos y se retiran los anillos perdidos
## que salieron de un anillo atraído, para no duplicar el del layout.
func reset_on_respawn() -> void:
	for lr: LostRing in _magnet_lost_rings:
		lost_rings.erase(lr)
	clear_attracted()


## HurtCharacter -> Obj37: count anillos perdidos en (px, py), con las
## velocidades de SpillRingData. Ring_spill_anim_counter = $FF.
func spill(level: Level, px: int, py: int, count: int) -> void:
	for i in count:
		lost_rings.append(LostRing.create(px, py, i))
	lost_ring_timer = C.LOST_RING_LIFE
	level.sound_requested.emit(SampleNames.LOSE_RINGS)


## Obj37_Main de cada anillo perdido y luego ChangeRingFrame
## ("subq.b #1,(Ring_spill_anim_counter)").
func step_lost(level: Level) -> void:
	var bottom := level.camera.max_y + level.camera.screen_size().y
	for r: LostRing in lost_rings:
		r.step_ring(level.collision_map, LevelCollisionMap.Layer.A, level.tick_count,
			lost_ring_timer, bottom)
	lost_rings = lost_rings.filter(func(r: LostRing) -> bool: return r.active)
	if not _magnet_lost_rings.is_empty():
		_magnet_lost_rings = _magnet_lost_rings.filter(func(r: LostRing) -> bool: return r.active)
	if lost_ring_timer > 0:
		lost_ring_timer -= 1


## A171: con el escudo eléctrico, los anillos activos a RING_MAGNET_RANGE px o
## menos del centro del jugador (en X y en Y) pasan a AttractedRing. El Ring
## se desactiva pero no se mueve: su x, y siguen siendo los del layout.
func attract(level: Level, p: Player) -> void:
	if p.dead or p.super_form.active or p.shield != PlayerHealth.SHIELD_LIGHTNING:
		return
	var px := p.pixel_x()
	var py := p.pixel_y()
	for r: Ring in level.rings:
		if not r.active:
			continue
		if absi(r.x - px) > C.RING_MAGNET_RANGE or absi(r.y - py) > C.RING_MAGNET_RANGE:
			continue
		r.active = false
		attracted_rings.append(AttractedRing.create(r.x, r.y, p))


## A171: avanza los anillos atraídos, los recoge (misma caja y condiciones que
## Ring.touch_rings) y suelta como LostRing los que ya no tienen imán.
func step_attracted(level: Level) -> void:
	if attracted_rings.is_empty():
		return
	var keep: Array = []
	for a: AttractedRing in attracted_rings:
		var p := a.player
		if not is_instance_valid(p) or not level.players.has(p) or p.dead or p.super_form.active \
				or p.shield != PlayerHealth.SHIELD_LIGHTNING:
			_drop_attracted(a)
			continue
		a.step_ring()
		keep.append(a)
	attracted_rings = keep
	for p in level.players:
		Ring.touch_list(p, attracted_rings)
	attracted_rings = attracted_rings.filter(func(a: AttractedRing) -> bool: return a.active)


## A171: suelta un anillo atraído como LostRing, en el mismo sitio y con la
## misma velocidad. Si no había derrame en curso, arranca su contador de vida.
func _drop_attracted(a: AttractedRing) -> void:
	var lr := LostRing.create(a.x, a.y, lost_rings.size() & C.LOST_RING_FLOOR_MASK)
	lr.x_sub = a.x_sub
	lr.y_sub = a.y_sub
	lr.xsp = a.xsp
	lr.ysp = a.ysp
	lost_rings.append(lr)
	_magnet_lost_rings.append(lr)
	if lost_ring_timer == 0:
		lost_ring_timer = C.LOST_RING_LIFE
