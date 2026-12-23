# 雾港杂货铺 · 独立开发工作流

可以直接说目标，也可以用 [`$fog-harbor`](../.agents/skills/fog-harbor/SKILL.md) 点名。下表按问题选用。已经知道要补哪条台词，就从[内容模板](content.md)开始。

批量改场景时，按[街区搭建和检查流程](street-workflow.md)先走一段，再用[实机取景](scene-audit.md)留基准，再从[三本书的检查问题](book-lenses.md)或[镜头观察](field-observations.md)选一项。通过后在[夜探试玩](trail.md#搜打撤试玩)记录玩家的选择。

| 眼前的问题 | 怎么做 | 用什么判断 |
| --- | --- | --- |
| 夜探的岔路值得绕吗？ | 按[体验优先](../third_party/pstack/principle-experience-first/SKILL.md)试做一段可走的支路。用同一晚、同一背包对比直走和绕路，观察玩家在哪停下、看到了什么。 | 玩家能在分岔前察觉风险或收益，做完选择还能认出回程。保留支持这个决定的地标和反馈。 |
| 加一批人物和不同视角的剧情 | 先从[人物表](cast-extension.md)区分只发言和参与交易的角色。把同一条物证的不同讲述放进同一故事的 `views`，用 `pov` 指向角色。 | 在游戏里触发物证、读完再打开，查看说话人、记录和交易队列。只发言的人物不占客流名额。 |
| 每加一个地点都要改好几处判断 | 用[领域建模](../third_party/pstack/principle-model-the-domain/SKILL.md)找到分散的同一条规则。让[夜探目录](../game/raid/night_catalog.gd)负责把数据整理成可查的地点、箱子和通道。 | 调用方和测试从同一入口取数据。给目录的内存副本加一个地点，验证归属、可达性和旧门闩，避免每个调用方各自解释原始数据。 |
| 读档后重复发货或退回时吞物品 | 按[同版存档工作流](operations.md#存档与续玩)用沙盒副本复现，记录物品实例、归属、动作和存档时点。找到第一次写错的位置，按[幂等原则](../third_party/pstack/principle-make-operations-idempotent/SKILL.md)区分重试和新交易。 | 重放同一次交付、取消、写入中断和恢复。核对库存、现金与订单，确认下一笔合法交易仍能成功。 |
| 改了柜台布局，手和货物总错位 | 按[界面与场景工作流](game-workflow.md)固定机位、字号、分辨率和动作时刻，保留改前截图。改后对齐比较，再看连续动作。 | 查触点、遮挡、焦点和点击落点。鼠标与键盘都试一次中途退出和返回。视觉回归对照原图，美术改版说明有意变化。 |
| 走到轮渡餐厅时掉帧 | 固定机器、窗口、天气和路线。用 Godot 性能分析器记录切换前后的帧耗时，分开看首次进入和重复经过。先查峰值对应的脚本或渲染开销。 | 同条件复跑，比较典型帧和最慢帧的毫秒数，核对画面与交互。差异落在波动范围内就标为未证实。 |

## 用一段真实操作查状态

例如 `$fog-harbor 修复改道后能在同一晚再次出门的问题`。先用[步行回放](../game/tests/route_walk_019.gd)定位实际经过的状态，再给漏掉的转移补用例。

```mermaid
stateDiagram-v2
    state "待出发" as ready
    state "途中" as away
    state "已返店" as home
    ready --> away : 从临街门出发
    away --> away : 改道或穿过门闩
    away --> home : 携货回店
    home --> home : 拒绝当晚再次出发
```

在改道前后比对行程编号和背包里的物品 ID。另用副本在门闩两侧保存、恢复，检查折返路径。把能复现错误的最短操作留进测试。图只覆盖这条路径，死亡和跨日另测。

## 从命令到验收

在仓库根目录运行，环境见[从源码运行](first-build.md#从源码运行)。内容改动可先用 `py -3 tools/content.py check`。无界面检查用 `py -3 tools/play.py test --suite route_walk_019`，最后一个参数按需替换。

| 这次要查什么 | 适用套件 |
| --- | --- |
| 故事与视角、人物、夜探配置 | `story_content`、`cast_catalog`、`night_content` |
| 沿街改道、带货返店、当天不能重复出门 | `route_walk_019` |
| 顾客和补货随机性、生产联动 | `loop_evidence_019` |
| 写入失败、恢复和偏好设置 | `persistence_paths_019` |
| 跨系统大改或交付前全量回归 | `all` |

按[实跑验证](../third_party/pstack/principle-prove-it-works/SKILL.md)选择对应证据。

- 画面和手感需要带渲染的窗口。已导入项目且 `GODOT_BIN` 指向 Godot 4.8 stable 编辑器时，在 PowerShell 执行 `& $env:GODOT_BIN --path game -- --test` 进入[试玩沙盒](../game/main.gd)，跳过常规读档和自动保存。普通的 `py -3 tools/play.py desktop` 会使用玩家存档。
- Python 工具改动可跑 `py -3 -m unittest discover -s tests`。需要交付 Windows 包时按[构建说明](first-build.md#从源码运行)导出，在测试环境启动成品，核对新增内容能加载。
- 交付时说明实测结果和没覆盖的组合，分开写自动回放和真人试玩。

工作流参考 Lauren Tan 的 [pstack 操作手册](https://github.com/cursor/plugins/tree/48669ee2546d78385e7ef9373fa389050f03b910/pstack/skills/poteto-mode/playbooks)、[状态图方法](https://github.com/cursor/plugins/tree/48669ee2546d78385e7ef9373fa389050f03b910/pstack/skills/statechart) 和 Matt Pocock 的 [模块设计](https://github.com/mattpocock/skills/tree/main/skills/engineering/codebase-design)。本项目用 Godot 回放验证状态转移，未接入形式化证明工具。更多专项资料见[索引](skills.md)。
