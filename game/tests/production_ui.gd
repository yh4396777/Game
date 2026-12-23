extends "res://tests/facility_depth_019.gd"
## 沿设备原入口手做一批，检查首次授权、设柜、缺料、跨夜、停止及键盘返回。
const Style=preload("res://ui/theme.gd")

func _has(key_name:String)->bool:
	return g.panel._choices.any(func(b):return b.get_meta("intent","")=="facility/"+key_name and not b.disabled)

func _fit(tag:String)->void:
	var controls:=[]
	for b in g.panel._choices:
		var r:Rect2=b.get_global_rect()
		check(Rect2(0,0,1600,900).encloses(r),tag+" within screen "+b.text)
		check(b.get_theme_font("font").get_string_size(b.text,0,-1,b.get_theme_font_size("font_size")).x<r.size.x,tag+" readable "+b.text)
		for x in controls: check(not x.intersects(r),tag+" overlap "+b.text)
		controls.append(r)
	for l in g.panel.card.get_children():
		if not l is Label: continue
		var font:Font=l.get_theme_font("font")
		var dims:=font.get_multiline_string_size(l.text,0,l.size.x if l.autowrap_mode else -1,l.get_theme_font_size("font_size"))
		check(dims.x<=l.size.x+1 and dims.y<=l.size.y+1,tag+" label "+l.text)

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.panel.quiet_motion=true
	_reset()
	var s=g.s
	var f=s.facilities
	var stove:=_build_at("stove",1164)
	var cabinet:=_build_at("locker",753,2)
	_at(1164)
	var open:="facility/auto_open:"+stove
	var start:="facility/auto_set:"+stove
	var stop:="facility/auto_stop:"+stove
	var use:="use:"+stove
	g.show_page("facilities",use)
	check(not _has("auto_open:"+stove),"untried machines do not suggest automation")
	g.command(open)
	check(g.panel.arg==use,"automation is still locked")
	supply({"grain":2})
	hit("facility/fill:"+stove+":bread")
	hit("facility/select:"+stove)
	hit("facility/commit:"+stove)
	s.day.day+=1
	f.next_day(s,"晴天")
	g.show_page("facilities",use)
	check(not _has("auto_open:"+stove),"must actually collect the food")
	hit("facility/claim:"+stove)
	_fit("first")
	await _picture("production-first")
	s.power.energy=0
	hit(open)
	check(_shows("储能") and _has("auto_set:"+stove),"charge or wait")
	await _picture("production-short")
	key(KEY_ESCAPE)
	check(g.panel.arg==use and not f.auto_info(s,stove).active,"Esc cancels changes")
	check(root.gui_get_focus_owner().get_meta("intent","")==open,"back to machine button")
	key(KEY_ENTER)
	check(g.panel.arg.begins_with("auto:"),"enter on restored focus")
	hit("facility/target:"+stove+":3")
	hit("facility/bin:"+stove+":1")
	hit("facility/refuel:"+stove)
	check(g.panel.arg=="auto:"+stove+":bread:"+cabinet+":3:1","turn on fuel with explicit choice")
	click(Vector2(600,240),MOUSE_BUTTON_RIGHT)
	check(not f.auto_info(s,stove).active and g.panel.arg==use,"right click cancels")
	supply({"energy":1})
	hit(open)
	hit("facility/charge:"+stove)
	check(s.power.energy==5 and not f.auto_info(s,stove).active,"top-up does not authorize")
	hit("facility/bin:"+stove+":1")
	hit("facility/target:"+stove+":2")
	s.inv.rename_bin("早班面包和谷物",cabinet)
	for i in 4: check(s.inv.add("grain",cabinet,65,"轮渡")!="","grain to cabinet")
	g.show_page("facilities",g.panel.arg)
	_fit("draft")
	await _picture("production-draft")
	g.panel.large_type=true
	Style.large=true
	g.show_page("facilities",g.panel.arg)
	_fit("large draft")
	await _picture("production-large")
	hit(start)
	g.command(start)
	check(f.auto_info(s,stove).active and s.power.energy==4 and s.inv.count_kind("grain")==2,"once only")
	var clone=_read()
	check(clone.facilities.auto_info(clone,stove).get("limit")==2,"saved rule")
	_fit("running")
	await _picture("production-running")
	hit(open)
	_fit("active")
	check(_has("auto_stop:"+stove) and not _has("target:"+stove+":2"),"read-only while active")
	await _picture("production-active")
	key(KEY_ESCAPE)
	for n in 2:
		s.day.day+=1
		f.next_day(s,"晴天")
	g.show_page("facilities",use)
	check(s.inv.list_at(cabinet).filter(func(it):return it.kind=="bread").size()==4 and s.power.energy==3,"two batches to linked bin")
	_fit("stock")
	await _picture("production-stock")
	hit("facility/bin_walk:"+stove)
	check(g.world.goal==cabinet,"visit linked cabinet")
	_at(1164)
	g.show_page("facilities",use)
	hit(open)
	hit(stop)
	check(not f.auto_info(s,stove).active and _has("fill:"+stove+":bread"),"manual work after stop")
	check(f.start(s,stove,"meal",supply(C.LINES.meal[0]))=="","second recipe")
	s.day.day+=1
	f.next_day(s,"晴天")
	g.show_page("facilities",use)
	hit("facility/claim:"+stove)
	hit(open)
	check(_has("recipe:"+stove+":1"),"recipes after two successful batches")
	hit("facility/recipe:"+stove+":1")
	check(g.panel.arg=="auto:"+stove+":bread:kitchen:1:0","clear draft after escape and reopen")
	_fit("two recipes")
	hit(start)
	check(f.auto_info(s,stove).active and not f.units[stove].batch,"no materials kept waiting")
	hit("facility/bin_walk:"+stove)
	check(g.world.goal=="kitchen","visit built-in cabinet")
	_at(1164)
	g.show_page("facilities",use)
	hit(open)
	s.feet.x=350
	await process_frame
	await process_frame
	check(g.panel.page!="facilities","walking away closes setup")
	g.command(stop)
	check(f.auto_info(s,stove).active,"late commands cannot change production")
	await _full()
	g.queue_free()
	await process_frame
	print("Production UI ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<50))

func _full()->void:
	_reset()
	var s=g.s
	var f=s.facilities
	var mill:=_build_at("mill",1164)
	_at(1164)
	f.units[mill].tier=3
	check(f.start(s,mill,"wraps",supply(C.LINES.wraps[0]))=="","make packaging")
	s.day.day+=1
	f.next_day(s,"晴天")
	g.show_page("facilities","use:"+mill)
	hit("facility/claim:"+mill)
	_fit("five rows")
	check(_has("fill:"+mill+":glass_ship") and _has("auto_open:"+mill),"all recipes accessible")
	await _picture("production-five")
	hit("facility/auto_open:"+mill)
	hit("facility/refuel:"+mill)
	_fit("auto-refuel")
	hit("facility/auto_set:"+mill)
	var packer:=_build_at("packer",855)
	_at(855)
	check(f.start(s,packer,"pack",supply(C.LINES.pack[0]))=="","pack")
	g.show_page("facilities","use:"+packer)
	hit("facility/claim:"+packer)
	hit("facility/auto_open:"+packer)
	check(_shows("木工台") and _shows("接着用"),"names upstream producer")
	_fit("shared cabinet")
	await _picture("production-link")
	s.day.shop="open"
	g.show_page("facilities",g.panel.arg)
	check(_shows("打烊后再调补货") and not _has("auto_set:"+packer),"cannot enable during service")
	await _picture("production-disabled")
