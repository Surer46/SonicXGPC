class_name PlayerFreeze
extends RefCounted
## Jugador encerrado en hielo (A392). Mientras lo está queda oculto y un golpe
## lo empuja sin quitarle anillos ni escudo. Funciones estáticas sobre un Player:
## el estado vive en el jugador. Cuánto dura lo decide quien lo congela.

const C = preload("res://engine/physics_constants.gd")


## Encierra a p. Si el golpe cuenta, además lo empuja hacia atrás.
static func freeze(p: Player) -> void:
	if CosmicOrders.run(p, CosmicOrders.Kind.CONGELA) != CosmicOrders.NONE:
		return
	p.frozen = true
	if PlayerHealth.can_be_hurt(p):
		knock_back(p)


## Retroceso hacia el lado contrario al que mira, con la rutina de herido.
static func knock_back(p: Player) -> void:
	if p.dead or p.hurt:
		return
	# Antes que hurt: así el retroceso no suena a daño.
	p.ice_knocked = true
	p.hurt = true
	p.reset_on_floor()
	p.grounded = false
	p.xsp = C.ICE_KNOCK_X_VEL if p.facing_left else -C.ICE_KNOCK_X_VEL
	p.ysp = C.ICE_KNOCK_Y_VEL
	p.gsp = 0


## Saca a p del hielo. Sin efecto si no estaba congelado.
static func thaw(p: Player) -> void:
	if not p.frozen:
		return
	p.frozen = false
