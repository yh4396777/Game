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

func _run() -> void:
	var b:=Beat.new()
	var combinations:={}
	for a:String in Beat.TITLE:
		for d:String in Beat.TITLE:
			if a==d: continue
			var scenes:=[Beat.replay([a,d],true,0),Beat.replay([a,d],true,1)]
			combinations[str(scenes)]=true
	_check(combinations.size()==6,"six distinct ordered trials")
	_check(Beat.replay(["boat","night"],true,0).size()==3,"third action ends encounter")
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
	for k in ["turntable","disc_night","disc_boat"]: r.buy(s,k)
	r.confirm(s,["seat","night"],s.carried("flashlight").id)
	_check(r.pair(s)==["seat","night"],"install")
	r.transfer(s,"sell")
	var cash:int=s.day.cash
	r.transfer(s,"sell")
	_check(s.day.cash==cash and not s.inv.items.has(id) and r.pair(s)==[],"once and fallback")
	var copy=Session.new()
	_check(copy.records.restore(JSON.parse_string(JSON.stringify(r.dump()))),"story restore alone")
	_check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))),"save roundtrip during consignment")
	var quote:String=r.listen(s,"seat","B","bar")
	_check("司机那份呢" in quote and "小满" not in quote and "老梁" not in quote,"第一次从酒吧听到的只有录音，不替父女见面")
	r.transfer(s,"borrow")
	_check(s.inv.items.has(id) and r.owns(s,"seat"),"same serial loan")
	s.harbor.driver_found=true
	s.market.flags.sent=true
	quote=r.listen(s,"seat","B")
	_check("老梁" in quote and "小满" not in quote,"捎过平安信也不会让小满出现在个人试听里")
	s.harbor.driver_found=false
	s.market.flags.erase("sent")
	r.transfer(s,"return")
	r.transfer(s,"redeem")
	_check(s.inv.items.has(id) and r.custody=="shop" and s.day.cash==cash-260,"same serial buyback")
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
	_check(r.contract>s.day.day and r.Relative.when(r.contract,s.day.day) in r.journal_note(s),"签订后记下相对交期")
	if DisplayServer.get_name()!="headless":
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
		root.get_texture().get_image().save_png("res://../build/outlook-check/desk.png")
		desk._act("trial")
		for frame in 5: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../build/outlook-check/trial.png")
		desk.close()
	print("record story failures = ",failed)
	quit(int(failed>0))

class Holder:
	extends Control
	var s
