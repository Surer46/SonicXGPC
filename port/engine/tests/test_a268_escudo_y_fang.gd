extends RefCounted
## A268: escudo azul centrado (de pie y en bola, ambos lados), bomba de Fang
## sin pieza visual «fangbomb» (manteniendo daño) y salto de Fang hasta el
## asiento de la nave.

const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const VIEW_FANG := Rect2i(9300, 1400, 320, 224)


static func _make_player(px: int, py: int) -> Player:
	var p := Player.new()
	p.x_sub = px * 256
	p.y_sub = py * 256
	p.grounded = true
	return p


static func _shield_level() -> Array:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(32, 32)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 20, 32, 12, full)
	lv.load_map(m)
	var p := lv.add_player(ReplayInput.new(), 200, 20 * 16 - 20)
	p.grounded = true
	p.shield = PlayerHealth.SHIELD_NORMAL
	var fx := PlayerEffects.new()
	fx.setup(lv)
	return [lv, p, fx]


static func _find_piece(pieces: Array[Dictionary], obj_name: String) -> Dictionary:
	for pc in pieces:
		if String(pc["object"]) == obj_name:
			return pc
	return {}


## Comprueba el centro dibujado del escudo azul a partir de la imagen y el
## hotspot de cada sprite, tanto de pie como en bola, mirando a cada lado.
func test_escudo_azul_centrado() -> Variant:
	var arr := _shield_level()
	var lv: Level = arr[0]
	var p: Player = arr[1]
	var fx: PlayerEffects = arr[2]
	var view := Rect2i(0, 0, 640, 480)
	var errors: Array[String] = []

	var cases := [
		{"rolling": false, "left": false, "expect": Vector2(0.0, -2.0)},
		{"rolling": false, "left": true, "expect": Vector2(0.0, -2.0)},
		{"rolling": true, "left": false, "expect": Vector2(0.0, 0.0)},
		{"rolling": true, "left": true, "expect": Vector2(0.0, 0.0)},
	]

	for c: Dictionary in cases:
		p.rolling = bool(c["rolling"])
		p.facing_left = bool(c["left"])
		fx.tick(view, false)
		var list := fx.of_handle(PlayerEffects.HANDLE_SHIELD_NORMAL)
		if list.size() != 1:
			errors.append("caso %s: esperaba 1 escudo, dio %d" % [c, list.size()])
			continue
		var s: Sprite2D = list[0].sprite
		if s == null or s.texture == null:
			errors.append("caso %s: sprite sin textura" % [c])
			continue
		# El sprite dibuja con centered = false y offset = -hotspot.
		# Centro de la imagen respecto al jugador: position + offset + size / 2 - player_pos.
		var drawn_center := s.position + s.offset + s.texture.get_size() * 0.5
		var rel := drawn_center - Vector2(p.pixel_x(), p.pixel_y())
		var expect: Vector2 = c["expect"]
		if absf(rel.x - expect.x) > 0.5 or absf(rel.y - expect.y) > 0.5:
			errors.append("caso %s: centro relativo=%s esperado=%s (pos=%s offset=%s size=%s)" % [
				c, rel, expect, s.position, s.offset, s.texture.get_size(),
			])

	# Verificar los 7 fotogramas de la animación del escudo con hotspot y tamaño.
	var obj_data := PlayerAnimationData.for_object(PlayerEffects.HANDLE_SHIELD_NORMAL)
	var data: PlayerAnimationData.Direction = null
	if obj_data != null and obj_data.has_animation(PlayerEffects.ANIM_SHIELD):
		data = obj_data.get_direction(PlayerEffects.ANIM_SHIELD, PlayerEffects.DIR_RIGHT)
	if data == null or data.frame_count() != 7:
		errors.append("Shield_Normal debe tener 7 fotogramas")
	else:
		for i in data.frame_count():
			var tex: Texture2D = data.textures[i]
			var hs: Vector2 = Vector2(data.hotspots[i])
			var img_center := tex.get_size() * 0.5 - hs
			var stand_c := Vector2(PlayerEffects.SHIELD_NORMAL_OFFSET) + img_center
			var roll_c := Vector2(PlayerEffects.SHIELD_NORMAL_ROLL_OFFSET) + img_center
			if absf(stand_c.x) > 0.5 or absf(stand_c.y + 2.0) > 0.5:
				errors.append("frame %d de pie centro=%s esperado (0,-2)" % [i, stand_c])
			if absf(roll_c.x) > 0.5 or absf(roll_c.y) > 0.5:
				errors.append("frame %d en bola centro=%s esperado (0,0)" % [i, roll_c])

	fx.free()
	lv.free()
	return true if errors.is_empty() else "; ".join(errors)


## Comprueba el centro dibujado de la burbuja (Shield_Aquatic, handle 1012)
## frente al eléctrico (Shield_Magnetic, handle 311), de pie y en bola,
## mirando a cada lado, y sus 18 fotogramas (incluida la imagen 793).
func test_escudo_burbuja_centrado() -> Variant:
	var arr := _shield_level()
	var lv: Level = arr[0]
	var p: Player = arr[1]
	var fx: PlayerEffects = arr[2]
	var view := Rect2i(0, 0, 640, 480)
	var errors: Array[String] = []

	var cases := [
		{"rolling": false, "left": false, "expect": Vector2(0.0, -2.0)},
		{"rolling": false, "left": true, "expect": Vector2(0.0, -2.0)},
		{"rolling": true, "left": false, "expect": Vector2(0.0, 0.0)},
		{"rolling": true, "left": true, "expect": Vector2(0.0, 0.0)},
	]

	for c: Dictionary in cases:
		p.rolling = bool(c["rolling"])
		p.facing_left = bool(c["left"])

		p.shield = PlayerHealth.SHIELD_LIGHTNING
		fx.tick(view, false)
		var mag_list := fx.of_handle(PlayerEffects.HANDLE_SHIELD_MAGNETIC)
		if mag_list.size() != 1 or mag_list[0].sprite == null or mag_list[0].sprite.texture == null:
			errors.append("caso %s: eléctrico inválido" % [c])
			continue
		var ms: Sprite2D = mag_list[0].sprite
		var mag_rel := (ms.position + ms.offset + ms.texture.get_size() * 0.5) - Vector2(p.pixel_x(), p.pixel_y())

		p.shield = PlayerHealth.SHIELD_AQUA
		fx.tick(view, false)
		var aq_list := fx.of_handle(PlayerEffects.HANDLE_SHIELD_AQUATIC)
		if aq_list.size() != 1 or aq_list[0].sprite == null or aq_list[0].sprite.texture == null:
			errors.append("caso %s: burbuja inválida" % [c])
			continue
		var s: Sprite2D = aq_list[0].sprite
		var aq_rel := (s.position + s.offset + s.texture.get_size() * 0.5) - Vector2(p.pixel_x(), p.pixel_y())
		var expect: Vector2 = c["expect"]
		if absf(aq_rel.x - expect.x) > 0.5 or absf(aq_rel.y - expect.y) > 0.5:
			errors.append("caso %s: burbuja centro=%s esperado=%s" % [c, aq_rel, expect])
		if absf(aq_rel.x - mag_rel.x) > 0.5 or absf(aq_rel.y - mag_rel.y) > 0.5:
			errors.append("caso %s: burbuja %s != eléctrico %s" % [c, aq_rel, mag_rel])

	var obj_data := PlayerAnimationData.for_object(PlayerEffects.HANDLE_SHIELD_AQUATIC)
	var data: PlayerAnimationData.Direction = null
	if obj_data != null and obj_data.has_animation(PlayerEffects.ANIM_SHIELD):
		data = obj_data.get_direction(PlayerEffects.ANIM_SHIELD, PlayerEffects.DIR_RIGHT)
	if data == null or data.frame_count() != 18:
		errors.append("Shield_Aquatic debe tener 18 fotogramas")
	else:
		var saw_793 := false
		for i in data.frame_count():
			var tex: Texture2D = data.textures[i]
			if tex.resource_path.ends_with("/793.png"):
				saw_793 = true
			var hs: Vector2 = Vector2(data.hotspots[i])
			var img_center := tex.get_size() * 0.5 - hs
			var stand_c := Vector2(PlayerEffects.SHIELD_AQUATIC_OFFSET) + img_center
			var roll_c := Vector2(PlayerEffects.SHIELD_AQUATIC_ROLL_OFFSET) + img_center
			if absf(stand_c.x) > 0.5 or absf(stand_c.y + 2.0) > 0.5:
				errors.append("frame %d (%s) de pie centro=%s esperado (0,-2)" % [i, tex.resource_path, stand_c])
			if absf(roll_c.x) > 0.5 or absf(roll_c.y) > 0.5:
				errors.append("frame %d (%s) en bola centro=%s esperado (0,0)" % [i, tex.resource_path, roll_c])
		if not saw_793:
			errors.append("no se encontró la imagen 793.png en Shield_Aquatic")

	fx.free()
	lv.free()
	return true if errors.is_empty() else "; ".join(errors)


## Ninguna pieza «fangbomb» debe emitirse durante la explosión, pero el daño
## de la bomba se conserva igual.
func test_fangbomb_oculta_y_con_dano() -> Variant:
	var s := FinalFallAct2Scenes.new()
	var p := _make_player(9350, 1232)
	p.rings = 5
	var saw_bomb_state := false
	var saw_bomb_piece := false
	var saw_bomb_part := false
	for _i in 350:
		s.step(null, [p], VIEW_FANG)
		if not s.fang_bombs.is_empty():
			saw_bomb_state = true
			if not _find_piece(s.get_pieces(), "fangbomb").is_empty():
				saw_bomb_piece = true
			for part: Dictionary in s.visible_parts():
				if String(part.get("object", "")) == "fangbomb":
					saw_bomb_part = true
			break
	if not saw_bomb_state:
		p.free()
		return "fangbomb no apareció en la simulación"
	if saw_bomb_piece or saw_bomb_part:
		p.free()
		return "fangbomb no debe aparecer en pieces=%s ni visible_parts=%s" % [saw_bomb_piece, saw_bomb_part]
	p.x_sub = 9376 * 256
	p.y_sub = 1507 * 256
	s.step(null, [p], VIEW_FANG)
	var hurt_ok := p.hurt and p.rings == 0
	p.free()
	if not hurt_ok:
		return "fangbomb debe seguir hiriendo al jugador"
	return true


## La bola de Fang sube por encima de la nave, baja hasta el asiento
## (9466, 1438) +-1 px sin saltos mayores de 7 px y desaparece al pasar la
## nave a la animación 1.
func test_salto_fang_al_asiento() -> Variant:
	var s := FinalFallAct2Scenes.new()
	var p := _make_player(9350, 1232)
	var started := false
	var prev := Vector2i(9415, 1527)
	var min_y := 9999
	var max_step := 0
	var last_pos := Vector2i.ZERO
	var vanished_with_anim1 := false

	for _t in range(1, 220):
		s.step(null, [p], VIEW_FANG)
		var jumper := _find_piece(s.get_pieces(), "Active object 14")
		var ship := _find_piece(s.get_pieces(), "Active object 13")
		if not jumper.is_empty():
			var pos := Vector2i(int(jumper["x"]), int(jumper["y"]))
			if int(jumper["anim"]) == 1:
				if not started:
					started = true
				else:
					max_step = maxi(max_step, maxi(abs(pos.x - prev.x), abs(pos.y - prev.y)))
				min_y = mini(min_y, pos.y)
				last_pos = pos
				prev = pos
		elif started:
			vanished_with_anim1 = int(ship.get("anim", -1)) == 1
			break

	p.free()
	var errors: Array[String] = []
	if not started:
		errors.append("no inició el salto")
	if min_y >= 1438:
		errors.append("no subió por encima de la nave: min_y=%d" % min_y)
	if min_y < VIEW_FANG.position.y:
		errors.append("subió por encima de la vista: min_y=%d view_y=%d" % [min_y, VIEW_FANG.position.y])
	if max_step > 7:
		errors.append("salto entre ticks demasiado grande: %d" % max_step)
	if abs(last_pos.x - 9466) > 1 or abs(last_pos.y - 1438) > 1:
		errors.append("último punto %s lejos del asiento (9466,1438)" % last_pos)
	if not vanished_with_anim1:
		errors.append("no desapareció al pasar la nave a anim 1")
	return true if errors.is_empty() else "; ".join(errors)
