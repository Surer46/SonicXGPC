extends RefCounted
## Bloque A5: cámara de Sonic 2 (PixelCamera en modo nivel). s2.asm
## ScrollHoriz (L18086), ScrollVerti (L18189), Sonic_Lookup / Sonic_Duck
## (L36797 / L36811), retraso del spindash (Sonic_UpdateSpindash L37656).
##
## Esperados calculados a mano (entrega A5, sección 4). Pantalla forzada a
## 320x224: zona muerta x - camX en [144, 160]; bias vertical 96 (h/2 - 16).

const H := preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const SCREEN := Vector2i(320, 224)


static func _camera(target: Node2D, map_w: int, map_h: int) -> PixelCamera:
	var c := PixelCamera.new()
	c.screen_size_override = SCREEN
	c.set_limits_from_map(map_w, map_h)
	c.set_target(target)
	c.reset_to_target()
	return c


static func _node_at(x: int, y: int) -> Node2D:
	var n := Node2D.new()
	n.global_position = Vector2(x, y)
	return n


## Mapa alto: 128x64 celdas (2048x1024) con suelo lleno en las filas 40..63.
## Superficie en y = 640: un jugador de pie queda en y = 620.
static func _tall_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 40, 128, 24, full)
	return m


static func _player(x: int, y: int, source: InputSource, map: LevelCollisionMap = null) -> Player:
	var p: Player = H.PLAYER_SCENE.instantiate()
	p.collision_map = map if map != null else _tall_map()
	p.input_source = source
	p.set_pixel_position(x, y)
	return p


# --- Horizontal ----------------------------------------------------------------
# Target (1000, 500): camX = 1000 - 160 = 840, camY = 500 - 96 = 404.
# Se mueve 1 px/frame a la izquierda: en el frame k, x - camX = 160 - k.
# k = 1..16: d = 16 - k >= 0 y d - 16 < 0 -> zona muerta, no se mueve.
# k = 17: d = -1 -> camX 839 (sale de la zona muerta).
# Frame 18: target a x = 1500: d - 16 = 1500 - 839 - 160 = 501 -> tope 16.
# 839 + 16*31 = 1335 (frame 48); frame 49: d = 1500 - 1335 - 160 = 5 -> 1340.

func test_horizontal_zona_muerta_y_tope() -> Variant:
	var t := _node_at(1000, 500)
	var c := _camera(t, 4096, 1024)
	var xs := []
	for k in range(1, 18):
		t.global_position.x = 1000 - k
		c.tick()
		xs.append(c.cam_x)
	var dead := xs.slice(0, 16)
	t.global_position.x = 1500
	var cap := []
	for k in 32:
		c.tick()
		cap.append(c.cam_x)
	c.tick()
	var after := [c.cam_x, c.cam_y]
	c.free()
	t.free()
	for v in dead:
		if v != 840:
			return "zona muerta: %s" % str(dead)
	if xs[16] != 839:
		return "frame 17: %d, esperado 839" % xs[16]
	if [cap[0], cap[1], cap[30], cap[31]] != [855, 871, 1335, 1340] or after != [1340, 404]:
		return "tope: %s / después %s" % [str([cap[0], cap[1], cap[30], cap[31]]), str(after)]
	return true


# --- Vertical ------------------------------------------------------------------
# Jugador (sin step) en (1000, 500): camY 404. Se lleva a y = 540:
# d = 540 - 404 - 96 = 40.
# Suelo lento (inertia 0): tope 6 -> 410, 416, 422, 428, 434, 440, 444.
# Suelo rápido (inertia $800): tope 16 -> 420, 436, 444.
# Aire (ventana [-32 .. +32] alrededor del bias, u = dy + 32, a = u - 96):
#   dy 100: a = 36 en [0, 64) -> no se mueve.
#   dy 150: a = 86 -> d = 22 -> 16 (420); dy 134: d = 6 (426); dy 128: 0.
#   dy 40: a = -24 -> -16 (388); dy 56: -8 (380); dy 64: a = 0 -> quieto.

static func _vertical_run(gsp: int, grounded: bool, y0: int, frames: int) -> Array:
	var p := _player(1000, 500, ReplayInput.new())
	var c := _camera(p, 4096, 1024)
	p.set_pixel_position(1000, y0)
	p.gsp = gsp
	p.grounded = grounded
	var ys := []
	for f in frames:
		c.tick()
		ys.append(c.cam_y)
	var cx := c.cam_x
	c.free()
	p.free()
	ys.append(cx)
	return ys


func test_vertical_suelo_lento() -> Variant:
	var r := _vertical_run(0, true, 540, 8)
	if r != [410, 416, 422, 428, 434, 440, 444, 444, 840]:
		return "suelo lento: %s" % str(r)
	return true


func test_vertical_suelo_rapido() -> Variant:
	var r := _vertical_run(0x800, true, 540, 4)
	var r2 := _vertical_run(0x7FF, true, 540, 1)
	if r != [420, 436, 444, 444, 840] or r2 != [410, 840]:
		return "suelo rápido: %s / inertia $7FF: %s" % [str(r), str(r2)]
	return true


func test_vertical_aire() -> Variant:
	var inside := _vertical_run(0, false, 504, 2)
	var down := _vertical_run(0, false, 554, 4)
	var up := _vertical_run(0, false, 444, 4)
	if inside != [404, 404, 840]:
		return "aire dentro de la ventana: %s" % str(inside)
	if down != [420, 426, 426, 426, 840]:
		return "aire bajando: %s" % str(down)
	if up != [388, 380, 380, 380, 840]:
		return "aire subiendo: %s" % str(up)
	return true


# --- Mirar arriba / abajo --------------------------------------------------------
# Jugador de pie en (1000, 620) sobre el mapa alto, camY = 620 - 96 = 524.
# Arriba sostenido: el contador llega a $78 (120) en el frame 120; ese frame
# el bias pasa a +2 y la cámara (tope 2 con bias distinto del normal) sube 2:
# 522. Cada frame +2 hasta +104 (frame 120 + 51 = 171, camY 524 - 104 = 420).
# Abajo (agachado): -2 desde el frame 120 hasta -88 (frame 163, camY 612).
# Al soltar: Obj01_ResetScr, el bias vuelve 2 px por frame.

static func _look_run(up: bool, frames: int, release: int) -> Array:
	var src := ReplayInput.new().add(InputState.make(false, false, up, not up), frames)
	src.add(InputState.make(false, false), release)
	var p := _player(1000, 620, src)
	var c := _camera(p, 2048, 1024)
	var out := []
	for f in frames + release:
		p.step()
		c.tick()
		out.append([p.camera_bias_offset, c.cam_y])
	c.free()
	p.free()
	return out


func test_mirar_arriba() -> Variant:
	var r := _look_run(true, 180, 2)
	if r[0] != [0, 524] or r[118] != [0, 524] or r[119] != [2, 522] or r[120] != [4, 520]:
		return "inicio: f1 %s f119 %s f120 %s f121 %s" % [str(r[0]), str(r[118]), str(r[119]), str(r[120])]
	if r[169] != [102, 422] or r[170] != [104, 420] or r[179] != [104, 420]:
		return "final: f170 %s f171 %s f180 %s" % [str(r[169]), str(r[170]), str(r[179])]
	if r[180] != [102, 422] or r[181] != [100, 424]:
		return "al soltar: %s %s" % [str(r[180]), str(r[181])]
	return true


func test_mirar_abajo() -> Variant:
	var r := _look_run(false, 170, 0)
	if r[118] != [0, 524] or r[119] != [-2, 526]:
		return "inicio: f119 %s f120 %s" % [str(r[118]), str(r[119])]
	if r[161] != [-86, 610] or r[162] != [-88, 612] or r[169] != [-88, 612]:
		return "final: f162 %s f163 %s f170 %s" % [str(r[161]), str(r[162]), str(r[169])]
	return true


# --- Límites ------------------------------------------------------------------
# Final Fall 1 desde (381, -915): camY = max(-915 - 96, 0) = 0, camX = 221.
# Caída (ver test_a5_nivel): y(n >= 75) = (-234240 + 151256 + 4096(n - 75)) >> 8.
# Frame 103: y = 123 (dy 123, a = 59 < 64: quieto). Frame 104: y = 139,
# d = 139 - 128 = 11 -> camY 11. camX nunca se mueve (x - camX = 160).

func test_limite_arriba_final_fall() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = SCREEN
	lv.load_level("res://assets/final_fall/collision/act1.json", "res://assets/water/water.json", 9, Level.FINAL_FALL_1_START)
	lv.add_start_player(ReplayInput.new())
	var first := [lv.camera.cam_x, lv.camera.cam_y]
	var ys := []
	for f in 105:
		lv.tick()
		ys.append(lv.camera.cam_y)
	var cx := lv.camera.cam_x
	lv.free()
	if first != [221, 0] or cx != 221:
		return "cámara inicial %s / final x %d" % [str(first), cx]
	for i in 103:
		if ys[i] != 0:
			return "frame %d: camY %d, esperado 0 hasta el 103" % [i + 1, ys[i]]
	if ys[103] != 11 or ys[104] != 27:
		return "frames 104/105: %d %d, esperado 11 27" % [ys[103], ys[104]]
	return true


# Esquina inferior derecha de un mapa 12000x4000: Max 11680 / 3776.
# Target (11000, 3000): cam (10840, 2904). Se lleva a (12000, 4000).
# X: +16 por frame; frame 52: 11672; frame 53: 11688 -> se clava en 11680.
# Y (target genérico = suelo, inertia 0, tope 6): frame 145: 3774; frame 146:
# 3780 -> 3776.

func test_limite_esquina_inferior_derecha() -> Variant:
	var t := _node_at(11000, 3000)
	var c := _camera(t, 12000, 4000)
	var first := [c.cam_x, c.cam_y]
	t.global_position = Vector2(12000, 4000)
	var r := []
	for f in 150:
		c.tick()
		r.append([c.cam_x, c.cam_y])
	c.free()
	t.free()
	if first != [10840, 2904]:
		return "inicio %s" % str(first)
	if r[51][0] != 11672 or r[52][0] != 11680 or r[53][0] != 11680:
		return "x: f52 %s f53 %s f54 %s" % [str(r[51]), str(r[52]), str(r[53])]
	if r[144][1] != 3774 or r[145][1] != 3776 or r[149] != [11680, 3776]:
		return "y: f145 %s f146 %s f150 %s" % [str(r[144]), str(r[145]), str(r[149])]
	return true


# --- Cambio de target ----------------------------------------------------------
# Jugadores A (1000, 500) y B (1100, 500); cámara en A: (840, 404).
# Target -> B: d = 1100 - 840 - 160 = 100 -> 856, 872, 888, 904, 920, 936
# y en el frame 7 d = 4 -> 940. Y sin cambio (dy - bias = 0). Sin salto.

func test_cambio_de_target() -> Variant:
	var a := _player(1000, 500, ReplayInput.new())
	var b := _player(1100, 500, ReplayInput.new())
	var c := _camera(a, 4096, 1024)
	c.tick()
	var before := [c.cam_x, c.cam_y]
	c.set_target(b)
	var xs := []
	for f in 8:
		c.tick()
		xs.append(c.cam_x)
	var y := c.cam_y
	c.free()
	a.free()
	b.free()
	if before != [840, 404] or y != 404:
		return "antes %s / y %d" % [str(before), y]
	if xs != [856, 872, 888, 904, 920, 936, 940, 940]:
		return "cambio: %s" % str(xs)
	return true


# --- Retraso del spindash --------------------------------------------------------
# Jugador en (1000, 620). Frame 1 abajo (se agacha); 2 abajo + salto (empieza);
# 3 abajo (carga, contador 0); 4 suelta (R = 4): gsp $800 ->
# Horiz_scroll_delay_val = $2000 - (($800 - $800) * 2 & $1F00) = $2000.
# Frame R + k: val = $2000 - (k + 1) * $100, usa la x de hace 31 - k frames =
# la del frame R + 2k - 31, que es 1000 (quieto) mientras k <= 15.
# R + 1: SetRollSpeeds/fricción $6 -> gsp 2042, x = 1000 + 2042/256 = 1007.
# Frame R + 16 = 20: x registrada 1007 -> d - 16 = 1007 - 840 - 160 = 7 -> 847.

func test_retraso_spindash() -> Variant:
	var src := ReplayInput.new()
	src.add(InputState.make(false, false, false, true), 1)
	src.add(InputState.make(false, false, false, true, true, true), 1)
	src.add(InputState.make(false, false, false, true), 1)
	src.add(InputState.make(false, false), 40)
	var p := _player(1000, 620, src)
	var c := _camera(p, 2048, 1024)
	var xs := []
	var delay_after_release := -1
	for f in range(1, 24):
		p.step()
		if f == 4:
			delay_after_release = p.horiz_scroll_delay
		c.tick()
		xs.append(c.cam_x)
	var px5 := p.recorded_x(18)   # x del frame 5 (23 - 18)
	c.free()
	p.free()
	if delay_after_release != 0x2000:
		return "retraso al soltar: %x, esperado 2000" % delay_after_release
	if px5 != 1007:
		return "x del frame 5: %d, esperado 1007" % px5
	for i in range(0, 19):
		if xs[i] != 840:
			return "frame %d: camX %d, esperado 840 hasta el 19: %s" % [i + 1, xs[i], str(xs)]
	if xs[19] != 847:
		return "frame 20: camX %d, esperado 847" % xs[19]
	return true
