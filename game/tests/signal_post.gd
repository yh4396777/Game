extends "res://tests/trail_access.gd"
## 同一地点先查过旧物，再接到同层押货人。既查打断也查人离开后的复看。
const Post=preload("res://raid/signal_post.gd")
const Bottom=preload("res://raid/false_bottom.gd")
const ACTIONS:={"crane":["punch","roof_wire","spindle","receipt"],"tunnel":["ticket","pipe","points","disc"],"roofbar":[]}

func investigate(id:String)->void:
	var stories=g.s.harbor.trail.stories
	var row:Dictionary=stories._book.objects[id]
	place(row.segment,row.x,row.level)
	check(stories.interact(g.s,"story_"+id)!="" and stories.read.has(id),"走过 "+id)

func _save_on_call(actor:Dictionary,step:String)->void:
	var data:Dictionary=JSON.parse_string(JSON.stringify(g.s.dump()))
	var resumed=Session.new()
	check(resumed.restore(data) and resumed.run.patrols.size()>0,"接铃时续走 "+step)
	if resumed.run.patrols.is_empty(): return
	var other:Dictionary=resumed.run.patrols.front()
	check(is_equal_approx(other.x,actor.x) and is_equal_approx(other.delay,actor.delay)
		and other.sense.task==actor.sense.task and is_equal_approx(other.sense.time,actor.sense.time)
		and is_equal_approx(other.sense.point,actor.sense.point) and other.state==actor.state,"原地继续 "+step)
	if step!="响铃": return
	for change in [{"task":"bad"},{"time":-1},{"time":0},{"time":7},{"point":"house"},{"point":420},{"point":487 if actor.sense.point!=487 else 548}]:
		var broken:=data.duplicate(true)
		broken.run.patrols[0].sense.merge(change,true)
		check(not Session.new().restore(broken),"拒绝错铃 "+str(change))
	var stale:=data.duplicate(true)
	stale.harbor.patrols["trail:laundry"]=data.run.patrols
	check(not Session.new().restore(stale),"不能把原处的接铃人抄到别处")

func exercise(name_id:String,mouse:bool)->void:
	start(7)
	var s=g.s
	var t=s.harbor.trail
	for seed_id in range(21,120):
		if Bottom.posted(seed_id,7,name_id):
			s.draw_seed=seed_id
			break
	g.world.markers=false
	g.panel.show_keys=false
	var source:Dictionary=Post.CALLS[name_id]
	var key_name:String=source.key
	var id:=key_name.trim_prefix("story_")
	var device:Dictionary=t.stories._book.objects[id]
	var box:Dictionary=t.SEGMENTS[name_id]
	for step_id in ACTIONS[name_id]: investigate(step_id)
	place(name_id,device.x,device.level)
	if not s.run.patrols:
		check(false,name_id+" 没有押货人")
		return
	var guard:Dictionary=s.run.patrols.front()
	check(guard.floor==Sections.sections[name_id].box and not guard.peaceful,"货和押货人在同一层")
	check(not Post.ready(s,key_name) and not Post.ring(s,key_name),"没经手过就不能引人")
	for n in 25:
		if g.world._fade<=0.: break
		g.step(1./60.)
	g.notice.hide()
	key(KEY_E)
	check(g.panel.page=="field_detail" and t.stories.read.has(id),"先拿起旧物看 "+name_id)
	if g.panel.visible: key(KEY_ESCAPE)
	check(Post.ready(s,key_name) and not g.panel.visible,"放下后可以借声")
	var before:Dictionary=t.stories.dump().duplicate(true)
	var seal:String=Bottom.state(s,box.bin)
	var stock:Array=s.inv.list_at(box.bin).duplicate(true)
	var left:float=s.run.remaining
	if mouse:
		click(g.world.stage.to_global(Vector2(device.x,765-150*device.level-59)))
	else: key(KEY_E)
	for j in 25:
		if guard.get("sense",{}).get("task")=="answer": break
		g.step(.01)
	var sense:Dictionary=guard.get("sense",{})
	check(not g.panel.visible and sense.get("task")=="answer" and sense.get("point")==float(source.x),name_id+" 应声，留在街上")
	if g.panel.visible: key(KEY_ESCAPE)
	if sense.get("task")!="answer": return
	check(g.audio._last.has(source.cue) and g.world.street.receiver.visible and g.world.street.receiver._animated,"现场声光")
	g.step(.072)
	_save_on_call(guard,"响铃")
	var delay:float=guard.delay
	key(KEY_E)
	check(is_equal_approx(delay,guard.delay),"重复按不延长停步")
	check(t.stories.dump()==before and s.run.remaining<left,"不重记故事，照常耗气")
	check(Bottom.state(s,box.bin)==seal and s.inv.list_at(box.bin)==stock,"原件、铅封不改")
	g.notice.hide()
	await shot("heard-"+name_id)
	settle(10)
	var first:float=guard.x
	check(guard.state=="walk" and guard.sense.task=="answer","查看响处")
	_save_on_call(guard,"循声 "+name_id)
	var clock:float=guard.sense.time
	key(KEY_E)
	check(guard.sense.time==clock and guard.sense.task=="answer","重复按不重置搜查")
	settle(100)
	check(absf(guard.x-source.x)<absf(first-source.x),"往接收端过去")
	await shot("moved-"+name_id)
	# 站台话筒与喇叭在同层。留在话筒前的人会暴露，先退到灯外等他查线。
	if guard.floor==s.level:
		for i in 52:
			if s.feet.x<=310.: break
			g.step(1./60.,-1)
	for n in 360:
		if guard.sense.task=="scan": break
		g.step(1./60.)
	check(guard.sense.task=="scan" and guard.delay>s.run.RECOVER and absf(guard.x-source.x)<2.,name_id+" 抵达响处检查")
	_save_on_call(guard,"停步 "+name_id)
	if guard.floor==s.level:
		for i in 48:
			if s.feet.x>=device.x: break
			g.step(1./60.,1)
		check(absf(s.feet.x-device.x)<7.,"回到话筒旁")
	delay=guard.delay
	key(KEY_E)
	check(guard.sense.task=="scan" and is_equal_approx(delay,guard.delay),"已经到跟前不能拖住他")
	var target:={ "task":"challenge","point":guard.x,"time":.4 }
	guard.sense=target.duplicate()
	guard.state="alert"
	guard.delay=.57
	key(KEY_E)
	check(guard.sense==target and is_equal_approx(guard.delay,.57),"已被发现时不会中断对方的起手")
	guard.gone=true
	check(not Post.ready(s,key_name),"人走了")
	key(KEY_E)
	check(g.panel.page=="field_detail","人走后还能复看原物")
	key(KEY_ESCAPE)
	guard.gone=false
	s.feet.x=device.x+90
	check(not Post.ring(s,key_name),"不能隔空敲响")
	s.feet.x=device.x
	s.level+=1
	check(not Post.ring(s,key_name),"另一层不能按")
	s.level-=1
	place("laundry",650,1)
	check(not g.world.street.receiver.visible and not Post.ring(s,key_name),"离开地段失效")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	for area in ACTIONS:
		await exercise(area,false)
		await exercise(area,true)
	print("Post · ",checks," checks, ",failed," failed")
	g.queue_free()
	await process_frame
	quit(int(failed>0))
