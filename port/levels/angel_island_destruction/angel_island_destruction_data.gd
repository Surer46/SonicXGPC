class_name AngelIslandDestructionData
extends RefCounted
## Constantes y metadatos de animaciones para The Destruction of Angel Island (A228).
##
## No carga texturas ni dibuja: solo lee estructura de animaciones de escena.json
## y define los handles, Z-orders y ritmos de la demo de 2007 y del Tornado.

const DEMO_ESCENA_JSON := "res://assets/angel_island_destruction/demo/escena.json"
const COMPLETE_ESCENA_JSON := "res://assets/angel_island_destruction/completa/escena.json"

const FRAME_WIDTH := 320.0
const FRAME_HEIGHT := 240.0
const SKY_COLOR := Color8(27, 62, 217)

# Handles de objetos de la demo (frame 10 "Untitled").
const HANDLE_DEATH_EGG_2 := 848
const HANDLE_CLOUD_3 := 850
const HANDLE_CLOUD_1 := 851
const HANDLE_CLOUD_2 := 852
const HANDLE_STREEK := 853
const HANDLE_TRIGGER_AO2 := 855
const HANDLE_GLOW_AO3 := 856
const HANDLE_FLASH_AO4 := 857
const HANDLE_BAR_AO5 := 858
const HANDLE_FRAGMENT_AO6 := 859
const HANDLE_BOSS_EXPLOSION := 860
const HANDLE_SMOKE_AO19 := 861
const HANDLE_CLOUD_5 := 862
const HANDLE_VEIL_AO8 := 865
const HANDLE_DEB1 := 866
const HANDLE_DEB4 := 867
const HANDLE_DEB5 := 868
const HANDLE_DEB3 := 869
const HANDLE_DEB2 := 870

# Handles de objetos de la completa usados aquí (Tornado y su explosión).
const HANDLE_TORNADO := 5480
const HANDLE_TORNADO_EXPLOSION := 5468

# Orden de dibujo (de atrás hacia delante).
const Z_CLOUD_5 := -40
const Z_CLOUD_3 := -30
const Z_CLOUD_2 := -20
const Z_CLOUD_1 := -10
const Z_DEATH_EGG := 10
const Z_STREEK := 15
const Z_FRAGMENT := 20
const Z_SMOKE := 22
const Z_BOSS_EXPLOSION := 25
const Z_DEB1 := 40
const Z_DEB4 := 41
# El Tornado sale de detrás de la isla del centro («deb5») y cruza por delante
# de «deb1» y «deb4»; a «deb3» y «deb2», más abajo, no llega a tocarlas.
const Z_TORNADO := 42
const Z_TORNADO_EXPLOSION := 43
const Z_DEB5 := 44
const Z_DEB3 := 45
const Z_DEB2 := 46
const Z_GLOW_AO3 := 60
const Z_FLASH_AO4 := 70
const Z_BAR_AO5 := 80
# En la lista de instancias de la demo el velo va detrás del Death Egg y de las
# islas y delante de las nubes y de su perspectiva.
const Z_VEIL_AO8 := 5

# Velocidad de cada tira de nubes en px/tick: el evento #2 fija el movimiento
# de «1», «3» y «5» a 30/20/10 (v / 8), medido igual en el vídeo. «2» no sale en
# el evento y queda oculta tras «1».
const CLOUD_1_SPEED := 30.0 / 8.0
const CLOUD_2_SPEED := 1.0
const CLOUD_3_SPEED := 20.0 / 8.0
const CLOUD_5_SPEED := 10.0 / 8.0

# Coordenadas iniciales exactas del demo/escena.json corregido.
const DEATH_EGG_START := Vector2(71.0, 55.0)
const DEATH_EGG_HALF := 47.0
# «Active object 2»: su imagen 2493 no está exportada y se toma maciza; con la
# máscara del Death Egg da el choque en el paso 66 (t = 792), como el vídeo.
const TRIGGER_AO2_RECT := Rect2i(172, 155, 32, 32)
const DEMO_IMAGE_PATH := "res://assets/angel_island_destruction/demo/images/%d.png"

# Periodos en ticks a 60 Hz (ms * 60 / 1000).
const DEATH_EGG_MOVE_EVERY := 12       # 200 ms: (+1, +1)
const STREEK_EVERY := 48               # 800 ms
const FRAGMENT_EVERY := 9              # 150 ms
const FRAGMENT_GRAVITY_EVERY := 12     # 200 ms
const BOSS_EXPLOSION_EVERY := 4        # 70 ms
const FRAGMENT_LIFE_TICKS := 30
const SMOKE_LIFE_TICKS := 70
const STREEK_OFFSET_RANGE := 33
const CLOUD_TILE_HALF_WIDTH := 320.0
const GLOW_TO_BAR_TICKS := 101         # B > 100 && B < 120
const ISLAND_CYCLE_TICKS := 90

# Constantes de mezcla de la demo (MMF2 BLEND / OR).
const ALPHA_VEIL := (128.0 - 30.0) / 128.0
const ALPHA_BOSS_EXP := 1.0
const ALPHA_NORMAL := 1.0

# Constantes del Tornado (completa #5, #10, #11, #25-#26).
# Sale en t = 150 (adelantado respecto a los 300 de la completa) para quedar
# fuera incluso en vistas de 576 px antes del resplandor (t = 792).
const TORNADO_START := Vector2(207.0, 148.0)
const TORNADO_DEPART_TICK := 150
const TORNADO_LEG1_DIST := 44.0
## La misma en los dos tramos: el original salía a 1.0 y frenaba tras la explosión.
const TORNADO_SPEED := 0.625
const TORNADO_LEG2_VEC := Vector2(194.0, 32.0)
const TORNADO_EXP_OFFSET := Vector2(0.0, 4.0)
const TORNADO_EXP_SCALE := 0.2
const DEFAULT_EXIT_MARGIN := 20.0
const MAX_VIEW_WIDTH := 576.0
const DEFAULT_SEED := 2007

var _demo_anims: Dictionary = {}
var _complete_anims: Dictionary = {}


func load() -> void:
	_demo_anims = read_object_anims(DEMO_ESCENA_JSON)
	_complete_anims = read_object_anims(COMPLETE_ESCENA_JSON)


static func read_object_anims(json_path: String) -> Dictionary:
	var out: Dictionary = {}
	var parsed: Variant = LevelDataCache.get_json(json_path)
	if typeof(parsed) != TYPE_DICTIONARY:
		return out
	var objs: Dictionary = (parsed as Dictionary).get("objetos", {})
	for key_var in objs.keys():
		var h := int(str(key_var))
		var obj_dict: Dictionary = objs[key_var]
		out[h] = obj_dict.get("animaciones", [])
	return out


## Ticks que dura el sonido del destello final: la escena no sale antes.
static func final_sound_ticks() -> int:
	var id := AudioCatalog.find_id(SampleNames.AID_FINAL_FLASH)
	return ceili(AudioCatalog.duration_seconds(id) * 60.0)


## Choque por píxeles del Death Egg (cuadro `image`, centrado en `center`) con
## «Active object 2».
static func touches_trigger(image: int, center: Vector2) -> bool:
	var origin := Vector2i(center - Vector2(DEATH_EGG_HALF, DEATH_EGG_HALF))
	var side := int(DEATH_EGG_HALF) * 2 + 1
	var overlap := Rect2i(origin, Vector2i(side, side)).intersection(TRIGGER_AO2_RECT)
	if not overlap.has_area():
		return false
	var mask := LevelDataCache.get_mask_image(DEMO_IMAGE_PATH % image)
	if mask == null:
		return false
	for y in range(overlap.position.y, overlap.end.y):
		for x in range(overlap.position.x, overlap.end.x):
			if mask.get_pixel(x - origin.x, y - origin.y).a > 0.0:
				return true
	return false


func setup_anim(
	a: AngelIslandDestructionActor,
	anim_idx: int,
	dir_idx: int,
	loop_from: int,
	loops: bool
) -> void:
	a.anim_index = anim_idx
	a.anim_dir = dir_idx
	a.anim_frame = 0
	a.anim_acc = 0.0
	a.loop_from = loop_from
	a.loops = loops
	a.anim_finished = false
	var dir_data := find_anim_dir(a)
	if dir_data.is_empty():
		return
	a.anim_speed = maxf(1.0, float(dir_data.get("velocidad_max", 100)))
	var frames: Array = dir_data.get("imagenes", [])
	if not frames.is_empty():
		a.image = int(frames[0])


func anim_frames(a: AngelIslandDestructionActor) -> Array:
	var dir_data := find_anim_dir(a)
	return dir_data.get("imagenes", [])


func find_anim_dir(a: AngelIslandDestructionActor) -> Dictionary:
	var bank := _demo_anims if a.source == AngelIslandDestructionActor.SOURCE_DEMO else _complete_anims
	var anims: Array = bank.get(a.handle, [])
	for anim_var in anims:
		var anim: Dictionary = anim_var
		if int(anim.get("indice", -1)) != a.anim_index:
			continue
		var dirs: Array = anim.get("direcciones", [])
		for dir_var in dirs:
			var d: Dictionary = dir_var
			if int(d.get("direccion", -1)) == a.anim_dir:
				return d
		if not dirs.is_empty():
			return dirs[0]
	return {}


## Avanza la animación del actor en un tick. Devuelve true si debe eliminarse.
func step_actor_anim(a: AngelIslandDestructionActor) -> bool:
	if a.is_cloud or a.anim_finished:
		return false
	var frames := anim_frames(a)
	if frames.size() <= 1:
		if a.destroy_on_anim_end:
			a.anim_finished = true
			return true
		return false
	a.anim_acc += a.anim_speed / 100.0
	while a.anim_acc >= 1.0:
		a.anim_acc -= 1.0
		a.anim_frame += 1
		if a.anim_frame >= frames.size():
			if a.loops:
				a.anim_frame = clampi(a.loop_from, 0, frames.size() - 1)
			else:
				a.anim_frame = frames.size() - 1
				a.anim_finished = true
				break
	a.image = int(frames[a.anim_frame])
	return a.anim_finished and a.destroy_on_anim_end
