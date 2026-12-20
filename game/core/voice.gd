extends RefCounted
## Contextual lines never change stock, prices or dialogue state.
var lines: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/voice.json"))
var walking := 0.
var quiet := 0.
var known := {}
var tracked_session: WeakRef

func observe(s) -> String:
	if not tracked_session or tracked_session.get_ref()!=s:
		tracked_session=weakref(s)
		walking=0.
		quiet=0.
		known.clear()
		for item in s.inv.owned(): known[item.id]=true
		return ""
	var line := ""
	for item in s.inv.owned():
		if known.has(item.id): continue
		known[item.id]=true
		if item.kind=="cigar": line="cigar"
		elif item.kind in ["scrap_radio","umbrella","clock"] and line=="": line="junk"
	return line

func take(s,id: String) -> String:
	if not lines.has(id): return ""
	var key: String="vic-"+id
	if id in ["first","dealer"] and s.market.flags.has(key): return ""
	if s.market.flags.get(key,0)==s.day.day or (quiet>0. and id not in ["first","help","cigar"]): return ""
	s.market.flags[key]=s.day.day
	quiet=5.
	return "「"+str(lines[id])+"」"

func move_line(s,dt: float,moving: bool,rain: bool) -> String:
	quiet=maxf(0.,quiet-dt)
	walking=walking+dt if moving else 0.
	if walking>=4.:
		walking=0.
		return take(s,"winded")
	if rain and moving and s.market.flags.get("vic-rain",0)!=s.day.day: return take(s,"rain")
	return ""
