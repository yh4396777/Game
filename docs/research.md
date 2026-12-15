# 六款竞品的机制拆解

调研快照为 2026-12-15。玩家所说的《这就是我的战争》按《这是我的战争》即 This War of Mine 理解，《深空当铺》按《深空当铺：可能是偷的》理解。下文是基于公开说明和第三方项目的机制分析。未运行商业游戏或修改器，未读取用户存档，未还原闭源算法。所有对照实验都尚未执行，候选机制需要结合制作人文档评审。

## 1 · 这是我的战争　谁替外出者承担机会成本

**可证实的行为。** [11 bit studios](https://11bitstudios.com/games/this-war-of-mine/) 与 [Steam 说明](https://store.steampowered.com/app/282070/This_War_of_Mine/)描述昼夜交替、白天经营避难所与夜晚外出搜集。夜晚派谁出去，会同时改变留在据点的劳动力安排。[社区容器研究](https://github.com/Mydayyy/ThisWarOfMineUnpacker)只支持对资源容器组织的判断，不能证明物品概率、角色决策或事件权重。

**机制假设。** 同一件物资的价值取决于“最晚什么时候到”以及外出造成的留守缺口。货物账与人力账必须分开。若一次空手返回仍消耗关键时段，空包本身已经有代价，再叠固定扣款可能重复惩罚。

**反证实验。** 固定路线、货物与出行时间，分别只改变据点劳力余量、只改变物品交付期限。记录提前返回率、次日未完成工作、损失归因。若两组只随货价调整，就不支持劳力压力是主要原因。不要先默认我们的游戏有昼夜、同伴或道德系统。

## 2 · 深空当铺　单件标价和经营价值为何相反

[官方介绍](https://store.steampowered.com/app/4348910/?l=schinese)列出制造、交易、递增租金、顾客身份和派系关系。[物品详情模组](https://github.com/Nwflower/item-details)额外显示标签、瑕疵、估值分解和每格价值。[社区存档工具](https://github.com/BigMancer/probably-stolen-save-editor)区分库存、售出数据、日计数与租金计时。[玩家计算器](https://github.com/beooto/water_purifier_calculator)演示把加工条件转成“到期能否达标”的反向求解。模组额外暴露的信息不能算作原版界面信息，工具假设也可能随补丁过时。

**拆解。** 把商品分成物品身份、已知属性、估计售价、实际成交、可用加工时段。单件估值高可能无法在付款前变现。比较“只显示估价”“另显示预计销路”“再显示占用空间”三种信息条件下的选择变化。若收益差异主要来自顾客到达波动，改背包大小无助于改善选择质量。是否有当铺、鉴定、租金与派系均待定。

## 3 · 银松镇　看见一扇门和真正能通过之间的差距

[官方介绍](https://store.steampowered.com/app/2333000/Silver_Pines/)提到有限库存、可避开的遭遇、锁门和新通路。[社区交互攻略地图](https://github.com/qiangsi/silver-pines-map)把地点、访问条件、章节和易错过事项分层表示。它适合检查玩家需要记住的关系，不能据此认定原作场景树或寻路算法。

**拆解。** 横版画面的左右距离并不等于可达距离。把“看见、已知条件、满足条件、走过、还能返回”拆成五种证据。保持拓扑不变只调前景遮挡，再保持画面不变只调返程捷径。记录误入、发现入口耗时、回程空走占比、是否能预判无法返回。若主要错误来自层级混淆，先解决空间提示。不要照搬地图节点或谜题。

## 4 · 潜水员戴夫　回店的约束怎样改变下一趟目标

[官方介绍](https://store.steampowered.com/app/1868140/DAVE_THE_DIVER/?l=schinese)说明白天取得食材、晚间经营餐厅。[社区存档模型](https://github.com/hypery11/DaveTheDiverSaveEditor)按原料、分店库存、员工等级和部分品质信息组织数据，并注明内容版本覆盖存在缺口。这为分离库存和服务能力提供线索，不能推出原作客流函数。

**拆解。** 到货量、可制作量、可服务量、真实成交是四个不同数字。先冻结客流与配方，只改变服务容量，再固定容量改变到货组合。若增加稀缺原料没有提高销量，查缺少的互补投入、剩余服务时隙与需求上限。追踪下一趟主动寻找缺口的比例。保留双向因果，经营业态和日程不预设。

## 5 · 戴森球计划　从目标产出反查是哪段限流

[官方介绍](https://store.steampowered.com/app/1366540/Dyson_Sphere_Program/?l=schinese)明确从采集到自动生产的链条。[DSP 计算器的配方结构](https://github.com/KirkMcDonald/dsp-calculator/blob/main/recipe.js)把耗时、输入和多种产物分开，数量使用有理数。[FactorioLab](https://github.com/factoriolab/factoriolab)提供从生产目标估算资源与工厂需求的外部对照。这些是规划模型，不等于逐帧运行结果。

**拆解。** 先逆推达到目标需要的批次，再顺推离散批次、共享工位、在制品、滞后和残余库存。固定原料增加一个工位，若只增加积压，限制可能在下游。遇到联产或循环配方时用物料平衡和有界容量，不能把同一副产物分给两个订单。本项目已提出由玩家自制设备和搬运物料。需要观察哪些交接能改变选择，哪些只增加点击。

## 6 · 城市天际线　有需求也可能没有成交

[一代官方页面](https://store.steampowered.com/app/255710/Cities_Skylines/)提供城市系统背景。[一代 TransferManagerCE 模组](https://github.com/Sleepy334/TransferManagerCE)把距离偏好加入匹配，说明匹配策略可单独影响服务成本。**二代**[官方经济开发日志](https://www.paradoxinteractive.com/games/cities-skylines-ii/features/economy-production)进一步讨论企业利润、资源与运输成本。两代实现不同，模组行为也不能倒推原版优先级。

**拆解。** 区分潜在需求、能付费的需求、可以抵达的订单与完成交付。固定总供需，只改变顺序或履约成本，观察滞销与等待是否同时出现。若降价无效而调整匹配后成交增加，优先查匹配。可用聚合需求试验，无需先模拟每位居民。

## 生产线要验证的问题

以下为本项目的试验设想，尚无试玩数据。依据见[生产线提案](design/PRODUCTION.md)。

- **瓶颈在哪里**　固定雨水、燃料和晚间需求，分别增加收集器、供水台或一小时可用时间。对照可饮用水的实际领取数，排除待领库存造成的假增产。
- **搬运有没有意义**　同样两批原水，一次让供水台和过滤器相邻，一次分放两层。记录中途改送灌溉、改作留用的次数与纯往返耗时。只有多走路却没有新决策时，优先复查布局。
- **独立界面是否可辨**　遮住设备标题，用同一桶雨水观察玩家能否从工作区看出用途、预计结果和退回的容器。错选后再分辨问题来自外形相似还是缺少用途提示。

## 联合评审时如何定位问题

| 制作人反馈 | 先区分的原因 | 最小对照和接手角色 |
| --- | --- | --- |
| 总是拿同一种货 | 单格价值占优、销路稳定、形状容易放 | 同一批物资固定售价换形状，再固定形状换需求。背包与经济策划联查 |
| 总在最后时刻才撤 | 信息出现太晚、继续搜收益过高、回程代价太低 | 固定掉落，只提前显示回程信息。关卡与体验设计联查 |
| 店里很忙却挣不到钱 | 缺互补品、工位饱和、无法成交、回款延迟 | 对照可生产、可服务、已交付、已收款。经营与经济策划联查 |
| 剧情物品挤掉经营物资 | 不知道用途、不可替代、占格与触发冲突 | 在相同背包布局下只改变用途提示，复查弃置和替代路径。编剧与背包策划联查 |

## 工作流选材

星数为调研时 GitHub 页面约数，反映关注度。实际采纳依据是能否改善本项目的交接与验证。

| 参考 | 采用的做法 | 本仓库的取舍 |
| --- | --- | --- |
| [Superpowers](https://github.com/obra/superpowers) 约 33.8 万星 | [完成前验证](https://github.com/obra/superpowers/blob/main/skills/verification-before-completion/SKILL.md) | 每项验收保留具体证据，失败重开方案 |
| [Anthropic Skills](https://github.com/anthropics/skills) 约 20.8 万星 | [真实请求与评测](https://github.com/anthropics/skills/blob/main/skills/skill-creator/SKILL.md) | 以用户反馈演练路由、确认和返工 |
| [Claude Code Game Studios](https://github.com/Donchitos/Claude-Code-Game-Studios) 约 4.32 万星 | 区分制作、设计与验收 | 按决策调用少数必要岗位，避免全员同时改文件 |
| [Game Loop](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) 约 1.53 万星 | 由试玩结果驱动下一轮 | 固定 Godot，迭代先交提案，实施由制作人确认 |
| [Godogen](https://github.com/htdt/godogen) 约 7700 星 | 引擎验证与截图 | 区分无界面测试和实际画面证据 |

另外参考 [MDA](https://users.cs.northwestern.edu/~hunicke/pubs/MDA.pdf) 从体验倒查规则、[Rami Ismail 的原型与垂直切片](https://ltpf.ramiismail.com/prototypes-and-vertical-slice/) 区分玩法疑问和生产能力、[Steve Bromley 的试玩主持方法](https://www.stevebromley.com/blog/2015/01/06/some-things-ive-learned-about-moderating-playtesting-sessions/) 区分行为与解释，以及 [Anthropic 的工作流模式](https://www.anthropic.com/research/building-effective-agents) 分离调度、执行和审查。没有全局安装外部技能或自动执行第三方代码。
