extends ColorRect

const Track = preload("res://scripts/track.gd")
const SPACING := 620.0
const LIGHT_LIMIT := 16
var lights := PackedVector4Array()
var used := 0
var effect := ShaderMaterial.new()

func _init() -> void:
	effect.shader = preload("res://scripts/night.gdshader")
	material = effect
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	lights.resize(LIGHT_LIMIT)
	hide()

func source(point: Vector2, beam: float, half_length: float) -> void:
	if used >= LIGHT_LIMIT:
		return
	var local := point - position
	lights[used] = Vector4(local.x, local.y, beam, half_length)
	used += 1

func begin(canvas: Node2D, bounds: Rect2, base: float) -> void:
	position = bounds.position
	size = bounds.size
	used = 0
	for index in range(floori((base - bounds.end.y - 115) / SPACING), ceili((base - bounds.position.y + 115) / SPACING) + 1):
		var world := index * SPACING + 290.0
		var side := 1.0 if index % 2 == 0 else -1.0
		var post := Vector2(Track.center(world, Track.NIGHT) + side * 119.0, base - world)
		var lamp := post - Vector2(side * 29, 0)
		canvas.draw_rect(Rect2(post - Vector2(5, 6), Vector2(10, 12)), Color("#596376"))
		canvas.draw_line(post, lamp, Color("#131c32"), 6)
		canvas.draw_line(post, lamp, Color("#95a5c1"), 2)
		canvas.draw_rect(Rect2(lamp - Vector2(6, 4), Vector2(12, 8)), Color("#ffeac4"))
		source(lamp, 0, 0)

func apply_lights() -> void:
	effect.set_shader_parameter("size_px", size)
	effect.set_shader_parameter("count", used)
	effect.set_shader_parameter("lights", lights)
