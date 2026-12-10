class_name ShopWorkbench
extends Control

signal examined(zone: int)
var specimen: Dictionary = {}
var marks: Dictionary = {}
var light_mode = false
var cursor = Vector2.INF
var held = false
var caption = ""

func _ready() -> void:
	custom_minimum_size = Vector2(0,190)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	mouse_exited.connect(func(): cursor = Vector2.INF; held = false; queue_redraw())

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		cursor = event.position
		if held: _brush()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		held = event.pressed
		cursor = event.position
		if held: _brush()
		accept_event()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_SPACE:
		if not light_mode:
			examined.emit(0 if not marks.has("0") else 1)
			accept_event()
	queue_redraw()

func _brush() -> void:
	if light_mode: return
	if Rect2(Vector2(size.x*.5-104,18),Vector2(208,143)).has_point(cursor):
		var zone = 0 if cursor.y < 96 else 1
		if not marks.has(str(zone)): examined.emit(zone)

func _draw() -> void:
	var middle = size*.5
	draw_rect(Rect2(Vector2.ZERO,size),Color("263b35"))
	draw_rect(Rect2(Vector2(4,4),size-Vector2(8,8)),Color("b29461"),false,1.4)
	draw_circle(middle,72,Color("3a4d3b"))
	if light_mode: _stone(middle)
	else:
		CreatureArt.draw(self,middle+Vector2(0,67),specimen,0,2.55)
		for zone in range(2):
			var box = Rect2(middle+Vector2(-77,-71+zone*72),Vector2(154,69))
			if not marks.has(str(zone)):
				draw_rect(box,Color("847962da"))
				for i in range(43):
					var p = box.position+Vector2((i*37)%147,(i*13)%64)
					draw_rect(Rect2(p,Vector2(1+i%5,2)),Color("b2a58384"))
			else: draw_rect(box,Color("ddbe7740"),false,1)
	if cursor != Vector2.INF:
		draw_circle(cursor,16 if light_mode else 11,Color("ffd889"),false,1.6,true)
		if not light_mode: draw_line(cursor+Vector2(9,9),cursor+Vector2(22,24),Color("d5ae72"),3,true)
	if not caption.is_empty():
		var font = get_theme_default_font()
		var width = font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		draw_string(font,Vector2((size.x-width)*.5,size.y-12),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("f3d9a0"))

func _stone(at: Vector2) -> void:
	var polygon = PackedVector2Array([at+Vector2(-64,37),at+Vector2(-80,-12),at+Vector2(-52,-51),at+Vector2(19,-65),at+Vector2(68,-48),at+Vector2(82,20),at+Vector2(59,44)])
	draw_colored_polygon(polygon,Color("777864"))
	draw_polyline(polygon,Color("a29c77"),3,true)
	for i in range(31):
		var p = at+Vector2(posmod(i*29,128)-64,posmod(i*17,87)-41)
		if Geometry2D.is_point_in_polygon(p,polygon): draw_line(p,p+Vector2(4+i%8,-4),Color("a69d7866"),1.4)
	if cursor == Vector2.INF or not Geometry2D.is_point_in_polygon(cursor,polygon): return
	var hidden: Dictionary = specimen.get("hidden",{})
	var tone = Color("a2d78c").lerp(Color("4ef0a7"),float(hidden.get("color",1))/5)
	for i in range(3):
		draw_circle(cursor,12+7*i,Color(tone,.28-i*.066+float(hidden.get("clarity",1))*.027),true,-1,true)
	for i in range(int(hidden.get("cracks",0))):
		var p = cursor + Vector2((i-1)*10,-15)
		draw_polyline(PackedVector2Array([p,p+Vector2(-3,8),p+Vector2(5,12),p+Vector2(4,23)]),Color("27372fbc"),1.2,true)
