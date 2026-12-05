class_name TileCollision
extends Resource
## Colisión de UNA celda de 16x16 píxeles, al estilo Mega Drive / Sonic Physics Guide
## (SPG: Solid Tiles). Lo genera el importador del Ejecutor B a partir de las
## máscaras de píxeles de Fusion (docs/PLAN.md, sección 3.1).
##
## heights: 16 valores (uno por COLUMNA, de izquierda a derecha, índice 0..15).
##   Cada valor (0..16) es cuántos píxeles sólidos hay en esa columna contando
##   DESDE ABAJO de la celda. 0 = columna vacía, 16 = columna llena.
##   La superficie de la columna c está en la fila (16 - heights[c]) de la celda.
##   Lo leen los sensores de suelo (y de techo en modos de 360°).
##
## widths: 16 valores (uno por FILA, de arriba abajo, índice 0..15).
##   Cada valor (0..16) es cuántos píxeles sólidos hay en esa fila contando
##   DESDE LA DERECHA de la celda. 0 = fila vacía, 16 = fila llena.
##   Lo leen los sensores de pared (push) y los modos de pared.
##
## angle: ángulo de la superficie en unidades Mega Drive (0..255, 256 = vuelta
##   completa). 0 = suelo plano. Como en la SPG, el ángulo hex crece en sentido
##   HORARIO: grados = (256 - angle) * 1.40625 (mod 360). Ej.: 0x40 (64) = 270° y
##   0xC0 (192) = 90° (paredes); 0x80 (128) = 180° (techo).
##   FLAGGED_ANGLE (255) marca una celda "sin ángulo": el jugador usa el ángulo
##   cardinal de su modo actual (SPG: "flagged tiles"). En Sonic 2 cualquier
##   ángulo IMPAR es marca (Sonic_Angle: btst #0); los ángulos reales son pares.
##   Convención y tablas: engine/math/md_trig.gd.
##
## Celdas con sólidos que no parten de un borde (huecos internos) no se pueden
## describir así: el importador las anota en docs/colision_revisar.md.

const SIZE := 16
const FLAGGED_ANGLE := 255

@export var heights: PackedByteArray = PackedByteArray()
@export var widths: PackedByteArray = PackedByteArray()
@export_range(0, 255) var angle: int = 0


func _init() -> void:
	if heights.is_empty():
		heights.resize(SIZE)
	if widths.is_empty():
		widths.resize(SIZE)


## Altura (0..16) de la columna col (0..15).
func height_at(col: int) -> int:
	return heights[col]


## Ancho (0..16) de la fila row (0..15).
func width_at(row: int) -> int:
	return widths[row]


## true si los datos tienen el tamaño y rango correctos.
func is_valid() -> bool:
	if heights.size() != SIZE or widths.size() != SIZE:
		return false
	for i in SIZE:
		if heights[i] > SIZE or widths[i] > SIZE:
			return false
	return angle >= 0 and angle <= 255


## Celda totalmente sólida (ángulo 0, plano).
static func make_full() -> TileCollision:
	var t := TileCollision.new()
	for i in SIZE:
		t.heights[i] = SIZE
		t.widths[i] = SIZE
	t.angle = 0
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
