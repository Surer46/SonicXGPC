extends RefCounted
## A158: simulación de las tres escenas de Final Fall Acto 2 (frame 10):
## Eggman (G221 #2131, #2135-#2161), Fang (G3 #71-#86) y Metal Sonic
## (G221 #2130, #2132-#2134, #2162-#2168, #2287).

const SCENES := preload("res://levels/final_fall/act_2/scenes/act2_scenes.gd")
const VIEW_EGG := Rect2i(1000, 700, 320, 224)
const VIEW_FANG := Rect2i(9300, 1400, 320, 224)
const VIEW_METAL := Rect2i(6000, 1500, 320, 224)


static func _make_player(px: int, py: int, char_id: int = 0) -> Player:
	var p := Player.new()
	p.x_sub = px * 256
	p.y_sub = py * 256
	p.grounded = true
	var cm := CharacterMoves.new()
	cm.id = char_id
	p.character = cm
	return p


static func _hook_signals(s: FinalFallAct2Scenes, log_dict: Dictionary) -> void:
	log_dict["sounds"] = []
	log_dict["music"] = []
	log_dict["effects"] = []
	log_dict["shakes"] = []
	log_dict["bgs"] = []
	s.sound_requested.connect(func(n: String) -> void: log_dict["sounds"].append(n))
	s.music_requested.connect(func(a: String, n: String, v: int) -> void: log_dict["music"].append([a, n, v]))
	s.effect_requested.connect(func(n: String, pos: Vector2i) -> void: log_dict["effects"].append([n, pos]))
	s.shake_requested.connect(func(amt: int) -> void: log_dict["shakes"].append(amt))
	s.background_requested.connect(func(st: int) -> void: log_dict["bgs"].append(st))


static func _find_piece(pieces: Array[Dictionary], obj_name: String) -> Dictionary:
	for pc in pieces:
		if String(pc["object"]) == obj_name:
			return pc
	return {}


static func _count_pieces(pieces: Array[Dictionary], obj_name: String) -> int:
	var n := 0
	for pc in pieces:
		if String(pc["object"]) == obj_name:
			n += 1
	return n


func test_eggman_posiciones_sonidos_y_musica() -> Variant:
	var s := FinalFallAct2Scenes.new()
	var ev := {}
	_hook_signals(s, ev)
	var p := _make_player(1170, 900)
	p.gsp = 6 * 256

	if s.is_intro_scene_active():
		return "no debe estar activa antes del disparador"

	var ticks := {}
	for t in range(1, 681):
		s.step(null, [p], VIEW_EGG)
		if t in [1, 61, 95, 114, 151, 301, 341, 451, 471, 676]:
			var pc := _find_piece(s.get_pieces(), "eggman chase big")
			ticks[t] = {
				"egg_y": int(pc.get("y", -1)),
				"egg_x": int(pc.get("x", -1)),
				"projs": _count_pieces(s.get_pieces(), "Active 8"),
				"locked": p.control_locked,
				"intro": s.is_intro_scene_active(),
				"sounds": ev["sounds"].size(),
				"shakes": ev["shakes"].size(),
				"bgs": ev["bgs"].size(),
			}

	# Tick 1: arranca y bloquea; la nave no se muestra hasta subir (A188).
	if not bool(ticks[1]["locked"]) or not bool(ticks[1]["intro"]):
		return "tick 1 debe bloquear y activar intro: %s" % str(ticks[1])
	if int(ticks[1]["egg_y"]) != -1:
		return "tick 1 la nave no debe verse: %s" % str(ticks[1])
	# Tick 61: la entrada adelantada llega a 1271, como el original.
	if int(ticks[61]["egg_y"]) != 1271:
		return "tick 61 egg_y esperado 1271, dio %d" % int(ticks[61]["egg_y"])
	# Tick 95: 34 ticks de -152 -> 1271*40 - 5168 = 45672 -> 1141.
	if int(ticks[95]["egg_y"]) != 1141:
		return "tick 95 egg_y esperado 1141, dio %d" % int(ticks[95]["egg_y"])
	# Tick 114: 45672 - 1520 = 44152 -> 1103.
	if int(ticks[114]["egg_y"]) != 1103:
		return "tick 114 egg_y esperado 1103, dio %d" % int(ticks[114]["egg_y"])
	# Tick 151: primera tanda (2 Active 8 + dash).
	if int(ticks[151]["projs"]) != 2 or int(ticks[151]["sounds"]) != 1:
		return "tick 151 esperaba 2 projs y 1 sonido: %s" % str(ticks[151])
	# Tick 301: 4.a tanda y background_requested(1).
	if int(ticks[301]["bgs"]) != 1 or ev["bgs"][0] != 1:
		return "tick 301 esperaba background 1: %s" % str(ev["bgs"])
	if int(ticks[301]["sounds"]) != 4:
		return "tick 301 esperaba 4 dash, dio %d" % int(ticks[301]["sounds"])
	# Tick 341: devuelve el control y pide Music transition.
	if bool(ticks[341]["locked"]) or bool(ticks[341]["intro"]):
		return "tick 341 debe devolver control y cerrar intro: %s" % str(ticks[341])
	if ev["music"].size() != 2 or ev["music"][1][1] != "Music transition":
		return "musica tras 341 mal: %s" % str(ev["music"])
	# Tick 451..676: 9 sacudidas y 9 explosiones (solo 471 es 39lo).
	if int(ticks[451]["shakes"]) != 1 or int(ticks[471]["shakes"]) != 2 or int(ticks[676]["shakes"]) != 9:
		return "sacudidas mal: %s" % str(ev["shakes"])
	var lo_count := 0
	for snd: String in ev["sounds"]:
		if snd == "39lo":
			lo_count += 1
	if lo_count != 1:
		return "39lo debe sonar 1 vez, sono %d" % lo_count
	# notify_music_finished solo pide la pista principal una vez.
	s.notify_music_finished("Music transition")
	s.notify_music_finished("Music transition")
	if ev["music"].size() != 3 or ev["music"][2][1] != "Final Fall Zone (2007)":
		return "musica final mal: %s" % str(ev["music"])
	# No debe repetirse si vuelve a tocar el disparador.
	p.x_sub = 1170 * 256
	p.y_sub = 900 * 256
	s.step(null, [p], VIEW_EGG)
	if p.control_locked:
		return "eggman no debe repetirse tras terminar"
	p.free()
	return true


func test_eggman_frenado_mirar_arriba_y_giro() -> Variant:
	var s := FinalFallAct2Scenes.new()
	var p := _make_player(1170, 900)
	p.gsp = 6 * 256
	p.facing_left = true
	var pid := p.get_instance_id()
	var stopped_tick := -1

	for t in range(1, 342):
		s.step(null, [p], VIEW_EGG)
		if t == 1:
			# #2135: 6 px/tick (1536) - 0.5 px/tick (128) = 1408.
			if p.gsp != 1408:
				var msg := "tick 1 freno #2135 esperado 1408, dio %d" % p.gsp
				p.free()
				return msg
		if t == 2:
			# #2135: 1408 - 128 = 1280 (5 px/tick).
			if p.gsp != 1280:
				var msg := "tick 2 freno #2135 esperado 1280, dio %d" % p.gsp
				p.free()
				return msg
		if t == 3:
			# #2136: 1280 - 26 = 1254 (~4.9 px/tick).
			if p.gsp != 1254:
				var msg := "tick 3 freno #2136 esperado 1254, dio %d" % p.gsp
				p.free()
				return msg
		if t == 81 and p.facing_left:
			p.free()
			return "tick 81 debe girar a la derecha (#2139)"
		if stopped_tick == -1 and p.gsp == 0:
			stopped_tick = t
		if t >= 121 and t <= 339:
			if s.looking_up_player_id() != pid:
				var msg := "tick %d debe indicar mirar arriba para %d, dio %d" % [t, pid, s.looking_up_player_id()]
				p.free()
				return msg
			if p.gsp != 0:
				var msg := "tick %d no debe avanzar durante la escena, gsp=%d" % [t, p.gsp]
				p.free()
				return msg
		elif s.looking_up_player_id() != -1:
			var msg := "tick %d no debe indicar mirar arriba, dio %d" % [t, s.looking_up_player_id()]
			p.free()
			return msg
		var pc := _find_piece(s.get_pieces(), "eggman chase big")
		if t >= 61 and int(pc.get("x", -1)) != p.pixel_x() + 100:
			var msg := "tick %d eggman X debe ser %d, dio %d" % [t, p.pixel_x() + 100, int(pc.get("x", -1))]
			p.free()
			return msg
		if t < 341 and not p.control_locked:
			var msg := "tick %d debe seguir bloqueado" % t
			p.free()
			return msg
		if t == 341 and p.control_locked:
			p.free()
			return "tick 341 debe devolver control"

	p.free()
	if stopped_tick == -1 or stopped_tick >= 300:
		return "debe frenar antes del tick 300, paro en %d" % stopped_tick
	if stopped_tick != 52:
		return "debe frenar exactamente en tick 52 (2x128 + 50x26), paro en %d" % stopped_tick
	return true


func test_eggman_muerte_a_mitad_libera_control() -> Variant:
	var s := FinalFallAct2Scenes.new()
	var p := _make_player(1170, 900)
	s.step(null, [p], VIEW_EGG)
	if not p.control_locked:
		p.free()
		return "debe bloquear al iniciar"
	p.dead = true
	s.step(null, [p], VIEW_EGG)
	var locked := p.control_locked
	p.free()
	if locked:
		return "al morir a mitad debe liberar control"
	return true


func test_fang_posiciones_explosion_y_dano() -> Variant:
	var s := FinalFallAct2Scenes.new()
	var ev := {}
	_hook_signals(s, ev)
	var p := _make_player(9350, 1232)

	var ticks := {}
	for t in range(1, 320):
		s.step(null, [p], VIEW_FANG)
		if t in [1, 71, 72, 136, 137, 167, 197]:
			var ship := _find_piece(s.get_pieces(), "Active object 13")
			var jumper := _find_piece(s.get_pieces(), "Active object 14")
			ticks[t] = {
				"ship_x": int(ship.get("x", -1)),
				"ship_y": int(ship.get("y", -1)),
				"ship_anim": int(ship.get("anim", -1)),
				"jump_x": int(jumper.get("x", -1)),
				"jump_y": int(jumper.get("y", -1)),
				"has_jump": not jumper.is_empty(),
				"locked": p.control_locked,
			}

	if not bool(ticks[1]["locked"]) or int(ticks[1]["ship_y"]) != 1459:
		return "tick 1 fang mal: %s" % str(ticks[1])
	if int(ticks[71]["jump_y"]) != 1521 or int(ticks[71]["jump_x"]) != 9415:
		return "tick 71 jumper esperado (9415,1521), dio %s" % str(ticks[71])
	if int(ticks[72]["jump_y"]) != 1516 or int(ticks[72]["jump_x"]) != 9416:
		return "tick 72 jumper esperado (9416,1516), dio %s" % str(ticks[72])
	if int(ticks[136]["jump_x"]) != 9466 or int(ticks[136]["jump_y"]) != 1438:
		return "tick 136 jumper esperado (9466,1438), dio %s" % str(ticks[136])
	if bool(ticks[137]["has_jump"]) or int(ticks[137]["ship_anim"]) != 1:
		return "tick 137 debe quitar jumper y pasar anim 1: %s" % str(ticks[137])
	if int(ticks[167]["ship_anim"]) != 2:
		return "tick 167 ship debe pasar a anim 2: %s" % str(ticks[167])
	if bool(ticks[197]["locked"]) or int(ticks[197]["ship_x"]) != 9518:
		return "tick 197 debe liberar y ship en 9518: %s" % str(ticks[197])

	# Verificar explosion, sacudida 25, 4 efectos, 39lo y fangbomb.
	var jump_snd := 0
	var boom_snd := 0
	for snd: String in ev["sounds"]:
		if snd == "Sound_Jump":
			jump_snd += 1
		elif snd == "39lo":
			boom_snd += 1
	if jump_snd != 1 or boom_snd != 1:
		return "sonidos fang mal: jump=%d boom=%d" % [jump_snd, boom_snd]
	if ev["shakes"] != [25]:
		return "sacudida fang esperada [25], dio %s" % str(ev["shakes"])
	if ev["effects"].size() != 4:
		return "efectos explosion esperados 4, dio %d" % ev["effects"].size()

	# Probar dano de fangbomb (#85): jugador con anillos sobre (9376, 1507).
	var s2 := FinalFallAct2Scenes.new()
	var p2 := _make_player(9350, 1232)
	p2.rings = 5
	for _i in 350:
		if not s2.fang_bombs.is_empty():
			break
		s2.step(null, [p2], VIEW_FANG)
	if s2.fang_bombs.is_empty():
		p.free()
		p2.free()
		return "fangbomb no se creo tras explotar Active 16"
	p2.x_sub = 9376 * 256
	p2.y_sub = 1507 * 256
	s2.step(null, [p2], VIEW_FANG)
	var hurt_ok := p2.hurt and p2.rings == 0
	p.free()
	p2.free()
	if not hurt_ok:
		return "fangbomb debe herir al jugador"
	return true


func test_fang_muerte_y_salida_temprana() -> Variant:
	var s := FinalFallAct2Scenes.new()
	var p := _make_player(9350, 1232)
	s.step(null, [p], VIEW_FANG)
	if not p.control_locked:
		p.free()
		return "fang debe bloquear"
	s.step(null, [], VIEW_FANG)
	var locked := p.control_locked
	p.free()
	if locked:
		return "al salir del nivel debe liberar control"
	return true


func test_metal_posiciones_esmeraldas_y_knuckles() -> Variant:
	var s := FinalFallAct2Scenes.new()
	var ev := {}
	_hook_signals(s, ev)
	var p := _make_player(6065, 1600, 0)

	var ticks := {}
	for t in range(1, 110):
		s.step(null, [p], VIEW_METAL)
		if t in [1, 80, 81, 86, 101]:
			var m := _find_piece(s.get_pieces(), "Active object 8")
			var me := _find_piece(s.get_pieces(), "Master Emerald")
			ticks[t] = {
				"y": int(m.get("y", -1)),
				"me_y": int(me.get("y", -1)),
				"emeralds": _count_pieces(s.get_pieces(), "Active 19"),
				"locked": p.control_locked,
				"sounds": ev["sounds"].size(),
			}

	if not bool(ticks[1]["locked"]) or int(ticks[1]["emeralds"]) != 7:
		return "tick 1 metal mal: %s" % str(ticks[1])
	if int(ticks[1]["y"]) != 1798 or int(ticks[1]["me_y"]) != 1780:
		return "tick 1 metal/master y mal: %s" % str(ticks[1])
	if int(ticks[80]["sounds"]) != 0 or int(ticks[80]["y"]) != 1798:
		return "tick 80 no debe despegar aun: %s" % str(ticks[80])
	if int(ticks[81]["sounds"]) != 1 or ev["sounds"][0] != "dash":
		return "tick 81 debe emitir dash una vez: %s" % str(ev["sounds"])
	if int(ticks[86]["y"]) != 1795:
		return "tick 86 metal y esperado 1795, dio %d" % int(ticks[86]["y"])
	if bool(ticks[101]["locked"]) or int(ticks[101]["y"]) != 1756 or int(ticks[101]["me_y"]) != 1738:
		return "tick 101 metal mal: %s" % str(ticks[101])
	if int(ev["sounds"].size()) != 1:
		return "dash debe sonar 1 vez, sono %d" % ev["sounds"].size()

	# #2287: Sonic no retira a Metal en cutscebe 5; Knuckles si.
	var s_knux := FinalFallAct2Scenes.new()
	var sonic := _make_player(7320, 1700, 0)
	s_knux.step(null, [sonic], VIEW_METAL)
	if not s_knux.metal_alive:
		p.free()
		sonic.free()
		return "Sonic no debe borrar a Metal Sonic"
	var knux := _make_player(7320, 1700, 2)
	s_knux.step(null, [knux], VIEW_METAL)
	var cleared := (not s_knux.metal_alive) and (not s_knux.metal_emeralds_alive) and (not s_knux.m11_alive)
	p.free()
	sonic.free()
	knux.free()
	if not cleared:
		return "Knuckles debe borrar Metal, esmeraldas y disparador (#2287)"
	return true


func test_checkpoint_multijugador_y_determinismo() -> Variant:
	# Checkpoint posterior evita repetir las 3 escenas.
	var sc := FinalFallAct2Scenes.new()
	sc.mark_passed_checkpoint(9500)
	var p := _make_player(1170, 900)
	sc.step(null, [p], VIEW_EGG)
	if p.control_locked:
		p.free()
		return "checkpoint posterior no debe disparar eggman"
	p.x_sub = 6065 * 256
	p.y_sub = 1600 * 256
	sc.step(null, [p], VIEW_METAL)
	if p.control_locked:
		p.free()
		return "checkpoint posterior no debe disparar metal"
	p.x_sub = 9350 * 256
	p.y_sub = 1232 * 256
	sc.step(null, [p], VIEW_FANG)
	if p.control_locked:
		p.free()
		return "checkpoint posterior no debe disparar fang"

	# Multijugador: solo se bloquea quien dispara.
	var sm := FinalFallAct2Scenes.new()
	var p1 := _make_player(1170, 900)
	var p2 := _make_player(900, 900)
	sm.step(null, [p1, p2], VIEW_EGG)
	var mp_ok := p1.control_locked and not p2.control_locked
	p1.free()
	p2.free()
	if not mp_ok:
		return "solo el jugador que dispara debe quedar bloqueado"

	# Dos corridas iguales producen los mismos resultados.
	var r1 := _run_fingerprint()
	var r2 := _run_fingerprint()
	p.free()
	if r1 != r2:
		return "dos corridas distintas: %s vs %s" % [r1, r2]
	return true


static func _run_fingerprint() -> String:
	var s := FinalFallAct2Scenes.new()
	var ev := {}
	_hook_signals(s, ev)
	var p := _make_player(1170, 900)
	for _i in 350:
		s.step(null, [p], VIEW_EGG)
	p.x_sub = 6065 * 256
	p.y_sub = 1600 * 256
	for _i in 105:
		s.step(null, [p], VIEW_METAL)
	p.x_sub = 9350 * 256
	p.y_sub = 1232 * 256
	for _i in 220:
		s.step(null, [p], VIEW_FANG)
	var out := "%s|%s|%s|%s|%s" % [
		str(s.get_pieces()),
		str(ev["sounds"]),
		str(ev["shakes"]),
		str(ev["effects"]),
		str(ev["music"]),
	]
	p.free()
	return out
