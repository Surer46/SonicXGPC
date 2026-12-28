extends RefCounted
## Bloque A170: habilidades de los escudos de fuego, rayo y burbuja
## (Sonic_ShieldMoves / BubbleShield_Bounce de Sonic 3 & Knuckles).

const H := preload("res://engine/tests/helpers.gd")
const NONE := PlayerShieldMoves.Move.NONE
const FIRE := PlayerShieldMoves.Move.FIRE
const LIGHTNING := PlayerShieldMoves.Move.LIGHTNING
const BUBBLE := PlayerShieldMoves.Move.BUBBLE
const SAMPLES := ["18flame", "20lightning", "Bounce", "15"]


class FakeLevel extends Node:
	var players: Array = []


static func _press() -> InputState:
	return InputState.make(false, false, false, false, true, true)


static func _held() -> InputState:
	return InputState.make(false, false, false, false, false, true)


## Jugador en el aire y en salto, con escudo. sounds / effects reciben los avisos.
static func _air(shield: int, src: ReplayInput, sounds: Array, effects: Array = [], map: LevelCollisionMap = null, y := 60) -> Player:
	if map == null:
		map = H.flat_floor_map()
	var p := H.make_air_player(map, src, 64 * 256, y * 256, 0, 0)
	p.shield = shield
	p.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	p.effect_requested.connect(func(n: String, _o: Vector2i, _f: bool) -> void: effects.append(n))
	return p


## Avanza hasta que suene sample (tope 200 ticks).
static func _until(p: Player, sounds: Array, sample: String) -> bool:
	for i in 200:
		p.step()
		if sounds.has(sample):
			return true
	return false


func test_fuego_en_los_dos_sentidos() -> Variant:
	for c: Array in [[false, 0x200, 0x800], [true, -0x200, -0x800], [false, 0xA00, 0x800], [true, -0xA00, -0x800]]:
		var sounds: Array = []
		var effects: Array = []
		var src := ReplayInput.new().add(InputState.new(), 1).add(_press(), 1)
		var p := _air(PlayerHealth.SHIELD_FIRE, src, sounds, effects)
		p.facing_left = c[0]
		p.xsp = c[1]
		p.step()
		var x0 := p.x_sub
		var px0 := p.pixel_x()
		p.ysp = 0x123
		p.step()
		var got := [p.xsp, p.ysp, p.gsp, p.x_sub - x0, p.rolling, p.horiz_scroll_delay,
			p.recorded_x(10) == px0, p.shield_move, sounds, effects]
		var want := [c[2], 0x38, c[2], c[2], true, 0x2000, true, FIRE, ["18flame"], ["shield_fire_dash"]]
		p.free()
		if got != want:
			return "fuego %s: %s, esperado %s" % [str(c), str(got), str(want)]
	return true


func test_rayo_y_soltar_no_recorta() -> Variant:
	var sounds: Array = []
	var effects: Array = []
	var p := _air(PlayerHealth.SHIELD_LIGHTNING, ReplayInput.new().add(_press(), 1), sounds, effects)
	p.xsp = 0x200
	p.ysp = 0x100
	var y0 := p.y_sub
	p.step()
	var got := [p.xsp, p.ysp, p.y_sub - y0, p.jumping, p.shield_move, sounds, effects]
	var want := [0x200, -0x580 + 0x38, -0x580, false, LIGHTNING, ["20lightning"], ["shield_lightning_jump"]]
	p.step()
	var after := p.ysp
	p.free()
	if got != want:
		return "rayo: %s, esperado %s" % [str(got), str(want)]
	if after != -0x580 + 0x70:
		return "rayo sin botón: ysp %d, esperado %d" % [after, -0x580 + 0x70]
	return true


func test_burbuja_cae() -> Variant:
	var sounds: Array = []
	var p := _air(PlayerHealth.SHIELD_AQUA, ReplayInput.new().add(_press(), 1), sounds)
	p.xsp = 0x300
	p.gsp = 0x300
	var y0 := p.y_sub
	p.step()
	var got := [p.xsp, p.gsp, p.ysp, p.y_sub - y0, p.shield_move, sounds]
	p.free()
	var want := [0, 0, 0x838, 0x800, BUBBLE, []]
	return true if got == want else "caída: %s, esperado %s" % [str(got), str(want)]


func test_mantener_no_dispara_y_una_vez_por_salto() -> Variant:
	var sounds: Array = []
	var src := ReplayInput.new().add(_held(), 3).add(_press(), 1).add(InputState.new(), 2).add(_press(), 1)
	var p := _air(PlayerHealth.SHIELD_FIRE, src, sounds, [], null, -200)
	for i in 3:
		p.step()
	var held := sounds.size()
	for i in 4:
		p.step()
	var got := [held, sounds.count("18flame")]
	p.free()
	return true if got == [0, 1] else "mantener / repetir: %s, esperado [0, 1]" % str(got)


func test_de_nuevo_tras_aterrizar() -> Variant:
	var sounds: Array = []
	var src := ReplayInput.new().add(_press(), 1)
	var p := _air(PlayerHealth.SHIELD_FIRE, src, sounds)
	for i in 200:
		p.step()
		if p.grounded:
			break
	var landed := [p.grounded, p.shield_move]
	p.xsp = 0
	p.gsp = 0
	# Salto desde el suelo y segunda pulsación en el aire.
	p.input_source = ReplayInput.new().add(_press(), 1).add(InputState.new(), 1).add(_press(), 1)
	for i in 3:
		p.step()
	var got := [landed, sounds.count("18flame")]
	p.free()
	var want := [[true, NONE], 2]
	return true if got == want else "tras aterrizar: %s, esperado %s" % [str(got), str(want)]


## Salto desde el suelo y segunda pulsación en el aire. Devuelve la trayectoria.
static func _jump_trace(shield: int, second_press: bool, invincible: bool, character: int) -> Array:
	var src := ReplayInput.new().add(_press(), 1).add(_held(), 4).add(InputState.new(), 3)
	src.add(_press() if second_press else _held(), 1).add(_held(), 30)
	var p := H.make_player(H.flat_floor_map(), src)
	p.shield = shield
	p.invincible = invincible
	if character != p.character_id:
		var cm := CharacterMoves.new()
		cm.id = character
		p.character = cm
	var out: Array = []
	for i in 39:
		p.step()
		out.append([p.x_sub, p.y_sub, p.xsp, p.ysp, p.jumping, p.shield_move])
	p.free()
	return out


func test_sin_habilidad_el_salto_no_cambia() -> Variant:
	var c := preload("res://engine/physics_constants.gd")
	var cases := [
		["sin escudo", PlayerHealth.SHIELD_NONE, false, c.CHARACTER_SONIC],
		["normal", PlayerHealth.SHIELD_NORMAL, false, c.CHARACTER_SONIC],
		["invencible", PlayerHealth.SHIELD_FIRE, true, c.CHARACTER_SONIC],
		["knuckles", PlayerHealth.SHIELD_FIRE, false, c.CHARACTER_KNUCKLES],
	]
	var base := _jump_trace(PlayerHealth.SHIELD_NONE, false, false, c.CHARACTER_SONIC)
	for k: Array in cases:
		if _jump_trace(k[1], true, k[2], k[3]) != base:
			return "%s: el salto cambia" % k[0]
	if _jump_trace(PlayerHealth.SHIELD_FIRE, true, false, c.CHARACTER_SONIC) == base:
		return "el control con escudo de fuego no disparó"
	return true


## El salto de pared va antes: con su salto, la habilidad no actúa en ese tick.
func test_salto_de_pared_va_antes() -> Variant:
	var sounds: Array = []
	var p := _air(PlayerHealth.SHIELD_FIRE, ReplayInput.new().add(_press(), 1), sounds)
	p.character.wall_jump.stuck = true
	p.character.wall_jump.counter = 10
	p.character.wall_jump.side = 1
	var map := p.collision_map
	map.fill_rect(5, 0, 2, 10, map.add_tile(TileCollision.make_full()))
	p.x_sub = 72 * 256
	p.step()
	var got := [p.character.wall_jump.stuck, p.shield_move, sounds.has("18flame"), sounds.size()]
	p.free()
	var want := [false, NONE, false, 1]
	return true if got == want else "salto de pared: %s, esperado %s" % [str(got), str(want)]


func test_burbuja_rebota_en_plano_y_encadena() -> Variant:
	for water: bool in [false, true]:
		var sounds: Array = []
		var effects: Array = []
		var src := ReplayInput.new().add(_press(), 1)
		var p := _air(PlayerHealth.SHIELD_AQUA, src, sounds, effects)
		p.underwater = water
		var found := _until(p, sounds, "Bounce")
		var force := 0x400 if water else 0x780
		var got := [found, p.xsp, p.ysp, p.grounded, p.rolling, p.jumping, p.height_radius, p.shield_move, effects]
		var want := [true, 0, -force, false, true, true, 14, NONE, ["shield_bubble_bounce"]]
		var error := "" if got == want else "rebote (agua %s): %s, esperado %s" % [water, str(got), str(want)]
		# Otra vez, sin haber aterrizado: sube un poco y vuelve a pulsar.
		src.frames.resize(src.cursor)
		src.add(_held(), 8).add(_press(), 1)
		for i in 9:
			p.step()
		var again := p.shield_move
		p.free()
		if error != "":
			return error
		if again != BUBBLE:
			return "no encadena (agua %s): %d" % [water, again]
	return true


func test_burbuja_rebota_en_pendiente_de_45() -> Variant:
	var sounds: Array = []
	var p := _air(PlayerHealth.SHIELD_AQUA, ReplayInput.new().add(_press(), 1), sounds, [], H.ramp_45_map(), 40)
	p.x_sub = 200 * 256
	var before := 0
	for i in 200:
		before = p.ysp
		p.step()
		if sounds.has("Bounce"):
			break
	# Aterrizaje en pendiente (ysp >> 1) más 0x780 perpendicular a "/".
	var want := [-1358, ((before + 0x38) >> 1) - 1358, false, true]
	var got := [p.xsp, p.ysp, p.grounded, p.jumping]
	p.free()
	return true if got == want else "pendiente: %s, esperado %s" % [str(got), str(want)]


func test_burbuja_rebota_sobre_un_solido() -> Variant:
	var sounds: Array = []
	var src := ReplayInput.new().add(_press(), 1).add(_held(), 200)
	var p := _air(PlayerHealth.SHIELD_AQUA, src, sounds, [], LevelCollisionMap.create(64, 64), 100)
	var obj := LevelObject.new()
	obj.x = 64
	obj.y = 200
	obj.width_pixels = 32
	var rode := false
	for i in 200:
		p.step()
		if sounds.has("Bounce"):
			break
		if SolidObject.solid_always(obj, p, 43, 16, 17) == SolidObject.TOP:
			rode = true
	# El tick del rebote ya aplica gravedad.
	var got := [rode, p.ysp, p.grounded, p.on_object, p.standing_on, p.jumping, p.rolling, p.shield_move]
	SolidObject.solid_always(obj, p, 43, 16, 17)
	var released := not obj.is_standing(p)
	p.free()
	var want := [true, -0x780 + 0x38, false, false, null, true, true, NONE]
	if got != want:
		return "sólido: %s, esperado %s" % [str(got), str(want)]
	return true if released else "el sólido no soltó al jugador"


func test_resorte_cancela() -> Variant:
	for dir: String in ["up", "down", "right", "diagonal_up_right"]:
		var sounds: Array = []
		var p := _air(PlayerHealth.SHIELD_AQUA, ReplayInput.new().add(_press(), 1), sounds)
		p.step()
		var s := Spring.create(1, "s", p.pixel_x(), p.pixel_y(), "red", dir)
		var level := FakeLevel.new()
		match dir:
			"up":
				s._fire_up(p, level)
			"down":
				s._fire_down(p, level)
			"right":
				s._fire_horizontal(p, [p], level)
			_:
				s.x = p.pixel_x() - 1
				s._fire_diagonal(p, level)
		var state := p.shield_move
		for i in 200:
			p.step()
		var bounced := sounds.has("Bounce")
		p.free()
		level.free()
		if state != NONE or bounced:
			return "resorte %s: estado %d, rebote %s" % [dir, state, bounced]
	return true


## Ya posado en un sólido, el resorte de ese mismo tick anula el rebote pendiente.
func test_resorte_al_caer_encima_cancela() -> Variant:
	var sounds: Array = []
	var p := _air(PlayerHealth.SHIELD_AQUA, ReplayInput.new().add(_press(), 1), sounds, [], LevelCollisionMap.create(64, 64), 100)
	var s := Spring.create(1, "s", 64, 200, "red", "up")
	var level := FakeLevel.new()
	level.players = [p]
	var fired := false
	for i in 60:
		p.step()
		s.step(level)
		if p.spring_launched:
			fired = true
			break
	var force := p.ysp
	p.step()
	var got := [fired, sounds.has("Bounce"), p.shield_move, p.ysp < force + 0x100]
	p.free()
	level.free()
	var want := [true, false, NONE, true]
	return true if got == want else "resorte bajo la caída: %s, esperado %s" % [str(got), str(want)]


## El monitor de resorte también termina la habilidad de escudo, como el
## resorte (T170): con la caída de burbuja o el impulso de fuego en curso, el
## lanzamiento deja shield_move en NONE, conserva la velocidad del resorte y no
## hay rebote al aterrizar.
func test_monitor_de_resorte_cancela() -> Variant:
	var c := preload("res://engine/physics_constants.gd")
	var cases := [
		[PlayerHealth.SHIELD_AQUA, "spring_red", c.SPRING_FORCE_RED, BUBBLE],
		[PlayerHealth.SHIELD_FIRE, "spring_yellow", c.SPRING_FORCE_YELLOW, FIRE],
	]
	for k: Array in cases:
		var sounds: Array = []
		var p := _air(k[0], ReplayInput.new().add(_press(), 1), sounds)
		var active := false
		for i in 10:
			p.step()
			if p.shield_move == k[3]:
				active = true
				break
		var m := Monitor.create(1, "m", 300, 784, k[1])
		var level := FakeLevel.new()
		m.breaker = p
		m.break_pending = true
		var n := 0
		while not m.effect_done and n < 100:
			m.step(level)
			n += 1
		var got := [p.shield_move, p.ysp]
		for i in 200:
			p.step()
		got.append(sounds.has("Bounce"))
		p.free()
		level.free()
		var want := [NONE, k[2], false]
		if not active or got != want:
			return "monitor %s: activo %s, %s, esperado %s" % [k[1], active, str(got), str(want)]
	return true


func test_rebote_de_badnik_y_monitor_termina() -> Variant:
	var sounds: Array = []
	var p := _air(PlayerHealth.SHIELD_AQUA, ReplayInput.new().add(_press(), 1), sounds, [], null, -200)
	p.step()
	var monitor := Monitor.new()
	monitor.touch(p)
	p.step()
	var got := [p.shield_move, p.ysp < 0]
	for i in 250:
		p.step()
	got.append(sounds.has("Bounce"))
	p.free()
	return true if got == [NONE, true, false] else "monitor: %s" % str(got)


func test_estado_se_limpia() -> Variant:
	var actions := {
		"perder": func(p: Player) -> void: p.shield = PlayerHealth.SHIELD_NONE,
		"cambiar": func(p: Player) -> void: p.shield = PlayerHealth.SHIELD_FIRE,
		"daño": func(p: Player) -> void: PlayerHealth.hurt(p, 0, null),
		"muerte": func(p: Player) -> void: PlayerHealth.kill(p),
		"ahogo": func(p: Player) -> void: PlayerWater.drown(p),
		"reaparecer": func(p: Player) -> void: PlayerHealth.respawn(p, 64, 140),
		"reset_abilities": func(p: Player) -> void: p.reset_abilities(),
	}
	for name: String in actions:
		var p := _air(PlayerHealth.SHIELD_AQUA, ReplayInput.new().add(_press(), 1), [])
		p.step()
		var before := p.shield_move
		actions[name].call(p)
		var after := p.shield_move
		p.free()
		if before != BUBBLE or after != NONE:
			return "%s: %d -> %d" % [name, before, after]
	return true


func test_agua_apaga_y_avisa_una_vez() -> Variant:
	for c: Array in [[PlayerHealth.SHIELD_FIRE, 1, 0], [PlayerHealth.SHIELD_LIGHTNING, 1, 1],
			[PlayerHealth.SHIELD_NORMAL, 0, 0], [PlayerHealth.SHIELD_AQUA, 0, 0]]:
		var sounds: Array = []
		var effects: Array = []
		var p := _air(c[0], ReplayInput.new(), sounds, effects, LevelCollisionMap.create(64, 64), 100)
		p.water_level = WaterLevel.create(100)
		p.ysp = 1001
		H.step_level(p.water_level, [p], 20)
		var got := [p.underwater, sounds.count("15"), effects.count("shield_extinguished")]
		p.free()
		if got != [true, c[1], c[2]]:
			return "agua, escudo %d: %s" % [c[0], str(got)]
	return true


func test_muestras_cargan() -> Variant:
	for n: String in SAMPLES:
		var id := AudioCatalog.find_id(n)
		if id == "" or AudioCatalog.load_stream(id, false) == null:
			return "no carga la muestra %s" % n
	return true
