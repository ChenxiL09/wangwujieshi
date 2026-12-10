class_name CombatVFX
extends Node2D

const COLORS = {"katana":Color("79f8be"), "rising":Color("b8ffd4"), "iaido":Color("7cfad9"),
	"hammer":Color("ffcc80"), "quake":Color("ed9b51"), "quake_perfect":Color("ffbc62"), "daggers":Color("a8dafa"),
	"arrow":Color("e5c784"), "star_arrow":Color("c7d3ff"), "gun":Color("ffe58d"), "execution":Color("9dfbd2"),
	"parry":Color("ffdb85"), "cleave":Color("7af2d2"), "break":Color("ffb86e"), "hit":Color("ffe9a6"),
	"fire":Color("ff8b55"), "ice":Color("97dfff"), "thunder":Color("caaaae"), "jade":Color("91ffd5")}
const SPARKS = 192
var town: PixelTown
var sparks_pos = PackedVector2Array()
var sparks_vel = PackedVector2Array()
var sparks_life = PackedFloat32Array()
var sparks_color = PackedColorArray()
var cursor = 0
var rng = RandomNumberGenerator.new()
var strokes: Array[Dictionary] = []
var flash_layer: Node2D
var glow_layer: Node2D

func _ready() -> void:
	sparks_pos.resize(SPARKS)
	sparks_vel.resize(SPARKS)
	sparks_life.resize(SPARKS)
	sparks_color.resize(SPARKS)
	glow_layer = Node2D.new()
	var glow = CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow_layer.material = glow
	glow_layer.draw.connect(_draw_glow)
	add_child(glow_layer)
	flash_layer = Node2D.new()
	var shader = ShaderMaterial.new()
	shader.shader = preload("res://scripts/ui/hit_flash.gdshader")
	flash_layer.material = shader
	flash_layer.draw.connect(_draw_flash)
	add_child(flash_layer)

func clear() -> void:
	strokes.clear()
	sparks_life.fill(0.0)

func trigger(kind: String, at: Vector2, direction: Vector2, power: int) -> void:
	var tint: Color = COLORS.get(kind, Color("e9d397"))
	if town.combat != null and town.combat.data.get("lantern_dye",false) and kind in ["katana","iaido","rising","hammer","daggers","gun","arrow","star_arrow"]:
		tint = Color("ffc780").lerp(Color("e97851"),.42)
	var duration = .24
	var count = 0
	match kind:
		"execution", "treasure": duration = .64; count = 23
		"quake", "quake_perfect": duration = 1.5; count = 16
		"iaido", "dodge": duration = .26
		"hit", "parry", "break": duration = .29; count = 9 + power * 4
		"cleave": duration = .32; count = 14
		"katana", "hammer", "daggers", "rising": duration = .17
		"gun", "star_arrow", "arrow": duration = .19; count = 6
		"charge": duration = .24
		_: return
	strokes.append({"kind":kind, "p":at, "d":direction if direction != Vector2.ZERO else Vector2.RIGHT, "age":0.0,
		"duration":duration, "power":power, "tint":tint})
	if town.less_motion: count = mini(count, 5)
	for i in range(count):
		var heading = direction.rotated(rng.randf_range(-1.8, 1.8))
		sparks_pos[cursor] = at
		sparks_vel[cursor] = heading * rng.randf_range(35, 160) + Vector2(0, rng.randf_range(-75, -22))
		sparks_life[cursor] = rng.randf_range(.19, .47)
		sparks_color[cursor] = tint.lerp(Color.WHITE, rng.randf_range(.03, .45))
		cursor = (cursor + 1) % SPARKS

func _process(delta: float) -> void:
	for i in range(strokes.size() - 1, -1, -1):
		strokes[i].age += delta
		if strokes[i].age > strokes[i].duration: strokes.remove_at(i)
	for i in range(SPARKS):
		if sparks_life[i] <= 0: continue
		sparks_life[i] -= delta
		sparks_vel[i] += Vector2(0, 180 * delta)
		sparks_pos[i] += sparks_vel[i] * delta
	queue_redraw()
	glow_layer.queue_redraw()
	flash_layer.queue_redraw()

func _draw() -> void:
	if town.combat == null or (town.region not in HabitatPlan.REGIONS and town.region!="home"): return
	var combat = town.combat
	for shot in combat.projectiles.shots:
		var color: Color = COLORS.get(shot.get("element",""), Color("f6e6a4") if shot.owner == "player" else Color("ee735e"))
		if shot.area > 0:
			draw_circle(shot.p, shot.radius, Color(color, .18))
			draw_arc(shot.p, shot.radius * (1 - clampf(shot.delay, 0, 1)), 0, TAU, 32, color, 2, true)
		else:
			if shot.delay > 0 and not shot.get("wheel", false): continue
			var tail = shot.v.normalized() * (17 if shot.owner == "player" else 10)
			draw_line(shot.p - tail, shot.p, Color(color, .38), shot.radius + 2, true)
			draw_line(shot.p - tail * .66, shot.p, color, 2.0, true)
			draw_circle(shot.p, shot.radius * .74, color)
			draw_circle(shot.p, shot.radius * .32, Color("fff3be"))
	_draw_charge(combat)
	for e in strokes: _draw_event(e)
	for i in range(SPARKS):
		if sparks_life[i] <= 0: continue
		var alpha = minf(sparks_life[i] * 5, 1)
		draw_line(sparks_pos[i] - sparks_vel[i] * .027, sparks_pos[i], Color(sparks_color[i], alpha), 1.7, true)
	if combat.skill_time > 0:
		var p = combat.skill_center
		draw_arc(p, 61, 0, TAU, 45, Color("eedb8f80"), 2.0, true)
		for i in range(8):
			var d = Vector2.from_angle(i * TAU / 8.0 + town.elapsed * .48)
			draw_line(p + d * 32, p + d * 56, Color("efd990"), 2.0, true)

func _draw_charge(combat: CombatSystem) -> void:
	var p = town.player
	if combat.data.channeling:
		draw_arc(p, 20, -PI / 2, -PI / 2 + TAU * minf(combat.data.channel_time / .95, 1), 32, Color("87d4c3"), 3)
	if combat.charge_id == "hammer":
		for i in range(1, combat.hammer_level(combat.charge_time) + 1):
			draw_arc(p, 18 + i * 7, 0, TAU, 36, Color("ffcf78"), 1.4, true)
	elif combat.charge_id == "bow":
		var held = combat.bow_charge(combat.charge_time)
		var aim = p + combat.facing * 179
		var golden = held >= CombatSystem.BOW_TIMING.x and held <= CombatSystem.BOW_TIMING.y
		var tint = Color("fff5bd") if golden else Color("e1c47a9a")
		draw_line(p - Vector2(0, 15), aim - Vector2(0, 15), Color(tint, .58), 1.2, true)
		draw_arc(aim - Vector2(0, 15), 8 + 21 * maxf(0, 1 - held / .62), 0, TAU, 32, tint, 2, true)
	elif combat.charge_id == "katana":
		var ready = combat.charge_time >= CombatSystem.BLADE_CHARGE
		var off = p - combat.facing * 13 - Vector2(0, 19)
		draw_line(off - Vector2(8, 0), off + Vector2(8, 0), Color("f5fff1") if ready else Color("a7dcc597"), 2, true)
		if ready: draw_line(off - Vector2(0, 10), off + Vector2(0, 7), Color("e2ffeb"), 1.4, true)

func _draw_event(e: Dictionary) -> void:
	var progress: float = e.age / e.duration
	var alpha = 1 - progress
	var at: Vector2 = e.p
	var facing: Vector2 = e.d
	var tint = Color(e.tint, alpha)
	match e.kind:
		"katana", "hammer", "daggers", "rising":
			var angle = facing.angle() + (.22 if int(e.power) % 2 == 0 else -.22)
			_ribbon(self, at - Vector2(0, 13), angle, 72 if e.kind == "hammer" else 61, progress, tint)
			if e.kind == "daggers": _ribbon(self, at - Vector2(0, 24), angle - .6, 52, progress, Color("bcb1ff") * Color(1, 1, 1, alpha))
		"iaido", "cleave", "execution":
			for i in range(3):
				var d = (facing if e.kind != "execution" else Vector2(.86, -.5)).rotated((i - 1) * .33)
				var r = (116.0 if e.kind == "execution" else 90.0) * alpha
				draw_colored_polygon(PackedVector2Array([at - d * r, at + d.orthogonal() * 3, at + d * r, at - d.orthogonal() * 2]), tint)
				draw_line(at-d*r*.9, at+d*r*.9, Color(Color.WHITE, alpha), 1.5, true)
		"quake", "quake_perfect":
			for i in range(9):
				var d = facing.rotated((i - 4) * .27)
				var end = at + d * (70 + int(e.power) * 17) * minf(1, e.age * 9)
				draw_polyline(PackedVector2Array([at, at.lerp(end,.55) + d.orthogonal()*9, end]), Color("241912") * Color(1,1,1,alpha), 3, true)
				draw_line(at.lerp(end,.7),end,tint,1.3,true)
			if e.age < .24: draw_arc(at, 24 + 145 * e.age / .24, facing.angle() - 1.14, facing.angle() + 1.14, 28, tint, 2.4, true)
		"hit", "parry", "break", "charge":
			var cross = facing.rotated(.32)
			var r = (10 + int(e.power) * 4) * (1 - minf(progress * 2, 1))
			if r > 0:
				draw_colored_polygon(PackedVector2Array([at-cross*r, at+cross.orthogonal()*2, at+cross*r, at-cross.orthogonal()*2]), tint)
				draw_line(at - cross.orthogonal() * r * .66, at + cross.orthogonal() * r * .66, Color(Color.WHITE, alpha), 2, true)
			draw_set_transform(at, facing.angle(), Vector2(1.2, .76))
			draw_arc(Vector2.ZERO, 9 + 47 * progress, 0, TAU, 32, Color(tint, alpha * .65), 1.7, true)
			draw_set_transform(Vector2.ZERO)
		"gun", "star_arrow", "arrow":
			var muzzle = at + facing * 38 - Vector2(0, 12)
			draw_colored_polygon(PackedVector2Array([at-Vector2(0,12), muzzle+facing.orthogonal()*9*alpha, muzzle+facing*17, muzzle-facing.orthogonal()*9*alpha]), tint)
		"dodge":
			for i in range(3):
				var p = at - facing * i * 10
				draw_line(p + Vector2(-7, 0), p + Vector2(8, 0), Color(tint, alpha * .35), 1.5, true)
		"treasure":
			for i in range(11):
				var p = (at + Vector2.from_angle(i * TAU / 11.0) * (24 + i * 3) * sin(progress * PI * .86)).lerp(town.player, progress * progress)
				_diamond(self, p, 2 + i % 3, Color(Color("ffdd79"), alpha))

func _draw_glow() -> void:
	for e in strokes:
		var progress: float = e.age / e.duration
		var strength = (1 - progress) * .34
		if e.kind in ["katana", "daggers", "hammer", "rising"]:
			_ribbon(glow_layer, e.p - Vector2(0,13), e.d.angle(), 68, progress, Color(e.tint, strength), true)
		elif e.kind in ["execution", "parry", "hit","quake_perfect", "charge", "treasure"]:
			glow_layer.draw_circle(e.p, 11 + e.power * 4 + progress * 11, Color(e.tint, strength * .5), true, -1, true)

func _draw_flash() -> void:
	if town.wildlife == null or town.region not in HabitatPlan.REGIONS: return
	var boss: Dictionary = town.bosses.current
	if boss.get("active", false) and boss.get("flash", 0) > .025: town.draw_boss(flash_layer, boss, true)
	for enemy in town.wildlife.residents(town.region):
		if enemy.get("flash", 0) > .025: town.draw_beast(flash_layer, enemy, town.animal_scale(enemy), true)

func _ribbon(c: CanvasItem, at: Vector2, angle: float, radius: float, progress: float, color: Color, glow: bool = false) -> void:
	var border = PackedVector2Array()
	var inner = PackedVector2Array()
	var tints = PackedColorArray()
	var alpha = color.a
	for i in range(10):
		var t = i / 9.0
		var offset = Vector2.from_angle(angle + lerpf(-1.30 + progress * .9, 1.20 + progress * .2, t))
		var width = maxf(1, sin(t * PI) * (18 if glow else 12))
		border.append(at + offset * (radius + t * 11))
		inner.append(border[-1] - offset * width)
		tints.append(Color(color, alpha * lerpf(.18, .96, t)))
	for i in range(9, -1, -1):
		border.append(inner[i])
		tints.append(Color(color, alpha * .05))
	c.draw_polygon(border, tints)
	if not glow: c.draw_polyline(border.slice(3, 10), Color(Color("fffbeb"), alpha), 1.65, true)

func _diamond(c: CanvasItem, p: Vector2, r: float, color: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([p - Vector2(0,r), p + Vector2(r,0), p + Vector2(0,r), p - Vector2(r,0)]), color)
