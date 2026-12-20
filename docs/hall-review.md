# 扩建场景实机复核

按[全局美术与动态表现规范](art-direction.md)检查三间可步行扩建厅和店内三处设备机位。图片在本机 `build/hall-review/`，由[独立测试](../game/tests/hall_review.gd)保存。下表链接为 1280 × 720，`before-` 为改前实机图，`large-` 为 1920 × 1080、大字、加深底色和减少动效同时开启的图。

| 地点 | 观察与处理 | 实机图 |
| --- | --- | --- |
| 温室和供水台 | 原先谷物、葡萄和雾叶挤成同一片，水线悬在半空。改为入土的弯茎、谷穗、果串、湿土和贴槽滴灌。供水灯跟随水务状态，提示移到叶片和头顶上方。 | [改前](../build/hall-review/before-garden-on.png) · [晴](../build/hall-review/garden-dry.png) · [雨](../build/hall-review/garden-on.png) · [大字](../build/hall-review/large-garden-dry.png) |
| 酒坊 | 旧指示点落在罐盖把手上，整片铜面随开工变亮。调整至压力表下方，表针、蒸汽和附近铜面随工作状态变化。观察左侧窗光与两盏吊灯的交接。 | [改前](../build/hall-review/before-brew-on.png) · [停机](../build/hall-review/brew-wet.png) · [运行](../build/hall-review/brew-on.png) |
| 制造间 | 原来的条形传送带横穿机架。改用图中两段既有辊道和木箱，压力机前方留空。各台指示灯读取各自的加工状态。 | [改前](../build/hall-review/before-mill-on.png) · [待机](../build/hall-review/mill-wet.png) · [运行](../build/hall-review/mill-on.png) · [大字操作](../build/hall-review/large-mill-panel.png) |
| 后院 | 水务设备和两列田架挤在同一屋檐下。保留通行空间，调低色彩饱和度，表针和出水口随设备朝向翻转。 | [改前](../build/hall-review/before-yard.png) · [后院](../build/hall-review/yard.png) |
| 地下室 | 水务停机和制水后的外观原本一样。增加表针、出水残滴和机架灯，仓库前四件库存对应四处箱签。 | [改前](../build/hall-review/before-cellar.png) · [空仓](../build/hall-review/cellar.png) · [制水与入库](../build/hall-review/cellar-on.png) |
| 二楼工坊 | 原先不同纵横比的样品居中绘制，薄盒和徽章悬空。按底缘重新定位，补了托板接触阴影。 | [改前](../build/hall-review/before-workshop.png) · [样品架](../build/hall-review/workshop.png) |

## 机位、光与动作

工作面宽 1600，高 900。温室灯位在（273，99）、（1277，99），酒坊在（696，117）、（1070，117），制造间在（408，311）、（1001，319）、（1458，330）。角色在距灯中心水平 24 至 525 单位间平滑衰减，制造间减至 401。灯下转向由各灯强度和窗光共同决定。人物投影随光位偏移，靴底单独保留接触阴影。雨丝按窗洞和玻璃亮度遮罩，湿度变化作用于地面已有反光。减少动效时固定镜头、暂停雨丝和叶片摆动，仍可识别工作状态。

每厅的 `entry`、`dry`、`wet`、`on`、`walk0` 至 `walk3`、`panel` 分别记录入口、早上、傍晚雨天、同机位开工、每隔 1/6 秒的行走和操作页。可对比[温室迈步](../build/hall-review/garden-walk0.png)、[支撑换脚](../build/hall-review/garden-walk2.png)、[酒坊入口](../build/hall-review/brew-entry.png)和[制造间靠台](../build/hall-review/mill-walk1.png)。

## 复现与边界

在项目根目录使用 Godot 4.8 运行。测试使用沙盒会话，预置了六块田、部分成熟作物、作业记录和固定天气。经营数值、作业完成条件及存档迁移另测。

```text
godot --path game --audio-driver Dummy --resolution 1280x720 --script res://tests/hall_review.gd -- --shots
godot --path game --audio-driver Dummy --resolution 1920x1080 --script res://tests/hall_review.gd -- --shots --large
```

通过输入处理函数注入鼠标与按键，检查六块田、供水台、酒坊三个站点、制造间五个站点、相邻厅双向切换、返回店铺、模拟失焦后暂停和恢复。每组共 105 项，含 31 次图像保存。没有人工逐键操作或实测操作系统切换窗口。图像保存成功不代表画质达标。

当前背景仍保留绘制在原图中的静态水痕、阀门、部分烟迹和远港，窗外景物没有完全独立的视差。温室作物和箱件与背景的笔触密度仍有差距。手电在工作面有局部光锥，尚无逐件机械遮挡。未测各类设备朝向组合、实机长时间帧时、其他显卡及移动平台。

## 生产与搬运的手脚接触复查

经营指令成功后，老雷走到操作面，按 CMU 02_06 俯身曲线分开处理上身前倾、屈膝与包带滞后。双臂按肘部朝向和实际臂长反解。手握住轮柄后再转阀，出水和指示灯随后改变。货架两侧的木箱各有握把，起落共用同一托板高度。批量收获选取实际入库的一块田展示采摘，仓库关闭时按出入库方向演示一次搬运。

| 机位 | 六个时刻的实机截图 |
| --- | --- |
| 温室 | [播种](../build/work-action/sow.png) · [扳阀](../build/work-action/water.png) · [收葡萄](../build/work-action/pluck.png) |
| 酒坊与制造间 | [酿造](../build/work-action/brew.png) · [双手搬箱](../build/work-action/crate.png) · [拨杆](../build/work-action/lever.png) |
| 店内工坊、水务与仓库 | [开关](../build/work-action/workshop.png) · [出水](../build/work-action/cellar.png) · [入库](../build/work-action/stock1.png) · [反向出库](../build/work-action/stock-1.png) |

初次检查发现木箱在伸手前悬空、供水阀缺少连接、取下的果串被手掌遮住。补上托板和管路，缩短接近距离并调整果串朝向。复测以 1/60 秒推进，取接触阶段的每帧测量。阀门、播种及拨杆的掌心投影与目标最大相差 0.33 个逻辑像素，鞋底相对人物根节点的最大位移为 0.22 个逻辑像素。木箱以双手到握把的三维距离检测。未逐根验证指节碰撞，收获后未逐株清空果实。

脚本模拟键鼠跳过、失焦暂停恢复、重复提交、库存不变直接关闭及切换房间。经营逻辑先结算，视效中断不重复扣料或回滚。内存沙盒无头 182 项，1280 × 720 实机 192 项（含十张连帧图保存）。[测试日志](../build/work-action/test.log)

```text
godot --path game --audio-driver Dummy --resolution 1280x720 --script res://tests/station.gd -- --shots
```
