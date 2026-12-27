class_name SpikerB
extends Badnik
## Spiker B (A373; docs/eventos/peak-panic-objetos.md, A1 #1734-#1754, A2 #1872-#1892).
##
## - Quieto hasta activarse con el jugador más cercano en +-170 x / +-130 y;
##   elige lado según el jugador (izquierda si X > jugador, derecha si X <= jugador)
##   (#1736-#1738).
## - Vuela x -/+ 1, y -= 0,25 px/tick (#1739-#1740).
## - A menos de +-50 px en X del jugador pasa a anim 1 y cuenta C; con C > 30
##   suelta su proyectil (sonido Shoot1, anim 2) (#1741-#1744).
## - Proyectil: y += 3 (y += 2 bajo el agua), daña y se borra 100 px bajo la
##   vista (#1745-#1746, #1752-#1753).
## - Se borra al pasar 100 px por encima de la vista (#1754).
## - Solo tras soltar el proyectil se le puede golpear desde abajo con Tails
##   (#1747).
## - Defecto 8 corregido: no activa ni destruye a SpikerA.


## Proyectil vertical de Spiker B (Active 85 / Active 86): y += 3 en aire o +2
## bajo el agua, daña y se borra 100 px bajo la vista (#1745-#1746, #1752-#1753).
class Spike:
	extends BadnikProjectile

	func step(level: Node) -> void:
		var lv := level as Level
		var underwater := lv != null and lv.water_level != null and y >= lv.water_level.level_y
		ysp = C.SPIKER_B_SHOT_WATER_YSP if underwater else C.SPIKER_B_SHOT_AIR_YSP
		super.step(level)
		if not active:
			return
		if lv != null and lv.camera != null:
			var bottom := lv.camera.view_y() + lv.camera.screen_size().y + C.SPIKER_B_OFFSCREEN_MARGIN
			if y >= bottom:
				active = false


var active_dir := 0
var countdown_started := false
var drop_count := 0
var dropped := false
var anim_id := 0


static func create(p_id: int, p_name: String, px: int, py: int) -> SpikerB:
	var s := SpikerB.new()
	s.setup(p_id, p_name, px, py, C.SPIKER_B_TOUCH_HW, C.SPIKER_B_TOUCH_HH)
	return s


## #1747: solo tras soltar el proyectil el ataque desde abajo (Tails) lo destruye.
func attacked_by(p: Player) -> bool:
	if player_attacks(p):
		return true
	return dropped and p.character.hits_from_below(p, Vector2i(x, y))


func _think(level: Node) -> void:
	var p := nearest_player(level)
	if active_dir == 0:
		if not in_range(p, C.SPIKER_B_RANGE_X, C.SPIKER_B_RANGE_Y):
			return
		if x > p.pixel_x():
			active_dir = -1
			facing_left = true
		else:
			active_dir = 1
			facing_left = false

	x_sub += active_dir * C.SPIKER_B_SPEED_X
	y_sub -= C.SPIKER_B_SPEED_Y
	_sync_pixels()

	if not countdown_started and p != null and absi(x - p.pixel_x()) < C.SPIKER_B_DROP_RANGE_X:
		countdown_started = true
		anim_id = 1
	if countdown_started:
		drop_count += 1
	if not dropped and drop_count > C.SPIKER_B_DROP_TICKS:
		_drop(level)

	var lv := level as Level
	if lv != null and lv.camera != null:
		var top := lv.camera.view_y() - C.SPIKER_B_OFFSCREEN_MARGIN
		if y <= top:
			destroy()


func _drop(level: Node) -> void:
	dropped = true
	anim_id = 2
	request_sound(level, ObjectSampleNames.SHOOT)
	var s := Spike.new()
	s.setup("spiker_b_projectile", x, y + C.SPIKER_B_SHOT_OFFSET_Y, 0,
		C.SPIKER_B_SHOT_AIR_YSP, 0, C.SPIKER_B_SHOT_HW, C.SPIKER_B_SHOT_HH)
	s.destroy_on_hit = false
	s.source = self
	spawn(level, s)


func _reset_state() -> void:
	active_dir = 0
	countdown_started = false
	drop_count = 0
	dropped = false
	anim_id = 0
