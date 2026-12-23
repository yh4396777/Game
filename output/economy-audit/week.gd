extends "res://tests/first_week.gd"
## 复用原首周流程。禁用主动送样时，也跳过仅为送样安排的第 4 日买灯。
## 柜台自然推进的街坊关系仍然有效。每次挂牌分支只模拟当天，再回原局。
const Prices=preload("res://shop/street_prices.gd")
var samples:=true
var sales:=0
var income:=0
var handovers:=0
var cash_min:=0
var forced:=0

func check(ok:bool,label:String)->void:
	if not samples and label in ["广播室未转入批购","完成委托后应在 D4 或 D5 升级"]: return
	super.check(ok,label)

func sample(s:Session)->void:
	if not samples: return
	var opening:int=s.day.cash
	super.sample(s)
	handovers+=s.day.cash-opening

func street_buy(s:Session,kind:String)->void:
	if samples: super.street_buy(s,kind)

func counter(s:Session,commissions:bool)->void:
	cash_min=mini(cash_min,s.day.cash)
	var branches:=[]
	if samples and Prices.pricing(s):
		var groups:={}
		for item in s.inv.list_at("shelf"):
			if not Prices.can_tag(s,item): continue
			var kind:=Prices.kind_of(s.inv,item)
			if not groups.has(kind): groups[kind]=[]
			groups[kind].append(item.id)
		if groups:
			var kinds:=groups.keys()
			kinds.sort()
			var key:String=kinds[0]
			for k in kinds:
				if groups[k].size()>groups[key].size(): key=k
			var uid:String=groups[key][0]
			for id in groups[key]:
				if Prices.grade(s.inv,s.inv.items[id]): uid=id
			for mode in ["plain","sale","select"]:
				if mode=="select" and not Prices.grade(s.inv,s.inv.items[uid]): continue
				var branch:=Session.new()
				check(branch.restore(JSON.parse_string(JSON.stringify(s.dump()))),"挂牌存档复原")
				if mode!="plain": success(Prices.sign(branch,mode,uid,date))
				branch.prepare_counter()
				var ad:bool=branch.trade.queue.any(func(g): return g.get("advert",false))
				var before:int=branch.day.cash
				super.counter(branch,commissions)
				var records:Array=branch.flow.flags.get("turnover",[])
				var row:Dictionary=records[0] if records and records[0].date==date else {"miss":{},"sold":{}}
				branches.append({"kind":key,"qty":groups[key].size(),"mode":mode,"ad":ad,
					"units":row.sold.get(key,0),"miss":row.miss.get(key,0),"change":branch.day.cash-before,
					"tomorrow":Prices.demand(branch,date+1).get(key,0)})
	var before:int=s.day.cash
	super.counter(s,commissions)
	var change:int=s.day.cash-before
	income+=change
	if change>0: sales+=1
	if branches:
		check(branches[0].change==change,"重读无牌和原局收款一致")
		print("DATA ",JSON.stringify(["sign",s.draw_seed,commissions,date,branches]))
	var rows:Array=s.flow.flags.get("turnover",[])
	if rows and rows[0].date==date and rows[0].miss:
		var news:=Prices.closing_note(s,date)
		if "没找到合适的货" not in news: forced+=1
		print("DATA ",JSON.stringify(["miss",s.draw_seed,commissions,samples,date,rows[0].miss,news]))

func _initialize()->void:
	for send in [true,false]:
		samples=send
		for commissions in [false,true]:
			for seed_id in SEEDS:
				context=str([send,commissions,seed_id])
				sales=0
				income=0
				handovers=0
				cash_min=100
				forced=0
				var summary:=week(seed_id,commissions)
				print("DATA ",JSON.stringify(["week",seed_id,commissions,samples,summary,sales,income,handovers,cash_min,forced]))
	print("Reloads ",reloads," failures ",failures)
	quit(int(failures>0))
