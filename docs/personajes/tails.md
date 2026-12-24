# Ficha de Tails: original (Final Fall 1) y Sonic 3 & Knuckles

Solo datos verificados en `.scratch/ref_personajes/f9-all.txt` (Final Fall 1), `.scratch/ref_personajes/s3k.asm` (S3K) y `port/engine/physics_constants.gd`. Velocidades en **px/tick** y en **subpíxeles (1/256 px/tick)** a 60 ticks/s. Lo no confirmado en fuente se marca **SIN CONFIRMAR**.

Identificador de personaje en el original: **`GlobalVal(1:B)`** (`0` = Sonic, `1` = Tails, `2` = Knuckles; ver #318-#320, #997-#1002, #2401-#2403). Al iniciar el acto se copia a `Player_MovementValues.A` (`#231`). En contraste, **`Player_Others.A`** es la bandera de modo Super (`0` = normal, `1` = Super; ver #328, #2242-#2243, #2324).

Variables de `f9-all.txt` usadas aquí:
- `Player_MovementValues`: `A` = personaje, `B` = vel. X / suelo, `C` = tope X, `D` = tope aire X(?), `E` = aceleración, `F` = desaceleración, `G` = vel. Y, `H` = tope caída/misc., `I` = gravedad, `J` = factor rodado(?), `L` = en suelo (`1`/`0`), `M` = estado (`1` aire, `6` rodando, `20` vuelo Tails, `49` walljump), `Q` = orientación (`1`/`-1`), `S` = puede girar, `X`/`Y` = posición, `Z` = en bola/ataque (`1`/`0`), `AA` = flight cancel (#2356).
- `Player_ActionValuesA`: `A` = fuerza salto, `B` = tope al soltar salto, `C` = saltando (`1`), `T` = tope X al batir colas, `U` = tope vel. caída en vuelo, `V` = vel. Y mínima de impulso, `W` = gravedad efectiva en vuelo, `X` = impulso Y por tick al batir colas, `Y` = contador de vuelo, `Z` = duración máxima del vuelo.
- `Player_ActionValuesB`: `A` = fase de impulso en vuelo (`1` subiendo, `0` cayendo).
- `Player_Others`: `A` = modo Super (`1`/`0`), `H` = bajo el agua (`1`/`0`), `Y` = índice de animación lógica.

## 1. Medidas (solo diferencias respecto a Sonic)

| Medida | Original (FF1) | Sonic 3 (`s3k.asm`) | Port de Sonic (`physics_constants.gd`) |
| --- | --- | --- | --- |
| Radio X / Y de pie (px) | Sensores fijos iguales a Sonic: `BottomBig` +13, `TopBig` -13, `Left/RightBig` ±12 (#318-#319) | `x=9`, `y=15` (`30/2`, `Tails_Init` L26143) | `x=9`, `y=19` (`SONIC_WIDTH/HEIGHT_RADIUS`) |
| Radio X / Y en bola (px) | Igual que de pie (sensores no cambian en #319) | `x=7`, `y=14` (`28/2`, `Tails_Jump` L28605) | `x=7`, `y=14` (`SONIC_ROLL_*_RADIUS`) |
| Desplazamiento Y al rodar/saltar | **SIN CONFIRMAR** (sin cambio de sensor) | `y_pos += 1` (`15 - 14`, `Tails_Jump` L28612) | `y_pos += 5` (`ROLL_Y_SHIFT`) |
| Tope X suelo normal | `5` (`1280`) (#334) — Sonic: `6` (`1536`) (#326) | `6` (`$600` = `1536`, `Tails_Init` L26152) | `6` (`TOP_SPEED = 1536`) |
| Tope X zapatillas | `6.5` (`1664`) (#335) — Sonic: `7.5` (#327) | **SIN CONFIRMAR** en el tramo leído | `12` (`SHOES_TOP_SPEED = 0xC00`) |
| Tope X Super | `7` (`1792`) (#336) — Sonic: `9` (#328) | `8` (`$800` = `2048`, `Tails_Transform` L28720) | N/A |
| Acel. zapatillas (aire/seco) | `0.075` (`19.2`) (#335) — Sonic: `0.085` (#327) | **SIN CONFIRMAR** en el tramo leído | `0x18` (`24`, `SHOES_ACCEL`) |
| Desacel. seco | `0.20312` (`52`) (#334-#336) — Sonic: `0.3` normal / `0.22` zapatillas o Super (#326-#328) | `0.5` (`$80` = `128`, `Tails_Init` L26154) | `0.5` (`DECEL = 128`) |
| Fuerza salto (seco) | `-6.22` (`-1592`) (#334) — Sonic: `-6.52` (#326) | `-6.5` (`-$680` = `-1664`, `Tails_Jump` L28575) | `6.5` (`JUMP_FORCE = 1664`) |
| Gravedad (seco / agua) | `0.21875` (`56`) / `0.10938` (`28`) (#334, #337) — igual que Sonic | `0.21875` (`$38` = `56`) / neto `0.0625` (`$10` = `16`, resta `$28`, `Tails_Spin_Freespace` L27811) | `56` / `16` (`GRAVITY` / `UW_GRAVITY`) |
| Acel. agua (normal / zapatillas) | `0.0234` (`6`) / `0.03` (`7.68`) (#337-#338) — Sonic: `0.0234` (#329-#330) | **SIN CONFIRMAR** en el tramo leído | `6` (`UW_ACCEL`) |
| Tope X agua (zapatillas) | `5` (`1280`) (#338) — Sonic: `4` (#330) | **SIN CONFIRMAR** en el tramo leído | `3` (`UW_TOP_SPEED = 768`) |
| Fuerza salto agua | `-4.4` (`-1126`) (#337) — igual que Sonic | `-3.5` (`-$380` = `-896`, `Tails_Jump` L28578) | `3.5` (`UW_JUMP_FORCE = 896`) |

## 2. Habilidades

### 2.1 Volar (en aire)

- **Original (FF1), activación (`#590`, G75):** en el aire (`M == 1`), `Player_MovementValues.A == 1` y pulsación nueva de salto (`Player_Input.K == 1`). Pasa a `M = 20`, `S = 1`, `Player_ActionValuesA.Y = 0`, `Player_ActionValuesB.A = 0` y desactiva G75.
- **Original, cada tick (G88, `#728-#741`):**
  - Si `Y < Z` (`300` ticks = 5 s, `#334`): `Y += 1` (`#734`), animación lógica `20` (o `22` en agua).
  - Con `Y < Z`, botón de salto pulsado (`K == 1`) y `B.A == 0`: recorta vel. X a `±T` = `±3.7` (`±947` subpx) y pone `B.A = 1` (`#733`).
  - Mientras `B.A == 1`, `G > V` (`-2.2` = `-563`) y sin techo (`Player_SensorTopBig.Z == 0`): `G += X` (`-0.3` = `-77` subpx/tick²) (`#736`). Termina impulso si `G < V` o toca techo (`#737-#738`).
  - Siempre en G88: `G = min(G - I + W, U)` (`#739`). En seco: resta gravedad normal `I = 0.21875` (`56`) y suma `W = 0.09` (`23` subpx/tick²), con tope de caída `U = 2.5` (`640`) o **`4` (`1024`) cansado** (G242 `#2338-#2339`).
  - **Cansancio:** al llegar `Y >= Z` (`300` ticks), animación lógica `21` (seco) o `23` (agua), `B.A = 0` (`#730`, `#732`, `#735`), sin nuevos impulsos.
  - **Terminar:** al aterrizar (`L == 1`), `M = 0`, `S = 1` (`#740`). **Flight cancel** opcional por INI (`G247`, `#2356-#2358`, `#2361-#2362`): si `flight cancel == 1` y se pulsa `joystick(32)`, pone `AA = 1`, `G = 0`, `M = 6` (bola).
  - **Daño en vuelo:** con `Y == 20`, `G <= 0` y `Player_SensorTopBig` solapando a **Mantis Badnik** (`#1658`), **Butterfly** (`#1682`) o **Boss (`Active 64`)** (`#2001`), daña al enemigo/jefe y pone `G = 3` (`768`).
  - **Sonidos (`G242`, `#2333-#2337`):** `Sound_TailsFly` en bucle cuando `Y == 20`; `Sound_TailsFlyTired` en bucle cuando `Y == 21` (y detiene `Sound_TailsFly`). Se detienen ambos si `M != 20` o bajo el agua (`H == 1`).
  - **Animaciones (`G105`, `#5150-#5180`):** `PlayerSkin_Tails` / `SuperTails`: `Y=20 → anim 19`, `Y=21 → anim 20`, `Y=22 → anim 22`, `Y=23 → anim 23`. `PlayerSkin_Tails'Tails` usa `anim 17` en las cuatro.
- **Sonic 3 (`s3k.asm`, `Tails_Test_For_Flight` L28661, `Tails_Move_FlySwim` L27632):**
  - **Activación:** en salto (`jumping == 1`), `y_vel >= -$400` (`-4` px/tick) o botón pulsado tras `double_jump_flag == 0`. Sale de bola (`Status_Roll` = 0, radios `9/15`, `y_pos += -1`), pone `double_jump_flag = 1`, `double_jump_property = (8*60)/2 = 240` (`$F0`).
  - **Cada tick:** si `(Level_frame_counter+1) & 1 != 0` y `double_jump_property > 0`, resta `1` → **480 ticks = 8 s** reales.
    - Si `double_jump_flag == 1`: suma gravedad `+$08` (`0.03125` px/tick² = `8` subpx/tick²). Pulsación nueva de A/B/C con `y_vel >= -$100` (`-1` px/tick) y `double_jump_property > 0` (y sin cargar a Sonic bajo el agua) pone `double_jump_flag = 2`.
    - Si `double_jump_flag >= 2`: si `y_vel >= -$100`, resta `-$20` (`-0.125` px/tick² = `-32` subpx/tick²) e incrementa `double_jump_flag`; al llegar a `$20` (30 ticks) o subir sobre `-$100`, vuelve a `double_jump_flag = 1`.
  - **Aire lateral y arrastre:** `Tails_InputAcceleration_Freespace` (L28370), misma aceleración y arrastre que Sonic en el aire.
  - **Techo del nivel:** si `y_pos <= Camera_min_Y_pos + $10` y `y_vel < 0`, `y_vel = 0` (L27688).
  - **Colisión con suelo/pared/techo:** `Tails_DoLevelCollision` (L28911); al tocar suelo aterriza como en el salto normal.
  - **Daño en vuelo (`Touch_Enemy`, L20932):** solo fuera del agua y si el ángulo del enemigo respecto a Tails cae en el sector superior (`((GetArcTan - $20) & $FF) < $40`). A jefes les invierte `x_vel`, `y_vel` y `ground_vel`.
  - **Sonidos (`Tails_Set_Flying_Animation`, L27720):** cada 16 ticks (`(Level_frame_counter+1 + 8) & $F == 0`) y visible en pantalla: `sfx_Flying` o `sfx_FlyTired` (si `double_jump_property == 0`).
  - **Animaciones:** `$20` (baja), `$21` (sube), `+$02` si carga a Sonic (`$22`/`$23`), `$24` (cansado).
  - **Escudo:** S3K no da habilidades de escudo a Tails (el vuelo ocupa el segundo botón de salto); el port actual excluye solo a Knuckles en `PlayerShieldMoves.try_start`.

### 2.2 Nadar (vuelo bajo el agua)

- **Original (FF1):** mismo grupo G88, con `Player_Others.H == 1`. Usa animaciones lógicas `22` (normal) y `23` (cansado) (`#731-#732`), sprites `22`/`23` (`#5168-#5180`). `G242` (`#2340-#2341`) fija tope de caída `U = 3.6` (`922`) cansado y `U = 2.5` (`640`) con energía. En `#2337` silencia ambos sonidos de vuelo bajo el agua. No hay lógica separada de velocidad X en agua para G88.
- **Sonic 3 (`s3k.asm`):** misma rutina `Tails_Move_FlySwim`. Bajo el agua: no recarga impulso si `Flying_carrying_Sonic_flag != 0` (L27676), **no daña enemigos por las colas** (L20935), no emite `sfx_Flying`/`sfx_FlyTired` (`loc_14914`), y usa animaciones `$25` (baja), `$26` (sube), `$27` (cargando), `$28` (cansado).

### 2.3 Las colas como sprite aparte (`PlayerSkin_Tails'Tails`)

- **Original (FF1):** objeto separado posicionado siempre en `(Player_MovementValues.X, Y)` (`#847`), con misma orientación `Q` (`#852-#853`), salvo en bola (`Y == 3`, siempre dirección `1`, `#854`) y rodando (`Y == 8`, según signo de `B`, `#855-#856`). Se rota al ángulo `Player_Others.X` (`#952`). Grupo **G227 (`#2227-#2239`)** lo muestra u oculta según la animación actual de `PlayerSkin_Tails`; en Super Tails copia su frame a `PlayerSkin_TailsSuperTails` (`#2241`).
  - Mapeo principal de animaciones en G105: de pie/espera → `0`, caminar/correr/frenar/salto/vuelo/herido/muerte → `17`, rodando/spindash/bola → `7`, mirando/agachado → `0`.
- **Sonic 3 (`s3k.asm`, `Obj_Tails_Tail` L30057):** objeto hijo que copia `angle`, `status`, `x_pos`, `y_pos`, `priority` del padre (`$30(a0)`). Tabla `Obj_Tails_Tail_AniSelection` (L30116): Walk/Run → `0`, Roll/Roll2 → `3` (Directional), Push → `9`, Wait/Duck → `1` (Swish), LookUp → `2` (Flick), Spindash → `7`, Stop → `8`, Hang2 → `$A`, Fly/Carry/Tired → `$B`, Fly2/Ascend → `$C`.

### 2.4 Llevar a otro jugador

- **Original (FF1):** **NO**. No hay referencias a llevar/agarrar a otro jugador (`carry`, `grab`, `Player2`, `Sound_Grab`) en `f9-all.txt`.
- **Sonic 3 (`s3k.asm`, `Tails_Carry_Sonic` L27262):** solo en modo Sonic & Tails (`Player_mode == 0`).
  - **Enganche (`loc_14534`):** tras agotar cooldown `1(a2)`, Sonic entra en caja `|dx| <= 16` (`+$10 < $20`), `dy` en `[$20, $30)` bajo Tails (invertido con gravedad reversa). Pone `object_control = 3`, `Status_InAir = 1`, `Flying_carrying_Sonic_flag = 1`, reproduce `sfx_Grab`.
  - **Transporte (`loc_14474`):** fija a Sonic en `(x_Tails, y_Tails + $1C)` (`+28` px), copia `facing`, `x_vel` y `y_vel` de Tails, anima `AniRaw_Tails_Carry` (`$90-$92`, 12 ticks por paso).
  - **Soltar:** si Sonic pulsa A/B/C → `y_vel = -$380` (`-896`), `x_vel = ±$200` (`±512`) si mantiene izq/der, cooldown `$12` (18 ticks) o `$3C` (60 ticks) si pulsa dirección; se convierte en bola. Si Tails rueda/spindash o Sonic recibe daño/cambia vel. externamente, se suelta con cooldown `$3C`.

## 3. Lo que Sonic tiene y Tails no (y al revés) en el original

- **Sonic sí / Tails no:** Peel Out (`#37`, exige `GlobalVal(1:B) == 0`), Wall Jump (`#595-#596`, `Player_MovementValues.A == 0`), Chaos Dash (`#717-#718`, `GlobalVal(1:B) == 0`).
- **Tails sí / Sonic no:** Vuelo/nado (`#590`, G88), colas como sprite aparte (`PlayerSkin_Tails'Tails`), Super Tails con `tailsbird` que destruye badniks cercanos (`#1662`, `#1685`, `#1718`, `#2175`, G227 `#2240-#2245`).

## 4. Objetos de Final Fall 1 que miran al personaje

| Objeto / Sistema | Evento(s) | Efecto para Tails (`GlobalVal(1:B) == 1`) |
| --- | --- | --- |
| Punto de inicio y reinicio | `#8`, `#10`, `#319` | Usa `Player_StartingPointSonic` (compartido con Sonic; solo Knuckles usa el suyo). |
| Escudo de fuego | `#999-#1000` | Ancla `Shield_Flame_Back/Front` al fixed value de `PlayerSkin_Tails` (offset Y `-1` o `-4` en bola). |
| Mantis Badnik | `#1658`, `#1662` | `TopBig` en vuelo (`Y==20, G<=0`) lo destruye (`G=3`); `tailsbird` lo destruye en Super. |
| Butterfly | `#1682`, `#1685` | Igual que Mantis (`Y==20` + `TopBig`, o `tailsbird`). |
| Shooter bot | `#1718` | `tailsbird` lo destruye en Super. |
| HazardEnemy_Test 2 (Motobug) | `#2175` | `tailsbird` lo destruye en Super. |
| Jefe (`Active 64`) | `#2001` | `TopBig` en vuelo (`Y==20, G<=0`) le quita 1 vida y pone `G=3`. |
| `Great! A WALL!` | `#2204` | Se destruye al iniciar el acto (igual que para Sonic). |
| `Active 41` (cápsula/sign?) | `#2051-#2052` | Usa animaciones `0` / `7`. |
| `Active 36` (tarjeta fin de acto) | `#2091` | Usa animación `2` (`Active 38-40` en `0`). |
| `GUI_Icon` / `Monitor_1up 2` | `#2317`, `#2320` | Icono HUD `1` (normal) / `7` (Super). |
| Flight cancel | `#2356-#2358` | Solo activo para Tails si `flight cancel == 1` en INI. |
| Discord Rich Presence | `#2402` | `"Final Fall Act 1 as Tails"`. |

## 5. Tabla de constantes propuestas

| Constante propuesta | Original (FF1) | Sonic 3 (`s3k.asm`) | Recomendación | Fuente |
| --- | --- | --- | --- | --- |
| `TAILS_WIDTH_RADIUS` | Sensor fijo (±12) | `9` px | `9` px | `Tails_Init` L26144 |
| `TAILS_HEIGHT_RADIUS` | Sensor fijo (+13/-13) | `15` px (`30/2`) | `15` px | `Tails_Init` L26143 |
| `TAILS_ROLL_WIDTH_RADIUS` | Sin cambio | `7` px | `7` px | `Tails_Jump` L28606 |
| `TAILS_ROLL_HEIGHT_RADIUS` | Sin cambio | `14` px (`28/2`) | `14` px | `Tails_Jump` L28605 |
| `TAILS_ROLL_Y_SHIFT` | `0` px | `1` px (`15 - 14`) | `1` px | `Tails_Jump` L28612 |
| `TAILS_FLY_DURATION_TICKS` | `300` ticks (5 s) | `480` ticks (`240 * 2`, 8 s) | `480` ticks (`double_jump_property = 240`) | `#334` / `loc_1518C` L28706 |
| `TAILS_FLY_GRAVITY` | `-I + 0.09` (`≈ -33` subpx/t²) | `8` subpx/t² (`$08`) | `8` subpx/t² (`$08`) | `#739` / `Tails_Move_FlySwim` L27685 |
| `TAILS_FLY_ASCEND_ACCEL` | `-0.3` (`-77` subpx/t²) | `-32` subpx/t² (`-$20`) | `-32` subpx/t² (`-$20`) | `#334`, `#736` / L27651 |
| `TAILS_FLY_ASCEND_Y_LIMIT` | `-2.2` (`-563`) | `-256` (`-$100`) | `-256` (`-$100`) | `#334`, `#736` / L27649, L27668 |
| `TAILS_FLY_ASCEND_MAX_TICKS` | Hasta `G < V` o techo | `30` ticks (`$20 - 2`) | `30` ticks (`$20`) | `#736-#738` / L27652 |
| `TAILS_FLY_TOP_MARGIN_PX` | **SIN CONFIRMAR** | `16` px (`$10`) | `16` px | `Tails_Move_FlySwim` L27689 |
| `TAILS_FLY_SFX_INTERVAL` | Loop continuo | `16` ticks (`$F`) | `16` ticks | `Tails_Set_Flying_Animation` L27745 |
| `TAILS_CARRY_Y_OFFSET_PX` | No existe | `28` px (`$1C`) | `28` px | `Tails_Carry_Sonic` L27321 |
| `TAILS_CARRY_RELEASE_X_VEL` | No existe | `512` (`$200`) | `512` (`$200`) | `Tails_Carry_Sonic` L27292 |
| `TAILS_CARRY_RELEASE_Y_VEL` | No existe | `-896` (`-$380`) | `-896` (`-$380`) | `Tails_Carry_Sonic` L27301 |
| `TAILS_CARRY_COOLDOWN_SHORT` / `LONG` | No existe | `18` (`$12`) / `60` (`$3C`) ticks | `18` / `60` ticks | `Tails_Carry_Sonic` L27281, L27286 |

## 6. Defectos del original que no hay que copiar

1. **Valores sobrescritos en `#338` (Tails zapatillas bajo el agua):** asigna `T=3.7, U=3.4, V=-2.2, W=0.09, X=-0.3, Z=600` y en el mismo evento los machaca con `U=2.5, W=-0.3, X=0.09, Z=300` (invierte `W` y `X`, dejando gravedad de vuelo absurda y anulando el doble de duración).
2. **Condición `U = 2.5` vs `4` en `G242` (`#2338-#2341`):** solo corre "run once when event loops" al cruzar `Y >= Z`, y al bajar al agua no siempre recalcula bien si cambia de estado.
3. **Conflicto de visibilidad de las colas en `G227` (`#2227-#2239`):** `#2227` muestra las colas para las animaciones `0,10,11,15,25,26,27,28,29,32` y enseguida `#2228-#2239` las vuelve a ocultar todas (en `#2237` incluso **destruye** el objeto con `code=24` en animación `25`).
4. **Inconsistencia `Player_MovementValues.A` vs `GlobalVal(1:B)`:** el original mezcla ambas y además reutiliza `Player_Others.A` para Super; en el port el tipo de personaje vive aparte y por instancia de jugador.
5. **Reseteo de `Player_ActionValuesA.Y` al volar bajo el agua:** no existe bloqueo contra volver a impulsar cargando a otro jugador porque no existe el agarre.
6. **Bug menor en `s3k.asm` (`loc_15188` L28699):** con gravedad reversa hace `neg.w d0` en vez de `neg.w d1` al salir de bola para volar; en el port usar el desplazamiento real `d1`.
