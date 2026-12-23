extends RefCounted
const Contacts=preload("res://shop/street_contacts.gd")
const Faces=preload("res://world/cast_faces.gd")
const T=preload("res://ui/theme.gd")

static func render(p,key:String) -> void:
	var s=p.s
	var contact:Dictionary=s.local_trade.BONDS[key]
	var name:=Contacts.Cast.name_for(contact.partner)
	var first:bool=not s.flow.flags.get("street_"+key,false)
	p._area(110,550 if p.large_type else 582,1380,310)
	p.card.draw.connect(_portrait.bind(p.card,contact.partner))
	p._label(name+"   /   "+contact.name,263,19,973,51,T.px(25),Color("f3c782"))
	p._paragraph(Contacts.line(s,key),263,79,742,220,T.px(23))
	p._btn("记下地址" if first else "我记得","street_accept",1050,108,269,true,66)
	p._btn("先告辞","back",1050,192,269,false,63)
	p.shortcuts[p.KeyMap.key(KEY_E)]="street_accept"

static func _portrait(c:Control,who:String) -> void:
	T.shade(c,Rect2(-170,-124,1740,543),Vector2(.5,.6),.92)
	T.carbon(c,Rect2(167,0,1180,292),.88)
	c.draw_texture_rect_region(Faces.PAINT,Rect2(12,22,224,239),Faces.crop(who))
