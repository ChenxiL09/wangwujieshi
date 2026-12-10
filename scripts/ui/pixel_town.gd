class_name PixelTown
extends Node2D

signal entered(page: int)
signal direct_interacted(place: Dictionary)
signal signpost_selected(entries: Array)
signal hint_changed(text: String)
signal talked(text: String)
signal footstep
signal travelled(region: String)
signal attacked(animal: String, damage: int)
signal grounded(message: String)

const PLACES = TownPlan.PLACES
const CHAT = ["阿禾：想钓鱼？先去铁匠铺买钓竿，再到杂货铺买鱼饵。", "陶伯：古玩斋每天换四件新货。老周的石料可以先检测。", "小满：竹影林过木桥能去草原。看见动物头顶的叹号就先绕开。"]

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
var particles: Array = []
var last_hint = ""
var combat: CombatSystem
var bosses: BossSystem
var damage_text: Array = []
var swing_left = 0.0
var wildlife: WildernessSystem
var voyage: VoyageSystem
var sea_map = ""
var animal_motion: Dictionary = {}
var hurt_cooldown = 0.0

func _ready() -> void:
	background = load("res://assets/world/linchuan-town-v2.png")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
		region = next_region
		sea_map = next_sea
		guide(0)
		nav = null
		animal_motion.clear()
		hurt_cooldown = 0.0
		_region_places()
		restore_position = restore_position or region_changed
	if restore_position:
		var spawn: Vector2 = {"market": TownPlan.SPAWN, "sea": SeaPlan.SPAWN, "home": Vector2(384, 350)}.get(region, TownPlan.SPAWN)
		if region in HabitatPlan.REGIONS: spawn = HabitatPlan.spawn(region)
		if DistrictPlan.NAMES.has(region): spawn = DistrictPlan.spawn(region)
		var saved = state.life.positions.get(region, state.get("town_position", []) if region == "market" else [])
		player = Vector2(float(saved[0]), float(saved[1])) if saved is Array and saved.size() == 2 else spawn
		if not walkable(player): player = spawn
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
		"home":
			places = [{"title":"万物行展台与行囊","owner":"祖产铺面 · 晚市经营","door":Vector2(334,339),"page":0}, {"title": "居家生活", "owner": "照看宠物、鱼缸与布置", "door": Vector2(443, 339), "page": 10},
				{"title": "出门", "owner": "返回花园小径", "door": Vector2(384, 411), "page": 0, "region": "market"}]

func targets() -> Array:
	var list = places.duplicate()
	var signs = WorldSignpost.signs(region)
	for i in range(signs.size()):
		list.append({"title": "岔路木牌", "owner": "选择目的地 · 流萤引路", "door": signs[i].pos, "page": 13, "sign": i, "local": true})
	if region in HabitatPlan.REGIONS and wildlife != null:
		for animal in wildlife.residents(region):
			var tag = {"cub": "幼崽 · ", "livestock": "家畜 · "}.get(animal.kind, "")
			list.append({"title": tag + animal.name, "owner": LifeCatalog.rarity(animal.rarity) + " · " + animal.trait,
				"door": Vector2(animal.x, animal.y), "page": 13, "selected": animal.uid, "animal": true})
		for i in range(HabitatPlan.SEED_SITES[region].size()):
			var crop = wildlife.seed_at(region, i)
			if crop.is_empty(): continue
			list.append({"title": crop.name + " · 采种", "owner": "野生种子 · " + FarmSystem.SOILS[crop.soil].name,
				"door": HabitatPlan.SEED_SITES[region][i] * HabitatPlan.SCALE, "page": 13, "selected": "seed:%d" % i, "crop": crop.id, "local": true})
	if state.life.revival_bundles.get("forest",{}).get("complete",false) and region in ["market","ranch","wild"]:
		var p: Vector2 = {"market":Vector2(193,397),"ranch":DistrictPlan.spawn("ranch"),"wild":HabitatPlan.CAMPFIRES[0]+Vector2(65,30)}[region]
		list.append({"title":"矿道手推车","door":p,"page":13,"owner":"免费往返镇口/农庄/竹林","selected":"minecart","local":true})
	var daily: Array = state.civic.visible.get(region, []) if state.has("civic") else []
	for i in range(daily.size()):
		var person = LifeCatalog.find("residents", daily[i])
		var origin: Vector2 = DistrictPlan.RESIDENT_SITES[region][i]
		var point = origin + Vector2(sin(elapsed * 0.65 + i) * 14, cos(elapsed * 0.95 + i) * 5)
		if not walkable(point): point = origin
		list.append({"title": person.name, "owner": person.role + " · 对话与居民委托", "door": point,
			"page": 17, "selected": "npc:" + person.id, "resident": person.id, "local": true})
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
	var wild_active: bool = enabled and wildlife != null and region in HabitatPlan.REGIONS and state.phase == "operate"
	if wild_active and combat != null:
		combat.position = player
		if combat.hit_stop > 0:
			combat.hit_stop = maxf(0, combat.hit_stop - delta)
			return
		var enemies = combat.enemies()
		if bosses != null and bosses.current.get("active",false): enemies.append(bosses.current)
		combat.tick(delta, enemies)
		combat.projectiles.tick(delta, combat, enemies)
		if bosses != null: bosses.tick(delta, combat)
		if bosses != null and bosses.current.get("active",false) and bosses.current.move=="vortex" and bosses.current.state=="windup":
			player = _slide(player, player.direction_to(HabitatPlan.BOSS_CENTER)*24*delta)
		if combat.pending_position != Vector2.INF:
			if walkable(combat.pending_position): player = combat.pending_position
			combat.pending_position = Vector2.INF
		if combat.dash_left > 0:
			player = _slide(player, combat.dodge_direction * combat.dash_speed * minf(delta,combat.dash_left))
			combat.dash_left = maxf(0,combat.dash_left-delta)
			if not less_motion: particles.append({"p":player,"v":Vector2.ZERO,"life":.25,"color":Color("e2e7cb")})
	var direction = Input.get_vector("town_left", "town_right", "town_up", "town_down") if enabled else Vector2.ZERO
	move_player(direction, delta, Input.is_physical_key_pressed(KEY_SHIFT))
	if wild_active:
		wildlife.tick(delta, player)
		_tick_animals(delta)

func move_player(direction: Vector2, delta: float, running: bool = false) -> void:
	if not enabled or (combat != null and region in HabitatPlan.REGIONS and (combat.data.channeling or combat.dash_left > 0)) or direction.length_squared() < 0.01:
		moving = false
		stride = 0
		return
	facing = direction.normalized()
	var speed = 158.0 if running else 112.0
	if combat != null and combat.data.mounted and not combat.enemies().any(func(e): return player.distance_to(Vector2(e.x,e.y)) < 180): speed = 185.0
	elif combat != null and combat.data.main == "daggers": speed *= 1.12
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
	var home: Vector2 = HabitatPlan.SITES[region][int(animal.get("slot", 0))] * HabitatPlan.SCALE
	if p.distance_to(home) > 76: direction = p.direction_to(home)
	if distance < 18.0 and distance > 0.01: direction = player.direction_to(p)
	if distance > 128: motion.alert = -1.0
	if animal.get("aggressive", false) and motion.rest <= 0 and (distance < 78 or motion.alert >= 0.0):
		direction = p.direction_to(player)
		if motion.alert < 0 and combat != null and animal.danger >= 3 and combat.rng.fraction("combat")<.18:
			animal["peril"] = "thrust"
			motion.alert = .55
			combat.feedback.emit("危",p-Vector2(0,55),"peril")
		else: motion.alert = 1.15 if motion.alert < 0.0 else maxf(0.0, motion.alert - delta)
		speed = 0.0 if motion.alert > 0.0 else 60.0 + int(animal.danger) * 5.0
		if motion.alert == 0.0 and distance < 22.0 and hurt_cooldown <= 0.0:
			var before: float = state.life.health
			if combat != null: combat.receive_hit(4 + animal.danger * 3, animal,animal.get("peril","")=="thrust")
			else: wildlife.animal_hit(animal.uid)
			var loss = ceili(before - state.life.health)
			animal["peril"] = ""
			motion.rest = 3.0
			motion.alert = -1.0
			hurt_cooldown = 1.65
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
			if p.distance_to(HabitatPlan.BOSS_CENTER) > 350: return false
		return HabitatPlan.walkable(region, p, state.life.shortcuts.get(region, false))
	elif DistrictPlan.NAMES.has(region):
		return DistrictPlan.walkable(region, p)
	elif region == "sea":
		return SeaPlan.walkable(state.life.route, p)
	elif region == "home":
		var room = WorldArt.home_room(state.life)
		if not Rect2(room.position + Vector2(14, 57), room.size - Vector2(28, 65)).has_point(p): return false
		if Rect2(room.position + Vector2(20, 65), Vector2(57, 78)).has_point(p): return false
		if Rect2(room.position + room.size - Vector2(95, 135), Vector2(51, 45)).has_point(p): return false
		for i in range(state.life.tanks.size()):
			if Rect2(room.position + Vector2(100 + i % 4 * 78, 65 + int(i / 4) * 60), Vector2(67, 43)).has_point(p): return false
	return true

func _update_nearest() -> void:
	nearest = -1
	active_places = targets()
	var distance = 31.0
	for i in range(active_places.size()):
		var d = player.distance_to(active_places[i].door)
		if d < distance:
			distance = d
			nearest = i
	var hint = "E 互动「%s」 · %s" % [active_places[nearest].title, active_places[nearest].owner] if nearest >= 0 else "WASD / 方向键移动 · Shift 快走 · 靠近目标按 E"
	if region == "sea" and nearest < 0: hint = "WASD / 方向键驾船 · Shift 加速 · M 航点 · H 返航"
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
			if selected in ["wood", "ore", "fruit", "shortcut", "boss", "grave", "streak_chest", "boss_return", "minecart"] or selected.begins_with("shrine:") or selected.begins_with("camp:") or selected.begins_with("seed:") or selected.begins_with("plot:"):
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
	return Vector2(768, 512) if region == "home" else HabitatPlan.SIZE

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
	if nav == null:
		nav = AStarGrid2D.new()
		var cell = 16 if region in HabitatPlan.REGIONS else 8
		nav.region = Rect2i(Vector2i.ZERO, Vector2i(bounds() / cell) + Vector2i.ONE)
		nav.cell_size = Vector2.ONE * cell
		nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		nav.update()
		for y in range(nav.region.size.y):
			for x in range(nav.region.size.x):
				if not walkable(Vector2(x, y) * cell): nav.set_point_solid(Vector2i(x, y))
	var start = _route_cell(player)
	var finish = _route_cell(guide_point)
	guide_path = nav.get_point_path(start, finish) if start.x >= 0 and finish.x >= 0 else PackedVector2Array()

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

func celebrate(color: Color = Color("efd58b")) -> void:
	if less_motion:
		return
	for i in range(12):
		var a = i * TAU / 12
		particles.append({"p": player - Vector2(0, 15), "v": Vector2(cos(a) * 25, sin(a) * 25 - 10), "life": 0.8, "color": color})

func _process(delta: float) -> void:
	elapsed += delta
	swing_left = maxf(0,swing_left-delta)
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
	if region == "sea": WorldArt.sea_markers(self, places, elapsed, voyage.data.escort)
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
			var p = Vector2(426 + i % 4 * 74, 220 + floori(i / 4.0) * 37) * DistrictPlan.SCALE
			if not less_motion: p += Vector2(sin(elapsed * 0.65 + i) * 10, cos(elapsed * 0.45 + i) * 6)
			actors.append({"p": p, "animal": animal, "stock_scale": 0.66 if animal.age < stock.maturity else 1.0})
	if region != "sea": actors.append({"p": player, "resident": -1, "direction": facing, "stride": stride})
	if bosses != null and bosses.current.get("active",false) and bosses.active_region == region: actors.append({"p":Vector2(bosses.current.x,bosses.current.y),"boss":bosses.current})
	actors.sort_custom(func(a, b): return a.p.y < b.p.y)
	for actor in actors:
		if actor.has("boss"):
			var boss = actor.boss
			CreatureArt.draw(self,actor.p,{"species":boss.species,"variant":"星辉" if boss.phase==2 else "原色"},elapsed,2.6)
			if boss.flash>0: draw_circle(actor.p-Vector2(0,60),35,Color("ffffff88"))
			if boss.state=="windup" and not boss.peril.is_empty(): draw_arc(actor.p,120+boss.timer*80,0,TAU,48,Color("ee5b4c"),3)
			if boss.pillars:
				for offset in [Vector2(-130,-80),Vector2(130,-80),Vector2(-130,120),Vector2(130,120)]: WorldArt.obstacle(self,{"pos":HabitatPlan.BOSS_CENTER+offset,"radius":22.0,"kind":"rock"},"snow",elapsed)
		elif actor.has("prop"):
			WorldArt.obstacle(self, actor.prop, region, elapsed)
		elif actor.has("campfire"):
			WorldArt.campfire(self, actor.p, actor.campfire, elapsed)
		elif actor.has("signpost"):
			WorldSignpost.draw(self, actor.signpost, elapsed)
		elif actor.has("animal"):
			var animal = actor.animal
			var heading: Vector2 = animal_motion.get(animal.uid, {}).get("heading", Vector2.LEFT)
			var scale = float(actor.stock_scale) * LifeCatalog.art(animal.species).get("build", 1.0) if actor.has("stock_scale") else animal_scale(animal)
			CreatureArt.draw(self, actor.p, animal, 0.0 if less_motion else elapsed + actor.p.y * 0.17, scale, heading.x > 0)
			if animal.get("flash",0)>0: draw_circle(actor.p-Vector2(0,22),16,Color("ffffff88"))
			if animal.get("stagger",0)>0: draw_circle(actor.p-Vector2(0,35),5,Color("dc4a35"),false,2)
		elif actor.has("sprite"):
			CreatureArt.draw(self, actor.p, {"species": actor.sprite}, 0.0 if less_motion else elapsed, actor.scale)
		else:
			PixelArt.person(self, actor.p, actor.direction, actor.stride, actor.resident)
			if actor.resident == -1 and combat != null and combat.flash > 0: draw_circle(player-Vector2(0,24),16,Color("ffffff88"))
	if region == "sea":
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
	# A small marker and contextual label keep the controllable character identifiable.
	var bounce = 0 if less_motion else roundi(sin(elapsed * 3) * 2)
	if region != "sea":
		draw_colored_polygon(PackedVector2Array([player + Vector2(-3, -56 - bounce), player + Vector2(3, -56 - bounce), player + Vector2(0, -53 - bounce)]), Color("fff4bc"))
	for particle in particles:
		var color: Color = particle.color
		color.a = minf(1, particle.life * 3)
		draw_rect(Rect2(particle.p.round(), Vector2(2, 2)), color)
	if combat != null and region in HabitatPlan.REGIONS:
		_draw_combat()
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
	if kind == "swing": swing_left = .18; return
	damage_text.append({"text":text,"p":point,"v":Vector2(0,-44),"life":1.1,"kind":kind})

func _draw_combat() -> void:
	if swing_left > 0:
		var angle = combat.facing.angle()
		draw_arc(player-Vector2(0,12),45,angle-1.1,angle+1.1,16,Color("fff0b0"),3)
	for shot in combat.projectiles.shots:
		var color = Color("f4d578") if shot.owner == "player" else Color("dc6356")
		if shot.area > 0:
			draw_circle(shot.p,shot.radius,Color(color,.13))
			draw_arc(shot.p,shot.radius*(1-clampf(shot.delay,0,1)),0,TAU,32,color,2)
		else:
			draw_line(shot.p-shot.v.normalized()*9,shot.p,color,3)
			draw_circle(shot.p,shot.radius,color)
	if combat.data.channeling:
		draw_arc(player,20,-PI/2,-PI/2+TAU*combat.data.channel_time/.95,32,Color("87d4c3"),3)
	for site in active_places:
		var selected: String = site.get("selected","")
		if selected.begins_with("shrine:"): draw_rect(Rect2(site.door-Vector2(9,26),Vector2(18,26)),Color("8a9580")); draw_circle(site.door-Vector2(0,20),4,Color("f2d784"))
		elif selected == "boss_return": draw_arc(site.door,24,0,TAU,32,Color("f3d382"),3)
		elif selected == "grave": draw_rect(Rect2(site.door-Vector2(9,28),Vector2(18,28)),Color("9da59b"))
		elif selected == "streak_chest": draw_rect(Rect2(site.door-Vector2(13,18),Vector2(26,18)),Color("d2a652"))
