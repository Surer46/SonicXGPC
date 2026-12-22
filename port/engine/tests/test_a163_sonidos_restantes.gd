extends RefCounted
## A163: sonidos restantes del cruce de docs/eventos/sonido.md:
##   - 'Bumper' al rebotar sobre un Motobug parado (una vez por rebote).
##   - '32' al morir bajo el agua (no por ahogo), en lugar de 'Sound_Hurt'.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")


static func _watch(source: Object) -> Array:
	var asked: Array = []
	source.connect("sound_requested", func(n: String) -> void: asked.append(n))
	return asked


static func _expect(what: String, got: Variant, want: Variant) -> Variant:
	return true if got == want else "%s: %s; esperado %s" % [what, str(got), str(want)]


static func _setup_motobug_level() -> Array:
	var lv := Level.new()
	lv.load_map(H.flat_floor_map())
	var p := lv.add_player(ReplayInput.new(), 64, 140)
	var m := Motobug.create(1, "Motobug", 64, 140)
	m.loaded = true
	m.active = true
	return [lv, p, m]


func test_rebote_motobug_parado_pide_bumper_una_vez() -> Variant:
	var arr := _setup_motobug_level()
	var lv: Level = arr[0]
	var p: Player = arr[1]
	var m: Motobug = arr[2]
	m.near_count = C.MOTOBUG_STOP_COUNT
	p.grounded = false
	p.rolling = true
	p.ysp = 0x200
	var asked := _watch(lv)
	var killed := m.touch(p, lv)
	var ysp_after := p.ysp
	# Un segundo contacto inmediato mientras sigue subiendo no debe repetir 'Bumper'.
	m.touch(p, lv)
	var res: Variant = _expect("bumper", [killed, m.dead, ysp_after < 0, asked],
		[false, false, true, [ObjectSampleNames.BUMPER]])
	lv.free()
	return res


func test_destruir_motobug_rodando_pide_explosion_y_no_bumper() -> Variant:
	var arr := _setup_motobug_level()
	var lv: Level = arr[0]
	var p: Player = arr[1]
	var m: Motobug = arr[2]
	p.grounded = false
	p.rolling = true
	p.ysp = 0x200
	var asked := _watch(lv)
	var killed := m.touch(p, lv)
	var res: Variant = _expect("explosion", [killed, m.dead, asked],
		[true, true, [ObjectSampleNames.BADNIK_DESTROY]])
	lv.free()
	return res


func test_muerte_bajo_el_agua_pide_32_y_no_hurt() -> Variant:
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	p.underwater = true
	var asked := _watch(p)
	PlayerHealth.kill(p)
	PlayerHealth.kill(p)
	var res: Variant = _expect("muerte agua", asked, [SampleNames.HURT_UNDERWATER])
	p.free()
	return res


func test_muerte_fuera_del_agua_pide_hurt() -> Variant:
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	p.underwater = false
	var asked := _watch(p)
	PlayerHealth.kill(p)
	PlayerHealth.kill(p)
	var res: Variant = _expect("muerte aire", asked, [SampleNames.HURT])
	p.free()
	return res


func test_golpe_sin_morir_bajo_el_agua_pide_hurt() -> Variant:
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	p.underwater = true
	p.rings = 5
	var asked := _watch(p)
	PlayerHealth.hurt(p, 0, null)
	var res: Variant = _expect("golpe agua", [p.dead, asked], [false, [SampleNames.HURT]])
	p.free()
	return res
