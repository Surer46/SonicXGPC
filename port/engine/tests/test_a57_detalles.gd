extends RefCounted
## A57: destello de los anillos perdidos recuperados (F9 #1063, 'Active 24') y
## aguijón de la Butterfly (F9 #1678, animación 6) con su estado attacking.
##
## Valores esperados tomados del original (eventos y .mfa), no del motor:
##   - umbral de ataque de la Butterfly: |dx| < 60 y |dy| < 80.
##   - animación 6: derecha 6338, 6340, 6338, 6340, 6344, 6348; izquierda
##     6345, 6346, 6345, 6346, 6351, 6349 (repiten desde el cuadro 4).
##   - animación 0: derecha ... 6341, 6342; izquierda ... 6347, 6343.

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const SCREEN := Vector2i(400, 240)

const SPARKLE_HANDLE := 306
const SPARKLE_ANIM := 4
const BUTTERFLY_HANDLE := 1126
const ANIM_BUTTERFLY_ATTACK := 6


static func _lv(badniks: Array) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	lv.load_map(m)
	lv.set_objects([], [], [], [], [], badniks)
	return lv


static func _standing(lv: Level, x: int, y := 780) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, y)
	p.grounded = true
	p.ground_angle = 0
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	return p


static func _ticks(lv: Level, n: int) -> void:
	for i in n:
		lv.tick()


func _scene() -> Node2D:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(SCREEN, false, ReplayInput.new())
	return sc


func _view(level: Level) -> LevelObjectsView:
	var v: LevelObjectsView = VIEW.new()
	v.culling = false
	v.setup(level)
	return v


func _sparkle_texture() -> Texture2D:
	return PlayerAnimationData.for_object(SPARKLE_HANDLE) \
		.get_direction(SPARKLE_ANIM, 0).textures[0]


# --- Anillos recuperados -----------------------------------------------------

# a) Recoger un anillo caído emite lost_ring_collected en su posición, deja un
# destello en la capa de los anillos caídos y el destello termina.
func test_anillo_caido_recogido_crea_destello() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var v := _view(level)
	var p: Player = sc.player
	var signals: Array = []
	level.lost_ring_collected.connect(func(px: int, py: int) -> void: signals.append([px, py]))
	# Otro anillo activo lejos para leer el z de los anillos caídos.
	var other := LostRing.create(p.pixel_x() + 100, p.pixel_y(), 0)
	other.xsp = 0
	other.ysp = 0
	level.lost_rings.append(other)
	v.tick()
	var ring_z: int = v.sprite_of(other.get_instance_id()).z_index

	var r := LostRing.create(p.pixel_x(), p.pixel_y(), 0)
	r.xsp = 0
	r.ysp = 0
	level.lost_rings.append(r)
	var rx := r.x
	var ry := r.y
	var got := TouchResponse.run(p, [], [r], [], [], level)
	v.tick()
	var keys := v._sparkles.keys()
	var spark: Sprite2D = null
	if keys.size() == 1:
		spark = v.sprite_of(keys[0])
	var tex := _sparkle_texture()
	var sparkle_ok := spark != null and spark.visible and spark.texture == tex \
		and spark.position == Vector2(rx, ry) and spark.z_index == ring_z
	var key := str(keys[0]) if keys.size() > 0 else ""
	var sparkle_pos := Vector2(-1, -1) if spark == null else spark.position
	var sparkle_vis := spark != null and spark.visible
	var sparkle_tex_ok := spark != null and spark.texture == tex
	var sparkle_z := -999 if spark == null else spark.z_index
	for i in 60:
		v.tick()
	var gone := v.sprite_of(key) == null
	var rings_after := p.rings
	var still_active := r.active
	var collected := got != null
	v.free()
	sc.free()
	if not collected or rings_after != 1 or still_active:
		return "recogida: got=%s rings=%d activo=%s" % [str(collected), rings_after, str(still_active)]
	if signals != [[rx, ry]]:
		return "señal: %s (esperada [[%d, %d]])" % [str(signals), rx, ry]
	if not sparkle_ok:
		return "destello: visible=%s pos=%s (esperada %d,%d) z=%d (anillo %d) textura=%s" % [
			str(sparkle_vis), str(sparkle_pos), rx, ry, sparkle_z, ring_z, str(sparkle_tex_ok)]
	if not gone:
		return "el destello no terminó a los 60 ticks"
	return true


# b) Un anillo que caduca no emite la señal ni crea destello.
func test_anillo_caducado_no_crea_destello() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var v := _view(level)
	var p: Player = sc.player
	var signals: Array = []
	level.lost_ring_collected.connect(func(px: int, py: int) -> void: signals.append([px, py]))
	# Lejos del jugador; el contador de derrame en 0 lo caduca en su paso.
	var r := LostRing.create(p.pixel_x() + 200, p.pixel_y(), 0)
	r.xsp = 0
	r.ysp = 0
	level.lost_rings.append(r)
	level.lost_ring_timer = 0
	level.loose_rings.step_lost(level)
	v.tick()
	var sparkles := v._sparkles.size()
	var left := level.lost_rings.size()
	var active := r.active
	v.free()
	sc.free()
	if active or left != 0:
		return "el anillo no caducó: activo=%s quedan=%d" % [str(active), left]
	if signals.size() != 0:
		return "señal de anillo caducado: %s" % str(signals)
	if sparkles != 0:
		return "destello de anillo caducado: %d" % sparkles
	return true


# c) Tres anillos recogidos en el mismo tick crean tres destellos, cada uno en
# su posición y con su clave.
func test_tres_anillos_mismo_tick() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var v := _view(level)
	var p: Player = sc.player
	var base_x := p.pixel_x()
	var base_y := p.pixel_y()
	var offsets := [-4, 0, 4]
	var rings: Array = []
	for dx: int in offsets:
		var r := LostRing.create(base_x + dx, base_y, 0)
		r.xsp = 0
		r.ysp = 0
		level.lost_rings.append(r)
		rings.append(r)
		TouchResponse.run(p, [], [r], [], [], level)
	v.tick()
	var keys := v._sparkles.keys()
	var tex := _sparkle_texture()
	var positions: Array = []
	for k in keys:
		var s := v.sprite_of(k)
		if s == null or not s.visible or s.texture != tex:
			continue
		positions.append([int(s.position.x), int(s.position.y)])
	positions.sort()
	var want: Array = []
	for dx: int in offsets:
		want.append([base_x + dx, base_y])
	want.sort()
	var ring_count := level.lost_rings.filter(func(r: LostRing) -> bool: return r.active).size()
	var rings_n := p.rings
	var keys_n := keys.size()
	v.free()
	sc.free()
	if rings_n != 3:
		return "anillos del jugador: %d (esperados 3)" % rings_n
	if keys_n != 3 or positions != want:
		return "destellos: claves=%d posiciones=%s (esperadas %s)" % [
			keys_n, str(positions), str(want)]
	if ring_count != 0:
		return "quedan anillos activos: %d" % ring_count
	return true


# --- Butterfly: estado attacking ---------------------------------------------

func _attacks_at(bf_x: int, bf_y: int, px: int, py: int) -> bool:
	var bf := Butterfly.create(6, "Butterfly", bf_x, bf_y)
	var lv := _lv([bf])
	_standing(lv, px, py)
	lv.tick()
	var r := bf.attacking
	lv.free()
	return r


# d) A 59 px en X ataca y a 61 no; a 79 de alto ataca y a 81 no.
func test_butterfly_umbral_ataque() -> Variant:
	var x59 := _attacks_at(600, 780, 541, 780)
	var x61 := _attacks_at(600, 780, 539, 780)
	var y79 := _attacks_at(600, 701, 600, 780)
	var y81 := _attacks_at(600, 699, 600, 780)
	if not x59:
		return "|dx| = 59 no ataca"
	if x61:
		return "|dx| = 61 ataca"
	if not y79:
		return "|dy| = 79 no ataca"
	if y81:
		return "|dy| = 81 ataca"
	return true


# e) Sigue atacando si Sonic se aleja sin salir de BUTTERFLY_SLEEP; al dormirse
# deja de atacar y al despertar de nuevo fuera del umbral vuelve a 0.
func test_butterfly_ataque_persiste_hasta_dormir() -> Variant:
	var bf := Butterfly.create(6, "Butterfly", 600, 780)
	var lv := _lv([bf])
	var p := _standing(lv, 541)
	lv.tick()
	var t1 := [bf.attacking, bf.chasing]
	# Aleja a Sonic a 120 px en X (sin pasar de BUTTERFLY_SLEEP_X 180).
	p.set_pixel_position(bf.x - 120, 780)
	p.grounded = true
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	lv.tick()
	var t2 := [bf.attacking, bf.chasing]
	# Fuera de BUTTERFLY_SLEEP (250 > 180): duerme y deja de atacar.
	p.set_pixel_position(bf.x - 250, 780)
	p.grounded = true
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	lv.tick()
	var t3 := [bf.attacking, bf.chasing]
	# Despierta otra vez a 100 px (dentro de despertar 170, fuera de ataque 60).
	p.set_pixel_position(bf.x - 100, 780)
	p.grounded = true
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	lv.tick()
	var t4 := [bf.attacking, bf.chasing]
	lv.free()
	if t1 != [true, true]:
		return "tick 1: %s" % str(t1)
	if t2 != [true, true]:
		return "alejado a 120: %s" % str(t2)
	if t3 != [false, false]:
		return "dormido: %s" % str(t3)
	if t4 != [false, true]:
		return "despierta a 100: %s" % str(t4)
	return true


# --- Butterfly: animación en la vista ---------------------------------------

func _find_butterfly(level: Level) -> Butterfly:
	for b: Badnik in level.badniks:
		if b is Butterfly and b.active and b.loaded:
			return b as Butterfly
	return null


## Cuadros de imagen vistos por el sprite durante ticks ticks, en el orden en
## que aparecieron (mapa textura -> handle de imagen de la dirección).
func _seen_images(v: LevelObjectsView, bf: Butterfly, ticks: int,
		anim: int, direction: int) -> Array:
	var d: PlayerAnimationData.Direction = \
		PlayerAnimationData.for_object(BUTTERFLY_HANDLE).get_direction(anim, direction)
	var out: Array = []
	var key := bf.get_instance_id()
	for i in ticks:
		v.tick()
		var s := v.sprite_of(key)
		if s == null or not s.visible:
			continue
		for j in d.textures.size():
			if s.texture == d.textures[j]:
				if out.is_empty() or out[out.size() - 1] != d.images[j]:
					out.append(d.images[j])
				break
	return out


func test_butterfly_vista_animacion_6() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var bf := _find_butterfly(level)
	if bf == null:
		sc.free()
		return "no hay Butterfly activa en el Acto 1"
	var v := _view(level)
	var key := bf.get_instance_id()
	# Quieta sin atacar: animación 0 (derecha: ... 6341, 6342).
	bf.attacking = false
	bf.facing_left = false
	var idle_r := _seen_images(v, bf, 20, 0, 0)
	bf.facing_left = true
	var idle_l := _seen_images(v, bf, 20, 0, 16)
	# Ataca a la derecha: animación 6 (tras repetir: 6344 y 6348).
	bf.attacking = true
	bf.facing_left = false
	var atk_r := _seen_images(v, bf, 30, ANIM_BUTTERFLY_ATTACK, 0)
	# Ataca a la izquierda: animación 6 (tras repetir: 6351 y 6349).
	bf.facing_left = true
	var atk_l := _seen_images(v, bf, 30, ANIM_BUTTERFLY_ATTACK, 16)
	var sp := v.sprite_of(key)
	var last_ok := sp != null and sp.visible
	v.free()
	sc.free()
	if not idle_r.has(6341) or not idle_r.has(6342) or idle_r.has(6344):
		return "animación 0 derecha: %s" % str(idle_r)
	if not idle_l.has(6347) or not idle_l.has(6343) or idle_l.has(6351):
		return "animación 0 izquierda: %s" % str(idle_l)
	if not atk_r.has(6344) or not atk_r.has(6348):
		return "animación 6 derecha no muestra 6344 y 6348: %s" % str(atk_r)
	if not atk_l.has(6351) or not atk_l.has(6349):
		return "animación 6 izquierda no muestra 6351 y 6349: %s" % str(atk_l)
	if atk_r.has(6341) or atk_r.has(6342) or atk_l.has(6347) or atk_l.has(6343):
		return "atacando usa cuadros de la animación 0: der=%s izq=%s" % [str(atk_r), str(atk_l)]
	if not last_ok:
		return "sprite de la Butterfly no visible"
	return true
