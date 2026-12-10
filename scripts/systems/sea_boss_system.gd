class_name SeaBossSystem
extends RefCounted

const NAMES = {"coast":"黑帆贼王 · 怒涛楼船","reef":"千腕沧渊 · 赤绸魔蛸皇",
	"abyss":"永夜鬼舰 · 沉金幽灵船","star":"星陨太古鲲 · 深渊利维坦"}
const STAGES = {"coast":"火油浮桶 · 绕击舰尾","reef":"沉水石门 · 先击退触手",
	"abyss":"雾角灯塔 · 光束破隐","star":"星轨洋流 · 鱼叉贯穿星核"}
const REWARDS = {"coast":"黑帆罗盘","reef":"赤绸海王珠","abyss":"沉金船契","star":"太古星核"}
var voyage: VoyageSystem

func _init(sailing: VoyageSystem) -> void:
	voyage = sailing

func fleet(route: String, at: Vector2) -> Array:
	var capacity = [360.0,520.0,690.0,920.0][SeaPlan.ROUTES.find(route)]
	var fleet: Array = [{"id":"king","name":NAMES[route],"kind":route,"boss":true,"hp":capacity,"max_hp":capacity,
		"x":at.x,"y":at.y,"condition":48,"phase":1,"timer":1.6,"cooldown":0.0,"flash":0.0,"tether":0.0,"face":0.0,"parts":3,"cores":3}]
	if route in ["reef","coast"]:
		for i in range(3):
			var pos = at + Vector2.from_angle(i * TAU / 3.0 + .5) * 142
			var part = "赤绸触腕" if route == "reef" else "火油浮桶"
			fleet.append({"id":"part:%d"%i,"name":part,"kind":"tentacle" if route == "reef" else "barrel","hp":58.0,"max_hp":58.0,
				"x":pos.x,"y":pos.y,"condition":42,"timer":1.0+i*.38,"phase":1,"flash":0.0,"tether":0.0,"face":0.0})
	return fleet

func damage_scale(enemy: Dictionary, shot: Dictionary, from: Vector2, revealed: bool, clock: float) -> float:
	var facing = Vector2.from_angle(enemy.face)
	var point = Vector2(enemy.x,enemy.y)
	var bow_hit = shot.get("gear","") in ["harpoon","rail"]
	match enemy.kind:
		"coast":
			return 1.8 if point.direction_to(from).dot(facing) < -.32 or (bow_hit and enemy.phase == 2) else .66
		"reef":
			if enemy.parts > 0: return .22
			return 1.55 if bow_hit and revealed else (.38 if enemy.phase == 2 and not revealed else 1.0)
		"abyss":
			if not revealed and not beam_lit(point, clock): return 0.0
			return 1.32
		"star":
			if enemy.phase == 1: return .65 if enemy.timer > .35 else 1.32
			return 2.3 if bow_hit and enemy.timer < .65 else .45
	return 1.0

func beam_lit(at: Vector2, clock: float) -> bool:
	var light = SeaPlan.ritual_points("abyss")[0]
	return light.direction_to(at).dot(Vector2.from_angle(clock * .57)) > .87

func claim(route: String, enemy: Dictionary) -> Dictionary:
	var first = not voyage.data.sea_marks.has(route)
	var rank = maxi(2,CombatSystem.grade(enemy))
	return {"uid":voyage.life.uid("sea_king"),"name":REWARDS[route],"species":"sea_king_"+route,"kind":"treasure",
		"value":roundi([85000,145000,215000,350000][SeaPlan.ROUTES.find(route)] * CombatSystem.VALUES[rank] * (1.0 if first else .65) * (1.4 if CivicSystem.edict_active(voyage.state,"bounty") else 1.0)),
		"quality":CombatSystem.GRADES[rank],"rarity":5,"slot":"relic","origin":"sea","shape":"treasure","king_route":route,"core":first}
