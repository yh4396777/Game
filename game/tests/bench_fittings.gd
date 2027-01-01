extends "res://tests/handcraft.gd"
const Work=preload("res://ui/work_orders.gd")
const Draw=preload("res://ui/bench_draw.gd")
const Gesture=preload("res://tests/shop_gesture.gd")
func _assert_piece(cell:int,label:String)->void:
	var found:=0
	for c in game.panel.card.get_children():
		if c.get_meta("fitting",-1)==cell: found+=1
	var single:bool=game.panel.arg.begins_with("parts:") and game.s.bench.box.size()+game.s.bench.sold.size()==1
	check(found==(1 if single else 2),label+" 单件直接摆桌上，多件时缩图对应原件")
	for l:Label in game.panel.card.find_children("*","Label",false,false):
		if "\n" in l.text: check(l.get_line_count()==2 and l.size.y>=l.get_line_height()*2,label+" 机型和买主各占完整一行")
func _run()->void:
	check(Draw.FITTINGS.get_size()==Vector2(1152,576),"图集有 18 件实物")
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.command("new")
	game.panel.clear()
	game.panel.quiet_motion=true
	await process_frame
	var s=game.s
	_workshop(s)
	var b=s.bench
	s.bench.handmade=true
	check(Gesture.stand(game,"handbench"),"手作台前")
	game.world.markers=false
	game.panel.show_keys=false
	for i in 64: game.step(1./60.)
	key(KEY_E)
	var ids:=[]
	var unique:=[]
	var cash:int=s.day.cash
	for k in ["swing","board","speaker","plug","tone"]:
		var cell:=Work._fitting(b,"stock",k)
		check(not cell in unique and cell>=0,"按实际机件显示 "+k)
		unique.append(cell)
		game.show_page("desk","stock:0:"+k)
		_assert_piece(cell,k)
		_press_desk("desk_do/buy:"+k,true)
		check(b.box.size()==ids.size()+1,"购入 "+k)
		if b.box.is_empty(): break
		var id:String=b.box.keys().back()
		ids.append(id)
		game.show_page("desk","parts:0:"+id)
		_assert_piece(cell,k)
		check(Work._fitting(b,"parts",id)==cell,k+" 回到零件盒")
	check(s.day.cash==cash-29,"一共 29 G")
	if ids.size()==5:
		game.notice.hide()
		var id:String=ids[2]
		game._apply_access({"large":true,"ink":true,"quiet_motion":true,"show_keys":false})
		game.show_page("desk","parts:0:"+id)
		await _still("parts")
		var before:Dictionary=b.box[id].duplicate(true)
		_press_desk("desk_do/part:"+id,true)
		check(b.sold.has(id) and Work._fitting(b,"parts",id)==unique[2],"已售继续认出这只扬声器")
		check(game.panel.arg=="parts:0:"+id,"售出后直接看同一只扬声器")
		_assert_piece(unique[2],"已售")
		await _still("sold")
		_press_desk("desk_do/rebuy:"+id,true)
		check(b.box.has(id) and before==b.box[id] and s.day.cash==cash-36,"原件购回加 7 G")
		_press_desk("desk/parts:0:"+ids[4],true)
		_assert_piece(unique[4],"音色板")
		await _still("tone")
	for model in D.SLOTS:
		for slot in D.SLOTS[model]:
			for v in ["standard","original","quiet"]:
				var n:=Draw.fitting(model,slot,v)
				check(n>=0 and n<18,"所有机型 "+model+"/"+slot)
	game.queue_free()
	await process_frame
	print("Parts ",passed," passed ",failed," failed")
	quit(int(failed>0))
