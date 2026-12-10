class_name Game
extends RefCounted
## 门面：装配所有服务，提供 UI 与测试统一入口。

var state: Dictionary
var rng: RNGService
var registry: AssetRegistry
var ledger: LedgerService
var tx: TransactionService
var synergy: SynergyService
var events: EventManager
var market: MarketRegistry
var jade: JadeSystem
var farm: FarmSystem
var futures: FuturesSystem
var antique: AntiqueSystem
var npc_sys: NPCSystem
var time: TimeManager
var save: SaveManager
var life: LifeSystem
var wild: WildernessSystem
var casino: CasinoSystem
var ranch: RanchSystem
var civic: CivicSystem
var voyage: VoyageSystem
var sea: SeaCombatSystem
var combat: CombatSystem
var projectiles: ProjectileSystem
var bosses: BossSystem
var showcase: ShowcaseSystem
var festivals: FestivalSystem

func _init(seed: int = 1, fresh_state: Dictionary = {}) -> void:
	if fresh_state.is_empty():
		state = GameState.fresh(seed)
	else:
		state = fresh_state
	rng = RNGService.new(seed)
	# 若读档，恢复随机流
	var snapshot: Dictionary = state.get("rng_snapshot", {})
	if not snapshot.is_empty():
		rng.restore(snapshot, int(state.get("seed", 1)))
	state.erase("rng_snapshot")
	save = SaveManager.new()
	_wire_services()

func _wire_services() -> void:
	registry = AssetRegistry.new(state.cfg, rng)
	ledger = LedgerService.new(state)
	tx = TransactionService.new(state, ledger)
	life = LifeSystem.new(state, tx)
	civic = CivicSystem.new(state, rng, life)
	farm = FarmSystem.new(state, tx, life)
	ranch = RanchSystem.new(state, life)
	voyage = VoyageSystem.new(state, life)
	sea = SeaCombatSystem.new(voyage,rng)
	wild = WildernessSystem.new(state, rng, life, farm, voyage)
	projectiles = ProjectileSystem.new()
	combat = CombatSystem.new(state, life, wild, rng, projectiles)
	bosses = BossSystem.new(state, life, rng, projectiles)
	showcase = ShowcaseSystem.new(state, life, rng)
	festivals = FestivalSystem.new(state,life)
	casino = CasinoSystem.new(state, life, rng)
	synergy = SynergyService.new(state)
	events = EventManager.new(state, rng)
	market = MarketRegistry.new(state, rng)
	jade = JadeSystem.new(state, rng, registry, synergy, tx)
	futures = FuturesSystem.new(state)
	antique = AntiqueSystem.new(state, synergy, tx, life,rng)
	npc_sys = NPCSystem.new(state, rng)
	time = TimeManager.new(state, rng, PriceModel.new(), events, jade, farm, futures, npc_sys)

func start_day() -> void:
	# 新游戏首日：开盘前初始化 NPC 摊位（读档已有数据，refresh 幂等）
	if state.jade_stall.is_empty():
		jade.refresh_stall()
	antique.refresh_stall()
	time.day_open()
	wild.refresh()
	civic.refresh()

func end_day() -> void:
	showcase.settle()
	life.settle_night_market()
	ranch.end_day()
	life.end_day()
	time.end_day()

func next_day() -> void:
	time.next_day()
	life.new_day()
	time.day_open()
	antique.refresh_stall()
	wild.refresh()
	civic.refresh()

func save_game() -> String:
	life.collect_legacy()
	return save.save(state, rng)

func load_game() -> Dictionary:
	var res := save.load(rng)
	if res.ok:
		state = res.state
		_wire_services()
		antique.refresh_stall()
		wild.refresh()
		civic.refresh()
	return res

func has_save() -> bool:
	return save.has_save()

func liq_report() -> Dictionary:
	## 资产负债表：现金 + 库存折价估值 - 债务。
	var inv_value := 0
	for item in state.inventory:
		if item.kind == "wheat":
			inv_value += roundi(item.quantity * state.market.wheat_price.close * 0.9)
		elif item.kind == "jade":
			inv_value += roundi((item.value if item.get("cut", false) else item.price) * 0.7)
		else:
			inv_value += item.get("price", 0)
	inv_value += life.resale_value()
	for slot in showcase.data.slots: inv_value += showcase.base_value(slot.item)
	for item in life.data.night_market.slots: inv_value += int(item.value)
	var margin_equity := 0
	for pos in state.futures.positions:
		if pos.status == "open":
			margin_equity += maxi(0, roundi(pos.equity))
	var net: int = state.cash + inv_value + margin_equity - state.debt
	return {"cash": state.cash, "inventory_value": inv_value, "debt": state.debt, "net": net,
		"margin_cash": state.futures.margin_cash, "margin_equity": margin_equity}
