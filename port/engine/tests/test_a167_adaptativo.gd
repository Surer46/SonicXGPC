extends RefCounted
## A167: modo de pantalla adaptativo ("auto"): ancho calculado, niveles en
## vistas de 520 y 576, arenas, fondos y área segura.

const ACT_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const ACT_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const DOOMSDAY := preload("res://levels/the_doomsday/flight/the_doomsday.tscn")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const PARALLAX_SCRIPT := preload("res://engine/presentation/level/level_parallax.gd")
const SESSION := preload("res://engine/replay/replay_session.tscn")
const C = preload("res://engine/physics_constants.gd")
const PHONE := Vector2i(2772, 1280)
const WIDTHS: Array[int] = [520, 576]
const CONFIG := "user://test_a167_settings.cfg"


static func _reset() -> void:
	ScreenMode.screen_size_override = Vector2i.ZERO
	ScreenMode.safe_area_override = Rect2i()
	ScreenMode.select(ScreenMode.DEFAULT_ASPECT)


func test_a_ancho_calculado() -> Variant:
	var cases := [
		[PHONE, Vector2i(520, 240)],
		[Vector2i(1920, 1200), Vector2i(384, 240)],
		[Vector2i(2400, 1080), Vector2i(534, 240)],
		[Vector2i(1920, 1080), Vector2i(426, 240)],
		[Vector2i(2208, 1840), Vector2i(384, 240)],
		[Vector2i(3440, 1080), Vector2i(576, 240)],
		[Vector2i.ZERO, Vector2i(427, 240)],
		[Vector2i(0, 1080), Vector2i(427, 240)],
	]
	for c: Array in cases:
		var got := ScreenMode.auto_size(c[0])
		if got != c[1]:
			return "%s -> %s, se esperaba %s" % [str(c[0]), str(got), str(c[1])]
	return true


func test_b_modo_y_ventana() -> Variant:
	ScreenMode.screen_size_override = PHONE
	var mode := ScreenMode.current(PackedStringArray(["--aspect", "auto"]))
	var size := ScreenMode.size_of(mode)
	var widths := []
	for w: int in [320, 384, 427, 520]:
		widths.append(ScreenMode.aspect_for_width(w))
	var follow := [ScreenMode.follow_window(null, Vector2i(427, 240)),
		ScreenMode.follow_window(null, size)]
	ScreenMode.select(ScreenMode.Aspect.ASPECT_16_9)
	follow.append(ScreenMode.follow_window(null, Vector2i(427, 240)))
	var fixed := []
	for w: int in [384, 427, 520]:
		fixed.append(ScreenMode.aspect_for_width(w))
	_reset()
	var auto := ScreenMode.Aspect.ASPECT_AUTO
	if mode != auto or size != Vector2i(520, 240):
		return "modo %d, tamaño %s" % [mode, str(size)]
	if widths != [ScreenMode.Aspect.ASPECT_4_3, auto, auto, auto]:
		return "en auto: %s" % str(widths)
	if fixed != [ScreenMode.Aspect.ASPECT_16_10, ScreenMode.Aspect.ASPECT_16_9,
			ScreenMode.Aspect.ASPECT_16_9]:
		return "en 16:9: %s" % str(fixed)
	if follow != [Vector2i(520, 240), Vector2i.ZERO, Vector2i.ZERO]:
		return "follow_window: %s" % str(follow)
	return true


func test_c_ajustes_con_entrada_propia() -> Variant:
	var s := UserSettings.new()
	s.aspect = ScreenMode.Aspect.ASPECT_AUTO
	s.set_touch_offset(ScreenMode.Aspect.ASPECT_AUTO, "stick", Vector2i(30, -10))
	s.save_to(CONFIG)
	var loaded := UserSettings.new()
	loaded.load_from(CONFIG)
	DirAccess.remove_absolute(CONFIG)
	var got := [loaded.aspect, loaded.touch_offset(ScreenMode.Aspect.ASPECT_AUTO, "stick"),
		loaded.touch_offset(ScreenMode.Aspect.ASPECT_16_9, "stick")]
	if got != [ScreenMode.Aspect.ASPECT_AUTO, Vector2i(30, -10), Vector2i.ZERO]:
		return "cargado: %s" % str(got)
	return true


## Entrada: derecha o izquierda con saltos.
static func _input(first_right: bool) -> ReplayInput:
	var input := ReplayInput.new()
	for i in 10:
		var right := (i < 5) == first_right
		input.add(InputState.make(not right, right), 45)
		input.add(InputState.make(not right, right, false, false, true), 15)
	return input


# Los dos actos, 600 ticks en 520 y 576: jugador y cámara dentro del mapa.
func test_d_actos_dentro_del_mapa() -> Variant:
	for w: int in WIDTHS:
		for scene: PackedScene in [ACT_1, ACT_2]:
			var sc: Node2D = scene.instantiate()
			sc.setup(Vector2i(w, 240), false, _input(true))
			var lv: Level = sc.level
			var error := ""
			for i in 600:
				lv.tick()
				var p: Player = sc.player
				var cam := lv.camera.cam_x
				if p.pixel_x() < 0 or p.pixel_x() > lv.collision_map.width_px \
						or cam < 0 or cam > lv.collision_map.width_px - w:
					error = "%d, tick %d: jugador %d, cámara %d" % [w, i, p.pixel_x(), cam]
					break
			sc.free()
			if error != "":
				return error
	return true


# Cámara de jefe de los dos actos: la arena no pasa de la de 16:9.
func test_e_arena_de_jefe() -> Variant:
	for w: int in WIDTHS:
		for scene: PackedScene in [ACT_1, ACT_2]:
			for first_right: bool in [true, false]:
				var sc: Node2D = scene.instantiate()
				sc.setup(Vector2i(w, 240), false, _input(first_right))
				var lv: Level = sc.level
				var p: Player = sc.player
				p.set_pixel_position(lv.act_end.boss_min_x + 40, p.pixel_y() if scene == ACT_2 else 400)
				lv.camera.reset_to_target()
				var active := 0
				var error := ""
				for i in 600:
					p.invulnerable_time = 600
					lv.tick()
					if not lv.act_end.boss_min_active:
						continue
					active += 1
					var center := lv.camera.cam_x + w / 2
					var half := C.BOSS_ARENA_MAX_VIEW_WIDTH / 2 + 1
					if p.pixel_x() < center - half or p.pixel_x() > center + half:
						error = "%d, tick %d: jugador %d, centro %d" % [w, i, p.pixel_x(), center]
						break
				sc.free()
				if error != "":
					return error
				if active < 60:
					return "%d: la cámara de jefe solo actuó %d ticks" % [w, active]
	return true


# La ventana cambia de ancho a mitad de acto: cámara, límites y HUD lo siguen.
func test_e_cambio_de_vista_en_el_acto() -> Variant:
	var sc: Node2D = ACT_2.instantiate()
	sc.setup(Vector2i(427, 240), true, ReplayInput.new())
	var lv: Level = sc.level
	for i in 30:
		lv.tick()
	var center := lv.camera.cam_x + 427 / 2
	sc.resize_view(Vector2i(576, 240))
	var got := [lv.camera.screen_size(), lv.camera.cam_x + 576 / 2 - center,
		int(sc.player.level_right) - lv.camera.max_x, sc.touch_controls.view_size]
	sc.free()
	# El centro se conserva salvo el píxel que se pierde al partir un ancho impar.
	if got[0] != Vector2i(576, 240) or absi(got[1]) > 1 or got[2] != 576 \
			or got[3] != Vector2i(576, 240):
		return "tras el cambio: %s" % str(got)
	return true


static func _camera(width: int) -> PixelCamera:
	var cam := PixelCamera.new()
	cam.screen_size_override = Vector2i(width, 240)
	cam.set_limits_from_map(12000, 4000)
	return cam


## [min_x, borde derecho de la arena].
static func _arena(cam: PixelCamera) -> Array:
	return [cam.min_x, cam.max_x + cam.screen_size().x]


func test_f_camara_bloqueada_y_cambio_de_tamano() -> Variant:
	var got := []
	for w: int in [384, 427, 576]:
		var cam := _camera(w)
		cam.lock_x(11000)
		got.append(_arena(cam))
		cam.free()
	if got != [[11000, 11384], [11000, 11427], [11074, 11502]]:
		return "arenas: %s" % str(got)
	var locked := _camera(427)
	locked.lock_x(11000)
	locked.resize(Vector2i(576, 240))
	var wide := [locked.cam_x, _arena(locked)]
	locked.resize(Vector2i(427, 240))
	var back := [locked.cam_x, _arena(locked)]
	locked.free()
	if wide != [10926, [11000, 11428]] or back != [11000, [11000, 11427]]:
		return "bloqueada: %s, de vuelta %s" % [str(wide), str(back)]
	var free_cam := _camera(427)
	free_cam.cam_x = 11573
	free_cam.resize(Vector2i(576, 240))
	var edge := [free_cam.cam_x, free_cam.max_x]
	free_cam.free()
	if edge != [11424, 11424]:
		return "libre en el borde: %s" % str(edge)
	return true


static func _doomsday(width: int, decor: bool) -> Node2D:
	var sc: Node2D = DOOMSDAY.instantiate()
	sc.setup(Vector2i(width, 240), decor, _input(true))
	sc.level.auto_step = false
	return sc


func test_g_the_doomsday() -> Variant:
	for w: int in WIDTHS:
		var sc := _doomsday(w, false)
		var error := ""
		var inside := 0
		for i in 600:
			sc.level.tick()
			var p: FlightPlayer = sc.player
			var at := Vector2i(p.x_sub, p.y_sub) / C.SUBPIXELS_PER_PIXEL
			# Entra volando desde fuera por la izquierda; después no sale.
			var entered := inside > 0 or at.x >= C.FLIGHT_BOUND_LEFT_PX
			if entered:
				inside += 1
			if (entered and at.x < 0) or at.x > w or at.y < 0 or at.y > 240:
				error = "%d, tick %d: jugador %s" % [w, i, str(at)]
				break
		sc.free()
		if error != "":
			return error
		if inside < 200:
			return "%d: solo %d ticks dentro" % [w, inside]
	var resized := _doomsday(427, true)
	var boss_at: int = resized.level.boss.x_sub
	resized.resize_view(Vector2i(576, 240))
	var moved: int = (resized.level.boss.x_sub - boss_at) / C.SUBPIXELS_PER_PIXEL
	var cover: String = resized.backdrop.check_coverage()
	var view: Vector2i = resized.level.view_size
	resized.free()
	if moved != 149 or view != Vector2i(576, 240) or cover != "":
		return "cambio de tamaño: jefe %d, vista %s, fondo %s" % [moved, str(view), cover]
	for w: int in WIDTHS:
		var sc := _doomsday(w, true)
		var covered: String = sc.backdrop.check_coverage()
		sc.free()
		if covered != "":
			return "%d: %s" % [w, covered]
	return true


# El fondo de los dos actos cubre la vista, también tras cambiar de tamaño.
func test_h_parallax_cubre_la_vista() -> Variant:
	for act: Array in [["res://assets/final_fall/layout/act1.json", C.FRAME_FINAL_FALL_1],
			["res://assets/final_fall/layout/act2.json", C.FRAME_FINAL_FALL_2]]:
		var px: Node2D = PARALLAX_SCRIPT.new()
		px.build(act[0], act[1])
		var lv: Level = LEVEL_SCENE.instantiate()
		lv._ensure_camera()
		lv.camera.cam_x = 835
		lv.camera.cam_y = 1936
		var error := ""
		for w: int in [427, 520, 576]:
			lv.screen_size_override = Vector2i(w, 240)
			px.step(lv)
			for p: Variant in px.pieces:
				# Una pieza CENTERED no cubre la vista: a sus lados se ve el cielo.
				if p.h_edge == PARALLAX_SCRIPT.HEdge.CENTERED:
					continue
				var at: float = p.sprite.position.x
				if at > 835 or at + p.sprite.region_rect.size.x < 835 + w:
					error = "%d: %s en %d, caja %d" % [w, p.object, int(at), p.box_width]
		px.free()
		lv.free()
		if error != "":
			return error
	return true


func test_i_hud_y_tactiles_en_area_segura() -> Variant:
	var math := ScreenMode.safe_view_rect(Vector2i(520, 240), Vector2i(2600, 1200),
			Rect2i(100, 0, 2400, 1150))
	if math != Rect2i(20, 0, 480, 230):
		return "conversión: %s" % str(math)
	ScreenMode.screen_size_override = PHONE
	ScreenMode.safe_area_override = Rect2i(160, 30, PHONE.x - 320, PHONE.y - 90)
	ScreenMode.select(ScreenMode.Aspect.ASPECT_AUTO)
	var view := Vector2i(520, 240)
	var safe := ScreenMode.safe_rect(view)
	var sc: Node2D = ACT_1.instantiate()
	sc.setup(view, true, ReplayInput.new())
	var rects := {}
	for group: String in HudLayout.HUD_GROUPS:
		rects["hud " + group] = sc.hud.group_rect(group)
	for piece: String in ["stick", "jump", "pause"]:
		rects["táctil " + piece] = sc.touch_controls.piece_rect(piece)
	sc.free()
	ScreenMode.select(ScreenMode.DEFAULT_ASPECT)
	var fixed := ScreenMode.safe_rect(view)
	_reset()
	if safe.position.x <= 0 or safe.end.x >= view.x or safe.end.y >= view.y:
		return "área segura sin recorte: %s" % str(safe)
	if fixed != Rect2i(Vector2i.ZERO, view):
		return "los modos fijos recortan: %s" % str(fixed)
	for piece_name: String in rects:
		var r: Rect2i = rects[piece_name]
		if not r.has_area() or not safe.encloses(r):
			return "%s %s fuera de %s" % [piece_name, str(r), str(safe)]
	return true


## X del primer panel menos el centro de la vista.
static func _panel_x(width: int, offset: int) -> int:
	var view := ActResultsView.new()
	view.setup()
	var end := ActEnd.create(C.FRAME_FINAL_FALL_1)
	end.finished = 1
	end.panel_offsets[0] = offset
	view.update(end, Vector2i(width, 240))
	var x := int(view.panels[0].position.x) - width / 2
	view.free()
	return x


# El recuento sale del borde real y acaba en el mismo sitio.
func test_j_recuento_desde_el_borde() -> Variant:
	var start := _panel_x(427, -C.BONUS_PANEL_SLIDE) - _panel_x(576, -C.BONUS_PANEL_SLIDE)
	var rest := _panel_x(427, ActResultsView.WIDE_SETTLE) - _panel_x(576, ActResultsView.WIDE_SETTLE)
	if start < 70 or absi(rest) > 1:
		return "inicio %d, reposo %d" % [start, rest]
	return true


# Los replays guardan su pantalla: con "auto" en uso dan lo mismo.
func test_k_replay_en_auto() -> Variant:
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr")
	ScreenMode.screen_size_override = PHONE
	var s: Node = SESSION.instantiate()
	var ok: bool = s.start(PackedStringArray(["--replay", path, "--aspect", "auto"]), false)
	var got := []
	if ok:
		for i in s.file.frames.size():
			if s.result == "":
				s.level.tick()
		got = [s.result, s.level.camera.screen_size()]
	s.free()
	_reset()
	if got != ["REPLAY OK", Vector2i(320, 224)]:
		return "replay: %s" % str(got)
	return true
