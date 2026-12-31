extends ZoneObject
## Pinchos oscilantes de Peak Panic (solo acto 1): spikerup, spikerdown y
## spikerup 2 (eventos #53 y #61-#64 de docs/eventos/peak-panic-objetos.md).
##
## - #53: A = Y del layout (hotspot) de cada objeto. B empieza en 0.
## - #61: cada tick B = (B + paso) mod 360; Y = A +- Cos(B) * 48. spikerdown
##   va en oposición y spikerup 2 avanza de 2 en 2. El ciclo corre siempre,
##   cargado o no, para mantener la fase al entrar en cámara.
## - #62-#64: Player overlaps pinchos y Player_Others A == 0 (no Super) ->
##   daño (PlayerHealth.touch_chk_hurt2). No se destruyen.
##   El #64 repite spikerup; aquí se aplica a spikerdown (defecto 5 de
##   docs/eventos/peak-panic.md).

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []

const HAZARD_TYPES := [
	"oscillating_spikes_up",
	"oscillating_spikes_down",
	"oscillating_spikes_up_fast",
]

## +1 = spikerup / spikerup 2, -1 = spikerdown.
var phase_sign := 1
## 1 = normal, 2 = spikerup 2.
var angle_step := C.OSCILLATING_SPIKES_STEP
## AltVal B de Fusion en grados enteros [0, 359].
var angle_deg := 0


## Crea los objetos de este tipo que haya en `inert` y los quita de la lista.
static func claim(inert: Array, params: Dictionary) -> Array:
	var out: Array = []
	var consumed: Array = []
	for entry: Dictionary in inert:
		if str(entry.get("kind", "")) != "hazard":
			continue
		var entry_id := int(entry["id"])
		var entry_params: Dictionary = params.get(entry_id, {})
		var hazard_type := str(entry_params.get("hazard_type", ""))
		if not hazard_type in HAZARD_TYPES:
			continue
		var s: ZoneObject = new()
		s.id = entry_id
		s.object_name = str(entry["object"])
		s.kind = "hazard"
		s.x = int(entry["x"])
		s.y = int(entry["y"])
		s.spawn_x = s.x
		s.spawn_y = s.y
		s.phase_sign = -1 if hazard_type == "oscillating_spikes_down" else 1
		s.angle_step = C.OSCILLATING_SPIKES_STEP_FAST \
			if hazard_type == "oscillating_spikes_up_fast" else C.OSCILLATING_SPIKES_STEP
		s.angle_deg = 0
		s.width_pixels = C.OSCILLATING_SPIKES_IMAGE_WIDTH
		out.append(s)
		consumed.append(entry)
	for entry: Dictionary in consumed:
		inert.erase(entry)
	return out


## Desplazamiento de #61: signo * Cos(deg) * 48, en píxeles enteros.
static func cos_offset(deg: int, sign: int) -> int:
	return roundi(sign * cos(deg_to_rad(float(deg))) * C.OSCILLATING_SPIKES_AMPLITUDE)


func reset_spawn() -> void:
	super.reset_spawn()
	angle_deg = 0
	active = true


func gone_is_static() -> bool:
	return true


## El ciclo de ángulo corre siempre (como #61 en Fusion) para no perder la fase
## cuando el objeto sale y vuelve a entrar en cámara.
func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	var out := out_of_range(spawn_x, camera_x, view_width)
	if loaded and out:
		loaded = false
		_standing.clear()
		_pushing.clear()
	elif not loaded and not out:
		loaded = true


func step(level: Node) -> void:
	if not active:
		return
	angle_deg = (angle_deg + angle_step) % C.OSCILLATING_SPIKES_ANGLE_MOD
	y = spawn_y + cos_offset(angle_deg, phase_sign)
	if not loaded:
		return
	var spike_box := Rect2i(
		x - C.OSCILLATING_SPIKES_HOTSPOT_X,
		y - C.OSCILLATING_SPIKES_HOTSPOT_Y,
		C.OSCILLATING_SPIKES_IMAGE_WIDTH,
		C.OSCILLATING_SPIKES_IMAGE_HEIGHT
	)
	var center_x := x + C.OSCILLATING_SPIKES_CENTER_OFFSET_X
	for p: Player in level.players:
		if BossCombat.is_super(p):
			continue
		if LevelTriggers.player_box(p).intersects(spike_box):
			PlayerHealth.touch_chk_hurt2(p, center_x, level as Level)
