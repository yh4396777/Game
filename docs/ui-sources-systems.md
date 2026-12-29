# 雾港界面参考 · 生存、生产与夜探

下列链接指向实机截图、开发记录与官方手册。右栏是给雾港的设计建议。站在原地应能看出哪里能走，打开物件应能看出此刻能做什么，关掉面板后也应能记得这次决定的代价。

## 本地试玩版 0.8.0 的两个决定

- 对照[深空当铺](https://store.steampowered.com/app/4348910/?l=schinese)的柜台交易画面，先看客人和手里的东西，再看这单值多少钱。雾港用自己的主柜、街坊和实物成交。柜上同款货多时可以少卖几件，确认前能看到还会剩几件。成交后再从主柜和打烊单查实收。
- 对照 [ZERO Sievert](https://store.steampowered.com/app/1782120/ZERO_Sievert/) 的搜寻和随身物资画面，观察翻找时视线怎样在现场、容器和背包之间移动。雾港的横版街道保留在两扇窗口后，锁芯需要操作时才推到近景。返回原柜后，取货、放回与撤离各自独立。对照[本作实机记录](visual-audit.md#本地试玩版-080)。

## 场景与生存压力

| 参考 | 打开后看哪里 | 在雾港如何取舍 |
| --- | --- | --- |
| 这是我的战争 | [Game Developer 的逐屏分析](https://www.gamedeveloper.com/design/learning-and-improving-upon-this-war-of-mine-a-ux-ui-analysis)中搜 Shelter、Night Planning，配合[官方实机图](https://store.steampowered.com/app/282070/This_War_of_Mine/)。比较楼层分隔、局部光照、门边图标。 | 全景中留出连续的楼梯井，靠暖光和陈设辨认收银台、床与工位。可走通的普通门收起图标，悬停或靠近才标当前对象。 |
| 漫漫长夜 | [Hinterland 制作界面图解](https://hinterlandgames.zendesk.com/hc/en-us/articles/360042338131-Crafting-Interface)中的类别、材料要求、制作时间。 | 选中配方后把缺件和完工时间放在开工动作旁。缺水时优先区分原水和饮用水，其余身体状态留在查看页。 |
| 冰汽时代 | 对照 [Heating](https://interfaceingame.com/screenshots/frostpunk-heating/) 和 [Food, health and shelter](https://interfaceingame.com/screenshots/frostpunk-food-health-and-shelter/) 两张实机图，观察设施状态与生存需求怎样分开呈现。 | 在临近夜结或即将卖掉最后一份饮水时显示后果。平时让水桶、桌上的餐盘和墙钟传达余量与时间。 |
| 最后生还者 第二部 | [PlayStation 官方辅助功能演示](https://blog.playstation.com/2020/06/09/the-last-of-us-part-ii-accessibility-features-detailed/)中的 HUD Scale、HUD Background、Subtitles，以及[实机图库](https://interfaceingame.com/games/the-last-of-us-part-ii/)中的 Locked Door Inputs。 | 门锁操作贴近手部。字幕底色、字号和场景缩放分别调节。用 1280×720 和长中文品名检查，保留价格、数量、取消与确认。 |
| 求生之路 | [实机图库](https://interfaceingame.com/games/left-4-dead/)中的 Being Revived、Heal Teammates，配合 [Valve 的情境对白演讲](https://www.gdcvault.com/play/1015528/Do-Say-The-Right-Thing)。 | 只在确实可以帮忙时露出动作。送行前是否打过电话由角色的一句招呼体现，避免再弹一张任务回顾。 |

## 路线、搜集与回店

| 参考 | 打开后看哪里 | 在雾港如何取舍 |
| --- | --- | --- |
| 最后一站 | [车内路线图](https://interfaceingame.com/screenshots/the-final-station-train-map/)和[图库](https://interfaceingame.com/games/the-final-station/)中的 Battery、Dialogue。 | 门边纸图用地标、连线、圈选指明去处。只摘出影响当晚决定的潮水、渡船或缺口。行走时改由街牌与灯光接手。 |
| ZERO Sievert | [实机截图集](https://steamdb.info/app/1782120/screenshots/)及[官方游戏页](https://store.steampowered.com/app/1782120/ZERO_Sievert/)中的 Looting and Questing。对照外出搜集与返回据点的任务。 | 开箱时并列随身格与箱内物，先看能否带走。保留一条记得住的返店路线，借潮水改变绕行和额外收益。 |
| 逃离鸭科夫 | [实机图文](https://intoindiegames.com/walkthroughs/escape-from-duckov-walkthrough-part-1/)中的 Warehouse Storage and Vending Machine、Storage Expansion，并对照[官方基地介绍](https://store.steampowered.com/app/3167020/Escape_from_Duckov/)。 | 回店只点出能补明日口粮、交单或完成建造的货。升级工位时显示新容量和花费，完整配方放回工作台。 |

## 经营与物品工具

| 参考 | 打开后看哪里 | 在雾港如何取舍 |
| --- | --- | --- |
| 异星工厂 | [开发日志第 337 期的统计界面](https://www.factorio.com/blog/post/fff-337)及[产消统计图解](https://wiki.factorio.com/Production_statistics)，看相同时间范围内的产出与消耗。 | 日志按品类对照做出、卖出与余量。仅在打开账本后显示滞销和缺口，场景里保留实物变化。 |
| Cataclysm DDA | [官方界面文档](https://docs.cataclysmdda.org/USER_INTERFACE_AND_ACCESSIBILITY.html)中 Figure 4a、4b 的选中项与详情排列，另看[物品组生成规则](https://docs.cataclysmdda.org/JSON/ITEM_SPAWN.html)。 | 列表滚动时详情跟随当前选中项。给设计者的试抽页分开显示独立概率和池内权重。玩家已打开的箱子保持原样。 |
| 磁带妖怪 | [实机图集](https://wiki.cassettebeasts.com/wiki/Category%3AScreenshot)中的 Party menu character stats、Party menu combined stats、Townsfolk Rumour，以及 [Godot 开发者访谈](https://godotengine.org/article/godot-showcase-cassette-beasts/)。 | 人物页先看当前搭档和本次加成，详细数值收进选中页。编辑器里的商品预览复用实际背包格与图标，便于逐件核对占位。 |
| OpenTTD | [官方站点列表图解](https://wiki.openttd.org/en/Manual/Station%20list)里的货类筛选、等候量与服务评分，另看[仓库说明中的旧档兼容目标](https://github.com/OpenTTD/OpenTTD#readme)。 | 仓库和备货共用商品筛选。缺货的订单仍留在列表里，避免数量归零后消失。读档时按稳定 ID 恢复库存与近路。 |
