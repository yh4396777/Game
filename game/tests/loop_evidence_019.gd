extends "res://tests/district_depth_019.gd"
## Generate the same day twice, then vary seeds across all shop levels and bins.
const Bins=preload("res://raid/loot_cycles.gd")
const Field=preload("res://raid/field_stock.gd")
const Supply=preload("res://shop/supplies.gd")
const Plans=preload("res://shop/facility_catalog.gd")
const Phone=preload("res://ui/handset.gd")
const Trade=preload("res://shop/trade.gd")

func play()->void:
	_demand()
	_bins()
	_production()
	await _retired()
	print("Loop evidence ",count," checks, ",failed," failed")
	quit(int(failed>0 or count<5000))

func _demand()->void:
	var s=Session.new()
	s.new_game(41)
	s.flow.stage="trading"
	for rank in range(1,8):
		var kinds:={}
		var minimum:=10
		var maximum:=0
		var sellers:=0
		for n in 192:
			s.day.day=33+n%28
			var t=Trade.new()
			t.generate(s.day,n,{"shop_rank":rank})
			minimum=mini(minimum,t.total)
			maximum=maxi(maximum,t.total)
			verify(t.level==rank and t.total==t.queue.size() and t.total<=10,"rank slots")
			for buyer in t.queue:
				if buyer.seller:
					sellers+=1
					continue
				if buyer.story or buyer.has("pickup"): continue
				verify(buyer.get("qty",1)==1 and buyer.budget>0 and buyer.line!="","ordinary demand "+buyer.id)
				kinds[buyer.kind]=true
			var before:Array=t.queue.duplicate(true)
			t.generate(s.day,n+1,{"shop_rank":rank})
			verify(t.queue==before,"morning lock")
		verify(minimum==rank+2 and maximum==rank+3 and sellers>0 and kinds.size()>=8,"rank spread "+str(rank))
		print("Rank ",rank," arrivals ",minimum,"-",maximum,", seller days ",sellers,"/192, categories ",kinds.size())

func _bins()->void:
	var s=Session.new()
	s.new_game(908)
	s.day.day=40
	s.flow.stage="trading"
	# A four-cell drop also needs room for the machine output. Sample enough
	# layouts to exercise the rarer fits as the selection pool grows.
	const SAMPLES:=256
	for room in Field.ROOMS:
		var counts:={}
		var region:String=Field.ROOMS[room]
		var high:=0
		for n in SAMPLES:
			for it in s.inv.list_at(room): s.inv.remove(it.id)
			s.draw_seed=n+10
			Bins._generate(s,room,40)
			var first:Array=s.inv.list_at(room)
			verify(first==s.inv.list_at(room),"reopening changes "+room)
			for item in first:
				counts[item.kind]=counts.get(item.kind,0)+1
				high=maxi(high,item.q)
		var expected:Array=Bins.CHANCE.get(room,[]).duplicate()
		if s.harbor.POOLS.get(region,{}).has(room):
			expected.append_array(s.harbor.POOLS[region][room][2].keys())
		for kind in expected:
			verify(counts.has(kind),"never available "+room+"/"+kind)
		if room=="counterfeit": verify(high>=80,"quality for office")
		print(region,"/",room," x",SAMPLES," ",counts)

func _production()->void:
	var sold:={}
	for source in Phone.SOURCES.values():
		for kind in source: sold[kind]=true
	verify(sold.has_all(Supply.STOCK.keys()),"every article can be ordered")
	for kind in sold: verify(Supply.STOCK.has(kind),"supplier item "+kind)
	var s=Session.new()
	s.new_game(72)
	var sources:=sold.duplicate()
	for plan in Plans.PLANS:
		if plan=="tailor": continue
		for line in Plans.lines_for(plan,3): sources.merge(Plans.recipe(line,3).out)
	for region in s.harbor.POOLS.values():
		for plan in region.values():
			for item in plan[0]: sources[item]=true
			sources.merge(plan[2])
	for item in s.neighbours.STOCK: sources[item]=true
	for row in s.market.NOTICES+s.market.RARE:
		for line in row.slice(4): verify(sources.has(line[0]),"notice "+line[0])
	for partner in s.market.PARTNERS.values():
		for line in partner.cycle: verify(sources.has(line[0]),"partner "+line[0])

func _retired()->void:
	var g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.panel.clear()
	var s=g.s
	s.flow.stage="trading"
	s.day.day=12
	s.flow.rank=3
	s.market.flags.shop_rank=3
	g._sync(true)
	g.show_page("shop_rank")
	g.show_page("management")
	for item in ["industry/queue","industry/staff","skills/bench","review","slots","slot_write/1","slot_read/1","sew","market/expand","hall/garden","hall/mill","hall/brew","load_menu","supper"]:
		var before:Dictionary=s.dump().duplicate(true)
		g.command(item)
		verify(g.panel.page=="shop_rank" and not g.halls.visible and s.dump()==before,"retired command "+item)
	for retired in Game.RETIRED:
		g.show_page(retired)
		verify(g.panel.page=="shop_rank","retired page "+retired)
	g.command("build")
	verify(g.panel.page=="shop_rank" and not g.world.goal,"手机不能隔空打开陈设")
	verify(preload("res://tests/shop_gesture.gd").stand(g,"build"),"陈设工作台")
	g.interact("build")
	verify(g.panel.page=="build","decoration page")
	for b in g.panel._choices:
		verify(not b.get_meta("intent","").get_slice("/",0) in Game.RETIRED,"retired control")
	g.command("shop/shop")
	verify(g.panel.page=="facilities","decor to new facilities")
	g.queue_free()
	await process_frame
