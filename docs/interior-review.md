# 夜探建筑实机检查

按[全局美术与动态表现规范](art-direction.md)复核九栋建筑。使用游戏的地图、跟随机位、光照和三维演员，内存种子 42，第 16 日 18 时断供。每栋都分别进入 B1、1F、2F、3F，关闭常驻标识，在全楼剖面检查入口和楼梯。下表按从下到上的顺序记录。联系图上排是 2F 和 3F，下排是 B1 和 1F。

## 逐栋复核

| 实机联系图 | B1 | 1F | 2F | 3F |
| --- | --- | --- | --- | --- |
| [雨巷公寓](../build/interior-review/apartment.jpg) | 工具箱与水箱之间能看清鞋底 | 冰箱与救济箱可辨 | 保留收音机、铁柜各自的位置 | 空床、破衣和侧面窗光保留 |
| [轮渡餐厅](../build/interior-review/ferry.jpg) | 重复冰箱换成带通风栅的双开冷柜 | 配餐台与渡口分开 | 束窄窗雨，避开右侧实墙 | 将转诊簿从老雷背后移到两人之间，底边落在台面 |
| [南堤仓库](../build/interior-review/depot.jpg) | 补上带按钮和门槛的西侧货梯 | 调整挤压的纸箱，改用绳网托盘 | 六张悬空纸改为票架，补磅表与支座 | 登记册立在两人之间，登记后出现七笔 |
| [停产机厂](../build/interior-review/factory.jpg) | 管道与蓄水罐 | 实物料箱与机床，旧厂牌保留 | 拉杆改用带磨痕的转轴，落闸前后能分辨 | 改为工具间、衣柜和归档柜 |
| [旧电器拆解场](../build/interior-review/scrapyard.jpg) | 拆机台、旧显像管与暗屏 | 三台回收旧机，切开成排重复的电视 | 待拆存放区，屏幕关闭 | 独立检修桌亮着测试屏 |
| [银厦商场](../build/interior-review/office.jpg) | 取消地下港景，换成库房和货梯 | 样品柜在冷光下，去掉实墙雨丝 | 采购单旁设档案柜和真实窗洞 | 值守间和挂衣区 |
| [云庭会所](../build/interior-review/club.jpg) | 改成铜罐酒窖 | 门厅衣架、酒柜、云纹 | 账桌与衣帽间 | 两侧分别为瓶架与酒桶，管家手指接触委托书左缘 |
| [北岸中继站](../build/interior-review/fringe.jpg) | 补货梯和管线，取消地下整排窗 | 04 号牌与工具柜 | 改为值班维修间 | 实际呼叫后屏幕点亮，答复后七盏灯亮 |
| [废线夜市](../build/interior-review/subway.jpg) | 旧货商和藏品卡在独立灯下 | 7 号牌、拉起的蓝篷与寄存柜 | 遗留临时铺位 | 货物与检修管线 |

八栋改造建筑在楼梯东侧按用途重新分间，去掉反复出现的公寓病床。东门与地下货梯按各自撤离脚点绘制。沿用旧厂牌和街口标志图中的实物笔画，室内不另印导航名。窗珠和雨丝使用更新后的开口范围。

## 证据和范围

- 720p 和 1080p 大字各输出 55 帧。每组含 36 张单层近景、9 张全楼剖面及 10 张补充画面。文件按建筑英文名加 `-B1`、`-1F`、`-2F`、`-3F`、`-cut` 命名。修前 720p 样张保留在 `build/interior-review/before/`。首张公寓地下室修前样张未等到角色完成首帧加载，复拍时已增加等待。
- 比较[修前中继站](../build/interior-review/before/fringe-cut.jpg)与[修后剖面](../build/interior-review/fringe-cut.jpg)，并核对[登梯过程](../build/interior-review/stairs.jpg)、[落闸](../build/interior-review/release.jpg)、[七人签名](../build/interior-review/signed.jpg)、[七盏灯](../build/interior-review/seven.jpg)、[旧货商伸手](../build/interior-review/detail/subway-next.jpg)与[管家递单](../build/interior-review/detail/club-next.jpg)。登记和中继复拍直接设置已登记状态。
- 自动检查区域、站位、楼梯终点和图片写入。目检以 720p 逐层联系图和重点原帧为主，1080p 大字抽看交接与报价。另跑九区图形回归 221 项通过。
- 仍有共用的钢梁、局部墙板和窗外港景。地下柜台前后排存在透视高差。未逐帧测量手指与纸面的间距，老雷尚无逐个物件专属的握持动画。此次未覆盖每栋每层的全部天气、双向运动、操作中断和不同显卡。

## 复现

从项目根目录执行，使用隔离的测试目录。脚本不读写玩家存档。

```sh
godot --path game --resolution 1280x720 --audio-driver Dummy --script res://tests/interior_review.gd
godot --path game --resolution 1920x1080 --audio-driver Dummy --script res://tests/interior_review.gd -- --detail
```

## 第二轮屋顶、梁架与窗外运动

对照[九栋全楼剖面](../build/interior-depth/roofs.jpg)和[大字模式同机位](../build/interior-depth/detail/roofs.jpg)。各楼沿用原楼层高度和可走范围。三维梁柱按柱距、支撑和材质分别装配，窗框固定在墙上，外街和对岸分别跟随镜头。玻璃上的雨痕由室内窗面绘制。复查中修正了会所拱脚悬空、工厂整排亮窗和候船室重复船影，客轮下方接上水线。

| 三楼横移实机 | 建筑与远景的区别 |
| --- | --- |
| [公寓](../build/interior-depth/apartment-pan.jpg) | 屋顶通风间与电视天线，窄柱和管箍。封窗保留木板，低窗露出住宅楼群 |
| [候船室](../build/interior-depth/ferry-pan.jpg) | 采光楼、铆接斜撑、楼梯船舷窗，水面上一艘客轮 |
| [货仓](../build/interior-depth/depot-pan.jpg) | 锯齿屋面、长跨桁架，窗外有岸吊 |
| [机厂](../build/interior-depth/factory-pan.jpg) | 两根烟管、钢柱和管桥，隔街厂房留少数工位灯 |
| [回收铺](../build/interior-depth/scrapyard-pan.jpg) | 轨道尽头停着吊具，带孔货架柱和露天料垛 |
| [商场](../build/interior-depth/office-pan.jpg) | 退台机房、竖槽柱和层叠柱头，远处是写字楼 |
| [会所](../build/interior-depth/club-pan.jpg) | 缓坡金属屋面和老虎窗，扁拱、铜色压条和隔河灯柱 |
| [中继站](../build/interior-depth/fringe-pan.jpg) | 屋顶桅杆、拉索、线槽和交叉撑，远处可辨天线塔 |
| [旧车站](../build/interior-depth/subway-pan.jpg) | 跨站拱顶和厚拱脚，窗外留有架空线路 |

在 720p 与 1080p 大字两次运行中，每次各取 91 帧，包含前述 55 帧和每栋 4 帧移动样本。[720p 日志](../build/outlook-check/depthE.log)与[1080p 日志](../build/outlook-check/depthF.log)均无报错。横移测试在三层从横坐标 820 开始，向右连续移动 48 个模拟步，每步 1/60 秒。相对建筑，外景远层移动约 159.56，近层 70.92，窗洞内对应两层为 63.82 与 25.12 逻辑像素。检查窗框局部坐标不变、不同层位移顺序和各楼三维结构加载。人工复看了全楼拼图、分层图及横移图，大字截图抽查。公寓的窗景断言取低层开口，三层木板封住的窗未加活动层。

仍共用港雾底图、部分内墙、楼板和梯段几何。远景由各区剪影和共用底图合成。横移样本限第 16 日傍晚的向右移动，没有覆盖每扇窗和所有天气组合。

```sh
godot --path game --resolution 1280x720 --audio-driver Dummy --script res://tests/interior_review.gd -- --depth
godot --path game --resolution 1920x1080 --audio-driver Dummy --script res://tests/interior_review.gd -- --depth --detail
```
