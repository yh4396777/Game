extends SceneTree
## Player text must stay separate from identity. Previewing a decision never spends a resource.
const Session=preload("res://core/session.gd")
const Copy=preload("res://tests/visible_copy.gd")
const Stock=preload("res://core/stock_text.gd")
const T=preload("res://ui/theme.gd")

var checks:=0
var failures:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,reason:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(reason)

func run()->void:
	# 相同操作换了长文案，仍要用同一套字形和度量。长句换行由所在页负责。
	for large in [false,true]:
		T.large=large
		var short:=T.button(root,"收好",Rect2(0,0,265,64),Callable(),true)
		var long:=T.button(root,"制作并装入背包",Rect2(0,0,265,64),Callable(),true)
		for b in [short,long]:
			check(b.get_theme_font("font")==T.story() and b.get_theme_font_size("font_size")==T.px(T.ACTION),"主操作字号不随字数变化")
			b.free()
	T.large=false
	# 自绘文本没有 Label 节点，补查界面中的字面量以及道具和来客原稿。
	var literal:=RegEx.create_from_string(r'"(?:[^"\\\n]|\\.)*"')
	var shrink:=RegEx.create_from_string(r"(?m)^\s*while [^\n]*get_string_size[^\n]*:\s*\w+\s*-=\s*1")
	for folder in ["res://ui","res://data"]:
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() not in ["gd","json"]: continue
			var path:String=folder.path_join(file)
			var source:=FileAccess.get_file_as_string(path)
			check(not source.is_empty(),path)
			if folder=="res://ui": check(not shrink.search(source),path+" 不能按单条文案缩字号")
			for match_text in literal.search_all(source):
				var value:String=match_text.get_string()
				if Copy.editorial(value): check(false,path+" "+value)
	var card:=Button.new()
	root.add_child(card)
	card.text="第 3 日　试收 93.6　预计明天到　2 天后取货　用测试笔查插头"
	card.set_meta("intent","sell/P00025")
	check(Copy.leak(root)=="","commands retain real identifiers")
	for field in ["text","tooltip_text","accessibility_name","accessibility_description"]:
		for value in ["P00025","旧灯 · R10256","来自 P00025-AB","unit_17","第 4 日到","第6日达","第 8 天交件","第 9 日完工",
				"玩家可以选择三条索","解锁条件已满足","本次测试通过","按你的要求添加了选项","不会重复扣费",
				"供 AI 测试","本趟未消耗的新物已退回","已按要求处理","这是本次改动的验收标准"]:
			card.set(field,value)
			check(Copy.leak(root)!="",field+" misses "+value)
		card.set(field,"")
	card.text="P00101"
	card.hide()
	check(Copy.leak(root)=="","hidden controls are not player text")
	card.free()
	for pair in [
		["城南旧货行 · fan_a","城南旧货行 · 南楼客房"],
		["港口配送 · #93","港口配送"],
		["回收站 · P00025 · R12345","回收站"],
		["拆下 P00025-AB\n原水 P10003","拆下 配件\n原水"],
		["PR30000 · 573-0914 · 93.6","PR30000 · 573-0914 · 93.6"]]:
		check(Stock.source(pair[0])==pair[1],"legacy source "+pair[0])
	check(T.money(0,true)=="0 G" and T.money(1250,true)=="+1,250 G" and T.money(-500)=="−500 G","cash directions")
	for temp in [9,10]:
		for ate in [false,true]:
			for drank in [false,true]:
				for doctor in [false,true]:
					var s=Session.new()
					var d=s.day
					var a=s.industry
					d.hour=22
					d.pressure=4
					d.temperature=temp
					if ate: s.inv.add("meal","kitchen",55,"厨房")
					if drank: s.inv.add("water","kitchen",55,"厨房")
					if doctor:
						a.crew.legend_doctor={"traits":[]}
						a.duty.doctor="legend_doctor"
					var uid:String=s.inv.add("medicine","shelf",50,"药坊")
					a.medicine=uid
					var expected:int=d.night_pressure(s.inv,a,ate,drank)
					check(d.night_pressure(s.inv,a,ate,drank)==expected and a.weekly_rescue==-1 and a.medicine==uid and s.inv.items.has(uid) and d.pressure==4,"repeated preview is read only")
					check(d.settle(s.inv,a)=="" and d.pressure==expected,"pressure preview agrees with settlement")
					check(s.inv.items.has(uid)!=(ate and drank),"medicine consumed only after a full meal")
					check((a.weekly_rescue==0)==(doctor and not (ate and drank)),"rescue consumed only when needed")
	print("UI contract %d checks, %d failed"%[checks,failures])
	quit(int(failures>0))
