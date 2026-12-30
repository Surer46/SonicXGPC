extends "res://levels/wood_works/common/wood_works_scene.gd"
## Wood Works acto 2.

const PARALLAX := preload("res://levels/wood_works/common/wood_works_parallax.gd")
## A547 (F1): máscaras del tobogán de madera doble (Active 63 h2166, Active 71
## h2056, Active 72 h2109). Llevan el calificador 61 y el evento A2 #145 las
## oculta siempre; su colisión ya está en el mapa y no se toca.
const HIDDEN_MASK_IMAGES: Array[int] = [1979, 1980, 1981]

var _masks_hidden := false


func _init() -> void:
	act_number = 2
	_declare("wood_works_2", PARALLAX.FRAME_ACT_2)


func _ready() -> void:
	super._ready()
	if is_staged_setup_complete():
		_hide_tube_masks()


func setup(p_screen := Vector2i.ZERO, p_decor := true, p_input: InputSource = null) -> bool:
	var ok := super.setup(p_screen, p_decor, p_input)
	if ok:
		_hide_tube_masks()
	return ok


func flush_staged_setup() -> void:
	super.flush_staged_setup()
	_hide_tube_masks()


func step_staged_setup() -> bool:
	var done := super.step_staged_setup()
	if done:
		_hide_tube_masks()
	return done


func _process(delta: float) -> void:
	super._process(delta)
	if not _masks_hidden and is_staged_setup_complete():
		_hide_tube_masks()


func _hide_tube_masks() -> void:
	if _masks_hidden or decor == null or not (decor is LevelDecor):
		return
	for layer_node: Node in (decor as LevelDecor).layer_nodes.values():
		for child: Node in layer_node.get_children():
			if child is Sprite2D and child.has_meta("image") \
					and int(child.get_meta("image")) in HIDDEN_MASK_IMAGES:
				(child as Sprite2D).visible = false
	_masks_hidden = true
