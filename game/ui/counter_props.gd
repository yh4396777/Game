extends RefCounted
## 同一套柜面实物用于拿货、收款和找零。画面只读已结算的快照。
const Sheet=preload("res://art/shop_trade.png")
const T=preload("res://ui/theme.gd")
const Goods=preload("res://ui/till_goods.gd")
const PIECES:={
	"closed":Rect2(16,96,476,166), "open":Rect2(527,21,480,301), "till":Rect2(1052,15,461,311),
	"cash":Rect2(10,346,485,329), "bundle":Rect2(520,390,482,252), "radio":Rect2(1031,351,500,320),
	"glass":Rect2(18,729,481,249), "bread":Rect2(521,692,467,312), "cart":Rect2(1028,691,500,319)
}

static func paint(c:CanvasItem,key:String,r:Rect2,tint:=Color.WHITE)->void:
	c.draw_texture_rect_region(Sheet,r,PIECES[key],tint)

static func grounded(c:CanvasItem,key:String,r:Rect2,tint:=Color.WHITE)->void:
	shadow(c,Vector2(r.get_center().x,r.end.y-5.),r.size.x)
	paint(c,key,r,tint)

static func shadow(c:CanvasItem,foot:Vector2,width:float)->void:
	c.draw_set_transform(foot,0.,Vector2(1,.15))
	for j in 5: c.draw_circle(Vector2.ZERO,width*(.59-.08*j),Color("08090948"))
	c.draw_set_transform(Vector2.ZERO,0.)

static func caption(c:CanvasItem,body:String,mid:Vector2,width:float,px:=20,tone:=T.PAPER)->void:
	var pt:=T.px(px)
	var lines:=preload("res://ui/reading.gd").rows(body,width-42,pt,T.FONT)
	var h:float=(pt+10)*lines.size()+16
	var base:=Vector2(mid.x-width*.5,mid.y-h*.5)
	T.carbon(c,Rect2(base,Vector2(width,h)),.975)
	for i in lines.size():
		c.draw_string(T.FONT,base+Vector2(18,pt+7+(pt+10)*i),lines[i],HORIZONTAL_ALIGNMENT_CENTER,width-36,pt,tone)

static func tender(total:int,budget:int)->int:
	# 客人优先用手上的整票；不足整票则照报价数清零钱。
	if total<=0: return 0
	return mini(maxi(total,budget),ceili(total/10.)*10)

var parcels:Array=[]
var amount:=0
var given:=0
var elapsed:=0.
const DURATION:=1.04

func begin(kinds:Array,paid:int,handed:int)->void:
	parcels=kinds.duplicate()
	amount=paid
	given=handed
	elapsed=0.

func advance(dt:float)->float:
	var t:=minf(dt,DURATION-elapsed) if amount else 0.
	elapsed+=t
	return dt-t

func reaching()->float:
	if not amount or T.reduced: return 0.
	return smoothstep(.01,.22,elapsed)*(1.-smoothstep(.33,.43,elapsed))*.67+smoothstep(.43,.64,elapsed)*(1.-smoothstep(.8,1.01,elapsed))

func draw(c:CanvasItem,x:float)->void:
	if not amount or elapsed>=DURATION: return
	var t:=elapsed
	if T.reduced: t=.45
	var pay:=amount>0
	var to_guest:=smoothstep(.18,.68,t) if pay else 1.-smoothstep(.05,.59,t)
	var center:=lerpf(933.,x,to_guest)
	var base:=lerpf(688.,620.,to_guest)-smoothstep(.70,1.,t)*54.
	if not pay: base=lerpf(618.,797.,1.-to_guest)
	if t<.96:
		if parcels.size()>=4:
			var bread:=parcels.size()==6 and parcels.all(func(k):return k=="bread")
			grounded(c,"bread" if bread else "cart",Rect2(center-113,base-146,226,146))
		elif parcels:
			var goods:=parcels.map(func(k):return {"kind":k})
			var boxes:=Goods.place(goods,Rect2(center-289,base-128.,578,128))
			for i in boxes.size():
				var box:Rect2=boxes[i]
				shadow(c,Vector2(box.get_center().x,box.end.y-5),box.size.x)
				Goods.draw(c,parcels[parcels.size()-boxes.size()+i],box)
	var drawer:=smoothstep(.14,.37,t)*(1.-smoothstep(.78,1.02,t))
	if drawer>0:
		var box:=Rect2(1256-19*drawer,603,234+35*drawer,76+113*drawer)
		grounded(c,"till",box,Color("d6d3cb"))
	var coins:=given-absi(amount)
	if t<.56:
		var reach:=smoothstep(.08,.54,t) if pay else (1.-smoothstep(.08,.54,t))
		var at:=Vector2(x+108.,613.).lerp(Vector2(1340.,678.),reach)
		at.y-=67.*sin(reach*PI)
		var big:=absi(amount)>=120
		paint(c,"bundle" if big else "cash",Rect2(at,Vector2(144,79 if big else 95)))
	if coins>0 and t>=.56:
		var a:=smoothstep(.56,.94,t)
		var at:=Vector2(1316.,717.).lerp(Vector2(x+60,617),a)
		c.draw_texture_rect_region(Sheet,Rect2(at,Vector2(77,32)),Rect2(258,563,222,110))
	if pay:
		var line:="递来 "+T.money(given)
		if coins>0: line+="　找回 "+T.money(coins)
		caption(c,line,Vector2(978,805),456)
	else: caption(c,"付出 "+T.money(-amount),Vector2(978,805),334)
