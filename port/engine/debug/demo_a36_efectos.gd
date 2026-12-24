extends SceneTree
## Guion de revisión visual (A36): muestra boost (chaos dash), frenado (polvo),
## escudo de fuego (capas detrás y delante), spindash e invencibilidad en Final
## Fall acto 1 a 427x240.
##
## Uso (desde la raíz del repo):
##   C:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe --path port --resolution 427x240 --fixed-fps 60 --write-movie ..\.scratch\a36_efectos.avi --script res://engine/debug/demo_a36_efectos.gd

const C = preload("res://engine/physics_constants.gd")
const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCREEN := Vector2i(427, 240)
const TOTAL_TICKS := 480


class ScriptedInput:
	extends InputSource
	var left := false
	var right := false
	var down := false
	var jump := false
	var _prev_jump := false

	func poll() -> InputState:
		var s := InputState.new()
		s.left = left
		s.right = right
		s.down = down
		s.jump_held = jump
		s.jump_pressed = jump and not _prev_jump
		_prev_jump = jump
		return s


var _sc: Node2D = null
var _inp: ScriptedInput = null
var _tick := 0


func _initialize() -> void:
	_inp = ScriptedInput.new()
	_sc = SCENE.instantiate()
	_sc.setup(SCREEN, true, _inp)
	root.add_child(_sc)
	var win := root.get_window()
	if win != null:
		ScreenMode.apply(win, SCREEN)


func _physics_process(_delta: float) -> bool:
	_tick += 1
	var p: Player = _sc.player
	# 1..240: caída inicial de Final Fall 1.
	if _tick == 240:
		# Escudo de fuego (Shield_Flame_Back detrás + Shield_Flame_Front delante)
		# y preparación del chaos dash (boost) a 1 tick de disparar.
		p.shield = PlayerHealth.SHIELD_FIRE
		p.gsp = C.CHAOS_DASH_SPEED
		p.character.chaos_dash.counter = C.CHAOS_DASH_TICKS
		p.character.chaos_dash.fired = false
		_inp.right = true
	elif _tick == 310:
		# Frenado fuerte (derrape -> polvo Effects_Dust01).
		_inp.right = false
		_inp.left = true
	elif _tick == 350:
		# Spindash (polvo Active 66) + cambio a escudo eléctrico.
		_inp.left = false
		p.gsp = 0
		p.shield = PlayerHealth.SHIELD_LIGHTNING
		_inp.down = true
	elif _tick == 352:
		_inp.jump = true
	elif _tick == 354:
		_inp.jump = false
	elif _tick == 400:
		# Soltar spindash + invencibilidad (estrellas Active 30, oculta escudo).
		_inp.down = false
		p.invincible = true
		p.invincibility_time = 120
	if _tick >= TOTAL_TICKS:
		quit(0)
		return true
	return false
