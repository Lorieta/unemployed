extends Control

## Thin compass furniture drawn on top of the minimap texture.

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	queue_redraw()

func _draw() -> void:
	if size.x < 12.0 or size.y < 12.0:
		return
	var gold := Color(0.9, 0.78, 0.5, 0.9)
	var dark := Color(0.03, 0.024, 0.018, 0.85)
	var center := size * 0.5

	draw_rect(Rect2(Vector2.ZERO, size), Color(0.84, 0.7, 0.4, 0.45), false, 1.0)
	draw_line(Vector2(center.x, 0.0), Vector2(center.x, 6.0), gold, 1.0)
	draw_line(Vector2(center.x, size.y), Vector2(center.x, size.y - 6.0), gold, 1.0)
	draw_line(Vector2(0.0, center.y), Vector2(6.0, center.y), gold, 1.0)
	draw_line(Vector2(size.x, center.y), Vector2(size.x - 6.0, center.y), gold, 1.0)

	# Intercardinal ticks and a faint rose ring give the tiny chart more of the
	# hand-drawn compass feel of the large map.
	var rose_radius := minf(size.x, size.y) * 0.32
	draw_arc(center, rose_radius, 0.0, TAU, 48, Color(0.88, 0.76, 0.48, 0.22), 1.0, true)
	for i in 4:
		var angle := PI * 0.25 + float(i) * PI * 0.5
		var inner := center + Vector2(cos(angle), sin(angle)) * (rose_radius - 4.0)
		var outer := center + Vector2(cos(angle), sin(angle)) * (rose_radius + 2.0)
		draw_line(inner, outer, Color(0.88, 0.76, 0.48, 0.5), 1.0)

	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(center.x - 14.0, 15.0), "N", HORIZONTAL_ALIGNMENT_CENTER, 28.0, 10, gold)

	draw_circle(center, 8.5, Color(0.02, 0.016, 0.012, 0.5))
	var arrow := PackedVector2Array([
		center + Vector2(0.0, -7.0),
		center + Vector2(5.0, 5.5),
		center + Vector2(0.0, 2.0),
		center + Vector2(-5.0, 5.5),
	])
	draw_colored_polygon(arrow, Color(0.97, 0.86, 0.58, 1.0))
	var outline := PackedVector2Array([
		arrow[0], arrow[1], arrow[2], arrow[3], arrow[0],
	])
	draw_polyline(outline, dark, 1.0, true)
