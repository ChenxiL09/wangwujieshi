class_name WorldPresentation
extends Control

var font: Font
var curtain: ColorRect
var crossing = false
var title = ""
var subtitle = ""
var title_time = 0.0
var title_length = 0.0
var is_cinematic = false
var finish_time = 0.0
var gazette_left = 0.0
var gazette: Array = []
var short_motion = false
var auction: Array = []
var auction_age = 0.0
var auction_index = -1
var auction_chime = ""
var auction_submit: Callable
var auction_festival = false
var craft_time = 0.0
var craft_mode = ""
var world: PixelTown
signal sound(cue: String)
signal show_finished

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 15
	font = get_theme_default_font()
	curtain = ColorRect.new()
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.hide()
	var material = ShaderMaterial.new()
	material.shader = preload("res://scripts/ui/ink_transition.gdshader")
	curtain.material = material
	add_child(curtain)

func cross(midpoint: Callable, complete: Callable) -> void:
	if crossing: return
	if short_motion:
		midpoint.call()
		complete.call()
		return
	crossing = true
	curtain.show()
	var tween = create_tween()
	tween.tween_method(_ink, 0.0, 1.0, .20).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(midpoint)
	tween.tween_method(_ink, 1.0, 0.0, .25).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(func(): curtain.hide(); crossing = false; complete.call())

func _ink(amount: float) -> void:
	(curtain.material as ShaderMaterial).set_shader_parameter("closure", amount)

func reveal(main: String, small: String, duration: float, cinema: bool = false) -> void:
	title = main
	subtitle = small
	title_time = duration
	title_length = duration
	is_cinematic = cinema

func craft(mode: String) -> void:
	craft_mode = mode
	craft_time = 1.0 if mode == "forge" else 1.5
	sound.emit("quake" if mode == "forge" else "charge")

func bid_show(events: Array, submit: Callable, festival: bool = false) -> void:
	title_time = 0
	auction = events.duplicate(true)
	auction_age = 0
	auction_index = 0
	auction_chime = ""
	auction_submit = submit
	auction_festival = festival
	world.market_show = true
	var traffic = 1.30 if CivicSystem.edict_active(world.state,"trade") else 1.0
	if world.state.day <= int(world.state.festival.get("traffic_until",0)): traffic *= 1.20
	world.collector_count = clampi(roundi((3 + events.size()/2 + int(festival))*traffic),3,6)
	world.crowd_age = 0

func dismiss_auction() -> void:
	if auction.is_empty(): return
	auction.clear()
	world.market_show = false
	world.auction_item = {}
	auction_submit = Callable()
	show_finished.emit()

func _bid_length() -> float:
	return clampf(28.0/maxi(1,auction.size()),3.0,14.0) if not short_motion else 3.0

func decision_open() -> bool:
	return not auction.is_empty() and auction_index < auction.size() and not auction[auction_index].resolved and auction_age >= _bid_length()*.50

func offer_button(raise: bool) -> Rect2:
	var width = minf(580,size.x-90)
	return Rect2(Vector2(size.x*.5+(-width*.5 if not raise else 5),size.y-116),Vector2(width*.5-5,32))

func choose_bid(raise: bool) -> void:
	if auction_index < 0 or auction_index >= auction.size() or auction[auction_index].resolved: return
	var settled: Dictionary = auction_submit.call(auction_index,raise)
	if settled.is_empty(): return
	auction[auction_index] = settled
	auction_age = maxf(auction_age,_bid_length()*.81)
	if settled.gross > 0:
		world.celebrate()
		sound.emit("coin")
	else: sound.emit("error")

func _process(delta: float) -> void:
	title_time = maxf(0, title_time - delta)
	finish_time = maxf(0, finish_time - delta)
	craft_time = maxf(0,craft_time-delta)
	gazette_left = maxf(0, gazette_left - delta)
	if not auction.is_empty(): _advance_auction(delta)
	queue_redraw()

func _advance_auction(delta: float) -> void:
	auction_age += delta
	var beat = _bid_length()
	if auction_index >= auction.size():
		if auction_age > 1.55: dismiss_auction()
		return
	var lot: Dictionary = auction[auction_index]
	world.auction_item = lot.item
	var fraction = auction_age/beat
	if fraction >= .78 and not lot.resolved: choose_bid(false)
	if fraction >= 1.0:
		auction_index += 1
		auction_age = 0
		return
	if fraction >= .50: return
	var bid_index = mini(lot.bids.size()-1,int(fraction/.50*lot.bids.size()))
	var cue = "%d:%d"%[auction_index,bid_index]
	if cue != auction_chime:
		auction_chime = cue
		sound.emit("charge")

func _draw() -> void:
	if title_time > 0: _draw_title()
	if finish_time > 0 and not short_motion:
		var opacity = minf(.94, finish_time * 4)
		draw_rect(Rect2(0, 0, size.x, 39), Color(.02,.04,.03,opacity))
		draw_rect(Rect2(0, size.y-39, size.x, 39), Color(.02,.04,.03,opacity))
		_text(Vector2(size.x * .5, size.y - 66), "一刀切涨", 30, Color(Color("c6ffce"), opacity))
	if not auction.is_empty(): _draw_auction()
	if gazette_left > 0: _draw_gazette()
	if craft_time > 0: _draw_craft()

func _draw_craft() -> void:
	var at = Vector2(size.x*.5,size.y*.79)
	var warm = Color("f4ba69") if craft_mode == "forge" else Color("deedb8")
	var rect = Rect2(at-Vector2(149,104),Vector2(298,122))
	_plate(rect,minf(1,craft_time*5),true)
	if craft_mode == "forge":
		var handle = Vector2(28,-65+sin(craft_time*PI)*30)
		draw_line(at+Vector2(8,-18),at+handle,Color("e8c183"),7,true)
		draw_rect(Rect2(at+Vector2(-29,-18),Vector2(66,13)),Color("b49064"))
		draw_rect(Rect2(at+handle-Vector2(15,6),Vector2(29,13)),Color("c8c2a4"))
	else:
		CreatureArt.draw(self,at+Vector2(-66,-5),{"species":"farmer"},0,.94)
		draw_arc(at-Vector2(0,29),29,0,PI,24,Color("d8b478"),6,true)
		draw_line(at+Vector2(27,-26),at+Vector2(58,-39),Color("c79b6b"),5,true)
	for i in range(13 if not short_motion else 5):
		var time = (1-craft_time)*28 if craft_mode == "forge" else (1.5-craft_time)*24
		var p = at + Vector2((i-6)*4+sin(i*3.1)*time,-27-fposmod(i*11+time*i*.70,48))
		draw_line(p,p-Vector2(0,5+i%4),Color(warm,minf(1,craft_time*3)*(.21+i%4*.13)),1.8,true)
	_text(at+Vector2(0,8),"火炽 · 落锤成器" if craft_mode == "forge" else ("金露早茶 · 水沸香起" if craft_mode=="tea" else "春来饭店 · 秘膳出锅"),18,Color("fff0c6"))

func gazette_rect() -> Rect2:
	return Rect2(size.x*.5-231,size.y*.25,462,180)

func _draw_gazette() -> void:
	var rect = gazette_rect()
	var opacity = minf(1,gazette_left*3)
	_plate(rect,opacity,false)
	_text(Vector2(rect.get_center().x,rect.position.y+41),"临川商报",30,Color(UITheme.PAPER,opacity))
	draw_line(rect.position+Vector2(23,54),rect.position+Vector2(rect.size.x-23,54),Color(UITheme.COPPER,opacity),1)
	for i in range(gazette.size()):
		_text(Vector2(rect.get_center().x,rect.position.y+79+i*29),gazette[i],16,Color(UITheme.PAPER,opacity))
	_text(Vector2(rect.get_center().x,rect.end.y-14),"空格或点击翻页",12,Color(UITheme.MUTED,opacity))

func _draw_title() -> void:
	var elapsed = title_length - title_time
	var strength = minf(1, minf(elapsed * 8, title_time * 6)) if not short_motion else 1.0
	var at = Vector2(size.x / 2, size.y * (.32 if is_cinematic else .15))
	var width = minf(630 if is_cinematic else 448, size.x - 80)
	if is_cinematic:
		var bar = 35 * strength
		draw_rect(Rect2(0,0,size.x,bar),Color("0a100d"))
		draw_rect(Rect2(0,size.y-bar,size.x,bar),Color("0a100d"))
	var card = Rect2(at - Vector2(width/2,25),Vector2(width,96 if is_cinematic else 72))
	_plate(card, strength, is_cinematic)
	_text(at + Vector2(0, 21 if is_cinematic else 10), title, 39 if is_cinematic else 25, Color(Color("fff1c7") if is_cinematic else UITheme.PAPER, strength))
	_text(at + Vector2(0, 52 if is_cinematic else 33), subtitle, 16, Color(Color("ebc889") if is_cinematic else UITheme.MUTED, strength))

func _draw_auction() -> void:
	var width = minf(660,size.x-90)
	var card = Rect2((size.x-width)/2, size.y-238, width, 174)
	_plate(card,1,true)
	var x = card.get_center().x
	_text(Vector2(x,card.position.y+27),"临川奇珍拍卖会" if auction_festival else "万物行 · 藏家举牌",19,Color("f8d58a"))
	if auction_index >= auction.size():
		var total = auction.reduce(func(sum,lot): return sum+int(lot.net),0)
		_text(Vector2(x,card.position.y+91),"收市 · 实收 "+UITheme.money(total),29,Color("c5f1ae"))
		return
	var lot: Dictionary = auction[auction_index]
	var fraction = auction_age/_bid_length()
	_text(Vector2(x,card.position.y+58),lot.name,27,Color("fff1c7"))
	var bid_index = clampi(int(fraction/.50*lot.bids.size()),0,lot.bids.size()-1)
	var bid: Dictionary = lot.bids[bid_index]
	var status = "%s 出价 %s" % [bid.buyer,UITheme.money(bid.amount)]
	if lot.resolved:
		status = ("抬价成交  " if lot.haggle else "落槌成交  ")+UITheme.money(lot.gross) if lot.gross > 0 else "流拍 · 珍品留到明日"
	elif fraction < .50:
		var p = world.get_global_transform_with_canvas() * (world.market_anchor+Vector2((bid_index-1)*32,-9+(bid_index%2)*17))
		_text(p,bid.buyer+"  "+UITheme.money(bid.amount),17,Color("fff1c7"))
	_text(Vector2(x,card.position.y+96),status,24,Color("c5f1ae"))
	if decision_open():
		var accept = offer_button(false)
		var raise = offer_button(true)
		draw_rect(accept,Color("456b50"))
		draw_rect(raise,Color("765338"))
		_text(accept.get_center()+Vector2(0,6),"E  落槌照价",17,Color("fff2d6"))
		_text(raise.get_center()+Vector2(0,6),"F  抬价 15% · 可能流拍",17,Color("fff2d6"))
	else:
		_text(Vector2(x,card.position.y+145),"%d / %d  ·  空格收市"%[auction_index+1,auction.size()],15,Color("dcbd91"))

func _plate(rect: Rect2, opacity: float, dark: bool) -> void:
	draw_rect(rect.grow(3), Color(.06,.08,.06,.63*opacity))
	draw_rect(rect, Color(Color("222d25") if dark else Color("f3dfaf"), opacity))
	draw_rect(rect.grow(-3), Color(Color("bc9559") if dark else Color("a88255"), opacity), false, 1.5)
	for corner in [rect.position, Vector2(rect.end.x,rect.position.y), Vector2(rect.position.x,rect.end.y),rect.end]:
		draw_circle(corner, 3, Color(Color("dfba7a"), opacity))

func _text(at: Vector2, text: String, points: int, color: Color) -> void:
	var p = at - Vector2(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x/2,0)
	draw_string(font,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,points,color)
