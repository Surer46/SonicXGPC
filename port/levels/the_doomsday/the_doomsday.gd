extends Node2D
## Escena de The Doomsday (A93): vuelo suave, escenario, HUD, controles
## táctiles y tarjeta de presentación sin número de acto.
##
## Monta la simulación (FlightLevel + FlightPlayer) y el dibujo (FlightBackdrop,
## FlightPlayerView, LevelHud y TouchControls) sin mezclar capas.

signal next_scene_requested(scene_path: String)

const SCENE_PATH := "res://levels/the_doomsday/the_doomsday.tscn"
const DEATH_EGG_FALL_SCENE := "res://levels/the_doomsday/death_egg_fall.tscn"
const SCENE_JSON := "res://assets/doomsday/escena.json"

## Identificadores de objetos en escena.json propios de The Doomsday.
const OBJ_SKY := 766
const OBJ_STAR_MID := 791
const OBJ_STAR_SLOW := 738
const OBJ_STAR_FAST := 752
const OBJ_SEA_0 := 754
const OBJ_SEA_1 := 771
const OBJ_SEA_2 := 790
const OBJ_SEA_3 := 734
const OBJ_SEA_4 := 750
const OBJ_DEATH_EGG := 735
const OBJ_EXPLOSION := 759
const OBJ_SONIC := 768
const OBJ_SONIC_DEATH := 727
const OBJ_ASTEROID_SMALL := 786
const OBJ_ASTEROID_MEDIUM := 767
const OBJ_ASTEROID_LARGE := 751
const OBJ_DEBRIS_A := 788
const OBJ_DEBRIS_B := 792
const OBJ_RING := 789
const OBJ_RING_SPARKLE := 761
const OBJ_LOST_RING := 736
const OBJ_BOSS := 728
const OBJ_ROCKET := 749
const OBJ_ROCKET_SMOKE := 743
const OBJ_ROCKET_EXPLOSION := 765
const OBJ_LASER := 762
const OBJ_BOSS_PIECE_A := 742
const OBJ_BOSS_PIECE_B := 757
const OBJ_BOSS_PIECE_C := 774
const OBJ_BOSS_PIECE_D := 794
const OBJ_MASTER_EMERALD := 740
const OBJ_LIVES_HUD := 777
const LIVES_HUD_SUPER_ANIM := 3

const DEATH_EGG_RIGHT_MARGIN := 70
const DEATH_EGG_START_Y := 34.0
## Música de The Doomsday (F7 #65, docs/eventos/sonido.md sección 2).
const MUSIC_TRACK := "Doomsday (2007)"
const MUSIC_VOLUME := 64

var auto_change_scene: bool = true
var level: FlightLevel = null
var player: FlightPlayer = null
var backdrop: FlightBackdrop = null
var hazards_view: FlightHazardsView = null
var boss_view: FlightBossView = null
var player_view: FlightPlayerView = null
var hud: LevelHud = null
var touch_controls: TouchControls = null
var act_card: ActCard = null
## A174: audio del nivel, para avisarle que la tarjeta es una presentación.
var _level_audio: LevelAudio = null
## A167: solo la escena que se juega sola sigue a la ventana.
var _follows_window := false


## A167: nueva vista a mitad de nivel. Entre ticks: se llama desde _process().
func resize_view(view: Vector2i) -> void:
	level.resize(view)
	if backdrop != null:
		backdrop.set_view_size(view)
	if hazards_view != null:
		hazards_view.set_view_size(view)
	if boss_view != null:
		boss_view.view_size = view
	if touch_controls != null:
		touch_controls.view_size = view
	if hud != null:
		hud.sync_touch_layout()


func _process(_delta: float) -> void:
	if not _follows_window:
		return
	var view := ScreenMode.follow_window(get_window(), level.view_size)
	if view != Vector2i.ZERO:
		resize_view(view)


static func boss_view_config() -> Dictionary:
	return {
		"boss_handle": OBJ_BOSS,
		"rocket_handle": OBJ_ROCKET,
		"smoke_handle": OBJ_ROCKET_SMOKE,
		"explosion_handle": OBJ_ROCKET_EXPLOSION,
		"laser_handle": OBJ_LASER,
		"debris_handles": [
			OBJ_BOSS_PIECE_A,
			OBJ_BOSS_PIECE_B,
			OBJ_BOSS_PIECE_C,
			OBJ_BOSS_PIECE_D,
			OBJ_BOSS_PIECE_D,
		],
		"emerald_handle": OBJ_MASTER_EMERALD,
	}


static func hazards_view_config() -> Dictionary:
	return {
		"asteroid_handles": {
			FlightHazards.AsteroidSize.SMALL: OBJ_ASTEROID_SMALL,
			FlightHazards.AsteroidSize.MEDIUM: OBJ_ASTEROID_MEDIUM,
			FlightHazards.AsteroidSize.LARGE: OBJ_ASTEROID_LARGE,
		},
		"debris_handles": [OBJ_DEBRIS_A, OBJ_DEBRIS_B],
		"ring_handle": OBJ_RING,
		"sparkle_handle": OBJ_RING_SPARKLE,
		"lost_ring_handle": OBJ_LOST_RING,
	}


static func backdrop_config() -> Dictionary:
	return {
		"sky_handle": OBJ_SKY,
		"star_specs": [
			{"handle": OBJ_STAR_MID, "speed_bias": 0.0},
			{"handle": OBJ_STAR_SLOW, "speed_bias": -5.0},
			{"handle": OBJ_STAR_FAST, "speed_bias": 5.0},
		],
		# Velocidades del mar (px/tick): 0, 1.25, 2.5, 3.75 y 5 (ESTIMADO).
		"sea_specs": [
			{"handle": OBJ_SEA_0, "speed": 0.0, "src_x": 0, "src_y": 0, "width": 320, "height": 18, "dest_y": 179},
			{"handle": OBJ_SEA_1, "speed": 1.25, "src_x": 3, "src_y": 22, "width": 320, "height": 5, "dest_y": 197},
			{"handle": OBJ_SEA_2, "speed": 2.5, "src_x": 3, "src_y": 27, "width": 320, "height": 8, "dest_y": 202},
			{"handle": OBJ_SEA_3, "speed": 3.75, "src_x": 3, "src_y": 35, "width": 320, "height": 14, "dest_y": 210},
			{"handle": OBJ_SEA_4, "speed": 5.0, "src_x": 3, "src_y": 49, "width": 320, "height": 16, "dest_y": 224},
		],
		"falling_handle": OBJ_DEATH_EGG,
		"falling_right_margin": DEATH_EGG_RIGHT_MARGIN,
		"falling_start_y": DEATH_EGG_START_Y,
		# Trayectoria del Death Egg, decodificada de pinball.mvx (A122): velocidad
		# 1, deceleración 0, gravedad 0, máscara de dirección 0x200000 = dirección
		# 21 de 32 (0 derecha, 8 arriba, 16 izquierda, 24 abajo: abajo a la
		# izquierda) y arranque 1. La escala 1/10 se deduce de que toca el planeta
		# a los 30 s: de (392, 34) a (292, 184), con el planeta en y = 185.
		"falling_dir_32": 21,
		"falling_speed": 0.1,
		"explosion_handle": OBJ_EXPLOSION,
		# El temporizador pasa los 30 s (#323): a partir de ese tick, si el Death
		# Egg ya tocó el planeta, empiezan las explosiones.
		"explosion_start_ticks": 30 * 60,
		"explosion_interval_ticks": 6,
		"explosion_spread_x": 20,
		"explosion_spread_y": 20,
		# Opacidad de las explosiones: acción 39 del .mfa (coeficiente 100/255) ->
		# alfa ≈ 155/255.
		"explosion_alpha": 155.0 / 255.0,
	}


func _ready() -> void:
	var first := level == null
	setup()
	if first and level != null:
		LevelSession.attach(self)
		LevelPause.attach(self)
		ScreenMode.apply(get_window(), level.view_size)
		_follows_window = true
		act_card = TheDoomsdayActCard.start(self, level)
		if is_instance_valid(_level_audio):
			_level_audio.set_presentation(act_card != null)
		if act_card != null and touch_controls != null:
			touch_controls.suppressed = true
			act_card.finished.connect(func() -> void:
				if is_instance_valid(_level_audio):
					_level_audio.set_presentation(false)
				if is_instance_valid(touch_controls):
					touch_controls.suppressed = false
				if is_instance_valid(hud):
					hud.sync_touch_layout())


## Arma la escena. Idempotente: si ya está armada no hace nada y devuelve true.
func setup(p_screen := Vector2i.ZERO, p_decor := true, p_input: InputSource = null) -> bool:
	if level != null:
		return level.loaded
	var view := p_screen if p_screen != Vector2i.ZERO \
			else ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
	level = FlightLevel.new()
	level.name = "FlightLevel"
	add_child(level)
	if not level.setup(view):
		return false
	player = level.add_player(p_input if p_input != null else HumanInput.new())
	level.victory_finished.connect(_on_victory_finished)

	if p_decor:
		var assets := FlightSceneAssets.load_from_json(SCENE_JSON)
		backdrop = FlightBackdrop.new()
		backdrop.name = "Backdrop"
		add_child(backdrop)
		if not backdrop.setup(assets, backdrop_config(), view):
			push_warning("the_doomsday: no se pudo construir el fondo (%s)" % SCENE_JSON)

		hazards_view = FlightHazardsView.new()
		hazards_view.name = "HazardsView"
		add_child(hazards_view)
		if not hazards_view.setup(assets, level, player, hazards_view_config()):
			push_warning("the_doomsday: no se pudo construir la vista de peligros")

		boss_view = FlightBossView.new()
		boss_view.name = "BossView"
		add_child(boss_view)
		if not boss_view.setup(assets, level, boss_view_config()):
			push_warning("the_doomsday: no se pudo construir la vista del jefe")

		player_view = FlightPlayerView.new()
		player_view.name = "PlayerView"
		add_child(player_view)
		if not player_view.setup(assets, player, OBJ_SONIC, OBJ_SONIC_DEATH, FlightSparklesView.DEFAULT_SPARKLE_HANDLE, DeathEggFallSim.ESCENA_JSON_PATH):
			push_warning("the_doomsday: no se pudo construir la vista del jugador")

		hud = LevelHud.new()
		hud.name = "Hud"
		add_child(hud)
		if not hud.setup(level, player):
			push_warning("the_doomsday: no se pudo construir el HUD")
		else:
			_apply_super_hud_icon(assets)
			UserSettings.subscribe(self, _sync_hud_icon_material)

		touch_controls = TouchControls.new()
		touch_controls.name = "TouchControls"
		add_child(touch_controls)
		touch_controls.setup(view)
		touch_controls.visibility_changed.connect(hud.sync_touch_layout)

		var level_audio := LevelAudio.new()
		add_child(level_audio)
		level_audio.attach_flight(level, null, MUSIC_TRACK, MUSIC_VOLUME)
		_level_audio = level_audio

		level.ticked.connect(_after_level_tick)
	return player != null


func _on_victory_finished() -> void:
	var next_path := DEATH_EGG_FALL_SCENE
	next_scene_requested.emit(next_path)
	if auto_change_scene and next_path != "" and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(next_path)


func _after_level_tick(_tick_count: int) -> void:
	if backdrop != null:
		backdrop.tick()
	if hazards_view != null:
		hazards_view.tick()
	if boss_view != null:
		boss_view.tick()
	if player_view != null:
		player_view.tick()
	if hud != null:
		_sync_hud_icon_material()
		hud.tick()


func _apply_super_hud_icon(assets: FlightSceneAssets) -> void:
	if hud == null or assets == null:
		return
	var anim := assets.object_animation(OBJ_LIVES_HUD, LIVES_HUD_SUPER_ANIM, 0)
	var frames: Array = anim.get("frames", [])
	if frames.is_empty():
		push_warning("the_doomsday: sin imagen para LIVESHUD 2 anim %d" % LIVES_HUD_SUPER_ANIM)
		return
	var image_id := int(frames[0])
	var tex := assets.load_image_texture(image_id)
	if tex == null:
		push_warning("the_doomsday: no se pudo cargar el icono de vidas (%d)" % image_id)
		return
	hud.set_icon_override(tex, assets.image_hotspot(image_id), _hud_icon_material())


func _hud_icon_material() -> Material:
	if not HyperPalette.is_hyper() or player_view == null or player_view.sprite == null:
		return null
	return player_view.sprite.material


func _sync_hud_icon_material() -> void:
	if hud == null:
		return
	hud.set_icon_material(_hud_icon_material())
