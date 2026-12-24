extends RefCounted
## Bloque A7: pinchos en cuatro direcciones (Obj36), monitores (Obj26 / Obj2E)
## y sus efectos, dos jugadores con el mismo monitor, MarkObjGone y la carga
## real de pinchos y monitores de Final Fall 1.
##
## Todos los valores esperados están calculados a mano (cuentas en cada
## prueba y en la entrega A7); ninguno sale de llamar al motor.
##
## Mapa común (el mismo de test_a7_dano): 128 x 64 celdas, superficie y = 800.
## De pie (radio 19) el jugador queda en y = 780; rodando (radio 14), en 785.
## Un monitor (y_radius $F) apoyado en el suelo queda en y = 800 - 16 = 784.
## En el aire, cada tick: mueve con la velocidad vieja y luego suma $38 = 56;
## soltado con y_vel 0, tras m ticks y = y0 + floor(28 m (m - 1) / 256).
##
## Pinchos (subtipo 0): d1 = $10 + $B = 27, d2 = $10, d3 = $11. Los jugadores
## pinchados llevan 5 anillos: sin anillos el golpe mata (y_vel -$700).
## Monitor: d1 = $1A = 26, d2 = $F, d3 = $10; TouchResponse de medio lado 16.
## Caja del jugador: x [px - 8, px + 8), y [py - (r - 3), py + (r - 3)).

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const LAYOUT := "res://assets/final_fall/layout/act1.json"
const FF1 := "res://assets/final_fall/collision/act1.json"
const WATER := "res://assets/water/water.json"


static func _tall_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	return m


static func _lv(spikes := [], monitors := []) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(_tall_map())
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


## Jugador en el aire en (x, y) con y_vel ysp. Con roll: hecho bola y saltando
## (radios 7 / 14), como tras un salto.
static func _air(lv: Level, x: int, y: int, ysp: int, roll: bool) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, y)
	p.grounded = false
	p.xsp = 0
	p.ysp = ysp
	p.gsp = 0
	p.rolling = roll
	p.jumping = roll
	if roll:
		p.width_radius = 7
		p.height_radius = 14
	return p


static func _ticks(lv: Level, n: int) -> void:
	for i in n:
		lv.tick()


# --- Pinchos ------------------------------------------------------------------

## Pinchos hacia arriba en (200, 784), jugador soltado desde (200, 700) con 5
## anillos. SolidObject: h = $10 + 19 = 35, dy = py - 784 + 4 + 35 = py - 745.
##   m = 20: y = 700 + 10640 / 256 = 741 -> dy -4: sin choque.
##   m = 21: y = 700 + 11760 / 256 = 745 -> dy 0: d0 = 27, dist_x 27 > 0 ->
##     arriba y aterriza (0 <= dy < $10): de pie -> Touch_ChkHurt2 en el tick 21.
## HurtCharacter: x jugador 200 >= x pinchos 200 -> x_vel +$200 = 512;
## y_vel -$400 = -1024; 5 anillos perdidos.
func test_pinchos_arriba_al_caer() -> Variant:
	var s := Spikes.create(1, "Hazard_Spikes_Up 3", 200, 784, "up")
	var lv := _lv([s])
	var p := _air(lv, 200, 700, 0, false)
	p.rings = 5
	_ticks(lv, 20)
	var t20 := [p.hurt, p.pixel_y()]
	lv.tick()
	var t21 := [p.hurt, p.xsp, p.ysp, p.rings, lv.lost_rings.size()]
	lv.free()
	if t20 != [false, 741]:
		return "tick 20: %s" % str(t20)
	if t21 != [true, 512, -1024, 0, 5]:
		return "tick 21 (pinchado): %s" % str(t21)
	return true


## Caminar contra el costado de unos pinchos hacia arriba solo empuja.
## Jugador de pie en (150, 780) con derecha: x = 150 + floor(6 n (n + 1) / 256)
## (acel. 12). dy = 780 - 745 = 35 = h -> dist_y 35, rama de lado. d0 = px -
## 200 + 27 = px - 173: en el tick 31 x = 150 + 5952 / 256 = 173 (d0 0, borde)
## y después SolidObject_StopCharacter lo devuelve a 173. Nunca hay daño.
func test_pinchos_arriba_de_lado_no_dan() -> Variant:
	var s := Spikes.create(1, "Hazard_Spikes_Up 3", 200, 784, "up")
	var lv := _lv([s])
	var p := _standing(lv, 150, H.hold(true, false, 60))
	p.rings = 5
	_ticks(lv, 60)
	var r := [p.pixel_x(), p.hurt, p.rings, p.grounded]
	lv.free()
	if r != [173, false, 5, true]:
		return "contra el costado: %s" % str(r)
	return true


## Pinchos hacia la derecha en (200, 784); jugador desde (150, 780) con
## derecha. Tick 30: 150 * 256 + 6 * 30 * 31 = 38400 + 5580 = 43980 -> 171,
## d0 = -2: fuera.
## Tick 31: 38400 + 5952 = 44352 -> 173, d0 = 0 -> SolidObject_AtEdge, bit de
## toque de lado -> daño en el tick 31. 173 < 200 -> x_vel -$200 = -512.
## (Como en S2, el lado de atrás de los pinchos también hace daño.)
func test_pinchos_derecha_por_detras() -> Variant:
	var s := Spikes.create(1, "Hazard_Spikes_Up 4", 200, 784, "right")
	var lv := _lv([s])
	var p := _standing(lv, 150, H.hold(true, false, 60))
	p.rings = 5
	_ticks(lv, 30)
	var t30 := [p.hurt, p.pixel_x()]
	lv.tick()
	var t31 := [p.hurt, p.xsp, p.ysp]
	lv.free()
	if t30 != [false, 171]:
		return "tick 30: %s" % str(t30)
	if t31 != [true, -512, -1024]:
		return "tick 31 (pinchado): %s" % str(t31)
	return true


## Pinchos hacia la izquierda en (200, 784); jugador desde (250, 780) con
## izquierda: x_sub = 64000 - 6 n (n + 1).
##   tick 30: 64000 - 5580 = 58420 -> 228, d0 = 228 - 173 = 55 > 54: fuera.
##   tick 31: 64000 - 5952 = 58048 -> 226, d0 = 53 > 27 -> lado derecho,
##     d0 = 53 - 54 = -1 -> empujado a 227 y daño. 227 >= 200 -> x_vel +512.
func test_pinchos_izquierda_de_frente() -> Variant:
	var s := Spikes.create(1, "Hazard_Spikes_Up 6", 200, 784, "left")
	var lv := _lv([s])
	var p := _standing(lv, 250, H.hold(false, true, 60))
	p.rings = 5
	_ticks(lv, 30)
	var t30 := [p.hurt, p.pixel_x()]
	lv.tick()
	var t31 := [p.hurt, p.xsp, p.ysp]
	lv.free()
	if t30 != [false, 228]:
		return "tick 30: %s" % str(t30)
	if t31 != [true, 512, -1024]:
		return "tick 31 (pinchado): %s" % str(t31)
	return true


## Pinchos hacia abajo en (200, 700); jugador en el aire en (200, 760), y_vel
## -$400, sin saltar. y_sub = 194560 - 1024 m + 28 m (m - 1):
##   m = 9: 194560 - 7200 = 187360 -> 731; dy = 731 - 661 = 70 >= d4 70: nada.
##   m = 10: 194560 - 7720 = 186840 -> 729; dy = 68 > h 35 -> dy' = 68 - 4 -
##     70 = -6, dist_y 6 < dist_x 27 -> abajo (BOTTOM) -> daño en el tick 10.
## 200 >= 200 -> x_vel +512.
func test_pinchos_abajo_desde_debajo() -> Variant:
	var s := Spikes.create(1, "Hazard_Spikes_Up 5", 200, 700, "down")
	var lv := _lv([s])
	var p := _air(lv, 200, 760, -1024, false)
	p.rings = 5
	_ticks(lv, 9)
	var t9 := [p.hurt, p.pixel_y()]
	lv.tick()
	var t10 := [p.hurt, p.xsp, p.ysp]
	lv.free()
	if t9 != [false, 731]:
		return "tick 9: %s" % str(t9)
	if t10 != [true, 512, -1024]:
		return "tick 10 (pinchado): %s" % str(t10)
	return true


# --- Monitores ----------------------------------------------------------------

## Monitor "10rings" en (200, 784); jugador hecho bola soltado desde (200,
## 700). Rodando no choca con el sólido. TouchResponse: caja y [py - 11,
## py + 11); dy = 784 - 16 - (py - 11) = 779 - py; hay toque con dy <= 22 ->
## py >= 757.
##   tick 23: y = 700 + 14168 / 256 = 755: no.
##   tick 24: y = 700 + 15456 / 256 = 760: toque, y_vel 56 * 24 = 1344 >= 0 y
##     rodando -> y_vel -1344, se rompe en el step del monitor del tick 24.
## Icono: y_vel -$300 + $18 por tick; el tick 24 + 32 = 56 la ve en 0 y da
## 10 anillos (0 en el 55).
func test_monitor_roto_desde_arriba() -> Variant:
	var m := Monitor.create(1, "Monitor_10Rings", 200, 784, "10rings")
	var lv := _lv([], [m])
	var p := _air(lv, 200, 700, 0, true)
	_ticks(lv, 23)
	var t23 := [m.broken, p.pixel_y()]
	lv.tick()
	var t24 := [m.broken, p.ysp, p.pixel_y(), m.breaker == p]
	_ticks(lv, 31)
	var t55 := p.rings
	lv.tick()
	var t56 := [p.rings, m.effect_done, m.icon_active]
	lv.free()
	if t23 != [false, 755]:
		return "tick 23: %s" % str(t23)
	if t24 != [true, -1344, 760, true]:
		return "tick 24 (roto): %s" % str(t24)
	if t55 != 0 or t56 != [10, true, false]:
		return "anillos tick 55 / 56: %s / %s" % [str(t55), str(t56)]
	return true


## Rodando por el suelo contra el monitor (200, 784): jugador en (150, 785),
## inertia 2048, fricción de rodar 6: x_sub = 38400 + 2048 n - 3 n (n + 1).
## Toque con 200 - 16 - (px - 8) <= 16 -> px >= 176.
##   tick 3: 38400 + 6108 = 44508 -> 173: no.
##   tick 4: 38400 + 8132 = 46532 -> 181: se rompe.
func test_monitor_roto_rodando_de_lado() -> Variant:
	var m := Monitor.create(1, "Monitor_10Rings", 200, 784, "10rings")
	var lv := _lv([], [m])
	var p := lv.add_player(ReplayInput.new(), 150, 785)
	p.grounded = true
	p.ground_angle = 0
	p.rolling = true
	p.width_radius = 7
	p.height_radius = 14
	p.gsp = 2048
	p.xsp = 2048
	p.ysp = 0
	_ticks(lv, 3)
	var t3 := [m.broken, p.pixel_x()]
	lv.tick()
	var t4 := [m.broken, p.pixel_x(), p.ysp]
	lv.free()
	if t3 != [false, 173]:
		return "tick 3: %s" % str(t3)
	if t4 != [true, 181, 0]:
		return "tick 4 (roto): %s" % str(t4)
	return true


## Golpe desde abajo: monitor "1up" en (200, 700) en el aire; jugador hecho
## bola en (200, 760) con y_vel -1024. Toque con 695 - py >= -32 -> py <= 727.
##   tick 11: y_sub = 194560 - 11264 + 3080 = 186376 -> 728: no.
##   tick 12: 194560 - 12288 + 3696 = 185968 -> 726: toque con y_vel -1024 +
##     56 * 12 = -352 < 0 y 726 - 16 >= 700 -> jugador y_vel +352, monitor
##     y_vel -$180 = -384 y cae; en su step: y_sub 179200 - 384 = 178816 ->
##     698, y_vel -384 + 56 = -328. Sin romperse.
## Después (sin el jugador) cae y se apoya en el suelo: y = 784, sin caer.
func test_monitor_golpe_desde_abajo() -> Variant:
	var m := Monitor.create(1, "Monitor_1up", 200, 700, "1up")
	var lv := _lv([], [m])
	var p := _air(lv, 200, 760, -1024, true)
	_ticks(lv, 11)
	var t11 := [m.falling, p.pixel_y()]
	lv.tick()
	var t12 := [p.ysp, m.ysp, m.y, m.falling, m.broken]
	lv.remove_player(p)
	_ticks(lv, 150)
	var fin := [m.y, m.falling, m.ysp, m.broken, p.lives]
	lv.free()  # p sigue siendo hijo del nivel: se libera con él.
	if t11 != [false, 728]:
		return "tick 11: %s" % str(t11)
	if t12 != [352, -328, 698, true, false]:
		return "tick 12 (golpe): %s" % str(t12)
	if fin != [784, false, 0, false, 3]:
		return "monitor apoyado: %s" % str(fin)
	return true


## Sin rodar el monitor es sólido: jugador de pie en (150, 780) con derecha.
## h = $F + 19 = 34, dy = 780 - 784 + 4 + 34 = 34 = h -> de lado; d0 = px -
## 174: se queda en x 174 empujando. Nunca llega a px >= 176 (toque): no se
## rompe.
func test_monitor_solido_de_lado() -> Variant:
	var m := Monitor.create(1, "Monitor_1up", 200, 784, "1up")
	var lv := _lv([], [m])
	var p := _standing(lv, 150, H.hold(true, false, 60))
	_ticks(lv, 60)
	var r := [p.pixel_x(), p.pushing, m.broken, p.lives]
	lv.free()
	if r != [174, true, false, 3]:
		return "contra el monitor: %s" % str(r)
	return true


## Sin rodar, cayendo encima: dy = py - 784 + 4 + 34 = py - 746.
##   tick 21: y 745 -> dy -1: nada. tick 22: y = 700 + 12936 / 256 = 750 ->
##     dy 4: aterriza. MvSonicOnPtfm: y = 784 - $10 - 19 = 749.
## Se queda de pie encima 60 ticks sin romperlo.
func test_monitor_de_pie_encima() -> Variant:
	var m := Monitor.create(1, "Monitor_1up", 200, 784, "1up")
	var lv := _lv([], [m])
	var p := _air(lv, 200, 700, 0, false)
	_ticks(lv, 21)
	var t21 := p.grounded
	lv.tick()
	var t22 := [p.grounded, p.pixel_y(), m.is_standing(p)]
	_ticks(lv, 60)
	var fin := [p.grounded, p.pixel_y(), m.is_standing(p), m.broken]
	lv.free()
	if t21:
		return "tick 21: ya en el suelo"
	if t22 != [true, 749, true]:
		return "tick 22 (aterriza): %s" % str(t22)
	if fin != [true, 749, true, false]:
		return "tras 60 ticks: %s" % str(fin)
	return true


## Dos jugadores hechos bola caen a la vez sobre un "1up": los dos tocan en el
## tick 24, pero el primero de level.players lo rompe (break_pending) y el
## segundo ya no lo puede tocar: solo el 1 rebota (y_vel -1344) y solo él gana
## la vida en el tick 56.
func test_dos_jugadores_mismo_monitor() -> Variant:
	var m := Monitor.create(1, "Monitor_1up", 200, 784, "1up")
	var lv := _lv([], [m])
	var p1 := _air(lv, 200, 700, 0, true)
	var p2 := _air(lv, 200, 700, 0, true)
	_ticks(lv, 24)
	var t24 := [m.broken, m.breaker == p1, p1.ysp, p2.ysp]
	_ticks(lv, 32)
	var t56 := [p1.lives, p2.lives]
	lv.free()
	if t24 != [true, true, -1344, 1344]:
		return "tick 24: %s" % str(t24)
	if t56 != [4, 3]:
		return "vidas tick 56: %s" % str(t56)
	return true


# --- Efectos ------------------------------------------------------------------

func test_efectos_anillos_vida_escudos() -> Variant:
	var lv := _lv()
	var p := _standing(lv, 200)
	var r := []
	Monitor.create(1, "m", 300, 784, "10rings").apply_effect(p, lv)
	r.append(p.rings)
	Monitor.create(2, "m", 300, 784, "1up").apply_effect(p, lv)
	r.append(p.lives)
	for c in ["shield", "flame_shield", "lightning_shield", "aqua_shield"]:
		Monitor.create(3, "m", 300, 784, c).apply_effect(p, lv)
		r.append(p.shield)
	lv.free()
	if r != [10, 4, 1, 2, 3, 4]:
		return "anillos, vidas, escudos: %s" % str(r)
	return true


## Con escudo el golpe quita el escudo y no los anillos (HurtCharacter con
## shield: no hay derrame).
func test_escudo_protege_anillos() -> Variant:
	var lv := _lv()
	var p := _standing(lv, 200)
	p.rings = 7
	Monitor.create(1, "m", 300, 784, "shield").apply_effect(p, lv)
	PlayerHealth.hurt(p, 210, lv)
	var r := [p.hurt, p.shield, p.rings, lv.lost_rings.size(), p.dead]
	lv.free()
	if r != [true, 0, 7, 0, false]:
		return "golpe con escudo: %s" % str(r)
	return true


## Invencible: Touch_ChkHurt2 no hace nada. invincibility_time = INVINCIBILITY_TIME
## (A276: 1314) baja 1 por tick en Obj01_Display: invencible tras INVINCIBILITY_TIME - 1
## ticks, ya no tras INVINCIBILITY_TIME.
func test_invencibilidad() -> Variant:
	var lv := _lv()
	var p := _standing(lv, 200)
	p.rings = 3
	Monitor.create(1, "m", 300, 784, "invincibility").apply_effect(p, lv)
	var hit := PlayerHealth.touch_chk_hurt2(p, 210, lv)
	var r0 := [hit, p.hurt, p.rings]
	_ticks(lv, C.INVINCIBILITY_TIME - 1)
	var t_antes := p.invincible
	lv.tick()
	var t_final := p.invincible
	lv.free()
	if r0 != [false, false, 3]:
		return "invencible golpeado: %s" % str(r0)
	if [t_antes, t_final] != [true, false]:
		return "invencible tras %d / %d: %s" % [C.INVINCIBILITY_TIME - 1, C.INVINCIBILITY_TIME, str([t_antes, t_final])]
	return true


## Zapatillas: acel. $18 = 24 y tope $C00 = 3072. Desde x 100 con derecha:
## inertia = 24 n hasta 3072 (n = 128); tick 127: 3048. x_sub = 25600 + 12 n
## (n + 1): tick 128 -> 25600 + 198144 = 223744 -> 874.
func test_zapatillas_aceleracion() -> Variant:
	var lv := _lv()
	var p := _standing(lv, 100, H.hold(true, false, 200))
	Monitor.create(1, "m", 300, 784, "speed_sneakers").apply_effect(p, lv)
	_ticks(lv, 127)
	var t127 := p.gsp
	lv.tick()
	var t128 := [p.gsp, p.pixel_x()]
	lv.tick()
	var t129 := p.gsp
	lv.free()
	if t127 != 3048 or t128 != [3072, 874] or t129 != 3072:
		return "zapatillas 127 / 128 / 129: %s / %s / %s" % [str(t127), str(t128), str(t129)]
	return true


## speedshoes_time = 1200: con zapatillas tras 1199 ticks, sin ellas tras 1200.
func test_zapatillas_duracion() -> Variant:
	var lv := _lv()
	var p := _standing(lv, 200)
	Monitor.create(1, "m", 300, 784, "speed_sneakers").apply_effect(p, lv)
	_ticks(lv, 1199)
	var t1199 := p.speed_shoes
	lv.tick()
	var t1200 := p.speed_shoes
	lv.free()
	if [t1199, t1200] != [true, false]:
		return "zapatillas tras 1199 / 1200: %s" % str([t1199, t1200])
	return true


## Eggman: Touch_ChkHurt desde la x del monitor (250 > 200 -> x_vel -512).
func test_monitor_eggman() -> Variant:
	var lv := _lv()
	var p := _standing(lv, 200)
	p.rings = 5
	Monitor.create(1, "m", 250, 784, "eggman").apply_effect(p, lv)
	var r := [p.hurt, p.xsp, p.ysp, p.rings, lv.lost_rings.size()]
	lv.free()
	if r != [true, -512, -1024, 0, 5]:
		return "eggman: %s" % str(r)
	return true


## Contenido pendiente (super_form): se rompe sin efecto. Fija la lista: si
## alguien porta uno, esta prueba obliga a actualizarla.
func test_monitores_pendientes_sin_efecto() -> Variant:
	if Monitor.PENDING != ["super_form"]:
		return "PENDING: %s" % str(Monitor.PENDING)
	var lv := _lv()
	var p := _standing(lv, 200)
	var before := [p.rings, p.lives, p.shield, p.invincible, p.speed_shoes, p.feather, p.hurt,
		p.ysp, p.grounded]
	for c in Monitor.PENDING:
		if not Monitor.supports(c):
			lv.free()
			return "%s no soportado" % c
		Monitor.create(1, "m", 300, 784, c).apply_effect(p, lv)
	var after := [p.rings, p.lives, p.shield, p.invincible, p.speed_shoes, p.feather, p.hurt,
		p.ysp, p.grounded]
	lv.free()
	if before != [0, 3, 0, false, false, false, false, 0, true] or after != before:
		return "pendientes: %s -> %s" % [str(before), str(after)]
	return true


## Monitores spring (A8): rojo -> y_vel -$1000 = -4096, amarillo -> -$A00 =
## -2560 (fuerzas S2 de resorte), en el aire y sin objeto bajo los pies.
## Herido: no se lanza.
func test_monitores_spring() -> Variant:
	var r := []
	for c in ["spring_red", "spring_yellow"]:
		var lv := _lv()
		var p := _standing(lv, 200)
		Monitor.create(1, "m", 300, 784, c).apply_effect(p, lv)
		r.append([p.ysp, p.grounded, p.on_object])
		lv.free()
	if r != [[-4096, false, false], [-2560, false, false]]:
		return "spring rojo / amarillo: %s" % str(r)
	var lv2 := _lv()
	var q := _standing(lv2, 200)
	q.hurt = true
	Monitor.create(1, "m", 300, 784, "spring_red").apply_effect(q, lv2)
	var h := [q.ysp, q.grounded]
	lv2.free()
	if h != [0, true]:
		return "herido lanzado: %s" % str(h)
	return true


## Rompiendo un monitor spring amarillo de verdad: el icono sube 32 ticks y
## entonces lanza al jugador que lo rompió (y_vel -2560 en el tick de efecto).
func test_monitor_spring_rompiendo() -> Variant:
	var m := Monitor.create(1, "m", 300, 784, "spring_yellow")
	var lv := _lv([], [m])
	var p := _standing(lv, 200)
	m.breaker = p
	m.break_pending = true
	var n := 0
	while not m.effect_done and n < 100:
		lv.tick()
		n += 1
	var r := [m.effect_done, p.ysp, p.grounded]
	lv.free()
	if r != [true, -2560, false]:
		return "rompiendo (%d ticks): %s" % [n, str(r)]
	return true


# --- MarkObjGone ----------------------------------------------------------------

## Cámara 1000: coarse = (1000 - 128) & $FF80 = 768.
##   1408 & $FF80 = 1408 -> 640, no > 640: dentro.
##   1536 -> 768 > 640: fuera.  768 -> 0: dentro.
##   700 & $FF80 = 640 -> -128 & $FFFF = 65408: fuera (detrás de la cámara).
func test_mark_obj_gone_rango() -> Variant:
	var r := []
	for ox in [1408, 1536, 768, 700]:
		r.append(LevelObject.out_of_range(ox, 1000))
	if r != [false, true, false, true]:
		return "fuera de rango: %s" % str(r)
	return true


## En el nivel: jugador en (100, 780) -> cámara en x 0, coarse = -128 &
## $FF80 = 65408. Pinchos en 1600: (1536 - 65408) & $FFFF = 1664 > 640 ->
## descargados en el primer tick. Pinchos en 300: (256 - 65408) & $FFFF = 384
## -> cargados.
func test_mark_obj_gone_en_nivel() -> Variant:
	var far := Spikes.create(1, "s", 1600, 784, "up")
	var near := Spikes.create(2, "s", 300, 784, "up")
	var lv := _lv([far, near])
	_standing(lv, 100)
	lv.tick()
	var r := [lv.camera.cam_x, far.loaded, near.loaded]
	lv.free()
	if r != [0, false, true]:
		return "cámara, lejos, cerca: %s" % str(r)
	return true


## Al descargarse un monitor golpeado vuelve a su estado del layout (y 700,
## sin caer); uno roto sigue roto al recargarse. Cámara 2000: coarse 1792,
## 200 & $FF80 = 128 -> fuera; cámara 0 -> 384, dentro.
func test_mark_obj_gone_monitor() -> Variant:
	var m := Monitor.create(1, "m", 200, 700, "1up")
	m.falling = true
	m.ysp = -328
	m.y_sub = 178816
	m.y = 698
	m.mark_obj_gone(2000)
	var out := [m.loaded, m.y, m.y_sub, m.falling, m.ysp]
	m.mark_obj_gone(0)
	var back := [m.loaded, m.y]
	var b := Monitor.create(2, "m", 200, 784, "1up")
	b.broken = true
	b.mark_obj_gone(2000)
	b.mark_obj_gone(0)
	var rb := [b.loaded, b.broken, b.touchable()]
	if out != [false, 700, 179200, false, 0]:
		return "descargado: %s" % str(out)
	if back != [true, 700]:
		return "recargado: %s" % str(back)
	if rb != [true, true, false]:
		return "roto recargado: %s" % str(rb)
	return true


# --- Final Fall 1 real ------------------------------------------------------------

## Segunda vía (grep sobre act1.json y el manifiesto, en la entrega A7): 61
## entradas spikes / monitor = 12 + 23 dentro del mapa y 8 + 18 descartadas.
## - id 62 "Hazard_Spikes_Up 3": imagen 1675 (31 x 30, hotspot (15, 29)), en
##   (8836, 983): centro (8836 - 15 + 16, 983 - 29 + 15) = (8837, 969), arriba.
## - id 96 "Monitor_10Rings 2": imagen 1322 (28 x 32, hotspot (-1, -3)), en
##   (3854, 1200): centro (3854 + 1 + 14, 1200 + 3 + 16) = (3869, 1219).
func test_pinchos_y_monitores_final_fall_1() -> Variant:
	var res := ObjectLoader.load_layout(LAYOUT)
	var n := res.spikes.size() + res.monitors.size() \
		+ int(res.discarded_by_kind.get("spikes", 0)) + int(res.discarded_by_kind.get("monitor", 0))
	if n != 61:
		return "spikes + monitor en total: %d" % n
	var s62: Spikes = null
	for s: Spikes in res.spikes:
		if s.id == 62:
			s62 = s
	var m96: Monitor = null
	for m: Monitor in res.monitors:
		if m.id == 96:
			m96 = m
	if s62 == null or m96 == null:
		return "faltan el 62 o el 96"
	var r := [s62.x, s62.y, s62.direction, s62.object_name, m96.x, m96.y, m96.content, m96.object_name]
	if r != [8837, 969, "up", "Hazard_Spikes_Up 3", 3869, 1219, "10rings", "Monitor_10Rings 2"]:
		return "pinchos 62 / monitor 96: %s" % str(r)
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_level(FF1, WATER, 9, H.apply_ff_zone(lv, 1), LAYOUT)
	var counts := [lv.spikes.size(), lv.monitors.size()]
	lv.free()
	if counts != [12, 23]:
		return "pinchos, monitores en el nivel: %s" % str(counts)
	return true
