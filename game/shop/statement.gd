extends RefCounted
## The final cash preview includes the rent and refunds that settle() will pay.
## Gross order value is never added to deposits already collected.
static func forecast(s) -> Dictionary:
	var bill: Dictionary=s.market.balance(s)
	var groups := {"商品销售":0,"订单收入":0,"商品采购":0,"店铺升级":0,"其他支出":0}
	var count:=0
	for row in bill.receipts:
		var group: String
		match row.category:
			"零售","代售","招呼": group="商品销售"
			"尾款","定金","工钱","订单奖励": group="订单收入"
			"采购","托运","货款": group="商品采购"
			"扩建": group="店铺升级"
			_: group="其他支出" if row.amount<0 else "其他收入"
		if row.category in ["零售","代售","尾款","工钱"]: count+=1
		groups[group]=int(groups.get(group,0))+int(row.amount)
	var owed: int=s.market.debt+s.market.rent
	var late:=0
	var pending:=0
	var rep:int=s.day.rep
	var released:={}
	# Follow settle() in order. A packed consignment earns only its outstanding balance.
	for order in s.market.orders.values():
		if order.due<=s.day.day:
			var stock:Array=s.market.locked(s,order)
			if stock.size()==order.qty:
				pending+=int(order.total-order.deposit)
				count+=1
				rep=mini(100,rep+3)
			else:
				owed+=int(order.deposit)
				released[order.kind]=int(released.get(order.kind,0))+stock.size()
				late+=1
				rep=maxi(0,rep-6)
	if s.day.day%5==0: owed+=50
	groups["订单收入"]+=pending
	var due := mini(s.day.cash+pending,owed)
	groups["其他支出"]-=due
	return {"rows":groups,"cash":s.day.cash+pending-due,"change":s.day.cash+pending-due-bill.start,
		"arrived":s.trade.arrived,"count":count,"late":late,"rep":rep,"released":released,"due":due,"unpaid":owed-due}
