# 雾港杂货铺

本版存档格式为 3。旧版进度无法继续，请新开一局。版本不符时不会自动覆盖原文件。详见[存档说明](docs/operations.md#存档与续玩)。

当前分支是 Windows 测试版 0.6.0-dev，设计基准为 v0.19.0。GitHub 的 v0.5.0 发行包仍为旧版。

## 开始游戏

双击本地构建的 `dist/FogHarbor.exe`。程序未签名，不需要另装 Godot。游戏沿用 `%APPDATA%\FogHarborGrocer`，只恢复当前局的最近有效进度。旧试玩进度不导入。新开一局前请确认是否还需要原进度。

1. 先查旧柜，再到旧街找工具。按 A / D 移动，W / S 走楼梯，E 就近互动。回店装收银台和薄柜、挂牌，睡醒后翻牌营业。
2. Tab 开包，P 看手机，J 看日志。吃喝由你主动决定。睡前可以取消结算，回去补给。死亡结束本局。
3. 打烊后从铺门向东出发。W / S 换层，E 或点击操作。带旧布条的断栏处可以单向跳到软袋上，落地可能惊动附近巡逻。捡到旧纸图后按 M 翻阅。回到铺门或从长街的站牌乘车结束当晚。次晚可在晾衣巷接回上次乘车的站点。
4. Esc 暂停，F1 查键位。可在设置里重新绑定操作，切换大字、深底或减弱动态。

## 工程

开发入口见[独立开发工作流](docs/solo-workflow.md)、[夜探路线与试玩](docs/trail.md)及[实机场景批量复查](docs/scene-audit.md)。

使用 Godot 4.8 stable 打开 [game/project.godot](game/project.godot)，按 F5 运行。用 Python 3.11 及以上版本执行 `py -3 tools/play.py test --suite all` 运行回归。安装匹配的导出模板后执行 `py -3 tools/play.py windows`，生成 Windows x64 单文件版与校验值。

[角色模型导出工具](tools/blender_cast.py) · [引擎与素材许可](game/NOTICE.md)

**Windows 试玩版 v0.5.0**　[全局美术与动态表现规范](docs/art-direction.md) · [经营与剧情](docs/harbor-design.md) · [九区路线](docs/districts.md) · [实机审查](docs/visual-audit.md) · [工程现状](docs/architecture.md)

从源码试玩可用 `py -3 tools/play.py desktop`。

## 在项目里直接说目标

> 修好满包拖拽失败后手柄焦点丢失的问题，保留鼠标操作，验证后告诉我结果。

> 改进陶叔买水这一段。让玩家在做决定前看懂今晚的储备变化，具体表现由你决定。

> 把撤离结算重构成可安全重试的实现，用测试副本验证断点恢复。

[开始使用](START_HERE.md) · [项目约定](AGENTS.md) · [自主开发示例](docs/operations.md) · [首轮设计](docs/decisions.md) · [原工程试玩指南](docs/first-build.md)

## 按需查阅

[技能选用](docs/skills.md) · [场景复核](fogharbor/skills/raid-studio/references/scene.md) · [经营试算](docs/economy.md) · [中文原稿](docs/text.md) · [架构备选](docs/architecture.md) · [六款竞品拆解](docs/research.md) · [版本管理](docs/git.md)

本包不固定模型、推理强度、并发数、轮次或技术路线。专业资料按问题查阅，支持单独工作和临时并行。项目外部设置和运行环境的权限仍然有效。
