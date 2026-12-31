extends ZoneObject
## Bola péndulo (`Wrecking Ball` y `Chain Link 1`-`3`, Peak Panic Acto 2; A2 #2093-#2095).
## Oscila con theta = cos(C) * 90° (C + 1 por tick) alrededor de un pivote 120 px
## sobre su posición inicial. Daña al tocar y es indestructible; la cadena es decoración.

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []
const BALL_NAME := "Wrecking Ball"
const CHAIN_NAMES := ["Chain Link 1", "Chain Link 2", "Chain Link 3"]

## Ángulo del péndulo en grados (AltVal C, 0..359).
var angle := 0
## Pivote de la bola (AltVal A, B = spawn_y - 120).
var pivot_x := 0
var pivot_y := 0
## Eslabones emparejados: {id, spawn_x, spawn_y, pivot_x, pivot_y, radius, x, y}.
var links: Array[Dictionary] = []


## Crea las bolas péndulo de `inert`, empareja sus 3 eslabones más cercanos y
## quita todas esas entradas de `inert`.
static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	var i := inert.size() - 1
	while i >= 0:
		var e: Dictionary = inert[i]
		if str(e.get("object", "")) == BALL_NAME:
			var o := new()
			o.id = int(e["id"])
			o.object_name = BALL_NAME
			o.kind = str(e.get("kind", ""))
			o.x = int(e["x"])
			o.y = int(e["y"])
			o.spawn_x = o.x
			o.spawn_y = o.y
			o.pivot_x = o.spawn_x
			o.pivot_y = o.spawn_y - C.PENDULUM_BALL_RADIUS
			out.append(o)
			inert.remove_at(i)
		i -= 1
	out.reverse()
	for o in out:
		o._claim_links(inert)
	return out


func _claim_links(inert: Array) -> void:
	for idx in CHAIN_NAMES.size():
		var target: String = CHAIN_NAMES[idx]
		var radius: int = C.PENDULUM_CHAIN_RADII[idx]
		var best_i := -1
		var best_d2 := 1 << 60
		for i in inert.size():
			var e: Dictionary = inert[i]
			if str(e.get("object", "")) != target:
				continue
			var dx := int(e["x"]) - spawn_x
			var dy := int(e["y"]) - spawn_y
			var d2 := dx * dx + dy * dy
			if d2 < best_d2:
				best_d2 = d2
				best_i = i
		if best_i >= 0:
			var le: Dictionary = inert[best_i]
			var lx := int(le["x"])
			var ly := int(le["y"])
			links.append({
				"id": int(le["id"]),
				"spawn_x": lx,
				"spawn_y": ly,
				"pivot_x": lx,
				"pivot_y": ly - radius,
				"radius": radius,
				"x": lx,
				"y": ly,
			})
			inert.remove_at(best_i)


func gone_is_static() -> bool:
	return true


func reset_spawn() -> void:
	super.reset_spawn()
	angle = 0
	for link: Dictionary in links:
		link["x"] = int(link["spawn_x"])
		link["y"] = int(link["spawn_y"])


func step(level: Node) -> void:
	if not loaded or not active:
		return
	angle = (angle + C.PENDULUM_ANGLE_STEP) % C.PENDULUM_ANGLE_MOD
	var theta := deg_to_rad(cos(deg_to_rad(float(angle))) * C.PENDULUM_SWING_DEG)
	var sin_t := sin(theta)
	var cos_t := cos(theta)
	x = pivot_x + roundi(sin_t * float(C.PENDULUM_BALL_RADIUS))
	y = pivot_y + roundi(cos_t * float(C.PENDULUM_BALL_RADIUS))
	for link: Dictionary in links:
		var r := float(link["radius"])
		link["x"] = int(link["pivot_x"]) + roundi(sin_t * r)
		link["y"] = int(link["pivot_y"]) + roundi(cos_t * r)
	_damage_players(level)


func _damage_players(level: Node) -> void:
	var cx := x + C.PENDULUM_BALL_HALF_SIZE
	var cy := y + C.PENDULUM_BALL_HALF_SIZE
	for p: Player in level.players:
		if p.dead or p.hurt or p.drowning:
			continue
		if TouchResponse.hits(TouchResponse.player_box(p), cx, cy,
				C.PENDULUM_BALL_HALF_SIZE, C.PENDULUM_BALL_HALF_SIZE):
			PlayerHealth.touch_chk_hurt(p, cx, level as Level)


func layout_ids() -> Array:
	var ids: Array = [id]
	for link: Dictionary in links:
		ids.append(int(link["id"]))
	return ids


func visible_parts() -> Array:
	var parts: Array = []
	var base_key := get_instance_id()
	for idx in links.size():
		var link: Dictionary = links[idx]
		parts.append({
			"key": "%d_link_%d" % [base_key, idx],
			"id": int(link["id"]),
			"x": int(link["x"]),
			"y": int(link["y"]),
			"shown": active,
		})
	parts.append({
		"key": base_key,
		"id": id,
		"x": x,
		"y": y,
		"shown": active,
	})
	return parts
