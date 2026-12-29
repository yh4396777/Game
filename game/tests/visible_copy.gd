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
	"未消耗的新物","本趟新物","箱内物品已变化","不会重复结算","手动触发","流程结束"
]

static func editorial(text:String)->bool:
	for phrase in INTERNAL:
		if phrase in text: return true
	return false

static func leak(root:Node)->String:
	if not pattern:
		# 保留今天、历史凭据、港口号码和频率，拦截内部编号以及混进玩家操作的绝对排期。
		pattern=RegEx.create_from_string(r"(?<![A-Za-z0-9_])(?:[PR]\d{5,}(?:-[A-Z]{2})?|unit_\d+)(?![A-Za-z0-9_])|第\s*\d+\s*[日天]\s*(?:到|达|交件|交货|取货|送达|完工|可领|接单|开放|起停运)")
	if root is CanvasItem and not root.is_visible_in_tree(): return ""
	if root is Control:
		var parts:=[root.tooltip_text,root.accessibility_name,root.accessibility_description]
		if root is Label or root is Button or root is RichTextLabel: parts.append(root.text)
		for text in parts:
			if text.is_empty(): continue
			if pattern.search(text): return str(root.name)+" • "+text
			if editorial(text): return str(root.name)+" • "+text
	for child in root.get_children():
		var found:=leak(child)
		if found!="": return found
	return ""
