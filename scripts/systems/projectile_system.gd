class_name ProjectileSystem
extends RefCounted

var shots: Array = []

func emit_shot(at: Vector2, direction: Vector2, damage: float, owner: String = "enemy", options: Dictionary = {}) -> Dictionary:
	var shot = {"p": at, "v": direction.normalized() * 190, "damage": damage, "owner": owner,
		"life": 4.0, "radius": 5.0, "heavy": false, "pierce": 1, "hit": [], "delay": 0.0, "area": 0.0, "homing": false}
	shot.merge(options, true)
	shots.append(shot)
	return shot

func fan(at: Vector2, direction: Vector2, damage: float, count: int, spread: float, owner: String = "enemy") -> void:
	for i in range(count): emit_shot(at, direction.rotated((i - (count - 1) / 2.0) * spread), damage, owner)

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
			shot.v = shot.v.lerp(shot.p.direction_to(target) * 190, minf(1, delta * 3))
		shot.p += shot.v * delta
		if shot.owner == "player": _hit_enemies(shot, enemies, combat)
		elif shot.p.distance_to(combat.position) < float(shot.radius) + 12:
			var result = combat.receive_hit(shot.damage, {}, shot.heavy)
			if result == "parry" and not shot.heavy:
				shot.owner = "player"
				shot.v = -shot.v * 1.4
				shot.damage *= 2
			else: shots.erase(shot)

func _hit_enemies(shot: Dictionary, enemies: Array, combat: CombatSystem) -> void:
	for enemy in enemies:
		if enemy.hp <= 0 or enemy.uid in shot.hit: continue
		if shot.p.distance_to(Vector2(enemy.x, enemy.y)) > float(shot.radius) + 22: continue
		combat.damage_enemy(enemy, shot.damage, shot.damage * .75, shot.v.normalized())
		combat.gain_qi(4)
		shot.hit.append(enemy.uid)
		shot.pierce -= 1
		if shot.pierce <= 0: shots.erase(shot); return
