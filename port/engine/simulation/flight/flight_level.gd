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

const DEFAULT_VIEW_SIZE := Vector2i(427, 240)

var loaded: bool = false
var view_size: Vector2i = DEFAULT_VIEW_SIZE
var tick_count: int = 0
var rng_seed: int = 1
var auto_step: bool = true
var players: Array[FlightPlayer] = []
var hazards: FlightHazards = null

var _rng := RandomNumberGenerator.new()


func setup(p_view_size: Vector2i = DEFAULT_VIEW_SIZE, p_seed: int = 1) -> bool:
	view_size = p_view_size if p_view_size.x > 0 and p_view_size.y > 0 else DEFAULT_VIEW_SIZE
	rng_seed = p_seed
	_rng = RandomNumberGenerator.new()
	_rng.seed = rng_seed
	tick_count = 0
	if hazards == null:
		hazards = FlightHazards.new()
		hazards.name = "FlightHazards"
		add_child(hazards)
	hazards.reset(self)
	loaded = true
	return true


func set_spawning_enabled(enabled: bool) -> void:
	if hazards != null:
		hazards.set_spawning_enabled(enabled)


func add_player(p_input: InputSource = null) -> FlightPlayer:
	var p := FlightPlayer.new()
	p.name = "FlightPlayer%d" % (players.size() + 1)
	p.input_source = p_input
	p.reset_entry()
	add_child(p)
	players.append(p)
	return p


## Reinicia el nivel entero tras una derrota con vidas restantes.
func restart_level() -> void:
	if hazards != null:
		hazards.reset(self)
	for p in players:
		if is_instance_valid(p):
			p.reset_for_restart()
	level_restarted.emit()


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
	elif hazards != null:
		hazards.tick(self, view_size, players)
	tick_count += 1
	ticked.emit(tick_count)
