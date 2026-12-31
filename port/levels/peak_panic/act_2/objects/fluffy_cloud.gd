extends ZoneObject
## Nube esponjosa (`Fluffy cloud`, Peak Panic Acto 2; A2 #4, #346-#358).
## Rebota al jugador que cae encima (vy = -6, sonido Bounce), se hunde y vuelve
## a su altura original, y se desgasta hasta pasar 120 ticks desactivada.

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "Fluffy cloud"

## Velocidad vertical (AltVal A) en décimas de px/tick para exactitud entera.
var vel_tenths := 0
## Desgaste (AltVal C): 0 opaca, >= 128 desactivada y transparente.
var wear := 0
## Contador de ticks desactivada (AltVal D).
var disabled_timer := 0
## Banderas de Fusion: 0 hundiendo, 1 desactivada, 2 volviendo.
var sinking := false
var disabled := false
var returning := false


## Crea los objetos de este tipo que haya en `inert` y los quita de la lista.
static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	var i := inert.size() - 1
	while i >= 0:
		var e: Dictionary = inert[i]
		if str(e.get("object", "")) == OBJECT_NAME:
			var o := new()
			o.id = int(e["id"])
			o.object_name = OBJECT_NAME
			o.kind = str(e.get("kind", ""))
			o.x = int(e["x"])
			o.y = int(e["y"])
			o.spawn_x = o.x
			o.spawn_y = o.y
			out.append(o)
			inert.remove_at(i)
		i -= 1
	out.reverse()
	return out


func gone_is_static() -> bool:
	return true


func reset_spawn() -> void:
	super.reset_spawn()
	vel_tenths = 0
	wear = 0
	disabled_timer = 0
	sinking = false
	disabled = false
	returning = false


func step(level: Node) -> void:
	if not loaded or not active:
		return
	if not sinking and not disabled and not returning:
		_check_bounce(level)
	_step_motion()
	_step_wear()


func _check_bounce(level: Node) -> void:
	for p: Player in level.players:
		if p.dead or p.hurt or p.drowning or p.grounded or p.ysp <= 0:
			continue
		if not TouchResponse.hits(TouchResponse.player_box(p), x, y,
				C.FLUFFY_CLOUD_TOUCH_HW, C.FLUFFY_CLOUD_TOUCH_HH):
			continue
		request_sound(level, SampleNames.SHIELD_BUBBLE_BOUNCE)
		p.ysp = C.FLUFFY_CLOUD_BOUNCE_Y
		sinking = true
		vel_tenths = C.FLUFFY_CLOUD_SINK_VEL
		wear += C.FLUFFY_CLOUD_WEAR_STEP
		return


func _step_motion() -> void:
	# A2 #348-#349: frena -0.2/tick hasta -5.0 y pasa a retorno.
	if sinking and vel_tenths >= C.FLUFFY_CLOUD_VEL_MIN:
		vel_tenths -= C.FLUFFY_CLOUD_SINK_DECEL
	if sinking and vel_tenths <= C.FLUFFY_CLOUD_VEL_MIN:
		sinking = false
		returning = true
	# A2 #350: Y = int(Y + A).
	y += floori(float(vel_tenths) / float(C.FLUFFY_CLOUD_VEL_SCALE))
	# A2 #355: bajo su altura original (por encima en Y), baja 1 px/tick.
	if y < spawn_y:
		y += C.FLUFFY_CLOUD_RECOVER_Y_STEP
	# A2 #357-#358: retorno con +0.4/tick hasta 0.
	if returning and vel_tenths < 0:
		vel_tenths += C.FLUFFY_CLOUD_RETURN_ACCEL
	if returning and vel_tenths >= 0:
		vel_tenths = 0
		returning = false


func _step_wear() -> void:
	# A2 #351-#354: con C >= 128 pasa 120 ticks desactivada y luego recupera C.
	if wear >= C.FLUFFY_CLOUD_WEAR_MAX:
		disabled = true
	if disabled:
		disabled_timer += 1
	if disabled_timer > C.FLUFFY_CLOUD_DISABLED_TICKS:
		wear = maxi(0, wear - C.FLUFFY_CLOUD_WEAR_RECOVERY)
	if wear <= 0 and disabled_timer > C.FLUFFY_CLOUD_DISABLED_TICKS:
		disabled = false
		disabled_timer = 0
	# A2 #356: en su altura original recupera desgaste 1/tick.
	if wear >= 1 and y == spawn_y:
		wear = maxi(0, wear - C.FLUFFY_CLOUD_WEAR_RECOVERY)


func visible_parts() -> Array:
	var max_wear := float(C.FLUFFY_CLOUD_WEAR_MAX)
	var alpha := clampf((max_wear - float(wear)) / max_wear, 0.0, 1.0)
	return [{
		"key": get_instance_id(),
		"id": id,
		"x": x,
		"y": y,
		"shown": active and wear < C.FLUFFY_CLOUD_WEAR_MAX,
		"alpha": alpha,
	}]
