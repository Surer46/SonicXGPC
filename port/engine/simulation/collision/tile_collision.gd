class_name TileCollision
extends Resource
## Colisión de UNA celda de 16x16 píxeles, al estilo Mega Drive / Sonic Physics Guide
## (SPG: Solid Tiles). Lo genera el importador del Ejecutor B a partir de las
## máscaras de píxeles de Fusion (docs/PLAN.md, sección 3.1).
##
## heights: 16 valores CON SIGNO (uno por COLUMNA, de izquierda a derecha).
##   h > 0: h píxeles sólidos contando DESDE ABAJO de la celda.
##   h < 0: |h| píxeles sólidos contando DESDE ARRIBA (techos, sólido colgante).
##   0 = columna vacía; 16 = columna llena. Rango -16..16.
##   Como en Sonic 2 (ColArrayVertical, bytes con signo; FindFloor).
##   Lo leen los sensores de suelo y techo (y los modos de 360°).
##
## widths: 16 valores CON SIGNO (uno por FILA, de arriba abajo).
##   w > 0: w píxeles sólidos contando DESDE LA DERECHA de la celda.
##   w < 0: |w| píxeles sólidos contando DESDE LA IZQUIERDA.
##   0 = fila vacía; 16 = fila llena. Rango -16..16 (Sonic 2: ColArrayHorizontal).
##   Lo leen los sensores de pared (push) y los modos de pared.
##
## angle: ángulo de la superficie en unidades Mega Drive (0..255, 256 = vuelta
##   completa). 0 = suelo plano. Como en la SPG, el ángulo hex crece en sentido
##   HORARIO: grados = (256 - angle) * 1.40625 (mod 360). Ej.: 0x40 (64) = 270° y
##   0xC0 (192) = 90° (paredes); 0x80 (128) = 180° (techo).
##   SOLO FLAGGED_ANGLE (255) marca una celda "sin ángulo": el jugador usa el
##   ángulo cardinal de su modo actual (SPG: "flagged tiles").
##   DESVIACIÓN CONSCIENTE de Sonic 2: allí cualquier ángulo IMPAR es marca
##   (Sonic_Angle: btst #0,d2), porque sus tablas solo tienen ángulos pares. Los
##   datos de Final Fall (importador B3) traen ángulos impares reales (654 celdas
##   en el acto 1, 595 en el acto 2), así que aquí un impar es un ángulo normal.
##   Decisión del orquestador (A3). Convención y tablas: engine/simulation/math/md_trig.gd.
##
## solidity: FULL (sólido por todos lados) o TOP_ONLY (plataforma: solo los
##   sensores de suelo la ven). Sonic 2: bits top_solid / lrb_solid del bloque
##   (FindFloor: btst d5,d4).
##
## widths_exact: true si los anchos reproducen la máscara sin aproximar. Solo
##   para depuración (el importador B3b aproxima algunas filas); la física no lo usa.
##
## Celdas con sólidos que no parten de un borde (huecos internos) no se pueden
## describir así: el importador las anota en docs/colision_revisar.md.

enum Solidity { FULL = 0, TOP_ONLY = 1 }

const SIZE := 16
const FLAGGED_ANGLE := 255

@export var heights: PackedInt32Array = PackedInt32Array()
@export var widths: PackedInt32Array = PackedInt32Array()
@export_range(0, 255) var angle: int = 0
@export var solidity: Solidity = Solidity.FULL
@export var widths_exact: bool = true


func _init() -> void:
	if heights.is_empty():
		heights.resize(SIZE)
	if widths.is_empty():
		widths.resize(SIZE)


## Altura con signo (-16..16) de la columna col (0..15).
func height_at(col: int) -> int:
	return heights[col]


## Ancho con signo (-16..16) de la fila row (0..15).
func width_at(row: int) -> int:
	return widths[row]


## true si la ven los sensores que no son de suelo (paredes, techo).
func is_solid_all_sides() -> bool:
	return solidity == Solidity.FULL


## true si los datos tienen el tamaño y rango correctos.
func is_valid() -> bool:
	if heights.size() != SIZE or widths.size() != SIZE:
		return false
	for i in SIZE:
		if absi(heights[i]) > SIZE or absi(widths[i]) > SIZE:
			return false
	return angle >= 0 and angle <= 255


## Celda totalmente sólida. Ángulo FLAGGED_ANGLE (255), como las celdas llenas
## que genera el importador B3 (act1: índice 1; act2: índice 0). En Sonic 2 los
## bloques llenos usan un ángulo impar (marca): el jugador toma el ángulo
## cardinal de su modo (Sonic_Angle: btst #0 -> redondeo al cuadrante; y
## Sonic_CheckFloor y vecinas: ángulo marcado -> 0 / 0x40 / 0x80 / 0xC0).
static func make_full() -> TileCollision:
	var t := TileCollision.new()
	for i in SIZE:
		t.heights[i] = SIZE
		t.widths[i] = SIZE
	t.angle = FLAGGED_ANGLE
	return t


## Celda con suelo plano de altura h (0..16) en todas las columnas.
static func make_flat(h: int) -> TileCollision:
	var t := TileCollision.new()
	for i in SIZE:
		t.heights[i] = h
		# Filas por debajo de la superficie están llenas; las de arriba, vacías.
		t.widths[i] = SIZE if i >= SIZE - h else 0
	t.angle = 0
	return t
