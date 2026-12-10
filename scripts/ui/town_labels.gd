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
	if town.market_show: return
	if town.region == "sea" and town.sea != null:
		_draw_sea()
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
	if town.region == "home" and town.enabled and not town.furniture_edit:
		var hints: Array[String] = []
		if not town.state.life.warehouse.is_empty() or not town.state.life.combat.expedition_bag.is_empty(): hints.append("F 托运")
		if HomePlan.tier(town.state.life)>=2: hints.append("T 装潢")
		if not hints.is_empty(): _tag(Vector2(113,size.y-124),"  ·  ".join(hints),false)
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
	var current = town.bosses.current
	for enemy in town.combat.enemies():
		if current.get("active",false): break
		if town.player.distance_to(Vector2(enemy.x,enemy.y)) > 183 or enemy.hp <= 0: continue
		if enemy.get("behavior","") == "ambush" and not enemy.get("revealed",false): continue
		var p = project(Vector2(enemy.x,enemy.y-43*town.animal_scale(enemy))) - Vector2(0,17)
		if not get_viewport_rect().has_point(p): continue
		draw_rect(Rect2(p-Vector2(28,0),Vector2(56,5)),Color("40291c"))
		draw_rect(Rect2(p-Vector2(28,0),Vector2(56*enemy.hp/enemy.max_hp,5)),Color("bf4435"))
		draw_rect(Rect2(p-Vector2(28,-7),Vector2(56*clampf(enemy.posture/enemy.max_posture,0,1),3)),Color("deb85c"))
		_price(p - Vector2(0,8),enemy)
	_combat_hud()
	for e in town.damage_text:
		var color = Color("fb8b73") if e.kind in ["hurt","peril","devalue"] else (Color("e2ffbc") if e.kind in ["appraisal","execution"] else (Color("ffe093") if e.kind in ["critical","parry"] else Color.WHITE))
		var fs = 25 if e.kind in ["peril","execution","parry"] else 16
		_centered(project(e.p),e.text,fs,Color(color,minf(1,e.life*3)))
	if current.get("active",false):
		if current.state != "entrance" or float(current.timer) < .63:
			_boss_bar(current)
			_price(Vector2(size.x*.5,133),current)
		if current.stagger > 0:
			_centered(project(Vector2(current.x,current.y-128)),"贴近 · 左键切涨",16,Color("b2f6cc"))

func _combat_hud() -> void:
	var combat = town.combat
	var label = ""
	match combat.data.main:
		"katana": label = "刃心  " + "◆".repeat(combat.blade) + "◇".repeat(3-combat.blade) + ("  ·  长按纳刀" if combat.blade == 3 else "")
		"hammer": label = "蓄势  " + "◆".repeat(combat.hammer_level(combat.charge_time)) + "◇".repeat(3-combat.hammer_level(combat.charge_time)) + "  ·  松开震地"
		"bow": label = "长按拉弦  ·  合环松手"
		"daggers": label = "霜纹  ·  翻滚穿身或 R 引爆"
		"gun": label = "符匣  " + "◆".repeat(combat.magazine) + "◇".repeat(4-combat.magazine)
	var box = Rect2(size.x*.5-142,size.y-124,284,35)
	_plate(box,false,false,.94)
	if combat.reload_left > 0 and combat.data.main == "gun":
		label = "符匣换弹  ·  R"
		draw_rect(Rect2(box.position+Vector2(0,31),Vector2(box.size.x*(1-combat.reload_left/.8),4)),Color("d4a35d"))
		draw_rect(Rect2(box.position+Vector2(box.size.x*.525,31),Vector2(box.size.x*.275,4)),Color("b3dc8d"))
	_centered(box.get_center()+Vector2(0,6),label,15,Color("f8deb1"))
	var level = town.wildlife.heat_level()
	if town.state.life.heat > 0:
		_tag(Vector2(size.x-116,249),"宝气 %d/5  ·  +%d%%" % [level,roundi((WildernessSystem.HEAT_BONUS[level]-1)*100)],false)

func _price(p: Vector2, enemy: Dictionary) -> void:
	var grade = CombatSystem.grade(enemy)
	var color = Color(["b2ac91","c1ccab","a5e2bd","f8d688","f1adfb"][grade])
	var line = "%s  %s" % [CombatSystem.GRADES[grade],UITheme.money(town.combat.expected_value(enemy))]
	var width = font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
	var rect = Rect2(p-Vector2(width*.5+7,16),Vector2(width+14,20))
	draw_rect(rect,Color("192820e8"))
	draw_line(rect.position+Vector2(0,rect.size.y),rect.end,color,1)
	_centered(p,line,13,color)

func _boss_bar(b: Dictionary) -> void:
	var rect = Rect2(size.x*.28,91,size.x*.44,11)
	draw_rect(rect.grow(4),Color("1d2824"))
	draw_rect(rect.grow(3),Color("987a53"),false,1)
	draw_rect(rect,Color("462b25"))
	draw_rect(Rect2(rect.position,Vector2(rect.size.x*b.hp/b.max_hp,rect.size.y)),Color("c85a49"))
	if b.has("posture"):
		draw_rect(Rect2(rect.position+Vector2(0,15),Vector2(rect.size.x*clampf(b.posture/b.max_posture,0,1),4)),Color("dfb95e"))
	for x in [rect.position.x-4,rect.end.x+4]: draw_circle(Vector2(x,rect.get_center().y),3,Color("e1be79"))
	_centered(Vector2(size.x*.5,81),b.name+("  ·  二阶段" if b.phase==2 else ""),19,Color("fff0cb"))

func _draw_sea() -> void:
	var v = town.voyage
	var box = Rect2(14,14,293,104)
	_plate(box,false,true,.96)
	var ship = "船体 %d / %d   补给 %d%%" % [v.data.hull,v.hull_max(),v.data.stores]
	draw_string(font,box.position+Vector2(13,24),ship,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("fff1d6"))
	draw_rect(Rect2(box.position+Vector2(13,35),Vector2(265,4)),Color("213530"))
	draw_rect(Rect2(box.position+Vector2(13,35),Vector2(265*v.data.hull/maxf(1,v.hull_max()),4)),Color("96d9b8"))
	var cargo = "船舱 %d/%d  ·  %s" % [v.data.sea_hold.size(),v.salvage_capacity(),UITheme.money(v.cargo_value())]
	draw_string(font,box.position+Vector2(13,64),cargo,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("e0ebce"))
	draw_string(font,box.position+Vector2(13,88),"R 声呐 · C 查看货舱 · H 返港",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("b9e9cf"))
	for enemy in town.sea.data.enemies:
		if enemy.hp <= 0: continue
		if enemy.get("boss",false): _boss_bar(enemy)
		elif enemy.hp < enemy.max_hp:
			var p = project(Vector2(enemy.x,enemy.y-33))
			draw_rect(Rect2(p-Vector2(22,0),Vector2(44,3)),Color("412f26"))
			draw_rect(Rect2(p-Vector2(22,0),Vector2(44*enemy.hp/enemy.max_hp,3)),Color("f19679"))

func _centered(p: Vector2, text: String, fs: int, color: Color) -> void:
	var at = p-Vector2(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x*.5,0)
	draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,4,Color(.07,.10,.08,color.a))
	draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,color)
