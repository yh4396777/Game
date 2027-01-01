extends RefCounted
## A single machine, whether on the bench, packed or sold. The noise is a
## mechanical cue, independent of the music selected or the installed voice.
const Device=preload("res://shop/device.gd")
const Advice=preload("res://shop/transfer_advice.gd")
const PRICE:=33
const PERIOD:=TAU*4./3.49
const BENCH_X:=578
var uid:=""
var heard:=false
var aligned:=false
var studied:=false
var background:=false
var buyer:=""

# 谁在摊前听哪一台，只在这次交接里有效。退出或读档后必须再放给本人听。
class Trial:
	var item:Dictionary
	var quote:Dictionary
	var heard:=false

var _playing:Trial

func dump()->Dictionary:
	return {"uid":uid,"heard":heard,"aligned":aligned,"studied":studied,"background":background,"buyer":buyer}

func restore(data:Dictionary,s)->bool:
	_playing=null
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

func visitor(s)->String:
	if uid=="" or buyer!="" or not heard: return ""
	var item:Dictionary=s.inv.items.get(uid,{})
	if item.get("kind")!="turntable" or item.loc!="bag" or item.home!="" or s.inv.held==uid: return ""
	var d:Dictionary=item.get("device",{})
	if d.get("id")!=uid or not Device.saleable(d) or not Device.state(d).runs: return ""
	if aligned: return "steward" if d.tests else ""
	return "engineer" if studied else ""

func offer(s)->Dictionary:
	if not s.neighbours.at_cart(s) or not s.foley.delivered: return {}
	var why:=""
	if uid=="":
		if s.day.cash<PRICE: why="还差 %d G。"%(PRICE-s.day.cash)
		elif s.bench.rack.size()>=s.bench.RACK: why="楼上的工位满了。"
		else: why=s.inv.room_for("turntable","bag")
		return {"kind":"turntable","day":s.day.day,"amount":-PRICE,"dest":"bag","q":67,"why":why}
	var guest:=visitor(s)
	if guest=="": return {}
	var item:Dictionary=s.inv.items[uid]
	if item.get("order","")!="" or item.get("order_tags",[]) or s.trade.held_for(uid)!="":
		why="这台给客人留着。"
	return {"kind":"turntable","day":s.day.day,"amount":96 if aligned else 168,"guest":guest,
		"item":item.duplicate(true),"warning":Advice.warning(s,item),"why":why,"q":item.q}

func audition(s,quote:Dictionary)->Trial:
	if not quote or quote!=offer(s) or quote.amount<=0 or quote.why!="": return null
	_playing=Trial.new()
	_playing.item=s.inv.items[uid]
	_playing.quote=quote.duplicate(true)
	return _playing

func leave(trial:Trial)->void:
	if trial==_playing: _playing=null

func heard_four(s,trial:Trial,revolutions:float)->bool:
	if not trial or trial!=_playing: return false
	if not is_same(s.inv.items.get(uid),trial.item) or trial.quote!=offer(s):
		leave(trial)
		return false
	trial.heard=revolutions>=4.
	return trial.heard

func _acquire(s)->String:
	var id:String=s.inv.add("turntable","bag",67,"银桥戏院 · 左侧台")
	if not id: return "背包里得空出一块。"
	if not s.day.post(-PRICE,"采购","旧戏院 · 海燕","turntable",1):
		s.inv.remove(id)
		return "钱没带够。"
	uid=id
	var item:Dictionary=s.inv.items[id]
	item.cost=PRICE
	item.device=Device.make(item)
	s.day.record("在门口从老纪手上收了台海燕。银桥戏院左侧台的，搬上二楼听听。")
	return ""

func playable(s)->bool:
	var d:Dictionary=s.bench.rack.get(uid,{})
	return not d.is_empty() and Device.saleable(d) and Device.state(d).runs

func at_bench(s)->bool:
	return s.neighbours.theatre==self and s.level==2 and absf(s.feet.x-BENCH_X)<=47. and s.neighbours.closed_shop(s) and s.bench.available(s)

func record(s)->String:
	if not at_bench(s) or not heard or aligned or not playable(s) or s.foley.archive_click: return "先在工位听完整的四圈。"
	s.foley.archive_click=true
	s.day.record("第四圈的轻响已录下。拟音台多了一轨换幕声。")
	return "已剪进拟音带 · 换幕"

func study(s)->String:
	var d:Dictionary=s.bench.rack.get(uid,{})
	if not at_bench(s) or d.is_empty() or d.parts.has("cover"): return "翻到背面，拆下背盖。"
	if studied: return "杜师傅留的字。「第四圈，落幕。别磨掉那声响。」"
	studied=true
	s.day.record("银桥戏院的节目单上，放映员老杜写着「第四圈，落幕。别磨掉那声响。」")
	return "杜师傅留的字。「第四圈，落幕。别磨掉那声响。」"

func align_cue(s)->String:
	var d:Dictionary=s.bench.rack.get(uid,{})
	if not at_bench(s) or d.is_empty() or d.parts.has("cover") or aligned or not heard: return "先试机听过第四圈，再打开背盖。"
	aligned=true
	background=false
	d.tests.clear()
	s.day.record("换幕销已复位。第四圈安安静静。")
	return "换幕销已校正。装回背盖，拧紧后再试机。"

func exchange(s,quote:Dictionary,trial:Trial=null)->String:
	if not quote or quote!=offer(s) or quote.why!="": return "拿到摊前，再看一眼。"
	if quote.amount<0: return _acquire(s)
	if not trial or trial!=_playing or not trial.heard or not is_same(s.inv.items.get(uid),trial.item) or trial.quote!=quote: return "先放给我听一面。"
	leave(trial)
	var d:Dictionary=s.inv.items[uid].device
	var collector:bool=quote.guest=="engineer"
	buyer="退休放映员杜师傅" if collector else "桥南舞厅"
	var fee:int=quote.amount
	background=false
	d.holder=buyer
	s.bench.outside[uid]=d
	s.inv.remove(uid)
	s.day.post(fee,"零售",buyer,"turntable",1,int(d.cost),fee)
	s.market.day_sales+=1
	s.day.record(buyer+"收走了海燕唱机。"+("第四圈，轻响还在。" if collector else "严先生听到第四圈才点头。"))
	return ""
