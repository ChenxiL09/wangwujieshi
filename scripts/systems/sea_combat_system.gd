class_name SeaCombatSystem
extends RefCounted

signal notice(message: String)
signal effect(cue: String, at: Vector2)
signal encounter(title: String, subtitle: String)

const FAUNA = {
	"coast":[["saw","冲锋锯鳐",88], ["puffer","剧毒刺球河豚",63]],
	"reef":[["jelly","电光灯母",107], ["crab","潜伏暗礁巨蟹",143]],
	"abyss":[["squid","墨雾大王乌贼",173], ["lure","深渊灯笼巨鮟鱇",189]],
	"star":[["lure","星渊灯笼巨鮟鱇",210], ["squid","陨海墨魇",255]]
}
var voyage: VoyageSystem
var rng: RNGService
var bosses: SeaBossSystem
var projectiles = ProjectileSystem.new()
var at = Vector2.ZERO
var heading = Vector2.UP
var velocity = Vector2.ZERO
var clock = 0.0
var drift_left = 0.0
var drift_cooldown = 0.0
var bow_cooldown = 0.0
var cannon_cooldown = 0.0
var sonar_time = 0.0
var sonar_cooldown = 0.0
var sonar_center = Vector2.ZERO
var harpoon_charge = -1.0
var ammo = 0
var ink_time = 0.0
var impact_time = 0.0
var rope_target = ""
var route: String:
	get: return voyage.life.data.route
var data: Dictionary:
	get: return voyage.data.sea_battle

func _init(sailing: VoyageSystem, randoms: RNGService) -> void:
	voyage = sailing
	rng = randoms
	bosses = SeaBossSystem.new(voyage)
	voyage.data.merge({"sea_battle":{}})
	data.merge({"trip":-1,"enemies":[],"rites":[],"detected":[],"salvaged":[],"pirates":false,"king":false,"false_rescue":false})
	for key in ["rites","detected","salvaged"]:
		data[key] = data[key].map(func(index): return int(index))

func enter() -> void:
	if int(data.trip) == int(voyage.data.serial): return
	data.merge({"trip":voyage.data.serial,"enemies":[],"rites":[],"detected":[],"salvaged":[],"pirates":false,"king":false,
		"false_rescue":route == "abyss" and rng.fraction("sea_combat") < .46},true)
	velocity = Vector2.ZERO
	heading = Vector2.UP
	clock = 0
	rope_target = ""
	drift_left = 0
	drift_cooldown = 0
	bow_cooldown = 0
	cannon_cooldown = 0
	sonar_time = 0
	sonar_cooldown = 0
	ink_time = 0
	harpoon_charge = -1
	projectiles.shots.clear()
	var sites = SeaPlan.salvage_points(route)
	for i in range(2):
		var place: Vector2 = sites[(i+1)%sites.size()] + Vector2(58,-74)
		if not SeaPlan.walkable(route,place): place = sites[(i+1)%sites.size()]
		_spawn(FAUNA[route][i],place)

func _spawn(spec: Array, place: Vector2) -> void:
	data.enemies.append({"id":voyage.life.uid("sea_enemy"),"kind":spec[0],"name":spec[1],"hp":spec[2],"max_hp":spec[2],
		"x":place.x,"y":place.y,"condition":44,"phase":1,"timer":1.2,"cooldown":0.0,"flash":0.0,"tether":0.0,"face":0.0})

func king() -> Dictionary:
	for enemy in data.enemies:
		if enemy.get("boss",false) and enemy.hp > 0: return enemy
	return {}

func motion(intent: Vector2, fast: bool, delta: float) -> Vector2:
	if intent.length_squared() > .05:
		var turn = 4.4 if drift_left > 0 else (2.15 if fast else 3.5)
		heading = heading.rotated(clampf(heading.angle_to(intent),-turn*delta,turn*delta))
	var gear = .86 if voyage.data.escort else 1.0
	var burden = 1.0 - float(voyage.data.sea_hold.size()) / voyage.salvage_capacity() * .19
	var wind = 1 + heading.dot(voyage.wind()) * .24
	var speed = (225 if fast else 153) * gear * wind * burden * (1.2 if voyage.data.get("galley_active",false) else 1.0)
	var estate = voyage.life.home
	if estate.data.dream=="wind": speed *= 1.25 if estate.has_set("warm") else 1.20
	if estate.has_set("sea"): speed *= 1.12
	var desired = heading * speed if intent.length_squared() > .05 else Vector2.ZERO
	var flow = SeaPlan.current(route,at,voyage.life.data.minute)
	if drift_left > 0: desired = velocity.rotated(heading.cross(velocity.normalized()) * delta * 2.8) + heading * 88
	velocity = velocity.lerp(desired,minf(1,delta*(5.0 if drift_left > 0 else 2.25)))
	return (velocity + flow) * delta

func begin_bow() -> void:
	if bow_cooldown <= 0: harpoon_charge = 0

func release_bow(aim: Vector2) -> void:
	if harpoon_charge < 0: return
	var charge = minf(harpoon_charge / .60,1)
	harpoon_charge = -1
	bow_cooldown = .48
	var mount = int(voyage.data.armaments.bow)
	var direction = heading.rotated(clampf(heading.angle_to(aim), -.85, .85)) if aim != Vector2.ZERO else heading
	if mount == 1:
		velocity += heading * 220
		drift_left = maxf(drift_left,.19)
		projectiles.emit_shot(at+heading*35,heading,42.0+charge*32,"player",{"v":heading*530,"radius":24.0,"life":.18,"gear":"ram"})
	else:
		var gear = "harpoon" if mount == 0 else "rail"
		projectiles.emit_shot(at+heading*21,direction,lerpf(27,64,charge)*(1.20 if mount == 2 else 1.0),"player",
			{"v":direction * (510 + charge*265),"radius":8.0,"life":.85,"gear":gear,"pierce":3 if mount == 2 else 1})
	effect.emit("cannon" if mount != 0 else "swing",at)

func broadside(aim: Vector2) -> void:
	if cannon_cooldown > 0: return
	cannon_cooldown = 1.12/(1.2 if voyage.data.get("galley_active",false) else 1.0)
	var axis = heading.orthogonal()
	if axis.dot(aim) < 0: axis = -axis
	var equipment = int(voyage.data.armaments.side)
	var gear = ["cannon","chain","fire"][ammo]
	var power = [21.0,14.0,28.0][ammo]*(1 + equipment*.13)
	projectiles.fan(at+axis*19,axis,power,5,.23,"player",{"speed":470.0,"radius":7.0,"life":.75,"gear":gear})
	velocity -= axis*28
	effect.emit("cannon",at+axis*34)

func switch_ammo() -> void:
	ammo = (ammo + 1) % (1 + int(voyage.data.armaments.side))
	notice.emit(["青铜散弹","断帆链弹","符文雷火弹"][ammo])

func drift(intent: Vector2) -> void:
	if drift_cooldown > 0: return
	drift_left = .33
	drift_cooldown = 1.28
	var turn = signf(heading.cross(intent))
	heading = heading.rotated((1.0 if turn == 0 else turn) * .74)
	velocity += heading * 125
	projectiles.clear_near(at,heading,true,66)
	var stern = int(voyage.data.armaments.stern)
	if stern > 0:
		for i in [-1,1]:
			projectiles.emit_shot(at-heading*40+heading.orthogonal()*i*23,Vector2.ZERO,33 if stern == 1 else 18,"player",
				{"v":Vector2.ZERO,"life":3.5,"radius":30.0,"gear":"mine" if stern == 1 else "chain","pierce":3})
	effect.emit("splash",at)

func ping() -> void:
	if sonar_cooldown > 0: return
	sonar_cooldown = 3.7
	sonar_time = 2.35
	sonar_center = at
	var mast: int = voyage.data.armaments.mast
	if mast == 1:
		sonar_time = 3.3
		for enemy in data.enemies:
			var point = Vector2(enemy.x,enemy.y)
			if enemy.hp <= 0 or at.distance_to(point) > 280 or at.direction_to(point).dot(heading) < .62: continue
			enemy.tether = maxf(enemy.tether,1.7)
			enemy.flash = .18
	var sites = SeaPlan.salvage_points(route)
	for i in range(sites.size()):
		if at.distance_to(sites[i]) < (730 if mast == 0 else 615) and i not in data.detected: data.detected.append(i)
	if route == "abyss" and data.false_rescue: notice.emit("声呐回波 · 求援点下方有异常生物。")
	effect.emit("sonar",at)

func ritual(index: int) -> String:
	if data.king: return "本趟航程已唤醒海王。"
	if index < 0 or index >= SeaPlan.ritual_points(route).size(): return "没有这处海王机关。"
	if index in data.rites: return "这里已经共鸣。"
	if route == "reef" and sonar_time <= 0: return "先用 R 声呐找出水下古钟。"
	data.rites.append(index)
	if data.rites.size() == SeaPlan.ritual_points(route).size(): _summon()
	else: notice.emit("%s  %d / %d" % [SeaPlan.RITUALS[route],data.rites.size(),SeaPlan.ritual_points(route).size()])
	return ""

func _summon() -> void:
	data.king = true
	data.enemies.append_array(bosses.fleet(route,SeaPlan.arena(route)))
	encounter.emit(SeaBossSystem.NAMES[route],SeaBossSystem.STAGES[route])

func salvage(index: int, perfect: bool) -> String:
	if not voyage.data.active or index not in data.detected or index in data.salvaged: return "尚未发现可打捞物。"
	if voyage.data.sea_hold.size() >= voyage.salvage_capacity(): return "船舱已满，丢弃一份海货或先返港。"
	data.salvaged.append(index)
	var key = "treasure_" + route
	var uses: Dictionary = voyage.life.data.resource_uses
	uses[key] = int(uses.get(key,0)) + 1
	var depth = SeaPlan.ROUTES.find(route)
	var hold_bonus = minf(voyage.cargo_value() / 300000.0,.6)
	var pool = LifeCatalog.all("treasures").filter(func(t): return t.id != "relic_mermaid_eye" and (t.rarity >= 3 if perfect else t.rarity <= 3))
	var item: Dictionary = pool[rng.integer("sea_combat",0,pool.size()-1)].duplicate(true)
	var banner = 1.22 if int(voyage.data.armaments.mast) == 2 and sonar_time > 0 else 1.0
	item.merge({"uid":voyage.life.uid("salvage"),"kind":"treasure","species":item.id,"origin":"sea","shape":"treasure",
		"value":roundi(item.price*(1+depth*.30+hold_bonus)* (1.65 if perfect else .56)*banner),"quality":"绝世" if perfect else "普通"},true)
	voyage.store(item)
	if not perfect: _spawn(FAUNA[route][0], at + Vector2(70,-104))
	notice.emit("%s · %s 已装舱" % [item.quality,item.name])
	effect.emit("sonar" if perfect else "splash",at)
	return ""

func tick(delta: float) -> String:
	clock += delta
	_companion_salvage()
	if harpoon_charge >= 0: harpoon_charge += delta
	drift_left = maxf(0,drift_left-delta)
	drift_cooldown = maxf(0,drift_cooldown-delta)
	bow_cooldown = maxf(0,bow_cooldown-delta)
	cannon_cooldown = maxf(0,cannon_cooldown-delta)
	sonar_time = maxf(0,sonar_time-delta)
	sonar_cooldown = maxf(0,sonar_cooldown-delta)
	impact_time = maxf(0,impact_time-delta)
	ink_time = maxf(0,ink_time-delta)
	if not data.pirates and voyage.cargo_value() >= 145000 and at.distance_to(SeaPlan.SPAWN) > 310: _ambush()
	if route == "coast" and not data.king and voyage.cargo_value() >= 300000 and at.distance_to(SeaPlan.arena(route)) < 450: _summon()
	for enemy in data.enemies:
		if enemy.hp <= 0: continue
		if enemy.get("boss",false): enemy.fight_seconds = float(enemy.get("fight_seconds",0.0))+delta
		_advance_enemy(enemy,delta)
	_tick_shots(delta)
	return voyage.wreck() if voyage.data.hull <= 0 else ""

func _companion_salvage() -> void:
	var home = voyage.life.home
	if clock<20 or int(data.get("pet_haul_trip",-1))==int(voyage.data.serial) or home.active_talent()!="fish":
		return
	if at.distance_to(SeaPlan.SPAWN)<310: return
	var pet = home.companion()
	if home.gift_roll(pet,"voyage:%d"%voyage.data.serial)>=66 or voyage.data.sea_hold.size()>=voyage.salvage_capacity(): return
	data.pet_haul_trip = voyage.data.serial
	var item = {"uid":voyage.life.uid("pet_sea"),"name":"伴宠捞回的潮音海螺","species":"shell","kind":"treasure",
		"value":42000,"rarity":3,"slot":"decor","origin":"sea","shape":"treasure"}
	if voyage.store(item): notice.emit(pet.get("nickname",pet.name)+"从舷边捞回一件海珍。")

func _ambush() -> void:
	data.pirates = true
	for step in [-1,1]:
		var p = at + heading * 290 + heading.orthogonal()*step*130
		if SeaPlan.walkable(route,p): _spawn(["pirate","黑帆走私快船",112],p)
	notice.emit("黑帆号角 · 海盗盯上了你的货舱")

func _advance_enemy(enemy: Dictionary, delta: float) -> void:
	enemy.flash = maxf(0,enemy.flash-delta)
	enemy.tether = maxf(0,enemy.tether-delta)
	var p = Vector2(enemy.x,enemy.y)
	var distance = p.distance_to(at)
	var lead = p.direction_to(at)
	if enemy.kind == "barrel" or distance > 640: return
	if enemy.kind == "crab" and sonar_time <= 0 and distance > 95 and enemy.hp == enemy.max_hp: return
	enemy.face = lead.angle() if enemy.kind != "pirate" and enemy.kind != "coast" else lerp_angle(enemy.face,lead.angle()+.42,delta*.9)
	var is_boss = enemy.get("boss",false)
	if is_boss and enemy.phase == 1 and enemy.hp <= enemy.max_hp*.5:
		enemy.phase = 2
		enemy.timer = 1.4
		encounter.emit("二阶段",SeaBossSystem.STAGES[route])
	enemy.timer -= delta
	if distance > 110 and enemy.kind not in ["tentacle","crab"]:
		var speed = (66.0 if is_boss else 95.0) * (.44 if enemy.tether > 0 else 1.0)
		var offset = lead.rotated(.42 if enemy.kind in ["pirate","coast"] else .0) * speed * delta
		if SeaPlan.walkable(route,p+offset):
			enemy.x += offset.x
			enemy.y += offset.y
	if enemy.timer <= 0 and distance < 475:
		_enemy_fire(enemy,p,lead)
		enemy.timer = (1.78 if enemy.phase == 2 else 2.7) + rng.fraction("sea_combat")*.7

func _enemy_fire(enemy: Dictionary, p: Vector2, lead: Vector2) -> void:
	if enemy.kind in ["tentacle","crab","star","puffer"]:
		projectiles.blast(at+velocity*.32,18 if enemy.kind != "star" else 28,48 if enemy.kind != "star" else 80,.54)
	elif enemy.kind in ["pirate","coast","abyss","jelly"]:
		projectiles.fan(p,lead,12.0 if enemy.phase == 1 else 17.0,6 if enemy.get("boss",false) else 3,.21,"enemy",{"speed":238.0,"life":2.4})
	else:
		projectiles.emit_shot(p,lead,17,"enemy",{"v":lead*325,"radius":14.0,"life":1.5,"gear":"ink" if enemy.kind == "squid" or enemy.kind == "reef" else "wake"})

func _tick_shots(delta: float) -> void:
	for shot in projectiles.shots.duplicate():
		shot.life -= delta
		if shot.life <= 0:
			projectiles.shots.erase(shot)
			continue
		shot.p += shot.v * delta
		if shot.delay > 0:
			shot.delay -= delta
			continue
		if shot.owner == "player": _hit_foes(shot)
		elif shot.p.distance_to(at) < shot.radius + 22:
			projectiles.shots.erase(shot)
			if drift_left > 0:
				var threat = _nearest(shot.p,197)
				if not threat.is_empty(): threat.condition = mini(124,int(threat.condition)+12)
				continue
			voyage.data.hull = maxf(0,voyage.data.hull-shot.damage)
			if shot.get("gear","") == "ink": ink_time = 3.1
			impact_time = .22
			effect.emit("splash",at)

func _hit_foes(shot: Dictionary) -> void:
	for enemy in data.enemies:
		var p = Vector2(enemy.x,enemy.y)
		if enemy.hp <= 0 or enemy.id in shot.hit or p.distance_to(shot.p) > shot.radius + (47 if enemy.get("boss",false) else 24): continue
		var multiplier = bosses.damage_scale(enemy,shot,at,sonar_time > 0,clock) if enemy.get("boss",false) else 1.0
		var gear: String = shot.get("gear","")
		var precision = gear in ["harpoon","rail","chain"]
		if multiplier > 0:
			var before = CombatSystem.grade(enemy)
			enemy.condition = clampi(int(enemy.condition)+(22 if gear == "harpoon" else (12 if precision else -4)),0,124)
			var strike: float = shot.damage*multiplier
			if enemy.get("boss",false) and enemy.kind == "star" and enemy.phase == 2 and multiplier > 2 and enemy.get("cores",3) > 0:
				enemy["cores"] = int(enemy.get("cores",3)) - 1
				notice.emit("星核碎裂  %d / 3" % [3-int(enemy.cores)])
				if enemy.cores == 0: strike += enemy.max_hp * .22
			enemy.hp = maxf(0,enemy.hp-strike)
			enemy.flash = .14
			if precision:
				enemy.tether = 2.2
				rope_target = enemy.id if gear == "harpoon" else rope_target
			if before != CombatSystem.grade(enemy) and precision:
				notice.emit("%s · %s" % [enemy.name,CombatSystem.GRADES[CombatSystem.grade(enemy)]])
			if enemy.hp <= 0: _claim(enemy)
		shot.hit.append(enemy.id)
		shot.pierce -= 1
		effect.emit("splash",p)
		if shot.pierce <= 0: projectiles.shots.erase(shot); return

func _nearest(point: Vector2, reach: float) -> Dictionary:
	var best = {}
	for enemy in data.enemies:
		var d = point.distance_to(Vector2(enemy.x,enemy.y))
		if enemy.hp <= 0 or d >= reach: continue
		best = enemy
		reach = d
	return best

func _claim(enemy: Dictionary) -> void:
	if enemy.kind in ["tentacle","barrel"]:
		for king in data.enemies:
			if not king.get("boss",false) or king.hp <= 0: continue
			king.parts = maxi(0,int(king.parts)-1)
			if enemy.kind == "barrel": king.hp = maxf(1,king.hp-62)
		return
	var rank = CombatSystem.grade(enemy)
	var item: Dictionary
	if enemy.get("boss",false):
		item = bosses.claim(route,enemy)
		voyage.life.home.record_honor("sea:"+route,float(enemy.get("fight_seconds",0.0)),CombatSystem.GRADES[rank])
		FuturesSystem.move_tomorrow(voyage.state,"sea_relic",.13)
		FuturesSystem.move_tomorrow(voyage.state,"sea_fish",.16)
	elif enemy.kind == "pirate":
		item = {"uid":voyage.life.uid("pirate"),"name":"黑帆走私盲匣","kind":"antique_relic","species":"dusty_relic","value":82000,"rarity":4,"origin":"sea"}
		FuturesSystem.move_tomorrow(voyage.state,"sea_relic",.07)
	elif rank >= 3:
		item = {"uid":voyage.life.uid("sea_food"),"name":enemy.name+" · 鲜活海珍","kind":"ingredient","species":"deep_delicacy",
			"quality":CombatSystem.GRADES[rank],"value":roundi(17500*CombatSystem.VALUES[rank]),"rarity":5,"origin":"sea"}
	else:
		item = {"uid":voyage.life.uid("sea_scale"),"name":enemy.name+"的硬鳞","kind":"sea_material","value":21500,"count":1}
	if voyage.store(item): notice.emit(item.name+" 已入船舱")
	elif enemy.get("boss",false):
		var weakest = 0
		for i in range(1,voyage.data.sea_hold.size()):
			if voyage.data.sea_hold[i].value < voyage.data.sea_hold[weakest].value: weakest = i
		voyage.data.sea_hold[weakest] = item
		notice.emit("海王珍宝入舱 · 替换最低估值货物")
	else: notice.emit("船舱已满 · 本次战利品随浪漂走")

func false_rescue() -> String:
	if not data.false_rescue: return ""
	data.false_rescue = false
	_spawn(["lure","拟态海妖",142],at+Vector2(45,-136))
	return "求援声断了。诱饵灯下露出了海妖。"

func trader() -> Dictionary:
	if SeaPlan.ROUTES[posmod(int(voyage.state.seed)+int(voyage.state.day),4)] != route: return {}
	if int(voyage.data.get("trade_day",0)) == int(voyage.state.day): return {}
	return {"title":"无名黑市船","door":Vector2(2060,1448),"owner":"用海货交换禁忌改装","page":19,"selected":"sea_trader","local":true}

func trade(index: int) -> String:
	var items: Array = voyage.data.sea_hold
	if trader().is_empty() or index < 0 or index >= items.size() or items[index].value < 26000: return "需要一件估值至少 ¥260 的临时海货。"
	items.remove_at(index)
	voyage.data["trade_day"] = voyage.state.day
	voyage.data.armed_parts["stern:1"] = true
	voyage.data.armaments.stern = 1
	return ""
