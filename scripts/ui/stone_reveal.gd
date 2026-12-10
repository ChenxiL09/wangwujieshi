class_name StoneReveal
extends Control

signal collected
signal sold_to_guest
signal sound(cue: String)
var item: Dictionary
var invested = 0
var sale = 0
var rush_offer = 0
var less_motion = false
var elapsed = 0.0
var revealed = false
var art: CutCanvas
var status: Label
var result_box: VBoxContainer
var skip_button: Button
var last_beat = -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade = ColorRect.new()
	shade.color = Color(0.08, 0.09, 0.12, 0.91)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var frame = PanelContainer.new()
	frame.custom_minimum_size.x = 730
	frame.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL, 0, 24, UITheme.LINE))
	center.add_child(frame)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	frame.add_child(column)
	var title = Label.new()
	title.text = "老周的解石台"
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	art = CutCanvas.new()
	art.custom_minimum_size = Vector2(660, 250)
	art.less_motion = less_motion
	art.rich = sale > invested
	column.add_child(art)
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 22)
	column.add_child(status)
	result_box = VBoxContainer.new()
	result_box.add_theme_constant_override("separation", 10)
	column.add_child(result_box)
	var quality = Label.new()
	quality.text = item.result
	quality.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_box.add_child(quality)
	var price = Label.new()
	price.text = "当前报价 %s    /    累计投入 %s" % [UITheme.money(sale), UITheme.money(invested)]
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_box.add_child(price)
	var profit = Label.new()
	profit.text = "按当前报价出售，净收益 %s" % UITheme.money(sale - invested, true)
	profit.add_theme_color_override("font_color", UITheme.GREEN if sale >= invested else UITheme.RED)
	profit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_box.add_child(profit)
	var collect = Button.new()
	collect.text = "收进仓库"
	collect.custom_minimum_size.y = 48
	collect.pressed.connect(func(): collected.emit())
	var actions = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	result_box.add_child(actions)
	actions.add_child(collect)
	if rush_offer > 0:
		var sell = Button.new()
		sell.text = "急客买断 · "+UITheme.money(rush_offer)
		sell.pressed.connect(func():sold_to_guest.emit())
		actions.add_child(sell)
	result_box.visible = false
	skip_button = Button.new()
	skip_button.text = "跳过动画 · Esc"
	skip_button.custom_minimum_size.y = 40
	skip_button.pressed.connect(skip)
	column.add_child(skip_button)
	if less_motion:
		skip()

func _process(delta: float) -> void:
	elapsed += delta
	art.time = elapsed
	art.queue_redraw()
	if revealed:
		return
	status.text = "固定原石 · 准备落刀" if elapsed < 0.65 else ("切割中 · 石屑飞溅" if elapsed < 2.15 else "切面分开 · 透光观察")
	var beat = int((elapsed - 0.65) / 0.45)
	if elapsed >= 0.65 and elapsed < 2.15 and beat != last_beat:
		last_beat = beat
		sound.emit("cut")
	if elapsed >= 3.4:
		_show_result()

func skip() -> void:
	elapsed = maxf(elapsed, 3.4)
	art.time = elapsed
	_show_result()

func _show_result() -> void:
	if revealed:
		return
	revealed = true
	status.text = "出玉了！看看这块石头的成色。" if sale > invested else "切面已揭晓 · 每块石头都有自己的答案。"
	if rush_offer > 0: status.text = "出绿了 · "+("帝王绿！" if item.hidden.quality >= 5 and item.hidden.color >= 5 else "冰种好料！")
	result_box.visible = true
	skip_button.visible = false
	result_box.get_child(result_box.get_child_count() - 1).get_child(0).grab_focus()
	sound.emit("reveal")

class CutCanvas extends Control:
	var time = 0.0
	var less_motion = false
	var rich = false
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("263b3a"))
		var zoom = floorf(minf(size.x / 240, size.y / 110))
		draw_set_transform((size - Vector2(240, 110) * zoom) / 2, 0, Vector2.ONE * zoom)
		for i in range(9):
			draw_rect(Rect2(i * 28, 5, 2, 71), Color("304640"))
			draw_rect(Rect2(i * 28 + 5, 15 + i % 3 * 6, 12, 1), Color("354c44"))
		draw_rect(Rect2(0, 75, 240, 2), Color("416052"))
		for x in [30, 210]:
			draw_rect(Rect2(x - 2, 0, 3, 19), Color("766144"))
			draw_rect(Rect2(x - 6, 18, 12, 12), Color("bd8d46"))
			draw_rect(Rect2(x - 4, 20, 8, 8), Color("f0cb7d"))
			draw_circle(Vector2(x, 25), 14, Color(0.94, 0.73, 0.33, 0.05), true, -1, false)
		# Workbench and rails remain still while only the stone vibrates.
		draw_rect(Rect2(17, 85, 206, 7), Color("8a674a"))
		draw_rect(Rect2(25, 92, 8, 18), Color("534638"))
		draw_rect(Rect2(207, 92, 8, 18), Color("534638"))
		draw_rect(Rect2(17, 83, 206, 3), Color("c09968"))
		for x in [24, 62, 176, 211]:
			draw_rect(Rect2(x, 86, 10, 1), Color("aa8156"))
		var split = clampf((time - 2.1) / 0.6, 0, 1)
		var shake = Vector2.ZERO if less_motion or time < 0.65 or time > 2.15 else Vector2(roundi(sin(time * 63)), roundi(cos(time * 51)))
		var center = Vector2(120, 60) + shake
		if time < 2.3:
			PixelArt.stone(self, center, false)
			if time > 0.6:
				draw_line(center + Vector2(-2, -23), center + Vector2(1, minf(19, (time - 0.6) * 28 - 23)), Color("d0d8bc"), 2)
		else:
			for side in [-1, 1]:
				var x = 120 + side * (22 + 16 * split)
				draw_rect(Rect2(x - 9, 53, 15, 23), Color("76765e"))
				draw_rect(Rect2(x - 7, 51, 11, 3), Color("a99d79"))
			var glow = Color("f7d778") if rich else Color("84d4b0")
			if not less_motion:
				for ring in range(5, 0, -1):
					draw_circle(center, 23 + ring * 4, Color(glow, 0.025), true, -1, false)
				for i in range(12):
					var a = i * TAU / 12 + time * 0.12
					var reach = 35 + split * 20
					var c = Color(glow, 0.13)
					draw_colored_polygon(PackedVector2Array([center, center + Vector2.from_angle(a - 0.07) * reach, center + Vector2.from_angle(a + 0.07) * reach]), c)
			PixelArt.stone(self, center + Vector2(0, -sin(time * 2) * (0 if less_motion else 2)), true, time)
		if time < 2.2:
			var blade_y = minf(48, 4 + time * 45)
			draw_rect(Rect2(116, 0, 7, blade_y), Color("738e93"))
			draw_circle(Vector2(120, blade_y), 15, Color("c3d2cd"), true, -1, false)
			draw_circle(Vector2(120, blade_y), 11, Color("71898a"), true, -1, false)
			for i in range(10):
				var a = i * TAU / 10 + time * (1 if less_motion else 15)
				draw_rect(Rect2((Vector2(120, blade_y) + Vector2.from_angle(a) * 14).round(), Vector2(3, 3)), Color("e3ded0"))
			if time > 0.65 and not less_motion:
				for i in range(23):
					var age = fmod(time * 3 + i * 0.17, 1)
					var side = -1 if i % 2 else 1
					var p = Vector2(120 + side * age * (18 + i * 2), 55 - sin(age * PI) * (8 + i) + age * 20)
					draw_rect(Rect2(p.round(), Vector2(2, 2)), Color("efd793") if i % 3 else Color("a99975"))
		elif not less_motion:
			for i in range(8):
				var a = i * TAU / 8 + time * 0.15
				var p = center + Vector2.from_angle(a) * (30 + i % 3 * 6)
				var alpha = 0.3 + 0.3 * sin(time * 2 + i)
				draw_rect(Rect2(p.round(), Vector2(2, 4)), Color(1, 0.95, 0.74, alpha))
