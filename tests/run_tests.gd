extends Node
## 《万物皆市》7 天垂直切片 —— headless 经济规则测试套件。
## 运行：./.tools/Godot.app/Contents/MacOS/Godot --headless --path . res://tests/run_tests.tscn
## 退出码 0 = 全部通过；非 0 = 失败数。
## 覆盖：账本/AP/赌石/农场/期货（开平仓/盯市/强平/穿仓/到期幂等）/奇物/随机流隔离/存档。

var _checks = 0
var _passed = 0
var _failed = 0

func _ready() -> void:
	# Test files must never share the player's save directory.
	var saves_dir = "user://tests/core-saves"
	if DirAccess.dir_exists_absolute(saves_dir):
		for f in DirAccess.get_files_at(saves_dir):
			DirAccess.remove_absolute(saves_dir.path_join(f))
		DirAccess.remove_absolute(saves_dir)

	print("== 万物皆市 垂直切片测试 ==")
	_run_all()
	print("\n结果：%d/%d 通过，%d 失败" % [_passed, _checks, _failed])
	get_tree().quit(1 if _failed > 0 else 0)

func check(cond: bool, name: String, extra: String = "") -> void:
	_checks += 1
	if cond:
		_passed += 1
		print("  ✓ %s" % name)
	else:
		_failed += 1
		print("  ✗ %s  %s" % [name, extra])

func _run_all() -> void:
	_test_initial_state()
	_test_jade()
	_test_farm()
	_test_futures()
	_test_futures_liquidation()
	_test_synergy_relic()
	_test_npc()
	_test_rng_isolation()
	_test_save_load()
	_test_daily_settle()
	_test_ledger_integrity()
	_test_ui_money_and_rejections()
	_test_ui_script_loads()

func _test_ui_money_and_rejections() -> void:
	print("\n[界面金额与失败操作回归]")
	var g = _game(41)
	g.start_day()
	g.state.market.grain_index.close = 10000.0
	var start_cash: int = g.state.cash
	g.futures.open_position("long", 1, 3)
	check(g.liq_report().net == start_cash - g.state.debt - 100, "保证金转账不被误报为资产亏损")
	g.state.market.grain_index.close = 10100.0
	g.futures.mark_to_market(true)
	check(g.liq_report().margin_equity == 34300, "资产表包含持仓盯市权益")
	g.futures.close_position("F1")
	check(g.state.cash == start_cash + 800, "平仓不会再次累计已经盯市的盈利")
	g.state.ap = 0
	var before: Array = g.state.inventory.duplicate(true)
	check(g.jade.buy(0) != "" and g.state.inventory == before, "无行动点购买失败不生成原石")
	g.state.ap = 4
	g.jade.buy(0)
	check(g.state.inventory[0].cost == g.state.inventory[0].price, "买入成本可用于揭晓收益说明")
	g.state.ap = 0
	before = g.state.inventory.duplicate(true)
	check(g.jade.sell(0) != "" and g.state.inventory == before, "出售失败不丢失原石")
	check(g.antique.buy() != "" and g.state.inventory == before, "古董购买失败不改变库存")
	g.state.ap = 4
	g.antique.buy()
	g.synergy.research("relic_mermaid_eye")
	g.synergy.equip("relic_mermaid_eye")
	g.antique.sell(1)
	check(not g.synergy.observation_bonus_available(), "卖出奇物后不再显示装备效果")
	check(SaveManager.new("user://tests/safe").save_path().begins_with("user://tests/"), "测试存档与玩家存档隔离")

# ---------- 1. 初始状态 ----------
func _test_initial_state() -> void:
	print("\n[初始状态]")
	var g = Game.new(20261113)
	check(g.state.cash == 50000, "v0.4 初始现金 ¥500", "got %s" % g.state.cash)
	check(g.state.debt == 1800000, "v0.4 三期商会债务 ¥18000", "got %s" % g.state.debt)
	check(g.state.day == 1, "第 1 天", "got %s" % g.state.day)
	check(g.state.ap == 4 and g.state.max_ap == 4, "每日 4 AP", "got %s/%s" % [g.state.ap, g.state.max_ap])
	check(g.state.phase == "open", "初始阶段 open", "got %s" % g.state.phase)

	g.start_day()
	check(g.state.phase == "operate", "start_day 后阶段 operate", "got %s" % g.state.phase)
	check(g.state.jade_stall.size() == 4, "原石摊初始化 4 块", "got %d" % g.state.jade_stall.size())
	check(g.state.antique_stall.size() == 5, "古董摊初始化四件当日新货和一件可研究奇物", "got %d" % g.state.antique_stall.size())
	check(g.state.farm.unlocked == 3, "农场解锁 3 块地", "got %d" % g.state.farm.unlocked)

# ---------- 2. 赌石 ----------
func _test_jade() -> void:
	print("\n[赌石]")
	var g = _game(42)
	g.start_day()
	var stone = g.state.jade_stall[0]
	var price: int = stone.price
	var cash0 = g.state.cash
	var err = g.jade.buy(0)
	check(err == "", "买入原石成功", "err=%s" % err)
	check(g.state.cash == cash0 - price, "买入扣款正确", "expect %d got %d" % [cash0 - price, g.state.cash])
	check(g.state.inventory.size() == 1, "库存 +1", "got %d" % g.state.inventory.size())
	check(g.state.ap == 3, "买入消耗 1 AP", "got %d" % g.state.ap)
	check(g.state.jade_stall[0].sold == true, "摊位标记已售")

	# 检测
	err = g.jade.inspect(0, "wipe")
	check(err == "", "擦窗检测成功")
	check(g.state.cash == cash0 - price - 10000, "擦窗费 ¥100", "got %d" % (cash0 - price - g.state.cash))
	check(g.state.inventory[0].inspection != "", "检测已写入线索")
	check(g.state.ap == 2, "检测消耗 1 AP", "got %d" % g.state.ap)

	# 现金不足拒绝
	var poor = _game(9)
	poor.start_day()
	poor.state.cash = 50
	err = poor.jade.buy(0)
	check(err != "", "现金不足拒绝买入", "err=%s" % err)

	# 切割
	err = g.jade.cut(0)
	check(err == "", "切割成功")
	check(g.state.inventory[0].cut == true, "已标记切割")
	check(g.state.inventory[0].result.contains("种质"), "结果已揭晓", g.state.inventory[0].result)
	check(g.state.ap == 1, "切割消耗 1 AP", "got %d" % g.state.ap)

	# 切割后估值按真实价值
	var val = g.jade.sale_value(g.state.inventory[0])
	check(val > 0, "切割后估值 > 0", "value=%d" % val)
	var cash1 = g.state.cash
	err = g.jade.sell(0)
	check(err == "", "出售成功")
	check(g.state.cash == cash1 + val, "出售入账", "expect %d got %d" % [cash1 + val, g.state.cash])
	check(g.state.inventory.size() == 0, "库存清空")

# ---------- 3. 农场 ----------
func _test_farm() -> void:
	print("\n[农场]")
	var g = _game(7)
	g.start_day()
	var cash0 = g.state.cash
	var err = g.farm.plant(0, "wheat")
	check(err == "", "种植小麦成功")
	check(g.state.cash == cash0 - 12000, "种子 ¥120", "got %d" % (cash0 - g.state.cash))
	check(g.state.farm.plots[0].crop == "wheat", "地块记录作物")
	check(g.state.farm.plots[0].days_needed == 3.0, "小麦 3 天成熟", "got %s" % g.state.farm.plots[0].days_needed)
	check(g.state.ap == 3, "种植消耗 1 AP")

	err = g.farm.plant(0, "wheat")
	check(err != "", "重复种植拒绝")

	err = g.farm.fertilize(0)
	check(err == "", "施肥成功")
	check(g.state.farm.plots[0].fertilized == true, "施肥标记")
	check(g.state.cash == cash0 - 12000 - 4000, "肥料 ¥40", "got %d" % (cash0 - g.state.cash))

	err = g.farm.harvest(0)
	check(err != "", "未成熟收获拒绝")

	# 天气影响：干旱 0.8 / 降雨 1.1
	var dry = _game(7); dry.start_day(); dry.farm.plant(0, "wheat")
	var wet = _game(7); wet.start_day(); wet.farm.plant(0, "wheat")
	dry.farm.advance_growth("干旱", dry.events)
	wet.farm.advance_growth("降雨", wet.events)
	check(absf(dry.state.farm.plots[0].progress - 0.8) < 0.001, "干旱生长 0.8", "got %s" % dry.state.farm.plots[0].progress)
	check(absf(wet.state.farm.plots[0].progress - 1.1) < 0.001, "降雨生长 1.1", "got %s" % wet.state.farm.plots[0].progress)

	# 连续生长 3 天成熟
	for day in range(3):
		g.farm.advance_growth("晴朗", g.events)
	check(g.state.farm.plots[0].mature == true, "3 天后成熟")
	var inv0 = g.state.inventory.size()
	err = g.farm.harvest(0)
	check(err == "", "收获成功")
	check(g.state.inventory.size() == inv0 + 1, "库存 +1")
	var wheat_item = g.state.inventory[g.state.inventory.size() - 1]
	check(wheat_item.kind == "wheat", "收获物为小麦")
	check(wheat_item.quantity >= 8, "基础产量 8（施肥后 9）", "got %d" % wheat_item.quantity)
	check(g.state.ap == 1, "施肥+收获共耗 2 AP", "got %d" % g.state.ap)

	# 腐损：10 天后开始掉
	var older = _game(11); older.start_day();
	older.state.inventory.append({"id": "wheat_t", "kind": "wheat", "name": "小麦", "quantity": 10, "quality": "普通", "harvested_day": 1, "days_stored": 11})
	older.farm.spoil_inventory()
	var q: int = older.state.inventory[0].quantity
	check(q <= 8, "过期腐损 20%/日", "q=%d" % q)

# ---------- 4. 期货 ----------
func _test_futures() -> void:
	print("\n[期货]")
	var g = _game(5)
	g.start_day()
	var idx0 = g.futures.index_price()
	var multiplier: int = g.state.cfg.futures.multiplier
	var notional = roundi(idx0 * multiplier * 1)
	var margin = roundi(notional * g.state.cfg.futures.margin_rate)
	var cash0 = g.state.cash
	var err = g.futures.open_position("long", 1, 3)
	check(err == "", "开多成功", "err=%s" % err)
	check(g.state.futures.positions.size() == 1, "持仓 +1")
	check(g.state.ap == 3, "开仓消耗 1 AP", "got %d" % g.state.ap)
	check(g.state.futures.margin_cash == margin, "保证金入账", "expect %d got %d" % [margin, g.state.futures.margin_cash])
	check(g.state.cash == cash0 - margin - roundi(notional * g.state.cfg.futures.fee_rate), "现金扣保证金+手续费")
	var pos = g.state.futures.positions[0]
	check(pos.expiry_day == g.state.day + 3, "3 天到期", "got %d" % pos.expiry_day)

	# AP 不足拒绝
	var tired = _game(5); tired.start_day(); tired.state.ap = 0
	err = tired.futures.open_position("long", 1, 3)
	check(err != "", "AP 不足拒绝开仓")

	# 现金不足拒绝
	var broke = _game(5); broke.start_day(); broke.state.cash = 10
	err = broke.futures.open_position("long", 1, 3)
	check(err != "", "现金不足拒绝开仓")

	# 补保证金
	var cash_before = g.state.cash
	err = g.futures.add_margin(pos.id, 20000)
	check(err == "", "补保证金成功")
	check(g.state.cash == cash_before - 20000, "补保从经营现金划转")
	check(g.state.futures.margin_cash == margin + 20000, "保证金账户 +20000")

	# 价格波动后盯市
	g.state.market.grain_index["close"] = idx0 * 1.05
	var eq_before: int = pos.equity
	g.futures.mark_to_market(false)
	check(pos.equity > eq_before, "上涨 5% 多头权益增加", "eq %d -> %d" % [eq_before, pos.equity])

	# 平仓盈利
	var cash2 = g.state.cash
	err = g.futures.close_position(pos.id)
	check(err == "", "平仓成功")
	check(g.state.futures.positions.is_empty(), "持仓清空")
	check(g.state.cash > cash2, "盈利落袋", "cash %d -> %d" % [cash2, g.state.cash])

	# 做空亏损方向验证
	err = g.futures.open_position("short", 1, 3)
	check(err == "", "开空成功")
	var spos = g.state.futures.positions[0]
	g.state.market.grain_index["close"] = idx0 * 1.10
	g.futures.mark_to_market(false)
	check(spos.equity < spos.margin, "价格上涨空头权益下降", "eq=%d margin=%d" % [spos.equity, spos.margin])

# ---------- 5. 期货强平与穿仓 ----------
func _test_futures_liquidation() -> void:
	print("\n[期货强平/穿仓/到期]")
	# 构造暴涨场景：多头 1 手 → 价格崩盘 → 收盘 equity <= maintenance → 强平
	var g = _game(99)
	g.start_day()
	var idx0 = g.futures.index_price()
	var err = g.futures.open_position("long", 1, 3)
	check(err == "", "建立多头")
	var pos = g.state.futures.positions[0]
	g.state.market.grain_index["close"] = idx0 * 0.60  # -40% 崩盘
	g.futures.mark_to_market(false)  # 收盘盯市 + 强平检查
	check(g.state.futures.positions.is_empty(), "崩盘后多头被强平", "positions=%d" % g.state.futures.positions.size())
	check(g.state.futures.margin_cash == 0, "强平后保证金账户清零", "margin_cash=%d" % g.state.futures.margin_cash)
	check(g.state.cash >= 0, "玩家现金不为负（穿仓保护）", "cash=%d" % g.state.cash)
	check(g.state.futures.risk_fund <= 5000000, "风险准备金吸收了穿仓差额", "fund=%d" % g.state.futures.risk_fund)

	# 到期结算幂等：3 天合约到期当天结算一次
	var g2 = _game(13)
	g2.start_day()
	g2.futures.open_position("long", 1, 3)
	var exp_pos = g2.state.futures.positions[0]
	g2.state.day = exp_pos.expiry_day
	var ledger_count = g2.state.ledger.size()
	g2.futures.settle_expired()
	check(g2.state.futures.positions.is_empty(), "到期合约结算后移除")
	var settle_entries = g2.state.ledger.filter(func(e): return e.reason == "期货到期结算_%s" % exp_pos.id).size()
	check(settle_entries == 1, "到期结算只记一次", "got %d" % settle_entries)
	var ledger_after = g2.state.ledger.size()
	g2.futures.settle_expired()  # 重复调用
	check(g2.state.ledger.size() == ledger_after, "重复结算幂等（无新账目）")

	# 到期穿仓：极端跳空 → risk_fund 兜底，玩家现金不为负
	var g3 = _game(17)
	g3.start_day()
	g3.futures.open_position("short", 1, 3)
	var sp = g3.state.futures.positions[0]
	g3.state.day = sp.expiry_day
	g3.state.market.grain_index["close"] = g3.state.market.grain_index["close"] * 3.0  # 暴涨 200%
	g3.futures.settle_expired()
	check(g3.state.cash >= 0, "到期穿仓玩家现金不为负", "cash=%d" % g3.state.cash)
	check(g3.state.futures.risk_fund < 5000000, "穿仓差额由风险准备金承担", "fund=%d" % g3.state.futures.risk_fund)

	# 风险状态判定
	var g4 = _game(23)
	g4.start_day()
	g4.futures.open_position("long", 1, 3)
	var p4 = g4.state.futures.positions[0]
	var rs = g4.futures.risk_status(p4)
	check(rs.level == "正常" or rs.level == "预警", "开仓初期风险正常/预警", "level=%s" % rs.level)

# ---------- 6. 奇物协同 ----------
func _test_synergy_relic() -> void:
	print("\n[奇物协同·人鱼之眼]")
	var g = _game(3)
	g.start_day()
	check(not g.synergy.own_relic("relic_mermaid_eye"), "初始未拥有")
	check(not g.synergy.observation_bonus_available(), "未装备无观察加成")

	var err = g.antique.buy()
	check(err == "", "购买人鱼之眼成功")
	check(g.synergy.own_relic("relic_mermaid_eye"), "已拥有")
	check(g.state.inventory.size() == 1, "古董入库")
	check(g.state.ap == 3, "购买消耗 1 AP")

	err = g.synergy.research("relic_mermaid_eye")
	check(err == "", "研究成功")
	check(g.synergy.is_researched("relic_mermaid_eye"), "已研究")
	var fee: int = g.state.cfg.relic.mermaid_eye.research_fee
	check(g.state.inventory[0].id == "relic_mermaid_eye", "研究不消耗库存")

	err = g.synergy.equip("relic_mermaid_eye")
	check(err == "", "装备观察槽成功")
	check(g.synergy.equipped("relic_mermaid_eye"), "已装备")
	check(g.synergy.observation_bonus_available(), "装备后可观察加成")

	# 装备后检测附带额外线索（注意：库存中 jade 是第 2 项，第 1 项是古董）
	var j2 = _game(3); j2.start_day()
	j2.antique.buy(); j2.synergy.research("relic_mermaid_eye"); j2.synergy.equip("relic_mermaid_eye")
	j2.jade.buy(0)
	var jade_idx := 0
	for i in range(j2.state.inventory.size()):
		if j2.state.inventory[i].kind == "jade":
			jade_idx = i
			break
	var err2 = j2.jade.inspect(jade_idx, "wipe", true)
	check(err2 == "", "带加成检测成功")
	check(j2.state.inventory[jade_idx].inspection.contains("人鱼之眼"), "检测含额外线索", j2.state.inventory[jade_idx].inspection)
	check(j2.state.get("mermaid_used_today", 0) == 1, "当日次数已消耗")
	check(not j2.synergy.observation_bonus_available(), "用尽后不可再用")

	# 奇物可出售 → 从 owned 移除
	var j3 = _game(3); j3.start_day()
	j3.antique.buy()
	var ridx = 0
	err = j3.antique.sell(ridx)
	check(err == "", "出售古董成功")
	check(not j3.synergy.own_relic("relic_mermaid_eye"), "出售后不再拥有")

# ---------- 7. NPC ----------
func _test_npc() -> void:
	print("\n[NPC 资金循环]")
	var g = _game(8)
	g.start_day()
	g.jade.buy(0)
	var item = g.state.inventory[0]
	var offer = g.npc_sys.offer_buy(item)
	check(offer.ok == true, "老周报价收购", "offer=%s" % offer)
	var price: int = offer.price
	var lao_cash0: int = g.state.npc.lao_zhou.cash
	var completed = g.npc_sys.complete_sale(item)
	check(completed == price, "成交价与报价一致")
	check(g.state.npc.lao_zhou.cash == lao_cash0 - price, "老周现金扣减")
	check(g.state.npc.lao_zhou.inventory.size() == 1, "老周库存 +1")

	# 容量满拒绝
	g.state.npc.lao_zhou.inventory = []
	for i in range(g.state.npc.lao_zhou.capacity):
		g.state.npc.lao_zhou.inventory.append({"id": "x%d" % i, "kind": "jade"})
	var offer2 = g.npc_sys.offer_buy({"id": "z", "kind": "jade", "value": 1000})
	check(offer2.ok == false, "库存满拒绝收购")

	# 日预算满拒绝
	g.state.npc.lao_zhou.inventory = []
	g.state.npc.lao_zhou.daily_spent = g.state.npc.lao_zhou.daily_budget
	var offer3 = g.npc_sys.offer_buy({"id": "y", "kind": "jade", "value": 1000})
	check(offer3.ok == false, "日预算用尽拒绝收购")

	# 每日周转：step 后 daily_spent 重置
	g.state.npc.lao_zhou.daily_spent = 5000
	var stock0: int = g.state.npc.lao_zhou.inventory.size()
	g.npc_sys.step()
	check(g.state.npc.lao_zhou.daily_spent == 0, "次日预算重置")
	check(g.state.npc.lao_zhou.inventory.size() <= stock0, "库存周转（外部市场消化）")

# ---------- 8. 随机流隔离 ----------
func _test_rng_isolation() -> void:
	print("\n[随机流隔离]")
	var a = _game(777)
	var b = _game(777)
	a.start_day()
	b.start_day()
	# 两局初始市场流位置一致
	check(a.rng.snapshot()["market"] == b.rng.snapshot()["market"], "同种子市场流初始一致")

	# A 局消费 appraisal 流（检测）+ loot 流（补货生成新石头）+ 盲盒流 + npc 流
	a.jade.buy(0)
	a.jade.inspect(0, "wipe")
	a.jade.inspect(0, "wipe")
	a.jade.refresh_stall()  # 补货 → 生成新石头 → 消费 loot 流

	# 消费盲盒流（暂无盲盒系统，直接推进该流模拟隔离）
	a.rng.integer("blindbox", 0, 999)
	a.rng.fraction("npc")

	# B 局什么都不消费
	var snap_a: Dictionary = a.rng.snapshot()
	var snap_b: Dictionary = b.rng.snapshot()
	check(snap_a["market"] == snap_b["market"], "A 局操作后 market 流与 B 完全一致（隔离）")
	check(snap_a["loot"] != snap_b["loot"], "loot 流被消费（隔离生效）")
	check(snap_a["appraisal"] != snap_b["appraisal"], "appraisal 流被消费（隔离生效）")

	# 天气由 seed+day 确定性决定，与操作无关
	check(a.state.today_weather == b.state.today_weather, "同种子同日天气一致")

# ---------- 9. 存档/读档 ----------
func _test_save_load() -> void:
	print("\n[存档/读档]")
	var g = _game(2026)
	g.save = SaveManager.new("user://tests/core-saves")
	g.start_day()
	g.jade.buy(0)
	g.state.cash = g.state.cash + 50000  # 造一个可区分的状态
	var cash_before: int = g.state.cash
	var inv_id: String = g.state.inventory[0].id
	var day_before: int = g.state.day
	var err = g.save_game()
	check(err == "", "保存成功", "err=%s" % err)
	check(g.has_save(), "检测到存档")

	var g2 = _game(2026)  # 新局（未存档状态）
	g2.save = SaveManager.new("user://tests/core-saves")
	check(g2.state.cash != cash_before or g2.state.inventory.is_empty(), "新局与存档状态不同")

	var res = g2.load_game()
	check(res.ok == true, "读档成功")
	check(g2.state.cash == cash_before, "读档现金一致", "got %d expect %d" % [g2.state.cash, cash_before])
	check(g2.state.day == day_before, "读档日期一致")
	check(g2.state.inventory.size() == 1 and g2.state.inventory[0].id == inv_id, "读档库存一致")

	# 读档后可继续经营且不重复初始化摊位（幂等）
	g2.start_day()
	check(g2.state.jade_stall.size() == 4, "读档后摊位正常（幂等刷新）")

# ---------- 10. 日结幂等与顺序 ----------
func _test_daily_settle() -> void:
	print("\n[日结幂等]")
	var g = _game(31)
	g.start_day()
	check(g.state.settled_day == 0, "首日未结算")

	g.end_day()
	check(g.state.settled_day == 1, "结算标记第 1 天")
	check(g.state.phase == "report", "结算后阶段 report", "got %s" % g.state.phase)
	check(g.state.market.grain_index.prev_close == g.state.market.grain_index.close, "prev_close 滚动为当日收盘")
	var ledger_after1 = g.state.ledger.size()

	g.end_day()  # 重复结算
	check(g.state.settled_day == 1, "重复结算不推进")
	check(g.state.ledger.size() == ledger_after1, "重复结算不重复入账", "ledger %d -> %d" % [ledger_after1, g.state.ledger.size()])
	check(absf(g.state.debt - 800000 - 800000 * 0.0015) < 1.0, "日息 0.15% 计入债务", "debt=%d" % g.state.debt)

	# 结算时点在 operat/report 之外拒绝玩家交易（门禁）
	var commit_err = g.tx.commit("测试交易", 100, 1)
	check(commit_err != "", "结算阶段拒绝玩家交易", "err=%s" % commit_err)

	# 进入次日
	g.next_day()
	check(g.state.day == 2, "次日推进")
	check(g.state.ap == g.state.max_ap, "AP 重置")
	check(g.state.phase == "operate", "次日开盘阶段 operate", "got %s" % g.state.phase)
	check(g.state.settled_day == 0, "结算标记重置")

# ---------- 11. 账本完整性 ----------
func _test_ledger_integrity() -> void:
	print("\n[账本完整性]")
	var g = _game(55)
	g.start_day()
	var initial: int = g.state.cash
	# 做一系列交易
	g.jade.buy(0)
	g.jade.inspect(0, "pro")
	g.farm.plant(0, "wheat")
	g.jade.cut(0)
	g.jade.sell(0)
	g.futures.open_position("long", 1, 3)
	if g.state.futures.positions.size() > 0:
		g.futures.close_position(g.state.futures.positions[0].id)

	var sum_delta = 0
	var day: int = g.state.day
	for e in g.state.ledger:
		if e.day == day:
			sum_delta += e.cash_delta
	check(sum_delta == g.state.cash - initial, "当日现金流水可对账", "sum=%d diff=%d" % [sum_delta, g.state.cash - initial])

	# 每笔账目都有来源归属
	var all_traceable = true
	for e in g.state.ledger:
		if e.reason == "" or not e.has("cash_after"):
			all_traceable = false
	check(all_traceable, "每笔流水可追溯（reason+cash_after）")

	# 净资产计算
	var rep = g.liq_report()
	check(rep.net == rep.cash + rep.inventory_value - rep.debt, "净资产 = 现金 + 库存 - 债务", "got %d" % rep.net)

# ---------- 12. UI 脚本可加载（语法检查） ----------
func _test_ui_script_loads() -> void:
	print("\n[UI 脚本]")
	var main_script = load("res://scripts/ui/main.gd")
	check(main_script != null, "main.gd 可加载（无语法错误）")
	var scene = load("res://scenes/main.tscn")
	check(scene != null, "main.tscn 可加载")

func _game(seed_value: int) -> Game:
	# Existing market/ledger regression cases retain their original capital and daily-interest fixture.
	var state=GameState.fresh(seed_value,{"initial_cash":1200000,"initial_debt":800000})
	state.erase("debt_plan")
	var g=Game.new(seed_value,state)
	g.life.set_free_mode(true)
	return g
