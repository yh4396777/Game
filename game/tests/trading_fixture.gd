extends RefCounted
## 关卡测试使用 Session.start(seed) 生成的店铺、货位和装备，日期与营业状态由各关卡设定。
static func prepare(s) -> void:
	assert(not s.flow.modern and s.run_id.is_empty())
	s.run_id=Crypto.new().generate_random_bytes(16).hex_encode()
	s.flow.modern=true
	s.flow.stage="trading"
	s.flow.rank=1
	s.flow.flags={"mobile":true,"read_tip":true,"bag":true,"prints":true,"till":true,"shelf":true,"sign":true}
	s.inv.field.mark("open_plate",s.inv.issue(),"installed")
	s.market.flags.shop_rank=s.flow.rank
	s.day.event_driven=true
	s.trade.event_driven=true
	s.skills.disabled=true
	s.run.untimed=true
	if not s.flow.floor_open(s,s.level):
		s.level=1
		s.feet=Vector2(305,615)
	if s.day.shop=="closed": s.flow.acknowledged=s.day.day
