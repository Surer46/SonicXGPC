class_name CosmicLevelData
extends RefCounted
## Lo que Cosmic Engine recibe una sola vez del nivel y del mapa: las piezas de
## rampa (CorkscrewRamp) y los cambiadores de capa propios del mapa. Lo guarda el
## terreno nativo, con una clave para saber si sigue al día.

## Orden de cosmic::estado::TipoRampa.
const RAMP_KINDS: Array[String] = ["corkscrew_collision", "speed_ramp", "speed_ramp_mirror", "speed_ramp_long"]


## El nivel cuyas piezas consulta p (Level.find_ramp_entry). null: sin consulta o
## con una propia, que la atiende el GDScript.
static func ramp_level(p: Player) -> Level:
	if not p.ramp_query.is_valid() or p.ramp_query.get_method() != &"find_ramp_entry":
		return null
	return p.ramp_query.get_object() as Level


## El índice de la pieza en la que va p: -1 ninguna, -2 una que level no tiene.
static func ramp_index(p: Player, level: Level) -> int:
	if p.ramp == null:
		return -1
	var at := level.ramps.find(p.ramp) if level != null else -1
	return at if at >= 0 else -2


static func load_ramps(terrain: RefCounted, level: Level) -> void:
	var ramps := level.ramps
	var key: int = 0 if ramps.is_empty() else ramps[0].get_instance_id() ^ ramps.size()
	if terrain.rampas_clave() == key:
		return
	var data := PackedInt32Array()
	for r: CorkscrewRamp in ramps:
		data.append(RAMP_KINDS.find(r.behavior))
		data.append(ramps.find(r.prev) if r.prev != null else -1)
		data.append(ramps.find(r.next) if r.next != null else -1)
		data.append(r.xs.size())
		data.append_array(r.xs)
		data.append_array(r.ys)
		data.append_array(r.cum)
		data.append_array(r.angles)
	terrain.pon_rampas(key, data)


## El "estaba dentro" de cada cambiador del mapa, con los cambiadores ya en el
## terreno. Vacío si p no los usa.
static func switchers(p: Player, terrain: RefCounted) -> PackedByteArray:
	var map := p.collision_map
	var count := map.switcher_count()
	if not p.use_map_switchers or count == 0:
		return PackedByteArray()
	if p._switcher_inside.size() != count:
		p._switcher_inside.resize(count)
		p._switcher_inside.fill(0)
	if terrain.cambiadores_clave() != count:
		var data := PackedInt32Array()
		for i in count:
			var r := map.switcher_rects[i]
			data.append_array(PackedInt32Array(
					[r.position.x, r.position.y, r.size.x, r.size.y, map.switcher_kinds[i]]))
		terrain.pon_cambiadores(count, data)
	return p._switcher_inside
