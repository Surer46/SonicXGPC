class_name MdTrig
extends RefCounted
## Trigonometría ENTERA al estilo Mega Drive (regla 8: determinismo). Prohibido
## usar sin()/cos()/atan2() de punto flotante en la física.
##
## ORIGEN DE LAS TABLAS
## - SINE: copia literal de las primeras 256 palabras (16 bits, big-endian, con
##   signo) de misc/sinewave.bin del desensamblado de Sonic 2
##   (github.com/sonicretro/s2disasm, etiqueta Sine_Data en s2.asm, usada por
##   CalcSine). El archivo trae 320 palabras: las últimas 64 repiten las primeras
##   para que cos(a) = Sine_Data[a + 64]; aquí se usa (a + 64) & 255.
##   Se leyó el binario en la web con od (sin clonar) y se pegó tal cual. NO se
##   genera con fórmula: casi todo es trunc(256 * sin), pero el original trae una
##   rareza que una fórmula no reproduciría: las entradas 147 y 237 valen -117 en
##   lugar de -115.
## - ANGLE_DATA: copia literal de los primeros 257 bytes de misc/angles.bin
##   (etiqueta Angle_Data, usada por CalcAngle). El byte 258 es relleno y no se usa.
##
## CONVENCIÓN DE ÁNGULOS (la misma de TileCollision)
## - 256 unidades = vuelta completa; 0 = suelo plano.
## - El ángulo hex crece en sentido HORARIO en pantalla (Y hacia abajo), como en
##   la SPG: grados SPG = (256 - angle) * 1.40625 (mod 360).
##   0x00 = 0° (plano), 0x20 = 315° ("\" baja a la derecha), 0x40 = 270° (pared
##   a la izquierda del jugador), 0x80 = 180° (techo), 0xC0 = 90° (pared a la
##   derecha), 0xE0 = 45° ("/" sube a la derecha), 0xF0 = 22.5°.
## - Con esta convención el original NO niega el seno:
##   xsp = (gsp * cos(a)) >> 8, ysp = (gsp * sin(a)) >> 8 (Obj01_Traction).
##   En 0xE0 sin = -181, así que avanzar a la derecha da ysp < 0 (sube).
## - SOLO 255 (TileCollision.FLAGGED_ANGLE) es marca: el código usa el ángulo
##   cardinal del modo actual. En Sonic 2 cualquier impar es marca (btst #0),
##   pero los datos de Final Fall tienen ángulos impares reales; aquí un impar
##   es un ángulo normal (desviación consciente, decisión del orquestador en A3).
##
## Los desplazamientos ">> 8" de GDScript sobre int con signo son aritméticos
## (piso), igual que asr.l del 68000.

const SINE := [
	0, 6, 12, 18, 25, 31, 37, 43, 49, 56, 62, 68, 74, 80, 86, 92, 97, 103, 109, 115, 120, 126,
	131, 136, 142, 147, 152, 157, 162, 167, 171, 176, 181, 185, 189, 193, 197, 201, 205, 209,
	212, 216, 219, 222, 225, 228, 231, 234, 236, 238, 241, 243, 244, 246, 248, 249, 251, 252,
	253, 254, 254, 255, 255, 255, 256, 255, 255, 255, 254, 254, 253, 252, 251, 249, 248, 246,
	244, 243, 241, 238, 236, 234, 231, 228, 225, 222, 219, 216, 212, 209, 205, 201, 197, 193,
	189, 185, 181, 176, 171, 167, 162, 157, 152, 147, 142, 136, 131, 126, 120, 115, 109, 103,
	97, 92, 86, 80, 74, 68, 62, 56, 49, 43, 37, 31, 25, 18, 12, 6, 0, -6, -12, -18, -25, -31,
	-37, -43, -49, -56, -62, -68, -74, -80, -86, -92, -97, -103, -109, -117, -120, -126, -131,
	-136, -142, -147, -152, -157, -162, -167, -171, -176, -181, -185, -189, -193, -197, -201,
	-205, -209, -212, -216, -219, -222, -225, -228, -231, -234, -236, -238, -241, -243, -244,
	-246, -248, -249, -251, -252, -253, -254, -254, -255, -255, -255, -256, -255, -255, -255,
	-254, -254, -253, -252, -251, -249, -248, -246, -244, -243, -241, -238, -236, -234, -231,
	-228, -225, -222, -219, -216, -212, -209, -205, -201, -197, -193, -189, -185, -181, -176,
	-171, -167, -162, -157, -152, -147, -142, -136, -131, -126, -120, -117, -109, -103, -97,
	-92, -86, -80, -74, -68, -62, -56, -49, -43, -37, -31, -25, -18, -12, -6
]

const ANGLE_DATA := [
	0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 4, 4, 4, 4, 4, 4, 5,
	5, 5, 5, 5, 5, 6, 6, 6, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7, 8, 8, 8, 8, 8, 8, 8, 9, 9, 9, 9, 9,
	9, 10, 10, 10, 10, 10, 10, 10, 11, 11, 11, 11, 11, 11, 11, 12, 12, 12, 12, 12, 12, 12, 13,
	13, 13, 13, 13, 13, 13, 14, 14, 14, 14, 14, 14, 14, 15, 15, 15, 15, 15, 15, 15, 16, 16, 16,
	16, 16, 16, 16, 17, 17, 17, 17, 17, 17, 17, 17, 18, 18, 18, 18, 18, 18, 18, 19, 19, 19, 19,
	19, 19, 19, 19, 20, 20, 20, 20, 20, 20, 20, 20, 21, 21, 21, 21, 21, 21, 21, 21, 21, 22, 22,
	22, 22, 22, 22, 22, 22, 23, 23, 23, 23, 23, 23, 23, 23, 23, 24, 24, 24, 24, 24, 24, 24, 24,
	24, 25, 25, 25, 25, 25, 25, 25, 25, 25, 25, 26, 26, 26, 26, 26, 26, 26, 26, 26, 27, 27, 27,
	27, 27, 27, 27, 27, 27, 27, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 29, 29, 29, 29, 29,
	29, 29, 29, 29, 29, 29, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 31, 31, 31, 31, 31, 31,
	31, 31, 31, 31, 31, 31, 32, 32, 32, 32, 32, 32, 32
]


## Seno de a (0..255, se enmascara con & 255). 256 = 1.0.
static func sin_md(a: int) -> int:
	return SINE[a & 255]


## Coseno de a (0..255, se enmascara con & 255). 256 = 1.0.
static func cos_md(a: int) -> int:
	return SINE[(a + 64) & 255]


## Ángulo (0..255) del vector (x, y), con Y hacia abajo. Port literal de
## CalcAngle (s2.asm): (0, 0) da 0x40; el octante sale de Angle_Data con una
## división entera sin signo de (menor << 8) / mayor.
static func calc_angle(x: int, y: int) -> int:
	if x == 0 and y == 0:
		return 0x40
	var ax := absi(x)
	var ay := absi(y)
	var a: int
	if ay < ax:
		a = ANGLE_DATA[(ay << 8) / ax]
	else:
		a = 0x40 - ANGLE_DATA[(ax << 8) / ay]
	if x < 0:
		a = 0x80 - a
	if y < 0:
		a = 0x100 - a
	return a & 255
