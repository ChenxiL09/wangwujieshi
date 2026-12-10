class_name MainUI
extends Control

const PAGE_HOME = 0
const PAGE_JADE = 1
const PAGE_ANTIQUE = 2
const PAGE_FARM = 3
const PAGE_FUTURES = 4
const PAGE_DAILY = 5
const PAGES = [
	["万物行", "shop", "我的行囊", "货物、资产与今日市闻，都收在这里。"],
	["原石街", "stone", "原石铺 · 老周", "老周：先看皮壳与色带。挑中了，就拿到解石台上试试。"],
	["古玩摊", "relic", "古玩斋 · 林掌柜", "林掌柜：有些旧物的妙处，得研究之后才知道。"],
	["农庄", "wheat", "西郊农庄", "开垦荒地，用合适的土壤培育从各地带回的种子。"],
	["交易所", "chart", "粮食商会 · 苏闻", "苏闻：消息要看，仓位也要留余地。先核对资金，再下单。"],
	["生活手账", "book", "今天的生活与账本", "回看钱花在哪里、货去了哪里，以及今天过得怎么样。"],
	["杂货铺", "crate", "百货杂铺", "补给带齐，把旅途中的收获换成生活费。"],
	["饭店", "wheat", "春来饭店", "先吃一顿热饭，再去想远方。"],
	["医院", "plus", "杏林医院", "身体不舒服就歇一歇，我们来帮你。"],
	["租屋", "shop", "租屋事务所", "从一间小屋开始，在临川安一个家。"],
	["家", "leaf", "我在临川的家", "照看小家伙，养养鱼，把喜欢的东西留下。"],
	["铁匠", "cut", "星火铁匠铺", "好工具陪你走更远，完美材料值得好好打磨。"],
	["港区", "water", "临川港区", "了解船况、挑选航线或到商会领取货单。"],
	["野外", "leaf", "野外考察", "捕捉动物，采集野生种子、果实和矿石。"],
	["赌场", "coin", "不夜赌坊", "老实挣钱很枯燥吧"],
	["图鉴", "book", "我的万物图鉴", "收录旅途中发现的生灵、作物与宝物。"],
	["牧场", "leaf", "西郊牧场", "驯养家畜，喂牧草、繁殖幼崽、收集畜产品。"],
	["委托", "book", "临川居民委托", "在镇上与居民见面，接下他们的委托。"],
	["镇务", "shop", "临川镇务所", "在这里查看民望、竞选日程和建设提案。"],
	["航行", "water", "航线任务", "记录海图，完成交货，搭救海上的渔民。"],
	["农贸", "crate", "农贸合作社", "出售作物和畜产品，给牧场留足过夜的草料。"],
	["复兴图卷","book","临川百业复兴图卷","提交六组物资，为临川建起永久设施。"]
]

var game: Game
var current_page = PAGE_HOME
var jade_view = 0
var home_view = 0
var font_boost = 0
var content: VBoxContainer
var content_scroll: ScrollContainer
var status_label: Label
var day_label: Label
var cash_label: Label
var ap_label: Label
var weather_label: Label
var weather_icon: TextureRect
var debt_label: Label
var page_title: Label
var page_hint: Label
var phase_button: Button
var phase_hint: Label
var status_icon: TextureRect
var modal: Control
var layout: Control
var page_grids: Array = []
var town: PixelTown
var town_camera: Camera2D
var town_labels: TownLabels
var audio: GameAudio
var town_view: SubViewportContainer
var shop_layer: Control
var context_label: Label
var quest_label: Label
var quest_button: Button
var quest_target: Dictionary = {}
var previous_goal = ""
var street_label: Label
var less_motion = false
var shop_open = false
var day_cover: Control
var hud: HBoxContainer
var life_pages: LifePages
var farm_pages: FarmPages
var civic_pages: CivicPages
var harbor_pages: HarborPages
var body_label: Label
var life_tick = 0.0
var marked_area = ""
var hp_bar: ProgressBar
var qi_bar: ProgressBar
var energy_bar: ProgressBar
var toast_queue: HUDViews.FloatingToastQueue
var quest_expanded = false
var portrait: TextureRect
var quick_slot = 1
var attack_held_at = 0
var mouse_aim = false
var shake_time = 0.0
var shake_power = 0.0
var last_display_cash = -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.make()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	life_pages = LifePages.new(self)
	farm_pages = FarmPages.new(self)
	civic_pages = CivicPages.new(self)
	harbor_pages = HarborPages.new(self)
	audio = GameAudio.new()
	add_child(audio)
	_build_town()
	_build_layout()
	resized.connect(_fit_chrome)
	_fit_chrome.call_deferred()
	new_game(20261113 + randi() % 1000)

func new_game(seed_val: int) -> void:
	var save_directory = game.save.directory if game != null else SaveManager.SAVE_DIR
	game = Game.new(seed_val)
	game.save = SaveManager.new(save_directory)
	game.start_day()
	current_page = PAGE_HOME
	last_display_cash=-1
	jade_view = 0
	town.combat = game.combat
	town.bosses = game.bosses
	_connect_combat()
	town.wildlife = game.wild
	town.voyage = game.voyage
	marked_area = ""
	previous_goal = ""
	town.sync(game.state, true)
	_return_town()
	_flash("欢迎来到临川。靠近路口或店门按 E。按 F 找农庄，按 H 找码头，按 M 查看地图。")
	_refresh()
	if not game.life.data.get("controls_seen", false):
		game.life.data["controls_seen"] = true
		toast_queue.push("WASD 移动 · E 互动 · F1 键位指南",false,6)

func _build_town() -> void:
	town_view = SubViewportContainer.new()
	town_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	town_view.stretch = true
	town_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	town_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(town_view)
	var viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 800)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.handle_input_locally = false
	town_view.add_child(viewport)
	town_view.stretch_shrink = 1
	town = PixelTown.new()
	viewport.add_child(town)
	var camera = Camera2D.new()
	town_camera = camera
	camera.position = Vector2(384, 256)
	camera.position_smoothing_enabled = false
	viewport.add_child(camera)
	camera.zoom = Vector2(2, 2)
	town_labels = TownLabels.new()
	town_labels.town = town
	town_labels.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(town_labels)
	town.direct_interacted.connect(_direct_interact)
	town.signpost_selected.connect(_signpost_menu)
	town.entered.connect(_navigate)
	town.travelled.connect(_travel)
	town.hint_changed.connect(func(text):
		if is_instance_valid(context_label):
			context_label.text = text)
	town.talked.connect(func(text): _flash(text))
	town.footstep.connect(func(): audio.play("step"))
	town.attacked.connect(func(animal, damage):
		_flash("%s扑了过来，健康 −%d。按住 Shift 拉开距离。" % [animal, damage], true)
		audio.play("error")
		_update_life_hud()
		_update_quest())
	town.grounded.connect(func(message):
		_travel("harbor")
		_flash(message, true))

func _return_town() -> void:
	if modal is StoneReveal and not modal.revealed:
		modal.skip()
		return
	_close_modal()
	shop_open = false
	shop_layer.hide()
	town.enabled = true
	_fit_chrome()
	var focus = get_viewport().gui_get_focus_owner()
	if focus != null:
		focus.release_focus()
	context_label.text = town.last_hint

func _update_quest() -> void:
	var d = game.life.data
	var day: int = game.state.day
	var target: Variant = "wild"
	var story = "第一幕 · 继承万物行"
	var detail = "竹影林微教学：左键连击、Space 翻滚、右键弹反；讨伐两只野兽。"
	if game.combat.data.kills>=2:
		story="第一幕 · 暮归开店"
		detail="回万物行领取托运收获，上架展台并开启晚市营业。"
		target="home"
	if day>=2:
		story="第二幕 · 田间与春来晚市"
		detail="农庄播种牧草/萝卜，钓第一条鱼，交给春来饭店备菜。"
		target=7 if not d.collections.fish.is_empty() else 11
	if day>=3:
		story="第二幕 · 第一号悬赏"
		detail="强化兵器至 +2，挑战烬纹虎王；把秘境毛料送去原石铺。"
		target="boss" if town.region=="wild" else "wild"
	if day>=5:
		story="第三幕 · 临川百业复兴"
		var completed = d.revival_bundles.values().filter(func(bundle): return bundle.get("complete",false)).size()
		detail="镇志馆复兴图卷 %d/6。委托、农牧与荒野的产出都能修复设施。"%completed
		target=21
	if day>=7:
		story="第三幕 · 商会账单与远征"
		detail="首期累计 ¥1,800；第14天累计 ¥7,000；第28天结清。港区与高阶荒野已开放。"
		target="harbor"
	if day>=8:
		story="第四幕 · 万物皆市"
		detail="完成六地领主与复兴图卷，扩建铺面，远航测绘，用商会期货管理库存。"
		target=21
	if d.sick: detail="先去杏林医院治疗，再继续远行。"; target=8
	elif d.hunger<25: detail="去春来饭店，或按 3 食用行囊补给。"; target=7
	if not marked_area.is_empty(): story="目的地 · "+_area_name(marked_area); target=marked_area
	quest_label.tooltip_text=story+"\n"+detail
	quest_label.text=story+"\n"+detail if quest_expanded else "◆ "+story+" [Tab]"
	quest_target=_quest_place(target)
	quest_button.text="跟踪这个目标"
	var goal_key=town.region+str(target)
	if goal_key!=previous_goal or (not quest_target.is_empty() and town.guide_page!=quest_target.page):
		previous_goal=goal_key
		if not quest_target.is_empty(): _track_quest()

func _quest_place(target: Variant) -> Dictionary:
	if target == null: return {}
	if target is int:
		for place in town.places:
			if place.page == target and not place.has("region") and not place.get("local", false) and not place.has("selected"): return place
		target = {3: "ranch", 16: "ranch", 12: "harbor", 17: "civic", 18: "civic", 20: "civic", 21:"civic"}.get(target, "market")
	for place in town.places:
		if target == place.get("region", "") or target == place.get("selected", ""): return place
	var reached = [town.region]
	var exits: Array = []
	for place in town.places:
		if place.has("region"):
			exits.append({"area": place.region, "first": place})
			reached.append(place.region)
	while not exits.is_empty():
		var exit: Dictionary = exits.pop_front()
		if exit.area == target: return exit.first
		for place in _places_in(exit.area):
			if place.has("region") and place.region not in reached:
				reached.append(place.region)
				exits.append({"area": place.region, "first": exit.first})
	return {}

func _places_in(area: String) -> Array:
	if area in HabitatPlan.REGIONS: return HabitatPlan.places(area)
	if DistrictPlan.NAMES.has(area): return DistrictPlan.places(area)
	return TownPlan.PLACES if area == "market" else []

func _area_name(area: String) -> String:
	if area == "sea": return LifeCatalog.find("routes", game.life.data.route).name
	return DistrictPlan.NAMES.get(area, HabitatPlan.NAMES.get(area, "自己的家" if area == "home" else "临川中心街"))

func _mark_area(area: String) -> void:
	_return_town()
	if town.region == area:
		marked_area = ""
		var place = _quest_place(12 if area == "harbor" else (PAGE_FARM if area == "ranch" else (18 if area == "civic" else null)))
		if not place.is_empty(): town.guide(place.page, place.door, place.title)
		return
	marked_area = area
	_update_quest()
	_flash("已标记「%s」。靠近金色路线指向的路口，按 E 继续。" % _area_name(area))

func _track_quest() -> void:
	if not quest_target.is_empty(): town.guide(quest_target.page, quest_target.door, quest_target.title)

func _travel(destination: String) -> void:
	if destination not in HabitatPlan.REGIONS and destination not in ["market", "district", "sea", "home"] and not DistrictPlan.NAMES.has(destination): return
	if game.bosses.current.get("active",false):
		_flash("领主结界未解除。",true)
		return
	if destination in HabitatPlan.REGIONS or destination in ["ranch","civic","harbor"]:
		if not game.life.is_unlocked(destination):
			_flash("这条道路尚未开放，按 Tab 查看主线。",true)
			return
	var origin = town.region
	var escort = origin == "sea" and game.voyage.data.escort
	if origin == "sea" and destination not in ["sea", "district"]:
		game.voyage.dock()
		destination = "harbor"
	if destination == "district":
		if origin == "sea": game.voyage.dock()
		destination = "market"
		game.life.data.positions.market = [TownPlan.EAST_SPAWN.x, TownPlan.EAST_SPAWN.y]
	elif destination == "market" and origin != "market":
		var door = {"home": TownPlan.HOME_RETURN, "wild": TownPlan.WILD_RETURN, "harbor": Vector2(400, 441), "civic": Vector2(320, 195),
			"ranch": Vector2(194, 405)}.get(origin, TownPlan.SPAWN)
		game.life.data.positions.market = [door.x, door.y]
	elif destination in HabitatPlan.REGIONS and destination != origin:
		var arrival = HabitatPlan.spawn(destination, origin)
		game.life.data.positions[destination] = [arrival.x, arrival.y]
	elif DistrictPlan.NAMES.has(destination) and destination != origin:
		var arrival = DistrictPlan.spawn(destination, origin)
		game.life.data.positions[destination] = [arrival.x, arrival.y]
	if destination == "home" and game.life.house().is_empty():
		_flash("还没有自己的房子，先签一份租约吧。", true)
		_navigate(9)
		return
	if destination == "sea" and game.life.data.boat.is_empty():
		_flash("先在码头购买船只，再选择航线。", true)
		return
	if game.bosses.current.get("active",false):
		_flash("领主结界未解除。先击败领主或力竭救援。",true)
		return
	if origin in HabitatPlan.REGIONS and destination not in HabitatPlan.REGIONS:
		game.life.data.warehouse.append_array(game.combat.data.expedition_bag)
		game.combat.data.expedition_bag.clear()
		game.combat.data.shrine_buffs.clear()
	game.life.data.region = destination
	game.life.data.selected = ""
	if destination == marked_area: marked_area = ""
	game.civic.visit(destination)
	town.sync(game.state, true)
	_return_town()
	_refresh()
	_flash(game.voyage.data.logs[0] if escort and destination == "harbor" else "来到" + _area_name(destination) + "。 " +
		("闪光植物可采种；遇到亮叹号的动物可以按 Shift 躲开。" if destination in HabitatPlan.REGIONS else "靠近目标按 E 互动。"))

func _life_act(action: Callable, message: String) -> void:
	var err: String = action.call()
	_flash(message if err.is_empty() else err, not err.is_empty())
	if err.is_empty(): town.celebrate()
	_refresh()

func _activity(title: String, mode: String, action: Callable, outcome: Callable, specimen: Dictionary = {}) -> void:
	if is_instance_valid(modal): return
	var view = ActivityOverlay.new()
	view.title = title
	view.mode = mode
	view.action = func(score):
		var count: int = game.life.data.bag.size()
		var err: String = action.call(score)
		if err.is_empty() and game.life.data.bag.size() > count: view.illustration.specimen = game.life.data.bag[-1]
		if mode == "dice": view.illustration.specimen = {"rolls": game.casino.data.get("last_rolls", [1, 2, 3])}
		return err
	view.outcome = outcome
	view.specimen = specimen
	if mode == "reel": view.reel = game.wild.reel_settings(specimen)
	view.closed.connect(func(): _close_modal(); audio.play("coin"))
	modal = view
	add_child(view)
	town.enabled = false
	if less_motion and mode != "reel": view.resolve(0.4)

func _cast_rod() -> void:
	if is_instance_valid(modal): return
	var err = game.wild.begin_fishing()
	if not err.is_empty():
		_flash(err, true)
		return
	_activity("咬钩了！", "reel", func(score): return game.wild.finish_fishing(score >= 1.0), func(): return game.wild.result, game.wild.hooked_fish)

func _process(delta: float) -> void:
	if game != null and town_camera != null:
		var bounds = town.bounds()
		var boss_fight: bool=game.bosses.current.get("active",false)
		town_camera.zoom = Vector2.ONE * ((.75 if town_view.size.y<760 else 1.0) if boss_fight else (1.65 if town.region == "sea" or DistrictPlan.NAMES.has(town.region) else 2.0))
		var extent = (town_view.size / town_camera.zoom / 2).min(bounds / 2)
		var padding = Vector2(0, 52 if town.region in HabitatPlan.REGIONS else 12)
		var focus_position = (town.player + Vector2(0, 20)).clamp(extent - padding, bounds - extent + padding)
		if boss_fight: focus_position=HabitatPlan.BOSS_CENTER
		shake_time = maxf(0,shake_time-delta)
		var shake = Vector2(sin(town.elapsed*93),cos(town.elapsed*117))*shake_power*minf(1,shake_time*6) if not less_motion else Vector2.ZERO
		town_camera.position = (focus_position * 2).round() / 2 + shake
		town_labels.visible = not shop_open and not is_instance_valid(modal)
		town_labels.font_boost = font_boost
	if game != null: _update_life_hud()
	if game == null or DisplayServer.get_name() == "headless" or not get_window().has_focus(): return
	if is_instance_valid(modal) or is_instance_valid(day_cover) or game.state.phase != "operate": return
	life_tick += delta
	if life_tick < 1: return
	game.life.advance(life_tick * 0.6)
	life_tick = 0
	_update_life_hud()
	_update_quest()

func _update_life_hud() -> void:
	if game == null or body_label == null: return
	var d = game.life.data
	body_label.text = "●"
	body_label.tooltip_text = "饱食 %d / 100" % d.hunger
	body_label.modulate = Color(UITheme.RED,.65+.35*sin(town.elapsed*4)) if d.hunger < 25 and not less_motion else (UITheme.RED if d.hunger<25 else UITheme.INK)
	var minutes = mini(int(d.minute), 1439)
	var place = ("临川 · 河岸街" if town.player.y > 350 else ("临川 · 水井广场" if town.player.y > 210 else "临川 · 商街")) if d.region == "market" else _area_name(d.region)
	street_label.text = "%s · %02d:%02d" % [place, int(minutes / 60), minutes % 60]
	hp_bar.value = d.health
	qi_bar.value = d.get("combat", {}).get("qi", 0)
	energy_bar.value = d.energy
	hp_bar.tooltip_text = "HP %d / 100" % d.health
	qi_bar.tooltip_text = "灵气 %d / 100" % qi_bar.value
	energy_bar.tooltip_text = "精力 %d / 100" % d.energy

func _menu() -> void:
	if is_instance_valid(modal):
		return
	var box = _confirm("歇一会儿", "进度由你手动保存。行走不花经营行动，但时间与饥饿会推进。", "继续逛镇", func(): pass, "", false)
	var actions = box.get_child(box.get_child_count() - 1)
	var row = _row(box)
	row.add_child(_button("保存进度", "save", func(): _close_modal(); _on_save()))
	row.add_child(_button("读取存档", "load", func(): _close_modal(); _on_load()))
	row = _row(box)
	row.add_child(_button("音效：" + ("开启" if audio.enabled else "关闭"), "sun", func(): audio.enabled = not audio.enabled; _close_modal(); _menu()))
	row.add_child(_button("动效：" + ("轻柔" if less_motion else "完整"), "leaf", func(): less_motion = not less_motion; town.less_motion = less_motion; _close_modal(); _menu()))
	row = _row(box)
	row.add_child(_button("切换大字", "settings", _toggle_font))
	row.add_child(_button("重新开局", "refresh", func(): _close_modal(); _on_new_game()))
	box.add_child(_button("老手自由模式："+("开启" if game.life.data.free_mode else "关闭"),"settings",func(): game.life.set_free_mode(not game.life.data.free_mode); _close_modal(); _menu()))
	box.move_child(actions, box.get_child_count() - 1)

func _map_menu(_regions: bool = false) -> void:
	if is_instance_valid(modal): return
	var box = _confirm("临川全境舆图", "红点为当前位置，金印为已讨伐领主，火光为已点亮营地。", "合上舆图", func(): pass, "", false)
	var actions = box.get_child(box.get_child_count() - 1)
	var view = WorldMapView.new()
	view.town = town
	view.destination_selected.connect(_map_destination)
	view.campfire_selected.connect(_campfire_travel)
	box.add_child(view)
	var row = _row(box)
	var local = OptionButton.new()
	local.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sites = town.active_places.filter(func(p): return not p.get("animal", false) and not p.has("sign"))
	for site in sites: local.add_item(site.title)
	row.add_child(local)
	row.add_child(_button("追踪本地地点", "arrow", func():
		if local.selected < 0: return
		var site: Dictionary = sites[local.selected]
		_return_town()
		town.guide(site.page, site.door, site.title)))
	box.move_child(actions, box.get_child_count() - 1)

func _signpost_menu(entries: Array) -> void:
	var box = _confirm("岔路木牌", "选一个方向，让流萤带路。", "收起方向签", func(): pass, "", false)
	var actions = box.get_child(box.get_child_count() - 1)
	var grid = _grid(box, 2, 260)
	grid.columns = 2
	for entry in entries:
		var e: Dictionary = entry
		grid.add_child(_button(e.label, "arrow", func():
			_return_town()
			marked_area = ""
			town.guide(e.page, e.point, e.label)))
	box.move_child(actions, box.get_child_count() - 1)

func _dawn() -> void:
	town.enabled = false
	day_cover = ColorRect.new()
	day_cover.color = Color("283a3c")
	day_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(day_cover)
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	day_cover.add_child(center)
	var label = _label("第 %d 天  ·  %s\n临川的店铺又开门了。" % [game.state.day, game.state.today_weather], 32, Color("f5dfae"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(label)
	var fade = create_tween()
	fade.tween_interval(0.5 if not less_motion else 0.1)
	fade.tween_property(day_cover, "modulate:a", 0, 0.55 if not less_motion else 0.1)
	fade.tween_callback(func(): day_cover.queue_free(); day_cover = null; town.enabled = not shop_open)

func _build_layout() -> void:
	layout = Control.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layout)
	hud = HBoxContainer.new()
	hud.position = Vector2(12, 12)
	hud.custom_minimum_size = Vector2(264, 70)
	layout.add_child(hud)
	var capsule = _row(_panel(hud, UITheme.WOOD_DARK, 8, 8), 8)
	var weapon = _button("", "cut", func(): _quick_use(2))
	weapon.icon=null
	var weapon_view=HUDViews.WeaponSlotsView.new()
	weapon_view.town=town
	weapon.add_child(weapon_view)
	weapon.custom_minimum_size = Vector2(48, 48)
	weapon.add_theme_font_size_override("font_size", 12)
	capsule.add_child(weapon)
	var bars = _column(capsule, 4)
	bars.custom_minimum_size.x = 164
	for color in [Color("c44536"), Color("46a8a8"), Color("63a355")]:
		var bar = ProgressBar.new()
		bar.custom_minimum_size = Vector2(164, 10)
		bar.show_percentage = false
		bar.add_theme_stylebox_override("background", UITheme.box(Color("46382a"), 4, 0))
		bar.add_theme_stylebox_override("fill", UITheme.box(color, 4, 0, color))
		bars.add_child(bar)
	hp_bar = bars.get_child(0)
	qi_bar = bars.get_child(1)
	energy_bar = bars.get_child(2)
	body_label = _label("●", 12, UITheme.INK)
	capsule.add_child(body_label)
	var clock = PanelContainer.new()
	clock.name = "Clock"
	clock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	clock.offset_left = -228
	clock.offset_right = -12
	clock.offset_top = 12
	clock.add_theme_stylebox_override("panel", UITheme.box(UITheme.WOOD_DARK, 8, 6))
	layout.add_child(clock)
	var calendar = _column(clock, 2)
	var time_row = _row(calendar, 4)
	day_label = _label("", 13, UITheme.INK)
	time_row.add_child(day_label)
	weather_icon = _icon("sun", 16)
	time_row.add_child(weather_icon)
	weather_label = _label("", 12, UITheme.INK)
	time_row.add_child(weather_label)
	var funds = _row(calendar, 4)
	cash_label = _label("", 14, UITheme.INK)
	funds.add_child(cash_label)
	ap_label = _label("", 12, UITheme.INK)
	funds.add_child(ap_label)
	street_label = _label("", 12, UITheme.INK)
	street_label.visible = false
	calendar.add_child(street_label)
	debt_label = _label("", 12)
	debt_label.hide()
	calendar.add_child(debt_label)
	var minimap = HUDViews.MiniMapView.new()
	minimap.name = "MiniMapView"
	minimap.town = town
	minimap.custom_minimum_size = Vector2(168, 104)
	minimap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	calendar.add_child(minimap)
	var quest = PanelContainer.new()
	quest.name = "Quest"
	quest.add_theme_stylebox_override("panel", UITheme.box(UITheme.WOOD_DARK, 4, 4))
	calendar.add_child(quest)
	quest_label = _label("", 12, UITheme.INK)
	quest_label.custom_minimum_size.x = 194
	quest_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	quest_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	quest.add_child(quest_label)
	quest_button = Button.new()
	quest_button.hide()
	layout.add_child(quest_button)
	context_label = _label("", 14, UITheme.INK)
	context_label.hide()
	layout.add_child(context_label)
	phase_hint = _label("", 12)
	phase_hint.hide()
	layout.add_child(phase_hint)
	var quick = HBoxContainer.new()
	quick.name = "QuickBar"
	quick.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	quick.offset_left = -282
	quick.offset_top = -60
	quick.offset_bottom = -12
	quick.add_theme_constant_override("separation", 3)
	layout.add_child(quick)
	for i in range(1, 7):
		var slot = i
		var b = _button(str(i), ["cut", "shield", "plus", "crate", "water", "stone"][i - 1], func(): _quick_use(slot))
		b.custom_minimum_size = Vector2(44, 44)
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_stylebox_override("normal", UITheme.box(UITheme.WOOD_DARK, 6, 4))
		b.add_theme_color_override("font_color", UITheme.INK)
		b.tooltip_text = ["主武器", "副武器", "一键食用", "捕捉器", "钓竿 / 渔网", "斧 / 矿镐"][i - 1]
		quick.add_child(b)
	for spec in [["行囊 B", "crate", func(): _navigate(0)], ["地图 M", "shop", _map_menu], ["图鉴 J", "book", func(): _navigate(15)]]:
		var b = _button(spec[0], spec[1], spec[2])
		b.add_theme_font_size_override("font_size", 12)
		b.custom_minimum_size.y = 44
		quick.add_child(b)
	phase_button = _button("结束今天", "sun", _advance)
	phase_button.add_theme_font_size_override("font_size", 12)
	quick.add_child(phase_button)
	toast_queue = HUDViews.FloatingToastQueue.new()
	toast_queue.name = "FloatingToastQueue"
	toast_queue.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	toast_queue.offset_left = -272
	toast_queue.offset_right = -12
	toast_queue.offset_top = -300
	toast_queue.offset_bottom = -72
	toast_queue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(toast_queue)
	status_label = _label("", 14)
	status_label.hide()
	layout.add_child(status_label)
	status_icon = _icon("check", 20)
	status_icon.hide()
	layout.add_child(status_icon)
	shop_layer = Control.new()
	shop_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_child(shop_layer)
	var shade = ColorRect.new()
	shade.color = Color(0.13, 0.16, 0.16, 0.64)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shop_layer.add_child(shade)
	var inset = MarginContainer.new()
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right"]:
		inset.add_theme_constant_override("margin_" + edge, 80)
	inset.add_theme_constant_override("margin_top", 32)
	inset.add_theme_constant_override("margin_bottom", 32)
	shop_layer.add_child(inset)
	var main = _column(_panel(inset, UITheme.PAPER_CARD, 8, 16), 12)
	var header = _row(main, 18)
	portrait = TextureRect.new()
	portrait.custom_minimum_size = Vector2(84, 84)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var atlas = AtlasTexture.new()
	atlas.atlas = load("res://assets/world/villagers.png")
	atlas.region = Rect2(Vector2.ZERO, atlas.atlas.get_size() / Vector2(3, 4))
	portrait.texture = atlas
	header.add_child(portrait)
	var heading = _column(header, 4)
	page_title = _label("", 28, UITheme.GOLD)
	heading.add_child(page_title)
	page_hint = _label("", 16, UITheme.MUTED)
	heading.add_child(page_hint)
	header.add_child(_button("返回地图  Esc", "back", _return_town))
	content_scroll = ScrollContainer.new()
	content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main.add_child(content_scroll)
	content = _column(content_scroll, 16)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_scroll.resized.connect(_fit_grids)
	shop_layer.visible = shop_open
	_fit_chrome.call_deferred()

func _fit_chrome() -> void:
	if not is_instance_valid(layout) or not is_instance_valid(hud): return
	layout.get_node("Clock").visible = not shop_open
	hud.visible = not shop_open
	layout.get_node("QuickBar").visible = not shop_open

func _refresh() -> void:
	if game == null:
		return
	var old_scroll = content_scroll.scroll_vertical
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	page_grids.clear()
	var s = game.state
	game.life.collect_legacy()
	town.sync(s)
	_update_life_hud()
	_update_quest()
	day_label.text = "第 %d 天 · %02d:%02d" % [s.day, int(game.life.data.minute / 60), int(game.life.data.minute) % 60]
	weather_label.text = s.today_weather
	weather_icon.texture = UITheme.icon("rain" if s.today_weather in ["降雨", "暴雨"] else ("cloud" if s.today_weather in ["多云", "寒潮"] else "sun"))
	if last_display_cash>=0 and last_display_cash!=int(s.cash):
		var difference=int(s.cash)-last_display_cash
		toast_queue.push("铜钱 "+UITheme.money(difference,true),difference<0)
		cash_label.modulate=Color("8bd18a") if difference>0 else Color("ee8c76")
		var bounce=cash_label.create_tween()
		if not less_motion:
			bounce.tween_property(cash_label,"scale",Vector2(1.07,1.07),.1)
			bounce.tween_property(cash_label,"scale",Vector2.ONE,.2)
		bounce.tween_property(cash_label,"modulate",Color.WHITE,.3)
	last_display_cash=int(s.cash)
	cash_label.text = UITheme.money(s.cash)
	debt_label.text = UITheme.money(s.debt)
	ap_label.text = "⚡%d/%d AP" % [s.ap, s.max_ap]
	ap_label.modulate = UITheme.GOLD if s.ap > 0 else UITheme.MUTED
	portrait.visible = current_page in [1, 2, 7, 8, 11]
	if portrait.visible:
		var atlas: AtlasTexture=portrait.texture
		var cell=atlas.atlas.get_size()/Vector2(3,4)
		atlas.region=Rect2(Vector2((current_page%3)*cell.x,0),Vector2(cell.x,cell.y*.64))
	page_title.text = "万物行 · 祖传铺面" if current_page==0 and home_view>0 else PAGES[current_page][2]
	page_hint.text = PAGES[current_page][3]
	phase_button.text = "进入次日" if s.phase == "report" else "结束今天"
	phase_button.icon = UITheme.icon("sun")
	phase_hint.text = "休息后作物生长、牧场与家中动物结算。" if s.phase == "report" else "Shift 快走 · B 行囊 · J 图鉴 · Esc 菜单"
	match current_page:
		PAGE_HOME: _page_home()
		PAGE_JADE: _page_jade()
		PAGE_ANTIQUE: _page_antique()
		PAGE_FARM, 16, 20: farm_pages.render(current_page)
		PAGE_FUTURES: _page_futures()
		PAGE_DAILY: _page_daily()
		17, 18, 21: civic_pages.render(current_page)
		12, 19: harbor_pages.render(current_page)
		_: life_pages.render(current_page)
	_fit_grids.call_deferred()
	content_scroll.set_deferred("scroll_vertical", old_scroll)

func _navigate(page: int) -> void:
	var system = {1:"jade",2:"antique",3:"ranch",4:"futures",6:"supplies",7:"food",8:"clinic",11:"smith",12:"harbor",14:"casino",16:"ranch",17:"civic",18:"civic",20:"civic",21:"civic"}.get(page,"")
	if not str(system).is_empty() and not game.life.is_unlocked(system):
		_flash("这项事业尚未开放，按 Tab 查看当前主线；Esc 可启用老手自由模式。",true)
		return
	if is_instance_valid(modal):
		return
	current_page = page
	if page == PAGE_FARM: farm_pages.activate()
	if page == 12: harbor_pages.activate()
	shop_open = true
	shop_layer.show()
	town.enabled = false
	_fit_chrome()
	audio.play("click")
	content_scroll.scroll_vertical = 0
	_refresh()

func _fit_grids() -> void:
	for grid in page_grids:
		if is_instance_valid(grid):
			grid.columns = clampi(int(content_scroll.size.x / float(grid.get_meta("cell_width", 340))), 1, int(grid.get_meta("max_columns", 3)))

func _page_home() -> void:
	life_pages._tabs(["行囊","万物行展台","祖产仓库"],home_view,func(i): home_view=i)
	if home_view==1: life_pages.showcase()
	elif home_view==2: life_pages.warehouse()
	else: life_pages.bag()

func _page_jade() -> void:
	var tabs = _row(content)
	var owned = game.state.inventory.filter(func(item): return item.kind == "jade").size()
	tabs.add_child(_button("逛摊选料", "stone", func(): jade_view = 0; _refresh(), jade_view == 0))
	tabs.add_child(_button("我的原石  %d" % owned, "crate", func(): jade_view = 1; _refresh(), jade_view == 1))
	var hint = _label("观察线索  →  买入  →  检测 / 切割  →  出售", 15, UITheme.MUTED)
	content.add_child(hint)
	var grid = _grid(content, 2, 380)
	var shown = 0
	var items: Array = game.state.jade_stall if jade_view == 0 else game.state.inventory
	for i in range(items.size()):
		var item: Dictionary = items[i]
		if item.kind != "jade" or (jade_view == 0 and item.get("sold", false)):
			continue
		shown += 1
		_stone_card(grid, i, item, jade_view == 0)
	if shown == 0:
		_empty(content, "stone", "这里暂时没有原石", "切换到逛摊选料挑一块，或者等明天补货。")

func _stone_card(parent: Node, index: int, item: Dictionary, for_sale: bool) -> void:
	var box = _column(_panel(parent), 12)
	var head = _row(box, 16)
	head.add_child(UITheme.picture("jade" if item.cut else "stone-%d" % (index % 4), Vector2(128, 100)))
	var text = _column(head, 6)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(_label("翡翠成品" if item.cut else item.name, 21))
	text.add_child(_label("河料 · %d kg" % item.weight, 15, UITheme.MUTED))
	text.add_child(_label(UITheme.money(item.price if for_sale else game.jade.sale_value(item)), 23, UITheme.GOLD))
	text.add_child(_label("摊主开价" if for_sale else "当前出售报价", 13, UITheme.MUTED))
	if item.cut:
		box.add_child(_label(item.get("result", "切割结果已揭晓"), 16, UITheme.GREEN))
	else:
		for clue in item.clues:
			box.add_child(_label("· " + clue, 16, UITheme.MUTED))
		if not for_sale and not item.get("inspection", "").is_empty():
			box.add_child(_label(item.inspection, 16, UITheme.GREEN))
	if for_sale:
		var buy = _action(box, "购买", "coin", func(): _buy_stone(index), item.price, 1, true, true)
		box.add_child(_label("购入后余额 " + UITheme.money(game.state.cash - item.price), 14, UITheme.MUTED))
		_disabled_note(box, buy)
	else:
		var row = _row(box)
		if not item.cut:
			_action(row, "擦窗检测", "eye", func(): _act("擦窗观察完成。", func(): return game.jade.inspect(index, "wipe", game.synergy.observation_bonus_available())), game.state.cfg.jade.inspect_fee, 1)
			_action(row, "专业检测", "relic", func(): _act("专业检测完成。", func(): return game.jade.inspect(index, "pro", game.synergy.observation_bonus_available())), game.state.cfg.jade.pro_inspect_fee, 1)
			row = _row(box)
			_action(row, "切割揭晓", "cut", func(): _cut_stone(index), 0, 1, true)
		_action(row, "出售", "coin", func(): _act("已出售翡翠成品。" if item.cut else "已出售原石。", func(): return game.jade.sell(index)), 0, 1, item.cut)

func _page_antique() -> void:
	life_pages.antiques()
	_section(content, "可研究的奇物", "eye")
	var item = game.state.antique_stall[0]
	var rc = game.synergy.relic_hint_card()
	var row = _row(_panel(content), 28)
	life_pages._art(row, item, Vector2(166, 192))
	var description = _column(row, 14)
	description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	description.add_child(_label("人鱼之眼", 28))
	description.add_child(_label(item.hint, 20, UITheme.GREEN))
	description.add_child(_label(LifeCatalog.find("treasures", item.id).description, 17, UITheme.MUTED))
	var owned = game.synergy.own_relic("relic_mermaid_eye")
	var state_text = "已研究并装备 · 今日可用 %d 次" % int(game.synergy.observation_bonus_available()) if rc.equipped else ("已研究 · 等待装备" if owned and rc.researched else ("已购得 · 等待研究" if owned else ("已出售" if item.sold else "在售")))
	description.add_child(_label("状态：" + state_text, 17, UITheme.GOLD))
	if not item.sold:
		_action(description, "买入人鱼之眼", "coin", func(): _act("已购得：人鱼之眼。", game.antique.buy), item.price, 1, true, true)
	elif owned and not rc.researched:
		_action(description, "研究用途", "eye", func(): _act("研究完成：人鱼之眼效果已揭示。", func(): return game.synergy.research("relic_mermaid_eye")), game.state.cfg.relic.mermaid_eye.research_fee, 1, true)
	elif owned and not rc.equipped:
		_action(description, "装备到观察槽", "plus", func(): _act("已装备：人鱼之眼。", func(): return game.synergy.equip("relic_mermaid_eye")), 0, 0, true)
	if owned:
		for i in range(game.state.inventory.size()):
			if game.state.inventory[i].id == "relic_mermaid_eye":
				var idx = i
				_action(description, "出售古董 " + UITheme.money(game.state.cfg.relic.mermaid_eye.resale), "coin", func(): _confirm("出售人鱼之眼？", "出售后将失去这件观察奇物的使用效果。", "确认出售", func(): _act("已出售古董。", func(): return game.antique.sell(idx))), 0, 1)

func _page_futures() -> void:
	var g: Dictionary = game.state.market.grain_index
	var cfg: Dictionary = game.state.cfg.futures
	var quote_grid = _grid(content, 2, 450)
	var quote = _column(_panel(quote_grid), 12)
	quote.add_child(_label("粮食指数 · 当前报价", 16, UITheme.MUTED))
	quote.add_child(_label("%.2f 点" % (g.close / 100.0), 34, UITheme.GOLD))
	var previous = _previous_close()
	quote.add_child(_label("相对昨收 %+.2f%%  ·  今开 %.2f 点" % [(g.close / maxf(1, previous) - 1) * 100, g.open / 100.0], 16, UITheme.GREEN))
	var chart = MarketChart.new()
	chart.values = g.history.duplicate()
	if game.state.phase != "report":
		chart.values.append(g.close)
	quote.add_child(chart)
	quote.add_child(_label("供给 %.0f / 需求 %.0f · 天气与订单共同影响行情" % [g.supply, g.demand], 15, UITheme.MUTED))
	var order = _column(_panel(quote_grid), 12)
	order.add_child(_label("新开仓", 22))
	var fields = _row(order, 12)
	var side = OptionButton.new()
	side.add_item("做多 · 看涨")
	side.add_item("做空 · 看跌")
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fields.add_child(side)
	var lots = SpinBox.new()
	lots.min_value = 1
	lots.max_value = 5
	lots.value = 1
	lots.suffix = "手"
	lots.custom_minimum_size.x = 110
	fields.add_child(lots)
	var duration = OptionButton.new()
	for days in cfg.durations_days:
		duration.add_item("%d 天合约" % days)
	order.add_child(duration)
	var preview = _label("", 17)
	order.add_child(preview)
	var explanation = _label("", 14, UITheme.MUTED)
	order.add_child(explanation)
	var open_button = _button("确认开仓 · 1 次行动", "chart", func():
		var count = int(lots.value)
		var days = int(cfg.durations_days[duration.selected])
		var direction = "long" if side.selected == 0 else "short"
		_confirm("确认这笔仓位", "%s %d 手 · %d 天\n%s\n平仓与补保证金不消耗行动。" % ["做多" if direction == "long" else "做空", count, days, preview.text], "确认开仓", func(): _act("已开仓：%s %d 手。" % ["多头" if direction == "long" else "空头", count], func(): return game.futures.open_position(direction, count, days))), true)
	order.add_child(open_button)
	var update_preview = func(_unused = null):
		var notional = roundi(g.close * cfg.multiplier * lots.value)
		var margin = roundi(notional * cfg.margin_rate)
		var fee = roundi(notional * cfg.fee_rate)
		preview.text = "保证金   %s\n手续费   %s\n下单后现金   %s" % [UITheme.money(margin), UITheme.money(fee), UITheme.money(game.state.cash - margin - fee)]
		var days = int(cfg.durations_days[duration.selected])
		explanation.text = "名义金额 %s · 每变动 1%%，盈亏约 %s。\n第 %d 天到期%s" % [UITheme.money(notional), UITheme.money(notional * 0.01), game.state.day + days, "（超出七日体验，持仓会保留在存档中）。" if game.state.day + days > game.state.max_days else "。"]
		var reason = _blocked(margin + fee, 1)
		if notional > cfg.max_notional:
			reason = "超过当前仓位金额上限"
		open_button.disabled = not reason.is_empty()
		open_button.tooltip_text = reason if open_button.disabled else "核对资金后确认开仓"
	lots.value_changed.connect(update_preview)
	side.item_selected.connect(update_preview)
	duration.item_selected.connect(update_preview)
	update_preview.call()
	var shortfall = game.futures.margin_shortfall()
	if shortfall > 0:
		_note(content, "alert", "保证金需要关注", "距离预警线尚差 %s。可以免费平仓，或追加保证金。" % UITheme.money(shortfall), UITheme.RED)
	_section(content, "我的持仓", "shield", "保证金账户 " + UITheme.money(game.state.futures.margin_cash))
	var open_count = 0
	for pos in game.state.futures.positions:
		if pos.status != "open":
			continue
		open_count += 1
		_position_card(content, pos)
	if open_count == 0:
		_empty(content, "chart", "目前没有持仓", "开仓前先看消息、核对方向与资金，再决定是否交易。")
	_event_strip(content)

func _position_card(parent: Node, pos: Dictionary) -> void:
	var box = _column(_panel(parent), 12)
	var head = _row(box, 12)
	head.add_child(_icon("chart", 24))
	head.add_child(_label("%s %d 手 · %s" % ["多头" if pos.side == "long" else "空头", pos.lots, pos.id], 20))
	_expand(head)
	var risk = game.futures.risk_status(pos)
	head.add_child(_label("风险 · " + risk.level, 16, UITheme.GREEN if risk.level == "正常" else UITheme.RED))
	var pnl = pos.lots * pos.multiplier * (game.futures.index_price() - pos.entry) * (1 if pos.side == "long" else -1)
	box.add_child(_label("开仓 %.2f 点  →  现价 %.2f 点    累计盈亏 %s" % [pos.entry / 100.0, game.futures.index_price() / 100.0, UITheme.money(pnl, true)], 17, UITheme.GREEN if pnl >= 0 else UITheme.RED))
	box.add_child(_label("保证金 %s · 权益 %s · 维持线 %s · 第 %d 天到期" % [UITheme.money(pos.margin), UITheme.money(risk.equity), UITheme.money(risk.maintenance), pos.expiry_day], 15, UITheme.MUTED))
	var buttons = _row(box)
	var pos_id = str(pos.id)
	_action(buttons, "补保证金 ¥100", "plus", func(): _act("已补保证金 ¥100。", func(): return game.futures.add_margin(pos_id, 10000)), 10000, 0)
	_action(buttons, "平仓", "check", func(): _act("已平仓，剩余权益已返回现金。", func(): return game.futures.close_position(pos_id)), 0, 0, true)

func _page_daily() -> void:
	var s = game.state
	page_title.text = "生活手账 · 第 %d 天" % s.day
	_note(content, "leaf", "今天过得怎么样", "饱食 %d · 健康 %d · 精力 %d · %s" % [game.life.data.hunger, game.life.data.health, game.life.data.energy, "还没有自己的住处" if game.life.house().is_empty() else game.life.house().name])
	var today: Array = s.ledger.filter(func(e): return e.day == s.day)
	var income = 0
	var expense = 0
	for entry in today:
		income += maxi(0, entry.get("cash_delta", 0))
		expense -= mini(0, entry.get("cash_delta", 0))
	var stats = _grid(content, 3, 270)
	_stat(stats, "coin", "今日流入", UITheme.money(income), "包含售货款及期货返还权益")
	_stat(stats, "book", "今日流出", UITheme.money(expense), "包含采购、费用及转入保证金")
	_stat(stats, "chart", "现金净变化", UITheme.money(income - expense, true), "现金流变化不等于经营利润")
	if s.phase != "report":
		_note(content, "calendar", "今天还在营业", "这里展示实时流水。收市后，生长、利息与持仓结算会一起入账。")
	elif not game.ranch.data.animals.is_empty():
		_note(content, "leaf", "西郊牧场", game.ranch.data.report)
	_event_strip(content)
	_section(content, "今日账本", "book", "%d 笔记录" % today.size())
	if today.is_empty():
		_empty(content, "book", "今天还没有流水", "买卖、收获、研究和每日费用都会记录在这里。")
	var book = _column(_panel(content), 4)
	for entry in today:
		var row = _row(book, 12)
		row.add_child(_icon("coin" if entry.get("cash_delta", 0) != 0 else "book", 18, UITheme.MUTED))
		var label = _label(_ledger_name(entry), 16)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var amount = float(entry.get("cash_delta", 0))
		row.add_child(_label(UITheme.money(amount, true) if amount != 0 else "—", 17, UITheme.GREEN if amount > 0 else (UITheme.RED if amount < 0 else UITheme.MUTED)))
		row.add_child(_label("余额 " + UITheme.money(entry.get("cash_after", 0)), 14, UITheme.MUTED))
	_section(content, "资产结余", "crate")
	var rep = game.liq_report()
	_note(content, "shop", "净资产 " + UITheme.money(rep.net), "现金 %s · 库存 %s · 持仓权益 %s · 债务 %s" % [UITheme.money(rep.cash), UITheme.money(rep.inventory_value), UITheme.money(rep.get("margin_equity", rep.margin_cash)), UITheme.money(rep.debt)])

func _inventory_row(parent: Node, index: int) -> void:
	var item: Dictionary = game.state.inventory[index]
	var row = _row(_panel(parent, UITheme.PANEL, 10, 14), 16)
	if item.kind == "antique":
		life_pages._art(row, item, Vector2(76, 66))
	else:
		var art = "wheat" if item.kind == "wheat" else ("jade" if item.cut else "stone-0")
		row.add_child(UITheme.picture(art, Vector2(76, 66)))
	var text = _column(row, 4)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title = "小麦 × %d · %s" % [item.quantity, item.quality] if item.kind == "wheat" else (item.name if item.kind == "antique" else ("翡翠成品" if item.cut else "待加工原石"))
	text.add_child(_label(title, 19))
	var value = game.registry.sale_value(item, game.state.market.wheat_price.close) if item.kind != "antique" else int(game.state.cfg.relic.mermaid_eye.resale)
	text.add_child(_label("出售报价 " + UITheme.money(value), 15, UITheme.MUTED))
	if item.kind == "wheat":
		_action(row, "出售小麦", "coin", func(): _act("已出售小麦。", func(): return game.farm.sell(index, game.state.market.wheat_price.close)), 0, 1)
	elif item.kind == "jade":
		row.add_child(_button("去处理", "arrow", func(): jade_view = 1; _navigate(PAGE_JADE)))
	else:
		row.add_child(_button("查看奇物", "eye", func(): _navigate(PAGE_ANTIQUE)))

func _event_strip(parent: Node) -> void:
	var events = game.events.summary()
	if events.is_empty():
		_note(parent, "book", "今日市闻", "市场暂时平静。留意天气、货源和收购报价。")
	else:
		var text: Array[String] = []
		for event in events:
			text.append("%s · 剩余 %d 天" % [event.title, event.days_left])
		_note(parent, "book", "今日市闻", "  /  ".join(text))

func _previous_close() -> float:
	var g: Dictionary = game.state.market.grain_index
	if game.state.phase == "report" and g.history.size() >= 2:
		return float(g.history[-2])
	return float(g.prev_close)

func _ledger_name(entry: Dictionary) -> String:
	var name_text = str(entry.reason)
	if name_text.begins_with("期货开仓_"):
		return "期货开仓 · " + ("做多" if "long" in name_text else "做空")
	if name_text.begins_with("原石检测_"):
		return "原石检测 · " + ("擦窗" if "wipe" in name_text else "专业检测")
	return name_text.replace("_", " · ")

func _blocked(cost: int = 0, ap: int = 0, inventory_gain: bool = false) -> String:
	if game.state.phase == "report":
		return "今日已收市，请先进入次日。"
	if game.state.ap < ap:
		return "行动次数不足；平仓与补保证金仍可免费操作。"
	if game.state.cash < cost:
		return "可用现金不足。"
	if inventory_gain and game.state.inventory.size() >= game.state.cfg.inventory_capacity:
		return "仓库已满，请先腾出一个格子。"
	return ""

func _action(parent: Node, text: String, icon_name: String, cb: Callable, cost: int = 0, ap: int = 0, primary: bool = false, inventory_gain: bool = false, unavailable: String = "") -> Button:
	var caption = text
	if cost > 0 and not text.contains("¥"):
		caption += " ¥%.0f" % (cost / 100.0)
	caption += " · %d次" % ap if ap > 0 else " · 免费行动"
	var button = _button(caption, icon_name, cb, primary)
	var reason = unavailable if not unavailable.is_empty() else _blocked(cost, ap, inventory_gain)
	button.disabled = not reason.is_empty()
	button.tooltip_text = reason if button.disabled else ("操作后可用现金 " + UITheme.money(game.state.cash - cost))
	button.set_meta("disabled_reason", reason)
	parent.add_child(button)
	return button

func _disabled_note(parent: Node, button: Button) -> void:
	if button.disabled:
		parent.add_child(_label(button.get_meta("disabled_reason", "暂不可用"), 14, UITheme.RED))

func _act(message: String, action: Callable) -> void:
	if game.state.phase == "report":
		_flash("今日已收市，请先进入次日。", true)
		return
	var err: String = action.call()
	_flash(message if err.is_empty() else err, not err.is_empty())
	if err.is_empty():
		town.celebrate()
	_refresh()

func _buy_stone(index: int) -> void:
	var err = game.jade.buy(index)
	if err.is_empty():
		jade_view = 1
	_flash("已购入原石。可以先检测，也可以直接切割。" if err.is_empty() else err, not err.is_empty())
	_refresh()

func _cut_stone(index: int) -> void:
	if is_instance_valid(modal):
		return
	var err = game.jade.cut(index)
	if not err.is_empty():
		_flash(err, true)
		return
	var item = game.state.inventory[index]
	var total_cost = 0
	for entry in game.state.ledger:
		if entry.get("detail", {}).get("stone", "") == item.id:
			total_cost -= mini(0, entry.get("cash_delta", 0))
	var reveal = StoneReveal.new()
	reveal.item = item.duplicate(true)
	reveal.invested = total_cost
	reveal.sale = game.jade.sale_value(item)
	reveal.less_motion = less_motion
	reveal.sound.connect(audio.play)
	reveal.collected.connect(func(): _close_modal(); _flash("切割完成，成品已收进行囊。"))
	modal = reveal
	add_child(modal)

func _advance() -> void:
	if game.state.phase == "report": _on_next_day()
	else: _on_end_day()

func _on_end_day() -> void:
	if game.state.phase == "report": return
	var shelter = "今晚暂宿营地：恢复 75 精力，健康减少 6。" if game.life.house().is_empty() else "回家休息：恢复精力，饱食充足时改善健康。"
	if town.region == "sea":
		_flash("先沿水道返港，再结束今天。按 H 标记返港路线。", true)
		return
	_confirm("准备结束今天了吗？", shelter + "\n作物继续生长，牧场从仓库取牧草喂养家畜。还有 %d 次经营行动未使用。" % game.state.ap, "确认休息", _settle_day)

func _settle_day() -> void:
	game.end_day()
	_flash(game.state.get("debt_plan",{}).get("notice","") if game.state.get("debt_plan",{}).get("overdue",false) else "收市结算完成 · 第 %d 天，详见今日账本。" % game.state.day)
	_navigate(PAGE_DAILY)

func _on_next_day() -> void:
	if game.state.phase != "report":
		return
	game.next_day()
	_return_town()
	_refresh()
	var election = " 今天镇务所开放竞选。" if int(game.state.day) % 30 == 0 and game.civic.data.rank < 3 else ""
	_flash("第 %d 天，新的生活开始了。" % game.state.day + election + game.life.data.notice)
	_dawn()

func _on_new_game() -> void:
	_confirm("重新开始临川生活？", "当前未保存的进度会被放弃。已保存的档案不会被覆盖。", "重新开局", func(): new_game(20261113 + randi() % 1000))

func _on_save() -> void:
	var err = game.save_game()
	_flash("存档成功 · 第 %d 天。" % game.state.day if err.is_empty() else "存档失败：" + err, not err.is_empty())

func _on_load() -> void:
	if not game.has_save():
		_flash("还没有存档，可以先保存当前经营。", true)
		return
	_confirm("读取上次保存的经营？", "当前未保存的进度会被替换。", "确认读档", _load_saved)

func _load_saved() -> void:
	var result = game.load_game()
	if not result.get("ok", false):
		_flash("读档失败：" + result.get("error", "未知错误"), true)
		return
	_flash("读档成功 · 回到第 %d 天。" % game.state.day)
	town.combat = game.combat
	town.bosses = game.bosses
	_connect_combat()
	town.wildlife = game.wild
	town.voyage = game.voyage
	marked_area = ""
	previous_goal = ""
	town.sync(game.state, true)
	_return_town()
	_refresh()

func _flash(message: String, error: bool = false) -> void:
	toast_queue.push(message, error)
	status_label.text = message
	status_label.add_theme_color_override("font_color", UITheme.RED if error else UITheme.PAPER)
	status_icon.texture = UITheme.icon("alert" if error else "check")
	status_icon.modulate = UITheme.RED if error else UITheme.GREEN
	if audio != null:
		audio.play("error" if error else "coin")

func _confirm(title: String, description: String, confirm_text: String, action: Callable, artwork: String = "", cancellable: bool = true) -> VBoxContainer:
	_close_modal()
	town.enabled = false
	modal = Control.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	var shade = ColorRect.new()
	shade.color = Color(0.13, 0.16, 0.16, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(shade)
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var panel = _panel(center, UITheme.PANEL, 16, 28)
	panel.custom_minimum_size.x = 570
	var box = _column(panel, 18)
	box.add_child(_label(title, 27, UITheme.GOLD))
	if not artwork.is_empty():
		box.add_child(UITheme.picture(artwork, Vector2(300, 180)))
	var body = _label(description, 18)
	body.custom_minimum_size.x = 510
	box.add_child(body)
	var row = _row(box, 12)
	if cancellable:
		row.add_child(_button("取消", "back", _close_modal))
	var confirm_button = _button(confirm_text, "check", func(): _close_modal(); action.call(), true)
	confirm_button.name = "ConfirmAction"
	row.add_child(confirm_button)
	(func():
		if is_instance_valid(confirm_button) and confirm_button.is_inside_tree(): confirm_button.grab_focus()).call_deferred()
	return box

func _close_modal() -> void:
	if modal is StoneReveal and not modal.revealed:
		modal.skip()
		return
	if modal is ActivityOverlay and not modal.resolved:
		modal.resolve(0.0 if modal.mode == "reel" else 0.4)
		return
	var was_reveal = modal is StoneReveal or modal is ActivityOverlay
	if is_instance_valid(modal):
		remove_child(modal)
		modal.queue_free()
	modal = null
	town.enabled = not shop_open
	if was_reveal:
		_refresh()

func _toggle_font() -> void:
	font_boost = 2 if font_boost == 0 else 0
	_close_modal()
	remove_child(layout)
	layout.queue_free()
	theme.default_font_size = 19 + font_boost
	_build_layout()
	town.enabled = not shop_open
	_refresh()
	_flash("已切换为大字模式。" if font_boost else "已切换为标准字号。")

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if is_instance_valid(day_cover):
		return
	if event.keycode == KEY_F1:
		_show_help()
	elif event.keycode == KEY_TAB:
		quest_expanded = not quest_expanded
		_update_quest()
	elif event.keycode >= KEY_1 and event.keycode <= KEY_6 and not shop_open:
		_quick_use(event.keycode - KEY_1 + 1)
	elif event.keycode == KEY_ESCAPE:
		if is_instance_valid(modal):
			_close_modal()
		elif shop_open:
			_return_town()
		else:
			_menu()
	elif is_instance_valid(modal) or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	elif event.keycode == KEY_E and not shop_open:
		town.interact()
	elif event.keycode == KEY_B:
		if shop_open and current_page == PAGE_HOME:
			_return_town()
		else:
			_navigate(PAGE_HOME)
	elif event.keycode == KEY_J:
		_navigate(15)
	elif event.keycode == KEY_M:
		_map_menu()
	elif event.keycode == KEY_F and not shop_open:
		_mark_area("ranch")
	elif event.keycode == KEY_H and not shop_open:
		_mark_area("harbor")
	else:
		return
	get_viewport().set_input_as_handled()

func _panel(parent: Node, color: Color = UITheme.PANEL, radius: int = 12, padding: int = 18) -> PanelContainer:
	var p = PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UITheme.box(color, radius, padding))
	parent.add_child(p)
	return p

func _column(parent: Node, gap: int = 12) -> VBoxContainer:
	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box

func _row(parent: Node, gap: int = 10) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row

func _grid(parent: Node, max_columns: int, cell_width: int) -> GridContainer:
	var grid = GridContainer.new()
	grid.columns = max_columns
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	grid.set_meta("max_columns", max_columns)
	grid.set_meta("cell_width", cell_width)
	parent.add_child(grid)
	page_grids.append(grid)
	return grid

func _label(text: String, font_size: int = 18, color: Color = UITheme.PAPER) -> Label:
	var label = Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size + font_boost)
	label.add_theme_color_override("font_color", color)
	return label

func _button(text: String, icon_name: String, action: Callable, primary: bool = false) -> Button:
	var button = Button.new()
	button.text = text
	button.icon = UITheme.icon(icon_name)
	button.custom_minimum_size.y = 44
	button.pressed.connect(action)
	if primary:
		button.add_theme_stylebox_override("normal", UITheme.box(UITheme.ACCENT, 6, 12, Color("3d5234")))
		button.add_theme_stylebox_override("hover", UITheme.box(Color("708c53"), 0, 12))
		button.add_theme_stylebox_override("pressed", UITheme.box(Color("3d593a"), 0, 12))
		for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			button.add_theme_color_override(color_name, UITheme.INK)
	return button

func _icon(icon_name: String, width: int = 22, color: Color = UITheme.GOLD) -> TextureRect:
	var icon = TextureRect.new()
	icon.texture = UITheme.icon(icon_name)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(width, width)
	icon.modulate = color
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

func _hud(parent: Node, icon_name: String, title: String) -> Label:
	var row = _row(parent, 10)
	row.custom_minimum_size.x = 136
	row.add_child(_icon(icon_name, 23))
	var col = _column(row, 2)
	col.add_child(_label(title, 13, UITheme.MUTED))
	var value = _label("", 21)
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	col.add_child(value)
	return value

func _expand(parent: Node) -> void:
	var space = Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(space)

func _section(parent: Node, title: String, icon_name: String, detail: String = "") -> void:
	var row = _row(parent, 10)
	row.add_child(_icon(icon_name))
	row.add_child(_label(title, 21))
	if not detail.is_empty():
		var right = _label(detail, 14, UITheme.MUTED)
		right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(right)

func _stat(parent: Node, icon_name: String, title: String, value: String, detail: String) -> void:
	var box = _column(_panel(parent), 8)
	var heading = _row(box, 10)
	heading.add_child(_icon(icon_name, 22))
	heading.add_child(_label(title, 16, UITheme.MUTED))
	box.add_child(_label(value, 27))
	box.add_child(_label(detail, 13, UITheme.MUTED))

func _task(parent: Node, icon_name: String, title: String, detail: String, page: int) -> void:
	var box = _task_note(parent, icon_name, title, detail)
	box.add_child(_button("前往" + PAGES[page][0], "arrow", func(): _navigate(page)))

func _task_note(parent: Node, icon_name: String, title: String, detail: String) -> VBoxContainer:
	var box = _column(_panel(parent), 10)
	box.add_child(_icon(icon_name, 25))
	box.add_child(_label(title, 19))
	box.add_child(_label(detail, 15, UITheme.MUTED))
	return box

func _note(parent: Node, icon_name: String, title: String, detail: String, color: Color = UITheme.GOLD) -> void:
	var row = _row(_panel(parent, UITheme.PANEL, 10, 16), 16)
	row.add_child(_icon(icon_name, 25, color))
	var text = _column(row, 5)
	text.add_child(_label(title, 17, color))
	text.add_child(_label(detail, 16, UITheme.MUTED))

func _empty(parent: Node, icon_name: String, title: String, detail: String) -> void:
	_note(parent, icon_name, title, detail, UITheme.MUTED)

func _show_help() -> void:
	_confirm("临川行走指南", "WASD / 方向键移动 · Shift 快走\nE 互动 · Shift+E 地块管理 · 1—6 快捷道具\nB 行囊 · M 舆图 · J 图鉴 · Tab 任务\n左键攻击 · 右键格挡 · Space 翻滚 · Q 切武器 · R 灵气战技", "收起指南", func(): pass, "", false)

func _quick_use(slot: int) -> void:
	quick_slot = slot
	if slot in [1,2]:
		if slot == 2: game.combat.swap()
	elif slot == 3:
		if game.life.data.supplies.get("medicine",0)>0:
			_life_act(game.life.use_medicine,"伤药恢复 28 HP。")
			return
		for i in range(game.life.data.bag.size()):
			if game.life.data.bag[i].kind == "fruit":
				_life_act(func(): return game.life.eat_fruit(i), "食用补给，恢复饱食与精力。")
				return
		_flash("行囊里暂时没有食物。", true)
	elif slot in [4, 5, 6]: town.interact()

func _direct_interact(place: Dictionary) -> void:
	var selected = str(place.get("selected", ""))
	var err = ""
	var message = ""
	if selected == "minecart":
		_minecart_menu()
		return
	if selected == "boss_return":
		_travel("market")
		return
	if selected == "boss":
		_boss_menu()
		return
	if selected.begins_with("shrine:"):
		_shrine_menu(int(selected.substr(7)))
		return
	if selected in ["grave","streak_chest"]:
		err = game.combat.retrieve_grave() if selected == "grave" else game.combat.open_streak_chest()
		_flash("战利品已找回。" if err.is_empty() else err, not err.is_empty())
		_refresh()
		return
	if selected.begins_with("camp:"):
		_campfire_menu(int(selected.substr(5)))
		return
	if selected == "shortcut":
		game.life.data.positions[town.region] = [town.player.x, town.player.y]
		err = game.life.unlock_shortcut()
		town.nav = null
		_flash("独木桥落下了，前哨与领主前庭永久贯通。" if err.is_empty() else err, not err.is_empty())
		return
	if selected.begins_with("plot:"):
		if Input.is_physical_key_pressed(KEY_SHIFT):
			_navigate(3)
			return
		err = game.farm.quick_interact(int(selected.substr(5)))
		message = "农庄收成 / 播种完成。"
	elif selected.begins_with("seed:"):
		err = game.wild.forage(int(selected.substr(5)))
		message = game.wild.result
	else:
		err = game.wild.gather(selected)
		message = game.wild.result
	_flash(message if err.is_empty() else err, not err.is_empty())
	if err.is_empty():
		town.gather_feedback(place.door)
		audio.play("cut")
	_refresh()

func _campfire_menu(index: int) -> void:
	game.life.light_campfire(index)
	var box = _confirm("猎人篝火", "点亮的营地永久记录；信鸽带回仓库的收获不会遗落。", "离开营地", func(): pass, "", false)
	var actions = box.get_child(box.get_child_count() - 1)
	box.add_child(_button("烤火休整 · +35 HP / +30 精力", "plus", func(): _close_modal(); _life_act(func(): return game.life.campfire_action(index, "rest"), "休整完成。")))
	box.add_child(_button("信鸽托运本趟战利品", "crate", func(): _close_modal(); _life_act(func(): return game.life.campfire_action(index, "send"), "战利品已安全送到万物行仓库。")))
	box.add_child(_button("返回临川镇口", "shop", func(): _close_modal(); _travel("market")))
	for key in game.life.data.campfires:
		var target: String = key
		box.add_child(_button("传送 · " + _area_name(target.get_slice(":", 0)) + " " + target.get_slice(":", 1), "leaf", func(): _campfire_travel(target)))
	box.move_child(actions, box.get_child_count() - 1)

func _campfire_travel(key: String) -> void:
	var err = game.life.teleport_campfire(key)
	if not err.is_empty(): _flash(err, true); return
	_close_modal()
	town.sync(game.state, true)
	_return_town()
	_refresh()

func _map_destination(area: String) -> void:
	for key in game.life.data.campfires:
		if key.begins_with(area+":"):
			_campfire_travel(key)
			return
	_mark_area("harbor" if area in ["coast", "reef", "abyss", "star"] else area)

func _connect_combat() -> void:
	game.combat.feedback.connect(func(text,point,kind):
		town.combat_feedback(text,point,kind)
		if kind in ["loot","heal"]: _flash(text)
		if kind in ["damage","critical","parry","execution","hurt"]:
			shake_time = .15
			shake_power = 6 if kind in ["critical","parry","execution"] else 2
		if kind in ["swing","parry","execution","hurt","peril"]: audio.play(kind))
	game.combat.rescued.connect(func():
		if not game.bosses.current.is_empty(): game.bosses.current.active = false
		town.sync(game.state,true)
		_return_town()
		_flash("猎户将你送回杏林医院。武器与钱袋保留，四成临时战利品可在遗落碑找回。",true))
	game.bosses.announced.connect(func(text): _flash(text))

func _combat_targets() -> Array:
	var list = game.combat.enemies()
	if game.bosses.current.get("active",false): list.append(game.bosses.current)
	return list

func _aim() -> Vector2:
	if mouse_aim: return town.player.direction_to(town.get_global_mouse_position())
	var best = 180.0
	var direction = town.facing
	for enemy in _combat_targets():
		var to = Vector2(enemy.x,enemy.y)-town.player
		if to.length()<best and to.normalized().dot(town.facing)>.5: direction=to.normalized(); best=to.length()
	return direction

func _combat_attack(charge: float = 0) -> void:
	game.combat.position = town.player
	var result = game.combat.attack(_combat_targets(),_aim(),charge)
	if result.get("stage",0)==3 and not game.combat.weapon().ranged: town.player=town._slide(town.player,game.combat.facing*18)

func _unhandled_input(event: InputEvent) -> void:
	if game == null or shop_open or is_instance_valid(modal) or not town.enabled or town.region not in HabitatPlan.REGIONS: return
	if event is InputEventMouseMotion:
		mouse_aim = true
		return
	game.combat.position = town.player
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				attack_held_at = Time.get_ticks_msec()
				if not game.combat.weapon().ranged: _combat_attack()
			elif game.combat.weapon().ranged or (game.combat.data.main == "hammer" and Time.get_ticks_msec()-attack_held_at >= 750): _combat_attack((Time.get_ticks_msec()-attack_held_at)/1000.0)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed: game.combat.block()
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed: game.combat.swap()
		else: return
	elif event is InputEventKey:
		if event.echo: return
		if event.keycode == KEY_R:
			if event.pressed: game.combat.press_r()
			else: game.combat.release_r(_combat_targets())
		elif not event.pressed: return
		elif event.keycode == KEY_SPACE:
			var direction = Input.get_vector("town_left","town_right","town_up","town_down")
			game.combat.dodge(direction if direction != Vector2.ZERO else town.facing,_combat_targets())
		elif event.keycode == KEY_Q: game.combat.swap()
		elif event.keycode == KEY_K: game.combat.block()
		elif event.keycode == KEY_J: _combat_attack()
		elif event.keycode == KEY_V and game.life.data.mount_unlocked: game.combat.data.mounted=not game.combat.data.mounted
		else: return
	else: return
	get_viewport().set_input_as_handled()

func _boss_menu() -> void:
	var region = town.region
	var info = LifeCatalog.find("bosses",region)
	var box = _confirm(info.name,"进入后结界封锁。生命降至一半时领主会狂暴。胜利宝库含跨系统稀有奖励。","挑战领主",func(): _start_boss(false))
	if game.bosses.data.get(region,{}).get("cleared",false): box.add_child(_button("献祭萤晶矿 · 凶煞模式 +35%", "cut",func(): _close_modal(); _start_boss(true)))

func _start_boss(fierce: bool) -> void:
	var err = game.bosses.start(town.region,fierce)
	if not err.is_empty(): _flash(err,true); return
	town.player = Vector2(1280,680)
	town.nav = null
	game.combat.position = town.player
	_return_town()

func _shrine_menu(index: int) -> void:
	var box = _confirm("山神石龛","选择一个词条，当次冒险生效；回镇后消散。","离开石龛",func(): pass,"",false)
	var actions = box.get_child(box.get_child_count()-1)
	for id in game.combat.shrine_choices(index):
		var key: String = id
		var info = LifeCatalog.find("shrine_buffs",key)
		box.add_child(_button(info.name+" · "+info.description,"leaf",func(): _close_modal(); _life_act(func(): return game.combat.choose_shrine(index,key),"祈福生效。")))
	box.move_child(actions,box.get_child_count()-1)

func _minecart_menu() -> void:
	var box=_confirm("矿道手推车","林溪百味包竣工：免费瞬时往返。","离开矿车站",func():pass,"",false)
	for area in ["market","ranch","wild"]:
		var target: String=area
		box.add_child(_button(_area_name(target),"leaf",func():_close_modal();_travel(target)))
