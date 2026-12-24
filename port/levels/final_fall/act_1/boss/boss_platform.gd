class_name BossPlatform
extends LevelObject
## Plataforma de la arena del jefe de Final Fall (G226 #2216-#2224, objeto "bossplatform"). Bloque A14.
## Solo la tiene el layout del Acto 1.
##
## Original: A = Y inicial (#2217). Con un jugador encima y en el suelo, B sube 0,2 por tick hasta 3
## (#2222) y la plataforma baja B px; en el aire o sin nadie encima B baja 0,2 hasta 0 (#2221).
## Y = A + B (#2223). El flag 2 lo ponen #2218 (condición NEGADA: el jugador NO está encima,
## docs/eventos/negadas-f9-f10.txt), #2219 (L == 0, jugador en el aire) y #2220 (encima y L == 1:
## lo apaga).
## Port:
##   - Calificador 15: superficie de una sola cara con SolidObject.top_solid (imagen 61 x 50).
##     Se atraviesa desde abajo; solo aterriza encima el que cae (ver DECISIONES.md, A64).
##   - B en quintos de píxel (steps) para no acumular error de coma flotante; Y = A + steps / 5
##     (Fusion asigna Y entera: el valor se trunca).
##   - Flag 2 inicial: encendido (B baja hacia 0, en reposo arriba). Supuesto: el volcado no
##     dice el valor inicial; "36" = encender y "35" = apagar se deduce de los eventos del Mantis.
##   - Varios jugadores (regla 6c; Fusion tiene uno solo): se hunde si cualquiera está de pie
##     encima y sube cuando ninguno lo está (pregunta para Zuy en DECISIONES.md).

const C = preload("res://engine/physics_constants.gd")

## B en quintos de píxel (0..15).
var steps := 0
## Flag 2: true = sube a su sitio (B baja).
var rising := true


## cx, cy: centro de la imagen (convención de ObjectLoader).
static func create(p_id: int, p_name: String, cx: int, cy: int) -> BossPlatform:
	var b := BossPlatform.new()
	b.id = p_id
	b.object_name = p_name
	b.kind = "platform"
	b.x = cx
	b.y = cy
	b.spawn_x = cx
	b.spawn_y = cy
	b.width_pixels = C.BOSS_PLATFORM_HALF_WIDTH
	return b


func reset_spawn() -> void:
	super.reset_spawn()
	steps = 0
	rising = true


func step(level: Node) -> void:
	var players: Array = level.players
	# #2218 / #2219 / #2220: el flag queda apagado solo si alguien está encima y en el suelo
	# (L == 1); si no está encima (#2218) o está en el aire (#2219), encendido.
	rising = true
	for p: Player in players:
		if is_standing(p) and p.grounded:
			rising = false
	# #2221 / #2222.
	if rising and steps > 0:
		steps -= 1
	elif not rising and steps < C.BOSS_PLATFORM_MAX_STEPS:
		steps += 1
	# #2223.
	y = spawn_y + steps / C.BOSS_PLATFORM_STEPS_PER_PX
	for p: Player in players:
		SolidObject.top_solid(self, p, C.BOSS_PLATFORM_HALF_WIDTH, C.BOSS_PLATFORM_HALF_HEIGHT,
			C.BOSS_PLATFORM_HALF_HEIGHT)
