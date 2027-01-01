extends SceneTree
## 用真实物品、碰铃与读档驱动画面。独立节点不发声，不写玩家存档。
const Life = preload("res://world/street_life.gd")
const Session = preload("res://core/session.gd")
const Content = preload("res://core/content.gd")
const Food = preload("res://pack/consumables.gd")
const BG = preload("res://art/street.png")
var checks := 0
var failed := 0
var s
var cat := Life.new()
var bell: Dictionary = Content.table("trail_stories").objects.cat

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failed += 1
	push_error(label)

func _at(place: String, x: float) -> void:
	s.harbor.trail.arrive(place)
	s.level = Life.Layout.base(place)
	s.feet = Vector2(x,765-150*s.level)
	cat.bind(s)

func _walk(seconds: float, speed := 0., quiet := false) -> void:
	for n in roundi(seconds*60):
		s.feet.x = clampf(s.feet.x+speed/60.,245.,1405.)
		cat.frame(1./60.,s.feet,quiet)

func _meet() -> void:
	_at("shop",780)
	check(cat.visible and cat.mood=="rest" and cat.position.y==615.,"门外同层歇脚")
	var start := cat.position
	_walk(.3)
	check(cat.position == start,"远处不跟随")
	_walk(1.1,332.)
	check(cat.mood=="flee" and cat.position.x>start.x,"跑近时避让")
	await shot("flee")
	_walk(.43)
	check(cat.mood=="watch" and cat._look<0. and cat.position.x<=Life.RIGHT,"退到街边回头")
	_at("fish",395.)
	var x := cat.position.x
	_walk(.35,40.,true)
	check(cat.mood=="follow" and cat.position.x<x,"放轻脚接近鱼行的猫")
	var here := cat.position
	cat.bind(s)
	check(cat.position==here and cat.mood=="follow","场景刷新没有重新站位")
	_at("laundry",935.)
	s.feet.y -= 150.
	_walk(1.,80.)
	check(cat.mood=="rest" and cat.position.x==Life.REST.laundry,"上层脚步不会惊走下层的猫")
	_at("chain",745.)
	check(cat.visible and cat.position.y==765.,"起锚机下层")
	s.harbor.trail.road = {"line":0,"index":10}
	cat.bind(s)
	check(not cat.visible,"长街不复制店前的猫")
	s.harbor.trail.road.clear()
	_at("pump",798.)
	check(not cat.visible,"泵房没有猫")

func _smell() -> void:
	_at("fish",820.)
	var hidden: String = s.inv.add("fish","trail_box_fish",50,"测试鱼行")
	check(hidden!="" and not s.harbor.trail.stories.fresh_fish(s),"箱里的鱼不引猫")
	s.inv.remove(hidden)
	var id: String = s.inv.add("fish","bag",50,"测试随身鱼")
	check(id!="" and s.harbor.trail.stories.fresh_fish(s),"只认随身鲜鱼")
	if id=="": return
	var before: Dictionary = s.inv.dump()
	_walk(3.1)
	check(cat.mood=="sniff" and absf(cat.position.x-s.feet.x)<56.,"猫走近闻鱼")
	check(before==s.inv.dump(),"不会偷吃或复制")
	await shot("sniff")
	s.inv.items[id].age = Food.LIFE
	_walk(.5)
	check(not cat._fish and cat.mood!="sniff","变质后不再追着闻")
	s.inv.items[id].age = 0
	_at("shop",bell.x)
	var st = s.harbor.trail.stories
	check(st.interact(s,"story_cat")==bell.fish_before and st.read.is_empty(),"鱼不会跳过捷径前置")
	s.inv.remove(id)

func _ring() -> void:
	var trail = s.harbor.trail
	var st = trail.stories
	_at("pump",900.)
	_at("shop",bell.x-115.)
	var count: int = st.bell_count
	var saved: Dictionary = trail.dump()
	check(st.interact(s,"story_cat")=="" and st.bell_count==count,"隔空触碰不会惊动猫")
	s.feet.x = bell.x-42.
	check(st.interact(s,"story_cat")==bell.before and saved==trail.dump(),"缺铃舌时只留下临时动作")
	cat.bind(s)
	_walk(.3,0.,true)
	check(cat._call>0. and cat.position.x<Life.REST.shop,"碰钝铃后转身探看")
	for edge in trail.EDGES:
		if edge.latch!="":
			trail.arrive(edge.a)
			trail.cross("trail_"+edge.b)
	trail.arrive("shop")
	s.feet.x = bell.x
	check(st.interact(s,"story_cat")==bell.line and st.read.has("cat"),"四闩后交还铃舌")
	cat.bind(s)
	_walk(.05)
	check(cat.mood=="carry","口衔铃舌")
	await shot("carry")
	_walk(.52)
	check(cat.mood=="offer","放在脚边")
	var span: float = absf(bell.x-trail.HOME_X)
	_walk(2.+span/182.)
	check(not cat.visible and cat.mood=="inside" and cat.position.x==trail.HOME_X,"跑回店内 %s %s" % [cat.mood,cat.position])
	check(st.interact(s,"story_cat")==bell.after,"重访可再唤回")
	_walk(2.+span/99.)
	check(cat.visible and cat.mood=="wait","重访不重复交付 %s %s" % [cat.mood,cat.position])
	var restored = Session.new()
	check(restored.restore(JSON.parse_string(JSON.stringify(s.dump()))),"读档")
	cat.bind(restored)
	cat.frame(.01,restored.feet,false)
	check(cat._known and cat._bell==0 and cat.mood not in ["offer","carry","home"],"读档无铃声残留")

func shot(label: String) -> void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	var folder := ProjectSettings.globalize_path("res://../build/trail-map").simplify_path()
	DirAccess.make_dir_recursive_absolute(folder)
	root.canvas_transform = Transform2D(0.,Vector2(4,4),0.,Vector2(800,505)-cat.position*4.)
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join("cat-"+label+".png"))==OK,"保存动作 "+label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var bg := Node2D.new()
	bg.draw.connect(func(): bg.draw_texture_rect(BG,Rect2(0,-127,1672,941),false,Color("8d9ba1")))
	root.add_child(bg)
	root.add_child(cat)
	s = Session.new()
	s.start(7721)
	s.day.hour = 18
	s.day.shop = "closed"
	preload("res://tests/trading_fixture.gd").prepare(s)
	check(s.enter("trail")=="" and s.harbor.roaming,"真实夜探入口")
	await _meet()
	await _smell()
	await _ring()
	print("Street life: %d checks, %d failed" % [checks,failed])
	quit(int(failed>0))
