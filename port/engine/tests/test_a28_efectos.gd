extends RefCounted
## A28: efectos de objetos (engine/presentation/level/level_effects.gd). Los valores
## esperados salen de los eventos, del layout y de animations.json, no de las
## constantes de la vista.

const H := preload("res://engine/tests/helpers.gd")
const VIEW :=preload("res://engine/presentation/level/level_objects_view.gd")
const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const EFFECTS := preload("res://engine/presentation/level/level_effects.gd")
const LAYOUT := "res://assets/final_fall/layout/act1.json"
const SCREEN := Vector2i(400, 240)

const EXPLOSION := 424
const POINTS := 1069


func _scene(input: InputSource = null) -> Node2D:
	var sc: Node2D = SCENE.instantiate()
	H.allow_fang_in_scene(sc)
	sc.setup(SCREEN, false, input if input != null else ReplayInput.new())
	return sc


func _view(level: Level, culling := false) -> LevelObjectsView:
	var v: LevelObjectsView = VIEW.new()
	v.culling = culling
	v.setup(level)
	return v


## (x, y) del layout (hotspot) del objeto id.
func _layout_pos(id: int) -> Vector2:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	for e: Dictionary in data["objects"]:
		if int(e["id"]) == id:
			return Vector2(int(e["x"]), int(e["y"]))
	return Vector2.INF


func _texture(handle: int, anim: int, frame := 0) -> Texture2D:
	return PlayerAnimationData.for_object(handle).get_direction(anim, 0).textures[frame]


## Badniks del nivel que entran en la cadena.
func _chain_badniks(level: Level) -> Array:
	return level.badniks.filter(func(b: Badnik) -> bool: return b.uses_chain_score())


## Badniks cuyos eventos crean 'badnikkillpoints': Mantis, Butterfly y Shooter
## bot.
func _point_badniks(level: Level) -> Array:
	return level.badniks.filter(func(b: Badnik) -> bool:
		return b is Frog or b is Butterfly or b is ShooterBot)


# 1. #1660 / #1682 y G229: al destruir un badnik salen la explosión (anim 4) y
# los puntos en su hotspot. Los puntos suben 1 px por tick 32 ticks, se
# desvanecen desde el 49 y desaparecen en el 64; la explosión, al acabar sus 5
# imágenes a velocidad 12 (tick 43).
func test_badnik_destruido() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	var b: Badnik = _point_badniks(level)[0]
	var at := _layout_pos(b.id)
	var before := v.effects.count()
	b.kill_by(p, level)
	v.tick()
	var bad: Array = []
	var boom: Array = v.effects.of_handle(EXPLOSION)
	var pts: Array = v.effects.of_handle(POINTS)
	if before != 0 or boom.size() != 1 or pts.size() != 1:
		bad.append("efectos antes %d, explosiones %d, puntos %d" % [before, boom.size(), pts.size()])
	else:
		var boom_sprite: Sprite2D = boom[0].sprite
		var sprite: Sprite2D = pts[0].sprite
		if boom_sprite.position != at or boom_sprite.texture != _texture(EXPLOSION, 4) or not boom_sprite.visible:
			bad.append("explosión en %s, esperada en %s" % [str(boom_sprite.position), str(at)])
		if sprite.position != at + Vector2(0, -1) or sprite.texture != _texture(POINTS, 0):
			bad.append("puntos en %s" % str(sprite.position))
		var boom_last := -1
		var points_last := -1
		var rise := {}
		var alpha := {}
		for age in range(2, 80):
			v.tick()
			if not v.effects.of_handle(EXPLOSION).is_empty():
				boom_last = age
			if not v.effects.of_handle(POINTS).is_empty():
				points_last = age
				rise[age] = at.y - sprite.position.y
				alpha[age] = sprite.modulate.a
		if boom_last != 42 or points_last != 63:
			bad.append("último tick: explosión %d (42), puntos %d (63)" % [boom_last, points_last])
		if rise.get(31) != 31.0 or rise.get(32) != 32.0 or rise.get(60) != 32.0:
			bad.append("subida %s %s %s" % [str(rise.get(31)), str(rise.get(32)), str(rise.get(60))])
		if alpha.get(48) != 1.0 or not is_equal_approx(alpha.get(49, 0.0), 120.0 / 128.0) \
				or not is_equal_approx(alpha.get(63, 0.0), 8.0 / 128.0):
			bad.append("alfa %s %s %s" % [str(alpha.get(48)), str(alpha.get(49)), str(alpha.get(63))])
		if v.effects.get_child_count() != 0:
			bad.append("quedan %d nodos" % v.effects.get_child_count())
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 1f. La explosión recorre sus 5 imágenes a velocidad 12: cambian en los ticks
# 10, 18, 26 y 35 y en el 43 ya no está.
func test_explosion_recorre_sus_cinco_imagenes() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	var frames: Array[Texture2D] = []
	for i in 5:
		frames.append(_texture(EXPLOSION, 4, i))
	(_point_badniks(level)[0] as Badnik).kill_by(p, level)
	var changes: Array = []
	var last := -1
	for age in range(1, 60):
		v.tick()
		var boom: Array = v.effects.of_handle(EXPLOSION)
		if boom.is_empty():
			continue
		var f := frames.find(boom[0].sprite.texture)
		if f != last:
			changes.append([age, f])
			last = f
	var gone := v.effects.of_handle(EXPLOSION).is_empty()
	v.free()
	sc.free()
	if changes != [[1, 0], [10, 1], [18, 2], [26, 3], [35, 4]] or not gone:
		return "cambios [tick, imagen] %s, terminada %s" % [str(changes), str(gone)]
	return true


# 1b. #2253-#2260: la animación de los puntos es la de la cadena (100, 200, 500,
# 1000 y 10000).
func test_puntos_de_la_cadena() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	var list := _point_badniks(level)
	var got: Array = []
	for i in 6:
		(list[i] as Badnik).kill_by(p, level)
		v.tick()
		var pts: Array = v.effects.of_handle(POINTS)
		var texture: Texture2D = pts[-1].sprite.texture
		var anim := -1
		for a in 5:
			if texture == _texture(POINTS, a):
				anim = a
		got.append(anim)
	v.free()
	sc.free()
	if got != [0, 1, 2, 3, 4, 4]:
		return "animaciones %s" % str(got)
	return true


# 1c. #2193 / F10 #2120: el Asteron que explota por la mecha deja la explosión
# donde está (se ha movido), sin puntos.
func test_asteron_explota_por_la_mecha() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	# El Asteron del layout es una plantilla fuera del mapa que ObjectLoader
	# descarta: aquí se crea uno junto al jugador, con los datos de la plantilla
	# (id 27; imagen 872 de 32 x 28 con hotspot en su centro).
	var start := Vector2i(p.pixel_x() + 40, p.pixel_y())
	var a := Asteron.create(27, "Asteron 2", start.x, start.y)
	a.loaded = true
	level.badniks.append(a)
	v.tick()
	var bad: Array = []
	var score := p.score
	for i in 200:
		a.step(level)
		if a.dead:
			break
		v.tick()
		if v.effects.count() != 0:
			bad.append("efecto antes de explotar")
			break
	v.tick()
	var boom: Array = v.effects.of_handle(EXPLOSION)
	var at := Vector2(a.x, a.y)
	if not a.dead or at == Vector2(start) or boom.size() != 1:
		bad.append("muerto %s, en %s, explosiones %d" % [str(a.dead), str(at), boom.size()])
	elif boom[0].sprite.position != at or boom[0].sprite.texture != _texture(EXPLOSION, 4):
		bad.append("explosión en %s, esperada %s" % [str(boom[0].sprite.position), str(at)])
	if not v.effects.of_handle(POINTS).is_empty() or p.score != score:
		bad.append("con puntos")
	# Los pedazos de G220 (#2143 a #2149) caen hasta salir por abajo de la vista (tick 147).
	for i in 200:
		v.tick()
	if v.effects.count() != 0 or v.effects.get_child_count() != 0:
		bad.append("quedan %d" % v.effects.count())
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 1e. Tabla del original: explosión en todos; puntos solo en Mantis (#1658),
# Butterfly (#1682) y Shooter bot (#1715). Buzzbomber (#1287) y Crabmeat
# (#1320) no los crean, aunque el motor sí los suma.
func test_puntos_segun_el_badnik() -> Variant:
	# Zuy (2026-12-07): todos los badniks muestran sus puntos.
	if not EFFECTS.POINTS_ON_EVERY_BADNIK:
		return "POINTS_ON_EVERY_BADNIK debe ser true (decisión de Zuy)"
	var cases := [["mantis", true], ["butterfly", true], ["shooter", true],
		["buzzbomber", EFFECTS.POINTS_ON_EVERY_BADNIK], ["crabmeat", EFFECTS.POINTS_ON_EVERY_BADNIK]]
	var bad: Array = []
	for c: Array in cases:
		var sc := _scene()
		var level: Level = sc.level
		var p: Player = sc.player
		var v := _view(level)
		var x := p.pixel_x()
		var y := p.pixel_y()
		var b: Badnik = null
		match c[0]:
			"mantis": b = Frog.create(-1, "Mantis Badnik", x, y)
			"butterfly": b = Butterfly.create(-1, "Butterfly", x, y)
			"shooter": b = ShooterBot.create(-1, "Shooter bot", x, y)
			"buzzbomber": b = Buzzbomber.create(-1, "Badnik_Buzzbomber", x, y)
			"crabmeat": b = Crabmeat.create(-1, "Badnik_Crabmeat", x, y)
		level.badniks.append(b)
		v.tick()
		b.kill_by(p, level)
		v.tick()
		var booms: int = v.effects.of_handle(EXPLOSION).size()
		var pts: int = v.effects.of_handle(POINTS).size()
		if booms != 1 or pts != (1 if c[1] else 0):
			bad.append("%s: explosiones %d, puntos %d" % [c[0], booms, pts])
		v.free()
		sc.free()
	return true if bad.is_empty() else str(bad)


# 1d. #2171 / #2174: el Motobug destruido deja la explosión en su hotspot, sin
# 'badnikkillpoints' (suma 100 directos).
func test_motobug_destruido() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	var found := level.badniks.filter(func(b: Badnik) -> bool: return b is Motobug)
	var bad: Array = []
	if found.is_empty():
		bad.append("sin Motobug")
	else:
		var m: Motobug = found[0]
		var score := p.score
		m.kill_by(p, level)
		v.tick()
		var boom: Array = v.effects.of_handle(EXPLOSION)
		if boom.size() != 1 or boom[0].sprite.position != _layout_pos(m.id) \
				or boom[0].sprite.texture != _texture(EXPLOSION, 4):
			bad.append("explosiones %d" % boom.size())
		# Zuy (2026-12-07): todo badnik muestra sus puntos (POINTS_ON_EVERY_BADNIK).
		var want_points := 1 if EFFECTS.POINTS_ON_EVERY_BADNIK else 0
		if v.effects.of_handle(POINTS).size() != want_points:
			bad.append("puntos %d, esperado %d" % [v.effects.of_handle(POINTS).size(), want_points])
		if p.score != score + 100:
			bad.append("puntuación %d" % (p.score - score))
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 2. #1107 / #1168-#1179: al romperse un monitor salen la explosión en (16, 16)
# y el icono de su contenido, que sube 31 px y se destruye en el tick 64 (40 los
# de resorte).
func test_monitor_roto() -> Variant:
	# content -> [object_handle de MonitorIcon_*, último tick visible].
	var cases := {"10rings": [419, 63], "spring_yellow": [1004, 39], "spring_red": [1071, 39],
		"1up": [452, 63], "flame_shield": [290, 63]}
	var bad: Array = []
	for content: String in cases:
		var handle: int = cases[content][0]
		var sc := _scene()
		var level: Level = sc.level
		var v := _view(level)
		var m: Monitor = level.monitors[0]
		m.content = content
		var at := _layout_pos(m.id)
		m.break_pending = true
		m.breaker = null
		m.step(level)
		v.tick()
		var icons: Array = v.effects.of_handle(handle)
		var booms: Array = v.effects.of_handle(456)
		if icons.size() != 1 or booms.size() != 1:
			bad.append("%s: iconos %d, explosiones %d" % [content, icons.size(), booms.size()])
		else:
			var icon: Sprite2D = icons[0].sprite
			if icon.position != at + Vector2(0, -1) or icon.texture != _texture(handle, 0):
				bad.append("%s: icono en %s, monitor en %s" % [content, str(icon.position), str(at)])
			if booms[0].sprite.position != at + Vector2(16, 16) or booms[0].sprite.texture != _texture(456, 4):
				bad.append("%s: explosión en %s" % [content, str(booms[0].sprite.position)])
			var last := 1
			var top := at.y - icon.position.y
			for age in range(2, 90):
				v.tick()
				if not v.effects.of_handle(handle).is_empty():
					last = age
					top = at.y - icon.position.y
			if last != cases[content][1] or top != 31.0:
				bad.append("%s: último tick %d (%d), subida %s" % [content, last, cases[content][1], str(top)])
			if v.effects.count() != 0 or v.effects.get_child_count() != 0:
				bad.append("%s: quedan %d efectos" % [content, v.effects.count()])
		v.free()
		sc.free()
	return true if bad.is_empty() else str(bad)


# 2c. #2319-#2321: el icono de 1up es el del personaje que rompe el monitor
# (Sonic y Tails animación 0; Knuckles la 1). Sin dato de personaje, Sonic.
func test_icono_1up_segun_el_personaje() -> Variant:
	# [character_id (null = sin dato), animación esperada].
	var cases := [[null, 0], [0, 0], [1, 0], [2, 1]]
	var bad: Array = []
	if _texture(452, 0) == _texture(452, 1):
		bad.append("las animaciones 0 y 1 no se distinguen")
	for c: Array in cases:
		var sc := _scene()
		var level: Level = sc.level
		var p: Player = sc.player
		var v := _view(level)
		if c[0] != null:
			var cm := CharacterMoves.new()
			cm.id = c[0]
			p.character = cm
		var m: Monitor = level.monitors[0]
		m.content = "1up"
		m.break_pending = true
		m.breaker = p
		m.step(level)
		v.tick()
		var icons: Array = v.effects.of_handle(452)
		if icons.size() != 1 or icons[0].sprite.texture != _texture(452, c[1]):
			bad.append("personaje %s: iconos %d" % [str(c[0]), icons.size()])
		v.free()
		sc.free()
	return true if bad.is_empty() else str(bad)


# 3. #1943: al quitarse el anillo gigante sale su animación 4 (4 imágenes a
# velocidad 30: se borra en el tick 15) en su sitio. Acto 1 (objeto 1083).
func test_anillo_gigante_desaparece() -> Variant:
	var sc := _scene()
	var ring: GiantRing = sc.level.giant_rings[0]
	return _check_ring_vanish(sc, ring, 1083, _layout_pos(ring.id))


# 3c. F10 #1851-#1858: lo mismo en el acto 2 (objeto 1251), con el anillo id 4,
# que el port carga en (7430, 225) (corrección de A19b).
func test_anillo_gigante_desaparece_acto_2() -> Variant:
	var sc: Node2D = SCENE_2.instantiate()
	sc.setup(SCREEN, false, ReplayInput.new())
	var rings: Array = sc.level.giant_rings.filter(func(r: GiantRing) -> bool: return r.id == 4)
	if rings.size() != 1:
		sc.free()
		return "sin el anillo id 4"
	return _check_ring_vanish(sc, rings[0], 1251, Vector2(7430, 225))


## Quita el anillo gigante ring de sc, esperado en at (y libera sc).
func _check_ring_vanish(sc: Node2D, ring: GiantRing, handle: int, at: Vector2) -> Variant:
	var level: Level = sc.level
	var v := _view(level)
	v.tick()
	var before := v.effects.of_handle(handle).size()
	ring.remove()
	v.tick()
	var bad: Array = []
	var fx: Array = v.effects.of_handle(handle)
	if before != 0 or fx.size() != 1:
		bad.append("efectos antes %d, después %d" % [before, fx.size()])
	else:
		var s: Sprite2D = fx[0].sprite
		if s.position != at or at != Vector2(ring.x, ring.y) or s.texture != _texture(handle, 4):
			bad.append("en %s, anillo en %s" % [str(s.position), str(at)])
		if v.sprite_of(ring.get_instance_id()).visible:
			bad.append("el anillo sigue dibujado")
		var last := 1
		for age in range(2, 40):
			v.tick()
			if not v.effects.of_handle(handle).is_empty():
				last = age
		if last != 14 or v.effects.count() != 0:
			bad.append("último tick %d, quedan %d" % [last, v.effects.count()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 3b. #163 / #161 / #162: cada destello del anillo gigante se dibuja donde dice
# el motor, avanza su animación y se borra con él.
func test_destellos_del_anillo_gigante() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var v := _view(level)
	var ring: GiantRing = level.giant_rings[0]
	ring._add_sparkle(level)
	var item: Dictionary = ring.sparkles[0]
	var bad: Array = []
	var frames := {}
	for i in 60:
		if i > 0:
			ring._step_sparkles()
		v.tick()
		var fx: Array = v.effects.of_handle(1084)
		if ring.sparkles.is_empty():
			if not fx.is_empty():
				bad.append("tick %d: sigue el destello" % i)
			break
		if fx.size() != 1 or fx[0].sprite.position != Vector2(item["x"], item["y"]):
			bad.append("tick %d: %d destellos" % [i, fx.size()])
			break
		frames[int(item["age"])] = fx[0].sprite.texture
	# Velocidad 20: la imagen cambia cada 5 ticks.
	if frames.get(0) != _texture(1084, 0, 0) or frames.get(4) != _texture(1084, 0, 0) \
			or frames.get(5) != _texture(1084, 0, 1) or frames.get(34) != _texture(1084, 0, 6):
		bad.append("imágenes por edad")
	if v.effects.get_child_count() != 0:
		bad.append("quedan %d nodos" % v.effects.get_child_count())
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 4. #2055-#2057: mientras el letrero gira, sus destellos ('Active 42') salen
# donde dice el motor y se borran solos.
func test_destellos_del_letrero() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var cam := level.camera
	var v := _view(level)
	var sign_post := Signpost.create(cam.cam_x + 100, cam.view_y() - 200)
	level.act_end.signpost = sign_post
	var bad: Array = []
	var seen := 0
	var born := -1
	for i in 40:
		sign_post.step(level)
		level.tick_count += 1
		v.tick()
		var fx: Array = v.effects.of_handle(1116)
		if fx.size() != sign_post.sparkles.size():
			bad.append("tick %d: dibujados %d, en el motor %d" % [i, fx.size(), sign_post.sparkles.size()])
			break
		for n in fx.size():
			var item: Dictionary = sign_post.sparkles[n]
			if fx[n].sprite.position != Vector2(item["x"], item["y"]):
				bad.append("tick %d: posición" % i)
		if born < 0 and not fx.is_empty():
			born = i
			if fx[0].sprite.texture != _texture(1116, 0, 0):
				bad.append("primera imagen")
		seen = maxi(seen, fx.size())
	if born < 0 or seen < 2:
		bad.append("destellos vistos %d" % seen)
	level.act_end.signpost = null
	v.tick()
	if v.effects.count() != 0 or v.effects.get_child_count() != 0:
		bad.append("quedan %d" % v.effects.count())
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 5. #2161-#2166: los 10 trozos de una Knux Rock se dibujan donde dice el motor,
# girados, y se borran con él.
func test_restos_de_knux_rock() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	var rock: KnuxRock = level.knux_rocks[0]
	rock._break_rock(p, false, level)
	var bad: Array = []
	v.tick()
	var fx: Array = v.effects.of_handle(872)
	if rock.chunks.size() != 10 or fx.size() != 10:
		bad.append("trozos %d, dibujados %d" % [rock.chunks.size(), fx.size()])
	else:
		var ch: KnuxRock.Chunk = rock.chunks[0]
		var s: Sprite2D = fx[0].sprite
		if s.position != Vector2(ch.x, ch.y) or s.texture != _texture(872, 0) \
				or not is_equal_approx(s.rotation, -deg_to_rad(ch.angle_c)):
			bad.append("trozo en %s" % str(s.position))
		for i in 600:
			rock.step(level)
			v.tick()
			if v.effects.of_handle(872).size() != rock.chunks.size():
				bad.append("tick %d: no coincide" % i)
				break
			if rock.chunks.is_empty():
				break
		if not rock.chunks.is_empty() or v.effects.get_child_count() != 0:
			bad.append("quedan %d trozos y %d nodos" % [rock.chunks.size(), v.effects.get_child_count()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 5b. #167 / #185: restos de Fang con su objeto, giro y dirección; sus
# explosiones salen donde las pide la señal y se borran al acabar.
func test_restos_y_explosiones_de_fang() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var v := _view(level)
	var fang: FangBoss = H.fang(level)
	v.tick()
	# [N de 'Active N', object_handle].
	var objects := [[76, 983], [77, 1007], [78, 1000], [79, 996], [80, 1042]]
	var x := fang.x
	for o: Array in objects:
		x += 10
		fang.debris.append({"object": o[0], "x": x, "y": fang.y, "vx": -1, "angle": 90})
	fang.effect_requested.emit("Effects_Explosion01", Vector2i(300, 400))
	fang.effect_requested.emit("crabexplode1", Vector2i(320, 410))
	v.tick()
	var bad: Array = []
	for n in objects.size():
		var fx: Array = v.effects.of_handle(objects[n][1])
		var want := PlayerAnimationData.for_object(objects[n][1])
		var texture: Texture2D = want.get_direction(0, 16 if 16 in want.directions(0) else 0).textures[0]
		if fx.size() != 1 or fx[0].sprite.position != Vector2(fang.x + 10 * (n + 1), fang.y) \
				or fx[0].sprite.texture != texture or not is_equal_approx(fx[0].sprite.rotation, -PI / 2.0):
			bad.append("resto %d" % objects[n][0])
	var boom: Array = v.effects.of_handle(424)
	var crab: Array = v.effects.of_handle(1074)
	if boom.size() != 1 or boom[0].sprite.position != Vector2(300, 400) or boom[0].sprite.texture != _texture(424, 4):
		bad.append("explosión")
	if crab.size() != 1 or crab[0].sprite.position != Vector2(320, 410) or crab[0].sprite.texture != _texture(1074, 0):
		bad.append("crabexplode1")
	fang.debris.clear()
	for i in 60:
		v.tick()
	if v.effects.count() != 0 or v.effects.get_child_count() != 0:
		bad.append("quedan %d" % v.effects.count())
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 5c. #167: 'Active 77' mira a la izquierda (16) solo con vx < 0; con vx >= 0 se
# dibuja con la dirección 0.
func test_direccion_de_active_77() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var v := _view(level)
	var fang: FangBoss = H.fang(level)
	var want := PlayerAnimationData.for_object(1007)
	var right: Texture2D = want.get_direction(0, 0).textures[0]
	var left: Texture2D = want.get_direction(0, 16).textures[0]
	var bad: Array = []
	if right == left:
		bad.append("las direcciones no se distinguen")
	for c: Array in [[-1, left], [0, right], [1, right]]:
		fang.debris.clear()
		v.tick()
		fang.debris.append({"object": 77, "x": fang.x, "y": fang.y, "vx": c[0], "angle": 0})
		v.tick()
		var fx: Array = v.effects.of_handle(1007)
		if fx.size() != 1 or fx[0].sprite.texture != c[1]:
			bad.append("vx %d: %d restos" % [c[0], fx.size()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


## Posición de la 'Rotate Hang Position' id del nivel.
func _anchor(level: Level, id: int) -> Vector2:
	for e: Dictionary in level.inert_objects:
		if str(e["object"]) == "Rotate Hang Position" and int(e["id"]) == id:
			return Vector2(int(e["x"]), int(e["y"]))
	return Vector2.INF


# 6. G208 #1908-#1910: alrededor de cada Rotate Hang Position con el jugador a
# menos de 240 px en X giran 12 piezas (radios 32, 48 y 62, 1 grado por tick) y
# el Rotate Block en el centro; lejos no queda nada.
func test_giro_de_rotate_block() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var anchor := {}
	for e: Dictionary in level.inert_objects:
		if str(e["object"]) == "Rotate Hang Position" and int(e["id"]) == 138:
			anchor = e
	var v := _view(level)
	var bad: Array = []
	if anchor.is_empty():
		bad.append("sin ancla")
	else:
		var center := Vector2(int(anchor["x"]), int(anchor["y"]))
		p.set_pixel_position(int(center.x) + 1000, int(center.y))
		level.camera.reset_to_target()
		v.tick()
		var far := v.effects.count()
		p.set_pixel_position(int(center.x) + 100, int(center.y))
		level.camera.reset_to_target()
		level.tick_count = 1
		v.tick()
		# [handle, radio, textura].
		for spoke: Array in [[273, 32], [264, 48], [253, 62]]:
			var fx: Array = v.effects.of_handle(spoke[0])
			var got: Array = []
			for f: RefCounted in fx:
				got.append(f.sprite.position - center)
			var r: int = spoke[1]
			if got != [Vector2(r, 0), Vector2(0, r), Vector2(-r, 0), Vector2(0, -r)]:
				bad.append("radio %d: %s" % [r, str(got)])
		var block: Array = v.effects.of_handle(1022)
		if block.size() != 1 or block[0].sprite.position != center or block[0].sprite.texture != _texture(1022, 0):
			bad.append("bloque")
		level.tick_count = 91
		v.tick()
		var turned: Vector2 = v.effects.of_handle(253)[0].sprite.position - center
		if turned != Vector2(0, 62):
			bad.append("a los 90 grados: %s" % str(turned))
		p.set_pixel_position(int(center.x) + 1000, int(center.y))
		level.camera.reset_to_target()
		v.tick()
		if far != 0 or v.effects.count() != 0 or v.effects.get_child_count() != 0:
			bad.append("lejos: %d antes, %d después" % [far, v.effects.count()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 6c. #2207 / #2208: con el fondo cambiado (background != 0) el bloque usa su
# animación 1.
func test_rotate_block_con_otro_fondo() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var center := _anchor(level, 138)
	var v := _view(level)
	var bad: Array = []
	if _texture(1022, 0) == _texture(1022, 1):
		bad.append("las animaciones 0 y 1 no se distinguen")
	p.set_pixel_position(int(center.x) + 100, int(center.y))
	level.camera.reset_to_target()
	# [background_state, animación]; vuelve a 0 al final.
	for c: Array in [[0, 0], [1, 1], [2, 1], [0, 0]]:
		level.triggers.background_state = c[0]
		v.tick()
		var block: Array = v.effects.of_handle(1022)
		if block.size() != 1 or block[0].sprite.texture != _texture(1022, c[1]):
			bad.append("background %d: %d bloques" % [c[0], block.size()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 6d. Con culling, la rueda solo existe si su ancla está cerca de la vista,
# aunque el jugador siga a menos de 240 px en X.
func test_rueda_con_culling() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var center := _anchor(level, 138)
	var cam := level.camera
	var v := _view(level, true)
	p.set_pixel_position(int(center.x) + 100, int(center.y))
	var bad: Array = []
	cam.cam_x = int(center.x) - cam.screen_size().x / 2
	cam.cam_y = int(center.y) - cam.screen_size().y / 2 + cam.boss_offset_y + cam.arena_offset_y
	v.tick()
	var block: Array = v.effects.of_handle(1022)
	if block.size() != 1 or not block[0].sprite.visible or v.effects.of_handle(253).size() != 4:
		bad.append("a la vista: %d bloques, %d efectos" % [block.size(), v.effects.count()])
	cam.cam_y += 2000
	v.tick()
	if v.effects.count() != 0 or v.effects.get_child_count() != 0:
		bad.append("fuera de la vista: %d efectos" % v.effects.count())
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 6b. #1910 / F10 #1825: el 'Rotate Block' del layout del acto 2 (id 11, en
# (1511, 83)) no se queda suelto cuando lo dibujan los efectos.
func test_rotate_block_del_layout_no_se_dibuja() -> Variant:
	var sc: Node2D = SCENE_2.instantiate()
	sc.setup(SCREEN, false, ReplayInput.new())
	var level: Level = sc.level
	var bad: Array = []
	var inert := level.inert_objects.filter(func(e: Dictionary) -> bool: return int(e["id"]) == 11)
	if inert.size() != 1 or str(inert[0]["object"]) != "Rotate Block":
		bad.append("el id 11 no es el Rotate Block inerte")
	var v := _view(level)
	v.tick()
	var s := v.sprite_of("inert11")
	if s != null and s.visible:
		bad.append("dibujado en %s" % str(s.position))
	# Sin efectos se sigue viendo como en A21.
	var plain: LevelObjectsView = VIEW.new()
	plain.culling = false
	plain.effects_enabled = false
	plain.setup(level)
	var t := plain.sprite_of("inert11")
	if t == null or not t.visible or t.position != Vector2(1511, 83):
		bad.append("sin efectos no se dibuja")
	plain.free()
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


## Reproduce el replay de ejemplo con la vista de objetos: [hash, posición,
## primeros ticks de cada efecto, máximo de efectos a la vez].
func _play_example(with_effects: bool) -> Array:
	var f := ReplayFile.new()
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr").simplify_path()
	if not f.load(path):
		return [f.error_message, Vector2i.ZERO, {}, 0]
	var sc: Node2D = SCENE.instantiate()
	sc.setup(f.screen, false, ReplayInput.new(f.frames))
	sc.level.rng_seed = f.rng_seed
	var v: LevelObjectsView = VIEW.new()
	v.effects_enabled = with_effects
	v.setup(sc.level)
	var h := 0
	var first := {}
	var most := 0
	var seen := {}
	for i in f.frames.size():
		sc.level.tick()
		v.tick()
		h = ReplayFile.hash_step(h, sc.player)
		if v.effects == null:
			continue
		most = maxi(most, v.effects.count())
		for fx: RefCounted in v.effects.get_alive():
			var id: int = fx.sprite.get_instance_id()
			if not seen.has(id) and fx.sprite.visible:
				seen[id] = true
				if not first.has(fx.handle):
					first[fx.handle] = []
				first[fx.handle].append(i + 1)
	var pos := Vector2i(sc.player.x_sub, sc.player.y_sub)
	var ok := h == f.final_hash and pos == f.final_pos
	v.free()
	sc.free()
	return [h, pos, first, most, ok]


# Final a): con efectos y sin efectos, el replay de ejemplo da el mismo hash (el
# del archivo) y la misma posición.
func test_replay_igual_con_y_sin_efectos() -> Variant:
	var with := _play_example(true)
	var without := _play_example(false)
	var ticks := {}
	for handle: int in with[2]:
		var list: Array = with[2][handle]
		ticks[handle] = [list.size(), list.slice(0, 3)]
	print("A28 efectos en ff1-ejemplo: handle -> [cuántos, primeros ticks] ", ticks)
	if with[0] != without[0] or with[1] != without[1] or not with[4] or not without[4] or without[3] != 0:
		return "con %s %s, sin %s %s" % [str(with[0]), str(with[1]), str(without[0]), str(without[1])]
	return true


## 300 ticks con badnik, monitor, roca, anillo gigante y Fang provocados:
## [hash, anillos, puntos, siguiente aleatorio del nivel, máximo de efectos].
func _play_forced(with_effects: bool) -> Array:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v: LevelObjectsView = VIEW.new()
	v.effects_enabled = with_effects
	v.setup(level)
	(_chain_badniks(level)[0] as Badnik).kill_by(p, level)
	var m: Monitor = level.monitors[0]
	m.break_pending = true
	m.breaker = p
	level.knux_rocks[0]._break_rock(p, false, level)
	level.giant_rings[0]._add_sparkle(level)
	level.giant_rings[0].remove()
	H.fang(level).effect_requested.emit("crabexplode1", Vector2i(p.pixel_x(), p.pixel_y()))
	var h := 0
	var most := 0
	for i in 300:
		level.tick()
		v.tick()
		h = ReplayFile.hash_step(h, p)
		if v.effects != null:
			most = maxi(most, v.effects.count())
	var out := [h, p.rings, p.score, level.next_random(1000000), most]
	v.free()
	sc.free()
	return out


# Final a2): el replay de ejemplo no provoca efectos; aquí sí los hay y el
# estado del juego tampoco cambia.
func test_estado_igual_con_efectos_provocados() -> Variant:
	var with := _play_forced(true)
	var without := _play_forced(false)
	if with.slice(0, 4) != without.slice(0, 4) or with[4] < 5 or without[4] != 0:
		return "con %s, sin %s" % [str(with), str(without)]
	return true


# Final b): tras 600 ticks con varios efectos a la vez, no queda ningún nodo de
# efecto terminado (con culling: los de fuera de la vista también acaban).
func test_sin_fugas() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level, true)
	v.tick()
	for b: Badnik in _point_badniks(level).slice(0, 4):
		b.kill_by(p, level)
	for m: Monitor in level.monitors.slice(0, 3):
		m.break_pending = true
		m.step(level)
	level.giant_rings[0].remove()
	level.knux_rocks[0]._break_rock(p, false, level)
	H.fang(level).effect_requested.emit("Effects_Explosion01", Vector2i(300, 400))
	H.fang(level).effect_requested.emit("crabexplode1", Vector2i(p.pixel_x(), p.pixel_y()))
	v.tick()
	var most := v.effects.count()
	for i in 600:
		level.tick()
		v.tick()
		most = maxi(most, v.effects.count())
	var left := v.effects.count()
	var nodes := v.effects.get_child_count()
	v.free()
	sc.free()
	if most < 25 or left != 0 or nodes != 0:
		return "máximo %d, quedan %d efectos y %d nodos" % [most, left, nodes]
	return true


# 2b. Un monitor que ya estaba roto al montar la vista no suelta nada.
func test_monitor_ya_roto() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	level.monitors[0].broken = true
	var v := _view(level)
	v.tick()
	var n := v.effects.count()
	v.free()
	sc.free()
	return true if n == 0 else "efectos %d" % n


## Cuenta cuántas conexiones de sig apuntan a target.
func _connections_to(sig: Signal, target: Object) -> int:
	var n := 0
	for c: Dictionary in sig.get_connections():
		if (c["callable"] as Callable).get_object() == target:
			n += 1
	return n


# A542: al añadir un badnik o sustituir uno sin cambiar el tamaño de la lista,
# LevelEffects conecta sus señales en el tick siguiente; dos ticks seguidos sin
# cambios no duplican conexiones.
func test_senales_de_badniks_con_lista_cambiada() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	var bad: Array = []
	v.tick()
	# 1. Badnik añadido a mitad de partida.
	var added := Asteron.create(9001, "Asteron 2", p.pixel_x() + 40, p.pixel_y())
	added.loaded = true
	level.badniks.append(added)
	v.tick()
	if _connections_to(added.destroyed, v.effects) != 1 or _connections_to(added.exploded, v.effects) != 1:
		bad.append("añadido: destroyed %d, exploded %d" % [
			_connections_to(added.destroyed, v.effects), _connections_to(added.exploded, v.effects)])
	added.kill_by(p, level)
	v.tick()
	if v.effects.of_handle(EXPLOSION).size() != 1:
		bad.append("añadido: explosiones %d" % v.effects.of_handle(EXPLOSION).size())
	# 2. Sustituir un badnik sin cambiar el tamaño de la lista.
	var size_before := level.badniks.size()
	var replaced := Asteron.create(9002, "Asteron 2", p.pixel_x() + 60, p.pixel_y())
	replaced.loaded = true
	level.badniks[0] = replaced
	v.tick()
	if level.badniks.size() != size_before:
		bad.append("tamaño cambió: %d -> %d" % [size_before, level.badniks.size()])
	if _connections_to(replaced.destroyed, v.effects) != 1 or _connections_to(replaced.exploded, v.effects) != 1:
		bad.append("sustituido: destroyed %d, exploded %d" % [
			_connections_to(replaced.destroyed, v.effects), _connections_to(replaced.exploded, v.effects)])
	# 3. Dos ticks seguidos sin cambios no duplican conexiones.
	v.tick()
	v.tick()
	if _connections_to(added.destroyed, v.effects) != 1 or _connections_to(replaced.destroyed, v.effects) != 1 \
			or _connections_to(replaced.exploded, v.effects) != 1:
		bad.append("duplicadas tras ticks sin cambios")
	replaced.kill_by(p, level)
	v.tick()
	if v.effects.of_handle(EXPLOSION).size() != 2:
		bad.append("sustituido: explosiones %d (esperadas 2)" % v.effects.of_handle(EXPLOSION).size())
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)
