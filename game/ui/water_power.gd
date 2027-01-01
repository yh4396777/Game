extends RefCounted
## 同一张费用凭据只认眼前这台机器、这一批水和这张券。库存或供电变化要另看一次。
const Access=preload("res://ui/business_access.gd")
# 按下以后切到别的窗口，即使松开前已经回来，也不能把这一次算作交电。
class Contact extends Node:
	func _notification(what:int)->void:
		if what not in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]: return
		for b in get_parent().get_children():
			if not b is Button or b.disabled: continue
			var action:String=b.get_meta("intent","")
			if action.get_slice(":",0) in ["facility/verify","facility/charge","facility/test_rain","facility/boost"]:
				b.disabled=true
				b.disabled=false

var machine:Dictionary
var batch:Dictionary
var seen:Dictionary
var day:int
var cost:int
var energy:int
var affected:Array=[]
var coupon:Dictionary={}
var ticket:Dictionary={}

static func _affected(s,points:int)->Array:
	# 只报这次操作额外断电的冷柜，已经停着的不能算两次。
	if points==0 or points>s.power.energy: return []
	var chillers:Array=s.facilities.chillers()
	return chillers.slice(s.power.energy-points,s.power.energy)

func prepare(p,id:String,points:int)->void:
	var s=p.s
	machine=s.facilities.units[id]
	batch=machine.batch
	seen=machine.duplicate(true)
	cost=points
	energy=s.power.energy
	day=s.day.day
	affected=_affected(s,cost)
	var ids:Array=s.facilities.available(s,{"energy":1})
	if ids:
		coupon=s.inv.items[ids.front()]
		ticket=coupon.duplicate(true)
	p.card.set_meta("water_power",self)
	p.card.add_child(Contact.new())

func warning()->String:
	if cost>energy: return "还差 %d 点储能"%(cost-energy)
	if affected: return "今晚有 %d 台冷柜会停电。"%affected.size()
	return ""

func same_machine(s,id:String)->bool:
	if not s.facilities.near(s,id): return false
	var unit:Dictionary=s.facilities.units[id]
	return is_same(unit,machine) and is_same(batch,unit.batch) and seen==unit and day==s.day.day

func current(s,id:String,points:int)->bool:
	return same_machine(s,id) and points==cost and energy==s.power.energy and affected==_affected(s,points)

func same_ticket(s)->bool:
	if ticket.is_empty() or not is_same(s.inv.items.get(ticket.id),coupon) or ticket!=coupon: return false
	return ticket.id in s.facilities.available(s,{"energy":1})

static func allowed(g,param:String)->bool:
	var p=g.panel
	return not g.paused and not g.focus_lost and p.visible and p.page=="facilities" and p.card and Access.offered(p,"facility/"+param)
