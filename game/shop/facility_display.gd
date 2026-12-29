extends RefCounted
## 占格决定陈列密度，品类决定摆放顺序。保留每件实物的品种，长件不重复画。
const MODELS:={"饮水":"water","食品":"beef","饮料":"juice","水果":"apple","农产品":"vegetable",
	"农资":"grain_seed","日用品":"cup","金属":"tin","木材":"wood","材料":"seal","电子产品":"electronic",
	"衣物":"raincoat","零件":"screw","化工商品":"chem","能源":"cell","工具":"tester","卡片":"card",
	"文件":"document","线索":"clue","饰品":"chime","武器":"slug_pistol","弹药":"pellet",
	"原料":"synthetic","装饰":"sailboat","定制":"custom","收藏":"watch","旧物":"scrap_radio",
	"组装":"lamp","作物":"grain_seed","施工":"metal","加工":"meal","烟草":"cigar"}

static func density(used:int,space:int) -> int:
	if used<=0: return 0
	var percent:=ceili(100.*used/space)
	return 1 if percent<=33 else (2 if percent<=66 else 3)

static func _main(counts:Dictionary,previous:String) -> String:
	if not counts: return ""
	var most:int=counts.values().max()
	if counts.get(previous,0)==most: return previous
	for tag in MODELS:
		if counts.get(tag,0)==most: return tag
	var tags:=counts.keys()
	tags.sort()
	return tags.front()

static func sections(inv,tier:int,prior:Dictionary) -> Array:
	var cells:Dictionary=inv.occupied("shelf")
	var result:=[]
	var painted:={}
	for y in 4:
		var columns:=3 if y<2*(tier-1) else 2
		var width:=2 if columns==3 else 3
		for x in columns:
			var key:="%d.%d.%d"%[y,columns,x]
			var counts:={}
			var symbols:=[]
			var kinds:=[]
			var used:=0
			for dx in width:
				var uid:String=cells.get(Vector2i(x*width+dx,y),"")
				if uid=="": continue
				var item:Dictionary=inv.items[uid]
				var tag:String=inv.info(item.kind).tags.front()
				counts[tag]=counts.get(tag,0)+1
				used+=1
				# A long item may continue into the next bay. It contributes area
				# there, but a second model would suggest a second piece of stock.
				if not painted.has(uid):
					painted[uid]=true
					symbols.append(tag)
					kinds.append(item.kind)
			var tag:=_main(counts,prior.get(key,""))
			if tag=="": prior.erase(key)
			else: prior[key]=tag
			var fill:=density(used,width)
			if tag in symbols:
				var first:=symbols.find(tag)
				kinds.push_front(kinds.pop_at(first))
				symbols.erase(tag)
				symbols.push_front(tag)
			result.append({"tag":tag,"density":fill,"symbols":symbols.slice(0,fill),"kinds":kinds.slice(0,fill),"x":x,"y":y,"cols":columns})
	return result
