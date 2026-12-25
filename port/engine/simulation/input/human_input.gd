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

var _jump_was_held := false
var _swap_was_held := false


func poll() -> InputState:
	var s := InputState.new()
	s.left = Input.is_action_pressed(action_left)
	s.right = Input.is_action_pressed(action_right)
	s.up = Input.is_action_pressed(action_up)
	s.down = Input.is_action_pressed(action_down)
	s.jump_held = Input.is_action_pressed(action_jump)
	s.jump_pressed = s.jump_held and not _jump_was_held
	_jump_was_held = s.jump_held
	var swap_held := Input.is_action_pressed(action_swap)
	s.swap_pressed = swap_held and not _swap_was_held
	_swap_was_held = swap_held
	return s
