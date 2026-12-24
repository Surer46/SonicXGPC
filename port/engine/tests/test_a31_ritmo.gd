extends RefCounted
## A31: ritmo de las animaciones de caminar, correr y peel-out
## (docs/DECISIONES.md, sección A31). Los valores esperados salen de las tablas
## de esa sección, no del animador.

const H := preload("res://engine/tests/helpers.gd")
const SESSION := preload("res://engine/replay/replay_session.tscn")

const SPEEDS_PX: Array[int] = [1, 2, 4, 6, 8, 10, 12]
## A31b: mínimo(original, Sonic 2/3). 0 = manda el acumulador del original.
const NEW_WALK_TICKS: Array[int] = [8, 0, 0, 0, 1, 1, 1]
const NEW_RUN_TICKS: Array[int] = [0, 0, 0, 3, 1, 1, 1]
const NEW_ROLL_TICKS: Array[int] = [4, 3, 1, 1, 1, 1, 1]
## Original: velocidades de Fusion (100 = una imagen por tick).
const WALK_SPEEDS: Array[int] = [12, 17, 27, 37, 47, 57, 67]
const RUN_SPEEDS: Array[int] = [19, 21, 25, 29, 33, 37, 41]
const ROLL_SPEEDS: Array[int] = [23, 26, 32, 38, 44, 50, 56]
## Carga del peel-out: tick, animación, ticks nuevos (0 = original) y velocidad original.
const PEELOUT_TABLE := [
	[1, 1, 0, 20], [20, 1, 0, 25], [40, 1, 3, 30], [41, 2, 0, 70],
	[47, 2, 0, 70], [54, 2, 1, 70], [60, 2, 1, 70], [80, 2, 1, 70], [81, 29, 1, 40],
]
const EXAMPLE_HASH := 134400618


static func _runner(gsp: int) -> Player:
	var p := H.make_player(H.flat_floor_map(), null)
	p.gsp = gsp
	return p


## Llamadas a tick() posteriores a la del cambio en las que cambia la imagen.
## classic elige la rotación clásica; el ritmo es el mismo en ambos modos (A285).
static func _changes(gsp: int, classic: bool, count: int) -> Array:
	var p := _runner(gsp)
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_rotation = classic
	a.tick()
	var out := []
	var last := a.frame
	var t := 0
	while out.size() < count and t < 200:
		t += 1
		a.tick()
		if a.frame != last:
			out.append(t)
			last = a.frame
	p.free()
	return out


# a) Para cada velocidad, ticks por imagen <= ritmo original en caminar, correr,
# carrera rápida, bola y peel-out.
func test_a_nunca_mas_lento_que_clasico() -> Variant:
	var p := _runner(0)
	var data := PlayerAnimationData.for_object(PlayerAnimator.SONIC_OBJECT_HANDLE)
	var error := ""
	for index: int in [1, 2, 29, 7]:
		var json_speed := data.get_direction(index, 0).speed
		for gsp in range(0, 16 * 256 + 1, 64):
			p.gsp = gsp
			var classic_speed := clampi(PlayerAnimator.anim_speed(p, index, json_speed), 1, PlayerAnimator.SPEED_MAX)
			var classic_ticks := float(PlayerAnimator.FRAME_STEP) / float(classic_speed)
			var n := PlayerAnimator.anim_ticks(p, index, json_speed)
			var new_ticks := float(n) if n > 0 else classic_ticks
			if new_ticks > classic_ticks + 0.0001:
				error = "anim %d, gsp %d: nuevo %.2f > clásico %.2f" % [index, gsp, new_ticks, classic_ticks]
				break
		if error != "":
			break
	if error == "":
		p.gsp = 0
		p.character.peelout.active = true
		for c in range(1, 101):
			p.character.peelout.counter = c
			var index := PlayerAnimator.anim_for(p)
			var json_speed := data.get_direction(index, 0).speed
			var classic_speed := clampi(PlayerAnimator.anim_speed(p, index, json_speed), 1, PlayerAnimator.SPEED_MAX)
			var classic_ticks := float(PlayerAnimator.FRAME_STEP) / float(classic_speed)
			var n := PlayerAnimator.anim_ticks(p, index, json_speed)
			var new_ticks := float(n) if n > 0 else classic_ticks
			if new_ticks > classic_ticks + 0.0001:
				error = "peel-out tick %d (anim %d): nuevo %.2f > clásico %.2f" % [c, index, new_ticks, classic_ticks]
				break
	p.free()
	return true if error == "" else error


# b) Tabla exacta, para caminar, correr, rápida y bola.
func test_b_tabla_de_ritmo() -> Variant:
	var p := _runner(0)
	var data := PlayerAnimationData.for_object(PlayerAnimator.SONIC_OBJECT_HANDLE)
	var error := ""
	# A 0 px/tick: caminar 9, bola 5.
	if PlayerAnimator.anim_ticks(p, 1) != 9 or PlayerAnimator.anim_ticks(p, 7) != 5:
		error = "0 px: caminar=%d (esp 9), bola=%d (esp 5)" % [
			PlayerAnimator.anim_ticks(p, 1), PlayerAnimator.anim_ticks(p, 7)]
	for i in SPEEDS_PX.size():
		if error != "":
			break
		p.gsp = -SPEEDS_PX[i] * 256
		for index: int in [1, 2, 29, 7]:
			var json_speed := data.get_direction(index, 0).speed
			var got := [
				PlayerAnimator.anim_ticks(p, index, json_speed),
				PlayerAnimator.anim_speed(p, index, json_speed),
			]
			var speeds := WALK_SPEEDS if index == 1 else (ROLL_SPEEDS if index == 7 else RUN_SPEEDS)
			var paced := NEW_ROLL_TICKS[i] if index == 7 else (NEW_WALK_TICKS[i] if index == 1 else NEW_RUN_TICKS[i])
			var want := [paced, speeds[i]]
			if got != want:
				error = "%d px, anim %d: %s, esperado %s" % [SPEEDS_PX[i], index, str(got), str(want)]
	p.free()
	return true if error == "" else error


# b) Lo mismo medido en el dibujo, con la animación que toca a cada velocidad.
func test_b_ritmo_dibujado() -> Variant:
	for i in SPEEDS_PX.size():
		var px := SPEEDS_PX[i]
		var speed: int = WALK_SPEEDS[i] if px < 6 else RUN_SPEEDS[i]
		var fallback_want := []
		for k in range(1, 5):
			fallback_want.append((100 * k + speed - 1) / speed)
		var n: int = NEW_WALK_TICKS[i] if px < 6 else NEW_RUN_TICKS[i]
		var new_want := [n, 2 * n, 3 * n, 4 * n] if n > 0 else fallback_want
		# A286: a 6 px/tick correr dura un ciclo de 12 ticks repartido entre sus
		# 8 imágenes (velocidad 67 en el acumulador): las 4 primeras cambian en
		# los ticks 2, 3, 5 y 6. A 8 px o más el tope da una imagen por tick.
		if px == 6:
			new_want = [2, 3, 5, 6]
		for classic: bool in [false, true]:
			var got := _changes(px * 256, classic, 4)
			if got != new_want:
				return "%s, %d px: cambios %s, esperado %s" % [
					"clásico" if classic else "suave", px, str(got), str(new_want)]
	return true


# b) A más velocidad, menos ticks por imagen (o los mismos), nunca menos de 1.
func test_b_monotono_y_minimo_uno() -> Variant:
	var p := _runner(0)
	var error := ""
	for index: int in [1, 2, 29, 7]:
		var previous := 1000.0
		for gsp in range(0, 16 * 256 + 1, 64):
			p.gsp = gsp
			var n := PlayerAnimator.anim_ticks(p, index)
			var eff := float(n) if n > 0 else 100.0 / float(PlayerAnimator.anim_speed(p, index, 40))
			if eff < 1.0 or eff > previous + 0.0001:
				error = "anim %d, gsp %d: %.2f ticks tras %.2f" % [index, gsp, eff, previous]
			previous = eff
		if absf(previous - 1.0) > 0.0001:
			error = "anim %d a 16 px: %.2f ticks, esperado 1" % [index, previous]
	p.free()
	if error != "":
		return error
	var slower := 1000
	for px in range(1, 13):
		var first: int = _changes(px * 256, false, 1)[0]  # ritmo igual en ambos modos
		if first < 1 or first > slower:
			return "dibujado a %d px: %d ticks tras %d" % [px, first, slower]
		slower = first
	return true


# A286: correr usa el acumulador; las animaciones de ticks (caminar, bola,
# spindash) siguen fijando la duración al empezar la imagen.
func test_la_duracion_no_cambia_a_mitad_de_imagen() -> Variant:
	var p := _runner(6 * 256)
	var a := p.get_node("Animator") as PlayerAnimator
	a.tick()  # elige correr: la imagen 0 sale este tick sin avanzar
	a.tick()  # suma 67 al acumulador (ciclo de 12 ticks entre 8 imágenes)
	p.gsp = 7 * 256  # correr a 7 px: espera 2, velocidad 100
	var changes := []
	var last := a.frame
	for t in range(2, 9):
		a.tick()
		if a.frame != last:
			changes.append(t)
			last = a.frame
	p.free()
	# Desde 67 en el acumulador, a 100 cada tick cambia de imagen en t=2..8.
	return true if changes == [2, 3, 4, 5, 6, 7, 8] else "cambios %s, esperado [2, 3, 4, 5, 6, 7, 8]" % str(changes)


# c) Peel-out: la tabla por tick de carga.
func test_c_tabla_del_peelout() -> Variant:
	var p := _runner(0)
	p.character.peelout.active = true
	var error := ""
	for row: Array in PEELOUT_TABLE:
		p.character.peelout.counter = row[0]
		var index := PlayerAnimator.anim_for(p)
		var json_speed := 40 if index == 29 else 10
		var got := [row[0], index, PlayerAnimator.anim_ticks(p, index, json_speed),
			PlayerAnimator.anim_speed(p, index, json_speed)]
		if got != row:
			error = "carga: %s, esperado %s" % [str(got), str(row)]
	p.free()
	return true if error == "" else error


# c) Con una carga real y la carga llena, una imagen nueva cada tick.
func test_c_carga_llena_un_tick_por_imagen() -> Variant:
	var r := ReplayInput.new()
	r.add(InputState.make(false, false, true, false, true, true), 1)
	r.add(InputState.make(false, false, true), 129)
	var p := H.make_player(H.flat_floor_map(), r)
	var a := p.get_node("Animator") as PlayerAnimator
	var error := ""
	var full := 0
	for i in 130:
		p.step()
		var before := [a.anim, a.frame]
		a.tick()
		# Carga llena: contador > 80. El tick del cambio de animación no avanza.
		if p.character.peelout.counter > 81:
			full += 1
			if a.anim != 29 or before[0] != 29 or a.frame == before[1]:
				error = "carga %d: anim %d, imagen %d -> %d" % [p.character.peelout.counter, a.anim, before[1], a.frame]
				break
	p.free()
	if error != "":
		return error
	return true if full > 40 else "solo %d ticks con la carga llena" % full


# c) Spindash: 1 tick por imagen siempre, desde el primer tick (incluso con carga 0).
func test_c_spindash_un_tick_por_imagen() -> Variant:
	var p := _runner(0)
	p.spindash = true
	for charge: int in [0, 0x200, 0x400, 0x800]:
		p.spindash_counter = charge
		if PlayerAnimator.anim_ticks(p, PlayerAnimator.ANIM_SPINDASH, 20) != 1:
			p.free()
			return "spindash carga %d: anim_ticks != 1" % charge
	p.spindash_counter = 0
	var a := p.get_node("Animator") as PlayerAnimator
	a.tick()  # primer tick: elige anim 13, frame 0, frame_hold = 1
	if a.anim != PlayerAnimator.ANIM_SPINDASH or a.frame != 0 or a.frame_hold != 1:
		var msg := "primer tick spindash: anim %d, frame %d, hold %d" % [a.anim, a.frame, a.frame_hold]
		p.free()
		return msg
	var prev := a.frame
	for t in range(2, 12):
		a.tick()
		if a.anim != PlayerAnimator.ANIM_SPINDASH or a.frame == prev:
			var msg := "spindash tick %d: anim %d, frame %d -> %d" % [t, a.anim, prev, a.frame]
			p.free()
			return msg
		prev = a.frame
	p.free()
	return true


## Estados del recorrido de d): [ticks, gsp en px, rodando, contador de carga, spindash, carga spindash].
static func _script_states() -> Array:
	var out := []
	for s: Array in [[20, 1, false], [20, 4, false], [20, 7, false], [20, 11, false], [20, 5, true]]:
		for i in s[0]:
			out.append([s[1] * 256, s[2], 0, false, 0])
	for i in 15:
		out.append([0, false, 0, true, 0])
	for i in 15:
		out.append([0, false, 0, true, 0x600])
	for c in range(1, 101):
		out.append([0, false, c, false, 0])
	return out


# d) El modo clásico dibuja el mismo ritmo (A285): imagen y acumulador iguales
# que en modo suave en el recorrido de estados.
func test_d_modo_clasico_mismo_ritmo_que_suave() -> Variant:
	var p := _runner(0)
	var a := p.get_node("Animator") as PlayerAnimator
	var smooth := _runner(0)
	var b := smooth.get_node("Animator") as PlayerAnimator
	a.classic_rotation = true
	var error := ""
	var t := 0
	for s: Array in _script_states():
		t += 1
		for pl: Player in [p, smooth]:
			pl.gsp = s[0]
			pl.rolling = s[1]
			pl.character.peelout.active = s[2] > 0
			pl.character.peelout.counter = s[2]
			pl.spindash = s[3]
			pl.spindash_counter = s[4]
		a.tick()
		b.tick()
		var got := [a.anim, a.frame, a.accumulator]
		var want := [b.anim, b.frame, b.accumulator]
		if got != want:
			error = "tick %d: %s, suave %s" % [t, str(got), str(want)]
			break
	p.free()
	smooth.free()
	return true if error == "" else error


# e) El replay de ejemplo, dibujado en cualquiera de los dos modos, conserva su
# hash.
func test_e_el_hash_del_replay_no_cambia() -> Variant:
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr")
	for classic: bool in [false, true]:
		var s: Node = SESSION.instantiate()
		if not s.start(PackedStringArray(["--replay", path]), true):
			var why: String = s.error_message
			s.free()
			return why
		var a := s.player.get_node("Animator") as PlayerAnimator
		a.classic_rotation = classic
		var hash := 0
		for i in s.file.frames.size():
			s.level.tick()
			a.tick()
			hash = ReplayFile.hash_step(hash, s.player)
		var got := [s.result, hash, s.file.final_hash]
		s.free()
		if got != ["REPLAY OK", EXAMPLE_HASH, EXAMPLE_HASH]:
			return "clásico %s: resultado, hash y hash del archivo: %s" % [str(classic), str(got)]
	return true
