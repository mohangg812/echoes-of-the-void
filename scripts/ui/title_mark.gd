extends Control

const FONT = preload("res://assets/GolosText.ttf")
const INK := Color("061225")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(525, 305)


func _draw() -> void:
	draw_set_transform_matrix(Transform2D(Vector2(1, -.05), Vector2(-.15, 1), Vector2(24, 62)))
	_line("ТЕНЕВОЙ", Vector2(0, 93), 94, Color("65ffe1"))
	_line("ВОР", Vector2(1, 219), 159, Color("ffb64d"))
	for i in 3:
		var x := 377. + 33. * i
		draw_line(Vector2(x, 212), Vector2(x + 29, 118), Color("ff6267"), 18, true)


func _line(text: String, at: Vector2, pixels: int, tint: Color) -> void:
	draw_string_outline(
		FONT, at + Vector2(0, 8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 17, INK
	)
	draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 5, tint)
	draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, tint)
