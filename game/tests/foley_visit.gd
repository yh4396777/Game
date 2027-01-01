extends RefCounted
## 无画面的整周经营、街坊后续用同一组现场条件。实际键鼠及交手画面见 foley.gd。
static func deliver(s)->String:
	var f=s.foley
	var v=f.wait_at_counter(s)
	if not v: return "柜台前还不能交带。"
	f.advance(s,v,v.WALK)
	if not f.pass_tape(s,v): return "小满还没拿到带子。"
	f.advance(s,v,v.REACH)
	return f.deliver(s,v)
