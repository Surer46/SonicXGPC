class_name AnimationSpeed
extends RefCounted
## Velocidad de las animaciones del jugador: la del original (acción a=19) y el
## ritmo de Sonic 3. Solo lee el jugador. PlayerAnimator elige la animación y
## avanza las imágenes.

const C = preload("res://engine/physics_constants.gd")

## Peel-out: velocidades de referencia del original para las animaciones de la
## carga (ver PEELOUT_ANIM_* en PlayerAnimator); las piernas van al ritmo de
## anim_ticks (A31 / A31b).
const PEELOUT_WALK_SPEED_DIV := 4
const PEELOUT_WALK_SPEED_BASE := 20
const PEELOUT_RUN_SPEED := 70

## Truco en tabla: el evento baja la velocidad de la animación 37 (A2 #308).
const BOARD_TRICK_SPEED := 15

# --- Velocidad dinámica del original (acción a=19, F9 E#938..E#942) --------
## Velocidad = base + Int(B) * factor, con B = |gsp| en px/tick.
const WALK_SPEED_BASE := 7      # Y==1 (y Y==8): 7 + Int(B)*5
const WALK_SPEED_FACTOR := 5
const RUN_SPEED_BASE := 17      # Y==2: 17 + Int(B)*2 (también la anim 29)
const RUN_SPEED_FACTOR := 2
const ROLL_SPEED_BASE := 20     # Y==3: 20 + Int(B)*3
const ROLL_SPEED_FACTOR := 3
const SPINDASH_SPEED_FACTOR := 4  # Y==7: Int(J)*4
## J = byte alto de spindash_counter (0..8: cada salto suma $200, tope $800).
## ESTIMADO: la escala de J en Sonic Worlds no está documentada; con J = 0 la
## fórmula da velocidad 0 (spindash congelado), y entonces se usa la
## velocidad del JSON (anim 13: 20). Ver la entrega A10.

# --- Ritmo de las animaciones (A31 / A31b / A285 / A286, docs/DECISIONES.md) --
## Mínimo entre el ritmo del original y Sonic_Animate de Sonic 3.
## Caminar, correr, carrera rápida y peel-out: (max(0, $800 - |gsp|) >> 8) + 1,
## con |gsp| entero en subpíxeles; el peel-out usa la velocidad de sus piernas
## pasada a subpíxeles. Bola: (max(0, $400 - |gsp|) >> 8) + 1.
## Spindash: 1 tick por imagen siempre.
## Cuando el original (anim_speed) es más rápido, anim_ticks devuelve 0 y se usa
## el acumulador de Fusion. Es el mismo ritmo en ANIMATION = SMOOTH y CLASSIC.
const PACE_BASE_TICKS := 8
const PACE_ROLL_BASE_TICKS := 4
const PACE_MIN_TICKS := 1
const PACED_ANIMS: Array[int] = [PlayerAnimator.ANIM_WALK, PlayerAnimator.ANIM_RUN,
		PlayerAnimator.ANIM_RUN_FAST]
## Sonic 3 (AniSonic01) gasta 4 imágenes por ciclo de carrera; la nuestra
## (animación 2) tiene las que traiga el JSON. El ciclo completo dura lo mismo:
## 4 imágenes de Sonic 3 por la espera de sonic3_ticks.
const PACE_RUN_CYCLE_IMAGES := 4
## La bola clásica (Sonic 2 / original) tiene 8 imágenes por vuelta. Cuando una
## sustitución trae otro número (p. ej. Sonic demo 2007: 12), la vuelta dura lo
## mismo que con 8 imágenes.
const PACE_ROLL_CYCLE_IMAGES := 8


## Int(B) del original: |gsp| en píxeles por tick (entero).
static func speed_px(p: Player) -> int:
	return absi(p.gsp) >> C.SUBPIXEL_SHIFT


## Espera de Sonic 3 (Animate_Sonic, loc_1275A y loc_12A5E) con la velocidad
## entera en subpíxeles: (max(0, base - |velocidad|) >> 8) + 1 ticks.
static func sonic3_ticks(base_px: int, speed_subpx: int) -> int:
	var base_subpx := base_px << C.SUBPIXEL_SHIFT
	return (maxi(0, base_subpx - absi(speed_subpx)) >> C.SUBPIXEL_SHIFT) + PACE_MIN_TICKS


## Ticks por imagen en el ritmo de Sonic 3 (A31 / A31b / A285 / A286); 0 si la
## animación va con la velocidad de anim_speed (una animación sin ese ritmo, o
## cuando el ritmo del original es más rápido que la fórmula). En ANIM_RUN es
## la espera de Sonic 3 (4 imágenes por ciclo): run_speed la reparte entre las
## imágenes reales de la animación.
static func anim_ticks(p: Player, index: int, data_speed := 0) -> int:
	if index == PlayerAnimator.ANIM_SPINDASH:
		return PACE_MIN_TICKS
	if index == PlayerAnimator.ANIM_ROLL:
		var roll_formula := sonic3_ticks(PACE_ROLL_BASE_TICKS, p.gsp)
		return _min_with_classic(roll_formula, p, index, data_speed)
	if not PACED_ANIMS.has(index):
		return 0
	var speed_subpx := p.gsp
	if _is_charging_peelout(p):
		speed_subpx = peelout_leg_speed_px(p.character.pose_ticks()) << C.SUBPIXEL_SHIFT
	var formula := sonic3_ticks(PACE_BASE_TICKS, speed_subpx)
	return _min_with_classic(formula, p, index, data_speed)


## Velocidad del acumulador para ANIM_RUN (A286): el ciclo completo de
## frame_count() imágenes nuestras dura lo mismo que el de Sonic 3, 4 imágenes
## de la espera de sonic3_ticks. Redondeada al entero más cercano y con tope
## SPEED_MAX; si queda por debajo del original de Fusion, manda el original.
static func run_speed(p: Player, data_speed: int, frame_count: int) -> int:
	var speed_subpx := p.gsp
	if _is_charging_peelout(p):
		speed_subpx = peelout_leg_speed_px(p.character.pose_ticks()) << C.SUBPIXEL_SHIFT
	var wait := sonic3_ticks(PACE_BASE_TICKS, speed_subpx)
	var speed := 0
	if wait > 0 and frame_count > 0:
		speed = roundi(float(PlayerAnimator.FRAME_STEP) * float(frame_count)
				/ float(PACE_RUN_CYCLE_IMAGES * wait))
	speed = clampi(speed, 0, PlayerAnimator.SPEED_MAX)
	var classic_speed := clampi(anim_speed(p, PlayerAnimator.ANIM_RUN, data_speed), 0,
			PlayerAnimator.SPEED_MAX)
	return maxi(speed, classic_speed)


## Paso racional (numerador, denominador) para ANIM_ROLL cuando frame_count
## difiere de PACE_ROLL_CYCLE_IMAGES (p. ej. 12 cuadros en vez de 8): mantiene
## la misma duración de vuelta que con 8 imágenes a cualquier velocidad.
static func roll_step(p: Player, data_speed: int, frame_count: int) -> Vector2i:
	var ticks := anim_ticks(p, PlayerAnimator.ANIM_ROLL, data_speed)
	if ticks > 0:
		return Vector2i(frame_count, PACE_ROLL_CYCLE_IMAGES * ticks)
	var classic_speed := clampi(anim_speed(p, PlayerAnimator.ANIM_ROLL, data_speed), 0,
			PlayerAnimator.SPEED_MAX)
	return Vector2i(classic_speed * frame_count,
			PlayerAnimator.FRAME_STEP * PACE_ROLL_CYCLE_IMAGES)


## Regla de Zuy (A31b): nunca más lento que el original. Devuelve formula si
## formula <= FRAME_STEP / velocidad_clásica, o 0 para usar el acumulador clásico.
static func _min_with_classic(formula: int, p: Player, index: int, data_speed: int) -> int:
	var classic_speed := clampi(anim_speed(p, index, data_speed), 0, PlayerAnimator.SPEED_MAX)
	if classic_speed > 0 and formula * classic_speed > PlayerAnimator.FRAME_STEP:
		return 0
	return formula


static func _is_charging_peelout(p: Player) -> bool:
	return p.character.pose() == CharacterMoves.Pose.PEELOUT_CHARGE


## Peel-out como Sonic CD (ESTIMADO): gsp es 0 durante la carga; las piernas
## siguen una velocidad que sube hasta la de salida con la carga llena. Int(px).
static func peelout_leg_speed_px(counter: int) -> int:
	var charge := mini(counter, C.PEELOUT_CHARGE_TICKS)
	return charge * (C.PEELOUT_SPEED >> C.SUBPIXEL_SHIFT) / C.PEELOUT_CHARGE_TICKS


## Velocidad de la animación este tick: la dinámica del original (a=19) en
## caminar, correr, rodar y spindash; la del JSON en las demás. En caminar y
## correr es la referencia con la que _min_with_classic decide si manda el
## acumulador de Fusion (ver anim_ticks).
static func anim_speed(p: Player, index: int, data_speed: int) -> int:
	if _is_charging_peelout(p):
		# Carga (gsp = 0): velocidad por CS.G (#42/#43); la anim 29 no la cambia.
		if index == PlayerAnimator.ANIM_WALK:
			return p.character.pose_ticks() / PEELOUT_WALK_SPEED_DIV + PEELOUT_WALK_SPEED_BASE
		if index == PlayerAnimator.ANIM_RUN:
			return PEELOUT_RUN_SPEED
		return data_speed
	var b := speed_px(p)
	match index:
		PlayerBoard.POSE_TRICK:
			return BOARD_TRICK_SPEED
		PlayerAnimator.ANIM_WALK:
			return WALK_SPEED_BASE + b * WALK_SPEED_FACTOR
		PlayerAnimator.ANIM_RUN, PlayerAnimator.ANIM_RUN_FAST:
			return RUN_SPEED_BASE + b * RUN_SPEED_FACTOR
		PlayerAnimator.ANIM_ROLL:
			return ROLL_SPEED_BASE + b * ROLL_SPEED_FACTOR
		PlayerAnimator.ANIM_SPINDASH:
			var j := p.spindash_counter >> C.SPINDASH_CHARGE_INDEX_SHIFT
			var s := j * SPINDASH_SPEED_FACTOR
			return s if s > 0 else data_speed
	return data_speed
