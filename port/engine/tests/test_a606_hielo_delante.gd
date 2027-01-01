extends RefCounted
## A606: en Peak Panic 1 y 2 el bloque de hielo congelado se dibuja delante del
## jugador (capa 3, handle 1482), a la misma distancia y oculto al descongelar.

const ACT_SCENES := {
	1: "res://levels/peak_panic/act_1/peak_panic_1.tscn",
	2: "res://levels/peak_panic/act_2/peak_panic_2.tscn",
}
const ICER := preload("res://levels/peak_panic/common/objects/icer.gd")
const C := preload("res://engine/physics_constants.gd")
const VIEW := Vector2i(428, 240)
const CHARACTERS := [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]


static func _total_z(node: CanvasItem) -> int:
	var total := 0
	var cur: Node = node
	while cur != null and cur is CanvasItem:
		var ci := cur as CanvasItem
		total += ci.z_index
		if not ci.z_as_relative:
			break
		cur = cur.get_parent()
	return total


static func _find_block(lv: Level) -> ICER.Block:
	for o: ZoneObject in lv.zone_objects:
		if o is ICER.Block:
			return o
	return null


static func _find_emitter(lv: Level) -> ICER.Emitter:
	for o: ZoneObject in lv.zone_objects:
		if o is ICER.Emitter:
			return o
	return null


static func _player_z(p: Player) -> int:
	var z := _total_z(p)
	for child: Node in p.get_children():
		if child is PlayerAnimator:
			var anim := child as PlayerAnimator
			if anim.sprite != null:
				z = maxi(z, _total_z(anim.sprite))
	return z


func test_bloque_de_hielo_delante_en_ambos_actos() -> Variant:
	var bad := ""
	var dists := {}
	for act: int in [1, 2]:
		var scene: Node2D = (load(ACT_SCENES[act]) as PackedScene).instantiate()
		scene.setup(VIEW, true, InputSource.new())
		scene.flush_staged_setup()
		var lv: Level = scene.level
		var p: Player = scene.player
		var view: LevelObjectsView = scene.objects_view
		var block := _find_block(lv)
		var emitter := _find_emitter(lv)
		if block == null or emitter == null:
			bad += "acto %d: falta Block o Emitter; " % act
			scene.free()
			AudioCatalog.set_zone("")
			continue
		if not block.extra_handles().has(ICER.BLOCK_HANDLE):
			bad += "acto %d: extra_handles no incluye %d; " % [act, ICER.BLOCK_HANDLE]
		var key := "iceblock_%d" % p.get_instance_id()
		for cid: int in CHARACTERS:
			p.character = CharacterFactory.create(cid)
			p.reset_abilities()
			p.dead = false
			p.gone = false
			p.drowning = false
			p.shield = PlayerHealth.SHIELD_NONE
			if p.frozen:
				PlayerFreeze.thaw(p)
			block.held.clear()
			var puff := ICER.Puff.new()
			puff.x_sub = p.pixel_x() << C.SUBPIXEL_SHIFT
			puff.y_sub = p.pixel_y() << C.SUBPIXEL_SHIFT
			puff.age = 0
			emitter.slots[0] = puff
			block.step(lv)
			emitter.slots[0] = null
			view.tick()
			var e: LevelSpriteLayer.Entry = view._entries.get(key)
			if e == null or e.sprite == null:
				bad += "acto %d cid %d: sin sprite de bloque; " % [act, cid]
				continue
			var sp := e.sprite
			if not sp.visible or sp.texture == null:
				bad += "acto %d cid %d: visible=%s tex=%s; " % [act, cid, sp.visible, sp.texture != null]
			var sp_z := _total_z(sp)
			var p_z := _player_z(p)
			if sp_z <= p_z:
				bad += "acto %d cid %d: z bloque %d <= z jugador %d; " % [act, cid, sp_z, p_z]
			var dist := sp.global_position - p.global_position
			var dkey := cid
			if dists.has(dkey):
				if dists[dkey] != dist:
					bad += "acto %d cid %d: distancia %s != acto 1 %s; " % [act, cid, dist, dists[dkey]]
			else:
				dists[dkey] = dist
			PlayerFreeze.thaw(p)
			block.step(lv)
			view.tick()
			var e_after: LevelSpriteLayer.Entry = view._entries.get(key)
			if e_after != null and e_after.sprite != null and e_after.sprite.visible:
				bad += "acto %d cid %d: sigue visible al descongelar; " % [act, cid]
		scene.free()
		AudioCatalog.set_zone("")
	return true if bad.is_empty() else bad
