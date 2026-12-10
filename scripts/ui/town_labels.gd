class_name TownLabels
extends Control
## World anchors, screen-resolution text: labels never pass through the pixel viewport.

var town: PixelTown
var font: Font
var font_boost = 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	font = get_theme_default_font()

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if town == null or town.state.is_empty() or size.x < 50 or size.y < 215: return
	if town.bosses!=null and town.bosses.current.get("active",false):
		_draw_combat()
		return
	if town.show_names:
		var closest=town.active_places.filter(func(p):return not p.has("sign"))
		closest.sort_custom(func(a,b):return town.player.distance_squared_to(a.door)<town.player.distance_squared_to(b.door))
		for place in closest.slice(0,1):
			if place.has("sign"): continue
			if town.player.distance_to(place.door) > 68: continue
			var p = project(place.door - Vector2(0, 56))
			if Rect2(8, 90, size.x - 16, size.y - 160).has_point(p): _tag(p, place.title, true)
	for sign in WorldSignpost.signs(town.region):
		var distance = town.player.distance_to(sign.pos)
		if distance > 115: continue
		var lines: Array[String] = []
		for e in sign.entries.slice(0, 3):
			var d: Vector2 = e.dir
			var arrow = ("→" if d.x >= 0 else "←") if absf(d.x) > absf(d.y) else ("↓" if d.y >= 0 else "↑")
			lines.append(arrow + e.label + (" ★".repeat(e.stars) if e.stars > 0 else ""))
		var opacity = clampf((115 - distance) / 30, 0, 1)
		_tag(project(sign.pos - Vector2(0, 65)), "   ".join(lines), false, false, opacity)
	if town.region == "market":
		var p = project(TownPlan.CASINO_SIGN)
		if Rect2(8, 105, size.x - 16, size.y - 210).has_point(p):
			var title = "老实挣钱很枯燥吧"
			var width = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			draw_string(font, (p - Vector2(width / 2, -6)).round(), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("4d362b"))
	if town.bubble_time > 0: _tag(project(town.player - Vector2(0, 58)), town.bubble, false)
	_draw_combat()
	_draw_warnings()
	_draw_offscreen_pin()

func _draw_warnings() -> void:
	if town.region not in HabitatPlan.REGIONS or town.wildlife == null: return
	for animal in town.wildlife.residents(town.region):
		if town.animal_motion.get(animal.uid, {}).get("alert", -1.0) < 0.0: continue
		var p = project(Vector2(animal.x, animal.y - 43 * town.animal_scale(animal) - 9))
		draw_circle(p, 12, Color("543a2b"), true, -1.0, true)
		draw_circle(p, 10, Color("c4513c"), true, -1.0, true)
		draw_string(font, p + Vector2(-3.5, 6.5), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("fff3cd"))

func _draw_offscreen_pin() -> void:
	if town.guide_point == Vector2.INF: return
	var goal = project(town.guide_point)
	if Rect2(32, 115, size.x - 64, size.y - 280).has_point(goal): return
	var next = town.guide_path[mini(4, town.guide_path.size() - 1)] if not town.guide_path.is_empty() else town.guide_point
	var origin = project(town.player)
	var heading = origin.direction_to(project(next))
	if heading == Vector2.ZERO: heading = origin.direction_to(goal)
	var p = goal.clamp(Vector2(42, 248), size - Vector2(42, 202))
	draw_circle(p, 14, Color("48513e"), true, -1, true)
	var cross = heading.orthogonal()
	draw_colored_polygon(PackedVector2Array([p + heading * 10, p - heading * 5 + cross * 6, p - heading * 5 - cross * 6]), Color("ffe4a2"))
	if not town.guide_title.is_empty(): _tag(p + Vector2(0, 16), town.guide_title, false)

func project(point: Vector2) -> Vector2:
	return (town.get_global_transform_with_canvas() * point).round()

func _tag(at: Vector2, text: String, active: bool, harbor: bool = false, opacity: float = 1.0) -> void:
	var fs = (20 if active else 18) + font_boost
	var text_width = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var width = text_width + (52 if active else 24)
	var rect = Rect2(Vector2(clampf(at.x - width / 2, 12, size.x - width - 12), at.y).round(), Vector2(width, 36 if active else 31))
	_plate(rect, active, harbor, opacity)
	var start = rect.position + Vector2(12, 23)
	if active:
		var key = Rect2(rect.position + Vector2(5, 5), Vector2(26, 26))
		draw_rect(key, Color("597554"))
		draw_string(font, key.position + Vector2(7, 20), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("fff5dc"))
		start.x += 28
		start.y += 2
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Color("3c352a") if active else Color("fff1d6"), opacity))

func _plate(rect: Rect2, active: bool, harbor: bool, opacity: float = 1.0) -> void:
	draw_rect(Rect2(rect.position + Vector2(0, 3), rect.size), Color(0.08, 0.13, 0.12, 0.25 * opacity))
	draw_rect(rect.grow(1), Color(Color("bc995d") if active or harbor else Color("6e7760"), opacity))
	draw_rect(rect, Color(Color("ffebba") if active else (Color("285c60") if harbor else Color(0.16, 0.22, 0.19, 0.95)), opacity))

func _draw_combat() -> void:
	if town.combat == null or town.region not in HabitatPlan.REGIONS: return
	for enemy in town.combat.enemies():
		var p = project(Vector2(enemy.x,enemy.y-51))
		if not get_viewport_rect().has_point(p) or enemy.hp>=enemy.max_hp and enemy.posture<=0: continue
		draw_rect(Rect2(p-Vector2(28,0),Vector2(56,5)),Color("40291c"))
		draw_rect(Rect2(p-Vector2(28,0),Vector2(56*enemy.hp/enemy.max_hp,5)),Color("bf4435"))
		draw_rect(Rect2(p-Vector2(28,-7),Vector2(56*clampf(enemy.posture/enemy.max_posture,0,1),3)),Color("deb85c"))
	for e in town.damage_text:
		var color = Color("dc5142") if e.kind in ["hurt","peril","execution"] else (Color("ffe093") if e.kind in ["critical","parry"] else Color.WHITE)
		draw_string(font,project(e.p),e.text,HORIZONTAL_ALIGNMENT_LEFT,-1,26 if e.kind in ["peril","execution","parry"] else 18,Color(color,minf(1,e.life*3)))
	if town.bosses != null and town.bosses.current.get("active",false):
		var b = town.bosses.current
		var rect = Rect2(size.x*.27,90,size.x*.46,12)
		draw_rect(rect,Color("38281e"))
		draw_rect(Rect2(rect.position,Vector2(rect.size.x*b.hp/b.max_hp,12)),Color("ae4035"))
		draw_rect(Rect2(rect.position+Vector2(0,16),Vector2(rect.size.x*clampf(b.posture/b.max_posture,0,1),5)),Color("dfb95e"))
		draw_string(font,rect.position-Vector2(0,6),b.name+" · "+("狂暴" if b.phase==2 else "领主"),HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("f6dfae"))
