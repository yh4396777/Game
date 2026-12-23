extends SceneTree
## 人物表、名额、旧订单与回访文本。所有负例只改内存副本。
const Cast = preload("res://core/cast.gd")
const Trade = preload("res://shop/trade.gd")
const Dialogue = preload("res://shop/visitor_dialogue.gd")
const WalkIns = preload("res://shop/walk_ins.gd")
var failed := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		push_error(message)
		failed += 1

func _initialize() -> void:
	var data := Cast.Content.table("customers")
	check(Cast.validate(data).is_empty(), "内置人物表")
	check(_identity(), "人物索引检查完整执行")
	check(_dialogue(), "回访检查完整执行")
	check(_batch(data), "批量校验完整执行")
	print("Cast catalog: %d checks, %d failed" % [checks, failed])
	quit(int(failed > 0))

func _identity() -> bool:
	var customers := Cast.customers()
	check(Cast.name_for("xiaoman") == "小满" and Cast.name_for("unknown") == "", "叙事名字和缺失名字")
	check(not customers.regulars.has("xiaoman") and not customers.buyers.has(Cast.person("xiaoman")), "纯剧情角色不占名额")
	check(Cast.face_for({"id":"dockreturn"}) == "dockworker", "回访造型")
	check(Cast.face_for({"id":"pickup-worker", "pickup":"worker", "name":"港口工人"}) == "dockworker", "替女儿拿口粮的还是那位工人")
	check(Cast.face_for({"id":"rain_return"}) == "rain", "回来问杯子的黑雨衣")
	check(Cast.face_for({"id":"pickup-9", "pickup":"9", "name":"酒吧老板"}) == "bar", "旧订单按熟客姓名找回")
	check(Cast.face_for({"id":"pickup-9", "pickup":"9", "name":"邮差"}) == "clerk", "旧订单普通买家")
	check(Cast.face_for({"id":"pickup-9", "pickup":"9", "name":"陌生人"}) == "pickup-9", "未知收件人不冒用造型")
	check(Cast.face_for({"id":"pickup-tao", "pickup":"tao", "name":"陌生人"}) == "tao", "陶叔预约优先")
	check(customers.prices.dealer == customers.prices.broker and customers.prices.steward == customers.prices.office, "报价引用")
	check(Cast.person("bar").likes.is_read_only() and customers.buyers.is_read_only(), "嵌套数据只读")
	for purpose in Trade.NEEDS:
		var id: String = Trade.NEEDS[purpose].id
		check(Cast.person(id).get("type") == "buyer", purpose + " 有对应买家")
	return true

func _dialogue() -> bool:
	var trade := Trade.new()
	var rng := RandomNumberGenerator.new()
	for id in trade.regulars():
		var visit := trade._regular(id, rng, false)
		Dialogue.prepare(visit, {"visits":1, "last":"sold"}, 10, {}, Trade._catalog())
		check(visit.more == Cast.person(id).speech.sold and not visit.line.contains("%s"), id + " 成交回访")
		check("上回" in Dialogue.question(visit), id + " 先问上次售货，再谈使用情况")
		Dialogue.prepare(visit, {"visits":2, "last":"refused"}, 10, {}, Trade._catalog())
		check(visit.more == Cast.person(id).speech.missed, id + " 未成交回访")
		check("上回的货" not in Dialogue.question(visit), id + " 未售出时不问使用情况")
	for buyer in Cast.customers().buyers:
		var visit := trade._ordinary(buyer, rng, 3, false)
		visit.kind = "wood"
		Dialogue.prepare(visit, {"visits":3, "last":"sold"}, 3, {}, Trade._catalog())
		check(visit.more == buyer.speech.sold and visit.line.contains(Trade._catalog().wood.name), buyer.id + " 回访商品")
	for who in WalkIns.ERRANDS:
		for kind in WalkIns.ERRANDS[who]:
			var visit:=trade._ordinary(Cast.person(who),rng,3,false)
			visit.merge({"kind":kind,"local_pick":true},true)
			Dialogue.prepare(visit,{},3,{},Trade._catalog())
			check([visit.line,Dialogue.question(visit),visit.more]==Cast.person(who).get("errands",{}).get(kind,[]),who+" 和 "+kind+" 的开场、追问与应答")
	for pair in [["keeper","cup","摔","哪间房","窗台"], ["porter","screw","螺丝","工头","自己推"], ["baker","water","和面","没水","水缸"], ["tailor","cloth","工装","舍不得","名字"], ["clerk","water","六层楼","电梯","三年"]]:
		var visit:=trade._ordinary(Cast.person(pair[0]),rng,3,false)
		visit.merge({"kind":pair[1],"local_pick":true},true)
		var price:int=visit.budget
		Dialogue.prepare(visit,{},16,{"strike":1},Trade._catalog())
		check(visit.kind==pair[1] and visit.budget==price and not visit.has("food"),"本地需求不得在写台词时换货或改价")
		check(pair[2] in visit.line and pair[3] in Dialogue.question(visit) and pair[4] in visit.more,pair[0]+" 身份、物品和追问连贯")
	var shopper:=trade._ordinary(Cast.person("porter"),rng,3,false)
	shopper.kind="water"
	shopper.water_min=-1
	Dialogue.prepare(shopper,{},5,{"water":1},Trade._catalog())
	check("冲工具" in shopper.line and not shopper.has("topic"),"清洗工具的水不套用饮水对话")
	shopper.street_pick=true
	shopper.ask_label="旧话题"
	check("街坊" in Dialogue.question(shopper),"街坊转介绍覆盖旧追问")
	check("105 G" in Dialogue.sale_line({"id":"first","budget":105}),"街坊回答首单预算")
	return true

func _batch(data: Dictionary) -> bool:
	var extra: Dictionary = Cast.person("bar").duplicate(true)
	extra.id = "qa_sailor"
	extra.name = "验收水手"
	extra.speech.requests = ["还有%s吗？"]
	data.characters.append(extra)
	data.characters.append({"id":"qa_narrator", "name":"验收旁白", "type":"voice"})
	check(Cast.validate(data).is_empty(), "同批增加熟客和故事人物")
	check(not Cast.has_person("qa_sailor"), "预检不会注册测试角色")
	var sample: Dictionary = data.characters.back()
	for bad in [{"id":"tao"}, {"id":"!"}, {"id":"free"}, {"id":"coast_qa"}, {"name":""}, {"type":"new_type"}, {"face":"missing"}]:
		data.characters[-1] = sample.merged(bad, true)
		check(not Cast.validate(data).is_empty(), "应拒绝 " + str(bad))
	data.characters[-1] = sample
	for bad in [{"likes":["bad_kind"]}, {"likes":[]}, {"budget":-1}, {"percent":1.5}, {"minimum":101},
			{"name":"陶叔"}, {"prices":[1,2,6,3]}, {"prices":[]}, {"price_like":"missing"},
			{"errands":[]}, {"errands":{"roll":["水","有吗","有"]}}, {"errands":{"cup":["杯子",""]}},
			{"speech":extra.speech.merged({"ask":false},true)},
			{"speech":{}}, {"speech":extra.speech.merged({"requests":["%s%s"]}, true)}]:
		data.characters[-2] = extra.merged(bad, true)
		check(not Cast.validate(data).is_empty(), "应拒绝 " + str(bad))
	return true
