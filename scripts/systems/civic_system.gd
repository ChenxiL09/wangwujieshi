class_name CivicSystem
extends RefCounted

const RANKS = ["普通居民", "镇务科员", "副镇长", "镇长"]
const REPUTATION = [15, 45, 95]
const REQUIREMENTS = ["完成 2 件居民委托", "竣工 2 组复兴包、讨伐 2 位领主", "竣工 4 组复兴包、结清商会契书"]
const EDICTS = {"trade":["减税通商令","7 天内展台与春来成交价 +30%，镇务公账收入减半。"],
	"bounty":["悬赏清野令","7 天内领主与海王悬赏 +40%，稀矿发现率提高。"],
	"festival":["盛会筹办令","7 天内下次奇珍拍卖请来京城豪客。"]}
const GALLERIES = {"coast":"浅湾鱼谱","wild":"竹影兽志","relics":"万物古藏","crops":"临川百草"}
const TASKS = {
	"ranch": ["踏访西郊农庄", "visit", 1], "meadow": ["画下风铃草原的路标", "visit", 1],
	"snow": ["踏访雪松岭", "visit", 1], "wetland": ["调查芦湾湿地", "visit", 1],
	"gobi": ["记录赤石戈壁", "visit", 1], "desert": ["踏访金沙海", "visit", 1],
	"sail": ["完成一趟海上往返", "return", 1], "survey": ["勘测一座海上航标", "chart", 1],
	"wood": ["送来 3 份原木", "material", 3], "ore": ["送来 3 份铁矿", "material", 3],
	"hay": ["交付 5 份苜蓿牧草", "produce", 5], "carrot": ["交付 3 份胡萝卜", "produce", 3],
	"milk": ["送来一瓶山原鲜奶", "produce", 1], "taro": ["交付 2 份芦湾香芋", "produce", 2],
	"woodherb": ["交付 3 份金露草", "produce", 3], "fruit": ["带来两份野果", "bag", 2], "fish": ["交来一尾鲜鱼", "bag", 1]
}
const PROJECTS = {
	"irrigation": ["西郊灌渠", "农庄作物每天额外获得 0.15 天生长进度。", 120],
	"beacon": ["航标网", "暗礁和风浪对船体的伤害降低四成。", 160],
	"market": ["常设农贸集市", "农庄产品出货价提高 12%。", 175],
	"neighbors": ["邻里互助站", "居民委托每次额外获得 2 点声望。", 110]
}
var state: Dictionary
var rng: RNGService
var life: LifeSystem
var data: Dictionary:
	get: return state.civic

func _init(shared: Dictionary, randoms: RNGService, living: LifeSystem) -> void:
	state = shared
	rng = randoms
	life = living
	if not state.has("civic"):
		state.civic = {"day": 0, "visible": {}, "offers": [], "active": [], "service": 0, "visits": {},
			"rank": 0, "elections": [], "projects": [], "fund": 0, "news": ""}
	data.merge({"relationships":{}, "museum":{}, "edict":{}, "edict_day":0})

func refresh() -> void:
	if data.day == state.day: return
	data.day = state.day
	data.active = data.active.filter(func(quest): return quest.due >= state.day)
	data.visible.clear()
	data.offers.clear()
	for area in ["market", "civic", "harbor"]:
		var pool = LifeCatalog.all("residents").filter(func(person): return person.region == area)
		var count = 3 if area == "civic" else (1 if area == "harbor" else 2)
		var draw: Array = []
		for i in range(mini(count, pool.size())):
			var person = pool.pop_at(rng.integer("civic", 0, pool.size() - 1))
			draw.append(person.id)
			data.offers.append(_offer(person))
		data.visible[area] = draw
	if data.rank >= 3: data.fund += 1 if edict_active(state,"trade") else 3

static func edict_active(shared: Dictionary, id: String) -> bool:
	var edict = shared.get("civic", {}).get("edict", {})
	return edict.get("id", "") == id and shared.day <= int(edict.get("until",0))

func issue_edict(id: String) -> String:
	if data.rank < 2 or not EDICTS.has(id): return "副镇长可在镇务所拟定商令。"
	if int(data.edict_day) > 0 and state.day < data.edict_day + 7: return "这周已经颁布过商令。"
	var err = life.guard()
	if not err.is_empty(): return err
	data.edict_day = int(state.day)
	data.edict = {"id":id,"until":int(state.day)+6,"used":false}
	data.news = EDICTS[id][0] + "生效。"
	return ""

static func prosperity(shared: Dictionary) -> int:
	var works = shared.life.revival_bundles.values().filter(func(b): return b.get("complete",false)).size()
	return clampi(1 + floori((works*2 + shared.civic.rank)/3.0),1,5)

static func hearts_for(shared: Dictionary, npc: String) -> int:
	var ties = shared.get("civic",{}).get("relationships",{}).get(npc,{})
	return mini(5,floori(int(ties.get("points",0))/3.0))

func gift_choices(npc: String) -> Array:
	var person = LifeCatalog.find("townfolk",npc)
	if person.is_empty(): return []
	var result: Array = []
	for i in range(life.data.bag.size()):
		var item: Dictionary = life.data.bag[i]
		if item.get("quality","") == "绝世" or item.get("boss",false): continue
		var liked: bool = item.kind in person.likes or item.get("species","") in person.likes or item.get("origin","") in person.likes
		if liked or item.kind in ["fruit","crafted","ingredient"]:
			result.append({"source":"bag","index":i,"name":item.name,"liked":liked})
	for id in person.likes:
		if int(state.farm.outputs.get(id,0)) > 0: result.append({"source":"farm","index":id,"name":LifeCatalog.find("crops",id).get("name",LifeCatalog.find("farm_goods",id).get("name",id)),"liked":true})
		elif int(life.data.materials.get(id,0)) > 0: result.append({"source":"material","index":id,"name":LifeCatalog.materials()[id].name,"liked":true})
	for i in range(state.inventory.size()):
		var item: Dictionary = state.inventory[i]
		if (item.kind == "jade" and item.get("cut",false) and "jade" in person.likes) or (item.kind == "wheat" and "wheat" in person.likes):
			result.append({"source":"inventory","index":i,"name":item.name if item.has("name") else "小麦一份","liked":true})
	return result

func gift(npc: String, source: String, index: Variant) -> String:
	var entry = data.relationships.get_or_add(npc,{"points":0,"gift_day":0,"talk_day":0,"seen":0})
	if entry.gift_day == state.day: return "今天已经送过礼物了。"
	var choices = gift_choices(npc).filter(func(item): return item.source == source and item.index == index)
	var err = life.guard()
	if choices.is_empty() or not err.is_empty(): return "这份礼物暂时无法送出。" if err.is_empty() else err
	match source:
		"bag": life.data.bag.remove_at(int(index))
		"farm":
			state.farm.outputs[index] -= 1
			if state.farm.special_crops.has(index):
				state.farm.special_crops[index] = mini(state.farm.special_crops[index],state.farm.outputs[index])
		"material": life.data.materials[index] -= 1
		"inventory":
			var item: Dictionary = state.inventory[int(index)]
			if int(item.get("quantity",1)) > 1: item.quantity -= 1
			else: state.inventory.remove_at(int(index))
	entry.points = mini(15,int(entry.points)+(3 if choices[0].liked else 1))
	entry.gift_day = int(state.day)
	return ""

func chat(npc: String) -> String:
	var person = LifeCatalog.find("townfolk",npc)
	if person.is_empty(): return ""
	var entry = data.relationships.get_or_add(npc,{"points":0,"gift_day":0,"talk_day":0,"seen":0})
	if int(entry.talk_day) != state.day:
		entry.talk_day = int(state.day)
		entry.points = mini(15,int(entry.points)+1)
	var available = [1,3,5].filter(func(level): return level <= hearts_for(state,npc)).size()
	var seen = int(entry.seen)
	if seen < available:
		entry.seen = seen + 1
		return person.stories[seen]
	if seen > 0: return person.stories[seen-1]
	var shop_talk = {"lao_zhou":"窗下的光稳，你挑好了石头就拿来。", "lin":"台上都是刚收来的货。先别急着掏钱。", "chef":"里头还有座。赶夜路的话，我替你多添一勺汤。"}
	return LifeCatalog.find("residents",npc).get("line",shop_talk.get(npc,"今天街上人不少。"))

func gallery(id: String) -> Array:
	match id:
		"coast": return LifeCatalog.all("fish").filter(func(i): return i.water == "salt" and int(i.depth) == 0)
		"wild": return LifeCatalog.all("animals").filter(func(i): return i.habitat == "wild")
		"relics": return LifeCatalog.all("treasures")
		"crops": return LifeCatalog.all("crops")
	return []

func gallery_seen(id: String, specimen: String) -> bool:
	var branch: String = {"coast":"fish","wild":"animals","relics":"treasures","crops":"plants"}.get(id,"")
	return life.data.collections.get(branch,{}).has(specimen)

func gallery_level(id: String) -> int:
	var works = gallery(id)
	if works.is_empty(): return 0
	var collected = works.filter(func(item): return gallery_seen(id,item.id)).size()
	return [25,50,100].filter(func(ratio): return collected*100 >= ratio*works.size()).size()

func claim_gallery(id: String) -> String:
	var previous = int(data.museum.get(id,0))
	var level = gallery_level(id)
	if level <= previous: return "达到下一段馆藏进度后再来领奖。"
	var err = life.tx.commit("镇志馆馆藏奖励_"+GALLERIES[id],(level-previous)*16000,0)
	if not err.is_empty(): return err
	data.museum[id] = level
	state.reputation += (level-previous)*3
	if level >= 3 and previous < 3:
		life.data.warehouse.append({"uid":life.uid("museum"),"kind":"crafted","name":GALLERIES[id]+" · 馆藏标本展柜","value":58000,
			"rarity":5,"shape":"treasure","slot":"decor","bonus":.08,"effect":"rest"})
	return ""

func _offer(person: Dictionary) -> Dictionary:
	var options: Array = person.tasks.filter(func(id): return _available(id))
	if options.is_empty(): options = ["ranch", "fruit"]
	var task = options[rng.integer("civic", 0, options.size() - 1)]
	return {"id": "%d:%s" % [state.day, person.id], "npc": person.id, "task": task, "due": state.day + 4, "cash": 11500 + int(TASKS[task][2]) * 2300,
		"rep": rng.integer("civic", 4, 7), "gift": rng.integer("civic", 0, 3) if rng.fraction("civic") < 0.42 else -1}

func _available(task: String) -> bool:
	if task == "sail": return not life.data.boat.is_empty()
	if task == "survey": return not life.data.boat.is_empty() and state.voyage.chart.size() < LifeCatalog.all("routes").size()
	if task == "hay": return state.farm.harvested > 0
	if task == "milk": return state.ranch.level > 0
	if task in ["taro", "carrot", "woodherb"]: return state.farm.seeds.has(task)
	if task == "wood": return life.data.tools.has("axe")
	if task == "ore": return life.data.tools.has("pickaxe")
	if task in ["wood", "ore"]: return life.data.tools.has("axe" if task == "wood" else "pickaxe")
	if task == "fish": return life.data.tools.has("rod") or life.data.tools.has("net")
	return true

func visit(region: String) -> void:
	data.visits[region] = data.visits.get(region, 0) + 1

func accept(id: String) -> String:
	var err = life.guard()
	if not err.is_empty(): return err
	if data.active.size() >= 5: return "同时最多接受五条委托。"
	var found = data.offers.filter(func(q): return q.id == id)
	if found.is_empty(): return "这份委托已经领取或更新。"
	var order = found[0]
	order["baseline"] = progress(order) if TASKS[order.task][1] in ["visit", "return", "chart"] else 0
	data.active.append(order)
	data.offers.erase(order)
	return ""

func progress(order: Dictionary) -> int:
	var id: String = order.task
	var total = 0
	match TASKS[id][1]:
		"visit": total = data.visits.get(id, 0)
		"return": total = state.voyage.returns
		"chart": total = state.voyage.surveys
		"material": total = life.data.materials.get(id, 0)
		"produce": total = state.farm.outputs.get(id, 0)
		"bag": total = life.data.bag.filter(func(item): return item.kind == id).size()
	return total - int(order.get("baseline", 0))

func deliver(id: String) -> String:
	var found = data.active.filter(func(q): return q.id == id)
	if found.is_empty(): return "这份委托已经结束。"
	var order = found[0]
	var task_id: String = order.task
	var units: int = TASKS[task_id][2]
	if order.due < state.day or progress(order) < units: return "先完成委托的要求。"
	var gift_cash: int = 18000 if order.gift == 0 else 0
	var err = life.tx.commit("居民委托_" + TASKS[task_id][0], int(order.cash) + gift_cash, 0)
	if not err.is_empty(): return err
	_consume(task_id, units)
	_award_service(order)
	data.active.erase(order)
	return ""

func abandon(id: String) -> String:
	for order in data.active:
		if order.id == id:
			data.active.erase(order)
			return ""
	return "委托已经结束。"

func _consume(id: String, units: int) -> void:
	match TASKS[id][1]:
		"material": life.data.materials[id] -= units
		"produce": state.farm.outputs[id] -= units
		"bag":
			for item in life.data.bag.filter(func(thing): return thing.kind == id).slice(0, units): life.data.bag.erase(item)

func _award_service(order: Dictionary) -> void:
	var rep = int(order.rep) + (2 if "neighbors" in data.projects else 0)
	data.service += 1
	var revenue = 20 + (8 if data.rank >= 3 else 0)
	data.fund += revenue/2 if edict_active(state,"trade") else revenue
	state.reputation += rep
	data.news = "委托完成，声望 +%d。" % rep
	match int(order.gift):
		0: data.news += " 邻居又塞给你一封 ¥180 的谢金。"
		1:
			life.data.materials.wood += 4
			data.news += " 收到意外回礼：原木 ×4。"
		2:
			state.farm.outputs.hay = state.farm.outputs.get("hay", 0) + 8
			data.news += " 收到意外回礼：牧草 ×8。"
		3:
			life.data.supplies.trap3 += 1
			data.news += " 收到意外回礼：星纹捕捉器。"

func election_error() -> String:
	var rank = int(data.rank)
	if rank >= 3: return "你已担任镇长。"
	if data.elections.any(func(result): return int(result.day) == int(state.day)): return "今天的议事会已经结束。"
	var bundles = life.data.revival_bundles.values().filter(func(b): return b.get("complete",false)).size()
	var victories = HabitatPlan.REGIONS.filter(func(region): return life.data.get("unique_rewards",{}).has("mark:"+region)).size()
	var qualified = [data.service >= 2,bundles >= 2 and victories >= 2,bundles >= 4 and state.debt <= 0]
	if state.reputation < REPUTATION[rank] or not qualified[rank]:
		return "需要声望 %d，%s。" % [REPUTATION[rank],REQUIREMENTS[rank]]
	return life.guard()

func chance() -> float:
	if data.rank >= 3: return 1.0
	return 1.0 if election_error().is_empty() or bundle_complete("wild") else .55

func stand() -> String:
	var err = election_error()
	if not err.is_empty(): return err
	var position = RANKS[int(data.rank) + 1]
	data.rank += 1
	data.elections.append({"day": state.day, "position": position, "won": true})
	data.news = "议事会通过任职，现任%s。" % position
	return ""

func build(id: String) -> String:
	if data.rank < 3: return "担任镇长后可以立项。"
	if not PROJECTS.has(id) or id in data.projects: return "这个项目已经完成或不存在。"
	if data.fund < PROJECTS[id][2]: return "公账建设点不足。"
	var err = life.guard()
	if not err.is_empty(): return err
	data.fund -= PROJECTS[id][2]
	data.projects.append(id)
	data.news = PROJECTS[id][0] + "已完工。"
	return ""

const NEED_NAMES = {"wood":"原木","berries":"山野莓果","fresh_fish":"淡水鱼","boar_fang":"栗壳猪牙角","fine_wheat":"优质小麦","carrot":"胡萝卜","milk":"山原鲜奶","variant_crop":"异色/完美作物","ore":"铁矿","glimmer":"萤晶矿","astral":"星陨矿","perfect_part":"完美皮毛/牙角","fine_jade":"冰种以上翡翠","antique":"古玩奇物","star_decor":"星辉标本/完美摆件","sea_fish":"海鱼","sea_treasure":"海中遗迹宝物","charts":"勘测海图","boss_marks":"六种领主印记"}

func bundle_complete(id: String) -> bool:
	return life.data.revival_bundles.get(id,{}).get("complete",false)

func bundle_progress(id: String) -> Dictionary:
	if not life.data.revival_bundles.has(id): life.data.revival_bundles[id]={"submitted":{},"complete":false}
	return life.data.revival_bundles[id]

func _matches(item: Dictionary, need: String) -> bool:
	match need:
		"berries": return item.kind=="fruit" and item.name=="山野莓果"
		"fresh_fish": return item.kind=="fish" and item.get("water","")=="fresh"
		"sea_fish": return item.kind=="fish" and item.get("water","")=="salt"
		"boar_fang": return item.kind=="trophy" and item.get("species","")=="boar" and item.get("part","")=="fang"
		"fine_wheat": return item.kind=="wheat" and item.get("quality","")=="优质"
		"perfect_part": return item.kind=="trophy" and item.get("quality","") in ["完美","绝世"]
		"fine_jade": return item.kind=="jade" and item.get("cut",false) and item.get("hidden",{}).get("quality",0)>=4
		"antique": return item.kind in ["antique","antique_relic","treasure"]
		"star_decor": return item.get("variant","")=="星辉" or (item.kind=="crafted" and item.get("slot","")=="decor")
		"sea_treasure": return item.kind=="treasure" and item.get("origin","")=="sea"
		"boss_marks": return item.kind=="boss_mark" and item.get("species","") in HabitatPlan.REGIONS
	return false

func _bundle_items() -> Array:
	return [state.inventory,life.data.bag,life.data.warehouse]

func available_for_bundle(need: String) -> int:
	if life.data.materials.has(need): return int(life.data.materials[need])
	if need in ["carrot","milk"]: return int(state.farm.outputs.get(need,0))
	if need=="charts":
		var used = life.data.revival_bundles.get("voyage",{}).get("submitted",{}).get("charts",0)
		return maxi(0,state.voyage.chart.size()-int(used))
	if need=="variant_crop":
		var total=0
		for id in state.farm.special_crops: total+=mini(state.farm.special_crops[id],state.farm.outputs.get(id,0))
		return total
	var count=0
	var marks: Array=[]
	for items in _bundle_items():
		for item in items:
			if not _matches(item,need): continue
			if need=="boss_marks":
				if item.species in marks: continue
				marks.append(item.species)
			count+=int(item.get("quantity",1))
	return count

func has_bundle_supply() -> bool:
	if not life.is_unlocked("civic"): return false
	for bundle in LifeCatalog.all("revival_bundles"):
		var work: Dictionary = life.data.revival_bundles.get(bundle.id,{})
		if work.get("complete",false): continue
		var submitted: Dictionary = work.get("submitted",{})
		for need in bundle.needs:
			if int(submitted.get(need,0)) < int(bundle.needs[need]) and available_for_bundle(need) > 0: return true
	return false

func submit_bundle(id: String, need: String, amount: int = 1) -> String:
	if not life.is_unlocked("civic"): return life.lock_reason("civic")
	var info=LifeCatalog.find("revival_bundles",id)
	if info.is_empty() or not info.needs.has(need) or amount<1: return "收集包要求无效。"
	var progress=bundle_progress(id)
	var left=int(info.needs[need])-int(progress.submitted.get(need,0))
	if progress.complete or left<=0 or amount>left: return "这一项已经提交或数量超额。"
	if available_for_bundle(need)<amount: return "这项物资还不足。"
	var err=life.guard()
	if not err.is_empty(): return err
	_consume_bundle(need,amount)
	progress.submitted[need]=progress.submitted.get(need,0)+amount
	var done=true
	for key in info.needs:
		if progress.submitted.get(key,0)<info.needs[key]: done=false
	if done:
		progress.complete=true
		state.reputation+=12
		data.news=info.name+"竣工！"+info.reward
	return ""

func _consume_bundle(need: String, amount: int) -> void:
	if life.data.materials.has(need): life.data.materials[need]-=amount; return
	if need in ["carrot","milk"]: state.farm.outputs[need]-=amount; return
	if need=="charts": return
	if need=="variant_crop":
		for id in state.farm.special_crops:
			var take=mini(amount,mini(state.farm.special_crops[id],state.farm.outputs.get(id,0)))
			state.farm.special_crops[id]-=take
			state.farm.outputs[id]=state.farm.outputs.get(id,0)-take
			amount-=take
		return
	var marks: Array=[]
	for items in _bundle_items():
		for item in items.duplicate():
			if amount<=0: return
			if not _matches(item,need) or need=="boss_marks" and item.species in marks: continue
			var take=mini(amount,int(item.get("quantity",1)))
			if item.has("quantity") and item.quantity>take: item.quantity-=take
			else: items.erase(item)
			if need=="boss_marks": marks.append(item.species)
			amount-=take
