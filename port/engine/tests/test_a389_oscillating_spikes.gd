extends RefCounted
## A389: Peak Panic Acto 1 — pinchos oscilantes (`spikerup`, `spikerdown`,
## `spikerup 2`) como ZoneObject en `levels/peak_panic/act_1/objects/`.

const SCRIPT := preload("res://levels/peak_panic/act_1/objects/oscillating_spikes.gd")
const ACT_1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const LAYOUT_1 := "res://assets/peak_panic/layout/act1.json"
const C := preload("res://engine/physics_constants.gd")


static func _open_act1() -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(ACT_1) as PackedScene).instantiate()
	var ok: bool = scene.setup(Vector2i(427, 240), false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok:
		return scene
	scene.free()
	return null


static func _collect_from_level(lv: Level) -> Array:
	var found: Array = []
	for o: ZoneObject in lv.zone_objects:
		if o.get_script() == SCRIPT:
			found.append(o)
	found.sort_custom(func(a: ZoneObject, b: ZoneObject) -> bool: return a.id < b.id)
	return found


static func _build_inert_from_json() -> Dictionary:
	var raw := FileAccess.get_file_as_string(LAYOUT_1)
	var data: Dictionary = JSON.parse_string(raw)
	var inert: Array = []
	var params: Dictionary = {}
	for e: Dictionary in data["objects"]:
		var id := int(e["id"])
		inert.append({
			"id": id,
			"object": str(e["object"]),
			"kind": str(e["kind"]),
			"x": int(e["x"]),
			"y": int(e["y"]),
		})
		params[id] = e.get("params", {})
	return {"inert": inert, "params": params}


func test_claim_desde_layout_real() -> Variant:
	var bundle := _build_inert_from_json()
	var inert: Array = bundle["inert"]
	var before := inert.size()
	var claimed: Array = SCRIPT.claim(inert, bundle["params"])
	claimed.sort_custom(func(a: ZoneObject, b: ZoneObject) -> bool: return a.id < b.id)
	var got: Array = []
	for o: ZoneObject in claimed:
		got.append([o.id, o.get("phase_sign"), o.get("angle_step"), o.spawn_x, o.spawn_y])
	var want := [
		[637, 1, 2, 2253, 1724],
		[638, -1, 1, 11816, 1724],
		[639, 1, 1, 2191, 1727],
		[640, -1, 1, 2290, 1727],
		[648, 1, 1, 3417, 1853],
	]
	if got != want:
		return "claim desde act1.json: %s != %s" % [str(got), str(want)]
	if inert.size() != before - 5:
		return "inert no descontó las 5 entradas: %d -> %d" % [before, inert.size()]
	return true


func test_claim_en_escena_real_acto_1() -> Variant:
	var scene := _open_act1()
	if scene == null:
		return "no cargó la escena del Acto 1"
	var lv: Level = scene.level
	var found := _collect_from_level(lv)
	var got: Array = []
	for o: ZoneObject in found:
		got.append([o.id, o.get("phase_sign"), o.get("angle_step"), o.spawn_x, o.spawn_y])
	var want := [
		[637, 1, 2, 2253, 1724],
		[638, -1, 1, 11816, 1724],
		[639, 1, 1, 2191, 1727],
		[640, -1, 1, 2290, 1727],
		[648, 1, 1, 3417, 1853],
	]
	scene.free()
	if got != want:
		return "zone_objects de Acto 1: %s != %s" % [str(got), str(want)]
	return true


func test_oscilacion_tick_a_tick() -> Variant:
	var bundle := _build_inert_from_json()
	var claimed: Array = SCRIPT.claim(bundle["inert"], bundle["params"])
	var by_id := {}
	for o: ZoneObject in claimed:
		by_id[o.id] = o
	var up: ZoneObject = by_id[639]
	var down: ZoneObject = by_id[640]
	var fast: ZoneObject = by_id[637]
	var lv := Level.new()
	var bad: Array = []
	for t: int in range(1, 362):
		up.step(lv)
		down.step(lv)
		fast.step(lv)
		var deg := t % 360
		var deg_fast := (t * 2) % 360
		if up.y - up.spawn_y != SCRIPT.cos_offset(deg, 1):
			bad.append("up t=%d" % t)
		if down.y - down.spawn_y != SCRIPT.cos_offset(deg, -1):
			bad.append("down t=%d" % t)
		if fast.y - fast.spawn_y != SCRIPT.cos_offset(deg_fast, 1):
			bad.append("fast t=%d" % t)
		if not bad.is_empty():
			break
	for c: Array in [[0, 1, 48], [90, 1, 0], [180, 1, -48], [270, -1, 0], [60, -1, -24]]:
		if SCRIPT.cos_offset(c[0], c[1]) != c[2]:
			bad.append("cos_offset%s" % str(c))
	# Verifica que al descargar (fuera de cámara) la fase sigue avanzando.
	var deg_before: int = up.get("angle_deg")
	up.mark_obj_gone(0)
	up.step(lv)
	if up.loaded:
		bad.append("up siguió cargado lejos de la cámara")
	if int(up.get("angle_deg")) != (deg_before + 1) % 360:
		bad.append("up perdió la fase al descargarse")
	lv.free()
	return true if bad.is_empty() else str(bad)


func test_contacto_super_y_no_se_destruyen() -> Variant:
	var bundle := _build_inert_from_json()
	var claimed: Array = SCRIPT.claim(bundle["inert"], bundle["params"])
	var lv := Level.new()
	var p := Player.new()
	lv.players.append(p)
	var bad: Array = []
	for o: ZoneObject in claimed:
		if not (o.id in [637, 639, 640]):
			continue
		o.reset_spawn()
		p.rings = 5
		p.hurt = false
		p.invulnerable_time = 0
		p.set_meta("super", false)
		# Colocar el jugador dentro de la caja del hotspot en el tick siguiente.
		var next_y := o.spawn_y + SCRIPT.cos_offset(int(o.get("angle_step")), int(o.get("phase_sign")))
		p.set_pixel_position(o.x, next_y + C.OSCILLATING_SPIKES_IMAGE_HEIGHT / 2)
		o.step(lv)
		if not p.hurt:
			bad.append("id %d no dañó al jugador normal" % o.id)
		if not o.active:
			bad.append("id %d se destruyó al dañar" % o.id)
		# Super: no recibe daño.
		o.reset_spawn()
		p.hurt = false
		p.invulnerable_time = 0
		p.rings = 5
		p.set_meta("super", true)
		p.set_pixel_position(o.x, next_y + C.OSCILLATING_SPIKES_IMAGE_HEIGHT / 2)
		o.step(lv)
		if p.hurt:
			bad.append("id %d dañó a Super" % o.id)
	p.free()
	lv.free()
	return true if bad.is_empty() else str(bad)


func test_reinicio_al_reaparecer() -> Variant:
	var bundle := _build_inert_from_json()
	var claimed: Array = SCRIPT.claim(bundle["inert"], bundle["params"])
	var o: ZoneObject = claimed[0]
	var lv := Level.new()
	lv.zone_objects.append(o)
	var p := Player.new()
	lv.players.append(p)
	var start := Vector2i(o.spawn_x, o.spawn_y)
	for i: int in 30:
		o.step(lv)
	if o.y == o.spawn_y or int(o.get("angle_deg")) == 0:
		p.free()
		lv.free()
		return "no avanzó antes de reiniciar"
	o.reset_spawn()
	var err := ""
	if Vector2i(o.x, o.y) != start or int(o.get("angle_deg")) != 0 or not o.active:
		err = "no volvió a su estado inicial: pos=%s ang=%s active=%s" % [
			str(Vector2i(o.x, o.y)), str(o.get("angle_deg")), str(o.active)]
	p.free()
	lv.free()
	return true if err == "" else err
