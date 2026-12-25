class_name SpecialStageResults
extends RefCounted
## Simulación de la pantalla de resultados al ganar una fase especial (#485-#522).
## Cuenta bonos (Ring Bonus, Perfect -> Total), avanza los desplazamientos de textos,
## controla el revelado de la esmeralda ganada (por fase, nunca por cantidad),
## activa el aviso de Super con las siete y emite señales de sonido y puntuación.
## No conoce ningún nodo de presentación ni de audio.

signal sound_requested(sound_id: String)
signal score_added(delta: int)
signal finished

var active: bool = false
var completed: bool = false
var stage_number: int = 1
var character_id: int = PhysicsConstants.CHARACTER_SONIC

var owned_before: Array[bool] = []
var owned_after: Array[bool] = []
var all_seven_owned: bool = false

var timer: int = 0
var post_ticks: int = 0
var tally_done: bool = false
var super_message_active: bool = false

var ring_bonus: int = 0
var perfect_bonus: int = 0
var total_score: int = 0
var score_earned: int = 0

var title_offset: float = SpecialStageConstants.RESULTS_SLIDE_DISTANCE
var ring_bonus_offset: float = SpecialStageConstants.RESULTS_SLIDE_DISTANCE
var perfect_offset: float = SpecialStageConstants.RESULTS_SLIDE_DISTANCE
var total_offset: float = SpecialStageConstants.RESULTS_SLIDE_DISTANCE
var title_exit_shift: float = 0.0
var super_msg_offset: float = SpecialStageConstants.RESULTS_SUPER_SLIDE_DISTANCE

## Progreso del revelado de la esmeralda recién ganada:
## - SUPER: alfa de coloración de la piedra (0..128, paso 8).
## - HYPER: progreso de salida y ascenso de la Chaos Emerald chica (0.0..1.0).
var stone_color_alpha: int = 0
var hyper_rise_ticks: int = 0
var exit_fade_alpha: float = 0.0

var _blip_counter: int = 0


func reset() -> void:
	active = false
	completed = false
	stage_number = 1
	character_id = PhysicsConstants.CHARACTER_SONIC
	owned_before = _empty_emeralds()
	owned_after = _empty_emeralds()
	all_seven_owned = false
	timer = 0
	post_ticks = 0
	tally_done = false
	super_message_active = false
	ring_bonus = 0
	perfect_bonus = 0
	total_score = 0
	score_earned = 0
	title_offset = SpecialStageConstants.RESULTS_SLIDE_DISTANCE
	ring_bonus_offset = SpecialStageConstants.RESULTS_SLIDE_DISTANCE
	perfect_offset = SpecialStageConstants.RESULTS_SLIDE_DISTANCE
	total_offset = SpecialStageConstants.RESULTS_SLIDE_DISTANCE
	title_exit_shift = 0.0
	super_msg_offset = SpecialStageConstants.RESULTS_SUPER_SLIDE_DISTANCE
	stone_color_alpha = 0
	hyper_rise_ticks = 0
	exit_fade_alpha = 0.0
	_blip_counter = 0


func start(
	p_stage_number: int,
	p_character_id: int,
	p_rings: int,
	p_perfect: bool,
	p_owned_before: Array = []
) -> void:
	reset()
	active = true
	stage_number = clampi(p_stage_number, 1, SpecialStageConstants.STAGE_COUNT)
	character_id = p_character_id
	owned_before = _sanitize_emeralds(p_owned_before)
	owned_after = owned_before.duplicate()
	owned_after[stage_number - 1] = true
	all_seven_owned = owned_after.count(true) >= SpecialStageConstants.STAGE_COUNT
	ring_bonus = maxi(0, p_rings) * SpecialStageConstants.RING_BONUS_MULT
	perfect_bonus = SpecialStageConstants.PERFECT_BONUS if p_perfect else 0


func hyper_rise_progress() -> float:
	return clampf(
		float(hyper_rise_ticks) / float(SpecialStageConstants.RESULTS_HYPER_RISE_TICKS),
		0.0,
		1.0
	)


func step() -> void:
	if not active or completed:
		return
	timer += 1
	_step_slides()
	_step_emerald_reveal()
	_step_tally()
	_step_post_tally()


func _step_slides() -> void:
	var step_px := SpecialStageConstants.RESULTS_SLIDE_STEP
	if timer > SpecialStageConstants.RESULTS_TITLE_SLIDE_TICK and title_offset > 0.0:
		title_offset = maxf(0.0, title_offset - step_px)
	if timer > SpecialStageConstants.RESULTS_RING_SLIDE_TICK and ring_bonus_offset > 0.0:
		ring_bonus_offset = maxf(0.0, ring_bonus_offset - step_px)
	if timer > SpecialStageConstants.RESULTS_PERFECT_SLIDE_TICK and perfect_offset > 0.0:
		perfect_offset = maxf(0.0, perfect_offset - step_px)
	if timer > SpecialStageConstants.RESULTS_TOTAL_SLIDE_TICK and total_offset > 0.0:
		total_offset = maxf(0.0, total_offset - step_px)


func _step_emerald_reveal() -> void:
	if timer <= SpecialStageConstants.RESULTS_EMERALD_REVEAL_TICK:
		return
	if stone_color_alpha < SpecialStageConstants.NOTICE_FADE_MAX:
		stone_color_alpha = mini(
			SpecialStageConstants.NOTICE_FADE_MAX,
			stone_color_alpha + SpecialStageConstants.RESULTS_EMERALD_FADE_STEP
		)
	if hyper_rise_ticks < SpecialStageConstants.RESULTS_HYPER_RISE_TICKS:
		hyper_rise_ticks += 1


func _step_tally() -> void:
	if tally_done or timer <= SpecialStageConstants.RESULTS_TALLY_START_TICK:
		return
	var delta := 0
	if ring_bonus > 0:
		delta = mini(ring_bonus, SpecialStageConstants.RESULTS_TALLY_STEP)
		ring_bonus -= delta
	elif perfect_bonus > 0:
		delta = mini(perfect_bonus, SpecialStageConstants.RESULTS_TALLY_STEP)
		perfect_bonus -= delta

	if delta > 0:
		total_score += delta
		score_earned += delta
		score_added.emit(delta)
		_blip_counter += 1
		if _blip_counter >= SpecialStageConstants.RESULTS_BLIP_INTERVAL_TICKS:
			_blip_counter = 0
			sound_requested.emit("results_blip")
	if ring_bonus == 0 and perfect_bonus == 0:
		tally_done = true
		sound_requested.emit("results_jingle")


func _step_post_tally() -> void:
	if not tally_done:
		return
	post_ticks += 1
	if not all_seven_owned:
		if post_ticks > SpecialStageConstants.RESULTS_EXIT_FADE_NORMAL:
			exit_fade_alpha = clampf(
				float(post_ticks - SpecialStageConstants.RESULTS_EXIT_FADE_NORMAL)
				/ SpecialStageConstants.RESULTS_EXIT_FADE_TICKS,
				0.0,
				1.0
			)
		if post_ticks > SpecialStageConstants.RESULTS_EXIT_DONE_NORMAL:
			completed = true
			finished.emit()
		return

	if post_ticks == SpecialStageConstants.RESULTS_SUPER_MSG_TICK + 1:
		super_message_active = true
		sound_requested.emit("super_unlocked")
	if post_ticks > SpecialStageConstants.RESULTS_SUPER_MSG_TICK and super_msg_offset > 0.0:
		var step_px := minf(SpecialStageConstants.RESULTS_SUPER_SLIDE_STEP, super_msg_offset)
		super_msg_offset -= step_px
		title_exit_shift += step_px
	if post_ticks > SpecialStageConstants.RESULTS_EXIT_FADE_ALL_SEVEN:
		exit_fade_alpha = clampf(
			float(post_ticks - SpecialStageConstants.RESULTS_EXIT_FADE_ALL_SEVEN)
			/ SpecialStageConstants.RESULTS_EXIT_FADE_TICKS,
			0.0,
			1.0
		)
	if post_ticks > SpecialStageConstants.RESULTS_EXIT_DONE_ALL_SEVEN:
		completed = true
		finished.emit()


static func _empty_emeralds() -> Array[bool]:
	var out: Array[bool] = []
	for _i in SpecialStageConstants.STAGE_COUNT:
		out.append(false)
	return out


static func _sanitize_emeralds(raw: Array) -> Array[bool]:
	var out := _empty_emeralds()
	for i in mini(raw.size(), SpecialStageConstants.STAGE_COUNT):
		out[i] = bool(raw[i])
	return out
