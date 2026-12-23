extends Control
const Relative=preload("res://core/relative_time.gd")
## 手机外壳与实物图标沿用店里的金属、木箱和电话。屏幕按当日状态排版。
const T=preload("res://ui/theme.gd")
const Icons=preload("res://ui/icons.gd")
const Stock=preload("res://shop/supplies.gd")
const Plan=preload("res://shop/order_planning.gd")
const Growth=preload("res://shop/growth.gd")
const Phone=preload("res://shop/terminal.gd")
const PORT_NUMBER:="5730914"
const Housing=preload("res://art/mobile.png")
const Coast=preload("res://art/far.png")
const Terminal=preload("res://art/terminal.png")
const SOURCES={
	"港口联合批发公司":Stock.PORT,
	"第七码头物资供应站":["industrial_part","insulation","metal","wood","screw","pipe","seal","wax","cord","spring","card","document"],
	"旧城区电子市场":Stock.INDUSTRIAL,
	"温室合作社":["grain_seed","leaf_seed","grape_seed","filter","raw","vegetable"],
	"旧街制衣":["cloth","gloves","boots","raincoat","oilskin","umbrella","satchel","patch"],
	"港口供货人":Stock.SPECIAL}
const APPS=[
	["短信","page/mail"],["电话","phone"],["日志","page/bulletin"],
	["商品订购","page/suppliers"],["开店蓝图","page/supply_log"],["设施商城","shop/shop"],
	["旧街补货","page/local_stock"],["店铺","page/shop_rank"]]
# 同一张港景贯穿桌面与应用。读文字时压暗远景，保留机身的暖色背光。
const LCD=Color("081724")
const INK=Color("f0f6fa")
const SEA=Color("b5cfde")
const SUN=Color("efcb92")
const FADED=Color("96aeba")
const ALERT=Color("ffad9b")
const HAIRLINE=Color("bfdce644")
const SELECT=Color("285774ed")
const LIGHT=Color("98def9")
const DISPLAY=Rect2(63,103,487,607)
const PAGES=["suppliers","cart","management","mobile","bulletin","mail","supply","supply_log","shop_rank","phone","local_stock"]
var p
var s
var f
var screen:Control
var digits:=""
var number:Label
# 同一台手机只在建屏时取一次字号。正文、应用名、金额和按键始终同级。
const BODY_PX:=19
const DETAIL_PX:=16
const CLOCK_PX:=72
var body_px:int
var detail_px:int
var bezel:Control
var buttons:=[]
var columns:=3
var moving:=false
var grab:=Vector2.ZERO
const Motion=preload("res://ui/workspace_motion.gd")
const DEFAULT_AT=Vector2(822,10)
const MAX_AT=Vector2(964,18)
var _original:=DEFAULT_AT
var _slide:Tween

func setup(host) -> void:
	p=host
	s=p.s
	f=s.flow
	body_px=T.px(BODY_PX)
	detail_px=T.px(DETAIL_PX)
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_STOP
	bezel=Control.new()
	add_child(bezel)
	var saved:=Motion.saved(s.inv.window_layout,"phone/body",DEFAULT_AT)
	bezel.position=saved[0].clamp(Vector2.ZERO,MAX_AT)
	bezel.size=Vector2(636,882)
	bezel.draw.connect(_body)
	screen=Control.new()
	bezel.add_child(screen)
	screen.position=DISPLAY.position
	screen.size=DISPLAY.size
	screen.clip_contents=true
	screen.draw.connect(_glass)
	_status()
	match p.page:
		"mobile": _home()
		"management":
			var actions:=[["旧物与陈设","build"]]
			if s.neighbours.has_invitation(s):
				var jobs:Array=s.neighbours.visible_jobs(s,false)
				var label:="街坊来信"
				if jobs.size()==1 and jobs.front() in s.neighbours.LETTERS:
					label=s.neighbours.sender(jobs.front())+"的托付"
				actions.append([label,"neighbours"])
			if s.facilities.known: actions.push_front(["已有图纸","shop/unlocked"])
			if Growth.allows(s,"workshop"): actions.append(["手作台","desk/rack"])
			for i in actions.size():
				_button(actions[i][0],actions[i][1],Rect2(20,81+i*92,447,72))
		"phone": _dial()
		"mail": _messages()
		"bulletin": _journal()
		"supply","supply_log": _shop()
		"cart": _cart()
		"suppliers": _suppliers()
		"local_stock": _local_stock()
		"shop_rank": _rank()
	_hardware_keys()
	if p._choices and not p._choices.any(func(b):return b.get_meta("entry",false)):
		for choice in p._choices:
			if not choice.disabled:
				choice.set_meta("entry",true)
				break
	if not p.quiet_motion and not p.get_meta("handset_shown",false):
		var end:=bezel.position.y
		bezel.position.y+=60
		bezel.modulate.a=.2
		_slide=create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide.tween_property(bezel,"position:y",end,.21)
		_slide.tween_property(bezel,"modulate:a",1.,.16)
	elif not p.quiet_motion and p.page=="mail":
		# 亮起正文，保留外壳和三个物理按键的位置。
		screen.modulate.a=.72
		create_tween().tween_property(screen,"modulate:a",1.,.11)
	p.set_meta("handset_shown",true)

func _draw() -> void:
	draw_rect(Rect2(0,0,1600,900),Color(T.DEEP,.72 if T.deep else .37))

func _body() -> void:
	T.shade(bezel,Rect2(-178,-140,990,1210),Vector2(.5,.55),.88)
	bezel.draw_texture_rect(Housing,Rect2(Vector2.ZERO,bezel.size),false,Color("d5d7d7"))

func _glass() -> void:
	var glass:=Rect2(Vector2.ZERO,screen.size)
	screen.draw_rect(glass,LCD)
	var crop:=Vector2(Coast.get_height()*screen.size.x/screen.size.y,Coast.get_height())
	screen.draw_texture_rect_region(Coast,glass,Rect2(Vector2.ZERO,crop),Color("8abbd9"))
	var home:bool=p.page=="mobile"
	var upper:=Color(LCD,.87 if T.deep else (.42 if home else .78))
	var lower:=Color(LCD,.94 if T.deep else (.18 if home else .66))
	screen.draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(487,0),screen.size,Vector2(0,607)]),
		PackedColorArray([upper,upper,lower,lower]))
	for i in range(10):
		screen.draw_rect(glass.grow(-i),Color(Color.BLACK,.14*pow(1.-i/10.,3)),false,1.)
	for i in 4:
		var h:=4+i*3
		screen.draw_rect(Rect2(21+i*6,27-h,4,h),SEA)
	if p.page!="mobile": screen.draw_line(Vector2(18,42),Vector2(469,42),HAIRLINE)
	if p.page=="suppliers": screen.draw_line(Vector2(21,528),Vector2(466,528),HAIRLINE)
	if p.page=="phone" and number and f.rank>=2:
		screen.draw_line(Vector2(281,136),Vector2(281,481),HAIRLINE)
	elif p.page in ["supply","cart","local_stock"]:
		screen.draw_line(Vector2(20,115),Vector2(467,115),HAIRLINE)
	if p.page=="cart" and p.get_meta("cart",[]):
		for x in range(20,466,10): screen.draw_line(Vector2(x,401),Vector2(x+5,401),SEA)

func _status() -> void:
	var header:String={"suppliers":"供货商","cart":"购物清单","management":"经营管理","mail":"短信","phone":"电话","supply_log":"送货单","bulletin":"港区日志","shop_rank":"店铺","supply":"订购","local_stock":"旧街补货"}.get(p.page,"")
	if p.page=="supply_log" and f.stage!="trading": header="开店蓝图"
	if p.page=="phone" and p.arg!="": header="通话中"
	if p.page=="supply":
		var vendor:int=p.get_meta("supplier_index",-1)
		header=SOURCES.keys()[vendor] if vendor>=0 and vendor<SOURCES.size() else "全部商品"
	var clock:="%02d:00"%s.day.hour
	var stamp:="第 %d 日"%s.day.day
	if header!="": _text(header,55,1,300,40,detail_px,SEA)
	if p.page=="mobile":
		_text(clock,19,45,454,92,CLOCK_PX,INK,1)
		_text("%s   %d°C"%[s.weather_name(),s.day.outside],16,138,455,48,body_px,INK,1)
	else: stamp=clock
	_text(stamp,328,1,139,40,detail_px,SEA,2)

func _text(body:String,x:int,y:int,w:int,h:int,px:int,tint:=INK,align:=0) -> Label:
	# 先约定宽度再放入文字，避免长句把 Label 撑出玻璃。
	var label:=T.label(screen,"",Rect2(x,y,w,h),px,tint,align)
	label.add_theme_font_override("font",T.FONT)
	label.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.text=body
	return label

func _wire(b:Button,cmd:String) -> void:
	b.set_meta("intent",cmd)
	b.focus_entered.connect(p._focus_tick)
	b.mouse_entered.connect(p._hover.bind(b))
	p._choices.append(b)

func _hardware_keys() -> void:
	# 热区覆盖按键凹槽，光边只落在凸起的键面。相对机壳定位，跨页和拖动时保持对齐。
	for n in 3:
		var cmd:String=["back","page/mobile","phone_close"][n]
		var area:=Rect2(169+95*n,746,82,48)
		var b:=T.button(bezel,"",area,p.command.emit.bind(cmd))
		_wire(b,cmd)
		b.set_meta("handset_key",true)
		b.accessibility_name=["返回","主页","收起"][n]
		b.draw.connect(_key_icon.bind(b,n))
		b.set_meta("custom_focus",true)
		for state in ["normal","hover","pressed","focus"]:
			var fill:Color={"hover":Color(T.MINT,.24),"pressed":Color(T.DEEP,.84)}.get(state,Color.TRANSPARENT)
			var key:=T.box(fill,T.MINT if state=="hover" else T.GOLD,2 if state in ["focus","hover"] else 0,8)
			key.set_expand_margin_all(-6)
			key.expand_margin_top=-8
			key.expand_margin_bottom=-8
			key.set_content_margin_all(0)
			key.content_margin_bottom=0 if state=="pressed" else 4
			b.add_theme_stylebox_override(state,key)

func _key_icon(b:Button,index:int) -> void:
	var hot:=b.is_hovered() or b.has_focus()
	var ink:=T.GOLD if b.button_pressed else (T.FOCUS if hot else Color("dfd8bf"))
	var lines:Array
	match index:
		0: lines=[[Vector2(-2,-9),Vector2(-12,0),Vector2(-2,9)],[Vector2(-12,0),Vector2(12,0)]]
		1: lines=[[Vector2(-13,-1),Vector2(0,-11),Vector2(13,-1)],
			[Vector2(-9,-3),Vector2(-9,9),Vector2(-3,9),Vector2(-3,2),Vector2(3,2),Vector2(3,9),Vector2(9,9),Vector2(9,-3)]]
		_: lines=[[Vector2(-11,-7),Vector2(0,3),Vector2(11,-7)],[Vector2(-11,9),Vector2(11,9)]]
	var centre:=b.size*.5+Vector2(0,1 if b.button_pressed else -1)
	for shadow in [true,false]:
		b.draw_set_transform(centre+Vector2(0,1.6 if shadow else 0))
		var color:=Color("080e10e6") if shadow else ink
		for points in lines:
			b.draw_polyline(PackedVector2Array(points),color,3.1,true)
			for point in points: b.draw_circle(point,1.55,color,true,-1,true)
	b.draw_set_transform(Vector2.ZERO)
	if b.is_hovered() or (b.has_focus() and _key_hint):
		var size:=detail_px
		T.shade(b,Rect2(-6,-40,94,46),Vector2(.5,.5),.94)
		T.text(b,b.accessibility_name,0,-12,size,T.FOCUS,b.size.x,HORIZONTAL_ALIGNMENT_CENTER)

var _key_hint:=false

func _button(title:String,cmd:String,rect:Rect2,accent:=false) -> Button:
	var fn:Callable=_press.bind(cmd.substr(4)) if cmd.begins_with("pad:") else p.command.emit.bind(cmd)
	var b:=T.button(screen,title,rect,fn,accent,body_px)
	_wire(b,cmd)
	b.set_meta("custom_focus",true)
	b.add_theme_font_override("font",T.FONT)
	b.add_theme_color_override("font_disabled_color",FADED)
	for state in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		b.add_theme_color_override(state,INK)
	b.add_theme_stylebox_override("normal",T.box(Color("1c4359e0") if accent else Color.TRANSPARENT,Color.TRANSPARENT,0,12))
	for state in ["hover","focus","pressed"]:
		b.add_theme_stylebox_override(state,T.box(Color("14374c") if state=="pressed" else SELECT,LIGHT if T.deep else Color.TRANSPARENT,1,12))
	return b

static func has_catalog(session) -> bool:
	if session.flow.stage=="walk": return session.flow.flags.has("plan")
	if session.flow.stage in ["setup","ready"]: return true
	return Stock.local_open(session) and (session.flow.rank>=2 or session.facilities.known or session.flow.deliveries or session.facilities.units)

func _home() -> void:
	if f.stage=="intro":
		_notification_sms()
		return
	var ids:=[0,2]
	if f.stage!="trading":
		if has_catalog(s) and not f.flags.has("prints"): ids.push_front(4)
		_apps(ids,276)
		if f.stage in ["setup","ready"] and f.flags.has("prints"):
			var step:=_button(f.objective(s),"follow_task",Rect2(19,445,449,112),true)
			step.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			step.set_meta("entry",true)
		return
	if not s.away():
		if Growth.allows(s,"phone"): ids.push_front(1)
		if Stock.local_open(s):
			ids.push_front(6)
			if f.rank>=2: ids.push_front(3)
			if Growth.allows(s,"facilities"): ids.push_front(5)
			if Growth.allows(s,"upgrade"): ids.push_front(7)
	_apps(ids,199 if ids.size()>3 or s.away() else 278)
	var map_known:bool=not s.harbor.trail.stories.maps().is_empty()
	if s.away():
		if not s.harbor.roaming: _button("街区图","atlas",Rect2(18,335,451,63),true)
		elif map_known: _button("旧纸图","atlas",Rect2(18,335,451,63),true)
		if s.records.near(s,s.harbor.area): _button("唱片匣","records",Rect2(18,408,451,63))
		_button("本趟撤回…","page/retreat",Rect2(18,497,451,72))
		return
	if map_known: _button("旧纸图","atlas",Rect2(331,509,141,62))
	if s.day.shop=="open": return
	var notice:=Rect2(18,509,302 if map_known else 451,62)
	var job:String=s.neighbours.pending_letter(s)
	var finished:=0
	var expiring:=0
	var spoiled:=0
	for unit in s.facilities.units.values():
		if unit.level>=0 and unit.get("batch",{}) and unit.batch.left==0: finished+=1
	if finished:
		var plan:Dictionary=s.facilities.tonight(s)
		expiring=plan.get("expiring",0)
		spoiled=plan.get("spoiled",0)
	if expiring:
		_button("趁鲜取货 · 今晚到期 %d 批"%expiring,"shop/owned",notice,true)
	elif job!="":
		var label:String=s.neighbours.sender(job)+" · 来信"
		var card:=_reply(label,"letter/"+job,notice)
		card.set_meta("entry",true)
		card.grab_focus()
	elif s.facilities.units.values().any(func(u):return u.has("eta") and u.eta<=s.day.day):
		_button("摆放已到货的家具","shop/pending",notice,true)
	elif f.deliveries.any(func(row):return row.eta<=s.day.day):
		_button("配送箱  ·  已到货","page/supply_log",notice,true)
	elif spoiled:
		_button("清理托盘 · 变质 %d 批"%spoiled,"shop/owned",notice,true)
	elif finished>0:
		_button("领取成品 · %d 批"%finished,"shop/owned",notice,true)
	elif s.coast.available(s) and s.coast.receipt:
		_button("领取回程货","coast",notice,true)

func _notification_sms() -> void:
	var fresh:bool=f.unread(s)
	var notice:=_button("","page/mail:opening",Rect2(19,229,449,134))
	var preview:="昨晚打你电话，一直关机。"
	var status:="未读短信" if fresh else "已读"
	notice.accessibility_name="阿莫斯 · "+status+"　"+preview
	notice.set_meta("entry",true)
	for state in ["normal","hover","pressed","focus"]:
		var style:=T.box(Color(LCD,.84) if state=="normal" else Color("15344be8"),Color(SEA,.42),1,19)
		if state=="pressed": style.bg_color=SELECT
		notice.add_theme_stylebox_override(state,style)
	notice.draw.connect(_envelope.bind(notice,Vector2(54,65),Color.WHITE))
	_text("阿莫斯",116,245,168,45,body_px,INK)
	_text(status,286,246,145,45,detail_px,LIGHT,2)
	_text(preview,116,294,335,44,body_px,SEA)
	if fresh: notice.grab_focus()

func _apps(ids:Array,top:int) -> void:
	columns=4 if ids.size()>6 else (2 if ids.size()==4 else 3)
	var pitch:=120 if columns==4 else 155
	for n in ids.size():
		var id:int=ids[n]
		var row:=floori(n/float(columns))
		var left:=floori((487-mini(columns,ids.size()-row*columns)*pitch)/2.)
		var action:String="page/mail:opening" if id==0 and f.stage!="trading" else APPS[id][1]
		var b:=_button("",action,Rect2(left+n%columns*pitch+3,top+row*139,pitch-6,130))
		b.accessibility_name=APPS[id][0]
		b.set_meta("custom_focus",true)
		for state in ["hover","pressed","focus"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		b.draw.connect(_icon.bind(b,id))
		if id==0 and f.unread(s):
			b.set_meta("entry",true)
			b.accessibility_name+=" · %d 条未读"%f.unread_count(s)
			b.grab_focus()
		if id==4: b.grab_focus()
		buttons.append(b)

func _icon(b:Button,id:int) -> void:
	var hot:=b.has_focus() or b.is_hovered()
	var tint:=Color.WHITE if hot else Color("d2d5d2")
	if b.button_pressed: tint=Color("b2b4b3")
	var offset:=Vector2((b.size.x-147.)*.5,0)
	if hot: b.draw_style_box(T.box(Color("204c67dc"),Color(LIGHT,.8),1,16),Rect2(Vector2.ZERO,b.size))
	b.draw_set_transform(offset+Vector2(0,7))
	var center:=Vector2(73,45)
	T.shade(b,Rect2(22,48,102,34),Vector2(.5,.48),.43)
	match id:
		0: _envelope(b,center+offset,tint)
		1: _receiver(b,center+offset,tint)
		2:
			# 通讯条的旧纸和铁夹，边缘露出一枚书签。
			b.draw_set_transform(center+offset,-.12)
			b.draw_texture_rect_region(Terminal,Rect2(-30,-32,60,69),Rect2(1055,47,600,728),tint)
			for x in [-23,5]:
				for j in 5:
					b.draw_line(Vector2(x,-9+6*j),Vector2(x+(13 if j==4 else 18),-9+6*j),Color(T.PEN,.71),1.2)
			b.draw_rect(Rect2(15,-21,6,20),T.RED*tint)
			b.draw_set_transform(Vector2.ZERO)
		3:
			# 用港口商号的铜锚标记整箱订货。
			b.draw_set_transform(center+offset,.09)
			b.draw_texture_rect_region(Icons.COUNTER,Rect2(-33,-34,68,69),Rect2(964,318,266,314),tint)
		6:
			Icons.draw_item(b,"water",Rect2(70+offset.x,10,34,59),tint)
			Icons.draw_item(b,"bread",Rect2(38+offset.x,33,51,43),tint)
		4:
			b.draw_texture_rect_region(Icons.ATLAS,Rect2(42,11,63,59),Rect2(772,919,123,129),tint)
			b.draw_line(Vector2(62,14),Vector2(62,61),T.GOLD*tint,3)
			b.draw_rect(Rect2(69,26,27,15),T.SHEET*tint)
			b.draw_line(Vector2(74,32),Vector2(91,32),T.PEN,2)
		5: Icons.draw_item(b,"waterworks",Rect2(36+offset.x,10,74,74),tint)
		7: Icons.draw_item(b,"sign",Rect2(34+offset.x,12,79,69),tint)
	b.draw_set_transform(offset)
	if id==0 and f.unread(s):
		b.draw_circle(Vector2(110,10),16,Color("aa4534"),true,-1,true)
		b.draw_circle(Vector2(110,10),16,Color("fcc39f"),false,1.6,true)
		T.text(b,str(f.unread_count(s)),95,17,detail_px,T.FOCUS,30,HORIZONTAL_ALIGNMENT_CENTER)
	var title:String={3:"订货",5:"设施",6:"旧街摊"}.get(id,APPS[id][0])
	var px:=body_px
	b.draw_string(T.FONT,Vector2(1,113+px*.36),title,HORIZONTAL_ALIGNMENT_CENTER,147,px,Color(LCD,.88))
	b.draw_string(T.FONT,Vector2(0,111+px*.36),title,HORIZONTAL_ALIGNMENT_CENTER,147,px,INK)
	b.draw_set_transform(Vector2.ZERO)

func _receiver(b:Control,center:Vector2,tint:Color) -> void:
	# 从墙上电话的原画裁出听筒。保留两端弧线，去掉底板和挂钩。
	var uv:=PackedVector2Array([
		Vector2(398,136),Vector2(462,123),Vector2(517,156),Vector2(542,215),
		Vector2(519,282),Vector2(474,307),Vector2(474,536),Vector2(525,573),
		Vector2(541,636),Vector2(519,690),Vector2(462,725),Vector2(413,722),
		Vector2(371,682),Vector2(355,635),Vector2(369,575),Vector2(398,545),
		Vector2(398,305),Vector2(371,284),Vector2(359,224),Vector2(370,166)])
	var shape:=PackedVector2Array()
	for i in uv.size():
		shape.append((uv[i]-Vector2(449,424))*.126)
		uv[i]/=Terminal.get_size()
	b.draw_set_transform(center,.79)
	b.draw_colored_polygon(shape,tint*1.55,uv,Terminal)
	shape.append(shape[0])
	b.draw_polyline(shape,Color(T.SHEET,.65)*tint,1.3,true)
	b.draw_set_transform(Vector2.ZERO)

func _envelope(b:Button,center:Vector2,tint:Color) -> void:
	b.draw_set_transform(center,-.13)
	b.draw_texture_rect_region(Terminal,Rect2(-33,-23,66,46),Rect2(1374,230,233,430),tint)
	var fold:=PackedVector2Array([Vector2(-33,-23),Vector2(0,4),Vector2(33,-23)])
	b.draw_line(Vector2(-33,22),Vector2(-8,-2),Color("64503c")*tint,1.5,true)
	b.draw_line(Vector2(33,22),Vector2(8,-2),Color("64503c")*tint,1.5,true)
	b.draw_colored_polygon(fold,Color("dbc7a7")*tint)
	b.draw_polyline(fold,Color("533a2a")*tint,2,true)
	if f.unread(s):
		b.draw_circle(Vector2(0,4),7,T.RED*tint,true,-1,true)
		b.draw_arc(Vector2(0,4),5,PI,TAU,12,Color("e09f73")*tint,1.5,true)
	b.draw_set_transform(Vector2.ZERO)

static func has_port_message(flags:Dictionary) -> bool:
	return flags.has("reply") and flags.get("asked_port",false)

func _bubble(body:String,y:int,sent:=false,from:="阿莫斯") -> int:
	# 气泡按真实字宽收口，由换行后的高度放置下一条。发件人贴左，自己的话贴右。
	var width:=mini(407,ceili(T.FONT.get_multiline_string_size(body,0,-1,body_px).x)+31)
	var bubble:=_text(body,467-width if sent else 20,y,width,1,body_px,INK)
	var bg:=T.box(Color("24536b") if sent else Color("21323e"),Color.TRANSPARENT,0,14)
	bg.set_content_margin_all(15.)
	var compact:bool=T.large and p.arg=="" and has_port_message(f.flags)
	bg.content_margin_top=6. if compact else 8.
	bg.content_margin_bottom=6. if compact else 9.
	bubble.add_theme_stylebox_override("normal",bg)
	bubble.add_theme_constant_override("line_spacing",1)
	bubble.add_theme_constant_override("shadow_offset_y",1)
	bubble.accessibility_name=("老雷" if sent else from)+"　"+body
	bubble.size.y=bubble.get_minimum_size().y
	return ceili(bubble.get_rect().end.y)+(7 if compact else 12)

func _reply(title:String,cmd:String,bounds:Rect2) -> Button:
	var button:=_button(title,cmd,bounds)
	button.add_theme_stylebox_override("normal",T.box(Color(INK,.09)))
	return button

func _messages() -> void:
	if p.arg=="inbox":
		_inbox()
		return
	if p.arg.begins_with("letter:"):
		_letter(p.arg.get_slice(":",1))
		return
	if p.arg!="notices":
		_text("阿莫斯",21,53,186,52,body_px,INK)
	if p.arg=="opening":
		var at:=_bubble("昨晚打你电话，一直关机。旧街口那家店清仓，老板说废井后头的木箱随你挑。",128)
		at=_bubble("带个包，别又拿外套兜着。",at)
		_text("老雷　「就那一回，你倒记得牢。\n旧包缝好了，在二楼柜里。」",20,at+15,445,118,body_px,SUN)
		return
	if p.arg=="notices":
		_text("通知",21,62,265,52,body_px)
		var notes:=[]
		if f.flags.has("prints"): notes.append("收银台、薄柜蓝图各领一份。")
		if f.flags.has("port"): notes.append("已保存港口供货人   573-0914")
		var ready:int=f.deliveries.filter(func(row):return row.eta<=s.day.day).size()
		if ready: notes.append("配送箱到货 · %d 件"%ready)
		if ready<f.deliveries.size(): notes.append("另有 %d 件配送中。"%(f.deliveries.size()-ready))
		if s.market.debt>0: notes.append("待退款   %d G"%s.market.debt)
		if f.rank>=2 and s.market.events(s.day.day).has("strike") and f.deliveries.any(func(r):return r.kind in Stock.PORT and r.eta>s.day.day): notes.append("码头停工，港口货延误。")
		_text("还没有新消息。" if notes.is_empty() else ("\n" if T.large else "\n\n").join(notes),21,122,445,370,body_px,SEA)
		if Stock.local_open(s) and _has_order(): _button("查看送货单","page/supply_log",Rect2(17,509,454,70))
		return
	if f.flags.has("read_tip"): _button("旧短信","page/mail:opening",Rect2(200,53,142,51))
	_button("通知","page/mail:notices",Rect2(351,53,117,51))
	if s.day.day<2:
		_text("还没有短信。",22,137,435,59,body_px,SEA)
		return
	var y:=_bubble("听说你开店了？你那张嘴，能把客人留下？",111)
	if not f.flags.has("reply"):
		for i in 3:
			var option:=_reply(f.AMOS[i],"sms/"+str(i),Rect2(20,319+i*93,447,75))
			if i==0: option.set_meta("entry",true)
	else:
		y=_bubble(f.AMOS[int(f.flags.reply)],y,true)
		var replies:=["那会儿有几个回头客？","那你可得学会找零。","还是那副臭脾气。"]
		y=_bubble(replies[int(f.flags.reply)]+"缺货找旧街摊，送到柜上。",y)
		if has_port_message(f.flags):
			if f.flags.has("asked_port"): y=_bubble("成箱的货找谁？",y,true)
			_bubble("港口 573-0914，提我。",y)
			if not s.away(): _reply("拨打  573-0914","register_port/"+PORT_NUMBER,Rect2(18,519,451,66)).set_meta("entry",true)
		else:
			var can_buy:=Stock.local_open(s)
			if can_buy: _reply("旧街补货","page/local_stock",Rect2(18,519,194,66)).set_meta("entry",true)
			_reply("成箱的货找谁？","ask_port",Rect2(227,519,242,66) if can_buy else Rect2(18,519,451,66)).set_meta("entry",not can_buy)

func _inbox() -> void:
	var y:=67
	var n=s.neighbours
	for job in n.letters(s):
		var contact:String=n.sender(job)
		var status:String="未读" if n.unread(s,job) else n.subject(job)
		var b:=_reply(contact+"　·　"+status,"letter/"+job,Rect2(18,y,451,84))
		if n.unread(s,job): b.add_theme_color_override("font_color",SUN)
		y+=100
	_reply("阿莫斯　·　"+("未读" if f.amos_unread(s) else "旧街消息"),"page/mail:amos",Rect2(18,y,451,84))

func _letter(job:String) -> void:
	var n=s.neighbours
	if job not in n.letters(s): return
	var contact:String=n.sender(job)
	_text(contact,21,55,445,55,body_px,INK)
	var end:=_bubble(n.message(s,job),127,false,contact)
	if job=="foley" and n.tried(s) and not n.is_taken(s,job):
		_text("哐当——还真像。",22,end+8,443,60,body_px,SUN)
	if Stock.local_open(s):
		if job=="foley" and not n.tried(s):
			_reply("到店门口试拉一下","try_shutter",Rect2(18,505,451,75)).set_meta("entry",true)
		else:
			_reply("查看"+n.subject(job) if n.is_taken(s,job) else "了解"+n.subject(job),"neighbours/"+job,Rect2(18,505,451,75)).set_meta("entry",true)
	else:
		_text("回店打烊后再办。",22,511,443,58,body_px,SEA)

func _can_collect_rain() -> bool:
	for unit in s.facilities.units.values():
		if unit.plan!="rain" or unit.level<0 or unit.has("eta"): continue
		# 储槽能装两天的普通降雨。收纳、在途和满槽都接不了新水。
		var capacity:int=s.facilities.Catalog.recipe("catch",unit.tier).out.rainwater*1000
		if unit.batch.get("ml",0)<capacity: return true
	return false

func _journal() -> void:
	var season:String=["春","夏","秋","冬"][floori((s.day.day-1)/14.)%4]
	_text("%s季　%s　%d°C"%[season,s.weather_name(),s.day.outside],20,60,440,48,body_px)
	var entries:Array=s.day.log.duplicate()
	entries.reverse()
	var news:String=preload("res://ui/storefront.gd").FEED[(s.day.day-1)%4]
	if s.day.day in [13,14,15] and f.rank>=2:
		news="港务处通知，%s起停运。"%Relative.when(16,s.day.day)
		var deal:Dictionary=s.market.orders.get("coffee",s.market.offer(s))
		if deal.get("id")=="coffee":
			var pickup:=Relative.when(deal.due,s.day.day)
			if s.market.orders.has("coffee"): news+="\n已约好，%s来取 %d 袋咖啡。"%[pickup,deal.qty]
			else: news+="\n早班求购咖啡 %d 袋，%s取。"%[deal.qty,pickup]
	elif s.weather_name()=="酸雨": news="酸雨。露天种植和水处理暂停，集雨槽封闭。"
	elif s.weather_name()=="高温": news="饮料摊前排起了长队，净水也紧俏。"
	elif s.day.demand!="": news="街坊在找%s，店里的货架还放得下吗？"%s.inv.info(s.day.demand).name
	elif s.weather_name()=="晴天" and s.facilities.units.values().any(func(u):return u.level>0 and u.batch.get("left",0)>0 and u.batch.line in s.facilities.SUN_CROPS):
		news="日照充足，地上的作物长势好。"
	elif s.weather_name()=="浓雾": news="灯塔每隔一分钟响一次。堤上能见度很低。"
	elif s.weather_name() in ["雨天","暴雨"]:
		news="暴雨停渡。" if s.weather_name()=="暴雨" else "雨带经过旧城。"
		if _can_collect_rain(): news+="集雨槽可以接雨了。"
	var events:Dictionary=s.market.events(s.day.day)
	var active:Array=events.values().filter(func(e):return e.end>0 or e.start==s.day.day)
	if events.has("strike"):
		news="港口停工，新单预计%s到。"%Relative.when(Stock.arrival(s,["coffee"]),s.day.day) if f.rank>=2 else "港口停工。"
		if events.has("water"):
			news+="\n"+("食堂还差 %d 瓶水。"%(2-s.market.given) if s.market.given<2 else "食堂的水已收齐。")
	elif active and not (s.day.day in [13,14,15] and f.rank>=2):
		news=active.back().text
		if active.size()>1 and not p.large_type:
			var combined:String=active[0].text+"\n"+news
			if T.FONT.get_multiline_string_size(combined,0,443,body_px).y<=108: news=combined
	_text(news,21,117,443,108,body_px,SEA)
	# 新闻已经占了一行，下方留给另一件事。完整的记录仍可在手记查看。
	var prefix:="第%d日 · "%s.day.day
	for i in range(entries.size()-1,-1,-1):
		var note:String=entries[i]
		if note.ends_with("断桥延误。明后两天食堂还差两瓶水。"):
			entries.remove_at(i)
			continue
		if events.has("strike"):
			var story:=note.substr(note.find(" · ")+3)
			if story==events.strike.text or (events.has("water") and (story==events.water.text or story.begins_with("断桥延误"))):
				entries.remove_at(i)
				continue
		if not note.begins_with(prefix): continue
		var body:=note.trim_prefix(prefix)
		if body in news or (body.begins_with(s.weather_name()+" · ") and (not active or "集雨量翻倍" in body or "品质提升" in body)):
			entries.remove_at(i)
	var index:=clampi(int(p.arg),0,maxi(0,entries.size()-1))
	if not entries.is_empty():
		_text(preload("res://core/stock_text.gd").source(entries[index]),22,241,445,132,body_px)
		if index<entries.size()-1: _button("前一条","page/bulletin:"+str(index+1),Rect2(18,375,216,52))
		if index>0: _button("后一条","page/bulletin:"+str(index-1),Rect2(251,375,216,52))
	if f.flags.has("lost"):
		var clue:String=s.records.counter.shades_clue(s)
		_text("墨镜   "+clue,22,443,443,53,body_px,SEA)
	_button("翻阅手记","journal",Rect2(18,510,450,64))

func _rank() -> void:
	_text(s.trade.LEVELS[f.rank],21,79,446,37,body_px)
	_text(T.money(s.day.cash)+"    "+("尚未开门" if s.day.shop=="fresh" else "今天接待 %d 人"%s.trade.served),21,114,442,36,body_px,SUN)
	var rates=preload("res://shop/street_prices.gd")
	var display:String="主柜散客多付 %d%%"%rates.display_rate(f.rank)
	if f.rank<7:
		var next:String=["","批量订货、横向扩建","沿海货运、屋顶与地下室","三楼、两港联运","驻店买手","后院、三港联运","三港争旗"][f.rank]
		_text("扩店后　"+next,22,150,441,36,body_px,SEA)
		display+="→%d%%"%rates.display_rate(f.rank+1)
	_text(display+"（饮品除外）",22,186,445,34,detail_px,SEA)
	if f.rank>=2 and s.day.shop!="open": _button("建筑扩建","shop/expand",Rect2(17,303,218,58))
	if Growth.allows(s,"management") and s.day.shop!="open": _button("经营管理","page/management",Rect2(252,303,218,58) if f.rank>=2 else Rect2(17,303,454,58))
	if f.rank<7:
		var cost:int=f.COST[f.rank+1]
		if s.day.cash>=cost:
			_button("扩成%s   −%d G"%[s.trade.LEVELS[f.rank+1],cost],"upgrade_shop/"+str(f.rank),Rect2(17,222,454,69))
		else:
			_text("扩店要 %s　还差 %s"%[T.money(cost),T.money(cost-s.day.cash)],22,222,441,69,body_px,SUN)
	var offer:Dictionary=s.inv.bag_offer()
	_text("随身包   ·   上限 %d kg"%(s.inv.limit()/1000),21,361,440,63,body_px,SEA)
	if not offer.is_empty():
		if s.day.cash>=offer.price:
			_button("%s   %d kg   −%d G"%[offer.name,offer.kg,offer.price],"upgrade_pack/"+str(s.inv.bag_tier),Rect2(17,454,454,69))
		else:
			_text("%s · %d kg　要 %s"%[offer.name,offer.kg,T.money(offer.price)],22,454,441,69,body_px,SEA)

	if s.coast.available(s): _button(("取回程货" if s.coast.receipt else "沿海货运") if f.rank>=3 else "街坊生意","coast",Rect2(17,531,454,59),f.rank>=3)

func _local_stock() -> void:
	_text("现送到售货区",20,55,235,52,body_px,SEA)
	_text(T.money(s.day.cash),248,55,217,52,body_px,SUN,2)
	var recent:String=p.get_meta("local_item","")
	var blocked:=""
	var purchasable:=false
	var available:=false
	var y:=131
	for kind in Stock.LOCAL:
		var spec:Dictionary=Stock.LOCAL[kind]
		var left:=Stock.local_left(s,kind)
		var name:String=s.inv.info(kind).name
		_item_icon(kind,15,y+12,58)
		var title:String="饮用水 500 mL" if kind=="water" else name
		_text(title,78,y,211,45,body_px)
		var availability:="今日余 %d"%left
		if kind=="water": availability+=" 已检≥60"
		if left>0: _text(availability,78,y+43,211,34,detail_px,SEA)
		var shortfall:int=spec.cost-s.day.cash
		var caption:="进一件 "+T.money(-spec.cost)
		var no_space:bool=left>0 and shortfall<=0 and Stock.stock_bin(s,kind)==""
		available=available or left>0
		var reason:=Plan.buy_error(p,kind,true)
		if reason!="": caption=reason
		elif left==0: caption="今日售罄"
		elif shortfall>0: caption=T.money(spec.cost)+"\n还差 "+T.money(shortfall)
		elif no_space:
			caption=T.money(spec.cost)+"\n柜里放不下"
			if blocked=="": blocked=kind
		else: purchasable=true
		var cmd:="local_buy/%s:%d:%d"%[kind,s.day.day,left]
		var button:=_button(caption,cmd,Rect2(290,y+1,182,81))
		button.accessibility_name=title+"　"+availability+"　"+caption
		button.disabled=reason!="" or left==0 or shortfall>0 or no_space
		if not button.disabled and (kind==recent or recent=="" and p.has_meta("sourcing_order") and p.get_meta("sourcing_kind","")==kind): button.set_meta("entry",true)
		y+=100
	p.set_meta("no_space_kind",blocked)
	if blocked!="" and Stock.private_bins(s):
		_button("到理货台恢复副柜售货","go_stock/till",Rect2(19,530,449,60),true)
	elif blocked!="" and not purchasable:
		_text("副柜放不下，先卖掉一些存货。",20,530,447,60,body_px,SUN,1)
	elif available and not purchasable and s.inv.owned().any(func(it):return s.inv.sellable(it)):
		_text("先卖几件手里的货，回点本。",20,530,447,60,body_px,SUN,1)
	elif recent in Stock.LOCAL:
		_text(s.inv.info(recent).name+"已送到售货区",22,538,443,48,body_px,SEA,1)
	elif not f.flags.has("local_purchases") and f.rank==1 and not f.flags.get("sale_days",0):
		_text("旧街摊　「阿莫斯打过招呼了。」",20,530,447,60,detail_px,SEA,1)

func _has_order()->bool:
	return not f.deliveries.is_empty() or s.facilities.units.values().any(func(u):return u.has("eta"))

func _suppliers() -> void:
	if f.stage!="trading" or f.rank<2:
		_shop()
		return
	var basket:Array=p.get_meta("cart",[])
	var full:bool=basket.size()+f.deliveries.size()>=Stock.LIMIT
	var ready:bool=f.deliveries.any(func(row):return row.eta<=s.day.day)
	# 商品目录跨所有商号，清单和运单只有在有内容时才出现。
	var catalog:=_button("","supplier/all",Rect2(15,55,165,55))
	catalog.accessibility_name="商品目录"
	_text("商品目录",62,55,122,55,body_px)
	catalog.draw.connect(func():
		for x in [13,28]:
			for y in [20,35]: catalog.draw_rect(Rect2(x-6,y-6,11,11),LIGHT,false,2.)
	)
	if basket:
		_button("清单 %d"%basket.size(),"page/cart",Rect2(183,55,136,55),not ready).set_meta("entry",not ready)
	if _has_order():
		var log:=_button("到货了" if ready else "已订购","page/supply_log",Rect2(326,55,143,55),ready)
		if ready: log.set_meta("entry",true)
	var y:=121
	var vendors:=[]
	for i in SOURCES.size():
		if Stock.allowed(s,SOURCES.values()[i].front()): vendors.append(i)
	# 联系人位置固定。只让光标指向的商号报价，拼单按整箱最慢的那件算。
	var due:=_text("",23,536,200,54,body_px,INK)
	var fee:=_text("",210,536,258,54,body_px,SEA,2)
	if full:
		_text(Stock.limit_hint(s),20,530,447,66,detail_px,ALERT,1)
	var pitch:=(520-y)/maxi(1,vendors.size())
	for i in vendors:
		var vendor:String=SOURCES.keys()[i]
		var b:=_button("","supplier/"+str(i),Rect2(16,y,455,pitch-3))
		b.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
		b.draw.connect(_merchant_sign.bind(b,i))
		var nameplate:=_text(vendor,94,y,330,pitch-3,body_px)
		var eta:=""
		var cost:=""
		if not full:
			eta="预计%s到"%Relative.when(Stock.arrival(s,basket+[SOURCES.values()[i].front()]),s.day.day)
			cost=("拼箱运费只收 %d G" if f.supply_serial==0 else "运费 %d G")%Stock.FREIGHT
		b.accessibility_name=vendor+"　"+eta+"　"+cost
		b.focus_entered.connect(_quote.bind(nameplate,due,fee,eta,cost,true))
		b.focus_exited.connect(_quote.bind(nameplate,due,fee,"","",false))
		if i==vendors.front() and not ready and not basket: b.set_meta("entry",true)
		y+=pitch

func _quote(nameplate:Label,due:Label,fee:Label,eta:String,cost:String,hot:bool) -> void:
	nameplate.add_theme_color_override("font_color",INK if hot else Color("d1e0e9"))
	due.text=eta
	fee.text=cost

func _merchant_sign(b:Button,i:int) -> void:
	# 各家在通讯簿里留下的门头记号。选中时随商号一起点亮。
	var hot:=b.has_focus()
	var ink:=LIGHT if hot else SEA
	var center:=Vector2(39,b.size.y*.5)
	if hot: T.pointer(b,Vector2(b.size.x-21,center.y),ink,5.)
	b.draw_set_transform(center)
	match i:
		0: # 港口联合批发，锚
			b.draw_circle(Vector2(0,-14),4.5,ink,false,3.,true)
			b.draw_line(Vector2(0,-10),Vector2(0,17),ink,4.,true)
			b.draw_line(Vector2(-10,-5),Vector2(10,-5),ink,3.,true)
			b.draw_arc(Vector2.ZERO,16,.18,PI-.18,20,ink,3.,true)
			for x in [-15,15]:
				b.draw_colored_polygon([Vector2(x,0),Vector2(x-5,8),Vector2(x+5,8)],ink)
		1: # 七号码头的舱号
			b.draw_rect(Rect2(-16,-16,32,32),ink,false,3.)
			b.draw_polyline([Vector2(-8,-9),Vector2(7,-9),Vector2(-2,10)],ink,4.,true)
			b.draw_line(Vector2(-5,0),Vector2(8,0),ink,2.,true)
		2: # 旧城电器，示波线
			b.draw_circle(Vector2.ZERO,15,ink,false,2.4,true)
			b.draw_polyline([Vector2(-20,0),Vector2(-7,0),Vector2(-3,-8),Vector2(3,8),Vector2(7,0),Vector2(20,0)],ink,3.2,true)
		3: # 温室，麦穗
			b.draw_line(Vector2(0,-6),Vector2(0,19),ink,2.5,true)
			b.draw_colored_polygon([Vector2(0,-20),Vector2(4,-12),Vector2(0,-7),Vector2(-4,-12)],ink)
			for x in [-1,1]:
				for h in [-3,6,15]:
					b.draw_colored_polygon([Vector2(0,h),Vector2(11*x,h-6),Vector2(12*x,h-12),Vector2(4*x,h-8)],ink)
		4: # 旧街裁缝剪
			for x in [-1,1]:
				b.draw_circle(Vector2(x*8,11),5.6,ink,false,3.,true)
				b.draw_line(Vector2(x*5,7),Vector2(-x*10,-16),ink,3.4,true)
		5: # 供货人的货船
			b.draw_colored_polygon([Vector2(-18,2),Vector2(18,2),Vector2(10,11),Vector2(-10,11)],ink)
			b.draw_rect(Rect2(-11,-7,17,9),ink,false,2.5)
			b.draw_line(Vector2(-5,-8),Vector2(-5,-15),ink,4.)
			b.draw_line(Vector2(-17,16),Vector2(17,16),ink,2.)
	b.draw_set_transform(Vector2.ZERO)

func _shop() -> void:
	if f.stage!="trading":
		for i in 2:
			var y:=116+i*116
			_item_icon("electronic" if i==0 else "metal",26,y,88)
			_text("收银台" if i==0 else "薄柜",139,y,320,47,body_px)
			_text("短木板、旧电子零件" if i==0 else "短木板、金属零件",139,y+50,326,42,body_px,SEA)
		if f.stage=="setup" and not f.flags.has("prints"): _button("领取两张蓝图   ·   0 G","lesson/prints",Rect2(18,421,450,77),true)
		else: _text("已领取" if f.flags.has("prints") else "回店后可以领取。",23,416,426,84,body_px,SEA,1)
		return
	if p.page=="supply_log":
		_manifest()
		return
	var vendor:int=p.get_meta("supplier_index",-1)
	var rows:Array=SOURCES.values()[vendor] if vendor>=0 and vendor<SOURCES.size() else Stock.STOCK.keys()
	rows=rows.filter(func(kind):return Stock.allowed(s,kind))
	var basket:Array=p.get_meta("cart",[])
	var pages:=maxi(1,ceili(rows.size()/5.))
	var index:=clampi(int(p.arg),0,pages-1)
	var full:bool=basket.size()+f.deliveries.size()>=Stock.LIMIT
	if full:
		_text(Stock.limit_hint(s),17,48,304,65,detail_px,SUN)
		if basket: _button("改清单","page/cart",Rect2(324,55,146,50),true)
		else: _button("查运单","page/supply_log",Rect2(324,55,146,50),true)
	else:
		_text(T.money(s.day.cash),17,52,159,57,body_px,SUN)
		if _has_order(): _button("已订购","page/supply_log",Rect2(178,56,133,50))
		if basket: _button("清单 %d"%basket.size(),"page/cart",Rect2(324,56,146,50),true)
	var visible_rows:=rows.slice(index*5,index*5+5)
	var dates:={}
	var limits:={}
	for kind in visible_rows:
		dates[Stock.arrival(s,basket+[kind])]=true
		limits[Stock.remaining(s,kind)-basket.count(kind)]=true
	var shared_limit:bool=not full and not _has_order() and visible_rows.size()>1 and limits.size()==1 and limits.keys()[0]>0
	if shared_limit: _text("每样余 %d"%limits.keys()[0],178,56,133,50,detail_px,SEA,1)
	var common:bool=not full and dates.size()==1
	if common:
		_text("预计%s到"%Relative.when(dates.keys()[0],s.day.day),121,533,245,54,body_px,SEA,1)
	var focus_item:=false
	for n in visible_rows.size():
		var kind:String=visible_rows[n]
		var y:=120+n*81
		var title:=Stock.title(s,kind)
		var qty:=basket.count(kind)
		var left:=maxi(0,Stock.remaining(s,kind)-qty)
		var note:="未检" if kind in Stock.Goods.WATER else ""
		if not shared_limit: note+=(" · 余%d" if note else "今日余 %d")%left
		if not full and left>0 and not common:
			note+=(" · " if note else "")+"%s到"%Relative.when(Stock.arrival(s,basket+[kind]),s.day.day)
		_product(kind,title,y,note!="")
		if qty: _text("已选 %d"%qty,312,y+43,146,34,detail_px,SEA,2)
		if T.FONT.get_string_size(note,0,-1,detail_px).x>225: note=note.replace("今日","").replace(" ","")
		if note: _text(note,78,y+38,231,35,detail_px,SEA)
		if shared_limit: note+=" 今日余 %d"%left
		var b:=_button(T.money(Stock.STOCK[kind])+"  ＋","add_cart/"+kind,Rect2(310,y if qty else y+6,159,48 if qty else 60))
		var reason:=Stock.add_error(s,basket,kind)
		if reason=="": reason=Plan.buy_error(p,kind,false)
		if reason!="" and reason.length()<=6: b.text=reason
		elif reason!="": b.text=T.money(Stock.STOCK[kind])
		b.disabled=reason!=""
		b.tooltip_text=reason if b.disabled else note+"　"+s.facilities.tracked_hint(s,kind)
		b.accessibility_name=("加入清单 " if reason=="" else reason+" ")+title+" "+T.money(Stock.STOCK[kind])+"　"+note
		if qty: b.accessibility_name+="　已选 %d 件"%qty
		if common: b.accessibility_name+="　预计%s到"%Relative.when(dates.keys()[0],s.day.day)
		var target:String=p.get_meta("sourcing_kind","") if p.has_meta("sourcing_order") else ""
		if kind==target: b.add_theme_color_override("font_color",SUN)
		if not b.disabled and not focus_item and (target=="" or kind==target):
			b.set_meta("entry",true)
			focus_item=true
	_supply_pages(index,pages,common)

func _item_icon(kind:String,x:int,y:int,side:int) -> void:
	var icon:=Control.new()
	screen.add_child(icon)
	icon.position=Vector2(x,y)
	icon.mouse_filter=MOUSE_FILTER_IGNORE
	icon.draw.connect(func(): Icons.draw_item(icon,kind,Rect2(0,0,side,side)))

func _product(kind:String,title:String,y:int,detail:=true) -> void:
	_item_icon(kind,16,y+10,50)
	_text(title,78,y,230,40 if detail else 72,body_px)

func _manifest() -> void:
	var units:Array=s.facilities.units.values()
	var incoming:=units.any(func(u):return u.has("eta") and u.eta<=s.day.day)
	if f.rank>=2: _button("去订购","page/suppliers",Rect2(17,55,196,52))
	if units.any(func(u):return u.level<0 and not u.has("eta")):
		_button("收起的设备","shop/stored",Rect2(248,55,220,52))
	if s.facilities.known: _button("已有图纸","shop/unlocked",Rect2(17,449,219,59))
	if incoming: _button("摆放新设备","shop/pending",Rect2(249,449,218,59))
	elif units.any(func(u):return u.level>=0): _button("店内设备","shop/owned",Rect2(249,449,218,59))
	if f.deliveries.is_empty():
		_text("新家具到了。" if incoming else ("家具还在路上。" if units.any(func(u):return u.has("eta")) else "没有待收的货。"),21,190,426,58,body_px)
		return
	# 付款回执只说最近这一箱。到货后只列配送箱里真的能领到的东西。
	var receipt:int=int(p.arg.get_slice(":",1)) if p.arg.begins_with("paid:") else 0
	var paid:Array=f.deliveries.filter(func(row):return row.get("order",0)==receipt and row.eta>s.day.day) if receipt else []
	if paid:
		_transit("下单成功",paid.size(),paid[0].eta)
		return
	var groups:={}
	var ready:=0
	var next:int=f.deliveries[0].eta
	for row in f.deliveries:
		next=mini(next,row.eta)
		if row.eta>s.day.day: continue
		var key:="%d/%s"%[row.order,row.kind]
		if key not in groups: groups[key]={"row":row,"qty":0}
		groups[key].qty+=1
		ready+=1
	if not ready:
		var count:int=f.deliveries.filter(func(row):return row.eta==next).size()
		_transit("下一批" if count<f.deliveries.size() else "已订购",count,next)
		return
	_text("已到货 %d 件"%ready,20,122,189,64,body_px,SEA)
	var collect:=_button("去一楼配送箱取货","go_stock/delivery",Rect2(218,122,251,64),true)
	collect.set_meta("entry",true)
	if p.arg=="": collect.grab_focus()
	var rows:=groups.values()
	rows.sort_custom(func(a,b):return a.row.eta<b.row.eta)
	var pages:=ceili(rows.size()/3.)
	var index:=clampi(int(p.arg),0,pages-1)
	for n in mini(3,rows.size()-index*3):
		var group:Dictionary=rows[index*3+n]
		var row:Dictionary=group.row
		var y:=193+n*81
		_product(row.kind,Stock.title(s,row.kind),y)
		_text("%d 件 · %s / 件"%[group.qty,T.money(row.cost)],78,y+38,220,40,body_px,SEA)
		if Stock.Goods.factor(Stock.preview(s,row))<=0:
			_text("已变质",299,y,168,66,body_px,ALERT,2)
	if pages>1: _supply_pages(index,pages)

func _transit(label:String,count:int,eta:int)->void:
	_item_icon("crate",194,121,99)
	_text("%s  ·  %d 件"%[label,count],20,233,447,52,body_px,INK,1)
	_text("预计%s到"%Relative.when(eta,s.day.day),20,293,447,66,body_px,SUN,1)
	_text("送至一楼右侧配送箱",20,365,447,50,body_px,SEA,1)

func _supply_pages(index:int,page_count:int,has_eta:=false) -> void:
	if page_count<=1: return
	if index>0: _button("上一页","page/"+p.page+":"+str(index-1),Rect2(17,536,127,53))
	if index<page_count-1: _button("下一页","page/"+p.page+":"+str(index+1),Rect2(342,536,127,53))
	if not has_eta: _text("%d / %d"%[index+1,page_count],146,530,194,62,detail_px,SEA,1)

func _cart() -> void:
	var basket:Array=p.get_meta("cart",[])
	var groups:={}
	for kind in basket:
		groups[kind]=int(groups.get(kind,0))+1
	var names:=groups.keys()
	var last:=maxi(0,ceili(names.size()/4.)-1)
	var index:=clampi(int(p.arg),0,last)
	var subtotal:=Stock.cost(basket)
	var total:=subtotal+Stock.FREIGHT
	var missing:=maxi(0,total-s.day.cash)
	var switch_local:bool=basket and missing>0 and not basket.any(func(k):return Stock.STOCK[k]+Stock.FREIGHT<=s.day.cash) and _local_affordable()
	if last:
		if index>0: _button("〈","page/cart:"+str(index-1),Rect2(16,54,52,52)).accessibility_name="上一页"
		if index<last: _button("〉","page/cart:"+str(index+1),Rect2(131,54,52,52)).accessibility_name="下一页"
		_text("%d/%d"%[index+1,last+1],68,54,63,52,detail_px,SEA,1)
		if switch_local: _button("旧街现货","page/local_stock",Rect2(188,54,127,52),true)
	elif switch_local:
		_button("改看旧街现货","page/local_stock",Rect2(14,55,217,56),true)
	else:
		_button("继续选购","page/supply:"+str(p.get_meta("catalog_page",0)),Rect2(16,55,168,56))
	_text(T.money(s.day.cash),317,56,150,54,body_px,SUN,2)
	if basket.is_empty():
		_text("还没选货。",21,173,423,56,body_px,SEA)
		return
	var issue:=Stock.cart_error(s,basket)
	var reduce:Button
	for n in mini(4,names.size()-index*4):
		var kind:String=names[index*4+n]
		var y:=116+n*71
		var title:=Stock.title(s,kind)
		var qty:int=groups[kind]
		_item_icon(kind,17,y+7,49)
		_text(title,77,y,224,37,body_px)
		var amount:=T.money(qty*Stock.STOCK[kind])
		_text(amount,77,y+36,224,35,body_px,SEA)
		var minus:=_button("−" if qty>1 else "×","remove_cart/"+kind,Rect2(305,y,57,58))
		minus.accessibility_name=("减少一件" if qty>1 else "移除")+title
		minus.tooltip_text=minus.accessibility_name
		minus.accessibility_description="%d 件，%s"%[qty,amount]
		if qty>Stock.remaining(s,kind) or (not reduce and missing and not switch_local and basket.size()>1 and Stock.STOCK[kind]>=missing):
			reduce=minus
		_text(str(qty),362,y,49,58,body_px,INK,1)
		var plus:=_button("＋","add_cart/"+kind,Rect2(410,y,60,58))
		plus.accessibility_name="再加一件"+title
		plus.accessibility_description=minus.accessibility_description
		plus.tooltip_text=Stock.add_error(s,basket,kind)
		if plus.tooltip_text=="": plus.tooltip_text=Plan.buy_error(p,kind,false)
		plus.disabled=plus.tooltip_text!=""
		if plus.disabled: plus.accessibility_name=title+" "+plus.tooltip_text
	if reduce: reduce.set_meta("entry",true)
	var eta:=Stock.arrival(s,basket)
	var delayed:bool=basket.any(func(k):return k in Stock.PORT) and eta>Stock.arrival(s,basket.filter(func(k):return k not in Stock.PORT))
	var due:=("停运延误，" if delayed else "")+"预计%s到"%Relative.when(eta,s.day.day)
	var fees:="货款 %s　运费 %s"%[T.money(subtotal),T.money(Stock.FREIGHT)]
	if delayed:
		_text(due,19,402,449,41,body_px,ALERT,1)
		_text("一楼配送箱",19,443,449,33,detail_px,SEA,1)
		_text(fees,19,476,449,41,body_px,INK,1)
	else:
		_text(due+" · 一楼配送箱",19,405,449,47,body_px,INK,1)
		_text(fees,19,457,449,45,body_px,SEA,1)
	var title:="还差 %s    合计 %s"%[T.money(missing),T.money(total)] if missing else "确认订购    %d 件    %s"%[basket.size(),T.money(-total)]
	if issue!="": title=issue
	var pay:=_button(title,"checkout/"+str(f.supply_serial),Rect2(18,524,451,64),not missing and issue=="")
	pay.disabled=missing>0 or issue!=""
	if pay.disabled: pay.add_theme_color_override("font_disabled_color",ALERT)

func _local_affordable() -> bool:
	for kind in Stock.LOCAL:
		if Stock.local_left(s,kind)>0 and Stock.LOCAL[kind].cost<=s.day.cash and Stock.stock_bin(s,kind)!="": return true
	return false

func _caller(contact:String,code:String) -> void:
	var icon:=Control.new()
	screen.add_child(icon)
	icon.mouse_filter=MOUSE_FILTER_IGNORE
	icon.draw.connect(_receiver.bind(icon,Vector2(65,113),Color.WHITE))
	_text(contact,119,57,348,62,body_px,INK)
	_text(code,120,112,348,49,body_px,SEA)

func _dial() -> void:
	digits=p.arg
	if digits==PORT_NUMBER and f.flags.has("port"):
		_caller("港口供货人","573-0914")
		if s.day.shop=="open":
			_text("有客人在吧？打烊了再给我打过来。",21,204,438,166,body_px)
		elif f.rank>=2 and f.supply_serial==0:
			_text("头回拿货吧？几家的货凑一箱，运费收 %d G。到了就搁你一楼右边。"%Stock.FREIGHT,21,184,438,189,body_px)
		elif f.rank>=2:
			_text("老雷？码头这边的货都挂在订购栏，缺什么就去挑。",21,204,438,166,body_px)
		else:
			_text("走船光运费就得 %d G。先去旧街摊拿几件吧。等你扩成%s，我再给你发整箱。"%[Stock.FREIGHT,s.trade.LEVELS[2]],21,174,443,208,body_px)
		if Stock.local_open(s):
			if f.rank>=4: _button("查看供货","supplier/5",Rect2(18,404,450,70),true)
			elif f.rank>=2: _button("查看供应商","page/suppliers",Rect2(18,404,450,70),true)
			elif Growth.allows(s,"upgrade"): _button("看看扩店条件","page/shop_rank",Rect2(18,404,450,70),true)
			else: _button("旧街补货","page/local_stock",Rect2(18,404,450,70),true)
		_button("挂断","phone",Rect2(18,515,450,65))
		return
	if Phone.contacts().has(digits):
		var who:Dictionary=Phone.contacts()[digits]
		_caller(SOURCES.keys()[int(digits)-1] if digits in ["01","02","03","04"] else who.name,digits)
		var line:String=who.line
		if f.rank==1:
			line="只进一两件？我给你转旧街摊吧。" if digits=="01" else "等你铺子做大点，咱们再谈供货。"
		elif digits in ["01","02","03","04"]:
			if digits=="02": line="螺丝和铁管都有。缺哪样，挑好了我给你装箱。"
			if f.supply_serial==0: line="老雷，货单发你手机了。几家拼一箱，运费一共 %d G。"%Stock.FREIGHT
		if s.day.shop=="open": line="先招呼客人吧，等你打烊再说。"
		_text(line,21,175,438,177,body_px,INK)
		if s.day.shop=="open":
			_button("挂断","phone",Rect2(18,515,450,65))
			return
		if f.rank>=2 and digits in ["01","02","03","04"]:
			_button("查看供货","supplier/"+str(int(digits)-1),Rect2(18,404,450,70),true)
		elif digits=="05" and f.rank>=2:
			_button("查看船期和托运柜","market/freight",Rect2(18,404,450,70),true)
		elif digits=="01" and Stock.local_open(s):
			_button("旧街补货","page/local_stock",Rect2(18,404,450,70),true)
		elif f.rank==1 and Growth.allows(s,"upgrade"):
			_button("看看扩店条件","page/shop_rank",Rect2(18,404,450,70),true)
		_button("挂断","phone",Rect2(18,515,450,65))
		return
	number=_text("输入号码",19,56,449,62,body_px,SEA,1)
	if f.flags.has("port") or s.trade.clues.has("number") or has_port_message(f.flags):
		_button("港口供货人 573-0914","pad:"+PORT_NUMBER,Rect2(13,56,294,56))
		number.position.x=312
		number.size.x=167
	for i in (5 if f.rank>=2 else 0):
		var code:="0"+str(i+1)
		var b:=_button(SOURCES.keys()[i] if i<4 else str(Phone.contacts()[code].name),"pad:"+code,Rect2(15,127+i*70,263,62))
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.accessibility_name=b.text
	for i in 12:
		var key:String="123456789*0#"[i]
		var wide:bool=f.rank<2
		var b:=_button(key,"pad:"+key,Rect2((20 if wide else 286)+(152 if wide else 64)*(i%3),127+floori(i/3.)*94,142 if wide else 59,86))
		b.add_theme_stylebox_override("normal",T.box(Color(INK,.068)))
	_button("拨打","pad:#",Rect2(17,519,215,65),true)
	_button("清空","pad:clear",Rect2(249,519,218,65))

func _press(value:String) -> void:
	p.sound.cue("dial")
	if value=="#":
		if Phone.contacts().has(digits) and digits!="06": p.command.emit("phone/"+digits)
		elif digits==PORT_NUMBER: p.command.emit("register_port/"+digits)
		else: number.text="查无此号"; digits=""
		return
	if value=="clear": digits=""
	elif value=="*": digits=digits.left(-1)
	elif value.length()>1: digits=value
	else: digits=("" if digits.length()>=7 else digits)+value
	number.text=digits+"  _" if digits else "输入号码"

func _cancel_move() -> void:
	moving=false
	bezel.position=_original

func _notification(what:int) -> void:
	if moving and what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]: _cancel_move()

func _input(ev:InputEvent) -> void:
	if not is_visible_in_tree(): return
	if ev is InputEventKey and ev.pressed: _key_hint=true
	elif ev is InputEventMouseMotion: _key_hint=false
	if moving and ev is InputEventKey and ev.pressed:
		if ev.keycode==KEY_ESCAPE: _cancel_move()
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
		get_viewport().set_input_as_handled()
		if moving:
			_cancel_move()
			return
		p.command.emit("back")
		return
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT:
		if p.page=="local_stock" and ev.pressed and ev.double_click and screen.get_global_rect().has_point(ev.position):
			get_viewport().set_input_as_handled()
			return
		if ev.pressed and Rect2(80,27,453,70).has_point(ev.position-bezel.position):
			if _slide and _slide.is_running():
				_slide.kill()
				bezel.modulate.a=1.
			if ev.double_click:
				bezel.position=DEFAULT_AT
				Motion.store(s.inv.window_layout,"phone/body",bezel)
			else:
				moving=true
				_original=bezel.position.clamp(Vector2.ZERO,MAX_AT)
				grab=ev.position-bezel.position
			get_viewport().set_input_as_handled()
		elif not ev.pressed and moving:
			moving=false
			bezel.position=(ev.position-grab).clamp(Vector2.ZERO,MAX_AT)
			Motion.store(s.inv.window_layout,"phone/body",bezel)
			get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseMotion and moving:
		bezel.position=(ev.position-grab).clamp(Vector2.ZERO,MAX_AT)
		get_viewport().set_input_as_handled()
		return
	if not ev is InputEventKey or not ev.pressed or ev.echo: return
	var viewport:=get_viewport()
	var k:int=ev.keycode
	if p.page=="mobile" and k in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN] and not buttons.is_empty():
		# 从末行继续向下能到撤回、唱片匣和机身按键。离开图标区后沿用面板导航。
		var index:int=p._choices.find(viewport.gui_get_focus_owner())
		if index>=buttons.size() or p._choices[index] not in buttons: return
		if index<0: buttons.front().grab_focus()
		elif k==KEY_DOWN: p._choices[mini(index+columns,buttons.size())].grab_focus()
		elif k==KEY_UP: p._choices[index-columns if index>=columns else -1].grab_focus()
		else: buttons[posmod(index+(-1 if k==KEY_LEFT else 1),buttons.size())].grab_focus()
	elif p.page=="phone" and number:
		if k in [KEY_ENTER,KEY_KP_ENTER] and viewport.gui_get_focus_owner() in bezel.get_children(): return
		if ev.unicode==35: _press("#")
		elif ev.unicode==42: _press("*")
		elif k>=KEY_0 and k<=KEY_9: _press(str(k-KEY_0))
		elif k>=KEY_KP_0 and k<=KEY_KP_9: _press(str(k-KEY_KP_0))
		elif k in [KEY_BACKSPACE,KEY_ASTERISK,KEY_KP_MULTIPLY]: _press("*")
		elif k in [KEY_NUMBERSIGN,KEY_KP_ENTER,KEY_ENTER] and not digits.is_empty(): _press("#")
		else: return
	else: return
	viewport.set_input_as_handled()
