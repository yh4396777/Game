extends "res://tests/trail_access.gd"
## 走动后量视口上的位移，灯位对照老雷真正停下的位置。亮度比较只运行在有原生视口时。
const Life=preload("res://raid/streetscape.gd")
const Cuts=preload("res://raid/service_passages.gd")
const Deck=preload("res://raid/road_decks.gd")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	start(8)
	g.world.markers=false
	g.panel.show_keys=false
	g.s.run.patrols.clear()
	await _quay()
	await _rooms()
	await _windlass()
	await _road()
	g.queue_free()
	await process_frame
	print("Street depth ",checks," checks, ",failed," failed")
	quit(int(failed>0))

func _travel(layers:Array,label:String)->void:
	# 街道按引擎的帧回调更新视差，单步推进角色不会触发子节点的 _process。
	await process_frame
	await process_frame
	var x:float=g.s.feet.x
	var center:=root.get_visible_rect().get_center()
	var drift:=[0.,0.,0.,0.]
	var kept:=0
	for step in 12:
		# 每一小段都取同一条视线穿过各层的位置，避免变焦把画外的原点误当作物体。
		var pins:=PackedVector2Array()
		for surface in layers:
			pins.append(surface.get_global_transform_with_canvas().affine_inverse()*center)
		for frame in 2: g.step(.025,1)
		await process_frame
		await process_frame
		var movement:Array[float]=[]
		for j in layers.size():
			var now:Vector2=layers[j].get_global_transform_with_canvas()*pins[j]
			movement.append(center.x-now.x)
		# 远景循环到下一份同图时，这个局部坐标已在画外，下一帧重新取中心的样点。
		if absf(movement.max())>center.x*.49 or absf(movement.min())>center.x*.49: continue
		kept+=1
		for j in layers.size(): drift[j]+=movement[j]
	settle(18)
	check(g.s.feet.x>x+45. and g.world.follow,label+" 走到右侧")
	check(kept>=10,label+" 可见的连续取样")
	print("movement ",label," ",kept," samples ",drift)
	check(drift[0]>.5 and drift[0]+3.<drift[1] and drift[1]+3.<drift[2] and drift[2]+3.<drift[3],
		label+" 远山、对岸、脚下和前沿的屏幕位移依次增加")

func _quay()->void:
	var s=g.s
	var m=g.world
	var t=m.street.trail_stage
	place("berth",635,Sections.sections.berth.base)
	settle(61)
	await _travel([t._far,t._shore,t._scene,t._close],"码头")
	check(t._shore.visible and t._close.visible and not t.avenue.visible,"当前码头有岸线与近景")
	await shot("berth")
	m.follow=false
	m.lens.track(m,1.,true)
	await shot("berth-wide")
	m.follow=true
	place("shop",s.harbor.trail.RIGHT-81,Sections.sections.shop.base)
	settle(41)
	await shot("street-join")
	cross_edge(1,"laundry")
	settle(42)
	check(s.harbor.trail.at=="laundry","原方向进晾衣巷")
	await shot("street-across")
	cross_edge(-1,"shop")
	check(s.harbor.trail.at=="shop","沿同一雨棚返回")

func _rooms()->void:
	var m=g.world
	var t=m.street.trail_stage
	for id in ["dorm_clinic","dorm_evidence","salon_cellar","mill_press","tower_cellar","villa_hall","villa_store","tower_roof"]:
		var profile:Dictionary=Sections.sections[id]
		check(profile.top>profile.base,id+" 两层实地")
		if profile.top==profile.base: continue
		place(id,profile.stair,profile.base)
		settle(32)
		if id=="dorm_clinic":
			m.follow=false
			m.lens.track(m,1.,true)
			await shot("clinic-wide")
			m.follow=true
		key(KEY_W)
		for step in 250:
			g.step(1./60.)
			if g.s.level==profile.top and not m.stair: break
		settle(27)
		check(g.s.level==profile.top and not m.stair,id+" 走完上梯")
		var feet:Vector2=g.s.feet
		var lit:=false
		for bulb in t.lights:
			if absf(bulb.y-feet.y)>2.: continue
			var gap:=absf(bulb.x-feet.x)
			check(gap>38.,id+" 落脚处的灯不能压住人头")
			if gap<141.: lit=true
		check(lit,id+" 仍有一盏灯落在上层楼板附近")
		await shot(id)
		if id=="tower_roof":
			check(t._shore.visible and t._far.visible,"灯塔玻璃和两侧共用真实海面")
			m.follow=false
			m.lens.track(m,1.,true)
			await shot("tower-window")
			m.follow=true
	place("dorm_roof",805,Sections.sections.dorm_roof.base)
	settle(64)
	await shot("rooftop")

func _at(line:int,index:int,x:int)->void:
	var s=g.s
	var t=s.harbor.trail
	Roads.enter(s,line,true)
	t.road.index=index
	s.level=Deck.street(s)
	s.feet=Vector2(x,765-150*s.level)
	Roads._arrive(s)
	s.run.patrols.clear()
	g._sync(true)
	settle(51)

# 从左侧同一停步点看值班册。只抽门闩，再次进门时还没碰过夹在册子外的油纸。
func _bar_light(at:Vector2)->float:
	if DisplayServer.get_name()=="headless": return 0.
	await process_frame
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	var size:=Vector2(frame.get_size())
	var scale:=minf(size.x/1600.,size.y/900.)
	var sum:=0.
	for dx in range(-13,8):
		var point:Vector2=g.world.stage.to_global(at+Vector2(dx,-70))
		var pixel:=Vector2i((point-Vector2(800,450))*scale+size*.5)
		if not Rect2i(Vector2i.ZERO,frame.get_size()).has_point(pixel): return -1.
		sum+=frame.get_pixelv(pixel).get_luminance()
	return sum/21.

func _windlass()->void:
	var s=g.s
	var t=s.harbor.trail
	var m=g.world
	var obj:Dictionary=t.stories._book.objects.oar
	var feet:=Vector2(obj.x,765-150*obj.level)
	var stop:=int(obj.x)-68
	place("chain",stop,obj.level)
	settle(45)
	check(not t.opened.has("anchor") and not t.stories.read.has("oar"),"起锚机尚未开闩")
	var prior:Dictionary=t.stories.dump().duplicate(true)
	m.bearings.age=m.bearings.DISPLAY
	g.notice.hide()
	await shot("windlass-shut")
	var locked:=await _bar_light(feet)
	approach("trail_pump")
	settle(51)
	check(t.at=="pump" and t.opened.has("anchor"),"从起锚机手动抽闩")
	approach("trail_chain")
	settle(51)
	check(t.at=="chain","沿刚才开的门回来")
	for i in 180:
		if s.feet.x>=stop: break
		g.step(1./60.,1)
	settle(41)
	check(absf(s.feet.x-stop)<6. and s.level==obj.level,"回到值班册左边")
	check(t.stories.dump()==prior,"过门没有代翻册子或领取油纸")
	m.bearings.age=m.bearings.DISPLAY
	g.notice.hide()
	await shot("windlass-open")
	var opened:=await _bar_light(feet)
	if DisplayServer.get_name()!="headless":
		print("windlass locked/open ",locked,"/",opened)
		check(locked>=0. and opened>locked+.06,"抽闩后册页显露，不用先翻册子")
	restore_probe("开闩以后未看值班册")
	approach("story_oar")
	check(g.panel.page=="field_detail" and t.stories.read.has("oar"),"亲手翻开才读值班册")
	key(KEY_ESCAPE)
	settle(26)
	check(t.opened.has("anchor") and g.s.away() and not g.panel.visible,"合上值班册仍在原地")
	restore_probe("翻过值班册")
	for id in ["mill_link","mill_hall"]:
		place(id,733 if id=="mill_link" else 899,Sections.sections[id].top)
		settle(45)
		m.bearings.age=m.bearings.DISPLAY
		g.notice.hide()
		await shot(id+"-hook")

func _luma()->float:
	if DisplayServer.get_name()=="headless": return 0.
	await process_frame
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	var size:=frame.get_size()
	var total:=0.
	for j in range(15,79,2):
		for i in range(5,95,2):
			total+=frame.get_pixel(size.x*i/100,size.y*j/100).get_luminance()
	return total/(32.*45.)

func _road()->void:
	var m=g.world
	var stage=m.street.trail_stage
	var avenue=stage.avenue
	var t=g.s.harbor.trail
	_at(1,Roads.hub(1,Cuts.ROWS[1][0]),581)
	await _travel([avenue._bay,avenue._town,avenue._blocks,avenue._near],"干船台")
	await shot("shipyard")
	check(avenue.visible and not stage._shore.visible and not stage._sea_air.visible,"长街不叠两套岸线")
	var point:=Roads.SPAN+30
	_at(0,point,624)
	var pos:int=m.places[Life.NAME][0]
	_at(0,point,pos-45)
	check(Life.fixture(g.s).get("kind")=="supply" and m.nearby()==Life.NAME,"停在配电闸前")
	check(Life.dark(t,point) and stage.blackout,"停电的街口")
	g.notice.hide()
	await shot("power-out")
	var off:=await _luma()
	key(KEY_E)
	settle(54)
	check(not Life.dark(t,point) and not stage.blackout,"按动配电闸，房屋与实物同步复电")
	g.notice.hide()
	await shot("power-on")
	var on:=await _luma()
	if DisplayServer.get_name()!="headless":
		print("power off/on ",off,"/",on)
		check(on>off+.004,"复电后同一机位有实际可见的变化")
	click(m.stage.to_global(m.pin(Life.NAME)))
	settle(51)
	check(Life.dark(t,point) and stage.blackout,"点同一配电闸恢复停电状态")
	check(not m.markers and not g.panel.show_keys,"未依赖互动标记和按键提示")
