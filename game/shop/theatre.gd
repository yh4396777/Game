extends RefCounted
## A single machine, whether on the bench, packed or sold. The noise is a
## mechanical cue, independent of the music selected or the installed voice.
const Device=preload("res://shop/device.gd")
const PRICE:=33
const PERIOD:=TAU*4./3.49
var uid:=""
var heard:=false
var aligned:=false
var studied:=false
var background:=false
var buyer:=""

func dump()->Dictionary:
	return {"uid":uid,"heard":heard,"aligned":aligned,"studied":studied,"background":background,"buyer":buyer}

func restore(data:Dictionary,s)->bool:
	if data.is_empty(): return true
	if not data.has_all(dump().keys()) or not data.uid is String or not data.buyer is String: return false
	for key in ["heard","aligned","studied","background"]:
		if not data[key] is bool: return false
		set(key,data[key])
	uid=data.uid
	buyer=data.buyer
	if uid=="": return not (heard or aligned or studied or background or s.foley.archive_click) and buyer==""
	if not s.inv.issued(uid) or (s.foley.archive_click and not heard): return false
	if s.bench.rack.has(uid) and s.bench.rack[uid].model!="record": return false
	return true

func acquire(s)->String:
	if not uid.is_empty(): return "只剩这一台。"
	if s.bench.rack.size()>=s.bench.RACK: return "先清出一个工位。"
	if not s.day.post(-PRICE,"采购","旧戏院 · 海燕","turntable",1): return "金币不足。"
	uid=s.inv.issue()
	s.bench.rack[uid]=Device.make({"kind":"turntable","id":uid,"q":67,"cost":PRICE,"origin":"银桥戏院 · 左侧台"})
	s.day.record("海燕唱机的盖子底下有张折起来的节目单。")
	return "已放在二楼手作台。"

func playable(s)->bool:
	var d:Dictionary=s.bench.rack.get(uid,{})
	return not d.is_empty() and Device.saleable(d) and Device.state(d).runs

func record(s)->String:
	if not heard or aligned or not playable(s) or s.foley.archive_click: return "先在工位听完整的四圈。"
	s.foley.archive_click=true
	s.day.record("第四圈的轻响已录下。拟音台多了一轨换幕声。")
	return "已剪进拟音带 · 换幕"

func study(s)->String:
	var d:Dictionary=s.bench.rack.get(uid,{})
	if d.is_empty() or d.parts.has("cover"): return "翻到背面，拆下背盖。"
	studied=true
	s.day.record("银桥戏院的节目单上写着：第四圈落幕。放映员杜师傅在找它。")
	return "「第四圈落幕」 · 退休放映员愿收原机"

func align_cue(s)->String:
	var d:Dictionary=s.bench.rack.get(uid,{})
	if d.is_empty() or d.parts.has("cover") or aligned or not heard: return "先试机听过第四圈，再打开背盖。"
	aligned=true
	background=false
	d.tests.clear()
	s.day.record("换幕销已复位。第四圈安安静静。")
	return "换幕销已校正。装回背盖，拧紧后再试机。"

func sell(s,collector:bool)->String:
	if not playable(s) or not heard or buyer!="": return "合好外壳，先试机。"
	var d:Dictionary=s.bench.rack[uid]
	if collector and (aligned or not studied): return "杜师傅只想要保留换幕声的那台。"
	if not collector and (not aligned or d.tests.is_empty()): return "舞厅要无杂声的唱机，校正后还得试一次。"
	buyer="退休放映员杜师傅" if collector else "桥南舞厅"
	var fee:=168 if collector else 96
	background=false
	d.holder=buyer
	s.bench.outside[uid]=d
	s.bench.rack.erase(uid)
	s.day.post(fee,"零售",buyer,"turntable",1,int(d.cost),fee)
	s.market.day_sales+=1
	s.day.record(buyer+"收走海燕唱机"+("。他把声音数到了第四圈。" if collector else "。今晚跳圆舞曲。"))
	return "%s  +%d G"%[buyer,fee]
