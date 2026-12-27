class_name LevelObjectLooks
extends RefCounted
## Qué animación, capa o imagen le toca a un objeto del motor según su estado.
## Solo lee la simulación.

## Solo para leer las animaciones del resorte (nombres de estado).
const C = preload("res://engine/physics_constants.gd")

## Rana escondida (Mantis Badnik). #1624 (inicio del cuadro) hace code=61 [1] y
## code=57 (Bring to Front, como en player_effects.gd). HIPÓTESIS: code=61 es
## "Move to Layer" (ningún documento del repo lo confirma, pero [1] y [2]
## coinciden con las capas del layout). Los números de capa de Fusion empiezan
## en 1: [1] es la capa 0 (Level (Low), z -3), así que la rana queda delante
## del decorado Low y detrás del terreno Middle, metida en la tierra.
## #1650 la pasa a [2] (capa 1, Middle, z -2) con code=58 (Send to Back) solo
## cuando AltVal 0:A > -8; A empieza en -12 y sube 0.4 por tick, así que sigue
## escondida los primeros ticks del salto y sale del suelo a los 2/3 de la
## velocidad inicial. Desde ahí y al aterrizar se dibuja como el resto.
const FROG_HIDDEN_Z := -3
## ysp de la rana en Low: A > -8 con A = ysp * 3 / 256 da ysp > -682.67. El
## port sube 34 por tick desde -1024, así que sigue escondida con ysp = -684
## (11.º tick del salto, contando el del salto) y sale en el 12.º (ysp = -650).
const FROG_HIDDEN_YSP := -682

# --- Estados con animación propia (DECISIONES.md, A21: tabla de citas) -------
## Resorte disparado: F9 #1229 / #1238, F10 #1143 / #1152 / #1153.
const ANIM_SPRING_FIRED := 1
## Motobug: #2182 parado, #2183 arranca, #2188 vuelve a 0 al acabar la 2.
const ANIM_MOTOBUG_STOPPED := 1
const ANIM_MOTOBUG_RESUME := 2
## Mantis: #1649 en el suelo, #1632 / #1648 ataque, #1645 / #1646 salto.
const ANIM_FROG_LANDED := 1
const ANIM_FROG_ATTACK := 2
const ANIM_FROG_JUMP := 5
## Buzzbomber: #1279 / #1281 vuelo, #1280 disparo.
const ANIM_BUZZ_FLY := 1
const ANIM_BUZZ_FIRE := 6
## Crabmeat: #1304 camina, #1305 pausa de disparo.
const ANIM_CRAB_WALK := 1
const ANIM_CRAB_FIRE := 6
## Shooter bot: #1705 dispara (#1706 vuelve a 0).
const ANIM_SHOOTER_FIRE := 6
## Asteron: #2191 armado.
const ANIM_ASTERON_ARMED := 1
## Conejos saltando: A1 #1666-#1669, #1687-#1690; A2 #326-#329.
const ANIM_RABBIT_JUMP := 1
## Butterfly: #1678 ataque (vertical, aguijón abajo).
const ANIM_BUTTERFLY_ATTACK := 6

## BadnikProjectile.object_name -> object_handle.
const PROJECTILE_HANDLES := {
	"crabmeat_shot": 352,   # Badnik_Crabmeat_Bullet
	"buzzbomber_shot": 416, # Badnik_Buzzbomber_Bullet
	"shooter_bullet": 1142, # Shooterbullet
	"crabice": 1539,        # crabice (A374)
	"crabfire": 1562,       # crabfire (A374)
}
## Lengua de la Mantis: frogtongueleft / frogtongueright (#1633 / #1634).
const HANDLE_TONGUE_LEFT := 989
const HANDLE_TONGUE_RIGHT := 1033
## Flechas del Asteron, por signo de la velocidad: stararrowup, stararrowl,
## stararrowr, stararrowdl y stararrowdr.
const HANDLE_ARROW_UP := 1080
const HANDLE_ARROW_LEFT := 908
const HANDLE_ARROW_RIGHT := 912
const HANDLE_ARROW_DOWN_LEFT := 916
const HANDLE_ARROW_DOWN_RIGHT := 907


static func spring_anim(s: Spring) -> int:
	# ESTIMADO: resortes horizontales y hacia abajo y duración del disparo
	# (DECISIONES.md, A21).
	# El resorte dice si está disparado con su animación de Obj41.
	var fired := s.anim == C.SPRING_ANIM_V_FIRE or s.anim == C.SPRING_ANIM_H_FIRE \
		or s.anim == C.SPRING_ANIM_D_FIRE
	return ANIM_SPRING_FIRED if fired else LevelSpriteLayer.ANIM_BASE


## z de un badnik: la rana sigue en Low (#1624) hasta que el salto la saca del
## suelo (#1650, ysp > FROG_HIDDEN_YSP); después vuelve a su capa del layout.
static func badnik_z(b: Badnik) -> int:
	if b is Frog:
		var f := b as Frog
		if not f.jumped or f.ysp <= FROG_HIDDEN_YSP:
			return FROG_HIDDEN_Z
	return LevelSpriteLayer.Z_FROM_LAYER


## e = sprite del badnik (null si todavía no existe).
static func badnik_anim(b: Badnik, e: LevelSpriteLayer.Entry) -> int:
	var base := LevelSpriteLayer.ANIM_BASE
	if b is Motobug:
		if (b as Motobug).stopped():
			return ANIM_MOTOBUG_STOPPED
		# #2183 / #2188: la 2 solo al arrancar; se recuerda en la vista.
		if e != null and (e.anim == ANIM_MOTOBUG_STOPPED or (e.anim == ANIM_MOTOBUG_RESUME and not e.finished)):
			return ANIM_MOTOBUG_RESUME
		return base
	if b is Frog:
		var f := b as Frog
		if not f.jumped:
			return base
		if not f.landed:
			return ANIM_FROG_JUMP
		return ANIM_FROG_ATTACK if f.attacking else ANIM_FROG_LANDED
	if b is Buzzbomber:
		return ANIM_BUZZ_FIRE if (b as Buzzbomber).state == Buzzbomber.State.FIRING else ANIM_BUZZ_FLY
	if b is Crabmeat:
		return ANIM_CRAB_FIRE if (b as Crabmeat).paused() else ANIM_CRAB_WALK
	if b is ShooterBot:
		return ANIM_SHOOTER_FIRE if (b as ShooterBot).firing else base
	if b is BouncyRabbitBase:
		return ANIM_RABBIT_JUMP if (b as BouncyRabbitBase).jump_anim else base
	if b is SpikerA:
		return (b as SpikerA).anim_id
	if b is SpikerB:
		return (b as SpikerB).anim_id
	if b is FireIceCrab:
		return (b as FireIceCrab).anim_id
	if b is Asteron:
		return ANIM_ASTERON_ARMED if (b as Asteron).armed else base
	if b is Butterfly:
		return ANIM_BUTTERFLY_ATTACK if (b as Butterfly).attacking else base
	return base


static func projectile_handle(p: BadnikProjectile) -> int:
	if p is Frog.Tongue:
		return HANDLE_TONGUE_LEFT if (p as Frog.Tongue).pull_xsp > 0 else HANDLE_TONGUE_RIGHT
	if p.object_name == "asteron_arrow":
		if p.ysp < 0:
			return HANDLE_ARROW_UP
		if p.ysp == 0:
			return HANDLE_ARROW_LEFT if p.xsp < 0 else HANDLE_ARROW_RIGHT
		return HANDLE_ARROW_DOWN_LEFT if p.xsp < 0 else HANDLE_ARROW_DOWN_RIGHT
	return PROJECTILE_HANDLES.get(p.object_name, -1)
