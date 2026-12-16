# 雾港杂货铺 · design-v0.16.0 实施记录

本文记录当前 Godot 工程可以操作的路径、玩家权益和验收边界。正式设计基线为 DESIGN.md 的 design-v0.16.0，Core 与 Night 补充实施细则。原稿保留在提供的位置，未改写。版本核对使用原文件的 SHA-256。

| 文件 | SHA-256 |
| --- | --- |
| DESIGN.md | d2b34120a8f77bd5fc64ce4c1af308e3495dbe3960008e1b8e102ab6fb178cd4 |
| FogHarbor-Core-0.16.md | 1cdce0047b7110cd0eb6f04921a3ad8fb717a6168c4124a6228b63568181ccc3 |
| FogHarbor-Night-0.16.md | d156689e491bc1a4a4511a8173039c9dc192f9a89e11107f93c20ad3dc5a2c82 |

## 新档与旧店

新档从二楼老旧储物柜旁开始。老雷即维克·雷恩，52 岁，退隐后经营杂货铺。查看柜子与随身包，下楼出门，经过废井、摊位，到旧街木箱拿齐八件物资。回店后用手机中的「已订购」领取蓝图，在一楼装收银台和薄柜，手动陈列、挂牌、回二楼休息。只需一趟即可带齐，开店物资在挂牌前有防误丢保护。

首日没有营业报告，也不扣餐水。次日有 100 G 和 Lv.1 街边杂货铺。打开营业牌，收银台接待，选择商品，核对预算后确认。首位街坊可以买走价值 105 G 的罐头。可以说明缺货。普通顾客可略过，无耐心倒计时。提前打烊保留已完成交易，重要剧情和到期取货需完成。报告手动确认后才能出发或就寝。

依照确认的取舍保留钟点、低温、晚餐、饮水和压力。交互和换区推进钟点，只有确认上床才换日。每晚至多出发一次，开地图取消免费，夜探不限时。返店与撤回都结束本趟。按 E 走出口，撤回从手机操作。开包时夜探仍推进，面板接收输入。旧档复用原物品、背包容量、已开楼层和已经抽出的顾客，续玩跳过新序章。

## 手机和场景操作

主场景按 P 或点下方手机图标。按住听筒拖动，点击应用或用方向键和回车选择，Esc、右键逐级返回。底边有返回、主页、收起。Tab 或 B 管理背包，J 打开日志，C 切镜头，K 为近身回应，Q 为回声或喝止。场景键可从设置重绑。

| FOGNET 正式营业首页 | 实际用途 |
| --- | --- |
| 店铺升级 | 查看下一档开放内容、升级店铺或背包、购买建筑扩建。经营管理保留员工、技能、排产、制衣寄修和旧物陈设 |
| 设施商城 | 看蓝图及材料、重复建造、查看已装设备、收纳、重新摆放 |
| 商品订购 | Lv.2 起可选供应商，购物清单可增减、合并结算。已订购显示已付款运单。到一楼配送箱领取或补货到副柜 |
| 电话 | 01 至 06 对接街坊网络。可手拨、退格、挂断。回复阿莫斯后可登记 5730914 |
| 邮件 | 阿莫斯短信、回复、号码和系统通知。到货、封航与咖啡履约结果随状态更新 |
| 日志 | 同日天气、当地消息、墨镜线索与手记。顾客订单在店内墙板处理 |

序章与外出时只展示当时能用的入口。顾客订单和玩家采购分开。未结算的清单仅在当次会话保留。订单标记不锁主动销售。自动补货避开个人保留、锁定及订单品。主陈列柜由玩家手摆。副柜可改名，仍使用旧存档的 kitchen 标识。只有在店内非售货区可用自动补货。直接配送失败时货物留在箱中。

## 经营与夜探互动

| 环节 | 可复现结果 |
| --- | --- |
| 营业人数 | Lv.1 至 Lv.7 分别为 3–4、4–5、5–6、6–7、7–8、8–9、9–10。剧情和订单占用名额，必到来客多时先容纳必要来客。等级、身份与日期影响新名单和报价 |
| 熟客 | 老约翰偏好烟酒，酒吧老板收饮品，企业职员重品质，地下商人压价，退休工程师收旧电子品，收藏家收稀有物。失业工人的口粮、港口复航和酒吧回访影响后续来店 |
| 三袋咖啡 | 第 15 或 16 日从委托接单，已收 100 G。以转卖前余额 M 计，直接交货得 M＋260。卖给会所得 540，再花 300 补货并交货得 M＋500。转卖后缺货并足额退款得 M＋440。现金不足时保留待退差额 |
| 设备 | 蓝图与设备分开计价。各台的材料、等级与批次独立。材料和空间先核对，取消不扣。次日结算，满包保留待领批次。二楼东侧外梯到屋顶，可集雨或安装水处理设备 |
| 天气 | 场景、终端与部分生产共用日期和种子。酸雨暂停集雨，寒潮和高温可改变需求。第 16 至 17 日断桥，新配送单第 18 日到。近九小时降水史参与地面湿度 |
| 夜探 | 旧城为换区中心。新一轮物资只进空余空间，剧情原件有单独编号。地下黑市可补咖啡、寄售、限期回购，找回墨镜后可戴。夜间交锋可绕开或使用回应、回声与侧闪 |
| 收藏 | 二楼唱机工坊与旧港《空座》支线相连。用三张唱片试演六种有序组合，保留原件归属、借出、转交与回购状态 |

## 实现与验证

- [日期与里程碑](../game/core/day_flow.gd)记录序章、报告、确认日、结算日及配送流水。[会话](../game/core/session.gd)协调物品、市场、生产和夜探。现金由 Day 记账，[交易](../game/shop/trade.gd)在提交前去重、复核所有实际商品和预算。
- [手机界面](../game/ui/handset.gd)与[经营动作](../game/ui/store_actions.gd)分开。[配送](../game/shop/supplies.gd)按流水防重复结算，领取成功才注销运单。图标、余额、号码和按钮均由运行时绘制。
- [存档](../game/core/save_store.gd)保持 schema 2，内容版本 7，规则版本 3。读入旧格式后再校验。使用独立测试目录验证内容版本 4、5、6、当前版本、手动档和备份恢复，未写入真实玩家存档。
- 运行 `py -3 tools/play.py test` 可复查 39 个脚本和启动入口。重点脚本为 opening、opening_016、phone_016、pack16、settlement_016、facilities、facilities_ui、night_resupply_016、record_story、record_live 和 record_encounter。控制台测试不能替代[实机画面检查](visual-audit.md)。
- 仍有简化。自动补货目前只有一个普通副柜目标。手机里的设备、经营等复杂操作会打开专用面板。屋顶重载后从店内继续。长期经济平衡、所有角色与天气剧情组合、完整逐帧转描、每个机位的接触和真实全局光照均未验收。部分界面仍沿用旧版布局。

## 素材及最终生成提示词

两张透明原图均由内置 imagegen 生成。外壳不含可变文本。井口、摊位、木箱和配送箱分别裁取图集区域，在不同场景节点绘制。

### [手机外壳](../game/art/mobile.png)

~~~text
Game production art, UI prop. Single fully visible cutout of an original chunky, touch-screen rugged portable phone terminal used by a 52-year-old shopkeeper on a rainy industrial harbor, subtle near-future mixed with late 1990s marine electronics. Portrait canvas. Absolutely straight on front view orthographic, no perspective, no tilt, perfectly vertical sides and rectangular level glass, centered, full object with a narrow margin around. Aspect ratio of phone body approx 0.72 width to height like a wide PDA. A HUGE blank matte pitch-black rectangular display fills 85 percent of width and 79 percent of height, entirely empty for real game UI to be drawn later. Extremely restrained realistic painted illustration, muted blue charcoal anodized metal and worn black rubber, tactile physical bevels, few tarnished screws, narrow small grille earpiece above display, one brass-orange switch on side with rubbed paint, three dark inset horizontal physical navigation keys below display, small amber light, fine engraved harbor emblem. Subtle wear concentrated at corners where hands handle it, thin cold soft edge lighting from upper left and dim warm reflection on right. Believable dark painterly survival narrative videogame prop. No text on screen, no reflection across screen, no content or symbols on display, no keyboard, no extra objects or hands. Isolate just the device on fully transparent alpha background.
~~~

### [街景与配送道具](../game/art/opening_objects.png)

~~~text
An original game prop texture atlas on a fully transparent background, square canvas, FOUR isolated props, evenly aligned 2 by 2 grid. Each prop centered at 25% or 75% of width, 25% or 75% of height. No overlap, no captions, no text, no interface. Slight top-down but predominantly straight on side-view like a very realistic side scrolling game in a damp harbor town. Same realistic hand-painted fine brush shading with physical materials and restrained color on all assets, cool overcast ambient, soft muted amber incident light from above, dark matte surfaces, intricate wear in corners. TOP LEFT one open old circular maintenance shaft in the pavement with a black empty hole and iron rim, a low weathered worn striped barricade, two metal uprights, short loose chain hanging to one side, subtle reflection in puddle, top edge of hole a narrow ellipse, no surrounding pavement. TOP RIGHT a compact street vendor's waist-high wooden table on legs, with a row of small clear bottles of water in an old timber crate, worn cloth draped from one corner, little till and tin cash pot, very localized warm lantern light. BOTTOM LEFT one wide, low, hinged battered vintage wooden salvaged shipping chest with tarnished iron corner braces and a battered brass latch, lid slightly open. BOTTOM RIGHT one dark blue gray post-office rugged metal parcel bin for deliveries, two rolled newspapers and small paper packages inside, stencil with a faded yellow bird, lid propped open. No people, no setting, no background, no other props, clean isolated alpha margins.
~~~
