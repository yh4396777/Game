extends RefCounted
## 旧货行只让试外面的开关。先听机子，选价后再开口。退出时机子仍归货主。
const Deal=preload("res://shop/radio_deal.gd")
const A=preload("res://ui/bench_draw.gd")
const T=preload("res://ui/theme.gd")
const LIST:="stock:0:radio"
const TEST:=LIST+":test"
const X:=971
const W:=554

static func back(g)->bool:
	var p=g.panel
	if not p.arg.begins_with(LIST+":"): return false
	var source:String=p.arg
	g.show_page("desk",LIST if source==TEST else TEST)
	var action:="desk_do/radio_test" if source==TEST else "desk/"+source
	for b in p._choices:
		if b.get_meta("intent","")==action: b.grab_focus()
	return true

static func _btn(p,title:String,intent:String,y:int,primary:=false)->Button:
	var b:Button=p._btn(title,intent,X,y,W,primary,71,T.px(22))
	A.focus(b,primary,true)
	return b

static func show(p)->void:
	var s=p.s
	var lot:=Deal.lot(s)
	var d:=Deal.machine(lot,"sample",lot.ask)
	var signal_row:=Deal.Device.listen(d,0)
	var part:String=p.arg.get_slice(":",3)
	p._area(0,0,1600,900)
	var c:Control=p.card
	c.set_meta("own_surface",true)
	var stage:=preload("res://world/bench_stage.gd").new()
	c.add_child(stage)
	d.view[3]=-75.
	stage.setup(s,d)
	stage.lit=signal_row.lit
	var ink:=Control.new()
	c.add_child(ink)
	ink.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ink.draw.connect(func():
		T.shade(ink,Rect2(796,-42,925,990),Vector2(.64,.49),.87)
		T.carbon(ink,Rect2(905,39,668,816),.99 if p.deep_ink else .9))
	A.legend(p,"旧磅房的收音机",X,73,W,70,30,A.CHALK,true)
	A.legend(p,"品质 %d　开价 %d G　现钱 %d G"%[lot.q,lot.ask,s.day.cash],X,149,W,55,20,A.FADED)
	A.legend(p,signal_row.text+"。",X,217,W,61,24)
	if part not in Deal.PARTS:
		A.legend(p,"「只让坏件的钱。再压，这台我就收回去了。」",X,296,W,142,22,A.CHALK,true)
		for i in Deal.PARTS.size():
			var slot:String=Deal.PARTS[i]
			var name:=Deal.Device.label("radio",slot)
			var cut:int=s.bench.OFFERS[slot][1]
			_btn(p,"扣掉%s钱　−%d G"%[name,cut],"desk/"+LIST+":"+slot,451+i*80)
		_btn(p,"放下","back",726).grab_focus()
		if signal_row.sound=="beep" and p.get_meta("radio_test",false):
			var speaker:=preload("res://world/bench_audio.gd").new()
			c.add_child(speaker)
			speaker.play_test("beep")
		if p.has_meta("radio_test"): p.remove_meta("radio_test")
	else:
		var pay:=Deal.price(s,part)
		var name:=Deal.Device.label("radio",part)
		A.legend(p,"「%s得换。%d G，卖吗？」"%[name,pay],X,315,W,105,22,A.CHALK,true)
		if s.day.cash<pay:
			A.legend(p,"还差 %d G。"%(pay-s.day.cash),X,441,W,100,22,T.RUST)
		else:
			A.legend(p,"成交后还剩 %d G。"%(s.day.cash-pay),X,427,W,100,22,A.FADED)
			_btn(p,"出价　%d G"%pay,"desk_do/haggle:"+Deal.ticket(s,part),636,true)
		_btn(p,"再想想","back",726).grab_focus()

static func commit(g,param:String)->void:
	var s=g.s
	var p=g.panel
	if not s.flow.modern or g.paused or g.focus_lost or not p.visible or p.page!="desk": return
	if not preload("res://ui/business_access.gd").offered(p,"desk_do/"+param) or not Deal.available(s): return
	if param=="radio_test":
		p.set_meta("radio_test",true)
		g.show_page("desk",TEST)
		return
	var ticket:=param.trim_prefix("haggle:")
	if p.arg!=LIST+":"+ticket.get_slice(":",0): return
	var err:=Deal.buy(s,ticket)
	if err!="":
		g.toast(err)
		return
	s.changed()
	g._sync()
	if s.bench.radio_refused==s.day.day:
		g.show_page("desk","stock")
		g.toast("「这价卖不了。明天再来吧。」货主收走了机子。")
	else:
		var id:String=s.bench.rack.keys().back()
		g.show_page("desk","rack:0:"+id)
		for b in p._choices:
			if b.get_meta("intent","")=="hands/"+id: b.grab_focus()
		g.audio.cue("coin")
		g.toast("「成交。」付了 %d G，收音机放上了工位。"%s.bench.rack[id].cost)
	g.checkpoint()
