extends "res://ui/record_surface.gd"
## 旧磅房。先看面前的人和能拿出的东西。交出原件、定档、公开播放另听当事人确认。
const Player=preload("res://ui/house_player.gd")
const People=preload("res://ui/record_guests.gd")
const Icons=preload("res://ui/icons.gd")
const Meal=preload("res://art/ferry_meal.png")
const Token=preload("res://raid/record_beats.gd")
const CUSTOMER:=Rect2(818,101,227,472)
const WITNESS:=Rect2(1047,113,168,467)
const LEFT:=Rect2(197,423,215,215)
const SLIP:=Rect2(1194,516,256,113)
const TRAY:=Rect2(160,459,256,163)
const PLAYER:=Rect2(1169,437,270,191)
var stage
var player:Player
var props:={}
var _snapshot:={}
var _person:="announcer"

func mount(d)->void:
	var r=d.r
	var s=d.s
	var done:bool=r.booked==r.trip
	var tonight:bool=r.route!="" and r.trip>r.settled_on
	var table:bool=r.at_scales(s)
	if d.port_focus=="witness" or (r.route=="witness" and r.trip==r.settled_on and table):
		_person="xiaoman" if table else "announcer"
	elif tonight:
		if (done and r.hosted=="bar") or d.port_focus=="bar" or d.needle.pending: _person="bar"
		elif table: _person="xiaoman"
	# 对话换人不换站位。刚签过字、交过饭或放完一面的人，等离开柜台后再散。
	if d.port_party.is_empty() or (not done and r.settled_on!=r.trip):
		d.port_party=["announcer"]
		if table:
			if tonight: d.port_party.push_front("xiaoman")
			else: d.port_party.append("xiaoman")
		if r.bar_at_scales(): d.port_party.append("bar")
	var cast:Array=d.port_party
	stage=People.Workshop.new()
	stage.stage(d,cast,_person)
	place(d)
	if "bar" in cast and (d.port_focus!="meals" or r.bar_at_scales()):
		player=Player.new()
		player.mount(self,d.sound if d.needle.pending else null,true)
	_snapshot={"trip":r.trip,"route":r.route,"who":table,"day":s.day.day,"booked":r.booked,"next":r.booked_for,
		"meals":_meals(s),"item":s.inv.items.get(r.serial,{}).duplicate(true),"serial":r.serial}
	if d.needle.pending: return
	if d._shown_record:
		_talk("这道折痕是我压的。原片留给我，我就把那天的事写下来。",[
			["keep_record","片子我先收着。"],["claim:gift","原片归你。给我一份手写的证词。"]])
	elif d.port_focus=="receipt":
		_talk("红章对得上。你肯署名，我就把这张回条交到电台。",[
			["quay_back","先别交。"],["claim:receipt","署我的名。准他们重播。"]])
	elif d.port_focus=="witness" and table:
		_talk("那天我爹没领到饭。他的名字，我能认。",[
			["quay_back","再想想吧。"],["claim:witness","小满，你愿意在这儿签个名吗？"]])
	elif d.port_focus=="bar":
		_talk("电台送了备份来。今晚放这段，食堂的桌子就得改天摆。",[
			["quay_back","再等等。"],["venue:bar","把针落下吧。"]])
	elif d.port_focus=="meals":
		var quote:Dictionary=d.port_terms
		var words:="两份饭我收下。今晚这张桌子就留给食堂。" if table else "小满走不开。她托我在这儿收两份饭，今晚摆桌。"
		if quote: words=quote.warning
		_talk(words,[["quay_back","我先拿着。"],["venue:rack","两份都给你，今晚摆桌。"]])
	elif d.notes!="" and not done:
		if r.route=="gift": _talk("片子我收好。这是我写的，拿好。",[])
		elif r.route=="receipt": _talk("红印盖好了。电台那边，我去打招呼。",[])
		elif r.route=="witness": _talk("我签。第七份饭，写我爹的名字。",[])
		elif r.route=="invite": _talk("就咱们几个。原片记得带来。",[])
		elif r.route=="contest": _talk("咱们的名字都在这儿了。单子你拿着。",[])
		elif r.route=="seal": _talk("我把带子封上，谁也不能拿去播。",[])
		else: _talk(d.notes,[])
	elif r.can_claim(s):
		_evidence(r,s,table)
	elif tonight:
		_evening(r,s,done,table)
	else:
		_talk("今儿才收了签字。过一晚，再来听信吧。" if r.route!="" else "换班的人还没回来。下趟再来吧。",[])

static func _meals(s)->Array:
	var result:=[]
	for id in s.records._meals(s,true):
		result.append(s.inv.items[id].duplicate(true))
	return result

func _offer(id:String,rect:Rect2,words:String,kind:String)->void:
	props[id]=kind
	target(id,rect,words,props.size()==1)

func _talk(words:String,options:Array,terms:="")->void:
	People._speech(desk,People.NAMES[_person],words,options,terms)
	# 初始焦点可以看物证，却不能替人签名或交货。
	if props: desk.focus_btn=buttons[props.keys()[0]]

func _evidence(r,s,table:bool)->void:
	if r.flags.has("hearing"):
		var answers:=[["claim:seal","封存吧，这段别再播了。"],["claim:contest","咱俩都签名，准电台重播。"]]
		if r.can_invite(): answers.push_front(["claim:invite","叫上小满，关起门来听一次吧。"])
		answers.push_front(["close","今天先不签。"])
		_talk("最后那句话是我问的。录音里有我的声音，我也得签名。",answers)
		return
	var words:="我那晚在这儿报幕。你说少了一份饭，有什么凭据？"
	if r.flags.has("date") or s.harbor.manifest_read or s.harbor.ledger_read:
		_offer("show_receipt",SLIP,"拿出盖红印的回条","receipt")
	elif r.custody=="bar": words="原片在酒吧。轮渡还留着那晚的值班簿吗？"
	if r.custody=="shop" and r.in_hand(s): _offer("show_record",LEFT,"给他看《空座》的纸套","disc")
	if table: _offer("ask_witness",WITNESS,"问小满那晚的事","person")
	var answers:=[["announce","少的是司机。那天你在楼道里听见了什么？"]]
	if r.flags.has("lost") and s.harbor.driver_found: answers.append(["claim:voices","我问过老梁。把他的话记上吧。"])
	if r.can_invite(): answers.append(["claim:invite","你跟小满，愿不愿去我店里听一回？"])
	_talk(words,answers)

func _evening(r,s,done:bool,table:bool)->void:
	var canteen:bool=s.market.flags.get("canteen",false)
	var bar:bool=r.route in r.BROADCAST and r.flags.has("license")
	var words:=""
	var replies:=[]
	var terms:=""
	if done:
		words=desk.notes
		if desk.has_just_given=="meals" and table: words="第七份，我给爹留着。下个船日，再做两份？算你 110 G。"
		elif words.begins_with("「") and words.ends_with("」"): words=words.trim_prefix("「").trim_suffix("」")
		if words=="": words="刚才放的是电台的备份。" if r.hosted=="bar" else "第七只饭盒也摆上了。"
		if not r.booked_for:
			if canteen or bar: replies.append(["close","下回再定吧。"])
			if canteen: replies.append(["reserve:rack","下趟我带两份饭来。"])
			if bar: replies.append(["reserve:bar","下回把场地留给酒吧吧。"])
		else:
			words="说好了，下回留给"+("酒吧。" if r.booked_for=="bar" else "食堂。")
			replies.append(["reserve:","下趟先不定了。"])
	else:
		if r.booked_for!="bar":
			if not canteen:
				words="小满想在这儿摆张桌。她在轮渡餐厅，正缺人搬箱子。"
				r.flags.canteen_call=true
			else:
				r.flags.meal_terms=true
				words="能匀两份热饭吗？我跟我爹一人一份。" if table else "小满还在轮渡。她托我收两份饭，给她爹留一份。"
				if _snapshot.meals.size()<2: terms="餐食 ×2　品质至少 60"
				if _snapshot.meals.size()==2: _offer("bring_meals",TRAY,"拿出两份餐食","meals")
		if bar and r.booked_for!="rack":
			if words=="": words="酒吧那头接好线了。电台只借咱们这一晚。"
			_offer("touch_player",PLAYER,"问酒吧老板今晚放哪一面","player")
		if r.booked_for: replies.append(["reserve:","今晚先不排了。"])
	_talk(words,replies,terms)

func current(action:String)->bool:
	var r=desk.r
	var s=desk.s
	if not _live() or not r.near(s,"depot") or _snapshot.trip!=r.trip or _snapshot.day!=s.day.day: return false
	if r.route!=_snapshot.route or r.booked!=_snapshot.booked or r.booked_for!=_snapshot.next: return false
	if _snapshot.who!=r.at_scales(s): return false
	if action in ["show_record","claim:gift"]:
		return r.serial==_snapshot.serial and r.in_hand(s) and _snapshot.item==s.inv.items.get(r.serial)
	if action in ["venue:rack","bring_meals"]:
		if not s.market.flags.get("canteen",false) or _snapshot.meals.size()!=2 or _snapshot.meals!=_meals(s): return false
		if action=="venue:rack": return desk.port_meals==_snapshot.meals and desk.port_terms==desk._meal_terms(true)
		return true
	if action in ["claim:witness","ask_witness"]: return r.can_claim(s) and _snapshot.who
	if action in ["venue:bar","touch_player"]: return r.bar_at_scales() and r.booked!=r.trip
	return true

func _find(point:Vector2)->String:
	for id in buttons:
		if buttons[id].get_rect().has_point(point): return id
	return ""

func handle(ev:InputEvent)->bool:
	if not _live(): return false
	if ev is InputEventKey or ev is InputEventJoypadButton: return keys(ev)
	if not ev is InputEventMouse or held_key: return false
	at=ev.position
	hot=_find(at)
	by_key=false
	queue_redraw()
	if ev is InputEventMouseMotion: return grabbed!="" or hot!=""
	if not ev is InputEventMouseButton: return false
	if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
		if grabbed: interrupt()
		elif desk._shown_record: desk._act("keep_record")
		elif desk.port_focus: desk._act("quay_back")
		else: desk.close()
		return true
	if ev.button_index!=MOUSE_BUTTON_LEFT: return false
	if ev.pressed:
		if not hot: return false
		if not grabbed and not ev.double_click:
			grabbed=hot
			down=at
		return true
	if not grabbed: return false
	var original:=grabbed
	grabbed=""
	if hot==original or (props[original] in ["receipt","disc","meals"] and CUSTOMER.has_point(at)):
		_activate(original)
	return true

func _draw()->void:
	if not _live(): return
	if player: player.paint(self,PLAYER,who()=="touch_player" or desk.needle.pending.has("via"))
	for id in buttons:
		var rect:Rect2=buttons[id].get_rect()
		var lit:bool=id==who()
		if grabbed==id and props[id] in ["receipt","disc","meals"]: rect.position+=at-down
		elif lit: rect.position.y-=7.
		var tint:=Color.WHITE if lit else Color("d2c9b3")
		match props[id]:
			"disc": jacket(Token.TITLE.keys().find("seat"),rect,lit,6.)
			"receipt":
				draw_texture_rect_region(Meal,Rect2(rect.position+Vector2(3,5),rect.size),Rect2(9,181,605,261),Color("020405ad"))
				draw_texture_rect_region(Meal,rect,Rect2(9,181,605,261),tint)
				draw_set_transform(rect.get_center(),-.115)
				draw_string(T.FONT,Vector2(-99,14),"VII",HORIZONTAL_ALIGNMENT_CENTER,198,30,Color("7c3024"))
				draw_set_transform(Vector2.ZERO)
			"meals":
				for i in 2:
					Icons.stock(self,"meal",Rect2(rect.position+Vector2(i*61,53-i*47),Vector2(157,105)),tint,false,0,4.)
			"player": pass
		if lit and not grabbed:
			T.pointer(self,rect.position+Vector2(-14,rect.size.y*.5),T.GOLD,6)
			if T.hints: Props.caption(self,buttons[id].accessibility_name,Vector2(clampf(rect.get_center().x,297.,1303.),375),510,T.LINE_ITEM)
