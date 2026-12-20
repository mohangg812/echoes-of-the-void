extends Control

var level := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(184, 44)


func reset() -> void:
	level = 0
	queue_redraw()


func alert(reward: int) -> void:
	level = mini(5, level + (2 if reward >= 3800 else 1))
	queue_redraw()


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("0d1226dd")
	box.set_corner_radius_all(8)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	for j in 5:
		var pts := PackedVector2Array()
		for k in 10:
			var a: float = k * PI / 5. - PI / 2.
			pts.append(
				Vector2(28 + j * 32, 22) + Vector2(cos(a), sin(a)) * (13. if k % 2 == 0 else 6.1)
			)
		draw_colored_polygon(
			pts,
			(Color("ff715d") if level > 3 else Color("ffc761")) if j < level else Color("424968")
		)
