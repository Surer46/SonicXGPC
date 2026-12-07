extends RefCounted
## A22: grabar la entrada de una partida en un archivo y reproducirla.

const SCENE_1 := preload("res://levels/final_fall_1.tscn")
const MODOS := preload("res://engine/tests/test_a3_modos.gd")
const SCREEN := Vector2i(320, 224)


## Recorrido corto del Acto 1: espera, corre, salta, vuelve y carga spindash.
static func _short_input() -> ReplayInput:
	var r := ReplayInput.new()
	r.add(InputState.make(), 90)
	r.add(InputState.make(false, true), 90)
	r.add(InputState.make(false, true, false, false, true, true), 1)
	r.add(InputState.make(false, true, false, false, false, true), 20)
	r.add(InputState.make(false, true), 60)
	r.add(InputState.make(true), 60)
	r.add(InputState.make(), 60)
	r.add(InputState.make(false, false, false, true), 5)
	r.add(InputState.make(false, false, false, true, true, true), 1)
	r.add(InputState.make(false, false, false, true), 10)
	r.add(InputState.make(), 90)
	return r


## Corre ticks ticks del Acto 1 con la fuente dada: [hash, x_sub, y_sub].
static func _run_act(source: InputSource, ticks: int) -> Array:
	var sc: Node2D = SCENE_1.instantiate()
	sc.setup(SCREEN, false, source)
	var h := 0
	for i in ticks:
		sc.level.tick()
		h = MODOS._hash_step(h, sc.player)
	var out := [h, sc.player.x_sub, sc.player.y_sub]
	sc.free()
	return out


# a) El grabador no altera la partida y guarda exactamente lo que entregó.
func test_a_grabar_no_altera_la_partida() -> Variant:
	var ticks := _short_input().frames.size()
	var plain := _run_act(_short_input(), ticks)
	var rec := RecordingInput.new(_short_input())
	var recorded := _run_act(rec, ticks)
	if plain != recorded:
		return "sin grabador %s, con grabador %s" % [str(plain), str(recorded)]
	var want := _short_input().frames
	if rec.frames.size() != ticks:
		return "grabó %d estados en %d ticks" % [rec.frames.size(), ticks]
	for i in ticks:
		if not rec.frames[i].equals(want[i]):
			return "estado distinto en el índice %d" % i
	return true
