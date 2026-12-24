extends RefCounted
## Bloque A7: daño (HurtCharacter), muerte (KillCharacter, Obj01_Dead /
## _Gone), vidas, reaparición, aplastamiento, caída por abajo, anillos
## perdidos (Obj37) y dos jugadores.
##
## Todos los valores esperados están calculados a mano (cuentas en cada
## prueba y en la entrega A7); ninguno sale de llamar al motor.
##
## Mapa común: 128 x 64 celdas, suelo lleno en las filas 50..63 (superficie
## y = 800, mapa de 2048 x 1024). Con pantalla 320 x 224: Camera_Max_Y =
## 1024 - 224 = 800 y borde inferior del jugador 800 + 224 = 1024. De pie
## (radio 19) el jugador queda en y = 800 - 20 = 780, como en A5 (sensor en
## y + 19 = 799, justo encima de la superficie).

const H := preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")


static func _tall_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	return m


static func _lv(map: LevelCollisionMap, spikes := [], monitors := []) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(map)
	lv.set_objects([], [], [], spikes, monitors)
	return lv


## Jugador de pie y quieto en (x, 780).
static func _standing(lv: Level, x: int, src: InputSource = null) -> Player:
	var p := lv.add_player(src if src != null else ReplayInput.new(), x, 780)
	p.grounded = true
	p.ground_angle = 0
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	return p


static func _ticks(lv: Level, n: int) -> void:
	for i in n:
		lv.tick()


# --- HurtCharacter con anillos ---------------------------------------------------

## Golpe con 5 anillos desde la derecha (x objeto 210 > x jugador 200):
## y_vel = -$400 = -1024, x_vel = -$200 = -512 (Hurt_Reverse no niega),
## inertia 0, invulnerable_time = $78 = 120, 5 anillos perdidos con
## SpillRingData[0] = (-$C4, -$3EC) = (-196, -1004) y [4] = (-$350, -$238) =
## (-848, -568); Ring_spill_anim_counter = $FF = 255.
##
## Obj01_Hurt: mueve con la velocidad vieja y suma $30 = 48. Tras n ticks
## y_sub = 780 * 256 - 1024 n + 24 n (n - 1):
##   n = 43: -44032 + 43344 = -688  -> y 777 (sensor 796: en el aire)
##   n = 44: -45056 + 45408 = +352  -> y 781 (sensor 800: distancia -1, aterriza
##     en 780)
## Aterriza en el tick 44 (y_vel 1040 > |x_vel| 512: cuadrante de suelo);
## x = 200 - 2 * 44 = 112. Al aterrizar: velocidades 0, sale de herido e
## invulnerable_time vuelve a 120; desde el tick 45 baja 1 por tick: 1 tras el
## tick 163 y 0 tras el 164.
func test_golpe_con_anillos() -> Variant:
	var lv := _lv(_tall_map())
	var p := _standing(lv, 200)
	p.rings = 5
	PlayerHealth.hurt(p, 210, lv)
	var r := [p.hurt, p.grounded, p.xsp, p.ysp, p.gsp, p.invulnerable_time, p.rings,
		lv.lost_rings.size(), lv.lost_ring_timer]
	var r0: LostRing = lv.lost_rings[0]
	var r4: LostRing = lv.lost_rings[4]
	r.append_array([r0.xsp, r0.ysp, r4.xsp, r4.ysp, r0.x, r0.y])
	if r != [true, false, -512, -1024, 0, 120, 0, 5, 255, -196, -1004, -848, -568, 200, 780]:
		lv.free()
		return "al golpe: %s" % str(r)
	_ticks(lv, 43)
	var t43 := [p.hurt, p.pixel_y(), p.invulnerable_time]
	lv.tick()
	var t44 := [p.hurt, p.grounded, p.pixel_x(), p.pixel_y(), p.xsp, p.ysp, p.invulnerable_time]
	_ticks(lv, 119)
	var t163 := p.invulnerable_time
	lv.tick()
	var t164 := p.invulnerable_time
	lv.free()
	if t43 != [true, 777, 120]:
		return "tick 43: %s" % str(t43)
	if t44 != [false, true, 112, 780, 0, 0, 120]:
		return "tick 44 (aterriza): %s" % str(t44)
	if [t163, t164] != [1, 0]:
		return "invulnerable tras 163 / 164: %s" % str([t163, t164])
	return true


## Golpe desde la izquierda (x objeto 190 <= x jugador 200): Hurt_Reverse
## niega x_vel -> +512. 40 anillos: salen 32 (Obj37 tope) y quedan 0;
## el último es SpillRingData[31] = ($62, $1F6) = (98, 502).
func test_golpe_40_anillos_desde_izquierda() -> Variant:
	var lv := _lv(_tall_map())
	var p := _standing(lv, 200)
	p.rings = 40
	PlayerHealth.hurt(p, 190, lv)
	var last: LostRing = lv.lost_rings[lv.lost_rings.size() - 1]
	var r := [p.xsp, p.ysp, p.rings, lv.lost_rings.size(), last.xsp, last.ysp, last.index]
	lv.free()
	if r != [512, -1024, 0, 32, 98, 502, 31]:
		return "40 anillos: %s" % str(r)
	return true


## Invulnerable (invulnerable_time != 0), invencible o ya herido:
## Touch_ChkHurt2 no hace nada (devuelve false, anillos y velocidades igual).
func test_golpe_durante_invulnerabilidad() -> Variant:
	var lv := _lv(_tall_map())
	var p := _standing(lv, 200)
	p.rings = 7
	p.invulnerable_time = 30
	var a := PlayerHealth.touch_chk_hurt2(p, 210, lv)
	var ra := [a, p.hurt, p.rings, p.xsp, p.ysp, lv.lost_rings.size()]
	p.invulnerable_time = 0
	p.invincible = true
	var b := PlayerHealth.touch_chk_hurt2(p, 210, lv)
	p.invincible = false
	var c := PlayerHealth.touch_chk_hurt2(p, 210, lv)   # este sí cuenta
	var d := PlayerHealth.touch_chk_hurt2(p, 210, lv)   # ya herido
	var r := [b, c, d, p.rings, lv.lost_rings.size()]
	lv.free()
	if ra != [false, false, 7, 0, 0, 0]:
		return "invulnerable: %s" % str(ra)
	if r != [false, true, false, 0, 7]:
		return "invencible / golpe / herido: %s" % str(r)
	return true


# --- Muerte, vidas y reaparición --------------------------------------------------

## Sin anillos ni escudo: KillCharacter. y_vel = -$700 = -1792, x_vel 0.
## Obj01_Dead: primero CheckGameOver (A275: y > borde inferior de la vista
## quieta + $20; la vista está en Y 780 - 96 = 684, borde 908, límite 940),
## luego mueve y suma $38 = 56. Tras n ticks
## y_sub = 780 * 256 - 1792 n + 28 n (n - 1):
##   n = 82: -146944 + 185976 = 39032 -> 238712 / 256 = y 932 (no pasa)
##   n = 83: -148736 + 190568 = 41832 -> 241512 / 256 = y 943
## El tick 84 ve y = 943 > 940: fuera de pantalla (Obj01_Gone), vidas
## 3 -> 2, restart_countdown 60. Baja 1 por tick desde el 85: 1 tras el 143 y
## 0 en el 144, donde el nivel lo hace reaparecer en start_position con 0
## anillos y las vidas que le quedan.
func test_muerte_sin_anillos_y_reaparicion() -> Variant:
	var lv := _lv(_tall_map())
	lv.start_position = Vector2i(300, 780)
	var p := _standing(lv, 200)
	var pre := [p.level_bottom, p.lives]
	PlayerHealth.hurt(p, 210, lv)
	var r0 := [p.dead, p.hurt, p.ysp, p.xsp, lv.lost_rings.size()]
	_ticks(lv, 83)
	var t83 := [p.gone, p.lives, p.pixel_y()]
	lv.tick()
	var t84 := [p.gone, p.lives, p.restart_countdown]
	_ticks(lv, 59)
	var t143 := [p.gone, p.restart_countdown]
	lv.tick()
	var t144 := [p.dead, p.gone, p.pixel_x(), p.pixel_y(), p.grounded, p.lives, p.rings]
	lv.free()
	if pre != [1024, 3]:
		return "borde inferior / vidas: %s" % str(pre)
	if r0 != [true, false, -1792, 0, 0]:
		return "al morir: %s" % str(r0)
	if t83 != [false, 3, 943]:
		return "tick 83: %s" % str(t83)
	if t84 != [true, 2, 60]:
		return "tick 84 (fuera de pantalla): %s" % str(t84)
	if t143 != [true, 1]:
		return "tick 143: %s" % str(t143)
	if t144 != [false, false, 300, 780, true, 2, 0]:
		return "tick 144 (reaparece): %s" % str(t144)
	return true


## Última vida: CheckGameOver deja 0 vidas y game over; no reaparece.
func test_game_over() -> Variant:
	var lv := _lv(_tall_map())
	lv.start_position = Vector2i(300, 780)
	var p := _standing(lv, 200)
	p.lives = 1
	PlayerHealth.kill(p)
	_ticks(lv, 200)
	var r := [p.dead, p.gone, p.game_over, p.lives, p.restart_countdown]
	lv.free()
	if r != [true, true, true, 0, 0]:
		return "game over: %s" % str(r)
	return true


## Aplastamiento: monitor cayendo (y 700, y_vel 0, +$38) sobre un jugador
## de pie en (200, 780). Monitor tras n ticks: y = 700 + 28 n (n - 1) / 256.
## SolidObject: h = $F + 19 = 34, dy = 780 - y + 4 + 34 = 818 - y.
##   n = 22: y = 700 + 12936 / 256 = 750 -> dy 68 >= 68: sin choque.
##   n = 23: y = 700 + 14168 / 256 = 755 -> dy 63 > 34: abajo, dy' = 63 - 72
##     = -9 -> dist_y 9 < dist_x 26: SolidObject_Squash con y_vel 0, en suelo
##     y |d0| = 26 >= $10 -> KillCharacter en el tick 23.
func test_aplastado() -> Variant:
	var m := Monitor.create(1, "Monitor_1up", 200, 700, "1up")
	m.falling = true
	var lv := _lv(_tall_map(), [], [m])
	var p := _standing(lv, 200)
	_ticks(lv, 22)
	var t22 := [p.dead, m.y]
	lv.tick()
	var t23 := [p.dead, m.y, p.ysp]
	lv.free()
	if t22 != [false, 750]:
		return "tick 22: %s" % str(t22)
	if t23 != [true, 755, -1792]:
		return "tick 23 (aplastado): %s" % str(t23)
	return true


## Caída por abajo: mapa vacío, jugador en el aire en (200, 1000), y_vel 0.
## Sonic_LevelBound va antes de mover: el tick k ve y = 1000 + 28 (k - 1)
## (k - 2) / 256. Tick 16: 1000 + 5880 / 256 = 1022; tick 17: 1000 + 6720 /
## 256 = 1026 > 1024 -> KillCharacter en el tick 17.
func test_caida_por_abajo() -> Variant:
	var lv := _lv(LevelCollisionMap.create(128, 64))
	var p := lv.add_player(ReplayInput.new(), 200, 1000)
	p.grounded = false
	p.jumping = false
	p.xsp = 0
	p.ysp = 0
	_ticks(lv, 16)
	var t16 := p.dead
	lv.tick()
	var t17 := [p.dead, p.fell_out]
	lv.free()
	if t16 or t17 != [true, true]:
		return "caída: tick 16 %s, tick 17 %s" % [str(t16), str(t17)]
	return true


# --- Anillos perdidos -------------------------------------------------------------

## Ring_spill_anim_counter = 255 al derramar y baja 1 al final de cada tick;
## Obj37 se borra cuando lo ve en 0: el tick k lo ve en 256 - k -> siguen los
## 5 tras el tick 255 y desaparecen en el 256. Derrame en x = 1024: el más
## rápido en x (índice 4, 848 / 256 = 3.3 px por tick) llega a x 179 en 255
## ticks, lejos del jugador en x = 100 y dentro del mapa.
func test_anillos_perdidos_desaparecen() -> Variant:
	var lv := _lv(_tall_map())
	_standing(lv, 100)
	lv.spill_rings(1024, 780, 5)
	_ticks(lv, 255)
	var t255 := lv.lost_rings.size()
	lv.tick()
	var t256 := lv.lost_rings.size()
	lv.free()
	if [t255, t256] != [5, 0]:
		return "anillos tras 255 / 256: %s" % str([t255, t256])
	return true


## Dos jugadores en (200, 780). El 1 (5 anillos) recibe el golpe;
## el 2 (20 anillos, invulnerable_time 0 < 90) recoge un anillo por tick
## (solo el primer toque del frame cuenta). Caja del 2: x [192, 208),
## y [764, 796); anillo de medio lado 6: choca con x en [186, 214] y y en
## [758, 802].
##   tick 1: anillo 0 sin mover (200, 780).
##   tick 2: anillo 1 tras 1 paso: (200 + 196/256, 780 - 1004/256) = (200, 776).
##   tick 3: anillo 2 tras 2 pasos: x 51200 - 1136 -> 195; y 199680 - 848 -
##     824 -> 773.
##   tick 4: anillo 3 tras 3: x 51200 + 1704 -> 206; y 199680 - 2472 -> 770.
##   tick 5: anillo 4 tras 4: x 51200 - 3392 -> 186; y 199680 - 2128 -> 771.
## Anillos del 2 por tick: 21..25; el 1 sigue en 0 y vidas de cada uno, 3.
func test_dos_jugadores_anillos_propios() -> Variant:
	var lv := _lv(_tall_map())
	var p1 := _standing(lv, 200)
	var p2 := _standing(lv, 200)
	p1.rings = 5
	p2.rings = 20
	PlayerHealth.hurt(p1, 210, lv)
	var got := []
	for i in 5:
		lv.tick()
		got.append(p2.rings)
	var r := [p1.rings, p1.lives, p2.lives, p2.hurt, lv.lost_rings.size()]
	lv.free()
	if got != [21, 22, 23, 24, 25]:
		return "anillos del jugador 2 por tick: %s" % str(got)
	if r != [0, 3, 3, false, 0]:
		return "estado final: %s" % str(r)
	return true


## Recién golpeado (invulnerable_time >= 90) no recoge anillos perdidos.
func test_recien_golpeado_no_recoge() -> Variant:
	var lv := _lv(_tall_map())
	var p := _standing(lv, 200)
	p.invulnerable_time = 100
	lv.spill_rings(200, 780, 1)
	lv.tick()
	var r := [p.rings, lv.lost_rings.size()]
	lv.free()
	if r != [0, 1]:
		return "recién golpeado: %s" % str(r)
	return true
