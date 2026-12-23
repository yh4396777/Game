extends RefCounted

## 只合并展示。键保留第一件的原报价下标，确认时仍按该件的编号和原报价成交。
static func group(s,quotes:Array) -> Dictionary:
	var counts:={}
	var samples:={}
	for i in quotes.size():
		var row:Dictionary=quotes[i]
		# 只有同批现货和无牵挂的自有物品能叠放。回条仍逐件认领。
		var stock:bool=row.id.begins_with("stock-") and row.amount<0
		if not stock and (row.amount<=0 or row.warning!="" or row.has("lock") or row.id==s.inv.held or not s.inv.sellable(row)):
			counts[i]=1
			continue
		var sample:=row.duplicate()
		for key in ["id","x","y","rot","mirror"]: sample.erase(key)
		var signature:=[sample,s.inv.field.protected.has(row.id)]
		var first:Variant=samples.find_key(signature)
		if first==null:
			samples[i]=signature
			counts[i]=1
		else:
			counts[first]+=1
	return counts
