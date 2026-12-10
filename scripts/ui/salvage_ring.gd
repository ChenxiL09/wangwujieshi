class_name SalvageRing
extends Control

signal landed(perfect: bool)
signal abandoned

const LENGTH = 3.0
const START = -PI / 2
const GOLD = Vector2(.34, .51)
var gold = GOLD
var elapsed = 0.0
var finished = false
var font: Font

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	font = get_theme_default_font()

func _process(delta: float) -> void:
	if finished: return
	elapsed = minf(LENGTH,elapsed+delta)
	queue_redraw()
	if elapsed >= LENGTH: _hook(false)

func _input(event: InputEvent) -> void:
	if finished: return
	var viewport = get_viewport()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			finished = true
			abandoned.emit()
		elif event.keycode in [KEY_SPACE,KEY_ENTER]: _hook(_timed())
		else: return
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT: _hook(_timed())
	else: return
	viewport.set_input_as_handled()

func _timed() -> bool:
	return elapsed/LENGTH >= gold.x and elapsed/LENGTH <= gold.y

func _hook(perfect: bool) -> void:
	if finished: return
	finished = true
	landed.emit(perfect)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("071c2178"))
	var at = size*.5
	var frame = Rect2(at-Vector2(204,177),Vector2(408,354))
	draw_rect(frame.grow(4),Color("093239"))
	draw_rect(frame,Color("1a3938"))
	draw_rect(frame.grow(-4),Color("a98b60"),false,1.8)
	draw_circle(at,100,Color("142826"))
	draw_arc(at,104,0,TAU,84,Color("5d8982"),3,true)
	draw_arc(at,90,START+gold.x*TAU,START+gold.y*TAU,28,Color("f5ce80"),11,true)
	for i in range(24):
		var d = Vector2.from_angle(i * TAU / 24.0 + START)
		draw_line(at+d*100,at+d*(91 if i%3==0 else 96),Color("a8c2a6"),1.3,true)
	var needle = Vector2.from_angle(START+(elapsed/LENGTH)*TAU)
	draw_line(at+needle*25,at+needle*109,Color("a9f4db"),3,true)
	draw_circle(at+needle*88,5,Color("d7fff0"))
	draw_circle(at,8,Color("aed7b9"))
	_center_text(at-Vector2(0,130),"机械抓钩",26,Color("f8e2ae"))
	_center_text(at+Vector2(0,137),"指针进入金区时按空格或点击",17,Color("c4d7c3"))

func _center_text(at: Vector2, line: String, size_pt: int, color: Color) -> void:
	var width = font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size_pt).x
	draw_string(font,at-Vector2(width*.5,0),line,HORIZONTAL_ALIGNMENT_LEFT,-1,size_pt,color)
