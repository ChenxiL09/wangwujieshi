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
	["宅契", "shop", "临川宅契 · 万物客栈", "从祖铺前厅到私家万宝馆，逐进扩建。"],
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
var futures_market = "grain"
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
var landmark = Vector2.ZERO
var landmark_area = ""
var landmark_time = 0.0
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
var hud: HBoxContainer
var life_pages: LifePages
var home_pages: HomePages
var farm_pages: FarmPages
var civic_pages: CivicPages
var town_pages: TownPages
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
var presentation: WorldPresentation
var shake_direction = Vector2.RIGHT
var zoom_pulse = 0.0
var mouse_aim = false
var shake_time = 0.0
var shake_power = 0.0
var last_display_cash = -1
var field_started = 0
var field_row = -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.make()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	life_pages = LifePages.new(self)
	home_pages = HomePages.new(self)
	farm_pages = FarmPages.new(self)
	civic_pages = CivicPages.new(self)
	town_pages = TownPages.new(self)
	harbor_pages = HarborPages.new(self)
	audio = GameAudio.new()
	add_child(audio)
	_build_town()
	_build_layout()
	presentation = WorldPresentation.new()
	presentation.world = town
	presentation.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	presentation.sound.connect(audio.play)
	presentation.show_finished.connect(_finish_market)
	add_child(presentation)
	resized.connect(_fit_chrome)
	_fit_chrome.call_deferred()
	new_game(20261113 + randi() % 1000)

func new_game(seed_val: int) -> void:
	landmark_time = 0.0
	var save_directory = game.save.directory if game != null else SaveManager.SAVE_DIR
	game = Game.new(seed_val)
	game.save = SaveManager.new(save_directory)
	game.start_day()
	game.civic.visit("market")
	current_page = PAGE_HOME
	home_view = 0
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
	audio.ambient(town.region,DistrictPlan.light_phase(game.life.data.minute),game.state.today_weather)
	_refresh()
	if not game.life.data.get("controls_seen", false):
		game.life.data["controls_seen"] = true
		toast_queue.push("WASD 移动 · E 互动 · F1 键位指南",false,4)
		presentation.reveal("万物行 · 商会契书", "继债 ¥18,000 · 首期 ¥1,800 · 林口商货被野兽冲散", 4.8, true)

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
	town.travelled.connect(func(destination): _travel(destination, true))
	town.hint_changed.connect(func(text):
		if is_instance_valid(context_label):
			context_label.text = text)
	town.talked.connect(func(text): _flash(text))
	town.footstep.connect(func(): audio.play("step"))
	town.street_sound.connect(func(): audio.play("anvil"))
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
	var act = game.life.chapter()
	var story: String
	var detail: String
	var target: Variant = "wild"
	var paid = int(game.state.get("debt_plan", {}).get("paid", 0))
	var kills = int(game.combat.data.kills)
	if act == 3:
		story = "第三幕 · 万市灯火"
		detail = "六地领主尽破、契书结清、沉星海渊载入图卷。临川大行主，山海任你来去。"
		target = "home"
		if not d.get("festival_seen", false) and town.region in ["market","home"] and not is_instance_valid(modal):
			d["festival_seen"] = true
			d.unique_rewards["linchuan_master"] = true
			d.warehouse.append({"uid":game.life.uid("festival"),"kind":"artifact","species":"linchuan_master","name":"临川大行主金匾","value":0,"rarity":5})
			town.festival_left = 5.0
			town.celebrate()
			presentation.reveal("万市灯火大典", "百业复兴 · 临川大行主", 4.5, true)
	elif act == 2:
		story = "第三幕 · 山海万市"
		var count = HabitatPlan.REGIONS.filter(func(region): return d.unique_rewards.has("mark:" + region)).size()
		detail = "领主 %d/6 · 还债 %s/¥18,000 · 测绘沉星海渊 %d/1" % [count, UITheme.money(paid), int(game.voyage.data.chart.has("star"))]
		target = "harbor"
		for region in ["meadow","wetland","gobi","snow","desert"]:
			if not d.unique_rewards.has("mark:"+region): target = region; break
	elif act == 1:
		story = "第二幕 · 临川重兴"
		var built = d.revival_bundles.values().filter(func(bundle): return bundle.get("complete",false)).size()
		detail = "镇志馆竣工 %d/3 · 累计还款 %s/¥7,000" % [built, UITheme.money(paid)]
		target = 21 if built < 3 else "home"
		if not game.combat.data.weapons.katana.has("gem") and d.warehouse.any(func(item): return item.name == "虎王赤珀原石"):
			detail = "领取赤珀原石，切开后镶入翠影长刀。复兴 %d/3" % built
			target = "home"
	elif kills < 2 and not d.unique_rewards.has("mark:wild"):
		story = "序章 · 林口失货 %d/2" % kills
		detail = "讨伐两只野兽。右键在攻击抵达时弹反，翠玉切线亮起后贴身左键切涨。"
		if town.region == "wild":
			var enemy = game.combat.nearest(game.combat.enemies(), 320, town.player)
			if not enemy.is_empty(): target = {"page":13,"door":Vector2(enemy.x,enemy.y),"title":"林口野兽"}
	elif game.showcase.data.revenue <= 0 and not d.unique_rewards.has("mark:wild"):
		story = "序章 · 暮归开市"
		detail = "返万物行，打开祖产仓库，将收获上架，再到展台敲锣营业。"
		target = "home"
	elif not d.unique_rewards.has("mark:wild"):
		var count = game.bosses.ritual_count("wild")
		story = "第一幕 · 断竹引煞 %d/3" % count
		detail = "沿溪谷支路至北麓前庭。用兵器斩断三根赤竹，击败烬纹虎王。"
		target = "boss" if town.region == "wild" else "wild"
	else:
		story = "第一幕 · 商会首期"
		detail = "万物行展台偿还首期 %s / ¥1,800。" % UITheme.money(paid)
		target = "home"
	if d.sick: detail = "去杏林医院治疗。"; target = 8
	elif d.hunger < 25: detail = "去春来饭店，或按 3 食用行囊补给。"; target = 7
	if not marked_area.is_empty(): story = "追踪 · " + _area_name(marked_area); target = marked_area
	if town.region == "wild" and d.unique_rewards.has("river_rubbing") and not d.wild_discoveries.has("wild:2") and marked_area.is_empty():
		story = "藏宝拓片 · 半沉石兽"
		detail = "循流萤去林口东侧，在半沉石兽旁按 E。"
		target = {"page":13,"door":HabitatPlan.RIVER_CACHE,"title":HabitatPlan.RIVER_CACHE_NAME}
	quest_label.tooltip_text = story + "\n" + detail
	quest_label.text = story + "\n" + detail if quest_expanded else story + "  [Tab]"
	quest_target = target if target is Dictionary else _quest_place(target)
	var goal_key = town.region + str(target)
	if goal_key != previous_goal or (not quest_target.is_empty() and town.guide_page != quest_target.page):
		previous_goal = goal_key
		if not quest_target.is_empty(): _track_quest()

func _quest_place(target: Variant) -> Dictionary:
	if target == null: return {}
	if target is String and target == "home" and town.region == "home": return town.places[0]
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

func _travel(destination: String, cinematic: bool = false) -> void:
	if destination not in HabitatPlan.REGIONS and destination not in ["market", "district", "sea", "home"] and not DistrictPlan.NAMES.has(destination): return
	if game.bosses.current.get("active",false):
		_flash("领主结界未解除。",true)
		return
	if destination in HabitatPlan.REGIONS or destination in ["ranch","civic","harbor"]:
		if not game.life.is_unlocked(destination):
			_flash(game.life.lock_reason(destination),true)
			return
	if cinematic and not presentation.crossing:
		town.enabled = false
		game.combat.cancel_input()
		presentation.cross(func():
			_travel(destination)
			town.enabled = false,
			func(): town.enabled = not shop_open and not is_instance_valid(modal))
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
	if origin in HabitatPlan.REGIONS and destination not in HabitatPlan.REGIONS:
		game.life.data.warehouse.append_array(game.combat.data.expedition_bag)
		game.combat.data.expedition_bag.clear()
		game.combat.data.shrine_buffs.clear()
		game.combat.data["meal"] = ""
		game.wild.clear_heat()
	if origin != destination:
		game.combat.reset_transient()
		game.projectiles.shots.clear()
	game.life.data.region = destination
	game.life.data.selected = ""
	if destination == marked_area: marked_area = ""
	game.civic.visit(destination)
	town.sync(game.state, true)
	_return_town()
	_refresh()
	if escort and destination == "harbor": _flash(game.voyage.data.logs[0])
	if origin != destination:
		audio.ambient(destination,DistrictPlan.light_phase(game.life.data.minute),game.state.today_weather)
		var caption = {"wild":"溪谷双桥 · 左键挥斩，右键弹反", "harbor":"船坞改装 · 航运商会", "sea":"左键鱼叉 · 右键舷炮 · R 声呐"}.get(destination, game.state.today_weather)
		presentation.reveal(_area_name(destination), caption, 1.8)

func _life_act(action: Callable, message: String) -> void:
	var err: String = action.call()
	_flash(message if err.is_empty() else err, not err.is_empty())
	if err.is_empty(): town.celebrate()
	_refresh()

func _reveal_landmark(point: Vector2, title: String, subtitle: String) -> void:
	landmark = point
	landmark_area = town.region
	landmark_time = 3.0
	presentation.reveal(title,subtitle,landmark_time,true)
	var flourish = create_tween()
	flourish.tween_interval(.5)
	flourish.tween_callback(func():
		if town.region == landmark_area: town.celebrate(Color("f4c872"),point))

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
		zoom_pulse = move_toward(zoom_pulse, 0, delta * .48)
		var base_zoom = ((.9 if town_view.size.y < 760 else 1.12) if boss_fight else (1.48 if town.region == "sea" else (1.65 if DistrictPlan.NAMES.has(town.region) else 2.0)))
		if town.region=="home" and game.life.home.tier()>1: base_zoom = 1.40 if game.life.home.tier()>=3 else 1.57
		town_camera.zoom = Vector2.ONE * base_zoom * (1.0 + (0.0 if less_motion else zoom_pulse))
		var extent = (town_view.size / town_camera.zoom / 2).min(bounds / 2)
		var padding = Vector2(0, 52 if town.region in HabitatPlan.REGIONS else 12)
		var focus_position = (town.player + Vector2(0, 20)).clamp(extent - padding, bounds - extent + padding)
		landmark_time = maxf(0.0,landmark_time-delta)
		if landmark_time > 0 and town.region == landmark_area and not less_motion:
			var pan = smoothstep(0,.53,minf(3-landmark_time,landmark_time))
			var focus = (landmark-Vector2(0,35)).clamp(extent-padding,bounds-extent+padding)
			focus_position = focus_position.lerp(focus,pan)
		if boss_fight:
			var b = game.bosses.current
			focus_position = HabitatPlan.BOSS_CENTER.lerp(town.player + Vector2(0,-76), .36)
			if b.state == "entrance" and not less_motion:
				focus_position = focus_position.lerp(Vector2(b.x,b.y-70), 1 - clampf(b.timer / 1.6, 0, 1))
		elif town.region == "sea":
			var king = game.sea.king()
			if not king.is_empty():
				var at = Vector2(king.x,king.y)
				if at.distance_to(town.player) < 600: focus_position = focus_position.lerp(at,.37)
		shake_time = maxf(0,shake_time-delta)
		var tremor = shake_direction * cos(town.elapsed*84) + shake_direction.orthogonal() * .28 * sin(town.elapsed*98)
		var shake = tremor * shake_power * minf(1,shake_time*7) if not less_motion else Vector2.ZERO
		town_camera.position = (focus_position * 2).round() / 2 + shake
		town_labels.visible = not shop_open and not is_instance_valid(modal)
		town_labels.font_boost = font_boost
	if game != null: _update_life_hud()
	if game == null or DisplayServer.get_name() == "headless" or not get_window().has_focus(): return
	if is_instance_valid(modal) or game.state.phase != "operate": return
	life_tick += delta
	if life_tick < 1: return
	game.life.advance(life_tick * 0.6)
	life_tick = 0
	audio.ambient(town.region,DistrictPlan.light_phase(game.life.data.minute),game.state.today_weather)
	_update_life_hud()
	_update_quest()

func _update_life_hud() -> void:
	if game == null or body_label == null: return
	var d = game.life.data
	body_label.text = "●"
	body_label.tooltip_text = "饱食 %d / 100" % d.hunger
	body_label.modulate = Color(UITheme.RED,.65+.35*sin(town.elapsed*4)) if d.hunger < 25 and not less_motion else (UITheme.RED if d.hunger<25 else UITheme.INK)
	var minutes = mini(int(d.minute), 1439)
	day_label.text = "第 %d 天 · %02d:%02d" % [game.state.day,minutes/60,minutes%60]
	var place = ("临川 · 河岸街" if town.player.y > 350 else ("临川 · 水井广场" if town.player.y > 210 else "临川 · 商街")) if d.region == "market" else _area_name(d.region)
	street_label.text = "%s · %02d:%02d" % [place, int(minutes / 60), minutes % 60]
	hp_bar.value = d.health
	qi_bar.value = d.get("combat", {}).get("qi", 0)
	energy_bar.max_value = game.life.home.energy_cap()
	energy_bar.value = d.energy
	hp_bar.tooltip_text = "HP %d / 100" % d.health
	qi_bar.tooltip_text = "灵气 %d / 100" % qi_bar.value
	energy_bar.tooltip_text = "精力 %d / %d" % [d.energy,energy_bar.max_value]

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
	row.add_child(_button("动效：" + ("轻柔" if less_motion else "完整"), "leaf", func(): less_motion = not less_motion; town.less_motion = less_motion; presentation.short_motion = less_motion; _close_modal(); _menu()))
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
	var hot = "grain"
	for id in FuturesSystem.MARKETS:
		if absf(game.futures.market_index(id).get("daily_change",0)) > absf(game.futures.market_index(hot).get("daily_change",0)): hot = id
	var quote = game.futures.market_index(hot)
	var demand = "春来招牌  ·  稀有鲜鱼及山野食材 ×2.2–3.5" if game.life.is_unlocked("night_market") else "春来饭店  ·  热饭补充精力，带好伤药再出城"
	var report = "野外  ·  竹溪雨生竹荪" if game.state.today_weather in ["降雨","暴雨"] else "野外  ·  清晨采种双倍，入夜战利品溢价"
	if game.state.today_weather == "寒潮": report = "雪松岭  ·  寒潮抬高星辉异兽出现率"
	var upcoming = game.festivals.upcoming()
	if not upcoming.is_empty():
		var first: Dictionary = upcoming[0]
		var event_name: String = FestivalSystem.EVENTS[first.id][0]
		if first.id == "feast": event_name = FestivalSystem.THEMES[FestivalSystem.feast_theme(first.day)]
		report = "盛会  ·  第 %d 天 %s" % [first.day,event_name]
	presentation.gazette = ["行情  ·  %s %+.1f%%" % [FuturesSystem.MARKETS[hot],100*(quote.open/maxf(quote.prev_close,1)-1)],demand,report]
	presentation.gazette_left = 4.1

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
	hud.visible = not shop_open and town.region != "sea"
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
	town.museum_ready = game.civic.has_bundle_supply()
	_update_life_hud()
	_update_quest()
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
	if not str(system).is_empty() and not game.life.is_unlocked(system) and not (page==1 and town.region=="home" and game.life.home.tier()>=2):
		_flash(game.life.lock_reason(system),true)
		return
	if is_instance_valid(modal):
		return
	game.combat.cancel_input()
	game.sea.harpoon_charge = -1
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
	if town.region!="home": tabs.add_child(_button("逛摊选料", "stone", func(): jade_view = 0; _refresh(), jade_view == 0))
	else: jade_view = 1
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
		if not item.get("sold",false): box.add_child(_button("上灯看皮壳","eye",func():town_pages.lamp(item)))
		box.add_child(_label("购入后余额 " + UITheme.money(game.state.cash - item.price), 14, UITheme.MUTED))
		_disabled_note(box, buy)
	else:
		var row = _row(box)
		if not item.cut:
			var ties = game.civic.data.relationships.get("lao_zhou",{})
			var free = CivicSystem.hearts_for(game.state,"lao_zhou") >= 3 and int(ties.get("wipe_day",0)) != int(game.state.day)
			_action(row, "老周赠照" if free else "擦窗检测", "eye", func(): _act("擦窗观察完成。", func(): return game.jade.inspect(index, "wipe", game.synergy.observation_bonus_available())), 0 if free else game.state.cfg.jade.inspect_fee, 1)
			_action(row, "专业检测", "relic", func(): _act("专业检测完成。", func(): return game.jade.inspect(index, "pro", game.synergy.observation_bonus_available())), game.state.cfg.jade.pro_inspect_fee, 1)
			row = _row(box)
			_action(row, "切割揭晓", "cut", func(): _cut_stone(index), 0, 1, true)
			row.add_child(_button("压灯","eye",func():town_pages.lamp(item)))
		_action(row, "出售", "coin", func(): _act("已出售翡翠成品。" if item.cut else "已出售原石。", func(): return game.jade.sell(index)), 0, 1, item.cut)
		if item.cut and item.get("hidden",{}).get("quality",0) >= 3:
			life_pages._button(box,"镶入翠影长刀 · 居合翡翠波",func(): _life_act(func(): return game.combat.socket_jade(index),"翡翠入槽，居合追加翡翠波。"),0,
				"太刀须达二阶" if game.combat.data.weapons.katana.tier < 2 else "")
			if game.combat.data.weapons.get("daggers",{}).get("tier",0) >= 2:
				life_pages._button(box,"镶入寒鸦双刃 · 引爆霜纹回血",func(): _life_act(func(): return game.combat.socket_jade(index,"daggers"),"双刃已镶玉，引爆霜纹回复健康。"))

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
	var ids = FuturesSystem.MARKETS.keys()
	life_pages._tabs(FuturesSystem.MARKETS.values(),ids.find(futures_market),func(i): futures_market = ids[i])
	var g: Dictionary = game.futures.market_index(futures_market)
	var cfg: Dictionary = game.state.cfg.futures
	var quote_grid = _grid(content, 2, 450)
	var quote = _column(_panel(quote_grid), 12)
	quote.add_child(_label(FuturesSystem.MARKETS[futures_market]+" · 当前报价", 16, UITheme.MUTED))
	quote.add_child(_label("%.2f 点" % (g.close / 100.0), 34, UITheme.GOLD))
	var previous = _previous_close() if futures_market == "grain" else float(g.prev_close)
	quote.add_child(_label("相对昨收 %+.2f%%  ·  今开 %.2f 点" % [(g.close / maxf(1, previous) - 1) * 100, g.open / 100.0], 16, UITheme.GREEN))
	var chart = MarketChart.new()
	chart.values = g.history.duplicate()
	if game.state.phase != "report":
		chart.values.append(g.close)
	quote.add_child(chart)
	if futures_market == "grain":
		quote.add_child(_label("供给 %.0f / 需求 %.0f · 天气与订单共同影响行情" % [g.supply, g.demand], 15, UITheme.MUTED))
	else:
		quote.add_child(_label("领主讨伐与海货成交影响次日开盘。",15,UITheme.MUTED))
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
		var market = futures_market
		_confirm("确认这笔仓位", "%s · %s %d 手 · %d 天\n%s\n平仓与补保证金不消耗行动。" % [FuturesSystem.MARKETS[market],"做多" if direction == "long" else "做空", count, days, preview.text], "确认开仓", func(): _act("已开仓：%s %d 手。" % ["多头" if direction == "long" else "空头", count], func(): return game.futures.open_position(direction, count, days, market))), true)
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
	var market: String = pos.get("market","grain")
	head.add_child(_label("%s · %s %d 手" % [FuturesSystem.MARKETS[market],"多头" if pos.side == "long" else "空头",pos.lots],20))
	_expand(head)
	var risk = game.futures.risk_status(pos)
	head.add_child(_label("风险 · " + risk.level, 16, UITheme.GREEN if risk.level == "正常" else UITheme.RED))
	var current = game.futures.index_price(market)
	var pnl = pos.lots * pos.multiplier * (current - pos.entry) * (1 if pos.side == "long" else -1)
	box.add_child(_label("开仓 %.2f 点  →  现价 %.2f 点    累计盈亏 %s" % [pos.entry / 100.0, current / 100.0, UITheme.money(pnl, true)], 17, UITheme.GREEN if pnl >= 0 else UITheme.RED))
	box.add_child(_label("保证金 %s · 权益 %s · 维持线 %s · 第 %d 天到期" % [UITheme.money(pos.margin), UITheme.money(risk.equity), UITheme.money(risk.maintenance), pos.expiry_day], 15, UITheme.MUTED))
	var buttons = _row(box)
	var pos_id = str(pos.id)
	_action(buttons, "补保证金 ¥100", "plus", func(): _act("已补保证金 ¥100。", func(): return game.futures.add_margin(pos_id, 10000)), 10000, 0)
	_action(buttons, "平仓", "check", func(): _act("已平仓，剩余权益已返回现金。", func(): return game.futures.close_position(pos_id)), 0, 0, true)

func _page_daily() -> void:
	var visitors: Dictionary = game.life.home.data.visitors
	if int(visitors.get("day",0))==int(game.state.day):
		_note(content,"book","万宝馆游客留言簿","接待 %d 位 · 门票 %s · 热门打卡点 %s\n%s" % [visitors.count,UITheme.money(visitors.cash),visitors.favorite,visitors.quote])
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
	reveal.rush_offer = game.jade.urgent_offer(item) if game.jade.hot_cut(item) else 0
	reveal.less_motion = less_motion
	reveal.sound.connect(func(cue):
		audio.play(cue)
		if cue == "reveal" and reveal.rush_offer > 0:
			town.gem_crowd = 3.5
			town.celebrate(Color("9ee9bc")))
	reveal.collected.connect(func(): _close_modal(); _flash("切割完成，成品已收进行囊。"))
	reveal.sold_to_guest.connect(func():
		var sale_error = game.jade.sell(index,true)
		_close_modal()
		_flash("急客现结 "+UITheme.money(reveal.rush_offer) if sale_error.is_empty() else sale_error,not sale_error.is_empty())
		_refresh())
	modal = reveal
	add_child(modal)

func _advance() -> void:
	if game.state.phase == "report": _on_next_day()
	else: _on_end_day()

func _on_end_day() -> void:
	if game.state.phase == "report": return
	var shelter = "今晚暂宿营地：恢复 75 精力，健康减少 6。" if game.life.house().is_empty() else "回家休息。恢复精力，饱食充足时改善健康。"
	if game.bosses.current.get("active", false):
		_flash("领主结界未解除，无法休息。", true)
		return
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
	town.sleeping = false
	_return_town()
	_refresh()
	var election = " 镇务所已可召开议事会。" if game.life.is_unlocked("civic") and game.civic.election_error().is_empty() else ""
	_flash("第 %d 天，新的生活开始了。" % game.state.day + election + game.life.data.notice)
	_dawn()
	var dream: String = game.life.home.data.dream
	if not dream.is_empty(): presentation.reveal("晨间吉梦",EstateSystem.DREAMS[dream],3.4)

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
	landmark_time = 0.0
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
	audio.ambient(town.region,DistrictPlan.light_phase(game.life.data.minute),game.state.today_weather)
	_refresh()
	if not game.showcase.data.open_market.is_empty():
		var session: Dictionary = game.showcase.data.open_market
		town.enabled = false
		town.market_anchor = DistrictPlan.FESTIVAL_SPOTS.auction if session.festival else HomePlan.stations(game.life.data)[0].door
		presentation.bid_show(session.lots,game.showcase.close_lot,session.festival)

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
	game.combat.cancel_input()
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
		if town.region == "home": _quick_display()
		else: _mark_area("ranch")
	elif event.keycode == KEY_T and town.region=="home" and not shop_open:
		_start_furniture()
	elif event.keycode == KEY_N:
		town_pages.calendar()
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
	_confirm("临川行走指南", "WASD 移动 · Shift 快走 · E 互动 · Tab 主线\n临川  N 盛会日历 · 祖铺 F 托运 · 靠近驿铃按 E 候时\n农庄  短按左键整行收割 · 按住左键浇水\n荒野  左键挥斩 / 蓄力 · 右键弹反 · Space 翻滚 / 看破\nQ 切兵器 · R 灵气战技 · G 投放诱饵\n海上  左键鱼叉 · 右键舷炮 · Space 甩尾 · R 声呐\nQ 切弹种 · C 货舱 · H 指路返航", "收起指南", func(): pass, "", false)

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
	if selected.begins_with("home:"):
		home_pages.interact(selected)
		return
	var err = ""
	var message = ""
	if selected.begins_with("stock:"):
		var id = selected.get_slice(":",1)
		var result = game.ranch.pet(id)
		_flash("它安静地蹭了蹭你的手心。" if result.is_empty() else result,not result.is_empty())
		if result.is_empty(): town.animal_affection[id] = 1.4
		return
	if selected.begins_with("npc:"):
		town_pages.contact(selected.get_slice(":",1))
		return
	if selected == "town_bell":
		town_pages.bell()
		return
	if selected.begins_with("festival:"):
		town_pages.festival(selected.get_slice(":",1))
		return
	if selected.begins_with("salvage:"):
		_salvage(int(selected.get_slice(":",1)))
		return
	if selected.begins_with("sea_rite:"):
		err = game.sea.ritual(int(selected.get_slice(":",1)))
		if not err.is_empty(): _flash(err,true)
		return
	if selected == "rescue" and town.region == "sea":
		_flash(game.sea.false_rescue(),true)
		return
	if selected == "sea_trader":
		var box = _confirm("无名黑市船","船家愿以一份沉水雷阵，换一件至少值 ¥260 的舱内海货。","离船",func(): pass,"",false)
		for i in range(game.voyage.data.sea_hold.size()):
			var item: Dictionary = game.voyage.data.sea_hold[i]
			if item.value < 26000: continue
			var index = i
			box.add_child(_button("交换 · "+item.name,"crate",func():
				_close_modal()
				_life_act(func(): return game.sea.trade(index),"沉水雷阵已装上船尾。")))
		return
	if place.get("guide",false):
		var leads = game.wild.follow_guide(selected)
		if leads.is_empty(): _flash("投喂需要一颗浆果，每只引路异兽只领一次。",true)
		else:
			town.guide(13,leads.point,HabitatPlan.SECRETS[town.region])
			_flash(leads.name+"衔走浆果，留下了通往秘境的线索。")
		return
	if selected == "wayfarer":
		_life_act(game.wild.wayfarer,"货郎以估值 1.3 倍收货，另送两粒野生种子。")
		return
	if selected == "rubbing":
		town.guide(13,HabitatPlan.secret_sites(town.region)[1],"商碑所指的石窖")
		_flash("碑文末句刻着两道岩缝。顺石缝的方向，旧商道就在北边。")
		return
	if selected == "minecart":
		_minecart_menu()
		return
	if selected == "boss_return":
		_travel("market", true)
		return
	if selected == "boss" or selected.begins_with("ritual:"):
		_land_ritual(place)
		return
	if selected.begins_with("secret:"):
		_find_secret(place)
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
		_flash("近路已打开，前哨与领主前庭永久贯通。" if err.is_empty() else err, not err.is_empty())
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
	box.add_child(_button("信鸽托运 · 清空宝气热度", "crate", func(): _close_modal(); _life_act(func(): return game.life.campfire_action(index, "send"), "战利品已安全送到万物行仓库。")))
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
	if DistrictPlan.BELLS.has(area) and game.civic.bundle_complete("forest") and int(game.civic.data.visits.get(area,0)) > 0:
		_close_modal()
		_travel(area,true)
		return
	for key in game.life.data.campfires:
		if key.begins_with(area+":"):
			_campfire_travel(key)
			return
	_mark_area("harbor" if area in ["coast", "reef", "abyss", "star"] else area)

func _connect_combat() -> void:
	game.combat.feedback.connect(func(message, point, kind):
		town.combat_feedback(message,point,kind)
		if kind in ["loot","heal"]:
			_flash(message)
			_update_quest()
		if kind == "appraisal": audio.play("coin")
		if kind in ["hurt","peril"]: audio.play(kind))
	game.combat.effect.connect(_combat_effect)
	game.combat.rescued.connect(func():
		if not game.bosses.current.is_empty(): game.bosses.current.active = false
		town.sync(game.state,true)
		_return_town()
		_flash("猎户将你送回杏林医院。遗落碑可找回四成收获。",true))
	game.bosses.announced.connect(func(message):
		_flash(message)
		town.nav = null
		_update_quest())
	game.bosses.moment.connect(func(title, subtitle, length):
		presentation.reveal(title, subtitle, length, true)
		audio.play("quake"))
	town.sea = game.sea
	if game.life.data.region == "sea" and game.voyage.data.active: game.sea.enter()
	game.sea.notice.connect(func(message): _flash(message))
	game.sea.effect.connect(func(cue, point):
		town.sea_view.effect(cue,point)
		if cue == "cannon" or game.sea.impact_time > 0:
			shake_time = .17
			shake_power = 5
			shake_direction = game.sea.heading
		audio.play("hit" if cue == "splash" else cue))
	game.sea.encounter.connect(func(title, subtitle):
		presentation.reveal(title,subtitle,1.7,true)
		audio.play("cannon"))

func _combat_effect(kind: String, point: Vector2, direction: Vector2, strength: int) -> void:
	town.vfx.trigger(kind, point, direction, strength)
	match kind:
		"katana","daggers","hammer","rising","iaido","arrow","star_arrow","gun","quake","quake_perfect":
			audio.play("quake" if kind.begins_with("quake") else ("cannon" if kind == "gun" else "swing"), strength)
			_land_strike(kind, point, direction)
		"hit","break","execution","parry":
			audio.play(kind)
			shake_time = .14
			shake_direction = direction if direction != Vector2.ZERO else Vector2.RIGHT
			shake_power = maxf(shake_power if zoom_pulse > .03 else 0, 5 if kind != "hit" else 2 + strength)
			if kind in ["break","execution","parry"]: zoom_pulse = .14
			if kind == "execution": presentation.finish_time = .45
		"charge": audio.play("charge", strength)

func _combat_targets() -> Array:
	var list = game.combat.enemies()
	if game.bosses.current.get("active",false):
		return [] if game.bosses.current.state == "entrance" else [game.bosses.current]
	return list

func _aim() -> Vector2:
	if mouse_aim: return town.player.direction_to(town.get_global_mouse_position())
	var best = 180.0
	var direction = town.facing
	for enemy in _combat_targets():
		var to = Vector2(enemy.x,enemy.y)-town.player
		if to.length()<best and to.normalized().dot(town.facing)>.5: direction=to.normalized(); best=to.length()
	return direction

func _input(event: InputEvent) -> void:
	if presentation == null: return
	if town.furniture_edit and _furniture_input(event): return
	if presentation.gazette_left > 0:
		if (event is InputEventMouseButton and event.pressed and presentation.gazette_rect().has_point(event.position)) or (event is InputEventKey and event.pressed and event.keycode == KEY_SPACE):
			presentation.gazette_left = 0
			get_viewport().set_input_as_handled()
			return
	if not presentation.auction.is_empty():
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_SPACE,KEY_ESCAPE]: presentation.dismiss_auction()
			elif presentation.decision_open() and event.keycode in [KEY_E,KEY_F,KEY_ENTER]: presentation.choose_bid(event.keycode == KEY_F)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and presentation.decision_open():
			for raise in [false,true]:
				if presentation.offer_button(raise).has_point(event.position): presentation.choose_bid(raise); break
		get_viewport().set_input_as_handled()
	elif presentation.crossing:
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if game == null or shop_open or is_instance_valid(modal) or not town.enabled or game.state.phase != "operate": return
	if town.region == "ranch":
		_farm_input(event)
		return
	if town.region == "sea":
		_sea_input(event)
		return
	if town.region=="home":
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			var near = town.fixtures().any(func(f): return f.uid=="dummy" and town.player.distance_to(HomePlan.access(f))<76)
			if near: home_pages.practice()
		return
	if town.region not in HabitatPlan.REGIONS or (game.bosses.current.get("active",false) and game.bosses.current.get("state","") == "entrance"): return
	if event is InputEventMouseMotion:
		mouse_aim = true
		return
	var c = game.combat
	c.position = town.player
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed: c.begin_attack(_combat_targets(), _aim())
			else: c.release_attack(_combat_targets(), _aim())
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed: c.request_action("block", town.facing, _combat_targets())
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed: c.swap()
		else: return
	elif event is InputEventKey:
		if event.echo: return
		if event.keycode == KEY_R:
			if event.pressed: c.press_r()
			else: c.release_r(_combat_targets())
		elif not event.pressed: return
		elif event.keycode == KEY_SPACE:
			var direction = Input.get_vector("town_left","town_right","town_up","town_down")
			c.request_action("dodge", direction if direction != Vector2.ZERO else town.facing, _combat_targets())
		elif event.keycode == KEY_Q: c.swap()
		elif event.keycode == KEY_K: c.request_action("block", town.facing, _combat_targets())
		elif event.keycode == KEY_G: _life_act(func(): return game.wild.trail_bait(town.player + town.facing * 35), "诱饵已放下，退开等小兽靠近。")
		elif event.keycode == KEY_V and game.life.data.mount_unlocked: c.data.mounted = not c.data.mounted
		else: return
	else: return
	get_viewport().set_input_as_handled()

func _farm_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT): return
	if event.pressed:
		field_row = -1
		var reach = 122.0
		var pointer = town.get_global_mouse_position()
		for i in range(int(game.farm.data.unlocked)):
			var plot = DistrictPlan.plot(i)
			var distance = town.player.distance_to(plot.get_center())
			if distance >= reach: continue
			field_row = floori(i/4.0)
			if plot.has_point(pointer): break
			reach = distance
		field_started = Time.get_ticks_msec()
		return
	if field_row < 0: return
	var water = Time.get_ticks_msec()-field_started >= 300
	var count = game.farm.water_row(field_row) if water else game.farm.harvest_row(field_row)
	if count > 0:
		for i in range(4):
			var at = DistrictPlan.plot(field_row*4+i).get_center()
			if water:
				for j in range(4): town.particles.append({"p":at,"v":Vector2((j-2)*20,-36-j*4),"life":.42,"color":Color("8edfd6")})
			else: town.gather_feedback(at)
		audio.play("charge" if water else "swing")
		_flash(("水花四溅 · 浇过 %d 块地" if water else "一镰齐收 · 收获 %d 块地")%count)
	field_row = -1
	get_viewport().set_input_as_handled()

func _start_furniture() -> void:
	if game.life.home.tier()<2:
		_flash("临川两进宅修缮完成后，可按 T 进入网格布置。")
		return
	if town.region not in ["market","home","civic","ranch","harbor"]:
		_flash("回城后去展馆整理陈列。",true)
		return
	if town.region != "home": _travel("home")
	_return_town()
	town.furniture_edit = true
	town.enabled = false
	_flash("左键拖动 · 右键旋转 · Shift+右键收回 · T 或 Esc 退出")

func _furniture_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE,KEY_T]:
		town.furniture_edit = false
		town.fixture_drag.clear()
		town.enabled = true
	elif event is InputEventMouseMotion:
		town.fixture_cursor = town.get_global_transform_with_canvas().affine_inverse() * event.position
	elif event is InputEventMouseButton:
		var at = town.get_global_transform_with_canvas().affine_inverse() * event.position
		var err = ""
		if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed: err = town.rotate_fixture(at,event.shift_pressed)
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed: town.pick_fixture(at)
			else: err = town.drop_fixture(at)
		if not err.is_empty(): _flash(err,true)
	else: return false
	get_viewport().set_input_as_handled()
	return true

func _sea_input(event: InputEvent) -> void:
	if not game.voyage.data.active: return
	var sea = game.sea
	sea.at = town.player
	var aim = town.player.direction_to(town.get_global_mouse_position())
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed: sea.begin_bow()
			else: sea.release_bow(aim)
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT: sea.broadside(aim)
		else: return
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE: sea.drift(Input.get_vector("town_left","town_right","town_up","town_down"))
			KEY_Q: sea.switch_ammo()
			KEY_R: sea.ping()
			KEY_C:
				game.life.data.selected = "hold"
				_navigate(19)
			_: return
	else: return
	get_viewport().set_input_as_handled()

func _salvage(index: int) -> void:
	if is_instance_valid(modal) or town.region != "sea" or not game.voyage.data.active: return
	if game.voyage.data.sea_hold.size() >= game.voyage.salvage_capacity():
		_flash("船舱已满。按 C 查看货舱，或按 H 指路返航。",true)
		return
	var ring = SalvageRing.new()
	if game.life.home.has_set("sea"): ring.gold += Vector2(-.02125,.02125)
	modal = ring
	town.enabled = false
	add_child(ring)
	ring.landed.connect(func(perfect):
		var err = game.sea.salvage(index,perfect)
		_close_modal()
		if not err.is_empty(): _flash(err,true))
	ring.abandoned.connect(_close_modal)

func _land_ritual(place: Dictionary) -> void:
	var region = town.region
	var prior: Dictionary = game.bosses.data.get(region, {})
	if prior.get("cleared",false):
		var box = _confirm(BossSystem.STAGES[region], "献祭 1 萤晶矿，重新挑战已破领主。", "复战", func(): _start_boss(false))
		box.add_child(_button("凶煞模式 · +35% 生命与攻势", "cut", func(): _close_modal(); _start_boss(true)))
		return
	if region == "wild":
		_flash("用左键斩断赤竹  %d / 3" % game.bosses.ritual_count(region))
		return
	if region == "desert":
		var marks = HabitatPlan.REGIONS.filter(func(id): return id != "desert" and game.life.data.unique_rewards.has("mark:"+id)).size()
		if marks < 5:
			_flash("古天平仍沉寂。共鸣需要其他五地领主印记 %d / 5。" % marks,true)
			return
	var points = HabitatPlan.ritual_sites(region)
	var index = points.find(place.door)
	if index < 0: return
	_complete_ritual(index, place.door)

func _complete_ritual(index: int, at: Vector2) -> void:
	var region = town.region
	if not game.bosses.activate_ritual(region, index): return
	audio.play("break")
	town.vfx.trigger("break", at - Vector2(0,22), Vector2.RIGHT, 3)
	var count = game.bosses.ritual_count(region)
	var total = HabitatPlan.ritual_sites(region).size()
	if count == total: _start_boss.call_deferred(false)
	else:
		_flash("%s  %d / %d" % [HabitatPlan.RITUALS[region], count, total])
		_update_quest()

func _land_strike(kind: String, point: Vector2, direction: Vector2) -> void:
	var region = town.region
	if region not in HabitatPlan.REGIONS: return
	if game.bosses.current.get("active",false):
		game.bosses.strike_prop(region, game.combat, point, direction)
		return
	var reach = 138.0 if kind in ["quake","quake_perfect","iaido"] else 100.0
	if kind in ["arrow","star_arrow"]: reach = 235.0
	if region == "wild" and not game.bosses.data.get("wild",{}).get("cleared",false) and game.life.is_unlocked("wild_boss"):
		var points = HabitatPlan.ritual_sites(region)
		var closest = -1
		var distance = reach
		for i in range(points.size()):
			var at: Vector2 = points[i]
			if i in game.life.data.boss_rituals.get(region, []): continue
			if point.distance_to(at) >= distance or point.direction_to(at).dot(direction) < .30: continue
			closest = i
			distance = point.distance_to(at)
		if closest >= 0: _complete_ritual(closest, points[closest])
	var traps = HabitatPlan.hazards(region)
	for i in range(traps.size()):
		var at: Vector2 = traps[i]
		if point.distance_to(at) > reach or point.direction_to(at).dot(direction) < .60 or not game.wild.trigger_hazard(i): continue
		for enemy in game.combat.enemies():
			if at.distance_to(Vector2(enemy.x,enemy.y)) < 158:
				game.combat.damage_enemy(enemy,28,54,direction)
				enemy.stun = maxf(enemy.stun,1.35)
		town.vfx.trigger("quake",at,direction,2)
		_flash(HabitatPlan.HAZARDS[region]+" · 掀翻附近野兽")
	for site in town.places:
		var selected: String = site.get("selected","")
		if selected not in ["ore","wood"] or point.distance_to(site.door) > reach or point.direction_to(site.door).dot(direction) < .45: continue
		if game.wild.gather(selected,true).is_empty():
			town.gather_feedback(site.door)
			_flash(game.wild.result)
		return

func _start_boss(fierce: bool) -> void:
	var err = game.bosses.start(town.region,fierce)
	if not err.is_empty():
		_flash(err,true)
		return
	game.combat.reset_transient()
	town.player = Vector2(1280, 663)
	if not HabitatPlan.in_arena(town.region, town.player): town.player.y = 621
	game.life.data.positions[town.region] = [town.player.x,town.player.y]
	town.nav = null
	game.combat.position = town.player
	_return_town()

func _find_secret(place: Dictionary) -> void:
	var index = int(place.selected.get_slice(":",1))
	var key = town.region + ":" + str(index)
	if game.life.data.wild_discoveries.has(key):
		_flash("这一处秘境已探查。",true)
		return
	if not game.life.guard().is_empty(): return
	game.life.data.wild_discoveries[key] = game.state.day
	game.wild.add_heat(20)
	if index == 0:
		game.combat.data.expedition_bag.append(game.bosses._rough(HabitatPlan.SECRETS[town.region]+"原石",16000+game.wild.heat_level()*4500,3))
		_flash("石缝里藏着一块温润原石，已装进远征行囊。")
	elif index == 1:
		game.combat.hp += 24
		game.life.data.energy = minf(100,game.life.data.energy+34)
		_flash("背风石窖 · 清泉恢复 24 健康与 34 精力。")
	else:
		game.combat.data.expedition_bag.append(game.bosses._rough("溪藏翠砂皮",68000,4))
		_flash("拓片对上了石兽的纹路。窖里有一块溪藏翠砂皮。")
		_update_quest()
	town.celebrate(Color("a5e5ca"))

func _quick_display() -> void:
	var sent = game.combat.data.expedition_bag.size()
	game.life.data.warehouse.append_array(game.combat.data.expedition_bag)
	game.combat.data.expedition_bag.clear()
	var listed = game.showcase.quick_display()
	_flash("托运 %d 件 · 自动上架 %d 件高品相奇货。"%[sent,listed])
	_refresh()

func _open_market(festival: bool = false) -> void:
	if (not festival and town.region not in ["market","home"]) or (festival and town.region != "civic"):
		_flash("到万物行或镇务广场的拍卖台开市。",true)
		return
	var err = game.showcase.prepare_market(festival)
	if not err.is_empty():
		_flash(err,true)
		return
	if not festival and town.region != "home": _travel("home")
	_return_town()
	town.enabled = false
	town.market_anchor = (DistrictPlan.FESTIVAL_SPOTS.auction if festival else HomePlan.stations(game.life.data)[0].door)
	presentation.bid_show(game.showcase.data.open_market.lots,game.showcase.close_lot,festival)

func _finish_market() -> void:
	game.showcase.finish_market()
	_return_town()
	_flash("收市，成交与入账明细已记在万物行。")
	_refresh()

func _shrine_menu(index: int) -> void:
	var box = _confirm("山神石龛","选择一个词条，当次冒险生效；回镇后消散。","离开石龛",func(): pass,"",false)
	var actions = box.get_child(box.get_child_count()-1)
	for id in game.combat.shrine_choices(index):
		var key: String = id
		var info = LifeCatalog.find("shrine_buffs",key)
		box.add_child(_button(info.name+" · "+info.description,"leaf",func(): _close_modal(); _life_act(func(): return game.combat.choose_shrine(index,key),"祈福生效。")))
	box.add_child(_button("山神试炼 · 25 秒内两次完美弹反","cut",func(): _close_modal(); _life_act(func(): return game.combat.start_trial(index),"试炼开始。成功可得碎骨与饮血。")))
	box.move_child(actions,box.get_child_count()-1)

func _minecart_menu() -> void:
	var box=_confirm("矿道手推车","林溪百味包竣工：免费瞬时往返。","离开矿车站",func():pass,"",false)
	for area in ["market","ranch","wild"]:
		var target: String=area
		box.add_child(_button(_area_name(target),"leaf",func():_close_modal();_travel(target)))
