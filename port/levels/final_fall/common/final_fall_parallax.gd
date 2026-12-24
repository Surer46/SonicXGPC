extends RefCounted
## Perfil de fondo (parallax) de Final Fall para LevelParallax (A229).
##
## Todo lo que el fondo de Final Fall tiene de propio vive aquí: las tablas de
## visibilidad por `background`, la continuación horizontal por pieza y las
## animaciones de la Y. LevelParallax solo pone la maquinaria (piezas, caja,
## mosaico, truncado a entero) y aplica lo que este perfil le pide; una zona
## nueva trae su propio perfil sin tocar el motor.
##
## La zona se registra al cargarse (register(), desde final_fall_rules.gd), así
## LevelParallax puede construir el fondo con solo el frame. En el juego, las
## reglas de la zona ya están cargadas cuando el acto monta el parallax.
##
## Origen de los datos (documentación de LevelParallax antes de A229):
## - Visibilidad: F9 G225 #2207-#2210 (acto 1); F10 G222 #2174-#2185 (acto 2).
##   Lo que un evento no nombra conserva su visibilidad ("hp1. 2" no sale en
##   ninguno y "hp1. 7" no sale en #2178).
## - En el acto 2, entre el movimiento y el G222 va "ff2. 6" (G209 #1899), solo
##   con el grupo 209 activo (pelea del jefe).
## - Animaciones: F9 G225 #2209-#2210 (hp1.3); F10 G222 #2179-#2185, en el
##   orden de los eventos; F10 G209 #1899 para "ff2. 6".
## - La Y dibujada usa la AltY del tick anterior: la animación va después de
##   colocar las piezas.
## - Continuación horizontal (A179/A186): "hp1. 7" usa su textura ancha propia
##   y "ff2. 6" (A265) se dibuja una sola vez, centrada en la vista.

const C := preload("res://engine/physics_constants.gd")
const BG := preload("res://levels/final_fall/common/final_fall_background.gd")

## Acciones code 142 / 143 sobre las piezas. HIPÓTESIS (el volcado no da el
## nombre): 142 = mostrar, 143 = ocultar. Ver docs/DECISIONES.md, A18b.
const SHOW := true
const HIDE := false

## Frame 9: background -> {pieza: visible} (G225 #2207 y #2208).
const FF1_VISIBILITY := {
	BG.FF1_OUTSIDE: {
		"hp1.1": HIDE, "hp1.2": HIDE, "hp1.3": HIDE, "hp1.4": HIDE,
		"Level_Parallax_Piece0": SHOW, "Level_Parallax_Piece 1": SHOW,
		"Level_Parallax_Piece 2": SHOW, "Level_Parallax_Piece 3": SHOW,
		"Level_Parallax_Piece 4": SHOW, "Level_Parallax_Piece 5": SHOW,
		"Level_Parallax_Piece 15": SHOW, "Level_Parallax_Piece 16": SHOW,
	},
	BG.FF1_INSIDE: {
		"hp1.1": SHOW, "hp1.2": SHOW, "hp1.3": SHOW, "hp1.4": SHOW,
		"Level_Parallax_Piece0": HIDE, "Level_Parallax_Piece 1": HIDE,
		"Level_Parallax_Piece 2": HIDE, "Level_Parallax_Piece 3": HIDE,
		"Level_Parallax_Piece 4": HIDE, "Level_Parallax_Piece 5": HIDE,
		"Level_Parallax_Piece 15": HIDE, "Level_Parallax_Piece 16": HIDE,
	},
}

## Frame 10: G222 #2174/#2175 (background 0, iguales en los dos modos), #2176 /
## #2177 (1) y #2178 (2). Esta tabla es la de aspect == 1 (4:3, #2176); en 16:9
## (#2177) se aplica encima FF2_VISIBILITY_16_9.
const FF2_VISIBILITY := {
	BG.FF2_OUTSIDE_2: {
		"hp1.1": HIDE, "hp1.2": HIDE, "hp1.3": HIDE, "hp1.4": HIDE,
		"hp1. 3": HIDE, "hp1. 4": HIDE, "hp1. 5": HIDE, "hp1. 6": HIDE,
		"hp1. 7": HIDE, "ff2. 6": HIDE,
		"Level_Parallax_Piece0": SHOW, "Level_Parallax_Piece 1": SHOW,
		"Level_Parallax_Piece 2": SHOW, "Level_Parallax_Piece 3": SHOW,
		"Level_Parallax_Piece 4": SHOW, "Level_Parallax_Piece 5": SHOW,
		"Level_Parallax_Piece 15": SHOW, "Level_Parallax_Piece 16": SHOW,
	},
	BG.FF2_OUTSIDE: {
		"hp1.1": SHOW, "hp1.2": SHOW, "hp1.3": SHOW, "hp1.4": SHOW,
		"hp1. 3": HIDE, "hp1. 4": HIDE, "hp1. 5": HIDE, "hp1. 6": HIDE,
		"hp1. 7": HIDE, "ff2. 6": SHOW,
		"Level_Parallax_Piece0": HIDE, "Level_Parallax_Piece 1": HIDE,
		"Level_Parallax_Piece 2": HIDE, "Level_Parallax_Piece 3": HIDE,
		"Level_Parallax_Piece 4": HIDE, "Level_Parallax_Piece 5": HIDE,
		"Level_Parallax_Piece 15": HIDE, "Level_Parallax_Piece 16": HIDE,
	},
	BG.FF2_INSIDE: {
		"hp1.1": HIDE, "hp1.2": HIDE, "hp1.3": HIDE, "hp1.4": HIDE,
		"hp1. 3": SHOW, "hp1. 4": SHOW, "hp1. 5": SHOW, "hp1. 6": SHOW,
		"ff2. 6": HIDE,
		"Level_Parallax_Piece0": HIDE, "Level_Parallax_Piece 1": HIDE,
		"Level_Parallax_Piece 2": HIDE, "Level_Parallax_Piece 3": HIDE,
		"Level_Parallax_Piece 4": HIDE, "Level_Parallax_Piece 5": HIDE,
		"Level_Parallax_Piece 15": HIDE, "Level_Parallax_Piece 16": HIDE,
	},
}


## F10 #2177 (aspect == 0): lo que cambia respecto a #2176.
const FF2_VISIBILITY_16_9 := {
	BG.FF2_OUTSIDE: {"hp1.2": HIDE, "hp1. 7": SHOW},
}


## Continuación horizontal por frame y nombre de objeto (A179/A186).
## Lo que no figura usa HEdge.TILE (mosaico horizontal).
const HORIZONTAL_EDGE := {
	C.FRAME_FINAL_FALL_2: {
		"hp1. 7": {
			"mode": LevelParallax.HEdge.WIDE,
			"texture": "res://assets/final_fall/parallax/ff2_islands_wide.png",
		},
		# El dibujo del .mfa viene cortado; el casquete de 107 px que faltaba se
		# completó con el borde de la misma bola.
		"ff2. 6": {
			"mode": LevelParallax.HEdge.CENTERED,
			"texture": "res://assets/final_fall/parallax/ff2_death_egg.png",
			"center_x": 265,
		},
	},
}

var frame := 0


func _init(p_frame: int) -> void:
	frame = p_frame


## Registra los perfiles de los dos actos en LevelParallax. Se llama al cargarse
## final_fall_rules.gd (var estática), así el motor puede construir el fondo con
## solo el frame también en las pruebas que no montan la escena.
static func register() -> bool:
	LevelParallax.register_profile(C.FRAME_FINAL_FALL_1, new(C.FRAME_FINAL_FALL_1))
	LevelParallax.register_profile(C.FRAME_FINAL_FALL_2, new(C.FRAME_FINAL_FALL_2))
	return true


func supports_frame(p_frame: int) -> bool:
	return p_frame == frame


## Periodo del bucle vertical de una pieza (0 = sin bucle que igualar).
func vertical_loop_period(object_name: String) -> int:
	if frame == C.FRAME_FINAL_FALL_2 and object_name == "hp1.3":
		return int(C.PARALLAX_FF2_HP1_3_LIMIT)
	return 0


func horizontal_edge(object_name: String) -> Dictionary:
	var frame_edges: Dictionary = HORIZONTAL_EDGE.get(frame, {})
	var entry: Variant = frame_edges.get(object_name)
	if typeof(entry) == TYPE_DICTIONARY:
		return entry
	return {"mode": LevelParallax.HEdge.TILE}


## Signo de la Y animada: en el acto 1 se suma (Y = K + AltY); en el 2 se resta.
func y_sign() -> int:
	return 1 if frame == C.FRAME_FINAL_FALL_1 else -1


## Un tick, después de mover las piezas: grupo del jefe, Y animada y
## visibilidad, en el orden de los eventos del original.
func step(px: LevelParallax, level: Level, background: int, aspect: ScreenMode.Aspect) -> void:
	_follow_boss(px, level)
	# G209 va antes que G222 en la lista de eventos (#1899 < #2174).
	if frame == C.FRAME_FINAL_FALL_2 and px.ff2_group_209_active:
		_animate_ff2_boss(px)
	_apply_visibility(px, background, aspect)
	if frame == C.FRAME_FINAL_FALL_1:
		_animate_ff1(px, background)
	else:
		_animate_ff2(px, background)


func _apply_visibility(px: LevelParallax, background: int, aspect: ScreenMode.Aspect) -> void:
	var table: Dictionary = FF1_VISIBILITY if frame == C.FRAME_FINAL_FALL_1 else FF2_VISIBILITY
	var wanted: Dictionary = table.get(background, {})
	if frame == C.FRAME_FINAL_FALL_2 and aspect != ScreenMode.Aspect.ASPECT_4_3:
		wanted = wanted.merged(FF2_VISIBILITY_16_9.get(background, {}), true)
	for object: String in wanted:
		var p := px.piece(object)
		if p != null:
			p.sprite.visible = wanted[object]


## F9 G225 #2209 y #2210.
func _animate_ff1(px: LevelParallax, background: int) -> void:
	var p := px.piece("hp1.3")
	if p == null:
		return
	if background == BG.FF1_INSIDE:
		p.alt_z += C.PARALLAX_FF1_HP1_3_Z_STEP
		p.alt_y += C.PARALLAX_FF1_HP1_3_STEP
	if p.alt_z > C.PARALLAX_FF1_HP1_3_Z_LIMIT:
		p.alt_y = 0.0
		p.alt_z = 0


## Grupo 209 según el jefe (#1878); solo actúa cuando cambia. Lo activa
## F10 #1878 al empezar la pelea y ningún evento lo desactiva. Al reiniciarse
## la pelea el fondo vuelve a su sitio.
func _follow_boss(px: LevelParallax, level: Level) -> void:
	var active: bool = level.bosses.any(func(b: BossActor) -> bool:
		return b.get("group_209_active") == true)
	if active == px.boss_group:
		return
	px.boss_group = active
	px.ff2_group_209_active = active
	var p := px.piece("ff2. 6")
	if not active and p != null:
		p.alt_y = 0.0


## F10 G209 #1899.
func _animate_ff2_boss(px: LevelParallax) -> void:
	var p := px.piece("ff2. 6")
	if p != null and p.alt_y > C.PARALLAX_FF2_FF2__6_LIMIT:
		p.alt_y += C.PARALLAX_FF2_FF2__6_STEP


## F10 G222 #2179-#2185, en el orden de los eventos.
func _animate_ff2(px: LevelParallax, background: int) -> void:
	if background == BG.FF2_OUTSIDE:
		px.add_y("hp1.3", C.PARALLAX_FF2_HP1_3_STEP)
		px.add_y("hp1.2", C.PARALLAX_FF2_HP1_2_STEP)
		px.add_y("hp1.1", C.PARALLAX_FF2_HP1_1_STEP)
		px.add_y("hp1. 2", C.PARALLAX_FF2_HP1__2_STEP)
		px.add_y("hp1. 7", C.PARALLAX_FF2_HP1__7_STEP)
	var p := px.piece("hp1.3")
	if p != null and p.alt_y >= C.PARALLAX_FF2_HP1_3_LIMIT:
		p.alt_y = 0.0
	p = px.piece("hp1.2")
	if p != null and p.alt_y <= C.PARALLAX_FF2_HP1_2_LIMIT:
		p.alt_y = 0.0
		var twin := px.piece("hp1. 7")
		if twin != null:
			twin.alt_y = 0.0
	p = px.piece("hp1.1")
	if p != null and p.alt_y <= C.PARALLAX_FF2_HP1_1_LIMIT:
		p.alt_y = 0.0
	p = px.piece("hp1. 2")
	if p != null and p.alt_y <= C.PARALLAX_FF2_HP1__2_LIMIT:
		p.alt_y = 0.0
	p = px.piece("hp1. 4")
	if p == null:
		return
	if background == BG.FF2_INSIDE:
		p.alt_z += C.PARALLAX_FF2_HP1__4_Z_STEP
		p.alt_y += C.PARALLAX_FF2_HP1__4_STEP
	if p.alt_z > C.PARALLAX_FF2_HP1__4_Z_LIMIT:
		p.alt_y = 0.0
		p.alt_z = 0
