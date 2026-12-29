extends RefCounted
## A524: Peak Panic 2, interior de la curva de (17773, 4489). Con la escalera de
## bloques de la colisión original, Sonic sube en vertical, toca el techo y se
## queda clavado hasta que gsp baja de 640.

const T := preload("res://engine/tests/test_a485_giros_360.gd")
const A := preload("res://engine/tests/test_a522_curva_peak_panic_2.gd")
const SCENE := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const LOOP_INTERIOR := preload("res://levels/peak_panic/act_2/loop_interior.gd")

const SPEED_STEP := 32
## Quieto y en el suelo con esta velocidad o más: clavado.
const STUCK_GSP := 640
const STUCK_TICKS := 3
## Pasado este punto ya recorre el techo.
const ROOF := Vector2i(17730, 4500)


func test_la_escena_del_acto_corrige_la_curva() -> Variant:
	var scene: Node = load(SCENE).instantiate()
	var ok: bool = scene.setup(Vector2i.ZERO, false, InputSource.new())
	var fixed: bool = ok and scene.level.collision_map.has_meta(LOOP_INTERIOR.MARK)
	scene.free()
	return true if fixed else "la escena no corrige la colisión"


func test_nadie_queda_clavado_en_la_curva() -> Variant:
	var level: Level = T._make_level(T.ACTS["peak_panic 2"])
	LOOP_INTERIOR.apply(level.collision_map)
	var bad := []
	var around := 0
	for from: Vector2i in A.STARTS:
		for rolling: bool in [false, true]:
			for gsp in range(A.SPEED_MIN, A.SPEED_MAX + 1, SPEED_STEP):
				var pilot = T.Pilot.new()
				var p := level.add_player(pilot, from.x, from.y)
				p.invincible = true
				p.collision_layer_index = A.LAYER
				level.camera.set_target(p)
				level.camera.reset_to_target()
				for i in A.SETTLE_TICKS:
					level.tick()
					if p.grounded:
						break
				pilot.dir = 1
				p.gsp = gsp
				p.xsp = gsp
				if rolling:
					p.rolling = true
					p.set_roll_radii()
				var same := 0
				var last := Vector2i.ZERO
				var reached := false
				for i in A.RUN_TICKS:
					level.tick()
					var at := Vector2i(p.pixel_x(), p.pixel_y())
					if not p.grounded:
						break
					reached = reached or (at.x <= ROOF.x and at.y <= ROOF.y)
					same = same + 1 if at == last and absi(p.gsp) >= STUCK_GSP else 0
					last = at
					if same >= STUCK_TICKS:
						bad.append("%s gsp %d %s: clavado en %s" % [from, gsp,
								"rodando" if rolling else "corriendo", at])
						break
				around += int(reached)
				level.remove_player(p)
	level.free()
	if not bad.is_empty():
		return "%d clavados\n%s" % [bad.size(), "\n".join(bad.slice(0, 8))]
	return true if around > 0 else "nadie llega al techo"
