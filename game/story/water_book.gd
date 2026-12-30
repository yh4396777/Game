extends RefCounted
## 米洛指出的两版样片。看过场记、拿到原带、从出口带回及转手各自核对。
const Contacts=preload("res://shop/street_contacts.gd")
const Coast=preload("res://shop/coastal.gd")
const ENDPOINTS:=["bucket_tag","pump_copy","jetty_scale","carbon_leaf"]
const RECIPIENTS:={"house":"周婶","bunk":"石师傅","keep":"谁也不捎"}
const REPLY:="岚姐，槐树街九号开铺的。她还活着，扣在西岸，说她替东岸收军报。探访船联络处 316-6042。"
const VOICES:="场记是我写的。那天漏雨，岚姐脱了件小雨衣给机器披上。第十一卷只剩一盘了。你自己保管，还是交回馆里封存？封了谁也借不走。"
const VIC:="她是来录老港话的。第十一卷，街坊怎么叫孩子进门避雨。那年我们挨家敲门。就她把我们喊进屋，还给每人倒了杯水。"
const APRON:="那两箱黄桃，我搬来的。拍完她还拉住我，说你等会儿，把你那件雨衣带走。"
const ARCHIVE:="sound_archive"
const REEL:="archive_reel"
const ORIGIN:="雾港地方声音馆 · 旧城采录组"
const TAKEN:="原带装好了。中途撤回，带子会留在这儿。"
const RETURNED:="原带放回去了。分机号我记着。"
var reel:=""
var sold:=false

var public_name:=false
var asked_print:=false
var seen_tip:=false
var asked:=false
var heard:=false
var filing:=""
var filed_on:=0
var read_result:=false
var remembered:=false
var met_on:=0
var recipient:=""
var sent_on:=0
var bottle:=""
var read_note:=false

func request_text()->String:
	return "七号仓最后一架货。两件旧军衣送去晾衣巷拆洗了，领口两针白线是我缝的。袖子上的移交签记个号，老泵房能查底单。"

func dump()->Dictionary:
	return {"public_name":public_name,"asked_print":asked_print,"seen_tip":seen_tip,"asked":asked,"heard":heard,"filing":filing,"filed_on":filed_on,
		"read_result":read_result,"remembered":remembered,"met_on":met_on,"recipient":recipient,"sent_on":sent_on,
		"bottle":bottle,"read_note":read_note,"reel":reel,"sold":sold}

func restore(data:Dictionary,s,used:Dictionary)->bool:
	var fields:=dump().keys()
	if data.size()!=fields.size() or not data.has_all(fields): return false
	for k in ["public_name","asked_print","seen_tip","asked","heard","read_result","remembered","read_note","sold"]:
		if not data[k] is bool: return false
	if data.asked_print and (not s.flow.modern or not s.flow.flags.has_all(["mobile","read_tip"])): return false
	if data.public_name and (not s.flow.modern or s.flow.stage=="intro" or not s.flow.flags.has_all(["lost","plan"])): return false
	for k in ["filed_on","met_on","sent_on"]:
		if not s.flow.whole(data[k]) or data[k]<0 or data[k]>s.day.day: return false
	for k in ["filing","recipient","bottle","reel"]:
		if not data[k] is String: return false
	if s.flow.modern and s.harbor.trail.stories.read.has(ENDPOINTS[0]) and not s.pickup.met_milo(): return false
	if not _valid_reel(s,data,used): return false
	if data.seen_tip and not available(s): return false
	if data.asked and (not data.seen_tip or not complete(s)): return false
	if data.heard and not data.asked: return false
	if data.filing not in ["","full","cover"] or (data.filing!="")!=(data.filed_on>0): return false
	if data.filed_on and (not data.heard or data.filed_on<2): return false
	if data.read_result and (not data.filed_on or s.day.day<=data.filed_on): return false
	if data.remembered and not data.read_result: return false
	if data.met_on and (not data.read_result or data.met_on<=data.filed_on or not Contacts.knows_address(s,"R")): return false
	if data.recipient!="" and not RECIPIENTS.has(data.recipient): return false
	if (data.recipient!="")!=(data.sent_on>0): return false
	if data.sent_on and (not data.met_on or data.sent_on<data.met_on): return false
	if (data.bottle!="")!=(data.recipient in ["house","bunk"]): return false
	if data.bottle!="" and (not s.inv.issued(data.bottle) or s.inv.items.has(data.bottle) or used.has(data.bottle)): return false
	if data.read_note and (not data.sent_on or s.day.day<=data.sent_on): return false
	for k in fields: set(k,int(data[k]) if k.ends_with("_on") else data[k])
	return true

func _valid_reel(s,data:Dictionary,used:Dictionary)->bool:
	for item in s.inv.items.values():
		if item.kind==REEL and item.id!=data.reel: return false
		if item.kind!=REEL and (item.loc==ARCHIVE or item.home==ARCHIVE): return false
	if (data.reel!="")!=complete(s): return false
	if data.reel=="": return not data.sold
	if not s.inv.issued(data.reel) or data.reel==data.bottle: return false
	if data.sold or data.filing=="cover":
		return not (data.sold and data.filing=="cover") and not s.inv.items.has(data.reel) and not used.has(data.reel)
	var original:Dictionary=s.inv.items.get(data.reel,{})
	if original.get("kind")!=REEL or original.origin!=ORIGIN or original.q!=78 or original.get("order","")!="": return false
	if original.loc==ARCHIVE: return original.home=="" and data.filing==""
	if original.home!="": return original.home==ARCHIVE and original.loc=="bag" and s.away() and data.filing==""
	return s.inv.is_owned_location(original.loc)

func reveal(s)->bool:
	if reel!="": return false
	reel=s.inv.add(REEL,ARCHIVE,78,ORIGIN)
	return reel!=""

func has_reel(s)->bool:
	var item:Dictionary=s.inv.items.get(reel,{})
	return not sold and filing!="cover" and item.get("kind")==REEL and item.home=="" and s.inv.is_owned_location(item.loc)

func sell_reel(s)->bool:
	if s.away() or not has_reel(s): return false
	s.inv.remove(reel)
	sold=true
	s.changed()
	return true

func reel_action(s)->String:
	var item:Dictionary=s.inv.items.get(reel,{})
	if item.get("loc")==ARCHIVE: return "原带装包"
	if item.get("home")==ARCHIVE: return "放回原带"
	return ""

func move_reel(s)->String:
	if not complete(s) or reel_action(s)=="" or s.run.carrying(): return ""
	var take:bool=s.inv.items[reel].loc==ARCHIVE
	var why:String=s.inv.move(reel,"bag" if take else ARCHIVE)
	if why!="": return why+"。原带在放映台上，要腾出相邻两格，留出 480 克。"
	s.changed()
	return TAKEN if take else RETURNED

func complete(s)->bool:
	return s.harbor.trail.stories.read.has_all(ENDPOINTS)

func available(s)->bool:
	return s.flow.modern and s.flow.stage=="trading" and s.flow.flags.has("sign") and s.pickup.met_milo()

func unread(s)->bool:
	return available(s) and (not seen_tip or (filed_on>0 and s.day.day>filed_on and not read_result)
		or (sent_on>0 and s.day.day>sent_on and not read_note))

func open_letter(s)->void:
	if not available(s): return
	seen_tip=true
	if filed_on and s.day.day>filed_on: read_result=true
	if sent_on and s.day.day>sent_on: read_note=true

func reply(s,what:String)->bool:
	if not available(s) or not seen_tip or not complete(s) or filing!="": return false
	match what:
		"ask":
			if asked: return false
			asked=true
			s.pickup.learn_address(s)
		"listen":
			if not asked or heard: return false
			heard=true
		"full","cover":
			if not heard or not can_file(s,what): return false
			if what=="cover":
				s.inv.remove(reel)
				s.changed()
			filing=what
			filed_on=s.day.day
			s.day.record("第十一卷 · "+sent_line())
		_: return false
	return true

func can_file(s,what:String)->bool:
	if sold or filing!="" or not heard or s.away(): return false
	if what=="full": return has_reel(s)
	return what=="cover" and (has_reel(s) or s.inv.items.get(reel,{}).get("loc")==ARCHIVE)

func sent_line()->String:
	return "第十一卷由我保管。我给馆里签了收条。" if filing=="full" else "第十一卷交回声音馆封存。不能取回，也不能再卖。"

func result()->String:
	if filing=="full": return "收条入册了。馆里留下场记，原带的去向归你作主。"
	return "第十一卷封进了铁柜。钥匙也交了。往后谁来问，我只能给他看场记本。"

func outcome()->String:
	match recipient:
		"house": return "周婶收到水了。她在空瓶上写了个「还」字，问我下趟带给谁。石师傅昨夜离了岗去排水，少算一小时工钱。"
		"bunk": return "老石没离岗。四个人拿搪瓷缸盖分水，他最后一个喝。周婶提着壶去了旧街。排队那本册子她还替大伙儿管着。"
		_: return "邮差说你没托他带水。周婶跟石师傅在旧街排到一块儿了。一个替另一个守着壶，轮着蹲下歇腿。"

func can_meet(s)->bool:
	return read_result and Contacts.knows_address(s,"R") and Contacts.near(s,"R")

func meet(s)->bool:
	if not can_meet(s) or recipient!="": return false
	if not met_on:
		met_on=s.day.day
		s.day.record("末班邮袋 · 邮差能给周婶或石师傅带一瓶水。得带在包里，原封半升，验过能喝。")
	return true

func bottles(s)->Array:
	var result:=[]
	for item in s.inv.list_at("bag"):
		if item.kind!="water" or item.ml!=500 or s.inv.proof_floor(item)<60.: continue
		if item.id==s.inv.held or item.get("lock",false) or not Coast.free_stock(s,item): continue
		if Coast.Advice.warning(s,item)!="": continue
		result.append(item)
	return result

func last_water(s)->bool:
	return s.inv.owned().filter(func(i):return s.inv.proof_floor(i)>=60.).size()==1

func deliver(s,who:String,offer:Dictionary,last:bool)->bool:
	if not can_meet(s) or not met_on or recipient!="" or not RECIPIENTS.has(who): return false
	if who!="keep":
		if offer.is_empty() or offer not in bottles(s) or last!=last_water(s): return false
		bottle=offer.id
		s.inv.remove(bottle)
		s.changed()
	elif not offer.is_empty(): return false
	recipient=who
	sent_on=s.day.day
	s.day.record("末班邮袋 · "+delivery_line())
	return true

func delivery_line()->String:
	if recipient=="keep": return "我没托邮差捎水。别拿我的空口许诺叫人等上一夜。"
	return "托邮差给%s带了一瓶半升的饮用水。没收钱。"%RECIPIENTS[recipient]

func revisit(s,id:String)->String:
	if id=="carbon_leaf":
		if sold: return "架上只有场记本。第十一卷已经交给安德烈了。"
		if filing=="cover": return "铁柜上多了两道封条。放映台只剩一张机位图。"
		if has_reel(s): return "原卷已经带回铺子。机位图上那两箱黄桃，画得比机器还大。"
		if s.inv.items.get(reel,{}).get("home")==ARCHIVE: return "原带在包里。放映台上留着一道空印子。"
	return ""

func update(s,book)->void:
	if not available(s):
		var chat:Dictionary=s.pickup.at_counter(s)
		if chat.get("stage")=="fetch":
			book._add("半盏灯","米洛把手册扣在柜台上，等我拍住院单背后的画。纸在二楼床头。","","document","","人物")
		elif chat.get("pictured",false):
			book._add("半盏灯","纸还在床头，照片拍好了。米洛还在柜台等我。","","document","","人物")
		return
	book._add("米洛的手册","他二十三，我五十二。两张画里，铁皮都挡住了半盏灯。连鱼漂碰过铁才碰木头，两个人都记得。\n\n他的画也拍了。回到二楼，拿住院单的背面对着看。","","document","","人物")
	var read:Dictionary=s.harbor.trail.stories.read
	if not read.has("bucket_tag"):
		var route:="米洛在引船桩拆七号仓的旧义手。接回传听见七秒，说给他留了饭。他亲手清掉了。"
		if seen_tip: route+="\n\n"+request_text()
		book._add("旧港口·七号仓",route,"","document","","主线")
		return
	for row in book.records:
		if row.get("id")!="trail_waybill": continue
		if read.has("jetty_scale"):
			row.body+="\n\n573-0914。两版都没剪干净。第十一卷移到了干船坞。\n她在电话里叫过我维克。片子里没有。"
		if not complete(s): break
		row.body+="\n\n槐树街九号，岚。\n柜台底下没人。两箱黄桃上头架的是机器。"
		if sold: row.body+="\n\n原带卖给了安德烈。"
		elif filing!="": row.body+="\n\n"+sent_line()
		elif has_reel(s): row.body+="\n\n原带已经带回铺子。"
		elif s.inv.items.get(reel,{}).get("home")==ARCHIVE: row.body+="\n\n原带放进了背包，要从出口带回去。"
		else: row.body+="\n\n原带还在干船坞的放映台。"
		if not asked: row.body+="\n\n采录组分机 16。给米洛回个信，托他打听岚的下落。"
		if read_result: row.body+="\n\n馆员回信\n"+result()
		break
	if asked:
		var words:=REPLY+"\n\n岚还活着。我给米洛捎了信。"
		if heard: words+="\n\n"+VOICES
		if remembered: words+="\n\n"+VIC+"\n\n"+APRON
		book._add("探访船的号码",words,"","document","","人物")
	if met_on:
		var action:="雨巷邮差的车架只能再捆一瓶水。周婶替街坊排过队，石师傅值夜走不开。原封半升、验过能喝的水放包里，铺门口就能交给邮差。"
		if sent_on: action=delivery_line()
		if read_note: action+="\n\n邮差回信\n"+outcome()
		book._add("末班邮袋",action,"","water","","支线")
