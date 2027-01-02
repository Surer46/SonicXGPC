class_name ActSelectSections
extends RefCounted
## Secciones de Act Select, solo en depuración (A618): zonas normales, fases
## especiales y fases de bonus. Aquí está qué hay en cada una y cómo se lanza una
## fase suelta; lo usan la pantalla y sus dos vistas.

enum Section {
	NORMAL,
	SPECIAL,
	BONUS,
}

## Rótulo de cada sección en dos renglones: en uno no cabe en su casilla.
const LABELS: Array[Array] = [
	["NORMAL", "ZONES"],
	["SPECIAL", "STAGES"],
	["BONUS", "STAGES"],
]
const STAGE_NAMES := {Section.SPECIAL: "SPECIAL STAGE", Section.BONUS: "BONUS STAGE"}
const ACT_NAME := "STAGE %d"


static func enabled() -> bool:
	return GameProgress.is_debug_build()


## Las fases de una sección con la forma de ActCatalog.visible_zones(): una "zona"
## por fase, con un solo acto, y su esmeralda de imagen. "figura" avisa a las
## vistas de que la miniatura es un dibujo suelto y no una foto que llena el hueco.
static func stage_zones(section: Section) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var scene := SpecialStageConstants.SCENE_PATH
	var count := SpecialStageConstants.STAGE_COUNT
	if section == Section.BONUS:
		scene = BonusTrip.STAGE_SCENE
		count = BonusSelect.SLOT_COUNT
	for i in count:
		out.append({
			"id": "%s_%d" % [(LABELS[section][0] as String).to_lower(), i + 1],
			"nombre": STAGE_NAMES[section],
			"miniatura": SpecialStageConstants.EMERALD_CHAOS_SMALL_PATHS[i],
			"figura": true,
			"en_desarrollo": false,
			"jugable": true,
			"bloqueada": false,
			"actos": [{
				"nombre": ACT_NAME % (i + 1),
				"escena": scene,
				"estado": ActCatalog.ActState.LISTO,
				"en_desarrollo": false,
				"jugable": true,
				"bloqueado": false,
			}],
		})
	return out


## Deja pedida la fase 'number' (desde 1): al abrirse su escena la monta con ese
## personaje, sin partida, y al salir vuelve a return_scene.
static func request_stage(section: Section, number: int, character_id: String,
		return_scene: String) -> void:
	var code := CharacterCatalog.code_of(character_id)
	if section == Section.SPECIAL:
		EmeraldTrip.request_stage(number, code, return_scene)
	elif section == Section.BONUS:
		BonusTrip.request_stage(number, code, return_scene)


## Los dos renglones del rótulo de una sección, como hijos de parent.
static func add_label(parent: Node, section: Section) -> Array[UiText]:
	var out: Array[UiText] = []
	for line: String in LABELS[section]:
		var text_node := UiText.new()
		text_node.name = "Line%d" % out.size()
		text_node.text = line
		text_node.align = UiText.Align.CENTER
		parent.add_child(text_node)
		out.append(text_node)
	return out


## Centra los dos renglones en una caja de 'size' cuya esquina es 'at'.
static func place_label(label: Array[UiText], at: Vector2, size: Vector2) -> void:
	var line_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var top := at.y + floorf((size.y - line_h * label.size()) * 0.5)
	for i in label.size():
		label[i].position = Vector2(at.x + floorf(size.x * 0.5), top + i * line_h)
