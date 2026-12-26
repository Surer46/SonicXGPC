extends RefCounted
## A361: Data Select elige zona y siempre la empieza en su primer acto; CONTINUE
## es quien retoma el acto guardado.

const SCREEN := preload("res://menus/data_select/data_select_screen.tscn")
const TEST_SAVE := "user://test_a361_saves.json"
const VIEW := Vector2i(427, 240)
const DOOMSDAY := "res://levels/the_doomsday/flight/the_doomsday.tscn"
const FF1 := "res://levels/final_fall/act_1/final_fall_1.tscn"
const FF2 := "res://levels/final_fall/act_2/final_fall_2.tscn"


static func _launch(character: String, zone_steps: int) -> Array:
	SaveStore.new_game(1, character)
	SaveStore.update_progress({"zone_id": "final_fall", "act_index": 1})
	var kept := SaveStore.start_scene(1)
	var screen: DataSelectScreen = SCREEN.instantiate()
	screen.auto_step = false
	screen.auto_change_scene = false
	screen.setup(VIEW, false)
	screen.selected_column = 1
	for i in absi(zone_steps):
		screen._change_vertical(signi(zone_steps))
	screen._refresh_all()
	var badge: String = screen.classic_view().card_node(1).badge_label_text()
	var shown := screen._shown_scene()
	screen._activate_selected(false)
	var target := screen.pending_scene_path
	screen.free()
	return [kept, badge, shown, target, SaveStore.start_scene(1)]


func test_cada_zona_empieza_en_su_primer_acto() -> Variant:
	var previous := SaveStore.save_path
	SaveStore.save_path = TEST_SAVE
	DirAccess.remove_absolute(TEST_SAVE)
	SaveStore.load_saves()
	var err := ""
	for character in [CharacterCatalog.ID_SONIC, CharacterCatalog.ID_TAILS, CharacterCatalog.ID_KNUCKLES]:
		# Antes de entrar en Data Select, CONTINUE retoma el Acto 2.
		var got := _launch(character, 0)
		if got != [FF2, "ACT 1", FF1, FF1, FF1]:
			err += "%s en su zona: %s; " % [character, got]
		got = _launch(character, 9)
		if got != [FF2, "ACT 1", FF1, FF1, FF1]:
			err += "%s bajando: %s; " % [character, got]
	var first := _launch(CharacterCatalog.ID_SONIC, -9)
	if first != [FF2, "START", DOOMSDAY, DOOMSDAY, DOOMSDAY]:
		err += "Sonic subiendo: %s; " % str(first)
	DirAccess.remove_absolute(TEST_SAVE)
	SaveStore.save_path = previous
	SaveStore.load_saves()
	return true if err == "" else err


func test_terminar_una_zona_abre_la_siguiente_cuando_exista() -> Variant:
	var finished := {"last_finished": {"zone_id": "final_fall", "act_index": 1}}
	var expected := ActCatalog.zone_index_after(FF2)
	if SaveStore.zone_opened_by(finished) != expected or SaveStore.zone_opened_by({}) != -1:
		return "zona abierta por la partida: %d" % SaveStore.zone_opened_by(finished)
	# Con todas las escenas previstas ya hechas, sigue la zona de después.
	if ActCatalog.zone_index_after(FF2, ActCatalog.ZONES, false) != 2:
		return "tras Final Fall 2: %d" % ActCatalog.zone_index_after(FF2, ActCatalog.ZONES, false)
	# El Acto 1 terminado no abre otra zona.
	if ActCatalog.zone_index_after(FF1, ActCatalog.ZONES, false) != 1:
		return "tras Final Fall 1: %d" % ActCatalog.zone_index_after(FF1, ActCatalog.ZONES, false)
	return true
