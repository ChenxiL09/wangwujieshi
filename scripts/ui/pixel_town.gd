class_name PixelTown
extends Node2D

signal entered(page: int)
signal direct_interacted(place: Dictionary)
signal signpost_selected(entries: Array)
signal hint_changed(text: String)
signal talked(text: String)
signal footstep
signal street_sound
signal travelled(region: String)
signal attacked(animal: String, damage: int)
signal grounded(message: String)

const PLACES = TownPlan.PLACES
const CHAT = ["阿禾：想钓鱼？先去铁匠铺买钓竿，再到杂货铺买鱼饵。", "陶伯：古玩斋每朝摆五件蒙尘货。认不准底款，记得再刷一刷。", "小满：竹影林过木桥能去草原。看见动物头顶的叹号就先绕开。"]

var state: Dictionary = {}
var region = "market"
var places: Array = []
var active_places: Array = []
var player = TownPlan.SPAWN
var facing = Vector2.DOWN
var enabled = true
var less_motion = false
var show_names = true
var nearest = -1
var guide_page = 1
var guide_point = Vector2.INF
var guide_title = ""
var guide_path = PackedVector2Array()
var nav: AStarGrid2D
var route_anchor = Vector2.INF
var route_wait = 0.0
var elapsed = 0.0
var stride = 0.0
var step_time = 0.0
var moving = false
var bubble = ""
var bubble_time = 0.0
var background: Texture2D
var motes: Array = []
var citizens: Array = []
var social_stamp = ""
var residents: Dictionary = {}
var daylight: CanvasModulate
var shop_glow: Node2D
var market_anchor = Vector2(384,350)
var crowd_age = 0.0
var street_strike = -1
var gem_crowd = 0.0
var animal_affection = {}
var furniture_edit = false
var home_objects: Array = []
var home_walls: Array = []
var home_pets: Dictionary = {}
var follow_at = Vector2.INF
var pet_lead = Vector2.INF
var tank_ripples: Dictionary = {}
var home_since = 0.0
var sleeping = false
var fixture_drag: Dictionary = {}
var fixture_cursor = Vector2.ZERO
var particles: Array = []
var last_hint = ""
var combat: CombatSystem
var bosses: BossSystem
var damage_text: Array = []
var vfx: CombatVFX
var market_show = false
var collector_count = 0
var auction_item: Dictionary = {}
var festival_left = 0.0
var museum_ready = false
var wildlife: WildernessSystem
var voyage: VoyageSystem
var sea: SeaCombatSystem
var sea_view: SeaView
var sea_map = ""
var animal_motion: Dictionary = {}
var hurt_cooldown = 0.0

func _ready() -> void:
	background = load("res://assets/world/linchuan-town-v2.png")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx = CombatVFX.new()
	vfx.town = self
	add_child(vfx)
	sea_view = SeaView.new()
	sea_view.town = self
	add_child(sea_view)
	daylight = CanvasModulate.new()
	add_child(daylight)
	shop_glow = Node2D.new()
	var bloom = CanvasItemMaterial.new()
	bloom.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	bloom.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	shop_glow.material = bloom
	shop_glow.draw.connect(_shop_lights)
	add_child(shop_glow)
	var keys = {"town_left": [KEY_A, KEY_LEFT], "town_right": [KEY_D, KEY_RIGHT], "town_up": [KEY_W, KEY_UP], "town_down": [KEY_S, KEY_DOWN]}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			for key in keys[action]:
				var event = InputEventKey.new()
				event.physical_keycode = key
				InputMap.action_add_event(action, event)
	# Decorative randomness is deliberately independent from the economy RNG.
	var rng = RandomNumberGenerator.new()
	rng.seed = 822
	for i in range(32):
		motes.append(Vector3(rng.randf_range(20, TownPlan.SIZE.x - 20), rng.randf_range(40, TownPlan.SIZE.y - 20), rng.randf_range(0.6, 1.8)))
	citizens = [
		{"p": Vector2(240, 180), "origin": Vector2(240, 180)},
		{"p": Vector2(350, 181), "origin": Vector2(350, 181)},
		{"p": Vector2(410, 283), "origin": Vector2(410, 283)}
	]

func sync(new_state: Dictionary, restore_position: bool = false) -> void:
	state = new_state
	if int(state.life.get("town_layout", 0)) < TownPlan.VERSION:
		state.life.positions.erase("market")
		state.life.positions.erase("district")
		var spawn = TownPlan.EAST_SPAWN if state.life.region == "district" else TownPlan.SPAWN
		state.town_position = [spawn.x, spawn.y]
		state.life.positions.market = state.town_position.duplicate()
		state.life["town_layout"] = TownPlan.VERSION
	if state.life.region == "district": state.life.region = "market"
	var next_region = str(state.life.region)
	var next_sea = "%s:%d" % [state.life.route, state.day] if next_region == "sea" else ""
	var region_changed = next_region != region or places.is_empty()
	if region_changed or next_sea != sea_map:
		furniture_edit = false
		fixture_drag.clear()
		home_pets.clear()
		tank_ripples.clear()
		follow_at = Vector2.INF
		pet_lead = Vector2.INF
		home_since = elapsed
		sleeping = false
		region = next_region
		sea_map = next_sea
		guide(0)
		nav = null
		social_stamp = ""
		residents.clear()
		animal_motion.clear()
		damage_text.clear()
		vfx.clear()
		sea_view.rings.clear()
		hurt_cooldown = 0.0
		_region_places()
		if region == "sea" and sea != null: sea.enter()
		restore_position = restore_position or region_changed
	if region == "home": refresh_home()
	if restore_position:
		nav = null
		var spawn: Vector2 = {"market": TownPlan.SPAWN, "sea": SeaPlan.SPAWN, "home": HomePlan.spawn(state.life)}.get(region, TownPlan.SPAWN)
		if region in HabitatPlan.REGIONS: spawn = HabitatPlan.spawn(region)
		if DistrictPlan.NAMES.has(region): spawn = DistrictPlan.spawn(region)
		var saved = state.life.positions.get(region, state.get("town_position", []) if region == "market" else [])
		player = Vector2(float(saved[0]), float(saved[1])) if saved is Array and saved.size() == 2 else spawn
		if not walkable(player): player = spawn
	_tick_residents(0)
	_update_nearest()
	queue_redraw()

func _region_places() -> void:
	if region in HabitatPlan.REGIONS:
		places = HabitatPlan.places(region)
		return
	if DistrictPlan.NAMES.has(region):
		places = DistrictPlan.places(region)
		return
	match region:
		"market":
			places = PLACES.duplicate(true)
		"sea":
			places = SeaPlan.places(state.life.route, state.day)
			if state.voyage.rescue.get(state.life.route, 0) == state.day:
				places = places.filter(func(site): return site.get("selected", "") != "rescue")
		"home": places = HomePlan.stations(state.life)

func targets() -> Array:
	var list = places.duplicate()
	if region=="home" and combat!=null: _home_targets(list)
	if region == "sea" and sea != null:
		list = list.filter(func(site): return site.get("selected","") != "treasure")
		var wrecks = SeaPlan.salvage_points(sea.route)
		for i in sea.data.detected:
			if i not in sea.data.salvaged:
				list.append({"title":"声呐沉船 · 抓钩打捞","door":wrecks[int(i)],"owner":"按 E 放机械抓钩","page":13,"selected":"salvage:%d"%int(i),"local":true})
		if not sea.data.king:
			var sites = SeaPlan.ritual_points(sea.route)
			for i in range(sites.size()):
				if i in sea.data.rites: continue
				list.append({"title":SeaPlan.RITUALS[sea.route],"door":sites[i],"owner":"海王仪式","page":19,"selected":"sea_rite:%d"%i,"local":true})
		var trader = sea.trader()
		if not trader.is_empty(): list.append(trader)
	if region in HabitatPlan.REGIONS and bosses != null:
		var open = bosses.data.get(region, {}).get("cleared", false)
		if not open and not bosses.current.get("active", false):
			var points = HabitatPlan.ritual_sites(region)
			for i in range(points.size()):
				if points[i] == HabitatPlan.BOSS_GATE: continue
				list.append({"title":HabitatPlan.RITUALS[region],"door":points[i],"owner":"左键斩击" if region == "wild" else "按 E 激活","page":13,"selected":"ritual:%d"%i,"local":true})
		var secrets = HabitatPlan.secret_sites(region)
		for i in range(secrets.size()):
			if not state.life.wild_discoveries.has(region+":"+str(i)):
				list.append({"title":HabitatPlan.SECRETS[region] if i == 0 else "隐蔽石窖","door":secrets[i],"owner":"探查秘境","page":13,"selected":"secret:%d"%i,"local":true})
	if region == "wild" and state.life.unique_rewards.has("river_rubbing") and not state.life.wild_discoveries.has("wild:2"):
		list.append({"title":HabitatPlan.RIVER_CACHE_NAME,"door":HabitatPlan.RIVER_CACHE,"owner":"沿拓片上的纹路寻找暗窖","page":13,"selected":"secret:2","local":true})
	var signs = WorldSignpost.signs(region)
	for i in range(signs.size()):
		list.append({"title": "岔路木牌", "owner": "选择目的地 · 流萤引路", "door": signs[i].pos, "page": 13, "sign": i, "local": true})
	if region in HabitatPlan.REGIONS and wildlife != null:
		list.append_array(wildlife.roadside(region))
		for animal in wildlife.residents(region):
			var tag = {"cub": "幼崽 · ", "livestock": "家畜 · "}.get(animal.kind, "")
			list.append({"title": tag + animal.name, "owner": LifeCatalog.rarity(animal.rarity) + " · " + animal.trait,
				"door": Vector2(animal.x, animal.y), "page": 13, "selected": animal.uid, "animal": true})
			if animal.get("behavior","") == "guide" and animal.kind == "animal":
				list[-1].owner = "投喂浆果 · 寻找秘境"
				list[-1]["guide"] = true
		for i in range(HabitatPlan.SEED_SITES[region].size()):
			var crop = wildlife.seed_at(region, i)
			if crop.is_empty(): continue
			list.append({"title": crop.name + " · 采种", "owner": "野生种子 · " + FarmSystem.SOILS[crop.soil].name,
				"door": HabitatPlan.SEED_SITES[region][i] * HabitatPlan.SCALE, "page": 13, "selected": "seed:%d" % i, "crop": crop.id, "local": true})
	if state.life.revival_bundles.get("forest",{}).get("complete",false) and region in ["market","ranch","wild"]:
		var p: Vector2 = {"market":Vector2(193,397),"ranch":DistrictPlan.spawn("ranch"),"wild":HabitatPlan.CAMPFIRES[0]+Vector2(65,30)}[region]
		list.append({"title":"矿道手推车","door":p,"page":13,"owner":"免费往返镇口/农庄/竹林","selected":"minecart","local":true})
	if DistrictPlan.BELLS.has(region):
		list.append({"title":"青铜驿站铃","door":DistrictPlan.BELLS[region],"page":5,"owner":"候时 · 街区捷径","selected":"town_bell","local":true})
		for id in FestivalSystem.EVENTS:
			var event: Array = FestivalSystem.EVENTS[id]
			if region == event[3] and FestivalSystem.scheduled(id,int(state.day)):
				list.append({"title":event[0],"door":DistrictPlan.FESTIVAL_SPOTS[id],"page":5,
					"owner":"按 E 入场" if FestivalSystem.open_now(state,id) else "今日盛会 · %02d:%02d 开场"%[int(event[2])/60,int(event[2])%60],"selected":"festival:"+id,"local":true})
	if region == "ranch":
		for i in range(state.ranch.animals.size()):
			var stock: Dictionary = state.ranch.animals[i]
			list.append({"title":stock.name,"door":_stock_at(i),"page":16,"owner":"靠近抚摸","selected":"stock:"+stock.uid,"local":true})
	for id in residents:
		var person: Dictionary = residents[id].person
		list.append({"title":person.name,"owner":person.role+" · 聊天与赠礼","door":residents[id].p,
			"page":17,"selected":"npc:"+id,"resident":person.sprite,"local":true})
	if combat != null and region in HabitatPlan.REGIONS:
		for i in range(2): list.append({"title":"山神石龛 · 三选一", "owner":"当次远征词条", "door":Vector2(1870,1060-i*180), "page":13,"selected":"shrine:%d"%i,"local":true})
		if bosses != null and bosses.data.get(region,{}).get("cleared",false) and not bosses.current.get("active",false):
			list.append({"title":"秘境返程阵","owner":"返回万物行 · 宝库已安全托运","door":Vector2(1280,320),"page":13,"selected":"boss_return","local":true})
		var grave: Dictionary = combat.data.grave
		if not grave.is_empty() and grave.region == region and state.day <= grave.day+1: list.append({"title":"遗落行囊碑","owner":"找回失落的四成收获","door":Vector2(grave.x,grave.y),"page":13,"selected":"grave","local":true})
		var chest: Dictionary = combat.data.chests.get(region,{})
		if not chest.is_empty() and not chest.claimed: list.append({"title":"猎神十二连斩宝箱","owner":"无伤讨伐奖励","door":Vector2(chest.x,chest.y),"page":13,"selected":"streak_chest","local":true})
	return list

func _physics_process(delta: float) -> void:
	var focused = DisplayServer.get_name() == "headless" or get_window().has_focus()
	if not focused: return
	if region == "sea" and sea != null:
		if enabled and voyage.data.active and state.phase == "operate":
			var intent = Input.get_vector("town_left","town_right","town_up","town_down")
			_sail(intent,delta,Input.is_physical_key_pressed(KEY_SHIFT))
		return
	var wild_active: bool = enabled and wildlife != null and region in HabitatPlan.REGIONS and state.phase == "operate"
	if wild_active and combat != null:
		combat.position = player
		if combat.hit_stop > 0:
			combat.hit_stop = maxf(0, combat.hit_stop - delta)
			return
		var enemies = combat.enemies()
		var in_battle = bosses != null and bosses.current.get("active",false)
		if in_battle: enemies = [bosses.current]
		var simulation_delta = delta * (.24 if combat.execution_left > 0 and not less_motion else 1.0)
		combat.tick(delta, enemies)
		combat.projectiles.tick(simulation_delta, combat, enemies)
		if bosses != null and region == bosses.active_region: bosses.tick(simulation_delta, combat)
		if bosses != null and bosses.current.get("active",false) and bosses.current.move=="vortex" and bosses.current.state=="windup":
			player = _slide(player, player.direction_to(HabitatPlan.BOSS_CENTER)*24*delta)
		if combat.pending_position != Vector2.INF:
			if walkable(combat.pending_position): player = combat.pending_position
			combat.pending_position = Vector2.INF
		if combat.dash_left > 0:
			player = _slide(player, combat.dodge_direction * combat.dash_speed * minf(delta,combat.dash_left))
			combat.dash_left = maxf(0,combat.dash_left-delta)
			state.life.positions[region] = [player.x, player.y]
			if not less_motion: particles.append({"p":player,"v":Vector2.ZERO,"life":.25,"color":Color("e2e7cb")})
	var direction = Input.get_vector("town_left", "town_right", "town_up", "town_down") if enabled else Vector2.ZERO
	move_player(direction, delta, Input.is_physical_key_pressed(KEY_SHIFT))
	if wild_active and not bosses.current.get("active",false):
		wildlife.tick(delta, player)
		_tick_animals(delta)

func _sail(intent: Vector2, delta: float, fast: bool) -> void:
	sea.at = player
	var movement = sea.motion(intent,fast,delta)
	var next = _slide(player,movement)
	moving = next.distance_to(player) > .16
	if not moving and movement.length() > .6: sea.velocity *= .84
	facing = sea.heading
	var err = voyage.travel(next, player.distance_to(next), delta, fast)
	player = next
	state.life.positions.sea = [player.x,player.y]
	sea.at = player
	if err.is_empty(): err = sea.tick(delta)
	if not err.is_empty(): grounded.emit(err)

func move_player(direction: Vector2, delta: float, running: bool = false) -> void:
	if not enabled or (combat != null and region in HabitatPlan.REGIONS and (combat.data.channeling or combat.dash_left > 0 or combat.execution_left > 0)) or direction.length_squared() < 0.01:
		moving = false
		stride = 0
		return
	facing = direction.normalized()
	var speed = 158.0 if running else 112.0
	if combat != null and combat.life.home.data.tea_day == state.day: speed *= 1.10
	if combat != null and combat.data.mounted and not combat.enemies().any(func(e): return player.distance_to(Vector2(e.x,e.y)) < 180): speed = 185.0
	elif combat != null and combat.data.main == "daggers": speed *= 1.12
	if combat != null and not combat.charge_id.is_empty(): speed *= .64
	if region == "sea" and voyage != null:
		speed *= (1.2 if state.life.revival_bundles.get("voyage",{}).get("complete",false) else 1) * (1.42 + facing.dot(voyage.wind()) * 0.23) * (0.74 if voyage.data.escort else 1.0)
	var next = _slide(player, facing * speed * minf(delta, 0.05))
	moving = not player.is_equal_approx(next)
	if not moving:
		stride = 0
		return
	if region == "sea" and voyage != null and state.phase == "operate":
		var err = voyage.travel(next, player.distance_to(next), minf(delta, 0.05), running)
		if not err.is_empty():
			grounded.emit(err)
			return
	player = next
	stride += delta * (20 if running else 13)
	step_time += delta
	if region != "sea" and step_time > (0.23 if running else 0.34):
		step_time = 0
		footstep.emit()
		if not less_motion:
			particles.append({"p": player, "v": Vector2(-facing.x * 6, -5), "life": 0.35, "color": Color("dac49b")})
	state.life.positions[region] = [player.x, player.y]
	if region == "market": state["town_position"] = [player.x, player.y]
	_update_nearest()

func _slide(origin: Vector2, step: Vector2) -> Vector2:
	if walkable(origin + step): return origin + step
	var p = origin
	if walkable(p + Vector2(step.x, 0)): p.x += step.x
	if walkable(p + Vector2(0, step.y)): p.y += step.y
	if not p.is_equal_approx(origin): return p
	# A short slide along a corner makes doorsteps and path bends forgiving.
	for angle in [PI / 4, -PI / 4]:
		var along = origin + step.rotated(angle) * 0.75
		if walkable(along): return along
	return origin

func _tick_animals(delta: float) -> void:
	hurt_cooldown = maxf(0, hurt_cooldown - delta)
	var active: Dictionary = {}
	for animal in wildlife.residents(region):
		var id: String = animal.uid
		var motion: Dictionary = animal_motion.get(id, {"heading": Vector2.LEFT, "alert": -1.0, "rest": 0.0})
		_move_animal(animal, motion, delta)
		active[id] = motion
	animal_motion = active

func _move_animal(animal: Dictionary, motion: Dictionary, delta: float) -> void:
	if combat != null and animal.kind == "animal":
		combat.prepare(animal)
		if animal.hp <= 0 or animal.stun > 0 or animal.stagger > 0: return
	var p = Vector2(animal.x, animal.y)
	var distance = p.distance_to(player)
	motion.rest = maxf(0, motion.rest - delta)
	var direction = Vector2.from_angle(float(hash(animal.uid) % 60) + state.life.wild_time * 0.38)
	var speed = 13.0 + float(hash(animal.species) % 12)
	var behavior: String = animal.get("behavior", WildernessSystem.BEHAVIOR.get(animal.species, "docile"))
	var home: Vector2 = HabitatPlan.SITES[region][int(animal.get("slot", 0))] * HabitatPlan.SCALE
	if p.distance_to(home) > 76: direction = p.direction_to(home)
	if distance < 18.0 and distance > 0.01: direction = player.direction_to(p)
	if distance > 128: motion.alert = -1.0
	var aggro = 78.0 + wildlife.heat_level() * 4.0
	var bait: Array = state.life.trail_bait
	var guide_goal: Array = animal.get("guide_goal",[])
	if guide_goal.size() == 2:
		var goal = Vector2(guide_goal[0],guide_goal[1])
		direction = p.direction_to(goal)
		speed = 52.0 if p.distance_to(goal) > 11 else 0.0
	elif behavior == "predator" and distance > 110 and distance < 330 and not animal.get("champion",false) and animal.kind == "animal":
		var foe = {}
		var reach = 138.0
		for nearby in wildlife.residents(region):
			if nearby.kind != "animal" or nearby.uid == animal.uid or nearby.get("behavior","") in ["predator","ambush"]: continue
			var gap = p.distance_to(Vector2(nearby.x,nearby.y))
			if gap < reach: foe = nearby; reach = gap
		if not foe.is_empty():
			direction = p.direction_to(Vector2(foe.x,foe.y))
			speed = 44.0
			if reach < 22 and motion.rest <= 0:
				combat.prepare(foe)
				foe.hp = maxf(10,foe.hp-13)
				foe.stun = .26
				motion.rest = 1.6
	elif animal.get("scared_until",0) > state.life.wild_time:
		direction = player.direction_to(p)
		speed = 63.0
		motion.rest = maxf(motion.rest,.16)
	if behavior == "ambush" and motion.alert < 0 and not animal.get("revealed", false):
		speed = 0
		aggro = 46.0
		if distance < aggro: animal["revealed"] = true
	elif not bait.is_empty() and bait[0] == region and animal.kind in ["cub","livestock"]:
		var meal = Vector2(bait[1], bait[2])
		if p.distance_to(meal) < 155:
			direction = p.direction_to(meal)
			speed = 32.0 if p.distance_to(meal) > 12 else 0.0
			if speed == 0: animal["baited_until"] = state.life.wild_time + 3.0
	elif behavior == "docile" and distance < 52 and animal.kind == "animal":
		direction = player.direction_to(p)
		speed = 48.0
	var alerted = behavior == "pack" and animal.get("pack_alert", 0) > state.life.wild_time and distance < 136
	if animal.kind == "animal" and (animal.get("aggressive", false) or behavior == "ambush") and motion.rest <= 0 and (distance < aggro or alerted or motion.alert >= 0.0):
		direction = p.direction_to(player)
		if motion.alert < 0 and behavior == "pack" and not alerted:
			for other in wildlife.residents(region):
				if other.uid != animal.uid and other.species == animal.species and p.distance_to(Vector2(other.x, other.y)) < 185:
					other["pack_alert"] = state.life.wild_time + 2.0
		if motion.alert < 0 and combat != null and animal.danger >= 3 and combat.rng.fraction("combat")<.18:
			animal["peril"] = "thrust"
			motion.alert = .55
			combat.feedback.emit("危",p-Vector2(0,55),"peril")
		else: motion.alert = .7 if motion.alert < 0.0 else maxf(0.0, motion.alert - delta)
		speed = 0.0 if motion.alert > 0.0 else 60.0 + int(animal.danger) * 5.0
		if motion.alert == 0.0 and distance < 22.0 and hurt_cooldown <= 0.0:
			var before: float = state.life.health
			if combat != null: combat.receive_hit(4 + animal.danger * 3, animal,animal.get("peril","")=="thrust")
			else: wildlife.animal_hit(animal.uid)
			var loss = ceili(before - state.life.health)
			animal["peril"] = ""
			motion.rest = 3.0
			motion.alert = -1.0
			hurt_cooldown = .7
			if loss > 0: attacked.emit(animal.name, loss)
	if not walkable(p): p = home
	animal["face_x"] = direction.x
	animal["face_y"] = direction.y
	var knock = Vector2(animal.get("knock_x",0),animal.get("knock_y",0))
	p = _slide(p, direction * speed * delta + knock * delta * 10)
	animal.x = p.x
	animal.y = p.y
	if absf(direction.x) > 0.1: motion.heading = direction

func walkable(p: Vector2) -> bool:
	if region == "market":
		return TownPlan.walkable(p)
	elif region in HabitatPlan.REGIONS:
		if bosses != null and bosses.current.get("active",false) and region == bosses.active_region:
			if not HabitatPlan.in_arena(region, p): return false
		return HabitatPlan.walkable(region, p, state.life.shortcuts.get(region, false))
	elif DistrictPlan.NAMES.has(region):
		return DistrictPlan.walkable(region, p)
	elif region == "sea":
		return SeaPlan.walkable(state.life.route, p)
	elif region == "home":
		var floor = HomePlan.area(state.life)
		if not Rect2(floor.position+Vector2(11,37),floor.size-Vector2(22,43)).has_point(p): return false
		for wall in home_walls:
			if wall.has_point(p): return false
		for entry in home_objects:
			if entry.solid and entry.box.grow(2).has_point(p): return false
	return true

func refresh_home() -> void:
	places = HomePlan.stations(state.life)
	home_walls = HomePlan.walls(state.life)
	home_objects = HomePlan.fixtures(state.life)
	nav = null

func fixtures() -> Array:
	return home_objects

func find_fixture(point: Vector2) -> Dictionary:
	for i in range(home_objects.size()-1,-1,-1):
		if home_objects[i].box.has_point(point): return home_objects[i]
	return {}

func pick_fixture(point: Vector2) -> void:
	fixture_drag = find_fixture(point).duplicate()
	if fixture_drag.is_empty(): return
	fixture_drag.grab = point-fixture_drag.at
	fixture_cursor = point

func drop_fixture(point: Vector2) -> String:
	if fixture_drag.is_empty(): return ""
	var drag = fixture_drag
	fixture_drag = {}
	return _move_fixture(drag,point-drag.grab,int(drag.turn))

func rotate_fixture(point: Vector2, put_away: bool) -> String:
	var entry = find_fixture(point)
	if entry.is_empty(): return ""
	if put_away:
		var index = state.life.decor.find_custom(func(piece): return piece.uid==entry.uid)
		if index>=0:
			var err = combat.life.take_decoration(index)
			if err.is_empty(): refresh_home()
			return err
		if entry.item.get("uid","")==entry.uid and entry.form in ["tank","panorama"]:
			combat.life.home.place_furniture_at(entry.uid,Vector2i(entry.at/HomePlan.CELL),entry.turn,true)
			refresh_home()
			return ""
		return "这件固定用途的家具可移动和旋转。"
	return _move_fixture(entry,entry.at,int(entry.turn)+1)

func _move_fixture(entry: Dictionary, point: Vector2, turn: int) -> String:
	var grid = Vector2i((point/HomePlan.CELL).round())
	var rect = Rect2(Vector2(grid)*HomePlan.CELL,HomePlan.dimensions(entry.form,turn))
	if rect.grow(8).has_point(player): return "给站立处留出一点空位。"
	if not HomePlan.fits(HomePlan.floor_bounds(state.life),home_walls,HomePlan.passages(state.life),home_objects,entry,rect):
		return "不能占用隔断、门道或其他陈列。"
	combat.life.home.place_furniture_at(entry.uid,grid,turn)
	refresh_home()
	return ""

func _home_targets(list: Array) -> void:
	for entry in home_objects:
		var form: String = entry.form
		if form not in ["bed","tea","work","honor","tank","panorama","rack","dummy","feeder","show","scope"]: continue
		var action = form if entry.item.is_empty() or form not in ["tank","panorama"] else "tank"
		var uid: String = entry.uid
		if uid == "starter": action = "starter"
		if form == "show": action = "show"
		list.append({"title":entry.name,"door":HomePlan.access(entry),"owner":"按 E 使用","page":10,"selected":"home:"+action+":"+uid,"local":true})
	for uid in home_pets:
		var actor: Dictionary = home_pets[uid]
		list.append({"title":actor.pet.get("nickname",actor.pet.name),"door":actor.p,"owner":"抚摸、喂食和随行","page":10,"selected":"home:pet:"+uid,"local":true})
	if not combat.life.home.data.gifts.is_empty():
		var bed = home_objects.filter(func(entry): return entry.uid=="bed")[0]
		list.append({"title":"床边的小礼物","door":HomePlan.access(bed)+Vector2(33,0),"owner":"捡起礼物","page":10,"selected":"home:gift","local":true})
	var guest = combat.life.home.active_guest()
	if not guest.is_empty():
		list.append({"title":guest.name+" · 来串门","door":guest_at(),"owner":"打声招呼","page":10,"selected":"home:guest","local":true})

func guest_at() -> Vector2:
	var hall = HomePlan.room_at(state.life,"hall")
	var center = hall.get_center()
	return center+Vector2(63+sin(elapsed*.45)*26,26+cos(elapsed*.7)*10)

func _tick_home_animals(delta: float) -> void:
	if combat==null: return
	var follower = combat.life.home.companion()
	if region != "home":
		if follower.is_empty(): return
		var goal = player-facing*27+Vector2(13,11)
		if EstateSystem.talent(follower)=="find" and int(follower.bond)>=75 and int(follower.hunger)>=30:
			pet_lead = _companion_secret()
			if pet_lead != Vector2.INF: goal = pet_lead
		follow_at = goal if follow_at==Vector2.INF or follow_at.distance_to(player)>210 else follow_at.move_toward(goal,156*delta)
		return
	var room = HomePlan.room_at(state.life,"yard" if HomePlan.tier(state.life)>=2 else "loft")
	var den = home_objects.filter(func(entry): return entry.form=="nest")
	var water = home_objects.filter(func(entry): return entry.form in ["panorama","tank"])
	var guests = {}
	for i in state.life.pets.size():
		var pet: Dictionary = state.life.pets[i]
		var uid: String = pet.uid
		var origin = room.get_center()+Vector2(i%3*26-27,i/3*22)
		var actor: Dictionary = home_pets.get(uid,{"p":origin})
		var target = origin+Vector2(sin(elapsed*.4+i)*32,cos(elapsed*.3+i)*19)
		var mood = "walk"
		var clock = fposmod(elapsed+i*3.7,28)
		if int(pet.get("hunger",80))<32:
			target = player+Vector2(20,8)
			mood = "hungry"
		elif elapsed-home_since<9 and int(pet.get("bond",0))>=45:
			target = player+Vector2((i%3-1)*17,13)
			mood = "welcome"
		elif clock>=20:
			target = den[0].box.get_center() if not den.is_empty() else origin
			mood = "sleep"
		elif clock>11 and not water.is_empty() and pet.species in ["cat","fox","fennec","otter"]:
			target = HomePlan.access(water[0])+Vector2(-16,9)
			mood = "watch"
		elif int(pet.get("bond",0))==100 and i>0 and not guests.is_empty() and clock<6:
			target = guests.values()[0].p+Vector2(20,3)
			mood = "play"
		var p: Vector2 = actor.p
		var direction = p.direction_to(target)
		if not less_motion and p.distance_to(target)>5:
			if not walkable(p) or mood=="sleep": p = p.move_toward(target,45*delta)
			elif p.distance_to(target)>36:
				_ensure_nav()
				var path = actor.get("path",PackedVector2Array())
				actor["repath"] = float(actor.get("repath",0))-delta
				if actor.repath<=0:
					actor.repath = .8
					var origin_cell = _route_cell(p)
					var target_cell = _route_cell(target)
					if origin_cell.x>=0 and target_cell.x>=0: path = nav.get_point_path(origin_cell,target_cell)
					actor.path = path
				var step = path[1] if path.size()>1 else target
				p = _slide(p,p.direction_to(step)*(95 if mood=="welcome" else 57)*delta)
			else: p = _slide(p,direction*52*delta)
		if float(actor.get("eat_until",0.0))>elapsed: mood = "eat"
		actor.merge({"p":p,"mood":mood,"pet":pet},true)
		guests[uid] = actor
	home_pets = guests

func _companion_secret() -> Vector2:
	if region not in HabitatPlan.REGIONS: return Vector2.INF
	var sites = HabitatPlan.secret_sites(region)
	for i in sites.size():
		if player.distance_to(sites[i])<155 and not state.life.wild_discoveries.has(region+":"+str(i)): return sites[i]
	return Vector2.INF

func _stock_at(index: int) -> Vector2:
	return Vector2(426+index%4*74,220+floori(index/4.0)*37)*DistrictPlan.SCALE

func _update_nearest() -> void:
	nearest = -1
	active_places = targets()
	var distance = 68.0 if region == "sea" else 31.0
	for i in range(active_places.size()):
		var site: Dictionary = active_places[i]
		var d = player.distance_to(site.door) + (9 if site.has("resident") else 0)
		if d < distance:
			distance = d
			nearest = i
	var hint = "E 互动「%s」 · %s" % [active_places[nearest].title, active_places[nearest].owner] if nearest >= 0 else "WASD / 方向键移动 · Shift 快走 · 靠近目标按 E"
	if region == "sea" and nearest < 0: hint = "WASD 掌舵 · Shift 追风 · Space 甩尾 · H 返航"
	if nearest < 0 and region == "market":
		for npc in citizens:
			if player.distance_to(npc.p) < 24:
				hint = "E 和镇民聊聊"
	if hint != last_hint:
		last_hint = hint
		hint_changed.emit(hint)

func interact() -> void:
	if not enabled:
		return
	_update_nearest()
	if nearest >= 0:
		var place = active_places[nearest]
		if place.has("sign"):
			signpost_selected.emit(WorldSignpost.signs(region)[place.sign].entries)
		elif place.has("region"):
			travelled.emit(place.region)
		else:
			state.life.selected = place.get("selected", "")
			var selected = str(place.get("selected", ""))
			if selected in ["wood","ore","fruit","shortcut","boss","grave","streak_chest","boss_return","minecart","wayfarer","rubbing","sea_trader","town_bell"] or selected.get_slice(":",0) in ["shrine","camp","seed","plot","ritual","secret","salvage","sea_rite","npc","festival","stock","home"] or place.get("guide",false) or (region == "sea" and selected == "rescue" and sea != null and sea.data.false_rescue):
				direct_interacted.emit(place)
			elif place.get("animal",false) and combat != null and wildlife.encounter(selected).get("kind", "") == "animal" and not (wildlife.encounter(selected).get("tameable",false) and (wildlife.encounter(selected).get("hp",999)<=wildlife.encounter(selected).get("max_hp",100)*.35 or wildlife.encounter(selected).get("stagger",0)>0)):
				talked.emit("左键挥刀 · 右键弹反 · Space 翻滚 · 架势满后贴近处决")
			else: entered.emit(place.page)
	elif region == "market":
		for i in range(citizens.size()):
			if player.distance_to(citizens[i].p) < 24:
				bubble = CHAT[i]
				bubble_time = 4.5
				talked.emit(bubble)
				break

func bounds() -> Vector2:
	if region == "market": return TownPlan.SIZE
	if region == "sea": return SeaPlan.SIZE
	if DistrictPlan.NAMES.has(region): return DistrictPlan.SIZE
	return HomePlan.BOUNDS[HomePlan.tier(state.life)] if region == "home" else HabitatPlan.SIZE

func guide(page: int, point: Vector2 = Vector2.INF, title: String = "") -> void:
	guide_page = page
	guide_point = point
	guide_title = title
	guide_path.clear()
	route_anchor = Vector2.INF
	route_wait = 0.0
	show_names = true

func _update_route(delta: float) -> void:
	if guide_point == Vector2.INF or not enabled: return
	route_wait -= delta
	if route_wait > 0 or (route_anchor != Vector2.INF and route_anchor.distance_to(player) < 12): return
	route_wait = 0.3
	route_anchor = player
	_ensure_nav()
	var start = _route_cell(player)
	var finish = _route_cell(guide_point)
	guide_path = nav.get_point_path(start, finish) if start.x >= 0 and finish.x >= 0 else PackedVector2Array()

func _ensure_nav() -> void:
	if nav != null: return
	nav = AStarGrid2D.new()
	var cell = 16 if region in HabitatPlan.REGIONS else 8
	nav.region = Rect2i(Vector2i.ZERO, Vector2i(bounds() / cell) + Vector2i.ONE)
	nav.cell_size = Vector2.ONE * cell
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	for y in range(nav.region.size.y):
		for x in range(nav.region.size.x):
			if not walkable(Vector2(x, y) * cell): nav.set_point_solid(Vector2i(x, y))

func _tick_residents(delta: float) -> void:
	if not DistrictPlan.BELLS.has(region) or not state.has("civic"): return
	var minute: float = state.life.minute
	var shift = DistrictPlan.shift(minute)
	var stamp = "%s:%d:%s:%d"%[region,shift,state.today_weather,state.day]
	if stamp != social_stamp:
		var prior = residents
		residents = {}
		social_stamp = stamp
		_ensure_nav()
		for person in LifeCatalog.all("townfolk"):
			var stop = DistrictPlan.stop_for(person,minute,state.today_weather)
			if stop[0] != region: continue
			var last = DistrictPlan.stop_for(person,539 if shift == 1 else 989,state.today_weather) if shift > 0 else stop
			var target: Vector2 = stop[1]
			var origin: Vector2 = prior.get(person.id,{}).get("p",last[1] if last[0] == region else (TownPlan.SPAWN if region == "market" else DistrictPlan.spawn(region)))
			var during_commute = minute - (540 if shift == 1 else 990) < 5 and shift > 0
			var from = _route_cell(origin)
			var to = _route_cell(target)
			if to.x < 0: continue
			var path = nav.get_point_path(from,to) if from.x >= 0 and during_commute else PackedVector2Array()
			var at = Vector2(to)*nav.cell_size if not walkable(target) else target
			residents[person.id] = {"person":person,"p":path[0] if not path.is_empty() else at,"at":at,"path":path,"next":1}
	for id in residents:
		var actor: Dictionary = residents[id]
		if actor.next < actor.path.size():
			var marker: Vector2 = actor.path[int(actor.next)]
			actor.p = actor.p.move_toward(marker,42*delta)
			if actor.p.distance_to(marker)<1.0: actor.next += 1
		else:
			var stroll = actor.at + Vector2(sin(elapsed*.6+hash(id)%5)*5,cos(elapsed*.44)*3)
			if walkable(stroll): actor.p = stroll

func _shop_lights() -> void:
	if state.is_empty() or (not DistrictPlan.BELLS.has(region) and region != "home"): return
	if region=="home": HomeArt.lamplight(shop_glow,home_objects,state,0 if less_motion else elapsed)
	else: WorldArt.town_lights(shop_glow,region,places,state,0 if less_motion else elapsed)

func _route_cell(point: Vector2) -> Vector2i:
	var cell = Vector2i((point / nav.cell_size).round())
	if nav.is_in_boundsv(cell) and not nav.is_point_solid(cell): return cell
	var best = Vector2i(-1, -1)
	var distance = INF
	for y in range(-3, 4):
		for x in range(-3, 4):
			var next = cell + Vector2i(x, y)
			if not nav.is_in_boundsv(next) or nav.is_point_solid(next): continue
			var difference = point.distance_squared_to(Vector2(next) * nav.cell_size)
			if difference < distance:
				best = next
				distance = difference
	return best

func celebrate(color: Color = Color("efd58b"), at: Vector2 = Vector2.INF) -> void:
	if less_motion:
		return
	var origin = player if at == Vector2.INF else at
	for i in range(12):
		var a = i * TAU / 12
		particles.append({"p": origin - Vector2(0, 15), "v": Vector2(cos(a) * 25, sin(a) * 25 - 10), "life": 0.8, "color": color})

func town_pet() -> Dictionary:
	if combat != null and region == "market" and not combat.life.home.companion().is_empty(): return combat.life.home.companion()
	if region != "market" or state.life.pets.is_empty() or DistrictPlan.light_phase(state.life.minute) not in [1,2]: return {}
	for pet in state.life.pets:
		if pet.get("variant", "") == "星辉": return pet
	return state.life.pets[0]

func pet_position() -> Vector2:
	if combat!=null and not combat.life.home.companion().is_empty() and follow_at!=Vector2.INF: return follow_at
	return Vector2(410+sin(elapsed*.9)*22,287+cos(elapsed*.7)*8)

func _process(delta: float) -> void:
	elapsed += delta
	festival_left = maxf(0,festival_left-delta)
	for entry in damage_text:
		entry.p += entry.v * delta
		entry.v.y += 55 * delta
		entry.life -= delta
	damage_text = damage_text.filter(func(e): return e.life>0)
	bubble_time = maxf(0, bubble_time - delta)
	for i in range(citizens.size()):
		citizens[i].p = citizens[i].origin + Vector2(sin(elapsed * 0.24 + i * 2) * 30, sin(elapsed * 0.13 + i) * 5)
	for particle in particles:
		if particle.get("drop", false):
			particle.v.y += 90 * delta
			if particle.life < 0.45: particle.v = particle.p.direction_to(player - Vector2(0, 12)) * 150
		particle.p += particle.v * delta
		particle.life -= delta
	particles = particles.filter(func(p): return p.life > 0)
	if not state.is_empty():
		var in_town = DistrictPlan.BELLS.has(region) or region == "home"
		daylight.color = DistrictPlan.light_tint(state.life.minute) if in_town else Color.WHITE
		shop_glow.queue_redraw()
		_tick_residents(delta if enabled else 0)
		_tick_home_animals(delta if enabled else 0)
		for uid in tank_ripples.keys(): tank_ripples[uid] = move_toward(tank_ripples[uid],0.0,delta)
		var strike = floori(elapsed/4.8)
		if enabled and region == "market" and DistrictPlan.street_event(state) == 0 and player.distance_to(Vector2(543,416)) < 120 and street_strike != strike:
			street_strike = strike
			street_sound.emit()
	crowd_age += delta
	gem_crowd = maxf(0,gem_crowd-delta)
	for id in animal_affection.keys():
		animal_affection[id] -= delta
		if animal_affection[id] <= 0: animal_affection.erase(id)
	if enabled:
		_update_nearest()
		_update_route(delta)
	queue_redraw()

func _draw() -> void:
	if background == null or state.is_empty():
		return
	if region == "market":
		TownPlan.draw(self, background)
	else:
		WorldArt.draw(self, region, 0.0 if less_motion else elapsed, state)
	WorldArt.revival_works(self,region,state,elapsed)
	if DistrictPlan.BELLS.has(region): WorldArt.town_street(self,region,places,state,0 if less_motion else elapsed,museum_ready)
	if festival_left > 0 and region in ["home","market"]:
		WorldArt.festival(self,player,state.life,0 if less_motion else elapsed)
	if region in HabitatPlan.REGIONS and state.life.minute >= 1050:
		draw_rect(Rect2(Vector2.ZERO,bounds()), Color(.19,.12,.30,clampf((state.life.minute - 1050) / 490.0,.03,.30)))
	if region == "sea": WorldArt.sea_markers(self, active_places, elapsed, voyage.data.escort)
	if region in ["market", "harbor", "civic"]:
		for site in places:
			if site.get("region", "") == "harbor" or (region == "harbor" and site.page == 12 and not site.has("selected")):
				var p: Vector2 = site.door
				draw_arc(p, 12, 0, TAU, 24, Color("f4d67d"), 2, true)
				draw_arc(p, 16, 0, TAU, 24, Color("f4d67d63"), 1.5, true)
	_draw_route()
	if region == "market":
		if not less_motion:
			_draw_ambient()
	for site in places:
		if not site.get("local", false) and (not site.has("region") or site.get("region") == "home") and region in ["market", "civic", "harbor"]:
			WorldSignpost.shop(self, site, elapsed)
		if combat != null and region != "sea" and site.get("region","") in HabitatPlan.REGIONS:
			WorldArt.portal(self,site.door,not combat.life.is_unlocked(site.region),player.distance_to(site.door)<90,0 if less_motion else elapsed)
	var actors: Array = []
	if region in HabitatPlan.REGIONS:
		for prop in HabitatPlan.obstacles(region): actors.append({"p": prop.pos, "prop": prop})
		for i in range(2): actors.append({"p": HabitatPlan.CAMPFIRES[i], "campfire": state.life.campfires.has(region+":"+str(i))})
	for sign in WorldSignpost.signs(region): actors.append({"p": sign.pos, "signpost": sign})
	if region in HabitatPlan.REGIONS and wildlife != null:
		for animal in wildlife.residents(region):
			actors.append({"p": Vector2(animal.x, animal.y), "animal": animal})
	for i in range(citizens.size() if region == "market" else 0):
		actors.append({"p": citizens[i].p, "resident": i, "direction": Vector2(cos(elapsed * 0.24 + i * 2), 0), "stride": elapsed * 5 + i})
	if DistrictPlan.BELLS.has(region):
		var prosperity = CivicSystem.prosperity(state)
		var bell: Vector2 = DistrictPlan.BELLS[region]
		var night = state.life.minute >= 1170
		for i in range(maxi(0,prosperity-1)*2 + (2 if night else 0)):
			var p = bell + Vector2(sin(elapsed*.23+i*1.1)*84,-38+(i%3)*27)
			if walkable(p): actors.append({"p":p,"resident":i%3,"direction":Vector2(cos(elapsed*.23+i*1.1),0),"stride":elapsed*4+i,"lantern":night})
		if region == "civic" and DistrictPlan.street_event(state) == 2:
			for i in range(3):
				var p = Vector2(473+i*23,348+sin(elapsed*.8+i)*3)
				actors.append({"p":p,"resident":i,"direction":Vector2.UP,"stride":0.0})
	if region == "market":
		var pet = town_pet()
		if not pet.is_empty(): actors.append({"p":pet_position(),"animal":pet,"stock_scale":.61})
	if gem_crowd > .05 and region == "market":
		for i in range(3):
			var p = Vector2(151+i*25,165+sin(elapsed*1.1+i)*4)
			actors.append({"p":p,"resident":i,"direction":Vector2.LEFT,"stride":0.0})
	if market_show and region in ["home","civic"]:
		var podium = market_anchor-Vector2(0,25)
		WorldArt.auction_table(self,podium,region == "civic")
		if not auction_item.is_empty():
			CreatureArt.draw(self,podium-Vector2(0,8),auction_item,elapsed,.84)
			draw_arc(podium-Vector2(0,5),23,0,TAU,24,Color("ffdb8070"),1.65,true)
		for i in range(collector_count):
			var destination = market_anchor+Vector2((i-(collector_count-1)*.5)*28,36-(i%2)*20)
			var entry = market_anchor+Vector2((i%2*2-1)*95,80)
			var walk_in = smoothstep(0,1.05,crowd_age-i*.19)
			actors.append({"p":destination if less_motion else entry.lerp(destination,walk_in),"resident":i%3,
				"direction":Vector2.UP,"stride":elapsed*4 if walk_in < 1.0 else 0.0})
	elif region == "home" and combat != null and combat.life.home.data.museum_open and state.life.minute >= 540 and state.life.minute < 990 and combat.life.exhibit_ready():
		var center = HomePlan.room_at(state.life,"hall").get_center()
		for i in range(3):
			var p = center+Vector2(-96+sin(elapsed*.45+i*2)*26+i*74,20+cos(elapsed*.36+i)*20)
			if walkable(p): actors.append({"p":p,"resident":i,"direction":Vector2.UP,"stride":elapsed*4.2})
	if region=="home" and combat!=null:
		for entry in home_objects:
			actors.append({"p":Vector2(entry.box.get_center().x,entry.box.end.y if entry.solid else -10),"fixture":entry})
		for actor in home_pets.values():
			actors.append({"p":actor.p,"animal":actor.pet,"stock_scale":.72,"mood":actor.mood})
		var guest = combat.life.home.active_guest()
		if not guest.is_empty(): actors.append({"p":guest_at(),"sprite":guest.sprite,"scale":1.05})
		if not combat.life.home.data.gifts.is_empty():
			var bed = home_objects.filter(func(entry): return entry.uid=="bed")[0]
			var at = HomePlan.access(bed)+Vector2(33,-6)
			draw_circle(at,7,Color("ffe3a77c"))
			draw_rect(Rect2(at-Vector2(3,3),Vector2(6,6)),Color("f8db85"))
	elif region!="market" and region!="sea" and combat!=null and follow_at!=Vector2.INF:
		var friend = combat.life.home.companion()
		if not friend.is_empty(): actors.append({"p":follow_at,"animal":friend,"stock_scale":.70})
	if pet_lead!=Vector2.INF:
		draw_arc(pet_lead,8+sin(elapsed*4)*2,0,TAU,22,Color("ffdf87"),1.4,true)
	for site in active_places:
		if site.has("resident"):
			actors.append({"p": site.door, "sprite": site.resident, "scale": 1.05})
		elif site.has("crop"):
			CreatureArt.draw(self, site.door, {"species": site.crop}, 0.0 if less_motion else elapsed, 0.66)
			draw_circle(site.door + Vector2(0, -39), 2.6, Color("fae78e"))
	if region == "ranch":
		for i in range(state.ranch.animals.size()):
			var animal = state.ranch.animals[i]
			var stock = LifeCatalog.find("livestock", animal.species)
			var p = _stock_at(i)
			if not less_motion: p += Vector2(sin(elapsed * 0.65 + i) * 10, cos(elapsed * 0.45 + i) * 6)
			actors.append({"p": p, "animal": animal, "stock_scale": 0.66 if animal.age < stock.maturity else 1.0})
	if region == "wild" and state.life.unique_rewards.has("river_rubbing") and not state.life.wild_discoveries.has("wild:2"):
		var cache = HabitatPlan.RIVER_CACHE
		draw_circle(cache+Vector2(0,-6),13,Color("575e4a"))
		draw_circle(cache+Vector2(-6,-13),6,Color("7c8666"))
		draw_circle(cache+Vector2(-8,-14),1.65,Color("e0c782"))
	if region != "sea" and not sleeping: actors.append({"p": player, "resident": -1, "direction": facing, "stride": stride})
	if bosses != null and bosses.current.get("active",false) and bosses.active_region == region: actors.append({"p":Vector2(bosses.current.x,bosses.current.y),"boss":bosses.current})
	actors.sort_custom(func(a, b): return a.p.y < b.p.y)
	for actor in actors:
		if actor.has("boss"):
			var boss = actor.boss
			draw_boss(self, boss)
			if boss.state == "windup" and not boss.peril.is_empty(): _draw_telegraph(boss)
			if boss.pillars:
				for offset in [Vector2(-130,-80),Vector2(130,-80),Vector2(-130,120),Vector2(130,120)]: WorldArt.obstacle(self,{"pos":HabitatPlan.BOSS_CENTER+offset,"radius":22.0,"kind":"rock"},"snow",elapsed)
		elif actor.has("prop"):
			WorldArt.obstacle(self, actor.prop, region, elapsed)
		elif actor.has("campfire"):
			WorldArt.campfire(self, actor.p, actor.campfire, elapsed)
		elif actor.has("signpost"):
			WorldSignpost.draw(self, actor.signpost, elapsed)
		elif actor.has("fixture"):
			HomeArt.fixture(self,actor.fixture,state,0 if less_motion else elapsed,tank_ripples.get(actor.fixture.uid,0.0))
		elif actor.has("animal"):
			var animal = actor.animal
			var scale = float(actor.stock_scale) * LifeCatalog.art(animal.species).get("build", 1.0) if actor.has("stock_scale") else animal_scale(animal)
			if actor.has("stock_scale"):
				var mood = actor.get("mood","walk")
				var stretch = Vector2(1.12,.66) if mood=="sleep" else (Vector2(1.04,.84) if mood=="eat" else Vector2.ONE)
				var at: Vector2 = actor.p+Vector2(0,-4-absf(sin(elapsed*7))*7) if mood=="play" else actor.p
				CreatureArt.draw(self,at,animal,elapsed,scale,false,stretch)
				if int(animal.get("bond",0))==100:
					for star in range(5):
						var glint = at+Vector2.from_angle(elapsed*.65+star*TAU/5)*Vector2(19,14)-Vector2(0,12)
						draw_circle(glint,1.8,Color("f7dc9d" if animal.get("variant","")=="星辉" else "c7ebc5"))
				if mood in ["sleep","hungry"]:
					var label = "Zzz" if mood=="sleep" else "◡"
					draw_string(ThemeDB.fallback_font,at+Vector2(-7,-30),label,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("fff3cc"))
			else: draw_beast(self, animal, scale)
			if animal_affection.has(animal.uid):
				var mark: Vector2 = actor.p-Vector2(0,44+(1.4-animal_affection[animal.uid])*10)
				draw_circle(mark+Vector2(-3,0),4,Color("e99091"))
				draw_circle(mark+Vector2(3,0),4,Color("e99091"))
				draw_colored_polygon(PackedVector2Array([mark-Vector2(7,0),mark+Vector2(7,0),mark+Vector2(0,8)]),Color("e99091"))
		elif actor.has("sprite"):
			CreatureArt.draw(self, actor.p, {"species": actor.sprite}, 0.0 if less_motion else elapsed, actor.scale)
		else:
			PixelArt.person(self, actor.p, actor.direction, actor.stride, actor.resident)
			if actor.get("lantern",false):
				var lamp: Vector2 = actor.p+Vector2(12,-12)
				draw_circle(lamp,10,Color("fbc26443"))
				draw_rect(Rect2(lamp-Vector2(3,4),Vector2(6,8)),Color("ffdf91"))
			if actor.resident == -1 and combat != null and combat.flash > 0: draw_circle(player-Vector2(0,24),16,Color("ffffff88"))
	if region == "sea" and sea == null:
		var time = 0.0 if less_motion else elapsed
		if moving:
			for i in range(4):
				var p = player - facing * (16 + i * 10)
				draw_arc(p, 6 + i * 2, facing.angle() + PI * 0.55, facing.angle() + PI * 1.45, 12, Color("c2f0db66"), 1.6, true)
		if voyage.data.escort:
			var crew = player - facing * 70
			draw_line(player, crew, Color("c5d397"), 1.3, true)
			CreatureArt.boat(self, crew, 1, facing, time, 0.66)
		CreatureArt.boat(self, player, voyage.level(), facing, time)
	if furniture_edit and region == "home":
		var floor = HomePlan.area(state.life)
		for x in range(int(floor.position.x),int(floor.end.x),HomePlan.CELL):
			draw_line(Vector2(x,floor.position.y),Vector2(x,floor.end.y),Color("ffdea73a"),.75)
		for y in range(int(floor.position.y),int(floor.end.y),HomePlan.CELL):
			draw_line(Vector2(floor.position.x,y),Vector2(floor.end.x,y),Color("ffdea73a"),.75)
		for entry in fixtures(): draw_rect(entry.box.grow(2),Color("e6d08f"),false,1.4)
		if not fixture_drag.is_empty():
			var box: Rect2 = fixture_drag.box
			box.position = ((fixture_cursor-fixture_drag.grab)/HomePlan.CELL).round()*HomePlan.CELL
			draw_rect(box,Color("88deb57b"))
			draw_rect(box,Color("bbebc7"),false,2)
	if not town_pet().is_empty() and fposmod(elapsed,7.0)<2.2 and residents.values().any(func(actor): return actor.p.distance_to(pet_position())<62):
		var heart = pet_position()-Vector2(0,36+fposmod(elapsed,7.0)*5)
		draw_circle(heart+Vector2(-2,0),3,Color("e39690"))
		draw_circle(heart+Vector2(2,0),3,Color("e39690"))
		draw_colored_polygon(PackedVector2Array([heart-Vector2(5,0),heart+Vector2(5,0),heart+Vector2(0,6)]),Color("e39690"))
	# A small marker and contextual label keep the controllable character identifiable.
	var bounce = 0 if less_motion else roundi(sin(elapsed * 3) * 2)
	if region != "sea":
		draw_colored_polygon(PackedVector2Array([player + Vector2(-3, -56 - bounce), player + Vector2(3, -56 - bounce), player + Vector2(0, -53 - bounce)]), Color("fff4bc"))
	for particle in particles:
		var color: Color = particle.color
		color.a = minf(1, particle.life * 3)
		draw_rect(Rect2(particle.p.round(), Vector2(2, 2)), color)
	if combat != null and region in HabitatPlan.REGIONS:
		_draw_encounter_markers()
	if state.get("phase", "operate") == "report":
		draw_rect(Rect2(Vector2.ZERO, bounds()), Color(0.16, 0.15, 0.30, 0.27))
	if guide_point != Vector2.INF:
		var p = guide_point + Vector2(0, -5 - bounce)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -6), p + Vector2(4, -6), p]), Color("fff0a0"))

func animal_scale(animal: Dictionary) -> float:
	var build: float = LifeCatalog.art(animal.species).get("build", 1.0)
	return build * (0.72 if animal.kind == "cub" else 1.0) * clampf(sqrt(animal.size), 0.9, 1.18)

func _draw_route() -> void:
	for i in range(2, guide_path.size(), 3):
		var t = 0.0 if less_motion else fposmod(elapsed * 8, 3)
		var p = guide_path[i].lerp(guide_path[mini(i + 3, guide_path.size() - 1)], t / 3)
		p.y -= sin(elapsed * 3 + i) * 2
		draw_circle(p, 4, Color("ffe5a030"))
		draw_circle(p, 1.5, Color("ffe5a0"))
	if guide_point != Vector2.INF:
		draw_arc(guide_point, 9, 0, TAU, 20, Color("ffe096"), 2.0, true)

func _draw_ambient() -> void:
	# Ripples, chimney smoke, petals and lantern glow are intentionally slow.
	for i in range(15):
		var p = Vector2(35 + i * 45, 518 + sin(i * 8.0) * 12)
		p.x += fmod(elapsed * 3 + i * 7, 18)
		draw_rect(Rect2(p.round(), Vector2(5 + i % 7, 1)), Color(0.65, 0.91, 0.80, 0.25 + 0.13 * sin(elapsed * 1.5 + i)))
	for i in range(6):
		var p = Vector2(692 + sin(i * 7.0) * 12, 310 + i * 12)
		draw_arc(p, 3 + fmod(elapsed * 2 + i, 7), 0, PI, 10, Color(0.75, 0.94, 0.83, 0.22), 1, false)
	for mote in motes:
		var p = Vector2(fposmod(mote.x + elapsed * mote.z * 4, TownPlan.SIZE.x), fposmod(mote.y + elapsed * mote.z * 2, TownPlan.SIZE.y))
		p.x += sin(elapsed + mote.y) * 4
		draw_rect(Rect2(p.round(), Vector2(2, 1)), Color(1, 0.87, 0.77, 0.6))
	for i in range(6):
		var age = fmod(elapsed * 8 + i * 8, 48)
		var p = Vector2(598 + sin(age * 0.1) * 4, 314 - age)
		draw_rect(Rect2(p.round(), Vector2(4 + age / 6, 4 + age / 10)), Color(0.94, 0.90, 0.77, 0.25 * (1 - age / 48)))
	if state.get("today_weather", "") in ["降雨", "暴雨"]:
		for i in range(80):
			var p = Vector2(fposmod(i * 71 - elapsed * 22, TownPlan.SIZE.x), fposmod(i * 39 + elapsed * 180, TownPlan.SIZE.y))
			draw_line(p, p + Vector2(-2, 6), Color(0.78, 0.88, 0.91, 0.35), 1)

func gather_feedback(at: Vector2) -> void:
	for i in range(4):
		particles.append({"p": at - Vector2(0, 12), "v": Vector2((i - 1.5) * 22, -48 - i * 6), "life": 0.95, "color": Color("efcf81"), "drop": true})
	stride = PI

func combat_feedback(text: String, point: Vector2, kind: String) -> void:
	if kind in ["loot","heal","block"]: return
	damage_text.append({"text":text,"p":point,"v":Vector2(0,-44),"life":1.1,"kind":kind})

func _draw_encounter_markers() -> void:
	var bait: Array = state.life.trail_bait
	if not bait.is_empty() and bait[0] == region: draw_circle(Vector2(bait[1], bait[2]), 4, Color("ebc67a"), true, -1, true)
	for site in active_places:
		var selected: String = site.get("selected","")
		if selected.begins_with("shrine:"): draw_rect(Rect2(site.door-Vector2(9,26),Vector2(18,26)),Color("8a9580")); draw_circle(site.door-Vector2(0,20),4,Color("f2d784"))
		elif selected == "boss_return": draw_arc(site.door,24,0,TAU,32,Color("f3d382"),3)
		elif selected == "grave": draw_rect(Rect2(site.door-Vector2(9,28),Vector2(18,28)),Color("9da59b"))
		elif selected == "streak_chest": draw_rect(Rect2(site.door-Vector2(13,18),Vector2(26,18)),Color("d2a652"))
		elif selected.begins_with("secret:"):
			var p: Vector2 = site.door
			draw_line(p-Vector2(4,8),p+Vector2(5,-15),Color("a0c6a5a7"),2,true)
			draw_circle(p-Vector2(0,11), 4 + sin(elapsed*2.4), Color("b5e8ad70"))
		elif selected == "wayfarer": PixelArt.person(self,site.door,Vector2.DOWN,0.0,2)
		elif selected == "rubbing":
			draw_rect(Rect2(site.door-Vector2(10,38),Vector2(22,37)),Color("6c6250"))
			draw_rect(Rect2(site.door-Vector2(6,34),Vector2(13,28)),Color("afa17b"))
	var traps = HabitatPlan.hazards(region)
	for i in range(traps.size()):
		if state.life.resource_uses.has("trap:%s:%d"%[region,i]): continue
		var p: Vector2 = traps[i]
		var tint = Color("b0e5a1") if region in ["wild","wetland","meadow"] else Color("eac086")
		draw_colored_polygon(PackedVector2Array([p-Vector2(11,0),p-Vector2(3,26),p+Vector2(10,-14),p+Vector2(8,0)]),tint.darkened(.44))
		draw_arc(p-Vector2(0,10),10+sin(elapsed*3)*2,0,TAU,22,Color(tint,.66),1.2,true)

func draw_beast(c: CanvasItem, enemy: Dictionary, scale: float, silhouette: bool = false) -> void:
	var p = Vector2(enemy.x, enemy.y)
	var heading: Vector2 = animal_motion.get(enemy.uid, {}).get("heading", Vector2.LEFT)
	if enemy.get("behavior", "") == "ambush" and not enemy.get("revealed", false) and enemy.kind == "animal":
		if not silhouette: WorldArt.obstacle(c, {"pos":p,"radius":11.0,"kind":"rock"}, region, elapsed)
		return
	var recoil = float(enemy.get("recoil", 0)) / .14 if not less_motion else 0.0
	var stretch = Vector2(1 + recoil * .28, 1 - recoil * .28)
	CreatureArt.draw(c, p, enemy, 0.0 if less_motion else elapsed + p.y * .17, scale, heading.x > 0, stretch, silhouette)
	if silhouette: return
	if enemy.get("stagger",0) > 0: _jade_line(p - Vector2(0, 24 * scale), 25 * scale)
	for i in range(int(enemy.get("marks",0))):
		var mark = p + Vector2((i-2) * 6, -48 * scale + sin(elapsed * 5 + i) * 2)
		draw_colored_polygon(PackedVector2Array([mark - Vector2(0,3),mark + Vector2(2,0),mark + Vector2(0,3),mark - Vector2(2,0)]),Color("a5e2ff"))

func draw_boss(c: CanvasItem, boss: Dictionary, silhouette: bool = false) -> void:
	var at = Vector2(boss.x,boss.y)
	var recoil = float(boss.get("recoil", 0)) / .14 if not less_motion else 0.0
	var offset = Vector2(0, -180 * pow(clampf((float(boss.timer) - .42) / 1.18, 0, 1), 1.5)) if boss.state == "entrance" and not less_motion else Vector2.ZERO
	if not silhouette and boss.species == "tiger":
		var light = Color("d78755") if boss.phase == 1 else Color("ffa16b")
		var base = at + offset
		for i in range(3):
			var point = base + Vector2((i-1)*37,-18-i*13)
			draw_circle(point,28+sin(elapsed*4+i)*5,Color(light,.13),true,-1,true)
		for i in range(12):
			var point = base + Vector2((i-6)*9+sin(elapsed*6+i)*4,-fposmod(elapsed*(35+i)+i*11,98))
			draw_rect(Rect2(point,Vector2(3,2)),Color(light,.63))
	CreatureArt.draw(c, at + offset, {"species":boss.species,"variant":"星辉" if boss.phase==2 else "原色"},
		0.0 if less_motion else elapsed, 2.6, boss.get("face_x", 0) > 0, Vector2(1 + recoil * .24, 1 - recoil * .18), silhouette)
	if not silhouette and boss.stagger > 0: _jade_line(at - Vector2(0, 70), 71)

func _jade_line(at: Vector2, width: float) -> void:
	var tip = Vector2(width * .5, -width * .28)
	var glow = .68 + sin(elapsed * 12) * .22
	draw_line(at - tip, at + tip, Color(0.38, 1.0, .75, glow * .32), 10, true)
	draw_line(at - tip, at + tip, Color(0.83, 1.0, .83, glow), 2, true)

func _draw_telegraph(boss: Dictionary) -> void:
	var at = Vector2(boss.x, boss.y)
	var path: Array = boss.get("charge_direction", [])
	if boss.move in BossSystem.RUSH_MOVES and path.size() == 2:
		var direction = Vector2(path[0], path[1])
		draw_line(at, at + direction * 310, Color("ec4f4338"), 47, true)
		draw_line(at, at + direction * 310, Color("f7755c"), 2, true)
	else: draw_arc(at, 90 + boss.timer * 85, 0, TAU, 48, Color("ee5b4c"), 2, true)
