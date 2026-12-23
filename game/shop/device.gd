extends RefCounted
## Slots describe the fit. Ownership stays with each numbered part through transfers.
const MODELS := {"scrap_radio":"radio","receiver":"radio","turntable":"record","desk_fan":"fan","port_box":"box"}
const SLOTS := {
	"radio":["screw","cover","plug","board","speaker","knob"],
	"record":["screw","cover","plug","board","speaker","tone","knob"],
	"box":["screw","cover","plug","board","speaker","tone","knob"],
	"fan":["screw","cover","plug","board","swing","grill","blade","knob"]}
const NAMES := {"screw":"锁紧螺钉","cover":"背盖","plug":"插头","board":"主板","speaker":"扬声器",
	"tone":"音色板","knob":"旋钮","swing":"摆头轮","grill":"前网罩","blade":"扇叶"}
const MODES := {"radio":["试音","调频"],"fan":["低档","高档"],"record":["白帆","旧港纪念"],"box":["序曲","全曲"]}
const DUST := 100
const TURNS := 4.4

static func label(model:String,slot:String) -> String:
	if slot=="board": return {"radio":"接收板","fan":"马达","record":"转速板","box":"驱动板"}[model]
	return NAMES.get(slot,"机身")

static func part(serial:String, model:String, slot:String, variant:String, owner:String, broken:=false) -> Dictionary:
	return {"id":serial,"serial":serial,"model":model,"slot":slot,"variant":variant,"owner":owner,
		"broken":broken,"flip":false,"tested":false,"cost":0}

static func basis(d:Dictionary)->int:
	var total:=int(d.cost)
	for p in d.parts.values(): total+=int(p.cost)
	return total

static func make(item:Dictionary, owner:="", variant:="original") -> Dictionary:
	var model:String = MODELS[item.kind]
	var d := {"id":item.id,"model":model,"owner":owner,"kind":item.kind,"origin":item.origin,
		"q":item.q,"cost":item.get("cost",0),"parts":{},"original":{},"tray":{},
		"turn":0.0,"clean":[],"work":false,"view":[-0.28,0.23 if model in ["fan","radio"] else 0.49,1.0,0.0,0.0],
		"freq":912,"tests":{},"fixed":false,"probed":{}}
	# Fixed on receipt, independent of the first test performed.
	var fault := ""
	d.was_broken=item.kind=="scrap_radio"
	if model=="fan": d.view[2]=.84
	elif model=="record": d.view[2]=.93
	if item.kind=="scrap_radio": fault = ["board","speaker","plug"][hash(item.id)%3]
	for slot in SLOTS[model]:
		if slot=="swing" and variant=="quiet" or slot=="tone" and variant=="empty": continue
		var value := "original"
		if slot=="tone" and variant=="standard": value="standard"
		if model=="fan" and slot=="board": value="quiet" if variant=="quiet" or item.q>=80 else "noisy"
		var serial:String = item.id+"-"+slot.left(2).to_upper()
		var p := part(serial,model,slot,value,owner,slot==fault)
		d.parts[slot]=p
		d.original[slot]=serial
	return d

static func fits(d:Dictionary, p:Dictionary) -> bool:
	return p.slot in SLOTS[d.model] and (d.model==p.model or p.slot=="tone" and d.model in ["record","box"] and p.model in ["record","box"])

static func blocked(d:Dictionary, slot:String, putting:=false) -> String:
	var a:Dictionary=d.parts
	if slot not in SLOTS[d.model]: return "这台机器用不上这一件。"
	if putting and a.has(slot): return "先取下原来的"+label(d.model,slot)+"。"
	if not putting and not a.has(slot): return label(d.model,slot)+"已经拆下来了。"
	match slot:
		"screw":
			if putting and not a.has("cover"): return "先合上背盖，再装螺钉。"
			if not putting and d.turn<TURNS-0.01: return "螺纹还咬着，再逆时针转一点。"
		"cover":
			if a.has("screw"): return "锁紧螺钉挡住了背盖"
		"blade":
			if a.has("grill"): return "前网罩挡住了扇叶"
		"grill","knob": pass
		_:
			if a.has("cover"): return "背盖挡住了接口"
			if slot=="board" and a.has("plug"): return "先拔下压着"+label(d.model,slot)+"的插头。"
	return ""

static func good(d:Dictionary, slot:String) -> bool:
	return d.parts.has(slot) and not d.parts[slot].broken

static func closed(d:Dictionary) -> bool:
	return good(d,"cover") and good(d,"screw") and d.turn<0.01 and (d.model!="fan" or good(d,"grill"))

static func state(d:Dictionary) -> Dictionary:
	var power:=good(d,"plug") and good(d,"knob")
	var drive:=power and good(d,"board")
	var output:=power and good(d,"speaker")
	var runs:=drive and (good(d,"blade") if d.model=="fan" else output)
	var plus:bool=good(d,"tone") and d.parts.tone.variant=="original"
	return {"lit":power,"runs":runs,"test":output,"voice":runs and plus,
		"quiet":runs and d.parts.board.variant=="quiet","swing":runs and good(d,"swing"),
		"clean":d.clean.size()>=72,"closed":closed(d)}

static func listen(d:Dictionary, mode:int) -> Dictionary:
	var f:=state(d)
	var sound:="silent"
	var text:="指示灯没亮"
	if f.lit:
		text="灯亮了，没动静"
		match d.model:
			"radio":
				if mode==0 and f.test:
					text="试音响了两声"
					sound="beep"
				elif mode==1 and f.runs:
					var tuned:=absi(int(d.freq)-936)<=3
					text="港务台 · 信号清晰" if tuned else "沙沙的底噪"
					sound="radio" if tuned else "noise"
			"fan":
				if f.runs:
					sound="wind" if mode==0 or f.quiet else "rattle"
					text=("有轻微风声" if sound=="wind" else "轴承嗡嗡作响")+("，左右送风" if f.swing else "，风向固定")
			"box","record":
				if f.runs:
					sound="choir" if mode==1 and f.voice else ("waltz" if mode==0 else "solo")
					text={"choir":"弦音后响起合唱","waltz":"一段轻快的圆舞曲","solo":"一段弦音，随后是空白"}[sound]
	d.tests[str(mode)] = text
	return {"sound":sound,"text":text,"lit":f.lit,"active":f.runs}

static func tuned(d:Dictionary) -> bool:
	return d.model=="radio" and saleable(d) and state(d).runs and absi(int(d.freq)-936)<=3 and d.tests.get("1")=="港务台 · 信号清晰"

static func check_part(d:Dictionary,slot:String) -> String:
	if not d.parts.has(slot): return "这里没装零件。"
	var p:Dictionary=d.parts[slot]
	p.tested=true
	var result:String="断续" if p.broken else "平稳"
	d.probed[slot]=result
	return label(d.model,slot)+"　"+result

static func saleable(d:Dictionary) -> bool:
	return closed(d) and d.tray.is_empty()

static func closure_hint(d:Dictionary) -> String:
	if d.model=="fan" and not good(d,"grill"): return "扇叶还露着，先装好前网罩。"
	if not good(d,"cover"): return "先合上背盖。"
	if not good(d,"screw"): return "背盖上还缺一颗锁紧螺钉。"
	if d.turn>=0.01: return "顺时针拧紧背盖上的螺钉。"
	return "托盘上还有散件，装回机器或收进零件盒。"

static func actual_kind(d:Dictionary) -> String:
	if d.model=="radio": return "receiver" if state(d).runs else "scrap_radio"
	return d.kind

static func valid_part(p:Variant,seen:Dictionary) -> bool:
	if not p is Dictionary or not p.get("id") is String or p.id.is_empty() or seen.has(p.id): return false
	if not (p.get("cost") is int or p.get("cost") is float) or not is_finite(p.cost) or p.cost<0 or p.cost>2000000000 or int(p.cost)!=p.cost: return false
	if not SLOTS.has(p.get("model")) or p.get("slot") not in SLOTS[p.model]: return false
	if p.get("serial")!=p.id or not p.get("owner") is String: return false
	for key in ["broken","flip","tested"]:
		if not p.get(key) is bool: return false
	if p.get("variant") not in ["original","standard","quiet","noisy"]: return false
	seen[p.id]=true
	return true

static func valid(d:Variant,seen:Dictionary) -> bool:
	if not d is Dictionary or not d.get("id") is String or seen.has(d.id): return false
	if not SLOTS.has(d.get("model")) or MODELS.get(d.get("kind"))!=d.model: return false
	for k in ["parts","tray","original","tests","probed"]:
		if not d.get(k) is Dictionary: return false
	for k in ["owner","origin"]:
		if not d.get(k) is String: return false
	if not d.get("work") is bool or not d.get("fixed") is bool: return false
	var mode=d.get("mode",0)
	if not (mode is int or mode is float) or (mode!=0 and mode!=1) or not d.get("was_broken",false) is bool: return false
	if d.has("mode"): d.mode=int(mode)
	for slot in d.original:
		if slot not in SLOTS[d.model] or d.original[slot]!=d.id+"-"+slot.left(2).to_upper(): return false
	for key in d.tests:
		if key not in ["0","1"] or not d.tests[key] is String: return false
	for slot in d.probed:
		if slot not in SLOTS[d.model] or d.probed[slot] not in ["平稳","断续"]: return false
	if not d.get("view") is Array or d.view.size()!=5 or not d.get("clean") is Array: return false
	for value in d.view+[d.get("turn"),d.get("freq"),d.get("q"),d.get("cost")]:
		if not (value is int or value is float) or not is_finite(value): return false
	if d.turn<0 or d.turn>TURNS+0.001 or d.q<1 or d.q>100 or d.freq<880 or d.freq>1080 or d.cost<0: return false
	if d.view[2]<.75 or d.view[2]>2.0: return false
	var mask:={}
	for i in d.clean:
		if not (i is int or i is float) or i!=int(i) or i<0 or i>=DUST or mask.has(int(i)): return false
		mask[int(i)]=true
	d.clean=mask.keys()
	seen[d.id]=true
	for slot in d.parts:
		var v=d.parts[slot]
		if not valid_part(v,seen) or v.slot!=slot or not fits(d,v) or v.flip: return false
	if d.parts.has("screw") and not d.parts.has("cover"): return false
	for id in d.tray:
		if not valid_part(d.tray[id],seen) or d.tray[id].id!=id or not fits(d,d.tray[id]): return false
	return d.tray.size()<=10
