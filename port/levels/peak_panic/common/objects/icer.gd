extends ZoneObject
## Icer y congelación (A392; A1 #2424-#2441, A2 #35-#52).
##
## Un Emitter por cada 'icer' / 'icerup' del layout, con sus soplos, y un solo
## Block ('freezeblock') que congela a quien toca un soplo fresco y lo suelta.
## El reloj común de los emisores sale de Level.tick_count.
## Los trozos al romper se piden como efectos 'freezeblockbreak1'-'4'.

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []

## Tipo de emisor -> sentido (up) y ventana del reloj de 241 ticks (F11 #2426-#2427, F12 #37-#38).
const EMITTER_SPECS := {
	"icer1": {"up": false, "window": C.ICER_BLOW_WINDOW_2},
	"icerup1": {"up": true, "window": C.ICER_BLOW_WINDOW_2},
	"icerup2": {"up": true, "window": C.ICER_BLOW_WINDOW_1},
	"icer2": {"up": false, "window": C.ICER_BLOW_WINDOW_1},
}
## Plantillas del .mfa que los eventos copian. En el Acto 1 están fuera del
## mapa (el nivel no las entrega), así que se dibujan por su hazard_type.
const TEMPLATES: Array[String] = ["iceblow2", "icesblow1", "freezeblock"]
const PART_UP := "ice_blast_up"
const PART_DOWN := "ice_blast_down"
## Handle del bloque de hielo (`freezeblock`) y capa sobre el jugador (delante).
const BLOCK_HANDLE := 1482
const BLOCK_LAYER := 3
const CHUNK_EFFECT := "freezeblockbreak%d"


class Puff:
	extends RefCounted
	var x_sub := 0
	var y_sub := 0
	## Rapidez en unidades speed de Fusion y dirección 0..31.
	var speed := 0
	var direction := 0
	var ticks := 0
	## Alterable A: edad y transparencia.
	var age := 0

	func x() -> int:
		return x_sub >> C.SUBPIXEL_SHIFT

	func y() -> int:
		return y_sub >> C.SUBPIXEL_SHIFT

	func step() -> void:
		var angle := TAU * direction / C.ICER_PUFF_DIRECTIONS
		var v := speed * C.ICER_PUFF_SUB_PER_SPEED
		x_sub += roundi(cos(angle) * v)
		y_sub -= roundi(sin(angle) * v)
		ticks += 1
		if ticks * C.ICER_PUFF_ANIM_SPEED >= C.ICER_PUFF_AGE_FRAME * C.ICER_PUFF_ANIM_FRAME_STEP:
			age += C.ICER_PUFF_AGE_STEP

	func dead() -> bool:
		return age > C.ICER_PUFF_AGE_MAX


class Emitter:
	extends ZoneObject
	## Huecos fijos (null = libre): la vista necesita claves que se repitan.
	var slots: Array = []
	var blows_up := false
	var blow_window := C.ICER_BLOW_WINDOW_1
	var _serial := 0
	var _part := PART_DOWN
	var _puff_keys: Array[String] = []
	var _puff_live: PackedByteArray = PackedByteArray()

	func _init() -> void:
		slots.resize(C.ICER_PUFF_SLOTS)
		_puff_live.resize(C.ICER_PUFF_SLOTS)
		# La primera vez salen todos, ocultos: la vista los ordena al montarse y el
		# humo queda detrás del respiradero.
		_puff_live.fill(1)
		_rebuild_keys()

	func configure(is_up: bool, window: Vector2i) -> void:
		blows_up = is_up
		blow_window = window
		_part = PART_UP if blows_up else PART_DOWN
		_rebuild_keys()

	func _rebuild_keys() -> void:
		var oid := get_instance_id()
		_puff_keys.resize(C.ICER_PUFF_SLOTS)
		for i in C.ICER_PUFF_SLOTS:
			_puff_keys[i] = "%s_%d_%d" % [_part, oid, i]

	func gone_is_static() -> bool:
		return true

	func step(level: Node) -> void:
		var lv := level as Level
		_step_puffs(slots)
		if loaded and _blowing(lv.tick_count, blow_window):
			var slot := _serial % C.ICER_PUFF_SLOTS
			var first_dir := C.ICER_PUFF_DIR_UP if blows_up else C.ICER_PUFF_DIR_DOWN
			var dy := -C.ICER_PUFF_OFFSET_Y if blows_up else C.ICER_PUFF_OFFSET_Y
			slots[slot] = _puff(lv, first_dir, dy)
			_serial += 1

	static func _blowing(tick: int, window: Vector2i) -> bool:
		var clock := tick % C.ICER_CLOCK_PERIOD
		return tick % C.ICER_BLOW_INTERVAL == 0 and clock > window.x and clock < window.y

	func _puff(level: Level, first_dir: int, dy: int) -> Puff:
		var puff := Puff.new()
		puff.x_sub = x << C.SUBPIXEL_SHIFT
		puff.y_sub = (y + dy) << C.SUBPIXEL_SHIFT
		puff.direction = first_dir + level.next_random(C.ICER_PUFF_DIR_COUNT)
		puff.speed = C.ICER_PUFF_SPEED_BASE + level.next_random(C.ICER_PUFF_SPEED_RAND)
		return puff

	static func _step_puffs(puff_slots: Array) -> void:
		for i in puff_slots.size():
			var puff: Puff = puff_slots[i]
			if puff == null:
				continue
			puff.step()
			if puff.dead():
				puff_slots[i] = null

	## Soplos vivos.
	func puffs() -> Array:
		return slots.filter(func(pf: Variant) -> bool: return pf != null)

	## Soplos hacia arriba: los que levantan el pistón.
	func rising_puffs() -> Array:
		return puffs() if blows_up else []

	func reset_spawn() -> void:
		super.reset_spawn()
		slots.fill(null)
		_puff_live.fill(0)
		_serial = 0

	func visible_parts() -> Array:
		var out: Array = super.visible_parts()
		_add_parts(out, slots, _part, _puff_keys, _puff_live)
		return out

	func _add_parts(out: Array, puff_slots: Array, part: String, keys: Array[String],
			live: PackedByteArray) -> void:
		for i in puff_slots.size():
			var puff: Puff = puff_slots[i]
			if puff != null:
				live[i] = 1
				out.append({"key": keys[i], "part": part,
					"x": puff.x(), "y": puff.y(), "shown": true,
					"alpha": 1.0 - float(puff.age) / float(C.ICER_PUFF_AGE_MAX)})
			elif live[i] != 0:
				live[i] = 0
				out.append({"key": keys[i], "part": part,
					"x": x, "y": y, "shown": false, "alpha": 1.0})


class Block:
	extends ZoneObject
	## instance_id del jugador -> {"ticks", "x", "y"}; ticks 0 = ya suelto.
	var held := {}

	func gone_is_static() -> bool:
		return true

	## Controla a todos los jugadores: nunca se descarga.
	func mark_obj_gone(_camera_x: int, _view_width := C.OBJ_GONE_BASE_WIDTH) -> void:
		pass

	func step(level: Node) -> void:
		var lv := level as Level
		for p: Player in lv.players:
			var pid := p.get_instance_id()
			if p.frozen and p.dead:
				PlayerFreeze.thaw(p)
			elif not p.frozen and _caught(lv, p):
				_catch(level, p)
			if held.has(pid):
				_advance(level, p, held[pid])

	func _catch(level: Node, p: Player) -> void:
		PlayerFreeze.freeze(p)
		held[p.get_instance_id()] = {"ticks": 0, "x": p.pixel_x(), "y": p.pixel_y()}
		request_sound(level, C.ICER_SOUND_FREEZE)

	func _advance(level: Node, p: Player, state: Dictionary) -> void:
		if not p.frozen:
			state["ticks"] = 0
			return
		state["x"] = p.pixel_x()
		state["y"] = p.pixel_y()
		state["ticks"] += 1
		if state["ticks"] <= C.ICE_FREEZE_TICKS:
			return
		PlayerFreeze.thaw(p)
		state["ticks"] = 0
		request_sound(level, C.ICER_SOUND_BREAK)
		for i in C.ICE_CHUNK_OFFSETS.size():
			effect_requested.emit(CHUNK_EFFECT % (i + 1),
				Vector2i(p.pixel_x(), p.pixel_y()) + C.ICE_CHUNK_OFFSETS[i])

	func _caught(level: Level, p: Player) -> bool:
		if p.dead or p.gone or p.drowning or level.is_captured(p):
			return false
		# Mejora de Zuy: el escudo de fuego protege del hielo.
		if p.shield == PlayerHealth.SHIELD_FIRE:
			return false
		for o: ZoneObject in level.zone_objects:
			if o.has_method("carries") and o.call("carries", p):
				return false
		var box := TouchResponse.player_box(p)
		for o: ZoneObject in level.zone_objects:
			if not o is Emitter:
				continue
			for puff: Puff in (o as Emitter).puffs():
				if puff.age < C.ICER_PUFF_FRESH_AGE and TouchResponse.hits(box, puff.x(), puff.y(),
						C.ICER_PUFF_HALF, C.ICER_PUFF_HALF):
					return true
		return false

	func layout_ids() -> Array:
		return []

	func extra_handles() -> Array:
		return [BLOCK_HANDLE]

	func visible_parts() -> Array:
		var out: Array = []
		for pid: int in held:
			var state: Dictionary = held[pid]
			out.append({"key": "iceblock_%d" % pid, "handle": BLOCK_HANDLE, "layer": BLOCK_LAYER,
				"x": state["x"], "y": state["y"], "shown": state["ticks"] > 0})
		return out


## Crea los objetos de este tipo que haya en `inert` y los quita de la lista.
static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		var object := str(e["object"])
		if EMITTER_SPECS.has(object):
			var emitter := Emitter.new()
			_fill(emitter, e)
			var spec: Dictionary = EMITTER_SPECS[object]
			emitter.configure(spec["up"], spec["window"])
			out.append(emitter)
		elif not object in TEMPLATES:
			continue
		inert.erase(e)
	if not out.is_empty():
		var block := Block.new()
		block.object_name = "freezeblock"
		out.append(block)
	return out


static func _fill(o: LevelObject, e: Dictionary) -> void:
	o.id = int(e["id"])
	o.object_name = str(e["object"])
	o.x = int(e["x"])
	o.y = int(e["y"])
	o.spawn_x = o.x
	o.spawn_y = o.y
