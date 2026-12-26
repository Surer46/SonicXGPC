extends RefCounted
## A329: cada tecla de salto es una pulsación propia, como A, B y C en Mega
## Drive. Alternar dos sin soltar la primera carga el Spin Dash.

const H := preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")


static func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


static func _release() -> void:
	for code: Key in [KEY_Z, KEY_SPACE, KEY_DOWN]:
		_key(code, false)


func test_segunda_tecla_con_la_primera_sostenida() -> Variant:
	var source := HumanInput.new()
	var got: Array = []
	_release()
	source.poll()
	for step: Array in [[KEY_Z, true], [KEY_SPACE, true], [], [KEY_Z, false], [KEY_Z, true], [KEY_SPACE, false]]:
		if not step.is_empty():
			_key(step[0], step[1])
		var s := source.poll()
		got.append([s.jump_pressed, s.jump_held])
	_release()
	var expected := [[true, true], [true, true], [false, true], [false, true], [true, true], [false, true]]
	return true if got == expected else "pulsaciones %s; esperado %s" % [got, expected]


## Los controles táctiles disparan la acción sin tecla.
func test_accion_sin_tecla() -> Variant:
	var source := HumanInput.new()
	_release()
	source.poll()
	var got: Array = []
	for down: bool in [true, true, false, true]:
		if down:
			Input.action_press(&"jump")
		else:
			Input.action_release(&"jump")
		got.append(source.poll().jump_pressed)
	Input.action_release(&"jump")
	return true if got == [true, false, false, true] else "pulsaciones %s" % str(got)


func test_dos_teclas_cargan_mas_el_spin_dash() -> Variant:
	var one := _charge([KEY_Z])
	var two := _charge([KEY_Z, KEY_SPACE])
	return true if one > 0 and two > one else "carga con una tecla %d, con dos %d" % [one, two]


## Carga tras apretar las teclas seguidas, sin soltar ninguna.
static func _charge(keys: Array) -> int:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(H.flat_floor_map())
	lv.set_objects([], [], [])
	var p := lv.add_player(HumanInput.new(), 100, 140)
	p.grounded = true
	_release()
	_key(KEY_DOWN, true)
	for i in 5:
		lv.tick()
	_key(KEY_Z, true)
	lv.tick()
	_key(KEY_Z, false)
	lv.tick()
	for code: Key in keys:
		_key(code, true)
		lv.tick()
	var charge := p.spindash_counter
	_release()
	lv.free()
	return charge
