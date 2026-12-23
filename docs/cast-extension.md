# 批量登记人物

[人物表](../game/data/customers.json) 的 `characters` 按数组顺序登记。每个角色有一个稳定的 `id`、显示名 `name` 和类型 `type`。追加新条目即可，保留旧 ID 和顺序。当天排队结果保存在存档中，改变交易角色数量或顺序会影响之后的抽签。

| 类型 | 出场方式 | 必填内容 |
| --- | --- | --- |
| `voice` | 剧情、旁白或单独调度的来访者，不进随机池 | 只需三个基本字段 |
| `buyer` | 普通买家，参与开店抽签 | `more`、`speech.requests`、`speech.sold` |
| `regular` | 熟客，参与轮换和留货 | 买家字段，另加 `speech.missed`、`likes`、`budget`、`minimum`、`percent` |
| `walk_in` | 新流程第九天起加入普通来客候选 | `more` |
| `story` | 已有特殊交易或剧情调度调用的柜台资料 | `line`、`more`，出场条件由剧情决定 |

下面三行记录可放入同一批人物数组。新角色只需要在剧情内发言时选 `voice`。

```json
[
  {"id":"pier_witness","name":"看桥人","type":"voice"},
  {
    "id":"ferry_sailor","name":"渡船水手","type":"buyer",
    "more":"刚靠岸。今晚还要回船。","interests":["照明","旅行"],
    "speech":{"requests":["我想看看%s。","还有%s吗？"],"sold":"上次那件挺好用。"}
  },
  {
    "id":"lamp_keeper","name":"守灯人","type":"regular",
    "budget":150,"minimum":40,"percent":110,"likes":["lantern","flashlight"],
    "prices":[150,500,95,120],"more":"灯塔里那盏已经用了二十年。",
    "speech":{"requests":["找件%s，四十分起。"],"sold":"上回那件还亮着。","missed":"上次没挑着。"}
  }
]
```

- ID 由小写字母开头，可用数字和下划线。避开 `free`、`rain_return`、`coast_*`、`return_*`。陶叔、熟客和普通买家之间姓名须唯一，旧取货单依靠姓名识别。
- `speech.requests` 可写一至多句，每句恰好一个 `%s` 替换商品名，按来访次数轮换。`speech.offer` 是老雷准备选货时说的话，`speech.ask` 与 `more` 配对。回访用 `sold` 回应上次成交，熟客未成交时用 `missed_ask` 与 `missed`。
- 给街坊增加一趟买卖时，在 [walk_ins.gd](../game/shop/walk_ins.gd) 的 `ERRANDS` 对应人物下登记商品，并在人物的 `errands` 下按物品 ID 写三句话，依次为顾客开场、老雷追问、顾客回答。可参照裁缝的 `cloth`。旧订单、佩戴物证与缺货询价有专门的问答。
- `likes` 填[物品表](../game/data/items.json)中的 ID，`interests` 填商品标签。`minimum` 为 1–100 分，`budget` 为 G，`percent` 为出价百分比。新流程的 `prices` 依次是预算下限、预算上限、百分比下限、百分比上限。可改用 `price_like` 引用另一位有 `prices` 的人物。
- 同一人以新事件 ID 回访时，可用 `face` 指向原人物，见 `dockreturn`。新增 ID 默认使用通用买家造型。独立头像、网格、衣装和动作需另做美术接入。大量熟客偏好同一件货时需复查大字模式的留货列表。

业务代码通过 [Cast](../game/core/cast.gd) 的 `has_person(id)`、`name_for(id)`、`person(id)` 查询只读资料。会话中变化的记忆、订单和来客信息留在交易模块。导入前用 `Cast.validate(整表)` 检查重复 ID、商品引用、台词格式和数值范围。运行 `py -3 tools/play.py test --suite cast_catalog` 和 `py -3 tools/play.py test --suite visits` 检查身份、回访、抽签与存读档。
