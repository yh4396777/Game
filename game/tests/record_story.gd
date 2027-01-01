extends SceneTree
const Session=preload("res://core/session.gd")
const Beat=preload("res://raid/record_beats.gd")
var failed:=0
var s=Session.new()

func _initialize() -> void:
	call_deferred("_run")

func _check(ok:bool,label:String) -> void:
	if not ok:
		failed+=1
		push_error(label)

func _visit(area:="depot") -> void:
	s.day.raid="fresh"
	s.day.hour=18
	s.day.shop="closed"
	s.harbor.shortcuts[area]=true
	_check(s.enter(area)=="","enter "+area)
	s.level=2
	s.feet=Vector2(699 if area=="ferry" else 602,465)

func _upstairs(game)->void:
	game.level=2
	game.feet=Vector2(820,465)
	_check(game.records.at_desk(game),"二楼唱机工坊")

func _show_and_give(uid:String) -> void:
	var gift=Session.new()
	_check(gift.restore(JSON.parse_string(JSON.stringify(s.dump()))),"gift branch snapshot")
	_check(gift.inv.items[uid].loc=="bag","bring the original in person")
	var stub:=Holder.new()
	root.add_child(stub)
	stub.s=gift
	var desk=preload("res://ui/record_desk.gd").new()
	stub.add_child(desk)
	desk.setup(stub)
	desk.open()
	var original:Dictionary=gift.inv.items[uid].duplicate(true)
	_check("show_record" in desk.allowed and not "claim:gift" in desk.allowed,"no transfer from the greeting")
	desk._act("show_record")
	_check("claim:gift" in desk.allowed and gift.inv.items[uid]==original and gift.records.route=="","showing preserves custody")
	var esc:=InputEventKey.new()
	esc.keycode=KEY_ESCAPE
	esc.pressed=true
	root.push_input(esc,true)
	desk._act("claim:gift")
	_check(desk.visible and gift.inv.items[uid]==original and gift.records.route=="","cancel blocks stale confirmation")
	desk._act("show_record")
	desk._act("claim:gift")
	desk._act("claim:gift")
	_check(not gift.inv.items.has(uid) and gift.records.route=="gift" and gift.records.deposit.id==uid and gift.records.custody=="announcer","confirmed transfer once")
	var after=Session.new()
	_check(after.restore(JSON.parse_string(JSON.stringify(gift.dump()))) and after.records.deposit.id==uid and after.inv.add("disc_seat","bag",65,"试样")=="","gift persists and cannot be reissued")
	desk.close()
	stub.free()

func _proof_is_not_permission()->void:
	var prior=s
	var state:Dictionary=JSON.parse_string(JSON.stringify(prior.dump()))
	for method in ["witness","voices"]:
		s=Session.new()
		_check(s.restore(state),"借出或卖出后可重进 "+method)
		preload("res://tests/trading_fixture.gd").prepare(s)
		s.flow.acknowledged=s.day.day
		_visit()
		var r=s.records
		s.market.flags.sent=true
		s.harbor.driver_found=true
		for goods in s.run.encounter.freight(s): s.inv.remove(goods.id)
		if method=="voices": r.flags.lost=true
		var disposition:String=r.custody
		r.claim(s,method)
		_check(r.route==method and r.custody==disposition and not r.flags.has("license"),disposition+" 证词不转让播放权 "+method)
		var forged:Dictionary=r.dump()
		forged.flags.license=true
		_check(not preload("res://raid/record_story.gd").new().restore(forged),"拒绝凭空多出的重播许可")
		r.trip+=1
		r.service(s,"bar")
		_check(not r.flags.has("asked") and r.hosted=="" and not r.bar_at_scales(),"无授权无法从其他入口重播")
	s=prior

func _missed_listening()->void:
	var prior=s
	var saved:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	for circumstances in ["before","invited","supper"]:
		s=Session.new()
		_check(s.restore(saved),"丢片前的同版进度 "+circumstances)
		preload("res://tests/trading_fixture.gd").prepare(s)
		s.flow.acknowledged=s.day.day
		_visit()
		var r=s.records
		if circumstances!="before":
			r.claim(s,"invite")
			_check(r.route=="invite" and r.flags.has("invited"),"原件在手时能约听")
		if circumstances=="supper":
			s.market.flags.canteen=true
			for i in 2: s.inv.add("meal","bag",81,"本店")
			s.finish(true)
			_visit()
			r.service(s,"rack")
			_check(r.hosted=="rack" and r.flags.has("request"),"试听前已经给食堂交饭")
		var uid:String=r.serial
		var move_error:String=s.inv.move(uid,"manifest")
		_check(move_error=="","亲自把原片放回磅房 "+move_error)
		s.finish(true)
		preload("res://raid/loot_cycles.gd")._clear(s,"manifest",s.day.day+3)
		_check(r.custody=="lost" and r.heard.has("seatB") and not r.can_invite() and not r.flags.has("invited"),"失去原件后留下实际听音，收起未办的邀约 "+circumstances)
		_check(not s.inv.items.has(uid) and not "约好一起听完" in r.journal_note(s),"不补原片或催赴约")
		var renewed=preload("res://raid/record_story.gd").new()
		_check(renewed.restore(JSON.parse_string(JSON.stringify(r.dump())),s),"原片遗失后可续玩 "+circumstances)
		if circumstances=="supper":
			_check(renewed.hosted=="rack" and renewed.flags.has("request") and renewed.route=="invite","已交付的两份饭仍然算数")
		else:
			_visit()
			r.claim(s,"invite")
			_check(not r.route and r.can_claim(s) and not r.flags.has("invited"),"已无原片，仍可当面对证或作证")
	s=prior

func _run() -> void:
	var b:=Beat.new()
	var combinations:={}
	for a:String in Beat.TITLE:
		for d:String in Beat.TITLE:
			if a==d: continue
			var scenes:=[preload("res://tests/record_replay.gd").replay([a,d],true,0),preload("res://tests/record_replay.gd").replay([a,d],true,1)]
			combinations[str(scenes)]=true
	_check(combinations.size()==6,"six distinct ordered mixes")
	_check(preload("res://tests/record_replay.gd").replay(["boat","night"],true,0).size()==3,"third action ends encounter")
	b.begin(["night","seat"],false)
	b.apply("reply")
	_check(b.apply("interrupt").protected and b.wounds==1,"finish once while hurt")
	b.apply("reply")
	_check(not b.apply("interrupt").protected and b.wounds==2,"no repeated protection")
	b.begin(["seat","boat"],true)
	_check(b.apply("carry").fast and not b.apply("carry").fast,"one express handover")
	b.begin(["seat","boat"],false)
	_check(b.points==0,"no opening bonus when full")
	s.start(47)
	var r=s.records
	_visit("ferry")
	r.wipe(s)
	var boat:String=r.found.get("boat","")
	r.arrive(s)
	_check(boat!="" and r.found.boat==boat,"one ferry copy")
	s.finish(true)
	_visit()
	r.wipe(s)
	var id:String=r.serial
	_check(id!="","red stamp")
	r.take(s,id)
	_check(not r.owns(s,"seat"),"new loot is provisional")
	s.finish(false)
	_check(s.inv.items[id].loc=="manifest" and not r.owns(s,"seat"),"lost trip")
	_visit()
	r.take(s,id)
	s.finish(true)
	_check(r.owns(s,"seat"),"safe extraction")
	s.day.cash=1220
	_check(r.counter.quotes(s).is_empty() and not r.at_desk(s),"回到一楼不能隔空问价")
	r.transfer(s,"sell")
	r.listen(s,"seat","B","engineer")
	_check(r.custody=="shop" and not r.flags.has("heard") and s.day.cash==1220,"没见客人不能托听或卖片")
	_visit("subway")
	s.level=0
	s.feet=Vector2(760,765)
	for k:String in ["turntable","disc_night","disc_boat"]:
		var key:="stock-%d-record-%s"%[s.day.day,k]
		var row:Array=r.counter.quotes(s).filter(func(it):return it.id==key)
		_check(row.size()==1 and row.front().amount==-r.PRICE[k],"旧货商手里的 "+k)
		if row.size()!=1: continue
		var before:int=s.day.cash
		for twice in 2: r.counter.deal(s,key,-r.PRICE[k],0,row[0])
		_check(s.day.cash==before-r.PRICE[k] and r.counter.sold_today.has(key),"每件只收一次 "+k)
	s.finish(false)
	_check(r.machine(s) and r.owns(s,"night") and r.owns(s,"boat"),"已付的旧物撤回后仍在")
	_upstairs(s)
	r.transfer(s,"sell")
	r.listen(s,"seat","B","engineer")
	_check(r.in_hand(s) and not r.flags.has("heard"),"没拉铃，空房里不能卖片、代听")
	_check(r.ring(s) and not r.ring(s),"一张修理签只请一次人")
	r.confirm(s,["seat","night"],s.carried("flashlight").id)
	_check(r.pair(s)==["seat","night"],"install")
	r.transfer(s,"sell")
	var cash:int=s.day.cash
	r.transfer(s,"sell")
	_check(s.day.cash==cash and not s.inv.items.has(id) and r.pair(s)==[],"once and fallback")
	var copy=Session.new()
	_check(copy.records.restore(JSON.parse_string(JSON.stringify(r.dump()))),"story restore alone")
	_check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))),"save roundtrip during consignment")
	var missing_bell:Dictionary=s.dump().duplicate(true)
	missing_bell.records.flags.erase("bell")
	_check(not Session.new().restore(missing_bell),"不替尚未接触酒吧的存档补发原版")
	for tag in ["order","order_tags","marked","personal","lock"]:
		var broken:Dictionary=s.dump().duplicate(true)
		broken.records.deposit[tag]=true
		_check(not Session.new().restore(broken),"酒吧收存的原件不能继承旧标记 "+tag)
	var missing_slot:Dictionary=s.dump().duplicate(true)
	missing_slot.records.deposit.loc="shelf"
	_check(not Session.new().restore(missing_slot),"不能隔空把店内货架写成酒吧的原件")
	for key in ["stock-1-record-disc_seat","stock-1-record-","stock-2-record-turntable","stock-01-record-flashlight","stock-1-record-extra","stock-1-09","stock-1-9","stock-1-0-0","stock-1-"]:
		var forged:Dictionary=s.dump().duplicate(true)
		forged.records.counter.sold_today[key]=true
		_check(not Session.new().restore(forged),"拒读虚假现货编号 "+key)
	for stamp in [4,8,12,16]:
		var market=Session.new()
		market.start(491+stamp)
		market.day.day=stamp
		preload("res://tests/trading_fixture.gd").prepare(market)
		var goods:Array=market.records.counter._daily_goods(market,RandomNumberGenerator.new())
		var lamp:int=goods.find("flashlight")
		var lot:Dictionary=market.dump().duplicate(true)
		lot.records.counter.visited=true
		for slot in [lamp,goods.size()]:
			lot.records.counter.sold_today={"stock-%d-%d"%[stamp,slot]:true}
			_check(lamp>=0 and not Session.new().restore(lot),"拒读手电的重复格号及空位")
		lot.records.counter.sold_today={"stock-%d-record-flashlight"%stamp:true,"stock-%d-0"%stamp:true}
		_check(Session.new().restore(lot),"当日手电与真实装备各自记账")
	# 夜市抽签依赖完整种子。原生整型允许超过双精度范围，浮点边界两侧必须区别对待。
	var seeds=Session.new()
	seeds.start(9007199254740997)
	var seeded:Dictionary=seeds.dump()
	var restored=Session.new()
	_check(restored.restore(seeded) and restored.draw_seed==9007199254740997,"精确保留长整型种子")
	for n in [9007199254740992.0,-9007199254740992.0,INF,NAN,1.25,"22",true,null]:
		var unsafe:Dictionary=seeded.duplicate(true)
		unsafe.world.seed=n
		_check(not Session.new().restore(unsafe),"拒绝不能准确重现摊位的种子 "+str(n))
	for n in [9007199254740991.0,-9007199254740991.0]:
		var boundary:Dictionary=seeded.duplicate(true)
		boundary.world.seed=n
		var valid=Session.new()
		_check(valid.restore(boundary) and valid.draw_seed==int(n),"允许安全边界的整数浮点表示 "+str(n))
	var quote:String=r.listen(s,"seat","B","bar")
	_check("司机那份呢" in quote and "小满" not in quote and "老梁" not in quote,"第一次从酒吧听到的只有录音，不替父女见面")
	_proof_is_not_permission()
	r.transfer(s,"borrow")
	_check(s.inv.items.has(id) and r.owns(s,"seat"),"same serial loan")
	_proof_is_not_permission()
	s.harbor.driver_found=true
	s.market.flags.sent=true
	quote=r.listen(s,"seat","B")
	_check("老梁" in quote and "小满" not in quote,"捎过平安信也不会让小满出现在个人试听里")
	s.harbor.driver_found=false
	s.market.flags.erase("sent")
	r.transfer(s,"return")
	r.transfer(s,"redeem")
	_check(s.inv.items.has(id) and r.custody=="shop" and s.day.cash==cash-260,"same serial buyback")
	_missed_listening()
	_visit()
	_show_and_give(id)
	var branch=Session.new()
	_check(branch.restore(JSON.parse_string(JSON.stringify(s.dump()))),"claim branch snapshot")
	_check("小满" not in branch.records.announce(branch),"未带过口信时不引导找小满作证")
	_check(branch.run.patrols[2].get("named",false),"announcer summoned")
	branch.run.patrols[2].gone=true
	_check(branch.records.pass_by(branch)!="" and branch.records.flags.has("hearing"),"second phase has no new marks")
	branch.records.claim(branch,"invite")
	branch.finish(true)
	_upstairs(branch)
	var joined=Session.new()
	_check(joined.restore(JSON.parse_string(JSON.stringify(branch.dump()))),"试听前可重进")
	joined.market.flags.reunion=true
	_check("老梁按住唱针" in joined.records.invite(joined),"团聚后父女一起听")
	_check("空位" in branch.records.invite(branch) and not branch.market.flags.get("reunion",false),"尚未团聚，老梁不在店里")
	_check(branch.records.flags.has("joined") and not branch.records.flags.has("license"),"private listening rights")
	r.claim(s,"receipt")
	_check(r.route=="receipt" and r.flags.has("license"),"signed receipt")
	s.finish(true)
	s.market.flags.canteen=true
	for i in 2: s.inv.add("meal","bag",80,"本店制作")
	_visit()
	_check("轮渡食堂的小满" in r.service(s,"rack"),"首次取餐说明来人身份")
	r.service(s,"bar")
	_check(r.flags.has("rack") and not r.flags.has("replay"),"single venue")
	s.feet.x=702
	_check(r.pass_by(s)!="" and r.pass_by(s)=="","one private line")
	s.finish(true)
	_check("110 G" in r.journal_note(s) and r.contract<0,"口头询问不自动签团购")
	r.contract_step(s)
	_check(r.contract<0,"餐食必须当面约")
	_upstairs(s)
	r.contract_step(s)
	_check(r.contract>s.day.day and r.Relative.when(r.contract,s.day.day) in r.journal_note(s),"签订后记下相对交期")
	if DisplayServer.get_name()!="headless":
		var out_dir:=OS.get_environment("FOG_TRAIL_SHOTS")
		if out_dir=="": out_dir=ProjectSettings.globalize_path("res://../build/outlook-check").simplify_path()
		DirAccess.make_dir_recursive_absolute(out_dir)
		var desk=preload("res://ui/record_desk.gd").new()
		root.add_child(desk)
		var stub:=Holder.new()
		root.add_child(stub)
		stub.s=s
		desk.setup(stub)
		desk.open()
		for action in ["track:seat","lid","cover","disc","disc","grid","grid","grid","weight","play"]:
			_check(action in desk.allowed,"available "+action)
			desk._act(action)
			for frame in 6: await process_frame
		for frame in 30: await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(out_dir.path_join("desk.png"))==OK,"留下唱机实机画面")
		desk._act("mix")
		for frame in 5: await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(out_dir.path_join("mix.png"))==OK,"留下配片实机画面")
		desk.close()
	print("record story failures = ",failed)
	quit(int(failed>0))

class Holder:
	extends Control
	var s
