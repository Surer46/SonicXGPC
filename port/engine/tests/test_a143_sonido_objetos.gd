extends RefCounted
## A143: sonido de los objetos del nivel (ring, monitores, resortes, badniks,
## plataforma que se cae y Lamp Post). Cada objeto pide su muestra de Fusion
## una sola vez por cambio de estado (nunca por tick, D10) y todas existen en
## el catálogo de audio.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")


class Log:
	extends RefCounted
	var asked: Array = []


static func _watch(source: Object) -> Log:
	var l := Log.new()
	source.connect("sound_requested", func(n: String) -> void: l.asked.append(n))
	return l


static func _expect(what: String, got: Variant, want: Variant) -> Variant:
	return true if got == want else "%s: %s; esperado %s" % [what, str(got), str(want)]


## Mapa de 128 x 16 celdas con suelo lleno: superficie y = 160.
static func _flat_map() -> LevelCollisionMap:
	return H.flat_floor_map()


## Mapa de 128 x 64 celdas con suelo lleno: superficie y = 800.
static func _tall_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	return m


static func _level(map: LevelCollisionMap = null) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(map if map != null else _flat_map())
	return lv


## Jugador de pie y quieto en (x, y).
static func _standing(lv: Level, x: int, y: int) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, y)
	p.grounded = true
	p.ground_angle = 0
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	return p


func test_muestras_existen_en_el_catalogo() -> Variant:
	var names: Array = [ObjectSampleNames.RING, ObjectSampleNames.DESTROY,
		ObjectSampleNames.BADNIK_DESTROY,
		ObjectSampleNames.SPRING, ObjectSampleNames.SPRING_MONITOR,
		ObjectSampleNames.SHIELD_BLUE, ObjectSampleNames.SHIELD_MAGNETIC,
		ObjectSampleNames.SHIELD_FLAME, ObjectSampleNames.SHIELD_AQUATIC,
		ObjectSampleNames.ONE_UP, ObjectSampleNames.SUPER_FORM,
		ObjectSampleNames.SHOOT, ObjectSampleNames.PLATFORM_FALL,
		ObjectSampleNames.CRUMBLING_BLOCK_FALL, ObjectSampleNames.LAMP_POST]
	for v: String in ObjectSampleNames.MONITOR_EFFECTS.values():
		names.append(v)
	var missing: Array = []
	for n: String in names:
		if AudioCatalog.find_id(n) == "":
			missing.append(n)
	return _expect("muestras fuera del catálogo", missing, [])


## Un anillo recogido pide Sound_Ring una vez; el mismo anillo inactivo ya no.
func test_anillo_pide_su_muestra_una_vez() -> Variant:
	var p := H.make_player(_flat_map(), ReplayInput.new())
	var l := _watch(p)
	var r := Ring.create(1, "Ring", p.pixel_x(), p.pixel_y())
	var got := Ring.touch_rings(p, [r])
	var again := Ring.touch_rings(p, [r])
	var res: Variant = _expect("anillo", [got, again, r.active, l.asked],
		[1, 0, false, [ObjectSampleNames.RING]])
	p.free()
	return res


## Romper un monitor pide Sound_Destroy una vez y su contenido, la suya al
## aplicarse; nunca dos veces.
func test_monitor_pide_sus_muestras_una_vez() -> Variant:
	var lv := _level()
	var p := _standing(lv, 64, 140)
	var l := _watch(lv)
	var m := Monitor.create(1, "Monitor", 300, 784, "10rings")
	m.breaker = p
	m._break(lv)
	for i in 40:
		m.step(lv)
	var res: Variant = _expect("monitor roto y 10 anillos", [m.broken, m.effect_done, l.asked],
		[true, true, [ObjectSampleNames.DESTROY, ObjectSampleNames.RING]])
	for content: String in Monitor.EFFECTS:
		if content in ["invincibility", "speed_sneakers", "eggman"]:
			continue
		l.asked.clear()
		Monitor.create(2, "Monitor", 300, 784, content).apply_effect(p, lv)
		var want: Array = []
		var sample: String = ObjectSampleNames.MONITOR_EFFECTS.get(content, "")
		if sample != "":
			want = [sample]
		if l.asked != want:
			res = "monitor %s: %s; esperado %s" % [content, str(l.asked), str(want)]
			break
	lv.free()
	return res


## Resorte y pushspring piden Sound_Spring una vez al disparar.
func test_resortes_piden_su_muestra_una_vez() -> Variant:
	var lv := _level(_tall_map())
	lv.set_objects([], [], [Spring.create(1, "Spring", 200, 792, "yellow", "up")])
	var l := _watch(lv)
	var p := lv.add_player(ReplayInput.new(), 200, 740)
	for i in 60:
		lv.tick()
	var res: Variant = _expect("resorte", [l.asked, p.ysp < 0], [[ObjectSampleNames.SPRING], true])
	lv.free()
	if typeof(res) != TYPE_BOOL:
		return res
	var lv2 := _level(_tall_map())
	lv2.set_objects([], [], [PushSpring.create_push(2, "pushspring", 200, 792,
		PushSpring.NO_LIMIT, PushSpring.NO_LIMIT)])
	var l2 := _watch(lv2)
	lv2.add_player(ReplayInput.new(), 200, 740)
	for i in 60:
		lv2.tick()
	res = _expect("pushspring", l2.asked, [ObjectSampleNames.SPRING])
	lv2.free()
	return res


## La plataforma pide Sound_CollapsingPlatform al activarse, no en cada tick.
func test_plataforma_pide_una_vez_al_activarse() -> Variant:
	var pf := PlatformFall.create(1, "PlatformFall", 400, 400)
	var lv := _level(_tall_map())
	lv.set_objects([], [], [], [], [], [], [], [pf])
	var l := _watch(lv)
	var p := lv.add_player(ReplayInput.new(), 400, 374)
	p.grounded = false
	p.ysp = 0x100
	for i in 30:
		lv.tick()
	var res: Variant = _expect("plataforma", [pf.triggered, l.asked], [true, [ObjectSampleNames.PLATFORM_FALL]])
	lv.free()
	return res


## A363: la de piedra y pasto suena una vez, al empezar a caer y no al pisarla.
func test_plataforma_de_piedra_suena_al_caer() -> Variant:
	var cb := CrumblingBlock.create(1, "Active 74", 400, 400)
	var lv := _level(_tall_map())
	lv.set_objects([], [], [], [], [], [], [], [cb])
	var l := _watch(lv)
	var p := lv.add_player(ReplayInput.new(), 400, 340)
	p.grounded = false
	p.ysp = 0x100
	while cb.solid and lv.tick_count < 300:
		if not l.asked.is_empty():
			break
		lv.tick()
	var at_fall: Variant = _expect("al caer", [cb.triggered, cb.solid, l.asked],
			[true, false, [ObjectSampleNames.CRUMBLING_BLOCK_FALL]])
	for i in 20:
		lv.tick()
	var res: Variant = _expect("una vez", l.asked, [ObjectSampleNames.CRUMBLING_BLOCK_FALL])
	lv.free()
	return at_fall if at_fall is String else res


## El Lamp Post pide 49check una vez al encenderse.
func test_lamp_post_pide_su_muestra_una_vez() -> Variant:
	var lp := LampPost.create(5, "Lamp Post", 400, 769)
	var lv := _level(_tall_map())
	lv.set_objects([], [], [], [], [], [], [lp])
	var l := _watch(lv)
	var p := _standing(lv, 400, 780)
	for i in 6:
		lv.tick()
	var res: Variant = _expect("poste", [lp.is_lit(p), l.asked], [true, [ObjectSampleNames.LAMP_POST]])
	lv.free()
	return res


## El Shooter bot pide Shoot1 por cada bala de la ráfaga (5).
func test_shooter_pide_su_muestra_por_bala() -> Variant:
	var sb := ShooterBot.create(4, "Shooter_Bot", 600, 780)
	var lv := _level(_tall_map())
	lv.set_objects([], [], [], [], [], [sb])
	var l := _watch(lv)
	sb.firing = true
	sb.fire_timer = C.SHOOTER_FIRE_TICK - 1
	sb.shot_index = 0
	sb.step(lv)
	var one := l.asked.size()
	for i in C.SHOOTER_FIRE_PERIOD * 5:
		sb.step(lv)
	var res: Variant = _expect("shooter", [one, l.asked.count(ObjectSampleNames.SHOOT)], [1, 5])
	lv.free()
	return res


## Destruir un badnik pide Explosion una vez y no Sound_Destroy.
func test_badnik_destruido_pide_su_muestra() -> Variant:
	var sb := ShooterBot.create(4, "Shooter_Bot", 600, 780)
	var lv := _level(_tall_map())
	lv.set_objects([], [], [], [], [], [sb])
	var p := _standing(lv, 64, 780)
	var l := _watch(lv)
	sb.kill_by(p, lv)
	var res: Variant = _expect("badnik", [sb.dead, l.asked,
		l.asked.count(ObjectSampleNames.DESTROY)],
		[true, [ObjectSampleNames.BADNIK_DESTROY], 0])
	lv.free()
	return res


## Recoger un anillo perdido pide Sound_Ring una vez.
func test_anillo_perdido_pide_su_muestra() -> Variant:
	var lv := _level()
	var p := _standing(lv, 64, 140)
	var l := _watch(lv)
	var r := LostRing.create(p.pixel_x(), p.pixel_y(), 0)
	var touched := TouchResponse.run(p, [], [r], [], [], lv)
	var res: Variant = _expect("anillo perdido", [touched == r, r.active, l.asked],
		[true, false, [ObjectSampleNames.RING]])
	lv.free()
	return res
