extends "res://tests/trail_access.gd"
## 实际从巷口开原盒，照明、搜寻、读档、取消和巡逻仍是同一夜。
const Search=preload("res://raid/case_search.gd")
const Keys=preload("res://ui/keymap.gd")

func _read(id:String)->float:
	return g.s.inv.field.examined[id]

func _walk(oil:bool,frequency:int)->void:
	start(2)
	var s=g.s
	g._apply_access({"large":oil,"ink":oil,"show_keys":false,"quiet_motion":oil})
	g.world.markers=false
	var kind:="lamp_oil" if oil else "flashlight"
	var item:String=s.inv.add(kind,"bag",68,"临街门")
	check(item!="" and s.light_source(item),"带上自己的灯 "+kind)
	if item=="": return
	if s.lit(): s.switch_light()
	if s.carried_light()!=item: check(s.inv.hold(item)=="","拿起准备测试的原灯")
	cross_edge(1,"laundry")
	var loc:String=s.harbor.trail.current().bin
	approach(loc)
	check(g.panel.page=="pack" and g.panel.arg==loc,"自己走到晾衣巷开箱")
	if g.panel.page!="pack": return
	var p=g.panel.pack
	if not p.search: check(false,"开箱有实物可搜"); return
	p._crate.interrupt()
	g.notice.hide()
	var id:String=p.search.current(s.inv)
	if id=="": check(false,"当前有未辨认原件"); return
	var selected:String=p._selected
	var original:Dictionary=s.inv.items.duplicate(true)
	var before:float=s.run.remaining
	var delta:=1./frequency
	var dark:=_read(id)
	for frame in roundi(frequency*.35): g.step(delta)
	var no_lamp:=_read(id)-dark
	check(no_lamp>0. and not s.lit() and p.search.light_gain(s)==0.,"关灯可慢慢摸索")
	var start:=_read(id)
	if frequency==60: await shot(kind+"-off")
	var backup:=Keys.dump()
	if oil: check(Keys.rebind(KEY_L,KEY_U)=="","灯具可换键")
	key(KEY_U if oil else KEY_L)
	check(s.lit() and s.torch==item and g.panel.page=="pack" and g.panel.pack==p,"照明留在箱前且点亮手里原件")
	if g.panel.page!="pack": return
	check(p._selected==selected and p._crate.lit and _read(id)==start,"照明不动选中项，不跳过搜寻，也不锁定下一件")
	if frequency==60: await shot(kind+"-on")
	for frame in roundi(frequency*.35): g.step(delta)
	var gain:=Search.OIL_GAIN if oil else Search.TORCH_GAIN
	var lit:=_read(id)-start
	check(is_equal_approx(lit,no_lamp*(1.+gain)),"同时间同货格，灯下进度按实物光源增加 "+kind+" "+str(frequency))
	check(is_equal_approx(before-s.run.remaining,roundi(frequency*.35)*2*delta),"开灯不跳时钟")
	check(s.inv.field.concealed(id) and s.inv.items==original,"仍未辨认时不泄露货品")
	var checkpoint:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var copy=Session.new()
	check(copy.restore(checkpoint) and copy.torch==item and is_equal_approx(copy.inv.field.examined[id],_read(id)),"续玩保留真实照明与进度")
	key(KEY_U if oil else KEY_L)
	Keys.restore(backup)
	check(not s.lit() and not p._crate.lit and g.panel.page=="pack","收灯不合箱")
	var resume:=_read(id)
	for frame in roundi(frequency*.35): g.step(delta)
	check(is_equal_approx(_read(id)-resume,no_lamp),"关灯后不再享受灯下速度")
	key(KEY_ESCAPE)
	check(not g.panel.visible and s.inv.items==original,"退回现场仍是原货，不自动拿取")
	# 在同一格上检验按住盖子时不会靠灯跳过实物开法。
	var test:=Search.new()
	check(test.begin(s,loc,p._crate.kind if is_instance_valid(p) and p._crate else "parcel"),"重查同一只盒")
	test.holding_lid=true
	resume=_read(id)
	check(s.switch_light(item)=="" and not test.advance(s,1.,false) and _read(id)==resume,"没开盖不偷搜")
	test.holding_lid=false
	test.advance(s,.1,true)
	var delta_lit:float=_read(id)-resume
	check(is_equal_approx(delta_lit,.1*(1.+gain)/test.duration_for(s.inv,s.inv.items[id])/1.38),"轻手慢搜仍然较慢")
	if frequency==60: print("Search rate ",kind," unlit ",no_lamp," lit ",lit," delta ",delta_lit)

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	for frequency in [20,60,120]:
		for oil in [false,true]: await _walk(oil,frequency)
	g.queue_free()
	await process_frame
	print("Search light ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<100))
