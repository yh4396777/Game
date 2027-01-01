extends "res://tests/facility_depth_019.gd"
## 固定验水台、集雨槽和水机只认现场的原瓶、原批、原券。原生视口单独留图。
const Water=preload("res://pack/consumables.gd")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	for scenario in [_carry,_vessels,_bills,_scope,_pages,_rain_bill,_boost_bill,_self_power,_samples,_energy,_fast_water]:
		_reset()
		_style()
		check(await scenario.call()==true,"water case completed")
	g.queue_free()
	await process_frame
	print("Water station · ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<150))

func _style(big:=false,ink:=false)->void:
	g.world.markers=false
	g._apply_access({"show_keys":false,"large":big,"ink":ink,"quiet_motion":true})
	check(not g.world.markers and not g.panel.show_keys and not g.world.show_keys,"walk up without markers or key prompts")

func _table():
	return g.panel.card.get_meta("water_table")

func _button_for(intent:String)->Button:
	for b in g.panel._choices:
		if b.get_meta("intent","")=="facility/"+intent: return b
	return null

func _pose(uid:String)->Vector2:
	return _table().seats[uid].get_global_rect().get_center()

func _pointer(at:Vector2,down:bool)->void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	root.push_input(e,true)

func _slide(at:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=at
	e.global_position=at
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)

func _pad(id:JoyButton)->void:
	var e:=InputEventJoypadButton.new()
	e.button_index=id
	for state in [true,false]:
		e.pressed=state
		root.push_input(e,true)

func _all()->void:
	var e:=InputEventKey.new()
	e.keycode=KEY_A
	e.ctrl_pressed=true
	for down in [true,false]:
		e.pressed=down
		root.push_input(e,true)

func _interrupt(intent:String)->void:
	var b:=_button_for(intent)
	if not b:
		check(false,"no transaction "+intent)
		return
	var point:=b.get_global_rect().get_center()
	_pointer(point,true)
	g.panel.card.propagate_notification(Control.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_pointer(point,false)

func _layout()->void:
	var panel=g.panel
	check(Rect2(0,0,1600,900).encloses(panel.card.get_global_rect()),"inside viewport")
	for child in panel.card.get_children():
		if not child is Label and not child is Button: continue
		check(panel.card.get_global_rect().encloses(child.get_global_rect()),"control inside panel "+child.text)
		if not child.text or "\n" in child.text: continue
		var px:int=child.get_theme_font_size("font_size")
		var face:Font=child.get_theme_font("font")
		check(face.get_string_size(child.text,0,-1,px).x<=child.size.x+1,"no compression "+child.text)
	if panel.card.has_meta("water_table"):
		var taken:=[]
		var grid_text:=RegEx.create_from_string("第 *[0-9]+ *行|[0-9]+ *列")
		for b in _table().seats.values():
			var here:Rect2=b.get_global_rect()
			check(taken.all(func(r):return not here.intersects(r)),"separate physical targets")
			taken.append(here)
			check(grid_text.search(b.accessibility_name)==null and "P00000" not in b.accessibility_name and "mL" in b.accessibility_name,"read real samples")
			check(not b.tooltip_text,"no row or column popup")

func _carry()->bool:
	var s=g.s
	var id:=_build_at("test_station",1164)
	var upstairs:=_build_at("locker",522,2)
	_at(1164)
	s.power.energy=2
	check(s.flow.modern and g.world.nearby()==id,"current shop, E at the real station")
	key(KEY_E)
	if not g.panel.card or not g.panel.card.has_meta("water_table"): return false
	check(not _table().samples and g.panel._choices.is_empty(),"no empty list or spurious command")
	await _picture("no-water")
	key(KEY_ESCAPE)
	s.inv.built=true
	var outside:=[]
	for loc in ["shelf","store","kitchen",upstairs]:
		var uid:String=s.inv.add("water",loc,65,"寄存")
		check(uid!="","fixture "+loc)
		if uid!="": outside.append(s.inv.items[uid].duplicate(true))
	var cold:=_build_at("chiller",833)
	_at(1164)
	var far:String=s.inv.add("water",cold,67,"远柜")
	check(far!="","water in cold storage")
	var lots:=supply({"empty_bottle":1,"water":4,"energy":2})
	s.inv.items[lots[1]].proof=3
	s.inv.items[lots[2]].proof=1
	s.inv.items[lots[3]].proof=2
	s.inv.items[lots[4]].origin="港口配送 · #P000001"
	key(KEY_E)
	if not g.panel.card or not g.panel.card.has_meta("water_table"): return false
	check(_table().samples.keys()==lots.slice(1,5),"only carried liquid water")
	check(not _button_for("verify:"+id) and not _button_for("sample_page:"+id),"no payment or bulk button on entry")
	_layout()
	await _picture("bottles")
	var old:Vector2=g.panel.card.position
	var handle:=old+Vector2(154,39)
	_pointer(handle,true)
	_slide(handle-Vector2(110,0))
	key(KEY_ESCAPE)
	_pointer(handle,false)
	check(g.panel.visible and g.panel.card.position==old and not g.panel._motion.captured,"cancel title movement without closing the tray")
	_pointer(handle,true)
	_slide(handle-Vector2(75,0))
	_pointer(handle-Vector2(75,0),false)
	check(g.panel.card.position==old-Vector2(75,0),"move the entire station before selecting bottles")
	click(_pose(lots[1]))
	check(not _table().selected and _shows("70.0"),"known bottle legible without slot or cost")
	var dest:Vector2=_table().global_position+_table().tray.get_center()
	var home:=_pose(lots[2])
	for how in ["escape","blur","outside","right","pad"]:
		_pointer(home,true)
		_slide(dest)
		check(_table().dragging and _table().pickup==lots[2],"drag keeps bottle")
		match how:
			"escape": key(KEY_ESCAPE)
			"blur": _table().notification(Control.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			"outside": dest=Vector2(70,90)
			"right": click(dest,MOUSE_BUTTON_RIGHT)
			"pad": _pad(JOY_BUTTON_B)
		_pointer(dest,false)
		dest=_table().global_position+_table().tray.get_center()
		check(not _table().selected and s.power.energy==2 and not _table().dragging,"release safely "+how)
	_pointer(home,true)
	_slide(dest)
	await _picture("placing")
	_pointer(dest,false)
	check(_table().selected.keys()==[lots[2]] and _pose(lots[2]).y>home.y,"drop into tray")
	_pointer(_pose(lots[2]),true)
	_slide(home)
	_pointer(home,false)
	check(not _table().selected and _pose(lots[2])==home,"drag back to rack")
	var room_sample:Dictionary=s.inv.items[lots[2]].duplicate(true)
	check(Water.test_batch(s.inv,[room_sample]+outside,s.power)!="" and s.power.energy==2 and s.inv.items[lots[2]].proof==1,"cabinet request cannot bill even one bottle")
	_table().seats[lots[2]].grab_focus()
	key(KEY_ENTER)
	check(_table().selected.keys()==[lots[2]],"keyboard moves one bottle")
	_table().seats[lots[3]].grab_focus()
	_pad(JOY_BUTTON_A)
	check(_table().selected.keys()==lots.slice(2,4),"pad moves a second bottle")
	check(_shows("冷柜") and "冷柜" in _button_for("verify:"+id).accessibility_name,"visible and spoken risk")
	_layout()
	await _picture("warning")
	key(KEY_ESCAPE)
	check(not g.panel.visible and not g.panel.get_meta("test_selection") and s.power.energy==2,"back to the machine, no bill")
	s.inv.window_layout.erase("production/machine")
	key(KEY_E)
	check(not _table().selected,"fresh tray on return")
	g.command("facility/sample:"+id+":"+far)
	check(not _table().selected,"a remote bottle cannot be chosen by id")
	supply({"water":4})
	g.panel.clear()
	_style(true,true)
	g.show_page("facilities","use:"+id)
	click(_pose(lots[2]))
	click(_pose(lots[3]))
	_layout()
	await _picture("with-page")
	hit("facility/verify:"+id)
	check(s.power.energy==0 and _table().selected.is_empty() and _shows("70.0"),"bill and read after")
	check(s.inv.items[lots[2]].proof==3 and s.inv.items[lots[3]].proof==3 and s.inv.items[lots[4]].proof==0,"right two samples")
	check(not _button_for("verify:"+id),"no automatic retest")
	_layout()
	await _picture("result")
	return true

func _vessels()->bool:
	var s=g.s
	var id:=_build_at("test_station",1164)
	var ids:=supply({"water_small":1,"water_large":1,"raw":1,"bottle":1,"flask":1,"water":2})
	for n in 2:
		var source:Dictionary=s.inv.items[ids[n+5]].duplicate(true)
		var receiver:Dictionary=s.inv.items[ids[n+3]].duplicate(true)
		check(Water.pour(s.inv,source,receiver,500)=="","put water in the original vessel")
	s.power.energy=3
	g.show_page("facilities","use:"+id)
	var table=_table()
	check(table.samples.keys()==ids.slice(0,5),"two empty sources left off the station")
	check(table.seats[ids[0]].size.y<table.seats[ids[1]].size.y,"different water bottles")
	check(table._picture(table.samples[ids[2]])=="raw" and table._picture(table.samples[ids[3]])=="bottle" and table._picture(table.samples[ids[4]])=="flask","preserve carried containers")
	var between:Vector2=(_pose(ids[0])+_pose(ids[1]))*.5
	click(between)
	check(not _table().selected,"space between bottles does not take a neighbour")
	var motion:=InputEventMouseMotion.new()
	motion.position=_pose(ids[3])
	motion.global_position=motion.position
	root.push_input(motion,true)
	check("500 mL" in _table().note.text and "自行分装" in _table().note.text,"show real volume and transfer source on demand")
	_layout()
	await _picture("vessels")
	click(_pose(ids[3]))
	click(_pose(ids[4]))
	hit("facility/verify:"+id)
	check(s.inv.items[ids[3]].proof==3 and s.inv.items[ids[4]].proof==3 and s.power.energy==1,"no penalty for 500 mL in a larger bottle")
	return true

func _bills()->bool:
	var s=g.s
	var id:=_build_at("test_station",1164)
	var samples:=supply({"water":2,"energy":2})
	var first:String=samples[0]
	var voucher:String=samples[2]
	s.power.energy=0
	g.show_page("facilities","use:"+id)
	click(_pose(first))
	_interrupt("charge:"+id)
	check(s.power.energy==0 and s.inv.items.has(voucher),"never charge across focus loss")
	s.inv.items[voucher].marked=true
	hit("facility/charge:"+id)
	check(s.power.energy==0 and s.inv.items.has_all(samples) and _table().selected.has(first),"do not swap a reserved voucher behind the counter")
	var second:String=samples[3]
	s.inv.items[second]=s.inv.items[second].duplicate(true)
	hit("facility/charge:"+id)
	check(s.power.energy==0 and s.inv.items.has(second),"reject identical voucher with reused id")
	var retired:=_button_for("charge:"+id)
	hit("facility/charge:"+id)
	check(s.power.energy==5 and s.inv.items.has(voucher) and not s.inv.items.has(second),"use exactly the fresh coupon")
	retired.pressed.emit()
	check(s.power.energy==5,"retired payment ignored")
	_interrupt("verify:"+id)
	check(s.power.energy==5 and s.inv.items[first].proof==0,"no reading across focus loss")
	s.power.energy=4
	hit("facility/verify:"+id)
	check(s.power.energy==4 and s.inv.items[first].proof==0 and _table().selected.has(first),"changed price requires another look")
	s.inv.items[first]=s.inv.items[first].duplicate(true)
	hit("facility/verify:"+id)
	check(not _table().selected and s.power.energy==4 and s.inv.items[first].proof==0,"same id, new bottle")
	click(_pose(first))
	check(s.inv.move(first,"kitchen")=="","put water down")
	hit("facility/verify:"+id)
	check(not _table().selected and not _table().samples.has(first) and s.power.energy==4,"movement invalidates whole tray")
	click(_pose(samples[1]))
	s.facilities.units[id]=s.facilities.units[id].duplicate(true)
	hit("facility/verify:"+id)
	check(s.power.energy==4 and not _table().selected,"replacement station invalidates tray")
	s.power.energy=1
	click(_pose(samples[1]))
	_build_at("chiller",833)
	hit("facility/verify:"+id)
	check(s.power.energy==1 and _table().selected.size()==1 and _shows("冷柜"),"new outage pauses payment")
	hit("facility/verify:"+id)
	g.command("facility/verify:"+id)
	check(s.power.energy==0 and s.inv.items[samples[1]].proof==3,"one payment after risk review")
	return true

func _scope()->bool:
	var id:=_build_at("test_station",833)
	var s=g.s
	var ids:=supply({"water":1,"energy":1})
	s.power.energy=1
	_at(839)
	g.show_page("facilities","use:"+id)
	click(_pose(ids[0]))
	s.feet.x=622
	check(not s.facilities.near(s,id),"counter reach alone cannot put a bottle on this tray")
	g.command("facility/verify:"+id)
	check(not g.panel.visible and s.power.energy==1 and s.inv.items[ids[0]].proof==0,"walk away before frame")
	g.show_page("facilities","use:"+id)
	check(not g.panel.card.has_meta("water_table"),"no interaction from other side of shop")
	g.panel.clear()
	for delayed in [true,false]:
		_at(839)
		g.show_page("facilities","use:"+id)
		click(_pose(ids[0]))
		s.level=2
		if delayed:
			await process_frame
			await process_frame
		g.command("facility/charge:"+id)
		check(not g.panel.visible and not g.panel.get_meta("test_selection") and s.power.energy==1 and s.inv.items.has(ids[1]),"stairs invalidate charge and tray")
	return true

func _pages()->bool:
	var s=g.s
	var f=s.facilities
	var id:=_build_at("test_station",1164)
	_at(1164)
	for tier in [1,2]: check(f.upgrade(s,id,supply(C.upgrade_cost("test_station",tier)))=="","more recesses")
	var bottles:=supply({"water":13})
	s.power.energy=12
	_style(true,true)
	g.show_page("facilities","use:"+id)
	if not g.panel.card or not g.panel.card.has_meta("water_table"): return false
	_all()
	check(_table().selected.size()==6 and _table().pages==3,"select six, no charge")
	click(g.panel.card.global_position+_table().shelf.get_center(),MOUSE_BUTTON_WHEEL_DOWN)
	check(_table().page==1 and _table().selected.size()==6,"whole first tray remains selectable on page 2")
	_pad(JOY_BUTTON_X)
	check(_table().selected.size()==12,"all twelve places")
	_layout()
	await _picture("full-tray")
	var turn:=_button_for("samples:"+id+":2")
	check(turn.get_rect().get_center().y<77,"real next page button lies on the movable header")
	var close:Button=g.panel.card.get_children().filter(func(c):return c is Button and c.text=="×").front()
	check(close.get_rect().position.x-turn.get_rect().end.x>=30,"the close key has a margin beyond the next page")
	var place:Vector2=g.panel.card.position
	var mouse:=turn.get_global_rect().get_center()
	_pointer(mouse,true)
	_slide(mouse+Vector2(0,90))
	_pointer(mouse+Vector2(0,90),false)
	check(g.panel.card.position==place and _table().page==1 and not g.panel._motion.captured,"release outside neither moves nor turns")
	hit("facility/samples:"+id+":2")
	check(_table().page==2 and not g.panel._motion.captured,"window drag does not consume the page turn")
	if not _table().seats.has(bottles[12]): return false
	click(_pose(bottles[12]))
	check(_table().selected.size()==12 and not _table().selected.has(bottles[12]),"cannot overload the tray")
	click(_pose(bottles[0]))
	click(_pose(bottles[12]))
	check(not _table().selected.has(bottles[0]) and _table().selected.has(bottles[12]),"swap visible bottle across pages")
	hit("facility/verify:"+id)
	check(s.power.energy==0 and s.inv.items[bottles[0]].proof==0 and s.inv.items[bottles[12]].proof==3,"only this tray billed")
	_pad(JOY_BUTTON_B)
	check(not g.panel.visible,"pad returns to shop")
	return true

func _rain_bill()->bool:
	var s=g.s
	var f=s.facilities
	var id:=_build_at("rain",1164)
	check(f.start(s,id,"catch",[])=="","collect rain")
	s.day.day+=1
	f.next_day(s,"雨天")
	_build_at("chiller",833)
	_at(1164)
	var unit:Dictionary=f.units[id]
	var sensor:="facility/test_rain:%s:%d:%d"%[id,unit.batch.last,unit.batch.ml]
	s.power.energy=1
	g.show_page("facilities","use:"+id)
	check(_shows("冷柜") and "冷柜" in _button_for(sensor.trim_prefix("facility/")).accessibility_name,"cistern, risk is visible and spoken")
	_layout()
	await _picture("rain-on")
	_interrupt(sensor.trim_prefix("facility/"))
	check(s.power.energy==1 and unit.batch.proof==0,"rain stays untested across focus loss")
	unit.batch=unit.batch.duplicate(true)
	hit(sensor)
	check(s.power.energy==1 and unit.batch.proof==0,"no old receipt for a changed batch")
	unit.batch.quality=48.
	hit(sensor)
	check(s.power.energy==1 and unit.batch.proof==0,"changing water without changing volume")
	s.power.energy=0
	hit(sensor)
	check(not _table_chargeable(sensor) and unit.batch.proof==0,"no bill when power is lost")
	g.panel.clear()
	_style(true,true)
	var voucher:String=supply({"energy":1})[0]
	g.show_page("facilities","use:"+id)
	_layout()
	await _picture("rain-off-large")
	_interrupt("charge:"+id)
	check(s.power.energy==0 and s.inv.items.has(voucher),"never charge across focus loss")
	s.inv.items[voucher].marked=true
	hit("facility/charge:"+id)
	check(s.power.energy==0 and s.inv.items.has(voucher),"rain, voucher is now reserved")
	s.inv.items[voucher].marked=false
	g.show_page("facilities","use:"+id)
	hit("facility/charge:"+id)
	check(s.power.energy==5 and not s.inv.items.has(voucher),"use a real voucher on the actual cistern")
	hit(sensor)
	g.command(sensor)
	check(s.power.energy==4 and unit.batch.proof==3 and _shows("48.0"),"single valid test, no auto-claim")
	_layout()
	await _picture("cistern")
	click(_button_for("claim:"+id).global_position+Vector2(50,54))
	check(unit.batch.is_empty() and s.inv.list_at("bag").any(func(it):return it.kind=="rainwater" and it.proof==3),"bottle only when picked up")
	return true

func _table_chargeable(intent:String)->bool:
	var b:=_button_for(intent.trim_prefix("facility/"))
	return b and not b.disabled

func _boost_bill()->bool:
	var s=g.s
	var f=s.facilities
	var id:=_build_at("distiller",1164)
	_at(1164)
	for tier in [1,2]: check(f.upgrade(s,id,supply(C.upgrade_cost("distiller",tier)))=="","tank upgrade")
	var input:=supply(C.recipe("distill",3).need)
	s.power.energy=2
	check(f.start(s,id,"distill",input)=="","distillation")
	_style(true,true)
	g.show_page("facilities","use:"+id)
	_build_at("chiller",833)
	hit("facility/boost:"+id)
	var unit:Dictionary=f.units[id]
	check(s.power.energy==2 and unit.batch.left==1 and _shows("冷柜"),"new outage needs review at the distiller")
	check("冷柜" in _button_for("boost:"+id).accessibility_name,"distiller risk is audible")
	_layout()
	await _picture("distiller-warning")
	_interrupt("boost:"+id)
	check(s.power.energy==2 and unit.batch.left==1,"do not accelerate across focus loss")
	unit.batch=unit.batch.duplicate(true)
	hit("facility/boost:"+id)
	check(s.power.energy==2 and unit.batch.left==1,"not a different batch")
	g.s.level=2
	hit("facility/boost:"+id)
	check(not g.panel.visible and s.power.energy==2 and unit.batch.left==1,"another floor is not close enough")
	_at(1164)
	g.show_page("facilities","use:"+id)
	hit("facility/boost:"+id)
	g.command("facility/boost:"+id)
	check(s.power.energy==0 and unit.batch.left==0,"one acceleration, no replay")
	return true

func _self_power()->bool:
	var s=g.s
	var f=s.facilities
	var id:=_build_at("rain",1164)
	_at(1164)
	for tier in [1,2]: check(f.upgrade(s,id,supply(C.upgrade_cost("rain",tier)))=="","upgrade rain collector")
	check(f.start(s,id,"catch",[])=="","catch")
	s.day.day+=1
	f.next_day(s,"雨天")
	s.power.energy=0
	var b:Dictionary=f.units[id].batch
	var spare:String=supply({"energy":1})[0]
	g.show_page("facilities","use:"+id)
	check(not _shows("还差") and not _shows("冷柜") and not _button_for("charge:"+id),"self-powered test never asks for a coupon")
	_layout()
	await _picture("self-power")
	s.power.energy=1
	hit("facility/test_rain:%s:%d:%d"%[id,b.last,b.ml])
	check(s.power.energy==1 and b.proof==3,"self-powered meter ignores shop power changes")
	g.command("facility/charge:"+id)
	check(s.power.energy==1 and s.inv.items.has(spare),"a spent meter cannot redeem a hidden ticket")
	return true
