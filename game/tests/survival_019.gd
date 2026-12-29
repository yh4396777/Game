extends SceneTree
## T23–T29、T35–T36、T42、T46、T48、T59–T60。每次运行分配单独的测试目录。
const Main=preload("res://main.gd")
const Session=preload("res://core/session.gd")
const Body=preload("res://core/body.gd")
const Store=preload("res://core/save_store.gd")
const Goods=preload("res://pack/consumables.gd")
const Stock=preload("res://shop/supplies.gd")
var failed:=0
var count:=0

func _initialize()->void:
	run.call_deferred()

func check(value:bool,label:String)->void:
	count+=1
	if value: return
	failed+=1
	push_error(label)

func run()->void:
	boundaries()
	tutorial()
	treatment()
	equipment()
	await terminal()
	print("Survival 019 · %d checks, %d failed"%[count,failed])
	quit(int(failed>0))

func boundaries()->void:
	for mode in ["hunger","thirst","both"]:
		var b=Body.new()
		check(b.status()=="" and b.pace()==1.0,"no initial warning")
		for day in range(1,5):
			b.consume(100 if mode=="thirst" else 0,1500 if mode=="hunger" else 0)
			var before:Dictionary=b.dump()
			var preview:Dictionary=b.forecast()
			check(before==b.dump() and b.forecast()==preview,"cancel does not commit")
			if day==4:
				check(preview.causes.size()==(2 if mode=="both" else 1) and not b.sleep(day),"fourth night")
				continue
			check(b.sleep(day) and not b.sleep(day),"one sleep per date")
			var expected:=1.0
			if day>=2 and mode!="hunger": expected=0.8
			if day==3: expected=0.6 if mode=="both" else 0.8
			check(b.pace()==expected and b.status()!="","pace "+mode+str(day))
		b.consume(0,1500)
		check(b.pace()==(1.0 if mode=="thirst" else 0.8),"immediate hydration")
		b.consume(100,0)
		check(b.status()=="" and b.pace()==1.0 and b.sleep(4),"save yourself")
	var bread=Body.new()
	for day in range(1,7):
		bread.consume(35,1500)
		check(bread.sleep(day) and bread.hunger==65*day,"bread "+str(day))
		if day==5:
			var clone=Body.new()
			check(clone.restore(bread.dump(),6) and clone.hunger==325 and clone.pace()==0.8,"fifth night")
			clone.consume(100,0)
			check(clone.hunger==275 and not clone.hungry() and clone.pace()==1.0,"sixth day meal")
	bread.consume(35,1500)
	check(not bread.sleep(7),"day seven")
	var sick=Body.new()
	sick.stamina=20
	sick.consume(0,100,2)
	sick.consume(0,1500,1)
	check(sick.illness==2 and sick.water==1500,"drinking enough does not cure")
	check(sick.sleep(1) and sick.stamina==20 and sick.illness==1,"severe")
	check(sick.sleep(2) and sick.stamina==60 and sick.illness==0,"mild")
	check(sick.sleep(3) and sick.stamina==100,"recovered")

func tutorial()->void:
	var s=Session.new()
	s.new_game(24)
	s.flow.do_step(s,"mobile")
	s.flow.flags.read_tip=true
	s.flow.do_step(s,"bag")
	check(s.enter()=="" and s.flow.stage=="walk","leave for tutorial")
	s.flow.do_step(s,"well")
	s.flow.do_step(s,"stall")
	for item in s.inv.list_at("opening_box"):
		if item.kind=="cup": continue
		check(s.inv.move(item.id,"bag")=="","kit "+item.kind)
		var current:Dictionary=s.inv.items[item.id].duplicate(true)
		if item.kind=="beef": check(Goods.eat(s.inv,s.body,current)=="","eat first can")
		if item.kind=="water": check(Goods.drink(s.inv,s.body,current)=="","drink first bottle")
	check(s.finish(true)=="" and s.flow.stage=="setup","only construction materials needed")
	for key in ["prints","till","shelf","sign"]: s.flow.do_step(s,key)
	check(s.flow.stage=="setup","empty shelf must be inspected")
	s.flow.flags.view_shelf=true
	s.flow.do_step(s,"sign")
	check(s.flow.stage=="ready" and s.close_day()=="","open after empty display")
	check(s.day.day==2 and s.body.hunger==40 and s.body.thirst==950 and s.day.cash==100,"count first night")
	check(s.close_day()!="" and s.enter()!="","day two gates")

func trading():
	var s=Session.new()
	s.new_game(119)
	s.flow.stage="trading"
	s.flow.rank=3
	s.inv.opening_kit=false
	s.day.day=4
	s.day.cash=3000
	s.inv.upgrade_bag()
	s.inv.upgrade_bag()
	s.day.shop="closed"
	s.day.hour=18
	s.flow.acknowledged=4
	s.level=1
	s.feet=Vector2(1176,615)
	return s

func install(s,key:String)->String:
	var f=s.facilities
	check(f.buy(s,key)=="","plan "+key)
	var need:Dictionary=f.PLANS[key][3]
	var ids:=[]
	for kind in need:
		for n in need[kind]: ids.append(s.inv.add(kind,"bag",50,"材料"))
	check(f.place(s,key,ids,1164,1,1,false)=="","place "+key)
	return "unit_1"

func treatment()->void:
	var s=trading()
	var id:=install(s,"purifier")
	var f=s.facilities
	var a:String=s.inv.add("raw","bag",60,"原水")
	var b:String=s.inv.add("raw","bag",60,"原水")
	var c:String=s.inv.add("energy","bag",60,"能源")
	s.inv.items[a].ml=200
	var snapshot:Dictionary=s.inv.dump()
	check(f.start(s,id,"distill",[a,b,c])!="" and s.inv.dump()==snapshot,"short batch")
	s.inv.items[a].ml=500
	check(f.start(s,id,"distill",[a,b,c])=="" and f.start(s,id,"distill",[a,b,c])!="","one start")
	check(not s.inv.items.has(a) and f.claim(s,id)!="","tray cannot sell")
	check(s.close_day()=="","advance production")
	var clone=Session.new()
	check(clone.restore(JSON.parse_string(JSON.stringify(s.dump()))),"restore tray")
	clone.feet=Vector2(1176,615)
	clone.level=1
	check(clone.facilities.claim(clone,id)=="" and clone.facilities.claim(clone,id)!="","claim once")
	check(clone.inv.items.has_all([a,b]) and clone.inv.items[a].kind=="distilled" and clone.inv.items[a].proof==0,"original vessels")

func equipment()->void:
	var s=trading()
	var id:=install(s,"chiller")
	var meat:String=s.inv.add("meat",id,60,"鲜肉")
	var f=s.facilities
	var voucher:String=s.inv.add("energy","bag",60,"券")
	check(f.charge(s,id,voucher)=="" and f.charge(s,id,voucher)!="" and s.power.energy==5,"one redemption")
	Goods.overnight(s.inv,1)
	for date in [2,3]: Goods.overnight(s.inv,date,f.cooling(s))
	check(s.power.energy==3 and s.inv.items[meat].age==1400,"five sixths")
	Goods.overnight(s.inv,3)
	check(s.inv.items[meat].age==1400,"no double aging")
	Goods.overnight(s.inv,4,f.cooling(s))
	check(s.inv.fresh_factor(s.inv.items[meat])==0,"spoiled fourth night")
	var fish:String=s.inv.add("fish",id,60,"鲜鱼")
	s.power.energy=0
	Goods.overnight(s.inv,5,f.cooling(s))
	check(s.inv.fresh_factor(s.inv.items[fish])==0,"power cut")
	s=trading()
	var cash:int=s.day.cash
	check(Stock.checkout(s,["fish","tester"],0)=="" and s.day.cash==cash-Stock.STOCK.fish-Stock.STOCK.tester-Stock.FREIGHT,"freight once")
	check(Stock.checkout(s,["fish","tester"],0)!="" and s.flow.deliveries.size()==2,"duplicate blocked")
	s.day.day=7
	s.feet.x=preload("res://shop/supplies.gd").DELIVERY_X
	check(Stock.collect(s,1)=="" and Stock.collect(s,1)!="" and s.flow.deliveries.size()==1,"partial delivery")
	check(s.inv.fresh_factor(s.inv.list_at("bag")[0])==0,"unclaimed perishables age")

func terminal()->void:
	var folder:="user://test_019_%d"%Time.get_ticks_usec()
	DirAccess.make_dir_absolute(folder)
	var slot:=folder.trim_prefix("user://")+"/slot"
	var g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=1
	s.inv.opening_kit=false
	s.day.day=4
	s.day.raid="fresh"
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=4
	s.level=2
	s.feet=Vector2(284,465)
	s.body.hunger=300
	s.body.thirst=4500
	s.body.illness=2
	g._sync(true)
	g.show_page("sleep")
	check(root.gui_get_focus_owner()!=null and root.gui_get_focus_owner().get_meta("intent","")=="back","return focused")
	g.command("back")
	check(s.day.day==4 and s.day.raid=="fresh" and s.ending.is_empty(),"cancel")
	var store=Store.new(slot)
	check(store.save(s.dump()),"last complete checkpoint")
	var alive:Dictionary=store.load_latest()
	var second=Store.new(slot)
	second.load_latest()
	var restored=Session.new()
	check(restored.restore(alive),"recover living state")
	restored.body.consume(100,1500)
	check(restored.close_day()=="" and restored.day.day==5 and restored.ending.is_empty(),"recheck after eating")
	g.show_page("sleep")
	g.command("settle/safe")
	check(s.ending.is_empty(),"old safe action never kills")
	g.command("settle/final")
	check(g.panel.page=="end" and s.ending.get("causes",[]).size()==2 and s.day.day==4 and s.body.illness==2,"one ending, no morning")
	check(store.seal(s.ending) and store.seal(s.ending) and not store.save(alive),"seal once")
	check(not second.save(alive),"stale writer cannot revive ended run")
	check(DirAccess.rename_absolute(store.prefix+".ending",store.prefix+".ending.pending")==OK,"interrupt rename")
	var fresh=Store.new(slot)
	check(fresh.load_latest().is_empty() and fresh.terminal.get("day")==4,"pending death beats old save")
	g.command("title")
	check(g.opening.visible and not g._has_resume,"no resume")
	g.command("new")
	check(g.film.visible and not g.s.ending.is_empty(),"片头未结束，终局依然有效")
	g.step(g.film.DURATION+.1)
	check(g.s.run_id!=s.run_id and g.s.body.status()=="" and fresh.save(g.s.dump()),"restart")
	check(Store.new(slot).load_latest().get("run_id")==g.s.run_id,"restart survives reload")
	g.queue_free()
	await process_frame
	var dir:=DirAccess.open(folder)
	for path in dir.get_files(): dir.remove(path)
	DirAccess.remove_absolute(folder)
