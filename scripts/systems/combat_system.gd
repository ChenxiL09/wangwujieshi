class_name CombatSystem
extends RefCounted

signal feedback(text: String, point: Vector2, kind: String)
signal effect(kind: String, point: Vector2, direction: Vector2, strength: int)
signal rescued

const COMBO = [1.0, 1.15, 1.65]
const DURATIONS = [.20, .20, .34]
const GRADES = ["残损", "普通", "完整", "完美", "绝世"]
const VALUES = [.6, 1.0, 1.5, 2.2, 3.5]
const INPUT_BUFFER = .14
const BLADE_CHARGE = .35
const HAMMER_STEPS = [.22, .52, .86]
const BOW_TIMING = Vector2(.62, .77)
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
var charge_id = ""
var charge_time = 0.0
var blade = 0
var magazine = 4
var empowered = 0
var element = ""
var reload_left = 0.0
var counter_left = 0.0
var companion_cooldown = 0.0
var roll_followup = 0.0
var execution_left = 0.0
var attack_stage = 0
var queued: Dictionary = {}
var delayed_slashes: Array[Dictionary] = []
var trial: Dictionary = {}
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
	if enemy.has("condition"): return
	var strength = int(enemy.get("danger", 1))
	enemy.merge({"max_hp": 45 + strength * 22, "hp": 45 + strength * 22, "max_posture": 60 + strength * 18,
		"posture": 0.0, "stagger": 0.0, "since_hit": 0.0, "flash": 0.0, "stun": 0.0, "knock_x": 0.0, "knock_y": 0.0,
		"condition": 76 if enemy.get("leader",false) else 42, "recoil": 0.0, "marks": 0})

static func grade(enemy: Dictionary) -> int:
	return clampi(int(int(enemy.get("condition", 42)) / 25.0), 0, GRADES.size() - 1)

static func estimate(enemy: Dictionary) -> int:
	return roundi(enemy.get("value", 0) * VALUES[grade(enemy)])

func expected_value(enemy: Dictionary) -> int:
	return roundi(estimate(enemy) * (1.0 if enemy.get("boss",false) else loot_rate()))

func improve(enemy: Dictionary, change: int) -> void:
	if enemy.is_empty(): return
	prepare(enemy)
	if enemy.hp <= 0: return
	var before = grade(enemy)
	enemy.condition = clampi(int(enemy.condition) + change, 0, 124)
	var after = grade(enemy)
	if before != after:
		var label = ("损毁 · " if change < 0 else "") + GRADES[after] + "  " + UITheme.money(expected_value(enemy))
		feedback.emit(label, Vector2(enemy.x, enemy.y - (105 if enemy.get("boss", false) else 65)), "appraisal" if change > 0 else "devalue")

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
	execution_left = maxf(0, execution_left - delta)
	counter_left = maxf(0, counter_left - delta)
	roll_followup = maxf(0, roll_followup - delta)
	if reload_left > 0:
		reload_left = maxf(0, reload_left - delta)
		if reload_left == 0: magazine = 4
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
	_companion_strike(delta,list)
	_tick_skill(delta, list)
	_tick_slashes(delta, list)
	_tick_input(delta, list)
	_tick_trial(delta)
	var grave: Dictionary = data.grave
	if not grave.is_empty() and state.day > grave.day + 1: data.grave = {}

func _companion_strike(delta: float, enemies: Array) -> void:
	companion_cooldown = maxf(0,companion_cooldown-delta)
	if companion_cooldown>0 or life.data.region not in HabitatPlan.REGIONS or life.home.active_talent()!="fight": return
	var target = nearest(enemies.filter(func(enemy):return float(enemy.get("stun",0))>0 or float(enemy.get("stagger",0))>0),118)
	if target.is_empty(): return
	target.posture += 25
	target.since_hit = 0.0
	if target.posture>=target.max_posture and target.stagger<=0: break_posture(target)
	companion_cooldown = 18
	var point = Vector2(target.x,target.y-22)
	var pet = life.home.companion()
	feedback.emit(pet.get("nickname",pet.name)+" · 架势 +25",point,"parry")
	effect.emit("hit",point,facing,2)

func _tick_enemy(enemy: Dictionary, delta: float) -> void:
	prepare(enemy)
	enemy.since_hit += delta
	if enemy.get("bleed",0)>0:
		enemy.bleed = maxf(0,enemy.bleed-delta)
		if enemy.hp>0: damage_enemy(enemy,delta*6,0,Vector2.ZERO)
	for key in ["stagger", "flash", "stun", "recoil"]: enemy[key] = maxf(0, enemy[key] - delta)
	if enemy.since_hit > 3 and enemy.stagger <= 0:
		enemy.posture = maxf(0, enemy.posture - enemy.max_posture * .12 * delta * (.5 if enemy.hp < enemy.max_hp * .5 else 1))
	enemy.knock_x = move_toward(enemy.knock_x, 0, delta * 100)
	enemy.knock_y = move_toward(enemy.knock_y, 0, delta * 100)

func begin_attack(list: Array, direction: Vector2) -> void:
	if not life.guard().is_empty() or data.channeling or execution_left > 0: return
	if data.main in ["hammer", "bow"] or (data.main == "katana" and blade == 3 and counter_left <= 0):
		charge_id = data.main
		charge_time = 0.0
		facing = direction.normalized() if direction != Vector2.ZERO else facing
	else: request_action("attack", direction, list)

func release_attack(list: Array, direction: Vector2) -> void:
	if charge_id.is_empty(): return
	var held = charge_time
	charge_id = ""
	charge_time = 0
	request_action("attack", direction, list, held)

func request_action(kind: String, direction: Vector2, list: Array, held: float = 0.0) -> void:
	if not life.guard().is_empty() or execution_left > 0: return
	if _input_ready(kind):
		queued.clear()
		_perform_input(kind, direction, list, held)
	elif data.cooldown <= INPUT_BUFFER or hit_stop > 0:
		queued = {"kind":kind, "direction":direction, "held":held, "time":INPUT_BUFFER}

func _input_ready(kind: String) -> bool:
	if hit_stop > 0 and kind == "attack": return false
	if kind == "dodge" and (data.dodge_cooldown > 0 or life.data.energy <= 0): return false
	if data.channeling: return false
	return data.cooldown <= 0 or (kind != "attack" and attack_stage in [1, 2]) or (kind == "dodge" and data.main == "hammer")

func _perform_input(kind: String, direction: Vector2, list: Array, held: float) -> void:
	match kind:
		"attack": attack(list, direction, held)
		"block":
			charge_id = ""
			data.cooldown = 0
			block()
		"dodge":
			charge_id = ""
			data.cooldown = 0
			dodge(direction, list)

func _tick_input(delta: float, list: Array) -> void:
	if not charge_id.is_empty():
		var previous = charge_time
		charge_time += delta
		if charge_id == "hammer":
			for i in range(HAMMER_STEPS.size()):
				if previous < HAMMER_STEPS[i] and charge_time >= HAMMER_STEPS[i]: effect.emit("charge", position, facing, i + 1)
		elif charge_id == "katana" and previous < BLADE_CHARGE and charge_time >= BLADE_CHARGE:
			effect.emit("charge", position, facing, 3)
	if queued.is_empty(): return
	queued.time -= delta
	if queued.time < -.00001: queued.clear()
	elif _input_ready(queued.kind) and execution_left <= 0:
		var action = queued
		queued = {}
		_perform_input(action.kind, action.direction, list, action.held)
	elif queued.time <= 0: queued.clear()

func reset_transient() -> void:
	cancel_input()
	delayed_slashes.clear()
	hit_stop = 0
	execution_left = 0
	dash_left = 0
	pending_position = Vector2.INF
	skill_time = 0
	counter_left = 0
	data.home_counter = false
	roll_followup = 0
	trial.clear()

func cancel_input() -> void:
	queued.clear()
	charge_id = ""
	charge_time = 0
	r_held = false
	data.channeling = false

func attack(list: Array, direction: Vector2 = Vector2.RIGHT, charge: float = 0) -> Dictionary:
	if not life.guard().is_empty() or data.cooldown > 0 or data.channeling or hp <= 0: return {"error": "未就绪"}
	facing = direction.normalized() if direction != Vector2.ZERO else facing
	for enemy in list:
		if enemy.hp > 0 and enemy.stagger > 0 and position.distance_to(Vector2(enemy.x, enemy.y)) < 92:
			_execute(enemy)
			data.cooldown = .34
			return {"stage": 3, "multiplier": 1.65, "execution": true}
	if data.main == "gun" and magazine <= 0: return {"error":"符匣换弹中"}
	var stages = 4 if data.main == "daggers" else 3
	var stage: int = int(data.combo) % stages
	data.combo = (stage + 1) % stages
	data.combo_time = .85
	attack_stage = stage + 1
	var finisher = stage == stages - 1
	data.cooldown = DURATIONS[2 if finisher else mini(stage, 1)] * weapon().speed
	var multiplier = float(COMBO[2 if finisher else mini(stage, 1)])
	var damage = weapon_power() * multiplier
	var form = _attack_form(charge)
	var critical: bool = form in ["iaido", "quake_perfect", "star_arrow"] or data.counter_crit
	if data.counter_crit:
		if form != "iaido": damage *= 1.5
		if data.get("home_counter",false): damage *= 1.25
	data.home_counter = false
	if data.switch_time > 0: damage *= 1.15
	data.switch_time = 0
	data.counter_crit = false
	effect.emit(form, position, facing, attack_stage)
	match form:
		"iaido": _iaido(damage)
		"quake", "quake_perfect": _quake(list, damage, charge, form == "quake_perfect")
		"arrow", "star_arrow", "gun": _ranged(damage, form, charge)
		_:
			var reach = 110.0 if data.main == "hammer" or form == "rising" else 92.0
			_melee(list, damage, finisher, reach)
			if dash_left <= 0: _dash(facing, 155 + 26 * stage, .075)
	return {"stage": stage + 1, "multiplier": multiplier, "damage": damage, "critical": critical, "form": form}

func weapon_power() -> float:
	var owned: Dictionary = data.weapons[data.main]
	return weapon().damage[int(owned.tier) - 1] * (1 + owned.enhance * .12) * (1.1 if owned.get("affix", "") == "锋锐" else 1.0)

func hammer_level(held: float) -> int:
	return int(held >= HAMMER_STEPS[0]) + int(held >= HAMMER_STEPS[1]) + int(held >= HAMMER_STEPS[2])

func bow_charge(held: float) -> float:
	return held * (1.8 if roll_followup > 0 else 1.0)

func _attack_form(held: float) -> String:
	match data.main:
		"katana":
			if counter_left > 0 or (blade == 3 and held >= BLADE_CHARGE): return "iaido"
			if roll_followup > 0: return "rising"
		"hammer":
			if held >= HAMMER_STEPS[2] and held <= HAMMER_STEPS[2] + .16: return "quake_perfect"
			if hammer_level(held) > 0: return "quake"
		"bow":
			var duration = bow_charge(held)
			return "star_arrow" if duration >= BOW_TIMING.x and duration <= BOW_TIMING.y else "arrow"
		"gun": return "gun"
	return data.main

func _ranged(damage: float, form: String, held: float) -> void:
	if has_buff("keen"): damage *= 1.2
	if data.main == "gun":
		magazine -= 1
		var rune = element if empowered > 0 else ""
		empowered = maxi(0, empowered - 1)
		projectiles.fan(position, facing, damage * (1.35 if not rune.is_empty() else 1.0), 2 + int(data.weapons.gun.tier), .18, "player",
			{"element":rune, "speed":470.0, "life":.48})
		_dash(-facing, 140, .09)
		if magazine == 0: reload_left = .8
	else:
		var perfect = form == "star_arrow"
		projectiles.emit_shot(position, facing, damage * (2.2 if perfect else lerpf(.9, 1.5, minf(bow_charge(held) / .9, 1))),
			"player", {"v":facing * (580 if perfect else 430), "pierce":3 if perfect else 1, "element":"thunder" if perfect else "", "precision":16 if perfect else 0})
	roll_followup = 0

func _melee(list: Array, damage: float, finisher: bool, reach: float) -> void:
	projectiles.clear_near(position, facing, false, reach)
	var hit = false
	for enemy in list:
		var to = position.direction_to(Vector2(enemy.x, enemy.y))
		if enemy.hp <= 0 or position.distance_to(Vector2(enemy.x, enemy.y)) > reach or (to != Vector2.ZERO and to.dot(facing) < .35): continue
		var actual = damage
		var backstab = data.main == "daggers" and to.dot(Vector2(enemy.get("face_x", 1), enemy.get("face_y", 0))) > .5
		if backstab: actual *= 1.75
		if data.main == "daggers": enemy.marks = mini(5, int(enemy.marks) + 1)
		var posture: float = actual * weapon().posture * (2 if finisher else 1)
		var surprised: bool = enemy.get("behavior","") == "ambush" and not enemy.get("revealed",false)
		if surprised:
			enemy["revealed"] = true
			improve(enemy, 36)
			posture = maxf(posture,enemy.max_posture)
		if data.main == "hammer" and enemy.get("armored", false): posture *= 2
		improve(enemy, 16 if backstab else (11 if finisher else -5))
		damage_enemy(enemy, actual, posture, facing)
		if finisher and data.get("meal","") == "tiger" and enemy.hp > 0: enemy["bleed"] = 1.5
		hit = true
		gain_qi((12 if has_buff("flow") else 8)+(2 if data.weapons[data.main].get("affix","")=="聚灵" else 0))
		hit_stop = maxf(hit_stop, .065 if finisher else .025)
		if finisher and has_buff("thunder"): projectiles.blast(Vector2(enemy.x, enemy.y), 32, 56, .25, "player")
	if hit and data.main == "katana": blade = mini(3, blade + 1)
	if has_buff("empty") and hp >= 100: projectiles.emit_shot(position, facing, damage, "player")

func _dash(direction: Vector2, speed: float, duration: float) -> void:
	dodge_direction = direction
	dash_speed = speed
	dash_left = duration

func _iaido(damage: float) -> void:
	blade = 0
	counter_left = 0
	data.cooldown = .36
	_dash(facing, 760, .19)
	data.iframe = maxf(data.iframe, .18)
	delayed_slashes.append({"from":position, "to":position + facing * 155, "left":.18, "damage":damage})

func _tick_slashes(delta: float, list: Array) -> void:
	for slash in delayed_slashes.duplicate():
		slash.left -= delta
		if slash.left > 0: continue
		delayed_slashes.erase(slash)
		var heading: Vector2 = slash.from.direction_to(slash.to)
		effect.emit("cleave", slash.from.lerp(slash.to, .63), heading, 3)
		for enemy in list:
			var at = Vector2(enemy.x, enemy.y)
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, slash.from, slash.to)) > 41: continue
			improve(enemy, 19)
			damage_enemy(enemy, slash.damage * 1.8, slash.damage * 2.1, heading)
			gain_qi(10)
			hit_stop = maxf(hit_stop, .065)
		if data.weapons.katana.has("gem"):
			projectiles.emit_shot(slash.to, heading, slash.damage * .7, "player", {"v":heading * 390,"pierce":3,"element":"jade","precision":8})

func _quake(list: Array, damage: float, held: float, perfect: bool) -> void:
	var level = hammer_level(held)
	var reach = (93.0 + level * 19) * (1.35 if perfect else 1.0)
	data.cooldown = .32 + level * .12
	if level >= 2: data.armor_time = .48
	projectiles.clear_near(position, facing, false, reach)
	for enemy in list:
		var to = Vector2(enemy.x, enemy.y) - position
		if enemy.hp <= 0 or to.length() > reach or (to.length() > 58 and to.normalized().dot(facing) < .15): continue
		if enemy.get("armor",0) > 0 and level >= 2:
			enemy.armor -= 1
			feedback.emit("蜕甲 · %d" % enemy.armor,Vector2(enemy.x,enemy.y-83),"appraisal")
		improve(enemy, 20 if perfect else 6)
		damage_enemy(enemy, damage * (1 + level * .42), damage * (1.7 + level * .65), facing)
		if perfect and not enemy.get("boss",false): enemy.stun = .85
		hit_stop = maxf(hit_stop, .065)
		gain_qi(12)

func detonate(enemy: Dictionary) -> void:
	var stacks = int(enemy.get("marks", 0))
	if stacks == 0 or enemy.hp <= 0: return
	enemy.marks = 0
	improve(enemy, 5 * stacks)
	damage_enemy(enemy, stacks * weapon_power() * .55, stacks * 11, facing)
	if data.weapons.get("daggers",{}).has("gem"): hp += mini(12,stacks*2)
	effect.emit("cleave", Vector2(enemy.x, enemy.y), facing, 2)

func damage_enemy(enemy: Dictionary, damage: float, posture: float, direction: Vector2, execution: bool = false) -> void:
	prepare(enemy)
	if enemy.hp <= 0: return
	var was_staggered: bool = enemy.stagger > 0
	if enemy.get("armor",0) > 0 and not execution and data.main != "hammer": damage *= .5
	enemy.hp = maxf(0, enemy.hp - damage)
	if data.get("meal","") == "dragon": posture *= 1.30
	if data.weapons[data.main].get("inlay",{}).get("species","") in ["dragon_pearl","sea_king_coast","sea_king_reef","sea_king_abyss","sea_king_star"]:
		posture *= 1.18
	enemy.posture += posture * (1.35 if has_buff("bone") else 1) * (1.15 if data.weapons[data.main].get("affix","")=="破军" else 1)
	enemy.since_hit = 0.0
	if enemy.posture >= enemy.max_posture and not was_staggered: break_posture(enemy)
	if damage >= 1 or execution:
		enemy.flash = .08
		enemy.recoil = .14
		if not enemy.get("boss", false):
			enemy.knock_x = direction.x * clampf(damage * .6, 12, 28)
			enemy.knock_y = direction.y * clampf(damage * .6, 12, 28)
		if not execution: effect.emit("hit", Vector2(enemy.x, enemy.y - (57 if enemy.get("boss", false) else 20)), direction, 2 if damage >= 24 else 1)
		feedback.emit(str(roundi(damage)), Vector2(enemy.x, enemy.y - 35), "critical" if execution else "damage")
	if enemy.hp <= 0:
		enemy["executed"] = execution
		if not enemy.get("boss", false): _loot(enemy, execution)

func _execute(enemy: Dictionary) -> void:
	enemy.condition = maxi(int(enemy.condition), 48 if enemy.get("boss",false) else 26)
	improve(enemy, 28)
	var amount: float = enemy.hp if not enemy.get("boss", false) or enemy.hp <= enemy.max_hp * .26 else enemy.max_hp * .26
	damage_enemy(enemy, amount, 0, facing, true)
	enemy.posture = 0.0
	enemy.stagger = 0.0
	enemy.stun = 2.2
	attack_stage = 3
	execution_left = .45
	hit_stop = .11
	effect.emit("execution", Vector2(enemy.x, enemy.y - 24), facing, 3)
	feedback.emit("一刀切涨", Vector2(enemy.x, enemy.y - 50), "execution")

func break_posture(enemy: Dictionary, duration: float = 2.2) -> void:
	prepare(enemy)
	enemy.posture = enemy.max_posture
	enemy.stagger = duration
	effect.emit("break", Vector2(enemy.x, enemy.y - 20), facing, 3)

func _loot(enemy: Dictionary, execution: bool) -> void:
	var species = LifeCatalog.find("animals", enemy.species)
	var quality = grade(enemy)
	var loot = {"uid": life.uid("trophy"), "name": enemy.name + ("皮毛" if species.part == "fur" else "牙角"),
		"kind": "trophy", "species": enemy.species, "quality": GRADES[quality], "part": species.part,
		"value": expected_value(enemy), "rarity": enemy.rarity, "variant": enemy.variant, "shape": "treasure"}
	data.expedition_bag.append(loot)
	data.expedition_bag.append({"uid":life.uid("meat"),"name":"鲜兽肉","kind":"ingredient","species":"fresh_meat","value":5000,"rarity":1})
	data.kill_streak += 1
	data.kills += 1
	wild.add_heat(12 if execution else 8)
	if enemy.get("champion",false):
		data.expedition_bag.append({"uid":life.uid("champion"),"name":"狂化异兽的藏金匣","kind":"treasure","value":145000,"rarity":5,"shape":"treasure","slot":"decor"})
	if enemy.get("leader",false):
		for other in wild.residents(life.data.region):
			if other.uid != enemy.uid and other.species == enemy.species: other["scared_until"] = life.data.wild_time + 5.0
	if state.has("format_version") and data.kills>=2 and not data.tutorial_rewarded:
		data.tutorial_rewarded=true
		data.expedition_bag.append({"uid":life.uid("opening"),"kind":"crafted","name":"竹纹开张摆件","slot":"decor","value":20000,"rarity":2,"shape":"treasure"})
	if data.kill_streak == 12: data.chests[life.data.region] = {"x":position.x+28,"y":position.y,"claimed":false,"day":state.day}
	_bonus_loot()
	life.record("animals", enemy)
	wild._depart(enemy)
	feedback.emit("%s %s · %s" % [loot.quality, loot.name, UITheme.money(loot.value)], position, "loot")
	if execution: effect.emit("treasure", Vector2(enemy.x, enemy.y), facing, quality + 1)

func loot_rate() -> float:
	return (1 + mini(data.kill_streak, 20) * .03) * (1.4 if has_buff("hunt") else 1) * (1.2 if has_buff("harvest") else 1) * wild.heat_rate()

func block() -> void:
	data.block_time = 0.0
	feedback.emit("格挡", position, "block")

func receive_hit(damage: float, attacker: Dictionary = {}, unblockable: bool = false) -> String:
	if data.iframe > 0: return "dodge"
	var window = .22 if data.main == "katana" else .18
	if data.get("meal","") == "tiger": window += .05
	if not unblockable and data.block_time <= window:
		data.perfect_parries += 1
		var home = life.home
		data.home_counter = life.data.region in HabitatPlan.REGIONS and home.has_set("hunt") and int(home.data.parries)<3
		if data.home_counter: home.data.parries += 1
		gain_qi(18)
		if not attacker.is_empty():
			prepare(attacker)
			attacker.posture += rng.integer("combat", 38, 55)*(1.25 if data.home_counter else 1.0)
			attacker.stun = .45
			improve(attacker, 28)
			if attacker.posture >= attacker.max_posture: break_posture(attacker)
		if has_buff("blood"): hp += 6
		if life.data.equipment.get("relic",{}).get("species","") == "mirror" or data.weapons[data.main].get("inlay",{}).get("species","") == "mirror":
			var ray = position.direction_to(Vector2(attacker.x,attacker.y)) if not attacker.is_empty() else facing
			projectiles.emit_shot(position,ray,weapon_power()*.60,"player",{"v":ray*560,"pierce":3,"element":"fire","precision":12})
		data.counter_crit = true
		counter_left = .5
		hit_stop = .11
		wild.add_heat(5)
		effect.emit("parry", position - Vector2(0, 17), facing, 3)
		feedback.emit("完美弹反", position - Vector2(0,40), "parry")
		return "parry"
	if not unblockable and data.block_time <= .35:
		damage *= .35
		life.data.energy = maxf(0, life.data.energy - 8)
	if data.channeling:
		data.channeling = false
		data.qi = maxf(0, data.qi - 25)
	if has_buff("hunt"): damage *= 1.2
	if has_buff("iron"): damage *= .85
	var braced: bool = data.main == "hammer" and (data.armor_time > 0 or (charge_id == "hammer" and hammer_level(charge_time) >= 2))
	if braced: damage *= .5
	else: charge_id = ""
	if not attacker.is_empty(): improve(attacker, -12)
	if attacker.get("species","") in ["scorpion","viper","toad"] and data.get("antidote",false):
		data.antidote = false
		damage -= minf(8.0,damage*.4)
	hp -= damage
	if hp <= 0 and data.get("ward",false):
		data.ward = false
		hp = 30
		data.iframe = .80
		feedback.emit("纸符替身 · 健康 +30",position,"heal")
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
	_dash(direction.normalized() if direction != Vector2.ZERO else facing, 390, .20)
	roll_followup = .37
	effect.emit("dodge", position, dodge_direction, 1)
	for enemy in list:
		prepare(enemy)
		if enemy.get("peril", "") == "thrust" and position.distance_to(Vector2(enemy.x,enemy.y)) < 150 and position.direction_to(Vector2(enemy.x,enemy.y)).dot(dodge_direction) > .65:
			enemy.posture += enemy.max_posture * .45
			enemy.peril = ""
			enemy.stun = 1.0
			improve(enemy, 26)
			if enemy.posture >= enemy.max_posture: break_posture(enemy)
			hit_stop = .11
			wild.add_heat(6)
			effect.emit("parry", position, dodge_direction, 3)
			feedback.emit("看破", position, "parry")
		if data.main == "daggers" and enemy.hp > 0:
			var at = Vector2(enemy.x, enemy.y)
			var end = position + dodge_direction * 78
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, position, end)) < 25:
				if enemy.marks > 0: detonate(enemy)
				else:
					enemy.marks = 3
					feedback.emit("极限闪身", position, "parry")
		if data.get("meal", "") == "lotus" and position.distance_to(Vector2(enemy.x, enemy.y)) < 100: enemy.stun = maxf(enemy.stun, .32)
	return true

func swap() -> void:
	if data.main==data.off:return
	var other: String = data.off
	data.off = data.main
	data.main = other
	data.switch_time = .8
	data.combo = 0
	cancel_input()

func press_r() -> void:
	r_held = true
	data.channeling = true
	data.channel_time = 0.0

func release_r(list: Array) -> bool:
	if not r_held: return false
	r_held = false
	var tap: bool = data.channeling and data.channel_time < .95
	data.channeling = false
	if tap and data.main == "gun" and reload_left > 0:
		if reload_left <= .38 and reload_left >= .16:
			empower_gun(4)
			feedback.emit("天工速装", position - Vector2(0, 38), "appraisal")
			effect.emit("charge", position, facing, 3)
		return true
	return skill(list) if tap else false

func empower_gun(count: int) -> void:
	if data.main != "gun": return
	magazine = mini(4, magazine + count)
	empowered = mini(magazine, empowered + count)
	element = ["fire", "ice", "thunder"][rng.integer("combat", 0, 2)]
	reload_left = 0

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
			for marked in list: detonate(marked)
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
	reset_transient()
	wild.clear_heat()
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

func start_trial(index: int) -> String:
	shrine_choices(index)
	var entry: Dictionary = data.shrines["%s:%d:%d" % [life.data.region,state.day,index]]
	if entry.picked or not trial.is_empty(): return "这处石龛已祈福或试炼已开始。"
	entry.picked = true
	trial = {"left":25.0,"baseline":data.perfect_parries}
	return ""

func _tick_trial(delta: float) -> void:
	if trial.is_empty(): return
	trial.left -= delta
	if data.perfect_parries - trial.baseline >= 2:
		if not has_buff("bone"): data.shrine_buffs.append("bone")
		if not has_buff("blood"): data.shrine_buffs.append("blood")
		wild.add_heat(20)
		trial.clear()
		feedback.emit("山神试炼通过 · 碎骨与饮血",position,"loot")
	elif trial.left <= 0:
		trial.clear()
		feedback.emit("石龛试炼结束",position,"devalue")

func open_streak_chest() -> String:
	var chest: Dictionary = data.chests.get(life.data.region,{})
	if chest.is_empty() or chest.claimed or chest.day != state.day: return "猎神宝箱尚未出现或已领取。"
	chest.claimed = true
	data.expedition_bag.append({"uid":life.uid("streak"),"kind":"treasure","name":"猎神灵晶","value":65000,"rarity":4,"shape":"treasure","slot":"decor"})
	return ""

func forge(id: String) -> String:
	if id not in ["katana","hammer"] and not life.is_unlocked("weapon_forge"): return life.lock_reason("weapon_forge")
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
	if not offhand: cancel_input()
	return ""

func socket_jade(index: int, id: String = "katana") -> String:
	var items: Array = state.inventory
	if index < 0 or index >= items.size(): return "找不到这块翡翠。"
	var item: Dictionary = items[index]
	var owned: Dictionary = data.weapons.get(id,{})
	if owned.is_empty() or id not in ["katana","daggers"]: return "请先锻造可镶嵌的兵器。"
	if item.kind != "jade" or not item.get("cut", false) or item.hidden.quality < 3: return "需要冰种或更高种水的翡翠成品。"
	if int(owned.tier) < 2: return "兵器须锻造至二阶。"
	var err = life.guard()
	if not err.is_empty(): return err
	items.remove_at(index)
	if owned.has("gem"): items.append(owned.gem)
	owned.gem = item
	return ""

func socket_relic(index: int, id: String) -> String:
	var owned: Dictionary = data.weapons.get(id,{})
	if int(owned.get("tier",0)) < 2 or index < 0 or index >= life.data.bag.size(): return "需要二阶兵器及可镶嵌的奇物。"
	var item: Dictionary = life.data.bag[index]
	var species: String = item.get("species","")
	if item.kind != "treasure" or (species not in ["mirror","dragon_pearl"] and not species.begins_with("sea_king_")):
		return "流沙铜镜、鳌珠和海王核心可以嵌入兵器。"
	var err = life.guard()
	if not err.is_empty(): return err
	life.data.bag.remove_at(index)
	if owned.has("inlay"): life.data.bag.append(owned.inlay)
	owned.inlay = item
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
