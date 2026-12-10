class_name CasinoSystem
extends RefCounted
## Entertainment chips have an explicit lifetime redemption cap; no hidden rigged deck.

const HANDS = ["高牌", "一对", "两对", "三条", "顺子", "同花", "葫芦", "四条", "同花顺"]
const SECRET = {"telegram":["海运古玩内幕电报",110], "chart":["竹溪藏宝拓片",85], "cabinet":["紫檀八宝展柜",360],
	"favor":["偏星骰 · 偏向所猜一侧",40], "tide":["返潮骰 · 猜错退三成",30], "talisman":["观牌护符 · 下一局窥一张底牌",70]}
var state: Dictionary
var life: LifeSystem
var rng: RNGService
var data: Dictionary:
	get: return state.life.casino

func _init(shared: Dictionary, living: LifeSystem, randoms: RNGService) -> void:
	state = shared
	life = living
	rng = randoms
	data.merge({"secret":{},"active_dice":"","talisman":false,"telegram":{}})

func exchange_secret(id: String) -> String:
	if id not in SECRET: return "秘阁没有这件货。"
	if not life.is_unlocked("casino"): return life.lock_reason("casino")
	var err = life.guard()
	if not err.is_empty(): return err
	if data.chips < SECRET[id][1]: return "筹码不够。"
	if id in ["favor","tide"] and not data.active_dice.is_empty(): return "先用完手头的奇物骰。"
	if id == "talisman" and data.talisman: return "你已经有一枚未使用的观牌护符。"
	if id in ["chart","cabinet"] and data.secret.has(id): return "此物限换一件。"
	if id == "telegram" and int(data.telegram.get("day",0)) == int(state.day)+1: return "你已拿到明日的电报。"
	data.chips -= SECRET[id][1]
	data.secret[id] = int(state.day)
	match id:
		"telegram": data.telegram = FuturesSystem.lock_bulletin(state,"sea_relic")
		"chart":
			life.data.bag.append({"uid":life.uid("rubbing"),"kind":"chart","name":"竹溪藏宝拓片","species":"casino_chart","value":0,"rarity":4})
		"cabinet":
			life.data.warehouse.append({"uid":life.uid("cabinet"),"id":"rosewood_cabinet","kind":"crafted","name":"紫檀八宝展柜","rarity":5,"shape":"treasure","slot":"decor","value":90000})
		"favor","tide": data.active_dice = id
		"talisman": data.talisman = true
	return ""

func buy(chips: int) -> String:
	if chips not in [100, 500]: return "请选择 100 或 500 枚筹码。"
	var err = life.pay("赌场娱乐筹码", chips * 100)
	if err.is_empty():
		data.chips += chips
		data.bought += chips
	return err

func redeemable() -> int:
	return maxi(0, mini(data.chips, floori(data.bought * 0.8) - int(data.redeemed)))

func redeem() -> String:
	var amount = redeemable()
	if amount <= 0: return "没有可兑换筹码，累计兑换上限为购入总额的 80%。"
	var err = life.guard()
	if not err.is_empty(): return err
	err = life.tx.commit("娱乐筹码兑换", amount * 100, 0)
	if not err.is_empty(): return err
	data.chips -= amount
	data.redeemed += amount
	return ""

func dice(choice: String, stake: int) -> String:
	if choice not in ["big", "small"] or stake not in [10, 25, 50]: return "请选择大小和有效下注额。"
	if not data.round.is_empty() and not data.round.get("finished", false): return "请先结束牌桌上的这一局。"
	var err = life.guard()
	if not err.is_empty(): return err
	if data.chips < stake: return "娱乐筹码不足。"
	data.chips -= stake
	var rolls = [rng.integer("casino", 1, 6), rng.integer("casino", 1, 6), rng.integer("casino", 1, 6)]
	var token: String = data.active_dice
	data.active_dice = ""
	if token == "favor":
		var replacement = rng.integer("casino",1,6)
		var selected = rolls.find(rolls.min() if choice == "big" else rolls.max())
		rolls[selected] = maxi(rolls[selected],replacement) if choice == "big" else mini(rolls[selected],replacement)
	data["last_rolls"] = rolls
	var total = rolls[0] + rolls[1] + rolls[2]
	var triple = rolls[0] == rolls[1] and rolls[1] == rolls[2]
	var won = not triple and ((choice == "big" and total >= 11) or (choice == "small" and total <= 10))
	var payout = floori(stake * 1.8) if won else (floori(stake*.3) if token == "tide" else 0)
	data.chips += payout
	data.history = "骰子 %d · %d · %d，合计 %d。%s，筹码 %s%d。" % [rolls[0], rolls[1], rolls[2], total, "豹子，庄家赢" if triple else ("你猜中了" if won else "没有猜中"), "+" if payout > stake else "", payout - stake]
	return ""

func deal(stake: int = 25) -> String:
	if stake not in [10, 25, 50]: return "下注金额无效。"
	if not data.round.is_empty() and not data.round.get("finished", false): return "当前牌局还没结束。"
	var err = life.guard()
	if not err.is_empty(): return err
	if data.chips < stake: return "娱乐筹码不足。"
	var deck: Array = range(52)
	for i in range(51, 0, -1):
		var j = rng.integer("casino", 0, i)
		var card = deck[i]
		deck[i] = deck[j]
		deck[j] = card
	data.chips -= stake
	data.round = {"player": deck.slice(0, 2), "dealer": deck.slice(2, 4), "board": deck.slice(4, 9), "stage": 0,
		"wager": stake, "stake": stake, "raised": false, "finished": false, "result": ""}
	data.round["peek"] = data.talisman
	data.talisman = false
	return ""

func poker(action: String) -> String:
	var err = life.guard()
	if not err.is_empty(): return err
	var round = data.round
	if round.is_empty() or round.finished: return "请先开一局牌。"
	if action not in ["check", "raise", "fold"]: return "牌桌操作无效。"
	if action == "fold":
		round.finished = true
		round.result = "你选择弃牌，本局损失 %d 筹码。" % round.wager
		data.history = round.result
		return ""
	if action == "raise":
		if round.raised: return "这一轮已经加过注。"
		if data.chips < round.stake: return "筹码不足以加注。"
		data.chips -= round.stake
		round.wager += round.stake
		round.raised = true
		return ""
	round.stage += 1
	round.raised = false
	if round.stage < 4: return ""
	var player = evaluate(round.player + round.board)
	var dealer = evaluate(round.dealer + round.board)
	var payout = floori(round.wager * (1.7 if player.score > dealer.score else (0.85 if player.score == dealer.score else 0)))
	data.chips += payout
	round.finished = true
	round.result = "%s 对 %s · %s。抽水后本局筹码变化 %s%d。" % [player.name, dealer.name, "你赢了" if player.score > dealer.score else ("平局" if player.score == dealer.score else "庄家赢"), "+" if payout > round.wager else "", payout - round.wager]
	data.history = round.result
	return ""

static func card_text(card: int) -> String:
	var rank = card % 13 + 2
	return ["♠", "♥", "♣", "♦"][int(card / 13)] + ({11: "J", 12: "Q", 13: "K", 14: "A"}.get(rank, str(rank)))

static func evaluate(cards: Array) -> Dictionary:
	if cards.size() < 5 or cards.size() > 7: return {"score": -1, "name": "牌数无效"}
	var best = -1
	for a in range(cards.size() - 4):
		for b in range(a + 1, cards.size() - 3):
			for c in range(b + 1, cards.size() - 2):
				for d in range(c + 1, cards.size() - 1):
					for e in range(d + 1, cards.size()):
						best = maxi(best, _five([int(cards[a]), int(cards[b]), int(cards[c]), int(cards[d]), int(cards[e])]))
	return {"score": best, "name": HANDS[int(best / 759375)]}

static func _five(cards: Array) -> int:
	var ranks: Array = []
	var counts: Dictionary = {}
	var flush = true
	for card in cards:
		var rank = card % 13 + 2
		ranks.append(rank)
		counts[rank] = counts.get(rank, 0) + 1
		flush = flush and int(card / 13) == int(cards[0] / 13)
	ranks.sort()
	ranks.reverse()
	var straight = 0
	if counts.size() == 5:
		if ranks[0] - ranks[4] == 4: straight = ranks[0]
		elif ranks == [14, 5, 4, 3, 2]: straight = 5
	var groups = counts.keys()
	groups.sort_custom(func(a, b): return counts[a] > counts[b] if counts[a] != counts[b] else a > b)
	var kind = 0
	var kicks = ranks
	if flush and straight: kind = 8; kicks = [straight]
	elif counts[groups[0]] == 4: kind = 7; kicks = groups
	elif counts[groups[0]] == 3 and counts[groups[1]] == 2: kind = 6; kicks = groups
	elif flush: kind = 5
	elif straight: kind = 4; kicks = [straight]
	elif counts[groups[0]] == 3: kind = 3; kicks = groups
	elif counts[groups[0]] == 2 and counts[groups[1]] == 2: kind = 2; kicks = groups
	elif counts[groups[0]] == 2: kind = 1; kicks = groups
	var score = kind
	for i in range(5): score = score * 15 + (int(kicks[i]) if i < kicks.size() else 0)
	return score
