extends "res://tests/trail_access.gd"
## 从长街到晾衣巷。先走一趟，再分别取九处门楣的无标记近景。
const Shelter=preload("res://world/street_shelter.gd")
const Signs=preload("res://world/passage_signs.gd")
const SITES:={"laundry":"apartment","fish":"ferry","silo":"depot","forge":"factory","gantry":"scrapyard",
	"tunnel":"subway","lobby":"office","roofbar":"club","relay":"fringe"}
# 实图里分别量过圆牌、站名和右半张凳，不能用被测的热区中心代替。
const ROUND:=Vector2(-105,-120)
const NAME:=Vector2(-34,-124)
const SEAT:=Vector2(91,-31)

func _type()->void:
	var names:={}
	for row in Roads.STOPS:
		for station in row.split(" "):
			names[station]=true
			var painted:bool=Shelter.FREIGHT.has(station)
			var font:Font=T.display() if painted else T.FONT
			var word:String=Shelter.FREIGHT.get(station,station)
			var wide:=font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,25 if painted else 27).x
			check(wide<=158.,station+" 站名没有截字 "+word+" / "+str(wide))
			for letter in word:
				check(font.has_char(letter.unicode_at(0)),station+" 牌上没有缺字 "+letter)
	for id in Shelter.FREIGHT: check(names.has(id),"营业线路中确有此站 "+id)
	check(names.size()==80,"五条线路的站名")
	check(Signs.PLAQUES.size()==SITES.size(),"有固定店招的九处，与露天渡口分开")

func _sample(image:Image,world:Vector2)->float:
	var scale:=minf(image.get_width()/1600.,image.get_height()/900.)
	var xy:Vector2=(g.world.stage.to_global(world)-Vector2(800,450))*scale+Vector2(image.get_size())*.5
	if not Rect2(Vector2(3,3),Vector2(image.get_size())-Vector2(6,6)).has_point(xy):
		check(false,"灯或湿痕在画面外 "+str(world))
		return 0.
	var value:=0.
	for x in range(-2,3):
		for y in range(-2,3): value+=image.get_pixel(roundi(xy.x)+x,roundi(xy.y)+y).get_luminance()
	return value/25.

func _weather(foot:Vector2)->void:
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	var stage=g.world.street.trail_stage
	var air=g.world.weather
	var wet:float=air.wetness
	var rain:float=air.intensity
	var wind:float=air.wind
	var humidity:float=air.humidity
	var time:float=stage._age
	air.wetness=0.
	air.intensity=0.
	stage._spill.queue_redraw()
	await shot("03-still")
	var dry:=root.get_texture().get_image()
	air.wetness=1.
	air.intensity=.82
	air.wind=.41
	air.humidity=.83
	stage._spill.queue_redraw()
	await shot("04-wet")
	var film:=root.get_texture().get_image()
	stage._age=time+2.8
	stage._spill.queue_redraw()
	await shot("05-breeze")
	var later:=root.get_texture().get_image()
	air.wetness=wet
	air.intensity=rain
	air.wind=wind
	air.humidity=humidity
	stage._age=time
	stage._spill.queue_redraw()
	var lamp:=_sample(dry,foot+Vector2(33,-126))
	var shade:=_sample(dry,foot+Vector2(85,-126))
	check(lamp>shade+.12,"候车灯亮在灯罩内")
	var change:=0.
	var ripple:=0.
	for n in 9:
		var point:=foot+Vector2(33,5+n*3)
		change+=_sample(film,point)-_sample(dry,point)
		ripple+=absf(_sample(film,point)-_sample(later,point))
	var drift:=0.
	# 两股海雾分高度通过，风向和当时的位置都不能预设。
	for y in [-98,-94,-90,-85,-81,-77]:
		for n in 16:
			var at:=foot+Vector2(10+5*n,y)
			drift+=absf(_sample(later,at)-_sample(film,at))
	print("Shelter lamp ",lamp," wet ",change," ripple ",ripple," drift ",drift)
	check(change>.045 and ripple>.008,"站棚水膜退去和波光随时间改变")
	check(drift>.025,"两柱之间的海雾有移动")

func _hits(foot:Vector2,id:String)->void:
	for at:Vector2 in [ROUND,NAME,SEAT]:
		var found:String=g.world.at_pointer(foot+at)
		check(found==id,id+" 能点到 "+str(at)+" 实际 "+found)
	check("印花作坊" in g.world.bearings.name_for(g.world,id),"站边仍能认出中文地名 "+id)

func _ride()->void:
	start(8)
	var s=g.s
	var t=s.harbor.trail
	g._apply_access({"large":false,"ink":false,"quiet_motion":false,"show_keys":false})
	g.world.markers=false
	g.notice.hide()
	check(not g.world.places.has("road_board"),"没坐过车不在门前添一站")
	t.arrive("laundry")
	t.arrive("pump")
	Roads.enter(s,0,true)
	g._sync(true)
	for i in 500:
		g.step(1./60.,1)
		if t.road.index==Roads.PLATFORM: break
	if t.road.index!=Roads.PLATFORM:
		check(false,"走到长街站台")
		return
	settle(35)
	await shot("01-approach")
	for i in 470:
		if absf(s.feet.x-Roads.STOP_X)<36.: break
		g.step(1./60.,1)
	settle(60)
	var foot:=Vector2(827,765-150*s.level)
	_hits(foot,"road_stop")
	await shot("02-stop")
	g.world.markers=true
	settle(12)
	await shot("near-stop")
	g.world.markers=false
	await _weather(foot)
	click(g.world.stage.to_global(foot+ROUND))
	settle(45)
	check(s.away() and t.platform.is_empty() and button("back")!=null,"点圆牌只等车")
	await shot("06-ask")
	key(KEY_ESCAPE)
	g.command("board_home")
	check(s.away() and t.platform.is_empty(),"临时改主意不结束夜探")
	key(KEY_E)
	press("board_home")
	check(not s.away() and t.platform=={"line":0,"index":Roads.PLATFORM},"亲自上车才记回程站")
	if s.away(): return
	s.day.day+=1
	s.flow.acknowledged=s.day.day
	s.day.raid="fresh"
	s.day.hour=18
	check(s.enter("trail")=="","第二晚出发")
	g._sync(true)
	cross_edge(1,"laundry")
	settle(49)
	foot=Vector2(340,615)
	_hits(foot,"road_board")
	check(g.world.bearings.name_for(g.world,"road_board")=="搭车去印花作坊","晾衣巷只报车的去向")
	check(g.world.at_pointer(Vector2(544,576))=="path_site","乘车处不抢邻近公寓门")
	await shot("07-laundry")
	g.world.markers=true
	settle(12)
	await shot("near-board")
	g.world.markers=false
	click(g.world.stage.to_global(foot+SEAT))
	for i in 160:
		g.step(1./60.)
		if t.road: break
	settle(51)
	check(t.road==t.platform and s.feet.x==827 and s.away(),"点凳搭车回到同一站")
	await shot("08-return")
	key(KEY_E)
	key(KEY_ENTER)
	check(s.away() and not g.panel.visible and t.road==t.platform,"默认保留这一晚")

func _fronts()->void:
	start(8)
	g.notice.hide()
	g.world.markers=false
	g.panel.show_keys=false
	var s=g.s
	for zone in SITES:
		var id:String=SITES[zone]
		var row:Dictionary=s.harbor.trail.SEGMENTS[zone]
		place(zone,row.door-47,Sections.base(zone))
		settle(51)
		var m=g.world
		check(m.places.has("path_site") and row.site==id,"地点未改 "+id)
		check(s.harbor.ROUTES[id].name in m.bearings.name_for(m,"path_site"),"门口中文名称 "+id)
		check(m.at_pointer(Vector2(row.door,765-150*s.level-42))=="path_site","能点门把手 "+id)
		await shot("sign-"+id)
		if id in ["ferry","office","fringe"]:
			m.markers=true
			settle(25)
			check(m.nearby()=="path_site","靠近仍能认门 "+id)
			await shot("near-"+id)
			m.markers=false
	for block:String in ["photo","booth","plaza","lobby","signboard"]:
		var x:=514+posmod(block.hash(),637)
		place(block,664 if block=="plaza" else x-93,Sections.base(block))
		settle(58)
		await shot("awning-"+block)
	for line in Roads.LINKS.size():
		var slot:int=[1,6,9,0,5][line]
		var t=s.harbor.trail
		t.platform={"line":line,"index":Roads.SPAN*slot+Roads.PLATFORM}
		Roads.enter(s,line,true,true)
		g._sync(true)
		settle(48)
		check(Roads.name_of(t.road) in g.world.bearings.name_for(g.world,"road_stop"),"沿各线下车认站 "+str(line))
		await shot("line-"+str(line))

func run()->void:
	_type()
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await _ride()
	await _fronts()
	g.queue_free()
	await process_frame
	print("Street shelter ",checks," checks, ",failed," failed")
	quit(int(failed>0))
