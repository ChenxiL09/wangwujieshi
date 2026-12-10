class_name BossSystem
extends RefCounted

signal announced(text: String)
signal moment(title: String, subtitle: String, duration: float)

const RUSH_MOVES = ["thrust", "charge", "spin", "dive", "pounce"]
const STAGES = {"wild":"赤竹焚林台", "wetland":"迷雾沉舟渡", "meadow":"云崖风铃祭坛",
	"gobi":"地心熔岩矿坑", "snow":"镜面极光冰湖", "desert":"沉沙黄金秤"}
const PHASES = {"wild":"焦竹成环 · 三连扑杀", "wetland":"潮水漫堤 · 落灯导电", "meadow":"雷云压境 · 风铃引雷",
	"gobi":"地裂喷涌 · 熔岩破甲", "snow":"极光起伏 · 寒息凝镜", "desert":"黄金日轮 · 三连弹反"}
var state: Dictionary
var life: LifeSystem
var rng: RNGService
var projectiles: ProjectileSystem
var active_region = ""
var data: Dictionary:
	get: return life.data.bosses
var current: Dictionary:
	get: return data.get(active_region, {})

func _init(shared: Dictionary, living: LifeSystem, randoms: RNGService, bullets: ProjectileSystem) -> void:
	state = shared
	life = living
	rng = randoms
	projectiles = bullets
	life.data.merge({"bosses":{}, "unique_rewards":{}, "mount_unlocked":false, "zero_spoilage":false, "boss_rituals":{}})
	for region in life.data.boss_rituals:
		life.data.boss_rituals[region] = life.data.boss_rituals[region].map(func(index): return int(index))
	for key in data:
		if data[key].get("active",false) and life.data.region == key:
			active_region = key
			_ready_boss(data[key], key)

func _ready_boss(boss: Dictionary, region: String) -> void:
	boss.merge({"value":roundi(LifeCatalog.find("bosses", region).cash * .2), "columns":[], "rushes":0,
		"counters":0, "struck":false, "charge_direction":[], "wheel_parries":0, "armor":3 if region == "gobi" else 0})
	boss.columns = boss.columns.map(func(index): return int(index))

func ritual_count(region: String) -> int:
	return life.data.boss_rituals.get(region, []).size()

func activate_ritual(region: String, index: int) -> bool:
	if region != life.data.region or current.get("active", false) or not life.guard().is_empty(): return false
	var tokens: Array = life.data.boss_rituals.get_or_add(region, [])
	if index in tokens: return false
	tokens.append(index)
	return true

func clear_ritual(region: String) -> void:
	life.data.boss_rituals.erase(region)

func start(region: String, fierce: bool = false) -> String:
	if not life.is_unlocked("wild_boss") and region == "wild": return life.lock_reason("wild_boss")
	var info = LifeCatalog.find("bosses",region)
	if info.is_empty() or life.data.region != region: return "先到对应的领主石门。"
	var err = life.guard()
	if not err.is_empty(): return err
	var prior: Dictionary = data.get(region,{})
	if prior.get("active",false): return "领主战已经开始。"
	if prior.get("last_day",0) >= state.day: return "明天才能再次唤醒领主。"
	if prior.get("cleared",false):
		if life.data.materials.glimmer < 1: return "再次召唤需要献祭 1 块萤晶矿。"
		life.data.materials.glimmer -= 1
	var species = LifeCatalog.find("animals", {"wild":"tiger","wetland":"monitor","meadow":"griffin","gobi":"scorpion","snow":"dragon","desert":"triceratops"}[region])
	var hp = roundi(info.hp * (1.35 if fierce else 1))
	data[region] = {"uid":"boss:"+region,"species":species.id,"name":info.name,"boss":true,"armored":region in ["wetland","gobi"],
		"x":1280.0,"y":400.0,"hp":hp,"max_hp":hp,"posture":0.0,"max_posture":info.posture,"phase":1,"active":true,
		"state":"entrance","timer":1.6 if not prior.get("cleared", false) else .55,"peril":"","stagger":0.0,"stun":0.0,"since_hit":0.0,"flash":0.0,"knock_x":0.0,"knock_y":0.0,
		"cleared":prior.get("cleared",false),"first_claimed":prior.get("first_claimed",false),"last_day":prior.get("last_day",0),
		"fierce":fierce,"move":"","pillars":false,"wheel_parries":0,"parry_baseline":0}
	_ready_boss(data[region], region)
	active_region = region
	projectiles.shots.clear()
	moment.emit(info.name, STAGES[region], data[region].timer)
	return ""

func tick(delta: float, combat: CombatSystem) -> void:
	if current.is_empty() or not current.active: return
	var boss = current
	if boss.hp <= 0: claim_victory(); return
	if boss.state!="entrance": boss.fight_seconds = float(boss.get("fight_seconds",0.0))+delta
	if boss.hp <= boss.max_hp * .5 and boss.phase == 1:
		boss.phase = 2
		boss.state = "recover"
		boss.timer = 1.05
		boss.peril = ""
		boss.pillars = active_region == "snow"
		moment.emit("二阶段", PHASES[active_region], 1.05)
	if boss.move == "wheel" and boss.wheel_parries >= 3:
		combat.break_posture(boss, 3.25)
		combat.improve(boss, 36)
		boss.move = ""
		announced.emit("三连弹反 · 黄金日轮崩裂")
	if boss.state == "rush":
		_rush(delta, combat)
		return
	if boss.state == "windup" and boss.move in RUSH_MOVES and boss.peril.is_empty() and boss.stun > 0:
		boss.state = "recover"
		boss.timer = .36
		boss.counters += 1
		if boss.counters == 3:
			combat.break_posture(boss, 3.0)
			boss.rushes = 0
	if boss.stagger > 0 or boss.stun > 0: return
	boss.timer -= delta
	if boss.timer > 0: return
	if boss.state == "entrance":
		boss.state = "idle"
		boss.timer = .4
		combat.effect.emit("quake_perfect", Vector2(boss.x,boss.y), Vector2.DOWN, 3)
	elif boss.state == "windup":
		if boss.move in RUSH_MOVES:
			boss.state = "rush"
			boss.timer = .28
			boss.struck = false
			return
		_resolve(combat)
		boss.state = "recover"
		boss.timer = .8 if boss.phase == 2 else 1.15
		boss.peril = ""
	elif boss.state == "recover":
		if boss.rushes > 0:
			boss.rushes -= 1
			_windup("pounce", combat)
		else:
			boss.state = "idle"
			boss.timer = .2
	else:
		var info = LifeCatalog.find("bosses",active_region)
		var pool = info.moves if boss.phase == 2 else info.moves.slice(0,3)
		var move: String = pool[rng.integer("boss",0,pool.size()-1)]
		if active_region == "wild" and boss.phase == 2 and move == "thrust":
			move = "pounce"
			boss.rushes = 2
			boss.counters = 0
		_windup(move, combat)

func _windup(move: String, combat: CombatSystem) -> void:
	var boss = current
	boss.move = move
	var direction = Vector2(boss.x,boss.y).direction_to(combat.position)
	if direction == Vector2.ZERO: direction = Vector2.DOWN
	boss.charge_direction = [direction.x, direction.y]
	boss["face_x"] = direction.x
	boss.peril = "thrust" if move in RUSH_MOVES else ("sweep" if move in ["sweep","slam","spikes","blizzard","lasers"] else "")
	if move == "wheel": boss.wheel_parries = 0
	boss.state = "windup"
	boss.timer = .48 if move in RUSH_MOVES else .72
	if not boss.peril.is_empty(): combat.feedback.emit("危",Vector2(boss.x,boss.y-110),"peril")

func _rush(delta: float, combat: CombatSystem) -> void:
	var boss = current
	var from = Vector2(boss.x, boss.y)
	var aim: Array = boss.charge_direction
	var direction = Vector2(aim[0], aim[1]) if aim.size() == 2 else from.direction_to(combat.position)
	var next = from + direction * (1050 if boss.phase == 2 else 900) * delta
	var pillar = HabitatPlan.stage_props(active_region).find_custom(func(p): return p.distance_to(next) < 41 and HabitatPlan.stage_props(active_region).find(p) not in boss.columns)
	if pillar >= 0 and active_region in ["wild","wetland","meadow"]:
		boss.columns.append(pillar)
		boss.rushes = 0
		combat.improve(boss, 24)
		combat.break_posture(boss, 2.5)
		announced.emit("撞柱破势 · 翠玉切线显现")
		boss.timer = 0.0
	elif not HabitatPlan.in_arena(active_region, next): boss.timer = 0.0
	else:
		boss.x = next.x
		boss.y = next.y
		if not boss.struck and combat.position.distance_to(Geometry2D.get_closest_point_to_segment(combat.position, from, next)) < 45:
			boss.struck = true
			combat.receive_hit(_damage(), boss, boss.peril == "thrust")
	boss.timer -= delta
	if boss.timer <= 0:
		boss.state = "recover"
		boss.timer = .62
		boss.peril = ""

func _damage() -> float:
	return LifeCatalog.find("bosses",active_region).damage * (1.35 if current.fierce else 1) * (1.1 if current.phase == 2 else 1)

func _resolve(combat: CombatSystem) -> void:
	var boss = current
	var p = Vector2(boss.x,boss.y)
	var to = p.direction_to(combat.position)
	var damage = _damage()
	match boss.move:
		"claw":
			for i in range(3): projectiles.emit_shot(p+to*40,to,damage,"enemy",{"v":to*220,"delay":i*.20,"life":1.6,"source":boss})
		"fan": projectiles.fan(p,to,damage,5,.23,"enemy",{"source":boss,"speed":226.0})
		"ring": projectiles.ring(p,damage,12 if boss.phase == 2 else 8,rng.fraction("boss"))
		"sweep", "wave", "roar", "slam":
			projectiles.ring(p,damage,14)
			if p.distance_to(combat.position)<145: combat.receive_hit(damage,boss,true)
		"spikes", "lightning", "dive":
			for i in range(3 if boss.phase == 1 else 5): projectiles.blast(combat.position+Vector2(rng.integer("boss",-75,75),rng.integer("boss",-75,75)),damage,46,.6+i*.12)
		"laser", "lasers", "matrix":
			for i in range(4):
				var source = HabitatPlan.BOSS_CENTER + Vector2.from_angle(i*PI/2+PI/4)*300
				projectiles.fan(source,source.direction_to(combat.position),damage,5,.07)
		"pillars": boss.pillars = true
		"blizzard":
			boss["overloaded"] = true
			if not behind_pillar(combat.position): combat.receive_hit(damage*1.8,boss,true)
		"vortex":
			projectiles.ring(p,damage,16)
			combat.feedback.emit("风眼 · 翻滚脱离",combat.position,"peril")
		"wheel":
			projectiles.emit_shot(p,to,damage,"enemy",{"v":to*155,"homing":true,"radius":13,"life":7.5,"source":boss,"wheel":true})

func strike_prop(region: String, combat: CombatSystem, origin: Vector2, direction: Vector2) -> void:
	if not current.get("active",false) or active_region != region or current.phase != 2: return
	if region not in ["snow","wetland","gobi","meadow"]: return
	if region == "snow" and not current.get("overloaded",false): return
	var props = HabitatPlan.stage_props(region)
	for i in range(props.size()):
		var p: Vector2 = props[i]
		if i in current.columns or origin.distance_to(p) > 126 or origin.direction_to(p).dot(direction) < .25: continue
		current.columns.append(i)
		combat.improve(current, 17)
		combat.damage_enemy(current, current.max_hp * .045, current.max_posture * .4, direction)
		combat.effect.emit("break", p, direction, 3)
		announced.emit({"snow":"过载冰镜碎裂", "wetland":"雷火灯入水", "gobi":"地火喷发", "meadow":"风铃雷脉贯通"}[region])
		return

func behind_pillar(point: Vector2) -> bool:
	if not current.get("pillars",false): return false
	var points = HabitatPlan.stage_props("snow")
	for i in range(points.size()):
		if i in current.columns: continue
		var pillar: Vector2 = points[i]
		var shadow = Geometry2D.get_closest_point_to_segment(pillar,HabitatPlan.BOSS_CENTER,point)
		if shadow.distance_to(pillar)<30 and point.distance_to(HabitatPlan.BOSS_CENTER)>pillar.distance_to(HabitatPlan.BOSS_CENTER): return true
	return false

func claim_victory() -> String:
	if current.is_empty() or not current.active or current.hp > 0: return "领主尚未被击败。"
	var boss = current
	var info = LifeCatalog.find("bosses",active_region)
	var first: bool = not boss.first_claimed
	var bounty = int(info.cash) if first else int(info.cash*.25)
	if CivicSystem.edict_active(state,"bounty"): bounty = roundi(bounty*1.4)
	var err = life.tx.commit("领主悬赏_"+info.name,bounty,0)
	if not err.is_empty(): return err
	boss.active = false
	boss.cleared = true
	boss.last_day = state.day
	life.home.record_honor("land:"+active_region,float(boss.get("fight_seconds",0.0)),CombatSystem.GRADES[CombatSystem.grade(boss)])
	FuturesSystem.move_tomorrow(state, "wild", .12 if first else .045)
	projectiles.shots.clear()
	if first:
		boss.first_claimed = true
		_award_first(info)
	else:
		for i in range(2 if boss.fierce else 1):
			life.data.warehouse.append(_rough("秘境毛料",250000+int(info.stars)*75000,3))
			if rng.fraction("boss") < (.7 if boss.fierce else .25): life.data.warehouse.append({"uid":life.uid("relic_box"),"species":"dusty_relic","kind":"antique_relic","name":"未鉴定古玩盲匣","value":180000,"rarity":4,"boss":true})
			if rng.fraction("boss") < (.6 if boss.fierce else .15): life.data.warehouse.append({"uid":life.uid("egg"),"kind":"cub","species":"tiger","name":"星辉异兽幼崽蛋","variant":"星辉","variant_factor":3.2,"rarity":4,"value":95000,"trait":"亲和","effect":"capture","bonus":.025,"size":1.0})
	life.data.warehouse.append({"uid":life.uid("bossloot"),"species":active_region,"kind":"trophy","name":info.name+"战利品","value":CombatSystem.estimate(boss),"boss":true,"quality":CombatSystem.GRADES[CombatSystem.grade(boss)],"part":"fang","rarity":4,"variant":"原色"})
	life.unlock_for_day()
	announced.emit(info.name+"讨伐完成！秘境宝库已入万物行仓库。")
	return ""

func _award_first(info: Dictionary) -> void:
	var mark = "mark:"+active_region
	life.data.unique_rewards[mark] = true
	life.data.warehouse.append({"uid":life.uid("mark"),"kind":"boss_mark","name":HabitatPlan.NAMES[active_region]+"领主印记","species":active_region,"boss":true,"value":0,"rarity":5})
	for id in info.rewards:
		life.data.unique_rewards[id] = true
		if id.ends_with("recipe"):
			life.data.warehouse.append({"uid":life.uid("blueprint"),"species":id,"kind":"blueprint","name":{"tiger_recipe":"烬虎太刀谱","aquarium_recipe":"生态深水巨缸图","bow_recipe":"苍穹雷弓图","hammer_recipe":"熔岩霸王锤图","daggers_recipe":"霜魄双刺图","gun_recipe":"天工万象符铳图"}.get(id,id),"value":0,"rarity":5,"boss":true})
	match active_region:
		"wild":
			life.data.warehouse.append(_rough("虎王赤珀原石",rng.integer("boss",350000,500000),4))
			_ingredient("tiger_food","虎骨鲜竹荪",65000)
			if rng.fraction("boss")<.75:
				life.data.warehouse.append({"uid":life.uid("star_tiger"),"species":"tiger","kind":"cub","name":"星辉小虎崽","rarity":4,"variant":"星辉","value":120000,"trait":"亲和","hunger":80,"bond":0,"effect":"capture","shape":"cat","size":1.0})
		"wetland":
			life.data.warehouse.append({"uid":life.uid("pearl"),"species":"dragon_pearl","kind":"treasure","name":"千年泽龙宝珠","value":650000,"rarity":5,"boss":true,"slot":"relic","effect":"water_yield","bonus":.2,"shape":"treasure"})
			_ingredient("turtle_food","灵鳌金裙",95000)
		"meadow":
			life.data.mount_unlocked = true
			life.data.warehouse.append({"uid":life.uid("whistle"),"kind":"artifact","name":"唤风骨哨 · V 乘骑","species":"mount_whistle","value":0,"rarity":5,"boss":true})
			life.data.warehouse.append({"uid":life.uid("ram"),"species":"farm_sheep","kind":"livestock","name":"黄金领主种羊","variant":"星辉","variant_factor":3.2,"rarity":4,"value":380000,"age":4,"boss":true,"golden":true,"shape":"sheep"})
		"gobi":
			life.data.warehouse.append(_rough("裂谷帝王星陨毛料",rng.integer("boss",900000,1600000),5))
			life.data.materials.astral += 8
		"snow":
			life.data.zero_spoilage = true
			life.data.warehouse.append({"uid":life.uid("cold_jade"),"kind":"artifact","name":"万年寒玉髓 · 库存永久零腐损","species":"cold_jade","value":0,"rarity":5,"boss":true})
			state.farm.seeds["aurora_lotus"] = state.farm.seeds.get("aurora_lotus",0)+3
		"desert":
			life.data.warehouse.append({"uid":life.uid("seal"),"species":"gold_seal","kind":"antique_relic","name":"古朝传国金印残宝","value":rng.integer("boss",2000000,3000000),"rarity":5,"boss":true,"slot":"decor","shape":"treasure"})

func _rough(title: String, value: int, quality: int) -> Dictionary:
	return {"id":life.uid("boss_jade"),"kind":"jade","name":title,"value":value,"price":int(value*.35),"cost":0,"weight":12,"cut":false,"clues":["灵脉通透，种质至少冰种"],"inspection":"","boss":true,"rarity":quality,"hidden":{"quality":quality,"color":5,"clarity":5,"cracks":0}}

func _ingredient(id: String, title: String, value: int) -> void:
	life.data.warehouse.append({"uid":life.uid("ingredient"),"species":id,"name":title,"kind":"ingredient","value":value,"rarity":5,"boss":true})
