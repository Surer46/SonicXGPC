extends RefCounted
## Pruebas de A468: dibujo de las formas Super, música, sonidos, estrellas y
## botón táctil en los niveles.

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const LEVEL_TRACK := "final_fall_act_1"
const BOSS_TRACK := "boss"


class Pad:
	extends InputSource
	var state := InputState.new()

	func poll() -> InputState:
		return state


class Host:
	extends Node
	var player: Player = null


static func _level() -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.load_map(LevelCollisionMap.create(64, 64))
	lv.zone = ZoneRules.new()
	lv.zone.music_track = LEVEL_TRACK
	return lv


## Jugador en pleno salto, con lo necesario para transformarse.
static func _jumper(lv: Level, who: int) -> Player:
	var p := lv.add_player(Pad.new(), 200, 200, who)
	p.rings = C.SUPER_MIN_RINGS
	p.super_allowed = true
	p.grounded = false
	p.jumping = true
	return p


static func _press_super(p: Player) -> void:
	var input := InputState.new()
	input.super_pressed = true
	p.super_form.try_start(p, input)


static func _finish_transform(p: Player) -> void:
	while p.super_form.hold():
		pass


static func _animator(p: Player) -> PlayerAnimator:
	var a := PlayerAnimator.new()
	a.target = p
	a.tick()
	return a


static func _uses(a: PlayerAnimator, handle: int) -> bool:
	var d := PlayerAnimationData.for_object(handle).get_direction(
			a.skin.body_anim(a.anim), a.drawn_direction())
	return d != null and d.textures.has(a.sprite.texture)


func test_dibujo_de_cada_personaje() -> Variant:
	# personaje: [cuerpo normal, anim de transformación, cuerpo Super, colas]
	var cases := {
		C.CHARACTER_SONIC: [372, 25, 282, 0],
		C.CHARACTER_TAILS: [385, 30, 889, 899],
		C.CHARACTER_KNUCKLES: [227, 31, 488, 0],
	}
	var error := ""
	for who: int in cases:
		var want: Array = cases[who]
		var lv := _level()
		var p := _jumper(lv, who)
		var a := _animator(p)
		_press_super(p)
		a.tick()
		if not _uses(a, want[0]) or a.skin.body_anim(a.anim) != want[1]:
			error = "%d transformando: objeto %d, anim %d" % [who, a.object_handle,
					a.skin.body_anim(a.anim)]
		_finish_transform(p)
		a.tick()
		if error == "" and not _uses(a, want[2]):
			error = "%d en Super: objeto %d" % [who, a.object_handle]
		if error == "" and want[3] != 0:
			var d := PlayerAnimationData.for_object(want[3]).get_direction(a.tail.anim, a.tail.direction)
			if not a.tail.visible or not d.textures.has(a.tail.texture):
				error = "%d: las colas no son las de Super" % who
		p.super_form.revert()
		a.tick()
		if error == "" and not _uses(a, want[0]):
			error = "%d al volver: objeto %d" % [who, a.object_handle]
		a.free()
		lv.free()
		if error != "":
			return error
	return true


func test_animaciones_propias_de_super() -> Variant:
	var expected := {
		C.CHARACTER_SONIC: {PlayerAnimator.ANIM_RUN_FAST: 2, PlayerAnimator.ANIM_WALL: 25,
				PlayerAnimator.ANIM_VICTORY: 30, PlayerAnimator.ANIM_ROLL: 7},
		C.CHARACTER_TAILS: {PlayerAnimator.ANIM_FLY: 19, PlayerAnimator.ANIM_VICTORY: 25},
		C.CHARACTER_KNUCKLES: {PlayerAnimator.ANIM_DROWN: 4, PlayerAnimator.ANIM_VICTORY: 31,
				PlayerAnimator.ANIM_GLIDE: 25},
	}
	for who: int in expected:
		var form := SuperSkin.for_character(who)
		for state: int in expected[who]:
			if form.body_anim(state) != expected[who][state] or not form.covers(state):
				return "%d estado %d: anim %d" % [who, state, form.body_anim(state)]
	# Sin imagen en Super (truco en tabla) se sigue viendo Sonic normal.
	if SuperSkin.for_character(C.CHARACTER_SONIC).covers(PlayerBoard.POSE_TRICK):
		return "Super Sonic no tiene el truco en tabla"
	return true


func test_estrellas_y_sin_estela_cian() -> Variant:
	var was := UserSettings.active().super_stars
	UserSettings.active().super_stars = true
	var lv := _level()
	var p := _jumper(lv, C.CHARACTER_SONIC)
	var fx := PlayerEffects.new()
	fx.setup(lv)
	_press_super(p)
	_finish_transform(p)
	p.xsp = PlayerEffects.SUPER_STARS_MIN_SPEED
	var births: Array[Vector2] = []
	for i in SuperStars.HIDDEN_TICKS + 3:
		fx.tick(Rect2i(), false)
		var stars := fx.super_stars_of(p)
		if stars != null and stars.visible_count() == 1:
			births.append(stars.position + stars.sprite.position)
		p.set_pixel_position(p.pixel_x() + 8, p.pixel_y())
	var error := ""
	if births.size() != 3 or births[0] != births[2]:
		error = "la estrella no se queda donde nació: %s" % str(births)
	elif not fx.boost_trail_of(p).is_empty():
		error = "Super lleva la estela cian"
	UserSettings.active().super_stars = false
	fx.tick(Rect2i(), false)
	if error == "" and fx.super_stars_of(p).visible_count() != 0:
		error = "con SUPER STARS apagado se ve la estrella"
	UserSettings.active().super_stars = was
	fx.free()
	lv.free()
	return true if error == "" else error


func test_musica_y_sonidos() -> Variant:
	var audio := GameAudio.new()
	var lv := _level()
	var p := _jumper(lv, C.CHARACTER_SONIC)
	var music := LevelMusic.new()
	music.attach(lv, audio)
	var error := ""
	if music.current_state() != LevelMusic.State.LEVEL:
		error = "de entrada no suena la del nivel"
	_press_super(p)
	music.sync()
	if error == "" and audio.last_effect_id() != AudioCatalog.find_id(LevelMusic.SOUND_SUPER_TRANSFORM):
		error = "al transformarse sonó '%s'" % audio.last_effect_id()
	if error == "" and (music.current_state() != LevelMusic.State.SUPER
			or audio.current_music_id() != AudioCatalog.resolve(SampleNames.SUPER_MUSIC)):
		error = "en Super suena '%s'" % audio.current_music_id()
	music._on_boss_music("play", BOSS_TRACK, 70, null)
	if error == "" and (music.current_state() != LevelMusic.State.BOSS
			or audio.current_music_id() != AudioCatalog.resolve(BOSS_TRACK)):
		error = "el jefe no manda sobre Super"
	music._on_boss_music("restore", "", 0, null)
	if error == "" and music.current_state() != LevelMusic.State.SUPER:
		error = "tras el jefe no vuelve la de Super"
	p.super_form.revert()
	music.sync()
	if error == "" and audio.last_effect_id() != AudioCatalog.find_id(LevelMusic.SOUND_SUPER_CANCEL):
		error = "al volver sonó '%s'" % audio.last_effect_id()
	if error == "" and (music.current_state() != LevelMusic.State.LEVEL
			or audio.current_music_id() != AudioCatalog.resolve(LEVEL_TRACK)):
		error = "al volver suena '%s'" % audio.current_music_id()
	music.free()
	lv.free()
	audio.free()
	return true if error == "" else error


func test_boton_tactil_solo_cuando_sirve() -> Variant:
	var tc := TouchControls.new()
	tc.setup(Vector2i(427, 240), UserSettings.new())
	var lv := _level()
	var p := _jumper(lv, C.CHARACTER_SONIC)
	var seen: Array = [tc.is_button_visible("super")]
	for rings in [C.SUPER_MIN_RINGS, C.SUPER_MIN_RINGS - 1, C.SUPER_MIN_RINGS]:
		p.rings = rings
		tc.set_super_usable(TouchControls.can_use_super(p))
		seen.append(tc.is_button_visible("super"))
	_press_super(p)
	tc.set_super_usable(TouchControls.can_use_super(p))
	seen.append(tc.is_button_visible("super"))
	p.super_form.revert()
	p.super_allowed = false
	tc.set_super_usable(TouchControls.can_use_super(p))
	seen.append(tc.is_button_visible("super"))
	# La escena que lo monta dice quién juega.
	p.super_allowed = true
	var host := Host.new()
	host.player = p
	host.add_child(tc)
	tc._physics_process(0.0)
	seen.append(tc.is_button_visible("super"))
	host.free()
	lv.free()
	if seen != [false, true, false, true, false, false, true]:
		return "visibilidad del botón: %s" % str(seen)
	if not InputMap.has_action(&"super_transform"):
		return "falta la acción super_transform"
	return true
