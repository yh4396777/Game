# 叙事对照｜人先来，事再落到柜台上

这十份记录沿着老雷的第一天、街坊回访和出门调查排。先看人物来意和身边的物件，再看什么操作会改变接下来的话。每篇把参考画面、雾港目前能做的事和还缺的验证分开写。

| 玩家此刻想知道什么 | 参考作品 | 雾港当前能重走的操作 |
| --- | --- | --- |
| 开头那幅画后来还能找到吗 | [肯塔基零号公路](肯塔基零号公路.md) | 从空雪茄盒看到桥，回二楼自己拿手机。初次开口的亮度还有问题 |
| 同一个人为什么今天改了口 | [林中之夜](林中之夜.md) | 听过家事，回访才有为早班留饭的托付 |
| 我那句话他还记得吗 | [极乐迪斯科](极乐迪斯科.md) | 问身份、问来路、催直说，黑雨衣各有回话，重载保留原来的问法 |
| 我怎么证明自己见过这座桥 | [NORCO](NORCO.md) | 米洛在楼下等，楼上翻过住院单才能拍旧画，手册上另有被遮住的记号 |
| 卖过什么与下次见面有什么关系 | [VA-11 Hall-A](VA-11%20Hall-A.md) | 老客尝过、现货合格、当面开口，才有预订。可撤回到原来的话 |
| 见过老梁算不算通知了小满 | [Beholder](Beholder.md) | 亲自捎口信，另一天再回靠窗的桌边，允许推迟 |
| 票背是谁写的，谁说了算 | [Pentiment](Pentiment.md) | 读票、翻背、去现场给饭或退票。读完不会花掉这张票 |
| 谁的机器，在哪儿听 | [Oxenfree](Oxenfree.md) | 窗边机器调到港务台，外出的放映机另有两盘可比较的样带 |
| 提示能不能少一点 | [Lacuna](Lacuna.md) | 现场听证人、看领薪表，把判断落到三只钟上。中途能离开 |
| 刚才给人看过，原件还在谁手上 | [STASIS BONE TOTEM](STASIS%20BONE%20TOTEM.md) | 旋转、播放、装包、出示、转交各有边界，撤销旧确认不会把东西送出去 |

另见[探索](../探索/README.md)、[手机与现场](../../手机与现场.md)、[纸图与手机交叉复查](../../review/纸图与手机交叉复查.md)。奥伯拉丁、看火人的取证和联络已在探索卷单列。

## 同一条街的三次核对

1. 从标题选新故事。看见桌上的旧画，暂停、切出、回到二楼。先拿手机，不读信也能背包。未读状态保留到续玩。接着用开店用例核对井边、水摊、上架和翻牌。亲手翻营业牌后会有走向柜台的一小段动作，手机里没有这个动作。
2. 让客人先说。柜台近景和现场谈话都核对下沿、说话者、原话、回答和重听。首位来客、黑雨衣、陶叔、码头工与小满并不共享一张自动生成的委托单。小满来信后要到楼下拉卷闸。回信前能去做别的事，未答应就不算接下。
3. 去外面取证。打开手记不能改写见过的人。看图、出示原件、把货交出去都有不同结果。六处机件既测做对，也测试错、半路离开、再到现场。隔离用例为覆盖分支会设置日期、库存和起点，不能把这些用例加起来算成同一个自然周目。

## 第一句台词的时机

在本轮开店实机中，首位客人问“老板，有吃的吗？”时，背景和脸还在变亮。用工程外脚本继承 [opening_016](../../../game/tests/opening_016.gd)，在 `greet016` 取景点逐次推进 1/60 秒，截取第 0、1、4、8、12、16、23、29 步。第 1 步截图后按回车，第 4 步已经出现三个回答。到第 8 至 12 步才较容易分辨脸。从首次采样开始计数，不能当作所有机器上的固定毫秒数。两次复跑得到相同的先后次序。

**待处理**。建议先看第一帧的面部和窗外轮廓，再检查台词、回答何时进入画面。正常看完、刚切到柜台就按确认、暂停后恢复和直接跳到下一名顾客都要再看。保留快速翻过已读台词的能力。

## 本作核验范围

本轮用 Godot 4.8，独立数据目录，1280 × 720，图形套件用引擎视口。下表数字只记这一轮各套件输出，列出的套件都报告零失败。不同用例覆盖有交叉。每一条分支的进入方式以测试源码为准。

| 范围 | 实际套件与检查数 |
| --- | --- |
| 当前片头、开店与故事状态 | [west_window](../../../game/tests/west_window.gd) 80、[opening_016](../../../game/tests/opening_016.gd) 163、[story_content](../../../game/tests/story_content.gd) 35、[story_019](../../../game/tests/story_019.gd) 3659 |
| 来客、手记、街坊和现场 | [conversation_paths_019](../../../game/tests/conversation_paths_019.gd) 376、[milo_visit](../../../game/tests/milo_visit.gd) 119、[neighbourhood](../../../game/tests/neighbourhood.gd) 300、[west_lane_errands](../../../game/tests/west_lane_errands.gd) 73、[west_lane_story](../../../game/tests/west_lane_story.gd) 185、[visitor_profiles](../../../game/tests/visitor_profiles.gd) 117 |
| 夜探和单件操作 | [wing_inquiry](../../../game/tests/wing_inquiry.gd) 2216、[wing_routes](../../../game/tests/wing_routes.gd) 448、[field_detail](../../../game/tests/field_detail.gd) 221、[field_turn](../../../game/tests/field_turn.gd) 89、[coastal_workshop](../../../game/tests/coastal_workshop.gd) 239 |
| 仅将图像输出改到工程外 | [visitor_input](../../../game/tests/visitor_input.gd) 81、[counter_space](../../../game/tests/counter_space.gd) 78 |
| 无头补测 | [visitor_input](../../../game/tests/visitor_input.gd) 72、[visitor_stage](../../../game/tests/visitor_stage.gd) 44、[cinematic](../../../game/tests/cinematic.gd) 15、[hands](../../../game/tests/hands.gd) 392、[cast_review](../../../game/tests/cast_review.gd) 20 个人物及复访、[record_story](../../../game/tests/record_story.gd) 零失败 |

无头结果只用于逻辑。未试听英语表演、空间声场或音乐，未做陌生玩家盲测，也未借这些结果认定每一个镜头、每一句对话都已达到参考水平。

## 比对材料

核对本地已有材料后，按[录像工作流](../../reference-video.md)从官方商店的公开条目取纯视频轨。命令行下载完成并稳定后，核对流、时长、完整解码和文件摘要，再按固定本地文件取帧。每支从第 3 秒起每 3 秒取至第 57 秒，其后从第 60 秒起每 6 秒取样。十支共 293 个时间点，另核对商店静图 123 张。各篇以片内秒数定位镜头，静图直链对应商店发布版本。以下摘要为 SHA-256 的前十二位，用于区分同名片源。

| 商店 | 片名 | 秒 | 取帧 | 静图 | 摘要 |
| --- | --- | ---: | ---: | ---: | --- |
| [肯塔基零号公路](https://store.steampowered.com/app/231200/) | Kentucky Route Zero trailer | 82.42 | 23 | 15 | `a132ded3e95e` |
| [林中之夜](https://store.steampowered.com/app/481510/) | Trailer | 78.37 | 22 | 8 | `f1d1171e5a77` |
| [极乐迪斯科](https://store.steampowered.com/app/632470/) | Disco Elysium - Date Announce and Features Trailer | 164.17 | 37 | 17 | `0e8f168645b9` |
| [NORCO](https://store.steampowered.com/app/1221250/) | NORCO Gameplay | 181.15 | 39 | 15 | `df4abd04b17e` |
| [VA-11 Hall-A](https://store.steampowered.com/app/447530/) | Final Trailer | 179.54 | 39 | 10 | `9a031ae85400` |
| [Beholder](https://store.steampowered.com/app/475550/) | Launch Trailer | 143.16 | 33 | 6 | `757f446d83ba` |
| [Pentiment](https://store.steampowered.com/app/1205520/) | Pentiment Launch Trailer | 87.80 | 24 | 14 | `7a02d90c252b` |
| [Oxenfree](https://store.steampowered.com/app/388880/) | Trailer #2 | 97.53 | 25 | 13 | `09b3f7012acd` |
| [Lacuna](https://store.steampowered.com/app/1364100/) | Release Trailer EN | 64.20 | 20 | 16 | `8f631f851981` |
| [STASIS BONE TOTEM](https://store.steampowered.com/app/1426010/) | GAME | 128.48 | 31 | 9 | `208eba50a15c` |

录像和静图留在工程外，没有拷入游戏。预告里的相邻镜头只能说明画面中可见的变化，规则优先核对开发者说明。没有把看过预告写成亲自完整玩过这十部作品。

[返回竞品目录](../README.md)
