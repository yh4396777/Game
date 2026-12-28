# 老雷的 Blender 与 Godot 角色制作流程

**只看现有模型**时，直接用下文的 Godot 实机检查与拍摄命令。**修改头部或服装**时，按需重做源裁片，再重建游戏网格与图集。最终以[人物评审卡](character-art.md)和游戏镜头为准。

## 从书中方法到老雷

何斌主编《计算机图形应用：游戏建模与材质制作》，电子科技大学出版社，2015 年。以下页码从本地 PDF 第 1 页起算。团队分段按顺序读正文，图版抽查，未逐幅人工核验。书中的案例主要使用 Maya、3ds Max 和 Photoshop。右栏是本项目的做法与检查建议。

| PDF 页与案例 | 在老雷身上怎么用 |
| --- | --- |
| 20–24、40–44，面向、焊接与软硬边，图 1-114 至 1-123 | 灰模出现黑三角先查面向、接缝重合点和法线。裁片脚本按顶点法线校正 Godot 三角形绕序。鼻翼与耳轮应连续，镜架转角要利落。轮廓已经折断时，单改法线无效。 |
| 71–76，2.5D 钟塔的倒角和细分，图 1-211 至 1-220 | 先用体积托住轮廓。衣物在原环线上细分一级，沿法线塑出大褶和滚边，在关节端减弱起伏。看斜侧剪影，袖山、领口和下巴都要读得清。 |
| 80、82–83、88–89、171，套装、发束和装备，图 1-250、3-67 至 3-69 | 保持素体尺度和关节中心。发束顺头壳绕开耳轮。手臂抬起和腿前摆时检查袖口、肩部、裤腿在弯折两侧能否套合，背包跟脊柱，挎包跟骨盆。 |
| 94–96、100–103、108–110，UV 检查，图 2-18、2-19、2-35 至 2-38 | 在检查副本上用有方向的数字格查镜像、重叠和拉伸。接缝放在结构转折或遮挡处，脸与图案优先分配精度。缩小后还要查相邻色块是否渗入。 |
| 112–117，NPC 展开，图 2-68 至 2-82 | 先分清对称和非对称件。脸从正面中线向颧骨、耳前展开，鬓角不能再出现一只眼。衣服顺结构拆分，左镜腿铜丝修补和胸前唱片图案只出现一次。 |
| 119–121、131–133、136–139，光影、金属和布料，图 2-86、2-113 至 2-117、2-128 至 2-133 | 先找肩、肘和腰带的受力方向，再加布纹。移动光源，铜丝上有窄反光，夹克折脊断续发亮，棉布亮部宽而弱。暗部仍能看出衣褶。 |
| 162–168，皮肤、发型、三视与领口，图 3-47、3-52、3-58 至 3-60 | 摘镜看正脸、斜面和侧脸。下颌到脖子逐渐降低正脸贴图权重，检查胡须是否拖到颈部。转身再看领口贴图能否贴住几何边缘。 |
| 176–188、189–199，灯光、法线、小木车光滑与 OCC，图 3-110、3-139 | 用掠射光找硬折，再转到有色光看材质。小木车案例局部减弱过重的环境遮蔽。对应检查耳窝、领下和图案周围是否压成死黑。项目衣料遮蔽来自褶皱和缝线计算，没有直接套用书中的 OCC 图层。 |
| 200–207，水手三转二，图 3-143、3-145、3-150 至 3-153 | 固定帧、镜头和出图尺寸，按不同朝向比较，再缩回游戏尺寸。若亮线粘成一块，先减细纹、保留轮廓。游戏运行时仍驱动三维关节，样片只供复查。 |

## 准备环境

在仓库根目录打开独立 PowerShell 窗口。本机使用 Godot 4.8、Python 3.11，`lib` 中已有隔离安装的 `bpy==4.5.9` 和 `numpy==1.26.4`。换机器时替换前两个路径，在空的 `lib` 中执行注释里的安装命令。保留项目已跟踪的基础网格、角色资源和贴图，脚本启动时会预加载它们。

```powershell
$work = 'D:/FogHarborReview/precision/blender'
$godot = 'D:/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe'
$env:PYTHONPATH = "$work/lib"
$env:APPDATA = "$work/sandbox"
# py -3.11 -m pip install --target "$work/lib" bpy==4.5.9 numpy==1.26.4
& $godot --headless --path game --import
```

## 按需重做裁片并回导

回导会写入 `game/art/anatomy/lei.res` 和 `keeper_cut.res`。先保留现有修改。每步检查退出状态，失败时停在该步，避免误用上一次的 `cut.bin`。

```powershell
$env:FOG_KEEPER_BASE = '1'
$env:FOG_KEEPER_OUT = "$work/input"
& $godot --headless --path game --script ../tools/export_keeper_motion.gd
if ($LASTEXITCODE) { throw '基础姿态导出失败' }
py -3.11 tools/keeper_cut.py "$work/input" "$work/cut"
if ($LASTEXITCODE) { throw '裁片生成失败' }
$env:FOG_KEEPER_OUT = "$work/cut"
& $godot --headless --path game --script ../tools/import_keeper_cut.gd
if ($LASTEXITCODE) { throw '角色资源回导失败' }
# 仅在重做皮料和织纹时启用下一行，会覆盖 oiled_hide.png
# py -3.11 tools/keeper_hide.py
& $godot --headless --path game --import
```

[裁片脚本](../tools/keeper_cut.py)调用[头部脚本](../tools/keeper_portrait.py)，从原来的头部和关节局部网格生成 `cut.bin`。[回导脚本](../tools/import_keeper_cut.gd)把 `Skull` 单存为 `lei.res`，另将 16 件网格写入衣物库。若看到 `Incomplete wardrobe`，先查本次裁片输出，头部文件可能已经写入。`FOG_KEEPER_BASE=1` 仅用于取基础版型，避免在成品上重复细分。

## 导出源裁片与离线拍摄

```powershell
$env:FOG_KEEPER_BASE = '0'
$env:FOG_KEEPER_OUT = "$work/release"
& $godot --headless --path game --script ../tools/export_keeper_motion.gd
if ($LASTEXITCODE) { throw '成品导出失败' }
py -3.11 tools/keeper_cycles.py --input "$work/release" --out "$work/model" --still --portrait --size 1220 --samples 18 --angle 32 --frame 1
py -3.11 tools/keeper_cycles.py --input "$work/release" --out "$work/clay" --bare --clay --portrait --angle 65 --frame 1
py -3.11 tools/keeper_cycles.py --input "$work/release" --out "$work/walk" --movie --size 720 --samples 12
```

- [Godot 导出](../tools/export_keeper_motion.gd)挂上旅行背包，先预热一圈，再按 30 fps 采当前 45 帧步态。`standing.json` 的 `actors[0].nodes` 记录父子关系，`frames` 保存逐帧局部矩阵。`standing.bin`、`colors.bin` 和 `uv2.bin` 必须来自同一批。若只需单帧站姿，另选输出目录，在导出命令末尾追加 `-- --idle`。
- [Cycles 脚本](../tools/keeper_cycles.py)每次在输出目录写入带贴图的可编辑 `keeper.blend`。用不同目录保留各版。`--still` 输出全身 `keeper.png`，`--portrait` 输出 `portrait.png`。`--frame` 从 1 开始，`--angle 0` 正脸，`90` 侧脸。`--bare` 隐藏墨镜和修补铜丝，`--clay` 用灰泥与侧上方条形光看真实起伏。
- `--movie` 用 CPU 渲染一圈 `frames/walk-*.png`。有多帧且 PATH 中有 FFmpeg 时，另合成循环两遍的 `walk.mp4`。做材质前后对比时固定帧、角度、尺寸和采样数。

## 重建游戏网格与图集

游戏默认加载 `lei_field.res` 和 `lei_2k.png`。源裁片仍用于离线建模和角色库原件测试。使用独立的 Python 3.13 环境，避免与上方 Blender 的依赖混用。保留本次生成目录，以便同时更新网格和底色。

```powershell
$env:FOG_KEEPER_BASE='0'
$env:FOG_KEEPER_OUT="$work/dense"
$env:PYTHONPATH="$work/mesh-lib"
# py -3.13 -m pip install --target "$work/mesh-lib" numpy scipy trimesh fast_simplification xatlas Pillow
& $godot --headless --path game --script ../tools/export_keeper_motion.gd -- --dense
if ($LASTEXITCODE) { throw '裁片导出失败' }
py -3.13 tools/keeper_lowpoly.py "$work/dense" "$work/hd" --detail
if ($LASTEXITCODE) { throw '网格生成失败' }
& $godot --path game --audio-driver Dummy --script ../tools/bake_keeper_atlas.gd -- "$work/dense" "$work/hd"
if ($LASTEXITCODE) { throw '图集烘焙失败' }
py -3.13 tools/keeper_glb.py "$work/dense" "$work/hd"
if ($LASTEXITCODE) { throw 'GLB 导出失败' }
Copy-Item -LiteralPath "$work/hd/lei_field.res","$work/hd/lei_2k.png" -Destination game/art/anatomy/
& $godot --headless --path game --import
& $godot --headless --path game --script res://tests/keeper_face.gd
& $godot --headless --path game --script res://tests/walk_cycle.gd -- --intersections
```

实机的 UV 是统一图集坐标，原裁片标记存在 CUSTOM0.xy，第四个分量保留下摆的跟随权重。单独的眼球、面部和须束分别使用 5、4、8 号标记。烘焙读取 `tools/art/lei_paint.png` 的底色，虹膜只画在眼球上。高精度版以三角形面片塑出头发、鬓角、口髭和颌须的轮廓。省去 `--detail` 可生成独立的小网格对照样本，不能用它替换高精度实机资产。

走路一圈 1.5 秒，分为两组镜像的八拍。以身高 108 像素的机位计算，平地一圈 76.5 像素，支点由鞋底轮廓决定。CMU 02_01 的根节点先扣掉匀速前进量，再保留前后移动、左右承重、骨盆侧倾和胸廓俯仰。脚底目标点先在世界坐标下确定，再转入倾斜后的髋关节空间。手臂采用 CMU 02_01 与 02_03 的步行、跑步轨迹重定时。楼梯按实际踏板位置驱动脚步，缩小步行动捕的摆臂幅度。跑步允许腾空。键盘按住 Shift 用原跑速，按住 Alt 加速，夜探轻按 Ctrl 开关静步。

## 贴图、几何和实机边界

[原画 vic.png](../game/art/vic.png)保留。由原画生成的[正面辅助图](../game/art/anatomy/lei_front.png)是现有输入，上述命令不会生成它。`Skull` 的 `UV.x` 区分皮肤 4、眼球 5。皮肤用 `UV2` 映射正面图，`COLOR.a` 从脸上的 1 渐变到颈部的 0。Blender 的 `Atlas` 已翻转 V，另存的 `Godot UV` 和 `Godot UV2` 保留原值。

耳廓 `Auricle`、头壳和发束 `Salt`、带褶皱与图案的 T 恤 `Concert`、镜腿铜丝 `Copper` 都有独立几何。衣物与附属件的 `UV2.x` 标记材质，1 至 8 依次为夹克、裤料、帆布、缝皮、金属、发、印花与皮肤。`UV2.y` 表示磨损或凹处明暗，负 U 部件取顶点色。[皮料烘焙](../tools/keeper_hide.py)将毛孔、油染和织纹分别写入 RGB。改 UV 前先查[实机着色器](../game/world/keeper.gdshader)，衣摆的顶点色透明通道还参与摆动。

**离线画面能查轮廓、法线和套合。** Blender 还原局部关节动画和衣摆形变，材质版额外加入细发及短须。加 `--no-strands` 可只看游戏网格，灰模已关闭附加毛发。当前角色用分件关节和着色器形变，未做全身连续蒙皮或布料模拟。修改 `keeper.blend` 不会自动回写游戏。

**实机要另查手脚、接地与光照。** 关闭 `FOG_KEEPER_BASE` 后，可用以下命令检查导入网格、手掌方向、动作复位并留柜台镜头。最后一条需要图形显示。

```powershell
$env:FOG_KEEPER_BASE = '0'
& $godot --headless --path game --script res://tests/anatomy_019.gd
$env:FOG_ATTITUDE_SHOTS = "$work/counter"
& $godot --path game --resolution 1280x720 --audio-driver Dummy --script res://tests/keeper_attitude.gd -- --shots
```

再在夜探中走过工作灯、停步转身、上梯、握住把手并中途松开。检查衣带穿插、握点漂移、鞋底滑动和雨中反光。影棚的面积光、接触影、皮肤散射与实机的分层光照不同，无法由样片推断游戏帧率或所有动作下的接触情况。
