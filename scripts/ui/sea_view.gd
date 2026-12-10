class_name SeaView
extends Node2D

const TONES = {"coast":Color("f9ab71"),"reef":Color("f698ad"),"abyss":Color("92e4af"),"star":Color("c9b4ff"),
	"saw":Color("98c9cd"),"puffer":Color("dba890"),"jelly":Color("dcb0ff"),"crab":Color("e78e62"),
	"squid":Color("8f8dc8"),"lure":Color("b2d4a8"),"barrel":Color("c99569"),"tentacle":Color("e789b8"),"pirate":Color("e97555")}
var town: PixelTown
var rings: Array[Dictionary] = []
var fog: ColorRect

func _ready() -> void:
	fog = ColorRect.new()
	fog.size = SeaPlan.SIZE
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material = ShaderMaterial.new()
	material.shader = preload("res://scripts/ui/sea_fog.gdshader")
	fog.material = material
	add_child(fog)
	fog.hide()

func effect(cue: String, p: Vector2) -> void:
	if rings.size() >= 32: rings.pop_front()
	rings.append({"t":.62 if cue != "cannon" else .36,"p":p,"cue":cue})

func _process(delta: float) -> void:
	visible = town.region == "sea" and town.sea != null
	if not visible or town.sea == null: return
	for i in range(rings.size()-1,-1,-1):
		rings[i].t -= delta
		if rings[i].t <= 0: rings.remove_at(i)
	var sea = town.sea
	fog.visible = sea.route == "abyss" or sea.ink_time > 0
	if fog.visible:
		var material = fog.material as ShaderMaterial
		material.set_shader_parameter("boat",town.player/SeaPlan.SIZE)
		material.set_shader_parameter("heading",sea.heading)
		material.set_shader_parameter("light",.78 if sea.sonar_time > 0 else .44)
		material.set_shader_parameter("ink",minf(sea.ink_time,.42))
	queue_redraw()

func _draw() -> void:
	if not visible: return
	var sea = town.sea
	var p = town.player
	if town.moving or sea.drift_left > 0:
		var behind = sea.velocity.normalized()
		var width = 1.9 if sea.drift_left > 0 else 1.0
		for i in range(5):
			var origin = p - behind * (15 + i*13)
			var sweep = behind.angle() + PI
			draw_arc(origin,(12+i*4)*width,sweep-.95,sweep+.95,24,Color(.79,.99,.94,.55-i*.082),2.1,true)
	var axis = sea.heading.orthogonal()
	if sea.cannon_cooldown <= 0 and town.enabled:
		for side in [-1,1]:
			var aim = axis*side
			draw_arc(p,48,aim.angle()-.51,aim.angle()+.51,20,Color("f0ddb86a"),1.3,true)
	if sea.harpoon_charge >= 0:
		draw_line(p,p+sea.heading*(95+minf(sea.harpoon_charge,.6)*160),Color("b8f4e7bb"),1.5,true)
	if sea.sonar_time > 0:
		var t = clampf(1-sea.sonar_time/2.35,0,1)
		for i in range(2):
			var radius = maxf(5,t*635-i*52)
			draw_arc(sea.sonar_center,radius,0,TAU,96,Color(.49,.95,.89,(1-t)*(.71-i*.2)),2.0,true)
	if sea.route == "abyss" and sea.data.king:
		var light: Vector2 = SeaPlan.ritual_points("abyss")[0]
		var ray = Vector2.from_angle(sea.clock*.57)
		draw_colored_polygon(PackedVector2Array([light,light+ray.rotated(-.33)*760,light+ray.rotated(.33)*760]),Color("a4f1ba32"))
	for enemy in sea.data.enemies:
		if enemy.hp > 0: _enemy(enemy,sea)
	for shot in sea.projectiles.shots:
		var tint = Color("faf0c4") if shot.owner == "player" else Color("ff8259")
		if shot.area > 0:
			draw_circle(shot.p,shot.radius,Color(tint,.18))
			draw_arc(shot.p,shot.radius*(1-clampf(shot.delay/.55,0,1)),0,TAU,30,tint,2,true)
		else:
			draw_line(shot.p-shot.v.normalized()*22,shot.p,Color(tint,.64),3,true)
			draw_circle(shot.p,shot.radius*.54,tint)
	if town.voyage.data.escort:
		var crew = p-sea.heading*75
		draw_line(p,crew,Color("c5d397"),1.5,true)
		CreatureArt.boat(self,crew,1,sea.heading,town.elapsed,.72)
	CreatureArt.boat(self,p,town.voyage.level(),sea.heading,0 if town.less_motion else town.elapsed,1.1)
	var pet = town.combat.life.home.companion()
	if not pet.is_empty():
		CreatureArt.draw(self,p+sea.heading*21-Vector2(0,12),pet,town.elapsed,.38,sea.heading.x>0)
	for ring in rings: _splash(ring)

func _enemy(enemy: Dictionary, sea: SeaCombatSystem) -> void:
	var p = Vector2(enemy.x,enemy.y)
	var face = Vector2.from_angle(enemy.face)
	var kind: String = enemy.kind
	var tint: Color = TONES.get(kind,Color("f49f75"))
	var radius = 56.0 if enemy.get("boss",false) else 23.0
	if kind == "crab" and sea.sonar_time <= 0 and enemy.hp == enemy.max_hp and p.distance_to(town.player) > 95:
		draw_circle(p,21.0,Color("667f71"))
		return
	if enemy.flash > 0: tint = tint.lightened(.73)
	if kind == "abyss" and sea.sonar_time <= 0 and not sea.bosses.beam_lit(p,sea.clock): tint.a = .34
	draw_arc(p, radius*1.35,face.angle()-2.1,face.angle()+2.1,32,Color(tint,.55*tint.a),2,true)
	if kind in ["pirate","coast","abyss"]:
		CreatureArt.boat(self,p,3 if enemy.get("boss",false) else 1,face,town.elapsed,1.8 if enemy.get("boss",false) else 1.0)
		draw_colored_polygon(PackedVector2Array([p+Vector2(-4,-35),p+Vector2(-4,-60),p+Vector2(22,-51)]),tint)
	elif kind == "barrel":
		draw_circle(p,13,tint)
		draw_line(p-Vector2(8,0),p+Vector2(8,0),Color("533725"),4,true)
	else:
		draw_set_transform(p,face.angle(),Vector2(1.0,.76))
		for i in [-1,1]:
			draw_colored_polygon(PackedVector2Array([Vector2(-radius*.3,-i*radius*.3),Vector2(-radius*.87,i*radius),Vector2(radius*.33,i*radius*.51)]),tint.darkened(.36))
		draw_colored_polygon(PackedVector2Array([Vector2(-radius*1.3,0),Vector2(-radius*.54,-radius*.50),Vector2(radius*.28,-radius*.68),Vector2(radius,0),
			Vector2(radius*.28,radius*.68),Vector2(-radius*.54,radius*.50)]),tint.darkened(.23))
		draw_line(Vector2(-radius*.8,0),Vector2(radius*.83,0),tint,4,true)
		draw_circle(Vector2(radius*.44,-radius*.22),3.2,Color("ffefb8"))
		draw_circle(Vector2(radius*.44,radius*.22),3.2,Color("ffefb8"))
		if kind == "star" and enemy.phase == 2 and enemy.timer < .65:
			for i in range(int(enemy.get("cores",3))):
				draw_circle(Vector2((i-1)*19,0),7,Color("fff0cc"))
		draw_set_transform(Vector2.ZERO)
	if enemy.tether > 0 and enemy.id == sea.rope_target:
		draw_line(town.player,p,Color("9bc8bd"),2,true)
		draw_line(town.player+Vector2(0,2),p+Vector2(0,2),Color("3e635d"),1,true)

func _splash(event: Dictionary) -> void:
	var p: Vector2 = event.p
	var fraction = clampf(event.t/.62,0,1)
	var tint = Color(1,.80,.53,fraction) if event.cue == "cannon" else Color(.79,.98,.96,fraction)
	draw_arc(p,7+(1-fraction)*36,0,TAU,28,tint,1.8,true)
	for i in range(7):
		var v = Vector2.from_angle(i * TAU / 7.0)
		var q = p+v*(6+(1-fraction)*30)
		draw_line(q,q+v*8-Vector2(0,10*fraction),tint,2,true)
