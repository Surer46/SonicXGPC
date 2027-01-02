extends ZoneObject
## Bloque explosivo (`Active 14` y onda `Active 60`; A1 #348-#356, A2 #153-#161).
##
## Sólido (`SolidObject.solid_always`). Al pisarlo apoyado (`grounded`), cambia
## a animación 1 y cuenta 60 ticks; al superar los 60 ticks explota: daña a
## quien esté en la onda (`Active 60`, 52x56), emite `Effects_Explosion01`,
## suena `Explosion` y desaparece hasta la reaparición del jugador.

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "Active 14"

## Bandera 2: pisado y contando hacia la explosión.
var armed := false
## Alterable A: ticks transcurridos desde que se pisó.
var timer := 0


static func claim(inert: Array, _params: Dictionary, _p_act := 1) -> Array:
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		if str(e["object"]) != OBJECT_NAME:
			continue
		var o := new()
		o.id = int(e["id"])
		o.object_name = OBJECT_NAME
		o.kind = str(e.get("kind", "platform"))
		o.spawn_x = int(e["x"])
		o.spawn_y = int(e["y"])
		o.width_pixels = C.EXPLODING_BLOCK_HALF_W
		o.reset_spawn()
		inert.erase(e)
		out.append(o)
	return out


func gone_is_static() -> bool:
	return true


func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	mark_gone_keeping_state(camera_x, view_width)


func draw_range_x() -> Vector2i:
	return Vector2i(spawn_x - C.EXPLODING_BLOCK_HALF_W, spawn_x + C.EXPLODING_BLOCK_HALF_W)


func reset_spawn() -> void:
	super.reset_spawn()
	active = true
	armed = false
	timer = 0


func visible_parts() -> Array:
	if not near_view:
		return []
	return [{
		"key": get_instance_id(),
		"id": id,
		"x": x,
		"y": y,
		"anim": 1 if armed else 0,
		"shown": active,
	}]


func step(level: Node) -> void:
	if not loaded or not active:
		return
	var lv := level as Level
	var d1 := C.EXPLODING_BLOCK_HALF_W + C.PLATFORM_SOLID_EXTRA_W
	for p: Player in lv.players:
		SolidObject.solid_always(
			self, p, d1, C.EXPLODING_BLOCK_HALF_H,
			C.EXPLODING_BLOCK_HALF_H + C.PLATFORM_SOLID_EXTRA_D3
		)
	if not armed:
		for p: Player in lv.players:
			if not p.dead and p.grounded and is_standing(p):
				armed = true
				break
	if armed:
		timer += 1
		if timer > C.EXPLODING_BLOCK_FUSE_TICKS:
			_explode(lv)


func _explode(lv: Level) -> void:
	var blast := Rect2i(
		Vector2i(x, y) + C.EXPLODING_BLOCK_BLAST_BOX.position,
		C.EXPLODING_BLOCK_BLAST_BOX.size
	)
	for p: Player in lv.players:
		if is_standing(p):
			SolidObject.release(self, p)
		if is_pushing(p):
			set_pushing(p, false)
			p.pushing = false
		if not p.dead and LevelTriggers.character_sensor_box(p).intersects(blast):
			PlayerHealth.touch_chk_hurt(p, x, lv)
	effect_requested.emit(C.EXPLODING_BLOCK_EFFECT, Vector2i(x, y))
	request_sound(lv, C.EXPLODING_BLOCK_SOUND)
	active = false
