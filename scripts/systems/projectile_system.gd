class_name ProjectileSystem
extends RefCounted

var shots: Array = []

func emit_shot(at: Vector2, direction: Vector2, damage: float, owner: String = "enemy", options: Dictionary = {}) -> Dictionary:
	var shot = {"p": at, "v": direction.normalized() * 190, "damage": damage, "owner": owner,
		"life": 4.0, "radius": 5.0, "heavy": false, "pierce": 1, "hit": [], "delay": 0.0, "area": 0.0, "homing": false}
	shot.merge(options, true)
	shots.append(shot)
	return shot

func fan(at: Vector2, direction: Vector2, damage: float, count: int, spread: float, owner: String = "enemy", options: Dictionary = {}) -> void:
	for i in range(count):
		var heading = direction.rotated((i - (count - 1) / 2.0) * spread)
		var shot = emit_shot(at, heading, damage, owner, options)
		shot.v = heading * float(options.get("speed", 190))

func ring(at: Vector2, damage: float, count: int = 8, angle: float = 0) -> void:
	for i in range(count): emit_shot(at, Vector2.from_angle(i * TAU / count + angle), damage)

func blast(at: Vector2, damage: float, radius: float, delay: float, owner: String = "enemy") -> void:
	emit_shot(at, Vector2.ZERO, damage, owner, {"v": Vector2.ZERO, "area": radius, "radius": radius, "delay": delay, "life": delay + .12, "heavy": true})

func clear_near(at: Vector2, direction: Vector2, heavy: bool = false, reach: float = 82) -> int:
	var count = 0
	for shot in shots.duplicate():
		if shot.owner == "player" or (shot.heavy and not heavy): continue
		if at.distance_to(shot.p) < reach and (heavy or at.direction_to(shot.p).dot(direction) > -.1):
			shots.erase(shot)
			count += 1
	return count

func tick(delta: float, combat: CombatSystem, enemies: Array) -> void:
	for shot in shots.duplicate():
		shot.life -= delta
		if shot.life <= 0: shots.erase(shot); continue
		if shot.delay > 0: shot.delay -= delta; continue
		if shot.homing:
			var target = combat.position
			if shot.owner == "player":
				var closest = combat.nearest(enemies, 600, shot.p)
				if not closest.is_empty(): target = Vector2(closest.x, closest.y)
			shot.v = shot.v.lerp(shot.p.direction_to(target) * maxf(190,shot.v.length()), minf(1, delta * 3))
		shot.p += shot.v * delta
		if shot.owner == "player": _hit_enemies(shot, enemies, combat)
		elif shot.p.distance_to(combat.position) < float(shot.radius) + 12:
			var source: Dictionary = shot.get("source", {})
			var result = combat.receive_hit(shot.damage, source, shot.heavy)
			if result == "parry" and not shot.heavy:
				combat.empower_gun(2)
				if shot.get("wheel", false) and not source.is_empty():
					source.wheel_parries += 1
					if source.wheel_parries >= 3: shots.erase(shot)
					else:
						shot.p = combat.position + shot.v.normalized() * 98
						shot.v *= 1.3
						shot.delay = .52
					continue
				shot.owner = "player"
				shot["reflected"] = true
				shot.v = -shot.v * 1.4
				shot.damage *= 2
			else: shots.erase(shot)

func _hit_enemies(shot: Dictionary, enemies: Array, combat: CombatSystem) -> void:
	for enemy in enemies:
		if enemy.hp <= 0 or enemy.uid in shot.hit: continue
		if shot.p.distance_to(Vector2(enemy.x, enemy.y)) > float(shot.radius) + 22: continue
		if enemy.get("behavior","") == "ambush" and not enemy.get("revealed",false):
			enemy["revealed"] = true
			combat.improve(enemy,36)
			combat.break_posture(enemy)
		combat.improve(enemy, int(shot.get("precision", 6 if shot.get("reflected", false) else -3)))
		combat.damage_enemy(enemy, shot.damage, shot.damage * .75, shot.v.normalized())
		match shot.get("element", ""):
			"fire": enemy["bleed"] = 2.0
			"ice": enemy.stun = maxf(.34, enemy.stun)
			"thunder":
				var nearby = combat.nearest(enemies.filter(func(e): return e != enemy and e.uid not in shot.hit), 90, Vector2(enemy.x, enemy.y))
				if not nearby.is_empty():
					combat.damage_enemy(nearby, shot.damage * .25, shot.damage * .5, Vector2.ZERO)
					combat.effect.emit("cleave", Vector2(enemy.x, enemy.y), Vector2(enemy.x, enemy.y).direction_to(Vector2(nearby.x, nearby.y)), 1)
		combat.gain_qi(4)
		shot.hit.append(enemy.uid)
		shot.pierce -= 1
		if shot.pierce <= 0: shots.erase(shot); return
