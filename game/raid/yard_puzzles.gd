extends RefCounted
## 局部机关。未解状态保留到下次到访，解完只保留通路的锁定结果。
const LEVERS:=["work_west","road_work","work_east"]
const GAP:=108
const CONFIG:={
	"relay":{"step":0,"initial":4,"controls":["扳西岔 · 连动中轨","扳中岔 · 连动东轨","单扳东岔"]},
	"tank":{"step":1,"initial":0,"controls":["注满三格小罐","小罐倒入大罐","放空五格大罐"]},
	"cinema":{"step":0,"initial":9,"controls":["进左片一格","两片同步倒一格","进右片两格"]}
}

static func at(row:Dictionary) -> bool:
	return CONFIG.has(row.key) and CONFIG[row.key].step==row.id

static func solved(key:String,n:int) -> bool:
	if key=="tank": return n%6==4
	return n==0

static func shift(key:String,n:int,lever:int) -> int:
	match key:
		"relay":
			# 左、中两根道岔共用相邻的拉杆，最右一根为独立的检修柄。
			return n ^ [6,3,1][lever]
		"tank":
			var small:=floori(n/6.)
			var large:=n%6
			var water:=mini(small,5-large)
			if lever==0: small=3
			elif lever==1:
				small-=water
				large+=water
			else: large=0
			return small*6+large
		"cinema":
			var left:=floori(n/4.)
			var right:=n%4
			return posmod(left+[1,-1,0][lever],4)*4+posmod(right+[0,-1,2][lever],4)
	return n

static func clue(key:String,n:int) -> String:
	match key:
		"relay":
			var track:PackedStringArray=[]
			for bit in [4,2,1]: track.append("抬" if n&bit else "平")
			return "侧线要接平 · "+" / ".join(track)
		"tank": return "小罐 %d　大罐 %d · 大罐留四格"%[floori(n/6.),n%6]
		"cinema": return "白孔移到顶 · 左偏 %d 格，右偏 %d 格"%[floori(n/4.),n%4]
	return ""

static func points(row:Dictionary) -> Dictionary:
	if row.done: return {}
	if not at(row) or not row.ready: return {"road_work":[row.x,row.level,row.label]}
	var out:={}
	for i in LEVERS.size():
		out[LEVERS[i]]=[row.x+GAP*(i-1),row.level,CONFIG[row.key].controls[i]]
	return out

static func valid(settings:Variant,yards:Dictionary) -> bool:
	if not settings is Dictionary: return false
	for key in settings:
		if not CONFIG.has(key) or yards.get(key,0)!=CONFIG[key].step: return false
		var n=settings[key]
		if typeof(n) not in [TYPE_FLOAT,TYPE_INT] or n!=int(n) or n<0 or n>={"relay":8,"tank":24,"cinema":16}[key]: return false
		if solved(key,int(n)): return false
	return true
