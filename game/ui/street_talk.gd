extends RefCounted
## 街头交谈保留两人的站位。画像与当前发言在同侧，只有听完的内容才出现在上一句。
const Contacts=preload("res://shop/street_contacts.gd")
const Faces=preload("res://world/cast_faces.gd")
const T=preload("res://ui/theme.gd")
const Reading=preload("res://ui/reading.gd")
const Band=preload("res://ui/dialogue_band.gd")
const Portrait=preload("res://ui/street_portrait.gdshader")
const FirstDay=preload("res://art/portraits.png")
const ASK:="连壶？"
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
	_show(p,contact.partner,Contacts.Cast.name_for(contact.partner),Contacts.line(s,key),replies)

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
		body="周婶替六家排队，今儿轮到她。老石离岗打水就扣工钱。阿莫斯说你在西巷开了铺子，我就来问问。车架只剩一个瓶套，肯白捎一瓶吗？"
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
	_show(p,contact.partner,Contacts.Cast.name_for(contact.partner),body,replies)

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
	var water:Dictionary=Stock.LOCAL.water
	var price:int=p.s.inv.info("water").price*4
	var back:=["back","我再转转。"]
	match part:
		"":
			_show(p,"vendor","邻店老板","两升，%d G。钱凑齐了？"%price,[
				["stall_ask",ASK],["back","我就看看。"]])
		"price":
			_show(p,"vendor","邻店老板","壶人家的。\n你要觉得这钱好赚，明天给我弄一箱来。",[
				["stall_trade","我那楼下空着。开个店得了。"],back],"老雷　连壶？")
		"sailor":
			_show(p,"family","女船工","那你进黄桃罐头吗？得带拉环的。\n以前桥脚那家卖电话卡的，肯替我留一罐。",[
				["stall_lan","槐树街，装公用电话那家？"],back],"老雷　我那楼下空着。开个店得了。")
		"lan":
			_show(p,"family","女船工","对，岚姨那家。你也认识？\n……点名了。下趟船，我上哪儿找你？",[
				["stall_case","西巷九号。挂了牌，我就在。"],back],"老雷　槐树街，装公用电话那家？")
		"crate":
			if p.sound and not p.get_meta("horn_sent",false):
				p.sound.harbor_horn(true)
			p.set_meta("horn_sent",true)
			var line:="西巷九号？食堂搬了。后头木箱里的柜架、牌子你拿去。\n水我供。一天最多 %d 瓶，一瓶收你 %d G。"%[water.limit,water.cost]
			_show(p,"vendor","邻店老板",line,[
				["stall_decide","行。我自己搬。"],back,["stall_notice","这张纸写的什么？"]],"老雷　西巷九号。挂了牌，我就在。")
		"notice":
			_show(p,"vendor","邻店老板","食堂的清运单。你肯签个名，我就挂摊前。\n来往的人都看得见。不想签也成，箱子归你。",[
				["stall_price","先放回去。"],["stall_name","签上维克·雷恩。"],back])
			var sheet:=Control.new()
			sheet.mouse_filter=Control.MOUSE_FILTER_IGNORE
			p.card.add_child(sheet)
			sheet.draw.connect(preload("res://ui/water_papers.gd").witness.bind(sheet,p.get_meta("paper_right",false)))
			sheet.accessibility_name="旧食堂清运单。柜架、营业牌一箱，送到西巷九号。签名处空着。"

static func _show(p,who:String,speaker:String,body:String,options:Array,prior:="") -> void:
	var past:=[]
	if prior!="": past.append({"voice":"reply","body":prior.trim_prefix("老雷　")})
	var reading:Reading=p._conversation(speaker,body,options,past)
	_portrait(p,who,reading)

static func _portrait(p,who:String,reading:Reading) -> void:
	var sheet:Texture2D=FirstDay if who=="vendor" else Faces.PAINT
	var crop:=Rect2(1184,0,590,887)
	if who=="family":
		sheet=Faces.EXTRA
		crop=Rect2(Vector2.ZERO,sheet.get_size()*.5).grow(-4.)
	elif who!="vendor": crop=Faces.crop(who)
	var head:=Node2D.new()
	p.card.add_child(head)
	var h:=minf(207.,184.*crop.size.y/crop.size.x)
	var w:=h*crop.size.x/crop.size.y
	var paint:=ShaderMaterial.new()
	paint.shader=Portrait
	var size:=sheet.get_size()
	paint.set_shader_parameter("window",Vector4(crop.position.x/size.x,crop.position.y/size.y,crop.size.x/size.x,crop.size.y/size.y))
	head.material=paint
	reading.draw.connect(func():
		head.visible=not reading.reviewing
		head.position=Vector2(Band.LEFT-42.-w,p._slip.position.y-h-6.))
	head.draw.connect(func(): head.draw_texture_rect_region(sheet,Rect2(0,0,w,h),crop))
