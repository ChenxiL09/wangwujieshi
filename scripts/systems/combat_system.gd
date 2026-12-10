class_name CombatSystem
extends RefCounted

signal feedback(text: String, point: Vector2, kind: String)
signal rescued

const COMBO = [1.0, 1.15, 1.65]
const DURATIONS = [.20, .20, .34]
var state: Dictionary
var life: LifeSystem
var wild: WildernessSystem
var rng: RNGService
var projectiles: ProjectileSystem
var position = Vector2.ZERO
var facing = Vector2.RIGHT
var dodge_direction = Vector2.RIGHT
var dash_left = 0.0
var dash_speed = 390.0
var pending_position = Vector2.INF
var skill_kind = ""
var hit_stop = 0.0
var flash = 0.0
var skill_time = 0.0
var skill_center = Vector2.ZERO
var skill_pulse = 0.0
var r_held = false
var data: Dictionary:
	get: return life.data.combat
var hp: float:
	get: return life.data.health
	set(value): life.data.health = clampf(value, 0, 100)

func _init(shared: Dictionary, living: LifeSystem, wilderness: WildernessSystem, randoms: RNGService, bullets: ProjectileSystem) -> void:
	state = shared
	life = living
	wild = wilderness
	rng = randoms
	projectiles = bullets
	data.merge({"max_hp": 100, "qi": 0.0, "main": "katana", "off": "katana", "combo": 0, "combo_time": 0.0,
		"cooldown": 0.0, "dodge_cooldown": 0.0, "iframe": 0.0, "block_time": 99.0, "switch_time": 0.0,
		"kill_streak": 0, "shrine_buffs": [], "expedition_bag": [], "channeling": false, "channel_time": 0.0,
		"weapons": {"katana": {"tier": 1, "enhance": 0}},
		"counter_crit": false, "chests": {}, "shrines": {}, "grave": {}, "mounted": false, "kills": 0, "perfect_parries": 0, "armor_time": 0.0, "tutorial_rewarded":false})

func weapon() -> Dictionary:
	return LifeCatalog.find("weapons", data.main)

func gain_qi(amount: float) -> void:
	data.qi = minf(100, data.qi + amount)

func has_buff(id: String) -> bool:
	return id in data.shrine_buffs

func prepare(enemy: Dictionary) -> void:
	var strength = int(enemy.get("danger", 1))
	enemy.merge({"max_hp": 45 + strength * 22, "hp": 45 + strength * 22, "max_posture": 60 + strength * 18,
		"posture": 0.0, "stagger": 0.0, "since_hit": 0.0, "flash": 0.0, "stun": 0.0, "knock_x": 0.0, "knock_y": 0.0})

func enemies() -> Array:
	var list = wild.residents(life.data.region).filter(func(e): return e.kind == "animal")
	for enemy in list: prepare(enemy)
	return list

func nearest(list: Array, reach: float = 180, origin: Vector2 = Vector2.INF) -> Dictionary:
	var at = position if origin == Vector2.INF else origin
	var result = {}
	for enemy in list:
		if enemy.hp <= 0: continue
		var distance = at.distance_to(Vector2(enemy.x, enemy.y))
		if distance < reach:
			reach = distance
			result = enemy
	return result

func tick(delta: float, list: Array = []) -> void:
	flash = maxf(0, flash - delta)
	hit_stop = maxf(0, hit_stop - delta)
	for key in ["cooldown", "combo_time", "dodge_cooldown", "iframe", "switch_time", "armor_time"]: data[key] = maxf(0, data[key] - delta)
	data.block_time += delta
	if data.combo_time <= 0: data.combo = 0
	if data.channeling:
		data.channel_time += delta
		if data.channel_time >= .95:
			if data.qi >= 50:
				data.qi -= 50
				hp += 38 if has_buff("spring") else 28
				feedback.emit("聚气 +28", position, "heal")
			data.channeling = false
	for enemy in list: _tick_enemy(enemy, delta)
	_tick_skill(delta, list)
	var grave: Dictionary = data.grave
	if not grave.is_empty() and state.day > grave.day + 1: data.grave = {}

func _tick_enemy(enemy: Dictionary, delta: float) -> void:
	prepare(enemy)
	enemy.since_hit += delta
	if enemy.get("bleed",0)>0:
		enemy.bleed = maxf(0,enemy.bleed-delta)
		if enemy.hp>0: damage_enemy(enemy,delta*6,0,Vector2.ZERO)
	for key in ["stagger", "flash", "stun"]: enemy[key] = maxf(0, enemy[key] - delta)
	if enemy.since_hit > 3 and enemy.stagger <= 0:
		enemy.posture = maxf(0, enemy.posture - enemy.max_posture * .12 * delta * (.5 if enemy.hp < enemy.max_hp * .5 else 1))
	enemy.knock_x = move_toward(enemy.knock_x, 0, delta * 100)
	enemy.knock_y = move_toward(enemy.knock_y, 0, delta * 100)

func attack(list: Array, direction: Vector2 = Vector2.RIGHT, charge: float = 0) -> Dictionary:
	if not life.guard().is_empty() or data.cooldown > 0 or data.channeling or hp <= 0: return {"error": "未就绪"}
	facing = direction.normalized() if direction != Vector2.ZERO else facing
	for enemy in list:
		if enemy.hp > 0 and enemy.stagger > 0 and position.distance_to(Vector2(enemy.x, enemy.y)) < 82:
			_execute(enemy)
			data.cooldown = .34
			return {"stage": 3, "multiplier": 1.65, "execution": true}
	var stage: int = data.combo
	data.combo = (stage + 1) % 3
	data.combo_time = .85
	data.cooldown = DURATIONS[stage] * weapon().speed
	var owned: Dictionary = data.weapons[data.main]
	var damage: float = weapon().damage[int(owned.tier) - 1] * (1 + owned.enhance * .12) * COMBO[stage]
	if owned.get("affix","")=="锋锐": damage*=1.1
	var critical: bool = charge >= .75 or data.counter_crit
	if critical: damage *= 1.75
	if data.switch_time > 0: damage *= 1.15; data.switch_time = 0
	data.counter_crit = false
	if data.main == "hammer" and (charge >= .75 or stage == 2): data.armor_time = .5
	if weapon().ranged: _ranged(damage, critical)
	else: _melee(list, damage, stage)
	feedback.emit("挥斩", position + facing * 40, "swing")
	return {"stage": stage + 1, "multiplier": COMBO[stage], "damage": damage, "critical": critical}

func _ranged(damage: float, charged: bool) -> void:
	if has_buff("keen"): damage *= 1.2
	if data.main == "gun":
		projectiles.fan(position, facing, damage, 2 + int(data.weapons.gun.tier), .18, "player")
	else:
		projectiles.emit_shot(position, facing, damage, "player", {"v": facing * 430, "pierce": 3 if charged else 1})

func _melee(list: Array, damage: float, stage: int) -> void:
	projectiles.clear_near(position, facing)
	for enemy in list.duplicate():
		var to = position.direction_to(Vector2(enemy.x, enemy.y))
		if enemy.hp <= 0 or position.distance_to(Vector2(enemy.x, enemy.y)) > 92 or to.dot(facing) < .45: continue
		var actual = damage
		if data.main == "daggers" and to.dot(Vector2(enemy.get("face_x", 1), enemy.get("face_y", 0))) > .5:
			actual *= 1.75
			enemy["bleed"] = 3.0
		var posture: float = actual * weapon().posture * (2 if stage == 2 else 1)
		if data.main == "hammer" and enemy.get("armored", false): posture *= 2
		damage_enemy(enemy, actual, posture, facing)
		gain_qi((12 if has_buff("flow") else 8)+(2 if data.weapons[data.main].get("affix","")=="聚灵" else 0))
		hit_stop = .075 if stage == 2 else .04
		if stage == 2 and has_buff("thunder"): projectiles.blast(Vector2(enemy.x, enemy.y), 32, 56, .25, "player")
	if has_buff("empty") and hp >= 100: projectiles.emit_shot(position, facing, damage, "player")

func damage_enemy(enemy: Dictionary, damage: float, posture: float, direction: Vector2, execution: bool = false) -> void:
	prepare(enemy)
	if enemy.hp <= 0: return
	enemy.hp = maxf(0, enemy.hp - damage)
	enemy.posture += posture * (1.35 if has_buff("bone") else 1) * (1.15 if data.weapons[data.main].get("affix","")=="破军" else 1)
	enemy.since_hit = 0.0
	enemy.flash = .08
	if not enemy.get("boss", false):
		enemy.knock_x = direction.x * clampf(damage * .6, 12, 28)
		enemy.knock_y = direction.y * clampf(damage * .6, 12, 28)
	if enemy.posture >= enemy.max_posture: enemy.stagger = 2.2
	feedback.emit(str(roundi(damage)), Vector2(enemy.x, enemy.y - 35), "critical" if execution else "damage")
	if enemy.hp <= 0:
		enemy["executed"] = execution
		if not enemy.get("boss", false): _loot(enemy, execution)

func _execute(enemy: Dictionary) -> void:
	damage_enemy(enemy, enemy.max_hp * .18 if enemy.get("boss", false) else enemy.hp, 0, facing, true)
	enemy.posture = 0.0
	enemy.stagger = 0.0
	enemy.stun = 2.2
	hit_stop = .075
	feedback.emit("破!", Vector2(enemy.x, enemy.y - 45), "execution")

func _loot(enemy: Dictionary, execution: bool) -> void:
	var species = LifeCatalog.find("animals", enemy.species)
	var quality = (3 if rng.fraction("combat") < .8 else 2) if execution else rng.integer("combat", 0, 3)
	if state.has("format_version") and data.kills<2: quality=maxi(quality,2)
	var loot = {"uid": life.uid("trophy"), "name": enemy.name + ("皮毛" if species.part == "fur" else "牙角"),
		"kind": "trophy", "species": enemy.species, "quality": WildernessSystem.QUALITIES[quality], "part": species.part,
		"value": roundi(enemy.value * WildernessSystem.QUALITY_MULT[quality] * loot_rate()), "rarity": enemy.rarity, "variant": enemy.variant, "shape": "treasure"}
	data.expedition_bag.append(loot)
	data.expedition_bag.append({"uid":life.uid("meat"),"name":"鲜兽肉","kind":"ingredient","species":"fresh_meat","value":5000,"rarity":1})
	data.kill_streak += 1
	data.kills += 1
	if state.has("format_version") and data.kills>=2 and not data.tutorial_rewarded:
		data.tutorial_rewarded=true
		data.expedition_bag.append({"uid":life.uid("opening"),"kind":"crafted","name":"竹纹开张摆件","slot":"decor","value":20000,"rarity":2,"shape":"treasure"})
	if data.kill_streak == 12: data.chests[life.data.region] = {"x":position.x+28,"y":position.y,"claimed":false,"day":state.day}
	_bonus_loot()
	life.record("animals", enemy)
	wild._depart(enemy)
	feedback.emit("%s +1 · 连斩 %d" % [loot.name, data.kill_streak], position, "loot")

func loot_rate() -> float:
	return (1 + mini(data.kill_streak, 20) * .03) * (1.4 if has_buff("hunt") else 1) * (1.2 if has_buff("harvest") else 1)

func block() -> void:
	data.block_time = 0.0
	feedback.emit("格挡", position, "block")

func receive_hit(damage: float, attacker: Dictionary = {}, unblockable: bool = false) -> String:
	if data.iframe > 0: return "dodge"
	var window = .22 if data.main == "katana" else .18
	if not unblockable and data.block_time <= window:
		data.perfect_parries += 1
		gain_qi(18)
		if not attacker.is_empty():
			prepare(attacker)
			attacker.posture += rng.integer("combat", 38, 55)
			attacker.stun = .45
			if attacker.posture >= attacker.max_posture: attacker.stagger = 2.2
		if has_buff("blood"): hp += 6
		data.counter_crit = true
		hit_stop = .075
		feedback.emit("弹!", position - Vector2(0,35), "parry")
		return "parry"
	if not unblockable and data.block_time <= .35:
		damage *= .35
		life.data.energy = maxf(0, life.data.energy - 8)
	if data.channeling:
		data.channeling = false
		data.qi = maxf(0, data.qi - 25)
	if has_buff("hunt"): damage *= 1.2
	if has_buff("iron"): damage *= .85
	if data.main == "hammer" and data.armor_time > 0: damage *= .5
	hp -= damage
	data.kill_streak = 0
	flash = .08
	feedback.emit("−%d" % ceili(damage), position - Vector2(0,30), "hurt")
	if hp <= 0: rescue()
	return "hit"

func dodge(direction: Vector2, list: Array = []) -> bool:
	if data.dodge_cooldown > 0 or life.data.energy <= 0 or data.channeling: return false
	life.data.energy = maxf(0, life.data.energy - 10)
	data.iframe = .18
	data.dodge_cooldown = .6 if has_buff("wind") else .75
	dodge_direction = direction.normalized() if direction != Vector2.ZERO else facing
	dash_speed = 390
	dash_left = .20
	for enemy in list:
		if enemy.get("peril", "") == "thrust" and position.distance_to(Vector2(enemy.x,enemy.y)) < 150 and position.direction_to(Vector2(enemy.x,enemy.y)).dot(dodge_direction) > .65:
			enemy.posture += enemy.max_posture * .45
			enemy.peril = ""
			enemy.stun = 1.0
			if enemy.posture >= enemy.max_posture: enemy.stagger = 2.2
			feedback.emit("看破!", position, "parry")
	return true

func swap() -> void:
	if data.main==data.off:return
	var other: String = data.off
	data.off = data.main
	data.main = other
	data.switch_time = .8
	data.combo = 0

func press_r() -> void:
	r_held = true
	data.channeling = true
	data.channel_time = 0.0

func release_r(list: Array) -> bool:
	if not r_held: return false
	r_held = false
	var tap: bool = data.channeling and data.channel_time < .95
	data.channeling = false
	return skill(list) if tap else false

func skill(list: Array) -> bool:
	if data.qi < 35: return false
	data.qi -= 35
	var amount: float = weapon().damage[int(data.weapons[data.main].tier)-1] * 2.5 * (1.25 if has_buff("fire") else 1)
	match data.main:
		"katana":
			for enemy in list:
				var to = Vector2(enemy.x,enemy.y) - position
				if to.length() < 165 and to.normalized().dot(facing) > .3: damage_enemy(enemy, amount, amount, facing)
			projectiles.blast(position+facing*105, amount*.6, 75, .25, "player")
			dash_speed = 675
			dash_left = .2
			dodge_direction = facing
			data.iframe = .2
		"hammer":
			projectiles.clear_near(position, facing, true, 190)
			for enemy in list:
				if position.distance_to(Vector2(enemy.x,enemy.y)) < 190: damage_enemy(enemy,amount,amount*2,facing); enemy.stun=1.2
		"daggers":
			var enemy = nearest(list, 240)
			if not enemy.is_empty():
				pending_position = Vector2(enemy.x,enemy.y) + Vector2(enemy.get("face_x",1),enemy.get("face_y",0))*28
				for i in range(5): damage_enemy(enemy, amount/2, amount/2, facing)
			data.iframe = .45
		"bow", "gun":
			skill_kind = data.main
			skill_time = 2.5 if data.main == "bow" else 6.0
			skill_center = position + facing * 135 if data.main == "bow" else position
			skill_pulse = 0
	feedback.emit(weapon().skill, position, "skill")
	return true

func _tick_skill(delta: float, list: Array) -> void:
	if skill_time <= 0: return
	skill_time -= delta
	skill_pulse -= delta
	if skill_pulse > 0: return
	skill_pulse = .25
	if skill_kind == "bow": projectiles.blast(skill_center + Vector2(rng.integer("combat",-50,50),rng.integer("combat",-50,50)),22,65,.2,"player")
	else:
		projectiles.clear_near(skill_center, facing, false, 115)
		var target = nearest(list, 500, skill_center)
		if not target.is_empty(): projectiles.emit_shot(skill_center,skill_center.direction_to(Vector2(target.x,target.y)),20,"player",{"homing":true})

func rescue() -> void:
	var lost: Array = []
	var count = ceili(data.expedition_bag.size() * .4)
	for i in range(count): lost.append(data.expedition_bag.pop_back())
	data.grave = {"region":life.data.region,"x":position.x,"y":position.y,"day":state.day,"items":lost}
	data.channeling = false
	data.shrine_buffs.clear()
	hp = 40
	life.data.region = "market"
	life.data.positions.market = [570,298]
	projectiles.shots.clear()
	rescued.emit()

func retrieve_grave() -> String:
	var grave: Dictionary = data.grave
	if grave.is_empty() or grave.region != life.data.region or state.day > grave.day+1: return "遗落行囊已经消散。"
	data.expedition_bag.append_array(grave.items)
	data.grave = {}
	return ""

func shrine_choices(index: int) -> Array:
	var key = "%s:%d:%d" % [life.data.region,state.day,index]
	if not data.shrines.has(key):
		var pool = LifeCatalog.all("shrine_buffs").duplicate()
		var offers: Array = []
		for i in range(3): offers.append(pool.pop_at(rng.integer("combat",0,pool.size()-1)).id)
		data.shrines[key] = {"offers":offers,"picked":false}
	return data.shrines[key].offers

func choose_shrine(index: int, id: String) -> String:
	shrine_choices(index)
	var entry: Dictionary = data.shrines["%s:%d:%d" % [life.data.region,state.day,index]]
	if entry.picked or id not in entry.offers: return "这座石龛已祈福或词条无效。"
	entry.picked = true
	data.shrine_buffs.append(id)
	return ""

func open_streak_chest() -> String:
	var chest: Dictionary = data.chests.get(life.data.region,{})
	if chest.is_empty() or chest.claimed or chest.day != state.day: return "猎神宝箱尚未出现或已领取。"
	chest.claimed = true
	data.expedition_bag.append({"uid":life.uid("streak"),"kind":"treasure","name":"猎神灵晶","value":65000,"rarity":4,"shape":"treasure","slot":"decor"})
	return ""

func forge(id: String) -> String:
	if id!="katana" and not life.is_unlocked("weapon_forge"): return "第 5 天开放五系锻造。"
	var info = LifeCatalog.find("weapons",id)
	if info.is_empty(): return "没有这个流派。"
	var owned: Dictionary = data.weapons.get(id,{"tier":0,"enhance":0})
	if owned.tier >= 3: return "已经是三阶神兵。"
	var err = life.pay("锻造_"+info.names[int(owned.tier)],roundi(info.prices[int(owned.tier)]*(.85 if life.data.revival_bundles.get("forge",{}).get("complete",false) else 1)))
	if not err.is_empty(): return err
	owned.tier += 1
	data.weapons[id] = owned
	return ""

func equip(id: String, offhand: bool = false) -> String:
	if not data.weapons.has(id): return "先锻造这把武器。"
	var slot = "off" if offhand else "main"
	data[slot] = id
	return ""

func enhance(id: String) -> String:
	if not data.weapons.has(id): return "先锻造武器。"
	var owned: Dictionary = data.weapons[id]
	var level = int(owned.enhance)
	if level >= 9: return "已强化至 +9。"
	if level==8 and not life.data.revival_bundles.get("forge",{}).get("complete",false): return "巧匠神兵包竣工后开放 +9 突破。"
	var material = "ore" if level < 3 else ("glimmer" if level < 6 else "astral")
	if life.data.materials[material] < 2: return "强化材料不足：" + LifeCatalog.materials()[material].name
	var err = life.pay("武器强化_"+id,8000+level*5000)
	if err.is_empty(): life.data.materials[material]-=2; owned.enhance+=1
	return err

func _bonus_loot() -> void:
	data.expedition_bag.append({"uid":life.uid("coins"),"kind":"coins","name":"散落铜钱","value":roundi(1200*loot_rate()),"rarity":1})
	if rng.fraction("combat") < .12 * (1+mini(data.kill_streak,20)*.03):
		var value = rng.integer("combat",18000,45000)
		data.expedition_bag.append({"id":life.uid("wild_jade"),"kind":"jade","name":"秘境原石毛料","value":value,"price":int(value*.4),"cost":0,"weight":10,"cut":false,"clues":["古老灵脉析出的原石"],"inspection":"","rarity":3,"hidden":{"quality":rng.integer("combat",2,4),"color":4,"clarity":4,"cracks":0}})

func reforge(id: String) -> String:
	if not life.data.revival_bundles.get("forge",{}).get("complete",false): return "先竣工巧匠神兵包，点亮星陨高炉。"
	if not data.weapons.has(id) or life.data.materials.astral<1: return "需要已持有武器与 1 星陨矿。"
	var err=life.pay("高炉副词条重铸",17000)
	if not err.is_empty(): return err
	life.data.materials.astral-=1
	data.weapons[id]["affix"]=["锋锐","破军","聚灵"][rng.integer("combat",0,2)]
	return ""
