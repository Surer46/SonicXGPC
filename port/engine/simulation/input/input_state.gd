class_name InputState
extends RefCounted
## Estado de entrada de UN tick. Lo entrega una InputSource; el jugador solo
## lee esto (regla 6d: nunca lee Input directamente).

var left := false
var right := false
var up := false
var down := false
## Flanco: true solo en el tick en que se presiona el salto.
var jump_pressed := false
## true mientras el salto esté sostenido.
var jump_held := false
## Flanco del botón de cambio (&"character_swap"): qué hace lo decide la ficha.
var swap_pressed := false
## Flanco del botón Super (&"super_transform").
var super_pressed := false


static func make(l := false, r := false, u := false, d := false, jp := false, jh := false,
		sp := false, su := false) -> InputState:
	var s := InputState.new()
	s.left = l
	s.right = r
	s.up = u
	s.down = d
	s.jump_pressed = jp
	s.jump_held = jh
	s.swap_pressed = sp
	s.super_pressed = su
	return s


func duplicate_state() -> InputState:
	return InputState.make(left, right, up, down, jump_pressed, jump_held, swap_pressed,
		super_pressed)


func equals(o: InputState) -> bool:
	return (left == o.left and right == o.right and up == o.up and down == o.down
		and jump_pressed == o.jump_pressed and jump_held == o.jump_held
		and swap_pressed == o.swap_pressed and super_pressed == o.super_pressed)
