class_name FarmPages
extends RefCounted

var ui
var tab = 0
var plot_index := 0

func _init(owner) -> void:
	ui = owner

func activate() -> void:
	var place = str(ui.game.life.data.selected)
	tab = 0
	if place.begins_with("plot:"): plot_index = int(place.substr(5))
	else: plot_index = 0

func render(page: int) -> void:
	match page:
		3: _farm()
		16: _pasture()
		20: _warehouse()

func _farm() -> void:
	ui._note(ui.content,"wheat","田间快捷操作","靠近作物轻点左键收一行，长按左键再松开给一行浇水。")
	var farm: FarmSystem = ui.game.farm
	var d = farm.data
	var following = int(d.level) + 1
	var next = "耕地已扩至 12 块。" if following > 4 else "下次扩建到 %d 块地，累计收获 %d 次。" % [following * 3, FarmSystem.LEVEL_HARVESTS[following]]
	ui._note(ui.content, "wheat", "%d 级耕地 · 已开放 %d / 12 块" % [d.level, d.unlocked],
		"累计收获 %d 次 · 牧草库存 %d · 今日%s\n%s" % [d.harvested, d.outputs.get("hay", 0), ui.game.state.today_weather, next])
	var buttons = ui._row(ui.content, 8)
	if following <= 4:
		_action(buttons, "扩建耕地 " + UITheme.money(FarmSystem.LEVEL_COST[following]), farm.upgrade_land, "耕地扩大了。新地块需要先开垦。", farm.upgrade_error())
	buttons.add_child(ui._button("跟踪牧场", "arrow", func(): _show_on_map(16)))
	ui.life_pages._tabs(["耕种", "种子柜", "农产仓"], tab, func(i): tab = i)
	if tab == 1:
		_seed_list()
		return
	if tab == 2:
		_warehouse()
		return
	var menu = OptionButton.new()
	menu.custom_minimum_size.y = 38
	for i in range(d.plots.size()):
		var field: Dictionary = d.plots[i]
		var action = "待开垦" if field.soil.is_empty() else FarmSystem.SOILS[field.soil].name
		if i >= d.unlocked: action = "需扩建"
		if not field.crop.is_empty(): action = farm.crop_info(field.crop).name + (" · 可收获" if field.mature else " · 生长中")
		menu.add_item("%02d 号地块 · %s" % [i + 1, action])
	menu.select(plot_index)
	menu.item_selected.connect(func(index): plot_index = index; ui._refresh())
	ui.content.add_child(menu)
	if plot_index >= d.unlocked:
		ui._note(ui.content, "leaf", "这块荒地尚未开放", next)
		return
	var index = plot_index
	var plot: Dictionary = d.plots[index]
	if plot.crop.is_empty(): _empty_field(plot, index)
	else: _planted_field(plot, index)
	_wheat_stock()

func _empty_field(plot: Dictionary, index: int) -> void:
	var farm: FarmSystem = ui.game.farm
	var soils = ui._column(ui._panel(ui.content), 8)
	soils.add_child(ui._label("开垦与土壤改造", 19))
	var row = ui._grid(soils, 4, 182)
	for id in FarmSystem.SOILS:
		var key: String = id
		var info = FarmSystem.SOILS[key]
		var err = farm.prepare_error(index, key)
		var label = "%s · %s" % [info.name, UITheme.money(info.cost)]
		if plot.soil == key: label = info.name + " · 当前"
		elif farm.data.level < info.level: label = "%s · %d 级" % [info.name, info.level]
		_action(row, label, func(): return farm.prepare(index, key), "地块土壤已改为" + info.name + "。", err)
	if plot.soil.is_empty():
		soils.add_child(ui._label("开垦需要 4 精力。作物必须播在对应土壤上。", 16, UITheme.MUTED))
		return
	ui._section(ui.content, "播种", "leaf", FarmSystem.SOILS[plot.soil].name)
	var crops = ui._grid(ui.content, 3, 242)
	for crop in [farm.crop_info("wheat")] + LifeCatalog.all("crops"):
		if crop.soil != plot.soil: continue
		var id: String = crop.id
		if id != "wheat" and not farm.data.seeds.has(id): continue
		var detail = "约 %d 天" % crop.days + (" · 种子 ×%d" % farm.data.seeds.get(id, 0) if id != "wheat" else " · %s，1 行动" % UITheme.money(ui.game.state.cfg.wheat.seed_cost))
		var box = _tile(crops, crop, detail)
		_action(box, "种" + crop.name, func(): return farm.plant(index, id), "已播种" + crop.name + "。", farm.plant_error(index, id))
	if crops.get_child_count() == 0:
		ui._note(ui.content, "leaf", "这一类种子还没收集到", "到种子柜查看各地产出的植物。")

func _planted_field(plot: Dictionary, index: int) -> void:
	var farm: FarmSystem = ui.game.farm
	var crop = farm.crop_info(plot.crop)
	var box = _tile(ui.content, crop, "%s · %s" % [FarmSystem.SOILS[plot.soil].name, "成熟可收获 · " + plot.quality if plot.mature else "约 %d 天成熟" % plot.days_needed])
	var progress = ProgressBar.new()
	progress.value = clampf(plot.progress / maxf(1, plot.days_needed), 0, 1) * 100
	box.add_child(progress)
	if plot.mature:
		if plot.crop == "wheat":
			ui._action(box, "收获小麦", "wheat", func(): ui._act("小麦已收入仓库。", func(): return farm.harvest(index)), 0, 1, true, true)
		else:
			_action(box, "收获" + crop.name, func(): return farm.harvest(index), "收成已存入农产仓，并留下了下一茬种子。", ui.game.life.guard(2))
	else:
		ui._action(box, "施肥", "water", func(): ui._act("施肥完成。", func(): return farm.fertilize(index)), ui.game.state.cfg.wheat.fertilize_cost, 1, false, false, "已经施过肥" if plot.fertilized else "")

func _seed_list() -> void:
	var farm: FarmSystem = ui.game.farm
	var grid = ui._grid(ui.content, 3, 242)
	for crop in LifeCatalog.all("crops"):
		var id: String = crop.id
		var box = _tile(grid, crop, "%s · %s\n%d 级耕地 · 种子 ×%d" % [
			HabitatPlan.NAMES[crop.habitat], FarmSystem.SOILS[crop.soil].name, crop.level, farm.data.seeds.get(id, 0)])
		if id in ["hay", "carrot"]:
			var cost = 1800 if id == "hay" else 3500
			_action(box, "买 3 粒 " + UITheme.money(cost), func(): return farm.buy_seeds(id), "种子已放进种子柜。", ui.game.life.guard(0, cost))

func _pasture() -> void:
	var ranch: RanchSystem = ui.game.ranch
	var farm: FarmSystem = ui.game.farm
	var data = ranch.data
	var next = int(data.level) + 1
	var mouths = 0
	for animal in data.animals:
		if animal.fed_day != ui.game.state.day: mouths += int(LifeCatalog.find("livestock", animal.species).feed)
	ui._note(ui.content, "leaf", "%d 级牧场 · %d / %d 栏位" % [data.level, data.animals.size() + data.births.size(), ranch.capacity()],
		"库存牧草 %d · 今天还需 %d 份 · 已收集畜产品 %d 次\n夜间自动从农产仓取牧草。家畜吃饱后才能成长、产出和繁殖。" % [farm.data.outputs.get("hay", 0), mouths, data.collected])
	var row = ui._row(ui.content)
	if next < RanchSystem.CAPACITY.size():
		var err = ranch.upgrade_error()
		_action(row, ("建造畜栏 " if data.level == 0 else "扩建畜栏 ") + UITheme.money(RanchSystem.COST[next]), ranch.upgrade, "新的畜栏已经可以使用。", err)
		if data.collected < RanchSystem.PRODUCTS_NEEDED[next]:
			row.add_child(ui._label("再收集 %d 次产品可扩至 %d 栏位" % [RanchSystem.PRODUCTS_NEEDED[next] - data.collected, RanchSystem.CAPACITY[next]], 15, UITheme.MUTED))
	if mouths > 0: _action(row, "现在投喂", ranch.feed, "已为动物添上牧草。")
	if data.level >= 2:
		_action(ui.content,"自动集蛋与挤奶箱 · ¥480",ranch.fit_collector,"以后夜间产出自动进入农产仓。","已安装" if data.get("collector",false) else "")
	if data.animals.is_empty():
		ui._note(ui.content, "leaf", "你的第一群家畜", "草原有花斑奶牛和芦花鸡，雪岭有团绒绵羊。扩建后可养湿地的青颈鸭。捕捉器在杂货铺购买。")
	var seen = []
	var grid = ui._grid(ui.content, 2, 345)
	for animal in data.animals:
		var uid: String = animal.uid
		var species: String = animal.species
		var info = LifeCatalog.find("livestock", species)
		var product = FarmSystem.produce_info("golden_wool" if animal.get("golden",false) else info.produce)
		var status = ("母" if animal.female else "公") + (" · 成年" if animal.age >= info.maturity else " · 幼崽 %d / %d 日" % [animal.age, info.maturity])
		var box = _tile(grid, animal, status + " · " + ("已喂饱" if animal.fed_day == ui.game.state.day else "牧草 %d / 天" % info.feed))
		var buttons = ui._row(box, 8)
		if animal.female or not info.female_only:
			var caption = "挤奶" if info.produce == "milk" else "收集" + product.name
			_action(buttons, "%s ×%d" % [caption, animal.ready], func(): return ranch.collect(uid), product.name + "已收入农产仓。", "喂养后过夜才会产出。" if animal.ready < 1 else "")
		if species not in seen:
			seen.append(species)
			var pending = data.births.filter(func(birth): return birth.species == species)
			if not pending.is_empty(): box.add_child(ui._label("幼崽还有 %d 个饱食日出生" % pending[0].remaining, 16, UITheme.GOLD))
			else: _action(buttons, "安排繁殖", func(): return ranch.breed(species), "腾出一处栏位，等幼崽出生。", ranch.breed_error(species))
		box.add_child(ui._button("出售 · " + UITheme.money(ranch.sale_price(animal)), "coin", func():
			ui._confirm("出售" + animal.name, "售出后这只动物会离开畜栏。", "确认出售", func():
				ui._life_act(func(): return ranch.sell(uid), "已出售家畜。"))))
	var eligible = ui._grid(ui.content, 2, 345)
	for index in range(ui.game.life.data.bag.size()):
		var item = ui.game.life.data.bag[index]
		if item.kind != "livestock": continue
		var info = LifeCatalog.find("livestock", item.species)
		var slot = index
		var box = _tile(eligible, item, "行囊待安置 · 需要 %d 级牧场，每天喂 %d 份牧草。" % [info.level, info.feed])
		_action(box, "安置进畜栏", func(): return ranch.adopt(slot), "家畜已安置。", ranch.adopt_error(slot))

func _warehouse() -> void:
	if ui.game.civic.bundle_complete("farm"):
		_action(ui.content,"冷链车 · 给春来填满今日空槽",ui.game.farm.cold_chain,"已发车，鲜货直接进入春来晚市。")
	var farm: FarmSystem = ui.game.farm
	ui._note(ui.content, "crate", "农产仓", "牧草用于喂养家畜。其他收成和畜产品可直接出货，也可交给有需要的居民。")
	var grid = ui._grid(ui.content, 3, 242)
	for key in farm.data.outputs:
		var count = int(farm.data.outputs[key])
		if count <= 0: continue
		var id: String = key
		var info = FarmSystem.produce_info(id)
		var rate = 1.12 if "market" in ui.game.civic.data.projects else 1.0
		var box = _tile(grid, info, "库存 %d · 单价 %s" % [count, UITheme.money(roundi(info.price * rate))])
		var row = ui._row(box, 8)
		_action(row, "售出 1 份", func(): return farm.trade_output(id, 1), "农产已出货。")
		if id != "hay" and count > 1:
			_action(row, "全部售出", func(): return farm.trade_output(id, count), "这批农产已出货。")
	_wheat_stock()

func _wheat_stock() -> void:
	for i in range(ui.game.state.inventory.size()):
		if ui.game.state.inventory[i].kind == "wheat": ui._inventory_row(ui.content, i)

func _show_on_map(page: int) -> void:
	ui._return_town()
	var place = ui._quest_place(page)
	if not place.is_empty(): ui.town.guide(page, place.door, place.title)

func _tile(parent: Node, item: Dictionary, detail: String) -> VBoxContainer:
	return ui.life_pages._tile(parent, item, detail)

func _action(parent: Node, label: String, callback: Callable, message: String, reason: String = "") -> void:
	ui.life_pages._button(parent, label, func(): ui._life_act(callback, message), 0, reason)
