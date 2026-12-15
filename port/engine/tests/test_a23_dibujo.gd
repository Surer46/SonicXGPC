extends RefCounted
## A23: dos correcciones de dibujo (pies de Sonic y fondo con parallax).
## Los valores esperados salen del suelo de prueba, de los radios de Sonic 2 y
## de las capturas del original (vista de 427 px).

const H := preload("res://engine/tests/helpers.gd")
const SESSION := preload("res://engine/replay/replay_session.tscn")
const PARALLAX_SCRIPT := preload("res://engine/presentation/level/level_parallax.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const C = preload("res://engine/physics_constants.gd")
const LAYOUT_1 := "res://assets/final_fall/layout/act1.json"
## A24: la vista de 16:9, la de las capturas del original.
const SCREEN := Vector2i(427, 224)
## Primera fila sólida de H.flat_floor_map().
const FLOOR := 160


## Primera fila libre bajo el último píxel opaco del sprite, en el mundo (sin
## rotación). Con los pies en el suelo vale FLOOR.
static func _feet(p: Player, a: PlayerAnimator) -> int:
	var used := a.sprite.texture.get_image().get_used_rect()
	return p.pixel_y() + int(a.sprite.position.y) + int(a.sprite.offset.y) + used.end.y


## Corre input en el suelo plano y revisa los pies en los últimos check ticks,
## que deben estar en la animación anim. mirror = mirando a la izquierda.
static func _pose(input: ReplayInput, anim: int, check: int, mirror := false, setup := Callable()) -> String:
	var p := H.make_player(H.flat_floor_map(), input)
	p.set_pixel_position(1000, 140)
	if mirror:
		p.facing_left = true
	if setup.is_valid():
		setup.call(p)
	var a := p.get_node("Animator") as PlayerAnimator
	var error := ""
	var total := input.frames.size()
	for i in total:
		p.step()
		a.tick()
		if i < total - check:
			continue
		var feet := _feet(p, a)
		if a.anim != anim or not p.grounded or a.drawn_direction() != (16 if mirror else 0) \
				or absi(feet - FLOOR) > 1:
			error = "anim %d (esperada %d) dir %d, tick %d: pies en %d, suelo %d (radio %d, desplazamiento %d)" % [
				a.anim, anim, a.drawn_direction(), i + 1, feet, FLOOR, p.height_radius, a.foot_offset]
			break
	p.free()
	return error


static func _still(frames: int) -> ReplayInput:
	return ReplayInput.new().add(InputState.make(), frames)


## Correr hacia un lado y agacharse: queda rodando.
static func _roll(mirror: bool) -> ReplayInput:
	var run := InputState.make(mirror, not mirror)
	return ReplayInput.new().add(run, 60).add(InputState.make(false, false, false, true), 20)


# a) De pie en suelo plano, con todas las imágenes de la espera.
func test_a_de_pie() -> Variant:
	var error := _pose(_still(200), PlayerAnimator.ANIM_IDLE, 190)
	return true if error == "" else error


# b) En bola (radio 14) y agachado.
func test_b_bola_y_agachado() -> Variant:
	var error := _pose(_roll(false), PlayerAnimator.ANIM_ROLL, 12)
	if error == "":
		error = _pose(ReplayInput.new().add(InputState.make(false, false, false, true), 40),
			PlayerAnimator.ANIM_DUCK, 30)
	return true if error == "" else error


# c) Mirando a la izquierda: de pie, en bola y agachado.
func test_c_mirando_a_la_izquierda() -> Variant:
	var error := _pose(_still(60), PlayerAnimator.ANIM_IDLE, 40, true)
	if error == "":
		error = _pose(_roll(true), PlayerAnimator.ANIM_ROLL, 12, true)
	if error == "":
		error = _pose(ReplayInput.new().add(InputState.make(false, false, false, true), 40),
			PlayerAnimator.ANIM_DUCK, 30, true)
	return true if error == "" else error


# Correr, empujar y equilibrio, a los dos lados.
func test_corriendo_empujando_y_en_equilibrio() -> Variant:
	for mirror: bool in [false, true]:
		var side := "izquierda" if mirror else "derecha"
		# 6 px/tick: animación de correr.
		var fast := func(p: Player) -> void: p.gsp = (-6 if mirror else 6) * 256
		var run := ReplayInput.new().add(InputState.make(mirror, not mirror), 10)
		var error := _pose(run, PlayerAnimator.ANIM_RUN, 8, mirror, fast)
		if error != "":
			return "correr a la %s: %s" % [side, error]
		error = _push(mirror)
		if error != "":
			return "empujar a la %s: %s" % [side, error]
		# El suelo acaba en x = 1024, con el centro del jugador ya fuera.
		var edge := func(p: Player) -> void:
			p.collision_map.fill_rect(0 if mirror else 64, 10, 64, 6, LevelCollisionMap.EMPTY)
			p.set_pixel_position(1020 if mirror else 1028, 140)
		var anim := PlayerAnimator.ANIM_BALANCE_LEFT if mirror else PlayerAnimator.ANIM_BALANCE_RIGHT
		error = _pose(_still(60), anim, 30, mirror, edge)
		if error != "":
			return "equilibrio a la %s: %s" % [side, error]
	return true


## Empujar una pared de dos celdas. Aparte de _pose() porque la anim 24 solo
## tiene la dirección 0 (dibujada hacia la izquierda) y porque la pose se alterna
## con la de caminar mientras gsp vuelve a crecer: se revisan los ticks en los
## que sale, y tiene que salir alguna vez.
static func _push(mirror: bool) -> String:
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new().add(InputState.make(mirror, not mirror), 90))
	p.set_pixel_position(1000, 140)
	p.collision_map.fill_rect(61 if mirror else 64, 8, 1, 2, p.collision_map.add_tile(TileCollision.make_full()))
	var a := p.get_node("Animator") as PlayerAnimator
	var anim := PlayerAnimator.ANIM_PUSH_LEFT if mirror else PlayerAnimator.ANIM_PUSH_RIGHT
	var seen := 0
	var error := ""
	for i in 90:
		p.step()
		a.tick()
		if a.anim != anim:
			continue
		seen += 1
		if absi(_feet(p, a) - FLOOR) > 1:
			error = "tick %d: pies en %d" % [i + 1, _feet(p, a)]
	p.free()
	if seen == 0:
		return "no salió la anim %d" % anim
	return error


# El desplazamiento por pose: radio + 1 - borde inferior de la animación.
func test_tabla_de_desplazamientos() -> Variant:
	var data := PlayerAnimationData.for_object(PlayerAnimator.SONIC_OBJECT_HANDLE)
	var p := H.make_player(H.flat_floor_map(), null)
	var got := []
	# [animación, radio]
	for c: Array in [[0, 19], [1, 19], [2, 19], [29, 19], [7, 14], [10, 19], [13, 19], [8, 19], [14, 19], [28, 19]]:
		p.height_radius = c[1]
		got.append(PlayerAnimator.foot_offset_for(p, c[0], data.get_direction(c[0], 0)))
	p.free()
	var want := [6, 6, 6, 5, 0, 6, 6, 3, 1, 0]
	if got != want:
		return "desplazamientos: %s esperado %s" % [str(got), str(want)]
	return true


## Nivel sin mapa: solo la cámara, como en test_a18b_parallax.
static func _level(cam_x: int) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = SCREEN
	lv._ensure_camera()
	lv.camera.cam_x = cam_x
	lv.camera.cam_y = 1936
	return lv


# d) La columna dorada ("Level_Parallax_Piece 4", columnas 401..433 y 512..544
# de la imagen 5702) en tres posiciones de la cámara de 16:9 (A24: izq = cámara).
#  - 973 (tick 1200 del replay en 4:3, 1026, menos 53): X = int(973 - 223.79) =
#    749; el borde derecho queda en 749 + 433 = 1182, a 22 px del borde del
#    césped (1204).
#  - 835 y 556: capturas s052 y s008 del original, donde la columna derecha
#    empieza en x = 320 y 384 de la pantalla de 427 px.
func test_d_columna_en_su_sitio() -> Variant:
	var px: Node2D = PARALLAX_SCRIPT.new()
	px.build(LAYOUT_1, C.FRAME_FINAL_FALL_1)
	var piece = px.piece("Level_Parallax_Piece 4")
	var image: Image = piece.sprite.texture.get_image()
	var edges := [image.get_pixel(400, 200).a, image.get_pixel(401, 200).a,
		image.get_pixel(432, 200).a, image.get_pixel(433, 200).a]
	var got := []
	for cam_x: int in [973, 835, 556]:
		var lv := _level(cam_x)
		px.step(lv)
		got.append(int(piece.sprite.position.x))
		lv.free()
	# Borde izquierdo de la columna 512 en la pantalla original.
	var screen_s052 := int(got[1]) + 512 - 835
	var screen_s008 := int(got[2]) + 512 - 556
	# A24: ni 427 ni 320 (los dos modos del original) llevan margen.
	var start := [px.original_left(20, 320), px.original_left(1026, 427), px.original_left(11680, 320)]
	px.free()
	if edges != [0.0, 1.0, 1.0, 0.0]:
		return "la columna ya no está en 401..433: %s" % str(edges)
	if got != [749, 642, 428]:
		return "X de la pieza: %s esperado [749, 642, 428]" % str(got)
	if absi(screen_s052 - 320) > 1 or absi(screen_s008 - 384) > 1:
		return "frente al original: s052 %d (320), s008 %d (384)" % [screen_s052, screen_s008]
	if start != [20, 1026, 11680]:
		return "topes de izq: %s" % str(start)
	return true


# e) El replay de ejemplo, con todo el dibujo, acaba en su hash y su posición.
func test_e_replay_de_ejemplo_no_cambia() -> Variant:
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr")
	var s: Node = SESSION.instantiate()
	if not s.start(PackedStringArray(["--replay", path]), true):
		var why: String = s.error_message
		s.free()
		return why
	var a := s.player.get_node("Animator") as PlayerAnimator
	for i in s.file.frames.size():
		s.level.tick()
		a.tick()
	var got := [s.result, s.player.pixel_x(), s.player.pixel_y()]
	s.free()
	if got != ["REPLAY OK", 1186, 2032]:
		return "replay: %s" % str(got)
	return true
