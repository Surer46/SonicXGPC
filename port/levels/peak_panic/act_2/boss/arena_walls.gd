extends ZoneObject
## Paredes invisibles `Active 18` de la arena de Eggman en el Acto 2: apagadas al
## empezar (#2344) y sólidas con menos de 3 golpes restantes (#2388), hasta vencerlo.
##
## En LevelObject `x`, `y` guardan el centro de la caja; `visible_parts()`
## devuelve el hotspot, que es su esquina superior izquierda.

const EGGMAN := preload("res://levels/peak_panic/act_2/boss/eggman_pendulum.gd")

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []
const BEHAVIOR := "boss_arena_wall"

var enabled := false


static func claim(inert: Array, params: Dictionary) -> Array:
	var out: Array = []
	var keep: Array = []
	for e: Dictionary in inert:
		if str(params.get(int(e["id"]), {}).get("behavior", "")) != BEHAVIOR:
			keep.append(e)
			continue
		var o: ZoneObject = new()
		o.id = int(e["id"])
		o.object_name = str(e["object"])
		o.kind = str(e.get("kind", "platform"))
		o.width_pixels = C.ARENA_WALL_SIZE.x / 2
		o.spawn_x = int(e["x"]) + C.ARENA_WALL_SIZE.x / 2
		o.spawn_y = int(e["y"]) + C.ARENA_WALL_SIZE.y / 2
		o.x = o.spawn_x
		o.y = o.spawn_y
		out.append(o)
	inert.assign(keep)
	return out


func gone_is_static() -> bool:
	return true


func step(level: Node) -> void:
	var lv := level as Level
	enabled = _wanted(lv)
	for p: Player in lv.players:
		if enabled:
			SolidObject.solid_always(self, p, width_pixels + C.PLATFORM_SOLID_EXTRA_W,
				C.ARENA_WALL_SIZE.y / 2, C.ARENA_WALL_SIZE.y / 2 + C.PLATFORM_SOLID_EXTRA_D3)
		elif is_pushing(p):
			set_pushing(p, false)
			p.pushing = false


func visible_parts() -> Array:
	return [{"key": get_instance_id(), "id": id, "x": x - C.ARENA_WALL_SIZE.x / 2,
		"y": y - C.ARENA_WALL_SIZE.y / 2, "shown": false}]


func reset_spawn() -> void:
	super.reset_spawn()
	enabled = false


func _wanted(level: Level) -> bool:
	for boss: BossActor in level.bosses:
		if boss.get_script() == EGGMAN:
			return boss.hits_left < C.PP_PEND_PHASE_2_HITS and not boss.is_defeated()
	return false
