class_name MarketChart
extends Control

var values: Array = []

func _ready() -> void:
	custom_minimum_size = Vector2(250, 168)
	resized.connect(queue_redraw)
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = "粮食指数历史收盘价；末点为当前报价。单位：点。"

func _draw() -> void:
	if values.is_empty():
		return
	var font = get_theme_default_font()
	var low = float(values.min()) / 100.0
	var high = float(values.max()) / 100.0
	var padding = maxf(0.3, (high - low) * 0.2)
	low -= padding
	high += padding
	var area = Rect2(2, 14, size.x - 76, size.y - 44)
	for i in range(3):
		var y = area.position.y + i * area.size.y / 2.0
		draw_line(Vector2(2, y), Vector2(area.end.x, y), UITheme.LINE, 1)
		draw_string(font, Vector2(area.end.x + 12, y + 5), "%.2f" % lerpf(high, low, i / 2.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.MUTED)
	var points = PackedVector2Array()
	for i in range(values.size()):
		points.append(Vector2(area.position.x + i * area.size.x / maxf(1, values.size() - 1), area.end.y - (float(values[i]) / 100.0 - low) / (high - low) * area.size.y))
	if points.size() > 1:
		var fill = PackedVector2Array([Vector2(points[0].x, area.end.y)])
		fill.append_array(points)
		fill.append(Vector2(points[-1].x, area.end.y))
		draw_colored_polygon(fill, Color(0.58, 0.78, 0.63, 0.10))
		draw_polyline(points, UITheme.GREEN, 2.5, true)
	for point in points:
		draw_circle(point, 3, UITheme.GOLD)
	draw_string(font, Vector2(2, size.y - 6), "历史收盘", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.MUTED)
	draw_string(font, Vector2(area.end.x - 54, size.y - 6), "当前", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.MUTED)
