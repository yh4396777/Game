extends RefCounted
## A single open pocket manual. Buttons stay in the common keyboard focus ring.
const Skills = preload("res://shop/skills.gd")
const Bench = preload("res://ui/bench.gd")
const T = preload("res://ui/theme.gd")
const L=preload("res://ui/ledger.gd")

static func _effect(p,key: String,available: bool) -> bool:
	var a = p.s.skills
	var rank: int = a.rank(key)
	var icon: String = {"pick":"brass","assembly":"receiver","warm":"cloth"}[key]
	var title: String = {"pick":"无钥匙开锁","assembly":"手摇收音机","warm":"店铺保温   +%d°C" % a.insulation()}[key]
	L.icon(p,icon,335,126,128)
	L.label(p,title,506,155,488,59,26).add_theme_font_override("font",T.story())
	var outcomes: Array = {"pick":Skills.PICK_SECONDS,"assembly":["基础配方","省 1 螺丝","再省 1 布料"],"warm":Skills.UPGRADES}[key]
	var y:=280
	for i in range(maxi(rank,0),mini(rank+2,3)):
		var caption:String=Skills.RANKS[i]
		if i>rank and i>0: caption+="　%d 点"%Skills.THRESHOLDS[i]
		var benefit:="%d 秒"%outcomes[i] if key=="pick" else str(outcomes[i])
		L.label(p,caption,342,y,236,60,20,T.SOFT)
		L.label(p,benefit,604,y,407,60,24,T.PAPER if i==maxi(rank,0) else T.SOFT)
		y+=68
	if key=="pick" or rank<0: return false
	var plan: Dictionary = a.preview(p.s,key)
	if not plan.error.is_empty() and not plan.error.begins_with("还缺"):
		L.label(p,plan.error,338,451,634,53,22,T.SOFT)
		return false
	var needs: Dictionary = a.materials(key)
	var col := 0
	for material in needs:
		var missing: int=plan.missing.get(material,0)
		L.icon(p,material,334+col*234,436,47)
		var qty := "缺 %d" % missing if missing else "× %d" % needs[material]
		L.label(p,"%s  %s" % [p.s.inv.info(material).name,qty],385+col*234,436,177,49,20,T.RUST if missing else T.PAPER)
		col+=1
	if not plan.error.is_empty() or not available: return false
	var hint := "%d 分" % plan.quality
	if plan.cost: hint+="    材料 %d G" % plan.cost
	if key=="warm": hint = "室温   %d → %d°C" % [p.s.day.temperature,p.s.day.temperature+2]
	L.label(p,hint,337,549,394,52,22,T.PAPER)
	L.button(p,"组装" if key=="assembly" else plan.label,"skill/make:"+key,795,544,240,true)
	return true

static func render(p) -> void:
	if p.arg.get_slice(":",0)=="bench":
		Bench.render(p)
		return
	var key: String = p.arg if p.arg in Skills.NAMES else "pick"
	var d = p.s.day
	var a = p.s.skills
	L.open(p,"店主手记")
	p.paint(6,Rect2(-10,339,304,276))
	var n := 0
	for id in Skills.NAMES:
		L.mark(L.button(p,Skills.NAMES[id],"skills/"+id,45,112+n*74,190),key==id,true)
		n+=1
	var rank: int = a.rank(key)
	if rank>=0:
		L.right(p,"%d / 5 点"%a.progress[key],708,28,258,50,20,T.SOFT)
	var available: bool = d.hour < 18 and d.shop!="open" and not p.s.away()
	var can_make:=_effect(p,key,available)
	var y := int(p.card.size.y)-93
	p._line(y-21)
	L.button(p,"工作台","skills/bench",43,y,155)
	if not available:
		L.label(p,"白天歇业时可用",337,y,451,53,22,T.SOFT)
		return
	var train: bool = rank<2 and a.studied.get(key,0)!=d.day
	if train or can_make:
		var warning: bool = d.shop=="fresh" and d.hour==11
		var time := "%02d:00  →  %02d:00" % [d.hour,d.hour+1]
		if warning: time += "    错过营业"
		L.label(p,time,337,y,401,54,22,T.RUST if warning else T.SOFT)
	if train:
		var gain := mini(2 if a.installed.has("lamp") else 1,5-a.progress.get(key,0))
		L.button(p,"学习" if rank<0 else "练习   +%d" % gain,"skill/"+("learn:" if rank<0 else "train:")+key,792,y,240,not can_make)
	elif rank<2:
		L.label(p,"明日可练",805,y,214,53,21,T.SOFT)
