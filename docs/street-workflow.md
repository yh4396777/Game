# 做一段能来回走的夜路

先写玩家出门时要找什么、回程为什么想换路。用[箱庭草案](yard-design.md)选一处。设计依据可追到[体验与选择](reading-schell.md)、[关卡与镜头](reading-ono.md)、[原画构图](reading-art.md)和[实机观察](field-observations.md)。保留一张改前画面和一条未开捷径的回程记录。

## 一站的制作单

| 制作项 | 先决定 | 实现与反例 |
| --- | --- | --- |
| 地标 | 远处剪影、旧行当、谁还在用、有什么痕迹 | 每站只选一个主形。蒙掉地名和提示，从两个方向各走一次。重返凭物件相对位置认路 |
| 踏面 | 画两层剖面，注明高差、单向落点、负重回程、最后一处安全停步 | [街段](../game/data/sections.json)与[夹层](../game/raid/road_decks.gd)共用[脚点](../game/raid/vertical_routes.gd)。每条单向边都从终点实际走回来 |
| 决策 | 先画完整可达的徒步路，再加开门、引开人、强拆或绕路 | [工序](../game/raid/yards.gd)用 line、stop、watch、work、shaft、via 和 quiet。检验机关未解、解到一半、已解、暴力破坏、次夜重返 |
| 信息 | 线索先于答案出现。失手时有可感知的原因 | 看轮轴、阀位、片孔和灯色。只给眼前的地标、实物和此次动作的代价。拿货、磨损和离开前能回头。保留实际滤罐余量，禁止估算回城或画折返线 |
| 人物 | 这人为何在这里，知道什么，听到声音去哪里，何时放弃 | [街坊](../game/raid/road_folk.gd)与[巡逻](../game/raid/patrol_sense.gd)分开。请走掉的巡逻、交谈中的人、已接警的人各试一次，避免平白复活或反复重置搜索 |
| 物资 | 业主、存放方式、库存、留下、返程、次夜补缺 | 实物归属、触点、开盖与结算对同一箱号。不要用新增满箱稀释经营资源的价值 |
| 光线 | 主光从哪里来，开关影响什么，坏天气会改变什么 | 晴雨各在同一脚点拍断电和复电。灯、管、绳要能找到支撑。确认上下层、立面、鞋底、半遮挡人物一起响应 |
| 节奏 | 哪段用于瞭望、追人、喘息，哪段应该裁短 | 分开测构图空白、操作间隔、路线与风险决策。不能用一列说明牌通过关卡验收 |

### 本轮线路

- 五条直街各穿过四块，旧街 80 站可选。每块宽 1,040，脚点 305–1,345。改街宽时同步查出入口、镜头换原点、追击与同版读档。楼内房间由各自左右墙和建筑楼层决定形状，见[六区图与关系检查](night-atlas.md)。新增房间先检查同层接缝、梯脚、临时借道与开闩后折返，再按[实机截图流程](visual-audit.md#六区室内与值守)复拍。
- [沿街布置](../game/raid/streetscape.gd)按线路、街块和楼层给出稳定的 x、level、width、kind、variant。每层分别预留箱盖、住户、机关、梯口的空间。[画面](../game/world/street_props.gd)、[交互框](../game/world/locations.gd)和检查都取这一份数据。放完还要看跨段之前、之后各半屏，防止接缝跳出物体。
- 站内 30 和 37 两头的配电闸控制中间八块及 19、45 的货梯。复电状态随站保存。工作灯和排汽阀属于临时状态，重开一晚或读档后清除。每站两组汽路分开，街面 8、25 对应 17，44、56 对应 49；夹层 15、44 可控制对应旁路。汽雾只改变对应岗哨的视听范围。夹层 17、49 拉牵索铃，声源按朝向落在街面东西铃架。强拆按一次即生效。气枪花一发，消防斧能砍三种低位搭扣。两者都磨损并引警。
- 三处多拨杆谜题按[机关状态机](../game/raid/yard_puzzles.gd)检查每个可达错位。交互过程中保留原来的回廊。破坏只适用于[有外露卡扣的六站](../game/raid/yard_breach.gd)，压力容器不走此路径。

## 每轮批查

在仓库根目录打开 PowerShell。用新目录存结果，避免把玩家档案或旧图当测试数据。下文假设 Godot 控制台程序可通过 `godot` 调用。

```powershell
$review = Join-Path $PWD ("build/road-" + (Get-Date -Format yyyyMMdd-HHmmss))
$env:APPDATA = (New-Item -ItemType Directory -Path "$review/sandbox" -Force).FullName
$env:FOG_DENSITY_REPORT = "$review/density.json"
py -3 tools/content.py check
foreach ($suite in 'street_density','street_power','pull_bell','road_folk','yard_walk','yard_breach','avenue_distance','road_decks','street_levels','vertical_contacts','wing_inquiry','wing_ambush') {
    godot --headless --audio-driver Dummy --path game --script "res://tests/$suite.gd"
    if ($LASTEXITCODE) { throw $suite }
}
py -3 tools/scene_audit.py capture --out "$review/vertical" --vertical --reel
py -3 tools/scene_audit.py capture --out "$review/full" --full --compact
```

对照上一轮时按[拍摄说明](scene-audit.md)追加 `--baseline`。用有图形设备的引擎跑 `street_power.gd`、`keeper_attitude.gd`、`yard_walk.gd`，命令末尾加 `-- --shots`，输出目录分别由 `FOG_POWER_SHOTS`、`FOG_ATTITUDE_SHOTS`、`FOG_YARD_SHOTS` 指定。无窗口模式只证逻辑。

1. 看 `street_density` 的 off/on 和 street/deck。沿同一连续踏面平移完整窗口，以脚点中心量间距。若间距为 d，窗口宽 w，则中间有 max(0,d−w) 长度看不见可操作点。全街按可移动的窗口总长度加权。最窄默认步行视野约 601.5，宽景约 689.7。看 `no_action_ratio` 与 `wide_empty_ratio` 两个边界，不把它们当动态摄像机的逐帧实测。
2. `longest` 排除不可用的工序，包含可阅读物和独立灯。超过 8 秒需回查，这是本项目复查线。`route_longest` 进一步排除镜、簿、风袋、传声管、小灯，保留通路、物资、街坊和影响巡逻的设施。先处理最长的五段。按初始状态计算，不保证玩家拿空货箱、清走敌人后仍有相同价值。
3. 陈设横向投影只说明有东西。看 `least_screen`、同种连排、同序重复，回到现场遮掉提示走一遍。灯灭时能否辨认入口，人物会不会与背后横梁重合，玩家能否预判落点？
4. 第一次不开提示，第二次换方向带货走。记下第一个误判、试错后的行为、最终回程和重访动机。把实看截图和未测项记入[复查表](visual-audit.md)。自动扫描不替代陌生玩家试玩。
