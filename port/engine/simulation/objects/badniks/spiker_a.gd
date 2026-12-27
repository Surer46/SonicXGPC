class_name SpikerA
extends Badnik
## Spiker A (A373; docs/eventos/peak-panic-objetos.md, A1 #1703-#1731, A2 #1841-#1869).
##
## - Con el jugador más cercano en +-170 x / +-130 y, persigue: x +-= 0,4 y
##   y +-= 0,6 px/tick (Y con banda muerta +-15) (#1705, #1707-#1710).
## - Mientras no ha disparado, lleva dos zonas de pinchos a +-18 px que dañan
##   aunque el jugador ataque (salvo invencible o boost) (#1711-#1713).
## - Con el jugador en +-170 x / +-30 y y sin haber disparado, suma C += 1;
##   C > 30 pasa a anim 1; C > 50 dispara una sola vez dos pinchos horizontales
##   a +-3 px/tick (sonido Shoot1, anim 2) (#1706, #1718-#1722).
## - Defecto 6 corregido: cada pincho se borra al salir de la vista por
##   cualquier lado (+40 px) sin tocar al otro.
## - Defecto 7 corregido: destruir SpikerA solo se destruye a sí mismo.


## Pincho horizontal disparado por Spiker A: +-3 px/tick, daña y se borra al
## salir de la vista por cualquier lado (#1704, #1714-#1717, #1723-#1726).
class Spike:
	extends BadnikProjectile

	func step(level: Node) -> void:
		super.step(level)
		if not active:
			return
		var lv := level as Level
		if lv == null or lv.camera == null:
			return
		var cam := lv.camera
		var sz := cam.screen_size()
		var left := cam.cam_x - C.SPIKER_A_SHOT_OFFSCREEN_MARGIN
		var right := cam.cam_x + sz.x + C.SPIKER_A_SHOT_OFFSCREEN_MARGIN
		var top := cam.view_y() - C.SPIKER_A_SHOT_OFFSCREEN_MARGIN
		var bottom := cam.view_y() + sz.y + C.SPIKER_A_SHOT_OFFSCREEN_MARGIN
		if x < left or x > right or y < top or y > bottom:
			active = false


var charge_count := 0
var fired := false
var anim_id := 0


static func create(p_id: int, p_name: String, px: int, py: int) -> SpikerA:
	var s := SpikerA.new()
	s.setup(p_id, p_name, px, py, C.SPIKER_A_TOUCH_HW, C.SPIKER_A_TOUCH_HH)
	return s


## Antes de disparar, tocar los pinchos laterales (+-18 px) daña incluso al
## rodar o saltar (salvo invencible o boost) (#1711-#1713).
func touch(p: Player, level: Node) -> bool:
	if not fired and not (p.invincible or p.is_boosting()) and _hits_side_spikes(p):
		PlayerHealth.touch_chk_hurt(p, x, level as Level)
		return false
	return super.touch(p, level)


func _hits_side_spikes(p: Player) -> bool:
	var box := TouchResponse.player_box(p)
	return TouchResponse.hits(box, x - C.SPIKER_A_SIDE_SPIKE_DX, y,
			C.SPIKER_A_SIDE_SPIKE_HW, C.SPIKER_A_SIDE_SPIKE_HH) \
		or TouchResponse.hits(box, x + C.SPIKER_A_SIDE_SPIKE_DX, y,
			C.SPIKER_A_SIDE_SPIKE_HW, C.SPIKER_A_SIDE_SPIKE_HH)


func _think(level: Node) -> void:
	var p := nearest_player(level)
	var in_act := in_range(p, C.SPIKER_A_RANGE_X, C.SPIKER_A_RANGE_Y)
	if not fired and in_range(p, C.SPIKER_A_RANGE_X, C.SPIKER_A_FIRE_RANGE_Y):
		charge_count += 1
	if in_act:
		if x < p.pixel_x():
			facing_left = false
			x_sub += C.SPIKER_A_SPEED_X
		elif x > p.pixel_x():
			facing_left = true
			x_sub -= C.SPIKER_A_SPEED_X
		if y < p.pixel_y() - C.SPIKER_A_DEADZONE_Y:
			y_sub += C.SPIKER_A_SPEED_Y
		elif y > p.pixel_y() + C.SPIKER_A_DEADZONE_Y:
			y_sub -= C.SPIKER_A_SPEED_Y
		_sync_pixels()
	if not fired:
		if charge_count > C.SPIKER_A_WARN_TICKS:
			anim_id = 1
		if charge_count > C.SPIKER_A_FIRE_TICKS:
			_fire(level)


func _fire(level: Node) -> void:
	fired = true
	anim_id = 2
	request_sound(level, ObjectSampleNames.SHOOT)
	if not facing_left:
		_spawn_spike(level, "spikeleftfireA", x - C.SPIKER_A_SHOT_BACK_DX, -C.SPIKER_A_SHOT_SPEED)
		_spawn_spike(level, "spikerightfireA", x + C.SPIKER_A_SHOT_FRONT_DX, C.SPIKER_A_SHOT_SPEED)
	else:
		_spawn_spike(level, "spikerightfireB", x - C.SPIKER_A_SHOT_FRONT_DX, -C.SPIKER_A_SHOT_SPEED)
		_spawn_spike(level, "spikeleftfireB", x + C.SPIKER_A_SHOT_BACK_DX, C.SPIKER_A_SHOT_SPEED)


func _spawn_spike(level: Node, p_name: String, px: int, p_xsp: int) -> void:
	var s := Spike.new()
	s.setup(p_name, px, y, p_xsp, 0, 0, C.SPIKER_A_SHOT_HW, C.SPIKER_A_SHOT_HH)
	s.destroy_on_hit = false
	s.source = self
	spawn(level, s)


func _reset_state() -> void:
	charge_count = 0
	fired = false
	anim_id = 0
