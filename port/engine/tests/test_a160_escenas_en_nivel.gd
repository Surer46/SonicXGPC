extends RefCounted
## A160: las tres escenas de Final Fall Acto 2 en la escena real (nivel, dibujo,
## sonido, música, control).

const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const C = preload("res://engine/physics_constants.gd")
const SCREEN := Vector2i(426, 240)
## Puntos dentro de cada disparador. La y es desde donde se busca suelo, salvo en
## Fang: su disparador se cruza en el aire.
const EGG_AT := Vector2i(1180, 850)
const FANG_AT := Vector2i(9350, 1230)
const METAL_AT := Vector2i(6075, 1700)


static func _scene() -> Node:
	var s: Node = SCENE_2.instantiate()
	s.setup(SCREEN, true, ReplayInput.new())
	return s


static func _scenes(s: Node) -> FinalFallAct2Scenes:
	return s.level.zone_scenes


static func _music(s: Node) -> LevelMusic:
	return (s.get_node("LevelAudio") as LevelAudio).music


static func _place(s: Node, at: Vector2i) -> void:
	var lv: Level = s.level
	var p: Player = s.player
	var y := at.y
	while at != FANG_AT and y < lv.collision_map.height_px - 1 \
			and not Signpost.solid_at(lv.collision_map, at.x, y):
		y += 1
	p.set_pixel_position(at.x, y if at == FANG_AT else y - p.height_radius - 1)
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	lv.camera.reset_to_target()


static func _tick(s: Node, n := 1) -> void:
	for i in n:
		# Sin daño: la prueba mira las escenas, no los enemigos cercanos.
		s.player.invulnerable_time = 100
		s.level.tick()
		_music(s).sync()


static func _sounds(s: Node) -> Dictionary:
	var got := {}
	s.level.sound_requested.connect(func(n: String) -> void: got[n] = int(got.get(n, 0)) + 1)
	return got


## Claves "zscene_*" que se ven ahora, con textura y en la posición de su pieza.
static func _see(s: Node, seen: Dictionary) -> void:
	for part: Dictionary in _scenes(s).visible_parts():
		var sprite: Sprite2D = s.objects_view.sprite_of("zscene_%s" % part["key"])
		if sprite != null and sprite.visible and sprite.texture != null \
				and sprite.position == Vector2(part["x"], part["y"]):
			seen[part["key"]] = true


func test_eggman_en_el_nivel() -> Variant:
	var s := _scene()
	var lv: Level = s.level
	var p: Player = s.player
	var source := p.input_source
	var audio := GameAudio.shared()
	var sounds := _sounds(s)
	var errors: Array = []
	_tick(s)
	if audio.current_music_id() != "final_fall_act_1":
		errors.append("empieza con '%s'" % audio.current_music_id())
	if s.objects_view.sprite_of("zscene_eggman chase big#0") != null:
		errors.append("Eggman se ve antes del disparador")
	_place(s, EGG_AT)
	var seen := {}
	var shaken := false
	var transitions := 0
	var last_music := audio.current_music_id()
	for t in range(1, 721):
		_tick(s)
		_see(s, seen)
		for part: Dictionary in _scenes(s).visible_parts():
			if part["object"] == "Active 8" and part["handle"] != 1222:
				errors.append("cohete con handle %d" % part["handle"])
		shaken = shaken or lv.camera.offset != Vector2.ZERO
		if audio.current_music_id() != last_music:
			last_music = audio.current_music_id()
			transitions += 1
			if t != 341 or last_music != "music_transition":
				errors.append("tick %d música '%s'" % [t, last_music])
		if t == 200:
			if not p.last_input.up or p.control_locked:
				errors.append("no mira arriba: up=%s locked=%s" % [p.last_input.up, p.control_locked])
		# A188: mira arriba sin que la vista suba.
		if t == 320 and (p.camera_bias_offset != 0 or lv.triggers.background_state != 1):
			errors.append("tick 320: bias=%d fondo=%d" % [p.camera_bias_offset, lv.triggers.background_state])
		if t == 340 and (p.input_source != source or not p.control_locked):
			errors.append("tick 340: sigue sin entrada propia o ya libre")
		if t == 342 and (p.control_locked or p.input_source != source):
			errors.append("no recupera el control")
	_music(s).notify_track_finished()
	if audio.current_music_id() != "final_fall_zone_2007" or transitions != 1:
		errors.append("tras la transición '%s' (%d cambios)" % [audio.current_music_id(), transitions])
	for key: String in ["eggman chase big#0", "Active 8#0", "Active 8#1"]:
		if not seen.has(key):
			errors.append("sin dibujar %s" % key)
	var got := [sounds.get("dash", 0), sounds.get("39lo", 0), sounds.get("39short", 0)]
	if got != [4, 1, 8]:
		errors.append("sonidos dash/39lo/39short %s" % [got])
	if not shaken or lv.camera.offset != Vector2.ZERO:
		errors.append("sacudida: vista=%s final=%s" % [shaken, lv.camera.offset])
	for t: LevelTriggers.Trigger in lv.triggers.triggers:
		if t.trigger_type in FinalFallAct2Scenes.BG_TRIGGERS_REMOVED and t.active:
			errors.append("sigue el disparador %s" % t.trigger_type)
			break
	s.free()
	return true if errors.is_empty() else "; ".join(errors)


func test_fang_en_el_nivel() -> Variant:
	var s := _scene()
	var p: Player = s.player
	var sounds := _sounds(s)
	var errors: Array = []
	_place(s, FANG_AT)
	var seen := {}
	var explosions := false
	var shaken := false
	var locked := false
	for i in 500:
		_tick(s)
		_see(s, seen)
		explosions = explosions or not s.objects_view.effects.of_handle(424).is_empty()
		shaken = shaken or s.level.camera.offset != Vector2.ZERO
		locked = locked or p.control_locked
	for key: String in ["Active object 13#0", "Active object 14#0", "Active 16#0"]:
		if not seen.has(key):
			errors.append("sin dibujar %s" % key)
	if seen.has("fangbomb#0"):
		errors.append("fangbomb no debe dibujarse")
	var got := [sounds.get("Sound_Jump", 0), sounds.get("39lo", 0)]
	if got != [1, 1]:
		errors.append("sonidos salto/39lo %s" % [got])
	if not explosions or not shaken:
		errors.append("explosiones=%s sacudida=%s" % [explosions, shaken])
	if not locked or p.control_locked:
		errors.append("control: bloqueado=%s al final=%s" % [locked, p.control_locked])
	for key: String in ["Active object 13#0", "Active 16#0"]:
		if s.objects_view.sprite_of("zscene_%s" % key) != null:
			errors.append("%s sigue dibujado" % key)
	s.free()
	return true if errors.is_empty() else "; ".join(errors)


func test_metal_en_el_nivel() -> Variant:
	var form := UserSettings.active().doomsday_form
	UserSettings.active().doomsday_form = UserSettings.DoomsdayForm.SUPER
	var s := _scene()
	UserSettings.active().doomsday_form = form
	var p: Player = s.player
	var view: LevelObjectsView = s.objects_view
	var sounds := _sounds(s)
	var errors: Array = []
	_place(s, METAL_AT)
	var seen := {}
	var locked := false
	var order_ok := true
	var sides := {}
	var emeralds := 0
	var masters := 0
	var rockets := 0
	for i in 140:
		_tick(s)
		_see(s, seen)
		var parts := _scenes(s).visible_parts()
		var count := func(piece: String, handle: int) -> int:
			return parts.filter(func(q: Dictionary) -> bool:
				return q["object"] == piece and q["id"] == -1 and q["handle"] == handle).size()
		emeralds = maxi(emeralds, count.call("Active 19", 1290))
		masters = maxi(masters, count.call("Master Emerald", 334))
		rockets += parts.filter(func(q: Dictionary) -> bool: return q.get("handle", 0) == 1222).size()
		locked = locked or p.control_locked
		var metal: Sprite2D = view.sprite_of("zscene_Active object 8#0")
		for part: Dictionary in _scenes(s).visible_parts():
			if part["object"] != "Active 19" or metal == null:
				continue
			var em: Sprite2D = view.sprite_of("zscene_%s" % part["key"])
			if em != null and em.visible and metal.visible:
				sides[part["front"]] = true
				order_ok = order_ok and (em.get_index() > metal.get_index()) == part["front"]
	var keys := ["Active object 8#0", "Master Emerald#0"]
	for i in 7:
		keys.append("Active 19#%d" % i)
	for key: String in keys:
		if not seen.has(key):
			errors.append("sin dibujar %s" % key)
	if [emeralds, masters, rockets] != [7, 1, 0]:
		errors.append("esmeraldas/Master/cohetes %s" % [[emeralds, masters, rockets]])
	if not order_ok or sides.size() != 2:
		errors.append("orden de esmeraldas: ok=%s lados=%s" % [order_ok, sides.keys()])
	if sounds.get("dash", 0) != 1:
		errors.append("dash %d" % sounds.get("dash", 0))
	if not locked or p.control_locked:
		errors.append("control: bloqueado=%s al final=%s" % [locked, p.control_locked])
	s.free()
	return true if errors.is_empty() else "; ".join(errors)


## Morir (o reiniciar desde la pausa) a mitad de escena la deja como al empezar y
## devuelve entrada y control; pasado el punto de control suena ya la del Acto 2.
func test_morir_y_reaparecer() -> Variant:
	var s := _scene()
	var lv: Level = s.level
	var p: Player = s.player
	var source := p.input_source
	var audio := GameAudio.shared()
	var errors: Array = []
	for at: Vector2i in [EGG_AT, FANG_AT, METAL_AT]:
		_place(s, at)
		_tick(s, 90 if at != EGG_AT else 200)
		p.lives = C.LIVES_START
		PlayerHealth.kill(p)
		for i in 900:
			lv.tick()
			if not p.dead and not p.gone:
				break
		_tick(s, 2)
		var sc := _scenes(s)
		if p.control_locked or p.input_source != source or sc.egg_flag0 or sc.fang_started \
				or sc.metal_started or audio.current_music_id() != "final_fall_act_1":
			errors.append("muerte en %s: locked=%s música=%s" % [at, p.control_locked, audio.current_music_id()])

	var cp := LampPost.Checkpoint.new()
	cp.x = 2000
	cp.y = 800
	lv.checkpoints[p.get_instance_id()] = cp
	_place(s, EGG_AT)
	_tick(s, 200)
	lv.restart_from_checkpoint(p)
	_tick(s, 2)
	if p.control_locked or p.input_source != source or not _scenes(s).egg_done:
		errors.append("reinicio tras la escena: locked=%s" % p.control_locked)
	if audio.current_music_id() != "final_fall_zone_2007":
		errors.append("punto de control: música '%s'" % audio.current_music_id())
	if lv.triggers.background_state != 1:
		errors.append("punto de control: fondo %d" % lv.triggers.background_state)
	s.free()
	return true if errors.is_empty() else "; ".join(errors)


## Con dos jugadores, el que reaparece no reinicia la escena del otro.
func test_reaparicion_con_otro_jugador() -> Variant:
	var s := _scene()
	var lv: Level = s.level
	var p: Player = s.player
	var other := lv.add_player(ReplayInput.new(), p.pixel_x(), p.pixel_y())
	_place(s, EGG_AT)
	_tick(s, 100)
	_scenes(s).on_player_respawn(other, lv)
	var got := [_scenes(s).egg_flag0, _scenes(s).egg_a, p.control_locked]
	lv.remove_player(p)
	got.append(p.control_locked)
	s.free()
	return true if got == [true, 100, true, false] else "escena %s" % [got]
