extends Control
## 买家面前的栈板。拿起、放回和端详只动摆设，收钱才交割原件。
const Coast=preload("res://shop/coastal.gd")
const Study=preload("res://ui/charcoal.gd")
const Goods=preload("res://ui/till_goods.gd")
const Landed=preload("res://shop/landed_goods.gd")
const Keys=preload("res://ui/keymap.gd")
const T=preload("res://ui/theme.gd")
const Band=preload("res://ui/dialogue_band.gd")
const Read=preload("res://ui/reading.gd")
const Props=preload("res://ui/counter_props.gd")
const PLATTER=preload("res://art/quay_table.png")
const PROPS=preload("res://art/quay_goods.png")
const CUTS:={"board":Rect2(0,144,1536,273),"cash":Rect2(0,525,523,429),"mail":Rect2(525,511,508,447),"fair":Rect2(1041,539,493,423)}
const PER_PAGE:=6
const CASH:=Rect2(435,496,276,178)
const SHOW:=Rect2(981,425,453,256)
const TASK:=Rect2(711,485,204,175)
const SPARE:=Rect2(48,477,894,192)
var quay
var s
var c
var buyer:=""
var job:=false
var items:Array=[]
var gifts:Array=[]
var quote:={}
var held:=""
var index:=0
var point:=Vector2.INF
var _press:=""
var _look:=preload("res://ui/dialogue_look.gd").new()
var _start:=Vector2.ZERO
var _carry:={}
var _stage:=""
var _tip:=""
var _declined:=false
var _talk:=""
var talking:=0.
var _take:=0.
var _sold:={}
var _value:=0
var _lag:=0.
var _deal:=""
var _hover:=""
var _warning:=""
var _tab:=0
var _keyboard:=false
var _reach:=0.
var _ready_price:=0.

func reach(actor:int)->float:
	if not visible: return 0.
	var hand:=_reach if not actor else _ready_price*.51
	if _take>0.: hand=maxf(hand,1.-absf(2.*_take-1.))
	return hand

static func stall(canvas:CanvasItem,hot:bool,amount:float)->void:
	canvas.draw_texture_rect_region(PLATTER,Rect2(1364.,548.,161.,128.),Rect2(877,21,635,504),Color(Color("ffedcc") if hot else Color("c5b7a5"),amount))
	canvas.draw_texture_rect_region(PLATTER,Rect2(1399.,530.,95.,33.),Rect2(22,184,838,298),Color(Color("ffdfab") if hot else Color("dcc4a1"),amount))


func setup(owner_scene)->void:
	quay=owner_scene
	s=quay.s
	c=s.coast
	buyer=Coast.PORTS[quay.port].buyer
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_IGNORE
	hide()

func begin(work:bool)->void:
	if not quay.active(): return
	job=work
	if job:
		if c.service(s)=="": return
	elif not c.by_customer(s): return
	index=0
	_keyboard=false
	_tab=0
	_lag=.38 if job else 0.
	_take=0.
	_sold={}
	modulate.a=1. if quay.host.quiet_motion else 0.
	show()
	_refresh()

func _refresh()->void:
	_reset()
	items=[]
	gifts=[]
	_declined=false
	_warning=""
	_deal=""
	_stage="talk"
	index=0
	_tab=0
	if job:
		_deal=c.service(s)
		if _deal=="":
			_leave()
			return
		_stage="job"
		_say("帮我捎信吧。每趟送到两家，多给 180 G。接了邮路，就顾不上剧团了。" if _deal=="mail" else "替剧团送片吧。整船品相都够八十，每件多给 135 G。邮路就得推了。")
	elif c.can_trade(s):
		for unit in s.inv.list_at("bag"):
			if unit.get("home","")=="" and unit.id!=c.voyage.get("gift",{}).get("uid","") and unit.kind not in s.inv.PROTECTED and "剧情" not in s.inv.info(unit.kind).tags: items.append(unit.id)
		_stage="browse" if items else "talk"
		var kind:=Coast.preferred(s,quay.port,s.day.day)
		var next:String=s.inv.info(kind).name
		var line:String={
			"L":"守夜用的东西我都瞧瞧。%s正缺，我多给些。",
			"R":"邮船明早走。路上用得着的我都收，%s价好。",
			"T":"给戏班子添点摆设。你要有%s，我多出点。"}[quay.port]
		_say(line%next if items else "空手来的？下趟要是有%s，捎一件来。"%next)
	else:
		gifts=c.gifts(s)
		if gifts:
			_stage="gifts"
			_say("这两样，挑一件带走吧。" if gifts.size()>1 else "这份%s，捎回去吧。"%s.inv.info(gifts[0]).name)
		elif quay.port in c.visited() or c.last_day==s.day.day and not c.voyage:
			_say("今天的货收够了。喝口茶再走？")
		else: _say("今天靠港的份额用完了。下回见。")
	_point_focus()

func _say(line:String)->void:
	_talk=line
	talking=clampf(line.length()*.087,.6,4.)
	queue_redraw()

func see_landing(ev:InputEvent)->bool:
	if not _look.active() and (_stage not in ["talk","browse"] or held!="" or _press!="" or quote or _warning!=""): return false
	return _look.handle(self,ev,[],false,true)

func _reset()->void:
	_look.finish(self)
	held=""
	_press=""
	_carry={}
	quote={}
	_warning=""
	_hover=""
	point=Vector2.INF

func interrupt()->void:
	if not visible: return
	if _stage in ["browse","offer","job"]: _refresh()
	else: _reset()

func _leave()->void:
	_reset()
	hide()
	quay.cursor=Vector2.INF
	quay._last_focus=""

func back()->void:
	if not visible: return
	if held!="" or quote or _press!="":
		_refresh()
		return
	_leave()

func _live()->bool:
	return visible and quay.active() and (c.by_customer(s) or job and absf(c.foot-Coast.WORK)<=Coast.REACH)

func _point_focus()->void:
	if not point.is_finite():
		_hover=_selected() if _keyboard and _stage!="talk" else ""
	else: _hover=_hit(point)
	_tip=_name(_hover)
	queue_redraw()

func _selected()->String:
	match _stage:
		"browse": return items[index] if index<items.size() else ""
		"offer": return "cash"
		"gifts": return gifts[index] if index<gifts.size() else ""
		"job": return _deal
	return ""

func _label(item:Dictionary)->String:
	return Landed.title(item,s.inv.info(item.kind).name) if item else ""

func _name(key:String)->String:
	if key=="": return ""
	if key=="cash": return "收钱交货"
	if key in Coast.ENDINGS: return "接下"+Coast.ENDINGS[key]
	if key in gifts: return "收下"+s.inv.info(key).name
	if key=="return": return "拿回"+_label(quote.item)
	if key=="place": return "递给"+buyer
	if key in s.inv.items:
		var item:Dictionary=s.inv.items[key]
		return _label(item)+"　品相 %d"%item.q
	return ""

func description()->String:
	var parts:=PackedStringArray([buyer,_talk])
	if _warning!="": parts.append(_warning)
	if quote: parts.append("到手 "+T.money(quote.net))
	if _selected()!="": parts.append(_name(_selected()))
	if _stage=="browse": parts.append("左右选货，递到对方面前议价。")
	if _stage=="offer": parts.append("拿钱成交，退回取回原货。")
	return " ".join(parts)

func _range()->Array:
	if _stage=="browse": return items.slice(_tab*PER_PAGE,(_tab+1)*PER_PAGE)
	if _stage=="gifts": return gifts
	return []

func _offset()->float:
	var lines:=Read.speech(_talk,T.px(T.SPEECH))
	var warnings:=Read.rows(_warning,Band.WIDTH,T.px(T.BODY))
	return minf(0.,Band.top(maxi(2,lines.size()+warnings.size()))-718.)

func box(key:String)->Rect2:
	var shift:=Vector2(0,_offset())
	match key:
		"cash": return Rect2(CASH.position+shift,CASH.size)
		"return": return Rect2(Vector2(1056,454)+shift,Vector2(304,185))
		"place": return Rect2(SHOW.position+shift,SHOW.size)
		"mail","fair": return Rect2(TASK.position+shift,TASK.size)
	var page:=_range()
	var j:=page.find(key)
	if j<0: return Rect2()
	if _stage=="gifts": return Rect2(800.-gifts.size()*125.+j*250.+31.,486.+shift.y,188.,167.)
	var pitch:=minf(182.,890./page.size())
	return Rect2(465.-pitch*page.size()*.5+j*pitch+32.,499.+shift.y,pitch-8.,145.)

func _hit(pt:Vector2)->String:
	if not get_viewport_rect().has_point(pt): return ""
	if held!="":
		return "place" if box("place").has_point(pt) or Rect2(762,215,524,343).has_point(pt) else ""
	if _stage=="offer":
		if box("cash").has_point(pt): return "cash"
		if box("return").has_point(pt): return "return"
	if _stage=="job" and box(_deal).has_point(pt): return _deal
	for key in _range():
		if box(key).has_point(pt): return key
	return ""

func _take_up(uid:String)->void:
	if uid not in items: return
	var unit:Dictionary=s.inv.items.get(uid,{})
	if unit.get("loc")!="bag":
		_refresh()
		return
	index=items.find(uid)
	_carry=unit.duplicate(true)
	if _declined:
		_declined=false
		_say("再让我瞧瞧。")
	held=uid
	_tip=_name(uid)
	_cue("paper")

func _hand(uid:String)->void:
	if uid=="" or held!=uid or not _live(): return
	var original:=_carry
	_reset()
	if s.inv.items.get(uid,{})!=original:
		_refresh()
		_say("拿错了。把货再给我瞧一眼。")
		return
	quote=c.offer(s,uid)
	if not quote:
		_declined=true
		var line:String={"L":"我得守灯，用不着这个。灯泡、电池倒是常缺。","R":"这件用不上。带了粮食、药或雨衣吗？","T":"这件用不上。剧团倒是缺钟表和摆件。"}[quay.port]
		if original.kind in Coast.PORTS[quay.port].needs: line="这件我收不了。还有别的吗？"
		if original.has("device") and not Coast.Device.state(original.device).runs: line="试过了吗？这台开不起来。"
		_say(line)
	else:
		_stage="offer"
		_warning=quote.row.get("warning","")
		var words:="%s，%s。"%[_label(quote.item),T.money(quote.gross)]
		if quote.fare: words+="扣 %s 泊位费。"%T.money(quote.fare)
		_say(words)
		_lag=.26 if not quay.host.quiet_motion else 0.
	_point_focus()

func _accept(key:String)->void:
	if not _live() or _lag>0.: return
	if _stage=="offer" and key=="return":
		_refresh()
		return
	_keyboard=false
	var issue:=""
	if _stage=="offer" and key=="cash" and quote:
		var offered:=quote
		issue=c.sell(s,offered)
		if issue=="":
			_sold=offered.item
			_value=offered.net
			_take=1. if not quay.host.quiet_motion else 0.
			_cue("coin")
			_refresh()
			if _stage!="gifts": _say("收好钱。下回见。")
	elif _stage=="gifts" and key in gifts:
		issue=c.take_gift(s,key)
		if issue=="":
			_cue("paper")
			_refresh()
			_say("收好了。路上当心。")
	elif _stage=="job" and key==_deal:
		issue=c.charter(s,key)
		if issue=="":
			_cue("paper")
			_stage="talk"
			_say("往后这条邮路就托你了。" if key=="mail" else "往后演出用的东西就托你了。")
	else: return
	if issue!="":
		_refresh()
		_say(issue)
		return
	_lag=.4 if not quay.host.quiet_motion else .08
	quay.host.command.emit("quay/changed")

func _cue(what:String)->void:
	if quay.host.sound: quay.host.sound.cue(what)

func key(code:int)->void:
	if not _live(): return
	_keyboard=true
	point=Vector2.INF
	if code in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
		var n:=items.size() if _stage=="browse" else gifts.size()
		if n>0 and not quote:
			var delta:=1 if code in [KEY_RIGHT,KEY_D] else -1
			held=""
			_press=""
			_carry={}
			index=posmod(index+delta,n)
			_tab=floori(float(index)/PER_PAGE)
	elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E] and _lag<=0.:
		if _stage=="talk": _leave()
		elif _stage=="browse":
			if held=="": _take_up(_selected())
			_hand(held)
		else: _accept(_selected())
	_point_focus()

func pointer(ev:InputEventMouse)->void:
	if not _live(): return
	_keyboard=false
	point=ev.position
	var focus:=_hit(point)
	if ev is InputEventMouseButton:
		if ev.button_index==MOUSE_BUTTON_RIGHT:
			if ev.pressed: back()
			return
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if ev.pressed and _stage=="browse" and items.size()>PER_PAGE and held=="" and SPARE.has_point(point):
				var turn:=1 if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
				_tab=clampi(_tab+turn,0,floori(float(items.size()-1)/PER_PAGE))
				index=_tab*PER_PAGE
				_press=""
			_point_focus()
			return
		if ev.button_index!=MOUSE_BUTTON_LEFT or _lag>0.: return
		if ev.pressed:
			_start=point
			if held!="" and _press=="":
				_press="place" if focus=="place" else "drop"
			elif focus in items and _stage=="browse":
				_press=focus
				_take_up(focus)
			else: _press=focus if focus!="" else "void"
		else:
			var prior:=_press
			_press=""
			var inside:=get_viewport_rect().has_point(point)
			var tap:=point.distance_to(_start)<14.
			if not inside:
				_reset()
				_refresh()
			elif held!="" and prior!="":
				if focus=="place" and prior!="drop":
					_hand(held)
					return
				elif not tap or prior!=held:
					held=""
					_carry={}
			elif prior=="void" and focus=="" and tap:
				if quote: _refresh()
				elif _stage=="talk" or point.y<424.: _leave()
				return
			elif prior!="" and focus==prior and tap: _accept(prior)
	if not visible: return
	_point_focus()

func cursor_shape()->int:
	if held!="" or _press!="" and _press!="void": return CURSOR_DRAG
	return CURSOR_POINTING_HAND if _hover!="" else CURSOR_ARROW

func advance(dt:float)->void:
	_reach=lerpf(_reach,1. if held!="" else 0.,1.-exp(-dt*10.))
	_ready_price=lerpf(_ready_price,.76 if quote else 0.,1.-exp(-dt*7.))
	talking=maxf(0.,talking-dt)
	_take=maxf(0.,_take-dt*1.73)
	_lag=maxf(0.,_lag-dt)
	if not _live(): _leave()
	elif _stage=="offer" and (not quote or c.offer(s,quote.item.id)!=quote):
		_refresh()
		_say("货变了。让我重新看一眼。")
	elif _stage=="browse" and items.any(func(uid):return s.inv.items.get(uid,{}).get("loc")!="bag"):
		_refresh()
	elif not quay.host.quiet_motion: queue_redraw()

static func prop(canvas:CanvasItem,kind:String,area:Rect2,hot:=false)->void:
	var cut:Rect2=CUTS[kind]
	var ratio:=minf(area.size.x/cut.size.x,area.size.y/cut.size.y)
	var scale_px:=cut.size*ratio
	var top:=area.get_center()-scale_px*.5
	var drop:=4. if hot else 0.
	canvas.draw_texture_rect_region(PROPS,Rect2(top+Vector2(5.,6.),scale_px),cut,Color("090909aa"))
	var tint:=Color(1.14,1.1,1.02) if hot else Color("efe9d9")
	canvas.draw_texture_rect_region(PROPS,Rect2(top-Vector2(0,drop),scale_px),cut,tint)

func _item(piece:Dictionary,rect:Rect2,hot:bool)->void:
	if not piece: return
	var kind:=Study.study(piece)
	var span:=Goods.size_for(kind)
	var z:=minf(rect.size.x/span.x,rect.size.y/span.y)
	span*=z*.81
	var base:=rect.get_center()+Vector2(0,rect.size.y*.28)
	var area:=Rect2(base-Vector2(span.x*.5,span.y),span)
	Props.shadow(self,base,span.x*.88)
	if hot:
		draw_texture_rect(quay.shadow,rect.grow(27.),false,Color("e8c28745"))
		area.position.y-=7.
	Goods.draw(self,kind,area)

func _money(at:Rect2,amount:int,hot:bool)->void:
	prop(self,"cash",at.grow(-9.),hot)
	var tag:=Vector2(at.get_center().x,at.end.y-10.)
	T.shade(self,Rect2(tag-Vector2(142,42),Vector2(284,70)),Vector2(.5,.5),.96)
	T.text(self,T.money(amount),tag.x-119.,tag.y,T.px(T.ITEM),T.GOLD,238.,HORIZONTAL_ALIGNMENT_CENTER)

func _dialogue()->void:
	var size_px:=T.px(T.SPEECH)
	var lines:=Read.speech(_talk,size_px)
	var warn:=Read.rows(_warning,Band.WIDTH,T.px(T.BODY))
	var y:=Band.top(maxi(2,lines.size()+warn.size()))
	Band.paint(self,y,quay.host.deep_ink)
	var at:=Vector2(Band.LEFT,y+size_px+1)
	draw_string(T.story(),Vector2(30,at.y),buyer,HORIZONTAL_ALIGNMENT_RIGHT,200,T.px(T.TAB),T.GOLD)
	for line in lines:
		draw_string(T.story(),at,line,HORIZONTAL_ALIGNMENT_LEFT,Band.WIDTH,size_px,T.PAPER)
		at.y+=Band.line()
	for line in warn:
		draw_string(T.FONT,at,line,HORIZONTAL_ALIGNMENT_LEFT,Band.WIDTH,T.px(T.BODY),T.RUST)
		at.y+=Band.line()

func _draw()->void:
	if not visible or not quay or _look.active(): return
	var shade:=_offset()
	if _stage!="talk" or _take:
		draw_texture_rect_region(PROPS,Rect2(-56,467+shade,1712,270),CUTS.board)
		if _stage in ["browse","offer"]:
			draw_texture_rect_region(PLATTER,Rect2(42,495+shade,900,179),Rect2(15,562,1506,408),Color("dfdddd"))
			var bright:bool=held!="" or _hover=="place"
			draw_texture_rect_region(PLATTER,Rect2(1016.,534.+shade,382.,134.),Rect2(22,184,838,298),Color("fff3d4") if bright else Color("dacab7"))
		if _stage=="browse":
			for uid in _range():
				if uid==held: continue
				_item(s.inv.items.get(uid,{}),box(uid),_hover==uid)
			if items.size()>PER_PAGE:
				for i in ceili(float(items.size())/PER_PAGE):
					draw_line(Vector2(445+34*i,666+shade),Vector2(464+34*i,664+shade),Color("f1e5c6") if i==_tab else Color("9c8b69"),3.,true)
			if held!="":
				draw_texture_rect(quay.shadow,box("place"),false,Color("ffca7856") if _hover=="place" else Color("ffca7832"))
		elif _stage=="offer" and quote:
			_item(quote.item,box("return"),_hover=="return")
			_money(box("cash"),quote.net,_hover=="cash")
		elif _stage=="gifts":
			for k in gifts:
				_item({"kind":k},box(k),_hover==k)
		elif _stage=="job": prop(self,_deal,box(_deal),_hover==_deal)
	if _take>0.:
		var t:=smoothstep(.0,1.,_take)
		_item(_sold,Rect2(Vector2(946.,377.).lerp(Vector2(1057.,455.),t),Vector2(277.,172.)*t),false)
		_money(Rect2(Vector2(218.,744.).lerp(CASH.position,t),CASH.size),_value,false)
	_dialogue()
	if held!="" and point.is_finite():
		_item(_carry,Rect2(point-Vector2(96,120),Vector2(192,172)),true)
	if _tip!="" and (held=="" or _hover=="place"):
		var r:=box(_hover)
		if r.has_area() and not (_stage=="offer" and not quay.host.show_keys and not point.is_finite()):
			var label:=Keys.hint(KEY_E,_tip,quay.host.show_keys and not point.is_finite())
			var x:=clampf(r.get_center().x,174.,1425.)
			var w:=clampf(T.FONT.get_string_size(label,0,-1,T.px(T.TAB)).x+53.,124.,347.)
			Props.caption(self,label,Vector2(x,r.position.y-48.),w,T.TAB)
