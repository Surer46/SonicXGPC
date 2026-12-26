extends RefCounted
## A331: ni el anillo gigante ni la esmeralda cortan la música: suena hasta que
## cambia la escena. Al pararla, LevelMusic la volvía a empezar.

const FF1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const PALACE := preload("res://levels/hidden_palace/hidden_palace.tscn")


func test_la_musica_no_se_corta() -> Variant:
	var audio := GameAudio.shared()
	var act: Node2D = FF1.instantiate()
	act.setup(Vector2i(427, 240), true, InputSource.new())
	var departure := EmeraldDeparture.attach(act)
	audio.play_music(SpecialStageConstants.MUSIC_SPECIAL_STAGE)
	departure._on_requested(1, 0)
	var after_ring := audio.current_music_id()
	act.free()
	var palace: Node2D = PALACE.instantiate()
	palace.configure(1, [])
	palace.setup(Vector2i(427, 240), true, InputSource.new())
	audio.play_music(SpecialStageConstants.MUSIC_SPECIAL_STAGE)
	palace._on_pedestal_activated(1)
	var after_emerald := audio.current_music_id()
	palace.free()
	EmeraldTrip.reset()
	GameAudio.reset_shared()
	if after_ring == "" or after_emerald == "":
		return "música tras el anillo «%s», tras la esmeralda «%s»" % [after_ring, after_emerald]
	return true
