extends "res://tests/trail_access.gd"
## 街坊站位与交谈许可分开。用同一现场连续尝试中断、复访和重复回复。
const Contacts=preload("res://shop/street_contacts.gd")

func contacts() -> void:
	for key_id:String in ["R","T","L"]:
		start(9 if key_id=="T" else 8)
		var s=g.s
		var m=g.world
		var spot:int=Contacts.SPOTS[key_id]
		var id:="street_contact_"+key_id
		place("shop",spot-46,1)
		check(m.nearby()==id and Contacts.near(s,key_id),"当晚的街坊 "+key_id)
		check(not Contacts.near(s,"L" if key_id=="T" else "T"),"相同站位不串人")
		var old:Array=s.day.log.duplicate()
		s.run.encounter.cycle="shot"
		g.interact(id)
		check(not g.panel.visible and not Contacts.accept(s,key_id) and s.day.log==old,"交手中不接受送样地址 "+key_id)
		s.run.encounter.cancel()
		g.panel.clear()
		s.level=2
		check(not Contacts.near(s,key_id),"隔层听不见")
		s.level=1
		key(KEY_E)
		check(g.panel.page=="street_talk" and g.panel.arg==key_id,"走到本人面前才交谈")
		key(KEY_ESCAPE)
		g.command("street_accept")
		check(s.day.log==old and not s.flow.flags.has("street_"+key_id),"中断不记录 "+key_id)
		key(KEY_E)
		press("street_accept")
		check(s.flow.flags.get("street_"+key_id,false) and s.local_trade.progress.is_empty(),"只记送样地址")
		var log_after:Array=s.day.log.duplicate()
		key(KEY_E)
		press("street_accept")
		check(s.day.log==log_after and not g.panel.visible,"复访不再记一次地址")
	start(8)
	var s=g.s
	s.market.introduce(s,"clerk","雨衣")
	place("shop",769,1)
	var before:Array=s.day.log.duplicate()
	key(KEY_E)
	check(not Contacts.line(s,"R").begins_with(Contacts.FIRST.R),"留下过地址的邮差不重复自我介绍")
	press("street_accept")
	check(s.day.log==before,"已留过的收货地址不再登记")

func witnesses() -> void:
	start(8)
	var s=g.s
	var t=s.harbor.trail
	s.trade.memories.dockworker={"last":"sold","kind":"meal","visits":1,"date":1}
	s.trade.memories.engineer={"last":"booked","order_result":"kept","visits":1,"date":2}
	s.harbor.searched.merge({"relay_call":true,"relay_lit":true})
	s.market.orders["city-club-7"]={}
	for wing in t.Cases.WITNESS:
		var room:String=wing+"_watch"
		place(room,658 if wing in ["tower","mill"] else 820,Sections.base(room))
		var p:Dictionary=t.People.resident(s)
		check(p.get("done",false) and g.world.nearby()=="wing_person",wing+" 证人在场")
		var log_before:Array=s.day.log.duplicate()
		for cycle in ["hit","chop","shot","reply","echo","carry"]:
			s.run.encounter.cycle=cycle
			g.interact("wing_person")
			check(not g.panel.visible and s.day.log==log_before and not t.sources.has(wing),wing+" 动作中不插话 "+cycle)
			g.panel.clear()
		s.run.encounter.cancel()
		s.run.shaken=.15
		check(t.People.talk(s)=="",wing+" 受击中不记口供")
		s.run.shaken=0.
		s.run.slip=.15
		check(t.People.talk(s)=="",wing+" 闪避中不记口供")
		s.run.slip=0.
		s.level+=1
		check(t.People.talk(s)=="",wing+" 隔层不记口供")
		s.level-=1
		check(t.People.talk(s)!="" and t.sources.get(wing)==t.Cases.SPOKEN,wing+" 本人主动交谈可作证")
		var seen:Array=s.day.log.duplicate()
		check(t.People.talk(s)!="" and s.day.log==seen,wing+" 复访不重复记口供")

func market() -> void:
	start(8)
	var s=g.s
	s.harbor._arrive(s,"subway")
	s.level=0
	s.feet=Vector2(760,765)
	g._sync(true)
	var counter=s.records.counter
	var uid:String=s.inv.add("cup","bag",60,"搪瓷杯")
	var price:int=counter._pay(s,s.inv.items[uid])
	s.day.cash=1000
	var cash:int=s.day.cash
	check(counter.near(s),"在夜市 B1 和旧货商交易")
	s.run.encounter.cycle="reply"
	counter.deal(s,uid,price)
	check(not counter.near(s) and s.day.cash==cash and s.inv.items.has(uid),"交手时旧报价不结算")
	s.run.encounter.cancel()
	counter.deal(s,uid,price)
	counter.deal(s,uid,price)
	check(s.day.cash==cash+price and not s.inv.items.has(uid),"恢复后原物只卖一次")
	s.feet.x=s.harbor.city.SITES.subway.event[0]
	s.harbor.city.inspect(s)
	check(s.harbor.city.preview!="","当面问价")
	s.run.elapsed_trip+=.5
	cash=s.day.cash
	s.run.encounter.cycle="echo"
	s.harbor.city.inspect(s)
	check(s.day.cash==cash and s.harbor.city.preview=="","交手打断现场报价")
	s.run.encounter.cancel()
	s.run.grace=0.
	s.run.patrols=[{"gone":false,"floor":s.level,"x":s.feet.x+120.,"state":"alert"}]
	check(s.run.danger(s) and not s.harbor.trail.People.can_talk(s),"同层遇险不能插话")
	s.run.patrols[0].floor+=1
	check(s.harbor.trail.People.can_talk(s),"别层的动静不打断本层现场")
	s.run.patrols.clear()

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	contacts()
	witnesses()
	market()
	g.queue_free()
	await create_timer(.2).timeout
	print("Street people ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<70))
