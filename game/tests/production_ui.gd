extends "res://tests/facility_depth_019.gd"
## 沿设备原入口手做一批，检查首次授权、设柜、缺料、跨夜、停止及键盘返回。
const Style=preload("res://ui/theme.gd")

func _has(key_name:String)->bool:
	return g.panel._choices.any(func(b):return b.get_meta("intent","")=="facility/"+key_name and not b.disabled)

func _fit(tag:String)->void:
	var controls:=[]
	var inks:=[]
	var checked_pouch:=false
	for b in g.panel._choices:
		var r:Rect2=b.get_global_rect()
		check(Rect2(0,0,1600,900).encloses(r),tag+" within screen "+b.text)
		check(b.get_theme_font("font").get_string_size(b.text,0,-1,b.get_theme_font_size("font_size")).x<r.size.x,tag+" readable "+b.text)
		for x in controls: check(not x.intersects(r),tag+" overlap "+b.text)
		controls.append(r)
		if b.text!="": inks.append([r,b.text])
		if b.get_meta("intent","").begins_with("facility/slot:") and not checked_pouch:
			checked_pouch=true
			for label in b.get_parent().get_children():
				if label is Label: _text_extent(label,inks,tag+" 随身包")
	for l in g.panel.card.get_children():
		if l is Label: _text_extent(l,inks,tag)

func _text_extent(l:Label,inks:Array,tag:String)->void:
	if l.text=="": return
	var font:Font=l.get_theme_font("font")
	var sz:=l.get_theme_font_size("font_size")
	var dims:=font.get_multiline_string_size(l.text,0,l.size.x if l.autowrap_mode else -1,sz)
	check(dims.x<=l.size.x+1 and dims.y<=l.size.y+1,tag+" label "+l.text)
	var r:=l.get_global_rect()
	if l.horizontal_alignment==HORIZONTAL_ALIGNMENT_CENTER: r.position.x+=(r.size.x-dims.x)*.5
	if l.horizontal_alignment==HORIZONTAL_ALIGNMENT_RIGHT: r.position.x+=r.size.x-dims.x
	if l.vertical_alignment==VERTICAL_ALIGNMENT_CENTER: r.position.y+=(r.size.y-dims.y)*.5
	r.size=Vector2(dims.x,sz*l.get_line_count())
	for pair in inks: check(not r.intersects(pair[0]),tag+" 文字重叠 "+l.text+" / "+pair[1])
	inks.append([r,l.text])

func _number(n:int)->void:
	for digit in str(n): key(KEY_0+int(digit))
	key(KEY_ENTER)
	check(g.panel.arg.get_slice(":",4)==str(n),"手填 %d 件"%n)

func _offer()->Dictionary:
	return g.panel.card.get_meta("production_offer",{})

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.panel.quiet_motion=true
	_reset()
	var s=g.s
	var f=s.facilities
	var stove:=_build_at("stove",1164)
	var cabinet:=_build_at("locker",753,2)
	_at(1164)
	var open:="facility/auto_open:"+stove
	var start:="facility/auto_set:"+stove
	var stop:="facility/auto_stop:"+stove
	var use:="use:"+stove
	g.show_page("facilities",use)
	check(not _has("auto_open:"+stove),"untried machines do not suggest automation")
	g.command(open)
	check(g.panel.arg==use,"automation is still locked")
	supply({"grain":2})
	hit("facility/fill:"+stove+":bread")
	hit("facility/select:"+stove)
	hit("facility/commit:"+stove)
	s.day.day+=1
	f.next_day(s,"晴天")
	g.show_page("facilities",use)
	check(not _has("auto_open:"+stove),"must actually collect the food")
	hit("facility/claim:"+stove)
	_fit("first")
	await _picture("production-first")
	s.power.energy=0
	hit(open)
	check(not _has("auto_set:"+stove) and _offer().target==0 and _has("write:"+stove),"首次留空，没填数量不能挂")
	check(_shows("现有 0 件") and _shows("谷物 ×2") and not _has("next") and not _has("refuel:"+stove),"只列一批用料，不引去买券")
	_fit("blank")
	await _picture("production-blank")
	g.command("facility/target:"+stove+":2")
	g.command(start)
	check(not f.auto_info(s,stove).active and _offer().target==0,"旧档位和空白不能替玩家做决定")
	hit("facility/write:"+stove)
	key(KEY_KP_1)
	key(KEY_ENTER)
	check(g.panel.card.editing() and _shows("一批至少 2 件"),"小于一批时不向上凑整")
	key(KEY_9)
	key(KEY_9)
	key(KEY_KP_ENTER)
	check(g.panel.card.editing() and _shows("空柜最多放"),"超出柜子容量留在原处")
	key(KEY_ESCAPE)
	check(_offer().target==0 and not g.panel.card.editing(),"退出编辑恢复空白")
	_number(5)
	check(_shows("缺 1 点储能") and _offer().target==5 and not _has("charge:"+stove),"缺电才说，允许奇数，牌上不充电")
	await _picture("production-short")
	key(KEY_ESCAPE)
	check(g.panel.arg==use and not f.auto_info(s,stove).active,"Esc cancels changes")
	check(root.gui_get_focus_owner().get_meta("intent","")==open,"back to machine button")
	key(KEY_ENTER)
	check(g.panel.arg.begins_with("auto:") and _offer().target==0,"enter on restored focus")
	_number(11)
	hit("facility/bin:"+stove+":1")
	check(g.panel.arg=="auto:"+stove+":bread:"+cabinet+":11:0","选择副柜不代填数量")
	click(Vector2(600,240),MOUSE_BUTTON_RIGHT)
	check(not f.auto_info(s,stove).active and g.panel.arg==use,"right click cancels")
	var token:String=s.inv.add("energy",cabinet,65,"轮渡")
	check(token!="","券放到供料柜")
	hit(open)
	hit("facility/bin:"+stove+":1")
	_number(5)
	hit("facility/refuel:"+stove)
	check(s.power.energy==0 and s.inv.items.has(token) and not f.auto_info(s,stove).active,"兑券要明确授权，写下未扣")
	s.inv.rename_bin("早班面包和谷物",cabinet)
	for i in 4: check(s.inv.add("grain",cabinet,65,"轮渡")!="","grain to cabinet")
	g.show_page("facilities",g.panel.arg)
	_fit("draft")
	check(_shows("现有 0 件") and _offer().usable.grain==4 and _shows("现在做 2 件") and _shows("先兑 1 张"),"柜里有四份谷物，没有面包")
	await _picture("production-draft")
	g.panel.large_type=true
	Style.large=true
	g.show_page("facilities",g.panel.arg)
	_fit("large draft")
	await _picture("production-large")
	hit(start)
	g.command(start)
	check(f.auto_info(s,stove).active and s.power.energy==4 and s.inv.count_kind("grain")==2,"once only")
	var clone=_read()
	check(clone.facilities.auto_info(clone,stove).get("target")==5,"saved rule")
	_fit("running")
	await _picture("production-running")
	hit(open)
	_fit("active")
	check(_shows("摘牌不退料") and not _shows("谷物 ×"),"在做的这批不显示第二轮缺料")
	check(_has("auto_stop:"+stove) and not _has("write:"+stove),"read-only while active")
	await _picture("production-active")
	key(KEY_ESCAPE)
	for n in 2:
		s.day.day+=1
		f.next_day(s,"晴天")
	g.show_page("facilities",use)
	check(s.inv.list_at(cabinet).filter(func(it):return it.kind=="bread").size()==4 and s.power.energy==3,"two batches to linked bin")
	_fit("stock")
	await _picture("production-stock")
	check(not _has("bin_walk:"+stove) and _shows(s.inv.bin_name(cabinet)),"显示补货柜名，自己走到柜边")
	g.command("facility/bin_walk:"+stove)
	check(g.world.goal=="" and g.panel.arg==use,"旧跳转不能代走")
	_at(1164)
	g.show_page("facilities",use)
	hit(open)
	hit(stop)
	check(not f.auto_info(s,stove).active and _has("fill:"+stove+":bread"),"manual work after stop")
	check(f.start(s,stove,"meal",supply(C.LINES.meal[0]))=="","second recipe")
	s.day.day+=1
	f.next_day(s,"晴天")
	g.show_page("facilities","auto:"+stove+":bread:kitchen:1:0")
	check(not _shows("已耗 1 点储能") and not _has("auto_set:"+stove),"手工货还在托盘，旧的自动补货单不能显示已扣电或重开")
	g.show_page("facilities",use)
	hit("facility/claim:"+stove)
	hit(open)
	check(_has("recipe:"+stove+":1"),"recipes after two successful batches")
	hit("facility/recipe:"+stove+":1")
	check(g.panel.arg=="auto:"+stove+":bread:kitchen:0:0","clear draft after escape and reopen")
	_number(7)
	_fit("two recipes")
	hit(start)
	check(f.auto_info(s,stove).active and not f.units[stove].batch,"no materials kept waiting")
	check(not _has("bin_walk:"+stove) and _shows(s.inv.bin_name("kitchen")),"内置柜显示实物名称")
	g.command("facility/bin_walk:"+stove)
	check(g.world.goal=="" and g.panel.arg==use,"补货关系不代走到副柜")
	_at(1164)
	g.show_page("facilities",use)
	hit(open)
	s.feet.x=350
	await process_frame
	await process_frame
	check(g.panel.page!="facilities","walking away closes setup")
	g.command(stop)
	check(f.auto_info(s,stove).active,"late commands cannot change production")
	await _full()
	for mode in ["normal","large","ink"]:
		await _scaled(mode)
		await _four_parts(mode)
	await _tree_plans()
	g.queue_free()
	await process_frame
	print("Production UI ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<50))

func _plant_picture(label:String)->void:
	_fit(label)
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--tree-shots"): return
	for frame in 3: await process_frame
	await RenderingServer.frame_post_draw
	var path:=ProjectSettings.globalize_path("res://../build/tree-plant/").simplify_path()
	DirAccess.make_dir_recursive_absolute(path)
	check(root.get_texture().get_image().save_png(path.path_join(label+".png"))==OK,label)

func _tree_plans()->void:
	_reset()
	g._apply_access({"large":false,"ink":false,"quiet_motion":true})
	var s=g.s
	var f=s.facilities
	s.flow.rank=1
	s.market.flags.shop_rank=1
	s.flow.flags.sale_days=2
	s.flow.flags.mobile=true
	s.day.cash=830
	s.inv.opening_kit=false
	for item in s.inv.list_at("bag"): s.inv.remove(item.id)
	var parts:=supply(C.PLANS.reclaim[3])
	g.show_page("mobile")
	hit("page/shop_rank")
	hit("shop/shop")
	check(_has("plan:reclaim") and _shows("材料齐全") and not _has("plan:purifier"),"只看眼前能置办的图纸")
	check(_has("go:shop:all:0") and not _has("plan:strain"),"完整目录另翻")
	await _plant_picture("01-first")
	hit("facility/plan:reclaim")
	await _plant_picture("02-plan")
	key(KEY_ESCAPE)
	check(root.gui_get_focus_owner().get_meta("intent","")=="facility/plan:reclaim" and s.day.cash==830,"取消购买回到原图纸")
	await _plant_picture("03-return")
	key(KEY_ENTER)
	hit("facility/buy:reclaim")
	check(s.day.cash==620 and s.inv.items.has_all(parts) and f.known.has("reclaim"),"只付图纸款")
	key(KEY_ESCAPE)
	check(_has("plan:reclaim") and _shows("已有图纸"),"已有图纸留在手边")
	s.inv.items[parts[0]].marked=true
	g.show_page("facilities","shop")
	check(not _shows("材料齐全"),"标记的木料不算备齐")
	s.inv.items[parts[0]].marked=false
	hit("facility/go:shop:all:0")
	check(_has("plan:strain") and not _has("plan:purifier") and not _has("go:shop:all:1"),"一级正好五张")
	await _plant_picture("04-all")
	key(KEY_ESCAPE)
	check(root.gui_get_focus_owner().get_meta("intent","")=="facility/go:shop:all:0","退出目录仍能原处重进")
	key(KEY_ESCAPE)
	check(g.panel.page=="shop_rank","回到设备图纸所在的店铺页")
	s.flow.rank=2
	s.market.flags.shop_rank=2
	s.flow.flags.merge({"reply":1,"port":true,"asked_port":true},true)
	supply({"grain":2})
	g._apply_access({"large":true,"ink":false,"quiet_motion":true})
	g.show_page("mobile")
	hit("page/shop_rank")
	hit("shop/shop")
	check(_has("plan:packer") and _shows("港口供货人") and _has("plan:reclaim"),"看得见可领的图纸和已有图纸")
	await _plant_picture("05-first-large")
	hit("facility/go:shop:all:0")
	hit("facility/go:shop:all:1")
	await _plant_picture("06-all-large")
	hit("facility/plan:mill")
	await _plant_picture("07-plan-large")
	click(Vector2(500,230),MOUSE_BUTTON_RIGHT)
	check(g.panel.arg=="shop:all:1" and root.gui_get_focus_owner().get_meta("intent","")=="facility/plan:mill","右键回到原页和原行")
	await _plant_picture("08-return-large")
	hit("facility/go:shop:all:2")
	hit("facility/go:shop:all:3")
	check(not _has("go:shop:all:4"),"末页")
	hit("facility/go:shop:all:2")
	check(g.panel.arg=="shop:all:2","向前翻一页")
	key(KEY_ESCAPE)
	g._apply_access({"large":false,"ink":true,"quiet_motion":true})
	g.show_page("facilities","shop")
	await _plant_picture("09-first-ink")
	s.flow.rank=3
	s.market.flags.shop_rank=3
	s.day.cash=0
	g._apply_access({"large":true,"ink":false,"quiet_motion":true})
	for key_name in C.PLANS:
		if key_name=="tailor": continue
		g.show_page("facilities","plan:"+key_name)
		_fit("大字图纸 "+key_name)
		if key_name=="reclaim": await _plant_picture("10-reclaim-large")
		if key_name=="purifier": await _plant_picture("11-no-cash-large")
	check(f.place(s,"reclaim",parts,1164,1,1,false)=="","用手头的料摆好分拣台")
	g.show_page("facilities","shop")
	check(not _has("plan:reclaim") and _has("go:owned") and _has("plan:stove") and _shows("谷物　→　面包"),"已装工位让位给下一道工序")
	await _plant_picture("13-installed")
	hit("facility/go:owned")
	check(_shows("拆解分拣台"),"已安装页能找回工位")
	g.show_page("facilities","unlocked")
	check(_has("plan:reclaim"),"旧的已有图纸入口能再次建造")
	hit("facility/plan:reclaim")
	key(KEY_ESCAPE)
	check(g.panel.arg=="unlocked:0" and root.gui_get_focus_owner().get_meta("intent","")=="facility/plan:reclaim","已有图纸原路返回")

func _full()->void:
	_reset()
	var s=g.s
	var f=s.facilities
	var mill:=_build_at("mill",1164)
	_at(1164)
	f.units[mill].tier=3
	check(f.start(s,mill,"wraps",supply(C.LINES.wraps[0]))=="","make packaging")
	s.day.day+=1
	f.next_day(s,"晴天")
	g.show_page("facilities","use:"+mill)
	hit("facility/claim:"+mill)
	_fit("five rows")
	check(_has("fill:"+mill+":glass_ship") and _has("auto_open:"+mill),"all recipes accessible")
	await _picture("production-five")
	hit("facility/auto_open:"+mill)
	_number(8)
	_fit("auto-refuel")
	hit("facility/auto_set:"+mill)
	var packer:=_build_at("packer",855)
	_at(855)
	check(f.start(s,packer,"pack",supply(C.LINES.pack[0]))=="","pack")
	g.show_page("facilities","use:"+packer)
	hit("facility/claim:"+packer)
	hit("facility/auto_open:"+packer)
	_number(7)
	check(not _shows("木工台") and not _shows("接着用") and _shows("包装材料"),"只给本机相关用料，不摆上游说明")
	_fit("shared cabinet")
	await _picture("production-link")
	s.day.shop="open"
	g.show_page("facilities",g.panel.arg)
	check(_shows("打烊后再调补货") and not _has("auto_set:"+packer),"cannot enable during service")
	await _picture("production-disabled")

func _six_places(button:Button)->void:
	var held=button.get_child(0)
	check(held.get_child_count()==6,"托盘为六个面包留了独立位置")
	var centers:Array[Vector2]=[]
	for piece in held.get_children():
		check(Rect2(66,42,620,160).has_point(piece.position),"面包在盘沿内")
		for pt in centers: check(pt.distance_to(piece.position)>54.,"成品没有叠成一个")
		centers.append(piece.position)
	if DisplayServer.get_name()=="headless": return
	# 撤去六件实物，再逐格比较同一盘的引擎画面。文字计数正确也可能画在同一点。
	for n in 3: await process_frame
	await RenderingServer.frame_post_draw
	var full:=root.get_texture().get_image()
	held.hide()
	await process_frame
	await RenderingServer.frame_post_draw
	var empty:=root.get_texture().get_image()
	held.show()
	var ratio:=Vector2(full.get_size())/Vector2(1600,900)
	for pt in centers:
		var at:=Vector2i((button.get_global_transform()*pt)*ratio)
		var area:=Rect2i(at-Vector2i(13,13),Vector2i(26,26)).intersection(Rect2i(Vector2i.ZERO,full.get_size()))
		var changed:=0
		for y in range(area.position.y,area.end.y):
			for x in range(area.position.x,area.end.x):
				var pixel:=full.get_pixel(x,y)-empty.get_pixel(x,y)
				if maxf(absf(pixel.r),maxf(absf(pixel.g),absf(pixel.b)))>.09: changed+=1
		check(changed>160,"盘上该处确实摆着一个面包 %s 变化 %d"%[pt,changed])
	await process_frame

func _scaled(mode:String)->void:
	_reset()
	g._apply_access({"large":mode=="large","ink":mode=="ink","quiet_motion":true})
	var s=g.s
	var f=s.facilities
	var id:=_build_at("stove",1164)
	_at(1164)
	var u:Dictionary=f.units[id]
	var use:="use:"+id
	var recipe:="facility/fill:"+id+":bread"
	var select:="facility/select:"+id
	var commit:="facility/commit:"+id
	const Gesture=preload("res://tests/shop_gesture.gd")
	const Rack=preload("res://ui/batch_rack.gd")
	g.show_page("facilities",use)
	hit(recipe)
	check(not _has("rack:"+id),"一级锅没有并批")
	key(KEY_ESCAPE)
	check(root.gui_get_focus_owner().get_meta("intent","")==recipe,"返回刚选的配方")
	for tier in [1,2]:
		supply(C.upgrade_cost("stove",tier))
		g.show_page("facilities","manage:"+id)
		hit("facility/fill:"+id+":upgrade")
		check(_shows("%d → %d 件"%[tier*2,tier*2+2]),"升级前具体产量")
		_fit("upgrade "+mode)
		if tier==2: await _picture("production-upgrade-"+mode)
		if tier==2 and mode=="large":
			var part:String=s.inv.list_at("bag").filter(func(it):return it.kind=="electronic").front().id
			s.inv.items[part].marked=true
			g.show_page("facilities",g.panel.arg)
			hit("facility/slot:"+part)
			check(g.panel._choices.any(func(b):return b.get_meta("intent","")=="facility/slot:"+part and "标记" in b.accessibility_name and "已选" in b.accessibility_name),"随身包能区分已选与留货标记")
			await _plant_picture("12-marked-large")
			hit("facility/slot:"+part)
			s.inv.items[part].marked=false
			g.show_page("facilities",g.panel.arg)
		hit(select)
		hit(commit)
		check(u.tier==tier+1,"升级完成")
	var ids:=supply({"grain":6})
	g.show_page("facilities",use)
	_fit("all recipes "+mode)
	for l in g.panel.card.get_children():
		if l is Label and "即食浓汤" in l.text:
			var width:float=l.get_theme_font("font").get_string_size(l.text,0,-1,l.get_theme_font_size("font_size")).x
			check(l.position.x+width<646,"大字配方让出工期位置 "+l.text)
	await _picture("production-capacity-"+mode)
	check(not _shows("2 / 4 / 6"),"配方只列一次实际单批产量")
	hit(recipe)
	check(_has("rack:"+id) and g.panel._choices.all(func(b):return not b.get_meta("intent","").begins_with("facility/lots:")),"只在炉架上调批数")
	var rack:=g.panel.card.get_node("BatchRack") as Rack
	var bottom:=rack.get_global_transform()*rack.shelf(1)
	var middle:=rack.get_global_transform()*rack.shelf(2)
	var top:=rack.get_global_transform()*rack.shelf(3)
	g.command("facility/lots:"+id+":3")
	check(_shows("面包 ×2"),"旧档位输入不能直接改炉架")
	Gesture.mouse(g,bottom,true)
	Gesture.move(g,top)
	check(_shows("面包 ×6") and _shows("0 / 6") and not u.batch,"手拖到最上层，产量和配料先随手变化")
	key(KEY_ESCAPE)
	Gesture.mouse(g,top,false)
	check(_shows("面包 ×2") and _shows("0 / 2") and not u.batch,"撤回试摆仍在投料页")
	Gesture.mouse(g,bottom,true)
	Gesture.move(g,top)
	rack.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	Gesture.mouse(g,top,false)
	check(_shows("面包 ×2") and not u.batch,"失焦后松手不改草稿")
	Gesture.mouse(g,bottom,true)
	Gesture.move(g,middle)
	Gesture.mouse(g,middle,false)
	check(_shows("面包 ×4") and _shows("0 / 4"),"两批报价和投料")
	key(KEY_RIGHT)
	check(_shows("面包 ×6") and _shows("0 / 6") and not u.batch,"键盘选三批不扣料")
	hit(select)
	check(_shows("6 / 6") and _has("commit:"+id),"配齐三批")
	click(bottom)
	check(_shows("2 / 2") and s.inv.count_kind("grain")==6,"缩批回退多选")
	click(top)
	check(_shows("2 / 6") and _has("select:"+id),"扩批保留手选")
	hit(select)
	_fit("draft 3 "+mode)
	await _picture("production-three-"+mode)
	key(KEY_ESCAPE)
	g.command(commit)
	check(not u.batch and ids.all(func(uid):return s.inv.items.has(uid)),"取消后旧输入无效")
	key(KEY_ENTER)
	click(top)
	hit(select)
	s.inv.remove(ids[0])
	hit(commit)
	check(not u.batch and _shows("5 / 6") and not _has("commit:"+id),"材料变动不替换原件")
	_fit("stale "+mode)
	await _picture("production-short-one-"+mode)
	var new_id:String=s.inv.add("grain","bag",58,"磨坊")
	g.show_page("facilities",g.panel.arg)
	hit("facility/slot:"+new_id)
	hit(commit)
	g.command(commit)
	if not u.batch:
		check(false,"能从投料页走到开工")
		return
	check(u.batch.lots==3 and _shows("面包 ×6") and s.inv.count_kind("grain")==0,"三批同做")
	_fit("running 3 "+mode)
	s.day.day+=1
	f.next_day(s,"晴天")
	g.show_page("facilities",use)
	check(_shows("面包 ×6") and _shows("3 批齐了"),"同夜实收")
	_fit("tray 3 "+mode)
	await _picture("production-six-"+mode)
	var tray:Button=g.panel._choices.filter(func(a):return a.get_meta("tray",false)).front()
	await _six_places(tray)
	var grip:Vector2=tray.get_global_transform()*Vector2(181,126)
	var away:=Vector2(536,743)
	Gesture.mouse(g,grip,true)
	Gesture.move(g,grip+Vector2(14,8))
	check(tray.get_child(0).down and s.inv.count_kind("bread")==0,"盘子跟手但还没有拿走")
	Gesture.move(g,away)
	Gesture.mouse(g,away,false)
	check(not tray.get_child(0).down and u.batch and s.inv.count_kind("bread")==0,"架外放开原盘归位")
	Gesture.mouse(g,grip,true)
	tray.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	Gesture.mouse(g,grip,false)
	check(u.batch and s.inv.count_kind("bread")==0,"失焦后松开不收货")
	Gesture.mouse(g,grip,true)
	key(KEY_ESCAPE)
	Gesture.mouse(g,grip,false)
	check(u.batch and s.inv.count_kind("bread")==0 and not g.panel.visible,"按住退出保留成品")
	g.show_page("facilities",use)
	u.batch=u.batch.duplicate(true)
	hit("facility/claim:"+id)
	check(u.batch and s.inv.count_kind("bread")==0 and "托盘" in g.notice.text,"外观相同的另一盘不能拿旧凭据取走")
	if mode=="large": key(KEY_ENTER)
	else: click(grip)
	g.command("facility/claim:"+id)
	check(not u.batch and s.inv.count_kind("bread")==6,"物件和键盘整批领一次")
	for n in 6: check(s.inv.add("grain","kitchen",63,"粮袋")!="","柜内备料")
	s.power.energy=2
	hit("facility/auto_open:"+id)
	_number(9)
	check(_shows("现在做 6 件") and _shows("谷物 ×6") and _shows("储能 1 点") and _offer().target==9,"自动补货按本次实际数量报价")
	_fit("auto 3 "+mode)
	await _picture("production-auto-three-"+mode)
	var first:String=s.inv.list_at("kitchen").filter(func(item):return item.kind=="grain").front().id
	s.inv.items[first].marked=true
	hit("facility/auto_set:"+id)
	check(not u.batch and not f.auto_info(s,id).active and s.power.energy==2 and _shows("现在做 4 件"),"标记变动后更新实际可做批数，旧报价不扣料")
	check(_shows("谷物 ×4") and _offer().usable.grain==5,"可投数量与这次用量分开，五份谷物做两批")
	s.inv.items[first].erase("marked")
	g.show_page("facilities",g.panel.arg)
	hit("facility/auto_set:"+id)
	check(u.batch.get("lots")==3 and s.power.energy==1,"自动补三批只扣一点")

func _four_parts(mode:String)->void:
	_reset()
	g._apply_access({"large":mode=="large","ink":mode=="ink","quiet_motion":true})
	var s=g.s
	var f=s.facilities
	var mill:=_build_at("mill",1164)
	f.units[mill].tier=3
	var need:Dictionary=C.LINES.glass_ship[0]
	check(f.start(s,mill,"glass_ship",supply(need))=="","亲手做一次瓶中船 "+mode)
	for night in C.LINES.glass_ship[2]:
		s.day.day+=1
		f.next_day(s,"晴天")
	g.show_page("facilities","use:"+mill)
	hit("facility/claim:"+mill)
	s.power.energy=0
	for kind in need: check(s.inv.add(kind,"kitchen",60,"旧街")!="","瓶中船备料 "+kind)
	var coupon:String=s.inv.add("energy","kitchen",60,"旧街")
	hit("facility/auto_open:"+mill)
	_number(3)
	check(not _offer().ready and _shows("缺 1 点储能"),"可用的能源券不自动授权")
	hit("facility/refuel:"+mill)
	_fit("四种实料 "+mode)
	check(_shows("先兑 1 张能源券") and _offer().ready and not _shows("一楼 · 副柜"),"确认前看见本柜能源券，不再提示去副柜取券 "+mode)
	await _picture("production-four-"+mode)
	key(KEY_ESCAPE)
	check(s.inv.items.has(coupon) and not f.units[mill].batch and not f.auto_info(s,mill).active,"取消原料与券都还在")
	hit("facility/auto_open:"+mill)
	_number(3)
	hit("facility/refuel:"+mill)
	s.inv.items[coupon].marked=true
	hit("facility/auto_set:"+mill)
	check(not f.auto_info(s,mill).active and not _offer().ready and not _shows("先兑 1 张"),"刚留用的券不能凭旧报价扣走")
	check(not _has("next") and not g.panel.has_meta("facility_step"),"券不能用时不在补货牌上开采购单")
	_fit("缺可用券 "+mode)
	s.inv.items[coupon].erase("marked")
	g.show_page("facilities",g.panel.arg)
	hit("facility/auto_set:"+mill)
	check(not s.inv.items.has(coupon) and s.power.energy==4 and f.units[mill].batch.get("line")=="glass_ship","一张券和四件实料一起开工 "+mode)
