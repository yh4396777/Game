# Oxenfree｜声音从哪里传来，手要伸到哪里

## 地点和动作一起给出答案

[Night School Studio 的说明](https://nightschoolstudio.com/press-kit/oxenfree-press-kit/)写清了操作前提。Alex 得站对位置，再去转收音机的调节盘。交谈中的选择会影响她和朋友、继兄的关系。两件事共用一块场地，走到了哪里和说过什么都要留得住。

看[商店 Trailer #2](https://store.steampowered.com/app/388880/)第 21 到 27 秒的渡轮，第 30 到 39 秒的坡道，第 45 到 51 秒的岩洞。人缩得很小，靠岸线、岔路和颜色认得出队伍。第 78、84 秒可见亮线与眼前的异常。[甲板上的回答](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/388880/ss_aae01eea5fc489c7fbb20c2e92440c1cf92f4e83.1920x1080.jpg?t=1718924110)围着当时站在一起的人，[桥边的路灯](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/388880/ss_30cdb8d73c3636dbcae178ee1bee371aa8e58d42.1920x1080.jpg?t=1718924110)照亮可以继续走的路。截图没有给出超时选择的精确秒数，雾港也不需要用倒计时催着人答话。

## 在雾港做两次分开的试听

第一处在家。修好的收音机放到窗边，柜台打开的是这一台机器。调到 93.6 MHz，能读到港务台的船班消息。机器离店就不能继续听。理货台没有通往楼上工具箱的捷径，想拆机要自己上楼。[设备判定](../../../game/shop/device.gd)和[柜台工具](../../../game/ui/counter_tools.gd)分开记机况与当前手势。

第二处在外面。[放映机](../../../game/ui/archive_view.gd)有两盘剪过的样带和一盘更长的原卷。屏显从 00:40 开始。两盘样带的门框和楼梯一样，鞋的位置不同。看完两段才出现纸条。原带越过 00:47 后还有画面和话，看到末尾再决定带不带走。画面的右边是手头能按的机键，字幕只放当前那句话。[图像和时码](../../../game/ui/archive_art.gd)给出了两盘能互相核对的位置。

## 什么不会被算作听完

[理货台测试](../../../game/tests/counter_space.gd)用键盘打开窗边收音机、调到港务台，再试过从理货台打开旧工位指令。人物留在原地，收起后从楼梯到灯下才能开工。同一套件的整单销售在 `qa37` 报错，`counterwood1` 重跑 81 项通过。[维修](../../../game/tests/hands.gd)和[海运验样](../../../game/tests/coastal_workshop.gd)还分开检查调频、试收和装箱。

[放映机测试](../../../game/tests/field_turn.gd)先用键盘开一段，暂停、收起，不能算看完。再点机身播放另一段，中途失焦不会补到末尾。原带倒回不生成物件，放完也不会自动装包。现有证据核对的是机位、字幕、时码、按键和取件条件，没有试听地区口音、混响或声线。能否靠耳朵单独分辨两段仍待听音复查。

[返回叙事对照](README.md)
