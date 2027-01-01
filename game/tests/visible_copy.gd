extends RefCounted
## Check text presented by the actual visible tree. Intent, save data and
## signal arguments legitimately contain IDs and must never be sanitized.
static var pattern:RegEx
# 只查可读内容，保留手册、实体测试笔和设置菜单里的正常用语。
const INTERNAL:=[
	"按事件推进","重算曝光","供今晚结算","订单行已变更","当前不能操作",
	"物品状态已变化","已离开可操作范围","此项不可用","未知工序","未知配方",
	"仅供测试","调试模式","回归用例","测试流程","占位文案","TODO","FIXME",
	"按照你的要求修改","按你的要求添加","为了方便测试","供玩家","引导玩家","玩家可以",
	"玩家需要","玩家选择","玩家点击","点击后进入","进入下一流程","解锁条件","触发条件",
	"判定成功","成功判定","状态已更新","不会重复扣费","验证通过","测试通过",
	"玩家","按用户要求","按你的要求","根据你的反馈","你要求的","已按要求","AI 测试","AI测试",
	"验收标准","设计目标","仅供验证","本次改动","功能已实现","点击此按钮","交互闭环",
	"未消耗的新物","本趟新物","箱内物品已变化","不会重复结算","手动触发","流程结束",
	"内部模拟","战斗模拟","模拟事件","模拟受击","调试入口","调试按钮","测试入口","测试按钮","测试环境",
	"测试用例","测试用途","测试用的按钮","测试模式","内部测试","测试专用","仅供内部","自动化测试","手动注入","试验事件",
	"受击搬运","受击中断","预演结果","试装结果","试演结果","重播事件","事件回放","验证结果",
	"根据你的要求","按您要求","根据您的反馈","按照您的要求","根据用户","用户反馈","按反馈修改",
	"作为AI","作为 AI","作为语言模型","我已为你","你可以告诉我","如果你愿意，我可以","已为您修改",
	"如果需要，我可以","已完成修改","验收通过","面向玩家","根据设计文档","开发者模式","开发说明",
	"占位文本","示例文本","待实现","暂未实现","提示词","系统提示词","回归测试","脚本测试","待接入",
	"点击运行","点击模拟","模拟交付","模拟结算","点按模拟","模拟成交","切换测试数据","按钮文案","本次更新","预期结果","实际结果","测试失败"
]

# 单独当动作名才拦截。“搬运工”“这趟落空了”“近身回应”是人物、对话或按键说明。
const EVENTS:=["自己试","回应","行动","受击","搬运","受击搬运","搬空","落空","交锋","试演","推演","模拟","占位","点我","测试","调试","重放事件","强制成功","测试用","试算结果","强制结算","试运行"]
static var _flags:RegEx
static var _tags:RegEx
static var _format:RegEx
static var _space:RegEx
static var _simulation:RegEx

# 按钮可以没有字。只认内部命令，物品编号、回听一面唱片和正常交易意图照常通过。
static func simulation_command(intent:Variant)->bool:
	if not (intent is String or intent is StringName): return false
	if not _simulation:
		_simulation=RegEx.create_from_string(r"(?i)(?:^|/)(?:(?:trial|simulate|debug_menu|replay_event|mock_event|force_success|test_action|inject_event|debug|qa)(?:[:/]|$)|event:)")
	return _simulation.search(str(intent).strip_edges())!=null

static func review(root:Node,where:String,verify:Callable)->void:
	var issue:=leak(root)
	verify.call(issue.is_empty(),where+" 可见文字、操作与朗读 "+issue)

static func editorial(text:String)->bool:
	if text.is_empty(): return false
	if not _flags:
		var phrases:=PackedStringArray(INTERNAL)
		_flags=RegEx.create_from_string("(?i)"+("|".join(phrases))+r"|\b(?:debug mode|test only|acceptance test|mock data|placeholder text|as an ai|chatgpt|test fixture|dev only|simulate event|as a language model|test button|debug menu|developer only|mock event|test build|insert text here|lorem ipsum|prompt template|placeholder copy|your request|as requested)\b|(?:请|让我|我来)(?:按|根据)(?:你|您|用户)(?:的|给出)|(?:这是|下面是|以下是)(?:你|您)(?:要的|要求的)|(?:测试用)(?:入口|数据|物品|商品|角色|事件|界面|指令|工具栏)|(?:测试|调试|回归|验证|模拟)(?:专用|控制台|脚本|通道)")
		_tags=RegEx.create_from_string(r"(?m)^(?:[►▶·•▷▸→\s\d.、]+|\[[^\]]+\]\s*)*("+"|".join(EVENTS)+r")(?:[\s　/|＋+·]+(?:"+"|".join(EVENTS)+r"))*(?:[\s　·:：/|×]+\d+(?:\s*/\s*\d+)?)?(?:\s+\[[^\]]+\])?\s*$")
		_format=RegEx.create_from_string(r"(?i)\[/?(?:b|i|u|s|color|font|font_size|url|center|right|left)(?:=[^\]\n]*)?\]|[\x{200B}\x{200C}\x{200D}\x{FEFF}]")
		_space=RegEx.create_from_string(r"(?<=[\x{3400}-\x{9fff}])[ \t　\r\n]+(?=[\x{3400}-\x{9fff}])")
	var body:=text.strip_edges()
	if _flags.search(body)!=null or _tags.search(body)!=null: return true
	var plain:=_space.sub(_format.sub(body,"",true),"",true)
	return plain!=body and (_flags.search(plain)!=null or _tags.search(plain)!=null)

static func leak(root:Node)->String:
	if not pattern:
		# 保留今天、历史凭据、港口号码和频率，拦截内部编号以及混进玩家操作的绝对排期。
		pattern=RegEx.create_from_string(r"(?<![A-Za-z0-9_])(?:[PR]\d{5,}(?:-[A-Z]{2})?|unit_\d+|[a-z]{2,}(?:_[a-z0-9]+)+)(?![A-Za-z0-9_])|(?:原件|蓝图|订单|跟踪|手持物|登记|找不到|不存在|缺少|编号)\s*[「『“]?\s*[a-z][a-z0-9_-]{2,}\s*[」』”]|第\s*\d+\s*[日天]\s*(?:到|达|交件|交货|取货|送达|完工|可领|接单|开放|起停运)")
	if root is CanvasItem and not root.is_visible_in_tree(): return ""
	var parts:Array=[]
	if root is Label3D and root.is_visible_in_tree(): parts.append(root.text)
	if root is Window:
		if not root.visible: return ""
		parts.append(root.title)
		if root is AcceptDialog: parts.append(root.dialog_text)
		if root is PopupMenu:
			for i in root.item_count:
				if simulation_command(root.get_item_metadata(i)): return str(root.name)+" • 内部菜单"
				parts.append(root.get_item_text(i))
				parts.append(root.get_item_tooltip(i))
	if root is Control:
		if simulation_command(root.get_meta("intent","")):
			return str(root.name)+" • 内部操作 "+str(root.get_meta("intent"))
		parts.append_array([root.tooltip_text,root.accessibility_name,root.accessibility_description])
		if root is TabBar or root is TabContainer:
			for i in root.get_tab_count():
				if not root.is_tab_hidden(i):
					parts.append(root.get_tab_title(i))
					parts.append(root.get_tab_tooltip(i))
		if root is Label or root is Button or root is LinkButton: parts.append(root.text)
		if root is RichTextLabel: parts.append(root.get_parsed_text())
		if root is LineEdit or root is TextEdit: parts.append_array([root.placeholder_text,root.text])
		if root is OptionButton or root is ItemList:
			for i in root.item_count:
				if simulation_command(root.get_item_metadata(i)): return str(root.name)+" • 内部选项"
				parts.append(root.get_item_text(i))
				parts.append(root.get_item_tooltip(i))
	for text in parts:
		if text.is_empty(): continue
		if editorial(text): return str(root.name)+" • "+text.left(240)
		var found_id:=pattern.search(text)
		if found_id:
			# 许可原文的署名与路径含下划线。只认本机逐项排出的完整只读原文，标题、提示和朗读照查。
			if root is TextEdit and not root.editable and root.text==text and text==preload("res://ui/attribution.gd").body(): continue
			return str(root.name)+" • "+text.substr(maxi(0,found_id.get_start()-35),110)
	for child in root.get_children():
		var found:=leak(child)
		if found!="": return found
	return ""
