extends RefCounted
## 候车处和晾衣巷的返程站用同一式站棚。站名取实际线路，等车和上车仍由各自的脚点受理。
const Stops=preload("res://raid/avenues.gd")
const Marks=preload("res://world/waymarks.gd")
const T=preload("res://ui/theme.gd")
const CANOPY=preload("res://art/west_lane/street_shelter.png")
# 以站牌下的站立点定位。图的下沿留有透明边，门槛落在座脚。
const PIVOT:=Vector2(679,1008)
const UNIT:=.176
const LAMP:=Vector2(865,300)
const AMBER:=Color("ffcc89")
# 货运、机修和公司留下的英文短牌。旧街的本地站名和街坊喊的地名沿用中文。
const FREIGHT:={
	"印花作坊":"DYE MILL","邮袋棚":"MAIL","麦芽库":"MALT","盐仓":"SALT","海关旧址":"CUSTOMS","领航所":"PILOTS",
	"清点棚":"TALLY","干船台":"DRY DOCK","灰窑":"KILN","车床厂":"LATHE","旧道班":"DEPOT","西调车场":"YARD W",
	"铸模厂":"MOULDS","坯料库":"BILLETS","信号所":"SIGNAL","试车线":"TEST","路轨厂":"RAIL","七号煤场":"COAL 7",
	"南机务段":"LOCO S","机修棚":"REPAIR","废线北口":"NORTH",
	"旧裁缝铺":"TAILOR","洗印房":"PRINTS","宾馆西门":"HOTEL W","钟楼下":"CLOCK",
	"停机坪":"HELIPAD","风廊":"WIND","机房北门":"PLANT N","天线群":"AERIAL","观海台":"LOOKOUT"
}

static func _at(foot:Vector2,point:Vector2)->Vector2:
	return foot+(point-PIVOT)*UNIT

static func draw(stage,foot:Vector2,station:String)->void:
	var c:Node2D=stage._scene
	var light=stage.light_at(foot)
	var at:=_at(foot,LAMP)
	# 两只立柱和磨亮的长凳分别压在水泥上，站名留在棚檐里面。
	for x in [185,1379]:
		light.shade(c,_at(foot,Vector2(x,1008)),28,151,"metal")
	for x in [493,1315]:
		light.shade(c,_at(foot,Vector2(x,1008)),11,37,"metal")
	stage._street._glow(c,foot+Vector2(41,-1),190,13,Color("060c12c4"))
	# 晾衣巷已有上层连廊。站柱和站名吊在旧梁下，不能再把弧顶盖到梯脚。
	var start:=Vector2(0,0 if stage.avenue.visible else 148)
	var uv:=Rect2(start,CANOPY.get_size()-start)
	c.draw_texture_rect_region(CANOPY,Rect2(_at(foot,start),uv.size*UNIT),uv,light.tint(Color("d6d8d9"),"metal"))
	c.draw_set_transform(_at(foot,Vector2(491,302)),0,Vector2(.5,.5))
	if FREIGHT.has(station):
		c.draw_string(T.display(),Vector2(-79,9),FREIGHT[station],HORIZONTAL_ALIGNMENT_CENTER,158,25,Color("e1dfc8"))
	else:
		c.draw_string(T.FONT,Vector2(-79,10),station,HORIZONTAL_ALIGNMENT_CENTER,158,27,Color("f6deae"))
	c.draw_set_transform(Vector2.ZERO)
	stage._street._glow(c,at,94,70,Color(AMBER,.47))
	stage._street._glow(c,_at(foot,Vector2(850,796)),137,26,Color(AMBER,.20))

static func weather(stage)->void:
	var t=stage._s.harbor.trail
	var foot:=Vector2(Stops.STOP_X,stage._floor)
	if stage.avenue.visible:
		if t.road.index%Stops.SPAN!=Stops.PLATFORM: return
	elif stage._row.id=="laundry" and not t.platform.is_empty():
		foot.x=Stops.BOARD
	else:
		return
	var c:Node2D=stage._spill
	var air=stage._street._air
	var time:float=0. if T.reduced else stage._age
	# 透过两柱能看见一条海雾。它慢于地面水纹，沿风向横过开口。
	if stage.avenue.visible:
		for i in 2:
			var f:=fposmod(time*(.034+.08*absf(air.wind))+i*.55,1.)
			var center:=_at(foot,Vector2(lerpf(404.,1180.,f if air.wind>=0 else 1.-f),471.+i*76.))
			var depth:=.105+.16*float(air.humidity)
			stage._street._glow(c,center,90.+i*33.,21.,Color("b0c5d0",depth*sin(PI*f)))
	# 右侧残票被风抬起一个角。只转纸张，座面和支架不动。
	var lip:=_at(foot,Vector2(1249,792))
	var flick:=smoothstep(.40,.97,sin(time*2.2+.6*sin(time*5.)))
	var lift:=flick*minf(1.,absf(air.wind)*2.8)
	if lift>.01:
		c.draw_set_transform(lip,lift*.25)
		c.draw_texture_rect_region(CANOPY,Rect2(-8,-2,8,4.6),Rect2(1204,786,45,26),Color("d8c7a2"))
		c.draw_set_transform(Vector2.ZERO)
	Marks.runoff(c,_at(foot,Vector2(1496,175)),foot.y+3,air,time+.8)
	Marks.runoff(c,_at(foot,Vector2(55,175)),foot.y+1,air,time+2.3)
	var film:float=air.wetness
	if film<.01: return
	var floor_light:=_at(foot,Vector2(LAMP.x,1008))
	for j in 16:
		var drift:=sin(3.17*j+time*.98)
		var where:=floor_light+Vector2(drift*(2.+.48*j),3.+2.8*j)
		var width:=13.+8.*cos(8.7*j+time*.78)
		stage._street._glow(c,where,width+16.,4.6,Color(AMBER,.47*film*(1.-j/16.)))
