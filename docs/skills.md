# 遇到具体任务时如何选择技能

本仓库的领域技能负责本项目的输入、交接与验收。12 个技术技能来自 [awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/badbc5682364339aa7976984c8348c8a754c2671/skills)，调研时仓库约 1.53 万星。均在项目的 `.agents/skills/` 中，无需全局安装。未安装上游的全局路由、钩子或可执行脚本。按具体问题挑一到两份技术资料，避免把所有内容放进每个 Agent。

| 卡在哪里 | 先由谁负责 | 技术技能 |
| --- | --- | --- |
| 背包层级、HUD 与商店切换、手柄焦点回不来 | UI、交互 | [game-ui-ux](../.agents/skills/game-ui-ux/SKILL.md) |
| 容器挤压、窗口缩放、焦点邻居、透明面板吃点击 | UI、Godot 工程 | [godot-ui-control](../.agents/skills/godot-ui-control/SKILL.md) |
| 开包按键穿透、重绑定冲突、控制器输入丢失 | 交互、遭遇 | [input-systems](../.agents/skills/input-systems/SKILL.md) |
| 横版相机转向、跟随抖动、边界和遮挡 | 关卡、美术 | [camera-systems](../.agents/skills/camera-systems/SKILL.md) |
| 不可达目标、回程卡死、路径前置互锁 | 关卡、QA | [level-design](../.agents/skills/level-design/SKILL.md) |
| 纵深层级、光照、材质和表现预算 | 美术指导 | [game-visuals](../.agents/skills/game-visuals/SKILL.md) |
| 提示重复、台词与环境声争抢、状态切换 | 声音设计 | [audio-design](../.agents/skills/audio-design/SKILL.md) |
| 分支条件、叙事标记、退出后恢复 | 编剧、编辑 | [dialogue-systems](../.agents/skills/dialogue-systems/SKILL.md) |
| 一个实例改变所有物品、批量内容加载 | 背包、架构、工具 | [godot-resources](../.agents/skills/godot-resources/SKILL.md) |
| 结算中断、存档槽、版本迁移 | 架构、QA | [save-systems](../.agents/skills/save-systems/SKILL.md) |
| 无界面测试没断言、报错仍返回成功 | 工程、QA | [godot-gdscript-headless-testing](../.agents/skills/godot-gdscript-headless-testing/SKILL.md) |
| 导出预设、模板、构建后资源丢失 | 构建负责人 | [godot-export](../.agents/skills/godot-export/SKILL.md) |

## 生产线评审对照

[设备图册](design/EQUIPMENT.md)给出每台的专属操作。下表把固定版本的 25 份上游技术资料对应到项目问题，方便按需查阅，原文与来源校验值保持一致。

| 技术资料与参考页 | 在本项目里核对什么 |
| --- | --- |
| 声音设计、动态音乐 | 缺料和完成提示能否听辨，雨声变化会不会盖过柜台门铃 |
| 摄影机、跟随与构图 | 站在 A02 左右两边，桶和出料口能否同时入镜 |
| 对话系统、Ink 与 Yarn 参考、自定义对话运行 | NPC 区分见过样品、已交原件与仅预览商品。重放对白不重复交付 |
| 游戏界面、布局与流程 | B02 用掉最后一瓶水前，手柄焦点能否回到改选 |
| 游戏视觉、美术方向、渲染器 | A01 的雨线在檐下止住，J04 昼夜预览与真实房间的灯相互独立 |
| Godot 导出、预设与命令 | 按设备编号核对图标、独立工作区和批次标签在构建中都能找到 |
| 无界面测试 | 两台设备争用同一物品、重复确认和读档重领各有明确断言 |
| Godot 资源、资源模式 | 同一图样造两台，改动一台的进度不影响另一台 |
| Godot 控件、布局与主题 | 在窄窗口同时显示整批重量、返还的容器和取消按钮 |
| 输入系统、缓冲与无障碍 | 拖动中失焦不扣材料，返回场景不触发第二次互动 |
| 关卡设计、节奏与引导 | 造完工作台后楼梯、出入口和取货方向仍可达 |
| 存档系统、版本与迁移 | 迁移原供水台日额度，保留已领取状态，避免补发旧产物 |

## 未覆盖的问题

先说明缺的是领域判断、技术 API、实测证据还是用户决定。技术缺口先核对对应版本的 [Godot 文档](https://docs.godotengine.org/en/stable/)，再用 GitHub 查相同引擎、版本、输入类型和故障的高星技能，读实际 SKILL.md 与依赖。查星数、最近维护、测试、许可证和副作用。未定位根因时不要为了装技能而装技能。

例如 [Claude Code Game Studios 的 UX 审查](https://github.com/Donchitos/Claude-Code-Game-Studios/blob/main/.claude/skills/ux-review/SKILL.md) 与[平衡检查](https://github.com/Donchitos/Claude-Code-Game-Studios/blob/main/.claude/skills/balance-check/SKILL.md)可帮助查漏，但依赖其自有配置与命令，作为评审参考。技能不能替代用户意图、授权或实际测试。与项目冲突的自动审批、外部服务与生成指令不得启用。

上游来源、提交、文件哈希在 [source.json](../third_party/gamedev-skills/source.json)，随附 [Apache 2.0](../third_party/gamedev-skills/LICENSE) 和 [NOTICE](../third_party/gamedev-skills/NOTICE)。更新走独立的 `codex/skills` 分支，先审差异，重新验证来源、许可证、技能入口、引用和自动化影响。不要在原文里混写本项目策略。
