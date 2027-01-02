extends RefCounted
## A17: habilidades propias de Sonic del fangame: peel-out (G3 #37-#48),
## salto de pared (G75 #595/#596, G85 #707-#714) y chaos dash (G86 #717-#722).
## Eventos y tabla de códigos: docs/eventos/final-fall-a17.txt.
## Los esperados están escritos a mano a partir de los eventos.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")


## Registro de sonidos y efectos pedidos por un jugador.
class Log:
	extends RefCounted
	var sounds: Array = []
	var effects: Array = []
	## [nombre, desfase, facing_left] de cada efecto pedido.
	var effect_args: Array = []

	## Valores distintos de [desfase, facing_left] pedidos para el efecto n.
	func args_of(n: String) -> Array:
		var out: Array = []
		for e in effect_args:
			if e[0] == n and not out.has([e[1], e[2]]):
				out.append([e[1], e[2]])
		return out

	func count_sound(n: String) -> int:
		return sounds.count(n)

	func count_effect(n: String) -> int:
		var c := 0
		for e in effects:
			if e == n:
				c += 1
		return c


static func _watch(p: Player) -> Log:
	var l := Log.new()
	p.sound_requested.connect(func(n: String) -> void: l.sounds.append(n))
	p.effect_requested.connect(func(n: String, o: Vector2i, f: bool) -> void:
		l.effects.append(n)
		l.effect_args.append([n, o, f]))
	return l


static func _is(l: bool, r: bool, u: bool, d: bool, jp: bool, jh: bool) -> InputState:
	return InputState.make(l, r, u, d, jp, jh)


## Carga: hold ticks con arriba (el primero con salto pulsado) y luego un tick
## sin nada (soltar arriba). El contador del tick de soltar es hold + 1.
static func _charge(hold: int, left := false) -> Array:
	var r := ReplayInput.new()
	r.add(_is(false, false, true, false, true, true), 1)
	r.add(_is(false, false, true, false, false, false), hold - 1)
	r.add(InputState.new(), 1)
	var p := H.make_player(H.flat_floor_map(), r)
	p.facing_left = left
	var log := _watch(p)
	for i in hold:
		p.step()
	var mid := [p.character.peelout.active, p.character.peelout.counter, p.gsp, p.x_sub]
	p.step()
	var res := [p, log, mid]
	return res


# --- Peel-out -----------------------------------------------------------------

# Contador 81 al soltar (hold = 80): sale a +-0x0C00 en la dirección mirada.
func test_peelout_81_sale_derecha() -> Variant:
	var r := _charge(80)
	var p: Player = r[0]
	var got := [p.character.peelout.active, p.gsp, p.grounded, p.rolling]
	var want := [false, 0x0C00, true, false]
	var ok := got == want
	p.free()
	return true if ok else "%s; esperado %s" % [str(got), str(want)]


func test_peelout_81_sale_izquierda() -> Variant:
	var r := _charge(80, true)
	var p: Player = r[0]
	var got := [p.character.peelout.active, p.gsp]
	var ok := got == [false, -0x0C00]
	p.free()
	return true if ok else "%s; esperado [false, -3072]" % str(got)


# Contador 80 al soltar (hold = 79): se cancela, sin velocidad (el hueco de G == 80
# del original se cancela; ver DECISIONES.md).
func test_peelout_80_se_cancela() -> Variant:
	var r := _charge(79)
	var p: Player = r[0]
	var got := [p.character.peelout.active, p.character.peelout.counter, p.gsp, p.xsp]
	var ok := got == [false, 0, 0, 0]
	p.free()
	return true if ok else "%s; esperado [false, 0, 0, 0]" % str(got)


# Durante la carga: gsp = 0, sin moverse, contador +1 por tick (el de inicio cuenta).
func test_peelout_durante_la_carga() -> Variant:
	var r := _charge(10)
	var p: Player = r[0]
	var mid: Array = r[2]
	var x0 := 64 << 8
	var ok: bool = mid == [true, 10, 0, x0]
	p.free()
	return true if ok else "%s; esperado [true, 10, 0, %d]" % [str(mid), x0]


# Sonidos: peelout_charge al empezar (una vez) y "dash" + Peel Out Boom al pasar de 80
# (una vez, aunque se siga cargando).
func test_peelout_sonidos_y_efectos() -> Variant:
	var r := ReplayInput.new()
	r.add(_is(false, false, true, false, true, true), 1)
	r.add(_is(false, false, true, false, false, false), 99)
	var p := H.make_player(H.flat_floor_map(), r)
	var log := _watch(p)
	for i in 100:
		p.step()
	var got := [log.count_sound("peelout_charge"), log.count_sound("dash"), log.count_effect("Peel Out Boom"), p.character.peelout.counter]
	# Polvo: ticks con contador > 40, es decir 41..100 = 60.
	var dust := log.count_effect("Effects_Dust01")
	p.free()
	if got != [1, 1, 1, 100]:
		return "%s; esperado [1, 1, 1, 100]" % str(got)
	if dust != 60:
		return "polvo %d; esperado 60" % dust
	return true


# Perder el suelo durante la carga la cancela sin velocidad, también al soltar en el aire.
func test_peelout_en_el_aire_cancela() -> Variant:
	var r := ReplayInput.new()
	r.add(_is(false, false, true, false, true, true), 1)
	r.add(_is(false, false, true, false, false, false), 99)
	r.add(InputState.new(), 5)
	var p := H.make_player(H.flat_floor_map(), r)
	for i in 30:
		p.step()
	p.grounded = false
	p.height_radius = 19
	p.step()
	var got := [p.character.peelout.active, p.character.peelout.counter, p.gsp, p.xsp]
	# Soltar en el aire: sin velocidad de peel-out.
	for i in 3:
		p.step()
	var got2 := [p.character.peelout.active, p.gsp, p.xsp]
	p.free()
	if got != [false, 0, 0, 0]:
		return "al caer: %s" % str(got)
	if got2 != [false, 0, 0]:
		return "tras soltar en el aire: %s" % str(got2)
	return true


# Abajo + salto sigue siendo el spindash; arriba + salto en movimiento sigue siendo
# un salto normal.
func test_peelout_no_pisa_spindash_ni_salto() -> Variant:
	var r := ReplayInput.new()
	r.add(_is(false, false, false, true, false, false), 3)
	r.add(_is(false, false, false, true, true, true), 1)
	var p := H.make_player(H.flat_floor_map(), r)
	for i in 4:
		p.step()
	var sd := [p.spindash, p.character.peelout.active]
	p.free()
	if sd != [true, false]:
		return "spindash %s; esperado [true, false]" % str(sd)
	var r2 := ReplayInput.new().add(_is(false, false, true, false, true, true), 1)
	var q := H.make_player(H.flat_floor_map(), r2)
	q.gsp = 0x100
	q.step()
	var jp := [q.character.peelout.active, q.grounded, q.jumping]
	q.free()
	if jp != [false, false, true]:
		return "salto en movimiento %s; esperado [false, false, true]" % str(jp)
	return true


# Con izquierda o derecha no se mira arriba: arriba + salto desde reposo salta.
func test_peelout_con_direccion_salta() -> Variant:
	for right in [true, false]:
		var r := ReplayInput.new().add(_is(not right, right, true, false, true, true), 1)
		var p := H.make_player(H.flat_floor_map(), r)
		p.step()
		var got := [p.character.peelout.active, p.grounded, p.jumping]
		p.free()
		if got != [false, false, true]:
			return "derecha=%s: %s; esperado [false, false, true]" % [str(right), str(got)]
	return true


# Cargando con arriba sostenido 130 ticks la cámara no se mueve.
func test_peelout_no_mueve_la_camara() -> Variant:
	var r := ReplayInput.new()
	r.add(_is(false, false, true, false, true, true), 1)
	r.add(_is(false, false, true, false, false, false), 129)
	var p := H.make_player(H.flat_floor_map(), r)
	for i in 130:
		p.step()
	var got := [p.character.peelout.active, p.camera_bias_offset, p.look_delay_counter]
	p.free()
	return true if got == [true, 0, 0] else "%s; esperado [true, 0, 0]" % str(got)


# Dos jugadores: la carga de uno no toca al otro (regla 6c).
func test_peelout_por_instancia() -> Variant:
	var a := H.make_player(H.flat_floor_map(), ReplayInput.new().add(_is(false, false, true, false, true, true), 5))
	var b := H.make_player(H.flat_floor_map(), ReplayInput.new())
	for i in 5:
		a.step()
		b.step()
	var got := [a.character.peelout.active, a.character.peelout.counter, b.character.peelout.active, b.character.peelout.counter]
	a.free()
	b.free()
	return true if got == [true, 5, false, 0] else "%s; esperado [true, 5, false, 0]" % str(got)


# --- Salto de pared -----------------------------------------------------------

## Mapa con una pared sólida en las columnas 20..21 (x 320..351), filas 0..9
## (y 0..159) sobre el suelo de flat_floor_map (superficie y = 160).
static func _wall_map() -> LevelCollisionMap:
	var m := H.flat_floor_map()
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(20, 0, 2, 10, full)
	return m


## Jugador en el aire, en salto, a la altura y = 100, con la pared a la
## derecha (x = 309: sensor en 319, último píxel libre) o a la izquierda
## (x = 362: sensor en 352). Sin nivel: no hay borde de cámara.
static func _wall_player(input: ReplayInput, right_wall := true) -> Player:
	var x := 309 if right_wall else 362
	return H.make_air_player(_wall_map(), input, x << 8, 100 << 8, 0, 0)


static func _held(n: int) -> ReplayInput:
	return ReplayInput.new().add(_is(false, false, false, false, false, true), n)


static func _press() -> ReplayInput:
	return ReplayInput.new().add(_is(false, false, false, false, true, true), 1)


# Se pega: B = G = 0, contador 30, sin gravedad, sonido "walljump".
func test_pared_se_pega() -> Variant:
	var p := _wall_player(_press())
	var log := _watch(p)
	p.step()
	var got := [p.character.wall_jump.stuck, p.character.wall_jump.counter, p.xsp, p.ysp, p.y_sub, log.count_sound("walljump")]
	p.free()
	var want := [true, 30, 0, 0, 100 << 8, 1]
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


# El mismo tick en que se pega ya mira a la pared, aunque llegue de espaldas.
func test_pared_mira_a_la_pared_desde_el_primer_tick() -> Variant:
	var got := []
	for right_wall in [true, false]:
		var p := _wall_player(_press(), right_wall)
		p.facing_left = right_wall
		p.step()
		got.append([p.character.wall_jump.stuck, p.character.wall_jump.side, p.facing_left])
		p.free()
	var want := [[true, 1, false], [true, -1, true]]
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


# Salto a la izquierda desde una pared a la derecha: con una pulsación para
# pegarse y otra pulsación nueva en el tick 4 (contador 28); xsp = -0x300,
# ysp = -0x500 + gravedad (decisión de Zuy, A32).
func test_pared_salto_a_la_izquierda() -> Variant:
	var r := ReplayInput.new()
	r.add(_is(false, false, false, false, true, true), 1)
	r.add(InputState.new(), 2)
	r.add(_is(false, false, false, false, true, true), 1)
	var p := _wall_player(r, true)
	var log := _watch(p)
	for i in 4:
		p.step()
	var got := [p.character.wall_jump.stuck, p.xsp, p.ysp, p.jumping, p.rolling, p.rolljumping, p.x_sub, log.count_sound("Sound_Jump")]
	p.free()
	var want := [false, -0x300, -0x500 + 0x38, true, true, false, (309 << 8) - 0x300, 1]
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


func test_pared_salto_a_la_derecha() -> Variant:
	var r := ReplayInput.new()
	r.add(_is(false, false, false, false, true, true), 1)
	r.add(InputState.new(), 2)
	r.add(_is(false, false, false, false, true, true), 1)
	var p := _wall_player(r, false)
	for i in 4:
		p.step()
	var got := [p.character.wall_jump.stuck, p.xsp, p.ysp, p.jumping, p.x_sub]
	p.free()
	var want := [false, 0x300, -0x500 + 0x38, true, (362 << 8) + 0x300]
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


# El contador 30 y 29 no valen (se salta con 1..28). Con pulsación nueva en el
# tick 3 (contador 29 en ese tick) no sale; en el tick 4 (contador 28) sí.
func test_pared_ventana_del_contador() -> Variant:
	var r := ReplayInput.new()
	r.add(_is(false, false, false, false, true, true), 1)    # pegarse
	r.add(InputState.new(), 1)                               # tick 2: contador 30 -> 29
	r.add(_is(false, false, false, false, true, true), 1)    # tick 3: contador 29, no salta
	var p := _wall_player(r)
	for i in 3:
		p.step()
	var got := [p.character.wall_jump.stuck, p.character.wall_jump.counter]
	p.free()
	if got != [true, 28]:
		return "tick 3: %s; esperado [true, 28]" % str(got)
	var r2 := ReplayInput.new()
	r2.add(_is(false, false, false, false, true, true), 1)
	r2.add(InputState.new(), 2)
	r2.add(_is(false, false, false, false, true, true), 1)   # tick 4: contador 28, salta
	var q := _wall_player(r2)
	for i in 4:
		q.step()
	var got2 := [q.character.wall_jump.stuck, q.xsp]
	q.free()
	return true if got2 == [false, -0x300] else "tick 4: %s; esperado [false, -768]" % str(got2)


# #712: pegado resbala 1 px por tick (10 ticks tras el de pegarse = 10 px).
func test_pared_resbala_1px_por_tick() -> Variant:
	var p := _wall_player(_press())
	p.step()
	p.input_source = ReplayInput.new()
	for i in 10:
		p.step()
	var got := [p.character.wall_jump.stuck, p.character.wall_jump.counter, p.y_sub, p.ysp]
	p.free()
	var want := [true, 20, (100 << 8) + (10 << 8), 0]
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


# Si al resbalar llega al suelo, se suelta y aterriza. Desde y = 140 (pies en
# 154, suelo en 160): 5 px libres, al 6.º entra 1 px; queda de pie en y = 140.
func test_pared_resbala_hasta_el_suelo() -> Variant:
	var p := _wall_player(_press())
	p.y_sub = 140 << 8
	p.step()
	p.input_source = ReplayInput.new()
	for i in 5:
		p.step()
	var mid := [p.character.wall_jump.stuck, p.grounded, p.y_sub]
	p.step()
	var got := [p.character.wall_jump.stuck, p.grounded, p.jumping, p.rolling, p.y_sub, p.gsp, p.ysp]
	p.free()
	if mid != [true, false, 145 << 8]:
		return "5 ticks: %s; esperado [true, false, 37120]" % str(mid)
	var want := [false, true, false, false, 140 << 8, 0, 0]
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


# Se agota el contador: 29 ticks pegado sin gravedad (el contador pasa 30 -> 1,
# resbalando 29 px) y al 30.º tick pegado cae con gravedad normal.
func test_pared_cae_al_agotarse() -> Variant:
	var p := _wall_player(_press())
	for i in 30:
		p.step()
	var got := [p.character.wall_jump.stuck, p.character.wall_jump.counter, p.y_sub, p.ysp]
	if got != [true, 1, 129 << 8, 0]:
		p.free()
		return "tick 30: %s; esperado [true, 1, 33024, 0]" % str(got)
	p.step()
	var got2 := [p.character.wall_jump.stuck, p.character.wall_jump.counter, p.ysp]
	p.free()
	return true if got2 == [false, 0, 0x38] else "tick 31: %s; esperado [false, 0, 56]" % str(got2)


# Se separa de la pared mientras está pegado: cae.
func test_pared_cae_al_separarse() -> Variant:
	var p := _wall_player(_press())
	p.step()
	p.x_sub -= 20 << 8
	p.step()
	var got := [p.character.wall_jump.stuck, p.ysp]
	p.free()
	return true if got == [false, 0x38] else "%s; esperado [false, 56]" % str(got)


## Tras soltarse de la pared: pulsaciones nuevas junto a ella sin volver a
## pegarse; luego aterriza, salta de nuevo, suelta y pulsa de nuevo: sí se pega.
static func _no_restick(p: Player) -> Variant:
	p.input_source = ReplayInput.new().add(_is(false, false, false, false, true, true), 10)
	for i in 10:
		p.step()
		if p.character.wall_jump.stuck:
			return "se volvió a pegar en el aire (tick %d)" % (i + 1)
	p.input_source = ReplayInput.new()
	for i in 120:
		p.step()
		if p.grounded:
			break
	if not p.grounded:
		return "no aterrizó"
	var r := ReplayInput.new()
	r.add(_is(false, false, false, false, true, true), 1)
	r.add(InputState.new(), 1)
	r.add(_is(false, false, false, false, true, true), 1)
	p.input_source = r
	p.step()
	p.step()
	p.step()
	return true if p.character.wall_jump.stuck else "tras saltar de nuevo no se pegó"


func test_pared_no_repega_tras_agotarse() -> Variant:
	var p := _wall_player(_press())
	p.step()
	p.input_source = ReplayInput.new()
	for i in 30:
		p.step()
	var got := [p.character.wall_jump.stuck, p.jumping]
	var res: Variant = "tick 31: %s; esperado [false, false]" % str(got)
	if got == [false, false]:
		res = _no_restick(p)
	p.free()
	return res


func test_pared_no_repega_tras_separarse() -> Variant:
	var p := _wall_player(_press())
	p.step()
	p.input_source = ReplayInput.new()
	p.x_sub -= 20 << 8
	p.step()
	var got := [p.character.wall_jump.stuck, p.jumping]
	p.x_sub += 20 << 8
	var res: Variant = "al separarse: %s; esperado [false, false]" % str(got)
	if got == [false, false]:
		res = _no_restick(p)
	p.free()
	return res


# Sin pulsación nueva de salto no se pega (ni sin pulsar ni manteniéndolo).
func test_pared_requiere_salto_pulsado() -> Variant:
	var p := _wall_player(ReplayInput.new())
	for i in 3:
		p.step()
	var got_none: bool = p.character.wall_jump.stuck
	p.free()
	if got_none:
		return "se pegó sin salto"
	var q := _wall_player(_held(3))
	for i in 3:
		q.step()
	var got_held: bool = q.character.wall_jump.stuck
	q.free()
	return true if not got_held else "se pegó con salto sostenido sin nueva pulsación"


# El sensor que toca el borde de cámara no pega (#595/#596). Rectángulo del
# sensor derecho en x = 309: 319..321; del izquierdo en x = 362: 350..352.
func test_pared_borde_de_camara_no_pega() -> Variant:
	var got := []
	for right_wall in [true, false]:
		var p := _wall_player(_press(), right_wall)
		var rects: Array = []
		p.wall_edge_query = func(rect: Rect2i) -> bool:
			rects.append(rect)
			return true
		p.step()
		var x0 := 319 if right_wall else 350
		got.append([p.character.wall_jump.stuck, rects.has(Rect2i(x0, 86, 3, 28))])
		p.free()
	var want := [[false, true], [false, true]]
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


# Borde de cámara del Level: mapa de 2048 px, solo izquierda y derecha.
func test_pared_level_borde_de_camara() -> Variant:
	var lv := Level.new()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(H.flat_floor_map())
	var got := [
		lv.touches_camera_edge(Rect2i(0, 50, 3, 28)),
		lv.touches_camera_edge(Rect2i(1, 50, 3, 28)),
		lv.touches_camera_edge(Rect2i(2045, 50, 3, 28)),
		lv.touches_camera_edge(Rect2i(2044, 50, 3, 28)),
		lv.touches_camera_edge(Rect2i(500, 0, 3, 28)),
	]
	lv.free()
	var want := [true, false, true, false, false]
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


# Documenta el comportamiento actual (como el original, sin filtro de ángulo):
# en una pendiente de 45 grados también se pega. Decisión pendiente en
# docs/DECISIONES.md.
func test_pared_en_pendiente_45_se_pega() -> Variant:
	var m := H.flat_floor_map()
	var slope := m.add_tile(H.make_tile(range(1, 17), 0xE0))
	m.fill_rect(20, 0, 2, 10, slope)
	var p := H.make_air_player(m, _press(), 312 << 8, 108 << 8, 0, 0)
	p.step()
	var got := [p.character.wall_jump.stuck, p.character.wall_jump.counter]
	p.free()
	return true if got == [true, 30] else "%s; esperado [true, 30]" % str(got)


# --- Chaos dash -----------------------------------------------------------------

## Corre ticks con derecha sostenida y gsp = speed puesto antes de cada tick.
static func _dash_run(speed: int, ticks: int, log_out: Array) -> Player:
	var r := ReplayInput.new().add(_is(false, true, false, false, false, false), ticks)
	var p := H.make_player(H.flat_floor_map(), r)
	log_out.append(_watch(p))
	for i in ticks:
		p.gsp = speed
		p.step()
	return p


# 100 ticks a 0x0500 no disparan; el 101 sí (gsp = max(x6/5, 0x0A00)).
func test_chaos_100_no_101_si() -> Variant:
	var l100 := []
	var p := _dash_run(0x500, 100, l100)
	var a := [p.character.chaos_dash.counter, p.character.chaos_dash.fired, l100[0].count_sound("dash")]
	p.free()
	if a != [100, false, 0]:
		return "100 ticks: %s; esperado [100, false, 0]" % str(a)
	var l101 := []
	var q := _dash_run(0x500, 101, l101)
	var b := [q.character.chaos_dash.counter, q.character.chaos_dash.fired, l101[0].count_sound("dash"), l101[0].count_effect("Peel Out Boom"), q.gsp]
	q.free()
	var want := [101, true, 1, 1, 0x0A00]
	return true if b == want else "101 ticks: %s; esperado %s" % [str(b), str(want)]


# Una vez por racha; vuelve a disparar tras bajar de 0x0500 y volver a subir.
func test_chaos_una_vez_por_racha() -> Variant:
	var r := ReplayInput.new().add(_is(false, true, false, false, false, false), 400)
	var p := H.make_player(H.flat_floor_map(), r)
	var log := _watch(p)
	for i in 150:
		p.gsp = 0x500
		p.step()
	var first := log.count_sound("dash")
	# Baja de 0x0500: el contador vuelve a 0 y se rearma.
	p.gsp = 0x100
	p.step()
	var reset := [p.character.chaos_dash.counter, p.character.chaos_dash.fired]
	for i in 101:
		p.gsp = 0x500
		p.step()
	var second := log.count_sound("dash")
	p.free()
	if first != 1:
		return "tras 150 ticks sonó %d veces; esperado 1" % first
	if reset != [0, false]:
		return "tras bajar: %s; esperado [0, false]" % str(reset)
	return true if second == 2 else "tras la 2.ª racha sonó %d veces; esperado 2" % second


# El valor final respeta el máximo: 0x1000 * 6/5 = 0x1333 > 0x0A00; en negativo igual.
func test_chaos_respeta_el_maximo() -> Variant:
	var l := []
	var p := _dash_run(0x1000, 101, l)
	var fast := p.gsp
	p.free()
	var r := ReplayInput.new().add(_is(true, false, false, false, false, false), 101)
	var q := H.make_player(H.flat_floor_map(), r)
	q.set_pixel_position(1900, 140)
	q.facing_left = true
	for i in 101:
		q.gsp = -0x500
		q.step()
	var neg := q.gsp
	q.free()
	if fast != 0x1333:
		return "rápido: %d; esperado %d" % [fast, 0x1333]
	return true if neg == -0x0A00 else "negativo: %d; esperado %d" % [neg, -0x0A00]


# El destello "starl 4" sale cada 2 ticks con el contador > 100 (30 ms de Fusion).
func test_chaos_destello() -> Variant:
	var l := []
	var p := _dash_run(0x500, 111, l)
	var stars: int = l[0].count_effect("starl 4")
	p.free()
	# Ticks con contador > 100: 101..111 (11 ticks) -> los pares del frame_count.
	return true if stars >= 5 and stars <= 6 else "destellos %d; esperado 5 o 6" % stars


# Desfase y dirección de cada efecto. Peel-out mirando a la izquierda: polvo en
# (0, 16) y "Peel Out Boom" en (0, 0). Chaos dash: "starl 4" sin desfase.
func test_efectos_desfase_y_direccion() -> Variant:
	var r := _charge(80, true)
	var log: Log = r[1]
	var p: Player = r[0]
	p.free()
	var got := [log.args_of("Effects_Dust01"), log.args_of("Peel Out Boom")]
	var want := [[[Vector2i(0, 16), true]], [[Vector2i.ZERO, true]]]
	if got != want:
		return "peel-out: %s; esperado %s" % [str(got), str(want)]
	var l := []
	var q := _dash_run(0x500, 111, l)
	q.free()
	var star: Array = l[0].args_of("starl 4")
	return true if star == [[Vector2i.ZERO, false]] else "starl 4: %s" % str(star)


# A634: Random(40) - 20 en cada eje en la demo de 2007, de -20 a +19 px alrededor del jugador.
func test_chaos_rango_del_destello() -> Variant:
	var got := [C.CHAOS_DASH_STAR_OFFSET, C.CHAOS_DASH_STAR_OFFSET + C.CHAOS_DASH_STAR_SPREAD - 1]
	return true if got == [-20, 19] else "rango %s; esperado [-20, 19]" % str(got)


# --- Enlace con el Level --------------------------------------------------------

# load_map + add_player da al jugador la consulta del borde; remove_player la quita.
func test_level_enlaza_y_suelta_la_consulta() -> Variant:
	var lv := Level.new()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(_wall_map())
	var p := lv.add_player(_held(1), 100, 140)
	var linked: bool = p.wall_edge_query == Callable(lv, "touches_camera_edge")
	# Por el enlace: el borde del mapa responde que sí y el interior que no.
	var edge: bool = linked and bool(p.wall_edge_query.call(Rect2i(0, 0, 3, 28)))
	var inside: bool = linked and bool(p.wall_edge_query.call(Rect2i(319, 86, 3, 28)))
	lv.remove_player(p)
	var after := p.wall_edge_query == Callable()
	p.free()
	lv.free()
	var got := [linked, edge, inside, after]
	var want := [true, true, false, true]
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


# Recargar el nivel (_clear_objects) no deja estado de A17 en sus jugadores y
# conserva el enlace.
func test_level_recarga_limpia_habilidades() -> Variant:
	var lv := Level.new()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(H.flat_floor_map())
	var p := lv.add_player(ReplayInput.new(), 64, 140)
	_dirty_abilities(p)
	lv.load_map(H.flat_floor_map())
	var got := _abilities(p)
	var linked := p.wall_edge_query.is_valid()
	lv.free()
	if got != _CLEAN_ABILITIES:
		return "%s; esperado %s" % [str(got), str(_CLEAN_ABILITIES)]
	return true if linked else "perdió la consulta del borde al recargar"


const _CLEAN_ABILITIES := [false, 0, false, 0, 0, 0, false]


static func _dirty_abilities(p: Player) -> void:
	p.character.peelout.active =true
	p.character.peelout.counter = 50
	p.character.wall_jump.stuck = true
	p.character.wall_jump.counter = 10
	p.character.wall_jump.side = 1
	p.character.chaos_dash.counter = 90
	p.character.chaos_dash.fired = true


static func _abilities(p: Player) -> Array:
	return [p.character.peelout.active, p.character.peelout.counter, p.character.wall_jump.stuck, p.character.wall_jump.counter,
		p.character.wall_jump.side, p.character.chaos_dash.counter, p.character.chaos_dash.fired]


# Reaparecer (sin ningún step() previo con dead) reinicia las tres habilidades.
func test_respawn_limpia_habilidades() -> Variant:
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	_dirty_abilities(p)
	PlayerHealth.respawn(p, 64, 140)
	var got := _abilities(p)
	p.free()
	return true if got == _CLEAN_ABILITIES else "%s; esperado %s" % [str(got), str(_CLEAN_ABILITIES)]


# En el aire cuenta xsp (B es la velocidad X en el aire en el original).
func test_chaos_cuenta_en_el_aire() -> Variant:
	var r := ReplayInput.new()
	var p := H.make_air_player(H.flat_floor_map(), r, 64 << 8, 20 << 8, 0x500, 0)
	p.step()
	var a: int = p.character.chaos_dash.counter
	p.xsp = 0x100
	p.step()
	var b: int = p.character.chaos_dash.counter
	p.free()
	return true if (a == 1 and b == 0) else "contadores %d, %d; esperado 1, 0" % [a, b]


# --- Animaciones ----------------------------------------------------------------

func test_anim_peelout_por_contador() -> Variant:
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	p.character.peelout.active =true
	var casos := [
		[1, 1, 20], [39, 1, 29], [40, 1, 30],
		[41, 2, 70], [80, 2, 70],
		[81, 29, 55], [100, 29, 55],
	]
	for c in casos:
		p.character.peelout.counter = c[0]
		var a := PlayerAnimator.anim_for(p)
		var s := PlayerAnimator.anim_speed(p, a, 55)
		if a != c[1] or s != c[2]:
			var msg := "contador %d: anim %d vel %d; esperado %d, %d" % [c[0], a, s, c[1], c[2]]
			p.free()
			return msg
	p.free()
	return true


func test_anim_pegado_a_la_pared() -> Variant:
	var p := H.make_air_player(H.flat_floor_map(), ReplayInput.new(), 64 << 8, 20 << 8, 0, 0)
	p.character.wall_jump.stuck = true
	var a := PlayerAnimator.anim_for(p)
	p.character.wall_jump.stuck = false
	var b := PlayerAnimator.anim_for(p)
	p.free()
	if a != 28:
		return "pegado: anim %d; esperado 28" % a
	return true if b == 7 else "tras soltar: anim %d; esperado 7 (bola)" % b


# Tras soltar el peel-out, la carrera rápida (anim 29) sale sola por la velocidad.
func test_anim_peelout_tras_soltar() -> Variant:
	var r := _charge(80)
	var p: Player = r[0]
	var a := PlayerAnimator.anim_for(p)
	p.free()
	return true if a == 29 else "anim %d; esperado 29" % a
