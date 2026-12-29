extends RefCounted
## 先有亲眼见过的事，再联想到来店的人。街上的孩子和客人的孩子不能凭猜测认成同一个。
static func update(s,book) -> void:
	var read:Dictionary=s.harbor.trail.stories.read
	var clues:Dictionary=s.trade.clues
	if read.has("palm_wheel") and clues.has("met:vitrine"):
		var hand:="来过店里的售票员说，他儿子就在我窗下等车。\n\n往后擦窗，跟孩子肩膀齐高的那一截，我得轻点擦。"
		if s.display.delivered>0:
			hand="我给售票员父子摆过一回橱窗。儿子在街上看见鲸，老子从车上看见船。\n\n如今再看水塔边那只手印，我有点后悔。早知道，该把灯往旁边挪挪，叫爷俩也看得见对方。"
		elif clues.has("asked:vitrine"):
			hand="售票员提过换线的事。他儿子还得在我窗下等多久？\n\n水塔边的相片印了两套。要是有一套能跟着车走就好了。"
		book._add("玻璃上的小手",hand,"","lens","","人物")
	if (read.has("supper_bell") or read.has("wage_ticket")) and clues.has("met:parcel"):
		var supper:="来店里给儿子挑东西的那位大姐，张口就是包里快塞不下了。我当时怎么没问问，她自个儿吃了没有？"
		if s.parcel.count>0:
			supper="我替大姐寄的那只包裹，孩子回信说，饭吃光了，回程票也收好了。\n\n「饭吃光了。」头回读，觉着这小子怎么连句想家都不写。"
		elif clues.has("asked:parcel"):
			supper="大姐说，拿起全家福，手就往回缩。送船棚那孩子也一样，一句话录了半天，先得把饭钱的事说清。"
		if read.has("supper_bell"):
			supper+="\n\n我拉了铃，想着能叫人踏实吃顿饭。那位母亲一口饭没咽完，已经在替儿子算工钱了。"
		else:
			supper+="\n\n我替人退回了半天工钱。怎么一想起这事，眼前偏偏是帮厨往围裙上擦手的样子。"
		book._add("饭吃了没有",supper,"","meal","","人物")
