extends RefCounted
## A362: al caer tras saltar rodando, el jugador pisa el suelo que se ve. Antes
## quedaba 5 px por encima, de pie en el aire, y volvía a caer. Sitio del aviso:
## Final Fall 1, el escalón de césped de y 2161 bajo la pared de x 1808.

const C = preload("res://engine/physics_constants.gd")
const ACT := "res://levels/final_fall/act_1/final_fall_1.tscn"
const FEET_ON_LEDGE := 2160
const CHARACTERS := [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]


func test_cae_en_el_suelo_y_se_queda() -> Variant:
	var act: Node = load(ACT).instantiate()
	act.setup(Vector2i(384, 240), true, ReplayInput.new())
	var p: Player = act.player
	for id: int in CHARACTERS:
		p.character = CharacterFactory.create(id)
		for xsp: int in [0, 0x180, 0x500, 0xA00]:
			for rolljump: bool in [true, false]:
				_fall(p, xsp, rolljump)
				var name := "personaje %d, xsp %d, salto rodando %s" % [id, xsp, rolljump]
				for t in 12:
					if not p.grounded or p.pixel_y() + p.height_radius != FEET_ON_LEDGE:
						var error := "%s: tick %d, en el suelo %s, pies en %d" % [name, t, p.grounded, p.pixel_y() + p.height_radius]
						act.free()
						return error
					p.step()
	act.free()
	return true


## Cae en bola contra la pared, con la caja de pie si saltó rodando.
func _fall(p: Player, xsp: int, rolljump: bool) -> void:
	PlayerHealth.respawn(p, 1785, 2110)
	var src := ReplayInput.new()
	p.input_source = src
	p.collision_layer_index = 0
	p.grounded = false
	p.rolling = true
	p.jumping = true
	p.rolljumping = rolljump
	if rolljump:
		p.set_stand_radii()
	else:
		p.set_roll_radii()
	p.xsp = xsp
	p.ysp = 0x200
	for t in 60:
		p.step()
		if p.grounded:
			return
