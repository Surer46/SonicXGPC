class_name HumanInput
extends InputSource
## Lee las acciones de Godot (teclado, mando, controles táctiles que disparen
## acciones). Los flancos de salto y de cambio se calculan aquí, una vez por tick,
## para que no dependan del framerate de dibujo.

var action_left := &"move_left"
var action_right := &"move_right"
var action_up := &"move_up"
var action_down := &"move_down"
var action_jump := &"jump"
var action_swap := &"character_swap"
## Solo se lee si el proyecto define la acción.
var action_super := &"super_transform"
## false: el botón de cambio no llega al jugador (lo decide quien lo asigna).
var swap_enabled := true
## false: el botón Super no llega al jugador (A520, igual que el de cambio).
var super_enabled := true
## false: no llega nada al jugador (A513). Las teclas se siguen leyendo, así que
## al volver una dirección mantenida cuenta y un salto mantenido no dispara.
var control_enabled := true

var _jump_was_held := false
## Teclas y botones de salto apretados en el tick anterior, un bit por cada uno.
var _jump_sources := 0
var _swap_was_held := false
var _super_was_held := false


func poll() -> InputState:
	var s := InputState.new()
	s.left = Input.is_action_pressed(action_left)
	s.right = Input.is_action_pressed(action_right)
	s.up = Input.is_action_pressed(action_up)
	s.down = Input.is_action_pressed(action_down)
	s.jump_held = Input.is_action_pressed(action_jump)
	var sources := _pressed_sources(action_jump)
	s.jump_pressed = s.jump_held and (not _jump_was_held or (sources & ~_jump_sources) != 0)
	_jump_was_held = s.jump_held
	_jump_sources = sources
	var swap_held := Input.is_action_pressed(action_swap)
	s.swap_pressed = swap_enabled and swap_held and not _swap_was_held
	_swap_was_held = swap_held
	var super_held := InputMap.has_action(action_super) and Input.is_action_pressed(action_super)
	s.super_pressed = super_enabled and super_held and not _super_was_held
	_super_was_held = super_held
	return s if control_enabled else InputState.new()


## Cada tecla o botón de la acción cuenta por separado, como A, B y C en Mega
## Drive: apretar otro con el primero sostenido es una pulsación nueva. Los
## controles táctiles disparan la acción sin tecla y dependen solo de ella.
static func _pressed_sources(action: StringName) -> int:
	var mask := 0
	var events := InputMap.action_get_events(action)
	for i in events.size():
		if _is_source_pressed(events[i]):
			mask |= 1 << i
	return mask


static func _is_source_pressed(event: InputEvent) -> bool:
	if event is InputEventKey:
		if event.physical_keycode != KEY_NONE:
			return Input.is_physical_key_pressed(event.physical_keycode)
		return Input.is_key_pressed(event.keycode)
	if event is InputEventJoypadButton:
		var pads := Input.get_connected_joypads()
		return pads.any(func(pad: int) -> bool:
			return (event.device < 0 or event.device == pad) and Input.is_joy_button_pressed(pad, event.button_index))
	return false
