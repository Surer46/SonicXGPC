extends RefCounted
## A21: objetos del nivel dibujados con sus sprites originales
## (engine/render/level_objects_view.gd). Los valores esperados salen del
## layout y de animations.json, no de las constantes de la vista.

const VIEW := preload("res://engine/render/level_objects_view.gd")
const SCENE := preload("res://levels/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall_2.tscn")
const LAYOUT := "res://assets/final_fall/layout/act1.json"
const SCREEN := Vector2i(400, 240)

const RING_HANDLE := 411
const MOTOBUG_HANDLE := 944
const MONITOR_BROKEN_HANDLE := 406
const SPARKLE_HANDLE := 306

## Plataformas que son sensores sin dibujo.
const SENSOR_BEHAVIORS := ["speed_ramp", "speed_ramp_long", "speed_ramp_mirror",
	"corkscrew_collision", "rotate_hang"]


func _scene(input: InputSource = null) -> Node2D:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(SCREEN, false, input if input != null else ReplayInput.new())
	return sc


func _view(level: Level) -> LevelObjectsView:
	var v: LevelObjectsView = VIEW.new()
	v.setup(level)
	return v


func _layout() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))


func _direction(handle: int, anim := 0, direction := 0) -> PlayerAnimationData.Direction:
	return PlayerAnimationData.for_object(handle).get_direction(anim, direction)


## Objetos del layout del acto 1 que se deben ver al cargar.
func _expected_visible() -> int:
	var data := _layout()
	var n := 0
	for e: Dictionary in data["objects"]:
		var x := int(e["x"])
		var y := int(e["y"])
		if x < 0 or y < 0 or x >= int(data["width_px"]) or y >= int(data["height_px"]):
			continue
		var p: Dictionary = e["params"]
		match str(e["kind"]):
			"ring", "spring", "spikes", "monitor", "checkpoint":
				n += 1
			"enemy":
				var t := str(p.get("enemy_type", ""))
				if t in ObjectLoader.IMPLEMENTED_BADNIKS or t == "fang_drill":
					n += 1
			"hazard":
				if str(p.get("hazard_type", "")).begins_with("spiked_ram"):
					n += 1
			"platform":
				var b := str(p.get("behavior", ""))
				# Las del jefe no aparecen hasta que empieza (F9 #5).
				if not b in SENSOR_BEHAVIORS and b != "boss_platform":
					n += 1
			"scenery":
				if str(e["object"]) != "eggman chase big":
					n += 1
			"trigger":
				if str(p.get("trigger_type", "")) == "giant_ring":
					n += 1
	return n


# a) Al montar el acto 1 se ven exactamente los objetos dibujables, cada uno con
# su hotspot en la (x, y) del layout y en la capa que le toca.
func test_setup_dibuja_los_objetos_del_layout() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var v := _view(level)
	var got := v.visible_count()
	var want := _expected_visible()
	var entries := {}
	for e: Dictionary in _layout()["objects"]:
		entries[int(e["id"])] = e
	var wrong := ""
	for list: Array in [level.rings, level.springs, level.spikes, level.monitors, level.lamp_posts, level.badniks]:
		for o: LevelObject in list:
			var s := v.sprite_of(o.get_instance_id())
			var e: Dictionary = entries[o.id]
			if s == null or not s.visible or s.position != Vector2(int(e["x"]), int(e["y"])):
				wrong = "%s id %d: %s, layout (%d, %d)" % [o.object_name, o.id,
					"sin sprite" if s == null else str(s.position), int(e["x"]), int(e["y"])]
	var ring := v.sprite_of(level.rings[0].get_instance_id())
	var z := ring.z_index
	var ring_texture := ring.texture == _direction(RING_HANDLE).textures[0]
	v.free()
	sc.free()
	if got != want or want < 200 or wrong != "" or z != -2 or not ring_texture:
		return "visibles %d, esperados %d; %s; z=%d textura=%s" % [got, want, wrong, z, str(ring_texture)]
	return true


# b) Un anillo recogido deja de dibujarse, deja un destello que se acaba y no
# vuelve.
func test_anillo_recogido() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var v := _view(level)
	var before := v.visible_count()
	var r: Ring = level.rings[0]
	var p: Player = sc.player
	p.set_pixel_position(r.x, r.y)
	var got := Ring.touch_rings(p, [r])
	v.tick()
	var key := r.get_instance_id()
	var hidden := not v.sprite_of(key).visible
	var spark := v.sprite_of("spark%d" % key)
	var sparkle_ok := spark != null and spark.visible \
		and spark.texture == _direction(SPARKLE_HANDLE, 4).textures[0]
	for i in 60:
		v.tick()
	var gone := v.sprite_of("spark%d" % key) == null
	var still_hidden := not v.sprite_of(key).visible
	var after := v.visible_count()
	v.free()
	sc.free()
	if got != 1 or not hidden or not sparkle_ok or not gone or not still_hidden or after != before - 1:
		return "recogidos=%d oculto=%s destello=%s fin=%s sigue oculto=%s visibles %d -> %d" % [
			got, str(hidden), str(sparkle_ok), str(gone), str(still_hidden), before, after]
	return true


# c) Lo que MarkObjGone descarga no se dibuja y vuelve al recargarse.
func test_descargado_no_se_dibuja() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var v := _view(level)
	var error := ""
	for o: LevelObject in [level.badniks[0], level.monitors[0], level.spikes[0]]:
		var key := o.get_instance_id()
		o.mark_obj_gone(o.spawn_x + 5000)
		v.tick()
		var unloaded := not o.loaded and not v.sprite_of(key).visible
		o.mark_obj_gone(o.spawn_x - 160)
		v.tick()
		var reloaded := o.loaded and v.sprite_of(key).visible
		if not unloaded or not reloaded:
			error = "%s: descargado oculto=%s, recargado visible=%s" % [o.object_name, str(unloaded), str(reloaded)]
	v.free()
	sc.free()
	return true if error == "" else error


# d) El cuadro avanza con la velocidad de los datos: con speed s, el segundo
# cuadro sale al tick ceil(100 / s).
func test_la_animacion_avanza_con_los_datos() -> Variant:
	var sc := _scene()
	var v := _view(sc.level)
	var d := _direction(RING_HANDLE)
	var n := ceili(100.0 / d.speed)
	var s := v.sprite_of(sc.level.rings[0].get_instance_id())
	for i in n - 1:
		v.tick()
	var before := s.texture == d.textures[0]
	v.tick()
	var after := s.texture == d.textures[1]
	v.free()
	sc.free()
	if d.frame_count() < 2 or n < 2 or not before or not after:
		return "speed %d, N %d: antes cuadro 0=%s, después cuadro 1=%s" % [d.speed, n, str(before), str(after)]
	return true


# e) Un badnik que gira cambia de dirección en el dibujo (0 derecha, 16
# izquierda): un Motobug andando (animación 0).
func test_badnik_mira_a_su_lado() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var v := _view(level)
	var bug: Badnik = null
	for b: Badnik in level.badniks:
		if b is Motobug:
			bug = b
	var s := v.sprite_of(bug.get_instance_id())
	var left := _direction(MOTOBUG_HANDLE, 0, 16)
	var right := _direction(MOTOBUG_HANDLE, 0, 0)
	bug.facing_left = true
	v.tick()
	var a := s.texture in left.textures and not s.texture in right.textures
	bug.facing_left = false
	v.tick()
	var b_ok := s.texture in right.textures and not s.texture in left.textures
	v.free()
	sc.free()
	if not a or not b_ok:
		return "izquierda=%s derecha=%s" % [str(a), str(b_ok)]
	return true


# h) Estados con animación propia: monitor roto, Lamp Post, resorte, plataforma
# del jefe, anillos perdidos, proyectil y letrero.
func test_estados_con_animacion_propia() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	var bad: Array = []
	var m: Monitor = level.monitors[0]
	m.broken = true
	var lamp: LampPost = level.lamp_posts[0]
	lamp.activate(p, level)
	var spring: Spring = null
	for s: Spring in level.springs:
		if s.object_name == "YellowSpring_Up":
			spring = s
	spring.anim = 1  # Ani_obj41: disparo del resorte vertical.
	level.spill_rings(p.pixel_x(), p.pixel_y(), 3)
	var shot := BadnikProjectile.create("shooter_bullet", 100, 100, 0, 0, 0, 4, 4)
	level.add_projectile(shot)
	level.act_end.signpost = Signpost.create(200, 200)
	v.tick()
	if v.sprite_of(m.get_instance_id()).texture != _direction(MONITOR_BROKEN_HANDLE).textures[0]:
		bad.append("monitor roto")
	var lamp_sprite := v.sprite_of(lamp.get_instance_id())
	var lamp_frames := _direction(868, 12).textures
	for i in 3:
		v.tick()
	if lamp_sprite.texture == _direction(868, 0).textures[0] or not lamp_sprite.texture in lamp_frames:
		bad.append("Lamp Post")
	if v.sprite_of(spring.get_instance_id()).texture != _direction(391, 1).textures[0]:
		bad.append("resorte")
	if v.sprite_of(level.boss_platforms[0].get_instance_id()).visible:
		bad.append("plataforma del jefe visible antes del jefe")
	for r: LostRing in level.lost_rings:
		var s := v.sprite_of(r.get_instance_id())
		if s == null or not s.visible:
			bad.append("anillo perdido")
	var shot_key := shot.get_instance_id()
	var shot_sprite := v.sprite_of(shot_key)
	if shot_sprite == null or not shot_sprite.texture in _direction(1142).textures:
		bad.append("proyectil")
	var sign_sprite := v.sprite_of(level.act_end.signpost.get_instance_id())
	if sign_sprite == null or not sign_sprite.texture in _direction(1138, 0).textures:
		bad.append("letrero girando")
	level.act_end.signpost.anim = 1
	level.projectiles = []
	v.tick()
	if sign_sprite.texture != _direction(1138, 1).textures[0]:
		bad.append("letrero quieto")
	if v.sprite_of(shot_key) != null:
		bad.append("el proyectil borrado sigue con sprite")
	v.free()
	sc.free()
	return true if bad.is_empty() else "fallan: %s" % ", ".join(PackedStringArray(bad))


# f) Con vista y sin ella, 600 ticks con la misma entrada dan el mismo estado
# del jugador, del nivel y del generador aleatorio.
func test_con_y_sin_vista_el_estado_es_igual() -> Variant:
	var error := ""
	for packed: PackedScene in [SCENE, SCENE_2]:
		var states: Array = []
		for with_view: bool in [false, true]:
			var sc: Node2D = packed.instantiate()
			var replay := ReplayInput.new()
			for i in 5:
				replay.add(InputState.make(false, true), 50)
				replay.add(InputState.make(false, false, false, false, true, true), 20)
				replay.add(InputState.make(false, true), 20)
				replay.add(InputState.make(false, true, false, false, false, false), 30)
			sc.setup(SCREEN, with_view, replay)
			var has_view: bool = sc.objects_view != null and sc.get_node_or_null("Objects") != null
			if has_view != with_view:
				error = "vista=%s con p_decor=%s" % [str(has_view), str(with_view)]
			for i in 600:
				sc.level.tick()
			states.append(_state(sc.level, sc.player))
			sc.free()
		if states[0] != states[1]:
			error = "estado distinto: %s / %s" % [str(states[0]).left(300), str(states[1]).left(300)]
	return true if error == "" else error


func _state(level: Level, p: Player) -> Array:
	var objects: Array = []
	for list: Array in [level.rings, level.springs, level.monitors, level.badniks, level.platforms,
			level.spiked_rams, level.projectiles, level.lost_rings]:
		for o: LevelObject in list:
			objects.append([o.x, o.y, o.active, o.loaded])
	return [p.x_sub, p.y_sub, p.xsp, p.ysp, p.gsp, p.rings, p.score, p.lives, level.tick_count,
		level.camera.cam_x, level.camera.cam_y, level.next_random(1000000), objects]


# g) Liberar la vista no deja nodos, huérfanos ni objetos de más (las texturas
# quedan en la caché compartida de PlayerAnimationData, que ya estaba llena).
func test_sin_fugas() -> Variant:
	var sc := _scene()
	_view(sc.level).free()
	var before := [int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_COUNT))]
	var v := _view(sc.level)
	var sprite := v.sprite_of(sc.level.rings[0].get_instance_id())
	var ref: WeakRef = weakref(sprite)
	sprite = null
	sc.level.spill_rings(100, 100, 4)
	for i in 30:
		v.tick()
	v.free()
	sc.level.lost_rings = []
	var freed: bool = ref.get_ref() == null
	ref = null  # El WeakRef también cuenta como objeto.
	var after := [int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_COUNT))]
	sc.free()
	if before != after or not freed:
		return "huérfanos/nodos/objetos %s -> %s, sprite liberado=%s" % [str(before), str(after), str(freed)]
	return true
