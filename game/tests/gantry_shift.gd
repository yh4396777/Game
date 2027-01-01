extends "res://tests/trail_access.gd"
## 柜台有一笔实收，夜里才有一次试车。路线上只省略走到天车道的时间。
const StreetPrices=preload("res://shop/street_prices.gd")
const Shift=preload("res://raid/gantry_shift.gd")
const Search=preload("res://raid/case_search.gd")
const Walk=preload("res://shop/walk_ins.gd")
const Motor=preload("res://world/gantry_motor.gd")

func shop()->void:
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=3
	s.flow.acknowledged=15
	s.flow.flags={"bag":true,"mobile":true,"read_tip":true,"sale_days":13,"last_sale":15,"till":true,"shelf":true}
	s.day.day=16
	s.day.hour=8
	s.day.cash=800
	s.inv.opening_kit=false
	s.market.flags.shop_rank=3
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	s.trade.queue=[]
	s.trade.vendor=false
	s.trade.buyers=0
	s.trade.total=0
	check(s.facilities._grant(s,{"kit":2},64,"分拣台",{"basis":14},"螺丝","shelf")=="","两只店里出的修理包")
	Walk.prepare(s)
	check(s.trade.queue.size()==1 and s.trade.queue[0].get("shift_limit")==2,"主柜来了一名代买人")
	check(s.trade.open(s.day,s.market.orders)=="","翻牌")
	s.market.opened(s)
	check(s.trade.start_service()=="","接待")
	s.trade.greet(s)
	if not s.trade.queue: return
	check("修理包" in s.trade.queue[0].line and "天车道" in s.trade.queue[0].more,"成交前问到夜班来由")
	var ids:Array=s.inv.list_at("shelf").filter(func(i):return i.kind=="kit").map(func(i):return i.id)
	if ids.size()!=2: check(false,"两件在架"); return
	var stamps:={}
	for id in ids: stamps[id]=s.trade.snapshot(s.inv,id)
	var one:=Session.new()
	check(one.restore(JSON.parse_string(JSON.stringify(s.dump()))),"成交前重进")
	check(one.trade.sell_group(one,[ids[0]])=="" and not Shift.received(one),"卖一包仍能收零售钱，不凭空试车")
	check("天车道" not in StreetPrices.closing_note(one,one.day.day),"一包的小票不报试车")
	var before:int=s.day.cash
	var quote:Dictionary=s.trade.selection(s.inv,ids,stamps,s)
	check(quote.error=="" and not Shift.received(s),"只问价没有试车")
	s.inv.items[ids[1]].marked=true
	check(s.trade.sell_group(s,ids,stamps)!="" and s.day.cash==before and not Shift.received(s),"预留打断交付")
	s.inv.items[ids[1]].erase("marked")
	check(s.trade.sell_group(s,ids)=="" and Shift.received(s),"真收款后有试车")
	check(s.day.cash==before+quote.price and s.trade.sell_group(s,ids)!="","不重复结算")
	s.flow.close(s)
	check("今晚天车道试车" in StreetPrices.closing_note(s,s.day.day),"收齐两包才在小票尾写明晚上在哪试车")
	check("试车" not in StreetPrices.closing_note(s,s.day.day+1),"隔日不再印昨天的消息")
	check(s.flow.ack(s) and not s.day.receipts and Shift.received(s),"收起打烊单后仍开工")
	var copy:=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))) and Shift.received(copy),"收据归账后同版重开")
	for bad in [-1,1,2.5,4,10,"2",true,null]:
		var save:Dictionary=s.dump()
		save.flow.counter_book.crew_kits=bad
		check(not Session.new().restore(save),"拒绝来历不明的班单 "+str(bad))
	var lost:Dictionary=s.dump()
	lost.flow.counter_book.erase("crew_kits")
	check(not Session.new().restore(lost),"不能凭凑单价猜检修班是否到过")
	s.level=1
	s.feet=Vector2(305,615)
	g._sync(true)
	check(s.enter("trail")=="" and not Shift.present(s),"出门西巷仍安静")
	g._sync(true)
	settle(3)

func heard(s,box:String,at:float,quiet:bool,distance:=224.)->Dictionary:
	s.run.elapsed_trip=at
	var search:=Search.new()
	check(search.begin(s,box,"locker"),"原箱翻找")
	var id:=search.current(s.inv)
	if id=="": check(false,"柜里有原件"); return {"noticed":false,"progress":0.}
	var a:={"gone":false,"state":"walk","floor":s.level,"x":s.feet.x+distance}
	var old:Array=s.run.patrols
	s.run.patrols=[a]
	var before:float=s.inv.field.examined[id]
	search.advance(s,.3,quiet)
	var progress:float=s.inv.field.examined[id]-before
	s.inv.field.examined[id]=before
	s.run.patrols=old
	return {"noticed":a.state=="rest","progress":progress}

func site()->void:
	var s=g.s
	var t=s.harbor.trail
	var row:Dictionary=t.SEGMENTS.crane
	place("crane",row.box-54,Sections.sections.crane.box)
	check(Shift.present(s),"当晚天车道")
	var box:String=row.bin
	check(Shift.at_case(s,"trail_box_laundry")==0.,"只照到眼前这一只柜子")
	var ids:Array=s.inv.list_at(box).map(func(it):return it.id)
	var cold:=heard(s,box,5.5,false)
	var loud:=heard(s,box,2.,false)
	var still:=heard(s,box,5.5,true)
	var near:=heard(s,box,2.,false,88.)
	check(cold.noticed and not loud.noticed and not still.noticed and near.noticed,"224 步距有掩护，近处 88 步距仍听得见")
	check(is_equal_approx(loud.progress,cold.progress*(1.+Shift.LIGHT_GAIN)) and is_equal_approx(still.progress,cold.progress/1.38),"亮处更快，静步慢搜仍有代价")
	check(ids==s.inv.list_at(box).map(func(it):return it.id),"没替玩家拿货也没换货")
	var torch:String=s.inv.add("flashlight","bag",78,"天车边")
	check(torch!="" and s.switch_light(torch)=="","对着正在试车的柜子开灯")
	var together:=heard(s,box,2.,false)
	check(is_equal_approx(together.progress,loud.progress),"试车和手电共用一个照明上限")
	check(s.switch_light()=="" and not s.lit(),"收手关灯")
	s.inv.remove(torch)
	restore_probe("电机转动时")
	var copy:=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))) and is_equal_approx(Shift.phase(copy),Shift.phase(s)) and Shift.present(copy),"续玩不重置响声")
	for wait_frame in 60:
		if g.world._fade<=0.: break
		g.step(.016)
		await process_frame
	for phase in [5.1,1.1,2.2,3.23]:
		s.run.elapsed_trip=phase
		g.step(.01)
		g.notice.hide()
		await shot("beam-"+str(roundi(phase*10.)))
	check(g.world.street.test_lamp.visible,"试车灯随地点启用")
	if DisplayServer.get_name()!="headless":
		check(g.audio.gantry.playing and g.audio.gantry.bus==&"HarborHoist","电机声独立走环境音")
		g.audio.suspend(true)
		check(g.audio.gantry.stream_paused,"切后台电机暂停")
		g.audio.suspend(false)
	# 从真实脚点开柜。拿取和撤离另有输入。
	s.run.elapsed_trip=1.1
	approach(box)
	check(g.panel.page=="pack" and g.panel.arg==box,"原柜门打开")
	if g.panel.page=="pack":
		var air:float=s.run.remaining
		for opening_frame in 68:
			g.step(1./60.)
			if g.panel.pack._crate.phase>=1.: break
			g.panel.pack._process(1./60.)
		settle(8)
		check(g.panel.pack._crate.phase>=1.,"柜门已经让开")
		await shot("beam-inside")
		check(s.run.remaining<air and s.run.elapsed_trip>1.2,"开着包仍耗气，电机也在转")
		key(KEY_ESCAPE)
		check(ids==s.inv.list_at(box).map(func(it):return it.id),"取消后原格仍有货")
	place("laundry",615,Sections.base("laundry"))
	check(not Shift.present(s) and not g.world.street.test_lamp.visible and not g.audio.gantry.playing,"离开工区没有残光或漏音")
	s.finish(true)
	s.body.consume(100,1500)
	check(s.close_day()=="" and s.day.day==17 and not Shift.received(s),"次日得有新的一笔实收")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	shop()
	g.world.markers=false
	g.panel.show_keys=false
	if g.s.away(): await site()
	var wave:=Motor.make_motor(g.audio)
	var samples:=wave.data
	var peak:=0
	var squares:=0.
	for i in wave.mix_rate:
		var v:=samples.decode_s16(i*2)
		peak=maxi(peak,absi(v))
		squares+=float(v)*v
	check(peak>5000 and peak<32000 and sqrt(squares/wave.mix_rate)>2000,"电机采样有动态、无削波")
	print("Gantry · ",checks," checks, ",failed," failed")
	g.queue_free()
	await process_frame
	quit(int(failed>0))
