class_name FlightLevel
extends Node
## Ciclo de simulación de un nivel de vuelo sin terreno (A93).
##
## No hereda de Level ni conoce el dibujo ni el nombre de la zona. Mantiene
## ticks fijos a 60 Hz, generador de azar determinista con semilla propia y
## una lista de jugadores instanciables (regla 6c). Cumple la interfaz mínima
## de vista para LevelHud (hud_view_size()).

signal ticked(tick_count: int)
signal level_restarted
signal victory_started
signal victory_finished

const DEFAULT_VIEW_SIZE := Vector2i(427, 240)

var loaded: bool = false
var view_size: Vector2i = DEFAULT_VIEW_SIZE
var tick_count: int = 0
var rng_seed: int = 1
var auto_step: bool = true
## Tarjeta de acto encima (A513): el nivel corre, pero peligros y jefe no
## cuentan ticks, así atacan y dejan entrar al jugador cuando acaba.
var presenting: bool = false
var players: Array[FlightPlayer] = []
var hazards: FlightModule = null
var boss: FlightModule = null

var victory: bool = false
var victory_fade_timer: int = 0
var victory_finished_emitted: bool = false

var _rng := RandomNumberGenerator.new()


func set_hazards(p_hazards: FlightModule) -> void:
	if hazards == p_hazards:
		return
	if hazards != null and is_instance_valid(hazards) and hazards.get_parent() == self:
		remove_child(hazards)
	hazards = p_hazards
	if hazards != null and hazards.get_parent() == null:
		add_child(hazards)


func set_boss(p_boss: FlightModule) -> void:
	if boss == p_boss:
		return
	if boss != null and is_instance_valid(boss):
		if boss.victory_triggered.is_connected(_on_boss_defeated):
			boss.victory_triggered.disconnect(_on_boss_defeated)
		if boss.get_parent() == self:
			remove_child(boss)
	boss = p_boss
	if boss != null:
		if boss.get_parent() == null:
			add_child(boss)
		boss.victory_triggered.connect(_on_boss_defeated)


func setup(p_view_size: Vector2i = DEFAULT_VIEW_SIZE, p_seed: int = 1) -> bool:
	view_size = p_view_size if p_view_size.x > 0 and p_view_size.y > 0 else DEFAULT_VIEW_SIZE
	rng_seed = p_seed
	_rng = RandomNumberGenerator.new()
	_rng.seed = rng_seed
	tick_count = 0
	victory = false
	victory_fade_timer = 0
	victory_finished_emitted = false
	if hazards != null:
		hazards.reset(self, view_size)
	if boss != null:
		boss.reset(self, view_size)
	loaded = true
	return true


## A167: la vista cambia de ancho a mitad de nivel. Cada módulo ajusta su
## posición si va anclado al borde derecho. Entre ticks.
func resize(p_view_size: Vector2i) -> void:
	if p_view_size.x <= 0 or p_view_size.y <= 0:
		return
	var old_view := view_size
	if hazards != null:
		hazards.resize(old_view, p_view_size)
	if boss != null:
		boss.resize(old_view, p_view_size)
	view_size = p_view_size


func set_spawning_enabled(enabled: bool) -> void:
	if hazards != null:
		hazards.set_spawning_enabled(enabled)


func set_boss_enabled(enabled: bool) -> void:
	if boss != null:
		boss.enabled = enabled
	for p in players:
		if is_instance_valid(p):
			p.set_entry_waits_for_boss(boss != null and boss.blocks_player_entry())


func add_player(p_input: InputSource = null) -> FlightPlayer:
	var p := FlightPlayer.new()
	p.name = "FlightPlayer%d" % (players.size() + 1)
	p.input_source = p_input
	p.entry_waits_for_boss = boss != null and boss.blocks_player_entry()
	p.reset_entry()
	add_child(p)
	players.append(p)
	return p


## Progreso del fundido a negro de victoria (0.0 .. 1.0).
func victory_fade_progress() -> float:
	if not victory or victory_fade_timer <= 0:
		return 0.0
	return clampf(
		float(victory_fade_timer) / float(maxi(1, PhysicsConstants.FLIGHT_VICTORY_FADE_TICKS)),
		0.0,
		1.0
	)


## Reinicia el nivel entero tras una derrota con vidas restantes.
func restart_level() -> void:
	victory = false
	victory_fade_timer = 0
	victory_finished_emitted = false
	if hazards != null:
		hazards.set_spawning_enabled(true)
		hazards.reset(self, view_size)
	if boss != null:
		boss.reset(self, view_size)
	for p in players:
		if is_instance_valid(p):
			p.entry_waits_for_boss = boss != null and boss.blocks_player_entry()
			p.reset_for_restart()
	level_restarted.emit()


func _on_boss_defeated(_x_px: float, _y_px: float) -> void:
	if victory:
		return
	victory = true
	victory_fade_timer = 0
	victory_finished_emitted = false
	set_spawning_enabled(false)
	for p in players:
		if is_instance_valid(p):
			p.trigger_victory()
	victory_started.emit()


## Interfaz mínima de vista para LevelHud.
func hud_view_size() -> Vector2i:
	return view_size


## Entero pseudoaleatorio determinista en [0, limit - 1] (0 si limit <= 0).
func next_random(limit: int) -> int:
	if limit <= 0:
		return 0
	return int(_rng.randi() % limit)


func _physics_process(_delta: float) -> void:
	if loaded and auto_step:
		tick()


func tick() -> void:
	if not loaded:
		return
	var should_restart := false
	for p in players:
		if is_instance_valid(p):
			p.tick(view_size)
			if p.needs_restart():
				should_restart = true
	if should_restart:
		restart_level()
	elif not presenting:
		if hazards != null:
			hazards.tick(self, view_size, players)
		if boss != null:
			boss.tick(self, view_size, players)
		if victory and not victory_finished_emitted:
			var all_exited := not players.is_empty()
			for p in players:
				if is_instance_valid(p) and not p.victory_exited_screen:
					all_exited = false
					break
			if all_exited:
				victory_fade_timer += 1
				if victory_fade_timer >= PhysicsConstants.FLIGHT_VICTORY_FADE_TICKS:
					victory_finished_emitted = true
					victory_finished.emit()
	tick_count += 1
	ticked.emit(tick_count)
