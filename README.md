# 雾港杂货铺

## 本地试玩版 0.9.0 · 雾港

[查看本版演示记录、原声和历次录像](output/demo/README.md) · [Windows 程序校验值](output/demo/SHA256SUMS.txt)

用 Godot 4.8 打开 [game/project.godot](game/project.godot)，按 F5 进入游戏。[导出 Windows 单文件版](docs/first-build.md)后运行 `dist/FogHarbor.exe`。

本版进度在 `%APPDATA%\FogHarborPickup090`。存档结构 28、内容 32、规则 30、设计 0.35.0。补货牌记录自己填的件数，外港交货和回礼记到实物，邮包保留封口时的摆法，旧磅房分开记录已经听到的证词和当晚的场次。只读同版进度，遇到旧档可以取消，原文件保留。详见[存档说明](docs/operations.md#存档与续玩)。

[文字与对话](docs/review/文字与对话.md) · [唱机与餐票](docs/review/唱机与餐票.md) · [人物接地](docs/review/人物接地.md) · [本轮实机检查](docs/visual-audit.md) · [界面防回退](docs/ui-review.md#共性问题与防回退)

## 历史试玩版 0.8.1 · 柜台与后厨

本机的 [Windows x64 程序](file:///D:/FogHarbor-Counter-081-win64/FogHarbor.exe) 和 [32 张实机图](file:///D:/FogHarbor-Counter-081-win64/index.html) 放在 `D:\FogHarbor-Counter-081-win64`。同目录的 `FogHarbor-081-source.zip` 是随包保存的 Godot 工程源码。

从[柜台与后厨](docs/counter-workshop.md)查看货架、收银、旧货、送餐和分洪闸的入口。新档单独保存在 `%APPDATA%\FogHarborCounter081`。仅支持同版续玩，旧进度继续用原版打开。

## 历史试玩版 0.8.0

本机旧包单独放在 `D:/FogHarborArchive/20261230-e95faf1/dist/v0.8.0-win64/FogHarbor.exe`。这份 Windows x64 单文件试玩版从 0.7.0 分出，设计 0.24.0、存档结构 17、内容 21、规则 18。不能续用 0.7.0 的进度。可取消新开局，原存档保留。详见[存档说明](docs/operations.md#存档与续玩)。

升级设备后可一次开几批，主柜的自制成品能吸引街坊来[凑单](docs/harbor-design.md#扩产街坊凑单和夜里带回的货)。夜里留意柜前的鞋印和底缝的铅封。见过锁眼后，到二楼手作台试开练习锁。学会后带一副针组就能反复开锁。详见[夜探](docs/trail.md#箱底的铅封)。

## 已发布的 Windows 试玩版 0.7.0

下载 [FogHarbor.exe](https://github.com/yh4396777/Game/releases/download/v0.7.0-win64/FogHarbor.exe)，双击运行。Windows x64 单文件版已内嵌资源，未签名。可用 [SHA256SUMS.txt](https://github.com/yh4396777/Game/releases/download/v0.7.0-win64/SHA256SUMS.txt) 核对文件。

进度保存在 `%APPDATA%\FogHarborGrocer`。0.7.0 更新了夜探货位和补货表，旧版存档无法续玩。原文件会保留，请另开新局。版本与恢复规则见[存档说明](docs/operations.md#存档与续玩)。

## 从第一天开始

- A / D 移动，W / S 走楼梯，E 靠近互动。也可以点击场景里的物件。先听听床头手机的动静。P 看手机，J 翻日志，Tab 或 B 开包，Esc 返回，F1 查当前键位。
- 在旧街拿齐开店用的东西后，留意来路的街灯。回店领蓝图、安收银台和薄柜、摆货挂牌。第二天可以翻牌开张。
- 物品可以在打开的容器间拖动。靠边会贴齐，窄缝里会试着转向。R 手动旋转。吃喝由你决定，睡前还能回去补给。
- 打烊后每晚可以夜探一次。滤罐初始余量为 1 分 45 秒，跑步和加速跑更费气。手作台用过滤组件和布料做备用滤芯，装一只多 60 秒。滤罐耗尽会撤回，这趟未消耗的新物拿不回来。
- 搜索时可以按 F 先拿已经认出的货，按 V 检视选中的物品，按 Esc 停手。同一晚再来能接着找。
- 进楼、换区都沿用本趟余量。回到铺门或从长街站牌乘车收工。捡到旧纸图后按 M 翻阅。更多见[夜探路线](docs/trail.md)。
- 遇到撬锁时，移动鼠标或用左右键摆探针，按住左键或 E 试转。卡住就松开再调。锁芯转到底后还要压下把手，开柜后自己挑要带的东西。

设计基准 v0.23.0，存档结构 16、内容 20、规则 17。参见[经济试算与复现](output/harbor-060/README.md)及[0.6.0 实机复查](docs/visual-audit.md#试玩版-060)。

## 工程

A / D 步行，按住 Shift 跑步，按住 Alt 加速跑，W / S 上下楼。夜探时轻按 Ctrl 切换静步。点选目标仍按原跑速赶路。F1 可看当前键位，暂停菜单可改键。人物制作和拍摄见[老雷的制作流程](docs/keeper-studio.md)。

开发入口见[独立开发工作流](docs/solo-workflow.md)、[夜探路线与试玩](docs/trail.md)及[实机场景批量复查](docs/scene-audit.md)。

使用 Godot 4.8 stable 打开 [game/project.godot](game/project.godot)，按 F5 运行。用 Python 3.11 及以上版本执行 `py -3 tools/play.py test --suite all` 运行回归。安装匹配的导出模板后执行 `py -3 tools/play.py windows`，生成 Windows x64 单文件版与校验值。

[角色模型导出工具](tools/blender_cast.py) · [引擎与素材许可](game/NOTICE.md)

**Windows 试玩版 v0.7.0**　[全局美术与动态表现规范](docs/art-direction.md) · [经营与剧情](docs/harbor-design.md) · [九区路线](docs/districts.md) · [实机审查](docs/visual-audit.md) · [工程现状](docs/architecture.md)

从源码试玩可用 `py -3 tools/play.py desktop`。

## 在项目里直接说目标

> 修好满包拖拽失败后手柄焦点丢失的问题，保留鼠标操作，验证后告诉我结果。

> 改进陶叔买水这一段。让玩家在做决定前看懂今晚的储备变化，具体表现由你决定。

> 把撤离结算重构成可安全重试的实现，用测试副本验证断点恢复。

[开始使用](START_HERE.md) · [项目约定](AGENTS.md) · [自主开发示例](docs/operations.md) · [首轮设计](docs/decisions.md) · [原工程试玩指南](docs/first-build.md)

## 按需查阅

[技能选用](docs/skills.md) · [场景复核](fogharbor/skills/raid-studio/references/scene.md) · [经营试算](docs/economy.md) · [中文原稿](docs/text.md) · [架构备选](docs/architecture.md) · [六款竞品拆解](docs/research.md) · [版本管理](docs/git.md)

本包不固定模型、推理强度、并发数、轮次或技术路线。专业资料按问题查阅，支持单独工作和临时并行。项目外部设置和运行环境的权限仍然有效。
