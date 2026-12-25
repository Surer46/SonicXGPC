class_name SpecialStageAudio
extends RefCounted
## Controlador de música y efectos de las fases especiales (frame 6).
## Conecta las señales de SpecialStageRun y SpecialStageResults con GameAudio,
## alternando canal izquierdo/derecho en cada anillo (#548-#550).

var audio: GameAudio = null
var last_ring_side: int = GameAudio.SIDE_CENTER_CHANNEL
var played_log: Array[Dictionary] = []

var _run: SpecialStageRun = null
var _results: SpecialStageResults = null
var _next_ring_left: bool = true


func setup(
	p_run: SpecialStageRun,
	p_results: SpecialStageResults,
	p_audio: GameAudio = null,
	start_music: bool = true
) -> void:
	disconnect_signals()
	_run = p_run
	_results = p_results
	audio = p_audio if p_audio != null else GameAudio.shared()
	_next_ring_left = true
	last_ring_side = GameAudio.SIDE_CENTER_CHANNEL
	played_log.clear()
	if _run != null and not _run.sound_requested.is_connected(_on_sound_requested):
		_run.sound_requested.connect(_on_sound_requested)
	if _results != null and not _results.sound_requested.is_connected(_on_sound_requested):
		_results.sound_requested.connect(_on_sound_requested)
	if start_music:
		start_stage_music()


func disconnect_signals() -> void:
	if _run != null and _run.sound_requested.is_connected(_on_sound_requested):
		_run.sound_requested.disconnect(_on_sound_requested)
	if _results != null and _results.sound_requested.is_connected(_on_sound_requested):
		_results.sound_requested.disconnect(_on_sound_requested)


func start_stage_music() -> void:
	if audio == null:
		return
	audio.play_music(
		SpecialStageConstants.MUSIC_SPECIAL_STAGE,
		true,
		false,
		SpecialStageConstants.MUSIC_SPECIAL_STAGE_VOLUME
	)
	played_log.append({
		"kind": "music",
		"sample": SpecialStageConstants.MUSIC_SPECIAL_STAGE,
		"loop": true,
	})


func set_paused(paused: bool) -> void:
	if audio == null:
		return
	audio.set_gameplay_paused(paused)


func stop_all_stage_audio() -> void:
	if audio == null:
		return
	audio.stop_music()
	audio.stop_effects()


func _on_sound_requested(sound_id: String) -> void:
	if audio == null:
		return
	match sound_id:
		"ring":
			var side := GameAudio.SIDE_LEFT_CHANNEL if _next_ring_left else GameAudio.SIDE_RIGHT_CHANNEL
			_next_ring_left = not _next_ring_left
			last_ring_side = side
			_play_sfx(SpecialStageConstants.SFX_RING, side)
		"jump":
			_play_sfx(SpecialStageConstants.SFX_JUMP)
		"track_switch":
			_play_sfx(SpecialStageConstants.SFX_TRACK_SWITCH)
		"bomb_hit":
			audio.stop_sample(SpecialStageConstants.SFX_BOMB_HIT)
			_play_sfx(SpecialStageConstants.SFX_BOMB_HIT)
		"lose_rings":
			_play_sfx(SpecialStageConstants.SFX_LOSE_RINGS)
		"ring_check_pass":
			_play_sfx(SpecialStageConstants.SFX_RING_CHECK_PASS)
		"ring_check_fail":
			_play_sfx(SpecialStageConstants.SFX_RING_CHECK_FAIL)
		"road_appear":
			_play_sfx(SpecialStageConstants.SFX_ROAD_APPEAR)
		"road_disappear":
			_play_sfx(SpecialStageConstants.SFX_ROAD_DISAPPEAR)
		"fall_void":
			audio.stop_music()
			_play_sfx(SpecialStageConstants.SFX_FALL_VOID)
		"fail_fade":
			audio.stop_music()
			_play_sfx(SpecialStageConstants.SFX_WARP_FADE)
		"emerald_spawn":
			_play_sfx(SpecialStageConstants.SFX_EMERALD_SPAWN)
		"win_fade":
			audio.stop_music()
			_play_sfx(SpecialStageConstants.SFX_WARP_FADE)
		"stage_clear":
			audio.play_music(SpecialStageConstants.SFX_STAGE_CLEAR, false)
			played_log.append({
				"kind": "music",
				"sample": SpecialStageConstants.SFX_STAGE_CLEAR,
				"loop": false,
			})
		"results_blip":
			_play_sfx(SpecialStageConstants.SFX_RESULTS_BLIP)
		"results_jingle":
			_play_sfx(SpecialStageConstants.SFX_RESULTS_JINGLE)
		"super_unlocked":
			_play_sfx(SpecialStageConstants.SFX_SUPER_UNLOCKED)


func _play_sfx(sample: String, side: int = GameAudio.SIDE_CENTER_CHANNEL) -> void:
	audio.play_effect(sample, side)
	played_log.append({
		"kind": "effect",
		"sample": sample,
		"side": side,
	})
