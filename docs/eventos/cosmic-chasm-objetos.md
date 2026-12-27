# Cosmic Chasm: mecanismos uno por uno (T455 / A462)

Guía general: `docs/eventos/cosmic-chasm.md`, §4. Eventos en `C:/ProyectosNE/SXGPC/.scratch/cc/ev19.txt` y `ev20.txt`; posiciones en `frame19.json` y `frame20.json`. Unidades: px/tick; `speed n` de Fusion = `n / 8` px/tick (**ESTIMADO**); `every n` ms se convierte según `docs/eventos/peak-panic.md`, §Cómo leer los datos.

## Convenciones y límites de esta lectura

- A1 = Acto 1, frame 19; A2 = Acto 2, frame 20.
- `vx`/`vy` = velocidad del jugador; `L = 1` en suelo; `R = 1` daño; `Y` = animación; `M` = estado.
- Un estado de animación o una propiedad visual no descritos por eventos/manifiesto se marca **SIN CONFIRMAR**.
- La búsqueda de eventos confirma los bloques de plataformas y clones, pero no permite recuperar todas las líneas de cada evento. Por eso los detalles no visibles se marcan **SIN CONFIRMAR**, no se inventan.
- Los mecanismos de esta guía excluyen jefes.

## 1. Cristales interruptores y láseres

### Instancias y posiciones

El inventario de §4 de `cosmic-chasm.md` cuenta A1: 31 cristales, 6 láseres; A2: 11 cristales dentro y 7 fuera, 3 láseres dentro y 6 fuera. A2 también tiene 4 `upcrystal` dentro. Las coordenadas, ids y asignación de cada cristal a su láser quedan **SIN CONFIRMAR**: la referencia disponible resume conteos, no enumera instancias.

### Estado, activación y efecto

`SwitchCrystalA` y sus variantes guardan dos banderas (índices 1 y 2). El jugador o un clon que toca el cristal activa su bandera 1 (A1 #844–#872; A2 #1625–#872). Si bandera 1 está activa y bandera 2 no, se muestra `switchAlaser` y el cristal pasa a animación 1 (A1 #874–#881); con ambas apagadas, animación 0 (A1 #883–#886). `SwitchCrystalA 2` tiene el mismo ciclo (A1 #888–#929).

En A2, `switchBlaser 4` y `switchBlaser 5` alternan entre capa 2 visible y capa 1 oculta y enlazan `Hazard_Spikes_Up 5` / `3` con `upcrystal` (A2 #413–#448). El disparador exacto de esa alternancia y el efecto del cristal ascendente en el jugador quedan **SIN CONFIRMAR**.

No se confirma cambio directo de `vx`, `vy`, `M`, `L`, `Y` ni daño por tocar un cristal. Sonido, fotogramas de cristal/láser y animación: **SIN CONFIRMAR**.

### Diferencias y base

Los clones pueden activar cristales igual que el jugador (A1 #844–#872; A2 #844–#872). No hay diferencia de física confirmada entre actos. Base de colisión sugerida: `port/engine/simulation/objects/solid_object.gd`; láser de daño sugerido en §4 general, `spikes.gd`. Esas bases no implementan aún la lógica de interruptor.

## 2. Plataformas alternantes (`Platform1`, `Platform2`)

### Instancias y posiciones

Conteos de §4 general: A1 `Platform1` 4/4, `Platform2` 2/2; A2 `Platform1` 1/1, `Platform2` 0/1. Coordenadas e ids: **SIN CONFIRMAR**.

### Estados y movimiento

Al inicio, ambas inicializan `A = 1` y guardan en `B` su animación actual (A1 #544–#547; A2 #1325–#1328). `A` es temporizador; `B` representa animación. Los eventos apagan bandera 0 con `A > 60`, vuelven a encenderla al superar 120 y reinician `A` a 0 (A1 #549–#554, #564–#569; A2 #1330–#1335, #1345–#1350). La alternancia de bandera 0 se repite por fases.

La otra fase alterna bandera 0 según `B`: con `B > 0`, se apaga bandera 0 y `B` avanza 4; con `B < 64`, se enciende y `B` avanza 4 (A1 #556–#562, #571–#577; A2 #1337–#1343, #1352–#1358). Movimiento espacial, velocidad, intervalo real entre cambios y condición de contacto: **SIN CONFIRMAR**.

### Efecto, sonido y dibujo

El cambio de bandera 0 modifica la colisión/solidez; efecto exacto sobre el jugador (velocidades, estado o daño), sonido y capas: **SIN CONFIRMAR**. Animación se guarda/restaura mediante `B`; cuadros no identificados.

### Base

Parecido a `moving_block.gd` / `platform_fall.gd` según §4 general; no confirmar equivalencia de movimiento hasta revisar eventos completos.

## 3. `Mirage Beryl` y esquirlas

### Instancias y posiciones

Conteo de §4 general: A1 cinco `Mirage Beryl`; A2 dos `Mirage Beryl`, tres `Mirage Beryl 2` y dos de cada `M. Beryl Shard 1.`–`3`. Coordenadas e ids: **SIN CONFIRMAR**.

### Estado, activación y efecto

A1 #224–#225 y A2 #391 / #2516 relacionan el mecanismo con `Mirage Values.K`; en A2 la música del acto también depende de `K == 0` (A2 #2170, guía general). Qué interacción cambia `K`, qué representa cada valor, movimiento, velocidades, daño, estado del jugador, animaciones y ciclo de esquirlas: **SIN CONFIRMAR**.

Sonidos y capas: **SIN CONFIRMAR**. No atribuir daño ni velocidad sin evento explícito.

### Base

Nuevo; sin base portada confirmada.

## 4. `TTFlash`, clones y cristales temporales

### Instancias y posiciones

§4 general: un `TTFlash` dentro en ambos actos y uno fuera en cada uno; las plantillas de clones están fuera del área jugable. Posiciones exactas: **SIN CONFIRMAR**.

### Captura y reproducción

`clonetime` controla el registro. Cuando vale 0, el sistema guarda posición, animación/acción, velocidad, fotograma y modo Super del personaje en `AssArray Object`, y crea `TTFlash` (A1 #632–#638; A2 #1413–#1419). Para Sonic, Tails y Knuckles se registran campos separados (A1 #651–#701; A2 #1432–#1482). Las muestras incluyen X/Y, dirección, velocidad, frame y Super.

Los clones (`clonet`, `clonetails`, `ssclonet`, `ssclonetails`) reciben esos campos desde el array y aparecen inicialmente fuera de mapa, en `(-145, 287)` (A1 #741–#754, #781–#793; A2 #1522–#1534, #1562–#1574). Las secuencias de clonación abarcan varios estados de `clonetime`; duración total y frecuencia de captura: **SIN CONFIRMAR**.

`TTFlash.A` aumenta; al pasar 5 se destruye (A1 #1614–#1615; A2 #833–#834). Los clones se mueven a capa 2 (A1 #1609–#1612; A2 #828–#831). El evento #28 inicializa su contador (A1/A2); otras reglas de dibujo y duración exacta: **SIN CONFIRMAR**.

### Cristales y efecto en el jugador

Los clones pueden activar `SwitchCrystalA` y sus variantes (A1 #844–#872; A2 #844–#872). No se confirma que `TTFlash` toque o cambie físicamente al jugador. Sin datos confirmados de daño, sonido ni modificación de velocidad/estado.

### Base

Nuevo. No usar el movimiento del jugador para representar clones: el evento reproduce muestras almacenadas.

## 5. `Future!` y final bueno

### Instancias y activación

§4 general cuenta `Future!`, `GoodEndingStart`, `cutscebe goodending*` y `cutscene trigger*` 1–6 en A1; no aparecen en A2. Coordenadas e ids exactos: **SIN CONFIRMAR**.

### Secuencia y presentación

Eventos citados por §4 general: A1 #2530–#2531 y #2547–#2550. La condición inicial, orden de escenas, variables, desplazamientos, velocidades y duración de cada tramo no están disponibles en el extracto verificable: **SIN CONFIRMAR**. No se deduce una secuencia de cinemática solo por los nombres.

Efecto sobre el jugador, animaciones, sonidos y capas: **SIN CONFIRMAR**.

### Base

Nuevo; no hay base portada confirmada.

## 6. `gravitymod`

No es mecanismo visible. A1 #302 y A2 #466 asignan `gravitymod = 0`; §2 de la guía general no encuentra más referencias en los eventos. **SIN CONFIRMAR** su semántica o si afecta la gravedad del jugador. No traducirlo como gravedad nula: el único dato verificable es la asignación a cero en ambos actos.

## 7. Otros mecanismos nuevos de §4

Los láseres de peligro (`laser 3`, `laserleft`, `laserright`, `laser 2`) tienen conteos y eventos clave A1 #121/#128 y A2 #2362, pero sus reglas completas de activación, daño, movimiento, sonido y dibujo no se recuperan en los extractos disponibles: **SIN CONFIRMAR**. `PUp`/`PD` y `collapsebridge`, `d1`, `d2` también figuran como nuevos; §4 general solo da referencias parciales A1 #112–#113 y A2 #2729/#2732. No se inventan sus reglas aquí.

