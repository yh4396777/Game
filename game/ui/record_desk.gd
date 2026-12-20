extends Control
const T=preload("res://ui/theme.gd")
const Stock=preload("res://core/stock_text.gd")
const Beat=preload("res://raid/record_beats.gd")
const VIEW:=Rect2(38,126,986,576)
var host
var s
var r
var page:="deck"
var view:SubViewportContainer
var model
var controls:Control
var sound:AudioStreamPlayer
var key:="boat"
var gear:=""
var draft:=[]
var old:=[]
var notes:=""
var stage:=0
var replay:=0
var inputs:=[]
var step:=0
var delay:=0.
var free_play:=false
var initial_room:=false
var drag:=false
var allowed:=[]
var focus_btn:Button
var original_focus:Control
var hidden_overlays:=[]
var first_row:=0
var selected:={}
var _shown_record:={}

func setup(main) -> void:
	host=main
	size=Vector2(1600,900)
	z_index=6
	mouse_filter=MOUSE_FILTER_STOP
	theme=T.controls()
	hide()
	sound=AudioStreamPlayer.new()
	sound.bus=&"HarborMotion"
	add_child(sound)
	sound.finished.connect(func():
		if model: model.playing=false)
	controls=Control.new()
	controls.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(controls)

func open() -> void:
	if visible: return
	_shown_record={}
	s=host.s
	r=s.records
	original_focus=get_viewport().gui_get_focus_owner()
	if host.has_method("_sync"):
		for element in [host.hud,host.notice]:
			if element.visible:
				hidden_overlays.append(element)
				element.hide()
	r.arrive(s)
	old=r.pair(s)
	draft=old.duplicate()
	key="boat"
	for track:String in Beat.TITLE:
		if r.owns(s,track):
			key=track
			break
	if draft.is_empty():
		for track:String in ["boat","night","seat"]:
			if r.owns(s,track) and draft.size()<2: draft.append(track)
	gear=""
	_cycle()
	notes=""
	drag=false
	page="port" if s.away() else ("deck" if r.machine(s) and r.owns(s,key) else "shop")
	if r.counter.near(s):
		page="broker"
		first_row=0
		selected={}
	show()
	move_to_front()
	_refresh()

func close() -> void:
	if not visible: return
	sound.stop()
	hide()
	_dispose()
	for element in hidden_overlays:
		if element!=host.notice: element.show()
	hidden_overlays.clear()
	if host.has_method("_sync"):
		host._sync(true)
		host.checkpoint()
	if is_instance_valid(original_focus) and original_focus.is_visible_in_tree(): original_focus.grab_focus()
	host.queue_redraw()

func _dispose() -> void:
	if view:
		view.hide()
		view.queue_free()
		view=null
		model=null

func _cycle() -> void:
	var ids:=[]
	for it in s.inv.owned():
		if it.kind in ["flashlight","star_tide","star_night","star_legacy"] and it.get("order","")=="": ids.append(it.id)
	gear="" if ids.is_empty() else ids[(ids.find(gear)+1)%ids.size()]
	if model: _gear()

func _gear() -> void:
	model.equipment(s.inv.items.get(gear,{}).get("kind","").begins_with("star"),r.flags.has("trim") and r.selected=="jade")

func _viewer() -> void:
	if view: return
	view=SubViewportContainer.new()
	view.position=VIEW.position
	view.size=VIEW.size
	view.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(view)
	move_child(view,0)
	var vp:=SubViewport.new()
	vp.size=Vector2i(VIEW.size)
	vp.own_world_3d=true
	vp.transparent_bg=true
	vp.msaa_3d=Viewport.MSAA_2X
	view.add_child(vp)
	model=preload("res://world/phonograph.gd").new()
	vp.add_child(model)
	model.mount()
	model.reset(key)
	_gear()
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-52,-34,0)
	sun.light_color=Color("ffdfbd")
	sun.light_energy=1.2
	sun.shadow_enabled=true
	vp.add_child(sun)
	var bounce:=OmniLight3D.new()
	bounce.position=Vector3(-3,3,-2)
	bounce.omni_range=9.
	bounce.light_color=Color("a9dbeb")
	bounce.light_energy=.88
	vp.add_child(bounce)

func _input(ev:InputEvent) -> void:
	if not visible: return
	if ev is InputEventKey and ev.pressed:
		if ev.keycode==KEY_ESCAPE:
			if _shown_record: _act("keep_record")
			else: close()
		elif model and ev.keycode in [KEY_Q,KEY_E,KEY_W,KEY_S]:
			model.angle({KEY_Q:-.12,KEY_E:.12}.get(ev.keycode,0.),{KEY_W:.085,KEY_S:-.085}.get(ev.keycode,0.))
		else: return
	elif model and ev is InputEventMouseButton:
		if ev.button_index==MOUSE_BUTTON_RIGHT: drag=ev.pressed
		elif ev.button_index==MOUSE_BUTTON_LEFT and ev.pressed and VIEW.has_point(ev.position):
			var hit:String=model.pick(ev.position-VIEW.position)
			if hit in allowed: _act(hit)
		else: return
	elif model and drag and ev is InputEventMouseMotion: model.angle(ev.relative.x*.009,ev.relative.y*.009)
	else: return
	get_viewport().set_input_as_handled()

func _draw() -> void:
	draw_rect(Rect2(0,0,1600,900),Color("080c125e"))
	T.shade(self,Rect2(0,0,1600,900),Vector2(.77,.5),.86)
	T.carbon(self,Rect2(30,28,1540,842),.72 if page!="port" else .23)
	if page=="port":
		T.shade(self,Rect2(15,390,921,360),Vector2(.36,.48))
		T.carbon(self,Rect2(50,745,1490,112),.78)
	draw_line(Vector2(66,108),Vector2(1534,108),T.RULE)
	draw_line(Vector2(66,762),Vector2(1534,762),T.RULE)
	if page=="trial":
		var occupied:Dictionary=s.inv.occupied("bag","",true)
		var place:Vector3i=s.inv._find_slot("disc_seat","bag","",0)
		for x in s.inv.dimensions("bag").x:
			for y in s.inv.dimensions("bag").y:
				draw_rect(Rect2(1147+x*25,466+y*25,22,22),Color("584937") if occupied.has(Vector2i(x,y)) else Color("20282d"))
		var sheet:=Rect2(1147+place.x*25,466+place.y*25,47,47) if place.x>=0 else Rect2(1374,466,47,47)
		draw_rect(sheet,T.GOLD if place.x>=0 else T.RUST)
		draw_circle(sheet.get_center(),12,Color("4a4236"))

func _label(value:String,x:float,y:float,w:=456.,h:=45.,sz:=22,tint:=T.PAPER) -> void:
	var l:=T.label(controls,value,Rect2(x,y,w,h),sz,tint)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func _btn(value:String,action:String,x:float,y:float,w:=420.,main:=false) -> void:
	var b:=T.button(controls,value,Rect2(x,y,w,46),_act.bind(action),main,22 if main else 20)
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	allowed.append(action)
	if not focus_btn or main: focus_btn=b

func _refresh() -> void:
	for c in controls.get_children():
		controls.remove_child(c)
		c.queue_free()
	focus_btn=null
	allowed.clear()
	if page!="deck":
		if view:
			sound.stop()
			_dispose()
	_label({"port":"第七个座位","broker":"旧货商  /  %d G"%s.day.cash}.get(page,"海燕   /   双轨唱片机"),76,47,420,46,29,T.GOLD)
	if page not in ["port","broker"]:
		for i in 3:
			_btn(["唱机","旧物与来信","试演"][i],["deck","shop","trial"][i],655+i*194,49,175)
	_btn("返回   Esc" if T.hints else "返回","keep_record" if _shown_record else "close",1364,49,160)
	match page:
		"broker": _broker()
		"port": _port()
		"shop": _shop()
		"deck": _deck()
		"trial": _trial()
	_label(Stock.source(notes),82,774,1436,78,22,T.GOLD)
	if focus_btn: focus_btn.grab_focus()
	queue_redraw()

func _broker() -> void:
	var counter=r.counter
	var rows:Array=counter.quotes(s)
	if first_row>=rows.size(): first_row=0
	_label("现货与回条",85,143,540,51,25,T.GOLD)
	for i in range(first_row,mini(first_row+7,rows.size())):
		var row:Dictionary=rows[i]
		var title:String="卖出" if row.amount>0 else ("回购" if counter.lots.has(row.id) else "买入")
		if row.id.begins_with("coffee-"): title="补货  ·  余 %d 袋"%counter.coffee_left(s)
		if row.get("order","")!="": title+="  ·  订单"
		var description:String
		if row.has("plan"): description=row.name+"  ·  永久"
		elif row.get("liquid","")=="water": description="水  %d mL  %s"%[row.ml,counter.Goods.proof(row)]
		else: description="%s   品质 %d"%[s.inv.info(row.kind).name,row.q]
		_btn("%s   %s    %+d G"%[title,description,row.amount],"quote:"+str(i),85,219+(i-first_row)*62,690)
	if rows.size()>7: _btn("下一页","more",85,684,273)
	if selected.is_empty():
		_label("「"+counter.hint(s)+"」",800,220,620,86,26)
		if s.flow.flags.has("glasses_lost") and not s.market.flags.get("glasses_witness",false):
			_btn("请拾得人作证","testify",810,440,540,true)
		return
	if selected.has("plan"):
		_label(selected.name,810,180,530,55,28,T.GOLD)
		_label("永久解锁",810,265,612,100,23)
		_btn("确认买入    %+d G"%selected.amount,"deal",810,622,540,true)
		return
	var item:Dictionary=s.inv.info(selected.kind)
	if selected.get("liquid","")=="water":
		_label("水",810,180,530,55,28,T.GOLD)
		_label("%d 克    %d mL"%[s.inv.grams_of(selected),selected.ml],810,246,597,61,22)
		_label(counter.Goods.proof(selected),810,335,612,142,21,T.SOFT)
	else:
		_label(item.name,810,180,530,55,28,T.GOLD)
		_label("%d 克     品质 %d"%[item.grams,selected.q],810,246,597,61,22)
		_label(Stock.source(selected.origin),810,335,612,142,21,T.SOFT)
	var terms:="三日内可回购。" if selected.amount>0 else "装入背包，撤回保留。"
	if selected.get("order","")!="": terms+="解除标记，订单仍须交货。"
	if counter.lots.has(selected.id): terms+="回购截止第 %d 日。"%(counter.lots[selected.id].day+counter.SPAN)
	_label(terms,810,488,599,96,21)
	_btn("%s    %+d G"%["确认卖出" if selected.amount>0 else ("确认回购" if counter.lots.has(selected.id) else "确认买入"),selected.amount],"deal",810,622,540,true)

func _port() -> void:
	if _shown_record:
		_label("报幕人把纸套翻过来。「这儿有我的笔迹。原件留给我，我就把那天的事写下来。」",103,492,737,145,29)
		_label("交出后，《空座》原件由报幕人保管。",984,240,494,74,21,T.SOFT)
		_btn("先收回唱片","keep_record",984,338,460,true)
		_btn("确认交出原件，换取证词","claim:gift",984,408,460)
		return
	var line:=Stock.source(r.intro(s))
	if r.can_claim(s) and r.flags.has("hearing"): line="报幕人翻过唱片。「这声音是我的。原件由你保管。往后谁能放它？」"
	_label(line,103,492,737,129,29)
	if r.near(s,"ferry"):
		_btn("把值班簿翻到背面","wipe",1030,490,420,true)
		return
	if not r.near(s,"depot"):
		notes="在旧磅房餐桌或轮渡值班簿前查看。"
		return
	if not r.flags.has("heard"):
		if r.serial=="": _btn("掀开空餐票，擦去盐灰","wipe",984,260,460,true)
		elif r.custody=="lost": _btn("核对留下的七张票","wipe",984,260,460,true)
		var y:=328
		var kinds:={}
		for it in s.inv.list_at("manifest"):
			if it.kind in ["disc_seat","cloth","cup"] and not kinds.has(it.kind):
				kinds[it.kind]=true
				var data:Dictionary=s.inv.info(it.kind)
				_btn("带走%s　%d 克"%[data.name,data.grams],"take:"+it.id,984,y,480,it.kind=="disc_seat")
				y+=53
	elif r.can_claim(s):
		if r.flags.has("hearing"):
			_btn("签名，授权公开重播","claim:contest",984,307,495,true)
			_btn("封存录音，不公开","claim:seal",984,369)
			_btn("约当事人来店里听完","claim:invite",984,431)
			return
		_btn("拿出旧回条","claim:receipt",984,212)
		_btn("请小满来作证","claim:witness",984,273)
		if r.custody=="shop" and r.owns(s,"seat"):
			if s.inv.items[r.serial].loc=="bag": _btn("给他看《空座》原件","show_record",984,334)
			else: _label("这趟没带《空座》原件。",984,334,460,46,20,T.SOFT)
		if r.flags.has("lost"): _btn("核对老梁的口供","claim:voices",984,394)
		_btn("约当事人来店里听完","claim:invite",984,469)
		_btn("到楼道和报幕人对证","announce",984,537)
	elif r.route!="" and r.trip>r.settled_on:
		if r.booked==r.trip:
			_btn("下次约酒吧重播","reserve:bar",993,420)
			_btn("下次约食堂取餐","reserve:rack",993,482)
		else:
			_btn("食堂取餐   ·   交两份品质 ≥ 60 的餐食","venue:rack",993,420,515)
			_btn("酒吧档期   ·   重播旧节目","venue:bar",993,482)
			if r.booked_for!="": _btn("改期，另约档期","reserve:",993,544)

func _shop() -> void:
	_label("港口旧货商　　　　%d G"%s.day.cash,91,151,520,53,26,T.GOLD)
	var y:=252
	for kind in r.PRICE:
		_btn("买下%s　　 %d G"%[s.inv.info(kind).name,r.PRICE[kind]],"buy:"+kind,91,y,550)
		y+=65
	_label("公寓衣柜和轮渡办公室里也有人落下了旧唱片。",91,521,540,100,21,T.SOFT)
	_label("《空座》　　"+{"desk":"尚未带回","shop":"自留","loan":"借听","bar":"酒吧收藏","announcer":"交给报幕人"}[r.custody],804,151,655,53,26,T.GOLD)
	y=238
	if r.custody in ["loan","shop"]:
		_btn("请退休工程师代听   ·   今日一次","engineer",804,y,550)
		y+=61
		if r.custody=="loan": _btn("归还原件","trade:return",804,y)
		else: _btn("把首版卖给酒吧   +240 G","trade:sell",804,y)
		y+=61
		if r.route!="" and r.custody=="shop":
			_btn("在店里放给熟客听","private",804,y)
			y+=61
	elif r.custody=="bar":
		for row in [["约一次试听","appointment"],["借回店里","trade:borrow"],["回购原件   −260 G","trade:redeem"]]:
			_btn(row[0],row[1],804,y)
			y+=61
	else: _label("轮渡值班簿上的日期被人改过。去南堤旧磅房看看。",804,224,590,104,22,T.SOFT)
	if r.flags.has("request") and not r.flags.has("filled"):
		_btn("签船日团购单   ·   两份餐食" if r.contract<0 else "交两份品质 ≥ 60 的餐食   +110 G","contract",804,y,557)
		y+=61
	if r.flags.has("invited") and not r.flags.has("joined"):
		_btn("留三把椅子，一起听完","invite",804,y,550)
		y+=61
	if r.flags.has("asked"): _label("藏家托人来问，片套上那颗红印还在吗？",804,y,623,75,21,T.SOFT)

func _deck() -> void:
	if not r.machine(s) or not r.owns(s,key):
		_label("先备好一台海燕和唱片。",110,339,780,60,31)
		_btn("去找旧货商","shop",110,443,349,true)
		return
	_viewer()
	for i in 3:
		var track:String=Beat.TITLE.keys()[i]
		if r.owns(s,track): _btn("《"+Beat.TITLE[track]+"》","track:"+track,75+i*191,697,182)
	if T.hints: _label("右键环绕   ·   Q E W S",711,697,303,46,18,T.SOFT)
	_btn("随身物   ·   "+s.inv.info(s.inv.items.get(gear,{}).get("kind","")).get("name","未选择"),"gear",1058,136,388)
	if r.flags.has("trim"): _btn("换饰面","trim",1410,136,119)
	_label("《%s》   %s 面"%[Beat.TITLE[key],"B" if model.flipped else "A"],1052,201,465,46,27,T.GOLD)
	_label(Beat.B[key] if model.flipped else Beat.A[key],1068,247,456,71,21,T.SOFT)
	if not model.opened: _btn("掀起机盖","lid",1062,351,442,true)
	elif not model.lifted:
		_btn("从纸套取出唱片","cover",1062,349,447,true)
		_btn("合上机盖","lid",1062,410)
	elif model.dirt.visible: _btn("擦去标签上的灰","disc",1062,349,447,true)
	elif not model.stacked:
		_btn("翻面","disc",1062,348,169)
		_btn("叠上透明节拍片","grid",1238,348,286,true)
		_btn("放回纸套","cover",1062,409)
	elif model.aligned!=0: _btn("对齐彩纹","grid",1062,349,457,true)
	elif not model.locked: _btn("放上压片","weight",1062,349,447,true)
	else:
		_btn("试听","play",1062,338,164,true)
		_btn("取下压片和透明片","weight",1238,338,283)
		_btn("装入副位" if model.flipped else "装入主位","assign",1062,398,300)
	_label(_names(draft),1062,495,462,61,22,T.GOLD)
	_btn("交换主副位","reverse",1062,565,204)
	_btn("上次的排列","recall",1288,565,224)
	_btn("确认装配","accept",1062,637,199)
	_btn("撤销草案","cancel",1288,637,215)
	_btn("恢复基础拍点","basic",1062,692,460)

func _names(pair:Array) -> String:
	if pair.is_empty(): return "基础拍点"
	return "主  %s　  /　  副  %s"%[Beat.TITLE.get(pair[0],"待选"),Beat.TITLE.get(pair[1],"待选") if pair.size()>1 else "待选"]

func _restart() -> void:
	step=0
	delay=0.
	inputs=[] if free_play else Beat.SCRIPTS[replay].duplicate()
	initial_room=r.room(s)

func _trial() -> void:
	_btn("普通交锋","trial:0",87,147,186)
	_btn("搬运交接","trial:1",295,147,190)
	_btn("亲自操作" if not free_play else "重播录像","manual",519,147,204)
	_btn("从头开始","restart",759,147,186)
	for i in 2:
		var x:=91+502*i
		var pair:Array=old if i==0 else draft
		_label(("原先　" if i==0 else "试装　")+_names(pair),x,228,497,56,21,T.GOLD)
		var test:=Beat.new()
		test.begin(pair,initial_room,4 if replay==0 else 6)
		for j in mini(step,inputs.size()):
			if test.marks==0: break
			_label("%02d    "%(j+1)+test.line(inputs[j]),x,306+j*45,490,45,20)
		_label("余 %d 痕    %d 伤    交货 %d 次"%[test.marks,test.wounds,test.boxes],x,594,475,57,21,T.MINT)
	if Beat.valid(draft):
		_label("A    "+Beat.A[draft[0]],1138,232,376,81,21)
		_label("B    "+Beat.B[draft[1]],1138,318,376,86,21)
	_label("背包能放下片套" if initial_room else "片套放不下",1138,402,370,55,20,T.GOLD)
	if free_play:
		for i in 5:
			var act:String=Beat.LABEL.keys()[i]
			_btn(Beat.LABEL[act],"event:"+act,91+176*i,688,164)
	_btn("交换主副位","reverse",1138,686,300)

func _process(dt:float) -> void:
	if not visible or page!="trial" or free_play or step>=inputs.size(): return
	delay-=dt
	if delay<=0.:
		delay=.73
		step+=1
		_refresh()

func _act(cmd:String) -> void:
	if cmd not in allowed: return
	var action:=cmd.get_slice(":",0)
	var arg:=cmd.get_slice(":",1)
	notes=""
	match action:
		"testify": notes=r.counter.testify(s)
		"quote":
			var rows:Array=r.counter.quotes(s)
			if int(arg)<rows.size(): selected=rows[int(arg)].duplicate()
		"more":
			selected={}
			first_row+=7
		"deal":
			if not selected.is_empty(): notes=r.counter.deal(s,selected.id,int(selected.amount),int(selected.get("revision",0)))
			selected={}
		"invite": notes=r.invite(s)
		"announce":
			notes=r.announce(s)
			if not r.flags.has("hearing"):
				close()
				if host.has_method("toast"): host.toast(notes)
				return
		"close":
			close()
			return
		"deck","shop": page=action
		"trial":
			page="trial"
			replay=int(arg)
			free_play=false
			_restart()
		"manual":
			free_play=not free_play
			_restart()
		"restart": _restart()
		"event":
			if inputs.size()<6:
				inputs.append(arg)
				step+=1
		"wipe": notes=r.wipe(s)
		"take": notes=r.take(s,arg)
		"show_record":
			var record:Dictionary=s.inv.items.get(r.serial,{})
			if r.can_claim(s) and r.custody=="shop" and record.get("loc")=="bag" and r.owns(s,"seat"):
				_shown_record=record.duplicate(true)
		"keep_record": _shown_record={}
		"claim":
			if arg=="gift" and (not _shown_record or _shown_record!=s.inv.items.get(r.serial,{})):
				notes="原件已经移走，请重新确认。"
			else: notes=r.claim(s,arg)
			_shown_record={}
		"venue": notes=r.service(s,arg)
		"reserve":
			r.booked_for=arg
			notes="原来的约定已改期。" if arg=="" else "约好下一趟由"+("酒吧" if arg=="bar" else "食堂")+"先来。"
		"buy":
			notes=r.buy(s,arg)
			if gear=="": _cycle()
			if arg.begins_with("disc_") and r.owns(s,arg.substr(5)): key=arg.substr(5)
		"contract": notes=r.contract_step(s)
		"trade":
			notes=r.transfer(s,arg)
			old=r.pair(s)
			draft=old.duplicate()
			if r.owns(s,"seat"): key="seat"
		"appointment","engineer":
			notes=r.listen(s,"seat","B","bar" if action=="appointment" else "engineer")
			if r.flags.has("heard"): _audio("seat",true)
		"private":
			if r.owns(s,"seat") and r.machine(s):
				r.flags.private=true
				r.flags.trim=true
				_audio("seat",true)
				notes="熟客的手在找零盘上停了一会儿。「这段，我听过。」"
			else: notes="得有自己的海燕和唱片。"
		"gear": _cycle()
		"trim":
			r.selected="jade" if r.selected=="" else ""
			_gear()
		"track":
			key=arg
			sound.stop()
			model.reset(key)
		"lid": model.opened=not model.opened
		"cover": model.lifted=not model.lifted
		"disc":
			if model.dirt.visible: model.dirt.hide()
			else: model.flipped=not model.flipped
		"grid":
			if not model.stacked: model.stacked=true
			else: model.aligned-=1
		"weight":
			if model.locked:
				sound.stop()
				model.playing=false
				model.stacked=false
				model.aligned=2
			model.locked=not model.locked
		"play":
			notes=r.listen(s,key,"B" if model.flipped else "A")
			model.playing=true
			_audio(key,model.flipped)
		"assign":
			while draft.size()<2: draft.append("")
			var slot:=int(model.flipped)
			if draft[1-slot]==key: draft[1-slot]=draft[slot]
			draft[slot]=key
		"reverse":
			draft.reverse()
			if page=="trial": _restart()
		"recall":
			if not r.presets.is_empty():
				var candidate:Array=r.presets[(r.presets.find(draft)+1)%r.presets.size()]
				if r.owns(s,candidate[0]) and r.owns(s,candidate[1]): draft=candidate.duplicate()
				else: notes="这套排列缺唱片，草案保留。"
			else: notes="尚未保存过排列。"
		"cancel": draft=old.duplicate()
		"basic":
			r.current.clear()
			old=[]
			draft=[]
		"accept":
			notes=r.confirm(s,draft,gear)
			old=r.pair(s)
	_refresh()

func _audio(track:String,back:bool) -> void:
	var root_hz:float={"night":196.,"boat":146.83,"seat":174.61}[track]
	var seq:Array={"night":[0,3,7,10,7,3,5,0],"boat":[0,7,12,9,7,4,2,0],"seat":[0,5,7,12,10,5,-1,0]}[track]
	if back: seq.reverse()
	var tempo:float={"night":.26,"boat":.38,"seat":.48}[track]*(1.17 if back else 1.)
	var data:=PackedByteArray()
	const RATE:=16000
	var unit:=int(RATE*tempo)
	data.resize(unit*seq.size()*2)
	for i in seq.size():
		var hz:=TAU*root_hz*pow(2.,float(seq[i])/12.)
		for j in unit:
			var t:=float(j)/RATE
			var wave:=sin(hz*t)+.29*sin(hz*t*(3. if back else 2.))+.19*sin(hz*t*.5)
			var env:=minf(1.,t*88.)*exp(-t*7.)*minf(1.,(tempo-t)*50.)
			data.encode_s16((i*unit+j)*2,int(wave*env*6200.) if seq[i]>=0 else 0)
	var stream:=AudioStreamWAV.new()
	stream.mix_rate=RATE
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.data=data
	sound.stream=stream
	sound.play()
