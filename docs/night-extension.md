# 夜探扩展

[night.json](../game/data/night.json) 管理 11 处地点、10 条跨区通道和 21 个可搜索箱子。先从下表挑一个近似样本。在原地点调货、改委托或加通道时，只需编辑对应记录。

| 想改的内容 | 可复制的记录 | 需要一起核对的字段 |
| --- | --- | --- |
| 产出材料的设备 | `places.factory.site`、`bins.lathe` | `room` 指向本区的箱子，`product` 是 [items.json](../game/data/items.json) 中的物品 ID，`origin` 记录来源。抽取额外货品时会给产出预留位置。 |
| 采购委托 | `places.office.site` | `quote` 是报价开场白，`contract` 写委托人、货品、最低品质、件数和总价。确认、交付期限、订单上限及违约规则由现有经营逻辑执行。 |
| 有门闩的通道 | `links` 里的 `washline` | 首次从 `a` 通往 `b`，拉开后双向通行。普通双向通道省略 `latch`。 |
| 首次搜刮与三日换货 | `bins.cold` | `stock`、`draws`、`weights` 决定基础货物和额外抽取，`supply` 影响换货与吊篮优先级。 |

## 改一份委托

例如，把商场的采购改为两只杯子，同时替换该处的开场白和合同。保留 `places.office.site` 中原有的脚点、灯色及箱子引用。

```json
{
  "action": "contract",
  "quote": "「柜台那两只杯子都磕了口，能再送一对来吗？」",
  "contract": {"kind": "cup", "name": "银厦采购", "min_q": 65, "qty": 2, "total": 76}
}
```

游戏签单时会复制当时的条款，后来改表只影响新委托。本版按地点保存领取与冷却记录。请保留原地点、门闩、箱子和物品 ID。复制模板时给新记录换一个 ID，并同步更改所有引用。北岸中继与废线藏品交易有专属剧情状态，分别沿用 `relay` 和 `purchase`。

## 增加地点

1. 从 `places.office` 或 `places.factory` 复制一条地点。填入名称、街区、出入口和提示。`risk` 取 `low`、`medium` 或 `high`，同时影响品质分布。`levels` 按次序列出巡逻楼层，楼层 0 到 3 对应 B1 到 3F。脚点写作 `[横坐标, 楼层]`，事件脚点多一项操作名。
2. 复制箱子到 `bins` 并让 `area` 指向新地点。`site.room` 要指回这个箱子。背包、地面、读档会自动采用统一尺寸。普通首次装箱与周期刷新由 [harbor.gd](../game/raid/harbor.gd) 和 [loot_cycles.gd](../game/raid/loot_cycles.gd) 执行。
3. 在 `links` 末尾加一条现有地点通往新地点的通道，`a_gate` 和 `b_gate` 分别是两侧脚点。`gate` 与 `gate_name` 表示额外的临街入口。`street_x` 供原版街道使用，`back_x` 是回街门，`bridge_x` 是修通近路的位置。地图和寻路均读取实际通行状态。
4. 新建筑仍需添加 [地图位置](../game/ui/block_map.gd)、[旧版地图入口](../game/ui/routes.gd)、[建筑及摆件](../game/world/district.gd) 和相应的 [街景](../game/world/street.gd)。在 [locations.gd](../game/world/locations.gd) 核对脚点与鼠标命中区域。新事件类型还要在 [districts.gd](../game/raid/districts.gd) 实现行为并补 [校验规则](../game/raid/night_schema.gd)。数据表不会生成场景或新行为。

## 补货与兼容

- 当前街区柜体与灯光位于 1F，`site.stock` 的楼层填 1。港湾街的 `gate` 可选 1F 或 2F。跨区通道的 `a_gate`、`b_gate` 和事件脚点仍支持 B1 至 3F。
- `tools`、`cold`、`unload` 供[夜班吊篮](../game/raid/line_bells.gd)取货，需要保留所属地点和非空的 `supply`。其他箱子可省略该字段。
- [校验器](../game/raid/night_schema.gd)核对 v0.19 存档引用的地点、箱子和门闩 ID。可直接追加新 ID。移除或改名涉及存档语义时提升内容版本，并验证旧档拒读。
- `fixed` 是固定散货，`chance` 有 45% 的机会抽取一件，`local` 只在换货时补入。`parts` 和 `bench` 使用一次性领取标记，每区至多一件 `bench`。原件、教学物资、船期和工人事件保留专用规则。
- 保持旧记录的顺序，尤其是 `links`、`levels`、`bins` 和 `weights`。重排会改变等长路径优先级、巡逻存档对应关系或同种子的抽取结果。
- [night_catalog.gd](../game/raid/night_catalog.gd) 启动时校验并生成只读索引。运行进度归各自的会话、背包和存档持有。编辑后重启测试进程即可读到新表。

## 验证

```powershell
py -3 tools/content.py check
py -3 tools/play.py test --suite night_content
py -3 tools/play.py test --suite district_depth_019
py -3 tools/play.py test --suite night_resupply_016
py -3 tools/play.py test --suite districts
```

[night_content.gd](../game/tests/night_content.gd) 在内存中演示复制商场、添加货箱和门闩，检测错误引用、不可达地点及无效权重，并在真实会话中检查生产、跨区和读档。另用鼠标与键盘实测开门、取消、折返、遮挡和接触位置。
