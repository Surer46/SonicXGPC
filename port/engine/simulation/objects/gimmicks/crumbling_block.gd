class_name CrumblingBlock
extends LevelObject
## Bloque que se desploma al pisarlo (Active 74 de Final Fall 1, bloque A11).
##
## Eventos del original (frame 9, Grupo 221 #2152-#2157; calificador [14] ->
## sólido por todos lados mientras Flag 0 está OFF):
## - #2152: jugador en el suelo encima y Flag 1 OFF -> Flag 1 ON (activado).
## - #2153: Flag 1 ON y toca terreno (backdrop) -> explota y se destruye.
## - #2154: Flag 1 ON -> AltVal A += 1.
## - #2155: AltVal A > 60 -> Flag 0 ON (pierde solidez) y Y += (A - 60) / 4.
## - #2156: AltVal A > 60 y Y > borde inferior visible + 150 -> se destruye.
## - #2157: AltVal A > 60 -> Sample('39lo'), una vez (aquí, una por plataforma).

## Se rompió contra el terreno (#2153). Aviso para dibujar sus trozos.
signal shattered(block: CrumblingBlock)

const C = preload("res://engine/physics_constants.gd")

var triggered := false
var solid := true
var timer := 0


static func create(p_id: int, p_name: String, px: int, py: int) -> CrumblingBlock:
	var cb := CrumblingBlock.new()
	cb.id = p_id
	cb.object_name = p_name
	cb.kind = "platform"
	cb.x = px
	cb.y = py
	cb.spawn_x = px
	cb.spawn_y = py
	cb.width_pixels = C.CRUMBLING_BLOCK_WIDTH_PIXELS
	return cb


func reset_spawn() -> void:
	super.reset_spawn()
	triggered = false
	solid = true
	timer = 0
	active = true


func step(level: Node) -> void:
	if not loaded or not active:
		return

	if triggered:
		# #2153: al tocar terreno se destruye.
		var map: LevelCollisionMap = level.collision_map
		if map != null:
			var d := TileSensor.object_floor_dist(map, LevelCollisionMap.Layer.A, x, y, C.CRUMBLING_BLOCK_Y_RADIUS)
			if d <= 0:
				_release_all(level)
				active = false
				shattered.emit(self)
				return
		# #2154: cuenta ticks desde que se pisó.
		timer += 1
		# #2155: pasado el retardo pierde solidez y cae (A - 60) / 4 px/tick.
		if timer > C.CRUMBLING_BLOCK_DELAY:
			if solid:
				solid = false
				_release_all(level)
				request_sound(level, ObjectSampleNames.CRUMBLING_BLOCK_FALL)
			y += (timer - C.CRUMBLING_BLOCK_DELAY) / C.CRUMBLING_BLOCK_FALL_DIV
			# #2156: fuera del borde inferior de cámara + 150 -> se destruye.
			if level.camera != null:
				var bottom: int = level.camera.cam_y + level.camera.screen_size().y + C.CRUMBLING_BLOCK_DESTROY_MARGIN
				if y > bottom:
					active = false
					return

	if solid:
		var d1 := width_pixels + C.PLATFORM_SOLID_EXTRA_W
		var d2 := C.CRUMBLING_BLOCK_Y_RADIUS
		var d3 := C.CRUMBLING_BLOCK_Y_RADIUS + C.PLATFORM_SOLID_EXTRA_D3
		var just_triggered := false
		for p: Player in level.players:
			SolidObject.solid_always(self, p, d1, d2, d3)
			if not triggered and is_standing(p) and p.grounded:
				triggered = true
				just_triggered = true
		if just_triggered:
			# #2152/#2154: en Fusion Flag 1 ON y AltVal A += 1 ocurren en el mismo tick.
			timer += 1


func _release_all(level: Node) -> void:
	for p: Player in level.players:
		if is_standing(p) and p.standing_on == self:
			p.on_object = false
			p.standing_on = null
			p.grounded = false
		if is_pushing(p):
			p.pushing = false
	_standing.clear()
	_pushing.clear()
