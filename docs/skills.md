# 雾港开发资料索引

本项目校验禁用 Computer Use。录像先下载到稳定本地文件，按[下载与复核](reference-video.md)取帧。界面按[游戏画面](../.agents/skills/directing-game-visuals/SKILL.md)检查，文案按[中文去模板腔](../.agents/skills/humanizer-zh/SKILL.md)和[雾港人物](../.agents/skills/harbor-dialogue/SKILL.md)检查。[安装来源](../.agents/skills/UPSTREAM.md)记录各自的固定版本和本地改编。

项目技能入口为 [`$fog-harbor`](../.agents/skills/fog-harbor/SKILL.md)。想试玩法、查性能或重构，见[独立开发工作流](solo-workflow.md)。想批量加夜探地点、剧情视角或人物，见[内容模板](content.md)。

场景批改使用[同机位取景与对照](scene-audit.md)，镜头和关卡依据见[视频观察](field-observations.md)与[本地书稿笔记](book-lenses.md)。这些是同一入口下按需查阅的资料。

下表保留 `fogharbor/skills` 下的 9 项项目经验和 12 项技术资料，按具体问题手动选读。它们不会作为 21 个独立技能自动加载。

| 遇到的问题 | 雾港经验 | 技术细节 |
| --- | --- | --- |
| 不知道参考玩法为何有效 | [竞品研究](../fogharbor/skills/raid-research/SKILL.md) | [关卡和可达性](../fogharbor/skills/level-design/SKILL.md) |
| 夜探路线重复、前景挡住交互点 | [横版路线与遭遇](../fogharbor/skills/sideview-encounters/SKILL.md) | [镜头跟随](../fogharbor/skills/camera-systems/SKILL.md)、[光照与层次](../fogharbor/skills/game-visuals/SKILL.md) |
| 满包、旋转或撤离后物品数不对 | [背包与撤离](../fogharbor/skills/pack-extraction/SKILL.md) | [同版结算与恢复](operations.md#存档与续玩) · [存档技术资料](../fogharbor/skills/save-systems/SKILL.md)仅查原子写入和完整性校验 |
| 带回了货，次日经营没变化 | [跨系统追踪](../fogharbor/skills/raid-studio/SKILL.md)、[经营与供需](../fogharbor/skills/store-economy/SKILL.md) | [资源加载与实例共享](../fogharbor/skills/godot-resources/SKILL.md) |
| 台词与交易结果不符、演出中断 | [叙事与原稿](../fogharbor/skills/story-editing/SKILL.md) | [对话分支](../fogharbor/skills/dialogue-systems/SKILL.md)、[声音反馈](../fogharbor/skills/audio-design/SKILL.md) |
| 关背包后误触、焦点丢失 | [界面与交互](../fogharbor/skills/raid-interface/SKILL.md) | [信息层级](../fogharbor/skills/game-ui-ux/SKILL.md)、[控件布局](../fogharbor/skills/godot-ui-control/SKILL.md)、[按键与重绑定](../fogharbor/skills/input-systems/SKILL.md) |
| 无法稳定复现，或测试报错仍通过 | [测试与观察](../fogharbor/skills/raid-playtest/SKILL.md) | [无界面测试](../fogharbor/skills/godot-gdscript-headless-testing/SKILL.md) |
| 新模块跨共享状态，导出后资源缺失 | [模块与架构](../fogharbor/skills/godot-modules/SKILL.md) | [构建与导出](../fogharbor/skills/godot-export/SKILL.md) |

## 来源和校验

在仓库根目录运行 `py -3 studio.py doctor` 检查上表的入口、配套引用和上游文件。技术资料取自 [awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/badbc5682364339aa7976984c8348c8a754c2671/skills)，保留[来源与校验值](../third_party/gamedev-skills/source.json)、[Apache 2.0](../third_party/gamedev-skills/LICENSE) 和 [NOTICE](../third_party/gamedev-skills/NOTICE)。

[工作流](solo-workflow.md)另按需引用 pstack 的四项工程原则，保留 [MIT 许可](../third_party/pstack/LICENSE)。这些原文与项目技能入口独立于上表的 21 项检查。
