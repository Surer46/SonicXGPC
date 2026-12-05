class_name PhysicsConstants
extends RefCounted
## Única fuente de constantes de física (regla 7 de AGENTS.md).
##
## Todas las velocidades, aceleraciones y distancias de física van en SUBPÍXELES
## ENTEROS: 1 píxel = 256 subpíxeles (regla 8). Un valor de la Sonic Physics
## Guide (SPG) en px/frame se convierte multiplicando por 256; todos los valores
## clásicos dan enteros exactos, así que no hay redondeo.
##
## Referencias: SPG (info.sonicretro.org), páginas "Running", "Rolling",
## "Slope Physics", "Air State", "Underwater" y "Solid Tiles".
## Tabla de origen: docs/PLAN.md, sección 3.
##
## Ningún otro archivo debe contener números de física: se leen de aquí.

# --- Unidades -----------------------------------------------------------------

const SUBPIXELS_PER_PIXEL := 256
const SUBPIXEL_SHIFT := 8          # x_sub >> 8 == píxel (piso), 256 = 1 << 8
const TILE_SIZE := 16              # celda de colisión de 16x16 px (SPG: Solid Tiles)
const TILE_SHIFT := 4              # px >> 4 == celda
const TILE_MASK := 15              # px & 15 == columna/fila dentro de la celda

# --- Suelo (SPG: Running) -----------------------------------------------------

const ACCEL := 12                  # 0.046875 px/frame  (acceleration_speed)
const DECEL := 128                 # 0.5 px/frame       (deceleration_speed, al frenar)
const FRICTION := 12               # 0.046875 px/frame  (friction_speed, sin input)
const TOP_SPEED := 1536            # 6 px/frame         (top_speed)
const DECEL_QUIRK_SPEED := 128     # 0.5 px/frame       (SPG Running: al frenar y cruzar
                                   #  0, gsp pasa a -0.5 "deceleration quirk")

# --- Aire (SPG: Air State, Jumping) -------------------------------------------

const AIR_ACCEL := 24              # 0.09375 px/frame   (air_acceleration_speed)
const GRAVITY := 56                # 0.21875 px/frame   (gravity_force)
const JUMP_FORCE := 1664           # 6.5 px/frame       (Sonic y Tails). Decisión #1 pendiente.
const JUMP_FORCE_KNUCKLES := 1536  # 6 px/frame
const JUMP_RELEASE_CAP := 1024     # 4 px/frame         (ysp se limita a -4 al soltar salto)
const MAX_FALL_SPEED := 4096       # 16 px/frame        (top_y_speed)

# Resistencia del aire (SPG Air State): si -4 < ysp < 0, xsp -= (xsp div 0.125) / 256.
# En subpíxeles: xsp -= xsp div 32 (ver docs/PLAN.md, sección 3, sobre el truncado).
const AIR_DRAG_YSP_LIMIT := 1024   # 4 px/frame
const AIR_DRAG_DIVISOR := 32       # 0.125 px/frame

# --- Pendientes y rodar (SPG: Slope Physics, Rolling) -------------------------

const SLOPE_FACTOR_NORMAL := 32         # 0.125 px/frame
const SLOPE_FACTOR_ROLL_UP := 20        # 0.078125 px/frame
const SLOPE_FACTOR_ROLL_DOWN := 80      # 0.3125 px/frame
const ROLL_FRICTION := 6                # 0.0234375 px/frame
const ROLL_DECEL := 32                  # 0.125 px/frame

# --- Bajo el agua (Hydro Haven; SPG: Underwater) ------------------------------

const UW_ACCEL := 6                # 0.0234375 px/frame
const UW_DECEL := 64               # 0.25 px/frame
const UW_FRICTION := 6             # 0.0234375 px/frame
const UW_TOP_SPEED := 768          # 3 px/frame
const UW_GRAVITY := 16             # 0.0625 px/frame
const UW_JUMP_FORCE := 896         # 3.5 px/frame

# --- Tamaño del jugador (SPG: Characters / Solid Tiles; en PÍXELES) -----------

const SONIC_WIDTH_RADIUS := 9      # sensores A/B a x ± 9
const SONIC_HEIGHT_RADIUS := 19    # sensores A/B a y + 19 (de pie)

# --- Sensores de suelo (SPG: Solid Tiles, Ground sensors; en PÍXELES) ----------

## Si la distancia al suelo es menor que esto, el sensor está demasiado dentro
## del sólido y se ignora (no se reajusta la posición).
const GROUND_SNAP_MIN_DISTANCE := -14
## Distancia máxima hacia abajo a la que el jugador se "pega" al suelo:
## min(|xsp en px| + GROUND_SNAP_SPEED_MARGIN, GROUND_SNAP_MAX_DISTANCE) (Sonic 2).
const GROUND_SNAP_SPEED_MARGIN := 4
const GROUND_SNAP_MAX_DISTANCE := 14

# --- Modo Sonic & Tails (Fase 3b; aún no se usa) ------------------------------

const TAILS_AI_DELAY_FRAMES := 16  # retraso fijo de la IA de Tails (estilo Sonic 3)
