extends "res://tests/count_entry.gd"
## 硬件指针不在视口纹理里。只在输出证据时，把原生贴图按实际热点叠回画面。
const Gesture=preload("res://tests/shop_gesture.gd")
const Cursor=preload("res://ui/cursor.gd")
const Catalog=preload("res://shop/facility_catalog.gd")
const Boat=preload("res://ui/pilot.gd")
const Layout=preload("res://raid/trail_layout.gd")
const Book=preload("res://core/content.gd")
const PROOFS:=["paper","order","locked","amount","bag-grab","bag-held","bag-back","rack-high",
	"sign","sign-hold","shelf-held","counter-edit","boat","helm-hold","engine","engine-hold",
	"parcel","parcel-hold","photo","photo-hold"]
const CROP:=Vector2i(238,138)
var mouse:Cursor
var _dir:=""
var _proof:Image
var _proofs:=0

func _evidence(tag:String)->void:
	if _dir=="" or not mouse.textures.has(mouse.shape): return
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	var art:Image=mouse.textures[mouse.shape].get_image()
	frame.convert(Image.FORMAT_RGBA8)
	art.convert(Image.FORMAT_RGBA8)
	var scale:=minf(frame.get_width()/1600.,frame.get_height()/900.)
	var xy:=((mouse.point-Vector2(800,450))*scale+Vector2(frame.get_size())*.5).round()
	var top:=Vector2i(xy-mouse.tips[mouse.shape])
	frame.blend_rect(art,Rect2i(Vector2i.ZERO,art.get_size()),top)
	check(frame.save_png(_dir.path_join(tag+".png"))==OK,"保存 "+tag)
	var pos:=PROOFS.find(tag)
	if pos>=0:
		if not _proof:
			_proof=Image.create((CROP.x+3)*4-3,(CROP.y+3)*5-3,false,Image.FORMAT_RGBA8)
			_proof.fill(Color("252c2d"))
		var corner:=(Vector2i(xy)-CROP/2).clamp(Vector2i.ZERO,frame.get_size()-CROP)
		_proof.blit_rect(frame,Rect2i(corner,CROP),Vector2i(pos%4,pos/4)*(CROP+Vector2i.ONE*3))
		_proofs+=1

func _sample(tag:String)->void:
	check(mouse.tips.size()==Cursor.SHAPES.size(),"每种手势都已设触点")
	check(mouse.tips[Input.CURSOR_MOVE]==mouse.tips[Input.CURSOR_DRAG],"合手时不挪指节")
	if not mouse._native: return
	var stride:=mouse.pixels+8
	var sheet:=Image.create(stride*Cursor.SHAPES.size(),stride*2,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("152124"))
	sheet.fill_rect(Rect2i(0,stride,sheet.get_width(),stride),Color("e2d7bd"))
	for i in Cursor.SHAPES.size():
		var slot:int=Cursor.SHAPES[i]
		var art:Image=mouse.textures[slot].get_image()
		art.convert(Image.FORMAT_RGBA8)
		var hot:=Vector2i(mouse.tips[slot])
		check(art.get_size()==Vector2i.ONE*mouse.pixels,"实际纹理尺寸 "+str(slot))
		check(art.get_pixelv(hot).a>.32,"有效触点 "+str(slot)+" "+str(hot))
		check(art.get_pixel(0,0).a<.1 and art.get_pixel(mouse.pixels-1,mouse.pixels-1).a<.1,"透明边 "+str(slot))
		for row in 2:
			sheet.blend_rect(art,Rect2i(Vector2i.ZERO,art.get_size()),Vector2i(i*stride+4,row*stride+4))
	if _dir!="": check(sheet.save_png(_dir.path_join(tag+".png"))==OK,"保存明暗样张")

func _over(at:Vector2,expected:int,label:String,held:=false)->void:
	var event:=InputEventMouseMotion.new()
	event.position=at
	event.global_position=at
	event.relative=at-mouse.point
	event.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event,true)
	await process_frame
	await process_frame
	var gui:=root.gui_get_hovered_control()
	var owner:=str(gui.name) if gui else "world"
	check(mouse.point.distance_to(at)<1,label+" 触点不漂移")
	check(mouse.shape==expected,"%s 应为 %d，实际 %d，焦点 %s"%[label,expected,mouse.shape,owner])
	if mouse._native:
		check(int(Input.get_current_cursor_shape())==expected,label+" 硬件指针槽")
	await _evidence(label)

func _book(big:bool)->void:
	_market(big)
	var tag:="-large" if big else ""
	g.world.markers=false
	g.panel.show_keys=false
	await process_frame
	await _over(Vector2(83,447),Input.CURSOR_ARROW,"paper"+tag)
	_sample("swatches"+tag)
	var button:=_action("add_cart/water")
	var at:=button.get_global_rect().get_center()
	await _over(at,Input.CURSOR_POINTING_HAND,"order"+tag)
	button.disabled=true
	await _over(at,Input.CURSOR_ARROW,"locked"+tag)
	click(at)
	check(_count("water")==0,"禁用状态不能买货")
	button.disabled=false
	click(at)
	check(_count("water")==1,"重新启用只添一件")
	var qty:=_action("cart_qty/water")
	if qty==null:
		check(false,"目录数量入口")
		return
	at=qty.get_global_rect().get_center()
	await _over(at,Input.CURSOR_IBEAM,"amount"+tag)
	click(at)
	key(KEY_KP_4)
	check(_paper().writing_count() and _paper()._entry.text=="4","键盘可接管笔尖")
	await _over(at,Input.CURSOR_IBEAM,"write"+tag)
	key(KEY_ESCAPE)
	check(_count("water")==1 and not _paper().writing_count(),"退出保留旧单")
	var lid:Vector2=_paper().bezel.position+Vector2(195,60)
	await _over(lid,Input.CURSOR_MOVE,"phone-grab"+tag)
	_pointer(lid,true)
	await _over(lid-Vector2(75,1),Input.CURSOR_DRAG,"phone-held"+tag,true)
	_pointer(lid-Vector2(75,1),false)
	check(not _paper().moving,"机壳放回")
	await _over(Vector2(75,616),Input.CURSOR_ARROW,"phone-rest"+tag)

func _goods()->void:
	g.panel.clear()
	g._apply_access({"large":false,"ink":true,"keys":false})
	g.s.inv.opening_kit=false
	var uid:String=g.s.inv.add("water","bag",80,"旧街")
	check(uid!="","有实物入包")
	g.show_page("pack","bag")
	await process_frame
	var pack=g.panel.pack
	if not pack or uid=="":
		check(false,"打开随身包")
		return
	pack._center_on(uid)
	var at:Vector2=pack.get_global_transform()*pack._pointer
	var old:Dictionary=g.s.inv.items[uid].duplicate(true)
	await _over(at,Input.CURSOR_MOVE,"bag-grab")
	_pointer(at,true)
	check(pack._held==uid,"抓到正确的原件")
	await _over(at+Vector2(89,42),Input.CURSOR_DRAG,"bag-held",true)
	click(at+Vector2(89,42),MOUSE_BUTTON_RIGHT)
	_pointer(at,false)
	check(pack._held=="" and old==g.s.inv.items[uid],"取消退回原格")
	await _over(at,Input.CURSOR_MOVE,"bag-back")
	g._background(true)
	await process_frame
	await process_frame
	check(mouse.shape==Input.CURSOR_ARROW,"失焦松手")
	g._background(false)
	g.panel.clear()
	await process_frame

func _shop()->void:
	_market(false)
	g.panel.clear()
	g.world.markers=false
	g.panel.show_keys=false
	g.s.day.shop="fresh"
	g.s.day.hour=8
	g.s.flow.acknowledged=8
	if not Gesture.stand(g,"sign"):
		check(false,"站在营业牌旁")
		return
	for i in 60: g.step(1./60.)
	var at:Vector2=g.world.closeup._pins.sign if g.world.closeup.visible else g.world.stage.to_global(g.world.pin("sign"))
	check(g.world.at_pointer(g.world.stage.to_local(at))=="sign","营业牌用同一热区")
	var start:Vector2=g.s.feet
	await _over(at,Input.CURSOR_MOVE,"sign")
	check(g.world.goal=="" and g.s.feet==start and not g.panel.visible,"只悬停不代走")
	_pointer(at,true)
	await _over(at+Vector2(25,0),Input.CURSOR_DRAG,"sign-hold",true)
	_pointer(at+Vector2(25,0),false)
	check(g.s.day.shop=="fresh" and g.grip.held=="","松手不代开店")
	await _over(Vector2(250,104),Input.CURSOR_ARROW,"street")

func _batch()->void:
	await _visit_shift("ink")
	if g.panel.page!="retail": return
	var at:=SaleGrid.UNITS.get_center()
	await _over(at,Input.CURSOR_IBEAM,"counter-nib")
	click(at)
	key(KEY_4)
	await _over(at,Input.CURSOR_IBEAM,"counter-edit")
	key(KEY_ESCAPE)
	check(g.panel.sale_ids.is_empty(),"退笔不替玩家选货")
	var grid:SaleGrid=g.panel.get_children().filter(func(c):return c is SaleGrid).front()
	click(grid._shelf_button().get_center())
	if not grid._shelf.active:
		check(false,"柜台切到货架")
		return
	var here:Vector2=grid._shelf._position(0).get_center()
	await _over(here,Input.CURSOR_MOVE,"shelf")
	_pointer(here,true)
	await _over(here+Vector2(36,36),Input.CURSOR_DRAG,"shelf-held",true)
	_pointer(here+Vector2(36,36),false)
	check(g.panel.sale_ids.is_empty(),"没有把货拿过来就不代选")
	g.panel.clear()

func _rack_stock(need:Dictionary)->Array:
	var ids:=[]
	for kind in need:
		for i in need[kind]:
			var id:String=g.s.inv.add(kind,"bag",47,"旧街")
			check(id!="","备下 "+kind)
			ids.append(id)
	return ids

func _rack()->void:
	g.command("new")
	g.panel.clear()
	g._apply_access({"show_keys":false,"quiet_motion":true})
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=7
	s.market.flags.shop_rank=7
	s.day.day=7
	s.day.cash=100000
	for i in 3: s.inv.upgrade_bag()
	for it in s.inv.list_at("bag"): s.inv.remove(it.id)
	s.feet=Vector2(1164,615)
	s.level=1
	g._sync(true)
	g.step(.55)
	var f=s.facilities
	if not f.known.has("stove"): check(f.buy(s,"stove")=="","炉子图纸")
	check(f.place(s,"stove",_rack_stock(Catalog.PLANS.stove[3]),1164,1,1,false)=="","建炉")
	var id:="unit_%d"%f.serial
	if not f.units.has(id): return
	check(f.upgrade(s,id,_rack_stock(Catalog.upgrade_cost("stove",1)))=="","升级两层炉架")
	var grain:=_rack_stock({"grain":4})
	g._sync(true)
	g.step(.55)
	key(KEY_E)
	hit("facility/fill:"+id+":bread")
	var rack=g.panel.card.get_node_or_null("BatchRack") if g.panel.card else null
	check(rack!=null and not rack.disabled,"多层炉架可调")
	if not rack: return
	var a:Vector2=rack.get_global_transform()*rack.shelf(1)
	var b:Vector2=rack.get_global_transform()*rack.shelf(2)
	await _over(a,Input.CURSOR_VSIZE,"rack")
	_pointer(a,true)
	await _over(b,Input.CURSOR_VSIZE,"rack-high",true)
	key(KEY_ESCAPE)
	_pointer(b,false)
	check(not rack.dragging() and s.inv.items.has_all(grain),"退出炉架不扣原料")
	var bag:=_action("facility/slot:"+grain.front())
	if bag:
		var hand:=Input.CURSOR_POINTING_HAND if bag.get_meta("material_chosen",false) else Input.CURSOR_MOVE
		await _over(bag.get_global_rect().get_center(),hand,"grain")
	g.panel.clear()

func _launch()->void:
	g.command("new")
	g._apply_access({"show_keys":false,"quiet_motion":true})
	g.world.markers=false
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=7
	s.flow.flags.sale_days=1
	s.market.flags.shop_rank=7
	s.inv.opening_kit=false
	s.day.cash=4000
	s.level=1
	s.feet=Vector2(524,615)
	s.day.day=8
	s.day.hour=7
	s.day.shop="fresh"
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	s.bench.morning(s)
	s.neighbours.morning(s)
	g.panel.instant=true
	var uid:String=s.inv.add("lantern","shelf",80,"本店手作")
	g._sync(true)
	check(not g.panel.visible and s.inv.items[uid].loc=="shelf","不填单也能先去看船")
	if not g.world.places.has("pilot"):
		check(false,"栈桥有船")
		return
	check(Gesture.walk(g,"pilot"),"步行到栈桥")
	var at:Vector2=g.world.stage.to_global(g.world._objects.pilot.get_center())
	await _over(at,Input.CURSOR_POINTING_HAND,"boat")
	click(at)
	check(g.panel.page=="pilot","近处登船")
	if g.panel.page!="pilot": return
	var launch=g.panel.card
	launch.set_process(false)
	for grip in [Boat.WHEEL-Vector2(0,121),launch.lever()]:
		var name_tag:="helm" if grip.x<1000 else "engine"
		await _over(grip,Input.CURSOR_MOVE,name_tag)
		_pointer(grip,true)
		await _over(grip+Vector2(46,-28),Input.CURSOR_DRAG,name_tag+"-hold",true)
		_pointer(grip,false)
		check(launch._grab==Boat.Grip.NONE,"松开 "+name_tag)
	key(KEY_ESCAPE)
	await _over(Vector2(700,70),Input.CURSOR_ARROW,"shore")
	check(g.panel.page=="" and s.inv.items.has(uid) and s.day.cash==4000,"收起只回岸边")

func _mail()->void:
	g.command("new")
	var s=g.s
	s.new_game(13)
	s.day.day=6
	s.day.cash=60
	s.flow.rank=2
	s.flow.stage="trading"
	s.market.flags.shop_rank=2
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	s.parcel.accepted=true
	s.level=1
	s.feet=Vector2(520,615)
	g._sync(true)
	g.panel.quiet_motion=true
	g.show_page("parcel")
	await process_frame
	var paper=g.panel.get_child(0)
	var at:Vector2=paper._row(1).get_center()
	await _over(at,Input.CURSOR_MOVE,"parcel")
	_pointer(at,true)
	await _over(Vector2(430,391),Input.CURSOR_DRAG,"parcel-hold",true)
	g.panel.clear()
	_pointer(Vector2(430,391),false)
	await _over(Vector2(624,100),Input.CURSOR_ARROW,"parcel-closed")
	check(s.parcel.layout.is_empty(),"离开时不放入，不残留握拳")

func _window()->void:
	g.command("new")
	var s=g.s
	s.flow.rank=2
	s.flow.stage="trading"
	s.day.day=7
	s.level=1
	s.inv.built=true
	s.display.accepted=true
	var uid:String=s.inv.add("umbrella","store",50,"橱窗")
	check(uid!="" and s.display.place(s,uid,50,50,50,-15)=="","摆上原来那把伞")
	g._sync(true)
	g.show_page("vitrine")
	await process_frame
	if g.panel.page!="vitrine":
		check(false,"橱窗打开")
		return
	var at:=Cursor.Display.GLASS.get_center()
	await _over(at,Input.CURSOR_MOVE,"display")
	_pointer(at,true)
	await _over(at+Vector2(34,25),Input.CURSOR_DRAG,"display-hold",true)
	_pointer(at+Vector2(34,25),false)
	check(s.display.placements.has(uid),"拖动后仍然是同一把伞")
	g.panel.clear()

func _photo()->void:
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=8
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=8
	s.level=1
	s.feet=Vector2(305,615)
	g._sync(true)
	check(s.enter("trail")=="","夜探")
	var prop:Dictionary=Book.table("trail_stories").objects.desk
	s.harbor.trail.arrive(prop.segment)
	s.level=Layout.base(prop.segment)
	s.feet=Vector2(prop.x,765-150*s.level)
	g._sync(true)
	g.step(.01)
	g.interact("story_desk")
	await process_frame
	if g.panel.page!="field_detail":
		check(false,"打开现场实物")
		return
	var item=g.panel.get_child(0)
	var at:Vector2=item.get_global_transform()*item._stage.get_center()
	await _over(at,Input.CURSOR_MOVE,"photo")
	_pointer(at,true)
	await _over(at+Vector2(38,-7),Input.CURSOR_DRAG,"photo-hold",true)
	_pointer(at+Vector2(38,-7),false)
	check(not item._drag,"收手后停止转动")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	mouse=g.harbor_cursor
	if DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args():
		_dir=OS.get_environment("FOG_TRAIL_SHOTS")
		if _dir!="": DirAccess.make_dir_recursive_absolute(_dir)
	await process_frame
	await _book(false)
	var normal:=mouse.pixels
	await _book(true)
	check(mouse.pixels>=normal,"大字不缩小指针")
	await _goods()
	await _shop()
	await _batch()
	await _rack()
	await _launch()
	await _mail()
	await _window()
	await _photo()
	if _dir!="" and _proof:
		check(_proofs==PROOFS.size(),"二十处触点齐全")
		check(_proof.save_png(_dir.path_join("contacts.png"))==OK,"保存一比一实机裁片")
	g.panel.clear()
	g.audio.end_run()
	g.queue_free()
	await process_frame
	if DisplayServer.get_name()!="headless": check(Input.get_current_cursor_shape()==Input.CURSOR_ARROW,"退出恢复系统形状")
	print("Harbor cursor ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<40))
