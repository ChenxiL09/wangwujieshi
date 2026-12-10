class_name PixelArt
extends Control
## Small game-native sprites share a palette with the town; no font glyph artwork.

var kind = "stone-0"
var clock = 0.0
var specimen: Dictionary = {}
var activity = ""
var finished = false
var escaped = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _process(delta: float) -> void:
	clock += delta
	if kind == "jade" or kind == "relic" or not specimen.is_empty() or not activity.is_empty():
		queue_redraw()

func _draw() -> void:
	if not activity.is_empty():
		_draw_activity()
		return
	if not specimen.is_empty():
		var fit = minf((size.x - 8) / 56, (size.y - 8) / 44)
		CreatureArt.draw(self, size / 2 + Vector2(0, 21 * fit), specimen, clock, fit)
		return
	var zoom = maxf(1, floorf(minf(size.x / 80, size.y / 64)))
	draw_set_transform((size - Vector2(80, 64) * zoom) / 2, 0, Vector2.ONE * zoom)
	if kind.begins_with("field"):
		var stage = int(kind.get_slice("-", 1))
		draw_rect(Rect2(4, 17, 72, 40), Color("553d32"))
		draw_rect(Rect2(5, 17, 70, 35), Color("9a6441"))
		for row in range(3):
			draw_rect(Rect2(7, 23 + row * 10, 66, 3), Color("70492f"))
			for col in range(6):
				if stage > 0:
					var p = Vector2(11 + col * 11, 26 + row * 10)
					var h = 3 + stage * 3
					draw_rect(Rect2(p - Vector2(0, h), Vector2(2, h)), Color("7f993d") if stage < 3 else Color("bb812e"))
					draw_rect(Rect2(p - Vector2(3, h), Vector2(7, 3)), Color("b2c45c") if stage < 3 else Color("f6d778"))
	elif kind == "relic":
		draw_arc(Vector2(33, 28), 18, 0, TAU, 24, Color("553d32"), 6, false)
		draw_circle(Vector2(33, 28), 17, Color("c79443"), false, 3, false)
		draw_circle(Vector2(33, 28), 13, Color("81b4ae"), true, -1, false)
		draw_rect(Rect2(26, 17, 6, 4), Color("e7f0ce"))
		draw_line(Vector2(47, 40), Vector2(63, 55), Color("b98540"), 4, false)
	elif kind == "wheat":
		draw_rect(Rect2(23, 28, 35, 28), Color("9b6a39"))
		draw_rect(Rect2(26, 28, 28, 24), Color("dbb66e"))
		for i in range(5):
			var x = 23 + i * 7
			draw_line(Vector2(x, 13), Vector2(40, 39), Color("af8435"), 2)
			draw_rect(Rect2(x - 3, 7 + i % 2 * 3, 7, 12), Color("ebcd6c"))
		draw_rect(Rect2(24, 32, 32, 4), Color("795531"))
	else:
		stone(self, Vector2(40, 33), kind == "jade", clock)

func _draw_activity() -> void:
	var center = size / 2
	var t = clock if not finished else 0.0
	var zoom = minf(size.x / 300, size.y / 92)
	draw_set_transform(center, 0, Vector2.ONE * zoom)
	var water = activity in ["reel", "net"]
	draw_rect(Rect2(-146, -42, 292, 84), Color("548d95") if water else Color("c5c39a"))
	for i in range(20):
		var p = Vector2(-139 + i * 31 % 275, -30 + i * 17 % 64)
		draw_rect(Rect2(p + Vector2(sin(t + i) * 3, 0), Vector2(7, 1)), Color(1, 0.98, 0.8, 0.3))
	if activity == "dice":
		for i in range(3):
			var p = Vector2(-63 + i * 48, -16 + sin(t * 15 + i) * 5)
			draw_rect(Rect2(p, Vector2(35, 35)), Color("b19269"))
			draw_rect(Rect2(p + Vector2(2, 2), Vector2(31, 29)), Color("f3e6bf"))
			var dots = int(t * 9 + i * 2) % 6 + 1
			if finished: dots = int(specimen.get("rolls", [1, 2, 3])[i])
			for dot in range(dots): draw_rect(Rect2(p + Vector2(8 + dot % 2 * 15, 8 + int(dot / 2) * 8), Vector2(3, 3)), Color("965847"))
	else:
		if water:
			draw_line(Vector2(-113, 35), Vector2(-47, -29), Color("8e6746"), 3)
			draw_line(Vector2(-47, -29), Vector2(10, 15 + sin(t * 3) * 5), Color("e6e2be"), 1)
			draw_arc(Vector2(10, 20), 14 + fmod(t * 12, 24), 0, TAU, 20, Color("b2d1bb"), 1)
		elif activity == "capture":
			var x = -102 + minf(t / 2, 1) * 100
			draw_rect(Rect2(x - 15, -25 - sin(minf(t / 2, 1) * PI) * 15, 30, 30), Color("c2a469"), false, 2)
			for i in range(4): draw_line(Vector2(x - 13 + i * 8, -25), Vector2(x - 13 + i * 8, 5), Color("8d7655"), 1)
		elif activity == "hunt":
			var aim = Vector2(sin(t * 3) * 60, -3)
			draw_arc(aim, 18, 0, TAU, 24, Color("f8e3ac"), 1)
			draw_line(aim - Vector2(24, 0), aim + Vector2(24, 0), Color("f8e3ac"), 1)
			draw_line(aim - Vector2(0, 24), aim + Vector2(0, 24), Color("f8e3ac"), 1)
		if finished and not escaped:
			for i in range(12):
				var p = Vector2(cos(i * TAU / 12), sin(i * TAU / 12)) * 38
				draw_rect(Rect2(p, Vector2(2, 4)), Color("fff0b3"))
	draw_set_transform(Vector2.ZERO)
	if activity != "dice":
		var shown = specimen
		if activity == "reel" and not finished:
			shown = specimen.duplicate()
			shown.merge({"unknown": true, "hidden": true}, true)
		CreatureArt.draw(self, center + Vector2(29, 30), shown, clock if not escaped else clock * 0.7, zoom * (1.5 if water else 1.15))

static func stone(canvas: CanvasItem, at: Vector2, jade: bool = false, time: float = 0) -> void:
	var outline = PackedVector2Array([Vector2(-26, -13), Vector2(-17, -24), Vector2(8, -26), Vector2(23, -16), Vector2(28, 8), Vector2(16, 22), Vector2(-18, 22), Vector2(-28, 9)])
	for i in range(outline.size()):
		outline[i] += at
	canvas.draw_rect(Rect2(at + Vector2(-24, 21), Vector2(48, 5)), Color(0.14, 0.13, 0.12, 0.2))
	canvas.draw_colored_polygon(outline, Color("244e40") if jade else Color("534d40"))
	canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-23, -12), at + Vector2(-15, -21), at + Vector2(6, -23), at + Vector2(21, -14), at + Vector2(15, 6), at + Vector2(-20, 6)]), Color("74c39c") if jade else Color("a89e7b"))
	canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-20, 6), at + Vector2(15, 6), at + Vector2(21, -14), at + Vector2(24, 7), at + Vector2(14, 18), at + Vector2(-15, 18)]), Color("3d8f76") if jade else Color("807d64"))
	canvas.draw_rect(Rect2(at + Vector2(-15, -16), Vector2(11, 4)), Color("c3eed0") if jade else Color("c1b899"))
	canvas.draw_rect(Rect2(at + Vector2(5, 4), Vector2(9, 3)), Color("98dcb0") if jade else Color("636c55"))
	if jade:
		var a = 0.4 + 0.4 * sin(time * 3)
		canvas.draw_rect(Rect2(at + Vector2(5, -17), Vector2(2, 9)), Color(1, 1, 0.85, a))
		canvas.draw_rect(Rect2(at + Vector2(2, -14), Vector2(8, 2)), Color(1, 1, 0.85, a))

static var people_textures: Array[Texture2D] = []

static func person(canvas: CanvasItem, at: Vector2, direction: Vector2, stride: float, resident: int = -1) -> void:
	if people_textures.is_empty():
		people_textures.assign([load("res://assets/world/traveler.png"), load("res://assets/world/villagers.png")])
	var protagonist = resident < 0
	var texture = people_textures[0 if protagonist else 1]
	var cell = texture.get_size() / Vector2(3, 4)
	var row = (1 if direction.x < 0 else 3) if absf(direction.x) > absf(direction.y) else (2 if direction.y < 0 else 0)
	var column = (0 if stride == 0 else 1 + int(stride / PI) % 2) if protagonist else resident
	var span = 52 if protagonist else 49
	var p = at.round()
	canvas.draw_set_transform(p - Vector2(0, 1), 0, Vector2(1, 0.3))
	canvas.draw_circle(Vector2.ZERO, 10, Color(0.15, 0.20, 0.16, 0.16), true, -1, false)
	canvas.draw_set_transform(Vector2.ZERO)
	var bob = 0 if protagonist or stride == 0 else roundi(sin(stride) * 0.6)
	var target = Rect2(p - Vector2(span / 2, span - 2 + bob), Vector2.ONE * span)
	canvas.draw_texture_rect_region(texture, target, Rect2(Vector2(column, row) * cell, cell))
