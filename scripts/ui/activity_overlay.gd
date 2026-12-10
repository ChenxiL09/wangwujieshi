class_name ActivityOverlay
extends Control
## Every activity settles once, including a fish that breaks free.

signal closed
var title = "野外活动"
var mode = "reel"
var action: Callable
var outcome: Callable
var elapsed = 0.0
var resolved = false
var result_text: Label
var bar: ProgressBar
var button: Button
var illustration: PixelArt
var specimen: Dictionary = {}
var marker: ColorRect
var target_zone: ColorRect
var instruction: Label
var heading: Label
var reel: Dictionary = {}
var reel_progress = 27.0
var tap_flash = 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade = ColorRect.new()
	shade.color = Color(0.08, 0.15, 0.13, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel = PanelContainer.new()
	panel.custom_minimum_size.x = 650
	panel.add_theme_stylebox_override("panel", UITheme.box(UITheme.INK, 0, 24))
	center.add_child(panel)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	heading = Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 28)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	illustration = PixelArt.new()
	illustration.activity = mode
	illustration.specimen = specimen if not specimen.is_empty() else {"shape": "fish", "color": "91bdbe"}
	illustration.custom_minimum_size = Vector2(500, 150)
	box.add_child(illustration)
	result_text = Label.new()
	result_text.custom_minimum_size.x = 600
	result_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_text.text = "鱼咬钩了！反复按空格，收线到 100% 就能把鱼拉上岸。" if mode == "reel" else ("指针靠近中点时出手，提升战利品的品质。" if mode == "hunt" else "屏住呼吸，等待结果……")
	result_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(result_text)
	bar = ProgressBar.new()
	bar.custom_minimum_size.y = 20
	bar.show_percentage = false
	bar.value = reel_progress if mode == "reel" else 0
	if mode != "reel": bar.add_theme_stylebox_override("fill", StyleBoxEmpty.new())
	box.add_child(bar)
	target_zone = ColorRect.new()
	target_zone.color = Color("c9ab59")
	target_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(target_zone)
	target_zone.visible = mode == "hunt"
	marker = ColorRect.new()
	marker.color = UITheme.PAPER
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.size = Vector2(3, 20)
	bar.add_child(marker)
	marker.visible = mode == "hunt"
	instruction = Label.new()
	instruction.text = "指针进入金色区域时出手" if mode == "hunt" else "Esc 可直接查看结果"
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(instruction)
	button = Button.new()
	button.text = {"reel": "空格 · 收线", "net": "收网！", "hunt": "瞄准出手！"}.get(mode, "揭晓结果")
	button.custom_minimum_size.y = 50
	button.pressed.connect(func():
		if resolved: closed.emit()
		elif mode == "reel": _tap_reel()
		else: resolve(1.0 - absf(bar.value - 50) / 50.0))
	box.add_child(button)
	if mode == "reel":
		button.focus_mode = Control.FOCUS_NONE
		_reel_status()

func _process(delta: float) -> void:
	if resolved: return
	elapsed += delta
	if mode == "reel":
		tap_flash = maxf(0.0, tap_flash - delta * 4.0)
		illustration.modulate = Color.WHITE.lerp(Color("9fdec8"), tap_flash * 0.36)
		reel_progress = maxf(0.0, reel_progress - reel.drain * delta)
		_reel_status()
		if reel_progress <= 0.0 or elapsed >= reel.deadline: resolve(0.0)
		return
	bar.value = 50 + sin(elapsed * 3.2) * 48
	target_zone.position = Vector2(bar.size.x * 0.44, 2)
	target_zone.size = Vector2(bar.size.x * 0.12, bar.size.y - 4)
	marker.position.x = bar.size.x * bar.value / 100 - 1
	illustration.modulate = Color.WHITE.lerp(Color("c6edc5"), 0.12 + 0.12 * sin(elapsed * 3))
	if elapsed > (8 if mode == "hunt" else 2): resolve(0.4)

func _input(event: InputEvent) -> void:
	if mode != "reel" or resolved or not (event is InputEventKey) or event.keycode != KEY_SPACE: return
	get_viewport().set_input_as_handled()
	if event.pressed and not event.echo: _tap_reel()

func _tap_reel() -> void:
	reel_progress = minf(100.0, reel_progress + reel.gain)
	tap_flash = 1.0
	_reel_status()
	if reel_progress >= 100.0: resolve(1.0)

func _reel_status() -> void:
	bar.value = reel_progress
	var pull = "鱼线快松了，快按空格！" if reel_progress < 15.0 else "松线或时间耗尽会跑鱼"
	instruction.text = "收线 %d%% · 剩余 %.1f 秒 · %s" % [roundi(reel_progress), maxf(0.0, reel.deadline - elapsed), pull]
	instruction.add_theme_color_override("font_color", UITheme.RED if reel_progress < 15.0 else UITheme.MUTED)

func resolve(skill: float = 0.4) -> void:
	if resolved: return
	resolved = true
	var err: String = action.call(skill)
	result_text.text = outcome.call() if err.is_empty() else err
	var escaped = mode == "reel" and skill < 1.0
	result_text.add_theme_color_override("font_color", UITheme.PAPER if err.is_empty() and not escaped else UITheme.RED)
	button.text = "收好，继续"
	button.focus_mode = Control.FOCUS_ALL
	bar.value = 0 if escaped else 100
	if mode == "reel":
		heading.text = "跑鱼了" if escaped else "鱼上岸了！"
		illustration.specimen = specimen
		illustration.escaped = escaped
		instruction.text = "停按后鱼会挣脱。更好的钓竿能更快收线。" if escaped else "已收入行囊，并记录到鱼类图鉴。"
		instruction.add_theme_color_override("font_color", UITheme.MUTED)
	illustration.modulate = Color.WHITE
	illustration.finished = true

