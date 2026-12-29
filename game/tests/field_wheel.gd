extends "res://tests/trail_access.gd"
## 经过视口按下、移动、释放，包含中途取消、物件移动和同类武器。
const Keys=preload("res://ui/keymap.gd")
func send_key(code:Key,down:bool) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=down
	root.push_input(event,true)

func button_down(down:bool) -> void:
	var ev:=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_RIGHT
	ev.position=Vector2(800,450)
	ev.pressed=down
	root.push_input(ev,true)

func point(p:Vector2) -> void:
	var ev:=InputEventMouseMotion.new()
	ev.position=p
	ev.global_position=p
	root.push_input(ev,true)

func cart(kind:String) -> void:
	start(4)
	var s=g.s
	var t=s.harbor.trail
	var inv=s.inv
	var melee:=kind=="fire_axe"
	var id:=""
	if melee:
		place("mill_store",816,Sections.base("mill_store"))
		var box:String=t.current().bin
		for item in inv.list_at(box):
			if item.kind==kind: id=item.id
		approach(box)
		check(g.panel.pack and inv.field.concealed(id),"刚开箱时还没认出消防斧")
		for n in 300:
			if not g.panel.pack or not inv.field.concealed(id): break
			g.step(.1)
		check(g.panel.pack and not inv.field.concealed(id) and inv.items[id].loc==box,"翻找完斧头仍在原格")
		key(KEY_F)
		key(KEY_ESCAPE)
		check(id!="" and inv.items[id].loc=="bag" and inv.items[id].home==box,"现场取斧不自动装备")
	else:
		id=inv.add(kind,"bag",64,"兑换")
	var place_id:="mill_press"
	var next:="trail_mill_slag"
	var gate:Dictionary=t.gates(place_id)[next]
	place(place_id,gate.x,Sections.base(place_id))
	settle(72)
	send_key(KEY_1,true)
	key(KEY_UP if melee else KEY_RIGHT)
	send_key(KEY_1,false)
	check(inv.equipped.get("武器")==id,kind+" 换到手里")
	var wear:int=t.Routes.Gear.left(inv.items[id])
	if melee: await shot("cart-before")
	if not melee:
		key(KEY_K)
		check(not t.opened.has(gate.latch) and t.Routes.Gear.left(inv.items[id])==wear,"空枪不拆扣")
	var first:String=inv.add("pellet","bag",40,"弹盒")
	var last:String=inv.add("pellet","bag",40,"弹盒")
	check(first!="" and last!="","两发试射余量")
	key(KEY_K)
	key(KEY_K)
	check(t.opened.get(gate.latch)==t.Routes.BROKEN and not t.seen.has("mill_slag") and t.at=="mill_press","破坏不自动穿越")
	check(t.Routes.Gear.left(inv.items[id])==wear-1 and inv.items.has(last) and inv.items.has(first)==melee,"重复按键只扣一次")
	check(s.run.encounter.cycle==("chop" if melee else "shot"),"沿用手里的动作")
	restore_probe("破坏动作中途")
	if melee: await shot("cart-cut")
	var wrong:Dictionary=t.dump()
	wrong.opened[gate.latch]="bad"
	check(not t.restore(wrong),"拒绝未知卡扣状态")
	wrong=t.dump()
	wrong.seen.erase("mill_press")
	wrong.at="shop"
	check(not t.restore(wrong),"没去落料桥不能断扣")
	settle(55)
	key(KEY_E)
	check(t.at=="mill_slag" and t.opened.get(gate.latch)==t.Routes.BROKEN,"穿越后保留断口")
	restore_probe("破坏后借道")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	start(4)
	place("mill_hall",804,1)
	settle(390)
	var w=g.field_wheel
	var s=g.s
	var inv=s.inv
	var ax:String=inv.add("fire_axe","bag",63,"机厂")
	var gun:String=inv.add("slug_pistol","bag",76,"会所")
	var lamp:String=s.carried("flashlight").get("id","")
	if lamp=="": lamp=inv.add("flashlight","bag",50,"备品")
	var pellet:String=inv.add("pellet","bag",70,"弹匣")
	check(not [ax,gun,lamp,pellet].has(""),"实物放进背包")
	if failed: quit(1); return
	inv.items[gun].tune="sight"
	var before:Dictionary=inv.dump()
	key(KEY_1)
	check(not w.visible and before==inv.dump(),"轻触未选不换装")
	check(inv.equip(ax)=="","测试放回背包所需空间")
	var padding:Array[String]=[]
	for i in 30:
		var uid:String=inv.add("screw","bag",50,"填满包")
		if uid=="": break
		padding.append(uid)
	var full:Dictionary=inv.dump()
	send_key(KEY_1,true)
	key(KEY_LEFT)
	send_key(KEY_1,false)
	check(inv.dump()==full and inv.equipped.get("武器")==ax,"满包不能把斧头挤走或同时装备手电")
	for uid in padding: inv.remove(uid)
	check(inv.unequip("武器")=="","腾出空间后正常卸下")
	before=inv.dump()
	settle(240)
	var feet:Vector2=s.feet
	send_key(KEY_1,true)
	key(KEY_W)
	key(KEY_K)
	for i in 20: g.step(.02,1)
	check(w.visible and w.selected==0 and before==inv.dump() and feet==s.feet,"朝上预览，不移动、挥砍或换装")
	key(KEY_ESCAPE)
	send_key(KEY_1,false)
	check(not w.visible and not g.paused and before==inv.dump(),"取消不穿透暂停")
	send_key(KEY_1,true)
	key(KEY_UP)
	send_key(KEY_1,false)
	check(inv.equipped.get("武器")==ax and s.run.encounter.axe(s),"松键切斧")
	button_down(true)
	point(Vector2(956,450))
	check(w.visible and w.selected==1 and w._rounds>0 and w._detail.contains("远瞄镜"),"鼠标朝右预览镜具和余弹")
	if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--shots"):
		await process_frame
		await RenderingServer.frame_post_draw
		var path:=OS.get_environment("FOG_TRAIL_SHOTS")
		DirAccess.make_dir_recursive_absolute(path)
		check(root.get_texture().get_image().save_png(path+"/wheel.png")==OK,"轮盘截帧")
	button_down(false)
	check(inv.equipped.get("武器")==gun and s.run.encounter.armed(s) and inv.items[ax].loc=="bag","右键松开装备气枪")
	check(inv.items.has(pellet) and not inv.items[gun].has("uses_left"),"切枪不耗弹药或耐久")
	restore_probe("轮盘切枪")
	button_down(true)
	point(Vector2(655,450))
	point(Vector2(800,450))
	button_down(false)
	check(inv.equipped.get("武器")==gun,"回中心取消")
	check(Keys.rebind(KEY_1,KEY_N)=="","可改绑")
	send_key(KEY_N,true)
	key(KEY_A)
	send_key(KEY_N,false)
	check(inv.held==lamp and not inv.equipped.has("武器"),"键位改绑，手电转手持")
	Keys.restore({})
	send_key(KEY_1,true)
	key(KEY_DOWN)
	send_key(KEY_1,false)
	check(inv.held=="" and not inv.equipped.has("武器"),"收回工具")
	send_key(KEY_1,true)
	key(KEY_RIGHT)
	inv.remove(gun)
	send_key(KEY_1,false)
	check(not inv.equipped.has("武器") and not inv.items.has(gun),"移动后不生成替身")
	var other:String=inv.add("fire_axe","bag",52,"备用斧")
	send_key(KEY_1,true)
	key(KEY_W)
	key(KEY_TAB)
	send_key(KEY_1,false)
	check(inv.equipped.get("武器")==other and not g.panel.visible,"第二把不受第一把遮挡")
	inv.unequip("武器")
	inv.items[ax].uses_left=0
	send_key(KEY_1,true)
	key(KEY_UP)
	send_key(KEY_1,false)
	check(not inv.equipped.has("武器") and inv.items[ax].loc=="bag","损坏武器不替换")
	for kind in ["fire_axe","slug_pistol"]: await cart(kind)
	s=g.s
	inv=s.inv
	s.run.shaken=.24
	send_key(KEY_1,true)
	check(not w.visible,"硬直期间禁用")
	send_key(KEY_1,false)
	s.run.shaken=0.
	send_key(KEY_1,true)
	key(KEY_LEFT)
	g._background(true)
	send_key(KEY_1,false)
	check(not w.visible and inv.held=="","失焦放弃选择")
	g._background(false)
	print("Field wheel ",checks," checks, ",failed," failed")
	g.queue_free()
	await process_frame
	quit(int(failed>0))
