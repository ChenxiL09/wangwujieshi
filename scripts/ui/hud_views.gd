class_name HUDViews
extends RefCounted

class MiniMapView extends Control:
	var town: PixelTown

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if town == null or town.state.is_empty(): return
		var scale = (size - Vector2(8, 8)) / town.bounds()
		scale = Vector2.ONE * minf(scale.x, scale.y)
		var offset = (size - town.bounds() * scale) / 2
		draw_style_box(UITheme.box(UITheme.WOOD_DARK, 6, 0), Rect2(Vector2.ZERO, size))
		for y in range(3, int(size.y) - 3, 3):
			for x in range(3, int(size.x) - 3, 3):
				var p = Vector2(x, y)
				if town.walkable((p - offset) / scale): draw_rect(Rect2(p, Vector2(3, 3)), Color("69765a"))
		for site in town.places:
			var p: Vector2 = offset + site.door * scale
			draw_circle(p, 2, Color("75bb77") if site.has("region") else Color("b98e56"))
		for sign in WorldSignpost.signs(town.region): draw_circle(offset+sign.pos*scale,1.5,Color("be965e"))
		if town.region in HabitatPlan.REGIONS:
			for i in range(2): draw_circle(offset+HabitatPlan.CAMPFIRES[i]*scale,2.2,Color("e89b43") if town.state.life.campfires.has(town.region+":"+str(i)) else Color("8b6650"))
			if town.bosses != null and not town.bosses.data.get(town.region,{}).get("cleared",false):
				draw_circle(offset+HabitatPlan.BOSS_CENTER*scale,3,Color("db5846"))
		if town.guide_point != Vector2.INF:
			draw_arc(offset + town.guide_point * scale, 4 + sin(town.elapsed * 3), 0, TAU, 16, UITheme.INK, 1)
		var p = offset + town.player * scale
		var direction = town.facing
		draw_colored_polygon(PackedVector2Array([p + direction * 4, p - direction * 3 + direction.orthogonal() * 3, p - direction * 3 - direction.orthogonal() * 3]), Color("fff1b8"))

class FloatingToastQueue extends VBoxContainer:
	func push(message: String, error: bool = false, dwell: float = 2.4) -> void:
		while get_child_count() >= 2:
			var old = get_child(0)
			remove_child(old)
			old.queue_free()
		var panel = PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_theme_stylebox_override("panel", UITheme.box(UITheme.WOOD_DARK, 8, 8))
		add_child(panel)
		var row = HBoxContainer.new()
		panel.add_child(row)
		var icon = TextureRect.new()
		icon.texture = UITheme.icon("alert" if error else "crate")
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(20, 20)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
		var label = Label.new()
		label.text = message
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", Color("ffaaa0") if error else UITheme.INK)
		row.add_child(label)
		var tween = panel.create_tween()
		panel.modulate.a = 0
		tween.tween_property(panel, "modulate:a", 1.0, 0.16)
		tween.tween_interval(dwell)
		tween.tween_property(panel, "modulate:a", 0.0, 0.3)
		tween.tween_callback(panel.queue_free)

class WeaponSlotsView extends Control:
	var town: PixelTown
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
	func _process(_delta: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if town==null or town.combat==null:return
		var dye = bool(town.combat.data.get("lantern_dye",false))
		CreatureArt.weapon(self,Vector2(18,40),town.combat.data.main,.9,dye)
		draw_style_box(UITheme.box(UITheme.WOOD_DARK,3,0),Rect2(29,29,23,23))
		CreatureArt.weapon(self,Vector2(35,48),town.combat.data.off,.4,dye)
		draw_string(ThemeDB.fallback_font,Vector2(43,51),"Q",HORIZONTAL_ALIGNMENT_LEFT,-1,9,UITheme.INK)
