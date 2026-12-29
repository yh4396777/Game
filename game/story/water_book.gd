extends RefCounted
## 西巷的水单。现场证词归夜路，回信和交货单独记账。翻手记不会替人发信。
const Contacts=preload("res://shop/street_contacts.gd")
const Coast=preload("res://shop/coastal.gd")
const ENDPOINTS:=["bucket_tag","pump_copy","jetty_scale","carbon_leaf"]
const RECIPIENTS:={"house":"周婶","bunk":"石师傅","keep":"谁也不捎"}
const REPLY:="我写的。停火了，厂里的征水令还没撤。你妈报缺水，领班叫我填停领。不填，整班扣钱。那晚我连她的眼睛都没敢看。"
const VOICES:="周婶说，六家的欠条还压在粮本里，求你交整页，好补钱。石师傅托我遮住末行。厂里也要看原单，搭铺一露，四个人就没处睡了。"
const VIC:="你把车钥匙拔了，说等你妈回来。后排小许递给你张托儿所的条子，接晚一刻，多收一班钱。你又把钥匙插上了。"
const APRON:="你妈把粥端到车窗边。我只吃了两口，她硬退给我半碗钱。老雷，她是心疼我，还是怕我往后不敢进门？"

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
	var lead:="水摊上你签了名。今早有人拿着拓下来的字找我。" if public_name else "老水队散了。工会来找我清账。"
	return lead+"那年买水的钱能补，唯独西巷写着自愿停领。你妈那张桶签，晾衣巷木架上还有吗？"

func dump()->Dictionary:
	return {"public_name":public_name,"asked_print":asked_print,"seen_tip":seen_tip,"asked":asked,"heard":heard,"filing":filing,"filed_on":filed_on,
		"read_result":read_result,"remembered":remembered,"met_on":met_on,"recipient":recipient,"sent_on":sent_on,
		"bottle":bottle,"read_note":read_note}

func restore(data:Dictionary,s,used:Dictionary)->bool:
	var fields:=dump().keys()
	if data.size()!=fields.size() or not data.has_all(fields): return false
	for k in ["public_name","asked_print","seen_tip","asked","heard","read_result","remembered","read_note"]:
		if not data[k] is bool: return false
	if data.asked_print and (not s.flow.modern or not s.flow.flags.has_all(["mobile","read_tip"])): return false
	if data.public_name and (not s.flow.modern or s.flow.stage=="intro" or not s.flow.flags.has_all(["read_tip","lost","plan"])): return false
	for k in ["filed_on","met_on","sent_on"]:
		if not s.flow.whole(data[k]) or data[k]<0 or data[k]>s.day.day: return false
	for k in ["filing","recipient","bottle"]:
		if not data[k] is String: return false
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

func complete(s)->bool:
	return s.harbor.trail.stories.read.has_all(ENDPOINTS)

func available(s)->bool:
	if not s.flow.modern or s.flow.stage!="trading" or not s.flow.flags.has("sign"): return false
	return s.harbor.trail.stories.read.has("bucket_tag") or (s.flow.acknowledged>=2 and s.flow.flags.has("reply"))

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
		"listen":
			if not asked or heard: return false
			heard=true
		"full","cover":
			if not heard: return false
			filing=what
			filed_on=s.day.day
			s.day.record("第七只桶 · "+sent_line())
		_: return false
	return true

func sent_line()->String:
	return "我托阿莫斯把整页照片交给工会。四个名字和住处都在。" if filing=="full" else "我遮住搭铺那一行，托阿莫斯只交六户的照片。"

func result()->String:
	if filing=="full": return "钱补给六户了。周婶拿去赎了缝纫机。库房也贴了清铺条。石师傅把铺盖卷扛到车棚，问我，雨大了往哪挪？"
	return "没露出搭铺的地址，四张床还在。工会退回了照片，说裁过的不算。周婶把欠条折回粮本里。她那台缝纫机还押在当铺。"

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
	if id=="jetty_scale" and public_name:
		return "磅房窗上贴着水摊那张纸的拓印。我的名字底下，有人写「那天我在后头排队。看见你拔钥匙了。」"
	if not filed_on or s.day.day<=filed_on: return ""
	if id=="carbon_leaf":
		return "玻璃底下塞了一张清铺条。石师傅把它翻过来，在背面画了车棚哪一块不漏雨。" if filing=="full" else "玻璃上多了个杯底印。库房门缝里透着光，还有人在铺上翻身。"
	if id=="bucket_tag":
		return "木架旁多了一段新缝的背带。踩缝纫机的声音隔着雨棚，一阵紧一阵慢。" if filing=="full" else "周婶在檐下用手缝背带。蜡线太粗，得拿牙咬着针往外拔。"
	return ""

func update(s,book)->void:
	if not available(s): return
	var read:Dictionary=s.harbor.trail.stories.read
	if not read.has("bucket_tag"):
		if seen_tip: book._add("第七只桶","阿莫斯问起断水那年西巷的旧桶签。晾衣巷木架旁那根旧绳，兴许还系着。","","document","","主线")
		return
	if not complete(s): return
	for row in book.records:
		if row.get("id")!="trail_waybill": continue
		if not asked: row.body+="\n\n手机里找阿莫斯。那一趟他掌方向盘，我坐他旁边。"
		elif filing=="": row.body+="\n\n工会还在等照片。我还没回话。"
		else: row.body+="\n\n"+sent_line()
		if read_result: row.body+="\n\n阿莫斯回信\n"+result()+"\n\n"+("出门遇见雨巷邮差，可以问问两家近况。" if not met_on else "邮差认得两家人。")
		break
	if asked:
		var words:=REPLY
		if heard: words+="\n\n"+VOICES
		if heard and s.harbor.registered:
			words+="\n\n老梁怕安置点把他漏了，托我添个名。石师傅怕厂里找到他，托我遮个名。"
		if remembered: words+="\n\n我问他，那一晚我干了什么。\n\n"+VIC+"\n\n"+APRON
		book._add("签字的人","我问阿莫斯，那两个字是谁写的。\n\n阿莫斯\n"+words,"","document","","人物")
	if met_on:
		var action:="雨巷邮差的车架只能再捆一瓶水。周婶替街坊排过队，石师傅值夜走不开。原封半升、验过能喝的水放包里，铺门口就能交给邮差。"
		if sent_on: action=delivery_line()
		if read_note: action+="\n\n阿莫斯回信\n"+outcome()
		book._add("末班邮袋",action,"","water","","支线")
