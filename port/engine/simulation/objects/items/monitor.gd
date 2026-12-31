class_name Monitor
extends LevelObject
## Monitor (Obj26 de Sonic 2) con su icono (Obj2E). Bloque A7.
##
## Obj26_Main, cada tick (rutina 2):
##   1. Si está cayendo (routine_secondary != 0, golpe desde abajo):
##      ObjectMoveAndFall (+$38) y ObjCheckFloorDist (y_radius $F); al tocar
##      suelo sube la diferencia, y_vel = 0 y deja de caer.
##   2. SolidObject_Monitor (d1 $1A, d2 $F, d3 $10) para cada jugador: el que
##      no está de pie encima y rueda (anim Roll) lo atraviesa; el resto lo
##      tiene sólido. Como en S3K, Knuckles planeando o deslizándose cuenta
##      como rodando (CharacterMoves.breaks_monitors), aquí y en Touch_Monitor.
##   3. MarkObjGone (Level).
## Touch_Monitor (TouchResponse, fase del jugador):
##   - jugador subiendo (y_vel < 0): si y_jugador - $10 >= y_monitor, el
##     jugador invierte y_vel y el monitor salta (y_vel -$180) y cae;
##   - si no, y rodando: el monitor se rompe (rutina 4) con el jugador como
##     parent. Al caer rebota (invierte y_vel); al subir conserva su velocidad.
## Obj26_Break (rutina 4, en el step del monitor del mismo tick): suelta a
## los jugadores de pie o empujando (en el aire), queda roto (rutina 6, sin
## colisión) y crea el icono. Obj2E: y_vel -$300, +$18 por tick; cuando
## y_vel deja de ser negativa (32 ticks) aplica el efecto al parent.
##
## Diferencias con S2 (entrega A7):
## - Subiendo y rodando, S2 atraviesa el monitor sin romperlo; aquí se rompe
##   (decisión de Zuy, A335).
## - En S2 1P solo Sonic rompe monitores; aquí cualquier jugador.
## - Si dos jugadores lo rompen en el mismo tick, se lo queda el primero en
##   level.players (en S2 el parent quedaba con el último).
## - El icono corre en el mismo tick de la rotura (en S2 depende del slot
##   libre que le toque).
## - Roto no se recarga: MarkObjGone lo vuelve a cargar roto, como el bit de
##   respawn de S2.

const C = preload("res://engine/physics_constants.gd")

## params.content del layout cuyo efecto está implementado.
const EFFECTS := ["10rings", "1up", "invincibility", "speed_sneakers", "feather", "shield",
	"flame_shield", "lightning_shield", "aqua_shield", "eggman", "spring_red", "spring_yellow"]
## Se rompe sin efecto: super_form (fuera de alcance). Ver entrega A8.
const PENDING := ["super_form"]

var content := ""
var y_sub := 0
var ysp := 0
## routine_secondary != 0 (golpeado desde abajo).
var falling := false
## Rutina 4 pedida por Touch_Monitor (se rompe en el step).
var break_pending := false
## Rutina 6: roto.
var broken := false
## parent: el jugador que lo rompió.
var breaker: Player = null
## Icono (Obj2E).
var icon_active := false
var icon_y_sub := 0
var icon_ysp := 0
## true cuando el icono ya aplicó (o descartó) su efecto.
var effect_done := false


static func supports(p_content: String) -> bool:
	return p_content in EFFECTS or p_content in PENDING


static func create(p_id: int, p_name: String, px: int, py: int, p_content: String) -> Monitor:
	var m := Monitor.new()
	m.id = p_id
	m.object_name = p_name
	m.kind = "monitor"
	m.x = px
	m.y = py
	m.spawn_x = px
	m.spawn_y = py
	m.y_sub = py << C.SUBPIXEL_SHIFT
	m.content = p_content
	m.width_pixels = C.MONITOR_WIDTH_PIXELS
	return m


func gone_is_static() -> bool:
	return true


## Se puede tocar (collision_flags != 0).
func touchable() -> bool:
	return loaded and not broken and not break_pending


## Touch_Monitor.
func touch(p: Player) -> void:
	var rising := p.ysp < 0
	if rising and p.pixel_y() - C.MONITOR_BELOW_MARGIN >= y:
		p.ysp = -p.ysp
		ysp = C.MONITOR_BUMP_Y_VEL
		falling = true
		return
	if _attacks(p):
		if not rising:
			p.ysp = -p.ysp
		break_pending = true
		breaker = p


## Anim Roll, o lo que la ficha del personaje añada (Knuckles planeando).
static func _attacks(p: Player) -> bool:
	return (p.rolling and not p.spindash) or p.character.breaks_monitors()


func step(level: Node) -> void:
	if icon_active:
		_icon_step(level)
	if not loaded or broken:
		return
	if break_pending:
		_break(level)
		return
	if falling:
		y_sub += ysp
		y = y_sub >> C.SUBPIXEL_SHIFT
		ysp += C.MONITOR_GRAVITY
		var map: LevelCollisionMap = level.collision_map
		if map != null:
			var d := TileSensor.object_floor_dist(map, LevelCollisionMap.Layer.A, x, y, C.MONITOR_Y_RADIUS)
			if d < 0:
				y_sub += d << C.SUBPIXEL_SHIFT
				y = y_sub >> C.SUBPIXEL_SHIFT
				ysp = 0
				falling = false
	for p: Player in level.players:
		# SolidObject_Monitor: atacando y sin estar de pie encima, no choca.
		if not is_standing(p) and _attacks(p):
			continue
		SolidObject.solid_always(self, p, C.MONITOR_SOLID_D1, C.MONITOR_SOLID_D2, C.MONITOR_SOLID_D3)


## Obj26_Break + Obj2E_Init (el icono corre ya en este tick).
func _break(level: Node) -> void:
	for p: Player in level.players:
		if is_standing(p) or is_pushing(p):
			p.on_object = false
			if p.standing_on == self:
				p.standing_on = null
			p.pushing = false
			p.grounded = false
	_standing.clear()
	_pushing.clear()
	break_pending = false
	broken = true
	request_sound(level, ObjectSampleNames.DESTROY)
	icon_active = true
	icon_y_sub = y_sub
	icon_ysp = C.MONITOR_ICON_Y_VEL
	_icon_step(level)


## Obj2E_Raise.
func _icon_step(level: Node) -> void:
	if icon_ysp >= 0:
		icon_active = false
		effect_done = true
		if breaker != null:
			apply_effect(breaker, level)
		return
	icon_y_sub += icon_ysp
	icon_ysp += C.MONITOR_ICON_GRAVITY


## Obj2E_ChkMonitor: efecto del contenido sobre el jugador p.
func apply_effect(p: Player, level: Node) -> void:
	match content:
		"10rings":
			p.rings += C.MONITOR_RINGS
		"1up":
			p.lives += 1
		"invincibility":
			PlayerHealth.give_invincibility(p)
		"speed_sneakers":
			PlayerHealth.give_speed_shoes(p)
		"feather":
			PlayerHealth.give_feather(p)
		"shield":
			p.shield = PlayerHealth.SHIELD_NORMAL
		"flame_shield":
			p.shield = PlayerHealth.SHIELD_FIRE
		"lightning_shield":
			p.shield = PlayerHealth.SHIELD_LIGHTNING
		"aqua_shield":
			p.shield = PlayerHealth.SHIELD_AQUA
		"eggman":
			PlayerHealth.touch_chk_hurt(p, x, level as Level)
		"spring_red":
			_spring_launch(p, C.SPRING_FORCE_RED)
		"spring_yellow":
			_spring_launch(p, C.SPRING_FORCE_YELLOW)
		_:
			pass  # super_form: pendiente (ver entrega A8).
	# A143: muestra del contenido, una sola vez al aplicarse (el icono ya no
	# vuelve a aplicar).
	var sample: String = ObjectSampleNames.MONITOR_EFFECTS.get(content, "")
	if sample != "":
		request_sound(level, sample)


## Monitores spring (#1171 amarillo, #1175 rojo de Final Fall): lanzan al
## jugador hacia arriba como un resorte vertical. El original usa G = -10 y
## -14 px/frame; el port usa las fuerzas de resorte de S2 (decisión de Zuy
## sobre resortes), igual que Spring._fire_up pero sin el empujón de 8 px.
## Un jugador muerto o herido no se lanza.
func _spring_launch(p: Player, force: int) -> void:
	if p.dead or p.hurt:
		return
	p.ysp = force
	p.grounded = false
	p.on_object = false
	if p.standing_on != null:
		p.standing_on = null
	p.cancel_shield_move()


## MarkObjGone: recargado con el estado del layout, salvo roto (queda roto).
func reset_spawn() -> void:
	if broken:
		_standing.clear()
		_pushing.clear()
		return
	super.reset_spawn()
	y_sub = spawn_y << C.SUBPIXEL_SHIFT
	ysp = 0
	falling = false
	break_pending = false
	breaker = null
