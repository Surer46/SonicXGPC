extends RefCounted
## A286: la carrera normal (ANIM_RUN) va como Sonic 3: espera calculada con la
## velocidad entera en subpíxeles y ciclo de 4 imágenes de Sonic 3 repartido
## entre las imágenes reales de la animación (8). Solo dibujo; igual en
## ANIMATION = SMOOTH y CLASSIC.

const H := preload("res://engine/tests/helpers.gd")


static func _player(gsp: int) -> Player:
	var p := H.make_player(H.flat_floor_map(), null)
	p.grounded = true
	p.gsp = gsp
	return p


## Llamadas a tick() hasta que cambie la imagen count veces; -1 si no llega.
static func _ticks_for_changes(a: PlayerAnimator, changes: int) -> int:
	var last := a.frame
	var count := 0
	var t := 0
	while count < changes and t < 3000:
		t += 1
		a.tick()
		if a.frame != last:
			last = a.frame
			count += 1
	return t if count == changes else -1


## Llamadas a tick() hasta el siguiente cambio de imagen; -1 si no llega.
static func _wait_next_change(a: PlayerAnimator) -> int:
	var last := a.frame
	for t in range(1, 50):
		a.tick()
		if a.frame != last:
			return t
	return -1


# Un ciclo completo de ANIM_RUN dura lo mismo que en Sonic 3 (4 imágenes por
# la espera): a 6,0 px/tick la espera es (2048-1536)>>8 + 1 = 3, ciclo 12; a
# 6,05 ((2048-1548)>>8 + 1 = 2) y a 7,0 ((2048-1792)>>8 + 1 = 2), ciclo 8.
# Medido en 10 ciclos, tolerancia de 1 tick por el redondeo del acumulador.
func test_ciclo_completo_correr_como_sonic3() -> Variant:
	var cases := [
		[6 * 256, 12],
		[int(6.05 * 256), 8],
		[7 * 256, 8],
	]
	for classic: bool in [false, true]:
		for c: Array in cases:
			var p := _player(c[0])
			var a := p.get_node("Animator") as PlayerAnimator
			a.classic_rotation = classic
			a.tick()
			if a.anim != PlayerAnimator.ANIM_RUN:
				var bad_anim := a.anim
				p.free()
				return "%s, gsp %d: anim %d, esperado %d" % [
					"clásico" if classic else "suave", c[0], bad_anim, PlayerAnimator.ANIM_RUN]
			var frames := a.current_direction().frame_count()
			var got := _ticks_for_changes(a, frames * 10)
			p.free()
			var want: int = c[1] * 10
			if got < want - 1 or got > want + 1:
				return "%s, gsp %d: 10 ciclos en %d ticks, esperado %d +-1" % [
					"clásico" if classic else "suave", c[0], got, want]
	return true


# Caminar con velocidad fraccionaria usa la espera de Sonic 3 o va más rápido
# (el original de Fusion puede mandar): a 2,5 px/tick la espera es 6
# ((2048-640)>>8 + 1) y a 5,5 px/tick es 3 ((2048-1408)>>8 + 1).
func test_caminar_fraccionario_espera_de_sonic3() -> Variant:
	for c: Array in [[int(2.5 * 256), 6], [int(5.5 * 256), 3]]:
		for classic: bool in [false, true]:
			var p := _player(c[0])
			var a := p.get_node("Animator") as PlayerAnimator
			a.classic_rotation = classic
			a.tick()
			if a.anim != PlayerAnimator.ANIM_WALK:
				var bad_anim := a.anim
				p.free()
				return "gsp %d: anim %d, esperado caminar" % [c[0], bad_anim]
			var wait: int = c[1]
			var last_frame := a.frame
			var last_change := 0
			var changes := 0
			var t := 0
			var error := ""
			while changes < 8 and t < 400 and error == "":
				t += 1
				a.tick()
				if a.frame != last_frame:
					var interval := t - last_change
					if interval > wait:
						error = "%s, gsp %d: imagen tras %d ticks, espera Sonic 3 %d" % [
							"clásico" if classic else "suave", c[0], interval, wait]
					last_change = t
					last_frame = a.frame
					changes += 1
			p.free()
			if error != "":
				return error
			if changes < 8:
				return "gsp %d: solo %d cambios de imagen" % [c[0], changes]
	return true


# Pasar de caminar a correr y de correr a carrera rápida no frena las piernas:
# la espera hasta la siguiente imagen no crece al cruzar el umbral.
func test_pasos_no_frenan_las_piernas() -> Variant:
	for classic: bool in [false, true]:
		# Caminar 5,5 px/tick (espera 3) -> correr 6,0 px/tick (ciclo 12 entre
		# 8 imágenes: 1,5 ticks por imagen, 2 ticks desde la imagen 0).
		var p := _player(int(5.5 * 256))
		var a := p.get_node("Animator") as PlayerAnimator
		a.classic_rotation = classic
		a.tick()
		if a.anim != PlayerAnimator.ANIM_WALK:
			var bad_walk := a.anim
			p.free()
			return "gsp 5,5: anim %d, esperado caminar" % bad_walk
		var walk_interval := _wait_next_change(a)
		p.gsp = 6 * 256
		var to_run := false
		for i in 10:
			a.tick()
			if a.anim == PlayerAnimator.ANIM_RUN:
				to_run = true
				break
		if not to_run:
			p.free()
			return "%s: no pasó a correr a 6 px/tick" % ("clásico" if classic else "suave")
		var run_interval := _wait_next_change(a)
		p.free()
		if run_interval <= 0 or run_interval > walk_interval:
			return "%s, caminar->correr: %d ticks tras %d de caminar" % [
				"clásico" if classic else "suave", run_interval, walk_interval]

		# Correr 7,0 px/tick (espera 2: 1 tick por imagen) -> carrera rápida
		# 8,0 px/tick (espera 1: 1 tick por imagen).
		var q := _player(7 * 256)
		var b := q.get_node("Animator") as PlayerAnimator
		b.classic_rotation = classic
		b.tick()
		if b.anim != PlayerAnimator.ANIM_RUN:
			var bad_run := b.anim
			q.free()
			return "gsp 7,0: anim %d, esperado correr" % bad_run
		var run_fast_from := _wait_next_change(b)
		q.gsp = 8 * 256
		var to_fast := false
		for i in 10:
			b.tick()
			if b.anim == PlayerAnimator.ANIM_RUN_FAST:
				to_fast = true
				break
		if not to_fast:
			q.free()
			return "%s: no pasó a carrera rápida a 8 px/tick" % ("clásico" if classic else "suave")
		var fast_interval := _wait_next_change(b)
		q.free()
		if fast_interval <= 0 or fast_interval > run_fast_from:
			return "%s, correr->rápida: %d ticks tras %d de correr" % [
				"clásico" if classic else "suave", fast_interval, run_fast_from]
	return true
