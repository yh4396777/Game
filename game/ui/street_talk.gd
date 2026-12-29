extends RefCounted
## 街头交谈保留两人的站位。画像与当前发言在同侧，只有听完的内容才出现在上一句。
const Contacts=preload("res://shop/street_contacts.gd")
const Faces=preload("res://world/cast_faces.gd")
const T=preload("res://ui/theme.gd")
const Reading=preload("res://ui/reading.gd")
const Charcoal=preload("res://ui/charcoal.gd")
const Portrait=preload("res://ui/street_portrait.gdshader")
const FirstDay=preload("res://art/portraits.png")
const LINE:=Color("e6e4db")
const LOW:=Color("b9c2c4")
const ASK:="你认识老板娘？她叫什么？"
const Stock=preload("res://shop/supplies.gd")

static func render(p,arg:String) -> void:
	var s=p.s
	var key:=arg.get_slice(":",0)
	var contact:Dictionary=s.local_trade.BONDS[key]
	var first:bool=not Contacts.knows_address(s,key)
	var replies:=[["street_accept","地址写这儿吧。" if first else "我记着呢。"],["back","我先走了。"]]
	if key=="R" and s.water_book.can_meet(s):
		if ":" in arg:
			_post(p,contact,arg)
			return
		if not s.water_book.sent_on: replies.insert(1,["post/ask","周婶跟石师傅，见着了吗？"])
		else: replies.insert(1,["post/recall","上回那趟跑得怎样？"])
	_show(p,contact.partner,Contacts.Cast.name_for(contact.partner),contact.name,Contacts.line(s,key),replies)

static func _post(p,contact:Dictionary,arg:String)->void:
	var s=p.s
	var w=s.water_book
	var mode:=arg.get_slice(":",1)
	var body:=""
	var replies:=[["back","回头再说。"]]
	if w.sent_on:
		replies=[["back","路上当心。"]]
		if w.sent_on<s.day.day: body=w.outcome() if w.recipient!="keep" else "他俩倒是碰见了。周婶喊老石替她看壶，老石说先让他蹲会儿，腿直打颤。"
		elif w.recipient=="keep": body="成，我空着车架走。有人问起，就说咱这趟没捎上。"
		else: body="捆好了。半升，一瓶，给%s。我在车把上划个记号，别送岔了。"%w.RECIPIENTS[w.recipient]
	elif mode=="ask":
		body="周婶替六家排队，今儿轮到她。老石离岗打水就扣工钱。阿莫斯说你接了你妈的铺子，我就来问问。车架只剩一个瓶套，肯白捎一瓶吗？"
		replies=[["post/pick","你先看看我包里的水。"],["post/keep","这一趟，我恐怕帮不上。"],["back","我还得想想。"]]
	elif mode=="keep":
		body="那我就走了。两家都得自己去旧街提水。车开了，这一趟就赶不上了。"
		replies=[["post/ask","等等，先别走。"],["post/send_keep","不捎了。你走吧。"]]
	else:
		var items:Array=w.bottles(s)
		var i:=clampi(arg.get_slice(":",2).to_int(),0,maxi(0,items.size()-1))
		if items.is_empty():
			body="邮袋里还有信，只捎原封半升的瓶装水，得验过能喝。留给自己或答应别人的别动。包里没合适的，下回再说。"
			replies=[["back","我回去找找。"],["post/keep","这一趟就别捎了。"]]
		elif mode=="pick":
			var item:Dictionary=items[i]
			body="半升，原封，验过了。%s来的这瓶，送给谁？"%item.origin
			replies=[["post/house:"+str(i),"周婶。人家排到了。"],["post/bunk:"+str(i),"石师傅。别叫他丢工钱。"],["back","我再想想。"]]
			if items.size()>1: replies.insert(2,["post/pick:"+str((i+1)%items.size()),"换一瓶看看。　%d / %d"%[i+1,items.size()]])
		elif mode in ["house","bunk"]:
			var warning:="你手头能放心喝的水就这一瓶了。" if w.last_water(s) else ""
			body=warning+"这一瓶连瓶送出，不收钱，捎走就拿不回了。"+("老石得自己离岗去排队。" if mode=="house" else "周婶排到的这趟就落空了。")
			replies=[["post/ask","慢点，先别捆。"],["post/send_"+mode,"送给%s，半升，白送。"%w.RECIPIENTS[mode]]]
			p.set_meta("post_offer",{"item":items[i].duplicate(true),"last":w.last_water(s),"who":mode,"day":s.day.day})
	_show(p,contact.partner,Contacts.Cast.name_for(contact.partner),contact.name,body,replies)

static func post_action(g,param:String)->void:
	var p=g.panel
	var s=g.s
	var w=s.water_book
	if g.paused or g.focus_lost or not p.visible or p.page!="street_talk" or p.arg.get_slice(":",0)!="R": return
	if not w.can_meet(s) or g.world.nearby()!="street_contact_R": return
	if not preload("res://ui/business_access.gd").offered(p,"post/"+param): return
	if param=="ask":
		if not w.meet(s): return
		g.show_page("street_talk","R:ask")
		g.checkpoint()
		return
	if param.begins_with("send_"):
		var who:=param.trim_prefix("send_")
		if p.arg.get_slice(":",1)!=who: return
		var offer:Dictionary={} if who=="keep" else p.get_meta("post_offer",{})
		if who!="keep" and (offer.get("who")!=who or offer.get("day")!=s.day.day): return
		if not w.deliver(s,who,offer.get("item",{}),offer.get("last",false)):
			g.show_page("street_talk","R:pick")
			g.toast("手里的水变了，再挑一瓶。")
			return
		g._sync()
		g.show_page("street_talk","R:receipt")
		g.checkpoint()
		return
	g.show_page("street_talk","R:"+param)

static func stall(p,part:String) -> void:
	if part=="notice":
		var memory:="你要她留名，她跑得比谁都快。她进店买罐头，谁会问她姓什么？\n你肯留自己的名，我就把纸挂摊前。来往的人可都看得见。"
		_show(p,"vendor","邻店老板","旧街水摊",memory,[
			["stall_price","先别挂。"],
			["stall_name","签上维克·雷恩。回去开店。"],
			["back","我再想想。"]
		],"老雷　我留个名，她好找我。")
		var sheet:=Control.new()
		sheet.mouse_filter=Control.MOUSE_FILTER_IGNORE
		p.card.add_child(sheet)
		sheet.draw.connect(preload("res://ui/water_papers.gd").witness.bind(sheet,p.get_meta("speaker_left",false)))
		sheet.accessibility_name="槐树街九号，等人来取货。落款还空着。"
		return
	var replies:=[["stall_ask",ASK],["back","我就看看。"]]
	if part!="price":
		p.set_meta("waiting_ship",true)
		var question:="五七三，零九一四。原先接电话的那家铺子，还开吗？\n我来取黄桃罐头。得带拉环的，跟她说好了。"
		_show(p,"family","女船工","西岸口音",question,replies,"邻店老板　水，半升一瓶，%d G。"%p.s.inv.info("water").price)
		return
	if p.get_meta("waiting_ship",false):
		p.remove_meta("waiting_ship")
		if p.sound: p.sound.harbor_horn(true)
	var water:Dictionary=Stock.LOCAL.water
	var body:="两边还在抓逃兵呢，谁敢留名？\n她们认那块营业牌。船进港，看见店开着，就进来取。\n你开店，我给你送水。一天最多 %d 瓶，一瓶收你 %d G。"%[water.limit,water.cost]
	replies=[["stall_decide","我挂上牌，等她来取。"],["back","我再转转。"],["stall_notice","我留个名，她好找我。"]]
	_show(p,"vendor","邻店老板","旧街水摊",body,replies,"女船工　……下趟船我再来吧。")

static func _show(p,who:String,speaker:String,place:String,body:String,options:Array,prior:="") -> void:
	var left:bool=p.get_meta("speaker_left",false)
	var px:=T.px(24)
	var step:=T.px(37)
	var w:=610 if p.large_type else 554
	var rows:=Reading.rows(body,w,px)
	var height:=step*rows.size()
	var x:=78 if left else 1600-78-w
	var offset:=0 if left else x-147
	p._area(0,0,1600,900)
	p.card.set_meta("own_surface",true)
	var paper:=ColorRect.new()
	p.card.add_child(paper)
	paper.mouse_filter=Control.MOUSE_FILTER_IGNORE
	paper.position.x=offset
	paper.size=Vector2(w+225,900)
	var veil:=ShaderMaterial.new()
	veil.shader=Portrait
	veil.set_shader_parameter("backdrop",true)
	veil.set_shader_parameter("left",left)
	veil.set_shader_parameter("density",.995 if p.deep_ink else .936)
	paper.material=veil
	var rise:=58 if prior!="" else 0
	var action_h:=T.px(59)
	var start:=clampi(806-height-rise-action_h*options.size()-62,222,365)
	_portrait(p,who,x,start,speaker,place)
	if prior!="": p._label(prior,x,start,w,rise,T.px(20),LOW).add_theme_font_override("font",T.story())
	var words:Label=p._label("\n".join(rows),x,start+rise,w,height,px,LINE)
	Reading.typeset(words,px,step)
	var line_y:=start+height+rise+22
	var rule:=Node2D.new()
	p.card.add_child(rule)
	rule.draw.connect(func(): Charcoal.line(rule,Vector2(x,line_y),Vector2(x+w,line_y-2),Color(LINE,.48),1.25))
	for i in options.size():
		var act:String=options[i][0]
		var title:String=options[i][1]
		var y:=line_y+20+i*action_h
		var b:Button=p._btn("",act,x,y,w,false,action_h)
		b.set_meta("custom_focus",true)
		b.accessibility_name=title
		var answer:Label=p._label(title,x+62,y,w-62,action_h,T.px(22),LINE)
		answer.add_theme_font_override("font",T.story())
		var n:Label=p._label(str(i+1)+".",x+13,y,48,action_h,T.px(21),LOW)
		n.visible=p.show_keys
		_choice(b,answer,n)
		if i==0: b.grab_focus()
		p.shortcuts[KEY_1+i]=act
	p.shortcuts[p.KeyMap.key(KEY_E)]=options[0][0]

static func _choice(b:Button,answer:Label,n:Label) -> void:
	b.draw.connect(func():
		var selected:=b.has_focus() or b.is_hovered()
		answer.modulate=Color.WHITE if selected else Color(.73,.78,.79)
		n.modulate=answer.modulate
		if selected:
			var tip:=Vector2(0,b.size.y*.5)
			Charcoal.line(b,tip-Vector2(14,10),tip,LINE,2.4)
			Charcoal.line(b,tip,tip-Vector2(15,-10),LINE,2.4))

static func _portrait(p,who:String,x:int,start:int,speaker:String,place:String) -> void:
	var sheet:Texture2D=FirstDay if who=="vendor" else Faces.PAINT
	var crop:=Rect2(1184,0,590,887)
	if who=="family":
		sheet=Faces.EXTRA
		crop=Rect2(Vector2.ZERO,sheet.get_size()*.5).grow(-4.)
	elif who!="vendor": crop=Faces.crop(who)
	var head:=Node2D.new()
	p.card.add_child(head)
	var h:=minf(start-47.,291.)
	var w:=h*crop.size.x/crop.size.y
	var dest:=Rect2(x,start-19.-h,w,h)
	var paint:=ShaderMaterial.new()
	paint.shader=Portrait
	var size:=sheet.get_size()
	paint.set_shader_parameter("window",Vector4(crop.position.x/size.x,crop.position.y/size.y,crop.size.x/size.x,crop.size.y/size.y))
	head.material=paint
	head.draw.connect(func(): head.draw_texture_rect_region(sheet,dest,crop))
	var nx:=x+roundi(w)+24
	p._label(speaker,nx,start-173,344,80,T.px(32),LINE).add_theme_font_override("font",T.story())
	p._label(place,nx+1,start-96,344,52,T.px(20),LOW)
