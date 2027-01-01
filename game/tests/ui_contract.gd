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

# 注释、测试本身和开发日志不在这条路径上。两类引号、转义符、表项、手绘文字均检查。
var _literal:=RegEx.create_from_string("(?m)#[^\\n]*|\"((?:[^\"\\\\\\n]|\\\\.)*)\"|'((?:[^'\\\\\\n]|\\\\.)*)'")
var _shrink:=RegEx.create_from_string(r"(?m)^\s*while [^\n]*get_string_size[^\n]*:\s*\w+\s*-=\s*1")
var _event:=RegEx.create_from_string(r"^(?:trial(?:\:.*)?|manual|event\:.*|simulate|debug_menu|replay_event)$")
var _files:=0

func _source(folder:String)->void:
	for name in DirAccess.get_directories_at(folder):
		if name.begins_with(".") or name=="tests": continue
		_source(folder.path_join(name))
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() not in ["gd","json","tscn","tres","csv","po"]: continue
		var path:=folder.path_join(file)
		var source:=FileAccess.get_file_as_string(path)
		_files+=1
		check(not source.is_empty(),path)
		if path.begins_with("res://ui/"): check(not _shrink.search(source),path+" 不能按单条文案缩字号")
		if file.get_extension() in ["csv","po"]:
			for line in source.split("\n",false):
				if not line.begins_with("#") and Copy.editorial(line): check(false,path+" "+line)
			continue
		for message in _violations(source,path):
			check(false,message)

# 在源码里同时查单个词、直接拼接的词句和读屏内容。含变量的拼句还要在实机里查最终文本。
func _violations(source:String,path:String)->Array[String]:
	var errors:Array[String]=[]
	var previous:=-1
	var joined:=""
	var script:=path.get_extension()=="gd"
	for token in _literal.search_all(source):
		if token.get_string().begins_with("#"): continue
		var part:String=token.get_string().substr(1,token.get_string().length()-2)
		if "\\" in part: part=part.c_unescape()
		var reason:=""
		var value:=part
		var continuing:bool=script and previous>=0 and source.substr(previous,token.get_start()-previous).replace("\\\n","").strip_edges()=="+"
		if continuing: joined+=part
		else: joined=part
		previous=token.get_end()
		if part.begins_with("res://tests/") or joined.begins_with("res://tests/"): reason="运行文件引用测试目录"
		elif path.begins_with("res://ui/record_") and (_event.search(part) or continuing and _event.search(joined)): reason="工坊接回了模拟事件"
		# 只查已发生的柜台试音，不能把这条线索接成可点的命令。
		elif part=="trial:foley" and source.left(token.get_start()).ends_with(".clues.has("): continue
		elif path.begins_with("res://ui/") and (Copy.simulation_command(part) or continuing and Copy.simulation_command(joined)): reason="界面调用模拟操作"
		# 只放行数据校验器的诊断，实际送入控件或读屏仍拦。
		elif path=="res://story/story_schema.gd" and part=="需要触发条件或谈话": continue
		elif Copy.editorial(part): reason="内部文字"
		elif continuing and Copy.editorial(joined):
			reason="拼成内部文字"
			value=joined
		if reason!="":
			var where:=source.left(token.get_start()).count("\n")+1
			errors.append("%s:%d %s %s"%[path,where,reason,value])
	return errors

func _export_filters()->void:
	var config:=ConfigFile.new()
	check(config.load("res://export_presets.cfg")==OK,"读取发行设置")
	var count:=0
	for section in config.get_sections():
		if not section.begins_with("preset.") or section.ends_with(".options"): continue
		count+=1
		var excluded:=str(config.get_value(section,"exclude_filter","")).split(",")
		check("tests/*" in excluded,section+" 不得随包携带试玩脚本、模拟操作和测试文本")
	check(count>=2,"网页和 Windows 都检查")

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
	var workbench:="res://ui/record_probe.gd"
	for line in ['draw_string(font,pos,"按你" + "的要" + "求修改")', 'b.text="测" + "试"', "key = 'ev' + 'ent:move'",'load("res://" + "tests/t.gd")', 'title="照相\\n" + "重放" + "事件"']:
		check(not _violations(line,workbench).is_empty(),"查合并后的文字和事件 "+line)
	for line in ['# b.text="内部测试"', 'name="测" + "试笔"', "words = ['按你','的要求']", 'text="这趟落空了。"']:
		check(_violations(line,workbench).is_empty(),"不把注释、分开的词句和工具当成内部按钮 "+line)
	for line in ['button.set_meta("intent","desk/" + "debug_menu")', 'b.set_meta("intent","trial:foley")','ink="按你[b]的要求[/b]添加"','tip="回　应"','paper="0711  /  Acceptance test"']:
		check(not _violations(line,"res://ui/other.gd").is_empty(),"独立绘制或换个页面仍拦截 "+line)
	check(_violations('s.trade.clues.has("trial:foley")',"res://ui/foley.gd").is_empty(),"柜台试过声音是一条真实的经历")
	_source("res://")
	_export_filters()
	check(_files>300,"覆盖运行脚本、物件、对话、手绘文字和存档原料")
	print("Player text review: ",_files," source files")
	var card:=Button.new()
	root.add_child(card)
	card.text="第 3 日　试收 93.6　预计明天到　2 天后取货　用测试笔查插头"
	card.set_meta("intent","sell/P00025")
	check(Copy.leak(root)=="","commands retain real identifiers")
	card.text=""
	for command in ["trial", "desk/trial:1", "event:hit", "debug_menu", "book/replay_event", "qa:fast"]:
		card.set_meta("intent",command)
		check(Copy.leak(root)!="","只留图案也不能调用内部操作 "+command)
	card.set_meta("intent","buy/test_cell")
	check(Copy.leak(root)=="","检测电池的货号不是测试操作")
	for field in ["text","tooltip_text","accessibility_name","accessibility_description"]:
		for value in ["P00025","旧灯 · R10256","来自 P00025-AB","unit_17","第 4 日到","第6日达","第 8 天交件","第 9 日完工",
				"玩家可以选择三条索","解锁条件已满足","本次测试通过","按你的要求添加了选项","不会重复扣费",
				"供 AI 测试","本趟未消耗的新物已退回","已按要求处理","这是本次改动的验收标准",
				"回应","1   行动","受击","受击搬运","落空","搬运","自己试","交锋","内部模拟","测试模式",
				"受\u200b击", "测\n试模式","[b]行[/b]动", "根据你\n的反馈", "As requested, I've changed the text.",
				"模拟事件","测试用物品","试演 · 1","自己试　2 / 3","按你的要求已改好","点按模拟交付","旧衣\n重放事件 · 3","请按用户的要求做",
				"缺少追踪中的蓝图『drying_rack_missing』","原件『shades』缺少登记","订单『missing-contract』不存在","根据用户反馈增加入口","作为 AI，我已为你调整","As an AI, I can help","调试入口"]:
			card.set(field,value)
			check(Copy.leak(root)!="",field+" misses "+value)
		card.set(field,"")
	card.text="P00101"
	card.hide()
	check(Copy.leak(root)=="","hidden controls are not player text")
	card.show()
	card.disabled=true
	check(Copy.leak(root)!="","刚显示、尚不可点的操作也检查")
	card.text="码头搬运工　近身回应　测试笔　测试用电笔　夜班试铃测试用时　试铃　今天白跑一趟，扑了个空。"
	check(Copy.leak(root)=="","不误伤人名、正当工具和按键说明")
	card.free()
	for tabs in [TabBar.new(),TabContainer.new()]:
		root.add_child(tabs)
		if tabs is TabBar: tabs.add_tab("存根")
		else: tabs.add_child(Control.new())
		tabs.set_tab_tooltip(0,"试演 · 1")
		check(Copy.leak(root)!="","页签悬停也查")
		tabs.set_tab_tooltip(0,"")
		tabs.set_tab_title(0,"点按模拟交付")
		check(Copy.leak(root)!="","页签标题也查")
		tabs.free()
	for extra in [LineEdit.new(),TextEdit.new(),RichTextLabel.new(),ItemList.new(),OptionButton.new(),LinkButton.new()]:
		root.add_child(extra)
		if extra is LineEdit or extra is TextEdit: extra.placeholder_text="按你的要求"
		elif extra is ItemList or extra is OptionButton:
			extra.add_item("旧衣")
			extra.set_item_metadata(0,"mock_event:hit")
			check(Copy.leak(root)!="","条目命令也查")
			extra.set_item_metadata(0,"sell/test_cell")
			extra.add_item("回归测试")
		elif extra is RichTextLabel:
			extra.bbcode_enabled=true
			extra.text="[b]自己[/b]试"
		else: extra.text="事件回放"
		check(Copy.leak(root)!="",extra.get_class()+" 文案或悬停漏查")
		if extra is LineEdit or extra is TextEdit:
			extra.placeholder_text=""
			extra.text="模拟受击"
			check(Copy.leak(root)!="",extra.get_class()+" 预填正文也查")
		extra.free()
	var print_on_box:=Label3D.new()
	root.add_child(print_on_box)
	print_on_box.text="Developer only"
	check(Copy.leak(root)!="","立体场景上的招牌也是交付界面")
	print_on_box.text="BELL TEST"
	check(Copy.leak(root)=="","现场试铃不误拦")
	print_on_box.free()
	var license_text:=TextEdit.new()
	license_text.editable=false
	root.add_child(license_text)
	license_text.text=preload("res://ui/attribution.gd").body()
	check(Copy.leak(root)=="" and "Godot Engine contributors" in license_text.text and not '"parts": [' in license_text.text,"保留署名和原始许可，不给人看内部字典")
	license_text.text+="\nunit_219"
	check(Copy.leak(root)!="","只读正文夹带游戏编号照样拦")
	license_text.text=preload("res://ui/attribution.gd").body()
	license_text.accessibility_description="回归测试"
	check(Copy.leak(root)!="","许可栏朗读仍检查")
	license_text.free()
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
