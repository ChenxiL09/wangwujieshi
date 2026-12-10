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
		button.text = DistrictPlan.NAMES.get(id, HabitatPlan.NAMES.get(id, {"market":"临川","civic":"镇务街","harbor":"港区","coast":"浅湾","reef":"珊瑚","abyss":"迷雾海","star":"沉星海渊"}.get(id, id)))
		button.add_theme_font_size_override("font_size", 12)
		var locked = _locked(id)
		button.add_theme_stylebox_override("normal", UITheme.box(Color("c4bba5") if locked else Color("e8d4a4"), 5, 3))
		button.tooltip_text = town.combat.life.lock_reason(id) if locked else _location_note(id)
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
	draw_style_box(UITheme.box(Color("e8d8ad"), 12, 0), Rect2(Vector2.ZERO, size))
	_ink_landscape()
	for edge in LINKS:
		var a = _point(edge[0])
		var b = _point(edge[1])
		var mid = a.lerp(b, .5) + Vector2(8, -5)
		if _locked(edge[0]) or _locked(edge[1]):
			draw_dashed_line(a,b,Color("9b927d"),1.25,5.0,true,true)
		else:
			var restored = town.state.life.revival_bundles.get("forest" if edge[0] in ["market","ranch","wild"] else "voyage", {}).get("complete",false)
			draw_polyline(PackedVector2Array([a, mid, b]), Color("cb9745") if restored else Color("876a40"), 2.0,true)
	for id in NODES:
		var p = _point(id) + Vector2(0, 20)
		var wild: bool = id in HabitatPlan.REGIONS
		if wild:
			var cleared = town.state.life.get("bosses", {}).get(id, {}).get("cleared", false)
			if cleared: draw_circle(p-Vector2(18,0),3,Color("b58a42"))
		if id == town.region or (town.region == "sea" and id == town.state.life.route):
			draw_circle(_point(id) - Vector2(0, 16), 4, Color("b64236"))
		for key in town.state.life.get("campfires", {}):
			if key.begins_with(id + ":"): draw_circle(p + Vector2(29, 0), 3, Color("db8a3e"))

func _point(id: String) -> Vector2:
	return NODES[id] * (size - Vector2(50, 40)) + Vector2(12, 16)

func _locked(id: String) -> bool:
	if id == "star": return not town.state.life.revival_bundles.get("voyage",{}).get("complete",false)
	if id in SeaPlan.ROUTES: return town.voyage.level() < LifeCatalog.find("routes",id).level
	return (id in HabitatPlan.REGIONS or id in ["harbor","ranch","civic"]) and not town.combat.life.is_unlocked(id)

func _location_note(id: String) -> String:
	if id in HabitatPlan.REGIONS:
		var done = town.state.life.bosses.get(id,{}).get("cleared",false)
		return "%s · %s\n%s · %s" % [HabitatPlan.NAMES[id],town.state.today_weather,BossSystem.STAGES[id],"金印已得" if done else "领主未破"]
	if id in SeaPlan.ROUTES:
		return SeaBossSystem.NAMES[id] + "\n" + ("海王印记已得" if town.voyage.data.sea_marks.has(id) else "海王未破")
	return "点击标记目的地"

func _ink_landscape() -> void:
	for i in range(27):
		var p = Vector2(.06+i*.016,.14+sin(i*.9)*.13) * size
		var h = 7.0+i%5*3
		draw_colored_polygon(PackedVector2Array([p-Vector2(15,0),p-Vector2(3,h),p+Vector2(4,-h*.51),p+Vector2(12,0)]),Color("74775c29"))
		draw_line(p-Vector2(15,0),p-Vector2(3,h),Color("766e516a"),1,true)
	var river = PackedVector2Array()
	for i in range(22):
		var t = i/21.0
		river.append(Vector2(.53+sin(t*TAU*1.15)*.093, t*.97+.013)*size)
	draw_polyline(river,Color("79a6a17b"),8,true)
	draw_polyline(river,Color("b5d4be88"),2,true)
	for i in range(4):
		draw_set_transform(size*Vector2(.86,.90),0,Vector2(1.52,.59))
		draw_arc(Vector2.ZERO,75+i*20,PI*.82,PI*1.83,39,Color("6d9f9b50"),2,true)
	draw_set_transform(Vector2.ZERO)
	for i in range(36):
		var p = Vector2(fposmod(i*.193,.94)+.03,.59+fposmod(i*.371,.4))*size
		draw_line(p,p+Vector2(8,0),Color("6b8c8165"),.8,true)
