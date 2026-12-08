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
static func _changes(gsp: int, classic: bool, count: int) -> Array:
	var p := _runner(gsp)
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_pace = classic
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


# a) Tabla del punto 1 en los dos modos, para las cuatro animaciones.
func test_a_tabla_de_ritmo() -> Variant:
	var p := _runner(0)
	var data := PlayerAnimationData.for_object(PlayerAnimator.SONIC_OBJECT_HANDLE)
	var error := ""
	for i in SPEEDS_PX.size():
		p.gsp = -SPEEDS_PX[i] * 256
		for index: int in [1, 2, 29, 7]:
			var json_speed := data.get_direction(index, 0).speed
			var got := [
				PlayerAnimator.anim_ticks(p, index, false),
				PlayerAnimator.anim_ticks(p, index, true),
				PlayerAnimator.anim_speed(p, index, json_speed),
			]
			var speeds := WALK_SPEEDS if index == 1 else (ROLL_SPEEDS if index == 7 else RUN_SPEEDS)
			var paced := NEW_ROLL_TICKS[i] if index == 7 else (NEW_WALK_TICKS[i] if index == 1 else NEW_RUN_TICKS[i])
			var want := [paced, 0, speeds[i]]
			if got != want:
				error = "%d px, anim %d: %s, esperado %s" % [SPEEDS_PX[i], index, str(got), str(want)]
	p.free()
	return true if error == "" else error


# a) Lo mismo medido en el dibujo, con la animación que toca a cada velocidad.
func test_a_ritmo_dibujado() -> Variant:
	for i in SPEEDS_PX.size():
		var px := SPEEDS_PX[i]
		var speed: int = WALK_SPEEDS[i] if px < 6 else RUN_SPEEDS[i]
		var classic_want := []
		for k in range(1, 5):
			classic_want.append((100 * k + speed - 1) / speed)
		var n: int = NEW_WALK_TICKS[i] if px < 6 else NEW_RUN_TICKS[i]
		var new_want := [n, 2 * n, 3 * n, 4 * n] if n > 0 else classic_want
		var got := _changes(px * 256, false, 4)
		if got != new_want:
			return "nuevo, %d px: cambios %s, esperado %s" % [px, str(got), str(new_want)]
		got = _changes(px * 256, true, 4)
		if got != classic_want:
			return "clásico, %d px: cambios %s, esperado %s" % [px, str(got), str(classic_want)]
	return true


# b) A más velocidad, menos ticks por imagen (o los mismos), nunca menos de 1.
func test_b_monotono_y_minimo_uno() -> Variant:
	var p := _runner(0)
	var error := ""
	for index: int in [1, 2, 29]:
		var previous := 1000.0
		for gsp in range(0, 16 * 256 + 1, 64):
			p.gsp = gsp
			var n := PlayerAnimator.anim_ticks(p, index, false)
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
		var first: int = _changes(px * 256, false, 1)[0]
		if first < 1 or first > slower:
			return "dibujado a %d px: %d ticks tras %d" % [px, first, slower]
		slower = first
	return true


# La duración se fija al empezar la imagen: acelerar a mitad no la acorta.
func test_la_duracion_no_cambia_a_mitad_de_imagen() -> Variant:
	var p := _runner(6 * 256)
	var a := p.get_node("Animator") as PlayerAnimator
	a.tick()  # elige correr: la imagen 0 dura 3
	a.tick()
	p.gsp = 7 * 256  # sigue en correr; 2 ticks desde la imagen siguiente
	var changes := []
	var last := a.frame
	for t in range(2, 9):
		a.tick()
		if a.frame != last:
			changes.append(t)
			last = a.frame
	p.free()
	return true if changes == [3, 5, 7] else "cambios %s, esperado [3, 5, 7]" % str(changes)


# c) Peel-out: la tabla por tick de carga.
func test_c_tabla_del_peelout() -> Variant:
	var p := _runner(0)
	p.peelout = true
	var error := ""
	for row: Array in PEELOUT_TABLE:
		p.peelout_counter = row[0]
		var index := PlayerAnimator.anim_for(p)
		var json_speed := 40 if index == 29 else 10
		var got := [row[0], index, PlayerAnimator.anim_ticks(p, index, false),
			PlayerAnimator.anim_speed(p, index, json_speed)]
		if got != row or PlayerAnimator.anim_ticks(p, index, true) != 0:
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
		if p.peelout_counter > 81:
			full += 1
			if a.anim != 29 or before[0] != 29 or a.frame == before[1]:
				error = "carga %d: anim %d, imagen %d -> %d" % [p.peelout_counter, a.anim, before[1], a.frame]
				break
	p.free()
	if error != "":
		return error
	return true if full > 40 else "solo %d ticks con la carga llena" % full


## Estados del recorrido de d): [ticks, gsp en px, rodando, contador de carga].
static func _script_states() -> Array:
	var out := []
	for s: Array in [[20, 1, false], [20, 4, false], [20, 7, false], [20, 11, false], [20, 5, true]]:
		for i in s[0]:
			out.append([s[1] * 256, s[2], 0])
	for c in range(1, 101):
		out.append([0, false, c])
	return out


## Animación y velocidad de Fusion antes de A31 para un estado de d).
static func _old_rule(gsp: int, rolling: bool, counter: int) -> Array:
	var b := gsp / 256
	if counter > 80:
		return [29, 40]
	if counter > 40:
		return [2, 70]
	if counter > 0:
		return [1, counter / 4 + 20]
	if rolling:
		return [7, 20 + b * 3]
	if b < 6:
		return [1, 7 + b * 5]
	return [2 if b <= 7 else 29, 17 + b * 2]


# d) El modo clásico dibuja lo mismo que antes de A31, imagen y acumulador.
func test_d_modo_clasico_como_antes() -> Variant:
	if PlayerAnimator.CLASSIC_PACE_DEFAULT:
		return "el modo clásico debe estar apagado por defecto"
	var p := _runner(0)
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_pace = true
	var anim := -1
	var frame := 0
	var acc := 0
	var error := ""
	var t := 0
	for s: Array in _script_states():
		t += 1
		p.gsp = s[0]
		p.rolling = s[1]
		p.peelout = s[2] > 0
		p.peelout_counter = s[2]
		a.tick()
		var rule := _old_rule(s[0], s[1], s[2])
		if rule[0] != anim:
			anim = rule[0]
			frame = 0
			acc = 0
		else:
			acc += rule[1]
			var d := a.current_direction()
			while acc >= 100:
				acc -= 100
				frame = frame + 1 if frame + 1 < d.frame_count() else d.repeat_frame
		var got := [a.anim, a.frame, a.accumulator]
		if got != [anim, frame, acc]:
			error = "tick %d: %s, esperado %s" % [t, str(got), str([anim, frame, acc])]
			break
	p.free()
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
		a.classic_pace = classic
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
