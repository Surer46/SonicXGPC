class_name LayerSwitcher
extends LevelObject
## Cambiador de capa de Final Fall (objetos LayerChange_To0 / _To1 /
## _Switch del .mfa; bloque A6). Se porta el comportamiento del ORIGINAL
## (eventos #514-#517 del frame), no el Obj03 de Sonic 2:
##   #514  Player solapa LayerChange_To0                 -> capa 0 (A)
##   #515  Player solapa LayerChange_To1                 -> capa 1 (B)
##   #516  Player solapa LayerChange_Switch y XSpeed > 0 -> capa 1 (B)
##   #517  Player solapa LayerChange_Switch y XSpeed < 0 -> capa 0 (A)
## "Solapa" es la colisión de cajas de Fusion: la caja del Player (28x28 con
## hotspot (14, 14)) contra el rectángulo del cambiador (16x48, hotspot (0, 0)),
## con área común > 0. Corre cada frame de solape (no solo al entrar); con
## XSpeed == 0 el Switch no cambia nada. Los eventos se evalúan en orden, así
## que si un jugador solapa varios cambiadores gana el último que aplique
## (#517 > #516 > #515 > #514). Plan B (Obj03 de S2) anotado para Zuy en la
## entrega A6.
##
## "XSpeed" (A30) es Player_MovementValues B: la velocidad SOBRE EL SUELO (gsp)
## con el jugador apoyado y xsp en el aire. En el techo de un loop gsp sigue
## siendo positiva aunque xsp sea negativa; con xsp el Switch dejaba la capa A,
## la bajada izquierda (solo capa B) no existía y el jugador quedaba encerrado
## en el loop.

const C = preload("res://engine/physics_constants.gd")

## to_layer del layout: 0 = To0, 1 = To1, -1 = Switch (null en el JSON).
var to_layer := -1
## Rectángulo del cambiador en píxeles (esquina superior izquierda y tamaño).
var rect := Rect2i()


static func create(p_id: int, p_name: String, r: Rect2i, p_to_layer: int) -> LayerSwitcher:
	var s := LayerSwitcher.new()
	s.id = p_id
	s.object_name = p_name
	s.kind = "layer_switcher"
	s.rect = r
	s.x = r.position.x + r.size.x / 2
	s.y = r.position.y + r.size.y / 2
	s.width_pixels = r.size.x / 2
	s.to_layer = p_to_layer
	return s


## Caja del Player de Fusion para el jugador p.
static func player_box(p: Player) -> Rect2i:
	return Rect2i(p.pixel_x() - C.FUSION_PLAYER_BOX_HALF, p.pixel_y() - C.FUSION_PLAYER_BOX_HALF,
		C.FUSION_PLAYER_BOX_SIZE, C.FUSION_PLAYER_BOX_SIZE)


## Eventos #514-#517 para el jugador p, en el orden del original.
static func apply_all(p: Player, switchers: Array) -> void:
	var box := player_box(p)
	var touched := []
	for s: LayerSwitcher in switchers:
		if s.rect.intersects(box):
			touched.append(s)
	if touched.is_empty():
		return
	for s: LayerSwitcher in touched:      # #514
		if s.to_layer == 0:
			p.collision_layer_index = LevelCollisionMap.Layer.A
	for s: LayerSwitcher in touched:      # #515
		if s.to_layer == 1:
			p.collision_layer_index = LevelCollisionMap.Layer.B
	var b := speed_b(p)
	for s: LayerSwitcher in touched:      # #516
		if s.to_layer == -1 and b > 0:
			p.collision_layer_index = LevelCollisionMap.Layer.B
	for s: LayerSwitcher in touched:      # #517
		if s.to_layer == -1 and b < 0:
			p.collision_layer_index = LevelCollisionMap.Layer.A


## Player_MovementValues B: gsp apoyado, xsp en el aire. Apoyado y con gsp 0,
## xsp también es 0 en el juego (Obj01_Traction).
static func speed_b(p: Player) -> int:
	return p.gsp if p.grounded and p.gsp != 0 else p.xsp
