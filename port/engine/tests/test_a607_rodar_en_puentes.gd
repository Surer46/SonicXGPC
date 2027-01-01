extends RefCounted
## A607: rodando, el jugador sigue hecho bola al pasar de un sólido a otro, del
## terreno a un sólido y de un sólido al terreno a la misma altura. Una caída o
## un salto de verdad lo ponen de pie al aterrizar.

const C := preload("res://engine/physics_constants.gd")
const ACTS := [
	"res://levels/peak_panic/act_1/peak_panic_1.tscn",
	"res://levels/peak_panic/act_2/peak_panic_2.tscn",
]
const BRIDGE := "collapsebridge"
const SPEEDS := [0x300, 0x600, 0xA00]
## Por fila de puentes: [acto, y del centro, uniones y bordes que se cruzan].
## Acto 1: 9522 y 10162 son los bordes con el terreno.
const ROWS := [
	[0, 669, [9522, 9650, 9778, 10162]],
	[1, 4450, [28134, 28262]],
	[1, 4766, [28107, 28235]],
	[1, 5031, [28107, 28235]],
]
## Píxeles antes y después de cada unión.
const REACH := 24
const MAX_TICKS := 60


func test_rodando_cruza_los_puentes_de_los_dos_actos() -> Variant:
	var errors := ""
	for native: bool in [true, false]:
		CosmicLink.enabled = native
		for act in ACTS.size():
			var scene := _open(act, "sonic")
			for row: Array in ROWS:
				if row[0] != act:
					continue
				for junction: int in row[2]:
					for dir: int in [1, -1]:
						for speed: int in SPEEDS:
							# La corriente del Acto 2 da la vuelta a quien va
							# despacio hacia la izquierda antes de la unión.
							if act == 1 and dir == -1 and speed < 0xA00:
								continue
							errors += _cross(scene, row[1], junction, dir, speed, native)
			_close(scene)
	CosmicLink.enabled = true
	return true if errors == "" else errors


func test_tails_y_knuckles_ruedan_por_un_puente() -> Variant:
	var errors := ""
	for native: bool in [true, false]:
		CosmicLink.enabled = native
		for character: String in ["tails", "knuckles"]:
			var scene := _open(0, character)
			for junction: int in ROWS[0][2]:
				for dir: int in [1, -1]:
					for speed: int in SPEEDS:
						errors += _cross(scene, ROWS[0][1], junction, dir, speed, native)
			_close(scene)
	CosmicLink.enabled = true
	return true if errors == "" else errors


## Sin mapa: de un sólido a otro según la altura del segundo respecto al primero.
func test_solo_sigue_rodando_a_la_misma_altura() -> Variant:
	var errors := ""
	# [px que baja el segundo, ticks de caída entre los dos, sigue rodando]
	for case: Array in [[0, 0, true], [2, 0, true], [-8, 0, false], [8, 1, false], [0, 1, false]]:
		var p := Player.new()
		var first := _block(0, 100)
		var second := _block(128, 100 + case[0])
		_roll_on(p, first, 60)
		p.set_pixel_position(70, p.pixel_y())
		SolidObject.top_solid(first, p, 64, 8, 8)
		if case[1] > 0:
			# Un tick de caída antes de llegar.
			p.frame_count += 1
			p.set_pixel_position(70, second.y - 8 - p.height_radius)
		SolidObject.top_solid(second, p, 64, 8, 8)
		if case[0] > 0:
			p.frame_count += 1
			p.set_pixel_y_keep_sub(second.y - 8 - p.height_radius)
			SolidObject.top_solid(second, p, 64, 8, 8)
		if not p.grounded or p.rolling != case[2]:
			errors += "%s: suelo=%s rodando=%s; " % [case, p.grounded, p.rolling]
		p.free()
	return true if errors == "" else errors


func test_saltando_se_pone_de_pie_al_aterrizar() -> Variant:
	var p := Player.new()
	var block := _block(0, 100)
	_roll_on(p, block, 20)
	# Salta: sale del sólido ya en el aire y vuelve a caer en él.
	p.grounded = false
	p.jumping = true
	SolidObject.top_solid(block, p, 64, 8, 8)
	SolidObject.top_solid(block, p, 64, 8, 8)
	var got := [p.grounded, p.rolling, p.jumping]
	p.free()
	return true if got == [true, false, false] else "salto: %s" % str(got)


static func _block(x: int, y: int) -> LevelObject:
	var o := LevelObject.new()
	o.x = x
	o.y = y
	o.width_pixels = 64
	return o


static func _roll_on(p: Player, block: LevelObject, x: int) -> void:
	p.set_roll_radii()
	p.rolling = true
	p.grounded = true
	p.set_pixel_position(x, block.y - 8 - p.height_radius)
	SolidObject.ride(block, p)


static func _open(act: int, character: String) -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(ACTS[act]) as PackedScene).instantiate()
	scene.setup(Vector2i(427, 240), false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	return scene


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


## Rueda desde REACH px antes de la unión hasta REACH px después.
static func _cross(scene: Node2D, row_y: int, junction: int, dir: int, speed: int, native: bool) -> String:
	var p: Player = scene.player
	_place(scene, row_y, junction - dir * REACH)
	p.gsp = dir * speed
	p.xsp = p.gsp
	var label := "%s y=%d unión %d dir %d v %d cosmic=%s" % [p.character.get_script().resource_path.get_file(),
			row_y, junction, dir, speed, native]
	for i in MAX_TICKS:
		var before := absi(p.gsp)
		scene.level.tick()
		var lost := before - absi(p.gsp)
		# En el Acto 2 una corriente suma o resta velocidad en estas filas.
		var braked := row_y != ROWS[0][1] or (lost >= 0 and lost <= C.ROLL_FRICTION)
		if not p.rolling or not p.grounded or signi(p.gsp) != dir or not braked:
			return "%s: tick %d x=%d rodando=%s suelo=%s gsp=%d (antes %d); " % [label, i,
					p.pixel_x(), p.rolling, p.grounded, p.gsp, before]
		if dir * (p.pixel_x() - junction) >= REACH:
			return ""
	return "%s: no llega, x=%d; " % [label, p.pixel_x()]


## Deja al jugador rodando en x sobre la fila: en su puente o, fuera, en el terreno.
static func _place(scene: Node2D, row_y: int, x: int) -> void:
	var p: Player = scene.player
	var level: Level = scene.level
	var under: ZoneObject = null
	for o: ZoneObject in level.zone_objects:
		if o.object_name != BRIDGE:
			continue
		# Ningún puente de otra carrera lo sigue arrastrando.
		for q: Player in level.players:
			o.set_standing(q, false)
		if o.y != row_y:
			continue
		o.loaded = true
		if x >= o.x - o.width_pixels and x < o.x + o.width_pixels:
			under = o
	p.on_object = false
	p.standing_on = null
	p.set_roll_radii()
	p.rolling = true
	p.jumping = false
	p.grounded = true
	p.ground_angle = 0
	p.ysp = 0
	var top := row_y - C.PP_BRIDGE_HALF_H
	p.set_pixel_position(x, top - p.height_radius)
	level.camera.reset_to_target()
	if under != null:
		SolidObject.ride(under, p)
	else:
		p.set_pixel_position(x, top - p.height_radius
				+ PlayerTerrain._probe_floor(p, top, x)[0])
