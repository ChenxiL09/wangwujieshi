class_name BossSystem
extends RefCounted

signal announced(text: String)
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
	life.data.merge({"bosses":{}, "unique_rewards":{}, "mount_unlocked":false, "zero_spoilage":false})
	for key in data:
		if data[key].get("active",false) and life.data.region == key: active_region = key

func start(region: String, fierce: bool = false) -> String:
	if region=="wild" and not life.is_unlocked("wild_boss"): return "第 3 天开放第一号领主悬赏。"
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
		"state":"idle","timer":1.0,"peril":"","stagger":0.0,"stun":0.0,"since_hit":0.0,"flash":0.0,"knock_x":0.0,"knock_y":0.0,
		"cleared":prior.get("cleared",false),"first_claimed":prior.get("first_claimed",false),"last_day":prior.get("last_day",0),
		"fierce":fierce,"move":"","pillars":false,"wheel_parries":0,"parry_baseline":0}
	active_region = region
	projectiles.shots.clear()
	announced.emit(info.name + " · 结界封锁")
	return ""

func tick(delta: float, combat: CombatSystem) -> void:
	if current.is_empty() or not current.active: return
	var boss = current
	if boss.hp <= 0: claim_victory(); return
	if boss.hp <= boss.max_hp * .5 and boss.phase == 1:
		boss.phase = 2
		boss.state = "recover"
		boss.timer = 1.0
		boss.peril = ""
		boss.pillars = active_region == "snow"
		announced.emit(boss.name + " · 二阶段狂暴")
	if boss.move == "wheel":
		var parries: int = int(combat.data.perfect_parries) - int(boss.parry_baseline)
		if parries >= 3:
			boss.posture = boss.max_posture
			boss.stagger = 2.2
			boss.move = ""
			announced.emit("飞轮连续弹反 · 巨像核心破裂！")
	if boss.stagger > 0 or boss.stun > 0: return
	boss.timer -= delta
	if boss.timer > 0: return
	if boss.state == "windup":
		_resolve(combat)
		boss.state = "recover"
		boss.timer = .8 if boss.phase == 2 else 1.15
		boss.peril = ""
	elif boss.state == "recover": boss.state = "idle"; boss.timer = .2
	else:
		var info = LifeCatalog.find("bosses",active_region)
		var pool = info.moves if boss.phase == 2 else info.moves.slice(0,3)
		boss.move = pool[rng.integer("boss",0,pool.size()-1)]
		boss.peril = "thrust" if boss.move in ["thrust","charge"] else ("sweep" if boss.move in ["sweep","slam","dive","spikes","blizzard","lasers"] else "")
		if boss.move == "wheel": boss.parry_baseline = combat.data.perfect_parries
		boss.state = "windup"
		boss.timer = .55 if not boss.peril.is_empty() else .75
		if not boss.peril.is_empty(): combat.feedback.emit("危",Vector2(boss.x,boss.y-90),"peril")

func _resolve(combat: CombatSystem) -> void:
	var boss = current
	var p = Vector2(boss.x,boss.y)
	var to = p.direction_to(combat.position)
	var info = LifeCatalog.find("bosses",active_region)
	var damage: float = info.damage * (1.35 if boss.fierce else 1) * (1.1 if boss.phase == 2 else 1)
	match boss.move:
		"claw":
			for i in range(3): projectiles.emit_shot(p+to*40,to,damage,"enemy",{"v":to*220,"delay":i*.20,"life":1.2})
		"fan": projectiles.fan(p,to,damage,5,.23)
		"ring": projectiles.ring(p,damage,12 if boss.phase == 2 else 8,rng.fraction("boss"))
		"thrust", "charge", "spin":
			var target = combat.position
			boss.x = clampf(target.x, 980, 1580)
			boss.y = clampf(target.y, 140, 680)
			if target.distance_to(Vector2(boss.x,boss.y)) < 80: combat.receive_hit(damage,boss,not boss.peril.is_empty())
			if boss.armored and (target.distance_to(HabitatPlan.BOSS_CENTER) > 300 or combat.data.main == "hammer"): boss.stun=2.2; boss.posture+=80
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
			if not behind_pillar(combat.position): combat.receive_hit(damage*1.8,boss,true)
		"vortex":
			projectiles.ring(p,damage,16)
			combat.feedback.emit("风眼 · 翻滚脱离",combat.position,"peril")
		"wheel":
			projectiles.emit_shot(p,to,damage,"enemy",{"v":to*155,"homing":true,"radius":10,"life":6.0})

func behind_pillar(point: Vector2) -> bool:
	if not current.get("pillars",false): return false
	for offset in [Vector2(-130,-80),Vector2(130,-80),Vector2(-130,120),Vector2(130,120)]:
		var pillar = HabitatPlan.BOSS_CENTER + offset
		var shadow = Geometry2D.get_closest_point_to_segment(pillar,HabitatPlan.BOSS_CENTER,point)
		if shadow.distance_to(pillar)<30 and point.distance_to(HabitatPlan.BOSS_CENTER)>pillar.distance_to(HabitatPlan.BOSS_CENTER): return true
	return false

func claim_victory() -> String:
	if current.is_empty() or not current.active or current.hp > 0: return "领主尚未被击败。"
	var boss = current
	var info = LifeCatalog.find("bosses",active_region)
	var first: bool = not boss.first_claimed
	var bounty = int(info.cash) if first else int(info.cash*.25)
	var err = life.tx.commit("领主悬赏_"+info.name,bounty,0)
	if not err.is_empty(): return err
	boss.active = false
	boss.cleared = true
	boss.last_day = state.day
	projectiles.shots.clear()
	if first:
		boss.first_claimed = true
		_award_first(info)
	else:
		for i in range(2 if boss.fierce else 1):
			life.data.warehouse.append(_rough("秘境毛料",250000+int(info.stars)*75000,3))
			if rng.fraction("boss") < (.7 if boss.fierce else .25): life.data.warehouse.append({"uid":life.uid("relic_box"),"species":"dusty_relic","kind":"antique_relic","name":"未鉴定古玩盲匣","value":180000,"rarity":4,"boss":true})
			if rng.fraction("boss") < (.6 if boss.fierce else .15): life.data.warehouse.append({"uid":life.uid("egg"),"kind":"cub","species":"tiger","name":"星辉异兽幼崽蛋","variant":"星辉","variant_factor":3.2,"rarity":4,"value":95000,"trait":"亲和","effect":"capture","bonus":.025,"size":1.0})
	life.data.warehouse.append({"uid":life.uid("bossloot"),"species":active_region,"kind":"trophy","name":info.name+"战利品","value":int(info.cash*.2),"boss":true,"quality":"完美" if boss.get("executed",false) else "完整","part":"fang","rarity":4,"variant":"原色"})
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
