class_name AngelIslandDestructionActor
extends RefCounted
## Actor tipado de la cinemática The Destruction of Angel Island (A228).

const SOURCE_DEMO := 0
const SOURCE_COMPLETE := 1

var id: String = ""
var handle: int = 0
var source: int = SOURCE_DEMO
var x: float = 0.0
var y: float = 0.0
var image: int = 0
var order: int = 0
var blend: String = "normal"
var alpha: float = 1.0
var scale: float = 1.0
var visible: bool = true

var anim_index: int = 0
var anim_dir: int = 0
var anim_frame: int = 0
var anim_acc: float = 0.0
var anim_speed: float = 100.0
var loop_from: int = 0
var loops: bool = false
var anim_finished: bool = false

var alt_a: int = 0
var alt_b: int = 0
var alt_c: int = 0
var alt_z: int = 0

var vx: float = 0.0
var vy: float = 0.0
var speed: float = 0.0
var owner_id: String = ""

var is_cloud: bool = false
var cloud_speed: float = 0.0
var cloud_width: float = 640.0
var destroy_on_anim_end: bool = false


static func create(
	p_id: String,
	p_handle: int,
	p_source: int,
	p_x: float,
	p_y: float,
	p_order: int,
	p_blend: String = "normal",
	p_alpha: float = 1.0
) -> AngelIslandDestructionActor:
	var a := AngelIslandDestructionActor.new()
	a.id = p_id
	a.handle = p_handle
	a.source = p_source
	a.x = p_x
	a.y = p_y
	a.order = p_order
	a.blend = p_blend
	a.alpha = p_alpha
	return a
