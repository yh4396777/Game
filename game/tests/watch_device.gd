extends SceneTree
const Device=preload("res://world/watch_device.gd")
const Roads=preload("res://raid/avenues.gd")
const Session=preload("res://core/session.gd")
var failed:=0
var checks:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func _initialize() -> void:
	var s=Session.new()
	s.new_game(9243)
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=8
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=8
	check(s.enter("trail")=="","入街")
	var dev:=Device.new()
	dev.bind(s)
	check(not dev.visible and Device.point(s).is_empty(),"铺门无警戒装置")
	for line in Roads.LINKS.size():
		Roads.enter(s,line,true)
		var road:Dictionary=s.harbor.trail.road
		road.index=17
		s.feet.x=570
		Roads._arrive(s)
		var p:=Device.point(s)
		dev.bind(s)
		check(dev.visible and p[1]==s.level and p[2].begins_with(Device.NAMES[line]),"警戒器样式")
		check(dev.illumination(dev.position)>0. and dev.beam_tint()==Device.HUES[line],"警戒灯照到人物")
		check(dev.illumination(dev.position+Vector2(0,-150))==0. and dev.illumination(dev.position+Vector2(92,0))==0.,"扫光不穿楼板和边界")
		var hp:int=s.run.health
		check(dev.use(s)=="","距离限制")
		for i in 90: dev.frame(1./60.,s.feet+Vector2.RIGHT*i*332./60.,true)
		check(dev.alarm==0. and dev.warning==0.,"静步通过")
		dev.bind(leave_block(s))
		road.index=17
		dev.bind(s)
		var warned:=false
		for i in 90:
			dev.frame(1./60.,s.feet+Vector2.RIGHT*i*332./60.,false)
			if dev.warning>0: warned=true
		check(warned and dev.alarm>0. and hp==s.run.health,"先预警再报警且无伤")
		check(s.run.patrols[0].get("sense",{}).get("point")==Device.X,"传到巡逻者")
		s.feet.x=805
		var ringing:=dev.use(s)
		check(ringing.begins_with("右边") and "暂时灭了" in ringing and "秒" not in ringing and dev.disabled==8.,"右侧铃响，文字不预报断电时长")
		check(dev.illumination(Vector2(dev.scan,dev.position.y))==0.,"断电即熄")
		check(dev.use(s)=="" and s.run.patrols[0].sense.point==Device.EAST,"引向另一端")
		dev.frame(.1,s.feet,false)
		dev.bind(s)
		check(dev.disabled>7.8 and dev.disabled<8.,"同段刷新保留时间")
		dev.frame(8.,s.feet,false)
		s.feet.x=833
		check(dev.disabled==0. and dev.illumination(Vector2(dev.scan,dev.position.y))>0.,"断电结束后探照灯恢复")
		ringing=dev.use(s)
		check(ringing.begins_with("左边") and "秒" not in ringing and s.run.patrols[0].sense.point==Device.WEST,"反向引铃")
		dev.bind(leave_block(s))
		check(not dev.visible and dev.use(s)=="","离开后取消")
	dev.free()
	print("Watch devices ",checks," checks, ",failed," failed")
	quit(int(failed>0))

func leave_block(s):
	s.harbor.trail.road.index=18
	return s
