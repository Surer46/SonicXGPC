class_name BonusView
extends Node2D
## Dibujo de una fase de bonus: personaje, objetos, decorado, aros, efectos y
## aviso de fuera del área. Lee la simulación y nunca la modifica.
## Guía: docs/eventos/bonus-stages.md, §5.
##
## Todos los nodos se crean en setup() y se reutilizan: solo los objetos que
## tocan la vista ocupan uno. Las imágenes también se piden todas en setup().

const _C := preload("res://engine/physics_constants.gd")

## Reservas fijas de nodos. 'dropped' cuenta lo que no cupo.
const ITEM_POOL := 320
const BEAD_POOL := 120
const EFFECT_POOL := 96

const Z_DECOR := 0
const Z_BEHIND := 1
const Z_ITEMS := 2
const Z_BEADS_BACK := 3
const Z_PLAYER := 4
const Z_BEADS_FRONT := 5
const Z_EFFECTS := 6
const Z_PLAYER_ABOVE := 7
## El aviso, en pantalla, por encima de todo lo de la fase.
const Z_SCREEN := 8

const _CELL_SHIFT := 7
const _ADDITIVE_INKS := [5, 9] # OR y ADD.
const _CHARACTER_OBJECTS := {
	_C.CHARACTER_SONIC: "sonicflyingspecial",
	_C.CHARACTER_TAILS: "tailsspecialflying",
	_C.CHARACTER_KNUCKLES: "knucklesspecialflying",
}
const _SPARKLE_OBJECT := "secretsparkle 2"
const _LABEL_OBJECT := "Active 13"
const _ARROW_OBJECT := "Returntolevel"
const _NOTICE_OBJECT := "Active 78"
## Posición en pantalla de 'Active 78' (B1 #2620).
const NOTICE_Y := 198
## Effects_Explosion01: sus imágenes son las de Final Fall.
const _EXPLOSION_IMAGES := [78, 187, 312, 193, 260]
const _EXPLOSION_SPEED := 12
## Partículas originales al recoger cada objeto (B1 #30-#38, #75-#95).
const PARTICLE_OBJECTS := {
	"blue_orb": "BlueOrbDestroy",
	"red_orb": "GreenOrb 4",
	"green_orb": "GreenOrb 2",
	"shield_magnetic": "GreenOrb 3",
	"shield_water": "GreenOrb 5",
	"shield_fire": "GreenOrb 6",
	"life": "GreenOrb 7",
}
const _PARTICLE_DIRECTIONS := 32
## Velocidad de movimiento de Fusion: 8 unidades son 1 px por tick.
const _FUSION_SPEED_UNITS := 8.0
## 'Active 13' (B1 #126-#128): sube 32 ticks y luego se funde.
const _LABEL_RISE_TICKS := 32
const _LABEL_FADE := 8
## Parpadeo del peligro (B1 #72): intervalo de 100 ms.
const _BLINK_PERIOD_TICKS := 6
const _ARROW_DIRECTIONS := 32
const _SIGNAL_KINDS := {
	BonusItems.SHIELD_FIRE: "shield_fire",
	BonusItems.SHIELD_WATER: "shield_water",
	BonusItems.SHIELD_MAGNETIC: "shield_magnetic",
}


## Cuadros de una animación ya cargados.
class Anim:
	var textures: Array[Texture2D] = []
	var hotspots: Array[Vector2] = []
	var per_frame := 1
	var additive := false

	func frame_at(ticks: int) -> int:
		return (ticks / per_frame) % textures.size()


## Un objeto fijo de la fase (recogible, peligro o decorado).
class Item:
	var pos := Vector2i.ZERO
	var rect := Rect2i()
	var anim: Anim
	var z := 0
	var taken := false
	var stamp := 0


## Un efecto pasajero sobre una ranura de la reserva.
class Effect:
	var sprite: Sprite2D
	var anim: Anim
	var active := false
	var pos := Vector2.ZERO
	var velocity := Vector2.ZERO
	var age := 0
	var move_ticks := 0
	var fade_start := 0
	var fade_step := 0
	var fade_inclusive := false
	var life := 0


var run: BonusRun
var camera: BonusCamera
var player: Sprite2D
var arrow: Sprite2D
var notice: Sprite2D
var dropped := 0

var _image_of: Callable
var _types: Dictionary = {}
var _animations: Dictionary = {}
var _anim_cache: Dictionary = {}
var _world := Node2D.new()
var _screen := Node2D.new()
var _additive := CanvasItemMaterial.new()
var _items: Array[Item] = []
var _by_key: Dictionary = {}
var _cells: Dictionary = {}
var _visible_items := PackedInt32Array()
var _stamp := 0
var _item_sprites: Array[Sprite2D] = []
var _bead_sprites: Array[Sprite2D] = []
var _items_used := 0
var _beads_used := 0
var _effects: Array[Effect] = []
var _bead_anims: Dictionary = {}
var _player_anims: Array[Anim] = []
var _sparkle_anim: Anim
var _label_anim: Anim
var _explosion_anim: Anim
var _arrow_anims: Array[Anim] = []
var _particle_anims: Dictionary = {}
var _ticks := 0
var _sparkle_units := 0
## Transparencia del aviso, en unidades de Fusion (BONUS_FADE_END = invisible).
var _warning_fade: int = _C.BONUS_FADE_END
var _rng := RandomNumberGenerator.new()


## 'phase' es la entrada de stages.json; 'hoop_types' su tabla de aros;
## 'animations' la lista 'objects' de animations.json; 'image_of' devuelve
## {texture, hotspot} de un identificador de imagen.
func setup(p_run: BonusRun, p_camera: BonusCamera, phase: Dictionary,
		hoop_types: Dictionary, animations: Array, character: int,
		image_of: Callable) -> void:
	run = p_run
	camera = p_camera
	_image_of = image_of
	_types = phase["object_types"]
	for entry: Dictionary in animations:
		_animations[int(entry["object_handle"])] = entry["animations"]
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_child(_world)
	add_child(_screen)
	_screen.z_index = Z_SCREEN
	_load_anims(hoop_types, character)
	_load_items(phase["objects"])
	_item_sprites = _make_pool(_world, ITEM_POOL)
	_bead_sprites = _make_pool(_world, BEAD_POOL)
	for sprite in _make_pool(_world, EFFECT_POOL):
		var effect := Effect.new()
		effect.sprite = sprite
		_effects.append(effect)
	player = _make_pool(_world, 1)[0]
	arrow = _make_pool(_screen, 1)[0]
	notice = _make_pool(_screen, 1)[0]
	_show(notice, _anim(_NOTICE_OBJECT), 0)
	notice.visible = false
	_connect_items(run.items)


## Un tick de lo que solo es dibujo: efectos y aviso.
func step() -> void:
	_ticks += 1
	_step_effects()
	_step_sparkles()
	_step_warning()


## Coloca los nodos según la simulación y la cámara.
func sync() -> void:
	var corner := camera.top_left()
	var view := Rect2i(corner, camera.view_size)
	_world.position = -Vector2(corner)
	_sync_items(view)
	_sync_beads(view)
	_sync_effects()
	_sync_player()
	_sync_warning(corner)


func item_nodes() -> Array[Sprite2D]:
	return _item_sprites


func bead_nodes() -> Array[Sprite2D]:
	return _bead_sprites


func effect_nodes() -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for effect in _effects:
		out.append(effect.sprite)
	return out


func _load_anims(hoop_types: Dictionary, character: int) -> void:
	var object_name: String = _CHARACTER_OBJECTS[character]
	_player_anims = [_anim(object_name, BonusFlight.ANIM_FLY),
			_anim(object_name, BonusFlight.ANIM_BOOST)]
	for sensor: String in hoop_types:
		var bead: String = hoop_types[sensor]["beads"][0]
		if _types.has(bead):
			_bead_anims[sensor] = _anim(bead)
	_sparkle_anim = _anim(_SPARKLE_OBJECT)
	_label_anim = _anim(_LABEL_OBJECT)
	_explosion_anim = _make_anim(_EXPLOSION_IMAGES, _EXPLOSION_SPEED, true)
	for direction in _ARROW_DIRECTIONS:
		_arrow_anims.append(_anim(_ARROW_OBJECT, 0, direction))
	for kind: String in PARTICLE_OBJECTS:
		var particle_name: String = PARTICLE_OBJECTS[kind]
		if not _types.has(particle_name):
			continue
		var variants: Array[Anim] = []
		for frame_index in _C.BONUS_ORB_PARTICLE_FRAMES:
			variants.append(_anim(particle_name, frame_index))
		_particle_anims[kind] = variants


## La animación 'index' de un objeto de la fase; sin ficha, su primera imagen.
func _anim(object_name: String, index := 0, direction := 0) -> Anim:
	var type: Dictionary = _types[object_name]
	var key := "%d/%d/%d" % [int(type["object_handle"]), index, direction]
	if _anim_cache.has(key):
		return _anim_cache[key]
	var images: Array = [type["images"][0]]
	var speed := _C.BONUS_ANIM_SPEED_FULL
	for anim: Dictionary in _animations.get(int(type["object_handle"]), []):
		if int(anim["index"]) != index:
			continue
		var directions: Array = anim["directions"]
		var chosen: Dictionary = directions[0]
		for candidate: Dictionary in directions:
			if int(candidate["direction"]) == direction:
				chosen = candidate
		images = chosen["frames"]
		speed = int(chosen["max_speed"])
	var out := _make_anim(images, speed, int(type["ink_effect"]) in _ADDITIVE_INKS)
	_anim_cache[key] = out
	return out


func _make_anim(images: Array, speed: int, additive: bool) -> Anim:
	var out := Anim.new()
	out.additive = additive
	out.per_frame = maxi(ceili(float(_C.BONUS_ANIM_SPEED_FULL) / maxi(speed, 1)), 1)
	for id in images:
		var image: Dictionary = _image_of.call(int(id))
		out.textures.append(image["texture"])
		out.hotspots.append(image["hotspot"])
	return out


func _load_items(objects: Array) -> void:
	for entry: Dictionary in objects:
		var kind: String = entry["kind"]
		# Los sensores de aro son invisibles; lo oculto del original, también.
		if kind == "hoop" or entry.get("hidden", false):
			continue
		var item := Item.new()
		item.pos = Vector2i(int(entry["x"]), int(entry["y"]))
		item.anim = _anim(entry["object"])
		item.z = Z_DECOR if int(entry["layer"]) == 0 else Z_ITEMS
		for i in item.anim.textures.size():
			var rect := Rect2i(item.pos - Vector2i(item.anim.hotspots[i]),
					Vector2i(item.anim.textures[i].get_size()))
			item.rect = rect if i == 0 else item.rect.merge(rect)
		var index := _items.size()
		_items.append(item)
		if kind != "decor":
			_by_key[_key(kind, item.pos)] = item
		var first := item.rect.position
		var last := item.rect.end - Vector2i.ONE
		for cy in range(first.y >> _CELL_SHIFT, (last.y >> _CELL_SHIFT) + 1):
			for cx in range(first.x >> _CELL_SHIFT, (last.x >> _CELL_SHIFT) + 1):
				var cell := Vector2i(cx, cy)
				if not _cells.has(cell):
					_cells[cell] = PackedInt32Array()
				var bucket: PackedInt32Array = _cells[cell]
				bucket.append(index)
				_cells[cell] = bucket


static func _key(kind: String, at: Vector2i) -> String:
	return "%s:%d:%d" % [kind, at.x, at.y]


static func _make_pool(parent: Node, count: int) -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for i in count:
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.visible = false
		parent.add_child(sprite)
		out.append(sprite)
	return out


## El sprite gira y escala sobre el punto de anclaje de la imagen.
func _show(sprite: Sprite2D, anim: Anim, frame: int) -> void:
	sprite.texture = anim.textures[frame]
	sprite.offset = -anim.hotspots[frame]
	sprite.material = _additive if anim.additive else null
	sprite.visible = true


func _sync_items(view: Rect2i) -> void:
	_stamp += 1
	_visible_items.clear()
	var first := view.position
	var last := view.end - Vector2i.ONE
	for cy in range(first.y >> _CELL_SHIFT, (last.y >> _CELL_SHIFT) + 1):
		for cx in range(first.x >> _CELL_SHIFT, (last.x >> _CELL_SHIFT) + 1):
			var cell := Vector2i(cx, cy)
			if not _cells.has(cell):
				continue
			for index: int in _cells[cell]:
				var item := _items[index]
				if item.taken or item.stamp == _stamp or not view.intersects(item.rect):
					continue
				item.stamp = _stamp
				_visible_items.append(index)
	# El orden del frame es el orden de dibujo.
	_visible_items.sort()
	var used := mini(_visible_items.size(), ITEM_POOL)
	dropped += _visible_items.size() - used
	for i in used:
		var item := _items[_visible_items[i]]
		var sprite := _item_sprites[i]
		_show(sprite, item.anim, item.anim.frame_at(_ticks))
		sprite.position = Vector2(item.pos)
		sprite.z_index = item.z
	for i in range(used, _items_used):
		_item_sprites[i].visible = false
	_items_used = used


func _sync_beads(view: Rect2i) -> void:
	var used := 0
	for hoop in run.hoops:
		if hoop.gone:
			continue
		# Recogido, el radio encoge hasta ser negativo: cuenta su valor absoluto.
		var reach := absi(hoop.radius) + _C.BONUS_HOOP_RADIUS
		if not view.intersects(Rect2i(hoop.center - Vector2i(reach, reach),
				Vector2i(reach, reach) * 2)):
			continue
		var anim: Anim = _bead_anims[hoop.hoop_type]
		for i in _C.BONUS_HOOP_BEADS:
			if used >= BEAD_POOL:
				dropped += 1
				continue
			var sprite := _bead_sprites[used]
			used += 1
			_show(sprite, anim, 0)
			sprite.position = Vector2(hoop.center) + hoop.bead_offset(i).floor()
			sprite.scale = Vector2.ONE * hoop.bead_scales[i]
			sprite.modulate.a = _alpha(hoop.fade)
			# B1 #192-#194 y #199: delante con cos(C+E) > 0 o ya recogido.
			var angle := hoop.bead_angle_deg(i)
			var front := hoop.collected or angle < 90 or angle > 270
			sprite.z_index = Z_BEADS_FRONT if front else Z_BEADS_BACK
	for i in range(used, _beads_used):
		_bead_sprites[i].visible = false
	_beads_used = used


static func _alpha(fade: int) -> float:
	return 1.0 - clampf(float(fade) / _C.BONUS_FADE_END, 0.0, 1.0)


func _sync_player() -> void:
	var flight := run.flight
	var boosting := flight.anim == BonusFlight.ANIM_BOOST
	var anim := _player_anims[BonusFlight.ANIM_BOOST if boosting else BonusFlight.ANIM_FLY]
	_show(player, anim, anim.frame_at(flight.anim_ticks if boosting else flight.ticks))
	player.position = Vector2(flight.position_px())
	player.rotation = deg_to_rad(flight.angle_degrees())
	var launch := run.launch
	player.scale = Vector2.ONE * (launch.scale if launch.active else 1.0)
	player.z_index = Z_PLAYER
	if launch.active and launch.scale > 1.0:
		player.z_index = Z_PLAYER_ABOVE
	elif launch.active and launch.scale < 1.0:
		player.z_index = Z_BEHIND
	var blink := run.items.blink_ticks
	player.visible = blink == 0 or (blink / _BLINK_PERIOD_TICKS) % 2 == 0


func _connect_items(items: BonusItems) -> void:
	items.blue_orb_collected.connect(_on_blue_orb)
	items.red_orb_hit.connect(_on_red_orb)
	items.green_orb_collected.connect(_on_green_orb)
	items.ring_collected.connect(_on_ring)
	items.shield_collected.connect(_on_shield)
	items.life_collected.connect(_on_life)
	items.hazard_hit.connect(_on_hazard)


## Quita el objeto de la vista y devuelve su animación (null si no estaba).
func _take(kind: String, at: Vector2i) -> Anim:
	var item: Item = _by_key.get(_key(kind, at))
	if item == null:
		return null
	item.taken = true
	return item.anim


func _take_with_particles(kind: String, at: Vector2i) -> void:
	if _take(kind, at) == null:
		return
	var variants: Array = _particle_anims.get(kind, [])
	if variants.is_empty():
		return
	for i in _C.BONUS_ORB_PARTICLES:
		var anim: Anim = variants[_rng.randi_range(0, variants.size() - 1)]
		var effect := _spawn(anim, Vector2(at), Z_EFFECTS)
		if effect == null:
			return
		var angle := TAU * _rng.randi_range(0, _PARTICLE_DIRECTIONS - 1) / _PARTICLE_DIRECTIONS
		var speed := (_C.BONUS_ORB_PARTICLE_SPEED_MIN
				+ _rng.randi_range(0, _C.BONUS_ORB_PARTICLE_SPEED_RAND - 1))
		effect.velocity = Vector2(cos(angle), -sin(angle)) * speed / _FUSION_SPEED_UNITS
		effect.move_ticks = _C.BONUS_FADE_END
		effect.fade_step = _C.BONUS_ORB_PARTICLE_FADE
		effect.fade_inclusive = true


func _on_blue_orb(_points: int, at: Vector2i) -> void:
	_take_with_particles("blue_orb", at)


func _on_red_orb(at: Vector2i) -> void:
	_take_with_particles("red_orb", at)


func _on_green_orb(_seconds: int, at: Vector2i) -> void:
	_take_with_particles("green_orb", at)
	var label := _spawn(_label_anim, Vector2(at), Z_EFFECTS)
	if label != null:
		label.velocity = Vector2.UP
		label.move_ticks = _LABEL_RISE_TICKS
		label.fade_start = _LABEL_RISE_TICKS
		label.fade_step = _LABEL_FADE


func _on_ring(_amount: int, at: Vector2i) -> void:
	_take("ring", at)


func _on_shield(shield_type: int, at: Vector2i) -> void:
	_take_with_particles(_SIGNAL_KINDS[shield_type], at)


func _on_life(at: Vector2i) -> void:
	_take_with_particles("life", at)


func _on_hazard(_rings: int, _had_shield: bool, at: Vector2i) -> void:
	_take("hazard", at)
	var explosion := _spawn(_explosion_anim, Vector2(at), Z_EFFECTS)
	if explosion != null:
		explosion.life = _explosion_anim.textures.size() * _explosion_anim.per_frame


## Ocupa una ranura libre; sin ninguna, el efecto no se ve.
func _spawn(anim: Anim, at: Vector2, z: int) -> Effect:
	for effect in _effects:
		if effect.active:
			continue
		effect.active = true
		effect.anim = anim
		effect.pos = at
		effect.velocity = Vector2.ZERO
		effect.age = 0
		effect.move_ticks = 0
		effect.fade_start = 0
		effect.fade_step = 0
		effect.fade_inclusive = false
		effect.life = 0
		effect.sprite.scale = Vector2.ONE
		effect.sprite.z_index = z
		return effect
	return null


func _step_effects() -> void:
	for effect in _effects:
		if not effect.active:
			continue
		if effect.age < effect.move_ticks:
			effect.pos += effect.velocity
		effect.age += 1
		var opacity := (effect.age - effect.fade_start) * effect.fade_step
		var faded := (opacity >= _C.BONUS_FADE_END if effect.fade_inclusive
				else opacity > _C.BONUS_FADE_END)
		if faded or (effect.life > 0 and effect.age >= effect.life):
			effect.active = false
			effect.sprite.visible = false


## B1 #64-#66: chispas detrás del personaje cada 80 ms mientras va deprisa.
func _step_sparkles() -> void:
	_sparkle_units += 1000
	var period := _C.BONUS_SPARKLE_PERIOD_MS * _C.BONUS_CLOCK_TICKS_PER_SECOND
	if _sparkle_units < period:
		return
	_sparkle_units -= period
	if run.flight.speed <= _C.BONUS_SPARKLE_MIN_SPEED:
		return
	var sparkle := _spawn(_sparkle_anim, Vector2(run.flight.position_px()), Z_BEHIND)
	if sparkle != null:
		sparkle.fade_step = _C.BONUS_SPARKLE_FADE


func _sync_effects() -> void:
	for effect in _effects:
		if not effect.active:
			continue
		_show(effect.sprite, effect.anim, effect.anim.frame_at(effect.age))
		effect.sprite.position = effect.pos.floor()
		effect.sprite.modulate.a = _alpha(
				maxi(effect.age - effect.fade_start, 0) * effect.fade_step)


## B1 #283-#290.
func _step_warning() -> void:
	if run.flight.ticks <= _C.BONUS_AREA_WARNING_TICKS:
		_warning_fade = _C.BONUS_FADE_END
		return
	var step_units := _C.BONUS_AREA_WARNING_FADE_STEP
	if run.flight.outside_area:
		step_units = -step_units
	_warning_fade = clampi(_warning_fade + step_units, 0, _C.BONUS_FADE_END)


## La flecha rodea al personaje y señala el punto más cercano del área.
func _sync_warning(corner: Vector2i) -> void:
	var shown := _warning_fade < _C.BONUS_FADE_END
	arrow.visible = shown
	notice.visible = shown
	if not shown:
		return
	var at := run.flight.position_px()
	var area := run.flight.area
	var toward := Vector2(at.clamp(area.position, area.end) - at)
	if toward != Vector2.ZERO:
		# Las 32 direcciones de Fusion van en sentido antihorario desde la derecha.
		var direction := posmod(roundi(-toward.angle() / TAU * _ARROW_DIRECTIONS),
				_ARROW_DIRECTIONS)
		_show(arrow, _arrow_anims[direction], 0)
	elif arrow.texture == null:
		arrow.visible = false
	arrow.position = Vector2(at - corner)
	arrow.modulate.a = _alpha(_warning_fade)
	notice.position = Vector2(camera.view_size.x / 2, NOTICE_Y)
	notice.modulate.a = _alpha(_warning_fade)
