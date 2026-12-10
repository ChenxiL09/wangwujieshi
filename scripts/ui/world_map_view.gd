class_name WorldMapView
extends Control

signal destination_selected(region: String)
signal campfire_selected(key: String)
var town: PixelTown
const NODES = {"market": Vector2(.53,.38), "civic": Vector2(.55,.12), "ranch": Vector2(.33,.43),
	"wild": Vector2(.15,.43), "meadow": Vector2(.15,.16), "snow": Vector2(.15,.02),
	"gobi": Vector2(.33,.16), "desert": Vector2(.34,.02), "harbor": Vector2(.60,.64),
	"wetland": Vector2(.84,.58), "coast": Vector2(.53,.86), "reef": Vector2(.72,.86), "abyss": Vector2(.88,.80), "star":Vector2(.88,.97)}
const LINKS = [["market","civic"],["market","ranch"],["ranch","wild"],["market","wild"],["wild","meadow"],
	["meadow","snow"],["meadow","gobi"],["gobi","desert"],["market","harbor"],["harbor","wetland"],
	["harbor","coast"],["coast","reef"],["reef","abyss"],["abyss","star"]]

func _ready() -> void:
	custom_minimum_size = Vector2(500, minf(330, get_viewport_rect().size.y - 400))
	resized.connect(_layout)
	for area in NODES:
		var id: String = area
		var button = Button.new()
		button.name = id
		button.text = "去" + DistrictPlan.NAMES.get(id, HabitatPlan.NAMES.get(id, {"market":"中心街","civic":"镇务街","harbor":"临川港区","coast":"浅湾","reef":"珊瑚海","abyss":"迷雾海","star":"沉星海渊"}.get(id, id)))
		button.add_theme_font_size_override("font_size", 12)
		button.add_theme_stylebox_override("normal", UITheme.box(Color("e3d0ab"), 6, 3))
		button.pressed.connect(func(): destination_selected.emit(id))
		add_child(button)
	for key in town.state.life.campfires:
		var target: String=key
		var button=Button.new()
		button.text="火"+str(int(key.get_slice(":",1))+1)
		button.set_meta("campfire",target)
		button.tooltip_text=HabitatPlan.NAMES[key.get_slice(":",0)]+("入口篝火" if key.get_slice(":",1)=="0" else "领主前庭篝火")
		button.add_theme_font_size_override("font_size",10)
		button.add_theme_stylebox_override("normal",UITheme.box(Color("c78b4c"),4,2))
		button.pressed.connect(func():campfire_selected.emit(target))
		add_child(button)
	_layout()

func _layout() -> void:
	for button in get_children():
		if button.has_meta("campfire"):
			var key: String=button.get_meta("campfire")
			button.position=_point(key.get_slice(":",0))+Vector2(-20+int(key.get_slice(":",1))*32,24)
			continue
		button.position = (NODES[button.name] * (size - Vector2(50, 40)) + Vector2(12, 16) - button.get_minimum_size() / 2).clamp(Vector2.ZERO, size - button.get_minimum_size())
	queue_redraw()

func _draw() -> void:
	draw_style_box(UITheme.box(Color("ead9ac"), 12, 0), Rect2(Vector2.ZERO, size))
	for edge in LINKS:
		var a = _point(edge[0])
		var b = _point(edge[1])
		var mid = a.lerp(b, .5) + Vector2(8, -5)
		draw_polyline(PackedVector2Array([a, mid, b]), Color("a58b58"), 2, true)
	for id in NODES:
		var p = _point(id) + Vector2(0, 20)
		var wild: bool = id in HabitatPlan.REGIONS
		if wild:
			var cleared = town.state.life.get("bosses", {}).get(id, {}).get("cleared", false)
			draw_string(ThemeDB.fallback_font, p - Vector2(18, 0), "金印 · 已讨伐" if cleared else "◆ 矿 · 鱼 · ★", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("8c4137") if not cleared else UITheme.GOLD)
		if id == town.region or (town.region == "sea" and id == town.state.life.route):
			draw_circle(_point(id) - Vector2(0, 16), 4, Color("b64236"))
		for key in town.state.life.get("campfires", {}):
			if key.begins_with(id + ":"): draw_circle(p + Vector2(29, 0), 3, Color("db8a3e"))

func _point(id: String) -> Vector2:
	return NODES[id] * (size - Vector2(50, 40)) + Vector2(12, 16)
