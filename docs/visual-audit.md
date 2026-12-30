# 雾港杂货铺 · 全场景美术与动态复查

## 干船坞还箱车

Godot 4.8，1280 × 720，关闭世界操作标记和按键提示。两套隔离会话分别从炉边试送和当晚返程核对。图中的余额、日期和炉子来自测试布置。

| 现场 | 复查所见 |
| --- | --- |
| [核价](../output/return-crates/cart-large.png) → [发车](../output/return-crates/signed-large.png) | 大字下六只面包占三摞，签收后的顶箱露出 9，货款与脚钱分别列。再开收货票不重播脚夫 |
| [没有送](../output/return-crates/no-truck.png) → [签收过](../output/return-crates/approach-normal.png) | 同一段下层街道。未签收时没有车、司机和隐藏点击区。有车时点车能走近，楼上看得见车，不能越层敲门 |
| [司机](../output/return-crates/cab-normal.png) → [大字](../output/return-crates/cab-large.png) → [拉门](../output/return-crates/pull-normal.png) | 老雷站在箱号右边，司机站在后轮的临街一侧。两人对面说话。拉的是现场车门，松一半或失焦关回，未开出第二个车窗。键盘默认留下 |
| [返店](../output/return-crates/empty-box.png) → [回票](../output/return-crates/receipt-ink.png) | 两个案例分别核对。常供送四只的当晚，分洪闸旧机随包回来，空箱在水池下。另一次送两只，深墨回票保留 52 G 和还箱结果 |

测试走过鼠标、键盘、短拉、失焦、失效收据、复访、同版续玩及已有长街站点。未计入真人盲玩、自然经济下首次到达时长、全套天气与宽屏组合。司机对白为游戏内文字，完整的挪绳镜头和冷面包表演留在分镜。

## 《停火那晚》与短信

本地试玩包 [FogHarbor.exe](../dist/truce-win64/FogHarbor.exe) 使用独立的 `FogHarborTruce` 目录。从新版开局，存档版本见[第七只桶](west-water.md)。抢先查看[片头](../dist/truce-win64/FogHarbor-Truce.mp4)或阅读[剧情分支](truce.md)会提前知道七号车的来历。

| 取景 | 在 1280 × 720 的窗口中复查 |
| --- | --- |
| [收信与追问](../dist/truce-win64/Messages.png) | 第一条短信钩住手印。普通、150% 两种字号都能直接看见废井的位置。关掉标记和键位，用收起键上方的发送键追问。未发送时离开，后续没有老雷的提问。 |
| [选话、草稿与发送](../dist/truce-win64/Reply.png) | 三句答话试过退回、点叉和发送。返回后重进不重复发信。深墨下查看长消息，滚轮和翻页键能回到开头，回复固定在下方。 |
| [会话列表与街坊来信](../dist/truce-win64/Inbox.png) | 头像、姓名、主题和未读点能同时辨认。从小满的信回到托事，其他人的信仍是未读。交水单前分别试过退回、交整页、遮住末行。 |
| [从床沿到天亮](../dist/truce-win64/Overnight.png) | 首晚港面由雨入晨，第二晚切到栈桥。取景测试另按连续 56 夜检查天气和船期，未逐夜观看全部组合。 |

直接启动 Windows 包并退出通过。另用同版引擎加载该包的资源跑图形测试。手机 1542 项，街坊 176 项，片头 93 项，首日引导 728 项，水单 330 项。过夜测试曾在结束后异常退出，另有一次截图间切换窗口中断演出。测试改成清空界面、等绘制结束后再退出，隔离截图期间的外部失焦，仍单测失焦暂停与恢复。随后独立连续四次各 71 项通过，退出码均为零。剧情分歧用隔离进度验证，未按自然客流从头走完所有组合。

## 引导分支与字号复查

本地包 `dist/v0.8.0-guidance-win64/FogHarbor.exe` 以 0.8.0 的柜台镜头版为底，保留过夜演出。未并入同时开发中的另一条剧情。存档结构 17、内容 21、规则 18、设计 0.24.0 均沿用这个底版。见[按经历分支](ui-review.md#引导按经历分支)和[排版规则](FogHarbor-UI-Standard.md)。

| 同一处操作 | 实机检查 |
| --- | --- |
| 裁布、收好、再挑一件 | [原先](../output/guide-ui/desk-before.png)首件做完立刻列六种，完成回执压在页签上。[收好布贴](../output/guide-ui/desk.png)后只接上手边的布活。[翻样册](../output/guide-ui/catalog.png)才看其它配方。按 Esc 回原件，[满包](../output/guide-ui/full.png)时保留用料。另查[分料](../output/guide-ui/materials.png)的物名与品相分列 |
| 找图、核料、返回 | [初次查看](../output/guide-ui/plans.png)先列两三张。主动展开后查看[木工台](../output/guide-ui/mill.png)，数量与成品名不拆行，取消后[回到原页](../output/guide-ui/return.png) |
| 整箱货到店 | [原先](../output/guide-ui/manifest-before.png)单价换行压住瓶装水。[大字](../output/guide-ui/manifest.png)和[深墨](../output/guide-ui/ink.png)复核同一张 12 件运单，单价在品名下，变质提示在右边 |
| 翻柜、看地面、收起 | [原先](../output/guide-ui/drawer-before.png)柜名压住散落物。[现在](../output/guide-ui/drawer.png)柜名与切换动作分开，[折叠](../output/guide-ui/fold.png)后不占关闭键位置。[寄存孤品](../output/guide-ui/stash.png)保留两条清走风险 |

图由 Godot 窗口渲染，使用隔离进度及模拟键鼠输入。手作、手机、背包以 1280 × 720 检查，图纸以 1600 × 900 检查。另从导出的 EXE 读回资源运行 `handcraft`、`pack_windows_019`、`phone_016`、`false_bottom`、`production_ui`。没有做陌生玩家盲测。通话、批发等既有入口仍受店级影响，本轮没有改动它们的交易条件。

## 本地试玩版 0.8.0

从 0.7.0 的 `d78f9cd` 分出，用 Godot 4.8 导出 `dist/v0.8.0-win64/FogHarbor.exe`。这份本地包保留 0.7.0 的开场和晾衣巷货源。另行开发的西巷叙事和晾衣架改动没有并入。包内设计 0.24.0，存档结构 17、内容 21、规则 18。

按[先看实物，再动手](ui-review.md#先看实物再动手)复核。下面截取实机过程中的不同机位，来自隔离进度。出货、选货和夜探分别布置现场，绝品用固定抽取结果复现。

| 玩家在做什么 | 画面与核对结果 |
| --- | --- |
| 找到能动的柜底 | 对看[未开](../output/harbor-080/pump.png)和[已开](../output/harbor-080/pump-open.png)。鞋印停在柜前，封签从完整变为撕断。取空上层仍能进柜，旁边掉了货也有提示 |
| 回店学手艺 | [二楼手作台](../output/harbor-080/04-desk.png)用针组原图。[关掉按键提示的试转](../output/harbor-080/05-learn-pin.png)能看见磨痕。卡针后可以松手重试，锁芯到位再压把手。取消回到练习锁或刚才选中的货 |
| 决定拿不拿 | [罗盘揭晓](../output/harbor-080/11-find.png)时仍在柜内。大字下可见基价和滤罐实际余量。把原件放回、重拿、续玩、耗尽和撤离各自核对位置和入账。双封另验同层值守、交手、两道锁和一次结算 |
| 决定做几批 | [三级蒸煮锅](../output/harbor-080/production-three-large.png)同屏看得到六份谷物、三批面包和完成时间。核对减量、退料、满柜、停补及过期报价 |
| 卖掉还是留用 | [选六留三](../output/harbor-080/shift-large.png)可见现有加价和再凑一档的差额。确认前撤回保留钱货，结账后只记一次加价 |

封条与针组检视看过 1280 × 720 和 1920 × 1080，经营页另看普通、大字与深墨。键鼠、失焦、选中返回、存档拒读和断写恢复分别走自动化用例。用导出的 EXE 作为 Godot 主资源包，另跑了 `false_bottom`、`production_ui` 和 `counter_growth_ui`。这些检查不代表新玩家一定能无提示完成操作。尚未做陌生玩家盲测、真实读屏器全程操作或长期经济平衡试玩。

[夜探、手作台和街头交谈](night-review.md)单独记录改前问题、改动、复测范围和未验证项。

## 西巷叙事试玩版 0.7.1

从用户指定的 0.7.0 单独导出，和上面的 0.8.0 各自独立。使用 Godot 4.8，存档目录 `FogHarborWestLane071`，结构 16、内容 21、规则 18、设计 0.23.1。见[《七点开门》与西巷的第一笔生意](west-lane-film.md)。供复查的[源码差异包](../dist/FogHarbor-WestLane-071-source-delta.zip)只含相对 `d78f9cd` 的 64 个新增或变动文件，在该版本的干净副本上使用。保留当前工作区另行开发的内容。

- 由[主菜单](../output/west-lane-071/title.png)选择开始，分别检查内嵌资源的 17 个镜头、标题和卧室，共 19 帧。单独启动 Windows EXE 无界面模式，正常退出。独立影片 1600 × 900、24 帧每秒、1872 帧，两轨合成后与画面均为 78 秒。
- 用内嵌资源在 1280 × 720 下连续播放。用 Dummy 虚拟音频驱动时音频时钟慢于墙钟，这次实测经过 86.55 秒回到清晨七点。[片尾横放的手机](../output/west-lane-071/phone.png)到[床头](../output/west-lane-071/bedroom.png)再到[玩家接手](../output/west-lane-071/control.png)，首日预报和窗外都保留雨。完整播放后不再弹重复自白，跳过保留一句文字。已试听 MP4，未实测玩家声卡的延迟和扬声器效果。
- [来信](../output/west-lane-071/amos.png)、[水摊](../output/west-lane-071/stall.png)、[柜前](../output/west-lane-071/customer.png)、[追问](../output/west-lane-071/scraps.png)、[打烊](../output/west-lane-071/report.png)、[回看](../output/west-lane-071/route.png)连续走普通与大字深墨两遍。片头 126 项、首日 694 项图形检查通过。另跑 19 组无界面用例，含手记、材料、地图、聊天、手机、天气、断写恢复、终局保护及 0.7.0 版本字段拒读。没有做陌生玩家盲测。

## 西巷开场与夜班生意（早期版本）

Windows 单文件 `dist/west-lane-win64/FogHarbor.exe`，Godot 4.8，1280 × 720。存档结构 16、内容 19、规则 17、设计 0.23.0。先读[西巷这扇门](harbor-design.md#西巷这扇门)看每句消息从哪里来，再看[材料去向](trail.md#分料与路径)。本地预览 `dist/FogHarbor-LastShift.mp4` 用[片头回放脚本](../game/tests/last_shift.gd)按 24 帧每秒导出，去掉右上放映按键，保留字幕和环境音。

### 从标题进入二楼

用 Godot 加载 EXE 内嵌资源，从标题按回车连续跑过[雨港](../output/west-lane/screens/live0.png)、[车窗](../output/west-lane/screens/live1.png)、[钥匙](../output/west-lane/screens/live2.png)、[西巷](../output/west-lane/screens/live3.png)，落到[二楼](../output/west-lane/screens/live-bed.png)。一次实测 24.17 秒。车轮、雨水、钥匙和工人的落点共用背景镜头，避免运水车越到船上。独立测空格、Esc、鼠标按下松开、切窗、[大字深墨与减弱动态](../output/west-lane/screens/shift-quiet.png)。片头内没有出账、替拿手机或创建进度。新局存下，重新创建场景，续玩保留同一局并直达游戏。

旧档确认先于片头。隔离目录测了拒读、取消、断写恢复和终局保护。片头播到一半，外部若改动了待保留的旧档，结束后应回到能操作的标题，说明原因并保留原件。见[片头](../game/tests/last_shift.gd)和[读写路径](../game/tests/persistence_paths_019.gd)。

### 从开店到第一次起雾

| 连走的页面 | 重点复查 |
| --- | --- |
| [老搭档的信](../output/west-lane/screens/amos-opening-large.png) → [问水价](../output/west-lane/screens/stall-offer-large.png) → [说起西巷](../output/west-lane/screens/stall-price-large.png) | 信里有箱子的来处，水摊上可以离开。停在问价不会替老雷答应开店 |
| [第一位客人](../output/west-lane/screens/first-request-large.png) → [追问](../output/west-lane/screens/first-more-large.png) → [打烊](../output/west-lane/screens/first-thought-large.png) | 大字复述原会漏掉巷名，已收短为同屏可读。普通和大字深墨分别试过追问或略过、成交或拒绝。复述不重复入账 |
| [临街的小店](../output/west-lane/screens/first-shop-large.png) → [夜班的路](../output/west-lane/screens/first-route-large.png) | 初见和转述分开。没问路就没有第二条。听过能在成交前回看，续玩保留 |

### 从店里的决定回到街上

| 画面 | 结算检查 |
| --- | --- |
| [拆发条](../output/west-lane/screens/punch-normal.png) → [装簧](../output/west-lane/screens/confirm-large.png) → [领取](../output/west-lane/screens/claimed-ink.png) | 改装仅作用于这一台。相同原料从 2 包到 3 包。检查留货、取消、背包满、跨夜与重新授权续做 |
| [试音](../output/west-lane/screens/large-test.png) → [出价](../output/west-lane/screens/ink-offer.png)或[被拒](../output/west-lane/screens/refused.png) | 三种故障、四档复购品相。取消或压价过低不扣钱。当日被拒后重开页面不能继续收这台机器 |
| [三号索](../output/west-lane/screens/print-station.png) → [翻箱](../output/west-lane/screens/print-box.png) → [制衣](../output/west-lane/screens/print-confirm.png) → [西潮过管](../output/west-lane/screens/print-wade.png) | 同一台修好的收音机分档试卖和自用。样例实收 64 G，留用则可选三根货索。用带回的油布做衣，分档试卖得 70 G（含当天加价 30 G），自穿过管耐用 32 降到 31。互斥分支不能把收益相加 |
| [交粮](../output/west-lane/screens/baker-offer-large.png) → [包满](../output/west-lane/screens/baker-full.png) → [取面包](../output/west-lane/screens/baker-collected.png) | 未交粮不欠货，次晚才可领。只放得下一只就两只都暂存。吃掉一只，另一只计鲜度并可出售 |

导出副本通过 55 组无界面检查。另用图形模式复跑片头、首日、发条、收音机、面包师五组。独立 EXE 分别做图形和无界面启动。经营分支测试固定日期、补齐部分材料并直接定位到场景，覆盖同件实物的去向和结算。成交价是该局样本。尚未让初见玩家全程自由试玩，无法据此判断路线发现率、长期经济平衡或共情程度。蓝印长雨衣沿用雨衣图像，款式靠名称和来路识别。

## 从铺门口的篷布到下一趟夜探

本机 Windows 试作版 `dist/night-trade-win64/FogHarbor.exe`，Godot 4.8。存档结构 11、内容 15、规则 12、设计 0.23.0。旧版不能续玩。用隔离目录核对新局、同版读写、拒读、取消、写入中断与终局保护。以下截图来自导出所用的工程副本，1280 × 720。单文件另测了图形和无界面启动。

| 玩家在做什么 | 画面与操作 |
| --- | --- |
| 决定要不要花钱出门 | [临街门](../output/night-trade/screens/large-door.png)保留免费推门。[换芯](../output/night-trade/screens/ink-filter.png)把代价、余款与当晚效果放在一起，焦点落在“先不换”。回车取消、失焦、旧确认和连按都不会重复扣费。 |
| 比较原料与手作 | [篷布辊](../output/night-trade/screens/large-source.png)先看带回后的品相和两种加价。按住才裁下。回店过夜后在[分料](../output/night-trade/screens/normal-sort.png)比较现钱、加工和补窗，也能从[小件](../output/night-trade/screens/large-recipe.png)做布贴。[确认前](../output/night-trade/screens/large-sew.png)按 Esc 留住原料。 |
| 决定是否摆柜 | 同一件布贴从[还在包里](../output/night-trade/screens/large-bag.png)到[摆上主柜](../output/night-trade/screens/normal-gate.png)。[报价](../output/night-trade/screens/large-quote.png)里已含加价，右键撤回不入账。[打烊](../output/night-trade/screens/large-report.png)能对上这笔实收和[店铺页](../output/night-trade/screens/large-upgrade.png)的余额。 |

[连续经营回放](../game/tests/night_counter.gd)从空店开始，省去寻路和等客动画。16 个种子各复制同一块布的归店存档。第 3 天按完整来客名单交易，直接上柜收 18–21 G，裁成布贴再上柜收 40–45 G。买口粮 10 G、吃下去、换芯 28 G，再次出发。只算这两项，余 2–7 G，尚未计入饮水等其他开支。

键鼠回放用同一个种子复看普通、大字、深墨。为复看最后一单，保留一位实际排到的买家，上架直接调用库存移动。另一组对照从收账后分开，留钱或花 180 G 换包。第 4 天同一处的布料分别保住 57 与 64 分，做成布贴实际卖出 42 与 45 G。加价随实物走，防潮能否提高成交价还取决于是否跨过品相档。

[供货抽样](../game/tests/trail_content.gd)对每档各抽一万次品相。高风险档的布料过门后达到 80 分的比例，普通包为 30.07%，防潮包为 54.97%。抽样只比较已找到的料，未计遭遇、撤回与背包空间。还需真人盲测能否自己发现上柜和再投资，以及长线是否只重复取门口的布。

## 试玩版 0.6.0

Godot 4.8，1280 × 720。可逐张打开同一批实机画面。设计参考见[手机与现场操作](ui-sources.md#试玩版-060-的手机与现场操作)。

| 路径 | 实机复查 | 已验证 |
| --- | --- | --- |
| 首日到开张 | [初次来信](../output/harbor-060/screens/first.png) · [拿齐货后](../output/harbor-060/screens/street.png) | 先读短信再取包。旧街远处按 E 不代走。实物可点，走近才有键位。拿完货点亮街灯，箱边按 E 仍开箱。 |
| 手机与手作 | [桌面](../output/harbor-060/screens/phone.png) · [店铺](../output/harbor-060/screens/shop.png) · [日志](../output/harbor-060/screens/notes.png) · [工位](../output/harbor-060/screens/desk.png) | 短信、日志与现货固定在上排。先看实物和用途，确认后扣料。按拿到的材料找回原配方，九种材料分别复查。同一趟回店后，夜里只看开工时间，次晨可直接进工位。 |
| 夜探 | [余量](../output/harbor-060/screens/night.png) · [撬锁](../output/harbor-060/screens/lock.png) · [背包](../output/harbor-060/screens/pack.png) · [回店转场](../output/harbor-060/screens/cut.png) | 不计算返程。开包停表，换区和读档不重装滤罐。锁芯失焦释放，压把手后仍须手动取货。不同格宽之间拖放，预览和落点共用同一个计算。 |
| 老雷 | [修整前](../output/harbor-060/screens/keeper-before.png) · [修整后](../output/harbor-060/screens/keeper-after.png) | 同机位正脸，另看两侧 44° 和 86° 的皮肤、墨镜与夜灯。重做颌颈、颧骨、眼睑、耳廓和鬓角。分离服装与皮肤的采样，收住手电过曝。 |

图形测试覆盖普通、大字、深墨及部分减弱动态组合。桌面应用齐全、低余量和背包窄缝使用专门准备的场景。没有对所有显示器、改键组合或初次接触游戏的真人样本作验证。[经济试算](../output/harbor-060/README.md)单独列出方法和边界。

## 六区室内与值守

- [六区路线与复查方法](night-atlas.md)。OpenGL 抓取 79 个主机位、34 个上层、6 个偷听点和 12 个楼内捷径端点各两种开关态，合计 143 张。巡查缩略图后调整了地下墙脚、水面、书架、床铺与宴厅摆设。门框、部分墙面与同类家具仍复用。尚未逐张复核全分辨率及所有天气。落料桥新增的击断状态由轮盘测试另拍。
- [分房截图](../tools/wing_shots.gd) 使用独立 APPDATA 和图形模式。由工程根目录运行 `godot --path game --audio-driver Dummy --rendering-method gl_compatibility --resolution 1280x720 --script "$PWD/tools/wing_shots.gd" -- "$PWD/build/rooms-$(Get-Date -Format yyyyMMdd-HHmmss)"`。输出目录必须不存在，按 shots.csv 对照建筑层、局部层与脚点。脚本在沙盒摆位和模拟门闩，另用 wing_routes 和 wing_inquiry 验证真实操作。每次换画材后同时看主层、夹层和进出两侧，检查遮挡、接地和受光。
- 五条直街有单灯、双灯侧门。复测进入、按键折返、鼠标中断、供电和回店。安静经过在岗人员时，他们听声侧身让路。落地声先于避让。刃口前摇和命中已拍，受击沿用原动作淡出，尚无独立倒地动作。
- 老雷新版头部有正面、斜面、近侧与灰模对照，眼神和发束仍需调整。斧、气枪、手电在实机取过持用画面。路过时不出现操作、耗弹与不可逆后果的提示条。打烊对白、主动查看和声音字幕仍可出现。
- 此前 4,689 张全场景截图的自动错误为零，仍有 879 个候选，其中轮廓 718 个。场景筛查早于新增室内及最新头部、武器、静默界面改动，不能据此宣布本版全部机位验收通过。

## 订货、店铺与沿海交货

Windows 上用 Godot 4.8 Compatibility，1280 × 720，隔离存档。以下来自本地实机，图保存在构建目录。覆盖普通和大字、鼠标键盘、取消、返回、读档和跨日。尚未逐项检查手柄、其他分辨率和不同语言的换行。

| 玩家决定 | 已看过的图与判据 |
| --- | --- |
| 要不要发船 | [大字三港确认](../build/dialogue-review/coast/manifest-large.png)只列选过的货，船家估一次全程时间。[报价有变](../build/dialogue-review/coast/repick-large.png)保留未受影响的两件货，回到变动的那件。 |
| 现在到了哪 | [首段](../build/dialogue-review/coast/first-leg.png)不画未来两段、不列零元账。[首港签收](../build/dialogue-review/coast/sailing-large.png)后显示下一段，苇湾实收 385 G，现金由 2,676 G 增至 3,061 G。 |
| 什么时候去取货 | [付款回执](../build/counter-final/supply-in-transit.png)只说本次件数、估期和配送箱位置。[到货](../build/counter-final/supply-arrived.png)后才有领货入口和实物列表。 |
| 在哪里挂牌 | [主陈列柜](../build/counter-final/shelf-actions.png)右键或用键盘选货，[价牌](../build/counter-final/shelf-sign.png)贴在适用的同款现货上。[打烊](../build/counter-final/report-shortage.png)只报实际现金和当天问过的缺货。 |

## 夜探换层与灯光

Windows / Godot 4.8 Compatibility，1280 × 720，沙盒取景。操作与复拍见[场景批量复查](scene-audit.md)。生成文件保存在本地构建目录。

| 范围 | 实际看过的画面与处理 | 仍需留意 |
| --- | --- | --- |
| [129 组同机位](../build/scene-audit/streets/report/index.html) | 对照晾衣巷的纸包和相片、泵房手轮与排水口、隧道灯、商场门牌、站台和多个长街补给点。减少物件自身发光，箱体和门口按材质处理遮光与接地。 | 器物下方的亮边候选从 49 帧减至 28 帧，轮廓偏弱从 45 帧增至 52 帧。部分新增框来自楼层入口。 |
| [38 个运动机位](../build/scene-audit/motion/report/index.html) · [连续动作](../build/scene-audit/motion/traversal.mp4) | 已看普通阶梯、管道、单向下落、废货堆、货梯、扶梯与旋梯的中途和落点。修正晾衣巷楼梯压门牌、换景梯头悬空和栏杆穿人。 | 短片只走六处地段。人物每一帧的抓握、负重和遮挡没有逐一校准。 |
| [全量对照](../build/scene-audit/harbor/report/index.html) | 两轮实拍均有 4,689 张。开场与店内各 1 张，建筑及旧街 11 张，夜探街段 36 张，长街 4,640 张。第二轮加入沿街窗光和篷灯对衣料及道具的影响。抽看旧工坊、伞骨街附近、上城坡与海岬堤的背光轮廓。 | 两轮分别标出 1,589、1,601 张候选。第二轮脚下偏亮从 337 减至 292，轮廓偏弱从 1,282 增至 1,340。矩形框可能把路灯扫光、栏杆或背后的窗一并算入。仍有暗处人物和背景接近的问题。 |

以上数字是自动筛查结果。没有逐张人工验收，没有覆盖每个时段、天气、装修、剧情状态和装备组合。长街采用同套建筑部件组合，开阔段的重复感需要在连续游玩中检查。按[搜打撤试玩](trail.md#搜打撤试玩)记录选择及重复段落。

## 既有复查

本轮单独复查了 [v0.17 雨巷、开场与界面](design-v0.17.0/README.md)。有声回放覆盖雨巷应铃、背包换位和下放取货。轮渡与南堤尚未复查所有天气和视角。

2026-12-16，Windows x64，Godot 4.8 stable，Compatibility / Intel UHD。针对[全局美术与动态表现规范](art-direction.md)执行。界面沿用[界面美术规范](FogHarbor-UI-Standard.md)，经营内容见[设计稿](harbor-design.md)。

**审查结论**　现有主要可玩空间和夜探各层已完成一轮实机检查与修正。部分场景仍共用结构、角色基础网格和动作。没有穷举每种天气、时刻、人物、装修、订单及剧情组合，未按商业成片质量验收。

[约 27 秒实机连帧](../build/cinematic/Walkthrough.mp4) · [柜台人物同机位](../build/visitor-stage/cast.png) · [旧版参照与《银松镇》时间码](scene-review.md)

## design-v0.16.0 实机复查

下列本地链接指向本次运行输出。玩法规则、旧档处理和图像出处见[实施记录](design-v0.16-integration.md)。此前的头像、交接、旧按键和首日营业记录仅用于回看旧版。

| 条件 | 查看过的画面和调整 |
| --- | --- |
| 1280 × 720，Intel OpenGL | [首日街道](../build/terminal-qa/street016.png)的台词移到手机图标上方，晴天不再独立抽取雨丝。查看[手机首页](../build/terminal-qa/apps016.png)、[短信](../build/terminal-qa/mail016.png)和[拨号](../build/terminal-qa/dial016.png) |
| 1152 × 648，大字 | [供应商](../build/terminal-qa/suppliers016.png)、[清单](../build/terminal-qa/cart016.png)及[配送箱](../build/terminal-qa/delivery016.png)。测试鼠标、键盘、返回、失焦、读取及重复指令 |
| 次日开门与早收 | 窗牌改到固定玻璃内侧，柜台场景向外开门，调整门槛落足深度。复看[开门](../build/terminal-qa/open016.png)、[入店](../build/terminal-qa/door016_12.png)、[售货](../build/terminal-qa/sale016.png)、[报告](../build/terminal-qa/report016.png)和[地图](../build/terminal-qa/routes016.png) |
| 其他实机检查 | [屋顶](../build/work-action/roof-mounted.png)、[阀门](../build/work-action/roof-valve.png)、[黑市](../build/outlook-check/coffee.png)。新增楼层及工坊的检查范围与旧版不同，不能将早先的机位矩阵当作新增内容的逐帧验收 |

本轮图形路径使用 Dummy 音频，重点检查无声操作和可见反馈。未验证所有声音设备和显卡。测试脚本覆盖同一会话从第一天走到第三天及独立准备的中后期情境。未完成连续数十日的全人工试玩。旧的本地 cases.gd 假定右键直接拿取，在独立副本中改用右键菜单后七夜检查通过，原文件未改动。

## 界面 V3 实机复查

[托运到收款，约 20 秒，有声](../build/uiv3/FogHarbor-UI.mp4)。720p、30 帧每秒，用独立测试局从第 15 天开门前开始。柜台、预订和收款使用真实交易代码。录像中从预订确认页返回，陶叔随后买走一瓶水。收定金、回看与第 4 天回访分开验证。

| 复查项 | 核对结果 | 画面 |
| --- | --- | --- |
| 陶叔与第二份饭 | 普通买卖、送客与追问都沿下沿排字。旧话仅在主动上翻时展开，空历史不画栏。历史里的按键不再扣货、收款或写入预订。恢复时先回到最新一轮。长文和七项回答单独用测试文本压测 | [短谈](../build/counter-v3/short.png) · [150% 追问](../build/counter-v3/talk-large.png) · [核对](../build/counter-v3/receipt-large.png) · [再见面](../build/counter-v3/revisit.png) |
| 经营 | 三笔委托同屏，仅当前项展开操作。预付和到港状态取自库存。托运详情返回选中货单，收起再打开不重复收费。已备齐的委托计入交付 | [柜台](../build/business-ui/counter-150.png) · [托运](../build/business-ui/freight-100.png) · [排班](../build/business-ui/staff-150.png) · [夜结](../build/business-ui/settle-orders-150.png) |
| 实物和系统 | 背包看轮廓与重量，地图只显示已知线索。工坊按当前方案展示材料，选址时核对空间、缺料及误工。新建独立界面层的按钮能继承字号和焦点 | [背包](../build/v3-field/bag-large.png) · [路线](../build/v3-field/routes-large.png) · [工坊](../build/uiv3/1280/build-150.png) · [选址](../build/uiv3/1280/missing-150.png) · [设置](../build/uiv3/1280/access-150.png) |

[本轮 Windows 独立版](../build/uiv3/FogHarbor.exe)单独导出，保留原发行目录。早期构建首次退出时 Windows 记录过 Intel OpenGL 驱动异常。最终构建分别在 60、180、90、120 帧退出，四次返回码均为 0。720p 调试测试曾在退出时报四个对象未释放，随后开启详细日志的 720p、1080p 复测均未复现。

本轮在 Windows 实机复查常规和 150% 文字、鼠标键盘、隐藏键位、减少动效、连续返回及中断。不含 Web 实机与所有存档组合。人物肖像沿用已有表情原画及裁切，员工补绘了头像，尚缺逐句表情变体。纸张、货物和柜台接触声使用合成音，未录制对白或现场拟音。

## 补测与修订 · UI V3 集成版

本节记录切换 design-v0.16.0 之前的可运行版本。下方初检、早期录像及性能测量保留原始日期和条件。

- [九栋楼的屋顶与梁架](../build/interior-depth/roofs.jpg)按用途重构，窗框固定，街坊和远处天际线分别做视差。720p 与 1080p 大字各 91 帧。[逐层复查](interior-review.md)保留了共用结构的说明。
- 头型、衣身、下摆和头饰按身份调整，仍以共享骨架驱动。[柜台角色](counter-review.md)与[生产触点](hall-review.md)分别核对，普通生产可中断，取消演出不回滚已经提交的货物。
- [动捕来源](../game/NOTICE.md)为 CMU 02 的步行、跑动和俯身。将 02.asf、02_01.amc、02_03.amc、02_06.amc 放在同一目录，安装 NumPy 后运行 `py -3 tools/bake_gait.py <目录>` 可重新提取曲线。使用关节重定向、足底逆解和抬脚过渡，未逐帧绘制真人转描。30、60、120 Hz 下共 384 组急停与反向，支撑锁定时测的是鞋底中心，离开支点后单帧最大移动约 14.59 逻辑像素。
- 骨段向地面投影，并按距离软化。地面色、窗光与局部光参与下方反光，积水取样当前三维视口。衣料在避雨后渐干。仍为局部照明近似，未计算完整全局光照与任意遮挡物的阴影。
- [运行日志](../build/terminal-qa/visual16.log)覆盖 29 个脚本和一次启动。另用 `--script res://tests/stage_matrix.gd -- --shots` 在图形模式复测。[测试日志](../build/terminal-qa/matrix4.log)含 564 次机位设置与 25 个模型入口的 11000 次骨架姿势采样。图形模式另存 15 张图，含[栈道暴雨](../build/performance/stage/street-day16-480.png)、[码头夜雨](../build/performance/stage/pier-day16-60.png)和[晴天](../build/performance/stage/pier-day8-480.png)。计数包括同机位复用与回访身份。未穷举剧情路径和连续天气的全部组合。

## 实际看到的画面

以下路径指向本机复核输出，未将截图和参考游戏画面加入发行包。上方约 27 秒的旧录像为实机无声截帧，按 30 帧每秒编码。拍摄后工作区的界面、柜台和音效脚本有更新，录像保留当时的画面，最终导出包另做启动验证。镜头之间切换测试日期和起始位置，段内移动和互动调用游戏逻辑。不同段落的库存、天气、客流不构成一条连续存档。

| 机位与状态 | 核对与修正 | 实机证据 |
| --- | --- | --- |
| 标题、清晨三楼、午夜前卧室 | 窗光和两侧台灯分别影响衣服、脸和地面。修正测试时钟未追上夜间机位的问题。窗口阴天与晴天仍有共用的原画笔触 | [标题](../build/cinematic/title.png) · [早](../build/scene-review/bedroom-am.png) · [暴雨](../build/scene-review/bedroom-storm.png) · [晚](../build/scene-review/bedroom-late.png) |
| 店铺剖面、楼梯、厨房、储藏层、后院 | 对照层高、临街亮度、前后遮挡、手电与脚点。检查不同楼层过渡、供水位置和货物变化 | [全楼](../build/scene-review/shop-am.png) · [登梯](../build/cinematic/riser.png) · [厨房](../build/scene-review/kitchen.png) · [地下室](../build/scene-review/cellar-lit.png) · [后院](../build/scene-review/sheet-11.png) |
| 柜台接待、货架与收银机 | 解决快按时人未到、手离开瓶身、收款视线错位。实机检查有无货、普通与重要剧情、取货、提前打烊、继续 | [接待专项](counter-review.md) · [交接](../build/visitor-stage/exchange.png) · [按键](../build/visitor-stage/register.png) |
| 农田、温室、酒坊、制造间及水务 | 验证走到设备、开机、停机、投产、单次返回、反向穿行和模拟失焦。修正地表、台面和指示灯错位 | [六处生产机位](hall-review.md) |
| 港湾街地面与高架 | 退潮、街面积水、回程灯和远雾。门面与门槛同速，远港、船、缆桩分别移动。低处灯、湿路和人物灯光共同衰减。机厂窄门对齐实际入口 | [地面](../build/scene-review/street-low.png) · [工厂](../build/cinematic/quay-20.png) · [商场](../build/cinematic/quay-58.png) · [夜市](../build/cinematic/quay-35.png) · [回收铺](../build/cinematic/quay-50.png) · [中继](../build/cinematic/quay-44.png) · [会所](../build/cinematic/quay-38.png) |
| 渡口、候船室门口、登船板 | 近侧缆桩由等距重复改为两处系缆点，给登船通道留空。检查船灯、门灯、送水、风雨、手电和踏板接地 | [渡口](../build/scene-review/pier.png) · [手电](../build/scene-review/pier-lit.png) · [晚间送水](../build/scene-review/pier-aid.png) · [船边](../build/cinematic/gangway.png) |
| 夜探九栋建筑 | B1、1F、2F、3F 共 36 层，另看 9 张剖面和 10 张楼梯、状态与交接图。逐层复查 720p，1080p 大字重点看读单与递单 | [逐层对照](interior-review.md) · [进入夜市](../build/cinematic/market-entry.png) · [返回栈桥](../build/cinematic/market-exit.png) |
| 巡逻遭遇 | 观察义体短脉冲与巡逻者闪光。取点来自三维关节，测试所在楼层、距离衰减、人物高光和熄灭。这里沿用游戏的义体与回声机制，无单独的枪械交火系统 | [之前](../build/cinematic/before.png) · [短脉冲](../build/cinematic/discharge.png) · [消退](../build/cinematic/after.png) |
| 柜台、背包、近物件、工单和夜结 | 对比默认和大字。核对读完再回应、实收与保留、留货、拨号、撤销和日结。手作台还可看唱片机、收音机、缝纫和拼舱 | [开门](../build/cinematic/open.png) · [对白](../build/cinematic/dialogue.png) · [背包](../build/cinematic/bag.png) · [电话](../build/cinematic/telephone.png) · [结算](../build/cinematic/statement.png) · [唱片机](../build/hands/03-record.png) · [收音机](../build/hands/10b-radio-live.png) · [衣料](../build/stitch/finished.png) · [拼舱](../build/commerce/packed.png) |

## 同机位人物和连续动作

- 老雷、陶叔、在店和门外的顾客、商贩、街坊与巡逻者采用关节驱动的三维模型。室内外通过横版场景与 3D 视口合成。人物贴图投射到各部位网格，照片、背景、部分装饰和静物保留二维。
- [来客比较图](../build/visitor-stage/cast.png)按行从左向右分别为陶叔、小贩、搬运工、老约翰、酒吧老板，职员、地下商人、工程师、收藏家、港工，港务员、阿岑、面包师、裁缝、邮差，旅店掌柜、港工回访、酒吧老板取货、陶叔取货、未知取货人。共 20 个样本，包含重复人和兜底角色。服装按职业使用九种裁片和不同肩背比例。
- [步行](../build/decor/walk.png)、[转身](../build/decor/turn.png)、[上楼](../build/decor/climb.png)、[下楼](../build/decor/descend.png)、[闪避](../build/decor/dodge.png)、[受击](../build/decor/hurt.png)、[检视](../build/decor/inspect.png)按连帧复查。稳定步相和楼梯采样的支撑脚最大漂移 0.247 逻辑像素，不外推至急转、刹停或进门。交接检查按屏幕投影估算，收银指尖距按键中心约 2 逻辑像素。
- 参考《银松镇》中的前景暗部、窗内外亮度关系、短对白留白、人物轮廓和手边物件。当前服装细节与柜台具备更明显的层次。相比参考画面，部分剖面仍显规整，大幅转头时五官投影偏软，主要表情来自眼睑、下颌、肩颈和视线，未制作真人转描或逐人完整面部绑定。

## 性能与复现

本机 1280 × 720、关闭垂直同步、Dummy 音频的短时抽样。首次进入柜台有一帧达到 426.3 ms。改为开场预备常见模型，复用衣身拓扑，并按可见大小分配网格密度。复测入店段 147 帧，P95 为 12.0 ms，最长 18.6 ms。对白 P95 为 13.0 ms，交接 11.7 ms。启动预热最长仍达 83.8 ms。运行环境及缓存会影响结果，仅作定位参考。[调整前](../build/terminal-qa/measure7.log) · [调整后](../build/terminal-qa/measure8.log)

- 在项目根目录执行 `py -3 tools/play.py test`。本次为 27 个脚本与一次启动检查。[日志](../build/terminal-qa/suite9.log)包含各脚本的检查数。另有[场景与来客](../build/terminal-qa/qa-last.log)、[三厅与设备](../build/terminal-qa/hall7.log)、[大字模式](../build/terminal-qa/hall-big7.log)、[七晚内匣](../build/terminal-qa/cases7.log)和[导出启动](../build/terminal-qa/launch9.log)。
- 实机复查使用 Godot 4.8 的 `--path game --resolution 1280x720 --script res://tests/scene_review.gd`。可换成 `interior_review.gd` 并加 `-- --detail` 复查 1080p 大字。角色和动作使用 `cast_review.gd`、`visitor_input.gd`、`visitor_stage.gd` 和 `motion.gd`，追加 `-- --shots`。连续实机使用 `--path game --resolution 1280x720 --max-fps 30 --disable-vsync --script res://tests/walkthrough.gd -- --frames`，输出从 0000 开始的帧。
- 仍需专门制作的内容包括街坊独立衣摆和发型剪影、搬箱扳阀和采摘时逐件的手指触点、急停转向全过程足锁、更多独立建筑梁柱和多层远景。部分玻璃、水痕仍在原画内，局部灯光采用空间采样和近似阴影，未覆盖任意遮挡物、全部材质的反射或完整间接光模拟。
- UI 复核涵盖键鼠、取消、恢复与模拟失焦。实际系统强退、不同显卡、网页发布、多小时压力和所有任务分支与天气的组合未测。参考图、拍摄素材和自动检查都不能替代玩家对整体美感的判断。

## 2026-12-16　经营、库存与高风险操作

本轮复盘见[界面逻辑复查](ui-review.md)。以下为本机 Godot 4.8，Intel UHD Graphics，1280 × 720 的运行画面。链接指向本地测试输出，换机或清理构建目录后需重跑。界面测试用构造的库存和进度加载正式面板，不代表一条从第 1 天连续录到满级的实况。

- [备货常规](../build/business-ui/gaps-100.png)、[大字第二页](../build/business-ui/gaps-pending-150.png)、[同款多单](../build/business-ui/order-split-150.png)。核对缺数、品质、高低档分配、补给在途与实物入库。鼠标翻页、进入目标页，分别用 Esc 和页面按钮回到原页签。
- [购物清单](../build/keepsakes/cart016.png)、[差 1 G](../build/keepsakes/cart-short.png)、[发船确认](../build/keepsakes/manifest.png)。核对最后一件移除、调整数量、差额、运费、回款和改配。确认前原件仍在，重复提交不再收款或扣货。
- [跨柜出售](../build/cast-qa/sale-mixed-risk.png)使用独立测试宿主加载正式销售面板。[退款](../build/visitor-stage/refund-required.png)、[求助](../build/portrait-study/aid_large.png)、[睡前风险](../build/keepsakes/sleep-risk.png)、[报告恢复](../build/keepsakes/report_restored.png)覆盖空格、鼠标、取消、模拟失焦、保存失败、另存和读档。确认报告以前不能绕过它。
- 本次默认集合共 52 个 Godot 测试脚本及一次启动检查。经营面板覆盖 119 次界面状态检查，文字与结算回归 88 项，首周读档 224 次。[完整测试输出](../build/keepsakes/econ-run.log)及[Windows 独立包启动](../build/keepsakes/coastal-launch.log)。Python 工具测试 20 项。
- 已知边界包括非控件绘字、纹理内文字、读屏软件的实际语音顺序、其他显卡与窗口比例。人物仍有共用骨架，接触、间接光和反射有近似。未遍历每个角色、天气和剧情组合，也未完成真人转描级逐帧验收。

## 0.8.1 柜台与后厨

复查入口见[经营路线和实际操作](counter-workshop.md)。本机的[实机图册](file:///D:/FogHarbor-Counter-081-win64/index.html)保留了柜前、旧货、伙房、分洪闸和老泵房的原始窗口画面。

- 使用 Godot 4.8 stable，Windows 和 Intel UHD 的 OpenGL 兼容渲染。脚本驱动实机窗口，分开安排来客和库存。柜台关闭操作标记与按键提示，依次试了抽屉半拉失焦、看存根、放镜、调台、进工位和返回。切到货架后实拖布料，右键看货再退回，接着切货簿、在收银键松手和送客。核对付款前后同一件实物、库存与现金。
- 备用场景里，一次装六个自烤面包，取回一只再补齐。看钱箱、收银机与货袋，连按不能重收。复查普通、大字、深墨下的旧件背面、货主改口、报价退出、开箱、炉况、装车、拉车和常供。脚夫握住车把，少动态停在同一位置。回看票据不重新派车。
- 分洪闸从同一件旧机分四次验证，包含留货、满包、重新报价、取消和失焦。接电的画面核对电线、表针和门闩。未测所有显卡和窗口比例，未穷举手掌与每种货物的接触姿势。
- 隔离目录最终运行 26 组脚本。图形专项包含柜台工作空间 69 项、柜台视角 220 项、柜台旧货 220 项、伙房 1759 项、发电机 204 项。导出后另用引擎加载 EXE 内的资源，运行上述五组及存档、批量生产、柜台成长、收音机交易共九组。Windows EXE 图形和无窗口各启动退出一次。声音使用 Dummy 驱动，未验收实际听感。
