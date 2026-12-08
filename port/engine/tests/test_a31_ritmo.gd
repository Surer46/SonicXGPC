extends RefCounted
## A31: ritmo de las animaciones de caminar, correr y peel-out
## (docs/DECISIONES.md, sección A31). Los valores esperados salen de las reglas
## de esa sección, no del animador.

const H := preload("res://engine/tests/helpers.gd")
const SESSION := preload("res://engine/replay/replay_session.tscn")
const SPEEDS_PX: Array[int] = [1, 2, 4, 6, 8, 10, 12]


# Medición (no falla por valores): imágenes de cada animación y ticks del replay
# de ejemplo en los que Sonic va a 4 px/tick o más.
func test_0_medicion() -> Variant:
	var data := PlayerAnimationData.for_object(PlayerAnimator.SONIC_OBJECT_HANDLE)
	for index: int in [1, 2, 29, 7, 13]:
		var d := data.get_direction(index, 0)
		print("A31 anim %d: %d imágenes, velocidad JSON %d" % [index, d.frame_count(), d.speed])
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr")
	var s: Node = SESSION.instantiate()
	if not s.start(PackedStringArray(["--replay", path]), true):
		var why: String = s.error_message
		s.free()
		return why
	var spans := []
	var start := -1
	for t in s.file.frames.size():
		s.level.tick()
		var fast: bool = absi(s.player.gsp) >= 4 << 8
		if fast and start < 0:
			start = t + 1
		elif not fast and start >= 0:
			spans.append([start, t, PlayerAnimator.speed_px(s.player)])
			start = -1
	print("A31 ff1-ejemplo, %d ticks; tramos a >= 4 px/tick: %s" % [s.file.frames.size(), str(spans)])
	s.free()
	return true
