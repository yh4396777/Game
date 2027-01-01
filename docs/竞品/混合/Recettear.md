# Recettear 道具店｜柜台前的一次出价

## 什么在报价前就能看到

[官方商店说明](https://store.steampowered.com/app/70400/Recettear_An_Item_Shops_Tale/?l=english)明确玩家能去市场拿货，也能和冒险者一起下地城，回店再考虑价钱与陈设。以下核对发行方静图，未用静图推断动画节奏、随机权重或取消结算。

1. [店内](<https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/70400/ss_9b32a4b2a712d3879627bcb4761612ba0ac65487.1920x1080.jpg>)有伸向中间的陈列台。不同颜色和外轮廓的货分在台面四角，留出人能经过的空道。[走到屋外](<https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/70400/ss_c078d1b99ea8ca583ef2f1397758416f81d56422.1920x1080.jpg>)，离开居住区的路线靠草地、石板路和屋檐区分。
2. [选货](<https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/70400/ss_042cae28128a491b622bb71ffb37b828c43a35cf.1920x1080.jpg>)时两个人仍站在左右，右侧只摆这次可选的货。对话留在底边。[出价](<https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/70400/ss_0e4b950baa1269cc9f2180032df91966b866e39a.1920x1080.jpg>)时数量变成一件货和中间的一行数字，有明确的基准供比较。客人身后仍有柜台。先辨来客和实物，再决定报多少。
3. [冒险](<https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/70400/ss_65bfdfcfaea2f606cc3fe1d889db6252f6890fcd.1920x1080.jpg>)时战斗发生在角色脚下，边缘显示状态。店铺里的报价框、人物半身像都让位给场地与敌人的距离。

## 在雾港保留两种货源

普通材料有钱能补，冒险能顺路带。上架前由玩家挑保哪一件，同种货若已经留给订单，来买现货的客人不能把那一件也算上。检修班开口时先说用途，再问能捎多少，玩家可以只卖一包。价格、品相和最终到手金额留在实际选货处，省去额外的成交页。

**已核**　[货源与订单](../../../game/shop/street_prices.gd)先排除封存、预留和实际订单占用的件。[零售与熟客](../../../game/tests/retail_growth.gd)检查昨夜货、移柜、重复询价和隔日同一人的记忆。[检修班](../../../game/tests/gantry_shift.gd)另查客人到店后把其中一件留用，旧报价失效。卖一包照常入账，不报试车。[打烊小票](../../../game/shop/street_prices.gd)只在实际卖足两包后写明当晚天车道试车，隔天不再印这条消息。小票断言后加，旧日志只证明当时的成交与试车规则。

**取舍**　老雷有自己的住处，不加欠债倒计时。也不把夜探交给雇员。学习店里货物和客人之间的直接联系，保留亲自选择冒险地点与回程的代价。

**待测**　换上同种的低品相原件后，让第一次玩的人指出本单报的是哪一件、哪一件还留在店里。再以手头没有修理包、只有一包、三包都被预留为三组，看他能否从柜面判断要不要再生产。
