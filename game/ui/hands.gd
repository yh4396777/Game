extends Control
## The held mesh is only a preview. The numbered part changes hands on release.
signal leave
const D=preload("res://shop/device.gd")
const T=preload("res://ui/theme.gd")
const Stage=preload("res://world/bench_stage.gd")
const TOOLS=["手","软刷","测试笔","修理包"]
const FOOT:=Rect2(34,767,1028,105)
const TRAY:=Rect2(1096,112,218,58)
const BOX:=Rect2(1320,112,222,58)
const EXIT:=Rect2(1382,22,163,59)
const FLIP:=Rect2(839,26,164,57)
const EXPLODE:=Rect2(653,26,166,57)
const POWER:=Rect2(828,783,197,63)
const MODE:=Rect2(609,783,211,63)
const PROGRAM:=Rect2(1102,744,391,54)
const TIPS:=Rect2(1097,804,326,55)
const INSPECT:=Vector2(1321,604)
var s
var b
var d:Dictionary
var audio
var stage:=Stage.new()
var ink:=Control.new()
var player:=preload("res://world/bench_audio.gd").new()
var focus:=""
var tool:=0
var box:=false
var drag:=""
var start:=Vector2.ZERO
var last:=Vector2.ZERO
var dial:=Vector2.ZERO
var status:=""
var reading:=""
var pointer:=Vector2.ZERO
var chosen:=""
var running:=false
var help:=false
var wipe_point:=0
var seam:=0
var compatible:=0
var effect:=0.
var grip:=Vector3.ZERO
var prev_angle:=0.
var latch:=""
var slots:={}
var cue:=AudioStreamPlayer.new()
var next_turn:=4.
var disc_out:=false
var travel:=0.

func setup(panel) -> void:
	s=panel.s
	b=s.bench
	audio=panel.sound
	d=b.rack[panel.arg]
	size=Vector2(1600,900)
	add_child(stage)
	stage.setup(s,d)
	stage.mode=int(d.get("mode",0))
	add_child(player)
	if d.id==s.neighbours.theatre.uid:
		add_child(cue)
		cue.stream=preload("res://art/foley/cue.wav")
		cue.bus=&"HarborEvents"
	else: cue.free()
	add_child(ink)
	ink.size=size
	ink.mouse_filter=MOUSE_FILTER_IGNORE
	ink.draw.connect(_paint)
	refresh()

func refresh() -> void:
	stage.anchors.clear()
	compatible=0
	for part in b.box.values():
		if D.fits(d,part): compatible+=1
	slots.clear()
	var group:Dictionary=b.box if box else d.tray
	var n:=0
	for pid in group:
		if box and not D.fits(d,group[pid]): continue
		var rect:=Rect2(1100+(n%3)*149,186+(n/3)*112,142,108)
		slots[pid]=rect
		stage.anchors[pid]=rect.get_center()-Vector2(0,14)
		n+=1
	stage.sync_table()
	ink.queue_redraw()

func _text(txt:String,pos:Vector2,px:=22,color:=T.PAPER,w:=-1.) -> void:
	T.text(ink,txt,pos.x,pos.y,T.px(px),color,w)

func _button(r:Rect2,txt:String,selected:=false) -> void:
	var parts:=txt.split("  ",false,1)
	var count:=r==TRAY or r==BOX
	T.tool(ink,r,txt if count else parts[0],"" if count or parts.size()<2 else parts[1],selected,r.has_point(pointer))

func _part_name(part:Dictionary) -> String:
	var name:=D.label(d.model,part.slot)
	if part.slot=="tone": name=("原版" if part.variant=="original" else "普通")+name
	var owner:String=b.CLIENTS.get(part.owner,"")
	if owner!="": name+=" · "+owner
	elif d.original.get(part.slot,"")==part.id: name+=" · 原装"
	if part.tested: name+=" · "+("断续" if part.broken else "平稳")
	return name

# 节目单、检视和焊接共用右侧托盘，隐藏的操作不能截获鼠标。
func _tray_free()->bool:
	return stage.held=="" and not disc_out and not stage.exploded and not (tool==3 and chosen!="")

func _program_action()->String:
	if d.id!=s.neighbours.theatre.uid or not _tray_free(): return ""
	if not d.parts.has("cover"):
		return "重读节目单  H" if s.neighbours.theatre.studied else "查看节目单  H"
	if s.neighbours.theatre.heard and not s.foley.archive_click and not s.neighbours.theatre.aligned and s.neighbours.theatre.playable(s):
		return "录下换幕声  H"
	return ""

func _paint() -> void:
	var now:=0. if T.reduced else Time.get_ticks_msec()*.001
	T.shade(ink,Rect2(-720,-119,3150,277),Vector2(.5,.42),.9)
	_text(s.inv.info(D.actual_kind(d) if D.closed(d) else d.kind).name,Vector2(55,66),31)
	if d.owner in b.CLIENTS: _text(b.CLIENTS[d.owner]+"寄存",Vector2(390,64),20,T.SOFT,256)
	if not disc_out:
		_button(EXPLODE,"分解图  X",stage.exploded)
		_button(FLIP,"转面  F")
	_button(EXIT,"收工  Esc")
	if not disc_out and not stage.exploded:
		_button(TRAY,"托盘  %d"%d.tray.size() if d.tray else "托盘",not box)
		_button(BOX,"适配件  %d"%compatible if compatible else "零件盒",box)
	for pid in slots:
		var r:Rect2=slots[pid]
		var p:Dictionary=b.locate(d,pid)
		if p.is_empty(): continue
		ink.draw_rect(r,Color("fff4d619") if r.has_point(pointer) else Color("080c101c"))
		ink.draw_rect(r,T.FOCUS if pid==chosen else T.RULE,false,1.8)
		var txt:=D.label(d.model,p.slot)
		T.text(ink,txt,r.position.x,r.end.y-9,T.px(18),T.PAPER,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	if stage.held!="":
		var p:Dictionary=b.locate(d,stage.held)
		if not p.is_empty():
			_text(_part_name(p),Vector2(1102,750),19,T.PAPER,436)
			_button(Rect2(1103,768,178,55),"翻面  R")
			_button(Rect2(1295,768,234,55),"放回  Esc")
			if not d.parts.has(p.slot) and stage.face(p.slot) and D.blocked(d,p.slot,true)=="":
				var at:=stage.project(p.slot)
				ink.draw_arc(at,23,0,TAU,48,T.MINT,2,true)
				if stage.held_at.distance_to(at)<60: ink.draw_circle(at,13,Color("f1e5bc67"))
	elif chosen!="" and slots.has(chosen) and tool!=3:
		_text(_part_name(b.locate(d,chosen)),Vector2(1102,660),19,T.PAPER,436)
	if _tray_free():
		var time:="" if d.work else preload("res://ui/work_orders.gd").work_time(s,d)
		var program:=_program_action()
		if program!="": _button(PROGRAM,program)
		if time!="": _text(time,Vector2(1113,708),20,T.RUST if "错过" in time else T.SOFT)
		if d.model=="radio":
			_text("%05.1f   MHz"%(d.freq*.1),Vector2(1113,757),25)
			var x:float=1113+384.*(d.freq-880)/200.
			ink.draw_line(Vector2(1113,778),Vector2(1497,778),T.RULE,3)
			ink.draw_line(Vector2(x,770),Vector2(x,786),T.GOLD,3)
		_button(TIPS,"操作提示  F1",help)
	if disc_out:
		T.carbon(ink,MODE.grow(16),.96)
		_button(MODE,"唱片归位  M",true)
	elif not stage.exploded and stage.held=="":
		T.carbon(ink,FOOT,.96)
		for i in 4:
			_button(_tool_rect(i),TOOLS[i]+"  "+str(i+1),tool==i)
		_button(MODE,D.MODES[d.model][stage.mode]+"  M")
		_button(POWER,"停止  空格" if running else ("试机" if tool==1 else "试机  空格"),running)
	if focus!="" and d.parts.has(focus) and drag!="lift" and stage.held=="":
		var at:=stage.project(focus)
		ink.draw_arc(at,25,0,TAU,50,T.PAPER,1.6,true)
		var tip:=D.label(d.model,focus)
		if focus=="knob" and d.model=="radio": tip="边缘调频　中心提起"
		if focus=="screw": tip+="　逆时针松开" if d.turn<.01 else ("　提起" if d.turn>=D.TURNS-.01 else "　旋紧 / 松开")
		if d.probed.has(focus): tip+=" · "+str(d.probed[focus])
		var width:=T.FONT.get_string_size(tip,0,-1,T.px(20)).x+40
		var tx:=at.x+34 if at.x+width<1024 else at.x-width-34
		var ty:=clampf(at.y,142,653)
		tx=clampf(tx,55,1058-width)
		T.carbon(ink,Rect2(tx,ty-30,width,64),.94)
		_text(tip,Vector2(tx+20,ty+10),20)
	if tool==1 and stage.face("body"):
		var at:=stage.dust_point(wipe_point) if pointer==Vector2.ZERO else pointer
		if at.x<1060:
			ink.draw_arc(at,32,0,TAU,32,Color("f2debd9e"),2,true)
			for n in 8:
				ink.draw_line(at+Vector2(-9+n*3,7),at+Vector2(4+n*2,-13),Color("bc9365"),3,true)
			ink.draw_line(at+Vector2(10,-9),at+Vector2(41,-51),Color("936447"),12,true)
	if tool==3 and chosen!="" and d.tray.has(chosen):
		_text("沿触点向右焊接　→",Vector2(1115,702),22,T.GOLD)
		for n in 5:
			var point:=Vector2(1140+82*n,746)
			if n>0: ink.draw_line(point-Vector2(82,0),point,T.MINT if n<seam else T.RULE,4,true)
			ink.draw_circle(point,12,T.MINT if n<seam else Color("b07653"))
			if n==seam: ink.draw_arc(point,21,0,TAU,36,T.FOCUS,3,true)
	var line:=status if status!="" else reading
	if status=="" and not running:
		if stage.exploded: line=""
		elif stage.held!="": line=("B  放入托盘" if box else "B  放入零件盒") if T.hints else ""
		elif disc_out: line=""
		elif drag=="disc": line="向右移出盘片"
		elif tool==3: line="每件耗用一个修理包" if chosen!="" else "托盘里选坏件　·　每件耗用一个修理包"
		elif tool==0 and d.model=="record" and _over_disc(pointer) and T.hints: line="M  换片"
	if line!="":
		T.carbon(ink,Rect2(47,682,973,75),.91)
		_text(line,Vector2(66,730),21,T.PAPER,924.)
	if running:
		for i in 39:
			var amp:=1. if not stage.lit or player.stream==null or not player.playing else 3.+12.*absf(sin(i*1.78+now*7.)*cos(i*.2-now))
			ink.draw_line(Vector2(801+i*5,720-amp),Vector2(801+i*5,720+amp),T.MINT,2.5,true)
	if help:
		var lines:=[TOOLS[tool],"空处拖转　·　滚轮缩放　·　右键平移　·　双击聚焦",
			"F 转面　·　Home 复位　·　X 看分解图　·　1 至 4 换工具"]
		match tool:
			0:
				lines.append("方向键转动　·　Tab 选部件　·　回车提起　·　Q 松 / E 紧螺钉")
				lines.append("V 选散件　·　回车拿取或压入　·　R 翻面　·　B 换盒")
				lines.append("M 换档　·　空格试机"+("　·　旋钮或 [ ] 调频" if d.model=="radio" else ""))
			1: lines.append("方向键移刷　·　空格落刷")
			2: lines.append("Tab 选部件　·　回车测量")
			3:
				lines.append("V 选坏件　·　回车拿起　·　沿触点拖动或按 → 走线")
				lines.append("每件耗用一个修理包")
		T.carbon(ink,Rect2(72,116,982,53*lines.size()+46),.99)
		for i in lines.size(): _text(lines[i],Vector2(108,176+53*i),28 if i==0 else 20,T.GOLD if i==0 else T.PAPER)

func _tool_rect(i:int) -> Rect2:
	return Rect2(51+i*137,783,134,63)

func _process(dt:float) -> void:
	if running or effect>0:
		effect-=dt
		ink.queue_redraw()
	if running and stage.playing and d.id==s.neighbours.theatre.uid and not s.neighbours.theatre.aligned:
		if stage.model.revolutions>=next_turn:
			next_turn+=4.
			cue.play()
			s.neighbours.theatre.heard=true
			reading="第四圈，轻轻一响。背盖下露出一角节目单。"
	if running and not player.playing and stage.playing and d.model!="fan":
		stage.playing=false

func _rest() -> void:
	player.stop()
	running=false
	stage.playing=false
	stage.lit=false
	reading=""

func _play() -> void:
	status=""
	if disc_out or drag=="disc": return
	if running:
		_rest()
		return
	if not D.closed(d):
		status=D.closure_hint(d)
		return
	var result:=D.listen(d,stage.mode)
	stage.playing=result.active
	stage.lit=result.lit
	running=true
	reading=result.text
	player.play_test(result.sound)
	if d.id==s.neighbours.theatre.uid and result.active:
		next_turn=stage.model.revolutions+4.
		preload("res://world/keepsake_audio.gd").loop_track(player)
		reading="唱针很稳。再听一会儿……" if not s.neighbours.theatre.aligned else "换幕销归位，舞厅今晚可以开场了。"
	if result.sound=="radio":
		b._credit(s,d)
		b.announce(s)
		reading+="　·　"+b.radio_line(s)
	audio.cue("dial")

func _tune(amount:int) -> void:
	if d.model!="radio" or not d.parts.has("knob"): return
	var freq:=clampi(int(d.freq)+amount,880,1080)
	if freq==d.freq: return
	d.freq=freq
	d.tests.erase("1")
	if b.playing==d.id: b.playing=""

	stage.pose()
	if running and stage.mode==1:
		var r:=D.listen(d,1)
		if reading!=r.text:
			reading=r.text
			player.play_test(r.sound)
		if r.sound=="radio":
			b._credit(s,d)
			b.announce(s)
			reading+="　·　"+b.radio_line(s)

func _select(t:int) -> void:
	_cancel()
	tool=t
	status=""
	if tool!=0: _rest()
	pointer=Vector2.ZERO
	if t==3 and box:
		box=false
		refresh()
	if t==3 and b.repair_kit(s)=="": status=b.missing_kit(s)

func _cancel() -> void:
	if disc_out or drag=="disc":
		stage.model.set_disc_lift(0.,0.)
		disc_out=false
		stage.mode=int(d.get("mode",0))
	if drag=="lift" and stage.model.pieces.has(latch):
		stage.model.pieces[latch].position=grip
	drag=""
	latch=""
	chosen=""
	seam=0
	stage.release()
	ink.queue_redraw()

func _notification(what:int) -> void:
	if not is_inside_tree(): return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_cancel()
		_rest()

func _cycle() -> void:
	var keys:=[]
	for slot in D.SLOTS[d.model]:
		if not d.parts.has(slot) or not stage.face(slot): continue
		if slot=="screw" or D.blocked(d,slot)=="" or tool==2 and not d.parts.has("cover"):
			keys.append(slot)
	focus="" if keys.is_empty() else keys[(keys.find(focus)+1)%keys.size()]
	chosen=""
	status=""

func _turn(amount:float) -> void:
	if focus!="screw" or not stage.face("screw") or not d.parts.has("screw"): return
	_rest()
	var prev:float=d.turn
	status=b.turn(s,d.id,amount)
	stage.pose()
	if not is_equal_approx(prev,d.turn):
		if d.turn==0 or d.turn>=D.TURNS-.01: audio.cue("latch")
		elif floori(prev*3)!=floori(d.turn*3): audio.cue("dial")

func _lift(slot:String) -> void:
	_rest()
	var pid:String=d.parts[slot].id
	status=b.detach(s,d.id,slot)
	if status!="": return
	audio.cue("lid" if slot=="cover" else "insert")
	box=false
	focus=""
	stage.rebuild()
	refresh()
	chosen=pid

func _grasp(pid:String) -> void:
	if tool==3 and d.tray.has(pid):
		chosen=pid
		seam=0
		if not d.tray[pid].broken:
			status="这件没坏，省下修理包吧。"
			chosen=""
		elif b.repair_kit(s)=="":
			status=b.missing_kit(s)
			chosen=""
		else: status="焊好"+D.label(d.model,d.tray[pid].slot)+"要用一个修理包。"
		return
	tool=0
	focus=""
	status=""
	chosen=pid
	stage.grasp(pid,INSPECT)

func _fit() -> void:
	var pid:=stage.held
	var p:Dictionary=b.locate(d,pid)
	if p.is_empty(): return
	if not stage.face(p.slot):
		status="接口在另一面，先把机器转过来。"
		return
	status=b.install(s,d.id,pid,p.slot)
	if status!="": return
	_rest()
	_cancel()
	stage.rebuild()
	refresh()
	focus=p.slot
	audio.cue("latch" if p.slot=="cover" else "insert")

func _switch() -> void:
	if stage.held!="":
		var pid:=stage.held
		status=b.transfer(s,d.id,pid,not box)
		if status!="": return
	_cancel()
	box=not box
	tool=0
	refresh()

func _wipe(from:Vector2,to:Vector2) -> void:
	if not stage.face("body"): return
	var changed:=false
	for i in D.DUST:
		if i in d.clean: continue
		var pos:=stage.dust_point(i)
		var target:=to if from==to else Geometry2D.get_closest_point_to_segment(pos,from,to)
		if target.distance_to(pos)>34: continue
		var err:String=b.clean(s,d.id,i)
		if err!="":
			status=err
			return
		changed=true
		stage.wipe(i,false)
	if changed:
		stage.patina.update(stage.grime)
		status="铭牌清楚了" if D.state(d).clean else ""
		if effect<=0: audio.cue("paper")
		effect=.14

func _solder() -> void:
	if not d.tray.has(chosen) or not d.tray[chosen].broken: return
	var kit:String=b.repair_kit(s)
	if kit=="":
		status=b.missing_kit(s)
		_cancel()
		return
	seam+=1
	audio.cue("tune")
	if seam<5: return
	status=b.mend(s,d.id,chosen,kit)
	if status=="":
		status="焊点接通　·　用掉一个修理包"
		stage.rebuild()
	_cancel()
	refresh()

func _key(ev:InputEventKey) -> void:
	var k:=ev.keycode
	if help or k==KEY_F1:
		help=not help
		return
	if k==KEY_H and _program_action()!="":
		if not d.parts.has("cover") and s.neighbours.theatre.studied:
			status="「第四圈落幕」 · 退休放映员愿收原机"
		else:
			status=s.neighbours.theatre.study(s) if not d.parts.has("cover") else s.neighbours.theatre.record(s)
		return
	if k==KEY_ESCAPE:
		if stage.exploded: stage.exploded=false; stage.pose()
		elif drag!="" or chosen!="" or stage.held!="" or disc_out: _cancel()
		else: leave.emit()
		return
	if disc_out and k!=KEY_M: return
	var v:Array=d.view
	if k==KEY_X:
		_cancel()
		_rest()
		stage.exploded=not stage.exploded
		stage.pose()
		return
	if k==KEY_F:
		v[0]=0. if cos(v[0])<0 else PI
		v[1]=.12
		v[3]=0.
		v[4]=0.
		focus=""
		stage.pose()
		return
	if k==KEY_HOME:
		d.view=[-.28,.32,.84 if d.model=="fan" else .93,0.,0.]
		stage.pose()
		return
	if k in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		var dx:=int(k==KEY_RIGHT)-int(k==KEY_LEFT)
		var dy:=int(k==KEY_DOWN)-int(k==KEY_UP)
		if tool==1:
			wipe_point=wrapi(wipe_point+dx*2+dy*20,0,D.DUST)
			pointer=Vector2.ZERO
		elif tool==3 and dx>0: _solder()
		elif stage.held!="":
			stage.inspect_angle+=dx*.28
			stage.move_hand(INSPECT)
		else:
			v[0]+=dx*.17
			v[1]+=dy*.16
			stage.pose()
		return
	if stage.exploded: return
	match k:
		KEY_1,KEY_2,KEY_3,KEY_4: _select(k-KEY_1)
		KEY_TAB: _cycle()
		KEY_Q,KEY_E: _turn(.9 if k==KEY_Q else -.9)
		KEY_BRACKETLEFT,KEY_BRACKETRIGHT: _tune((-1 if k==KEY_BRACKETLEFT else 1)*(5 if ev.shift_pressed else 1))
		KEY_R:
			if stage.held!="":
				var p:Dictionary=b.locate(d,stage.held)
				p.flip=not p.flip
				stage.inspect_angle=0
				stage.move_hand(INSPECT)
				status=""
		KEY_V:
			if not slots.is_empty():
				stage.release()
				chosen=slots.keys()[(slots.keys().find(chosen)+1)%slots.size()]
				focus=""
		KEY_B: _switch()
		KEY_M:
			_rest()
			if disc_out:
				stage.model.set_disc_lift(0.,0.)
				disc_out=false
			else: stage.mode=1-stage.mode
			d.mode=stage.mode
			audio.cue("dial")
		KEY_SPACE:
			if tool==1 and not running: _wipe(stage.dust_point(wipe_point),stage.dust_point(wipe_point))
			else: _play()
		KEY_ENTER,KEY_KP_ENTER:
			if stage.held!="": _fit()
			elif chosen!="": _grasp(chosen)
			elif focus!="" and d.parts.has(focus) and stage.face(focus):
				if tool==2: status=D.check_part(d,focus)
				else: _lift(focus)

func _disc_pos(offset:float) -> Vector2:
	var m=stage.model
	return stage.eye.unproject_position(m.to_global(m.disc_center+m.DISC_TRAVEL*offset))

func _over_disc(pos:Vector2) -> bool:
	var m=stage.model
	var ray:Vector3=m.global_basis.inverse()*stage.eye.project_ray_normal(pos)
	if ray.y>=-.12: return false
	var at=m.disc_center+(m.DISC_TRAVEL if disc_out else Vector3.ZERO)
	var hit=Plane(Vector3.UP,at).intersects_ray(m.to_local(stage.eye.position),ray)
	return hit!=null and hit.distance_to(at)<m.DISC_RADIUS

func _press(pos:Vector2,double:bool) -> void:
	start=pos
	last=pos
	status=""
	if help: help=false; return
	if PROGRAM.has_point(pos) and _program_action()!="": _simulate(KEY_H); return
	if EXIT.has_point(pos): _cancel(); leave.emit(); return
	if disc_out:
		if MODE.has_point(pos): _simulate(KEY_M)
		elif _over_disc(pos): drag="disc"
		return
	if EXPLODE.has_point(pos): _simulate(KEY_X); return
	if FLIP.has_point(pos): _simulate(KEY_F); return
	if stage.exploded:
		drag="orbit"
		return
	if TRAY.has_point(pos) or BOX.has_point(pos):
		if BOX.has_point(pos)!=box: _switch()
		return
	if stage.held!="":
		if Rect2(1103,768,178,55).has_point(pos): _simulate(KEY_R)
		elif Rect2(1295,768,234,55).has_point(pos): _cancel()
		else:
			drag="hand"
			stage.move_hand(pos)
		return
	for i in 4:
		if _tool_rect(i).has_point(pos): _select(i); return
	if POWER.has_point(pos): _play(); return
	if MODE.has_point(pos): _simulate(KEY_M); return
	for pid in slots:
		if slots[pid].has_point(pos):
			_grasp(pid)
			if stage.held!="": drag="hand"
			return
	if tool==3 and chosen!="" and pos.distance_to(Vector2(1140,746))<34:
		drag="solder"
		seam=0
		_solder()
		return
	if TIPS.has_point(pos) and _tray_free(): help=true; return
	if pos.x>1075: return
	if double:
		var v:Array=d.view
		v[2]=1.49
		v[3]=clampf(v[3]+Stage.CENTER.x-pos.x,-390,390)
		v[4]=clampf(v[4]+Stage.CENTER.y-pos.y,-285,285)
		stage.pose()
		return
	if tool==1:
		drag="wipe"
		_wipe(pos,pos)
		return
	if tool==0 and d.model=="record" and _over_disc(pos) and stage.pick(pos)=="body":
		_rest()
		drag="disc"
		focus=""
		travel=0.
		return
	focus=stage.pick(pos)
	if focus=="body" or focus=="":
		focus=""
		drag="orbit"
		return
	if tool==2:
		status=D.check_part(d,focus)
		audio.cue("tune")
		return
	if focus=="screw" or focus=="knob" and d.model=="radio" and pos.distance_to(stage.project("knob"))>23:
		dial=stage.project(focus)
		if focus=="screw":
			var other:=stage.eye.unproject_position(stage.model.to_global(stage.pivots.screw*Vector3(-1,1,1)))
			if other.distance_to(pos)<dial.distance_to(pos): dial=other
		prev_angle=(pos-dial).angle()
		drag="dial"
		return
	status=D.blocked(d,focus)
	if status!="": return
	drag="lift"
	latch=focus
	grip=stage.model.pieces[latch].position

func _simulate(k:Key) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=k
	_key(ev)

func _motion(pos:Vector2) -> void:
	var diff:=pos-last
	var v:Array=d.view
	match drag:
		"disc":
			var axis:=_disc_pos(1.)-_disc_pos(0.)
			var slide:float=(pos-start).dot(axis)/maxf(1.,axis.length_squared())
			travel=clampf(slide+float(disc_out),0.,1.)
			var lift:=clampf(maxf(travel*4.,(start.y-pos.y)/93.),0.,1.)
			stage.model.set_disc_lift(lift,remap(maxf(.19,travel),.19,1.,0.,1.))
		"orbit":
			v[0]+=diff.x*.009
			v[1]+=diff.y*.009
			focus=""
			stage.pose()
		"pan":
			v[3]=clampf(v[3]+diff.x,-390.,390.)
			v[4]=clampf(v[4]+diff.y,-285.,285.)
			stage.pose()
		"wipe": _wipe(last,pos)
		"lift":
			var delta:=pos-start
			var z:=.21 if stage.face("body") else -.21
			stage.model.pieces[latch].position=grip+Vector3.BACK*z*minf(1,delta.length()/34.)
			if delta.length()>=36:
				_lift(latch)
				drag=""
				if chosen!="":
					_grasp(chosen)
					drag="hand"
					stage.move_hand(pos)
		"dial":
			var angle:=(pos-dial).angle()
			var move:=angle_difference(prev_angle,angle)
			if pos.distance_to(dial)>=9.:
				if focus=="screw": _turn(-move)
				else: _tune(roundi(move*30))
				prev_angle=angle
			if focus=="screw" and d.turn>=D.TURNS-.01 and pos.distance_to(dial)>100.:
				_lift(focus)
				drag=""
		"hand": stage.move_hand(pos)
		"inspect":
			stage.inspect_angle+=diff.x*.011
			stage.move_hand(INSPECT)
		"solder":
			if seam>0 and pos.distance_to(Vector2(1140+82*seam,746))<32: _solder()
	last=pos

func _drop(pos:Vector2) -> void:
	if drag=="disc":
		if not disc_out and travel>.53:
			disc_out=true
			stage.mode=1-stage.mode
			audio.cue("paper")
		elif disc_out and travel<.25:
			disc_out=false
			d.mode=stage.mode
			audio.cue("insert")
		travel=float(disc_out)
		stage.model.set_disc_lift(travel,travel)
	if drag=="lift" and latch!="": stage.model.pieces[latch].position=grip
	if drag=="hand" and stage.held!="":
		var p:Dictionary=b.locate(d,stage.held)
		if pos.distance_to(start)<9.: stage.move_hand(INSPECT)
		elif pos.x>1080:
			if (BOX.has_point(pos) and not box) or (TRAY.has_point(pos) and box): _switch()
			else: _cancel()
		elif pos.distance_to(stage.project(p.slot))<63. and stage.face(p.slot):
			_fit()
			if stage.held!="": stage.move_hand(INSPECT)
		else:
			_cancel()
			status="零件留在"+("盒内" if box else "托盘")
	if drag=="solder": seam=0
	drag=""
	latch=""

func handle(ev:InputEvent) -> void:
	if ev is InputEventKey:
		if not ev.pressed or ev.echo and ev.keycode not in [KEY_Q,KEY_E,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_BRACKETLEFT,KEY_BRACKETRIGHT]: return
		_key(ev)
	elif ev is InputEventMouseMotion:
		pointer=ev.position
		_motion(pointer)
	elif ev is InputEventMouseButton:
		pointer=ev.position
		if ev.pressed:
			match ev.button_index:
				MOUSE_BUTTON_LEFT: _press(pointer,ev.double_click)
				MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE:
					if stage.held!="":
						drag="inspect"
					else:
						_cancel()
						drag="pan"
					last=pointer
				MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
					d.view[2]=clampf(d.view[2]+(.09 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else -.09),.76,1.9)
					stage.pose()
		elif ev.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_RIGHT]: _drop(pointer)
	ink.queue_redraw()
