# Decisiones de diseño

Registro de decisiones que necesitan a Zuy (regla 11 de `AGENTS.md`). Quien encuentra la decisión la agrega como **Pendiente** y detiene esa parte de la tarea. Zuy responde; el orquestador anota la resolución.

| # | Fecha | Tema | Opciones | Estado | Resolución |
|---|---|---|---|---|---|
| 1 | 2026-12-04 | Altura de salto final | 6.5 (clásico Sonic 2/3) u otro valor si abre áreas no diseñadas | Pendiente (se decide con el mapa de alcance, Fase 4) | |
| 2 | 2026-12-04 | Modo Sonic & Tails | Ver la propuesta 2 más abajo | **Propuesta** (no es decisión cerrada) | |
| 3 | 2026-12-04 | Resolución base y panorámico | 320x224 (Mega Drive), un ancho panorámico fijo (ej. 398x224 o 424x240) o ancho variable según la pantalla (Fase 6) | **Decidida** | Zuy (2026-12-07): adaptativo. La referencia principal es 16:9 con el campo de visión de la versión antigua del ReWork oficial (captura de Zuy, medida: ~427 × 240, 16:9 exacto; el original Community's Cut mide 427 × 224 según `INVENTARIO.md`). Vista principal: 427 × 240. Habrá una opción para cambiar la referencia (4:3 = 320 × 224, la variante `aspect == 1` del original). El modo elige también las variantes de eventos que dependen de `aspect` (p. ej. F10 `#2177` en 16:9 frente a `#2176` en 4:3). El ancho variable según la pantalla queda para la Fase 6. Bloque A24 |
| 4 | 2026-12-04 | Logo de Sonic XG+ Classic | Retoque del original, logo nuevo estilo Mega Drive o logo nuevo estilo moderno; texto con o sin "based on Community's Cut" | **Decidida** | Zuy (2026-12-04): retoque del logo original del `.mfa` (mismo estilo y piezas, pixel art pulido), con el texto "Sonic XG+ Classic" sin subtítulo. Bloque B5 (fusionado 2026-12-04). Pendientes de Zuy en la sección "Logo: preguntas del bloque B5" |

---

## Propuesta 2 — Modo Sonic & Tails

**Estado: propuesta, no decisión cerrada.** Basada en el informe de diseño `+` entregado el 2026-12-04, con las
correcciones de Zuy ya aplicadas en el texto. Los ejecutores no implementan nada de esto hasta que pase a "Decidida".

### Correcciones de Zuy (2026-12-04)

1. La separación del dúo se dispara con el **evento de fin de Sunken Star Acto 2**, nunca con la transformación a Super Sonic.
2. El modo dúo **se calcula a partir de la zona y el acto actuales** (activo en las zonas 1–12, desactivado en Furious Finale), para que funcione igual tras morir, perder todas las vidas o cargar partida.
3. Retraso de Tails: **16 frames fijos**, como constante en `port/engine/physics_constants.gd`.
4. `CARRY` **solo cuando un segundo jugador controla a Tails**, nunca con la IA.
5. Knuckles **conserva su historia de Sonic XG sin cambios**.
6. Pendiente de verificar en la Fase 1 (ver la sección "Por verificar").

### 1. Alineación de personajes

- **Sonic & Tails (nuevo modo principal `+`):** el jugador controla a Sonic; Tails va controlado por IA estilo *Sonic 3*.
  La IA lee del búfer circular **los inputs y la posición de Sonic de 16 frames antes** (retraso fijo; constante en
  `physics_constants.gd`), como en *Sonic 3*: usa esos inputs y se dirige hacia esa posición. Además usa `RESPAWN_FLY` para volver a entrar a pantalla volando cuando se queda atrás.
  Si un **segundo jugador** toma el control de Tails, se habilita el vuelo asistido `CARRY`; con la IA, `CARRY` no existe.
- **Sonic / Tails / Knuckles (campañas individuales):** se mantienen como campañas independientes idénticas al original.
  Knuckles conserva su historia de Sonic XG sin cambios y su fuerza de salto en `6`.

### 2. Secuencia original (referencia visual del informe)

En *Sonic XG Classic: Community's Cut* las campañas están separadas, pero comparten escenario y cronología en el tramo final.
Los tiempos (`1"50`, etc.) son los del video de referencia del informe.

1. **Cierre de Sunken Star Zone Act 2 (primera transformación):** Sonic llega al último tramo intacto de la Death Egg
   (bajo el agua, con escudo de burbuja) y se transforma en Super Sonic para perseguir la nave de Eggman entre los
   escombros submarinos.
2. **Pérdida de la primera transformación (`1"50` – `1"51`) y ascenso breve:** Eggman escapa hacia arriba; los anillos
   llegan a `0`, Sonic pierde la transformación en el aire, recupera su escudo de burbuja y cae sobre una plataforma
   metálica inclinada. Desde ahí sube unos cuantos escombros en solitario (~9 s de juego) hasta mitad del acto.
3. **Rescate a mitad del acto (`2"00` – `2"06`):** Metal Sonic intercepta a Sonic por la izquierda y dispara un rayo
   horizontal. Tails entra volando desde arriba, sujeta a Sonic, lo deja sobre una plataforma inferior y vuelve a subir
   hasta salir por arriba de la pantalla.
4. **Cierre de Furious Finale Zone (Actos 1 y 2):**
   - Sonic y Tails recorren **el mismo mapa de escombros submarinos** desde la misma plataforma metálica inclinada,
     en tiempos distintos y con finales distintos.
   - **Ruta de Sonic:** sigue solo hasta la superficie; entra la tarjeta de Furious Finale Act 2 con la segunda
     transformación a Super Sonic (vuelo horizontal sobre el mar rojo, estilo *The Doomsday Zone*).
   - **Ruta de Tails (campaña individual):** más adelante en el mismo ascenso (`2"41` – `2"46`), Metal Sonic lo embiste
     por la espalda, le revienta el escudo, lo lanza hacia arriba mientras la plataforma se parte y lo arrastra bajo el
     agua, lo que dispara la cuenta regresiva de ahogo.

### 3. Integración del modo Sonic & Tails (cero sprites nuevos)

- **Cálculo del modo dúo:** `duo_activo` no se guarda como estado que cambia con eventos; se **deriva de la zona y el
  acto actuales** cada vez que se carga un acto: activo en las zonas 1–12 (orden del juego, ver `docs/ZONAS.md`),
  desactivado en Furious Finale (zona 13). Así da el mismo resultado al empezar, morir, perder todas las vidas o
  cargar partida.
- **Separación:** la dispara el **evento de fin de Sunken Star Acto 2**. La transformación a Super Sonic **no** cambia
  el estado de Tails. En el evento de fin de acto, la IA de Tails pasa a `CUTSCENE_LOCKED` (sale de pantalla con su
  animación de nado ascendente detrás de Sonic) y después a `DISABLED`, con `RESPAWN_FLY` bloqueado.
- **Rescate de Metal Sonic:** la cinemática original donde Tails rescata a Sonic corre intacta y sin duplicar al
  personaje, porque en ese punto la IA ya está en `DISABLED`.
- **Furious Finale (Actos 1 y 2):** 100 % en solitario, idéntico a la campaña estándar de Sonic (sin IA de Tails ni
  excepciones de cámara). Extra opcional: un corte breve con la emboscada de Metal Sonic a Tails, con los sprites
  originales del `.mfa`, antes de la tarjeta del Acto 2.

### 4. Requisitos técnicos para el plan

- **Fase 2 (Ejecutor A):** ya cubierto por las reglas 6c–6e de `AGENTS.md` (jugador instanciable, entrada
  intercambiable, cámara con `target` asignable). La IA de Tails es una fuente de entrada más.
- **Fase 3 (Ejecutor B):** el tramo de escombros de Furious Finale Act 1 es un solo mapa compartido; no hay escenas
  duplicadas por personaje.
- **Fase 4 (mapa de alcance):** `CARRY` solo existe con segundo jugador. Si se implementa, las corridas de exploración
  lo incluyen o se define un tope estricto de techo/cámara para que no se salga del mapa por arriba.

### Por verificar en la Fase 1

- [ ] Si la escena de Super Sonic de Sunken Star Act 2 es **por guion y se reproduce siempre** (o depende de las
      esmeraldas o de los anillos).
- [ ] Si el **rescate de Metal Sonic aparece también en la campaña de Tails**.
- [ ] La **animación completa de nado de Tails** (frames disponibles para `CUTSCENE_LOCKED`).
- [ ] Nota del orquestador: el informe ubica la transformación, el ascenso y el rescate al cierre de Sunken Star
      Act 2, y también habla del mismo tramo de escombros en Furious Finale Act 1. Hay que confirmar **en qué acto cae
      cada parte**: si el rescate ocurre antes del evento de fin de Sunken Star Act 2, Tails seguiría activo en ese
      momento y se duplicaría con el Tails de la cinemática.

## Física: diferencias entre docs/PLAN.md y Sonic 2 (bloque A2, 2026-12-04)

El Ejecutor A siguió el desensamblado de Sonic 2 (`s2.asm`) en lo que es un hecho del original. Pendiente de Zuy:

- [ ] **Tope de caída de 16 px/frame (`MAX_FALL_SPEED`).** Sonic 2 no lo tiene. Hoy está activo porque lo pide el plan.
      Opciones: mantenerlo (más seguro para las áreas nuevas) o quitarlo (fiel a Sonic 2).
- [ ] **Velocidad en el aire.** En Sonic 2, mantener la dirección en el aire recorta xsp a la velocidad máxima aunque
      viniera más rápido (por ejemplo, de una rampa). Sonic 3 conserva la velocidad. Hoy se comporta como Sonic 2.
- Hechos aplicados sin decisión (corregir el plan): la resistencia del aire usa `asr` (piso) e incluye ysp = -4; el
  quirk de frenado es asimétrico (frenar a la izquierda hasta 0 exacto se queda en 0).

## Agua: decisiones del bloque A4 (2026-12-04)

Del Ejecutor A (`entregas/entrega-2026-12-04-A4.md`, "Decisiones para Zuy"). Hoy el port hace lo que dice "Estado actual".

- [ ] **Oscilación de la superficie.** Sonic 2 suma una oscilación de unos píxeles al nivel del agua (`Oscillating_Data`), lo que mueve un poco el punto exacto donde Sonic entra y sale. Estado actual: no se portó (nivel fijo salvo los cambios). Opciones: portarla (fiel a Sonic 2) o dejar el nivel fijo.
- [ ] **Contador de aire al volver a entrar.** En Sonic 2 el reloj interno del contador no se reinicia al salir del agua: al volver a entrar, el primer segundo descontado puede caer antes. Estado actual: igual que Sonic 2. Opción: reiniciarlo al entrar.
- [ ] **Tope de caída bajo el agua.** Va con la decisión de `MAX_FALL_SPEED` (sección "Física"). Estado actual: el tope se aplica también bajo el agua; con gravedad 0.0625 casi nunca se alcanza.
- [ ] **Agua congelada al ahogarse con varios jugadores.** En Sonic 2 el nivel del agua deja de moverse si se ahoga el jugador 1 (`Deform_lock`). Estado actual: solo `players[0]`. Opción: que lo congele cualquier jugador. Va con la propuesta 2 (Sonic & Tails).
- [x] **Peak Panic Act 2, x = 14600 exacto** (orquestador, corrección obvia): ningún cambio cumple en ese píxel y el agua volvía al 5797 del defecto ya registrado. En el original tampoco se dispara ninguno de los dos eventos, así que el agua se queda donde estaba. Corrección: si ningún cambio `player_x_*` cumple y ya hubo uno activo, se mantiene el último objetivo. Pendiente de implementar en el próximo bloque del Ejecutor A.

## Logo: preguntas del bloque B5 (2026-12-04)

Revisión visual: `decompiled/logo/antes_despues_logo_full.png` y `decompiled/logo/titulo_compuesto_3x.png`.

- [ ] **Tamaño y posición del "+".** Hoy la cara roja mide 14 px de alto (70 % de la G), con brazos de 4 px, y está centrada con la G. Se lee pequeño, casi como superíndice. Opciones: dejarlo así o agrandarlo, con el riesgo de ensanchar el lienzo.
- [ ] **"XG" movida 6 px a la izquierda** para centrar "XG+" bajo "SONIC" sin cambiar el tamaño del lienzo (151 px). Opciones: dejarlo así o mover menos y ensanchar el lienzo.
- [ ] **Logo descentrado (Zuy, 2026-12-14).** «XG» está corrido 10 px a la izquierda (`XG_SHIFT_X = -10`) para que el «+» quepa en 151 px. Corregido en el logo del README: «XG» en su sitio original y el «+» fuera, a la derecha, en un lienzo de 171 px. Falta lo mismo en `tools/fusion/export_logo.py`, sus pruebas y los PNG del juego.
- [ ] **Entrada del logo.** En el original, la imagen de piezas separadas (2223) y "SONIC XG" (568) nunca se muestran. Opciones: el port usa solo el logo completo, o una animación de entrada nueva con las piezas.

## Defectos del original (regla 11b de AGENTS.md)

No se migran los bugs del original: se corrigen en el port. La extracción los deja tal cual y marcados; aquí se registra
cada uno con su corrección. "Orquestador" = corrección obvia ya decidida; "Zuy" = cambia cómo se juega o se ve.

### Agua (bloque B4, 2026-12-04)

| Acto | Defecto en el `.mfa` | Corrección en el port | Decide |
|---|---|---|---|
| Hydro Haven Act 2 (24) | `switch 3` está fuera del mapa en (9061, -53); su evento `E#31 G1` sube el agua a 650 y nunca se puede activar. | Se ignora ese cambio de nivel (contenido muerto). | Orquestador |
| Golden Gate Act 1/2 (21, 22) | Copia muerta del agua de Hydro Haven: nivel por debajo del mapa (5050, 11100) e interruptores fuera del frame. | Sin agua. | Orquestador |
| Desert Dash Act 1/2 (15, 16) | `Master_Level` deja el agua en 3500, en el vacío bajo el nivel. | Sin agua. | Orquestador |
| Sunken Star Act 2 (32), Furious Finale Act 1 (33) | Botones de subir/bajar agua de la plantilla de Sonic Worlds colocados fuera del mapa, sin efecto. | Se ignoran. | Orquestador |
| Peak Panic Act 2 (12) | `E#4` fija 5797 y en el mismo tick `G9` lo sobrescribe según la X del jugador (7000 si x < 14600, 5285 si x > 14600). El 5797 nunca se ve. | El port usa solo los dos tramos por X. | Orquestador |
| 13 actos con agua | Dos juegos de física bajo el agua sin criterio (g 0.08 / salto 3.7 contra g 0.10938 / salto 4.4), y entrada ×0.2 / salida ×1.3 en vez de los de Sonic 2. | Valores de Sonic 2/3 en todos los actos (g 0.0625, salto 3.5, entrada ysp/4, salida ysp×2), según el objetivo 1. | - [x] Zuy (2026-12-04): aprobado, es un error del original |

### Pantalla de título (bloque B5, 2026-12-04)

| Frame | Defecto en el `.mfa` | Corrección en el port | Decide |
|---|---|---|---|
| Title Screen (1) | El objeto `Active` (30) guarda la imagen 939 ("SONIC NEXUS", sobrante de otro fangame) en la animación 1; ningún evento la muestra. | No se porta (contenido muerto). | Orquestador |

### Final Fall: objetos y layout (bloque B6, 2026-12-04)

Coordenadas en píxeles del frame. Lista completa de instancias en `notes` de `port/assets/final_fall/layout/act1.json` y `act2.json`.

| Acto | Defecto en el `.mfa` | Corrección en el port | Decide |
|---|---|---|---|
| Final Fall 1 y 2 | `HazardEnemy_Test 2` (6 en el acto 1, 5 en el acto 2): Motobug funcional con nombre de prueba. | Se instancia como Motobug en las mismas posiciones. | Orquestador |
| Final Fall 1 y 2 | `ZoneSkipDebug` olvidado dentro del nivel (acto 1 (10688, 1261), acto 2 (13221, 1493)). | No se instancia (solo en un modo debug del port, si existe). | Orquestador |
| Final Fall 1 y 2 | `Boss_MechaSonic` fuera del mapa (acto 1 (12064, 1783), acto 2 (15230, 1534)), sin uso. | No se instancia. | Orquestador |
| Final Fall 1 | `Active 75` en (9000, 624) duplicado en las capas 1 y 3. | Una sola copia. | Orquestador |
| Final Fall 2 | `Backdrop 70` duplicado exacto en (12153, 1219) en la capa 1. | Una sola copia en la capa 1. | Orquestador |
| Final Fall 1 y 2 | Paletas de objetos de la plantilla en x < 0 y restos fuera del mapa (26 en el acto 1, 39 en el acto 2) que ningún evento crea ni mueve. | El cargador no instancia objetos con posición fuera de [0, ancho) × [0, alto), salvo `player_start` y los objetos que un evento crea en tiempo de ejecución. | Orquestador |
| Final Fall 2 | Orden de capas invertido respecto al acto 1 (capa 4 GUI, capa 5 composición de objetos). | El cargador resuelve capas por nombre y por `exported`, nunca por índice. | Orquestador |
| Final Fall 2 | `Monitor_1up 2` en (15087, 1519), fuera del borde derecho: inalcanzable. | Se mueve dentro del mapa: al punto alcanzable más cercano, a la misma altura y apoyado en suelo. La posición exacta la propone el bloque que porte los objetos, con imagen de revisión, y Zuy la confirma. | - [x] Zuy (2026-12-04): moverlo |
| Final Fall 2 | `Master Emerald` en (6154, 2096), bajo el borde inferior (alto del frame 2000). Ningún evento de ningún frame la usa (revisados los 56; en Hidden Palace hay otra instancia que sí se usa, evento #1283). Está junto a la escena de Metal Sonic del grupo 221 (eventos #2129–#2167): al tocar `Active 11` (6059, 1551) el jugador se frena, `Active object 8` (Metal Sonic, 6181, 1798) sube y los 7 `Active 19` (las 7 esmeraldas) giran a su alrededor (#2162–#2165), así que su posición inicial fuera del mapa no importa. Si el personaje es Knuckles (`GlobalVal(1) == 2`) y toca `cutscebe 5` (7313, 1650), el evento #2287 borra a Metal Sonic, las esmeraldas y el disparador. | Revisado el 2026-12-04 (antes se propuso no portarla sin mirar los eventos). Propuesta: portarla como decorado en su posición, igual que el original: no se ve, pero no se pierde nada de la escena. La escena de Metal Sonic y el caso de Knuckles se portan en el bloque de cinemáticas. Decidido: Metal Sonic carga la Master Emerald y sube con ella, como en Death Egg Fall (#80: la esmeralda sigue a Metal en Y − 18). Se dibuja visible bajo Metal desde el inicio de la escena. La posición exacta se propone con una imagen de revisión en el bloque de cinemáticas. Encaja con la historia: Hidden Palace no tiene la Master Emerald (ver "Historia: esmeraldas y formas"). | - [x] Zuy (2026-12-05): Metal la carga y sube con ella |
| Final Fall 2 | `Boss Cannon L` y `Boss Cannon R` sin eventos en el frame. | Se decide al portar el jefe del acto 2. | Orquestador (pendiente) |

No son defectos: el `Mantis Badnik` escondido en el césped es su diseño (sale al acercarse) y se porta igual; la caída
de Sonic y Tails desde (381, -915) en el acto 1 es intencional.

Corrección del orquestador: en el prompt de B6 (y en la nota de A5) se dijo que los eventos 318 y 319 ponen la X y la Y
de Sonic. En realidad el 318 coloca a Sonic (X e Y), el 319 a Tails y el 320 a Knuckles, según `GlobalVal(1)`. El
punto (381, -915) no cambia.

### Nivel y cámara (bloque A5, 2026-12-04)

| Tema | Qué hace hoy el port | Decide |
|---|---|---|
| Colisión por encima del mapa | `get_cell` devuelve celda vacía. Sonic 2 envuelve la fila cada 2048 px, pero aquí haría que Sonic pisara un suelo falso en y = -80 al empezar Final Fall 1. Los mapas de Fusion no envuelven. | - [x] Orquestador: celda vacía |
| Entrada de Final Fall 1 | Sonic cae desde (381, -915) y aterriza en y = 1968, en el frame 219 (unos 3,65 s). B6 confirmó que la caída es intencional en el original. | - [x] Orquestador: se mantiene |
| Cámara durante esa caída | Como en Sonic 2: queda clavada en y = 0 y Sonic no se ve durante unos 95 frames (1,6 s). Después lo alcanza con el tope de 16 px por frame. La otra opción es colocar la cámara desde el inicio sobre el punto de aterrizaje, o seguir la caída desde que Sonic entra al mapa. | - [ ] Zuy |

### Resortes y cambiadores de capa (bloque A6, 2026-12-04)

Eventos del frame 9 (Final Fall Act 1), grupos G155 y G156. Fuerzas en px/frame.

| Dónde | Defecto u observación | Qué hace hoy el port | Decide |
|---|---|---|---|
| Fuerzas de resortes (#1229, #1234, #1235, #1242, #1243) | El original no coincide con Sonic 2 en 4 casos: rojo arriba −14 (S2 −16), rojo diagonal ±12/−12 (S2 ±16/−16), amarillo diagonal derecha 6/−6 y amarillo diagonal izquierda −8/−8 (S2 ±10/−10). Los demás resortes coinciden. | Usa el original (A38). Antes: Sonic 2 (Obj41). | - [x] Zuy (2026-12-04): Sonic 2. **Sustituida** por Zuy (2026-12-08): fuerzas del original, ver sección A38. |
| #1242 vs #1243 | Diagonal amarillo asimétrico (6 contra 8): error del original. | Asimétrico, como el original (A38). Antes: simétrico, con S2. | - [x] Orquestador. **Sustituida** por Zuy (2026-12-08), sección A38. |
| #1235 (`RedSpring_UpLeft 2`) | Único resorte que usa la colisión de `Player` y no pide velocidad vertical ≥ 0: dispara en cualquier contacto. | Igual que los demás diagonales (SlopedSolid de S2). | - [x] Orquestador |
| #1229 | Repite la acción `AltVal M = 40`. | Código muerto, no se porta. | - [x] Orquestador |
| #1230 | Con `N == 180`, `RedSpring_Right` empuja hacia el lado contrario. | No se porta. A8: con `N == 180` (jugador en el techo) pone `B = -16`; ver la sección A8. | - [ ] Zuy (sección A8) |
| #1238 vs #1229 | El amarillo arriba reinicia `Q` y el escudo acuático, el rojo no. | A8: solo cancela el rebote del escudo acuático. Nada que portar hasta que exista ese escudo; entonces todos los resortes deben cancelarlo. | - [x] Orquestador |
| `Blue Spring` | No existe en Sonic 2. En el acto 1 está fuera del mapa (descartado). En el acto 2 queda inerte. | Inerte. | - [x] Zuy (2026-12-04): se porta fiel al original (eventos #12750 en adelante). En Final Fall solo está la copia de la paleta, fuera del mapa; se porta cuando una zona lo use dentro del mapa. |
| Cambiadores de capa (#514–#517) | Se portan como en el original: To0, To1 y Switch según el signo de la velocidad X, con la caja de 28×28 del jugador contra 16×48. | Original, no Obj03 de S2. | - [x] Orquestador |

### Daño, pinchos y monitores (bloque A7, 2026-12-05)

Entrega: `entregas/entrega-2026-12-05-A7.md`. A7 no tuvo acceso a los eventos del original ni a `s2.asm`: las constantes de daño, muerte, invencibilidad y zapatillas son las de Sonic 2 citadas de memoria (golpe −$400/±$200, gravedad $30, invulnerabilidad 120 ticks, muerte −$700, 20 s, zapatillas $C00/$18, 32 anillos perdidos). Se verifican contra `s2.asm` y el `.mfa` en el bloque siguiente.

| Dónde | Defecto u observación | Qué hace hoy el port | Decide |
|---|---|---|---|
| Final Fall 1 | 18 monitores y 8 pinchos en x < 0 (paleta de la plantilla). | No se instancian (ya cubierto por la fila de paletas de B6). | - [x] Orquestador |
| Final Fall 2, `Monitor_1up 2` (id 318) | Ya decidido moverlo dentro del mapa. A7 propone reflejarlo respecto al borde derecho: centro (14898, 1538). No verificó el suelo bajo y = 1554 ni hizo imagen de revisión. | Sin instanciar. A8 midió el suelo: (14898, 1538) cae dentro de un bloque macizo (y 1512-1600); la superficie está en y = 1512. Propuesta corregida: centro (14898, 1497). | - [ ] Zuy (con imagen de revisión) |
| Varios jugadores | Desvíos de S2: cualquier jugador rompe monitores; si dos lo tocan en el mismo tick gana el primero de `level.players`; el efecto del icono se aplica en el tick de la rotura; un monitor roto no reaparece. | Así. | - [ ] Zuy |
| `MarkObjGone` | Descarga y recarga con la misma ventana (en S2 la de recarga es más ancha). | Así; sin efecto visible con la cámara actual. | - [x] Orquestador |
| Monitores `Feather`, `Spring` rojo y amarillo, `SuperForm` | A8 leyó sus eventos. | Spring rojo y amarillo: lanzan hacia arriba (A8). `Feather` (usa la variable `I` y el grupo 226, sin descifrar) y `SuperForm` (necesita la forma Super) se rompen sin efecto. | Orquestador (feather y super_form pendientes) |
| Escudos de fuego, rayo y agua | Habilidades sin portar. | Protegen de un golpe, sin habilidad. | Orquestador (bloque propio, fuera de A8) |

### Pendientes de A7 con eventos (bloque A8, 2026-12-05)

Entrega: `entregas/entrega-2026-12-05-A8.md`, con la tabla de `L`/`M`/`N`/`Q` de `Player_MovementValues`: `L` es en el suelo (1) o en el aire (0), `N` es el ángulo del suelo en grados, `Q` es la dirección (1 derecha, −1 izquierda) y `M` es el estado de acción (0 normal, 1 bola, 4 derrape, 5 spindash, 6 rodar, 8 herido, 9 muerto, 23 empujar, 39/40 resortes, entre otros).

| Dónde | Defecto u observación | Qué hace hoy el port | Decide |
|---|---|---|---|
| #1230 | Con `N == 180` (jugador en el techo), `RedSpring_Right` pone `B = -16`. Solo existe para ese resorte: #1232 y los amarillos #1239/#1240 no tienen la variante. | No se porta. Propuesta de A8: dar el signo de `gsp` según el cuadrante del ángulo en todos los resortes horizontales. | - [ ] Zuy |
| #1229 | El rojo hacia arriba no cancela el rebote del escudo acuático; #1238 y #1152 sí. | Irrelevante hasta portar ese escudo; entonces todos lo cancelan. | - [x] Orquestador |
| Monitores spring | El original lanza con `G = -10` (amarillo) y `-14` (rojo) y aplica el efecto con `A == 40`; los demás monitores, con `A == 64`. | Fuerzas de resorte de S2 (−$A00 / −$1000); efecto cuando el icono se detiene, como los demás. | - [ ] Zuy (fuerza: S2 u original) |
| Pushspring (FF2, id 181) | Resorte amarillo hacia arriba (#1152) que el jugador empuja 1 px por tick entre `LBlock` y `RBlock` (#2204/#2205). El signo de #2204/#2205 no está confirmado. | Portado: `PushSpring`, caja 33 × 54, centro entre x 3189 y 3413. | - [x] Orquestador |
| Daño y potenciadores | Original frente al port (S2): golpe x ±563 subpx frente a ±512; golpe y −1075 frente a −1024; invulnerabilidad `E = 250` (unidades sin confirmar) frente a 120 ticks; invencibilidad 1280 frente a 1200 ticks; zapatillas 900 (15 s) frente a 1200 ticks (20 s). Los anillos perdidos coinciden. | Valores de S2 (decisión de A2). | - [ ] Zuy |

### Animaciones de Final Fall (bloque B7, 2026-12-05)

Manifiesto en `port/assets/final_fall/animations.json` (los defectos también van en su `notes`). Eventos de los frames 9 (acto 1) y 10 (acto 2).

| Dónde | Defecto en el `.mfa` | Corrección en el port | Decide |
|---|---|---|---|
| `PlayerSkin_Tails'Tails` (#904, #907 del frame 9; #830, #833 del frame 10) | Piden la animación 1, que no existe. `Active 38` pide la 0, que tampoco existe. Fusion ignora la orden. | Se ignoran esas órdenes (código muerto). | - [x] Orquestador |
| `PlayerSkin_Sonic` anim 20 (#907 frame 9, #833 frame 10) | Tiene `repeat` = 0 (bucle infinito), pero los eventos esperan "animación terminada" (`c = -2`), que nunca se cumple. | La transición sale del estado de física, no del fin de la animación. | - [x] Orquestador |
| Equilibrio de Tails, acto 2 | Usa la animación 0 en lugar de la 28 y la 29, como el acto 1. | Animaciones 28 y 29 en los dos actos. | - [x] Orquestador |
| `tailsbird` (handle 349), anim 12 | Velocidad 0 en el acto 2 y 10 en el acto 1: queda congelada. | Velocidad 10 en los dos actos. | - [x] Orquestador |
| `Super Knuckles` anim 16 | La primera imagen se repite por error. | Sin la copia. | - [x] Orquestador |
| Direcciones 0 y 16 (derecha e izquierda) | Algunas animaciones tienen datos distintos según el lado; por ejemplo, Tails anim 23 va a velocidad 10 a un lado y 12 al otro. | Iguales a los dos lados: se usa la dirección 0 y se voltea el sprite. | - [x] Orquestador |
| `Monitor_1up 2` | Las animaciones 1, 5 y 6 son copias idénticas. | Una sola animación. | - [x] Orquestador |
| `Knuckles` anim 19 (la elige `Y == 43`) | 11 de sus imágenes son sprites de Sonic (990–1000; la imagen 9 es la 2240). Knuckles se convierte en Sonic durante esa animación. | Propuesta: usar sprites de Knuckles de una animación equivalente o no portarla. | - [ ] Zuy |
| `YellowSpring_Down` | El hotspot está en la pieza que empuja, no en la base como en los demás resortes. Al animarse, la base se mueve. | Propuesta: hotspot en la base, igual que los otros resortes. | - [ ] Zuy |
| `PlayerSkin_Sonic` anim 7 (acción 19: #938..#942 frame 9, #864..#868 frame 10) (A10) | La misma animación de bola va a dos velocidades: `Y == 3` usa `20 + Int(B)*3` y `Y == 8` usa la de caminar, `7 + Int(B)*5`. | Propuesta: `20 + Int(B)*3` siempre que se dibuje la bola (así lo hace el animador A10). | - [ ] Zuy |
| `PlayerSkin_Sonic` anim 13, spindash (acción 19, `Y == 7`) (A10) | La velocidad es `Int(J)*4`: con carga 0 (al empezar el spindash) da 0 y la animación queda congelada en la primera imagen. No está confirmado que J valga 0 en el original. | Con `J = 0` se usa la velocidad del JSON (20). | - [x] Orquestador |
| Rotación del sprite en pendientes (A10) | No es un defecto: decisión de dibujo del port. No se revisó cómo gira el original. | Pasos de 45° como Sonic 2 (`Sonic_Animate`: sectores de `$20` con sesgo `$10`); en el aire y rodando, sin giro. | - [ ] Zuy |
| `PlayerSkin_Sonic` anims 21/22, equilibrio (`Y==0 & T==±1`) (A12) | No es un defecto: difiere de Sonic 2. El original solo tiene la 21 en dir 0 (borde a la derecha) y la 22 en dir 16 (borde a la izquierda), así que Sonic siempre mira al borde, como en Sonic 1. Sonic 2 tiene cuatro variantes (mirando al borde o de espaldas). | Se dibuja la 21 o la 22 según el borde, sin importar `facing_left`, que no cambia (es física: decide el spindash). Sonic 1 sí gira al jugador; aquí solo gira el dibujo. | - [x] Orquestador (ratificada por el orquestador en AUD-A12, pregunta 2) |
| `PlayerSkin_Sonic` anims 14/20, resorte (`Y∈{39,40}`, `G<0` / `G>=0`) (A12) | No es un defecto: difiere de Sonic 2. Sonic 2 deja `AniIDSonAni_Spring` hasta aterrizar; el original pasa a la anim 20 (caída tras resorte) cuando la velocidad Y llega a 0. | Como el original: 14 con `ysp < 0` y 20 con `ysp >= 0`. El resorte diagonal hacia arriba también marca `spring_launched` (ESTIMADO: el prompt solo pedía el de arriba; el diagonal lanza hacia arriba). | - [ ] Zuy (diagonal) |
| Parpadeo de invulnerabilidad (A12) | No se revisó el patrón del original (no está en `INVENTARIO.md` ni en los eventos resumidos). | Patrón de Sonic 2 (`Obj01_Display`: visible si el bit 2 del contador, antes de restarle 1, vale 1; 4 ticks visible y 4 ocultos). Herido, siempre visible. La duración sigue pendiente (fila «Daño y potenciadores»: `E = 250` frente a 120 ticks). | - [ ] Zuy |
| Equilibrio en el borde frente a agacharse, spindash y cámara (A12b) | No es un defecto: fidelidad a Sonic 2. `Sonic_Balance` (en `Sonic_Move`) salta `Sonic_Lookup` / `Sonic_Duck` y llama a `Obj01_ResetScr`. En A12 el equilibrio era solo dibujo y en el borde se podía agachar, cargar spindash y subir/bajar la cámara (AUD-A12, pregunta 1). | En el borde (`balance != 0`) el jugador no se agacha (sin agacharse no hay spindash), la cámara no se mueve con arriba/abajo y el sesgo vuelve a 0 (`Obj01_ResetScr`). El borde se calcula antes de arriba/abajo, con la posición previa al movimiento, como en S2. | - [x] Orquestador |

Por confirmar en un bloque posterior: la fórmula de Fusion que pasa la velocidad de animación a ticks por imagen. B7 la dejó "sin confirmar". El jugador no la necesita, porque Sonic Worlds fija su velocidad con la acción 19. Los objetos sí.

## Historia: esmeraldas y formas (2026-12-05)

Lo que hace el original:
- `The Doomsday` (frame 7, handle 49) es el prólogo jugable de XG y recrea la pelea final de S3K (Doomsday Zone): se entra desde Partida nueva (Data Select, eventos #191 y #193) y desde Level Select (#93). Sonic, en forma Super, vuela contra el Egg Mask. Después pasa a `Death Egg Fall` (handle 9), donde Metal se lleva la Master Emerald (#78–#82).
- Las fases especiales (frame 6) usan las Super Emeralds grandes como si fueran esmeraldas normales.
  - Al tocar `emeraldfinish` (#469) se crea una Super Emerald grande (`Active 10`) y se suma 1 a `GlobalVal(7)`.
  - En los resultados (#515–#522), las piedras recuperan el color por cantidad de esmeraldas, no por fase.
  - Con 7 esmeraldas se obtiene la forma Super.
  - El menú (frame 5, `Emerald`) también muestra la Super Emerald grande.
  - Los datos `bscom1`–`bscom7` (#4) se leen pero ningún evento los usa.
- Color: la tercera Super Emerald es rosa (`3pink`), pero la Chaos Emerald equivalente es morada (las de Metal en `Active 19` y las del frame 51).

Defecto: según el canon, las Super Emeralds quedan de piedra y no se recolectan como Chaos Emeralds.

Historia que sigue el port (Zuy):
1. XG continúa el final de S3K con las 14 fases especiales. Por eso Sonic usa la forma **Hyper** solo en `The Doomsday`, la única vez canónica. Esto explica que la Master Emerald brille y parpadee en la introducción, como en el final Hyper de S3K (en el final de Sonic 3 solo no brilla).
2. En `Death Egg Fall` Sonic y Tails se confían y Metal se lleva la Master Emerald. Las Super Emeralds se quedan de piedra para siempre.
3. Cada fase especial extrae la Chaos Emerald chica de su Super Emerald de piedra. Así se explica de dónde salen las esmeraldas chicas, algo que el canon nunca aclara.
4. Con las 7 Chaos Emeralds se obtiene la forma Super en el resto del juego. No hay forma Hyper fuera de `The Doomsday`.

| Tema | Corrección en el port | Decide |
|---|---|---|
| Forma de `The Doomsday` | Hyper Sonic: los sprites de Super Sonic con la paleta parpadeando y las estelas de S3K, sin dibujar sprites nuevos. Los detalles se proponen en el bloque de cinemáticas y prólogo. | - [x] Zuy (2026-12-05) |
| Super Emeralds en el menú (frame 5) | Siempre de piedra. Al ganar la fase N, la Chaos Emerald N aparece sobre su pedestal. La relación entre fase y esmeralda sale de `bscom1`–`bscom7`. | - [x] Zuy (2026-12-05) |
| Final de la fase especial (#469, `Active 10`) | Sale la Chaos Emerald mediana (las del frame 51, con su brillo), no la Super Emerald grande. | - [x] Zuy (2026-12-05) |
| Resultados (#515–#522) | No se porta la recuperación de color de las piedras. Las Chaos Emeralds se cuentan por fase. | - [x] Zuy (2026-12-05) |
| Chaos Emeralds que aún no tienes | Gris apagado, como en el original. | - [x] Zuy (2026-12-05): gris apagado |
| Color de la tercera esmeralda | Morado en todo el juego, como las de Metal. | - [x] Orquestador |

### Hidden Palace (frame 4, 2026-12-05)

| Dónde | Defecto en el `.mfa` | Corrección en el port | Decide |
|---|---|---|---|
| `Master Emerald` en (521, −61) | Está por encima del borde superior del frame (el sprite 350 mide 72×54 con hotspot (36, 27), así que ocupa y −88..−34). No se ve. Solo la usa el evento #1283 como ancla de la cámara: la X de la cámara es el punto medio entre el jugador y la esmeralda. Contradice la historia: Metal se la lleva en Death Egg Fall. | No se instancia ninguna Master Emerald en Hidden Palace. El altar queda vacío. La cámara usa un punto fijo (521, −61) con el mismo cálculo, así que el encuadre no cambia. | - [x] Zuy (2026-12-05) |
| Las 7 esmeraldas de los pedestales (#1436–#1449) | Recuperan el color según la cantidad (`GlobalVal(7)`), igual que los resultados de la fase especial. | Igual que el menú: la piedra de la Super Emerald queda gris siempre y la Chaos Emerald de esa fase aparece sobre su pedestal. Ver "Historia: esmeraldas y formas". | - [x] Zuy (2026-12-05) |

## Badniks y Lamp Post: decisiones del bloque A9 (2026-12-05)

Zuy eligió **mantener el original** en todo lo que cambia cómo se juega. Se aplica en el bloque A9b.

| Tema | Original (lo que queda) | Lo que había puesto A9 | Decide |
|---|---|---|---|
| Rebote al destruir badnik | `G = min(-5, -G)`: siempre sube al menos 5 px/frame | `Touch_KillEnemy` de Sonic 2 | - [x] Zuy: original |
| Puntos en cadena | Tabla 100/200/500/1000/10000 (#2252–2263), suma tras 32 ticks; Motobug da 100 fijos sin cadena | Suma inmediata; Motobug en la cadena | - [x] Zuy: original |
| Daño por contacto | Motobug (#2170) y ShooterBot (#1714) solo dañan con el jugador en el suelo; Motobug solo muere parado (#2172–2174) y hace de bumper; Asteron (#2194) daña aunque el jugador ruede | `Touch_Enemy` de Sonic 2 en todos | - [x] Zuy: original |
| Crabmeat (#1308) | 9 pares de bolas seguidos por pausa | 1 par | - [x] Zuy: original |
| Buzzbomber (#1265–1283) | `D = dx - dy` sin valor absoluto | condición simétrica | - [x] Zuy: original |
| Frog (#1631) | `attack_count = -Random(40)` | 0 fijo | - [x] Zuy: original, con generador pseudoaleatorio con semilla por nivel para que los replays sigan siendo deterministas |
| Velocidades (`speed n` de Fusion, duraciones de animación) | Valores exactos del `.mfa` | estimados (`n/8`, `BUZZ_FIRE_PAUSE = 30`, ciclos del ShooterBot 16/8) | - [x] Zuy: original; donde el dato no esté extraído, se marca como estimado en la constante |
| Reloj al reaparecer en un Lamp Post | El poste guarda `General Time 2` en `J` (#1926) | `cp.time` guardado sin usar; se reaparecía con el reloj corriendo | - [x] Zuy (2026-12-05): se restaura el tiempo guardado en el poste; si la muerte fue por tiempo agotado (Time Over), el reloj vuelve a 0. Cada jugador lleva su propio reloj del acto (regla 6c), separado de `Level.tick_count` |
| Muerte contra el jefe (G214) | Los Lamp Post de Final Fall están siempre antes del combate | — | - [x] Zuy (2026-12-06): al morir contra el jefe, el combate se reinicia desde el comienzo (jefe con toda su vida, entrada desde el inicio); el reloj vuelve al tiempo guardado en el poste, como en la fila anterior |
| Replay oficial del Acto 1 (A20) | — | — | - [x] Zuy (2026-12-06): una corrida limpia completa hasta el final del acto **y** un segundo replay que muere y reaparece en un Lamp Post (incluida una muerte contra el jefe); los dos con hash idéntico en dos corridas headless |

Correcciones obvias que decide el orquestador (se quedan como en A9):

| Dónde | Defecto | Corrección | Decide |
|---|---|---|---|
| Final Fall 1, Mantis (#1660–1661) y Butterfly (#1683–1685) | No suman a la cadena de puntos | Suman como los demás | - [x] Orquestador |
| Final Fall 1 y 2, plantillas fuera del mapa (buzzbomber, crabmeat, asteron, shooter_bot, frog, Lamp Post; ver entrega A9) | Objetos fuera del frame | `ObjectLoader` los descarta | - [x] Orquestador |
| Mantis (#1629 y #1630) | Eventos duplicados: `C` sube 2 por frame | Se conserva `FROG_ATTACK_STEP = 2` (es el ritmo que se juega) | - [x] Orquestador |

## Fin de acto de Final Fall: defectos y preguntas del bloque A14 (2026-12-06)

Eventos del frame 9 (`docs/eventos/final-fall-fin-de-acto.txt`). La extracción no se tocó.

Defectos y correcciones (regla 11b):

| Dónde | Defecto en el `.mfa` | Corrección en el port | Decide |
|---|---|---|---|
| Acto 1: cápsula (`Active object 18`, base, botón, 2 puertas, 10 animales; layout ids 95-148) | Contenido muerto en el acto 1. `J` (cápsula lista) solo se pone con `H == 2` (#2061) y el acto 1 termina con el letrero (`H == 1`). El botón (#2062) no mira `H` ni `J`, así que pisarlo daría `D = 1` sin jefe. | `ActEnd` no carga la cápsula con `H == 1` (`unused_capsule_parts = 15`). | - [x] Orquestador |
| Acto 1 y 2: letrero del layout (`Active 41`, id 11 en y = -19 en el acto 1) | Letrero sobrante. #2087 lo destruye al empezar; ya cae fuera del mapa (descartado por `ObjectLoader`). | No se carga ningún letrero del layout. El letrero lo crea #2030. | - [x] Orquestador |
| Acto 1: puertas del layout (`Active 45` / `46`, ids 95 y 100) | #2065 las destruye al empezar; las que caen las crea el botón (#2062). | No se cargan las del layout. | - [x] Orquestador |
| #1957 / #1958 y #1963 / #1964, #1961 / #1962 | Eventos duplicados (el segundo de cada par repite al primero sin la condición del sensor de la plataforma). | Una sola condición por par. | - [x] Orquestador |
| Botón de la cápsula (#2062) | No exige `J == 1`: en el acto 2 se podría pisar antes de derrotar al jefe y terminar el acto. | **Pendiente:** exigir `J == 1`. El port lo deja como el original. | - [ ] Zuy |
| Plataforma del jefe (#2218-#2220) | No es un defecto: A14 leyó #2218 sin su negación (`docs/eventos/negadas-f9-f10.txt`). La condición es "el jugador NO está encima", así que al irse caminando la plataforma sube. | Corregido en A14b (`boss_platform.gd`). | - [x] Orquestador (AUD-A14, A14b) |

Diferencias del frame 10 (Acto 2) revisadas en A14b. El port sigue al frame 10 en el Acto 2:

| Dónde | Diferencia con el frame 9 | En el port | Decide |
|---|---|---|---|
| Frame 10 #1684 (≈ #1769) y sin #1963 / #1964 | La Y de la vista nunca se congela: baja de nuevo cuando B baja con `J == 1`. | Sin congelado de Y en el acto 2. | - [x] Orquestador (se sigue el frame) |
| Frame 10 #1870 | Con `J == 0` y la cámara a la izquierda del disparador min, `M` copia `Master_Camera A`. | Copia el centro de la vista. Tras bloquearse la cámara el port ya no distingue `Master_Camera A` del centro: si el jugador retrocede en la arena, `M` no baja. | - [ ] Orquestador |
| Frame 10 #2030 (≈ #2112) | Siguiente frame 51 en vez de 6. | `BONUS_NEXT_FRAME_BY_FRAME`. | - [x] Orquestador (se sigue el frame) |
| Frame 10 #1980, #2007, #1952, #1878 | Cambian solo canales de sonido y música, y `Player_Others A` no se toca en #1952. | Sin cambios: no se portan. | - [x] Orquestador |
| Frame 10, `bossplatform` | No hay eventos ni instancias en el layout del acto 2. | Sin plataformas del jefe. | - [x] Orquestador |

Preguntas de diseño (no las decide el ejecutor):

| Tema | Qué falta | Valor provisional del port | Decide |
|---|---|---|---|
| X del letrero (#2030) | El volcado no trae el padre del `Create('Active 41' at 0,-500)`; solo se ve que Y se pone en el borde superior de la vista menos 32. | X = centro de la vista cuando aparece. | - [ ] Zuy |
| `aspect` del ini `stats` (#2098-#2101 contra #2394-#2397) | No existe en el port. Con `aspect == 0` los paneles se mueven 23 / -17 px por tick en lugar de ±20. | `aspect == 1` (20 px por tick). Resuelto en A24: cada modo usa su velocidad (ver sección A24). | - [x] Orquestador |
| Forma de las plataformas del jefe | No se sabe si son sólidas por todos lados o solo por arriba. | Sólidas (`SolidObject.solid_always`). | - [ ] Zuy |
| `L` de #2064 (`AnimNum('Active 47')`) | Se lee una sola vez al empezar; si no fuera 0 el acto no terminaría por la cápsula. | `L = 0` (animación inicial de los animales). | - [ ] Zuy |
| Redondeo y velocidades | Y de Fusion es entera (`Y + A / 2` se trunca); velocidades de movimiento a `n / 8` px por tick; 80 ms = 5 ticks, 40 ms = 2 ticks. | Marcados ESTIMADO en `physics_constants.gd`. | - [ ] Zuy |
| Sensor del botón de la cápsula (#2062) | No se conoce el tamaño de `Player_SensorBottomBig`. | Ancho del jugador y 4 px bajo sus pies (`CAPSULE_SENSOR_DEPTH`, ESTIMADO). | - [ ] Zuy |
| Eventos de cámara no portados | #1752-#1759 y #1763 (adelanto horizontal de `Master_Camera` y límite izquierdo con `fangstart`) son de la cámara propia de Fusion; el port usa la de Sonic 2 con los topes de #1954, #1955, #1964 y #1770-#1772. | Sin ellos. | - [ ] Zuy |
| Otros estados sin equivalente | `Player_Others A` (#2034, #2062: no hay Super en el port), `Player_Others D / E` (#2313), `EvenMoreValues M` y la música (#1796, #1826-#1830, #1960). | No se portan. | - [ ] Zuy |
| Límites del jugador en la arena del jefe | La cámara se bloquea pero los límites del jugador (`Sonic_LevelBound`) no se cierran. | Sin cerrar. | - [ ] Zuy |
| Plataformas del jefe con varios jugadores (regla 6c) | El original tiene un solo jugador. ¿La plataforma se hunde con que uno esté de pie encima, o hace falta otra regla (por ejemplo, hundirse más con dos)? | Se hunde si cualquiera está de pie encima y sube cuando ninguno lo está. | - [ ] Zuy |

## Plataformas de Final Fall Act 1: defectos del original (bloque A11, 2026-12-05)

Hallazgos en frame 9 (`Final Fall Act 1`) al portar las plataformas de la ruta de Sonic (regla 11b):

| Dónde | Defecto en el `.mfa` | Corrección en el port | Decide |
|---|---|---|---|
| `Platform End` (6 instancias, `kind: trigger`, `trigger_type: platform_fall_stop`) | Tiene 0 eventos y 0 calificadores en frame 9 (y en frame 10). Las 6 instancias están debajo de los 7 `PlatformFall` (ids 252 y 276 comparten id 323) 3–5 px por encima del borde superior del terreno sólido; en Fusion `PlatformFall` se detiene solo al solapar backdrop (`code=-23`, #1899/#1900) o el agua (#1902). | Se retira `stop_y` de `PlatformFall` y `ObjectLoader`: `PlatformFall` se detiene únicamente al tocar terreno sólido (capa A) o el nivel del agua (#1902/#1903, compensando +13 px hotspot->centro). Los 6 triggers siguen en la lista inerte. | - [x] Orquestador (se retira `stop_y`) |
| `PlatformFall` (#1903 y #1904) | #1903 fija `Y = Y('General_Water_Horizon') - 10` cuando Flag 2 está ON, pero #1904 (`Always`) sobreescribe `Y = AltVal B` sin haber clavado `B` en `agua - 10`, por lo que la plataforma queda ligeramente por debajo de `agua - 10`. | Al alcanzar el límite de agua (`water_y - 10 + 13`) se fijan `y`, `y_sub` y `ysp_sub = 0`. | - [ ] Orquestador |
| `MovingBlock 2` (#1728–#1730) | No tiene su propio temporizador `B`/`D`: #1729 avanza `C` de `MovingBlock 2` solo cuando `MovingBlock1.B == 60`. Si faltara `MovingBlock1` en un acto, `MovingBlock 2` nunca se movería. | Cada `MovingBlock` lleva su propio `pause_timer` y `move_steps` con el mismo ciclo (59 ticks de pausa + 180 de movimiento), avanzando cada tick cargado o no (sin depender de `mark_obj_gone`), manteniendo la sincronización exacta entre `MovingBlock1` y `MovingBlock 2`. | - [ ] Orquestador |
| `MovingBlock1` / `MovingBlock 2` (#1731, defecto de port de A11 corregido en A15b) | En A11, `MOVING_BLOCK_COS_27` truncaba `Cos(C) * 27` hacia cero antes de sumar/restar a `A`, dando `+1 px` de desfase frente a `int(A ± Cos(C) * 27)` de Fusion en la mitad del ciclo donde `±Cos(C) * 27 < 0` y no es entero. | `MOVING_BLOCK_COS_27` guarda `round(cos(C) * 27 * 4096)` y `MovingBlock.cos_offset()` aplica `(phase_sign * val) >> 12` (suelo con el signo dentro, 360/360 grados idénticos a Fusion, unificado con `SpikedRam`). | - [x] Orquestador (AUD-A15 hallazgo 2) |
| `Rotate Block` (id 8, `pos = (1376, -193)`) | Plantilla colocada fuera del mapa (`y < 0`) que #1910 teletransporta al `Rotate Hang Position` más cercano al jugador (se rompe con dos jugadores). | `ObjectLoader` descarta `Rotate Block` por estar fuera del mapa y deja las 6 `Rotate Hang Position` inertes para un bloque futuro (requiere mecánica de colgarse, calificador 46). | - [ ] Orquestador |
| `Knux Rocks` (5 instancias, calificadores `[14, 33]`, #2160) | En el `.mfa` solo apagan solidez con Knuckles (`A == 2`); para Sonic son paredes sólidas. En A11 quedaron inertes al tratarse como ruta de Knuckles. | Deben ser sólidas para Sonic (#2160, calificadores `[14, 33]`); pendiente del bloque de objetos de ruta / personajes. | - [x] Hecho en A15 (`knux_rock.gd`) |

Pregunta de diseño para Zuy (hallazgo 6 de AUD-A11, multijugador regla 6c):

| Tema | Pregunta | Decide |
|---|---|---|
| Reinicio de plataformas en respawn (`Level._respawn`) | Con varios jugadores, ¿las plataformas se reinician al reaparecer cualquier jugador o solo cuando no queda ninguno vivo? | - [ ] Zuy |

### Decorado de Final Fall (bloque A13, 2026-12-05)

Decorado de acto 1 dibujado por `LevelDecor`. Imágenes faltantes: 0 (el manifiesto cubre todos los ids; no hubo `push_warning`). El JSON no se tocó (regla 11b).

| Dónde | Defecto | Corrección propuesta | Decide |
|---|---|---|---|
| Act 1, `Active 75` en (9000, 624) | Duplicado en capas 1 y 3 del decorado | Ya decidido en bloque B6 (ver sección "Final Fall: objetos y layout", línea ~155: dejar una sola copia) | - [x] Orquestador (bloque B6) |
| Act 1, `Backdrop 38` (`image: 1746`) en (9885, 840) | Duplicado en capas 1 y 3 del decorado; el JSON conserva el `.mfa` tal cual (regla 11b) | Dejar una sola copia en la capa que corresponda | - [ ] Orquestador (obvia) |
| Act 1, objetos de decorado con y < 0 o x < 0 (p. ej. `Backdrop 61` en (4436, -843), capa 1) | Piezas por encima o a la izquierda del mapa; se dibujan, pero solo se ven con la cámara fuera del mapa (la cámara está limitada a [0, ancho] x [0, alto]) | Revisar en la vista si alguna tapa algo; si no, descartarlas al cargar | - [ ] Orquestador (obvia, tras revisión visual de Zuy) |
| Act 1, parallax (`Extension:KcBoxB`, capa 0) | No dibujado todavía | Bloque aparte (fondo con parallax) | - [ ] Zuy |

**Pendiente de optimización para Fase 6 (Android):** medición en auditoría AUD-A13 (PC headless, Ryzen AI 7 350): 155 ms en `LevelDecor.build`, 299 ms en carga completa de `final_fall_1.tscn`, 1312 `Sprite2D` creados simultáneamente y doble parseo de `act1.json` (y `manifest.json`). Se optimizará al perfilar en Android (partición/reuso de JSON y reducción de nodos en carga).

## Arietes con pinchos y Knux Rocks: defectos y decisiones del bloque A15 (2026-12-06)

Eventos revisados: frame 9 (`Final Fall Act 1`, G4 `#69–#72` y G222 `#2160–#2166`) y frame 10 (`Final Fall Act 2`, G224 `#2198–#2201` y G218 `#2087–#2093`). Ambos actos son idénticos en condiciones, acciones, constantes y las 10 coordenadas relativas de `Knux Rocks 2`; no se encontraron eventos de G222 fuera de grupo ni valores incoherentes entre los frames 9 y 10.

| Dónde | Defecto u observación en el `.mfa` | Corrección o estado en el port | Decide |
|---|---|---|---|
| Final Fall 1, `Active 67` (id 6, `(3849, -278)`) y `Active 69` (id 7, `(4087, -195)`) | Instancias de plantilla colocadas por encima del mapa (`y < 0`). | `ObjectLoader` las descarta por estar fuera de `[0, ancho) × [0, alto)` (quedan 4 + 3 = 7 arietes activos en el Acto 1). | - [x] Orquestador (regla de paletas de B6) |
| Final Fall 2, `Active 67` (id 9, `(4332, 0)`) y `Active 69` (id 17, `(4548, 128)`) | Instancias en el borde superior del mapa (`y = 0` y `y = 128`), en posición análoga a las copias de plantilla descartadas del Acto 1; al caer en `y >= 0`, `ObjectLoader` las instancia (7 + 9 = 16). | Se instancian por estar dentro del mapa; pendiente revisar visualmente si son restos de plantilla que conviene retirar. | - [ ] Zuy |
| `Knux Rocks` (#2160 / #2087) y ausencia de `character_id` en `Player` | En el `.mfa`, `Player_MovementValues A == 2` pone `Flag 0 ON` en `Knux Rocks` de forma global para desactivar su solidez (`qualifiers [14, 33]`). Además, `Player` aún no declara un campo de personaje (`character_id`). | En el port, la comprobación se hace por jugador (regla 6c): `SolidObject` para `A != 2` y rotura por sensores para `A == 2`. `KnuxRock.is_knuckles(p)` lee `p.get("character_id")` si existe y, mientras tanto, `p.get_meta("character_id", 0)` (`2` = Knuckles). Cuando se porte la selección de personajes en `player.gd`, bastará con exponer `var character_id := 0`. | - [x] Orquestador (puente temporal sin tocar `player.gd`) |
| `Knux Rocks 2` (#2164 / #2091), velocidad `Random(20)` | La conversión exacta de `speed n` del movimiento integrado de Fusion sigue marcada como estimada desde A9. | Se usa `KNUX_ROCK_CHUNK_SPEED_UNIT = 0x20` (`n / 8` px/frame, mismo criterio estimado que A9). | - [ ] Zuy (pendiente de confirmación general de `speed n`) |

Preguntas de diseño para Zuy (multijugador, regla 6c):

| Tema | Pregunta | Decide |
|---|---|---|
| Reinicio de `Knux Rocks` en respawn (`Level._respawn`) | Al reaparecer un jugador tras morir, ¿las `Knux Rocks` ya rotas deben restaurarse (como ocurre hoy en `_respawn`, igual que las plataformas de A11) o permanecer rotas hasta reiniciar el acto? | - [ ] Zuy |

## Habilidades propias de Sonic del fangame (decisión de Zuy, 2026-12-06)

Revisadas en frame 9 (`Final Fall Act 1`): peel-out (G3 `#37–#44`), salto de pared (G75 `#595–#596`, G85 `#710–#714`) y chaos dash (G86 `#717–#722`). Ninguna estaba en el port.

| Tema | Decisión | Decide |
|---|---|---|
| Portar peel-out, salto de pared y chaos dash | Se portan las tres como en el original (bloque A17), con los valores de Fusion llevados a la escala de Sonic 2 (1 px/frame de Fusion = 256 subpíxeles). | - [x] Zuy |
| Velocidad del chaos dash | En el original (`B × 1.2` al pasar 100 ticks con `|B| >= 5`) el impulso es muy bajo. Se adapta a las físicas nuevas: valor propio en `physics_constants.gd`, provisional hasta que Zuy lo vea en video. Hay partes del nivel pensadas para movimientos que con las físicas originales no salían al 100%. | - [x] Zuy (adaptar); - [ ] Zuy (valor final) |

### Bloque A17: hallazgos, defectos y valores provisionales (2026-12-06)

Eventos copiados a `docs/eventos/final-fall-a17.txt` (tabla de códigos y variables al inicio del archivo).

Defectos del original (regla 11b) y su corrección en el port:

| Acto, evento u objeto | Defecto | Corrección propuesta | Decide |
|---|---|---|---|
| `Active 27` (frame 9 `#595/#596`, `#2367/#2368`; frame 10 `#521/#522` y su `G250` equivalente) | No es un defecto (corrige el diagnóstico de A17, leído de un volcado sin negaciones). `#595/#596` piden **no** solapar `Active 27`, que es el marco del borde de pantalla (hueco, borde rojo; 330 o 439 px de ancho según el aspecto), no una zona de pared. | Sonic se pega a cualquier pared que toque el sensor, salvo si el sensor toca el borde izquierdo o derecho de los límites de cámara (`Level.touches_camera_edge()`). `ObjectLoader` sigue descartando `Active 27` como `unused_template`. | - [ ] Orquestador (ver tabla siguiente) |
| Peel-out, `G3 #39/#40` (frame 10 `#41/#42`) | Soltar arriba con `CS.G == 80` exacto no cumple `> 80` ni `< 80`: no pasa nada; con `joystick(1)` como estado (no flanco) sale un tick más tarde con `G == 81`. | `> 80` sale, cualquier otro valor (incluido 80) se cancela (`PEELOUT_CHARGE_TICKS`). | - [x] Orquestador (corrección obvia; confirmar) |
| Peel-out, animación `G3 #42-#44` | Huecos en `CS.G == 40` y `CS.G == 80`: no cambia de animación (se queda la anterior). | Se replica: `1..40` anim 1, `41..80` anim 2, `> 80` anim 29. | - [x] Orquestador |
| Chaos dash, `G86 #722` | El destello `starl 4` usa `Timer every(30)`: son **30 ms** (el delay de Fusion es en milisegundos, ver `entregas/auditoria-A9b.md`), no 30 ticks como decía el encargo de A17. | Cada 2 ticks a 60 Hz (`CHAOS_DASH_STAR_INTERVAL_TICKS`). Si Zuy lo quiere más espaciado, cambiar esa constante. | - [ ] Zuy (ver tabla de provisionales) |

Salto de pared tras la auditoría AUD-A17 (bloque A17b):

| Tema | Decisión propuesta | Decide |
|---|---|---|
| (a) Paredes del salto de pared | En todas las paredes salvo en el borde de cámara, como el original. | - [ ] Orquestador |
| (b) Pegarse también en pendientes | El original no filtra el ángulo y el port tampoco: hoy en una pendiente de 45° sí se pega. | - [ ] Zuy |
| (c) Deslizamiento de `#712` | Portado: pegado, Sonic resbala 1 px por tick (`WALLJUMP_SLIDE_SPEED`) y aterriza si llega al suelo. | - [ ] Orquestador |

Valores provisionales de A17 (Zuy los fija tras verlos en video):

| Constante | Valor | Origen y motivo | Decide |
|---|---|---|---|
| `CHAOS_DASH_SPEED` | `0x0A00` (10 px/frame) | Adaptación de Zuy: mínimo tras el impulso. El original multiplica `B × 1.2` (`CHAOS_DASH_MULT_NUM/DEN` = 6/5), que con `|B| ≈ 5..6` da 6..7 px/frame. | - [ ] Zuy |
| `CHAOS_DASH_STAR_INTERVAL_TICKS` | `2` | 30 ms de Fusion = 1,8 ticks, redondeado a 2. Genera muchos destellos. | - [ ] Zuy |
| `WALLJUMP_SENSOR_MARGIN` | `2` px | ESTIMADO: alcance del sensor grande (`SensorLeftBig/RightBig`, `Z == 1`) sobre los sensores E/F; mismo margen que `KNUX_ROCK_SENSOR_MARGIN`. | - [ ] Zuy / orquestador |
| Semántica de `joystick(16)` con código `-4` | "salto pulsado" (`jump_pressed`) en el salto de pared (pegarse y saltar desde la pared) y para empezar el peel-out | Decidido por Zuy (2026-12-08, bloque A32): antes A17 usaba `jump_held` en el salto de pared; ahora tanto pegarse como saltar desde la pared exigen una pulsación nueva (`jump_pressed`). | - [x] Zuy (2026-12-08, A32) |
| Chaos dash en el aire | Cuenta `xsp` (el `B` del original es la velocidad X en el aire) y también al rodar: el evento no tiene condición de suelo. | Se replica. | - [ ] Zuy |

Preguntas para Zuy:

| Tema | Pregunta | Decide |
|---|---|---|
| Paredes del salto de pared | **¿En qué paredes se permite el salto de pared?** Datos (corregidos en A17b): `Active 27` es el marco del borde de pantalla y el original lo pide negado, así que permite todas las paredes salvo ese borde; el port hace hoy eso. Opciones: (a) ninguna, (b) todas las paredes sólidas (como ahora), (c) zonas que Zuy marque a mano (habría que volver a añadirlas). | - [ ] Zuy |
| Borde del salto de pared (AUD-A17b) | `Level.touches_camera_edge()` compara el sensor con los límites del nivel, pero `_level_bound` deja a Sonic 16 px dentro, así que nunca se cumple: hoy el port permite el salto en **todas** las paredes. En el original, `Active 27` es un marco del tamaño de la **pantalla visible** (320 o 428 px), no del nivel. Opciones: (a) bordes de la vista visible, como el original (con varios jugadores, la vista de cada cámara); (b) bordes del nivel con el margen de `_level_bound`; (c) quitar la excepción. | - [ ] Zuy |
| Super Sonic | El original tiene variantes de peel-out y chaos dash para `A == 1` (Super Sonic, `PlayerSkin_Sonic 2`, efecto `Super Sonic 2`). El port aún no tiene Super; no se portaron. | - [ ] Orquestador (con el bloque de Super) |
| Tails y Knuckles | Las tres habilidades son solo de Sonic (`GlobalVal B == 0`). El jugador del port todavía no tiene personaje; no se filtra por personaje. | - [ ] Orquestador |

## Disparadores de Final Fall: defectos y decisiones del bloque A16 (2026-12-06)

Eventos volcados en `docs/eventos/final-fall-a16.txt` (frames 9 y 10). Implementación en `port/engine/level/level_triggers.gd`.

| Dónde | Defecto u observación en el `.mfa` | Corrección propuesta o estado en el port | Decide |
|---|---|---|---|
| Final Fall 1 (`id 5`, `(2219, -455)`) y Final Fall 2 (`id 1`, `(2451, -445)`; `id 2`, `(512, -442)`), `Secret Sensor` (`zone_secret`) | Todas las instancias están por encima del mapa (`y < 0`, caja `32×421` termina en `y = -34` / `-21`) y ningún evento las mueve: son inalcanzables. Además el sonido difiere entre actos (`Sample('54')` en Acto 1 `#2131` frente a `Sample('Secret!')` + escritura `Ini` en Acto 2 `#2058`). | `ObjectLoader` las descarta por estar fuera de `[0, ancho) × [0, alto)` (regla de paletas de B6). `LevelTriggers` soporta `zone_secret` para actos que sí lo coloquen dentro del mapa. | - [ ] Orquestador (inalcanzables) |
| Final Fall 1, `inside 2` (`#2213` G225 y `#2331` fuera de grupo) | `#2213` fija `background = 1` al solapar `inside 2` sin condición; `#2331` repite exactamente lo mismo pidiendo `background == 0` (evento redundante). | Se ignora `#2331`. | - [ ] Orquestador |
| Final Fall 2, `cutscebe 3` (`music_trigger_3`, `#2283`) | Al tocar `cutscebe 3`, la acción de destrucción borra `cutscebe 2` en vez de `cutscebe 3` (error de copia de `#2282`). | Al portar música/cinemáticas, destruir o consumir `cutscebe 3`. | - [ ] Orquestador (pendiente de bloque de música/cinemáticas) |
| Final Fall 1 y 2, `cutscebe 4` (`cutscene_trigger_4`) | Comportamiento distinto entre actos: en Acto 1 (`#2330`, `id 352` en `(6020, 2425)`) destruye `Great! A WALL!` para Knuckles; en Acto 2 (`#6`, `id 6` en `(3901, -55)`) arranca la música y está fuera del mapa (`y < 0`, inalcanzable). | En Acto 2 se descarta por `y < 0`; en Acto 1 queda inerte hasta portar `Great! A WALL!` / A18. | - [ ] Orquestador |
| Final Fall 1 (`Active 10`) y Acto 2 (`Active 20`, en `(451, -22)` fuera del mapa), `butterfly_anchor` | No es un disparador estático: `#1677`/`#1592` lo mueven a `(792, -25)` en cada tick y `#1678`/`#1593` lo colocan sobre `Butterfly` al atacar para dañar (`#1679`/`#1594`). En A9 `Butterfly` ya daña directamente por `TouchResponse`. | Queda inerte (auxiliar ya cubierto por `Butterfly` en A9). | - [ ] Orquestador |
| Final Fall 1 y 2, `Active 31`–`33` (`special_ring_id_1..3`) | En Acto 1 (`Active 32/33` en `y = -41`) y Acto 2 (`Active 32/33` en `y < 0`, `Active 31` en `y = 2068 >= 2000`) están fuera del mapa porque Fusion solo compara su `X ± 200` contra `Active 28` (`#1933–#1935`, `#1848–#1850`). | Anotado para A19 (anillos gigantes): leer sus `X` antes del filtro de mapa, como hace `ObjectLoader` con `pushspring_limit_*`. | - [ ] Orquestador (pendiente de A19) |
| Final Fall 1, `FlagAllowXto1` (`fall_intro_unlock`, `#2391`) frente a `SONIC_HEIGHT_RADIUS` | En Sonic Worlds (`y_radius = 14`), Sonic aterriza en `y = 1974` y `Player_CharacterSensor` (imagen 400: `27×34`, hotspot `(13, 20)`) llega a `y = 1988`, solapando `FlagAllowXto1` (`y ∈ [1987, 2019)`). En el port (Sonic 2, `SONIC_HEIGHT_RADIUS = 19`), Sonic aterriza en `y = 1968` y `1968 + 14 = 1982 < 1987` nunca lo tocaría, dejando el control bloqueado para siempre. | `LevelTriggers.character_sensor_box` extiende el borde inferior a `max(14, y_radius + 1)` (`1968 + 20 = 1988 > 1987`), desbloqueando en el frame exacto del aterrizaje (frame 219). | - [ ] Orquestador (adaptación necesaria para evitar bloqueo) |
| Final Fall 2, `#2190` (`G222`, `Timer < 500 ms` y `X > 1500`) | En Fusion (`ot=-4, code=-2`), `timer: 500` va en ms (`0,5 s / 30 ticks` a 60 Hz), `code=-2` es `<` (`code=-1` es `>`) y `comparison: 34` no es el operador. Fija `background = 1` durante los primeros `30` ticks tras carga o respawn cuando `X > 1500`, sin sobrescribir `bg_inside` (`2`) después de esos `0,5 s`. | Corregido en `level_triggers.gd` (`_bg_timer_ticks < BG_FF2_CHECKPOINT_TICKS`, `BG_FF2_CHECKPOINT_TICKS := 30`, incremento tras `_step_bg`). | - [ ] Orquestador: #2190 = primeros 0,5 s tras carga o respawn (Timer en ms, code=-2 es '<'), AUD-A16b |

Preguntas de diseño para Zuy (multijugador, regla 6c):

| Tema | Pregunta | Decide |
|---|---|---|
| `bg_*` con varios jugadores | En Fusion solo existe un jugador; hoy `LevelTriggers` evalúa cada jugador en orden de `level.players` (gana el último que solape). Con varios jugadores, ¿el estado de fondo (`background_state`) debe seguir solo a `camera.target` (`players[0]`) o a cualquier jugador? | - [ ] Zuy |
| `knuckles_spring_filter` con varios jugadores | En Fusion (`#2206`/`#2173`), si `GlobalVal(1) == 2` se destruye `RedSpring_Up 2` para todo el acto. Si coinciden Sonic y Knuckles en el mismo nivel, ¿el resorte se elimina para todos o solo se ignora para Knuckles? | - [ ] Zuy |
| `fall_intro_lock` / `fall_intro_unlock` con varios jugadores | En Fusion (`#2214`), Knuckles destruye ambos disparadores globalmente; hoy `LevelTriggers` evalúa el bloqueo por jugador e ignora a Knuckles sin afectar a Sonic. ¿Se mantiene por jugador? | - [ ] Zuy |
| Primer tick libre de `fall_intro` | Como `triggers.step(self)` corre tras `p.step()` (orden de `#2390` en Fusion), en el tick 1 el jugador recibe 1 tick de entrada real antes del bloqueo. ¿Se conserva el primer tick libre de `fall_intro`, como en Fusion, o se bloquea antes del primer `p.step()`? | - [ ] Zuy |
| Política de `background_state` con varios jugadores y respawn | Con varios jugadores y al reaparecer (`on_player_respawn`), ¿qué política se adopta para `background_state`? Propuesta: el estado lo fija el último jugador que respawnea o pisa el disparador. | - [ ] Zuy |
| Ampliación de `character_sensor_box` | Para compensar `SONIC_HEIGHT_RADIUS` (19 px frente a 14 px de Sonic Worlds) y tocar `FlagAllowXto1` en el frame 219, ¿se aprueba ampliar el borde inferior de `character_sensor_box` a `max(14, y_radius + 1)`? | - [ ] Zuy |
| Sonido secreto por acto (`Secret Sensor`) | En actos donde `Secret Sensor` sea alcanzable, el original reproduce `Sample('54')` en Acto 1 (`#2131`) y `Sample('Secret!')` en Acto 2 (`#2058`). ¿Se mantiene distinto por acto o se unifica? | - [ ] Zuy |

## Condiciones negadas mal leídas en A9–A16 (bloque NEG, 2026-12-06)

Cruce completo en `entregas/cruce-negadas-2026-12-06.md`. Se detectaron 6 errores (en A9, 3 en F9 y 3 equivalentes en F10):

| Dónde | Defecto | Corrección propuesta | Decide |
|---|---|---|---|
| `port/engine/objects/frog.gd:65-66` (F9 `#1625`, `G182`) | `#1625` pide `!Mantis Badnik animation(5)` (no saltando, en el suelo sin atacar) y `X > Player.X` para girar a la izquierda; el port gira solo durante el salto (`if not landed:`) y nunca en el suelo (`test_a9_badniks.gd:726-745`). Corregido en NEGb. | Orientar `facing_left` hacia el jugador más cercano en suelo (`not jumped` y `landed and not attacking`), manteniendo fija la orientación durante el salto. | - [ ] Orquestador |
| `port/engine/objects/frog.gd:65-66` (F9 `#1626`, `G182`) | `#1626` pide `!Mantis Badnik animation(5)` (en el suelo sin atacar) y `X < Player.X` para girar a la derecha; el port gira solo durante el salto (`if not landed:`). Corregido en NEGb. | Misma corrección que F9 `#1625`: orientar en suelo sin ataque y congelar orientación durante el salto. | - [ ] Orquestador |
| `port/engine/objects/motobug.gd:53-62` (F9 `#2174`, `G223`) | `#2174` pide `!HazardEnemy_Test 2 animation(1)` (en movimiento) para destruir al Motobug al atacar (`Z == 1`); el port exige `stopped()` (`if not stopped(): return false`) y lo destruye parado, mientras que `#2172`/`#2173` parado solo rebotan sin destruirlo. Corregido en NEGb. | En `Motobug.touch()`: destruir al atacar (`attacking`) solo cuando `not stopped()`; cuando `stopped()`, aplicar únicamente el rebote/inversión de `#2172`/`#2173` (solo `p.invincible` lo mata en cualquier estado). | - [ ] Orquestador |
| `port/engine/objects/frog.gd:65-66` (F10 `#1540`, `G177`) | Equivalente en Acto 2 de F9 `#1625`: `#1540` exige `!Mantis Badnik animation(5)` para girar a la izquierda, pero `frog.gd` gira solo en el salto (`not landed`). Corregido en NEGb. | Misma corrección que F9 `#1625`. | - [ ] Orquestador |
| `port/engine/objects/frog.gd:65-66` (F10 `#1541`, `G177`) | Equivalente en Acto 2 de F9 `#1626`: `#1541` exige `!Mantis Badnik animation(5)` para girar a la derecha, pero `frog.gd` gira solo en el salto (`not landed`). Corregido en NEGb. | Misma corrección que F9 `#1626`. | - [ ] Orquestador |
| `port/engine/objects/motobug.gd:53-62` (F10 `#2101`, `G219`) | Equivalente en Acto 2 de F9 `#2174`: `#2101` exige `!HazardEnemy_Test 2 animation(1)` (en movimiento) para morir al atacar, pero `Motobug.touch()` lo destruye parado (`stopped()`). Corregido en NEGb. | Misma corrección que F9 `#2174`. | - [ ] Orquestador |

## A18a

Parallax de Final Fall: defectos y dudas encontrados al leer los eventos (frames 9 y 10). Los datos ya están en la clave `parallax` de los layouts (ver `entregas/entrega-2026-12-06-A18a.md`).

| Dónde | Defecto o duda | Corrección propuesta | Decide |
|---|---|---|---|
| Paso por tick, F9 `#1856` (G201) frente a F10 `#1771` (G196) | El signo de `AltVal Y(24)` cambia entre actos: `K + Y` en el Acto 1 y `K − Y` en el Acto 2. En el Acto 2 casi todas las piezas animadas restan de `Y` (`#1899`, `#2179`, `#2184`), así que bajan igual. `hp1.3` suma 5 en ambos actos (F9 `#2209`, F10 `#2179`): baja en el Acto 1 y sube en el Acto 2. | No corregir en la extracción. Al portar, decidir el sentido de `hp1.3` en el Acto 2 tras compararlo con el original. | - [ ] Zuy |
| `hp1.1`–`hp1.4`, F9 `#236` frente a F10 `#162` | El factor X (`D`) es `0.8`, `0.9`, `0.85` y `0.95` en el Acto 1 y `1` en las cuatro en el Acto 2. | Conservar los valores de cada acto salvo que en video se vea como un error. | - [ ] Zuy |
| `Level_Parallax_Piece*`, F9 `#236` y F10 `#162` | Ninguna recibe `F` en la preparación; `Level_Parallax_Piece 4` y `5` tampoco reciben `G`. | Extraer como `null`; el port los trata como 0 si los valores alterables iniciales del objeto lo confirman. Decidido: `null` en el JSON y el renderizador usa 0. | - [x] Orquestador |
| `schema_version` de los layouts (encargo A18a) | Subirlo a 2 hace que `port/engine/objects/object_loader.gd:112` y `port/engine/render/level_decor.gd:56` rechacen los layouts, y A18a no permite tocar `port/engine/`. | Mantener `schema_version = 1` y añadir `parallax` como clave nueva. Decidido así. | - [x] Orquestador |
| Imagen y caja de KcBoxB distintas: `hp1.1`, `hp1.2`, `Level_Parallax_Piece 15` y `16` (F9); `hp1.3`, `hp1. 3`, `hp1. 6`, `ff2. 6`, `Level_Parallax_Piece 15` y `16` (F10) | La imagen no mide lo mismo que la caja, ni la caja es múltiplo exacto de la imagen. No se sabe cómo la pinta KcBoxB: mosaico, recorte o estirado. | Decidido: el tamaño de caja del `.mfa` no importa, porque `#237`/`#163` la redimensionan al iniciar el frame a `((H / A) + 2) * A` por `B`. Con `A` = ancho de la imagen y `B` = alto de la imagen, la imagen se repite en mosaico horizontal sin costuras (con `A` = ancho de caja, `hp1.3` del Acto 2, de 639 px en una caja de 320, mostraría un corte). Sin recorte ni estirado. | - [x] Orquestador |
| `expr_111`, `expr_112`, `expr_115`, F9 `#235` y F10 `#161` | Hipótesis sin confirmar: ancho de la imagen, alto de la imagen y desplazamiento Y. `expr_115` no se exporta. | Decidido para A18b: `A` = ancho de la imagen, `B` = alto de la imagen, `C` = `y` de la instancia. Con `E = 1` la pieza queda fija en vertical respecto a la vista, que es lo esperable en un fondo. Se revisa en video. | - [x] Orquestador |

## A18b

Dibujo y movimiento del parallax de Final Fall (`port/engine/render/level_parallax.gd`).

| Dónde | Duda o hipótesis | Estado en el port | Decide |
|---|---|---|---|
| Visibilidad, F9 `#2207`/`#2208` y F10 `#2174`–`#2178`, `code` 142 y 143 | El volcado no da el nombre de la acción. Hipótesis: 142 = mostrar y 143 = ocultar (con `background == 0` en el Acto 1 se ven las `Level_Parallax_Piece*` y no las `hp1.*`). | Implementado con la hipótesis. Se confirma comparando con el original en video. | - [ ] Orquestador |
| F10 `#2176` frente a `#2177` (`Ini 'stats','aspect'`) | Con `background == 1` hay dos variantes: `aspect == 1` (4:3, según `docs/eventos/final-fall-a17.txt`) muestra `hp1.2` y oculta `hp1. 7`; `aspect == 0` (16:9) hace lo contrario con `hp1. 7` y `hp1.2`. El port no tiene `aspect`. | Se porta `#2176` (`aspect == 1`), como en A14. Zuy (2026-12-07, decisión #3): en 16:9 (principal) va `#2177`; `#2176` solo en el modo 4:3. Bloque A24. | - [x] Zuy |
| Posición entera (F9 `#1856`, F10 `#1771`) | Fusion guarda la posición en enteros; se asume que trunca hacia cero la suma completa, no cada término. Con ese truncado `X` puede valer `vista_izq − A` (antes de truncar, ese extremo es abierto). La caja sigue cubriendo la vista. | `int()` sobre `X` e `Y` finales. | - [ ] Orquestador |
| Orden entre piezas | Se asume que el orden de instancias del frame es el de dibujo: la última queda delante (`Level_Parallax_Piece 16` en el Acto 1, `Level_Parallax_Piece 5` en el Acto 2). | Orden de hijos = orden del layout; `z_index` -4 para todo el parallax. | - [ ] Orquestador |
| F10, `hp1. 2` | Ningún evento de visibilidad (`#2174`–`#2178`) la nombra, pero `#2179` la anima. | Visible siempre; las piezas posteriores en el layout la tapan donde son opacas. Revisar en video. | - [ ] Orquestador |
| F10 `#2178`, `hp1. 7` | Con `background == 2` no se nombra: conserva la visibilidad anterior. Con `aspect == 1` ya venía oculta. | Reproducido tal cual. | - [ ] Orquestador |
| F10 `#1899` | La fila de A18a dice que `#1899` también resta de `AltVal Y`. El encargo A18b limita la Y animada a `#2179`–`#2185` y ese evento no se leyó. | Portado en A20: `ff2. 6` baja 0,25 por tick mientras `Y > -240`, sin condición de `background`. Solo con el grupo 209 activo (ver sección A20). | - [x] Orquestador |
| Reaparición del jugador | El port no reinicia el frame al reaparecer: `F`, la Y animada y la visibilidad del parallax continúan. | Sin reinicio. | - [ ] Orquestador |
| Ancho de la vista | La caja se calcula una vez, en el primer paso (como `#237`/`#163`). Si el ancho de la vista cambiara en marcha (pantalla adaptable), no se recalcula. | Sin recálculo. | - [ ] Orquestador |

## A19a

Minijefe Fang del Acto 1 (frame 9). Eventos en G5, G6, G7, G10 y G189. El mapa de valores completo está en `entregas/entrega-2026-12-06-A19a.md`.

### Defectos del original

| Dónde | Defecto | Corrección en el port | Decide |
|---|---|---|---|
| F9 `#83` | Lleva la condición de sistema `Never` (`Special code=-2`): código muerto. Si corriera, quitaría la bandera 2 de `fangstart` nada más empezar y Fang no se movería. | No se porta. El paneo de cámara ocurre solo tras la derrota (`#148`, `#84`–`#92`). | - [x] Orquestador |
| F9 `#76` | No exige la bandera 0 de `fangstart`: quien salte por encima de `fangstart` y toque `fangboss` queda frenado (`#81`) para siempre. | `#76` solo se evalúa si la entrada ya empezó. | - [x] Orquestador |
| F9 `#75` | La entrada solo empieza al solapar la caja de `fangstart`: pasando por encima se salta la pelea. | Empieza cuando un jugador vivo cruza la franja horizontal de `fangstart` a cualquier altura por encima del borde inferior de su caja (o solapándola); por debajo de ese borde, no. | - [x] Zuy, 2026-12-06 |
| F9 `#76` | Con la corrección de `#75`, un jugador sin control que cruce `fangboss` por encima de su caja no se frenaría y seguiría empujado a la derecha sin control (bloqueo). | La misma regla que `#75`: se frena al cruzar la franja horizontal de `fangboss` por encima de su borde inferior (o solapándola). | - [x] Orquestador (consecuencia de la decisión de Zuy) |
| F9 `#84`/`#86`, `#85`/`#87`, `#88`/`#90`, `#89`/`#91` | Eventos duplicados: el paneo avanza 2 px por tick, no 1. | Se porta el efecto (2 px por tick). | - [x] Orquestador |
| F9 `#125`/`#126` | La bandera 2 de `Active 8` nunca se apaga: Fang dispara una sola bala en toda la pelea. | Se porta tal cual: una sola bala. | - [x] Zuy, 2026-12-06 |
| F9 `#101`–`#103` y `#119`/`#120` | Desactiva y reactiva el grupo 7 para rearmar la frase. | Equivale a un cerrojo `K`: una frase por salto. | - [x] Orquestador |

### Hipótesis sin confirmar

| Dónde | Hipótesis | Estado en el port | Decide |
|---|---|---|---|
| `Player_MovementValues` `L` (`#476`, `#502`) | `L` es "en el suelo" (1) o "en el aire" (0), no un modo fácil. Fang va a 2 px por tick con el jugador en el suelo y a 5 con el jugador en el aire. | `Player.grounded`. | - [ ] Orquestador |
| `Player_MovementValues` `Z` (`#546`–`#564`) | `Z` es "el jugador ataca". | `rolling`, `spindash` o forma Super. | - [ ] Orquestador |
| `Player_MovementValues` `S` (`#81`) | Sin identificar. | No se porta. | - [ ] Orquestador |
| `Sound.expr_232` | Volumen del canal 32 (música del nivel). Se asume que vale 100 al entrar. | `FANG_LEVEL_MUSIC_VOLUME`. | - [ ] Orquestador |
| Movimiento propio de `Active object 3` | Los eventos no dan la velocidad de la bala (es el movimiento del objeto en el `.mfa`, que no está volcado). | 6 px por tick, en horizontal. ESTIMADO. Se ajusta en video y se leerá del `.mfa` en un bloque futuro de herramientas. | - [x] Zuy, 2026-12-06 |
| Colisiones | Fusion usa máscaras de píxeles; el port usa la caja de la imagen (Fang 115x72) y cajas estimadas para `Player_SensorBottomBig`, `LeftBig` y `RightBig`. | ESTIMADO. Revisar en video. | - [ ] Orquestador |
| `Qualifier:52` (`#174`–`#178`) | Agrupa los restos de Fang (`Active 76`–`80`). | Se asume. | - [ ] Orquestador |

### Reglas del port con varios jugadores (el original tiene uno)

| Dónde | Regla | Decide |
|---|---|---|
| Entrada (`#75`–`#82`) | Solo pierde el control y camina el jugador que tocó `fangstart`; su estado en el suelo decide la velocidad de Fang. Si muere o sale, lo hereda el primer jugador vivo. | - [x] Zuy, 2026-12-06 |
| Golpes (`#127`–`#134`) | Cada jugador se evalúa por separado, en el orden de `level.players`. El primer golpe del tick pone `D = 40` y los demás ya no golpean ni reciben daño del cuerpo (la bala sí daña). | - [ ] Zuy |
| `#131` | El golpe "con invencibilidad" (`EvenMoreValues C > 0`) usa `Player.invincible`; no exige atacar. | - [x] Orquestador |
| `#130` con `#134` | Rodando en el suelo, el original daña al jugador y a la vez quita un golpe a Fang. Se porta tal cual. | - [x] Zuy, 2026-12-06 |

### Preguntas para Zuy

| Tema | Pregunta y opción que quedó | Decide |
|---|---|---|
| Reaparición | Los eventos no la tratan (el original reinicia el frame). Opción: si la pelea no terminó y no queda otro jugador vivo, vuelven Fang, sus 8 golpes, la música del nivel y la cámara libre. Con otro jugador vivo, la pelea sigue. Ganada la pelea, no se repite (aunque el original la repetiría si el Lamp Post queda antes). Sí, como se propuso. | - [x] Zuy, 2026-12-06 |
| Salir de la arena | La cámara queda congelada, pero nada encierra al jugador ni a Fang: pueden salir de la vista (Fang patrulla 767 px y la vista mide 320). ¿Añadir paredes? Decidido: sin paredes, como el original. | - [x] Zuy, 2026-12-06 |
| Saltarse la pelea | Pasando por encima de `fangstart` (y < 2444) no empieza la pelea. Con las físicas nuevas puede ser posible. Opción: como el original. | - [x] Zuy, 2026-12-06: no; ver la fila `#75` |
| Bala | Velocidad estimada de 6 px por tick y un solo disparo en toda la pelea. Se deja un solo disparo; la velocidad se ajusta en video y se leerá del `.mfa` en un bloque futuro de herramientas. | - [x] Zuy, 2026-12-06 |
| Temblor (`Player_Others M`) | `fang.shake` y `fang.shake_ticks` se calculan pero la cámara no los aplica (falta en el dibujo). El original además destruye badniks cercanos mientras `M > 0` (p. ej. Mantis y Butterfly); no se porta en este bloque. | - [ ] Orquestador |
| Dibujo y audio | Fang, bala, huida y restos no se dibujan todavía; música y sonidos son peticiones por señal (`sound_requested`, `music_requested`, `effect_requested`) sin reproductor. | - [ ] Orquestador |

## A19b

Anillo gigante (`Active 28`) de Final Fall: frame 9 G9 `#160`–`#164`, G211 `#1932`–`#1947`, G244 `#2346`–`#2349`; frame 10 G6 `#94`–`#98`, G206 `#1847`–`#1862`, G236 `#2302`–`#2305`. El mapa de valores está en `entregas/entrega-2026-12-06-A19b.md`.

### Defectos del original

| Dónde | Defecto | Corrección en el port | Decide |
|---|---|---|---|
| F9 `#1942` / F10 `#1857` | Código muerto: exige 7 esmeraldas y la bandera 1 del anillo, pero esa bandera solo se pone tras la bandera 0 (`#1938`), que exige menos de 7. | No se porta. El +50 se da una sola vez (`#1937`). | - [x] Orquestador |
| F10 `#97` frente a F9 `#163` | Solo el acto 2 limita los destellos (menos de 20 `sparklegold`). | El límite de 20 vale en los dos actos. Con un destello cada 2 ticks y 35 ticks de vida no se alcanza con un solo anillo. | - [x] Orquestador |
| F10 `#1859` frente a F9 `#1944` | El acto 1 oculta `PlayerSkin_Tails'Tails` (acción 26) y el acto 2 lo destruye (acción 24). | Sin efecto en el port: se oculta el jugador entero. | - [x] Orquestador |
| F10, `Active 28` id 4 en (7430, −111) | Queda por encima del borde superior del mapa. Su identificador es 0 (`Active 31`, x = 7436, y = 2068). | Corrección del port (A19c): se mueve a (7430, 225) (`GIANT_RING_POSITION_FIXES`) y el acto 2 carga 3 anillos, este con identificador 0. Ahí la caja no pisa terreno y el suelo queda debajo (y = 274 en x = 7430). `act2.json` no cambia. | - [x] Zuy, 2026-12-07 |
| F9 `#1937`/`#1938` | Solo ocultan 4 sprites de escudo (no `Shield_Normal`) y no cambian el estado del escudo, así que otros eventos pueden volver a mostrarlo. | Se quita el escudo (cualquiera de los cuatro del port, incluido el normal). | - [x] Zuy, 2026-12-07: sí |

### Hipótesis sin confirmar

| Dónde | Hipótesis | Estado en el port | Decide |
|---|---|---|---|
| Condiciones `Timer` (`code=-1` / `code=-2`) | `-1` es "mayor que" y `-2` "menor que", en ms desde el inicio del frame (como en A9 y A16). | Cuenta `Level.tick_count`, que no se reinicia al reaparecer. | - [ ] Orquestador |
| `GlobalVal(23:X)` (`#1932`) | Lo pone la Special Stage al volver con la séptima esmeralda (frame 6, no volcado). Sirve para quitar el anillo junto al que reaparece el jugador. | `SaveState.seventh_emerald_return`. | - [ ] Orquestador |
| `GlobalVal(10:K)` = `Storyboard.expr_8` | Es el número del frame al que hay que volver. | `SaveState.return_frame` guarda el `frame_index` del port (−1 = sin vuelta). | - [ ] Orquestador |
| `every(40 ms)` (`#163`) | 2,4 ticks se redondea a 2, como en A14. | `GIANT_RING_SPARKLE_TICKS = 2`. | - [ ] Orquestador |
| Vida del destello (`#162`) | Animación 0 de `sparklegold`: 7 imágenes a velocidad 20, sin repetir. | 35 ticks. | - [ ] Orquestador |
| Toque (`Player` solapa `Active 28`) | Fusion usa máscaras de píxeles. | Caja de 28x28 del jugador contra la caja de la imagen 2525 (52x62). ESTIMADO. | - [ ] Orquestador |
| `Sound` `code=15 [32]` (`#1938`) | Detiene o baja el canal 32 (música del nivel). | No se porta: no hay reproductor. | - [ ] Orquestador |
| `Player_MovementValues` `M = 48` (G99 `#820`) | Congela al jugador: pone a 0 `S`, `T` y `U` (velocidades) en cada tick. | Velocidades a 0 y el nivel deja de avanzar a ese jugador. | - [x] Orquestador |

### Reglas del port

| Dónde | Regla | Decide |
|---|---|---|
| `#1933`–`#1936` | El anillo usado se quita en el primer tick, no a los 500 ms, para que no se vea y desaparezca. | - [x] Orquestador |
| Varios jugadores (`#1937`, `#1938`) | El primer jugador que toca, en el orden de `level.players`, decide. Con menos de 7 esmeraldas solo ese jugador queda oculto y sin control; mientras haya una petición pendiente, los demás anillos no responden. Los otros jugadores siguen jugando. | - [x] Zuy, 2026-12-07: sí |
| Varios jugadores (`#163`, `#1932`) | La distancia en X vale con cualquier jugador vivo. | - [ ] Orquestador |
| Jugador capturado | No recibe daño de los objetos (invulnerabilidad mientras dura) y su reloj de acto no avanza. | - [x] Orquestador |
| Anillo sin identificador | Con menos de 7 esmeraldas no responde (en el original guardaría la vuelta sin llegar a entrar). No ocurre en Final Fall. | - [x] Orquestador |
| Claves de `Ini` | El acto 1 guarda `'0'`–`'2'` y el acto 2 `'3'`–`'5'`. `SaveState` usa (acto, identificador 0–2). | - [x] Orquestador |

### Preguntas para Zuy

| Tema | Pregunta y opción que quedó | Decide |
|---|---|---|
| Anillo de +50 y muerte | Con 7 esmeraldas el original reinicia el frame al morir y el anillo vuelve, así que los +50 se pueden repetir. En el port el anillo sigue quitado hasta recargar el nivel. | - [x] Zuy, 2026-12-07: sí, el +50 no se repite tras morir |
| Transición a la Special Stage | `#1944`–`#1947` (destello `Ring Flash` y sonido `EnterSS` a los 30 ticks, cambio de frame a los 90 y colocación al volver) quedan para el bloque de la Special Stage. | - [ ] Orquestador |

## A20

Escena jugable de Final Fall Acto 2 (`port/levels/final_fall_2.tscn`) y F10 `#1899`.

| Dónde | Duda o hipótesis | Estado en el port | Decide |
|---|---|---|---|
| Inicio del Acto 2, F10 G32 `#244`–`#248` y `#2284` | El jugador se coloca en el marcador + (16, 16): Sonic y Tails en (587, 838). `#2284` (jugador sobre `Start the level facing left`, al empezar) lo pone mirando a la izquierda. No hay cinemática de entrada que mueva al jugador. | `Level.FINAL_FALL_2_START`; la escena pone `facing_left = true`. La Y se ajusta (fila siguiente). | - [x] Orquestador |
| Altura del inicio del Acto 2 | La Y del original (838) está en la convención de sensores de Fusion (`#244`: sensor inferior a +12). En el port (radio vertical 19) deja al jugador unos 18 px dentro del suelo: no cae ni sale, y al andar la pared lo expulsa a la derecha a 32 px por tick. | `FINAL_FALL_2_START = (587, 821)`, la altura de reposo sobre ese suelo. La X no cambia. El `player_start` del layout se deja como el original. | - [ ] Orquestador |
| Mirada al reaparecer sin Lamp Post | El original reinicia el frame y `#2284` vuelve a girar al jugador a la izquierda. El port no reinicia el frame y la reaparición conserva la mirada anterior. | Sin cambio (no se toca `port/engine/player/`). | - [ ] Orquestador |
| F10 `#1899` (G209) y `#1878` | El único evento que activa o desactiva el grupo 209 es `#1878` (lo activa al empezar la pelea del jefe, junto con la música `boss`). Se infiere que el grupo empieza inactivo: el volcado no da las opciones del grupo. | `LevelParallax.ff2_group_209_active`, en `false`. El jefe del Acto 2 no está portado, así que en el juego `ff2. 6` no se mueve todavía: el bloque del jefe debe ponerlo en `true` con las condiciones de `#1878`. | - [ ] Orquestador |

## A21

Objetos del nivel dibujados con sus sprites (`port/engine/render/level_objects_view.gd`).

### Regla de visibilidad

El layout y `animations.json` no traen la bandera «visible al inicio» del `.mfa`. La regla sale del `kind` del layout y de los eventos.

| Qué no se dibuja | Fuente |
|---|---|
| `kind` `trigger` (disparadores y sensores). Excepción: los anillos gigantes (`giant_ring`), que se dibujan desde `level.giant_rings`. | `kind`; F9 `#2348` / F10 `#2304` ocultan `Active 31`–`33`; F10 `#2206` oculta `LBlock` y `RBlock`. |
| `kind` `layer_switcher` | `kind` (cambiadores de capa). |
| `kind` `start_marker` | `kind` (marcadores de inicio). |
| `kind` `water` (`General_Water`, `General_Water_Horizon`) | F9 `#1794` / F10 `#1709` los hacen reaparecer; el dibujo del agua queda pendiente. |
| Inertes `enemy` y `hazard` (Eggman, cañones, torretas, Mecha Sonic, fuego, meteoritos, bombas, plantillas) | Jefes y cinemáticas sin portar. F9 `#1965` / F10 `#1879` ocultan a Eggman al cargar. |
| Plataformas `speed_ramp`, `speed_ramp_long`, `speed_ramp_mirror`, `corkscrew_collision`, `rotate_hang` | Sensores: imágenes de máscara lisa; F9 `#1909` / F10 `#1824` ocultan `Rotate Hang Position`. |
| `eggman chase big` | F10 `#2137` lo hace reaparecer. |
| Plataformas del jefe antes de que empiece el jefe | F9 `#5` las hace reaparecer al activarse el grupo 214. |
| Cualquier objeto no `active` o no `loaded`; objetos fuera del mapa (los descarta el cargador) | Estado del motor. |

Los objetos de valores no están en `objects` del layout (van en `skipped`).

| Caso | Qué se hizo | Estado |
|---|---|---|
| Orden entre decorado y objetos de la misma capa | Los objetos van sobre el decorado de su capa (en Fusion se intercalan por instancia). | - [ ] Orquestador |
| Piezas de la cápsula del Acto 1 | No se dibujan: contenido muerto (A14). | - [ ] Orquestador |
| Jefes sin portar y agua | No se dibujan. Pendiente de sus bloques. | - [ ] Orquestador |
| Culling por cámara | Sin él la vista cuesta ~1,8 ms por tick; con él ~0,6. Solo se muestran los sprites cuyo alcance (desde el hotspot) llega a menos de 32 px de la vista. Al volver, la animación recupera los ticks y conserva la fase. El destello de un anillo recogido fuera de la vista se descarta. Un Motobug que arranca fuera de la vista pasa a la animación 0 al volver, no antes: su fase puede diferir de la que tendría sin culling. | Decidido en el bloque. |

### Estados → animación (`animations.json`)

Eventos del frame 9; entre paréntesis o tras «/», los del frame 10. Todo lo demás usa la animación 0, dirección 0.

| Objeto y estado (leído del motor) | Animación | Evento que la elige |
|---|---|---|
| Anillo recogido (`active`) | destello `Active 24` (306), anim 4, una vez | `#1058` |
| Anillos perdidos | `Object_MovingRing` (417), anim 0 | Objeto de los anillos perdidos (`#1053` anima su cuadro) |
| Resorte disparado (`Spring.anim` de disparo) | 1; si el resorte no la tiene (diagonales), 0 | `#1229`, `#1238` (F10 `#1143`, `#1152`, `#1153`) |
| Monitor roto (`broken`) | `Monitor_Broken` (406), anim 0, en el hotspot del monitor | `#1117`–`#1119` |
| Lamp Post encendido (`is_lit`) | 12 | `#1928` / `#1843` |
| Badniks mirando a un lado (`facing_left`) | dirección 16 (izquierda) o 0; con una sola dirección, la que haya (sin voltear) | `#1282`/`#1283`, `#1306`/`#1307` |
| Motobug parado / arrancando / andando | 1 / 2 (una vez) / 0 | `#2182`, `#2183`, `#2188` |
| Mantis quieta / salto / en el suelo / ataque | 0 / 5 / 1 / 2 | `#1645`–`#1646`, `#1649`, `#1632`, `#1648` |
| Buzzbomber vuelo / disparo | 1 / 6 | `#1279`, `#1281` / `#1280` |
| Crabmeat camina / pausa | 1 / 6 | `#1304` / `#1305` |
| Shooter bot quieto / ráfaga | 0 / 6 | `#1706` / `#1705` |
| Asteron dormido / armado | 0 / 1 | `#2191` (F10 `#2118`) |
| Bala del Crabmeat, del Buzzbomber y del Shooter bot | `Badnik_Crabmeat_Bullet` (352), `Badnik_Buzzbomber_Bullet` (416), `Shooterbullet` (1142), anim 0 | Buzzbomber `#1273`/`#1274`; Shooter bot `#1707`–`#1711`; Crabmeat `#1310`–`#1311` (según `crabmeat.gd`; borrado en `#1291`) |
| Lengua de la Mantis | `frogtongueleft` (989) / `frogtongueright` (1033), anim 0 | `#1633`, `#1634` |
| Flechas del Asteron | `stararrowup` (1080), `l` (908), `r` (912), `dl` (916), `dr` (907) | `#2193` |
| Letrero girando / quieto | la de `Signpost.anim` (Sonic: 0 / 1) | `#2049`, `#2050` (F10 `#1967`, `#1968`) |
| Cápsula cerrada / abierta (`Capsule.anim`) | 0 / 12 | `#2062` (F10 `#1980`) |
| Animales de la cápsula (`anim`, `dir`) | la que calcula `Capsule` | `#2077`–`#2082` (F10 `#1995`–`#2000`) |
| Puertas de la cápsula (`Capsule.doors`) | anim 0; las del layout no se dibujan | `#2065`, `#2066`–`#2068` |
| Fang (`anim`, `facing_left`, `visible`) | la que calcula `FangBoss` (0–3) | `#121`, `#122`, `#135`, `#136`, `#143` |
| Bala y huida de Fang | anim 0 | `#125`, `#143` |
| Anillo gigante (`active`) | 0 | `#1936` (se destruye) |

### ESTIMADO

| Caso | Qué se hizo | Estado |
|---|---|---|
| ESTIMADO: avance de cuadros | El acumulador de `PlayerAnimator` (acum += speed; cada 100, un cuadro). La velocidad es `min_speed` de los datos. | - [ ] Orquestador |
| ESTIMADO: resortes horizontales y hacia abajo disparados | El original no cambia su animación (`#1230`–`#1235` no la ponen); el port usa la 1 si el resorte la tiene, como los verticales. | - [ ] Zuy |
| ESTIMADO: duración del resorte comprimido | La del estado de disparo del motor (Obj41 de S2), no la de la animación de Fusion. | - [ ] Orquestador |
| ESTIMADO: posición de proyectiles, lengua, anillos perdidos y destello | Imagen centrada en el centro de la caja de contacto del motor (en el destello, el del anillo). | - [ ] Orquestador |
| ESTIMADO: capa de lo creado en juego | z 0 (la del jugador), dibujado encima de él. El destello usa la capa de su anillo. | - [ ] Orquestador |
| Pendiente | Icono que sube del monitor, destellos del letrero y del anillo gigante, desaparición del anillo gigante (anim 4), restos de Fang y de las Knux Rocks, explosiones, puntos, agua, giro de `Rotate Block`, jefes sin portar. | - [ ] Orquestador |

## A22

Grabación y reproducción de la entrada (`port/engine/input/replay_file.gd`, `port/engine/replay/`). No son defectos del original.

| Caso | Qué se hizo | Estado |
|---|---|---|
| Datos extra en el archivo | Además de lo pedido: `screen` (la pantalla decide qué objetos carga la cámara) y `checks`, el hash acumulado cada 60 ticks. | - [ ] Orquestador |
| Tick de «REPLAY DIVERGE» | Es el primer check que no coincide (precisión de 60 ticks) o, si todos coinciden, el último tick. | - [ ] Orquestador |
| Acto al reproducir | Lo manda la cabecera del archivo; un `--acto` distinto se ignora con aviso. | - [ ] Orquestador |
| Pantalla al grabar | La del proyecto (320 × 224), fijada antes de `setup()`. Si cambia la resolución (decisión #3), los replays viejos siguen usando la suya. | - [ ] Orquestador |
| Hash de estado | `ReplayFile.hash_step` repite el cálculo de `test_replay_a2.gd` y `test_a3_modos.gd` (A22 no podía tocarlos); una prueba comprueba que coinciden. Esas pruebas podrían pasar a usarlo. | - [ ] Orquestador |
| Anillo gigante en una sesión | La sesión no atiende la Special Stage: el jugador queda capturado y ya no se graban más ticks. | - [ ] Orquestador |
| Reanudar tras la reproducción | Al acabar, el juego sigue con entrada neutra; no se devuelve el control al teclado. | - [ ] Orquestador |

## Revisión visual del replay de ejemplo (2026-12-07)

Primera revisión con ventana, sobre `tests/replays/ff1-ejemplo.sxr` (A22). Cuadros grabados con `--write-movie`.

| Punto | Qué se ve | Estado / corrección | Decide |
|---|---|---|---|
| Sonic flota ~7 px | La física apoya bien: centro en y = suelo − 19 (radio de Sonic 2). Pero en los sprites de `PlayerSkin_Sonic` (60×60) el hotspot está solo 13 px sobre los pies. Fusion pone el sprite en la X/Y del jugador (`#355`), así que el desfase viene de usar el radio de S2 con los sprites de XG. | Desplazar solo el dibujo (animador) para que los pies toquen el suelo, por pose (bola, radio 14). Bloque A23. Captura del original (Zuy, 2026-12-07, mismo sitio que el tick 239 del replay): los zapatos quedan sobre la línea del césped, con las puntas de la hierba tapando apenas la suela. | - [x] Orquestador |
| Columna dorada del Acto 1 (x ≈ 1196, y ≈ 2032), tras la ladera de la flor roja | No es pared: Sonic se detiene en el borde del césped (x = 1186, entrada neutra) de pie (anim 0: su centro no pasa del borde, así que no hay equilibrio), igual que en el original. Lo que falla es el dibujo: en el original (capturas y video de Zuy, 2026-12-07) el borde derecho de la columna queda ~21 px a la izquierda del borde del césped; en el port la columna cae encima del borde (~40 px más a la derecha). No aparece en `decor` de act1.json cubriendo ese punto: rastrear de dónde sale. | Corregir la posición del dibujo en A23; la colisión no cambia. | - [x] Orquestador |
| Zona negra a la izquierda (cuadro 500 del replay) | Gran área negra en pantalla. | Igual en el original (captura de Zuy, 2026-12-07): el muro es negro con piedras doradas. Correcto, sin cambios. | - [x] Zuy |

## A23

Correcciones de dibujo; la física y los replays no cambian.

| Caso | Qué se hizo | Estado |
|---|---|---|
| Pies de Sonic | `desplazamiento = height_radius + 1 - pie`, donde `pie` es la mediana del borde inferior opaco (desde el hotspot) de las imágenes de la animación y dirección. Gira con el sprite. Se aplica también en el aire. En la pose de pared (anim 28) es 0: no hay suelo que tocar. | - [ ] Orquestador |
| Columna dorada: origen | Es `Level_Parallax_Piece 4` (imagen 5702, D = 0.77). La fórmula de F9 `#1854`-`#1856` estaba bien portada; usa el borde izquierdo de la vista, y la del original mide 427 px (`INVENTARIO.md`) frente a 320 del port. El desfase es `53 × D` px de mundo (41 px en esta pieza) en cualquier posición de cámara salvo junto a los bordes del mapa. | - [x] Orquestador |
| Columna dorada: corrección | El parallax toma el borde izquierdo de la vista de 427 px centrada donde la del port (`LevelParallax.original_left`), sin salirse del mapa. Afecta a todas las piezas de parallax de los dos actos (todas usan la misma fórmula; cada una se mueve `53 × D` px). Con una vista de 427 px o más no hace nada. | - [x] Orquestador |
| Modo 4:3 del original | La referencia es el video de Zuy, en 16:9. Con `aspect == 1` (4:3, vista de 320 px) el original colocaría el fondo como lo hacía el port antes de A23. Zuy (2026-12-07, decisión #3): 16:9 es la principal y 4:3 será una opción; en 4:3 el margen es 0. Bloque A24. | - [x] Zuy |
| Resolución | El port muestra 320 px de ancho y el original 427: se ven unos 53 px menos por cada lado. No se cambia en A23. Zuy (2026-12-07, decisión #3): pasa a 427 × 224 en 16:9, con opción 4:3 (320 × 224). Bloque A24. | - [x] Zuy |
| Cámara fija del jefe | Con la cámara bloqueada, el margen se calcula igual (centrado); no hay referencia del original para esa zona. | - [ ] Orquestador |

## A24

Pantalla 427 × 224 (16:9) por defecto y modo 4:3 (320 × 224), decisión #3. El modo vive en `port/engine/screen_mode.gd`; el motor lee el ancho de la vista de la cámara, así que un replay se comporta según la pantalla de su archivo.

### Marcado para Zuy (cambia cómo se juega)

| Caso | Qué pasa | Estado en el port | Decide |
|---|---|---|---|
| Carga y descarga de objetos (`MarkObjGone`, `OBJ_GONE_RANGE`) | En S2, `$280` = 128 + 320 de pantalla + 192. Dejarlo en 640 con 427 px de vista reduce el margen por delante en 107 px. Ampliarlo cambia cuándo se activan y se reinician badniks, plataformas y peligros respecto a 320. | Ampliado: `$280` más lo que la vista pase de 320, redondeado a `$80` (768 en 16:9, 640 en 4:3). Alternativa: 640 en los dos modos (tampoco hace aparecer nada dentro de la pantalla: carga al menos hasta cámara + 512). | - [ ] Zuy |
| Todo lo que usa los bordes o el centro de la vista, en 16:9 | La vista es 107 px más ancha: el letrero rebota entre bordes más separados, las balas y la huida de Fang y los animales de la cápsula desaparecen más tarde, y la cámara de jefe se bloquea con el mismo centro pero 53 px más a cada lado. El original en 16:9 usa esos mismos bordes. | Se lee la vista del modo, sin cambiar eventos. En 4:3 se comporta como antes de A24. | - [ ] Zuy |
| Marco del borde de pantalla (`Active 27`, 330 o 439 px) y salto de pared | Sigue pendiente la fila «Borde del salto de pared (AUD-A17b)»: el port compara con los límites del nivel, no con la vista. | Sin cambios en A24. | - [ ] Zuy |

### Eventos que leen `aspect` (frames 9 y 10)

| Eventos | Qué hacen (`aspect == 1` es 4:3; `== 0`, 16:9) | Estado en el port | Decide |
|---|---|---|---|
| `#2`, `#3` (los dos frames) | Copian `aspect` a `GlobalVal(29:AD)`. | No hace falta: el modo sale de `ScreenMode`. | - [x] Orquestador |
| F10 `#2174`-`#2177` (G222) | Visibilidad del parallax. `#2174`/`#2175` son iguales; `#2177` (16:9) oculta `hp1.2` y muestra `hp1. 7`, al revés que `#2176`. | Portados los dos. Resuelve la fila de A18b. | - [x] Zuy |
| F9 `#2098`-`#2101` y `#2394`-`#2397`; F10 `#2016`-`#2019` y `#2346`-`#2349` | Paneles del recuento: ±20 px por tick en 4:3; +23 / −17 en 16:9. | Portados los dos. Resuelve la fila de A14. | - [x] Orquestador |
| F9 `#655`-`#696` (G82), F10 `#581`-`#622` (G79) | Mueven `Active 34` / `Active 35` respecto a los bordes de la vista (±160 en 4:3, ±210 en 16:9). | No portados (esos objetos no existen en el port). | - [ ] Orquestador |
| `#2367`/`#2368` (`GlobalVal AD`, G250) y su equivalente del frame 10 | Eligen la animación de `Active 27` y activan los grupos 252/254/203 (4:3) o 253/255/204/258 (16:9): posición de `GUI_Pause` y de `Active 34`, y la tarjeta de nivel. | No portados (sin marco, pausa ni tarjeta), salvo G258 (paneles, arriba). | - [ ] Orquestador |
| F9 `#2385` (G256), F10 `#2339` (G247) | En 16:9, sobre `Active 50`, `Active 51` y `Act` (tarjeta de nivel). | No portados. | - [ ] Orquestador |

### Otros

| Caso | Qué pasa | Estado en el port | Decide |
|---|---|---|---|
| F10 `#2178` en 16:9, `hp1. 7` | `#2178` no la nombra: al pasar de `background` 1 a 2 sigue visible en 16:9 (en 4:3 ya estaba oculta). | Reproducido tal cual. Revisar en video. | - [ ] Orquestador |
| Límite derecho del jugador | Sigue en ancho del nivel + 40 en los dos modos: la vista se resta y se vuelve a sumar. | Sin cambios. | - [x] Orquestador |

## A24b

La vista 16:9 pasa a 427 × 240 (decisión #3); 4:3 sigue en 320 × 224. Donde la sección A24 dice 427 × 224, ahora es 427 × 240.

| Caso | Qué pasa | Estado en el port | Decide |
|---|---|---|---|
| Cámara vertical con 240 | El bias de S2 es alto/2 − 16: pasa de 96 a 104. Mirar arriba y abajo conserva el recorrido (+104 / −88), así que el jugador queda a 208 y 16 px del borde superior (en 224: 200 y 8). | Se aplica la fórmula de S2 al alto de la vista. | - [ ] Orquestador |
| Parallax del acto 2 con `background` 2: última fila | `hp1. 3`, `hp1. 5` y `hp1. 6` están en y = −1 con 240 de alto, y `hp1. 4` en −241 con 480: acaban en la fila 238 de la pantalla. Con 224 de alto no se veía. La fila 239 puede mostrar otra capa o el color de fondo. Deducido de los datos, no visto en pantalla. | Sin cambios (datos del original). Revisar en la revisión visual. | - [ ] Orquestador |

## A25

Terreno dibujado contra colisión en los dos actos de Final Fall. Solo dibujo; la colisión, la física y los replays no cambian.

| Caso | Qué pasa | Corrección | Decide |
|---|---|---|---|
| Orden de dibujo del decorado (defecto de extracción, regla 11b) | `tools/fusion/export_layout.py` ordena `decor` por `(layer, y, x, object_handle)` y pierde el orden de instancia del `.mfa`, que es el orden de dibujo de Fusion. Una pieza de follaje con `y` mayor que la del césped queda delante. En el valle del Acto 1 (`Backdrop object 28`, imagen 2372, y = 2034, sobre `Backdrop 57`, y = 2020) tapa hasta 22 px de césped. En el video del original el césped va delante del arbusto. La colisión coincide al píxel con la cima opaca del césped. | En el port: tabla en `LevelDecor` (follaje de suelo y piezas con césped); cada pieza de follaje se dibuja detrás de las piezas con césped de su capa que se solapan con ella. `port/assets/` no cambia. | - [ ] Orquestador |
| Tramos que siguen con diferencia > 2 px (defecto o diseño del original) | Follaje de la capa High sobre el suelo (Acto 1, x 1881-1912); bordes de las piezas de loop (`Active 72`, `Active 75`, `Backdrop 28`) con 3 a 12 px de arte por encima de la colisión; columnas sueltas en el borde de `Backdrop 84` / `Active object 7`; cimas en y = 0 (Acto 2, borde superior del mapa) y x 10102-10108. Además, en el Acto 2, x 5387-5508, el césped (`Backdrop 68`, y = 1522) queda 11 px bajo la colisión del bloque de tierra `Backdrop 47` (y = 1511). Deducido de posiciones y máscaras; sin contrastar con el overlay del original. | Sin cambios. Contrastar con `decompiled/collision/` en la auditoría. | - [ ] Orquestador |
| Corrección de raíz pendiente | La regla del port es una aproximación: el orden real solo está en el `.mfa`. | Propuesta para el Ejecutor B: exportar en `decor` el índice de instancia (o conservar su orden) y quitar la tabla del port. | - [ ] Orquestador |

## A26

HUD del juego (SCORE, TIME, RINGS y vidas) con los gráficos del original. Solo dibujo.

### Inventario de gráficos (`port/assets/final_fall/`)

| Elemento | Objeto del original | Imágenes | Estado |
|---|---|---|---|
| Rótulo SCORE / TIME / RINGS | `GUI_ScoreTimeRings` (474), animaciones 0 y 1 | 7847; 7847 y 1964 (RINGS rojo), velocidad 12 | Extraído |
| Rótulo alternativo y sombra | `GUI_ScoreTimeRings 2` (963), `timerdividershadow` (972) | 6740, 5147, 5148; 55 | Extraído; el original los oculta al empezar (F9 #2351) |
| Dígitos del HUD | `finalmask*` y sus sombras (Counter) | 0-9: 53, 121, 2347, 2363-2369 (9 × 13) | Extraído. `manifest.json` no guarda el orden de los glifos: se identificó mirando cada imagen |
| Separador del tiempo | `timerdivider` (1029) | 55 (`"`, 8 × 6) | Extraído. No hay `'`: el port recorta el primer trazo de 55 (5 × 6) |
| Icono de vidas | `GUI_Icon` (388) | 5718 Sonic (anim. 0), 1768 Tails (1), 1761 Knuckles (2) | Extraído |
| Contadores antiguos | `GUI_Timer_*`, `GUI_Rings`, `Score_*` | 219-231, 254-330 | Extraídos; no se ven (F9 #31 los oculta o son valores internos) |
| Posiciones de la capa GUI | — | — | No extraídas: `layout/*.json` no exporta la capa `GUI` |
| `GUI_Score`, `GUI_Lives` (objetos Score y Lives) | — | — | Sin imágenes en el manifiesto; el original dibuja `finalmaskscore` y `livesmaskfinal` en su lugar |

### Eventos que controlan el HUD (frame 9; el 10 es igual salvo la numeración)

| Evento | Qué hace |
|---|---|
| #4 | Copia `Score_*` a los contadores `finalmask*` |
| G14 #205 / #206 | `finalmaskrings` > 0: animación 0 del rótulo; == 0: animación 1 (parpadeo de RINGS) |
| G202 #1860-#1863 | `General Time 2` sube 1 por tick; minutos = t / 3600, segundos = (t / 60) mod 60 |
| #1864 | A los 9:59 muere el jugador (ya portado: `TIME_OVER_TICKS`) |
| G198 #1834-#1837 | Cronómetro alternativo en milisegundos (`GUI_Timer_*`), sin centésimas en pantalla |
| G200 #1850 | Fin de la tarjeta del nivel: hace reaparecer los `GUI_*` |
| G230 #2266 / G245 #2351 | Valores de las sombras / las oculta al empezar el acto |
| G257 #2388 | `GUI_Icon` en (10, 216) y `livesmaskfinal` en (57, 212), vista de 224 de alto |

- **Milésimas o centésimas:** el original no tenía ninguna en pantalla. `finalmaskmilli` muestra `Score_Seconds` (segundos), a pesar de su nombre; las capturas muestran `M"SS`.
- **TIME en rojo a los 9 minutos:** no existe. Ningún evento cambia el aspecto del rótulo salvo #205 / #206.
- **Sombras:** los contadores `*shadow` están ocultos (#2351); los dígitos y el rótulo llevan el contorno dibujado en la imagen.

### Decisiones y valores ESTIMADOS

| Caso | Qué pasa | Estado en el port | Decide |
|---|---|---|---|
| Centésimas | Decisión de Zuy: `M'SS"CC` | cc = floor((ticks mod 60) × 100 / 60), con división entera. Va de 00 a 98; 99 no existe a 60 Hz | Zuy (hecho) |
| Tope del tiempo | El original muere a los 9:59 | El dibujo se limita a 35999 ticks (`9'59"98`) | - [ ] Orquestador |
| Posición de la parte de arriba | La capa `GUI` no está extraída | ESTIMADO: medida por comparación de píxeles con `.scratch/video_original/s030.png`. En y puede haber un error de unos 6 px, porque la captura tiene barra de título y recorta la imagen | - [ ] Orquestador |
| Posición de las vidas | #2388 con vista de 224 | Anclada abajo: 8 px (icono) y 12 px (número) bajo el hotspot, en los dos modos | - [ ] Orquestador |
| Anchura del tiempo | Con centésimas el tiempo ocupa más que en el original | ESTIMADO: los minutos quedan donde en el original y el texto crece hacia la derecha, sobre las púas del rótulo | - [ ] Zuy (visual) |
| Glifo `'` | No existe en los assets | ESTIMADO: recorte del primer trazo de `timerdivider` | - [ ] Zuy (visual) |
| Tarjeta del nivel | G200 #1850 muestra el HUD al terminar la tarjeta | La tarjeta no está portada: el HUD se ve desde el primer tick | - [ ] Orquestador |
| Capturas en 4:3 | Con `--write-movie` y `--resolution 320x224`, la película salió a 427 × 240 y la vista 4:3 queda recortada por arriba y por abajo (el HUD se corta solo en la película) | Sin cambios (no es del HUD). Corregir la instrucción de `replay_session.gd` o capturar en 16:9 | - [ ] Orquestador |

## Referencias visuales (2026-12-07)

- **Animaciones de Sonic (objetivo 2):** la mejora se basará en el video de la versión antigua del ReWork oficial (GitHub). Zuy lo descargará; cuando esté, va en `videos/` (fuera de git) y se extraen cuadros con ffmpeg para el bloque de animaciones. Hasta entonces no se rediseña ninguna animación.
- **Tails y Knuckles:** el video solo trae a Sonic. Sus animaciones mejoradas se hacen siguiendo únicamente el estilo artístico de las de Sonic del ReWork (proporciones, número de cuadros, suavizado y sombreado), sin otra referencia externa (Zuy, 2026-12-07).
- **Campo de visión:** el de esa misma versión (decisión #3, 427 × 240).
- **Rotación del sprite en curvas:** continua, siguiendo el ángulo del suelo, con la fluidez de Sonic Mania, en lugar de los pasos de 45° de Sonic 2 (Zuy, 2026-12-07). Solo dibujo. Bloque A27.
- **Rediseño del HUD (Zuy, 2026-12-07):** el HUD se rediseña tomando como referencia una versión que Zuy encontró (captura en `.scratch/ref_hud.png` de `anim`, fuera de git): SCORE, TIME y RINGS compactos arriba a la izquierda, con una barra bajo cada fila; vidas (icono y número) y botón de pausa arriba a la derecha. Los botones táctiles de esa versión no se usan. Hay dos disposiciones: **móvil** (la de la captura: vidas y pausa arriba a la derecha) y **PC** (como el GUI original: vidas abajo a la izquierda, posiciones de `gui.json` de B8), las dos con el estilo rediseñado. El HUD lee su disposición de un archivo de datos y elige la de la plataforma (con opción para forzar una). SCORE, TIME y RINGS conservan los gráficos y números del original; lo que se añade es el fondo de cada fila (placa oscura redondeada con borde, como en la captura). De esa versión solo se toma la UI de gameplay; sus pantallas de opciones, selección de datos o personaje y título no se usan (Zuy, 2026-12-07). Emblema de vidas (detrás de la cabeza): cambia de color según el personaje; con «Sonic y Tails» usa el de Sonic, que es el principal (Zuy, 2026-12-07). Barra de efectos activos (referencia `.scratch/ref_hud_efectos.png`): columna vertical a la derecha con un icono por efecto (escudos, invencibilidad, zapatillas, súper, etc.); el icono del efecto que el jugador tiene activo se enciende, los demás quedan apagados.
- **Barra de efectos:** usa el mismo diseño de placa que SCORE/TIME/RINGS (tramado en malla y contorno de la referencia), no un fondo propio (Zuy, 2026-12-07). Bloque A29b.
- **Ritmo de las animaciones de Sonic:** un poco más rápido que el original: caminar y correr al ritmo de Sonic 3, y la carga del peel-out como la de Sonic CD (Zuy, 2026-12-07). Solo dibujo; el ritmo original queda como opción. Bloque A31. La bola al rodar también gira más rápido según la velocidad, como en Sonic 3; la carga del spindash gira rápido desde el inicio (en S2/S3 su animación va a 1 tick por cuadro), no lenta al empezar como en el original (Zuy, 2026-12-07).
- **Escala de las escenas (Zuy, 2026-12-08):** las cinemáticas y pantallas que en el original tienen otro tamaño (p. ej. «Death Egg Fall», 320 × 480; las de 640 × 480) se ven aplastadas en el original. En el port toda escena usa la misma escala de píxel que el gameplay (×3 entero, vista 427 × 240), sin estirar ni aplastar: el contenido más estrecho o más alto se encuadra con la cámara o con bandas, nunca deformado. Se aplica al portar cada escena.
- **Fuerzas de los resortes (Zuy, 2026-12-08):** vuelven a los valores originales del juego (no los de Sonic 2), porque los impulsos no llevaban a donde el nivel espera. Solo las fuerzas. Bloque A38.
- **Bandas de Möbius / rampas a cuadros (Zuy, 2026-12-08):** videos del original `videos/2026-12-08 14-40-22.mp4` y `14-41-22.mp4` (cuadros en `.scratch/mobius1/` y `mobius2/` de `physics`). Sonic las recorre en bola (animación 7, como dicen los eventos) a lo largo de la banda. Referencia para A35b.
- **Ruta de Knuckles y Fang (Zuy, 2026-12-08, video `videos/2026-12-08 14-49-44.mp4`, cuadros a 4 fps en `.scratch/knuckles_ruta/` de `physics`):** Sonic y Knuckles recorren la misma zona del Acto 1, pero cada uno encuentra su minijefe en un sitio distinto:
  - Con Knuckles se quita un resorte rojo que Sonic sí usa, para obligarle a ir por otro camino. Knuckles rompe unas rocas que solo él puede romper (las `Knux Rocks`) y baja a una zona subterránea de ruinas con cascada, inaccesible para Sonic, donde pelea con Fang en su vehículo con taladro.
  - Con Sonic, la arena de Fang existe en el mapa, pero queda tras esas rocas. Sonic pasa por encima y pelea con Eggman al final del acto.
  - Resumen de Zuy: en el Acto 1, Sonic tiene 1 jefe (Eggman) y Knuckles tiene 2 (Fang en las ruinas y Eggman al final).
  - Consecuencia para el port: Fang (y su franja `fangstart`) solo para Knuckles; el resorte rojo de la ruta se quita con Knuckles. Lo segundo va en el bloque que porte a Knuckles jugable. El fallo de cámara de Sonic venía de que la franja de Fang se activaba aunque Sonic pasara por encima (A37).
- **Eggman con varios jugadores y con Knuckles (Zuy, 2026-12-08, tras la auditoría de A39):**
  - Eggman sigue siempre al primer jugador (J1).
  - Knuckles también pelea con Eggman al final del acto: tiene 2 jefes, Fang y Eggman. Eggman aparece para todos los personajes y el letrero cae igual.
  - Bloque A39b.
- **Escudos e invencibilidad (Zuy, 2026-12-08):** todo escudo se hace invisible mientras dura la invencibilidad. Bloque A36b.
- **Repositorio en GitHub (Zuy, 2026-12-14):** el código va en `https://github.com/Surer46/SonicXGPC`, público, sin promoción ni publicidad. Solo sube el harness, después de pasar todas las pruebas y con los cambios ya en `main`. No se publican versiones compiladas.
- **Velocidad en el aire (Zuy, 2026-12-08, tras jugar el Acto 1):** al caer de una plataforma en peel-out, Sonic no debe frenarse, y el boost sigue en el aire y en bola. Se adopta la regla de Sonic 3 & Knuckles y Mania en el aire: mantener la dirección no recorta la velocidad si ya va por encima del tope. Antes se seguía `Sonic_ChgJumpDir` de Sonic 2, que sí la recorta. Bloque A44.
- **Sacacorchos horizontal (Zuy, 2026-12-08):** la cinta vertical (`Active 23`) le gusta tal como está. La horizontal (`Active 54`) debe funcionar en los dos sentidos, de izquierda a derecha y de derecha a izquierda, y tapar a Sonic en el tramo de detrás, como en el original. Responde la pendiente de A35 sobre el sentido. Bloque A45.
- **Escudos al ahogarse y en el agua (Zuy, 2026-12-08):**
  - Durante la cuenta regresiva del ahogo los escudos siguen visibles; solo se ocultan cuando el jugador muere de verdad. El port ya lo hace así: A36 solo mira `p.dead`.
  - Al entrar al agua, el escudo de fuego y el eléctrico se pierden en el acto. Bajo el agua solo sirven el normal y el de burbuja (agua). El port no lo hace todavía. Bloque A43.
- **Minijefe del Acto 1 con Sonic (Zuy, 2026-12-08):** confirmado con el video `videos/2026-12-08 14-42-33.mp4`: Eggman en el Egg Mobile en una arena plana, suelta fuego, varios golpes, huye y cae el letrero. Bloque A39.
- **Fang en Final Fall (Zuy, 2026-12-08):** Sonic no se enfrenta a Fang en el Acto 1; lo hace Knuckles. Sonic se enfrenta a Eggman como minijefe. El port activaba Fang para Sonic y su cámara de arena bloqueaba el acto. Bloque A37.
- **Efectos de Sonic (Zuy, 2026-12-08):** todos los efectos del jugador del original (boost/chaos dash con destello y estela, polvo al frenar y en el spindash, escudos, invencibilidad, etc.), con referencia en el video `videos/Desktop 2026.12.04 - 20.05.14.01 - Trim.mp4`. Meta de la semana: dejar el Acto 1 limpio. Bloque A36.
- **Sacacorchos (Zuy, 2026-12-08):** la rampa diagonal a cuadros naranjas y negros del Acto 1 está en el original: es un sacacorchos donde Sonic gira con una animación de aspecto 3D. En el port es inerte (`corkscrew_collision`). Hay otra rampa curva a cuadros (junto a un monitor y un resorte rojo inclinado) que debe hacer lo mismo y hoy es solo adorno; A35 cubre todas. Bloque A35.
- **Caída inicial de Final Fall (Zuy, 2026-12-08):** Sonic cae con la animación de caminar; debe usar su animación de caer, que es la misma que al recibir daño en el aire (anim 8). Bloque A34.
- **Salto de pared (Zuy, 2026-12-08):** pegarse y saltar desde la pared piden una pulsación nueva del salto; mantenerlo no encadena nada. Bloque A32.
- **Salto pegado a un desnivel (Zuy, 2026-12-08):** pegado a la pared de un escalón pequeño Sonic no puede saltar; revisar esa colisión y, mejor, todas. Bloque A33.
- **Separador de minutos del HUD:** apóstrofo, `0'14"59` (Zuy, 2026-12-07), aunque una de las capturas de referencia use comilla doble en los dos.
- **Formato del tiempo en el HUD:** con centésimas, como el ReWork (`0'00"66`), no `2"53` como Community's Cut (Zuy, 2026-12-07). Bloque A26.
- **Comportamiento del original:** el gameplay de Community's Cut que grabó Zuy (`videos/2026-12-07 14-37-42.mp4`, cuadros en `.scratch/video_original/` de `anim`).

## A27

Rotación fluida del sprite del jugador, estilo Sonic Mania (decisión de Zuy, 2026-12-07). Solo dibujo.

**Fuentes.** En este bloque no se pudo consultar la web (las herramientas de lectura y búsqueda no tenían permiso), así que ni la Sonic Physics Guide ni el código de Mania / RSDKv5 se leyeron. Lo que se dice de Mania viene de la memoria del ejecutor y va marcado ESTIMADO. La única fuente comprobable dentro del repo es la de Sonic 2 para el aire (`Sonic_JumpAngle`).

| Regla del port | Referencia | Estado | Decide |
|---|---|---|---|
| En el suelo, el sprite toma el ángulo exacto de `ground_angle` (256 unidades = 360°), sin cuantizar y sin suavizado en el tiempo. | Mania gira en pasos mucho más finos que 45°. Según se recuerda, además se acerca al ángulo poco a poco (`Player_HandleGroundRotation`) en lugar de copiarlo. | ESTIMADO. No se porta el suavizado. | - [ ] Zuy |
| Suelo casi plano: con `ground_angle` de 252 a 4 (±5,6°) el sprite queda derecho. | Recuerdo de `Player_HandleGroundRotation` de Mania (`angle <= 4` o `angle >= 0xFC`). | ESTIMADO. | - [ ] Zuy |
| En el aire sin bola (caer de un borde), el sprite sigue a `ground_angle`, que la física devuelve a 0 de 2 en 2 unidades (2,81° por tick). | Sonic 2, `Sonic_JumpAngle` (ya portado en `Player._jump_angle`, `JUMP_ANGLE_STEP`). Mania tiene `Player_HandleAirRotation`, que según se recuerda va al mismo ritmo. | Citado para Sonic 2; ESTIMADO para Mania. | - [ ] Zuy |
| Al saltar, la bola se dibuja sin giro: vuelve a 0 de golpe. | La bola no gira en Sonic 2 (`Sonic_Animate`); en Mania, ESTIMADO. | ESTIMADO para Mania. | - [ ] Zuy |
| No giran: bola, agachado, espera, empujando, equilibrio, spindash. | Lista del bloque A27. En Mania se recuerda que cada animación declara si gira. | Del bloque; ESTIMADO como comportamiento de Mania. | - [ ] Zuy |
| Tampoco giran: mirar arriba, resorte, daño, muerte, ahogo, victoria y pegado a la pared. | Son poses fijas o del aire sin suelo. Sin fuente. | ESTIMADO. | - [ ] Zuy |
| Giran: caminar, correr, carrera rápida (también durante el peel-out) y frenar. | Sonic 2 gira caminar y correr. Que frenar gire no tiene fuente; es lo que ya hacía el port antes de A27. | ESTIMADO (frenar). | - [ ] Zuy |
| Cambio visible respecto a antes de A27: quieto en una pendiente, Sonic queda derecho (antes giraba en pasos de 45°). | Consecuencia de «en espera no gira». | Según el bloque. | - [ ] Zuy |
| Pies en pendiente: los sensores de Sonic 2 apoyan al jugador por el sensor de arriba, así que el centro queda hasta unos 2 px más lejos (o más cerca) del suelo sobre la normal que `height_radius + 1`. El dibujo lo compensa con `(radio + 1)(cos φ − 1) + width_radius · sen φ`, φ medido desde el múltiplo de 90° más cercano. Solo en modo fluido, en el suelo y con el sprite girado. En curvas es una aproximación. | Geometría de los sensores del port; no es una regla de Mania. | Aplicado. Revisar en video. | - [ ] Orquestador |
| Modo clásico: `PlayerAnimator.CLASSIC_ROTATION_DEFAULT` (por defecto `false`) y la variable `classic_rotation` de cada animador devuelven el dibujo anterior a A27. | Opción futura pedida en el bloque. | Disponible; sin menú. | - [ ] Zuy |

La fila «Rotación del sprite en pendientes (A10)» de la tabla de defectos queda sustituida por esta sección.

## A28

Efectos de objetos (`port/engine/render/level_effects.gd`). Solo dibujo. Cierra la fila «Pendiente» de A21, salvo el agua y los jefes sin portar.

### Efectos y eventos

| Efecto | Frame 9 | Frame 10 |
|---|---|---|
| Explosión y puntos del badnik | `#1658`-`#1719`, `#1287`-`#1288`, `#1320`-`#1321`, `#2171`-`#2176`, `#2193`; G229 `#2252`-`#2263` | `#1573`-`#1634`, `#1202`-`#1203`, `#1235`-`#1236`, `#2098`-`#2103`, `#2120`; G227 `#2215`-`#2226` |
| Explosión e icono del monitor | G129 `#1107` y siguientes; `#1168`, `#1170`-`#1179` y siguientes | G127 `#1035`; `#1092`-`#1093` y siguientes |
| Desaparición del anillo gigante | `#1936`, `#1937`, `#1943` | `#1851`-`#1858` |
| Destellos del anillo gigante | G9 `#161`-`#163` | G6 `#95`-`#97` |
| Destellos del letrero | `#2055`-`#2057` | `#1973`-`#1975` |
| Trozos de las Knux Rocks | `#2161`-`#2166` | `#2088`-`#2093` |
| Restos y explosiones de Fang | `#139`-`#144`, `#167`-`#185` | (no hay Fang) |
| Rueda de `Rotate Block` | G208 `#1907`-`#1910`; `#2207`-`#2208` | G203 `#1822`-`#1825` |

### Defectos del original corregidos

| Defecto | Corrección en el port | Decide |
|---|---|---|
| Solo algunos badniks crean `badnikkillpoints`. Lo crean: Mantis (F9 `#1658`, `#1660`-`#1663`; F10 `#1573`, `#1575`-`#1578`), Butterfly (F9 `#1682`, `#1684`-`#1688`; F10 `#1597`, `#1599`-`#1603`) y Shooter bot (F9 `#1715`, `#1717`-`#1719`; F10 `#1630`, `#1632`-`#1634`). Solo explosión: Buzzbomber (F9 `#1287`-`#1288`; F10 `#1202`-`#1203`), Crabmeat (F9 `#1320`-`#1321`; F10 `#1235`-`#1236`), Motobug `HazardEnemy_Test 2` (F9 `#2171`, `#2174`-`#2176`; F10 `#2098`, `#2101`-`#2103`; suma 100 directos) y Asteron al agotarse la mecha (F9 `#2193`; F10 `#2120`). Sin portar y también sin puntos: `HazardEnemy_Test` (F9 `#1255`-`#1259`; F10 `#1170`-`#1174`) y `Active 3` (F9 `#1693`-`#1696`; F10 `#1608`-`#1611`). | Sin corregir hasta que Zuy decida: el port dibuja como el original (el motor sigue sumando los puntos de todos). Opción: `POINTS_ON_EVERY_BADNIK = true` en `level_effects.gd` muestra los puntos en todo badnik destruido con puntos (el Asteron por mecha no suma ninguno). | - [x] Zuy (2026-12-07): todos los badniks muestran sus puntos, por coherencia (defecto del original, regla 11b). `POINTS_ON_EVERY_BADNIK = true`. |
| Hay una sola rueda de `Rotate Block`, que `#1910` mueve al `Rotate Hang Position` cercano al jugador (con dos jugadores o dos anclas cerca, salta). | Cada ancla con un jugador a menos de 240 px en X tiene su rueda. Colgarse sigue sin portar: es solo dibujo. | - [ ] Zuy |

### ESTIMADO

| Caso | Qué se hizo | Estado |
|---|---|---|
| ESTIMADO: duración de explosiones y desaparición del anillo | La animación una vez, con la velocidad de `animations.json` y el acumulador de `PlayerAnimator`. Que Fusion destruya el objeto al acabar la animación 4 no sale de un evento. | - [ ] Orquestador |
| ESTIMADO: posición de «Create at 0,0» | Hotspot del objeto que lo crea (badnik, monitor); el dump no nombra el objeto padre. | - [ ] Orquestador |
| ESTIMADO: capa de los efectos | z 0, encima de los objetos (como lo creado en juego de A21). | - [ ] Orquestador |
| ESTIMADO: semitransparencia de los puntos | `C` de 0 a 128 se toma como alfa = (128 − C) / 128. | - [ ] Orquestador |
| ESTIMADO: sentido del giro de los restos | El ángulo de Fusion es antihorario: giro de Godot = −ángulo. | - [ ] Zuy (visual) |
| ESTIMADO: dirección de `Active 77` (resto de Fang) | La izquierda (16) si va hacia la izquierda. | - [ ] Orquestador |
| ESTIMADO: rueda | Posiciones truncadas a entero; el ángulo sale de `level.tick_count`; con `background` 2 el bloque usa la animación 1. | - [ ] Orquestador |

### Icono de 1up por personaje

| Caso | Qué se hizo | Estado |
|---|---|---|
| Animación de `MonitorIcon_1up` (F9 `#2316`-`#2321`) | Fuera de la forma súper (`Player_Others A == 0`): Sonic 0 (`#2319`), Tails 0 (`#2320`), Knuckles 1 (`#2321`). Las animaciones 5, 5 y 6 (`#2316`-`#2318`) son las de la forma súper (`A == 1`, `#913`), sin portar. La auditoría A28 y el bloque A28b indicaban «0 Sonic, 5 Tails, 6 Knuckles»; se siguieron los eventos. | - [ ] Orquestador |
| El jugador no declara su personaje | Se lee `character_id` (propiedad o metadata, como `KnuxRock.is_knuckles`) del jugador que rompió el monitor; sin dato, Sonic. Hoy siempre es Sonic. | - [ ] Orquestador |

### Fuera del alcance

| Caso | Qué falta | Estado |
|---|---|---|
| Destello de pantalla `Ring Flash` / `Ring Flash 2` (`#26`, `#653`, `#1945`, `#2111`) | Son transiciones que acaban con un cambio de frame, que el port no hace aquí: se quedaría fijo en pantalla. `ActEnd.ring_flash_requested` ya existe. | - [ ] Orquestador |
| Iconos de monitor frente al efecto del motor | El icono dura lo del original (64 ticks; resortes 40), pero el motor aplica el efecto a los 32 (Obj2E de S2). | - [ ] Orquestador |

## A29

**Orden del decorado (aplicado por el orquestador).** `LevelDecor` dibuja cada capa por `draw_order` (B8) y se retira la tabla de follaje de A25. Los tres tramos de `test_a25_terreno.gd` siguen con 0 columnas fuera de ±2 px. En los pares follaje/césped solapados de la misma capa, el follaje queda delante en 11 de 201 pares del Acto 1 (con la tabla: 2) y en 4 de 227 del Acto 2 (con la tabla: 0). Es el orden del `.mfa`; revisar en video. `test_a13_escena.gd` calcula el índice del hijo por `draw_order` (autorizado por el orquestador).

HUD rediseñado (PC y móvil). Solo dibujo: el hash del replay de ejemplo no cambia (134400618). Los datos viven en `port/engine/render/hud_layouts.json`.

**Orden del decorado por `draw_order`:** autorizado y aplicado por el orquestador (ver el párrafo siguiente).

**Defecto del original:** la capa GUI no coincide entre actos. `GUI_Icon` está en (10, 216) en el frame 9 y en (8, 217) en el 10; `livesmaskfinal`, en (57, 212) y (55, 213). El port usa las del frame 9 en los dos actos.

| Regla del port | Estado | Decide |
|---|---|---|
| Colores del emblema de vidas: Tails `f8d880 e08000 804010 683008 502808`, Knuckles `f09090 d01050 701030 580828 400820` (del claro al oscuro). Los tres primeros de Tails y de Knuckles salen de sus iconos; los dos más oscuros son derivados. | ESTIMADO. | - [ ] Zuy |
| Barra de efectos en PC: a la derecha, a media altura. | ESTIMADO. | - [ ] Zuy |
| Orden de la barra: escudo, fuego, agua, rayo, invencibilidad, zapatillas, súper. En la captura de referencia el orden parece otro. | ESTIMADO. | - [ ] Zuy |
| Icono apagado: tinte `50505080`. | ESTIMADO. | - [ ] Zuy |
| Placas, botón de pausa y fondo de la barra: medidas y colores a ojo sobre la referencia. Son marcadores por código. | ESTIMADO. | - [ ] Zuy |
| Posiciones de `movil`: medidas sobre las capturas de 512 × 288 divididas entre 1,2. Los gráficos del original van a tamaño real, así que la pausa queda algo más a la izquierda que en la referencia. | ESTIMADO. | - [ ] Zuy |
| `pc` no tiene botón de pausa: el GUI original no lo tiene. | Aplicado. | - [ ] Zuy |
| El botón de pausa de `movil` es solo dibujo: todavía no recibe toques ni pausa el juego. | Pendiente de otro bloque. | - [ ] Orquestador |

### A29b: placas en malla, medidas sobre la referencia

Medido píxel a píxel en las 16 capturas de `.scratch/ref_ui/` que muestran el HUD. Coordenadas de la imagen de 512 × 288.

**Escala.** El HUD de las capturas va a 1:1: 1 píxel de la imagen es 1 píxel de la vista. El damero es regular de 1 px, las filas distan 16 px (como en `GUI_ScoreTimeRings`) y el rótulo del original (130 × 50) casa en (4, 3) sin escalar. Dividir entre 1,2 daría medidas no enteras (14 / 1,2 = 11,67), así que **no se divide**.

| Medida | Placa de fila | Barra de efectos |
|---|---|---|
| Relleno | Damero de 1 px: gris `404040` donde (x + y) es **impar**; en los demás píxeles se ve el fondo. No hay píxeles negros en el relleno (el negro de algunas capturas es el fondo del nivel). | Igual, con la fase contraria: gris donde (x + y) es **par**. |
| Contorno | `000008`, opaco. Arriba y abajo, 2 filas; a los lados, 2 px (3 px en las filas 2 y 11). | `000008`, 2 px a los lados. |
| Extremos | Redondeados e iguales a los dos lados. Margen exterior por fila: 5, 3, 2, 1, 1, 0, 0, 0, 0, 1, 1, 2, 3, 5. El relleno empieza en: –, –, 5, 3, 3, 2, 2, 2, 2, 3, 3, 5, –, –. | Redondeados, 9 filas por extremo; el de abajo es el de arriba girado 180° (filas en `hud_layouts.json`). |
| Remate derecho | **No hay una pieza clara aparte.** El extremo derecho es el mismo redondeo que el izquierdo. Lo claro que se ve detrás son las púas, que ya vienen dentro de `GUI_ScoreTimeRings`, y el fondo del nivel a través del damero. | – |
| Alto | 14 px (filas 7–20, 23–36 y 39–52). | 152 px (filas 44–195). |
| Separación entre filas | Paso de 16 px: **no van pegadas**, quedan 2 px de fondo entre placa y placa (filas 21–22 y 37–38; en la captura 13 son del azul del cielo). | – |
| Ancho | SCORE y TIME, 130 px (x 4–133); RINGS, 110 px (x 4–113). | 24 px (x 483–506). |
| Inicio | x = 4, 8 px a la izquierda de la S del rótulo. Respecto al rótulo: y + 4, + 20 y + 36; derecha en x + 130 (RINGS, + 110). | A 5 px del borde derecho, y = 44. |
| Iconos | – | Paso de 18 px; margen de 13 px arriba y abajo. |

| Regla del port (A29b) | Estado | Decide |
|---|---|---|
| Filas separadas 2 px, como la referencia, aunque el bloque pedía «pegadas». Para pegarlas basta cambiar `alto` de las tres placas a 16. | Aplicado según la medida. | - [ ] Zuy |
| Las placas empiezan en x = 4 en las dos disposiciones; el borde derecho se mide desde el rótulo, que no se mueve (`pc` en x = 7, `movil` en x = 10; la referencia lo tiene en x = 4). | Aplicado. | - [ ] Zuy |
| La placa de TIME sale 10 px más larga que la de SCORE: las cifras de A29 llegan más a la derecha que en la referencia y la placa crece para encerrarlas. | Aplicado. | - [ ] Zuy |
| Posiciones de `movil` de A29 (divididas entre 1,2): con la escala 1:1, las de la referencia son otras (rótulo en (4, 3)). | Pendiente. | - [ ] Orquestador |

## A30

Medios loops del Acto 1 y `Rotate Block`.

### Atasco en el medio loop (dos causas, ninguna es la rueda)

Los loops están en x ≈ 3512, 5268 y 8998. El atasco no depende de la rueda: con la corrección de capa, el loop de 3512 lanza a Sonic hasta la rueda de (4420, 1726) (por ejemplo a 12 px/tick sin saltar). Con velocidades de 1536 a 4096 (de 128 en 128) y saltos en distintos ticks, desde los loops de 5268 y 8998 no se alcanza ninguna rueda. Barrido: carrera hacia la derecha con 41 velocidades de 1536 a 4096 (6 a 16 px/tick) en cada loop, 400 ticks.

| Estado del motor | No salen (de 123) | Corridas con clavado de 10 ticks o más |
|---|---|---|
| Antes de A30 | 110 (41, 29 y 40) | 27 (0, 22 y 5) |
| Con la corrección de capa | 28 (11, 12 y 5) | 27 (0, 22 y 5) |
| Capa y ángulos ideales en el contorno (solo en memoria, no aplicado) | 2 (0, 2 y 0) | 0 |

| Defecto | Dónde | Corrección | Decide |
|---|---|---|---|
| Del port: `LayerChange_Switch` miraba `xsp`; `#516` / `#517` miran `Player_MovementValues B`, la velocidad sobre el suelo. En el techo del loop la capa se quedaba en A, la bajada izquierda (solo capa B) no existía y el jugador quedaba encerrado. | `layer_switcher.gd` | Corregido: `gsp` apoyado, `xsp` en el aire. | - [x] Corregido en A30 |
| De datos: ángulos de colisión erróneos en el contorno de los loops. Ejemplo (capa A, loop 5268): la celda en (5504, 1184) tiene ángulo 192 entre vecinas de 165 y 155. A unos 12 px/tick, Sonic la lee, pasa a modo pared bajo el techo, el sensor frontal le frena y queda clavado en (5467, 1185) unos 78 ticks (1,3 s, como en el video) hasta que `SlopeRepel` lo suelta. | `port/assets/final_fall/collision/` (genera `tools/fusion/build_collision.py`) | SIN CORREGIR: fuera de las carpetas permitidas en A30. Propuesta: revisar los ángulos del contorno de los loops en el generador. | - [ ] Orquestador |

### Mecánica de la rueda (F9 `#1398`, `#1337`, `#801`-`#808`; F10 `#1313`, `#1252`, `#731` y siguientes; giro F10 G203 `#1822`-`#1825`)

La barra que se agarra es `Active 4` (radio 62, `Qualifier:46`; entrega A11). `Active 6` y `Active 7` (radios 48 y 32) son solo dibujo.

| Corrección o estimación | Detalle | Decide |
|---|---|---|
| Una rueda por ancla (A28). | Todas giran en fase con el reloj del nivel. Una barra admite a varios jugadores. | - [ ] Zuy |
| Posible defecto del original, SIN VERIFICAR en el juego | `#1395` apaga el grupo 167 (agarre) al empezar el acto si no hay ningún `Qualifier:46`, y las barras se crean después (`#1908`). El port agarra siempre. | - [ ] Orquestador |
| Del original: `#1337` coloca al jugador antes de que `#1909` mueva la barra (1 tick de retraso). | El port gira primero: el jugador va con la barra dibujada. | - [ ] Orquestador |
| Del original: `#1398` se repite en cada tick de solape (sonido incluido). | El port agarra y suena una vez. | - [ ] Orquestador |
| ESTIMADO | Solape por rectángulos (Fusion usa máscaras); agarre solo en el aire; posiciones truncadas a entero; el tope de salto al soltar el botón es el del port (`JUMP_RELEASE_CAP`); colgado no se comprueba el terreno. | - [ ] Orquestador |
| Pendiente: animación de colgado | El original usa la animación 15 (`Player_Others` Y = 41). `player_animator.gd` queda fuera de A30: colgado se ve la animación de caída. | - [ ] Orquestador |

## A33

Sonic no podía saltar estando pegado a una pared.

### Diagnóstico

La geometría de los sensores es la de Sonic 2 y no es la causa. De pie y empujando:

| Sensores | Posición respecto al centro | Frente a la pared |
|---|---|---|
| A/B (suelo) | x ± 9, y + 19 | – |
| C/D (techo) | x ± 9, y − 19 | La pared empieza en x ± 11: quedan fuera de ella. |
| E/F (empuje) | x ± 10, y + 8 en suelo plano | El empuje para con E/F en el último píxel libre (distancia 0). |

`CalcRoomOverHead` da sitio (25 px en el mapa sintético, 28 px en el lugar de la captura) y `_jump` salta. El fallo está en el tick siguiente: `_try_wall_stick` (salto de pared, `#595`/`#596`) ve el salto sostenido y la pared al lado, pone las velocidades a 0 y pega a Sonic a la pared. Resbala 1 px (`#712`), toca el suelo del que acaba de salir y aterriza. Resultado: sube 0 px.

Afecta a cualquier pared que llegue al centro del jugador en el aire (unos 15 px o más sobre los pies), alta o baja. Con un toque de salto de un solo tick sí se salta.

Lugar de la captura: Acto 1, capa A, centro (1554, 2207), pared a la izquierda, escalón de 36 px.

## A31

Ritmo de las animaciones de caminar, correr, bola, spindash y peel-out (decisión de Zuy, 2026-12-07; ajustado en A31b). Solo dibujo.

### Fuentes

Fórmulas de caminar, correr, carrera rápida, bola y spindash citadas de `Sonic_Animate` de Sonic 2 (iguales en Sonic 3). La regla de Zuy («un poco más rápidas que el original») impone que en ningún caso el ritmo nuevo sea más lento que el del original: en caminar, correr, carrera rápida, bola y peel-out se toma el **mínimo** entre el ritmo del original y la fórmula.

| Regla | De dónde sale |
|---|---|
| Caminar, correr y carrera rápida: `max(0, 8 - floor(\|gsp\| / 256)) + 1` ticks por imagen, con `gsp` en subpíxeles (9 ticks a 0 px/tick, 8 a 1, 7 a 2, 5 a 4, 3 a 6 y 1 a 8 o más). | `Sonic_Animate` de Sonic 2 (igual en Sonic 3). |
| La duración se fija al empezar cada imagen y no cambia a mitad de ella (`anim_frame_duration`). | `Sonic_Animate` de Sonic 2 (igual en Sonic 3). |
| Bola (rodar): `max(0, 4 - floor(\|gsp\| / 256)) + 1` ticks por imagen (5 a 0 px/tick, 4 a 1, 3 a 2, 2 a 3 y 1 a 4 o más). | `Sonic_Animate` de Sonic 2 (igual en Sonic 3). |
| Carga del spindash: 1 tick por imagen siempre, desde el primer tick. | `Sonic_Animate` de Sonic 2 (igual en Sonic 3). |
| Peel-out (Sonic CD): la carga acelera las piernas hasta 1 tick por imagen con la carga llena. | Sonic CD (bloque A31 / A31b). |
| Velocidad de piernas durante la carga del peel-out en el port: `Int(min(carga, 80) × 12 / 80)` px (sobre la carga de 80 ticks y salida a 12 px/tick del fangame). | ESTIMADO. |

### Ritmo medido, en ticks por imagen (A31b)

El original (Fusion) suma una velocidad cada tick y cambia de imagen al llegar a 100: los decimales son el promedio (`100 / velocidad`). Imágenes por animación: caminar 9, correr 8, carrera rápida 4, bola 8. En «Después (mínimo)» manda el menor entre el original y la fórmula de Sonic 2/3.

| gsp (px/tick) | 1 | 2 | 4 | 6 | 8 | 10 | 12 |
|---|---|---|---|---|---|---|---|
| Antes (original): caminar (`7 + 5b`) | 8,33 | 5,88 | 3,70 | 2,70 | 2,13 | 1,75 | 1,49 |
| Antes (original): correr y rápida (`17 + 2b`) | 5,26 | 4,76 | 4,00 | 3,45 | 3,03 | 2,70 | 2,44 |
| Antes (original): bola (`20 + 3b`) | 4,35 | 3,85 | 3,13 | 2,63 | 2,27 | 2,00 | 1,79 |
| Sonic 2/3 exacto: caminar, correr y rápida | 8 | 7 | 5 | 3 | 1 | 1 | 1 |
| Sonic 2/3 exacto: bola | 4 | 3 | 1 | 1 | 1 | 1 | 1 |
| Después (mínimo): caminar | 8 | 5,88 | 3,70 | 2,70 | 1 | 1 | 1 |
| Después (mínimo): correr y rápida | 5,26 | 4,76 | 4,00 | 3 | 1 | 1 | 1 |
| Después (mínimo): bola | 4 | 3 | 1 | 1 | 1 | 1 | 1 |

Spindash: antes `5,00` ticks/imagen con carga 0 (velocidad 20 del JSON) hasta `3,13` con carga máxima (`J = 8`, velocidad 32); Sonic 2/3 exacto y después: `1` tick por imagen siempre, desde el primer tick.

El port camina por debajo de 6 px, corre a 6 y 7 px y usa la carrera rápida desde 8 px (sin cambios).

| Carga del peel-out (tick) | 1 | 20 | 40 | 41 | 47 | 54 | 60 | 80 | 81 |
|---|---|---|---|---|---|---|---|---|---|
| Animación del port | caminar | caminar | caminar | correr | correr | correr | correr | correr | rápida |
| Antes (original) | 5,00 | 4,00 | 3,33 | 1,43 | 1,43 | 1,43 | 1,43 | 1,43 | 2,50 |
| Sonic 2/3 exacto (velocidad de piernas) | 9 | 6 | 3 | 3 | 2 | 1 | 1 | 1 | 1 |
| Después (mínimo) | 5,00 | 4,00 | 3 | 1,43 | 1,43 | 1 | 1 | 1 | 1 |

### Reglas aplicadas y preguntas

| Regla del port (A31 / A31b) | Estado | Decide |
|---|---|---|
| Caminar, correr y carrera rápida: `mínimo(ritmo del original, max(0, 8 - floor(\|gsp\| / 256)) + 1)`. Nunca más lento que el original. | Aplicado (A31b, `Sonic_Animate` de Sonic 2/3). | - [x] Zuy (2026-12-07) |
| Peel-out: `mínimo(ritmo del original, fórmula)` con velocidad de piernas hasta 1 tick por imagen con carga llena. Nunca más lento que el original (los primeros ticks mantienen el ritmo del original y desde el tick 54 va a 1 tick por imagen). | Aplicado (A31b); mapeo de velocidad de piernas ESTIMADO. | - [x] Zuy (2026-12-07) |
| Bola (rodar): `mínimo(ritmo del original, max(0, 4 - floor(\|gsp\| / 256)) + 1)`. | Aplicado (A31b, `Sonic_Animate` de Sonic 2/3). | - [x] Zuy (2026-12-07) |

## A32

Salto de pared con pulsación nueva (`jump_pressed`) en lugar de salto sostenido (`jump_held`), decisión de Zuy (2026-12-08). Cierra la fila «Semántica de `joystick(16)` con código `-4`» de A17/A17b.

| Regla del port (A32) | Dónde | Decide |
|---|---|---|
| Pegarse a la pared exige una pulsación nueva del salto (`input.jump_pressed`) estando en el aire, en salto y tocando una pared fuera del borde de cámara; mantener el botón desde el salto anterior no pega a Sonic. | `Player._try_wall_stick` (`port/engine/player/player.gd`) | - [x] Zuy (2026-12-08) |
| Saltar desde la pared exige otra pulsación nueva (`input.jump_pressed`) mientras está pegado, dentro de la ventana `1..WALLJUMP_LEAP_MAX_COUNTER` (`1..28`); mantener el botón no encadena el salto y Sonic resbala hasta caer al agotarse el contador. | `Player._wall_stuck_step` (`port/engine/player/player.gd`) | - [x] Zuy (2026-12-08) |
| Spindash: 1 tick por imagen siempre, desde el primer tick. | Aplicado (A31b, `Sonic_Animate` de Sonic 2/3). | - [x] Zuy (2026-12-07) |
| La animación de correr del port tiene 8 imágenes; la de Sonic 3, según se recuerda, 4. Con los mismos ticks por imagen, la vuelta de piernas del port tarda el doble. | ESTIMADO. | - [ ] Zuy |
| Modo clásico: `PlayerAnimator.CLASSIC_PACE_DEFAULT` (por defecto `false`) y la variable `classic_pace` de cada animador devuelven el ritmo anterior a A31 (incluidos bola y spindash). | Disponible; sin menú. | - [ ] Zuy |

## A34

Animación de la caída inicial de Final Fall Act 1 (decisión de Zuy, 2026-12-08). Solo dibujo: no cambia la física ni los replays.

### Diagnóstico

- **Qué hace el original (frame 9, `.scratch/ev9.txt`):**
  - `F9 E#318 [G35]` (`Start of Frame`, `GlobalVal(1:B) == 0` Sonic): coloca al jugador en `Player_StartingPointSonic + (16, 16) = (381, -915)` con `Player_MovementValues.AltVal(11:L) = 0` (en el aire).
  - `F9 E#2390 [G-]`: mientras `Player_CharacterSensor` solapa `Active 5` (`fall_intro_lock`, rect `(352, -957, 32, 2950)` en `act1.json`), fija `Player_Others.AltVal(24:Y) = 9` y ejecuta `Player (ot=-7, code=2)` (Ignore Control).
  - `F9 E#892 [G105]`: cuando `Player_Others.AltVal(24:Y) == 9`, cambia `PlayerSkin_Sonic` a `animation(8)` (pose de recibir daño en el aire: 1 imagen por dirección, velocidad `9..9` en `animations.json`, `repeat = 0`).
  - `F9 E#2391 [G-]`: cuando `Player_CharacterSensor` solapa `FlagAllowXto1` (`fall_intro_unlock`, rect `(240, 1987, 447, 32)` en el suelo del aterrizaje), destruye `FlagAllowXto1` y `Active 5`, y ejecuta `Player (ot=-7, code=3)` (Restore Control). Ya en el suelo (`L == 1`), `G74` (`E#573..E#575`) vuelve a elegir `Y` según `Int(B)` (`0` espera, `1` caminar, `2` correr).
  - `F9 E#2214 [G225]`: con Knuckles (`GlobalVal(1:B) == 2`) destruye ambos disparadores al inicio del acto.
- **Confirmación de la animación 8:** confirmado. El original usa exactamente la animación `8` (`Y == 9`, `E#2390` + `E#892`) durante toda la caída inicial. No usa la `20` (reservada a la caída tras resorte: `Y ∈ {39, 40} & G >= 0`, `E#906`/`E#909`) ni la `32` (caída alterna sin ningún evento en F9 ni F10).
- **Qué hace el port hoy:** `LevelTriggers._step_fall_intro()` (A16) ya bloquea la entrada con `Active 5` (`is_player_intro_locked(p) == true`) hasta el aterrizaje en `FlagAllowXto1` (tick 219), pero `PlayerAnimator.anim_for()` no consulta ese bloqueo. Al estar en el aire sin saltar, rodar, herido ni impulsado por resorte, cae en `_anim_by_speed(p)` con `gsp == 0`, que devuelve `ANIM_WALK` (`1`), mostrando a Sonic caminando en el aire durante la caída inicial.
- **Caída inicial frente a cualquier caída sin salto (salir de un borde caminando):** en el original, `Y = 9` solo se fija al recibir daño (`E#643 [G81]`) y durante `Active 5` (`E#2390`). Al salir de un borde caminando (`L` pasa a `0`), `G74` (`E#573..E#575`, que exige `L == 1`) deja de sobrescribir `Y` y se conserva la animación de movimiento (`Y == 1` o `Y == 2`), igual que en Sonic 2. Como extender la animación `8` a cualquier caída sin salto cambiaría cómo se ve el juego en general, en A34 se aplica **solo a la caída inicial** (`fall_intro_lock`) y se deja el caso general como pregunta para Zuy.

### Reglas aplicadas y preguntas

| Regla o pregunta (A34) | Estado | Decide |
|---|---|---|
| Caída inicial de Final Fall Act 1 (`not p.grounded` mientras `LevelTriggers.is_player_intro_locked(p)`): `PlayerAnimator` muestra la animación `8` (`ANIM_HURT`), con la velocidad de `animations.json` (`9`), hasta que Sonic toca el suelo. | Aplicado en `PlayerAnimator.anim_for` (`port/engine/player/player_animator.gd`). | - [x] Zuy (2026-12-08) |
| ¿La animación `8` (u otra) debe aplicarse también a cualquier caída sin salto (salir de un borde caminando), o solo a la caída inicial del acto como en el original y en Sonic 2? | Hoy solo caída inicial; bajar de un borde mantiene caminar/correr según `gsp`. | - [ ] Zuy |

## A33

Salto pegado a un desnivel (Zuy, 2026-12-08). Diagnóstico de Sonnet: no era la geometría de los sensores. `_jump` saltaba bien, pero en el tick siguiente `_try_wall_stick` (salto de pared de A17, entonces con `jump_held`) pegaba a Sonic a la pared y aterrizaba sin subir. Revisión general: 337 posiciones de pie junto a una pared no subían con sitio encima (dos actos, capas A y B).

Decisión del orquestador: A32 (pegarse a la pared pide una pulsación nueva, `jump_pressed`) ya lo corrige: con A32 las 6 pruebas de `test_a33_salto_pegado.gd` pasan sin el cambio de `player.gd` que propuso A33 (`takeoff_wall_left/right`). Ese cambio se descarta (guardado en `.scratch/a33_sin_commit.patch` de `physics`) y se conservan las pruebas como regresión. Pendiente sin cambiar: a 3 px de la pared, con salto y dirección, Sonic puede agarrarse a media subida si vuelve a pulsar (comportamiento del salto de pared).

## A38

Fuerzas de los resortes (Zuy, 2026-12-08): todos salen del original, no de Sonic 2. Solo cambia la velocidad que recibe el jugador; cajas de contacto, orden del tick y `move_lock` siguen como en A6.

Velocidades en px/tick (X, Y); Y negativa es hacia arriba. 1 px/tick = 256 subpíxeles. Eventos del acto 1 (frame 9); el acto 2 (frame 10, #1143–#1158) tiene los mismos valores.

| Resorte | Evento (acto 1 / acto 2) | Original (X, Y) | Sonic 2 (X, Y) | Port desde A38 |
|---|---|---|---|---|
| Rojo arriba | #1229 / #1143 | Y −14 | Y −16 | **Y −14** (antes −16) |
| Rojo derecha | #1231 / #1145 | X +16 | X +16 | X +16 |
| Rojo izquierda | #1232 / #1146 | X −16 | X −16 | X −16 |
| Rojo abajo | #1233 / #1147 | Y +16 | Y +16 | Y +16 |
| Rojo arriba-derecha | #1234 / #1148 | +12, −12 | +16, −16 | **+12, −12** |
| Rojo arriba-izquierda | #1235 / #1149 | −12, −12 | −16, −16 | **−12, −12** |
| Amarillo arriba | #1238 / #1153 | Y −10 | Y −10 | Y −10 |
| Amarillo derecha | #1239 / #1154 | X +10 | X +10 | X +10 |
| Amarillo izquierda | #1240 / #1155 | X −10 | X −10 | X −10 |
| Amarillo abajo | #1241 / #1156 | Y +10 | Y +10 | Y +10 |
| Amarillo arriba-derecha | #1242 / #1157 | +6, −6 | +10, −10 | **+6, −6** |
| Amarillo arriba-izquierda | #1243 / #1158 | −8, −8 | −10, −10 | **−8, −8** |
| `pushspring` (acto 2) | #1152 (frame 10) | Y −10 | no existe | Y −10 |

| Observación (A38) | Qué hace el port | Decide |
|---|---|---|
| Los monitores spring también lanzan hacia arriba (`G = -10` amarillo, `-14` rojo; fila de A8). No son objetos resorte y `monitor.gd` quedó fuera del bloque. | Sin cambios: siguen con `SPRING_FORCE_YELLOW` / `SPRING_FORCE_RED` (S2: −10 / −16). El rojo difiere ahora del resorte rojo arriba (−14). | - [ ] Zuy (¿el monitor rojo pasa a −14?) |
| #1230: `RedSpring_Right` con `N == 180` pone X −16. | No se porta (sigue la fila de A8): es una dirección, no una fuerza distinta. | - [ ] Zuy (sección A8) |

## A35

Sacacorchos y rampas a cuadros de Final Fall (2026-12-08). Eventos: grupo 218 del frame 9 (`F9`) y grupo 214 del frame 10 (`F10`).

### Objetos

Son máscaras de píxeles invisibles, sólidas (qualifier 14) solo con el flag 0 apagado (`tools/fusion/final_fall_collision_objects.json`). El dibujo a cuadros es decorado aparte (`Active 53` y otras piezas). Rectángulos en píxeles del nivel:

| Acto | id | Objeto | behavior | x | y | Superficie | Encadena con |
|---|---|---|---|---|---|---|---|
| 1 | 170 | `Active 54` | `corkscrew_collision` | 5840..6242 | 1397..1497 | de arriba (montículo sobre un foso) | terreno |
| 1 | 211 | `Active 23` | `speed_ramp` | 2806..2913 | 1862..2172 | cara izquierda, de abajo arriba | sale al aire |
| 2 | 102 | `Active 54` | `corkscrew_collision` | 2425..2827 | 646..746 | de arriba (sobre un foso) | terreno |
| 2 | 319 | `Active 54` | `corkscrew_collision` | 3507..3909 | 1527..1627 | de arriba (sobre un foso) | terreno |
| 2 | 359 | `Active 23` | `speed_ramp` | 5025..5132 | 2064..2374 | cara izquierda | sale al aire |
| 2 | 205 | `Active 23` | `speed_ramp` | 10016..10123 | 1199..1509 | cara izquierda | `Active 14` |
| 2 | 164 | `Active 14` | `speed_ramp_long` | 10070..10999 | 1053..1265 | de arriba (domo) | `Active 71` |
| 2 | 207 | `Active 71` | `speed_ramp_mirror` | 10946..11053 | 1213..1523 | cara derecha, de arriba abajo | terreno |

### Eventos y valores

| Regla | Evento (F9 / F10) | Valor en el port |
|---|---|---|
| `Active 54` apagado en el aire | #2120 / #2038 (`L == 0`: flag 0 encendido, `N = 0`) | solo con el jugador apoyado |
| `Active 54` apagado si va lento | #2121 / #2039 (`Int(B) < 4`, con signo) | `\|gsp\| >= 4 px/tick` en ambos sentidos (decisión de Zuy, A45) |
| `Active 54` encendido | #2119, #2122 / #2037, #2040 | las mismas dos condiciones |
| `N = 1` sobre `Active 54` | #2124 / #2047, #2048; #2125 / #2049 | «en sacacorchos» |
| Animación con `N == 1` | #864 / #790 | **animación 7** (bola), sin `a=40`: las imágenes no dependen de la posición |
| Ataque con `N == 1` | #864 (`Player_MovementValues Z = 1`) | **no portado** (ver pendientes) |
| `Active 23`/`71` apagado | #2126 / #2050 (`ángulo < 45` y en el aire) | no se entra desde el aire ni desde suelo plano |
| `Active 23`/`71` encendido | #2127 / #2051 (apoyado y `ángulo >= 45`) | se entra apoyado en una pared (ángulo MD a 45° o más) |
| Sobre `Active 23`, Sonic rueda | #2123 / #2041 (`M = 6`) | empieza a rodar al entrar |
| `Active 14` apagado | solo F10 #2052, #2053 (`L == 0` o `Int(B) < 9`); #2054 lo enciende | `gsp >= 9 px/tick`, solo hacia la derecha |
| Sin salto sobre `23`, `71`, `14` | F9 G74 #584 (`M == 0`; G80 #639 con `M == 6` omite la restricción); F10 G71 #510, G77 #565 | el salto se ignora en ambos estados y actos |
| Saltar sobre `Active 54` | sin evento que lo impida; en el aire #2120 apaga la máscara | salta y no puede volver a caer en ella |

Animaciones 18 y 31 de `PlayerSkin_Sonic`: **ningún evento las usa** (`docs/INVENTARIO.md`; el `animation(31)` de F9 #912/#914 es de Knuckles). El encargo las citaba; se sigue el evento (#864: animación 7).

### Cómo se porta

El original resuelve las máscaras con sus sensores. El port convierte cada máscara en una trayectoria (la fila o columna exterior de la imagen) y Sonic la recorre por longitud de arco, con la misma física de pendiente y de rodar que en el terreno. `ESTIMADO`:

- Modelo de trayectoria: las máscaras no son sólidas por los demás lados (no se choca contra ellas desde fuera).
- Ángulo de cada punto: tangente entre los puntos a 8 px por cada lado.
- Tolerancia de entrada: 16 px entre los pies y la superficie. Unión entre piezas encadenadas: 16 px.
- Umbral de entrada por extremo en `23`/`71`: solo en la mitad de puntos pegada al terreno (`RAMP_SIDE_ENTRY_DIVISOR = 2`, para evitar engancharse por la punta aérea).
- Rango de ángulo para entrar en `23`/`71`: del `Fusion >= 45°` del evento se toma solo la pared que continúa la rampa (45° a 135° sobre la horizontal).
- Soltarse por ir lento de `23`, `71` y `14`: `Sonic_SlopeRepel` de Sonic 2 (`|gsp| < $280`; en `23` y `71` también en el cuadrante de suelo para no quedar parado en la punta a `0xE0`).
- Histéresis del flag de `23`/`71` (queda encendido mientras no esté en el aire con ángulo < 45): no se porta; la condición se comprueba al entrar.

### Pendientes para Zuy

| Pregunta | Hoy | Decide |
|---|---|---|
| El sacacorchos (`Active 54`) solo funciona hacia la derecha (`Int(B) < 4` con signo): hacia la izquierda Sonic cae al foso. ¿Se mantiene? | Ambos sentidos (`\|gsp\| >= 4 px/tick`; bloque A45). | - [x] Zuy (2026-12-08): los dos sentidos |
| Zuy describe una «animación de aspecto 3D». El evento pone la 7; las 18 y 31 tienen poses de giro horizontal que el original no usa. ¿Se cambia a una de ellas? | Animación 7. | - [ ] Zuy |
| Sobre `Active 54` el original marca a Sonic como atacante (`Z = 1`). No se porta: exige tocar badniks y monitores, fuera del bloque, y no hay ninguno sobre los sacacorchos. | Sin ataque. | - [ ] Orquestador |

### Medido en el port

Velocidad sobre el suelo al llegar (px/tick), manteniendo la derecha:

| Rampa | Resultado |
|---|---|
| `Active 54` (los tres) | desde 4 la recorren y salen apoyados; con 3 caen al foso. Con 4 a 6 salen a unos 7 a 7.5 |
| `Active 23` (Acto 1, id 211) | desde 12 sale por arriba hacia la derecha con (4.7, -4.7); con menos puede soltarse en la curva y caer |
| `23` → `14` → `71` (Acto 2) | la cadena completa pide 16 o más; con 14 o 15 se cae en mitad del domo |

| Pregunta | Hoy | Decide |
|---|---|---|
| La cadena larga pide 16 px/tick y el spindash da 12 como mucho. El original frena al rodar cuesta arriba menos de la mitad que Sonic 2 (`Player_ActionValuesA Q = 0.035` px/tick² contra 0.078). ¿Se deja así, se baja el mínimo de 9 o se da otro frenado en la rampa? | Física de Sonic 2 y mínimo del original. | - [ ] Zuy |
| Acto 1: la entrada de Fang se dispara al cruzar la franja de `fangstart` (x ≈ 6046) a cualquier altura (decisión del 2026-12-06). El sacacorchos id 170 pasa por encima, unos 1000 px más arriba: si la pelea no se hizo, Sonic pierde el control en la cima, frena y cae al foso. Ya pasaba antes de A35 al andar por ahí. ¿Se limita la franja en altura? | Sin cambiar (`fang_boss.gd` fuera del bloque). | - [ ] Zuy |

Contenido muerto del original (regla 11b): `Active 23` id 359 del Acto 2 (y 2064..2374) queda entero por debajo del mapa (alto 2000) y sin terreno que lleve a él. Se carga como las demás y no se puede alcanzar. - [x] Orquestador (propuesto).

Defecto del original (regla 11b): #2125 no limpia `N` si la máscara se apaga por ir lento (exige el flag apagado). En el port, salir de la trayectoria termina la animación. Además `EvenMoreValues N` se comparte con el ahogo (#1812).

Defecto del original (regla 11b): en F9 (Acto 1), `#584 [G74]` (`M == 0`) impide saltar sobre `Active 23`, pero `#639 [G80]` (`M == 6`, rodando) omite la restricción; en F10 (Acto 2), tanto `#510 [G71]` como `#565 [G77]` la aplican. El port corrige la inconsistencia entre actos (regla 5) bloqueando el salto sobre `Active 23`, `71` y `14` también al rodar. - [x] Orquestador.

## A37

Inicio de Fang y bloqueos de cámara del Acto 1 de Final Fall (2026-12-08). Eventos: `F9` `G5` (`#74`–`#98`), `G6` (`#99`–`#164`), `G7` (`#100`–`#104`), `G10` (`#165`–`#186`), `G189` (`#1762`–`#1769`), `G213` (`#1953`–`#1965`), `G214` (`#1966`–`#2028`), `G225` (`#2204`–`#2214`) y `#2330`.

### Qué personaje ve a Fang en el Acto 1 (`F9`)

- **En los eventos:** `G5`, `G6`, `G7` y `G10` no comprueban `GlobalVal(1:B)` (`0` = Sonic, `1` = Tails, `2` = Knuckles) ni `Player_MovementValues A`. Ningún evento `Special code=6`/`7` (`group_pointer`) activa ni desactiva `G5`, `G6` ni `G10` (solo `G7` se alterna en `#119`/`#120` por `Active 8 K == 1`). Ningún evento destruye `fangstart`, `fangboss` ni `Active 8` para Sonic o Tails. `#75` dispara al solapar `Player` con `fangstart`.
- **En el diseño del mapa (`act1.json` y colisión):** Sonic y Tails empiezan en `Player_StartingPointSonic` `(365, -931)` (`#8`, `#318`, `#319`) y Knuckles en `Player_StartingPointKnuckles` `(1435, 3043)` (`#9`, `#320`). Toda la ruta inferior con la arena de Fang (`fangstart` en `(6046, 2444)`, `Active 8` en `(6357, 2560)`) queda sellada respecto a la ruta de Sonic/Tails por cinco muros `Knux Rocks` de 99×128 px (id 242 en `8184, 1893`, id 274 en `4481, 2104`, id 283 en `1095, 2138`, id 313 en `3149, 2260`, id 350 en `7240, 2413`; comprobado por BFS sobre la capa A: desde el inicio de Sonic no se alcanza ni `Player_StartingPointKnuckles` ni la arena de Fang). Además, justo delante de `fangstart`, `cutscebe 4` `(6020, 2425)` comprueba `GlobalVal(1:B) == 2` (`#2330`) para destruir `Great! A WALL!` `(4520, 1068)` (que Sonic y Tails ya destruyen al inicio en `#2204`/`#2205`).
- **Conclusión:** en partida real, Fang es efectivamente solo de Knuckles por el diseño del mapa, aunque la hoja de eventos no filtre por personaje. Sonic disparaba a Fang en el port solo por la columna vertical infinita que añadió A19a en `FangBoss.crosses_start` (`box.position.y < start.end.y` sin cota superior), 1050 px por debajo del sacacorchos id 170 (`y ≈ 1397`).

### Regla nueva del inicio de Fang (`FangBoss.crosses_start`)

En lugar de una columna infinita hacia arriba, `crosses_start` exige solape horizontal y que la caja del jugador quede por encima del borde inferior y como máximo `FANG_TRIGGER_HEADROOM` (`128` px) por encima del borde superior de `fangstart` / `fangboss` (`box.position.y < start.end.y and box.end.y > start.position.y - C.FANG_TRIGGER_HEADROOM`).

En el Acto 1 el techo de la arena es sólido en `y = 2256..2448` y `fangstart` está en `y = 2444..2652`: la cota superior (`2444 - 128 = 2316`) queda dentro del techo, por lo que:
- mantiene el arreglo de `#75`/`#76` (saltar por encima de `fangstart` o `fangboss` a la altura de la arena no permite saltarse la pelea ni deja al jugador bloqueado);
- no se dispara nunca desde el alcoba superior (`y ≈ 2233`) ni desde el sacacorchos id 170 (`y ≈ 1377`).

### Bloqueos de cámara encontrados en el recorrido del Acto 1

| Ubicación | Causa | ¿Se libera? | Estado |
|---|---|---|---|
| `x ≈ 6035..6228`, `y ≈ 1377..1608` (`cam = (6015, 1449)`, `arena_offset_y = 50`) | Fallo del port: `FangBoss.crosses_start` en columna infinita disparaba `fangstart`/`fangboss` 1000 px más arriba | No (Fang está 1000 px abajo) | Corregido en A37 (`FANG_TRIGGER_HEADROOM := 128`) |
| `x > 11345`, `y ≈ 1310` (`cam_x = 11141`, `boss_offset_y = 50`) | Intencional del original (`G213` `#1954`–`#1955`, `#1964`, `ActEnd`): cámara de la arena del minijefe de Eggman | Espera `act_end.boss_defeated()` (`G214` aún sin portar) | Esperado; sin cambios en A37 |

No hay ningún otro bloqueo de cámara en el Acto 1 (`fall_intro_lock` / `fall_intro_unlock` entre `y = -915` y `y = 1968` solo bloquea entrada y se libera al caer).

### Minijefe de Eggman del Acto 1 (`F9` `G213` / `G214`, pendiente para bloque futuro)

No se porta en A37. Referencia de lo que hace falta para portarlo:

- **Grupos y eventos:** `G213` (`#1953`–`#1965`: cámara de jefe, música `boss`, activa `G214` con `Special code=6, group_pointer id=214` en `#1961`/`#1962` cuando `Activate boss camera min A == 1`, jugador en suelo `L == 1` y `M != 9`, `Active 64 O > 0` y sin letrero `Active 41 == 0`); `G214` (`#1966`–`#2028`: combate y derrota); `G226` (`#2216`–`#2224`: `bossplatform`, ya portado en A14). Sin filtro de personaje (`GlobalVal(1:B)`).
- **Objetos del layout (`act1.json`):** `Active 64` `(11349, 1119)` (cuerpo del jefe, 6 golpes en `O` en `#1965`), `Boss Cannon R` `(11387, 1129)`, `Boss Cannon L` `(11309, 1130)`, `bossplatform` (`11217, 1263` y `11479, 1263`, ya portadas), `Activate boss camera` `(11076, 1312)` y `Activate boss camera min` `(11345, 1315)` (ya portados en `ActEnd`). Creados en tiempo de ejecución: `Fire Ball`, `Active 65` (chispas que rebotan al impactar `Fire Ball` con el suelo, `#2014`–`#2016`), `Active 82` (daño de fuego), `Boss Explosion`, `Boss Destroy` y `Active object 12` (Eggmobile huyendo tras la derrota, `#2025`, `#1968`–`#1969`).
- **Comportamiento (`G214`):** baja 140 px (`#1970`); oscila verticalmente (`Sin(C)*3 - Cos(K)*40`, `#1971`) y sigue al jugador en X con inercia `I` en `[-2, 2]` (`#1978`–`#1981`); rota los dos cañones (`Sin(E)*38` y `Sin(E+180)*38`) acelerando `F` si el jugador salta (`#1973`–`#1975`); cada 300 ticks (`L > 300`, `#1983`) se detiene y dispara 6 `Fire Ball` alternando cañón R/L en `M = 40..240` (`#1991`–`#1996`); recibe 6 golpes con 40 ticks de invulnerabilidad (`N = 40`, `#2000`–`#2009`); escudo de fuego (`Player_Others B == 2`) protege de `Fire Ball` y `Active 82` (`#2012`/`#2013`); al llegar a `O == 0` explota 80 ticks (`#2019`–`#2023`), destello en `P == 80` (`#2024`), huida `Active object 12` en `P == 120` (`#2025`) y `EvenMoreValues I = 1` en `P == 160` (`#2026`), que se conecta a `ActEnd.boss_defeated()` para soltar el letrero (`G215`).

### Pendientes de decisión

| Pregunta | Hoy | Decide |
|---|---|---|
| Cuando se añada selección de personaje (Sonic / Tails / Knuckles), ¿se omite instanciar `FangBoss` en el Acto 1 para Sonic y Tails o se mantiene fiel a la hoja de eventos con la franja acotada? | Se instancia siempre en el Acto 1 con `FANG_TRIGGER_HEADROOM := 128` (inalcanzable por Sonic gracias a `Knux Rocks` y la cota vertical). | - [ ] Zuy |

## A39

Minijefe de Eggman del Acto 1 de Final Fall (frame 9). Eventos: `G213` (`#1953`–`#1965`), `G214` (`#1966`–`#2028`), `G8` (`#152`–`#158`, estela y llamas) y `G215` (`#2030`, letrero).

### Objetos

| Objeto de Fusion | Handle | Imagen | Qué es |
|---|---|---|---|
| `Active 64` | 874 | 660 / 665 (55x50) | Cuerpo (Eggmobile). Animación 1 = parpadeo del golpe. Layout `(11349, 1119)` |
| `Boss Cannon R` / `L` | 969 / 883 | 1940 / 1941 (16x29) | Cañones que giran alrededor del cuerpo |
| `Fire Ball` | 890 | 1985 (17x45) | Proyectil invisible (`#153` lo oculta) que cae |
| `Active 81` | 1040 | 5562 | Estela de la bola (solo dibujo) |
| `Active 65` | 895 | 1973 | Chispa invisible (`#158` la oculta) que salta del suelo |
| `Active 82` | 1048 | 5581 (14x14) | Llama que dejan las chispas; hace daño |
| `Effects_Explosion01`, `Boss Explosion` | 424, 645 | 78, 546 | Explosiones de la derrota |
| `Boss Destroy` | 900 | 9328 | Destello a pantalla completa |
| `Active object 12` | 862 | 660 / 664 | Eggmobile que huye |
| `extrabossvalues` | — | — | Objeto de sistema. Ningún evento le pone la bandera 0: `#1980` / `#1981` actúan y `#1978` / `#1979` no |

`animations.json` también trae `bossexplod1`–`4`: no aparecen en `G214`.

### Valores

Posiciones en píxeles; velocidades en px por tick.

| Qué | Valor | Evento |
|---|---|---|
| Arena | Cámara de A14: disparadores `x = 11076` y `11345`; suelo en `y = 1328`; plataformas `(11217, 1263)` y `(11479, 1263)` | `#1954`–`#1964`, `#2216`–`#2224` |
| Espera antes de aparecer | La música del nivel se funde de 80 a 0, 1 por tick; después, con el jugador en el suelo, empieza el grupo 214 y suena `boss` (volumen 70) | `#1826`, `#1960`–`#1962` |
| Golpes | 6 | `#1965` |
| Bajada | 140 px a 1 px/tick desde `y = 1119`; reposo `y = 1219` (la base menos `Cos(K) * 40`, con `K` siempre 0) | `#1967`, `#1970`, `#1971` |
| Balanceo | `Sin(C) * 3`, `C += 2` grados por tick (quieto mientras dispara) | `#1971`, `#1972` |
| Inicio de la pelea | 60 ticks después de acabar la bajada | `#1976`, `#1977` |
| Persecución en X | Aceleración 0,05 hacia el jugador, entre −2 y 2 | `#1980`, `#1981` |
| Giro de los cañones | Radio 38; velocidad `F`: 3 al empezar, +0,2 si `F < 4`, −0,2 si `F > 4` con el jugador en el suelo, +0,5 si `F < 10` con el jugador en el aire (grados/tick) | `#1965`, `#1971`, `#1973`–`#1975` |
| Altura de los cañones | `y` del cuerpo + 10 + retroceso (−10 al disparar, vuelve 1 px/tick) | `#1971`, `#1991`–`#1999` |
| Orden de dibujo | Cañón R delante con `E` en (90, 270]; en el resto, L delante | `#1989`, `#1990` |
| Ritmo del ataque | Con más de 300 ticks de pelea y `E` en [80, 90) | `#1982`, `#1983` |
| Frenada al atacar | `I` vuelve a 0 (0,05; a 0 con `\|I\| < 0,3`); `F` baja 0,2 hasta 0 | `#1984`–`#1987` |
| Disparos | 6 bolas en los ticks 40, 80, 120, 160, 200 y 240, alternando R y L; fin del ataque en el 300 | `#1988`, `#1991`–`#1997` |
| Bola | Nace en el cañón + (0, 15), cae 5 px/tick | `#1971`, `#1991` |
| Impacto en el suelo | 4 chispas: `vy = −(Random(6) + 4)`, `vx = Random(6) − 3`; gravedad 0,3; avanzan la mitad de la velocidad (`vx` con división entera truncada hacia 0) | `#2014`, `#2015` |
| Llamas | 2 por tick en una chispa al azar ± `Random(6) − 3`; duran 16 ticks | `#156`–`#158` |
| Estela | 1 por tick en una bola, `x ± Random(16) − 8`; dura 16 ticks | `#153`–`#155` |
| Daño | Cañones (aunque el jugador ataque; no durante la invulnerabilidad del jefe), bola y llama (el escudo de fuego protege de estas dos). El cuerpo no daña | `#2010`–`#2013` |
| Golpe | Atacando (`Z == 1`) o en forma Super; rebotes según los sensores | `#2000`, `#2002`–`#2009` |
| Invulnerabilidad | 40 ticks, con animación 1 | `#2000`–`#2009`, `#2017`, `#2018` |
| Derrota | Cuenta `P` desde el golpe final; borra bolas y chispas; explosiones y sonido `2c` mientras `P < 80` (cada 110 y 200 ms) | `#2019`–`#2023`, `#2027`, `#2028` |
| Destello | `P = 80`: `39lo`, fin de la música y `Boss Destroy` | `#2024` |
| Huida | `P = 120`: sube 1 px/tick y acelera 0,05 hasta 3 hacia la derecha | `#1968`, `#1969`, `#2025` |
| Letrero | `P = 160`: `EvenMoreValues I = 1` → `ActEnd.boss_defeated()` | `#2026`, `#2030` |

### Personaje y varios jugadores (A39b)

`G213` y `G214` no comprueban `GlobalVal(1:B)`. Decisión de Zuy (A39b): Eggman aparece y pelea con todos los personajes (incluyendo Knuckles, con el mismo letrero); Fang sigue siendo solo para Knuckles. Con varios jugadores, Eggman persigue y apunta siempre a J1 (`level.players[0]`), no al más cercano, y si J1 muere quedando otro vivo la pelea no se reinicia. Mientras la cámara de jefe está bloqueada, `Level._apply_bounds` cierra `level_left` y `level_right` a la vista (margen simétrico de 16 px) para todos los jugadores hasta que se libera.

### Defectos del original (regla 11b)

| Dónde | Defecto | Corrección en el port | Decide |
|---|---|---|---|
| `#1971`, `#1997` | `K` (`AltVal 10`) solo se pone a 0: `Cos(K) * 40` es siempre 40 y la condición de `#1983` siempre se cumple. | Se porta el efecto (constante −40). | - [x] Orquestador |
| `#1978`, `#1979` | Exigen la bandera 0 de `extrabossvalues`, que nada pone. | No se portan. | - [x] Orquestador |
| `#2016` | Crea 4 `Active 65` y destruye `Active 65` en el mismo evento. Si las 4 sobrevivieran se multiplicarían sin fin. | La chispa que cae al suelo desaparece. | - [ ] Orquestador |
| `#2019` | Pone `M = 2000`, que volvería a lanzar los disparos pendientes (se borran en el mismo tick con `#2020`). | Con 0 golpes no se dispara. | - [x] Orquestador |
| Muerte del jugador en la arena | El original reinicia el frame; el port solo reaparece al jugador y la cámara de jefe quedaría bloqueada. | Si no queda otro jugador vivo, la cámara de jefe se libera siempre (incluso con `hits_left <= 0`, p. ej. por tiempo durante la derrota, para no arrastrar al jugador a la arena); si `hits_left > 0`, el jefe también vuelve al estado de carga. | - [x] Orquestador |

### Sin portar o ESTIMADO

| Tema | Estado en el port | Decide |
|---|---|---|
| `#2001` (`Player_Others Y == 20`, vuelo de Tails: golpe con las hélices) | No se porta: el port no tiene el vuelo. | - [ ] Orquestador |
| Padre de los `Create` (`Fire Ball at 0,15`, `Active 65`, `Active object 12`, explosiones) | El volcado no lo trae. ESTIMADO: el cañón que retrocede, la bola, el cuerpo. | - [ ] Orquestador |
| `Random` de `#2014` con 4 chispas creadas a la vez | ESTIMADO: cada chispa con sus valores. | - [ ] Orquestador |
| `#2015` `Active 64` mira a `Pos(0,0)` | ESTIMADO: mira hacia el jugador (así se ve en el video). | - [ ] Orquestador |
| Colisiones | Fusion usa máscaras; el port usa el rectángulo de la imagen y los sensores estimados de A19a. | - [ ] Orquestador |
| Cuándo desaparece el Eggmobile que huye | Sin evento. ESTIMADO: 60 px pasado el borde derecho de la vista. | - [ ] Orquestador |
| Pedido de audio `boss` repetido | `ActEnd` (A14) sigue emitiendo `sound_requested("boss")` al cruzar el disparador; `EggmanBoss` pide `music_requested("play", "boss", 70)` tras el fundido. Al añadir el reproductor hay que quedarse con el segundo. | - [ ] Orquestador |
| Restos de la cámara de jefe | No hay temblor; el cierre de los límites horizontales del jugador se aplica en A39b. | - [x] Zuy (A39b) |


## A36

Efectos visuales del jugador en Final Fall (`port/engine/render/player_effects.gd`, montado desde `LevelObjectsView` junto a `LevelEffects`). Solo dibujo: lee estado y señales de cada `Player` sin escribir en él ni en `Level.next_random()`.

| Tema (A36) | Hallazgo / decisión | Decide |
|---|---|---|
| Polvo al aterrizar | El original no crea `Effects_Dust01` al aterrizar en F9 ni F10 (solo peel-out `#47/#48`, frenado `#1776/#1777` y `M == 22` `#1782/#1783`). No se inventa. | - [x] Orquestador (fiel al original) |
| Zapatillas (`Speed Sneakers`) | `EvenMoreValues! AltVal(11:L)` (F9 G150 `#1208-#1210`) solo cambia velocidad y música; el original no tiene estela ni afterimage. No se inventa. | - [x] Orquestador (fiel al original) |
| `InvincibleMask` (1076) | En F9 `#1204-#1205` se oculta al inicio (`code=26`) y nunca se muestra: es máscara de colisión orbitando a radio 16. Las estrellas visibles de invencibilidad son `Active 30` (1068, `#1201-#1203`, cada 50 ms = 3 ticks). | - [x] Orquestador |
| Semilla y velocidades `ESTIMADO` | Semilla propia fija (`VISUAL_RNG_SEED = 0x584736`) para los desplazamientos aleatorios de `#723` y `#1202` sin tocar el RNG de simulación; velocidades de desplazamiento de `Effects_Dust01` (frenado `code=6 [4]` ≈ `0.5 px/tick` y peel-out sin velocidad explícita en `#47/#48`). | - [ ] Zuy (revisión visual) |
| `Peel Out Boom` en pendientes y corte temprano (F9 `#50`/`#51`, F10 `#52`/`#53`) | Se portan en A36b: el boom copia el ángulo de dibujo de Sonic en pendientes (`code=88`) y se destruye al salir del peel-out (`M != 199`) y de las animaciones `2` y `29`. | - [x] Orquestador (A36b) |
| Escudos con invencibilidad (F9 `#2299`, F10 `#2236`) | Con `p.invincible` se ocultan los cuatro escudos (incluido `Shield_Normal`). | - [x] Zuy (A36b) |
| Ahogamiento (`p.drowning == true`, antes de `dead == true`) | `_watch_spindash` se oculta durante el ahogo, pero `_watch_shield` y `_watch_invincibility` solo comprueban `p.dead`. ¿Ocultar escudos e invencibilidad al empezar a ahogarse o solo al morir? | - [ ] Zuy |
| Otros efectos del jugador fuera de A36 | Listados en la entrega: `Effects_WaterSplash` (213, G120 `#1043/#1045`), `Bubble Small` / `Bubble Small 2` (1146/1154, G195 `#1798-#1801`), `Super Sonic 2` (1060, G3 `#60`, G86 `#721`) y `Active 30` de Super (`#2324`), y efectos de habilidades de escudo sin portar (`Shield Flash` 869/1165, `Lightning Star 1..4` 542/362/301/179, anim 1 de `Shield_Flame_Front`/`Shield_Aquatic`). | - [ ] Zuy / orquestador |

## A41b

Corrección de ángulos en esquinas de plataformas planas y bases de pared en L (2026-12-08, tras auditoría `AUD-A41`).

### Defecto de extracción corregido (no del original)

En nuestra extracción por celdas de 16×16 (`tools/fusion/build_collision.py`), cuando el borde superior de una plataforma rectangular plana o una esquina interior en L (pared vertical sobre suelo plano) ocupa menos columnas horizontales que filas verticales, `compute_angle()` tomaba la cara vertical y asignaba ángulo de pared (`0x40` o `0xC0`). Al caer desde el aire sobre esas celdas con el motor fiel a Sonic 2 (`player.gd`, sin `_landing_angle`), `_land()` entraba en modo pared (`LANDING_STEEP`), frenando a Sonic en seco o metiéndolo en el terreno sólido.

**Regla añadida en `tools/fusion/build_collision.py` (post-pasada por capa tras `analyze_cell_16x16`):**
1. **Borde de plataforma plana (`_is_flat_platform_edge`):** celda sólida `full` con ángulo `0x40` o `0xC0` y alturas de suelo (`>= 0`), fuera del borde superior del mapa (`cy > 0`), con la celda de arriba vacía tanto en la salida como en el bitmap bruto (excluye celdas bajo segmentos `columna_*` de los loops), cuya fila superior de píxeles sólidos coincide con la superficie de la celda vecina interior (`cx + 1` para `0xC0`, `cx - 1` para `0x40`) con ángulo de suelo (`0x00`, `0xFF` o a ±16 de `0x00`; si `top_row == 0`, sin celda `0xFF` encima de la vecina interior) y que no continúa hacia abajo una pared curva o voladizo cuando `top_row == 0`. Pasa a ángulo `0x00`.
2. **Base de pared en L sobre suelo plano (`_is_flat_floor_wall_base`):** celda sólida `full` con ángulo `0x40` o `0xC0` formada únicamente por columnas llenas (`h == 16`) y un tramo horizontal uniforme (`0 < h < 16`) en el lado abierto (`cx + 1` para `0x40`, `cx - 1` para `0xC0`) a la misma altura que una celda vecina con ángulo de suelo (`0x00`, `0xFF` o ±16 de `0x00`). Pasa a ángulo `0x00` (los sensores horizontales E/F siguen usando `widths` para la pared).

Las paredes de los loops (incluidas `(235, 134)` y `(236, 134)` del Loop 3 de Acto 1) y las curvas no cambian.

### Pendientes para Zuy (hallazgo 3 de AUD-A41)

Frenados en seco detectados en Acto 1 (`port/assets/final_fall/collision/act1.json`) que no se corrigen en A41b; pendiente comprobar si vienen del original (`.mfa`):

| Ubicación (Acto 1) | Qué ocurre | Decide |
|---|---|---|
| Escalón en `(5446, 1631)` (celdas `(340, 102)` `h=2` → `(341, 102)` `h=10`, salto de 8 px) | De pie pasa, pero rodando hacia la derecha (`gsp = +6*256`, `hr = 14`) el sensor de empuje choca contra el escalón y frena a Sonic en seco (`gsp = 0`, `pushing = true`). | - [ ] Zuy |
| Corona exterior del arco del Loop 1: `(9207, 619)` (`(575, 40)` → `(574, 39..40)`) y `(9290, 657)` (`(580, 42)` → `(579, 41)`) | Al correr hacia la izquierda por encima del arco exterior, los escalones de 18–20 px frenan a Sonic en seco (`gsp = 0`, `pushing = true`). | - [ ] Zuy |

## A44

Velocidad en el aire por encima del tope (`_chg_jump_dir`), persistencia del boost (`_chaos_dash`) y estela cian del boost (`port/engine/render/player_effects.gd`).

| Tema | Qué se hizo | Decide |
|---|---|---|
| Aceleración en el aire (`_chg_jump_dir`, regla S3K/Mania) | En la dirección del movimiento, si `xsp` ya era `>= _top_speed()` (o `<= -_top_speed()` a la izquierda), no se suma aceleración ni se recorta; si estaba por debajo, se suma `acc` y se recorta al tope. La aceleración contraria (frenar en el aire) no cambia. Evita que el peel-out o el boost se recorten a `TOP_SPEED` al salir de una plataforma o saltar con la dirección mantenida. | - [x] Zuy, 2026-12-08 |
| Boost al disparar en el suelo (`_chaos_dash`) | Al disparar en el suelo se llama a `_traction()` (con tope `ROLL_X_SPEED_CAP` rodando) para que `xsp`/`ysp` reflejen el impulso de inmediato si el jugador salta en el tick siguiente. | - [x] Orquestador |
| Estela cian del boost (`player_effects.gd`, solo dibujo) | `ESTIMADO` (referencia: cuadros de Sonic XG Time Attack): retraso `BOOST_TRAIL_DELAY_TICKS = 3` ticks, color `BOOST_TRAIL_COLOR = Color(0.2, 0.95, 1.0)` y opacidad `BOOST_TRAIL_ALPHA = 0.65`, dibujada detrás de Sonic (`Z_BACK = -1`) con el historial de pose y posición por jugador. | - [ ] Zuy (revisión visual) |

## A45

Sacacorchos horizontal (`Active 54`, `corkscrew_collision`): funciona en ambos sentidos (`|gsp| >= 4 px/tick`) con capa detrás de `Active 53` (A45) y conserva la velocidad de Sonic sin efecto de pendiente ni fricción, avanzando en X exactamente `gsp` subpíxeles por tick mientras la altura y el ángulo siguen la máscara; `speed_ramp`, `speed_ramp_long` y `speed_ramp_mirror` siguen sin cambios por longitud de arco (Zuy, 2026-12-14, A45b).

## A47

Subpasos de colisión en el aire a alta velocidad (defecto del original no migrado, regla 5 de `AGENTS.md`). Al sumar `xsp`/`ysp` en un solo paso, por encima de 11 px/tick Sonic podía atravesar paredes o suelos delgados en el aire (confirmado en Final Fall Acto 1 en aire horizontal a 12 px/tick y en diagonal a 16 px/tick). Cuando `max(|xsp|, |ysp|)` supera `SUBSTEP_MAX_PX = 11` (`SUBSTEP_MAX_SUB = 2816` en `port/engine/physics_constants.gd`), `_air_step` (`port/engine/player/player.gd`) divide el desplazamiento del tick en subpasos enteros exactos (cuya suma iguala el desplazamiento original) y repite `_do_level_collision()` en cada uno, descartando el resto del movimiento del eje al chocar o aterrizar. Los subpasos se aplican **solo en el aire**, no en `_ground_step` ni `_roll_step`: en el suelo, repartir el avance y repetir la comprobación de paredes entre subpasos sin `_angle_pos()` intermedio hace que el sensor frontal lea pendientes como paredes y frene en seco a Sonic (`gsp = 0`, observado en Final Fall Acto 2, capa A, desde `(268, 86)` a `-16 px/tick`); además, en la sonda del Acto 1 no hubo cruces en suelo ni en bola. El umbral se ajustó de 8 a 11 px/tick para conservar sin cambios los replays `test_a12_estados_anim` (caída tras resorte amarillo a 10.34 px/tick) y `ff1-ejemplo.sxr` (caída a 8.16 px/tick), manteniendo los mismos 2 subpasos a 12 y 16 px/tick. Gravedad, aceleración, temporizadores y entrada siguen aplicándose una sola vez por tick; por debajo o igual al umbral el recorrido queda en un solo paso sin cambios.

## A46

Polvo de Sonic y animación de frenado, según el `.mfa` y los eventos de F9.

| Tema | Qué se hizo | Decide |
|---|---|---|
| Polvo del peel-out y del frenado (`Effects_Dust01`, 462) | Alfa 28/128 (BLEND 100 del `.mfa`), **delante** de Sonic, en dirección al azar dentro de la máscara del evento y a 1,125 px/tick (peel-out) o 0,5 (frenado), respecto a los pies. A46 lo había puesto detrás por error; Zuy lo notó y las capturas del original lo confirman | Corrección en A56 |
| Polvo del spindash (`Active 66`, 344) | Base a ras de los pies (`height_radius + FLOOR_GAP - foot_line`); antes quedaba 6 px arriba | Resuelto |
| Dirección al frenar (`ANIM_SKID`, #850 a #853) y de su polvo (#1776, #1777) | Invertida: los pies van por delante, hacia donde avanza | Resuelto |
| Paso de caminar a correr | El original cambia en `Int(B) >= 5` (#574, #575); el port usa 6, como Sonic 2 | Zuy (2026-12-15): se queda como Sonic 2 |
## A50

Sonic dentro del terreno. Medido con un mono (`port/.scratch/a50_mono.gd`, Acto 1 completo con capas y objetos, 26 puntos de suelo, 20 semillas normales + 8 de alta velocidad, 900 ticks, invulnerable): 27 fallos en 520 corridas, 3 causas.

| Causa | Casos | Estado |
|---|---|---|
| Suelo/bola: un saliente o techo que baja por delante deja el centro dentro (el sensor de pared del suelo mira 8 px bajo el centro; S2 igual). Ej. Acto 1 capa A, `(3512..3519, 2076)`, saliente desde x = 3515 hasta y = 2079 sobre suelo en 2096 | 1 | **Corregido**: `_body_clip_guard` (`player.gd`, `BODY_CLIP_MARGIN`) deshace el avance y para como contra pared si la cabeza se hunde `height_radius - 2` px o más. Prueba `test_a50_dentro.gd`. |
| Aterrizaje sobre la celda `(213, 70)` (capa A, Acto 1, `(3428, 1129)`): celda de borde con ángulo `0x40` y suelo plano `h = 7` en las columnas 10–15; con empate de sensores gana el izquierdo (ángulo `0x40`) y Sonic queda en modo pared con el centro 21 px dentro del bloque | 6 | **Dato, sin tocar**: el ángulo de esa celda (`idx186`) debería ser `0x00` como en A41b; falta en `tools/fusion/build_collision.py`. |
| Pasillo de 32 px (Acto 1 capa A, `y = 1734..1765`, `x = 6879..7044+`): de pie, la cabeza entra 6 px en el techo | 20 | **Zuy (2026-12-15)**: se queda como Sonic 2; se cruza de pie |

Mono tras el arreglo: sin el fallo de la primera fila; el resto igual. Replays sin cambios.

## A49

Mezclas y transparencias de efectos según las tintas del `.mfa`, centralizadas en `PlayerEffects.HANDLE_BLENDS`, `PlayerEffects.shared_add_material()` y `PlayerEffects.apply_blend()` (`port/engine/render/player_effects.gd`), usadas por `PlayerEffects`, `LevelEffects` y `LevelObjectsView`.

| Handle | Objeto | Tinta `.mfa` | Aplicado en el port |
|---|---|---|---|
| 424, 913, 1040, 1048, 1068, 1116 | `Effects_Explosion01`, `Explosion`, `Active 81`, `Active 82`, `Active 30`, `Active 42` | ADD (`0x9`) | `BLEND_MODE_ADD` compartido |
| 546/1336, 1084/1332, 1146, 1154 | `Peel Out Boom` (F9/F10), `sparklegold` (F9/F10), `Bubble Small`, `Bubble Small 2` | OR (`0x5`) | `BLEND_MODE_ADD` compartido |
| 462 | `Effects_Dust01` (polvo del peel-out y frenado) | BLEND 100 | `modulate.a = 28 / 128` |
| 242 | `Shield_Normal` | BLEND 48 (`#2302` → 75) | `modulate.a = 53 / 128` |

Los objetos con tinta normal (`0x0`, p. ej. `Active 66`, `starl 4`, `Effects_WaterSplash`, `Boss Explosion`, `Boss Destroy`, resto de escudos, badniks y jefes) quedan sin material y con alfa `1.0`. No se dibujan aún: `Active 83` (999), `Shooterbullet 2` (1149), `secretsparkle` (1134), `LampPostStar` (1056), `General_Water_Horizon` (1010), `Super Sonic 2` (1060), `Active object 5` (314), `Active object 6` (321) y el emisor de `Bubble Small 2` (1154, handle ya en tabla).

## Referencia del motor: Sonic 2 y Sonic 3 (Zuy, 2026-12-15)

- Lo que ya está hecho como en Sonic 2 se queda así. Solo cambia si Zuy lo indica, como pasó con el freno en el aire al caer en peel-out (A44, regla de Sonic 3).
- En lo que todavía no existe en el port, o en lo que Zuy pida cambiar, la referencia es Sonic 3.
- Corregir un defecto (Sonic atorado, noclip) no es cambiar de referencia: se arregla sin alterar el movimiento normal.

## Defecto del original: el Buzzbomber casi nunca dispara volando a la izquierda (2026-12-15)

`#1270` calcula `D = (bx - px) - (by - py)` sin valor absoluto y `#1272` exige `D < 4`. Volando a la izquierda, `D` es la suma de las dos distancias, así que casi nunca se cumple; a la derecha dispara siempre que Sonic está delante y debajo. El port lo copia (`buzzbomber.gd`). No aparece en Final Fall: se decide al portar la primera zona que lo use. Propuesta: la misma regla en los dos sentidos.

## Transiciones de objetos que la extracción no recoge (2026-12-15)

`tools/fusion/mfa_reader.py` lee las transiciones de entrada y salida de los objetos y las descarta. En Final Fall las tienen: `Boss Destroy` (entrada 250 ms, salida 1000 ms), `Ring Flash` (entrada 250), `Ring Flash 2` (entrada 500), `Knuckles Climb` (entrada 500), `Knuckles Climb 2` (salida 600) y `LevelCard_Fade 2` (salida 500). Todas son «Fade». A58 aplica la de los jefes; las demás, al portar cada objeto. Conviene guardarlas en el JSON antes de extraer otras zonas.

## A73

Boost (chaos dash), pedido de Zuy del 2026-12-15. Sustituye a la estela de un solo clon de A44.

| Tema | Qué se decidió | Decide |
|---|---|---|
| Estela | Tres clones cian en vez de uno, más juntos y más transparentes cuanto más atrás. Valores `ESTIMADO`: 2, 4 y 6 ticks de retraso, con alfas 0,65, 0,42 y 0,20. | - [x] Zuy (idea); - [ ] Zuy (valores, revisión visual) |
| Contacto con badniks | Mientras haya estela, Sonic los destruye al tocarlos, como con la invencibilidad. Pinchos, proyectiles y demás peligros siguen dañando. | - [x] Zuy |
| Asteron | Igual que con la invencibilidad: su cuerpo no daña y no se destruye al tocarlo; sus flechas sí dañan. | - [x] Orquestador |
| Jefes | El boost no les hace daño ni protege de ellos. | - [x] Orquestador |

## Orden de trabajo (Zuy, 2026-12-15)

La redefinición del arte borroso se aplaza, salvo las esmeraldas (A72) y la caja Super (A71), ya encargadas. Quedan para después las bolas de fuego, los resortes diagonales y la rana. Al terminar la presentación del acto (A70) sigue la interfaz: título, opciones y demás menús.

## A74

Iconos de efecto apagados del HUD: opacidad de 56/128 (44 %) en vez de los 28/128 de la demo original, porque sobre fondos claros se perdían. La malla no cambia. - [x] Zuy, 2026-12-16

## Interfaz: título, Opciones y controles táctiles (Zuy, 2026-12-16)

Maquetas aprobadas en `.scratch/interfaz/` (fuera de git): `titulo_animado.png`, `titulo_press_any_button.png`, `propuesta_interfaz.png` (imagen 2), `propuesta_opciones.png` y `propuesta_tactil.png`.

| Tema | Qué se decidió | Decide |
|---|---|---|
| Título | Fondo y emblema del original con el logo XG+ Classic y las tres caras animadas (en el original tapan el dibujo fijo del emblema). No lleva «Community's Cut». | - [x] Zuy |
| Texto del título | «PRESS ANY BUTTON», con la fuente de «PRESS START» del original; parpadea. En móvil dice «TOUCH TO START». Vale cualquier tecla, botón del mando o toque. | - [x] Zuy |
| Menú principal | **Cambio del 2026-12-16 (noche):** el título queda limpio y cualquier botón lleva a una pantalla aparte, con el estilo de Opciones y los controles a la vista (táctiles, o ayudas de botones en PC). CONTINUE (atajo a la última partida, solo si existe), START GAME (partidas guardadas), TIME ATTACK y ACT SELECT (bloqueadas hasta terminar actos), OPTIONS y QUIT (solo PC). Sustituye al menú sobre el título. | - [x] Zuy |
| Opciones | Cuatro pestañas: VIDEO (16:9 o 4:3, pantalla completa, escalado, líneas de TV, FPS), SOUND (barras retro de 16 segmentos), CONTROLS (teclas y mando reasignables) y GAME. Lo que aún no funcione no se muestra. | - [x] Zuy |
| TOUCH CONTROLS | Dentro de CONTROLS: mover los controles, mover el HUD, tamaño, opacidad y restablecer. En PC se oculta, salvo que se detecte pantalla táctil. | - [x] Zuy |
| Act Select | Miniatura de la zona y sus actos. En debug está desbloqueado con todos los actos portados, para probar zonas sin comandos, y F1 vuelve desde el nivel. En una versión de publicación, solo los actos terminados. | - [x] Zuy (idea); [x] Orquestador (F1) |
| Sound Test | Fila del menú principal solo en debug: música y efectos del original, con tiempo y avance. Deja lista la base de audio del juego. | - [x] Zuy |
| Títulos de pantalla | MAIN MENU, OPTIONS, ACT SELECT, SOUND TEST y los que vengan van **arriba**, no abajo como en las maquetas. Las ayudas de botones siguen abajo. | - [x] Zuy |
| Más adelante | Modo debug dentro del nivel (gameplay) y easter eggs. Sin diseño todavía. | - [ ] Zuy |
| Editor de controles | Muestra todos los botones, también los que en el juego salen según una condición (Super, cambio, pausa), y cada uno cambia de tamaño por separado (50 a 200 %), además de moverse. | - [x] Zuy |
| Palanca táctil | Opción STICK: FREE (de fábrica; la perilla sigue al dedo en cualquier ángulo) o DIRECTIONAL (salta a una de las 8 direcciones, como una cruceta). Siempre fija donde el jugador la ponga. **Descartada** la palanca flotante que aparece bajo el dedo. | - [x] Zuy |
| Arte de los controles táctiles | Movimiento: palanca de «Better Touch Controls». Todo lo demás (salto, Super, cambio de personaje, pausa) e iconos de mando: «Refined MTC». Los dos mods son de MohammedZain. | - [x] Zuy |
| HUD STYLE (pestaña VIDEO) | PLUS (de fábrica): las púas de SCORE, TIME, RINGS y el icono de vidas toman el color del personaje principal (hoy solo lo hace el icono). CLASSIC: siempre azules, como el original. La fila aparece cuando haya más de un personaje jugable. | - [x] Zuy (opción); [x] Orquestador (cuándo se ve) |
| Pantalla completa | Debe llenar la pantalla (reporte de Zuy en 1920x1200: bordes en los cuatro lados). Se añade la vista 16:10 (384x240, 5x exactos), el escalado de fábrica pasa a FILL y, sin tamaño guardado, se elige 16:9 o 16:10 según el monitor. | - [x] Zuy (llenar la pantalla); [x] Orquestador (cómo) |
| Estilo común | Toda la interfaz (pausa, Data Select, resultados y lo que venga) usa la misma fuente, colores, barras y fondo: amarillo para lo elegido, gris para el resto. Sale de componentes compartidos, sin copias por pantalla. | - [x] Zuy |

## The Doomsday: forma elegible y orden de trabajo (Zuy, 2026-12-16)

- **DOOMSDAY FORM** en la pestaña GAME de Opciones: HYPER (de fábrica) o SUPER. Solo cambia el dibujo: vuelo, anillos, daño y colisiones son idénticos, así que la simulación no lee el ajuste. HYPER es lo ya decidido (paleta parpadeando y estelas de S3K); SUPER, los sprites de Super Sonic tal cual. La fila aparece cuando la zona exista. - [x] Zuy
- **Las esmeraldas siguen la forma elegida**, también fuera de The Doomsday (fin de la fase especial, resultados, menú y pedestales de Hidden Palace):
  - HYPER: la historia ya decidida (ver «Historia: esmeraldas y formas»). La Super Emerald queda de piedra y de ella sale la Chaos Emerald chica. - [x] Zuy
  - SUPER: sin esa animación. Como en el juego original: aparece la esmeralda grande y las piedras recuperan su color. Se colorea la de la fase ganada, no por cantidad (defecto #515 a #522 y #1436 a #1449). - [x] Zuy (idea); [x] Orquestador (color por fase)
  - La partida guarda solo qué fases se ganaron; el aspecto se decide al dibujar. Cambiar la opción a mitad de partida no pierde ni altera nada. - [x] Orquestador
- **Vuelo:** reglas, velocidades máximas e impulso del original, con aceleración y frenado suaves al estilo de S3K. - [x] Zuy (2026-12-17)
- **Defectos del original corregidos en el port:** Sonic se teletransporta a x = 160 tras el primer choque (#17): ahora rebota hasta ahí; los cohetes nacen en x = 400, a la vista en pantalla ancha (#141): ahora nacen fuera; franja negra de 13 px sobre el cielo: no se ve. - [x] Orquestador
- **Sin inclinación en el vuelo:** Super Sonic va siempre recto al subir y bajar, y el ajuste ANIMATION no afecta al vuelo. - [x] Zuy (2026-12-17)
- **Los asteroides solo empujan:** empujan a Super/Hyper Sonic hacia atrás sin la animación de golpe (la de girar) y sin quitar anillos. Lo del robot no cambia: el choque, los cohetes y el láser siguen haciendo girar a Sonic, y el láser sigue quitando anillos (`FLIGHT_LASER_RING_LOSS`). Tarea A103. - [x] Zuy (2026-12-20)
- **Destellos de S3K:** Hyper Sonic lleva 3 estrellas blancas de 4 puntas que parpadean y giran rápido a su alrededor (sprite «starl 4», handle 903 de Final Fall; radio y velocidad estimados sobre el vídeo de S3K de `videos/`), tareas A104 y A109. Super Sonic deja detrás, cada pocos ticks, una estrella blanca «starl 4» que parpadea y se queda atrás, como en Sonic 3 A.I.R. (vídeo en `videos/`); es una mejora opcional del port, con la opción SUPER STARS (ON de fábrica) en la pestaña GAME de OPTIONS (A109). - [x] Zuy (2026-12-20)
- **Caída del Death Egg en el fondo:** como en el original, cae de lado (movimiento «pinball.mvx», sin decodificar: ESTIMADO), por delante del planeta y hasta salir de la pantalla, sin hundirse tras el mar. Las explosiones empiezan al tocar el planeta pasados 30 s (#323) y son semitransparentes (#325, coeficiente 100). Tarea A108. - [x] Zuy (2026-12-20)
- **Cabeza de Super en el HUD:** el original pone la cabeza de Super Sonic en el icono de vidas de The Doomsday («LIVESHUD 2», animación 3, imagen 9917, eventos #26 y #36 del frame 7); el port la había omitido. Con Hyper, la misma cabeza con el tinte cambiante de HyperPalette. La animación 4 (imagen 2551) no la usa ningún evento: no se porta. Tarea A105. - [x] Zuy (2026-12-20)
- **Orden:** al terminar la interfaz (A75 a A78) siguen The Doomsday, Death Egg Fall y Data Select. - [x] Zuy

## Data Select (Zuy, 2026-12-20)

Propuesta en `docs/eventos/data-select.md` (A106, maquetas `docs/img/data_select_propuesta.png` y `data_select_propuesta_borrar.png`). Diseño de S3K combinado con el de Sonic XG: fila horizontal que se desplaza con NO SAVE, las ranuras y Robotnik DEL al final.

| Tema | Decisión | Decide |
|---|---|---|
| Ranuras | 8, como Sonic & Knuckles. | - [x] Zuy |
| Esmeraldas de la ranura | Anillo compacto de 12×8 del original, recoloreado con la paleta por fase de `port/assets/ui/esmeraldas/`. | - [x] Zuy |
| CONTINUE (menú principal) | Entra directo a la última ranura jugada; START GAME abre Data Select. | - [x] Zuy |
| Progreso | Se guarda también el acto (`act_index`) para retomar en el Acto 2 de la zona en curso. | - [x] Zuy |
| Puntuación | Se guarda en la ranura. | - [x] Zuy |
| Personajes no listos | Se muestran bloqueados, como en Act Select. | - [x] Zuy |
| COPY SLOT y fundido | Sin COPY SLOT; fundido de salida con duración fija en ticks. | - [x] Zuy |
| Archivo | `user://saves.json` para las partidas; las preferencias siguen en `user://settings.cfg`. | - [x] Zuy |
| Contorno de selección | Un solo rectángulo que encierra toda la ranura (pantalla y recuadro inferior), como en S3K. | - [x] Zuy |

## Death Egg Fall (2026-12-20)

Guion completo en `docs/eventos/death-egg-fall.md` (A100). Defectos y decisiones (regla 11b):

| Dónde | En el original | En el port | Decide |
|---|---|---|---|
| `#4`, `#86`, `#113` | La escena corre a 47 FPS (`Storyboard code=16 [47]`) y vuelve a 60 al salir. | La línea de tiempo avanza en ticks lógicos de 47 Hz acumulados sobre los 60 ticks fijos, para que dure lo mismo y cuadre con la música. Los temporizadores en ms (#12, #13, #67, #72) van en tiempo real. | - [x] Orquestador |
| `Character` (kcpica), `Ini`, `#1`, `#14`–`#29` | Carga `./Data.sk` y `./Sprites/0/*.bmp`, que no existen: no dibuja nada. Sonic se ve con `Active 2`, `Active object 5` y `Active 3`. | No se porta (código muerto). `Sensor - Mask` queda como ancla lógica de `Active 2`. | - [x] Orquestador |
| `#66`, `#42` (`MS Laser A`, `MS Laser A 2`) | Los destellos de 320×240 quedan en X = −34 / −40 y no cubren todo el frame. | El destello cubre toda la vista en cualquier aspecto. | - [x] Orquestador |
| `#82` | `ME.Y += 1` lo pisa `#80` cada tick. | Se ignora. | - [x] Orquestador |
| `#85`, `#110`–`#112` | Tres paradas de música iguales y el volumen vuelve a 100 justo antes de salir. | Una sola parada al terminar el fundido; el volumen no se toca al salir. | - [x] Orquestador |
| `#71` (`Smoke`) | Condición «Never»: el humo del Tornado dañado no sale nunca. | No se porta (se ve igual que el original). | - [x] Orquestador |
| `#64` (`Rocket`) | Fija `A = −10` antes de crear el cohete, que nace con `A = 0`. | Como se juega: `A = 0`. | - [x] Orquestador |
| `#95`–`#101` (`D1`–`D6`) | Los 6 trozos se mueven desde el tick 0, mientras Super Sonic aún baja. | Como en el original (es lo que se ve). | - [x] Orquestador |
| `#113` (tecla P) | Con Knuckles salta a Final Fall 1 y se salta su cinemática (frame 47). | Pendiente hasta portar a Knuckles: saltar debe llevar al mismo destino que el final normal. | - [ ] Orquestador (al portar Knuckles) |
| `#52` (nubes) | El ancho de la nube sale de `XLeft − ActionY`. | Recolocación horizontal con el ancho real del sprite. | - [x] Orquestador |

## A517: esquina del techo a la pared y sueltas que quedan (2026-12-28)

Arreglado en `TrackFollow` (Wood Works 1, curvas de (4608, 622) y (6782, 1054)). El paso de 2 px solo se usa cuando el tick sale del techo (inclinación de más de 90°): con 2 px en todas partes dejaban de lanzar lomas de Final Fall 2.

Sitios del barrido donde Sonic aún se suelta con la pista girando hacia dentro. No se cambian:

| Clase | Sitios (acto: punto, ángulo) |
|---|---|
| Pared recta al pie de una cuesta de 45°, yendo a la izquierda (esquina) | WW1 (7336, 1424), (7463, 718); WW2 (3514, 1482), (5675, 2065); PP2 (24953, 5791). Ángulo 16–19 a 45 o 64. |
| La misma esquina en espejo, yendo a la derecha | WW1 (8021, 1054); WW2 (6423, 1585), (10008, 1407); PP2 (15588, 5577). Ángulo 236–240 a 192. |
| Punta | WW1 (8757, 1003), ángulo 237 a 0; FF1 (9061, 618), ángulo 240 a 0. |
| Curva (arreglada en A522) | PP2 (17787, 4543), banda fina, ángulo 227 a 192. |

Las demás sueltas con giro del barrido son hacia fuera (puntas, lomas y bordes).

A522 (2026-12-29), PP2 (17787, 4543). Causa: el sensor de empuje veía la curva como muro y `TrackFollow` no la reconocía, porque su paso de 4 px quedaba hundido; ponía gsp a 0 y soltaba a Sonic. Ahora, si el paso de 4 px falla, repite con 2 px y solo lo acepta si la curva es hacia dentro y acaba empinada. En 656 recorridos (4 salidas, gsp 1500 a 4096 de 32 en 32, corriendo y rodando) las sueltas bajan de 65 a 3. El barrido corte a corte de Peak Panic, Wood Works y Final Fall solo cambia en ese corte.

Quedan dos cosas, sin cambiar:

- Tres sueltas (gsp de salida 2332, 2396 y 2428, corriendo): el paso normal ya deja a Sonic hundido en la pared desde (17787, 4558) y sigue en el suelo, así que `TrackFollow` no actúa. Propuesta: en `PlayerGround.follow_ground`, llamar a `keep_on_track` cuando la repetición en subpasos termina hundida. Toca el paso normal.
- Más arriba en el mismo giro, en (17773, 4489): arreglado en A524.

A524 (2026-12-29), PP2 (17773, 4489). Causa: la colisión del acto era ahí una escalera de bloques con ángulo de pared (192), aunque el dibujo es un arco. Sonic no giraba, subía en vertical y el sensor de delante tocaba el techo de verdad. No es del sensor: sin esa consulta, se mete en el techo. `levels/peak_panic/act_2/loop_interior.gd` sustituye al cargar el acto la esquina por un arco (centro (17737,5, 4533,5), radio 66, el del dibujo), solo en la capa B; los assets y el motor no cambian. En 656 recorridos (los de A522) los clavados bajan de 273 a 0 y las sueltas de la subida de 3 a 2. En sentido contrario (624 salidas), llegan abajo 338 en vez de 0 y caen en lo alto 168 en vez de 495.

## A549

Las Super Formas ruedan con el mismo freno que la forma normal: `ROLL_FRICTION` (6) fuera del agua y `UW_ROLL_FRICTION` (3) bajo ella, nunca la mitad de la aceleración (Sonic 3 & Knuckles). Causa: la regla de Sonic 2 (aceleración asr 1) hacía que Super subiera menos en las cintas a cuadros de Final Fall 2.

| Regla del port (A549) | Dónde | Decide |
|---|---|---|
| `roll_friction` es `ROLL_FRICTION` (6) fuera del agua y `UW_ROLL_FRICTION` (3) bajo ella, igual en forma normal, Super y con zapatillas (Sonic 3 & Knuckles). | `port/engine/simulation/player/moves/player_speeds.gd` | - [x] Zuy |
## A559: MOVE CONTROLS deja poner y agrandar los controles con libertad (2026-12-30)

Defecto del port: el editor devolvía la pieza al inicio del gesto si al soltarla tocaba otra pieza, la pausa o la barra. Sustituye la regla de A78 y A87 (nada se solapa).

| Regla del port (A559) | Dónde | Decide |
|---|---|---|
| Lo que se suelta se queda, con su tamaño. El único límite es la zona de controles; junto a un borde la pieza crece hacia dentro. Vale para MOVE CONTROLS, MOVE HUD y el contador. | `port/menus/options/layout_editor.gd` | - [x] Zuy |
| La barra se esconde mientras se arrastra o se cambia el tamaño y vuelve al medio, arriba o abajo, donde menos tape las piezas. Sus botones ganan a las piezas. | `port/menus/options/layout_editor.gd` | - [x] Zuy |
| Piezas encimadas: en el editor gana la elegida y, si no, la de centro más cercano; en el nivel, la pausa y, si no, la de centro más cercano. | `layout_editor.gd`, `touch_controls.gd` | - [x] Zuy |
| El tirador se toca en 32 px hacia fuera de la pieza. El cuadro dibujado siempre cambia el tamaño; el resto de la zona cede ante otra pieza cuyo centro quede más cerca. | `layout_editor.gd`, `layout_editor_frames.gd` | - [ ] Orquestador |

## A551: celdas de colisión con solidez mixta que forman un piso seguido (2026-12-30)

**Defecto del generador** (`tools/fusion/build_collision.py`): cuando una plataforma (`top_only`) y un sólido (`full`) coinciden en la misma celda de 16×16, `analyze_cell_16x16` la descartaba entera con motivo `solidez_mixta_full_y_top_only`. En Wood Works 1 `(13408, 1762)` (plataforma `Active 79` + `Backdrop 74`) eso abría un hueco de 16 px; Sonic en bola caía 3 ticks al aire y se ponía de pie al aterrizar. La regla de aterrizar no se cambia.

**Regla añadida** (`_mixed_continuous_floor_heights`, `MIXED_MAX_HEIGHT_STEP = 2`): si la unión de `full` y `top_only` ocupa las 16 columnas con un solo tramo por columna (desde abajo o desde una franja horizontal, nunca techo) y la diferencia entre columnas vecinas es de 2 px o menos, la celda se guarda con las alturas de la unión y `solidity: "top_only"` (para no crear paredes ni techos invisibles donde solo hay plataforma). En caso contrario sigue vacía y se informa con `solidez_mixta_full_y_top_only`.

**Celdas que cambian** (antes vacías, ahora `top_only`):
- **Wood Works 1** (54 celdas, 27 por capa A/B): `(4320,672)`, `(4448,672)`, `(4320,688)`, `(4448,688)`, `(6720,800)`, `(6720,816)`, `(6976,816)`, `(13488,1216)`, `(13488,1232)`, `(13600,1232)`, `(13488,1248)`, `(13600,1248)`, `(4144,1600)`, `(4144,1616)`, `(4272,1616)`, `(13408,1760)`, `(13296..13408,1776)`, `(13024,1840)`, `(13024,1856)`, `(13024,1872)`. Además, 12 celdas de pared debajo (6 por capa A/B: `(4320,704)`, `(6720,832)`, `(6976,832)`, `(4144,1632)`, `(4272,1632)`, `(13024,1888)`) dejan de recibir el ángulo `0` falso de `_is_exposed_wall_ledge` y conservan su ángulo de pared (`64` o `192`).
- **Wood Works 2** (16 celdas, 8 por capa A/B): `(9232,1648)`, `(9232,1664)`, `(12608,1840)`, `(12624,1840)`, `(12608,1856)`, `(12624,1856)`, `(12608,1872)`, `(12624,1872)`. Además, 4 celdas de pared debajo (2 por capa A/B: `(9232,1680)`, `(12608,1888)`) pasan de ángulo `0` falso a `192`.
- **Peak Panic 1** (30 celdas: 14 en A, 16 en B): en A y B `(10720,192)`, `(10864..10912,192)`, `(10720,208)`, `(10864..10912,208)`, `(10720,368)`, `(2656,416)`, `(10720,704)`, `(4224,832)`; solo en B `(4416,816)` y `(4416,832)`. Sin celdas previas modificadas.
- **Peak Panic 2**: 0 celdas mixtas (sin cambios).


**Celdas que siguen vacías** (`solidez_mixta_full_y_top_only`):
- **Wood Works 1** (6 celdas, 3 por capa A/B): `(6976,800)` (escalón de 8 px), `(13600,1216)` (escalón de 14 px), `(4272,1600)` (escalón de 3 px).
- **Wood Works 2**: 0.
- **Peak Panic 1** (8 celdas, 4 por capa A/B): `(4224,816)` (escalón de 8 px), `(10720,384)`, `(2656,432)` y `(10720,720)` (columnas vacías entre sólido y plataforma; el piso está en la fila superior, ya cerrada).

## A555: agarres que suben y bajan (Wood Works, `Active 4`)

| Corrección o estimación | Detalle | Decide |
|---|---|---|
| Defecto del original, SIN VERIFICAR (A1 #2074–#2077; A2 tiene el mismo grupo) | Crea un solo `Active 4` por tipo (4) para 14 y 7 marcadores. Los volcados no dicen respecto a qué objeto se crea y no se pudo leer el `.mfa`. El port pone un agarre por cada marcador dentro del mapa. | - [x] Corregido en A555 |
| Del port | Cada tipo conserva su fase de creación (ticks 60, 66, 72 y 78), repartidos en ese orden a 50 Cos, 50 Sin, 100 Cos y 100 Sin. La posición sale del reloj del nivel. | - [ ] Orquestador |
| Del original (#805) | Bajo el agua, saltar desde un agarre, una barra o una rueda da −3,6 px/tick. El port daba siempre −6. | - [x] Corregido en A555 |
| ESTIMADO | Solape por rectángulo de 30×9 (Fusion usa máscaras). | - [ ] Orquestador |
## A562: escena de Eggman que rompe el puente (Wood Works 2, A2 #304–#321)

| Corrección o estimación | Detalle | Decide |
|---|---|---|
| Los eventos contradicen el resumen | La nave sube de 732 a unos 510 (A 62–124), baja 1 px/tick hasta unos 545 (A 172–206) y ahí se queda: #314 apaga la bandera que la mueve. No llega a tocar el puente y queda fuera de la vista; el puente se rompe solo (A 201). Se porta como los eventos. | - [ ] Zuy |
| HIPÓTESIS | La nave (`eggman chase big`) empieza oculta y `Active 8` es su doble quieto visible: ocupan el mismo rectángulo y #307 oculta uno y muestra el otro. No se pudo leer el `.mfa`. | - [ ] Orquestador |
| HIPÓTESIS | La acción 88 de #320 (`Random(10) - 5, 0`) es el ángulo de dibujo de cada trozo. | - [ ] Orquestador |
| Del port | Los trozos son sólidos de una sola cara (celdas del mapa de colisión), no por los cuatro lados. El puente roto antes de reaparecer no se dibuja. | - [ ] Orquestador |
| Del original | Quien llega con mucha velocidad (Boost a 16 px/tick) puede frenar ya pasado el puente y no caer. Se deja así. | - [ ] Zuy |

## A552: Peak Panic 2: rueda de madera de x 21080 sin mitad izquierda sólida en capa B (2026-12-30)

**Defecto del original** (frame 12, `Peak Panic Act 2`): la rueda de madera de x 21080 a 21240, y 3909 a 4162 usa `Active 87` (handle 1698, imagen 7463, `(21080, 3757)`) como sólido de capa A, pero en la mitad izquierda con el riel de salida (`(21080, 4003)`, imagen 2926) pusieron `Active 67` (handle 1661, sin calificadores) tanto en la capa 1 como en la capa 3, en lugar de `Active 12` (sólido de capa B como en la rueda de `(21812, 4405)`) o `Active 17` (como en la rueda de `(26298, 4443)`). Al cruzar `LayerChange_Switch (21097, 4113)` Sonic pasaba a capa B y caía en vacío hacia la izquierda.

**Corrección en el port** (reglas 5 y 11b): `tools/fusion/build_collision.py` admite `instance_overrides` por `(handle, x, y, frame_layer)` sin nombrar la zona ni el objeto. En `tools/fusion/peak_panic_collision_objects.json` (frame 12) solo la instancia de `Active 67` en `(21080, 4003)` capa 1 se trata como `static_solid` de capa `B`; las copias de capa 3 siguen sin colisión. El dibujo no cambia.

**Diff en `port/assets/peak_panic/collision/act2.json`:** 0 celdas en capa A; 122 celdas en capa B dentro de x `[21072, 21344]`, y `[4000, 4160]`. Las otras ruedas (`(21812, 4405)` y `(26298, 4443)`) quedan intactas.

**Revisión de otros `LayerChange_Switch` en Peak Panic 1/2 y Wood Works 1/2:**
- Copia sin calificadores en capa de colisión con la misma imagen que un sólido de capa A/B: único otro caso `Active 60` (`handle=1417`, img 2931) en Peak Panic 2 `(17585, 4454)` capa 2, pero ahí sí existe el sólido `Active 14` (`handle=1432`, `[14, 18]`) en capa 1 en la misma coordenada.
- En Wood Works 1 hay tres cambiadores con cobertura asimétrica en `r=160` que no se modifican: `(9842, 1288)` (`Aonly=85, Bonly=2`), `(10248, 1396)` (`Aonly=18, Bonly=0`, aunque `both=231` y tiene `Active 110` `[14, 18]` en `(10277, 1253)` solapado con capa A) y `(9599, 1830)` (`Aonly=0, Bonly=17`). En Peak Panic 1 y Wood Works 2 todos los `LayerChange_Switch` tienen pista en ambas capas en `r=160`.
## A553: Peak Panic 2, el Spin Dash se deshace en el giro (2026-12-30, sin reproducir)

Vídeo de Zuy (APK de `f7391856`): tras un Spin Dash hacia la izquierda desde x 20858, Sonic baja la pared derecha del giro y en la curva de abajo, hacia `(20916, 4185)`, corre sin haber recibido golpe. **No se ha repetido y el motor no se cambia.**

**Probado sin fallos:**
- Spin Dash desde el suelo con x 20846..20900 y 1 a 4 cargas (216 casos, nivel completo); velocidades de 8 a 12 px/tick (232); 2048 bajadas de la pared derecha en la capa A.
- En bola a 2048, 2560 y 3072 desde `(20858, 4203)` en las capas A y B.
- Llegada como Zuy (nivel completo, escudo de fuego): caída en x 21000..21160, y 3990..4100, capa A o B; acercamiento andando; 1 a 8 cargas (también a tope y con cargas a medio decaer); izquierda 5 a 40 ticks después de pasar lo alto. 121 Spin Dash; en las dos últimas tandas, que lo cuentan, 78 de 79 pasan por lo alto. Ninguno pierde la bola.
- No hay objetos sólidos dentro del giro ni junto a la curva (solo anillos, el cambiador de capa de arriba, un monitor a la izquierda y un cangrejo encima).
- `Peak Panic 2` no tenía celdas mixtas (A551), y su colisión no cambia entre `f7391856` y este cambio.
- El cambiador de `(20845, 3939)` pasa a la capa A en lo alto, así que la bajada usa la capa con curva aunque se llegue en la capa B.

**Sin probar:** giros previos en la misma partida, el estado que deja la tabla de nieve y el tamaño de vista del teléfono distinto de 533×240.

**Qué grabar en el teléfono para cazarlo:** un registro circular de los últimos 300 ticks, por jugador, que se guarde cuando `rolling` pase a `false` con `|gsp| > 256`: tick, `x_sub`, `y_sub`, `gsp`, `xsp`, `ysp`, `ground_angle`, `collision_layer_index`, `grounded`, `rolling`, `jumping`, `move_lock`, los dos `_angle_slots` y la entrada. Con eso se ve si hubo despegue (`player_terrain.gd`, `_angle_pos_in` o `_try_other_quadrant`) y se repite desde el mismo subpíxel.

**A561 (implementación, 2026-12-31)**: `port/engine/debug/play_recorder.gd` (`class_name PlayRecorder`, `Node`). En cada `Level.tick` guarda, por jugador, una fila en un anillo de 600 ticks (`PackedInt64Array`; nada de diccionarios ni textos por tick). Solo lee la simulación, nunca la cambia. Campos por fila: `tick, x_sub, y_sub, gsp, xsp, ysp, ground_angle, collision_layer_index, grounded, rolling, jumping, hurt, move_lock` y la entrada del tick (`izquierda, derecha, arriba, abajo, salto`) empaquetada en bits (`1 izquierda, 2 derecha, 4 arriba, 8 abajo, 16 salto`). Guarda cuando un jugador pasa de `rolling = true` a `rolling = false` con `abs(gsp) > 256`, sin salto, sin daño, sin muerte y en el suelo; escribe el anillo 60 ticks después del suceso, como mucho uno cada 600 ticks. Archivo: `user://registro/<escena>_<número>.csv`, con cabecera `escena,personaje,tamaño_de_vista,versión` (fila de nombres y fila de valores) y hasta 600 filas de datos; se conservan los 10 últimos. Lo monta `DebugLevelReturn` (`port/menus/debug_level_return.gd`) al cambiar a la escena del nivel, solo si `GameProgress.is_debug_build()` y la escena tiene un `Level` normal; en una versión publicada no existe.


## A556: bajar por una pared que acaba en piso plano frena a Sonic (2026-12-30)

**Causa:** en `PlayerGround.floor_under_wall` (A257), al bajar por una pared y detectar piso plano delante, se ponía `ground_angle = 0` y se llamaba a `traction(p)` conservando intacta `gsp`, convirtiendo toda la velocidad de bajada en carrera horizontal (242 sitios en Wood Works Acto 1 y 263 en Acto 2 en el sondeo `.scratch/zuy_pared/tambor.gd`).

**Regla (decisión de Zuy):** en una esquina de pared a piso plano, Sonic se detiene (`gsp = 0`, `xsp = 0`, `ysp = 0`) y queda de pie en el piso. Si iba rodando, se detiene y se desenrolla con `PlayerRoll.roll_stop_if_still(p)` igual que siempre que `gsp` llega a 0.

**Distinción curva vs. esquina:** `TrackFollow.curves_to_floor` recorre desde `(x0, y0, angle0)` en pasos cortos (`TRACK_FINE_STEP_SUB`) hasta llegar a la altura del suelo delante. Si la pista curva suavemente hacia dentro hasta el cuadrante de suelo (`turn < 0` y `round_quadrant == 0`), conserva la velocidad como antes (cuartos de tubo y bajadas de giros de 360, también a 16 px/tick); si no (esquina real), frena.

**Pruebas afectadas:** `test_a257_puntas.gd` (`[1, 1, 9199, 641, 7976871]`, esquina 44 -> 0 en Final Fall 1 capa B: pasa de `[2432647, 148245]` a `[2337204, 135143]`).
