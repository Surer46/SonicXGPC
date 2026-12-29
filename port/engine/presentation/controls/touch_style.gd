class_name TouchStyle
extends RefCounted
## Estilos de los controles táctiles (A506): qué imagen usa cada pieza en cada
## uno. La geometría (sitio, medida y zona de toque) es de TouchLayout y es la
## misma en todos. Añadir un estilo es añadir una entrada a STYLES.

const DEFAULT := "xg"

const STICK_FILES := [
	"palanca_base.png", "palanca_perilla.png", "palanca_flecha_arriba.png",
	"palanca_flecha_abajo.png", "palanca_flecha_izquierda.png", "palanca_flecha_derecha.png",
]
const BUTTON_FILES := [
	"salto.png", "salto_pulsado.png", "super.png", "super_pulsado.png", "cambio.png",
	"cambio_pulsado.png", "cambio_bola_tails.png", "cambio_bola_tails_pulsado.png",
	"vacio.png", "vacio_pulsado.png",
]
const PAUSE_FILE := "pausa.png"

## La pausa de Better Touch Controls viene ampliada 4 veces (64x65, con una fila
## suelta arriba): 16x16 lógicos centrados en el sitio de la nuestra (14x15). El
## desplazamiento, en px de la imagen, evita muestrear en el borde de un bloque.
const BTC_PAUSE_SCALE := 0.25
const BTC_PAUSE_OFFSET := Vector2(-4.0, -3.5)

## label: texto de la opción. dir: carpeta bajo TEXTURE_DIR y HD_DIR; files: las
## piezas que toma de ella (las demás son las de fábrica). hd: se dibuja en alta
## definición. diagonals: la diagonal de la palanca es una pieza propia.
## compose_stick: la luz se compone sobre la base en memoria sin superponer piezas.
## opaque_pause: la pausa no sigue OPACITY.
## fixed_pause: la pausa mantiene siempre el tamaño de BUTTON SIZE 100.
const STYLES := {
	"xg": {
		"label": "XG PLUS", "dir": "", "files": [], "hd": true, "diagonals": false,
		"compose_stick": false, "opaque_pause": false, "fixed_pause": false,
		"pause_scale": 1.0, "pause_offset": Vector2.ZERO,
	},
	"sonic_cd": {
		"label": "SONIC CD", "dir": "estilos/sonic_cd/",
		"files": [STICK_FILES, BUTTON_FILES, [PAUSE_FILE]], "hd": false, "diagonals": false,
		"compose_stick": true, "opaque_pause": true, "fixed_pause": true,
		"pause_scale": 1.0, "pause_offset": Vector2(-1.0, 0.0),
	},
	"sonic_12": {
		"label": "SONIC 1 AND 2", "dir": "estilos/sonic_12/",
		"files": [STICK_FILES, BUTTON_FILES, [PAUSE_FILE]], "hd": true, "diagonals": true,
		"compose_stick": false, "opaque_pause": true, "fixed_pause": true,
		"pause_scale": BTC_PAUSE_SCALE, "pause_offset": BTC_PAUSE_OFFSET,
	},
}

## Dirección de la palanca -> su nombre en los archivos de las diagonales.
const DIR_NAMES := {"up": "arriba", "down": "abajo", "left": "izquierda", "right": "derecha"}


static func sanitize(id: String) -> String:
	return id if STYLES.has(id) else DEFAULT


static func data(id: String) -> Dictionary:
	return STYLES[sanitize(id)]


## Imagen del estilo para la pieza cuya imagen de fábrica es base_path.
static func path(id: String, base_path: String) -> String:
	var file := base_path.get_file()
	for group: Array in data(id)["files"]:
		if group.has(file):
			return TouchLayout.TEXTURE_DIR + str(data(id)["dir"]) + file
	return base_path


static func diagonal_path(id: String, vertical: String, horizontal: String) -> String:
	return TouchLayout.TEXTURE_DIR + str(data(id)["dir"]) + "palanca_diagonal_%s_%s.png" % [
		DIR_NAMES[vertical], DIR_NAMES[horizontal],
	]


## Lo que TouchLayout.hd_piece, solo si el estilo se dibuja en alta definición.
static func hd_piece(id: String, sprite: Sprite2D) -> Dictionary:
	var style := data(id)
	if not bool(style["hd"]):
		return {}
	if str(style["dir"]) != "":
		TouchLayout.load_hd_dir(str(style["dir"]))
	return TouchLayout.hd_piece(sprite)
