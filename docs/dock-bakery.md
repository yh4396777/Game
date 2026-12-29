# 蒸烤炉与码头伙房

## 从第一炉面包到常供

1. 在可放机器的工位装一台蒸烤炉，选面包。两份谷物烤两个，一晚出炉。升到二、三级，能在同一晚烤四个、六个。配料不足可以缩到小批或撤回。亲手领过合格成品，炉边才有这台炉子的自动补货。
2. 把自家做的面包摆上主柜。当天有名额、街坊来替伙房带货时，先听到试吃和收货票的来由。一笔交够两个才收到票。只卖一个、拒绝或退出均无票。做其他生意不必先学烘焙。
3. 一次试送从炉边的收货票开始。开门前选两个、四个或六个，按伙房当天实际要货量封顶。车把往左拉够一段，再松手发车。拉回、半途松手、失焦、右键或 Esc 都能放弃。也能用键盘选择数量、聚焦「雇脚夫送货」后确认。收货前检查原件，货或报价有变便停下重看。
4. 伙房每个付 32 G，雇脚夫装箱搬运每趟 12 G。选六个会看到货款 192 G，扣脚钱可收 180 G。原料成本另外标在备货处，收据同时记入货款、实际用料成本与工资。送出后不可取回。只受理自制、有来料成本且未变质的面包。散车从后厨和背包选货。标记、手持、留用、许诺和未贴签订单占用的货都会避开。
5. 实际签收两车，伙房才随回票谈常供。接受后次晨起每天只从后厨收四个，按上述价格和脚钱结算。缺货整车不动，不收脚钱。愿意另配货时当天仍可雇一次散车。当天已签收后不能再发。早班车可在炉边停掉，原来的自动补货安排不随之取消。

## 当晚的回空车

脚夫早上装车。干船坞的司机夜里要把一只白漆写着 9 的周转箱送回西巷，副座空着。第一次来买面包的街坊会把第二只包好，让夜班尝放冷了的口感。替街坊买、炉子烤完和伙房收到整车分别算，前两件不能让车来。

- 装车前看票上的脚钱、能收的数量和还箱去处。两只净收 52 G，四只 116 G，六只 180 G，均未扣原料。散车、常供只要真的签收，当晚就有同一个座位。不会因订得更多或两种自动安排都开而多来一趟。
- 从分洪闸往东到干船坞，在下层走近车或点驾驶室。看见自己的箱子，司机说要回西巷。默认「先不走」。可拉把手朝车头开门，也能点「上车回店」或用方向键选定后回车。短拉、拉回、失焦、取消均留在原地。可以离开再回来。受击、躲闪、近身遇险或失去行动能力时，不能借车脱身。
- 人和身上的包一起回去。车斗不接散货，柜里的东西留在柜里。没有第二次脚钱，不动长街站点。搭车、另走一条路回家、整晚没出门，空箱都照还。回到铺子看后厨，下一趟签收它才又离开。没出过车的铺子没有这个箱子。
- 用 `py -3 tools/play.py test --suite return_crates` 复查。在隔离局里放好烤炉、成品和已取得的票，走两次散车、约定常供、次晨签收、夜探、从分洪闸带一台旧机回铺、常供少一只停送与同版读回。炉子、顾客和发车前的部分另跑 `dock_bakery`。见[实机对照](visual-audit.md#干船坞还箱车)。

## 船期与配料

前一晚用柜台上的收音机听 93.6 MHz。港务台只会说泊位和排船的情况。候潮、两船排队和暂时空泊各有不同的靠港可能。暴雨或装卸班停工时只有两份散单。次日的实收限量由同一航次确定，读档、摘价签或重排来客都不会重抽。拿过票以后，街坊来捎面包也会按当天的人手限制数量。早班长约每天四个，放弃大单日整车六个的机会，换取少人时的销路。

要连送，可在领过面包的二级以上炉子设「后厨」补到四个，提前存好谷物和储能。先做完、入柜，再发早班车。车走后只按已获授权的后厨面包补货单检查新的缺口，原料、电量、柜格与订单照常复核。新投的这批要等到下一晚。

## 界面与复查

沿用[同类经营界面记录](ui-sources.md#从实机到本作)里货台的原件与贴价关系、菜单里数量金额的位置。保留在现场选货和可撤回的手势。炉架层数对应批数，火色和热汽跟着在制状态，后厨上架随机器等级出现备料位、发酵箱和成品位。左边调整装车数，中间看这次的实物，右边核对货款和脚钱。按数量切换时钱和货都不动，收货后改看签收件数、实收额和木箱。脚夫握住车把，步子和车轮随车身一起动。少动态直接显示停稳后的姿势。回看票据只留装箱的车，不能再派一趟。

- [自动与实机脚本](../game/tests/dock_bakery.gd)覆盖第一次交货、按钮隐藏、鼠标拉车、短拉退车、失焦、按键确认、返回、留货和旧报价、缺货、真实跨晨两次自动续做、拒读残缺状态和同版恢复。图像模式关闭按键提示，分别检查普通、大字和深墨。
- [结算](../game/shop/dock_bakery.gd)保存介绍人、累计车次、常供炉号、晨检日期、最近交货日期与数量。关店结账后停止当日散车。早班款记进新一天账单，避免被昨日收据清理。
- [炉边操作](../game/ui/dock_bakery.gd)和[场景绘制](../game/world/bakery_art.gd)共用现有图标与[专用透明图集](../game/art/dock_bakery.png)。烘焙仍使用可走近的设备，发酵和成品架呈现炉况和库存。脚夫按车雇用，常供无需另开人事页面。

<details>
<summary>烤炉与货车的美术制作记录</summary>

使用内置 imagegen，透明背景。原始提示如下。

> Create one high-quality 2x2 TRANSPARENT sprite atlas PNG of four SEPARATE vintage bakery game props for an original post-industrial rain-swept 1940s harbor shop. Transparent alpha with empty space around every prop, clear empty central gutters, each object fully within its own quadrant. Equal square cells with wide padding. Each is a front view orthographic, with just a hint of top surface, painterly matte oil-gouache game illustration, tactile scratches, soot tarnish, muted warm grey, desaturated olive-black blued iron and bronze, dark natural wood, warm soft highlights from upper left, deep shadows. Highly legible silhouettes, aged physical realism, crisp painterly edges, no scene, no floor, no cast shadows or bloom outside silhouette. No people, no text or logos, no UI. Upper left: a modest compact cast iron baking stove on short legs; ONE wide empty black rectangular baking chamber open to us, one thin brass rail, a short stovepipe on the left, coal hatch below. Upper right: a larger version of same stove, two wide empty dark shelf chambers stacked vertically, with thin brass handles and offset ash hatch below, small flour sack accessory on top. Lower left: a third taller commercial version with THREE separate wide empty black horizontal shelf chambers stacked vertically for baking bread, tarnished brass thermometer, narrow chimney, bolted ash hatch on legs, elegant industrial flourishes. The baking chambers for all 3 units must be clearly front facing and dark so bread can be placed inside programmatically. Lower right: attractive empty low wood hand-pulled freight cart suitable for stacking bread delivery crates, side view on two spoked wheels with handle sticking out to left. Flat horizontal plank bed on top with NO side rails and NO load or cargo. No boxes. No extra props.

</details>
