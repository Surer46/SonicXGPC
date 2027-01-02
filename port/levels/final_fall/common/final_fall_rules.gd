class_name FinalFallRules
extends ZoneRules
## Reglas de simulación de Final Fall (Actos 1 y 2, frames 9 y 10 del .mfa).
##
## Reúne las constantes y condiciones específicas de la zona que antes vivían
## en Level, LevelTriggers, GiantRing y physics_constants.gd (A65).
## Los estados de `background` viven en final_fall_background.gd (los comparte
## con el perfil de fondo) y al cargarse este archivo se registra el perfil de
## parallax de la zona en LevelParallax (A229).

## Carpeta de datos de la zona y los archivos de cada acto dentro de ella.
const ASSETS_DIR := "res://assets/final_fall"
const ACT_1_LAYOUT_FILE := "layout/act1.json"
const ACT_1_COLLISION_FILE := "collision/act1.json"
const ACT_2_LAYOUT_FILE := "layout/act2.json"
const ACT_2_COLLISION_FILE := "collision/act2.json"

## Punto de inicio de Final Fall acto 1 (frame 9), en píxeles.
const ACT_1_START := Vector2i(381, -915)
## Punto de inicio de Final Fall acto 2 (frame 10), en píxeles. La X es la del
## "player_start" de act2.json: marcador Player_StartingPointSonic + 16 (F10 G32
## #244 Sonic y #245 Tails). La Y del original es 838, pero en el port (radio
## vertical 19) ahí el jugador queda hundido en el suelo: se usa la Y de reposo
## sobre ese mismo suelo. Ver docs/DECISIONES.md, A20.
const ACT_2_START := Vector2i(587, 821)
## Inicio de Knuckles (F9 G35 #320 y F10 G32 #246: Player_StartingPointKnuckles
## + 16, mirando a la izquierda; "player_start" de los layouts). La X es la del
## original; la Y es la de reposo en el port sobre ese suelo (original: 3059 y
## 837), como con ACT_2_START.
const ACT_1_START_KNUCKLES := Vector2i(1451, 3042)
const ACT_2_START_KNUCKLES := Vector2i(609, 819)
## Quién se enfrenta a Fang en el Acto 1 (decisión de Zuy, 2026-12-08).
const FANG_CHARACTERS: Array[int] = [C.CHARACTER_KNUCKLES]

## Estado del contador `background` de Fusion (A17 parallax).
## Frame 9 (G225 #2203, #2211-#2213, #2331): outside = 0, inside / inside 2 = 1.
## Frame 10 (G222 #2186-#2189): outside 2 = 0, outside = 1, inside / inside 2 = 2.
const BG := preload("res://levels/final_fall/common/final_fall_background.gd")
const PARALLAX := preload("res://levels/final_fall/common/final_fall_parallax.gd")
## Al cargarse el script, LevelParallax conoce el perfil de los dos actos.
static var _parallax_registered := PARALLAX.register()
const BG_STATE_FF1_OUTSIDE := BG.FF1_OUTSIDE
const BG_STATE_FF1_INSIDE := BG.FF1_INSIDE
const BG_STATE_FF2_OUTSIDE_2 := BG.FF2_OUTSIDE_2
const BG_STATE_FF2_OUTSIDE := BG.FF2_OUTSIDE
const BG_STATE_FF2_INSIDE := BG.FF2_INSIDE

## Frame 9 G225 #2203: al iniciar el frame, si Player_MovementValues.Y > 2814
## (ruta inicial de Knuckles), background = 1.
const BG_FF1_START_INSIDE_Y := 2814
## Frame 10 G222 #2190: con Player_MovementValues.X > 1500, background = 1.
const BG_FF2_CHECKPOINT_X := 1500
## Timer < 500 ms (code=-2, ms) = primeros 30 ticks a 60 Hz desde la carga o el
## respawn; F10 G222 #2190.
const BG_FF2_CHECKPOINT_TICKS := 30

const C = preload("res://engine/physics_constants.gd")

## Secret Sensor (frame 9 G219 #2131; frame 10 G215 #2058): muestras de audio
## emitidas al descubrir el secreto de zona por primera vez (zonesecret 0 -> 1).
const TRIGGER_SECRET_SOUND_FF1 := "54"
const TRIGGER_SECRET_SOUND_FF2 := "Secret!"

## Trampolín rojo de la copa del árbol, al principio del Acto 1: el original lo
## pone por delante de las hojas (Zuy, A344).
const ACT_1_TREE_SPRING := 202

## Arietes con pinchos de Final Fall 2 alejados de su pared en el .mfa (A615):
## id -> desplazamiento en X hacia la pared sin cambiar recorrido ni tiempos.
## id 9 (Active 67): pared a 15 px (lo normal es 2..9) -> 7 px a la izquierda.
## ids 17, 231 y 331 (Active 69) tienen 11 px pero ya quedan 5 px dentro de la
## pared sólida al salir del todo; se conservan en su sitio.
const ACT_2_SPIKED_RAM_OFFSETS := {
	9: -7,
}

## Música del acto (docs/eventos/sonido.md, sección 2; F9 #1826, F10 #1740/#1745/#2160).
const MUSIC_ACT_1 := "Final Fall Act 1"
const MUSIC_ACT_1_VOLUME := 80
const MUSIC_ACT_2 := "Final Fall Zone (2007)"
const MUSIC_ACT_2_VOLUME := 64
const MUSIC_ACT_2_TRANSITION := "Music transition"
const MUSIC_ACT_2_TRANSITION_VOLUME := 64


class _Act1 extends ZoneRules:
	## Personajes del nivel con los que se crea Fang (FANG_CHARACTERS).
	var fang_characters: Array[int] = []

	func _init() -> void:
		fang_characters.assign(FANG_CHARACTERS)
		act = 1
		assets_dir = ASSETS_DIR
		layout_file = ACT_1_LAYOUT_FILE
		collision_file = ACT_1_COLLISION_FILE
		start_position = ACT_1_START
		character_starts = {C.CHARACTER_KNUCKLES: {
			"position": ACT_1_START_KNUCKLES, "facing_left": true}}
		# Rueda de agarres: bloque de las ruinas en el interior (F9 #2207 / #2208).
		wheel_block_inside_from = BG_STATE_FF1_INSIDE
		# Frame 9 G225: #2211 outside -> #2212 inside -> #2213 inside 2.
		bg_order.assign(["bg_outside", "bg_inside", "bg_inside_2"])
		bg_states = {
			"bg_outside": BG_STATE_FF1_OUTSIDE,
			"bg_inside": BG_STATE_FF1_INSIDE,
			"bg_inside_2": BG_STATE_FF1_INSIDE,
		}
		secret_sound = TRIGGER_SECRET_SOUND_FF1
		music_track = MUSIC_ACT_1
		music_volume = MUSIC_ACT_1_VOLUME
		trigger_types = FangBoss.TRIGGER_TYPES
		behind_scenery = [ACT_1_TREE_SPRING]

	## Fang a mitad del acto (solo fang_characters) y Eggman al final. El cuerpo
	## de Fang y sus plantillas salen de `inert` con cualquier personaje; la
	## entrada de Eggman se queda (sin sprite fijo, como en el original).
	func create_bosses(inert: Array, params: Dictionary,
			character := C.CHARACTER_SONIC) -> Array:
		var fang: FangBoss = null
		var eggman: EggmanBoss = null
		var keep: Array = []
		for e: Dictionary in inert:
			var p: Dictionary = params.get(int(e["id"]), {})
			var enemy := str(p.get("enemy_type", ""))
			if enemy == FangBoss.ENEMY_TYPE:
				if fang == null and character in fang_characters:
					var alt: Dictionary = p.get("alterable_values", {})
					fang = FangBoss.create(int(e["id"]), str(e["object"]), int(e["x"]), int(e["y"]),
						int(alt.get("2", C.FANG_HITS)))
				continue
			if enemy == FangBoss.ESCAPE_TYPE \
					or str(p.get("hazard_type", "")) == FangBoss.PROJECTILE_TYPE:
				continue
			keep.append(e)
			if enemy == C.EGGMAN_ENEMY_TYPE and eggman == null:
				eggman = EggmanBoss.create(int(e["id"]), str(e["object"]), int(e["x"]), int(e["y"]))
		inert.assign(keep)
		return [fang, eggman].filter(func(b: BossActor) -> bool: return b != null)

	func create_arena_platform(id: int, object_name: String, cx: int, cy: int) -> LevelObject:
		return BossPlatform.create(id, object_name, cx, cy)

	func initial_bg_for(p: Player) -> int:
		# Frame 9 G225 #2203: Start of frame, si Player_MovementValues.Y > 2814 -> background = 1.
		if p.pixel_y() > BG_FF1_START_INSIDE_Y:
			return BG_STATE_FF1_INSIDE
		return -1


class _Act2 extends ZoneRules:
	func _init() -> void:
		act = 2
		assets_dir = ASSETS_DIR
		layout_file = ACT_2_LAYOUT_FILE
		collision_file = ACT_2_COLLISION_FILE
		start_position = ACT_2_START
		character_starts = {C.CHARACTER_KNUCKLES: {
			"position": ACT_2_START_KNUCKLES, "facing_left": true}}
		# Rueda de agarres: los estados 0 y 1 son exteriores, bloque dorado (A190).
		wheel_block_inside_from = BG_STATE_FF2_INSIDE
		# Frame 10 G222: #2186 outside -> #2187 inside -> #2188 outside 2 -> #2189 inside 2.
		bg_order.assign(["bg_outside", "bg_inside", "bg_outside_2", "bg_inside_2"])
		bg_states = {
			"bg_outside_2": BG_STATE_FF2_OUTSIDE_2,
			"bg_outside": BG_STATE_FF2_OUTSIDE,
			"bg_inside": BG_STATE_FF2_INSIDE,
			"bg_inside_2": BG_STATE_FF2_INSIDE,
		}
		secret_sound = TRIGGER_SECRET_SOUND_FF2
		music_track = MUSIC_ACT_2
		music_volume = MUSIC_ACT_2_VOLUME
		intro_music_track = MUSIC_ACT_1
		intro_music_volume = MUSIC_ACT_1_VOLUME
		intro_transition_track = MUSIC_ACT_2_TRANSITION
		intro_transition_volume = MUSIC_ACT_2_TRANSITION_VOLUME

	func apply_layout_fixes(res: ObjectLoader.Result) -> void:
		super.apply_layout_fixes(res)
		for ram: SpikedRam in res.spiked_rams:
			if ACT_2_SPIKED_RAM_OFFSETS.has(ram.id):
				ram.spawn_x += int(ACT_2_SPIKED_RAM_OFFSETS[ram.id])
				ram.x = ram.spawn_x + SpikedRam.cos_offset(ram.angle_tenths, ram.phase_sign)

	func create_bosses(inert: Array, _params: Dictionary,
			_character := C.CHARACTER_SONIC) -> Array:
		var boss: FinalFallAct2Boss = null
		var parts := {}
		var keep: Array = []
		for e: Dictionary in inert:
			var oname := str(e["object"])
			if boss == null and oname == FinalFallAct2Boss.BODY_NAME:
				boss = FinalFallAct2Boss.create(int(e["id"]), oname, int(e["x"]), int(e["y"]))
			elif oname in FinalFallAct2Boss.PART_NAMES:
				parts[oname] = int(e["id"])
			else:
				keep.append(e)
		if boss == null:
			return []
		boss.part_ids = parts
		inert.assign(keep)
		return [boss]

	func create_scenes(inert: Array) -> RefCounted:
		return FinalFallAct2Scenes.create(inert,
				UserSettings.active().doomsday_form != UserSettings.DoomsdayForm.HYPER)

	## F10 #2160: la música del Acto 1 dura hasta que termina la escena de Eggman.
	func is_intro_music_active(level: Node) -> bool:
		var scenes := _scenes_of(level)
		return scenes != null and scenes.is_intro_music_pending()

	func skips_intro_transition(level: Node) -> bool:
		var scenes := _scenes_of(level)
		return scenes != null and scenes.is_intro_skipped()

	func _scenes_of(level: Node) -> FinalFallAct2Scenes:
		var lv := level as Level
		return lv.zone_scenes as FinalFallAct2Scenes if lv != null else null

	func checkpoint_bg_for(p: Player, elapsed_ticks: int) -> int:
		# Frame 10 G222 #2190: X > 1500 y Timer < 500 ms (0..29 ticks desde carga/respawn) -> background = 1.
		if elapsed_ticks < BG_FF2_CHECKPOINT_TICKS and p.pixel_x() > BG_FF2_CHECKPOINT_X:
			return BG_STATE_FF2_OUTSIDE
		return -1


## Devuelve las reglas del acto indicado (1 o 2).
static func create(p_act: int) -> ZoneRules:
	if p_act == 2:
		return _Act2.new()
	return _Act1.new()
