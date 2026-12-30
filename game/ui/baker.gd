extends RefCounted
## 红砖渠沿用街坊对话。第一项总能安全退出或听下去，交货和领取都要亲自选。
const Folk=preload("res://raid/road_folk.gd")
const Talk=preload("res://ui/street_talk.gd")
const Access=preload("res://ui/business_access.gd")

static func render(p,arg:String) -> void:
	var s=p.s
	var baker=s.harbor.trail.baker
	var offer:Dictionary=baker.quote(s)
	var past:Dictionary=s.trade.memories.get("baker",{})
	var familiar:bool=past.get("last")=="sold" or past.get("asked")==true
	var intro:="想烤点什么？" if familiar else "我在西巷开杂货铺。"
	var words:=""
	var replies:=[["back","我先走了。"]]
	var prior:=""
	if not Folk.baker_here(s):
		words="等到了渠边再说吧。"
	elif not baker.known:
		words="多亏你排水，这袋面粉保住了。\n排水轮旁的管子也能走了。\n"
		words+="老雷，铺里有闲粮吗？" if familiar else "你背这么个包，跑货的？"
		replies.push_front(["baker/ask",intro])
	elif baker.batch:
		if offer:
			words="来，给你挑了两只今晚出炉的。\n皮儿脆，放包里可别压着。"
			replies=[["back","先替我留着。"],["baker/take","两只都给我包上吧。"]]
		else:
			words="谷物收了，明晚来拿两只面包。\n来晚了，我照样认账。"
	else:
		if arg=="ask": prior="老雷　"+intro
		words="我出面粉，你出一份谷物。\n"
		words+="今晚交给我，明晚来拿两只脆皮面包。"
		if offer:
			words+="\n谷物我当场碾碎，给了可就退不了。"
			replies=[["back","这回先不烤。"],["baker/give","就用这份谷物。　%d 分"%offer.grain.q]]
		elif s.inv.list_at("bag").any(func(it): return it.kind=="grain"):
			words+="\n只要闲粮，留着有用的可别给我。"
			replies=[["back","这份还用得上。"]]
		else:
			replies=[["back","我回铺里看看。"]]
	Talk._show(p,"baker",Folk.Cast.name_for("baker"),words,replies,prior)
	p.card.set_meta("baker_offer",offer)

static func act(g,param:String) -> void:
	var p=g.panel
	var s=g.s
	if p.page!="baker" or g.paused or g.focus_lost or g.world.stair or not Folk.baker_here(s): return
	if not Access.offered(p,"baker/"+param): return
	var baker=s.harbor.trail.baker
	if param=="ask":
		if baker.introduce(s):
			g.show_page("baker","ask")
			s.day.record("红砖渠的水退了。面包师说，带一份铺里的谷物去，隔一晚能在渠边换两只面包。")
			g.checkpoint()
		return
	var offer:Dictionary=p.card.get_meta("baker_offer",{})
	if not offer or param!=("take" if offer.take else "give"): return
	var error:String=baker.commit(s,offer)
	p.clear()
	g._sync()
	if error!="":
		g.toast(error)
		return
	if offer.take: g.toast("两只面包已装进背包。")
	else: g.farewell(Folk.Cast.name_for("baker"),"明晚来红砖渠，给你两只脆皮的。")
	g.checkpoint()
