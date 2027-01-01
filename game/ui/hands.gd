extends Control
## The held mesh is only a preview. The numbered part changes hands on release.
signal leave
const D=preload("res://shop/device.gd")
const T=preload("res://ui/theme.gd")
const Stage=preload("res://world/bench_stage.gd")
const Hardware=preload("res://ui/repair_hardware.gd")
const TOOLS=Hardware.TOOL_NAMES
const BOX=Hardware.BOX
const TRAY=Hardware.TRAY
const EXIT=Hardware.EXIT
const INSPECT=Hardware.INSPECT
const PROGRAM=Hardware.PROGRAM
const CuePin=preload("res://ui/curtain_pin.gd")
var curtain:=CuePin.new()
var heard_here:=false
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
var sound_id:=""
var spoken_news:=""
var _host
var pointer:=Vector2.ZERO
var chosen:=""
var running:=false
var help:=false
var wipe_point:=0
var seam:=0
var compatible:=0
var effect:=0.
var prev_angle:=0.
var latch:=""
var slots:={}
var cue:=AudioStreamPlayer.new()
var next_turn:=4.
var disc_out:=false
var travel:=0.

var fittings:=Hardware.new()
var hot:=""
var pointing:=false
var joy:=false
var preview_flip:=false
var preview_angle:=0.
var preview_turn:=0.
var hand_scale:=1.
var selected_kit:=""
var kit_unit:Dictionary={}
var selected_part:Dictionary={}
var grip_shape:=Transform3D.IDENTITY
var source:Dictionary={}
var origin_pid:=""
var pending_press:=""
var arm_angle:=0.
var _analog:={}
var _snapshot:Dictionary={}
var _claimed:=0
var _unscrewed:=false
var _took_tool:=false
var _twist:=0.

func setup(panel) -> void:
	_host=panel
	s=panel.s
	b=s.bench
	audio=panel.sound
	d=b.rack[panel.arg]
	size=Vector2(1600,900)
	add_child(stage)
	stage.setup(s,d)
	fittings.lay_desk(stage)
	stage.mode=int(d.get("mode",0))
	focus_mode=Control.FOCUS_ALL
	grab_focus()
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
	if d.id==s.neighbours.theatre.uid and s.neighbours.theatre.background and s.neighbours.theatre.playable(s):
		_play()
		_update()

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
		var rect:=Hardware.seat(n)
		slots[pid]=rect
		stage.anchors[pid]=rect.get_center()
		n+=1
	stage.sync_table()
	if d.id==s.neighbours.theatre.uid and not d.parts.has("cover") and not is_instance_valid(curtain.grip):
		curtain.attach(stage.model,s.neighbours.theatre.aligned)
	fittings.arrange(self)
	_update()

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
	return stage.held=="" and not disc_out and not stage.exploded and not _seated()

func _program_action()->String:
	if d.id!=s.neighbours.theatre.uid or not _tray_free(): return ""
	if not d.parts.has("cover"):
		return "节目单"
	if running and stage.playing and heard_here and not s.foley.archive_click and not s.neighbours.theatre.aligned and s.neighbours.theatre.playable(s):
		return "录下换幕声"
	return ""

func _pin_available()->bool:
	var t=s.neighbours.theatre
	return d.id==t.uid and not t.aligned and t.heard and tool==0 and not d.parts.has("cover") and _tray_free() and curtain.visible(stage) and t.at_bench(s)

func _seat_pin()->void:
	if _pin_available():
		status=s.neighbours.theatre.align_cue(s)
		if s.neighbours.theatre.aligned:
			audio.cue("latch")
			s.changed()
	curtain.set_amount(float(s.neighbours.theatre.aligned))
	focus=""

# 试完后让唱机继续转，就能从柜台听见。中断、换机和失焦不启动背景播放。
func _leave_machine()->void:
	var t=s.neighbours.theatre
	if d.id==t.uid and t.at_bench(s):
		t.background=running and stage.playing and t.heard and t.playable(s)
	leave.emit()

func machine_name()->String:
	# 故障由测试和拆修来判定。没试过之前不把通断结果写进机器名。
	var kind:String=d.kind
	if d.model=="radio" and D.tuned(d): kind="receiver"
	return s.inv.info(kind).name

func _live()->bool:
	return s.bench==b and is_same(b.rack.get(d.id),d) and is_inside_tree() and is_visible_in_tree()

func _update()->void:
	if not _live(): return
	fittings.controls(self)
	fittings.present(self)
	if d.model!="radio" and d.parts.has("knob") and drag not in ["dial","lift"]:
		stage.model.pieces.knob.rotation.z=-.79 if stage.mode else .23
	var line:=_line(true)
	var nameplate:=machine_name()
	if d.owner in b.CLIENTS: nameplate+="，"+b.CLIENTS[d.owner]+"寄存"
	if stage.exploded: nameplate+="，分解图"
	elif stage.held!="": nameplate+="，拿着"+_part_name(b.locate(d,stage.held))
	elif box: nameplate+="，零件盒"
	accessibility_name=nameplate
	accessibility_description=line if line!="" else _spoken_tools()
	ink.queue_redraw()

func _spoken_tools()->String:
	if help: return "。".join(_assistance())
	if stage.exploded: return "方向键转动，退出键收起图纸。"
	if stage.held!="": return "R 翻面，回车装回，B 换盒，退出放回。"
	if _pin_available(): return "H 看节目单。Tab 选换幕销。"
	if _program_action()!="": return "H "+_program_action()+"。"
	var hand:String=TOOLS[tool]+"。"
	if d.model=="radio": hand+="%.1f 兆赫。"%(d.freq*.1)
	return hand+D.MODES[d.model][stage.mode]+"。F 转面，Tab 选部件，V 选散件，F1 查看工具。"

func _subject()->String:
	if help: return ""
	if drag=="pin": return "pin"
	if drag=="dial": return focus
	if drag=="lift": return latch
	if pointing: return hot
	if chosen!="" and slots.has(chosen): return "part:"+chosen
	return focus

func _tip(tag:String,spoken:bool)->String:
	var detail:=spoken or T.hints
	if tag.begins_with("part:"):
		var piece:Dictionary=b.locate(d,tag.get_slice(":",1))
		return "" if piece.is_empty() else _part_name(piece)
	if tag.begins_with("tool:"):
		var nameplate:String=TOOLS[int(tag.get_slice(":",1))]
		return nameplate if not detail else nameplate+"　"+str(int(tag.get_slice(":",1))+1)
	var plain:=""
	var guide:=""
	match tag:
		"pin": return CuePin.WARNING+("　按 A 压下" if joy else "　回车压下") if detail else CuePin.WARNING
		Hardware.TIN:
			plain="零件盒" if not box else "托盘"
			guide="B"
		Hardware.RETURN: plain="原机托盘"; guide="B"
		Hardware.CROSS: plain="收工"; guide="Esc"
		Hardware.PAPER: plain="收起图纸" if stage.exploded else "分解图"; guide="X　右键读说明"
		Hardware.ACTUAL: plain=_program_action(); guide="H"
		"disc": plain=D.MODES.record[stage.mode]; guide="移出唱片" if not disc_out else "放回唱片"
		"power": plain="停机" if running else "试机"; guide="空格"
		"record:0","record:1": plain=D.MODES.record[int(tag.get_slice(":",1))]
		"band": plain="调频" if stage.mode==0 else "试音"; guide="M"
		"knob":
			plain="旋钮"
			if d.model=="radio": plain+="　%.1f MHz"%(d.freq*.1)
			elif d.model in ["fan","box"]: plain+="　"+D.MODES[d.model][stage.mode]
			if tool==0: guide="按下停机" if running else "按下试机"
		_:
			if not d.parts.has(tag): return ""
			plain=D.label(d.model,tag)
			if tag=="screw": guide="提起" if d.turn>=D.TURNS-.01 else "转动"
	if d.probed.has(tag): plain+="　"+str(d.probed[tag])
	if detail and guide!="": plain+="　"+guide
	return plain

func _line(spoken:=false)->String:
	if help: return "。".join(_assistance()) if spoken else ""
	if _subject()=="pin" and _pin_available(): return _tip("pin",spoken)
	if status!="": return status
	if _seated(): return _joint_cost()
	if stage.held!="":
		var part:Dictionary=b.locate(d,stage.held)
		if part: return _part_name(part)+("　背面" if preview_flip else "")
	if reading!="":
		if spoken or _host.captions: return reading
		if spoken_news!="": return spoken_news
	var caption:=_subject()
	if not spoken and pointing and not T.hints: return ""
	if caption=="": return ""
	return _tip(caption,spoken)

func _assistance()->Array:
	if joy:
		return ["A 拿放　B 收手　Y 转面","X 换工具　肩键选机件或散件","方向键转动　左杆看角度　右杆看近远","按左杆换盒　按右杆换档　菜单试机","按下左右肩键旁的扳机松紧螺钉或调频"]
	if stage.held!="":
		return ["抓边拖转　滚轮看近远","回车装入　R 翻面　B 换盒","Esc 放回原处"]
	if stage.exploded: return ["拖动或方向键转动","滚轮看近远　X 收图"]
	match tool:
		1: return ["拖软刷擦灰","方向键移刷　空格落刷","1 放下刷子"]
		2: return ["探笔碰到零件才有读数","Tab 选部件　回车测量","1 放下探笔"]
		3: return ["烙铁放到盘里要修的零件上","V 选零件　回车放上焊台","向右走线　每件用一个修理包","1 放下烙铁"]
	var lines:=["拖机身转面　滚轮看近远　中键平移","F 翻转　Home 摆正　X 看图","Tab 选部件　回车拿放　Q 松 E 紧","V 选散件　B 换盒　1 至 4 换工具","空格试机　M 换档"]
	if d.model=="radio": lines.append("转旋钮或按方括号调频")
	if _program_action()!="": lines.append("H "+_program_action())
	if _pin_available(): lines.append("换幕销沿槽往下推，松手前能退回")
	return lines

func _help_leaf()->void:
	var lines:=_assistance()
	var width:=703.
	var height:=lines.size()*54.+63.
	var x:=803.
	var y:=188.
	T.carbon(ink,Rect2(x,y,width,height),.98)
	for i in lines.size():
		T.text(ink,lines[i],x+39.,y+65.+54.*i,T.px(T.LINE_ITEM),T.PAPER,width-66.)

func _paint()->void:
	if not _live(): return
	fittings.stationery(self)
	var selected:=_subject()
	if selected=="pin" and _pin_available(): Hardware.lower_ink(ink,curtain.spot(stage,curtain.amount)+Vector2(0,29),34.)
	if drag=="" and not help and stage.held=="" and selected!="" and d.parts.has(selected) and stage.face(selected) and not stage.exploded:
		var at:Vector2=stage.project(selected)
		if selected=="screw" and pointing: at=_nearest_head(pointer)
		if selected=="knob" and fittings.projection.has("knob"): at=fittings.projection.knob
		if not fittings.tray_covers(at) and at.y<830 and at.y>69: Hardware.lower_ink(ink,at+Vector2(0,24),38.)
	if stage.held!="" and not help:
		var p:Dictionary=b.locate(d,stage.held)
		if p and not d.parts.has(p.slot) and stage.face(p.slot) and D.blocked(d,p.slot,true)=="":
			var at:Vector2=stage.project(p.slot)
			if stage.held_at.distance_to(at)<62: Hardware.lower_ink(ink,at+Vector2(0,34),53.)
	var line:=_line()
	if line!="":
		var px:=T.px(T.BODY)
		var words:=preload("res://ui/reading.gd").rows(line,902,px,T.FONT)
		var width:=minf(959.,T.FONT.get_string_size(line,0,-1,px).x+65.)
		var step:=T.px(31)
		var rise:=maxi(0,words.size()-1)*step
		T.carbon(ink,Rect2(46,765-rise,width,92+rise),.82 if status=="" else .93)
		for i in words.size():
			T.text(ink,words[i],74,821-rise+i*step,px,T.GOLD if tool==3 and chosen!="" else T.PAPER,902.)
	fittings.tool_in_hand(self)
	if help: _help_leaf()

func _process(dt:float) -> void:
	if not _live(): return
	if d.id==s.neighbours.theatre.uid and not s.neighbours.theatre.at_bench(s):
		interrupt()
		leave.emit()
		return
	if running or effect>0:
		effect-=dt
		ink.queue_redraw()
	if running and stage.playing and d.id==s.neighbours.theatre.uid and not s.neighbours.theatre.aligned:
		if stage.model.revolutions>=next_turn:
			next_turn+=4.
			cue.play()
			heard_here=true
			s.neighbours.theatre.heard=true
			reading="第四圈，咔哒一声。"
			_update()
	if running and not player.playing and stage.playing and d.model!="fan":
		stage.playing=false

func _rest() -> void:
	heard_here=false
	player.stop()
	running=false
	stage.playing=false
	stage.lit=false
	reading=""
	spoken_news=""
	sound_id=""

func _hear(result:Dictionary)->void:
	sound_id=result.sound
	reading=result.text
	spoken_news=result.text if sound_id=="silent" else ""
	player.play_test(sound_id)
	if sound_id=="radio":
		b._credit(s,d)
		b.announce(s)
		spoken_news=b.radio_line(s)
		reading+="　·　"+spoken_news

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
	_hear(result)
	if d.id==s.neighbours.theatre.uid and result.active:
		next_turn=stage.model.revolutions+4.
		preload("res://world/keepsake_audio.gd").loop_track(player)
		reading="唱针很稳。" if not s.neighbours.theatre.aligned else "换幕销归位了。"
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
		# 刻度轮在同一信号区内滑动时，不再次播报同一班船。
		if sound_id!=r.sound: _hear(r)

func _select(t:int) -> void:
	_cancel()
	tool=t
	status=""
	focus=""
	if tool!=0: _rest()
	if t==3 and box:
		box=false
		refresh()
	if t==3 and b.repair_kit(s)=="": status=b.missing_kit(s)

func _restore_grip()->void:
	if latch!="" and stage.model.pieces.has(latch):
		stage.model.pieces[latch].transform=grip_shape
	latch=""
	origin_pid=""
	source={}

func _put_back()->void:
	preview_flip=false
	_snapshot={}
	stage.release()
	hand_scale=1.

func _cancel()->void:
	if drag=="pin": curtain.set_amount(float(s.neighbours.theatre.aligned))
	if disc_out or drag=="disc":
		stage.model.set_disc_lift(0.,0.)
		disc_out=false
		travel=0.
		stage.mode=int(d.get("mode",0))
	_restore_grip()
	if drag=="dial": stage.pose()
	drag=""
	chosen=""
	selected_kit=""
	kit_unit={}
	selected_part={}
	seam=0
	pending_press=""
	_claimed=0
	_put_back()
	ink.queue_redraw()

func interrupt()->void:
	if not is_inside_tree() or not is_instance_valid(stage) or not stage.model or d.is_empty(): return
	_cancel()
	_rest()
	_analog.clear()
	tool=0
	hot=""
	focus=""
	status=""
	pointing=false
	help=false
	_update()

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]: interrupt()

func _cycle() -> void:
	var keys:=[]
	if _pin_available(): keys.append("pin")
	for slot in D.SLOTS[d.model]:
		if not d.parts.has(slot) or not stage.face(slot): continue
		if slot=="screw" or D.blocked(d,slot)=="" or tool==2 and not d.parts.has("cover"):
			keys.append(slot)
	focus="" if keys.is_empty() else keys[(keys.find(focus)+1)%keys.size()]
	chosen=""
	status=""
	selected_part={}
	selected_kit=""
	kit_unit={}
	seam=0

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
	if not d.parts.has(slot): return
	var pid:String=d.parts[slot].id
	status=b.detach(s,d.id,slot)
	if status!="": return
	audio.cue("lid" if slot=="cover" else "insert")
	box=false
	focus=""
	stage.rebuild()
	refresh()
	chosen=pid

func _joint_cost()->String:
	return "焊好"+D.label(d.model,selected_part.slot)+"要用一个修理包。"

func _grasp(pid:String) -> void:
	if not slots.has(pid): return
	var part:Dictionary=b.locate(d,pid)
	if part.is_empty(): return
	if tool==3 and d.tray.has(pid):
		chosen=pid
		seam=0
		selected_part=part
		selected_kit=b.repair_kit(s)
		kit_unit=s.inv.items.get(selected_kit,{})
		if not part.broken:
			status="这件没坏，省下修理包吧。"
			chosen=""
		elif selected_kit=="":
			status=b.missing_kit(s)
			chosen=""
		else: status=_joint_cost()
		return
	tool=0
	focus=""
	status=""
	chosen=pid
	_snapshot=part
	preview_flip=part.flip
	stage.grasp(pid,INSPECT)

func _valid_hand()->bool:
	return stage.held!="" and is_same(b.locate(d,stage.held),_snapshot) and _snapshot.get("id","")==stage.held

func _move(at:Vector2)->void:
	stage.move_hand(at)
	if not _valid_hand(): return
	if at==INSPECT: stage.ghost.scale*=hand_scale
	# 临时翻看的角度只留在手中。随时存档，架上仍是原来那一面。
	if preview_flip!=_snapshot.flip: stage.ghost.rotation.y+=PI

func _flip()->void:
	if not _valid_hand(): return
	preview_flip=not preview_flip
	stage.inspect_angle=0.
	_move(INSPECT)
	status=""
	audio.cue("paper")

func _fit() -> void:
	if not _valid_hand():
		_cancel()
		refresh()
		return
	var pid:=stage.held
	var p:Dictionary=_snapshot
	if not stage.face(p.slot):
		status="接口在另一面。"
		return
	var resting:bool=p.flip
	p.flip=preview_flip
	status=b.install(s,d.id,pid,p.slot)
	if status!="":
		p.flip=resting
		return
	_rest()
	_cancel()
	stage.rebuild()
	refresh()
	focus=p.slot
	audio.cue("latch" if p.slot=="cover" else "insert")

func _switch() -> void:
	if stage.held!="":
		if not _valid_hand():
			_cancel()
			refresh()
			return
		var pid:=stage.held
		status=b.transfer(s,d.id,pid,not box)
		if status!="":
			_move(INSPECT)
			return
		_snapshot.flip=preview_flip
		_snapshot={}
	_cancel()
	box=not box
	tool=0
	focus=""
	refresh()
	audio.cue("lid")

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

func _probe(slot:String)->void:
	if not d.parts.has(slot) or not stage.face(slot): return
	focus=slot
	status=D.check_part(d,slot)
	audio.cue("tune")

func _solder()->void:
	if not _joint_ready(): return
	if seam>=5: return
	seam+=1
	audio.cue("tune")
	if seam==5 and drag!="solder": _finish_joint()

func _joint_ready()->bool:
	if selected_kit=="" or chosen=="": return false
	if not is_same(d.tray.get(chosen),selected_part) or not selected_part.broken or selected_part.id!=chosen:
		status="零件挪过了。"
		_cancel()
		refresh()
		return false
	if not is_same(kit_unit,s.inv.items.get(selected_kit)) or kit_unit.get("kind","")!="kit":
		status="刚才那包焊料不在手边了。"
		_cancel()
		return false
	return true

func _finish_joint()->void:
	if seam!=5 or not _joint_ready(): return
	status=b.mend(s,d.id,chosen,selected_kit)
	if status=="":
		status="焊点接通了。用掉一个修理包。"
		stage.rebuild()
	_cancel()
	refresh()

func _mode(index:int)->void:
	_rest()
	if disc_out:
		stage.model.set_disc_lift(0.,0.)
		disc_out=false
		travel=0.
	else: stage.mode=clampi(index,0,1)
	d.mode=stage.mode
	status=D.MODES[d.model][stage.mode]
	audio.cue("dial")

func _program()->void:
	if _program_action()=="": return
	focus=""
	if not d.parts.has("cover"):
		status=s.neighbours.theatre.study(s)
	else: status=s.neighbours.theatre.record(s)

func _zoom(direction:int)->void:
	if stage.held!="":
		if drag=="hand":
			stage.inspect_angle+=direction*PI/4.
			if absf(stage.inspect_angle)>=PI*.5:
				preview_flip=not preview_flip
				stage.inspect_angle=0.
			_move(pointer)
		elif drag=="":
			hand_scale=clampf(hand_scale+.12*direction,.57,1.22)
			_move(INSPECT)
		return
	if drag!="" or disc_out: return
	d.view[2]=clampf(d.view[2]+.09*direction,.76,1.9)
	stage.pose()

func _explore()->void:
	_cancel()
	_rest()
	tool=0
	focus=""
	status=""
	stage.exploded=not stage.exploded
	stage.pose()

func _next_loose()->void:
	if slots.is_empty(): return
	var prior:=chosen
	_cancel()
	chosen=slots.keys()[(slots.keys().find(prior)+1)%slots.size()]
	focus=""
	status=""

func _key(ev:InputEventKey) -> void:
	var k:=ev.keycode
	if help:
		help=false
		return
	if k==KEY_ESCAPE:
		if stage.exploded: _explore()
		elif drag!="" or chosen!="" or stage.held!="" or disc_out:
			_cancel()
			status=""
			focus=""
		else: _leave_machine()
		return
	if drag!="": return
	if k==KEY_F1:
		help=true
		return
	if disc_out:
		if k==KEY_M: _mode(stage.mode)
		return
	if k==KEY_H:
		_program()
		return
	if k in [KEY_EQUAL,KEY_KP_ADD,KEY_MINUS,KEY_KP_SUBTRACT]:
		_zoom(1 if k in [KEY_EQUAL,KEY_KP_ADD] else -1)
		return
	var v:Array=d.view
	if k==KEY_X:
		_explore()
		return
	if k==KEY_F:
		v[0]=0. if cos(v[0])<0 else PI
		v[1]=.12
		v[3]=0.
		v[4]=0.
		focus=""
		status=""
		stage.pose()
		return
	if k==KEY_HOME:
		d.view=[-.28,.23 if d.model in ["fan","radio"] else .49,.84 if d.model=="fan" else .93,0.,0.]
		focus=""
		status=""
		stage.pose()
		return
	if k in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		var dx:=int(k==KEY_RIGHT)-int(k==KEY_LEFT)
		var dy:=int(k==KEY_DOWN)-int(k==KEY_UP)
		if tool==1:
			wipe_point=wrapi(wipe_point+dx*2+dy*20,0,D.DUST)
		elif tool==3 and selected_kit!="" and dx>0: _solder()
		elif stage.held!="":
			stage.inspect_angle+=dx*.28
			if absf(stage.inspect_angle)>=PI*.5: _flip()
			_move(INSPECT)
		else:
			focus=""
			v[0]+=dx*.17
			v[1]+=dy*.16
			stage.pose()
		return
	if stage.exploded: return
	match k:
		KEY_1,KEY_2,KEY_3,KEY_4: _select(k-KEY_1)
		KEY_TAB:
			if stage.held=="": _cycle()
		KEY_Q,KEY_E:
			if stage.held=="": _turn(.9 if k==KEY_Q else -.9)
		KEY_BRACKETLEFT,KEY_BRACKETRIGHT:
			if stage.held=="": _tune((-1 if k==KEY_BRACKETLEFT else 1)*(5 if ev.shift_pressed else 1))
		KEY_R: _flip()
		KEY_V: _next_loose()
		KEY_B: _switch()
		KEY_M:
			if stage.held=="": _mode(1-stage.mode)
		KEY_SPACE:
			if stage.held!="": return
			if tool==1 and not running: _wipe(stage.dust_point(wipe_point),stage.dust_point(wipe_point))
			else: _play()
		KEY_ENTER,KEY_KP_ENTER:
			if stage.held!="": _fit()
			elif chosen!="": _grasp(chosen)
			elif focus=="pin" and _pin_available(): _seat_pin()
			elif focus!="" and d.parts.has(focus) and stage.face(focus):
				if tool==2: _probe(focus)
				elif tool==0: _lift(focus)
			elif _program_action()!="": _program()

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

func _nearest_head(at:Vector2)->Vector2:
	var heads:=stage.model.screw_heads()
	var nearest:=stage.eye.unproject_position(heads[0].global_position)
	for cap:Node3D in heads:
		var p:=stage.eye.unproject_position(cap.global_position)
		if p.distance_squared_to(at)<nearest.distance_squared_to(at): nearest=p
	return nearest

func _loose_at(pos:Vector2)->String:
	for pid in slots:
		if pid==fittings.docked: continue
		if slots[pid].has_point(pos) and stage.on_table.has(pid) and stage.on_table[pid].visible: return pid
	return ""

func _part_under(pos:Vector2)->String:
	if fittings.tray_covers(pos) or BOX.has_point(pos) or EXIT.has_point(pos) or Hardware.LEAF.has_point(pos): return ""
	if PROGRAM.has_point(pos) and _program_action()!="": return ""
	for i in range(1,4):
		if Hardware.tool_rect(i).has_point(pos): return ""
	var mesh:=stage.pick(pos)
	if mesh=="body" or mesh=="" or not stage.face(mesh): return ""
	return mesh

func _seated()->bool:
	return tool==3 and chosen!="" and selected_kit!="" and not selected_part.is_empty()

func _target(pos:Vector2)->String:
	if help: return ""
	if EXIT.has_point(pos): return Hardware.CROSS
	if disc_out: return "disc" if _over_disc(pos) else ""
	if box and not stage.exploded:
		if Hardware.TRAY_RETURN.has_point(pos): return Hardware.RETURN
	elif stage.held=="" and Hardware.LEAF.has_point(pos): return Hardware.PAPER
	if stage.exploded: return ""
	if BOX.has_point(pos): return Hardware.TIN
	if stage.held!="":
		if pos.distance_to(stage.held_at)<209.: return "held"
		return ""
	if PROGRAM.has_point(pos) and _program_action()!="": return Hardware.ACTUAL
	if _seated():
		if pos.distance_to(Hardware.pad(0))<38.: return "lead"
	else:
		for i in range(1,4):
			if Hardware.tool_rect(i).has_point(pos): return "tool:"+str(i)
	var pid:=_loose_at(pos)
	if pid!="": return "part:"+pid
	if fittings.tray_covers(pos): return ""
	if _pin_available() and pos.distance_to(curtain.spot(stage,0.))<clampf(28.*d.view[2],20.,44.): return "pin"
	var mesh:=stage.pick(pos)
	if tool==0:
		if d.model=="record" and _over_disc(pos) and mesh=="body": return "disc"
		var switch:=fittings.machine(self,mesh,pos)
		if switch!="": return switch
	if mesh in ["","body"] or not stage.face(mesh): return ""
	return mesh

func handle_cursor(point:Vector2)->int:
	if not _live() or help: return Input.CURSOR_ARROW
	if drag!="": return Input.CURSOR_DRAG
	var tag:=hot if pointing and point==pointer else _target(point)
	if tag in [Hardware.CROSS,Hardware.PAPER,Hardware.ACTUAL,Hardware.RETURN,Hardware.TIN,"lead","power","band"] or tag.begins_with("record:"):
		return Input.CURSOR_POINTING_HAND
	if tag!="" or point.x<1062: return Input.CURSOR_MOVE
	return Input.CURSOR_ARROW

func _snapshot_slot(key:String)->void:
	latch=key
	source=d.parts[key]
	origin_pid=source.id
	grip_shape=stage.model.pieces[latch].transform

func _same_slot()->bool:
	return latch!="" and is_same(d.parts.get(latch),source) and source.id==origin_pid

func _press(pos:Vector2,double:bool) -> void:
	start=pos
	last=pos
	status=""
	hot=_target(pos)
	pending_press=""
	_took_tool=false
	arm_angle=0.
	if hot=="pin":
		drag="pin"
		focus=""
		chosen=""
		return
	if hot==Hardware.CROSS:
		drag="tap"
		pending_press=hot
		return
	if disc_out:
		if hot=="disc":
			drag="disc"
			travel=1.
		return
	if stage.held!="":
		if hot==(Hardware.RETURN if box else Hardware.TIN):
			drag="tap"
			pending_press=hot
			return
		if hot=="held" and absf(pos.x-stage.held_at.x)>55.:
			drag="inspect"
			preview_angle=stage.inspect_angle
		else:
			drag="hand"
			_move(pos)
		return
	if hot in [Hardware.PAPER,Hardware.ACTUAL,Hardware.RETURN,Hardware.TIN,"power","band"] or hot.begins_with("record:"):
		drag="tap"
		pending_press=hot
		return
	if stage.exploded:
		drag="orbit"
		return
	if hot.begins_with("tool:"):
		var next:=int(hot.get_slice(":",1))
		_took_tool=tool==next
		_select(next)
		drag="tool"
		return
	if hot.begins_with("part:"):
		_grasp(hot.get_slice(":",1))
		if stage.held!="":
			drag="hand"
			_move(pos)
		return
	if hot=="lead":
		drag="solder"
		seam=0
		_solder()
		return
	if pos.x>1062 and hot=="":
		if tool!=0: _select(0)
		return
	if double and hot=="":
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
	if tool==2:
		drag="probe"
		return
	if hot=="disc":
		_rest()
		drag="disc"
		focus=""
		travel=0.
		return
	focus=hot if d.parts.has(hot) else ""
	if focus=="" or tool==3:
		focus=""
		drag="orbit"
		return
	if focus!="knob" and running: _rest()
	if focus=="screw" or focus=="knob" and Hardware.on_dial(self,pos):
		_snapshot_slot(focus)
		dial=_nearest_head(pos) if focus=="screw" else fittings.projection.get("knob",stage.project("knob"))
		prev_angle=(pos-dial).angle()
		preview_turn=d.turn
		arm_angle=0.
		_unscrewed=false
		_twist=0.
		drag="dial"
		return
	status=D.blocked(d,focus)
	if status!="": return
	_snapshot_slot(focus)
	if focus=="knob": stage.model.pieces.knob.position.z-=.042
	drag="lift"

func _simulate(k:Key) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=k
	_key(ev)

## 移动预览沿原机的轴心拉出。放手后再核编号，未落在托盘里仍归原位。
func _drag_out(pos:Vector2)->void:
	if not _same_slot(): return
	var delta:=pos-start
	var node:Node3D=stage.model.pieces[latch]
	var distance:=delta.length()
	var pull:=clampf(distance/55.,0.,1.)
	var original:Vector3=stage.model.to_global(grip_shape.origin)
	var from_depth:=stage.eye.position.z-original.z
	var blend:=smoothstep(66.,322.,distance)
	var depth:=lerpf(from_depth-.45*pull,minf(3.72,from_depth),blend)
	var projected:=stage.eye.unproject_position(original)
	var point:=projected.lerp(start,blend)+delta*pull
	var unit:=stage.eye.project_position(Vector2(1,0),from_depth).distance_to(stage.eye.project_position(Vector2.ZERO,from_depth))
	var extent:Vector3=stage.bounds[latch].size
	var diameter:=maxf(extent.x,maxf(extent.y,extent.z))
	var scale_to:=depth/from_depth*lerpf(1.,clampf(unit*115./diameter,.10,1.19),blend)
	var held_basis:Basis=stage.model.global_basis*grip_shape.basis
	var transform_in_hand:=Transform3D(held_basis.scaled(Vector3.ONE*scale_to),stage.eye.project_position(point,depth))
	transform_in_hand.origin-=transform_in_hand.basis*stage.bounds[latch].get_center()*blend
	node.global_transform=transform_in_hand

func _rotate(pos:Vector2)->void:
	if not _same_slot() or pos.distance_to(dial)<9.: return
	if focus=="screw" and preview_turn>=D.TURNS-.01 and pos.distance_to(dial)>96.:
		_unscrewed=true
		_drag_out(pos)
		return
	if _unscrewed:
		stage.model.pieces.screw.transform=grip_shape
		_unscrewed=false
	var angle:=(pos-dial).angle()
	var delta:=angle_difference(prev_angle,angle)
	if last.distance_to(dial)<5.: delta=0.
	prev_angle=angle
	arm_angle+=delta
	if focus=="screw":
		preview_turn=clampf(preview_turn-delta,0.,D.TURNS)
		stage.model.set_turn(preview_turn)
	elif d.model=="radio":
		_twist+=delta*30.
		var advance:=roundi(_twist)
		_twist-=advance
		_tune(advance)
	else:
		stage.model.pieces.knob.rotation.z=clampf((-.79 if stage.mode else .23)-arm_angle,-.9,.41)

func _motion(pos:Vector2) -> void:
	var diff:=pos-last
	var v:Array=d.view
	match drag:
		"pin":
			if _pin_available(): curtain.move(stage,pos)
			else: _cancel()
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
			hot=""
			stage.pose()
		"pan":
			v[3]=clampf(v[3]+diff.x,-390.,390.)
			v[4]=clampf(v[4]+diff.y,-285.,285.)
			stage.pose()
		"tool":
			if start.distance_to(pos)>18 and tool==1:
				drag="wipe"
				_wipe(pos,pos)
		"wipe": _wipe(last,pos)
		"lift": _drag_out(pos)
		"dial": _rotate(pos)
		"hand": _move(pos)
		"inspect":
			stage.inspect_angle=preview_angle+clampf((pos.x-start.x)*.015,-PI,PI)
			_move(INSPECT)
		"solder":
			if seam>0 and seam<5:
				var pad:=Hardware.pad(seam)
				var nearest:=Geometry2D.get_closest_point_to_segment(pad,last,pos) if pos!=last else last
				while seam>0 and seam<5 and nearest.distance_to(pad)<29.:
					_solder()
					if seam>=5 or seam<=0: break
					pad=Hardware.pad(seam)
					nearest=Geometry2D.get_closest_point_to_segment(pad,last,pos) if pos!=last else last
		"": hot=_target(pos)
	last=pos

func _tap(tag:String)->void:
	match tag:
		Hardware.CROSS:
			_cancel()
			_leave_machine()
		Hardware.ACTUAL: _program()
		Hardware.PAPER: _explore()
		Hardware.TIN,Hardware.RETURN: _switch()
		"power": _play()
		"band": _mode(1-stage.mode)
		"record:0","record:1": _mode(int(tag.get_slice(":",1)))

func _release_slot(pos:Vector2)->void:
	var valid:=_same_slot()
	var slot:=latch
	var mode:=drag
	_restore_grip()
	if not valid: return
	if mode=="dial" and slot=="screw":
		_turn(preview_turn-float(d.turn))
		if d.turn>=D.TURNS-.01 and status=="" and _unscrewed and TRAY.has_point(pos):
			_lift(slot)
	elif slot=="knob" and pos.distance_to(start)<8. and absf(arm_angle)<.09: _play()
	elif mode=="dial":
		if d.model!="radio" and absf(arm_angle)>.41: _mode(int(arm_angle>0))
		stage.pose()
	elif TRAY.has_point(pos) and pos.distance_to(start)>36.:
		_lift(slot)

func _drop_held(pos:Vector2)->void:
	if not _valid_hand():
		_cancel()
		refresh()
		return
	var p:Dictionary=b.locate(d,stage.held)
	if pos.distance_to(start)<9.:
		_move(INSPECT)
		return
	if BOX.has_point(pos) and not box or Hardware.TRAY_RETURN.has_point(pos) and box:
		_switch()
		return
	var target:=_nearest_head(pos) if p.slot=="screw" else stage.project(p.slot)
	if not fittings.tray_covers(pos) and pos.distance_to(target)<63. and stage.face(p.slot):
		_fit()
		if stage.held!="": _move(INSPECT)
		return
	_cancel()

func _drop(pos:Vector2) -> void:
	match drag:
		"pin":
			if _pin_available() and curtain.amount>=.87 and pos.distance_to(curtain.spot(stage,1.))<=33.: _seat_pin()
			else: curtain.set_amount(float(s.neighbours.theatre.aligned))
		"tap":
			var down_here:=pending_press in stage.model.caps and pos.distance_to(start)<8.
			if down_here or _target(pos)==pending_press: _tap(pending_press)
		"disc":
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
		"tool":
			if pos.distance_to(start)<12.:
				if _took_tool: _select(0)
			elif tool==2: _probe(_part_under(pos))
			elif tool==3: _grasp(_loose_at(pos))
		"probe": _probe(_part_under(pos))
		"lift","dial": _release_slot(pos)
		"hand": _drop_held(pos)
		"inspect":
			if absf(stage.inspect_angle-preview_angle)>PI*.46: _flip()
			else:
				stage.inspect_angle=preview_angle
				_move(INSPECT)
		"solder":
			if seam==5 and pos.distance_to(Hardware.pad(4))<37.: _finish_joint()
			else: seam=0
	drag=""
	pending_press=""
	_claimed=0
	if _live(): hot=_target(pos)

func _wheel(step:int)->void:
	if drag=="" and help: return
	if drag=="" and hot=="knob":
		if d.model=="radio": _tune(step)
		else: _mode(int(step>0))
	else: _zoom(step)

func _mouse(event:InputEventMouseButton)->void:
	var btn:=event.button_index
	if not event.pressed:
		if _claimed==btn and drag!="": _drop(pointer)
		return
	if btn in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_wheel(1 if btn==MOUSE_BUTTON_WHEEL_UP else -1)
		return
	if help:
		help=false
		return
	if drag!="":
		if btn==MOUSE_BUTTON_RIGHT: _cancel()
		return
	match btn:
		MOUSE_BUTTON_LEFT: _press(pointer,event.double_click)
		MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE:
			start=pointer
			last=pointer
			if hot==Hardware.PAPER and btn==MOUSE_BUTTON_RIGHT:
				help=true
			elif stage.held!="":
				drag="inspect"
				preview_angle=stage.inspect_angle
			elif not disc_out:
				if btn==MOUSE_BUTTON_RIGHT and tool!=0: _select(0)
				else: drag="pan" if btn==MOUSE_BUTTON_MIDDLE else "orbit"
	_claimed=btn if drag!="" else 0

func _controller(btn:int)->void:
	var k:int={
		JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,
		JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_START:KEY_SPACE,JOY_BUTTON_BACK:KEY_F1,
		JOY_BUTTON_LEFT_SHOULDER:KEY_TAB,JOY_BUTTON_RIGHT_SHOULDER:KEY_V,JOY_BUTTON_LEFT_STICK:KEY_B,
		JOY_BUTTON_RIGHT_STICK:KEY_M,JOY_BUTTON_Y:KEY_R if stage.held!="" else KEY_F,JOY_BUTTON_X:KEY_1+(tool+1)%4
	}.get(btn,0)
	if k: _simulate(k)

func _axis(axis:int,value:float)->void:
	if absf(value)<.28:
		_analog.erase(axis)
		return
	if absf(value)<.63 or _analog.has(axis) or help or drag!="": return
	_analog[axis]=true
	match axis:
		JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT:
			var minus:=axis==JOY_AXIS_TRIGGER_LEFT
			if focus=="screw": _simulate(KEY_Q if minus else KEY_E)
			elif d.model=="radio": _simulate(KEY_BRACKETLEFT if minus else KEY_BRACKETRIGHT)
		JOY_AXIS_LEFT_X: _simulate(KEY_LEFT if value<0 else KEY_RIGHT)
		JOY_AXIS_LEFT_Y: _simulate(KEY_UP if value<0 else KEY_DOWN)
		JOY_AXIS_RIGHT_Y: _zoom(1 if value<0 else -1)
		JOY_AXIS_RIGHT_X:
			if stage.held!="": _flip()
			elif disc_out: _mode(stage.mode)
			else: _explore()

func handle(ev:InputEvent) -> void:
	if not _live() or not can_process(): return
	if ev is InputEventKey:
		if not ev.pressed or ev.echo and ev.keycode not in [KEY_Q,KEY_E,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_BRACKETLEFT,KEY_BRACKETRIGHT]: return
		pointing=false
		hot=""
		joy=false
		_key(ev)
	elif ev is InputEventJoypadButton:
		if not ev.pressed: return
		pointing=false
		hot=""
		joy=true
		_controller(ev.button_index)
	elif ev is InputEventJoypadMotion:
		if absf(ev.axis_value)<.28:
			_analog.erase(ev.axis)
			return
		if absf(ev.axis_value)<.63 or _analog.has(ev.axis): return
		pointing=false
		hot=""
		joy=true
		_axis(ev.axis,ev.axis_value)
	elif ev is InputEventMouse:
		pointing=true
		joy=false
		pointer=ev.position
		if ev is InputEventMouseMotion: _motion(pointer)
		elif ev is InputEventMouseButton:
			if drag=="": hot=_target(pointer)
			_mouse(ev)
	else: return
	_update()
