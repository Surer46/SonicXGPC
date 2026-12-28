class_name HangBar
extends ZoneObject
## Barra horizontal para colgarse (A480): el disparador "hanging_idle" del layout,
## invisible; su dibujo es parte del decorado. Peak Panic (frame 11):
##   #1430       agarre: Player_SensorTopBig toca la barra, cayendo y sin "abajo";
##   #1369       colgado, la Y queda 28 px bajo la barra;
##   G97         #857-#864: avanzar y soltarse (PlayerHang.hang_step).
## Al salirse por un extremo el jugador se suelta y cae (regla 5 de AGENTS.md).
##
## Agarra en su step(), que solo recibe a los jugadores que no cuelgan de nada; el
## Level lleva a los colgados con update_player(). Una barra admite a varios: el
## estado es de cada jugador (Player.hang_bar), regla 6c.

const TRIGGER_TYPES: Array[String] = []


static func claim(inert: Array, params: Dictionary) -> Array:
	var out: Array = []
	var keep: Array = []
	for e: Dictionary in inert:
		var own: Dictionary = params.get(int(e["id"]), {})
		if str(own.get("trigger_type", "")) != C.HANG_BAR_TRIGGER_TYPE:
			keep.append(e)
			continue
		var bar := HangBar.new()
		bar.id = int(e["id"])
		bar.object_name = str(e["object"])
		bar.kind = str(e["kind"])
		bar.x = int(e["x"])
		bar.y = int(e["y"])
		bar.spawn_x = bar.x
		bar.spawn_y = bar.y
		out.append(bar)
	inert.assign(keep)
	return out


## (x, y) es la esquina superior izquierda (hotspot 0, 0).
func rect() -> Rect2i:
	return Rect2i(Vector2i(x, y), C.HANG_BAR_SIZE)


func layout_ids() -> Array:
	return []


func visible_parts() -> Array:
	return []


func step(level: Node) -> void:
	if not loaded or not active:
		return
	for p: Player in level.players:
		# #1430; como en la rueda, solo en el aire.
		if p.grounded or p.ysp <= 0 or p.last_input.down \
				or p.dead or p.hurt or p.drowning or p.control_locked:
			continue
		if rect().intersects(_sensor(p)):
			PlayerHang.grab_bar(p, self)
			_keep_height(p)


## Para el jugador p después de su paso: si cuelga de una barra, avanza su xsp sin
## meterse en las paredes y lo suelta al salirse.
static func update_player(p: Player) -> void:
	if p.hang_bar == null or p.dead or p.hurt or p.drowning or p.control_locked:
		return
	p.hang_bar._carry(p)


func _carry(p: Player) -> void:
	var dir := signi(p.xsp)
	if dir != 0:
		var room := maxi(p.wall_room(dir), 0)
		p.x_sub += dir * mini(absi(p.xsp), room << C.SUBPIXEL_SHIFT)
	_keep_height(p)
	# Bajo la barra el sensor ya no la toca en vertical: el extremo se mira en x.
	var sensor := _sensor(p)
	if sensor.end.x <= x or sensor.position.x >= x + C.HANG_BAR_SIZE.x:
		p.release_hang()


func _keep_height(p: Player) -> void:
	p.y_sub = (y + C.ROTATE_HANG_OFFSET_Y) << C.SUBPIXEL_SHIFT
	p.sync_position()


## Player_SensorTopBig, el mismo que usa la rueda.
func _sensor(p: Player) -> Rect2i:
	return Rect2i(Vector2i(p.pixel_x(), p.pixel_y() + C.ROTATE_SENSOR_OFFSET_Y) - C.ROTATE_SENSOR_HOT,
		C.ROTATE_SENSOR_SIZE)
