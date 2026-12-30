extends RefCounted
## A548: por lo alto del primer tobogán del Acto 2 el jugador sale al aire, no
## dobla el borde del tubo ni baja por su corte recto (wood-works-objetos.md §11).

const T := preload("res://engine/tests/test_a445_tubos.gd")
const START := Vector2i(2560, 1275)
const LEAVES_BOTTOM := 580
const CREST_X := 2746
const PAST_X := 2850
## Gravedad y pendiente restan menos que esto por tick.
const SUDDEN_LOSS := 0x100


func test_se_sale_por_lo_alto_sin_perder_velocidad() -> Variant:
	var errors := ""
	for character: String in T.CHARACTERS:
		# Escena nueva por caso (arrastra estado); dos casos, que montarla tarda.
		for case: Array in [[0xF00, false], [0x1000, true]]:
			var scene := T._open(T.ACT_2, character)
			errors += _climb(scene.level, scene.player, case[0], case[1], character)
			T._close(scene)
	return true if errors == "" else errors


static func _climb(level: Level, p: Player, gsp: int, roll: bool, character: String) -> String:
	var label := "%s gsp %x %s" % [character, gsp, "rodando" if roll else "corriendo"]
	T._place(level, p, START.x, START.y - p.height_radius - 8)
	for i in 30:
		level.tick()
	if roll:
		PlayerRoll.start_rolling_on_surface(p)
	p.gsp = gsp
	var before := Vector2(p.xsp, p.ysp).length()
	for i in 150:
		level.tick()
		var speed := Vector2(p.xsp, p.ysp).length()
		if p.pixel_y() < LEAVES_BOTTOM:
			if before - speed > SUDDEN_LOSS:
				return "%s: frena en %d,%d (%d a %d); " % [label, p.pixel_x(), p.pixel_y(),
					int(before), int(speed)]
			if p.grounded and p.pixel_x() > CREST_X:
				return "%s: sigue pegado en %d,%d; " % [label, p.pixel_x(), p.pixel_y()]
			if p.pixel_x() > PAST_X:
				return ""
		before = speed
	return "%s: no pasa de las hojas, acaba en %d,%d; " % [label, p.pixel_x(), p.pixel_y()]
