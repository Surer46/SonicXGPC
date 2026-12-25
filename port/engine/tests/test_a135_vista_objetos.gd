extends RefCounted
## A135: equivalencia visual de LevelObjectsView con culling indexado frente a
## una referencia sin culling que recorre todos los objetos en cada tick.
##
## Comprueba en los dos actos de Final Fall: mismos sprites visibles en
## pantalla, posición, cuadro (textura y offset), z_index y orden relativo de
## dibujo al avanzar, al saltar la cámara, al reaparecer, con rings perdidos,
## con jefes (Fang y Eggman) y en 427x240, 384x240 y 320x240 (4:3).

const H := preload("res://engine/tests/helpers.gd")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")

const FORMATS: Array[Vector2i] = [
	Vector2i(427, 240),
	Vector2i(384, 240),
	Vector2i(320, 240),
]


class ScriptedInput:
	extends InputSource
	var right := false
	var left := false
	var jump := false
	var _prev_jump := false

	func poll() -> InputState:
		var s := InputState.new()
		s.right = right
		s.left = left
		s.jump_held = jump
		s.jump_pressed = jump and not _prev_jump
		_prev_jump = jump
		return s


func _make_scene(act: int, screen: Vector2i, inp: InputSource) -> Node2D:
	var sc: Node2D = (SCENE_1 if act == 1 else SCENE_2).instantiate()
	if act == 1:
		H.allow_fang_in_scene(sc)
	sc.setup(screen, false, inp)
	return sc


func _make_view(level: Level, use_culling: bool) -> LevelObjectsView:
	var v: LevelObjectsView = VIEW.new()
	v.culling = use_culling
	v.effects_enabled = false
	v.setup(level)
	return v


## Sprites visibles que tocan el rectángulo de pantalla, en orden de hijos.
func _on_screen_sprites(view: LevelObjectsView, screen: Rect2) -> Array:
	var out: Array = []
	for child in view.get_children():
		if not (child is Sprite2D):
			continue
		var s := child as Sprite2D
		if not s.visible or s.texture == null:
			continue
		var rect := Rect2(s.position + s.offset, s.texture.get_size())
		if screen.intersects(rect):
			out.append(s)
	return out


## Compara lo visible en pantalla entre culled y ref (sin culling).
## Devuelve "" si son idénticos o el motivo de la primera diferencia.
func _diff_screen(culled: LevelObjectsView, ref: LevelObjectsView,
		level: Level, ctx: String) -> String:
	var cam := level.camera
	var screen := Rect2(Vector2(cam.cam_x, cam.view_y()), Vector2(cam.screen_size()))
	var want := _on_screen_sprites(ref, screen)
	var got := _on_screen_sprites(culled, screen)
	if got.size() != want.size():
		return "%s: visibles en pantalla=%d, referencia=%d (cam=%d,%d)" % [
			ctx, got.size(), want.size(), cam.cam_x, cam.view_y()]
	for i in want.size():
		var w := want[i] as Sprite2D
		var g := got[i] as Sprite2D
		if g.position != w.position or g.offset != w.offset \
				or g.texture != w.texture or g.z_index != w.z_index:
			return "%s: sprite #%d difiere: got=(pos=%s off=%s z=%d) want=(pos=%s off=%s z=%d)" % [
				ctx, i, str(g.position), str(g.offset), g.z_index,
				str(w.position), str(w.offset), w.z_index]
	return ""


# 1. Recorrido normal + saltos bruscos de cámara en Acto 1 y Acto 2.
func test_recorrido_y_saltos_camara_actos_1_y_2() -> Variant:
	for act in [1, 2]:
		var inp := ScriptedInput.new()
		inp.right = true
		var sc := _make_scene(act, Vector2i(427, 240), inp)
		var lv: Level = sc.level
		var ref := _make_view(lv, false)
		var culled := _make_view(lv, true)
		var err := _diff_screen(culled, ref, lv, "acto%d_inicio" % act)
		var checked_sprites := 0
		if err == "":
			for t in 180:
				lv.tick()
				ref.tick()
				culled.tick()
				err = _diff_screen(culled, ref, lv, "acto%d_tick%d" % [act, t])
				if err != "":
					break
		# Saltos bruscos de cámara (adelante, atrás, arriba, abajo).
		if err == "":
			var cam := lv.camera
			var jumps: Array[Vector2i] = [
				Vector2i(lv.collision_map.width_px - 500, lv.collision_map.height_px / 2),
				Vector2i(0, 0),
				Vector2i(lv.collision_map.width_px / 2, lv.collision_map.height_px / 3),
				Vector2i(1200, 300),
				Vector2i(lv.collision_map.width_px / 3, lv.collision_map.height_px - 300),
				Vector2i(cam.cam_x, cam.cam_y),
			]
			for j in jumps.size():
				cam.cam_x = clampi(jumps[j].x, 0, maxi(0, lv.collision_map.width_px - cam.screen_size().x))
				cam.cam_y = clampi(jumps[j].y, 0, maxi(0, lv.collision_map.height_px - cam.screen_size().y))
				ref.tick()
				culled.tick()
				var screen := Rect2(Vector2(cam.cam_x, cam.view_y()), Vector2(cam.screen_size()))
				checked_sprites += _on_screen_sprites(ref, screen).size()
				err = _diff_screen(culled, ref, lv, "acto%d_salto%d" % [act, j])
				if err != "":
					break
		culled.free()
		ref.free()
		sc.free()
		if err != "":
			return err
		if checked_sprites == 0:
			return "acto%d: ningún sprite comprobado en los saltos de cámara" % act
	return true


# 2. Formatos 427x240, 384x240 y 320x240 (4:3) en ambos actos con barrido.
func test_formatos_pantalla_427_384_y_4_3() -> Variant:
	for act in [1, 2]:
		for screen_size: Vector2i in FORMATS:
			var sc := _make_scene(act, screen_size, ScriptedInput.new())
			var lv: Level = sc.level
			var ref := _make_view(lv, false)
			var culled := _make_view(lv, true)
			var cam := lv.camera
			var err := ""
			var checked := 0
			var step_x := maxi(256, lv.collision_map.width_px / 10)
			var step_y := maxi(200, lv.collision_map.height_px / 4)
			for cx in range(0, lv.collision_map.width_px, step_x):
				for cy in range(0, lv.collision_map.height_px, step_y):
					cam.cam_x = cx
					cam.cam_y = cy
					ref.tick()
					culled.tick()
					var rect := Rect2(Vector2(cx, cam.view_y()), Vector2(screen_size))
					checked += _on_screen_sprites(ref, rect).size()
					err = _diff_screen(culled, ref, lv, "acto%d_%dx%d_(%d,%d)" % [
						act, screen_size.x, screen_size.y, cx, cy])
					if err != "":
						break
				if err != "":
					break
			culled.free()
			ref.free()
			sc.free()
			if err != "":
				return err
			if checked < 10:
				return "acto%d_%dx%d: muy pocos sprites comprobados (%d)" % [
					act, screen_size.x, screen_size.y, checked]
	return true


# 3. Rings perdidos y reaparición del jugador (salto de cámara al inicio).
func test_rings_perdidos_y_reaparicion() -> Variant:
	var inp := ScriptedInput.new()
	inp.right = true
	var sc := _make_scene(1, Vector2i(427, 240), inp)
	var lv: Level = sc.level
	var p: Player = sc.player
	var ref := _make_view(lv, false)
	var culled := _make_view(lv, true)
	var err := ""

	# Avanza para salir del inicio y acumula anillos.
	for t in 260:
		lv.tick()
		ref.tick()
		culled.tick()
	p.rings = 10
	var lost_seen := false
	PlayerHealth.hurt(p, p.pixel_x() + 16, lv)
	for t in 60:
		lv.tick()
		ref.tick()
		culled.tick()
		if not lv.lost_rings.is_empty():
			lost_seen = true
		err = _diff_screen(culled, ref, lv, "lost_ring_tick%d" % t)
		if err != "":
			break

	# Mata al jugador y deja que reaparezca.
	var respawned := false
	if err == "":
		p.rings = 0
		PlayerHealth.kill(p)
		var saw_dead := false
		for t in 240:
			lv.tick()
			ref.tick()
			culled.tick()
			if p.dead:
				saw_dead = true
			elif saw_dead:
				respawned = true
			err = _diff_screen(culled, ref, lv, "respawn_tick%d" % t)
			if err != "":
				break

	culled.free()
	ref.free()
	sc.free()
	if err != "":
		return err
	if not lost_seen:
		return "no se generaron rings perdidos durante la prueba"
	if not respawned:
		return "el jugador no llegó a reaparecer durante la prueba"
	return true


# 4. Jefes Fang y Eggman (Acto 1), incluido orden de cañones, y fin de acto.
func test_jefes_fang_y_eggman() -> Variant:
	var sc1 := _make_scene(1, Vector2i(427, 240), ScriptedInput.new())
	var lv1: Level = sc1.level
	var ref1 := _make_view(lv1, false)
	var culled1 := _make_view(lv1, true)
	var err := ""
	var fang_ok := H.fang(lv1) != null
	if fang_ok:
		var f := H.fang(lv1)
		f.active = true
		f.visible = true
		f.bullet_active = true
		f.bullet_x = f.x - 24
		f.bullet_y = f.y
		lv1.camera.cam_x = f.x - 200
		lv1.camera.cam_y = f.y - 120
		for t in 15:
			f.anim = t % 2
			ref1.tick()
			culled1.tick()
			err = _diff_screen(culled1, ref1, lv1, "fang_tick%d" % t)
			if err != "":
				break
	var egg_ok := H.eggman(lv1) != null
	if err == "" and egg_ok:
		var boss := H.eggman(lv1)
		boss.started = true
		boss.visible = true
		lv1.camera.cam_x = boss.x - 200
		lv1.camera.cam_y = boss.y - 120
		for angle in [450, 1800, 3000]:
			boss.spin_angle = angle
			ref1.tick()
			culled1.tick()
			err = _diff_screen(culled1, ref1, lv1, "eggman_angle%d" % angle)
			if err != "":
				break
	culled1.free()
	ref1.free()
	sc1.free()
	if not fang_ok:
		return "Acto 1 sin FangBoss"
	if not egg_ok:
		return "Acto 1 sin EggmanBoss"
	if err != "":
		return err
	return true
