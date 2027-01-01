extends "res://tests/trail_access.gd"
## 从世界中可见的手柄、夹页、拨盘近旁点进特写，再用键盘重访。主线录音与签收另见 field_turn。
const Detail=preload("res://ui/field_detail.gd")
const Book=preload("res://core/content.gd")
const OBJECTS:={
	"lightbox":Vector2(1,-37),"negative":Vector2(-7,-65),"desk":Vector2(0,-80),
	"ice":Vector2(-17,-57),"pipe":Vector2(8,-64),"carriage":Vector2(-3,-81),
	"ticket":Vector2(7,-60),"lost":Vector2(0,-62),"shift_bell":Vector2(-9,-62),
	"disc":Vector2(-2,-54),"tap":Vector2(12,-51),"punch":Vector2(-4,-33),
	"apron_lamp":Vector2(0,-50),"supper_bell":Vector2(0,-45),
	"wage_ticket":Vector2(-5,-76),"meal_basket":Vector2(3,-19),
	"cat":Vector2(0,-62),"coat":Vector2(6,-63),"float":Vector2(-8,-25)}
const MARKS:={
	"ticket":"车票","desk":"内线","negative":"底片","lightbox":"灯箱",
	"ice":"电话","pipe":"传声筒","lost":"失物簿","carriage":"话筒"}
const STEPS:=["desk","lightbox","mast","splice","shutter","lantern"]
var rows:Dictionary=Book.table("trail_stories").objects

func _position(id:String,distance:=62)->Vector2:
	var row:Dictionary=rows[id]
	place(row.segment,row.x-distance,Sections.base(row.segment))
	settle(17)
	g.notice.hide()
	return Vector2(row.x,765.-150.*g.s.level)+OBJECTS.get(id,Vector2(0,-59))

func _open(id:String,pointer:bool)->Detail:
	var point:=_position(id,35 if pointer else 0)
	if pointer: click(g.world.stage.to_global(point))
	else: key(KEY_E)
	for n in 92:
		if g.panel.visible: break
		g.step(1./60.)
	var ok:bool=g.panel.page=="field_detail" and g.panel.arg=="story_"+id
	check(ok,"打开 "+id+" 实际 "+str([g.panel.page,g.panel.arg]))
	if not ok:
		key(KEY_ESCAPE)
		return null
	var page=g.panel.get_child(0) as Detail
	check(page!=null,"可近看的物件 "+id)
	if page: page._process(.64)
	return page

func _uncovered(id:String,foot:Vector2)->void:
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	var stage=g.world.street.trail_stage
	var visible:=root.get_texture().get_image()
	var props:Dictionary=stage._props
	stage._props=props.duplicate()
	stage._props.erase("story_"+id)
	stage._scene.queue_redraw()
	stage._transit.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var hidden:=root.get_texture().get_image()
	stage._props=props
	stage._scene.queue_redraw()
	stage._transit.queue_redraw()
	# 只在玩家真能触碰到的范围里量。即使文字标记能选中，也不能整件埋进楼梯或货堆。
	var size:=Vector2(visible.get_size())
	var scale:=minf(size.x/1600.,size.y/900.)
	var changed:=0
	for x in range(-35,35,2):
		for y in range(-97,-3,2):
			var p:=Vector2i((g.world.stage.to_global(foot+Vector2(x,y))-Vector2(800,450))*scale+size*.5)
			if not Rect2i(Vector2i.ZERO,visible.get_size()).has_point(p): continue
			if absf(visible.get_pixelv(p).get_luminance()-hidden.get_pixelv(p).get_luminance())>.04: changed+=1
	check(changed>=122,id+" 实物未被前面的设备遮住 "+str(changed))
	if id=="supper_bell": print("Supper bell visible samples ",changed)

func _first()->void:
	start(8)
	g.world.markers=false
	g.panel.show_keys=false
	var n:=0
	for id:String in rows:
		if id in ["bucket_tag","pump_copy","jetty_scale","carbon_leaf"]: continue
		var point:=_position(id)
		var found:String=g.world.at_pointer(point)
		check(found=="story_"+id,"触碰 "+id+"，实际 "+found)
		if id in MARKS and found=="story_"+id:
			var label:String=g.world.bearings.name_for(g.world,found)
			check(MARKS[id] in label,id+" 近处能说清所见物件")
		await shot("street-"+id)
		await _uncovered(id,point-OBJECTS.get(id,Vector2(0,-59)))
		n+=1
	check(n==44,"四十四件街面物证")

func _inspect()->void:
	start(8)
	var s=g.s
	var stories=s.harbor.trail.stories
	g.world.markers=false
	g._apply_access({"large":false,"ink":false,"quiet_motion":false,"show_keys":false})
	var order:=["lightbox","negative","desk","pipe","ice","carriage","ticket","lost"]
	for id in rows:
		if id not in order and id not in ["bucket_tag","pump_copy","jetty_scale","carbon_leaf"]: order.append(id)
	for id:String in order:
		var page:=_open(id,true)
		if page==null: continue
		check(page._supper!=null or page._fitting!=null or page._leaf!=null or page._piece==id or id=="coat",
				"打开的是原物 "+id)
		if id=="lightbox": check(not page._seen and not stories.read.has(id),"未接过门房电话，先只见盖板")
		if id=="negative": check(not page._seen,"衣夹上的相片还没翻过")
		if page._supper and page._supper.pending:
			check(g.panel._choices.is_empty() and page._grasp(page._point(page._supper.handle(0.))),"交票只抓绳结或扳杆 "+id)
		else: check(g.panel._choices.is_empty(),"只检视时不占操作栏 "+id)
		if page._page().lines.size()>0:
			key(KEY_TAB)
			check(page._gloss.visible,id+" 首行可读")
			var leave:=InputEventMouseMotion.new()
			leave.position=Vector2(1477,128)
			root.push_input(leave,true)
			check(not page._gloss.visible,id+" 离开原文")
		await shot("detail-"+id)
		var prior:Dictionary=stories.dump().duplicate(true)
		if id in ["desk","ice","pipe","carriage"]:
			var center:=Detail.STAGE.get_center()
			_left_edge(center,true)
			var motion:=InputEventMouseMotion.new()
			motion.button_mask=MOUSE_BUTTON_MASK_LEFT
			motion.position=center+Vector2(107,-23)
			motion.relative=Vector2(107,-23)
			root.push_input(motion,true)
			check(page._drag and page._angles.x>.2,id+" 斜看")
			root.focus_exited.emit()
			_left_edge(motion.position,false)
			root.focus_entered.emit()
			check(not page._drag and page._angles==Vector2.ZERO,id+" 失焦复位")
			click(center,MOUSE_BUTTON_WHEEL_UP)
			check(page._near,id+" 凑近")
			await shot("near-"+id)
			click(center,MOUSE_BUTTON_RIGHT)
		else: key(KEY_ESCAPE)
		check(not g.panel.visible and stories.dump()==prior,id+" 收起没有再记一次")
		await process_frame

func _return()->void:
	start(8)
	var stories=g.s.harbor.trail.stories
	g.world.markers=false
	g._apply_access({"large":true,"ink":true,"quiet_motion":true,"show_keys":false})
	for id:String in STEPS+["coat","negative","ticket","lost","pier_tape","apron_lamp","meal_basket","supper_bell","wage_ticket"]:
		var page:=_open(id,false)
		if page==null: continue
		check(page.phase==1. and not page.is_processing(),id+" 减少动态")
		if id in ["supper_bell","wage_ticket"]:
			check(g.panel._choices.is_empty() and page._supper.pending and not page.accepts_choice("story_"+id),"仍要亲自交票 "+id)
			check(not stories.read.has("supper_bell") and not stories.read.has("wage_ticket"),"不能代替玩家拉闸")
		else: check(stories.read.has(id),"按次序看到 "+id)
		await shot("large-"+id)
		key(KEY_ESCAPE)
		_position(id)
		await shot("after-"+id)
		if id in ["ticket","lost","lightbox","negative"]:
			var prior:Dictionary=stories.dump().duplicate(true)
			page=_open(id,false)
			if page:
				if id in ["ticket","lost"]: check(not stories.props(g.s)["story_"+id].paper,id+" 夹页已收")
				else: check(page._seen,id+" 已揭开")
				key(KEY_E)
				check(prior==stories.dump(),id+" 没有第二份")
		await process_frame
	check(not stories.read.has("supper_bell") and not stories.read.has("wage_ticket"),"两边只看都可走")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await _first()
	await _inspect()
	await _return()
	g.queue_free()
	await process_frame
	print("Street evidence ",checks," checks, ",failed," failed")
	quit(int(failed>0))
