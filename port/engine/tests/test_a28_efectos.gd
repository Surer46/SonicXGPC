extends RefCounted
## A28: efectos de objetos (engine/render/level_effects.gd). Los valores
## esperados salen de los eventos, del layout y de animations.json, no de las
## constantes de la vista.

const VIEW := preload("res://engine/render/level_objects_view.gd")
const SCENE := preload("res://levels/final_fall_1.tscn")
const LAYOUT := "res://assets/final_fall/layout/act1.json"
const SCREEN := Vector2i(400, 240)

const EXPLOSION := 424
const POINTS := 1069


func _scene(input: InputSource = null) -> Node2D:
	var sc: Node2D = SCENE.instantiate()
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


# 1. #1660 / #1682 y G229: al destruir un badnik salen la explosión (anim 4) y
# los puntos en su hotspot. Los puntos suben 1 px por tick 32 ticks, se
# desvanecen desde el 49 y desaparecen en el 64; la explosión, al acabar sus 5
# imágenes a velocidad 12 (tick 43).
func test_badnik_destruido() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	var b: Badnik = _chain_badniks(level)[0]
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


# 1b. #2253-#2260: la animación de los puntos es la de la cadena (100, 200, 500,
# 1000 y 10000).
func test_puntos_de_la_cadena() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	var list := _chain_badniks(level)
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
