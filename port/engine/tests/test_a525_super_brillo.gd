extends RefCounted
## Pruebas de A525: en forma Super salen las estrellas de la invencibilidad
## (una sola cadencia si coinciden) y no se dibujan los escudos ni sus
## habilidades (tampoco con invencibilidad sola).

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const CHARACTERS: Array[int] = [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]
const SHIELDS: Array[int] = [
	PlayerHealth.SHIELD_NORMAL,
	PlayerHealth.SHIELD_FIRE,
	PlayerHealth.SHIELD_LIGHTNING,
	PlayerHealth.SHIELD_AQUA,
]
const SHIELD_HANDLES: Array[int] = [
	PlayerEffects.HANDLE_SHIELD_NORMAL,
	PlayerEffects.HANDLE_SHIELD_FLAME_BACK,
	PlayerEffects.HANDLE_SHIELD_FLAME_FRONT,
	PlayerEffects.HANDLE_SHIELD_MAGNETIC,
	PlayerEffects.HANDLE_SHIELD_AQUATIC,
]
const MEASURE_TICKS := 120


class Pad:
	extends InputSource
	var state := InputState.new()

	func poll() -> InputState:
		return state


static func _level() -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.load_map(LevelCollisionMap.create(64, 64))
	return lv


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


## Cuenta las estrellas nuevas nacidas en el tick actual (edad == 1).
static func _new_stars(fx: PlayerEffects) -> int:
	var n := 0
	for s: PlayerEffects.Fx in fx.of_handle(PlayerEffects.HANDLE_INVINCIBLE_STAR):
		if s.age == 1:
			n += 1
	return n


static func _lightning_star_count(fx: PlayerEffects) -> int:
	var n := 0
	for spec: Array in PlayerEffects.LIGHTNING_STARS:
		n += fx.of_handle(int(spec[0])).size()
	return n


static func _shield_sprites_count(fx: PlayerEffects) -> int:
	var n := 0
	for h: int in SHIELD_HANDLES:
		n += fx.of_handle(h).size()
	return n


static func _spawn_ticks_in_run(who: int, super_on: bool, inv_mode: String) -> Array[int]:
	var lv := _level()
	var p := _jumper(lv, who)
	var fx := PlayerEffects.new()
	fx.setup(lv)
	if super_on:
		_press_super(p)
		_finish_transform(p)
	if inv_mode == "always" or inv_mode == "ends_mid":
		p.invincible = true
	var ticks: Array[int] = []
	for t in range(1, MEASURE_TICKS + 1):
		if inv_mode == "starts_mid" and t == MEASURE_TICKS / 2 + 1:
			p.invincible = true
		elif inv_mode == "ends_mid" and t == MEASURE_TICKS / 2 + 1:
			p.invincible = false
		fx.tick(Rect2i(), false)
		var born := _new_stars(fx)
		for _i in born:
			ticks.append(t)
	fx.free()
	lv.free()
	return ticks


func test_super_estrellas_y_transformacion() -> Variant:
	var want_count := ceili(float(MEASURE_TICKS) / float(PlayerEffects.INVINCIBLE_STAR_INTERVAL_TICKS))
	for who: int in CHARACTERS:
		var lv := _level()
		var p := _jumper(lv, who)
		var fx := PlayerEffects.new()
		fx.setup(lv)
		_press_super(p)
		var error := ""
		# Durante la transformación no nace ninguna estrella.
		var transform_ticks := 0
		while p.super_form.transform_ticks > 0:
			fx.tick(Rect2i(), false)
			transform_ticks += 1
			if not fx.of_handle(PlayerEffects.HANDLE_INVINCIBLE_STAR).is_empty():
				error = "personaje %d: estrella durante la transformación (tick %d)" % [who, transform_ticks]
				break
			p.super_form.hold()
		if error == "" and transform_ticks == 0:
			error = "personaje %d: no hubo ticks de transformación" % who
		# Ya transformado: una estrella cada INVINCIBLE_STAR_INTERVAL_TICKS.
		var births: Array[int] = []
		if error == "":
			for t in range(1, MEASURE_TICKS + 1):
				fx.tick(Rect2i(), false)
				var born := _new_stars(fx)
				for _i in born:
					births.append(t)
			if births.size() != want_count:
				error = "personaje %d: nacieron %d estrellas, esperaba %d" % [who, births.size(), want_count]
			else:
				for i in births.size():
					var expected_t := 1 + i * PlayerEffects.INVINCIBLE_STAR_INTERVAL_TICKS
					if births[i] != expected_t:
						error = "personaje %d: estrella %d en tick %d, esperaba %d" % [who, i, births[i], expected_t]
						break
		# Al volver a la normalidad sin invencibilidad, dejan de nacer estrellas.
		if error == "":
			p.super_form.revert()
			for _i in PlayerEffects.INVINCIBLE_STAR_INTERVAL_TICKS * 2:
				fx.tick(Rect2i(), false)
				if _new_stars(fx) > 0:
					error = "personaje %d: siguen naciendo estrellas tras volver de Super" % who
					break
		# Al volver con invencibilidad activa, las estrellas continúan.
		if error == "":
			p.invincible = true
			_press_super(p)
			_finish_transform(p)
			fx.tick(Rect2i(), false)
			p.super_form.revert()
			var after_births := 0
			for _i in PlayerEffects.INVINCIBLE_STAR_INTERVAL_TICKS * 2:
				fx.tick(Rect2i(), false)
				after_births += _new_stars(fx)
			if after_births == 0:
				error = "personaje %d: se cortaron las estrellas con invencibilidad tras revertir" % who
		fx.free()
		lv.free()
		if error != "":
			return error
	return true


func test_super_e_invencibilidad_un_solo_brillo() -> Variant:
	for who: int in CHARACTERS:
		var solo_super := _spawn_ticks_in_run(who, true, "never")
		var solo_inv := _spawn_ticks_in_run(who, false, "always")
		var ambas := _spawn_ticks_in_run(who, true, "always")
		var entra_mitad := _spawn_ticks_in_run(who, true, "starts_mid")
		var sale_mitad := _spawn_ticks_in_run(who, true, "ends_mid")
		if solo_super != solo_inv:
			return "personaje %d: Super (%s) != invencibilidad (%s)" % [who, str(solo_super), str(solo_inv)]
		if ambas != solo_super:
			return "personaje %d: ambas (%s) != una (%s)" % [who, str(ambas), str(solo_super)]
		if entra_mitad != solo_super:
			return "personaje %d: salto de ritmo al empezar invencibilidad en Super" % who
		if sale_mitad != solo_super:
			return "personaje %d: salto de ritmo al acabar invencibilidad en Super" % who
	return true


func test_sin_escudos_ni_habilidades_en_super_e_invencibilidad() -> Variant:
	for who: int in CHARACTERS:
		for shield: int in SHIELDS:
			var lv := _level()
			var p := _jumper(lv, who)
			var fx := PlayerEffects.new()
			fx.setup(lv)
			p.shield = shield
			var error := ""
			# Antes de Super: el escudo se dibuja.
			fx.tick(Rect2i(), false)
			if _shield_sprites_count(fx) == 0:
				error = "personaje %d escudo %d: no se dibuja en estado normal" % [who, shield]
			# Durante la transformación: ningún escudo ni habilidad.
			if error == "":
				_press_super(p)
				p.shield_move = PlayerShieldMoves.Move.BUBBLE
				p.effect_requested.emit(PlayerShieldMoves.FIRE_EFFECT, Vector2i.ZERO, false)
				p.effect_requested.emit(PlayerShieldMoves.LIGHTNING_EFFECT, Vector2i.ZERO, false)
				fx.tick(Rect2i(), false)
				if _shield_sprites_count(fx) != 0 or _lightning_star_count(fx) != 0:
					error = "personaje %d escudo %d: visible durante transformación" % [who, shield]
			# En forma Super ya dibujada: ningún escudo ni habilidad.
			if error == "":
				_finish_transform(p)
				p.shield_move = PlayerShieldMoves.Move.BUBBLE
				p.effect_requested.emit(PlayerShieldMoves.FIRE_EFFECT, Vector2i.ZERO, false)
				p.effect_requested.emit(PlayerShieldMoves.LIGHTNING_EFFECT, Vector2i.ZERO, false)
				fx.tick(Rect2i(), false)
				if _shield_sprites_count(fx) != 0 or _lightning_star_count(fx) != 0:
					error = "personaje %d escudo %d: visible en Super" % [who, shield]
			# Al volver de Super: el escudo reaparece.
			if error == "":
				p.super_form.revert()
				p.shield_move = PlayerShieldMoves.Move.NONE
				fx.tick(Rect2i(), false)
				if _shield_sprites_count(fx) == 0:
					error = "personaje %d escudo %d: no reaparece al volver de Super" % [who, shield]
			# Invencibilidad sin Super: tampoco se dibuja escudo ni habilidad.
			if error == "":
				p.invincible = true
				p.shield_move = PlayerShieldMoves.Move.BUBBLE
				p.effect_requested.emit(PlayerShieldMoves.FIRE_EFFECT, Vector2i.ZERO, false)
				p.effect_requested.emit(PlayerShieldMoves.LIGHTNING_EFFECT, Vector2i.ZERO, false)
				fx.tick(Rect2i(), false)
				if _shield_sprites_count(fx) != 0 or _lightning_star_count(fx) != 0:
					error = "personaje %d escudo %d: visible con invencibilidad" % [who, shield]
			# Al quitar invencibilidad: el escudo vuelve sin impulso de fuego pendiente.
			if error == "":
				p.invincible = false
				fx.tick(Rect2i(), false)
				if _shield_sprites_count(fx) == 0:
					error = "personaje %d escudo %d: no reaparece al quitar invencibilidad" % [who, shield]
				elif shield == PlayerHealth.SHIELD_FIRE:
					for s: PlayerEffects.Fx in fx.of_handle(PlayerEffects.HANDLE_SHIELD_FLAME_FRONT):
						if s.anim == PlayerEffects.ANIM_SHIELD_FIRE_DASH:
							error = "personaje %d: quedó pendiente el impulso de fuego tras ocultar" % who
			fx.free()
			lv.free()
			if error != "":
				return error
	return true
