extends RefCounted
## A single open pocket manual. Buttons stay in the common keyboard focus ring.
const Skills = preload("res://shop/skills.gd")
const Bench = preload("res://ui/bench.gd")
const T = preload("res://ui/theme.gd")
static func _paint(c: Control,dark: bool) -> void:
	T.carbon(c,Rect2(Vector2.ZERO,c.size).grow(18),0.99 if dark else 0.91)
	c.draw_line(Vector2(228,128),Vector2(228,c.size.y-126),T.RULE)

static func _effect(p,key: String,available: bool) -> bool:
	var a = p.s.skills
	var rank: int = a.rank(key)
	var icon: String = {"pick":"brass","assembly":"receiver","warm":"cloth"}[key]
	var title: String = {"pick":"无钥匙开锁","assembly":"手摇收音机","warm":"店铺保温   +%d°C" % a.insulation()}[key]
	p._icon(icon,265,113,120)
	p._label(title,408,145,414,59,29).add_theme_font_override("font",T.story())
	var outcomes: Array = {"pick":Skills.PICK_SECONDS,"assembly":["基础配方","省 1 螺丝","再省 1 布料"],"warm":Skills.UPGRADES}[key]
	for i in 3:
		var tone := T.PAPER if rank==i else T.SOFT
		var x := 277+i*197
		var caption: String = Skills.RANKS[i]
		if i>rank and i>0: caption += "   %d 点" % Skills.THRESHOLDS[i]
		p._label(caption,x,251,182,43,21,tone)
		var benefit := "%d 秒" % outcomes[i] if key=="pick" else str(outcomes[i])
		p._label(benefit,x,292,188,44,24,tone)
	if key=="pick" or rank<0: return false
	var plan: Dictionary = a.preview(p.s,key)
	if not plan.error.is_empty() and not plan.error.begins_with("还缺"):
		p._label(plan.error,273,424,555,44,22,T.SOFT)
		return false
	var needs: Dictionary = a.materials(key)
	var col := 0
	for material in needs:
		var missing: int=plan.missing.get(material,0)
		p._icon(material,268+col*200,361,50)
		var qty := "缺 %d" % missing if missing else "× %d" % needs[material]
		p._label("%s  %s" % [p.s.inv.info(material).name,qty],326+col*200,364,140,43,21,T.RUST if missing else T.PAPER)
		col+=1
	if not plan.error.is_empty() or not available: return false
	var hint := "%d 分" % plan.quality
	if plan.cost: hint+="    材料 %d 券" % plan.cost
	if key=="warm": hint = "室温   %d → %d°C" % [p.s.day.temperature,p.s.day.temperature+2]
	p._label(hint,271,438,338,52,23,T.PAPER)
	p._btn("组装" if key=="assembly" else plan.label,"skill/make:"+key,645,437,193,true)
	return true

static func render(p) -> void:
	if p.arg.get_slice(":",0)=="bench":
		Bench.render(p)
		return
	var key: String = p.arg if p.arg in Skills.NAMES else "pick"
	var d = p.s.day
	var a = p.s.skills
	p._card("店主手记",898,614 if key!="pick" else 463)
	p.card.draw.connect(_paint.bind(p.card,p.deep_ink))
	var n := 0
	for id in Skills.NAMES:
		Bench.choice(p._btn(Skills.NAMES[id],"skills/"+id,45,133+n*77,148),key==id,true)
		n+=1
	var rank: int = a.rank(key)
	if rank>=0:
		p._label("%s   %d / 5" % [Skills.RANKS[rank],a.progress[key]],619,29,183,47,22,T.SOFT)
	var available: bool = d.hour < 18 and d.shop!="open" and not p.s.away()
	var can_make:=_effect(p,key,available)
	var y := int(p.card.size.y)-81
	p._line(y-21)
	p._btn("工作台","skills/bench",43,y,155)
	if not available:
		p._label("白天歇业时可用",274,y,451,53,22,T.SOFT)
		return
	var train: bool = rank<2 and a.studied.get(key,0)!=d.day
	if train or can_make:
		var warning: bool = d.shop=="fresh" and d.hour==11
		var time := "%02d:00  →  %02d:00" % [d.hour,d.hour+1]
		if warning: time += "    错过营业"
		p._label(time,271,y,368,52,22,T.RUST if warning else T.SOFT)
	if train:
		var gain := mini(2 if a.installed.has("lamp") else 1,5-a.progress.get(key,0))
		p._btn("学习" if rank<0 else "练习   +%d" % gain,"skill/"+("learn:" if rank<0 else "train:")+key,645,y,193,not can_make)
	elif rank<2:
		p._label("明日可练",698,y,146,53,21,T.SOFT)
