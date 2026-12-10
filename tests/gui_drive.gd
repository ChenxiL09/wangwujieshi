extends Node
## End-to-end native input checks. Saves are isolated from the player's directory.
var ui: MainUI
var passed = 0
var failed = 0
var take_shots = false

func _ready() -> void:
	Engine.max_fps = 60
	get_window().size = Vector2i(1280, 800)
	take_shots = "--shots" in OS.get_cmdline_user_args()
	ui = load("res://scenes/main.tscn").instantiate()
	add_child(ui)
	await _frames()
	ui.game.save = SaveManager.new("user://tests/life-ui-saves/pixel")
	ui.new_game(20261113)
	ui.game.life.set_free_mode(true)
	ui.game.state.cash=1200000
	ui.audio.enabled = false
	await _frames()
	if "--demo" in OS.get_cmdline_user_args():
		await _demo()
		get_tree().quit()
		return
	_check(not ui.shop_open and ui.town.enabled, "开局进入可操控小镇")
	_check(ui.game.save.directory == "user://tests/life-ui-saves/pixel", "重开保持测试存档隔离")
	_check(ui.town.background != null, "镇景美术已加载")
	await _shot("pixel-town")
	var original = ui.town.player
	Input.action_press("town_right")
	await get_tree().create_timer(0.2).timeout
	Input.action_release("town_right")
	_check(ui.town.player.x > original.x + 5, "方向键输入实际移动人物")
	_check(ui.game.state.ap == 4, "走动不消耗行动")
	_walk_to(Vector2(380, 210))
	_walk_to(Vector2(380, 175))
	for i in range(50):
		ui.town.move_player(Vector2.UP, 0.05)
	_check(ui.town.player.y >= 160, "建筑边界阻挡人物")
	_check(not ui.town.walkable(Vector2(690, 350)), "水面不可穿越")
	_check(not ui.town.walkable(Vector2(372, 250)), "水井碰撞")
	await _enter(1)
	_check(ui.shop_open and ui.current_page == 1, "走到原石铺按 E 开店")
	var stopped = ui.town.player
	ui.town.move_player(Vector2.RIGHT, 0.05)
	_check(ui.town.player == stopped, "商铺打开时人物停下")
	await _shot("pixel-jade-shop")
	await _click("购买")
	_check(ui.jade_view == 1 and ui.game.state.inventory.size() == 1, "鼠标买石后进入处理页")
	await _click("切割揭晓")
	_check(ui.modal is StoneReveal, "进入动态解石台")
	_check(not ui.modal.revealed, "动画前不提前显示结果")
	var ap = ui.game.state.ap
	ui._cut_stone(0)
	_check(ui.game.state.ap == ap, "重复点击不重复扣行动")
	await get_tree().create_timer(1.1).timeout
	await _shot("pixel-cutting")
	await get_tree().create_timer(2.5).timeout
	_check(ui.modal.revealed, "切割动画自动完成")
	await _shot("pixel-jade-reveal")
	await _click("收进仓库")
	_check(not is_instance_valid(ui.modal), "结果确认后回到商铺")
	await _click("逛摊选料")
	await _click("购买")
	await _click("切割揭晓")
	await _key(KEY_ESCAPE)
	_check(ui.modal.revealed, "Esc 跳过动画但保留揭晓结果")
	_check(ui.game.state.ap == 0, "两次买入和切割只消耗四次行动")
	await _click("收进仓库")
	await _key(KEY_ESCAPE)
	_check(ui.town.enabled and not ui.shop_open, "Esc 走出商铺")
	await _click("地图 M")
	var before_guide = ui.town.player
	await _click("西郊农庄")
	_check(ui.town.player == before_guide and ui.town.guide_page == 3, "地图只指路，不瞬移人物")
	await _next_day()
	await _enter(3)
	await _click("种小麦")
	_check(ui.game.state.farm.plots[0].crop == "wheat", "农场播种成功")
	await _key(KEY_ESCAPE)
	await _shot("pixel-farm-planted")
	await _enter(2)
	await _click("买入人鱼之眼")
	await _click("研究用途")
	await _click("装备到观察槽")
	_check(ui.game.synergy.equipped("relic_mermaid_eye"), "古玩交互仍可完整游玩")
	await _shot("pixel-antique")
	await _key(KEY_ESCAPE)
	await _enter(4)
	var spins = _nodes_of(ui.content, "SpinBox")
	spins[0].value = 2
	await _frames()
	var cost = roundi(ui.game.futures.index_price() * ui.game.state.cfg.futures.multiplier * 2 * ui.game.state.cfg.futures.margin_rate)
	_check(_text_has(ui.content, "保证金   " + UITheme.money(cost)), "交易预览跟随手数")
	await _shot("pixel-exchange")
	await _click("确认开仓")
	await _click("取消")
	_check(ui.game.state.futures.positions.is_empty(), "取消开仓不扣资金")
	await _click("确认开仓")
	await _click("确认开仓")
	_check(ui.game.state.futures.positions.size() == 1, "开仓确认正常")
	_check(not _find_button("平仓").disabled, "零行动点仍可平仓")
	await _click("补保证金")
	await _click("平仓")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _click("保存进度")
	_check(ui.game.has_save(), "保存到独立测试目录")
	var save_position = ui.town.player
	await _key(KEY_ESCAPE)
	await _click("读取存档")
	await _click("确认读档")
	_check(ui.town.player.distance_to(save_position) < 0.1, "读档恢复人物位置")
	while not ui.game.state.farm.plots[0].mature and ui.game.state.day < 7:
		await _next_day()
	await _shot("pixel-farm-grown")
	await _enter(3)
	await _click("收获小麦")
	await _click("出售小麦")
	_check(ui.game.state.inventory.filter(func(i): return i.kind == "wheat").is_empty(), "收获出售闭环")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _shot("pixel-settings-before")
	await _click("动效：")
	await _shot("pixel-settings-after")
	_check(ui.less_motion and ui.town.less_motion, "轻柔动效开关同步到小镇")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _click("音效：")
	_check(ui.audio.enabled, "音效开关生效")
	ui.audio.enabled = false
	await _key(KEY_ESCAPE)
	get_window().size = Vector2i(960, 640)
	ui._toggle_font()
	await _frames()
	await _shot("pixel-small-town")
	for page in range(6):
		ui._navigate(page)
		await _frames()
		_check(ui.content.get_combined_minimum_size().x <= ui.content_scroll.size.x + 2, "小窗口大字无内容溢出：" + str(page))
	await _shot("pixel-small-shop")
	_check(ui.hud.get_global_rect().end.x <= ui.get_viewport_rect().size.x, "小窗口状态栏保持可见")
	print("像素小镇验证：%d 通过，%d 失败" % [passed, failed])
	get_tree().quit(1 if failed else 0)

func _walk_to(target: Vector2) -> void:
	ui.town.guide(0, target)
	ui.town._update_route(1.0)
	var route: Array = Array(ui.town.guide_path)
	if not route.is_empty(): route.append(target)
	for point in route:
		for step in range(20):
			if ui.town.player.distance_to(point) < 1.6: break
			ui.town.move_player((point - ui.town.player).normalized(), 0.02)

func _enter(page: int) -> void:
	var area = "ranch" if page == 3 else "market"
	if ui.town.region != area:
		await _take_path(area)
	var place: Dictionary = ui.town.places.filter(func(p): return p.page == page and not p.get("local", false) and not p.has("region"))[0]
	_walk_to(place.door)
	_check(ui.town.player.distance_to(place.door) < 6, "可步行到达：" + place.title)
	await _key(KEY_E)

func _take_path(destination: String) -> void:
	var gate = ui.town.places.filter(func(place): return place.get("region", "") == destination)
	_check(not gate.is_empty(), "路口可见 " + destination)
	if gate.is_empty(): return
	_walk_to(gate[0].door)
	await _key(KEY_E)
	_check(ui.town.region == destination, "沿路步行转场 " + destination)

func _next_day() -> void:
	if ui.shop_open:
		await _key(KEY_ESCAPE)
	await _click("结束今天")
	if is_instance_valid(ui.modal):
		await _click("确认休息")
	await _key(KEY_ESCAPE)
	await _click("进入次日")
	await get_tree().create_timer(1.2).timeout

func _key(code: Key) -> void:
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	get_viewport().push_input(event, true)
	await _frames()
	while ui.presentation.crossing: await get_tree().process_frame
	event = event.duplicate()
	event.pressed = false
	get_viewport().push_input(event, true)
	await _frames()

func _frames() -> void:
	for i in range(6):
		await get_tree().process_frame

func _check(ok: bool, title: String) -> void:
	if ok:
		passed += 1
		print("PASS " + title)
	else:
		failed += 1
		push_error("FAIL " + title)

func _find_button(text: String) -> Button:
	var scope: Node = ui.modal if is_instance_valid(ui.modal) else ui
	for node in _nodes_of(scope, "Button"):
		if node.text.contains(text):
			return node
	return null

func _click(text: String, selected: Button = null) -> void:
	var button = selected if selected != null else _find_button(text)
	_check(button != null and not button.disabled, "可点击：" + text)
	if button != null and not button.disabled:
		var activated = {"value": false}
		button.pressed.connect(func(): activated.value = true, CONNECT_ONE_SHOT)
		if ui.content.is_ancestor_of(button):
			ui.content_scroll.ensure_control_visible(button)
		await _frames()
		var motion = InputEventMouseMotion.new()
		motion.position = button.get_global_rect().get_center()
		motion.global_position = motion.position
		get_viewport().push_input(motion, true)
		await _frames()
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = true
		# Host cursor events must not split the synthetic press/release pair.
		get_viewport().push_input(event, true)
		event = event.duplicate()
		event.pressed = false
		get_viewport().push_input(event, true)
		await _frames()
		if not activated.value:
			_check(false, "鼠标未触发按钮：%s，位置 %s，悬停 %s，窗口焦点 %s" % [text, event.position, get_viewport().gui_get_hovered_control(), get_window().has_focus()])
	await _frames()
	while ui.presentation.crossing: await get_tree().process_frame

func _demo() -> void:
	ui.audio.enabled = true
	await get_tree().create_timer(1.0).timeout
	for target in [Vector2(307, 166), TownPlan.PLACES[0].door]:
		await _demo_walk(target)
	await get_tree().create_timer(0.4).timeout
	print("演示到店：", ui.town.player, " nearest=", ui.town.nearest)
	await _key(KEY_E)
	await get_tree().create_timer(0.5).timeout
	await _click("购买")
	await get_tree().create_timer(0.5).timeout
	await _click("切割揭晓")
	await get_tree().create_timer(5.0).timeout
	await _click("收进仓库")
	await get_tree().create_timer(0.5).timeout
	await _key(KEY_ESCAPE)
	await get_tree().create_timer(1.0).timeout

func _demo_walk(target: Vector2) -> void:
	for i in range(300):
		var difference = target - ui.town.player
		if difference.length() < 3:
			break
		Input.action_press("town_right" if difference.x > 2 else "town_left" if difference.x < -2 else "town_down" if difference.y > 0 else "town_up")
		await get_tree().physics_frame
		for key in ["town_right", "town_left", "town_down", "town_up"]:
			Input.action_release(key)

func _nodes_of(root: Node, kind: String) -> Array:
	var nodes = []
	if root.is_class(kind):
		nodes.append(root)
	for child in root.get_children():
		nodes.append_array(_nodes_of(child, kind))
	return nodes

func _text_has(root: Node, text: String) -> bool:
	for label in _nodes_of(root, "Label"):
		if label.text.contains(text):
			return true
	return false

func _shot(filename: String) -> void:
	if not take_shots or DisplayServer.get_name() == "headless":
		return
	await _frames()
	# macOS may stop presenting occluded windows; still render this verification frame.
	RenderingServer.force_draw(false)
	var path = "res://shots/%s.png" % filename
	var result = get_viewport().get_texture().get_image().save_png(path)
	_check(result == OK, "截图：" + filename)
