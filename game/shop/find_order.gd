extends RefCounted
## 只比较眼前原料和还来得及交的单，不占货，不写承诺。专用拆取与常规箱柜共用。
const Lines=preload("res://shop/order_lines.gd")

static func for_piece(s,item:Dictionary,kept:int) -> Dictionary:
	if not s.flow.modern or not s.market.orders: return {}
	var orders:={}
	for order in s.market.orders.values():
		if order.due<=s.day.day: continue
		for line in Lines.rows(order):
			# 指定另一件原货的单也要先留够店里的货，分完再看能否交眼前这一件。
			if line.kind==item.kind:
				orders[order.id]=order
				break
	if not orders: return {}
	var best:Dictionary={}
	for row in Lines.allocation(s.inv,orders,s.inv.owned()):
		if row.left<=0 or not Lines.matches_kind(s.inv,row.line,item): continue
		var fits:bool=kept>=row.line.min_q
		if best:
			if fits!=best.fits:
				if not fits: continue
			elif row.due>=best.due: continue
		best={"name":orders[row.order].name,"q":row.line.min_q,"need":row.left,"due":row.due,"fits":fits}
	return best
