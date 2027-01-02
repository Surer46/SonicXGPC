class_name BonusAudio
extends RefCounted
## Música y efectos de las fases de bonus, a partir de las señales de la
## simulación. Guía: docs/eventos/bonus-stages.md, §2.5.

const MUSIC := "0A Bonus Stage"
const EFFECTS: Array[String] = [
	"S3K_A0", "S3K_6A", "S3K_6B", "S3K_B2", "Sound_Ring", "2c", "KC_42",
	"Sound_FlameShieldGet", "Sound_AquaticShieldGet", "Sound_MagneticShieldGet",
	"WarpRing", "EnterSS", "zoneend", "Blip", "Jingle",
]
const _SHIELD_SOUNDS := {
	BonusItems.SHIELD_FIRE: "Sound_FlameShieldGet",
	BonusItems.SHIELD_WATER: "Sound_AquaticShieldGet",
	BonusItems.SHIELD_MAGNETIC: "Sound_MagneticShieldGet",
}

var audio: GameAudio
## Lo pedido a GameAudio, en orden (para pruebas).
var played: Array[String] = []

var _run: BonusRun


## Carga todo el sonido de la fase, conecta las señales y arranca la música.
func setup(run: BonusRun, p_audio: GameAudio = null) -> void:
	_run = run
	audio = p_audio if p_audio != null else GameAudio.shared()
	AudioCatalog.load_stream(MUSIC, true)
	for sample in EFFECTS:
		AudioCatalog.load_stream(sample, false)
	run.flight.boosted.connect(_play.bind("S3K_A0"))
	run.items.blue_orb_collected.connect(_on_orb)
	run.items.red_orb_hit.connect(_play_at.bind("S3K_6B"))
	run.items.green_orb_collected.connect(_on_orb)
	run.items.ring_collected.connect(_on_ring)
	run.items.shield_collected.connect(_on_shield)
	run.items.life_collected.connect(_play_at.bind("KC_42"))
	run.items.hazard_hit.connect(_on_hazard)
	for hoop in run.hoops:
		hoop.crossed.connect(_on_hoop)
	run.ending_started.connect(_on_ending)
	run.fail_flashed.connect(_play.bind("S3K_6A"))
	audio.play_music(MUSIC, true)
	played.append(MUSIC)


func stop() -> void:
	if audio != null:
		audio.stop_music()


func set_paused(paused: bool) -> void:
	if audio != null:
		audio.set_gameplay_paused(paused)


func stop_all() -> void:
	if audio != null:
		audio.stop_music()
		audio.stop_effects()


func _play(sample: String) -> void:
	audio.play_effect(sample)
	played.append(sample)


func _play_at(_at: Vector2i, sample: String) -> void:
	_play(sample)


func _on_orb(_value: int, _at: Vector2i) -> void:
	_play("S3K_6B")


func _on_ring(_amount: int, _at: Vector2i) -> void:
	_play("Sound_Ring")


func _on_shield(shield_type: int, _at: Vector2i) -> void:
	_play(_SHIELD_SOUNDS[shield_type])


func _on_hazard(_rings: int, _had_shield: bool, _at: Vector2i) -> void:
	_play("2c")


func _on_hoop(_hoop_type: String) -> void:
	_play("WarpRing")


## B1 #103, #130, #138, #162-#170.
func _on_ending(reason: StringName) -> void:
	if reason == BonusRun.END_TIME:
		_play("S3K_B2")
	if reason != BonusRun.END_WON:
		return
	stop()
	_play("S3K_6A")
	_play("EnterSS")
	_run.results.fanfare.connect(_play.bind("zoneend"))
	_run.results.blip.connect(_play.bind("Blip"))
	_run.results.jingle.connect(_play.bind("Jingle"))
