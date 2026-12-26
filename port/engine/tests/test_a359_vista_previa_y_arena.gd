extends RefCounted
## A359: el nivel de muestra del editor de posiciones no toca la música del menú.
## A360: contra Fang, Knuckles no sale de la vista en ningún formato.

const OPTIONS := preload("res://menus/options/options_screen.tscn")
const ACT := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const CONFIG := "user://test_a359_settings.cfg"
const MENU_VIEW := Vector2i(427, 240)
const VIEWS: Array[Vector2i] = [Vector2i(320, 224), Vector2i(384, 240), Vector2i(427, 240), Vector2i(520, 240)]
## Anchos de AUTO, cambiando la ventana en plena pelea.
const AUTO_WIDTHS: Array[int] = [576, 384, 500, 427]
const EDGE := 16
const PUSH := 0x600
const PUSH_TICKS := 120


func test_el_editor_no_corta_la_musica_del_menu() -> Variant:
	var previous := ScreenMode.config_path
	ScreenMode.config_path = CONFIG
	var audio := GameAudio.shared()
	audio.stop_all()
	MenuAudio.enter()
	var screen: OptionsScreen = OPTIONS.instantiate()
	screen.auto_change_scene = false
	screen.setup(MENU_VIEW, true, UserSettings.active(), CONFIG)
	audio.play_music("Final Fall Act 1", true, true)
	var expected := audio.current_music_id()
	var err := "" if expected != "" else "la prueba no puso música; "
	for mode: LayoutEditor.Mode in [LayoutEditor.Mode.CONTROLS, LayoutEditor.Mode.HUD, LayoutEditor.Mode.FPS]:
		screen._open_editor(mode)
		if screen.layout_editor().preview_hud() == null:
			err += "modo %d: sin nivel de muestra; " % mode
		if audio.current_music_id() != expected:
			err += "modo %d: al abrir suena '%s'; " % [mode, audio.current_music_id()]
		screen._on_editor_closed(false)
		if audio.current_music_id() != expected:
			err += "modo %d: al cerrar suena '%s'; " % [mode, audio.current_music_id()]
	screen.free()
	audio.stop_all()
	DirAccess.remove_absolute(CONFIG)
	ScreenMode.config_path = previous
	return true if err == "" else err


func test_un_acto_con_terreno_tambien_puede_callar() -> Variant:
	var audio := GameAudio.shared()
	audio.stop_all()
	var scene: Node = ACT.instantiate()
	scene.set("with_audio", false)
	scene.setup(MENU_VIEW, true, ReplayInput.new())
	var heard := audio.current_music_id()
	scene.free()
	audio.stop_all()
	return true if heard == "" else "suena '%s'" % heard


func test_knuckles_no_sale_de_la_vista_contra_fang() -> Variant:
	var previous := MenuRoutes.launched_character_id
	var err := ""
	for view in VIEWS:
		MenuRoutes.launched_character_id = CharacterCatalog.ID_KNUCKLES
		var scene: Node = ACT.instantiate()
		scene.setup(view, false, ReplayInput.new())
		err += _fight(scene, view)
		scene.free()
	MenuRoutes.launched_character_id = previous
	return true if err == "" else err


static func _fight(scene: Node, view: Vector2i) -> String:
	var level: Level = scene.level
	var player: Player = scene.player
	var fang: FangBoss = null
	for boss: BossActor in level.bosses:
		if boss is FangBoss:
			fang = boss
	if fang == null:
		return "%s: sin Fang; " % view
	var start := level.triggers.rect_of("fang_boss_start")
	player.set_pixel_position(start.position.x + 4, start.end.y - 60)
	level.camera.reset_to_target()
	for i in 600:
		level.tick()
		if fang.fight_on:
			break
	if not fang.fight_on:
		return "%s: la pelea no empieza; " % view
	var err := ""
	err += _push_both_ways(level, player, fang)
	if view == MENU_VIEW:
		for width in AUTO_WIDTHS:
			scene.resize_view(Vector2i(width, view.y))
			err += _push_both_ways(level, player, fang)
	fang.hits_left = 0
	for i in 900:
		player.rings = 50
		level.tick()
	if fang.fight_on or player.level_left != 0 or player.level_right != level.collision_map.width_px:
		err += "%s: tras la pelea siguen los topes %d..%d; " % [view, player.level_left, player.level_right]
	return err


static func _push_both_ways(level: Level, player: Player, fang: FangBoss) -> String:
	var width := level.camera.screen_size().x
	for push in [PUSH, -PUSH]:
		for i in PUSH_TICKS:
			player.rings = 50
			player.gsp = push
			if not player.grounded:
				player.xsp = push
			level.tick()
			var x := player.pixel_x() - level.camera.cam_x
			if not fang.fight_on:
				return "ancho %d: la pelea acabó antes de medir; " % width
			if x < EDGE or x > width - EDGE:
				return "ancho %d: Knuckles en %d de la vista; " % [width, x]
	return ""
