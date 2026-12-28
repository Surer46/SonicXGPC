extends RefCounted
## A171: el escudo eléctrico atrae los anillos (AttractedRing).
##
## Nivel sintético (H.flat_floor_map: 128 x 16 celdas, suelo en las filas
## 10..15, superficie y = 160). El jugador va de pie y quieto en y = 140, sin
## entrada. Cuentas a mano:
## - 0x78 = 120 y 0x1E0 = 480 subpíxeles por tick.
## - Un anillo en x = 164 con el jugador en x = 100 (dx = -64) lleva tras n
##   ticks x_sub = 164 * 256 - 60 n (n + 1) y xsp = -120 n.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")


static func _lv(rings: Array = []) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(H.flat_floor_map())
	lv.set_objects(rings, [], [])
	return lv


static func _standing(lv: Level, x: int) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, 140)
	p.grounded = true
	p.ground_angle = 0
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	return p


# --- Alcance ---------------------------------------------------------------------

## Sin escudo eléctrico ningún anillo se mueve.
func test_sin_escudo_no_atrae() -> Variant:
	var ring := Ring.create(1, "Ring", 164, 140)
	var lv := _lv([ring])
	var p := _standing(lv, 100)
	for i in 3:
		lv.tick()
	var r := [lv.attracted_rings.size(), ring.active, p.shield]
	lv.free()
	if r != [0, true, PlayerHealth.SHIELD_NONE]:
		return "sin escudo: %s; esperado [0, true, 0]" % str(r)
	return true


## A 96 px en X y en Y atrae; a 97 px no. Los cuatro anillos están alrededor
## del jugador en (100, 140).
func test_rango_96_atrae_y_97_no() -> Variant:
	var r96x := Ring.create(1, "Ring", 196, 140)
	var r97x := Ring.create(2, "Ring", 197, 140)
	var r96y := Ring.create(3, "Ring", 100, 236)
	var r97y := Ring.create(4, "Ring", 100, 237)
	var lv := _lv([r96x, r97x, r96y, r97y])
	var p := _standing(lv, 100)
	p.shield = PlayerHealth.SHIELD_LIGHTNING
	lv.tick()
	var active := [r96x.active, r97x.active, r96y.active, r97y.active]
	var targets: Array = lv.attracted_rings.map(
		func(a: AttractedRing) -> bool: return a.player == p)
	lv.free()
	if active != [false, true, false, true]:
		return "activos (96x, 97x, 96y, 97y): %s; esperado [false, true, false, true]" % str(active)
	if targets != [true, true]:
		return "cada atraído sigue al jugador: %s" % str(targets)
	return true


# --- Movimiento ------------------------------------------------------------------

## Por eje e independiente: acelera 0x78 hacia el jugador y luego se mueve.
## Jugador en (100, 140), anillo en (164, 140), así que el anillo va hacia la
## izquierda (dx = -64):
##   tick 1: xsp -120, x_sub 41984 - 120 = 41864
##   tick 2: xsp -240, x_sub 41984 - 120 - 240 = 41624
##   tick 10: xsp -1200, x_sub 41984 - 60 * 10 * 11 = 35384 (x 138)
## En Y no hay diferencia (dy = 0): y_sub 35840, ysp 0.
func test_posicion_exacta_tras_1_2_10_ticks() -> Variant:
	var lv := _lv([Ring.create(1, "Ring", 164, 140)])
	var p := _standing(lv, 100)
	p.shield = PlayerHealth.SHIELD_LIGHTNING
	lv.tick()
	var a: AttractedRing = lv.attracted_rings[0]
	var t1 := [a.x_sub, a.xsp, a.y_sub, a.ysp, a.x, a.y]
	lv.tick()
	var t2 := [a.x_sub, a.xsp, a.y_sub, a.ysp]
	for i in 8:
		lv.tick()
	var t10 := [a.x_sub, a.xsp, a.y_sub, a.ysp, a.x, a.y]
	lv.free()
	if t1 != [41864, -120, 35840, 0, 163, 140]:
		return "tick 1: %s" % str(t1)
	if t2 != [41624, -240, 35840, 0]:
		return "tick 2: %s" % str(t2)
	if t10 != [35384, -1200, 35840, 0, 138, 140]:
		return "tick 10: %s" % str(t10)
	return true


## Si el eje va en sentido contrario al jugador frena con 0x1E0 en vez de 0x78.
## Jugador en x 100: anillo en 90 con xsp -100 se aleja -> -100 + 480 = 380;
## otro igual con xsp +100 se acerca -> 100 + 120 = 220.
func test_frena_mas_rapido_al_pasarse() -> Variant:
	var lv := _lv([])
	var p := _standing(lv, 100)
	var away := AttractedRing.create(90, 140, p)
	away.xsp = -100
	away.step_ring()
	var toward := AttractedRing.create(90, 140, p)
	toward.xsp = 100
	toward.step_ring()
	var r := [away.xsp, toward.xsp, away.x]
	lv.free()
	if r != [380, 220, 91]:
		return "xsp alejándose / acercándose: %s; esperado [380, 220, 91]" % str(r)
	return true


# --- Recogida --------------------------------------------------------------------

## Se recoge con la caja de Touch_Rings: suma 1 anillo, pide Sound_Ring una vez
## y desaparece. Con invulnerable_time >= $5A no se recoge (ni se borra); la
## prueba pone 91 porque el step del jugador resta 1 antes de la recogida.
func test_se_recoge_y_suma_uno_sola_vez() -> Variant:
	var lv := _lv([])
	var p := _standing(lv, 100)
	p.shield = PlayerHealth.SHIELD_LIGHTNING
	var sounds: Array = []
	lv.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	lv.attracted_rings.append(AttractedRing.create(100, 140, p))
	p.invulnerable_time = C.RING_INVULNERABLE_LIMIT + 1
	lv.tick()
	var blocked := [p.rings, lv.attracted_rings.size()]
	p.invulnerable_time = 0
	lv.tick()
	var got := [p.rings, lv.attracted_rings.size(), sounds.count(SampleNames.RING)]
	for i in 3:
		lv.tick()
	var after := p.rings
	lv.free()
	if blocked != [0, 1]:
		return "invulnerable: %s; esperado [0, 1]" % str(blocked)
	if got != [1, 0, 1]:
		return "recogido: %s; esperado [1, 0, 1]" % str(got)
	if after != 1:
		return "anillos tras 3 ticks más: %d; esperado 1" % after
	return true


# --- Fin del imán ----------------------------------------------------------------

## Al perder el escudo eléctrico se suelta como LostRing en el mismo sitio y
## con la misma velocidad (subpíxel incluido).
func test_perder_escudo_lo_convierte_en_lost_ring() -> Variant:
	var lv := _lv([Ring.create(1, "Ring", 164, 140)])
	var p := _standing(lv, 100)
	p.shield = PlayerHealth.SHIELD_LIGHTNING
	lv.tick()
	var a: AttractedRing = lv.attracted_rings[0]
	var before := [a.x_sub, a.y_sub, a.xsp, a.ysp, a.x, a.y]
	p.shield = PlayerHealth.SHIELD_NONE
	lv.loose_rings.step_attracted(lv)
	var lr: LostRing = lv.lost_rings[0]
	var r := [lv.attracted_rings.size(), lv.lost_rings.size(), lr.x_sub, lr.y_sub,
		lr.xsp, lr.ysp, lr.x, lr.y, lv.lost_ring_timer]
	lv.free()
	var want := [0, 1, before[0], before[1], before[2], before[3], before[4], before[5],
		C.LOST_RING_LIFE]
	if r != want:
		return "al perder el escudo: %s; esperado %s" % [str(r), str(want)]
	return true


## Morir o salir del nivel también lo sueltan como LostRing.
func test_muerte_y_salida_lo_convierten() -> Variant:
	var lv := _lv([])
	var p := _standing(lv, 100)
	p.shield = PlayerHealth.SHIELD_LIGHTNING
	lv.attracted_rings.append(AttractedRing.create(110, 140, p))
	p.dead = true
	lv.loose_rings.step_attracted(lv)
	var by_death := [lv.attracted_rings.size(), lv.lost_rings.size()]
	p.dead = false
	p.shield = PlayerHealth.SHIELD_LIGHTNING
	lv.attracted_rings.append(AttractedRing.create(110, 140, p))
	lv.remove_player(p)
	lv.loose_rings.step_attracted(lv)
	var by_removal := [lv.attracted_rings.size(), lv.lost_rings.size()]
	lv.free()
	if by_death != [0, 1]:
		return "al morir: %s; esperado [0, 1]" % str(by_death)
	if by_removal != [0, 2]:
		return "al salir del nivel: %s; esperado [0, 2]" % str(by_removal)
	return true


# --- Reaparición -----------------------------------------------------------------

## Al reaparecer: attracted_rings queda vacía y el anillo del layout vuelve a
## estar activo en su sitio. Si se había soltado como LostRing, se retira.
func test_reaparecer_lo_restaura() -> Variant:
	var ring := Ring.create(1, "Ring", 164, 140)
	var lv := _lv([ring])
	var p := _standing(lv, 100)
	p.shield = PlayerHealth.SHIELD_LIGHTNING
	lv.tick()
	var attracted := [ring.active, lv.attracted_rings.size(), ring.x, ring.y]
	p.shield = PlayerHealth.SHIELD_NONE
	lv.loose_rings.step_attracted(lv)
	var dropped := [ring.active, lv.attracted_rings.size(), lv.lost_rings.size()]
	lv._respawn(p)
	var restored := [ring.active, lv.attracted_rings.size(), lv.lost_rings.size(),
		ring.x, ring.y]
	lv.free()
	if attracted != [false, 1, 164, 140]:
		return "atraído: %s" % str(attracted)
	if dropped != [false, 0, 1]:
		return "soltado: %s; esperado [false, 0, 1]" % str(dropped)
	if restored != [true, 0, 0, 164, 140]:
		return "reaparecido: %s; esperado [true, 0, 0, 164, 140]" % str(restored)
	return true


# --- Dibujo ----------------------------------------------------------------------

## El anillo atraído se dibuja como el perdido (Object_MovingRing) con su propia
## clave transitoria: aparece mientras está en la lista y se retira al salir.
func test_vista_dibuja_el_anillo_atraido() -> Variant:
	var sc: Node2D = SCENE_1.instantiate()
	sc.setup(Vector2i(320, 224), false, ReplayInput.new())
	var lv: Level = sc.level
	var v: LevelObjectsView = VIEW.new()
	v.culling = false
	v.effects_enabled = false
	v.setup(lv)
	var p: Player = lv.players[0]
	var a := AttractedRing.create(p.pixel_x(), p.pixel_y(), p)
	lv.attracted_rings.append(a)
	v.tick()
	var key := a.get_instance_id()
	var s := v.sprite_of(key)
	var drawn := [s != null, s != null and s.visible, s != null and s.texture != null]
	lv.attracted_rings.clear()
	v.tick()
	var gone := v.sprite_of(key)
	v.free()
	sc.free()
	if drawn != [true, true, true]:
		return "atraído dibujado (existe, visible, textura): %s" % str(drawn)
	if gone != null:
		return "el sprite del atraído sigue tras salir de la lista"
	return true


# --- Dos jugadores ---------------------------------------------------------------

## Cada anillo sigue al jugador que lo atrajo: p1 en 100 atrae el de 150 y p2 en
## 400 el de 350. El de p1 acelera hacia la izquierda y el de p2 a la derecha.
func test_dos_jugadores_cada_anillo_sigue_al_que_lo_atrajo() -> Variant:
	var lv := _lv([Ring.create(1, "Ring", 150, 140), Ring.create(2, "Ring", 350, 140)])
	var p1 := _standing(lv, 100)
	var p2 := _standing(lv, 400)
	p1.shield = PlayerHealth.SHIELD_LIGHTNING
	p2.shield = PlayerHealth.SHIELD_LIGHTNING
	lv.tick()
	var a1: AttractedRing = lv.attracted_rings[0]
	var a2: AttractedRing = lv.attracted_rings[1]
	var r := [lv.attracted_rings.size(), a1.player == p1, a2.player == p2,
		a1.xsp < 0, a2.xsp > 0]
	lv.free()
	if r != [2, true, true, true, true]:
		return "dos jugadores: %s; esperado [2, true, true, true, true]" % str(r)
	return true
