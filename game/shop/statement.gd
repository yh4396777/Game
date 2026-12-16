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
			"尾款","定金","工钱": group="订单收入"
			"采购","托运": group="商品采购"
			"扩建": group="店铺升级"
			_: group="其他支出" if row.amount<0 else "其他收入"
		if row.category in ["零售","代售","尾款","工钱"]: count+=1
		groups[group]=int(groups.get(group,0))+int(row.amount)
	var owed: int=s.market.debt+s.market.rent
	var late:=0
	for order in s.market.orders.values():
		if order.due<=s.day.day:
			owed+=int(order.deposit)
			late+=1
	if s.day.day%5==0: owed+=50
	var due := mini(s.day.cash,owed)
	groups["其他支出"]-=due
	return {"rows":groups,"cash":s.day.cash-due,"change":s.day.cash-due-bill.start,
		"arrived":s.trade.arrived,"count":count,"late":late,"due":due,"unpaid":owed-due}
