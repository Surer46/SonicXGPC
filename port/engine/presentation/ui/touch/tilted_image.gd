class_name TiltedImage
extends Node2D
## Imagen dibujada en un cuadrilátero con perspectiva y marco de acero y oro (A211).
##
## El shader hace la homografía inversa por píxel (filtro nearest), así que no
## hay costura en diagonal. Sin textura se ve un fondo liso. Solo dibujo.

const SHADER_CODE := """
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D image : filter_nearest, repeat_disable;
uniform mat3 to_uv;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 h = to_uv * vec3(local, 1.0);
	vec2 uv = h.xy / h.z;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		discard;
	}
	COLOR = vec4(texture(image, uv).rgb, 1.0);
}
"""

const FLAT_COLOR := Color("101830")
const GLOW_COLOR := Color(248.0 / 255.0, 176.0 / 255.0, 16.0 / 255.0, 14.0 / 255.0)
const GLOW_FROM := 10
const SHADOW_OFFSET := Vector2(2, 3)
## Bordes del marco, de fuera adentro: {ancho desde la imagen, color}.
const FRAME := [
	[5, Color("080810")], [4, Color("90a0c8")], [3, Color("606890")],
	[2, Color("404060")], [1, Color("f8d030")],
]

var _texture: Texture2D = null
var _quad := PackedVector2Array()
var _surface: _Surface = null


class _Surface extends Node2D:
	var points := PackedVector2Array()

	func _draw() -> void:
		if points.size() == 4:
			draw_colored_polygon(points, Color.WHITE)


func _init() -> void:
	var shader := Shader.new()
	shader.code = SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_surface = _Surface.new()
	_surface.name = "Surface"
	_surface.material = mat
	_surface.visible = false
	add_child(_surface)


func set_texture(value: Texture2D) -> void:
	_texture = value
	(_surface.material as ShaderMaterial).set_shader_parameter("image", value)
	_refresh()


func texture() -> Texture2D:
	return _texture


## Esquinas: arriba izquierda, arriba derecha, abajo derecha, abajo izquierda.
func set_quad(value: PackedVector2Array) -> void:
	_quad = value
	_refresh()


func quad() -> PackedVector2Array:
	return _quad


func bounds() -> Rect2:
	if _quad.is_empty():
		return Rect2()
	var out := Rect2(_quad[0], Vector2.ZERO)
	for point in _quad:
		out = out.expand(point)
	return out


## Matriz que lleva un punto del cuadrilátero a coordenadas 0..1 de la imagen
## (homogéneas: hay que dividir por z).
static func inverse_homography(q: PackedVector2Array) -> Basis:
	var d1 := q[1] - q[2]
	var d2 := q[3] - q[2]
	var sum := q[0] - q[1] + q[2] - q[3]
	var det := d1.cross(d2)
	var g := sum.cross(d2) / det
	var h := d1.cross(sum) / det
	var x := Vector3(q[1].x - q[0].x + g * q[1].x, q[1].y - q[0].y + g * q[1].y, g)
	var y := Vector3(q[3].x - q[0].x + h * q[3].x, q[3].y - q[0].y + h * q[3].y, h)
	return Basis(x, y, Vector3(q[0].x, q[0].y, 1.0)).inverse()


static func uv_at(q: PackedVector2Array, point: Vector2) -> Vector2:
	var out := inverse_homography(q) * Vector3(point.x, point.y, 1.0)
	return Vector2(out.x, out.y) / out.z


func _refresh() -> void:
	queue_redraw()
	if _quad.size() != 4:
		return
	_surface.visible = _texture != null
	_surface.points = _quad
	if _texture != null:
		(_surface.material as ShaderMaterial).set_shader_parameter("to_uv", inverse_homography(_quad))
	_surface.queue_redraw()


func _grown(amount: float, offset := Vector2.ZERO) -> PackedVector2Array:
	var center := (_quad[0] + _quad[1] + _quad[2] + _quad[3]) / 4.0
	var out := PackedVector2Array()
	for point in _quad:
		out.append(point + (point - center).sign() * amount + offset)
	return out


func _draw() -> void:
	if _quad.size() != 4:
		return
	var outer: int = FRAME[0][0]
	for n in range(GLOW_FROM, outer - 1, -1):
		draw_colored_polygon(_grown(n), GLOW_COLOR)
	draw_colored_polygon(_grown(outer, SHADOW_OFFSET), Color.BLACK)
	for border: Array in FRAME:
		draw_colored_polygon(_grown(border[0]), border[1])
	if _texture == null:
		draw_colored_polygon(_quad, FLAT_COLOR)
