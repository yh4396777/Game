extends RefCounted
## 只列亲手做过的单品。料和成品都过同一个柜，开工前再由设备核对实物。
const C=preload("res://shop/facility_catalog.gd")
const T=preload("res://ui/theme.gd")
const L=preload("res://ui/ledger.gd")
const Goods=preload("res://pack/consumables.gd")

static func product(inv,line:String,spec:Dictionary) -> String:
	var name:=C.list_text(inv,spec.out)
	if line in ["fish_soup","soup"]:
		name=name.replace(" ×","（鱼） ×" if line=="fish_soup" else "（肉） ×")
	return name

# 每一小排对应一批，预览与完工托盘共用实物和计数。
static func bundles(p,out:Dictionary,lots:int,x:int,y:int,width:int,side:int) -> void:
	var kind:String=out.keys()[0]
	var each:=int(out[kind]/lots)
	var gap:=int(side*.35)
	var pitch:=mini(int(side*.82),floori(float(width-side*lots-gap*(lots-1))/maxi(1,(each-1)*lots)))
	var span:=side+(each-1)*pitch
	var start:=x+floori((width-(span+gap)*lots+gap)*.5)
	for lot in lots:
		for index in each:
			p._icon(kind,start+lot*(span+gap)+index*pitch,y-(index%2)*3,side)

static func draft(id:String,info:Dictionary)->String:
	return "auto:%s:%s:%s:%d:%d"%[id,info.line,info.bin,info.limit,int(info.refuel)]

static func info_for(s,arg:String)->Dictionary:
	var id:=arg.get_slice(":",1)
	if arg.begins_with("auto:"):
		return s.facilities.auto_info(s,id,arg.get_slice(":",2),arg.get_slice(":",3),int(arg.get_slice(":",4)),arg.get_slice(":",5)=="1")
	return s.facilities.auto_info(s,id)

static func _pair(p,topic:String,id:String,x:int,y:int,width:int)->void:
	for i in 2:
		var b:Button=p._btn("‹" if not i else "›","facility/"+topic+":"+id+":"+str(i*2-1),x+(width-70)*i,y,70,false,62,T.px(30))
		b.accessibility_name=("上一个" if not i else "下一个")+("配方" if topic=="recipe" else "储物柜")

static func _cabinet(s,key:String)->String:
	if key=="kitchen": return s.inv.bin_name(key)+"　·　一楼"
	var u:Dictionary=s.facilities.units[key]
	return s.inv.bin_name(key)+"　·　"+C.room_name(u.level,u.x)

static func _shared(s,id:String,info:Dictionary,spec:Dictionary)->String:
	var f=s.facilities
	for other in f.production.links:
		if other==id: continue
		var linked:Dictionary=f.production.links[other]
		if linked.bin!=info.bin: continue
		var recipe:=C.machine_recipe(f.units[other],linked.line)
		var makes:String=recipe.out.keys()[0]
		if spec.need.has(makes):
			return "%s做好的%s可在这里接着用。"%[f.units[other].name,C.material_name(s.inv,makes)]
		var kind:String=spec.out.keys()[0]
		if recipe.need.has(kind):
			return "成品入柜后，%s可接着用。"%f.units[other].name
	for kind in spec.need:
		if kind in Goods.NIGHTS: return "先用快过期的存货。"
	return ""

static func show(p,id:String,info:Dictionary)->void:
	var s=p.s
	var f=s.facilities
	var u:Dictionary=f.units[id]
	var active:bool=info.active
	var spec:=C.machine_recipe(u,info.line,info.lots)
	var capacity:=C.lot_capacity(u,info.line)
	var w:=1100 if p.large_type else 918
	var wide:=w-92
	var line:String=info.line
	var bin:String=info.bin
	p._card("自动补货　·　"+u.name,w,788)
	p.card.set_meta("production_offer",info)
	p._icon(spec.out.keys()[0],55,104,68)
	var name:=product(s.inv,line,spec)
	if not active and info.learned.size()>1: _pair(p,"recipe",id,142,108,w-190)
	var duration:="%d 晚"%spec.days if spec.days else "即时完成"
	if capacity>1: duration="%d 批 · "%info.lots+duration
	p._label(name+"　·　"+duration,224,105,w-359,66,T.px(22)).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var need:=C.list_text(s.inv,spec.need)
	p._label("用料　"+need,48,183,wide-185,54,T.px(18),T.SOFT)
	p._label("共耗 1 点储能",w-238,183,186,54,T.px(18),T.GOLD).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	p._line(245)
	p._label("取料和放货",48,258,184,58,T.px(19),T.SOFT)
	p._label(_cabinet(s,bin),312,257,w-452,60,T.px(20)).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if not active and info.bins.size()>1: _pair(p,"bin",id,230,256,w-276)
	p._label("柜内已有 %d 件"%info.stock,48,332,268,55,T.px(19),T.SOFT)
	if active:
		p._label("补到 %d 件"%info.target,314,332,w-451,55,T.px(22),T.MINT).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	else:
		var step:=floori((w-340.)/info.max)
		for n in range(1,info.max+1):
			var b:Button=p._btn("补到 %d 件"%(n*info.amount),"facility/target:%s:%d"%[id,n],294+(n-1)*step,328,step-6,false,60,T.px(19))
			L.mark(b,n==info.limit)
			if n==info.limit: b.set_meta("entry",true)
	var advice:=_shared(s,id,info,spec)
	p._label(advice,48,399,wide,50,T.px(18),T.SOFT)
	p._line(459)
	var status:String=info.reason if info.reason!="" else info.status
	p._label(status,48,468,wide,54,T.px(21),T.RUST if info.reason!="" else T.MINT)
	var notice:="早上收货，缺一整批再补。"
	if capacity>1: notice="早上收货，最多同做 %d 批。"%mini(info.limit,capacity)
	if active and u.batch: notice="停用不退料，做完要到机器旁取货。"
	if spec.need.has("water"): notice+="\n先留 %d mL 饮水，不动自留和标记的货。"%s.body.WATER
	elif spec.need.has("meal"): notice+="\n留一份口粮，不动自留和标记的货。"
	else: notice+="　不动自留和标记的货。"
	p._paragraph(notice,48,530,wide,86,T.px(18),T.SOFT)
	var refuel:="缺电时用本柜能源券　·　1 张换 5 点"
	if active:
		p._label(refuel if info.refuel else "没电就停，充电后再做",48,615,wide,53,T.px(18),T.SOFT)
	else:
		var toggle:Button=p._btn("　　 "+refuel,"facility/refuel:"+id,40,611,wide+12,false,55,T.px(18))
		toggle.alignment=HORIZONTAL_ALIGNMENT_LEFT
		toggle.accessibility_name=refuel+("，已开启" if info.refuel else "，未开启")
		toggle.draw.connect(func():
			var tone:=T.MINT if info.refuel else T.SOFT
			toggle.draw_rect(Rect2(10,17,20,20),tone,false,1.6)
			if info.refuel:
				toggle.draw_polyline(PackedVector2Array([Vector2(14,27),Vector2(19,32),Vector2(27,21)]),tone,2.4,true))
	p._label("储能剩 %d 点"%s.power.energy,48,690,201,63,T.px(18),T.GOLD)
	if f.available(s,{"energy":1}):
		p._btn("用 1 张能源券  +5","facility/charge:"+id,243,690,299,false,62,T.px(18))
	elif active and not f.roof_station:
		var go:Button=p._btn("去柜边","facility/bin_walk:"+id,248,690,228,true,62,T.px(20))
		go.set_meta("entry",true)
	var intent:="facility/"+("auto_stop:" if active else "auto_set:")+id
	var action:Button=p._btn("停止自动补货" if active else "开启自动补货",intent,w-313,690,261,not active,62,T.px(21))
	action.disabled=info.reason!=""
	if active:
		for b in p.card.get_children():
			if b.get_meta("intent","")=="back": b.grab_focus()

static func change(info:Dictionary,op:String,amount:int)->Dictionary:
	var next:=info.duplicate()
	match op:
		"recipe":
			if info.learned.size()<2 or abs(amount)!=1: return {}
			next.line=info.learned[posmod(info.learned.find(info.line)+amount,info.learned.size())]
			next.limit=1
		"bin":
			if info.bins.size()<2 or abs(amount)!=1: return {}
			next.bin=info.bins[posmod(info.bins.find(info.bin)+amount,info.bins.size())]
		"target":
			if amount<1 or amount>info.max: return {}
			next.limit=amount
		"refuel": next.refuel=not info.refuel
		_: return {}
	return next
