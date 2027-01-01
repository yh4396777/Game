extends Control
## 机身和按键由 Handset 保管。这里的信纸可以滚动，落笔处与收件人不跟着动。
const T=preload("res://ui/theme.gd")
const Stock=preload("res://shop/supplies.gd")
const Faces=preload("res://world/cast_faces.gd")
const WATER=preload("res://art/echo.png")
const SKY=preload("res://art/far.png")
const TOP=Color("181e20")
const SEA=T.MINT
const PALE=T.PAPER
const JADE=T.MINT
const INK=T.INK
const LINE=T.RULE
const ASK:="我交了通行联。车号还在。"
const PRINT:="该联只登记车辆，不列乘员。请补交门岗留存的副联，须有您本人的签名。"
const OPENING:="听说你开店了？你确定自己知道怎么跟顾客说话？"
const ANSWERS:=["你以前带着枪。","那你先学会找钱。","挺好。还是那个味儿。"]
const TOP_H:=106
const W:=487
const H:=607
var h
var p
var s
var f
var px:int
var small:int
var code:String
var contact:="阿莫斯"
var scroll:ScrollContainer
var feed:Control
var y:=0
var foot:=H
var previous:=-1
var _last:Label
var _pin_top:=false

func setup(phone)->void:
	h=phone
	p=h.p
	s=h.s
	f=s.flow
	px=h.body_px
	small=h.detail_px
	code=p.arg
	size=Vector2(W,H)
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_IGNORE
	if code=="inbox":
		_inbox()
		return
	var topic:="阿莫斯"
	if code=="opening":
		contact="海通理赔处"
		topic=contact
	elif code.begins_with("letter:"):
		contact=s.neighbours.sender(code.get_slice(":",1))
		topic=contact
	elif code.begins_with("water"):
		contact="米洛"
		topic="米洛 · 七号仓"
	elif code=="notices": topic="通知"
	_text(self,topic,Rect2(30,43,W-60,60),px,PALE,1)
	if code=="":
		if f.flags.has("mobile"): _key("海通","page/mail:opening",Rect2(12,44,124,57),false)
		_key("通知","page/mail:notices",Rect2(379,44,94,57),false)
	scroll=ScrollContainer.new()
	add_child(scroll)
	scroll.position=Vector2(0,TOP_H)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	var bar:=scroll.get_v_scroll_bar()
	var track:=T.box(Color(INK,.32))
	track.set_content_margin_all(5)
	bar.add_theme_stylebox_override("scroll",track)
	for state in ["grabber","grabber_highlight","grabber_pressed"]:
		var grip:=T.box(Color(SEA,.8) if state=="grabber" else PALE,Color.TRANSPARENT,0,2)
		grip.set_content_margin_all(5)
		bar.add_theme_stylebox_override(state,grip)
	feed=Control.new()
	feed.mouse_filter=MOUSE_FILTER_IGNORE
	scroll.add_child(feed)
	y=17
	if code=="opening": _first()
	elif code=="notices": _notices()
	elif code.begins_with("water"): _water()
	elif code.begins_with("letter:"): _neighbour(code.get_slice(":",1))
	else: _shop()
	feed.custom_minimum_size=Vector2(469,y+9)
	scroll.size=Vector2(W,foot-TOP_H)
	if not _pin_top: _latest.call_deferred()

func _latest()->void:
	if not is_inside_tree(): return
	scroll.scroll_vertical=ceili(feed.custom_minimum_size.y-scroll.size.y) if feed.custom_minimum_size.y>scroll.size.y else 0
	if _last and not p.quiet_motion:
		_last.modulate.a=.48
		create_tween().tween_property(_last,"modulate:a",1.,.14)

func turn(dir:int)->bool:
	if not scroll or feed.custom_minimum_size.y<=scroll.size.y: return false
	scroll.scroll_vertical+=dir*roundi(scroll.size.y*.76)
	return true

func _draw()->void:
	var flat:=code=="inbox"
	var glass:=Rect2(0,0,W,H)
	draw_rect(glass,TOP)
	var cut:=Vector2(SKY.get_height()*float(W)/H,SKY.get_height())
	draw_texture_rect_region(SKY,glass,Rect2((SKY.get_size()-cut)*.5,cut))
	draw_rect(glass,Color(INK,.96 if T.deep else (.89 if flat else .68)))
	draw_rect(Rect2(0,0,W,43 if flat else TOP_H),TOP)
	if not flat: draw_line(Vector2(0,105),Vector2(W,105),LINE)
	for i in 4:
		var bars:=4+i*3
		draw_rect(Rect2(19+i*6,28-bars,4,bars),SEA)
	draw_string(T.FONT,Vector2(55,roundi(21+px*.4)),"短信",HORIZONTAL_ALIGNMENT_LEFT,180,px,PALE)
	draw_string(T.FONT,Vector2(310,roundi(21+small*.4)),"%02d:00"%s.day.hour,HORIZONTAL_ALIGNMENT_RIGHT,157,small,SEA)
	if foot<H:
		draw_rect(Rect2(0,foot,W,H-foot),Color(TOP,.98))
		draw_line(Vector2(0,foot),Vector2(W,foot),LINE,1.)

func _text(host,body:String,r:Rect2,font:int,color:Color,align:=0)->Label:
	var l:=T.label(host,body,r,font,color,align)
	l.add_theme_font_override("font",T.FONT)
	l.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	return l

func _face(c:CanvasItem,at:Vector2,r:float,who:String)->void:
	var tex:Texture2D=preload("res://art/counter_goods.png")
	var area:=preload("res://ui/icons.gd").SUNDRIES.scrap_radio
	if who in ["foley","vitrine"]:
		tex=Faces.PAINT
		area=Faces.crop("xiaoman" if who=="foley" else "announcer")
	elif who=="water":
		tex=WATER
		area=Rect2(730,171,561,561)
	elif who in ["case","parcel"]:
		area=preload("res://ui/icons.gd").SUNDRIES["document" if who=="case" else "card"]
	var poly:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for n in 48:
		var d:=Vector2.from_angle(n*TAU/48.)
		poly.append(at+d*r)
		uv.append((area.get_center()+d*area.size*.5)/tex.get_size())
	c.draw_circle(at,r+1,Color("344746"),true,-1,true)
	c.draw_polygon(poly,PackedColorArray([Color.WHITE]),uv,tex)
	c.draw_arc(at,r,0,TAU,48,Color("e8f1df66"),1.,true)

func _stamp(line:String)->void:
	_text(feed,line,Rect2(12,y,463,small+11),small,PALE,1)
	y+=small+19

func _bubble(body:String,sent:=false)->void:
	var same:=previous==int(sent)
	if previous!=-1: y+=8 if same else 16
	var width:=mini(379,ceili(T.FONT.get_multiline_string_size(body,0,-1,px).x)+32)
	var left:=W-25-width if sent else 81
	var l:=_text(feed,"",Rect2(left,y,width,1),px,T.DEEP if T.deep else INK)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var fill:Color=JADE if sent else (T.FOCUS if T.deep else PALE)
	var bg:=T.box(fill,Color.TRANSPARENT,0,3)
	bg.set_content_margin_all(15.)
	bg.content_margin_top=6. if T.large else 9.
	bg.content_margin_bottom=7. if T.large else 10.
	l.add_theme_stylebox_override("normal",bg)
	l.add_theme_constant_override("line_spacing",2)
	l.text=body
	l.size=Vector2(width,l.get_minimum_size().y)
	l.accessibility_name=("老雷" if sent else contact)+"　"+body
	l.set_meta("sent",sent)
	if not same:
		l.draw.connect(_tip.bind(l,sent,fill))
	y+=ceili(l.size.y)
	previous=int(sent)
	_last=l

func _tip(l:Label,sent:bool,fill:Color)->void:
	var x:=l.size.x if sent else 0.
	var dx:=1. if sent else -1.
	l.draw_colored_polygon(PackedVector2Array([Vector2(x-dx,13),Vector2(x+dx*9,21),Vector2(x-dx,29)]),fill)
	if not sent and code!="notices":
		_face(l,Vector2(-40,24),24,code.get_slice(":",1) if code.begins_with("letter:") else ("water" if code.begins_with("water") else ("case" if code=="opening" else "amos")))

func _key(title:String,cmd:String,r:Rect2,row:=true)->Button:
	var b:=T.button(self,title,r,p.command.emit.bind(cmd),false,px)
	h._wire(b,cmd)
	b.set_meta("custom_focus",true)
	b.accessibility_name=title
	b.add_theme_font_override("font",T.FONT)
	for state in ["normal","hover","pressed","focus","disabled"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.add_theme_color_override("font_color",PALE if row else T.GOLD)
	b.draw.connect(_edge.bind(b,row))
	return b

func _edge(b:Button,row:bool)->void:
	var box:=Rect2(Vector2.ZERO,b.size)
	if row: b.draw_line(Vector2(0,b.size.y-1),Vector2(b.size.x,b.size.y-1),LINE)
	if b.has_focus() or b.is_hovered() or b.button_pressed:
		b.draw_rect(box,Color(JADE,.19 if b.button_pressed else .095))
		b.draw_rect(Rect2(2,8,3,b.size.y-16),T.FOCUS if T.deep else T.GOLD)

func _options(rows:Array,heading:="",selected:=0)->void:
	var step:=70 if T.large else 59
	var title_h:=small+17 if heading!="" else 0
	foot=H-14-step*rows.size()-title_h
	if heading!="": _text(self,heading,Rect2(24,foot,W-46,title_h),small,SEA)
	for i in rows.size():
		var cmd:String=rows[i][1]
		var b:=_key(rows[i][0],cmd,Rect2(12,foot+title_h+5+i*step,463,step))
		if i==selected: b.set_meta("entry",true)

func _composer(body:String,cmd:String,draft:=false)->void:
	foot=H-(112 if T.large else 89)
	var offset:=52 if draft else 0
	if draft:
		var edit:=_key("×","back",Rect2(9,foot+8,49,H-foot-16),false)
		edit.accessibility_name="撤回草稿"
		edit.set_meta("entry",true)
		# 每次起草都留在撤回。上一次指向发送后按 Esc 也不该预选发送。
		edit.grab_focus()
	var l:=_text(self,"",Rect2(22+offset,foot+6,337-offset,H-foot-12),px,PALE)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.text=body.replace("。车号","。\n车号") if T.large and body==ASK else body
	l.draw.connect(func():
		l.draw_line(Vector2(0,l.size.y-6),Vector2(l.size.x,l.size.y-6),SEA,1.5,true))
	l.accessibility_name="待发送　"+body
	var b:=_key("发送",cmd,Rect2(370,foot+(H-foot-58)*.5,99,58),false)
	b.accessibility_name="发送　"+body
	b.add_theme_stylebox_override("normal",T.box(T.GOLD))
	b.add_theme_color_override("font_color",INK)
	for state in ["hover","focus","pressed"]:
		b.add_theme_stylebox_override(state,T.box(PALE,T.GOLD,3))
		b.add_theme_color_override("font_"+state+"_color",INK)

func _first()->void:
	y=5
	_stamp("今天  07:00" if s.day.day==1 else "第 1 日  07:00")
	_bubble(f.OLD_SLIP+"\n维克·雷恩先生，您的右手修复费不予赔付。")
	_bubble("七号仓事发当晚，门岗没有您的进厂记录。")
	if s.water_book.asked_print:
		_bubble(ASK,true)
		_bubble(PRINT)
	elif f.stage=="intro":
		_pin_top=true
		_composer(ASK,"ask_print")

func _shop()->void:
	if s.day.day<2:
		_stamp("还没有短信。")
		return
	_bubble(OPENING)
	if not f.flags.has("reply"):
		if code.begins_with("draft:"):
			var idx:=int(code.get_slice(":",1))
			_composer(f.AMOS[idx],"sms/"+str(idx),true)
		else:
			var choices:=[]
			for i in 3: choices.append([f.AMOS[i],"draft_sms/"+str(i)])
			_options(choices,"选一句回复")
		return
	var pick:=int(f.flags.reply)
	_bubble(f.AMOS[pick],true)
	_bubble(ANSWERS[pick]+"缺货找旧街摊，他们送上门。")
	if h.has_port_message(f.flags):
		_bubble("成箱的货找谁？",true)
		_bubble("港口 682-3017，提我。")
		if not s.away(): _options([["拨打  682-3017","register_port/"+h.PORT_NUMBER]])
	else:
		var opts:=[]
		if Stock.local_open(s): opts.append(["旧街补货","page/local_stock"])
		opts.append(["成箱的货找谁？","ask_port"])
		_options(opts)

func _inbox()->void:
	var n=s.neighbours
	var rows:=[]
	if s.water_book.available(s):
		var w=s.water_book
		var latest:String=w.request_text()
		if w.read_note or w.sent_on and s.day.day>w.sent_on: latest=w.outcome()
		elif w.read_result or w.filed_on and s.day.day>w.filed_on: latest=w.result()
		elif w.filed_on: latest="收条递过去了。等馆里回话。"
		elif w.heard: latest=w.VOICES
		elif w.asked: latest=w.REPLY
		rows.append(["米洛 · 七号仓",latest,"waybill/open",w.unread(s),"water"])
	for job in n.letters(s):
		rows.append([n.sender(job),n.subject(job),"letter/"+job,n.unread(s,job),job])
	var latest:=OPENING
	if f.flags.has("reply"):
		latest="港口 682-3017，提我。" if h.has_port_message(f.flags) else ANSWERS[int(f.flags.reply)]+"缺货找旧街摊，他们送上门。"
	rows.append(["阿莫斯",latest,"page/mail:amos",f.amos_unread(s),"amos"])
	var step:=mini(112,552/rows.size())
	for i in rows.size():
		var row:Array=rows[i]
		var b:=_key("",row[2],Rect2(11,46+i*step,465,step))
		b.accessibility_name=row[0]+("　未读" if row[3] else "")+"　"+row[1]
		b.draw.connect(_inbox_row.bind(b,row))

func _inbox_row(b:Button,row:Array)->void:
	var mid:=roundi(b.size.y*.5)
	_face(b,Vector2(44,mid),31,row[4])
	if row[3]:
		b.draw_circle(Vector2(69,mid-21),10,TOP,true,-1,true)
		b.draw_circle(Vector2(69,mid-21),7,Color("f3b273"),true,-1,true)
	b.draw_string(T.FONT,Vector2(93,mid-4),row[0],HORIZONTAL_ALIGNMENT_LEFT,354,px,PALE)
	var preview:String=row[1].replace("\n"," ")
	if T.FONT.get_string_size(preview,0,-1,small).x>345:
		while T.FONT.get_string_size(preview+"…",0,-1,small).x>345: preview=preview.left(-1)
		preview+="…"
	b.draw_string(T.FONT,Vector2(93,mid+small+5),preview,HORIZONTAL_ALIGNMENT_LEFT,350,small,SEA)

func _neighbour(job:String)->void:
	var n=s.neighbours
	if job not in n.letters(s): return
	_bubble(n.message(s,job))
	if n.is_taken(s,job):
		if job=="foley" and s.foley.delivered or job=="vitrine" and s.display.delivered or job=="case" and n.casebook.finished:
			return
		var spot:String={"foley":"录音机","parcel":"托寄单","vitrine":"两张画","case":"那张照片"}[job]
		_stamp(spot+"在理货台的托付单旁。")
		return
	if not Stock.local_open(s):
		_stamp("歇业后再回信。")
		return
	if not n.can_accept(s,job): return
	if job=="foley":
		_bubble("四样声音，凑够四秒。工钱 %d G，缺的道具一件租 %d G。"%[s.foley.FEE,s.foley.RENT])
	elif job=="vitrine":
		_bubble("两幅都要像，至少对上 %d%%。"%s.display.GOAL)
	if code.ends_with(":reply"):
		var reply:String={"foley":"我试试。录好叫你。","vitrine":"两张画都留给我吧。","parcel":"行，饭盒搁最上头。","case":"我翻翻柜台的存根。"}[job]
		_composer(reply,"send_letter/"+job,true)
	else:
		_options([["回信","draft_letter/"+job]])

func _notices()->void:
	if f.flags.has("prints"): _bubble("收银台、薄柜蓝图各领一份。")
	if f.flags.has("port"): _bubble("已保存港口供货人   682-3017")
	var ready:int=f.deliveries.filter(func(row):return row.eta<=s.day.day).size()
	if ready: _bubble("配送箱到货 · %d 件"%ready)
	if ready<f.deliveries.size(): _bubble("另有 %d 件配送中。"%(f.deliveries.size()-ready))
	if s.market.debt>0: _bubble("待退款   %d G"%s.market.debt)
	if f.rank>=2 and s.market.events(s.day.day).has("strike") and f.deliveries.any(func(r):return r.kind in Stock.PORT and r.eta>s.day.day): _bubble("码头停工，港口货延误。")
	if previous==-1: _stamp("还没有新消息。")
	if Stock.local_open(s) and h._has_order(): _options([["查看送货单","page/supply_log"]])

func _water()->void:
	var w=s.water_book
	if code in ["water_full","water_cover"]:
		var full:=code=="water_full"
		_bubble("签了收条，原带留在你手里。以后卖不卖由你定，馆里不再收回。" if full else "原带交回声音馆封存。以后取不回，也卖不了。你还留着场记。")
		var choices:=[["等等，我再想想。","back"],["签收，原带我留着。" if full else "交还原带，封存。","waybill/"+("full" if full else "cover")]]
		if not full: choices.reverse()
		_options(choices,"",0 if full else 1)
		return
	_bubble(w.request_text())
	if w.asked:
		_bubble("机位图上的分机，替我问问馆员。岚姐在哪儿？",true)
		_bubble("馆员回话了。"+w.REPLY)
	if w.heard:
		_bubble("那件小雨衣是怎么回事？",true)
		_bubble("他这么说的。"+w.VOICES)
	if w.filed_on:
		_bubble("签收，原带我留着。" if w.filing=="full" else "交还原带，封存。",true)
		_bubble("收条递过去了。等馆里回话。")
	if w.read_result:
		_bubble(w.result())
		_bubble("雨巷邮差捎了个口信。周婶和石师傅都缺水，他想碰面问问你。")
		if code=="water_vic":
			_bubble("再问问馆员。那天来录什么？",true)
			_bubble(w.VIC)
			_bubble(w.APRON)
			return
		if w.read_note: _bubble("邮差捎话了。"+w.outcome())
		_options([["再听馆员讲那天" if w.remembered else "那天来录什么？","waybill/vic"]])
	elif w.filed_on: return
	elif w.heard:
		if w.sold: _stamp("原带已经卖给安德烈了。")
		elif s.away(): _stamp("等回店再给馆里回话。")
		elif w.can_file(s,"full"): _options([["我保管，要签什么？","waybill/check_full"],["交回馆里，还能借吗？","waybill/check_cover"]])
		elif w.can_file(s,"cover"):
			_bubble("原带还在干船坞的放映台。要留，得过去拿。")
			_options([["留在馆里封存？","waybill/check_cover"]])
	elif w.asked: _options([["问问那件小雨衣。","waybill/listen"]])
	elif w.complete(s): _options([["托米洛问岚姐的下落。","waybill/ask"]])
	elif s.harbor.trail.stories.read.has("bucket_tag"): _stamp("下一处记在手记上了。")
