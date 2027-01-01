extends RefCounted
## 只有在工坊里见到本人，才从对话接到试听、交片或领餐。
const T=preload("res://ui/theme.gd")
const Band=preload("res://ui/dialogue_band.gd")
const Reading=preload("res://ui/reading.gd")
const Advice=preload("res://shop/transfer_advice.gd")
const Relative=preload("res://core/relative_time.gd")
const NAMES:={"engineer":"退休工程师","bar":"酒吧老板","xiaoman":"小满","announcer":"报幕人","collector":"收藏家"}
const DEALS:=["sell","redeem","return"]

# 片套和工坊七号铃共用罗马印记。抬眼能见到拉链和手环，只有摸到签条才译文字。
class CallBox extends "res://ui/record_surface.gd":
	const WOOD=preload("res://art/sort_bench.png")
	const LABEL=preload("res://art/pickup/slips.png")
	const PANEL=preload("res://art/west_lane/receivers.png")
	const ID:="hall_bell"
	const RING:=Rect2(1076,500,101,149)
	const JACKET:=Rect2(312,184,504,504)
	const TICKET:=Rect2(629,288,231,344)
	var drop:=0.
	var zoom:=0.
	var captured:={}
	var side:=false

	func mount(d,small:=false)->void:
		place(d)
		name="ServiceBell"
		side=small
		if side:
			scale=Vector2(.5,.5)
			position=Vector2(-407.,88.)
		captured=d.s.inv.items.get(d.r.serial,{}).duplicate(true)
		target(ID,RING,"七号铃。拉动铜环，请收件人上楼。",not side)
		if not side: target("tag",TICKET,"修理签。酒吧夜间收件，拉七号铃。")

	func current()->bool:
		return _live() and desk.r.at_desk(desk.s) and desk.r.in_hand(desk.s) and desk.s.inv.items.get(desk.r.serial,{})==captured and not desk.r.flags.has("bell")

	func interrupt()->void:
		super.interrupt()
		drop=0.
		zoom=0.

	func _activate(id:String)->void:
		if id==ID and not grabbed and current():
			desk._act(ID)

	func handle(ev:InputEvent)->bool:
		if not _live(): return false
		if not ev is InputEventMouse: return keys(ev)
		if held_key: return true
		at=(ev.position-position)/scale
		by_key=false
		hot=ID if RING.has_point(at) else ""
		if not side and not hot:
			hot="tag" if TICKET.has_point(at) else ("stamp" if JACKET.has_point(at) else "")
		if not hot: zoom=0.
		if grabbed==ID:
			drop=clampf(at.y-down.y,0.,86.) if absf(at.x-down.x)<81 else 0.
		queue_redraw()
		if ev is InputEventMouseMotion: return grabbed!="" or hot!=""
		if not ev is InputEventMouseButton: return false
		if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
			if grabbed or zoom: interrupt()
			else: desk.close()
			return true
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if hot in ["tag","stamp"] and not grabbed and ev.pressed:
				zoom=clampf(zoom+(.09 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else -.09),0.,.23)
			return hot!=""
		if ev.button_index!=MOUSE_BUTTON_LEFT: return false
		if ev.pressed:
			if grabbed or ev.double_click: return true
			if hot!=ID: return hot!=""
			grabbed=ID
			zoom=0.
			down=at
			return true
		if not grabbed: return false
		var done:=drop>=60. and at.y<786.
		interrupt()
		if done: _activate(ID)
		return true

	func _paper()->void:
		draw_texture_rect(WOOD,Rect2(52,121,1496,633),false,Color("cfdbdc"))
		var z:=1.+zoom
		var mid:=JACKET.get_center()
		draw_set_transform(mid,-.053,Vector2.ONE*z)
		jacket(3,Rect2(-252,-252,504,504),who()=="stamp")
		var red:=Color("953429")
		draw_string(T.display(),Vector2(-163,12),"VII",HORIZONTAL_ALIGNMENT_LEFT,226,85,red)
		draw_string(T.story(),Vector2(-161,61),"BAR",HORIZONTAL_ALIGNMENT_LEFT,196,36,red)
		draw_set_transform(mid+Vector2(193,9)*z,.075,Vector2.ONE*z)
		var slip:=Rect2(-116,-172,232,344)
		draw_texture_rect(LABEL,Rect2(slip.position+Vector2(5,9),slip.size),false,Color("09080888"))
		draw_texture_rect(LABEL,slip,false,Color.WHITE if who()=="tag" else Color("e4dfd3"))
		draw_string(T.display(),Vector2(-106,-41),"REPAIRS",HORIZONTAL_ALIGNMENT_CENTER,212,32,T.print_ink())
		draw_string(T.story(),Vector2(-104,9),"After hours",HORIZONTAL_ALIGNMENT_CENTER,208,28,T.print_ink())
		draw_string(T.story(),Vector2(-103,67),"Bell   VII",HORIZONTAL_ALIGNMENT_CENTER,206,35,red)
		draw_set_transform(Vector2.ZERO)

	func _draw()->void:
		if not _live(): return
		if not side: _paper()
		var pull:=73. if held_key and focused==ID else drop
		var brass:=Color("ffedbc") if who()==ID else Color("dcc8aa")
		var wall:=Rect2(1004,171,243,391)
		var brass_src:=Rect2(1628,0,367,591)
		draw_texture_rect_region(PANEL,Rect2(wall.position+Vector2(6.,9.),wall.size),brass_src,Color("050505b2"))
		draw_texture_rect_region(PANEL,wall,brass_src,Color("fff1d7"))
		draw_string(T.display(),Vector2(1081,452),"VII",HORIZONTAL_ALIGNMENT_CENTER,91,30,brass)
		# 链节只取外壳以下的悬空段。把木底座一起向下平铺会看成两层铃铛。
		for i in ceili(pull/29.):
			var d:=minf(29.,pull-i*29)
			draw_texture_rect_region(PANEL,Rect2(1113,560+i*29,25,d),Rect2(1792,601,38,d*1.5),brass)
		draw_texture_rect_region(PANEL,Rect2(1004,560+pull,243,86),Rect2(1628,591,367,130),brass)
		if who()=="tag": Props.caption(self,"夜间送修，拉七号铃。",Vector2(750,806),590.,T.BODY)
		if who()=="stamp": Props.caption(self,"七号酒吧",Vector2(467,805),277.,T.BODY)

	func handle_cursor(pos:Vector2)->int:
		pos=(pos-position)/scale
		if grabbed: return Input.CURSOR_DRAG
		if RING.has_point(pos): return Input.CURSOR_MOVE
		if side: return -1
		return Input.CURSOR_POINTING_HAND if JACKET.has_point(pos) or TICKET.has_point(pos) else -1

class Advert extends "res://ui/record_surface.gd":
	const PAPER=preload("res://art/pickup/slips.png")
	const SLIP:=Rect2(886,214,313,471)

	func mount(d)->void:
		place(d)
		target("dealer_address",SLIP,"寄售签。收售唱机、唱片。废线夜市地下一层。")

	func _activate(_id:String)->void:
		by_key=true
		queue_redraw()

	func handle(ev:InputEvent)->bool:
		if not _live(): return false
		if not ev is InputEventMouse: return keys(ev)
		by_key=false
		hot="dealer_address" if SLIP.has_point(ev.position) else ""
		queue_redraw()
		return not hot.is_empty()

	func _draw()->void:
		if not _live(): return
		draw_set_transform(SLIP.get_center(),.055)
		draw_texture_rect(PAPER,Rect2(-149,-222,313,471),false,Color("090706a6"))
		draw_texture_rect(PAPER,Rect2(-156,-235,313,471),false,Color.WHITE if who() else Color("d7cdbb"))
		draw_string(T.display(),Vector2(-132,-63),"RECORDS",HORIZONTAL_ALIGNMENT_CENTER,264,39,T.print_ink())
		draw_string(T.story(),Vector2(-137,1),"& Players",HORIZONTAL_ALIGNMENT_CENTER,274,35,T.print_ink())
		draw_string(T.story(),Vector2(-137,93),"Night Market",HORIZONTAL_ALIGNMENT_CENTER,274,34,T.print_ink())
		draw_string(T.display(),Vector2(-137,155),"B1",HORIZONTAL_ALIGNMENT_CENTER,274,48,Color("842c1f"))
		draw_set_transform(Vector2.ZERO)
		if who(): Props.caption(self,"收售唱机、唱片。废线夜市地下一层。",Vector2(821,789),831.,T.BODY)

# 以原楼层工作间作背景，脚底、片套和可碰的范围都跟着同一台相机。
class Workshop extends Control:
	const Guest=preload("res://world/keeper_3d.gd")
	const Back=preload("res://art/facade.png")
	const Props=preload("res://ui/counter_props.gd")
	const Icons=preload("res://ui/icons.gd")
	const SCALE:=600./2.19
	const FOOT:=556.
	var world:=SubViewport.new()
	var camera:=Camera3D.new()
	var actors:={}
	var floor_at:={}
	var holding:=""
	var sleeve:Sprite3D
	var speaker:=""
	var time:=0.
	var quiet:=false
	var arriving:=false
	var knock:Callable
	var targets:={}
	var people:={}
	const Player=preload("res://ui/house_player.gd")
	var player:Player
	var passing:=false
	var meals:=false
	var talking:=false
	var hand_targets:={}
	var scales:=false
	var tins:=6
	var relaying:=false

	func stage(desk,group:Array,speaking:String)->void:
		desk.controls.add_child(self)
		name="Visitors"
		scales=desk.page=="port"
		relaying=desk.needle.pending.has("via")
		tins=7 if desk.r.flags.has("rack") else 6
		position=Vector2(50,59 if scales else 123)
		size=Vector2(1500,600)
		mouse_filter=MOUSE_FILTER_IGNORE
		world.size=Vector2i(size)
		world.transparent_bg=true
		world.own_world_3d=true
		world.msaa_3d=Viewport.MSAA_2X
		world.gui_disable_input=true
		add_child(world)
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.size=size.y/SCALE
		camera.position=Vector3(0,(FOOT-size.y*.5)/SCALE,4.)
		world.add_child(camera)
		speaker=speaking
		talking=desk.notes=="" and not relaying
		if not scales and (desk.r.machine(desk.s) or speaker in ["engineer","bar","announcer"]):
			player=Player.new()
			player.mount(self,desk.sound if relaying else null,false)
		quiet=T.reduced
		arriving=desk.guest_quote.has("entering") and not quiet
		if arriving and desk.host.has_method("_sync"): knock=desk.host.audio.cue.bind("knock")
		desk.guest_quote.erase("entering")
		var main:bool=speaker!=""
		var vic:=_person("vic",592. if main else 326.,0.)
		vic.wear_glasses(desk.s.wearing_glasses())
		vic.satchel.visible=desk.s.flow.modern and desk.s.flow.flags.has("bag")
		for i in group.size():
			var step:=minf(339.,908./group.size())
			var x:=948.+step*(i-.5*(group.size()-1))
			var z:=.06 if i%2 else -.06
			if main:
				x=866.+i*199.
				z=.03 if i==0 else -.32
			_person(group[i],x,z)
		if scales:
			if desk._shown_record: holding="vic"
			elif desk.port_focus=="meals":
				meals=true
				holding="vic"
			elif desk.notes!="" and desk.r.booked==desk.r.trip and desk.r.hosted=="rack" and desk.r.booked_for=="" and not desk.port_focus and desk.has_just_given=="meals":
				meals=true
				holding=speaker
				passing=not quiet
			elif desk.has_just_given=="record" and desk.r.custody=="announcer":
				holding=speaker
				passing=not quiet
		elif speaker!="" and speaker!="xiaoman":
			if desk.r.in_hand(desk.s): holding="vic"
			elif speaker=="bar" and desk.r.custody=="bar": holding="bar"
			passing=speaker=="bar" and not quiet and not talking and desk.guest_quote.get("custody",desk.r.custody)!=desk.r.custody
		elif speaker=="xiaoman" and desk.r.contract>=0 and desk.r.contract<=desk.s.day.day:
			meals=true
			if desk.r.flags.has("filled"):
				holding="xiaoman"
				passing=not quiet and not talking
			elif desk.r._meals(desk.s,true).size()==2: holding="vic"
		if holding!="":
			sleeve=Sprite3D.new()
			sleeve.texture=Icons.ATLAS if meals else Icons.JACKETS
			sleeve.region_enabled=true
			sleeve.region_rect=Icons.CROPS.meal if meals else Icons.RECORDS.disc_seat
			sleeve.pixel_size=.33/sleeve.region_rect.size.x
			sleeve.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			world.add_child(sleeve)
			if meals:
				var upper:Sprite3D=sleeve.duplicate()
				upper.position=Vector3(.012,.091,-.025)
				sleeve.add_child(upper)
		_process(0.)
		if quiet:
			world.render_target_update_mode=SubViewport.UPDATE_ONCE
			set_process(false)

	func _person(id:String,x:float,depth:float)->Guest:
		var actor:=Guest.new("" if id=="vic" else "buyer")
		world.add_child(actor)
		if id!="vic": actor.as_guest("buyer",id)
		actor.position=Vector3((x-750.)/SCALE,depth*-.085,depth)
		actor.start_offset=.87*actors.size()
		actor.set_stride(1.21,1.7)
		actor.lighting(Color("5f6a75"),Color("f7d9a7"),.78 if id=="vic" else -.71)
		floor_at[id]=camera.unproject_position(actor.global_position)
		targets[id]=x
		actors[id]=actor
		return actor

	func _process(dt:float)->void:
		if arriving and time<.24 and time+dt>=.24 and knock.is_valid(): knock.call()
		time+=dt
		for id:String in actors:
			var actor:Guest=actors[id]
			var side:=-1 if id=="vic" else 1
			actor.speaking=talking and id==speaker and time<2.4 and not quiet
			var step:=0.
			var walking:=false
			if arriving and id in ["bar","engineer"]:
				var distance:=1610.+(270. if id=="bar" else 0.)-float(targets[id])
				step=clampf((time-.43)*430.,0.,distance)
				walking=step<distance
				actor.position.x=(float(targets[id])-750.+distance-step)/SCALE
				floor_at[id]=camera.unproject_position(actor.global_position)
				if people.has(id):
					var b:Button=people[id]
					b.visible=not walking
					if not walking and get_viewport().gui_get_focus_owner()==null: b.grab_focus()
			actor.perform("walk" if walking else "idle",step/(SCALE*1.21),-side,0.,false,false,time)
		if holding!="": _handoff()
		queue_redraw()

	# 只重演已经交割的那一件。手指与纸套两角共用位置，停在中间的两只手都要碰得到。
	func _handoff()->void:
		hand_targets.clear()
		var flow:=smoothstep(.09,.92,time) if passing else 1.
		var side:=flow if holding!="vic" else 1.-flow
		var meet:=sin(side*PI)
		var left:Guest=actors.vic
		var right:Guest=actors[speaker]
		var a:Vector3=left.position+Vector3(.403,.988,.183)
		var b:Vector3=right.position+Vector3(-.403,.988,.183)
		sleeve.position=a.lerp(b,side)+Vector3(0.,.071*meet+.012*sin(time*2.),0.)
		sleeve.rotation.z=0. if meals else lerpf(-.165,.165,side)
		for actor:Guest in [left,right]:
			var arm_side:=-1 if actor==left else 1
			var strength:=1.-smoothstep(.53,.86,side) if actor==left else smoothstep(.14,.47,side)
			if strength<=0.: continue
			var arm:Node3D=actor.joints["Arm"+str(arm_side)]
			var target:=sleeve.to_global(Vector3(arm_side*.13,.084,.038))
			actor._rest_hand(arm.get_parent().to_local(target),strength,arm_side)
			hand_targets[actor]=target

	func _draw()->void:
		# 工作台面在机位内 y=359，地脚线 y=530。前沿留出地面，鞋尖、接触影都在墙脚前。
		if not scales:
			draw_texture_rect_region(Back,Rect2(0,0,1500,531),Rect2(351,252,610,216),Color("cbccc7"))
			draw_texture_rect_region(Back,Rect2(0,531,1500,69),Rect2(351,900,610,39),Color("88827d"))
		else:
			draw_texture_rect_region(Back,Rect2(-50,-59,1600,590),Rect2(391,245,624,222),Color("b5b3a9"))
			draw_texture_rect_region(Back,Rect2(-50,531,1600,105),Rect2(346,900,621,39),Color("7e786c"))
			# 磅秤的底座压在工作台上，下面是收餐票的旧箱。
			draw_texture_rect_region(preload("res://art/quay_table.png"),Rect2(10,335,304,260),Rect2(879,3,642,524),Color("99958c"))
			draw_set_transform(Vector2(-1368,-1068),0.,Vector2(3.42,3.42))
			preload("res://world/district_decor.gd").scale_dial(self)
			draw_set_transform(Vector2.ZERO)
			for i in tins:
				var box:=Rect2(1046+i*48,316+(i%2)*3,56,40)
				draw_texture_rect_region(preload("res://art/ferry_meal.png"),box,Rect2(5,728,622,441),Color("bdb6a2"))
		if player: player.paint(self,Rect2(394,256,164,116),false)
		for point:Vector2 in floor_at.values():
			if point.x<1582.: Props.shadow(self,point-Vector2(0,2),158)
		draw_texture(world.get_texture(),Vector2.ZERO)
		if scales:
			draw_texture_rect_region(preload("res://art/quay_goods.png"),Rect2(-131,391,1762,287),Rect2(0,144,1536,273),Color("b3b6ad"))
			T.shade(self,Rect2(-222,544,1940,460),Vector2(.5,.74),.93)

static func _guests(s)->Array:
	var r=s.records
	var people:=[]
	if not r.at_desk(s): return people
	if r.flags.has("invited") and not r.flags.has("joined"): people.append("announcer")
	if r.flags.has("request") and not r.flags.has("filled") and (r.contract<0 or s.day.day>=r.contract):
		people.append("xiaoman")
	if r.flags.has("bell") and r.custody in ["loan","shop"] and r.owns(s,"seat") and int(r.used.get("engineer",-1))!=s.day.day:
		people.append("engineer")
	if r.flags.has("bell") and r.custody in ["bar","loan","shop"]: people.append("bar")
	if r.custody=="shop" and r.route!="" and r.machine(s) and not r.flags.has("private") and (r.flags.has("asked") or s.trade.memories.has("collector")):
		people.append("collector")
	return people

static func _clue(desk)->String:
	var r=desk.r
	var s=desk.s
	if r.flags.has("request") and s.day.day<r.contract and not r.flags.has("filled"):
		return "小满约好%s来取餐。"%Relative.when(r.contract,s.day.day)
	if r.serial=="":
		if r.flags.has("date"): return "轮渡值班簿上盖着南堤仓库旧磅房的章。"
		return ""
	if r.custody=="desk": return "唱片还在旧磅房。"
	if r.custody=="lost": return "旧磅房里还有七张餐票。"
	if r.custody=="announcer": return "报幕人留下了原件，手写的证词归我。"
	if not r.in_hand(s): return "把《空座》原件装进背包带来吧。"
	return ""

static func _contact(desk,stage:Workshop,id:String,width:float)->void:
	var point:Vector2=stage.floor_at[id]+stage.position
	point.x=stage.targets[id]+stage.position.x
	var action:="guest:"+id
	var box:=Rect2(point.x-width*.5,point.y-482,width,602)
	var b:=T.button(desk.controls,"",box,desk._act.bind(action))
	b.set_meta("intent",action)
	b.set_meta("custom_focus",true)
	b.accessibility_name="和%s说话"%NAMES[id]
	for state in ["normal","pressed","hover","focus"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var plaque:=T.label(b,NAMES[id],Rect2(0.,539.,width,56.),T.px(T.LINE_ITEM),T.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	plaque.add_theme_font_override("font",T.story())
	b.draw.connect(func():
		var hot:=b.has_focus() or b.is_hovered()
		plaque.add_theme_color_override("font_color",T.FOCUS if hot else T.SOFT)
		if hot: T.pointer(b,Vector2(width*.5,533.),T.FOCUS,5.))
	desk.allowed.append(action)
	stage.people[id]=b
	if stage.arriving and id in ["bar","engineer"]:
		b.hide()
		return
	if desk.focus_btn==null or desk.focus_btn.get_meta("intent","") in ["shop","deck","close"]: desk.focus_btn=b

static func _speech(desk,who:String,body:String,options:Array,terms:="")->void:
	var lines:=Reading.speech(body,T.px(T.SPEECH))
	var y:=Band.top(lines.size(),options.size())
	var strip:=Control.new()
	var ink:Array[Control]=[strip]
	var locked:bool=desk._bar_trade!="" or not desk._food_quote.is_empty()
	strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	desk.controls.add_child(strip)
	strip.draw.connect(Band.paint.bind(strip,y-8.,T.deep))
	if who!="" and (not desk.host.has_method("_sync") or desk.host.panel.speaker):
		ink.append(Band.speaker(desk.controls,who,y))
	var words:=T.label(desk.controls,"\n".join(lines),Band.words_rect(y,lines.size()),T.px(T.SPEECH))
	ink.append(words)
	Reading.typeset(words,T.px(T.SPEECH),Band.line())
	if terms:
		var cost:=T.label(desk.controls,terms,Rect2(1102,y,410,Band.line()),T.px(T.LINE_ITEM),T.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
		cost.mouse_filter=Control.MOUSE_FILTER_IGNORE
		ink.append(cost)
	for i in options.size():
		var action:String=options[i][0]
		var b:=Band.reply(desk.controls,options[i][1],Band.answer_rect(i,options.size()),i,false,desk._act.bind(action))
		ink.append(b)
		if action.begins_with("trade:") or action in ["bar_commit","contract","deliver_meals","claim:gift","claim:receipt","claim:contest","venue:rack","venue:bar"]: locked=true
		b.accessibility_description=body+("　"+terms if terms else "")
		b.set_meta("intent",action)
		desk.allowed.append(action)
		if i==0 and action not in ["bar_commit","contract","deliver_meals"]: desk.focus_btn=b
	# 观察时整个说话层同进同出。出现价钱或交接承诺时必须保留整层，不能只把按钮留在空中。
	for item in ink:
		item.set_meta("speech_ink",true)
		if locked: item.set_meta("speech_locked",true)

static func _selection(s,who:String)->Dictionary:
	var r=s.records
	var ticket:={"guest":who,"day":s.day.day}
	if who=="xiaoman":
		ticket.contract=r.contract
		if r.contract>=0 and s.day.day>=r.contract:
			ticket.meals=[]
			for id in r._meals(s,true):
				ticket.meals.append([s.inv.items[id].duplicate(true),Advice.warning(s,s.inv.items[id])])
		return ticket
	ticket.serial=r.serial
	ticket.custody=r.custody
	ticket.record=r.deposit.duplicate(true) if r.custody=="bar" else s.inv.items.get(r.serial,{}).duplicate(true)
	ticket.pair=r.current.duplicate()
	ticket.warning=Advice.warning(s,ticket.record) if r.in_hand(s) else ""
	return ticket

static func _bar(desk)->void:
	var r=desk.r
	var s=desk.s
	var line:=""
	var choices:=[]
	if desk._bar_trade!="":
		var action:String=desk._bar_trade
		var warning:String=desk.guest_quote.warning
		if action=="redeem":
			line="把原版买回去？还是这张，260 G。"
			if s.day.cash<260: line+="还差 %d G。"%(260-s.day.cash)
			else: choices.append(["bar_commit","我买回来。　−260 G"])
		else:
			if action=="sell":
				line="片子归酒吧。能借，买回去得 260 G。"
				choices.append(["bar_commit","成交。　+240 G"])
			else:
				line="还给我？下回想听，还能借。"
				choices.append(["bar_commit","收好。这张还你。"])
			if "seat" in r.current: warning="这张给了我，你那一对就凑不齐了。"+warning
			if warning!="": line+="\n"+warning
	elif r.custody=="bar":
		line="你卖我的那张，我带来了。听一面？"
		choices=[["appointment","帮我放放背面。"],["trade:borrow","借我听几天，听完还你。"],["trade:redeem","我想买回来。　260 G"]]
	elif not r.in_hand(s):
		line="得看看原件。把《空座》装进背包带上来吧。"
	elif r.custody=="loan":
		line="《空座》听完没？没听完就再留几天。"
		choices.append(["trade:return","这张还你。"])
	else:
		line="这枚章是我盖的。架上独缺这张，240 G，肯卖吗？" if r.flags.has("bar") else "隔壁一响铃，我就知道有人送片子来。这章是我盖的，240 G，肯卖吗？"
		choices.append(["trade:sell","你收去，还能借给我吗？"])
	_speech(desk,NAMES.bar,line,choices)

static func _meals(desk)->void:
	var s=desk.s
	var r=desk.r
	var line:=""
	var choices:=[]
	if desk._food_quote:
		_speech(desk,"","这两份饭还留着记号。"+desk._food_quote.warning,[["deliver_meals","小满，你拿好。　+110 G"]])
		return
	var terms:="餐食 ×2　品质至少 60"
	if r.contract<0:
		line="上回说的两份饭，下个船日我来拿。110 G，成吗？"
		choices.append(["contract","成，我给你留着。"])
	elif r._meals(s,true).size()<2:
		line="饭还没备齐呀？那我晚点再来。"
	else:
		terms=""
		line="两份饭都带来了？船上还等着呢。"
		choices.append(["contract","这两份你拿好。　+110 G"])
	_speech(desk,NAMES.xiaoman,line,choices,terms)

static func show(desk)->void:
	var s=desk.s
	var r=desk.r
	var who:String=desk.guest
	var cast:=_guests(s)
	if who=="" and cast.is_empty() and r.at_desk(s) and r.in_hand(s) and not r.flags.has("bell"):
		CallBox.new().mount(desk)
		return
	var stage:=Workshop.new()
	if who=="":
		stage.stage(desk,cast,"")
		if cast.is_empty():
			var clue:=_clue(desk)
			if desk.notes=="":
				if clue!="": desk._label(clue,115,735,1340,93,T.LINE_ITEM,T.SOFT)
				else: Advert.new().mount(desk)
			return
		for id:String in cast: _contact(desk,stage,id,minf(259.,875./cast.size()))
		if r.in_hand(s) and not r.flags.has("bell"): CallBox.new().mount(desk,true)
		return
	var group:=[who]
	if who=="announcer":
		group.append("xiaoman")
		if s.market.flags.get("reunion",false): group.append("liang")
	stage.stage(desk,group,who)
	if desk.needle.pending: return
	if desk.notes!="":
		_speech(desk,"",desk.notes,[])
		return
	if not desk._food_quote: desk.guest_quote=_selection(s,who)
	var line:=""
	var choices:=[]
	match who:
		"bar":
			_bar(desk)
			return
		"xiaoman":
			_meals(desk)
			return
		"engineer":
			line="我在七号酒吧接修理活。签是我写的。听听背面？" if r.machine(s) else "七号酒吧夜里收件，我管修。机子带来了，听听背面？"
			if r.in_hand(s): choices.append(["engineer","麻烦你。"])
			else: line="那张有我签名的《空座》呢？把原片带来，我给你放。"
		"announcer":
			line="小满到了。照旧磅房说好的，关门听一回。"
			if r.in_hand(s): choices.append(["invite","门关好了。放吧。"])
			elif r.custody=="bar": line="原件还在酒吧老板那儿。借回来再听吧。"
			else: line="把原片带来，大伙儿就听这一回。"
		"collector":
			line="听说你收了张《空座》。我只听一遍，原片你留着。"
			if r.in_hand(s): choices.append(["private","听吧。请别外传。"])
			else: line="那张《空座》呢？你把片子带来我再听。"
	_speech(desk,NAMES[who],line,choices)

static func _bar_result(desk,action:String)->void:
	var r=desk.r
	var s=desk.s
	desk.notes=r.transfer(s,action)
	desk._bar_trade=""
	desk.old=r.pair(s)
	desk.draft=desk.old.duplicate()
	if r.owns(s,"seat"):
		desk.key="seat"
	elif not r.owns(s,desk.key):
		for track:String in r.Beat.TITLE:
			if r.owns(s,track):
				desk.key=track
				break

static func _leave(desk,line:="")->void:
	desk.guest=""
	desk.guest_quote={}
	desk._bar_trade=""
	desk._food_quote={}
	desk.notes=line
	desk._refresh()

static func act(desk,cmd:String)->bool:
	if desk.page!="shop": return false
	if cmd=="guest_back":
		_leave(desk)
		return true
	if cmd=="cancel_bar":
		desk._bar_trade=""
		desk.notes=""
		desk._refresh()
		return true
	if cmd in ["deck","shop","mix","close","keep_meals"]: return false
	var s=desk.s
	var r=desk.r
	var here:String=desk.guest
	var cast:=_guests(s)
	if not desk.visible or desk.host.s!=s or (desk.host.has_method("_sync") and (desk.host.paused or desk.host.focus_lost)): return true
	if cmd=="hall_bell":
		if desk.surface is CallBox and desk.surface.current() and r.ring(s):
			if desk.host.has_method("_sync"): desk.host.audio.cue("service_gong")
			desk.notes=""
			desk.guest_quote={"entering":true}
			desk._refresh()
		return true
	if cmd.begins_with("guest:"):
		var id:=cmd.trim_prefix("guest:")
		if id not in cast: return true
		var scene:Workshop=desk.controls.get_node_or_null("Visitors")
		if not scene or not scene.people.has(id) or not scene.people[id].is_visible_in_tree(): return true
		desk.guest=id
		desk.notes=""
		desk._refresh()
		return true
	if here=="" or here not in cast or desk.guest_quote!=_selection(s,here):
		_leave(desk,"这两份餐食换过了，重新看看。" if here=="xiaoman" else "等原片拿稳了再谈。")
		return true
	desk.notes=""
	match cmd:
		"trade:sell","trade:redeem","trade:return":
			if here!="bar": return true
			desk._bar_trade=cmd.trim_prefix("trade:")
		"trade:borrow":
			if here!="bar": return true
			_bar_result(desk,"borrow")
		"bar_commit":
			if here!="bar" or desk._bar_trade not in DEALS: return true
			_bar_result(desk,desk._bar_trade)
		"appointment","engineer":
			if here!=("bar" if cmd=="appointment" else "engineer"): return true
			desk.needle.start(desk,here)
		"invite","private":
			if here!=("announcer" if cmd=="invite" else "collector") or not r.in_hand(s): return true
			desk.needle.start(desk,here)
		"contract":
			if here!="xiaoman": return true
			if r.contract>=0 and s.day.day>=r.contract: desk._food_quote=desk._meal_terms(false)
			if not desk._food_quote: desk.notes=r.contract_step(s)
		"deliver_meals":
			# 自留和订单风险由唱片匣与这里共用的交餐确认再次核实。
			return here!="xiaoman" or desk._food_quote.get("rack",true)
		_: return false
	desk._refresh()
	return true
