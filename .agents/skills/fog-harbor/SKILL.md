---
name: fog-harbor
description: 开发或验证《雾港杂货铺》的 Godot 玩法与内容。用于夜探、经营、人物剧情、实机体验及相关重构。通用 Godot 咨询和仓库维护可跳过。
---

# 雾港杂货铺

按玩家会经历的变化选择入口。只讨论时保留方案和取舍。资料路径相对本文件，命令在仓库根目录运行。

- **校验禁用 Computer Use**　主代理和子代理一律不用电脑控制或浏览器模拟操作来校验。按[本地录像流程](../../../docs/reference-video.md)先用命令行下载公开录像，确认完整且稳定，再离线取帧。用 Godot 测试实机输入、截图和录音。
- **查竞品并落地**　从[竞品目录](../../../docs/竞品/README.md)选同类真实操作。审查游戏画面时看[游戏视觉](../directing-game-visuals/SKILL.md)，审中文看[去模板腔](../humanizer-zh/SKILL.md)，人物对白看[雾港对话](../harbor-dialogue/SKILL.md)。保留人设与原声，核实流程、取消、后果和复访。
- **加地点、人物或剧情视角**　按[内容模板](../../../docs/content.md)放入同批数据。用 `py -3 tools/content.py check` 查引用，再按改动选 `night_content`、`cast_catalog` 或 `story_content` 测试。
- **试玩法、修故障、查性能或改架构**　从[独立开发工作流](../../../docs/solo-workflow.md)挑相应案例。重构时保留一段可复跑的原行为，故障则保留触发它的输入。
- **改夜探地图**　按[街区搭建与检查](../../../docs/street-workflow.md)验证同层有效操作间隔、断电复电、绕行、重返和无提示试玩。先做单站，再扩整街。
- **改角色**　按[人物造型与动作评审](../../../docs/character-art.md)看灰模和动作，用[Blender 到 Godot](../../../docs/keeper-studio.md)检查材质、轮廓和触点。
- **存档、结算与续玩**　按[存档与续玩](../../../docs/operations.md#存档与续玩)仅验证同版本读写和中断恢复。禁止添加旧档兼容迁移。改界面时保留各类容器的打开手势和专用操作。
- **改界面和场景**　先看[同类游戏的实机画面与操作](../../../docs/ui-sources.md#从实机到本作)，两本 UI 书只作补充。去掉面向开发、测试和对话请求者的文案，连走相邻页核对字号。参照[相邻实机记录](../../../docs/visual-audit.md)和[交互复查](../../../docs/ui-review.md)，看真实画面，核对中断、返回与结算。
- **做关卡或批改美术**　从[三本书的设计检查](../../../docs/book-lenses.md)和[视频帧观察](../../../docs/field-observations.md)选一个能在实机检验的问题。按[固定机位复查](../../../docs/scene-audit.md)留前后对照，上下层额外拍在途姿势，回到[夜探路线](../../../docs/trail.md)试走不同选择。

有具体疑点时查[专项索引](../../../docs/skills.md)。用 `py -3 tools/play.py test --suite night_content` 这样的命令单独跑相关套件。说明观察到的结果，区分自动检查和实机试玩。
