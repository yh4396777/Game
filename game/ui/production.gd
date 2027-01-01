extends RefCounted
## 只列亲手做过的单品。料和成品都过同一个柜，开工前再由设备核对实物。
const C=preload("res://shop/facility_catalog.gd")
const Slip=preload("res://ui/stock_slip.gd")

static func product(inv,line:String,spec:Dictionary) -> String:
	var name:=C.list_text(inv,spec.out)
	if line in ["fish_soup","soup"]:
		name=name.replace(" ×","（鱼） ×" if line=="fish_soup" else "（肉） ×")
	return name

static func draft(id:String,info:Dictionary)->String:
	return Slip.draft(id,info)

static func info_for(s,arg:String)->Dictionary:
	var id:=arg.get_slice(":",1)
	if arg.begins_with("auto:"):
		return s.facilities.auto_info(s,id,arg.get_slice(":",2),arg.get_slice(":",3),int(arg.get_slice(":",4)),arg.get_slice(":",5)=="1")
	return s.facilities.auto_info(s,id)

static func _cabinet(s,key:String)->String:
	if key=="kitchen": return s.inv.bin_name(key)+"　·　一楼"
	var u:Dictionary=s.facilities.units[key]
	return s.inv.bin_name(key)+"　·　"+C.room_name(u.level,u.x)

static func show(p,id:String,info:Dictionary)->void:
	var slip:=Slip.new()
	slip.lay(p,id,info,_cabinet(p.s,info.bin))

static func change(info:Dictionary,op:String,amount:int)->Dictionary:
	var next:=info.duplicate()
	match op:
		"recipe":
			if info.learned.size()<2 or abs(amount)!=1: return {}
			next.line=info.learned[posmod(info.learned.find(info.line)+amount,info.learned.size())]
			next.target=0
		"bin":
			if info.bins.size()<2 or abs(amount)!=1: return {}
			next.bin=info.bins[posmod(info.bins.find(info.bin)+amount,info.bins.size())]
			next.refuel=false
		"refuel":
			if not info.voucher and not info.refuel: return {}
			next.refuel=not info.refuel
		_: return {}
	return next
