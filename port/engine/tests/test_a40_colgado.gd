extends RefCounted
## A40: animación de colgado de un brazo del Rotate Block.
##
## Comprueba:
## a) Con Player.hang_wheel asignado, anim_for y el animador usan la animación
##    15 de PlayerSkin_Sonic (una imagen por dirección, velocidad 12).
## b) Al soltarse (release_hang) vuelve a la animación normal de suelo.
## c) La animación 15 existe en animations.json con las imágenes 10226/10227.

const H := preload("res://engine/tests/helpers.gd")

## Imagen de la anim 15 por dirección (animations.json, PlayerSkin_Sonic).
const FRAMES := {0: 10226, 16: 10227}


# a) Colgado, el animador muestra la 15 con la imagen y la velocidad del JSON.
func test_a_colgado_usa_animacion_15() -> Variant:
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	var a := p.get_node("Animator") as PlayerAnimator
	p.grounded = true
	a.tick()
	var before := a.anim
	p.grab_hang(RotateWheel.create(0, Vector2i(64, 100)), 0)
	var pure := PlayerAnimator.anim_for(p)
	a.tick()
	var hanging := a.anim
	var direction := a.drawn_direction()
	var d := a.current_direction()
	var frame := -1
	var speed := -1
	if d != null:
		var file := d.textures[0].resource_path.get_file()
		frame = int(file.get_basename())
		speed = d.speed
	p.free()
	if before != PlayerAnimator.ANIM_IDLE:
		return "antes de colgarse: anim %d, esperado %d" % [before, PlayerAnimator.ANIM_IDLE]
	if pure != PlayerAnimator.ANIM_HANG or hanging != PlayerAnimator.ANIM_HANG:
		return "colgado: anim_for %d, animador %d, esperado %d" % [
			pure, hanging, PlayerAnimator.ANIM_HANG]
	if frame != int(FRAMES.get(direction, -1)) or speed != 12:
		return "colgado: dirección %d, imagen %d (esperado %s), velocidad %d" % [
			direction, frame, str(FRAMES.get(direction, -1)), speed]
	return true


# b) Al soltarse vuelve a la animación normal (espera en el suelo).
func test_b_al_soltarse_vuelve_a_la_normal() -> Variant:
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	var a := p.get_node("Animator") as PlayerAnimator
	p.grab_hang(RotateWheel.create(0, Vector2i(64, 100)), 0)
	a.tick()
	var hanging := a.anim
	p.release_hang()
	p.grounded = true
	p.gsp = 0
	var pure := PlayerAnimator.anim_for(p)
	a.tick()
	var released := a.anim
	p.free()
	if hanging != PlayerAnimator.ANIM_HANG:
		return "antes de soltarse: anim %d" % hanging
	if pure != PlayerAnimator.ANIM_IDLE or released != PlayerAnimator.ANIM_IDLE:
		return "tras soltarse: anim_for %d, animador %d, esperado %d" % [
			pure, released, PlayerAnimator.ANIM_IDLE]
	return true


# c) Las dos imágenes de la anim 15 existen y son las del JSON.
func test_c_la_animacion_existe_en_animations_json() -> Variant:
	var data := PlayerAnimationData.for_object(PlayerAnimator.SONIC_OBJECT_HANDLE)
	if data == null:
		return "sin datos de PlayerSkin_Sonic"
	for direction: int in FRAMES:
		var d := data.get_direction(PlayerAnimator.ANIM_HANG, direction)
		if d == null:
			return "sin dirección %d en la anim %d" % [direction, PlayerAnimator.ANIM_HANG]
		var file := d.textures[0].resource_path.get_file()
		if int(file.get_basename()) != int(FRAMES[direction]) or d.frame_count() != 1:
			return "dirección %d: %s, esperado %d.png (una imagen)" % [
				direction, file, FRAMES[direction]]
	return true
