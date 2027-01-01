# Gas Station Simulator｜加油机前该看油口，订油时该看总价

## 能从操作截图读到什么

[到车边](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1149620/ss_0f44902e25e8282a375f86ea4543bd592e2887dd.1920x1080.jpg?t=1796920624)时，油枪从画面下沿伸向车身，手里拿的工具交代了当下能做什么。[订油页](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1149620/ss_4fb6ec611395423579da933406a95e4b4e318581.1920x1080.jpg?t=1796920624)改用加量档、费用、下单与重填。重填作用在尚未送出的数。仅从这张图无法证明订单发出后能取消，也不能据此认定只能用预设档位。雾港保留当场核价，让玩家直接填想买的件数。

## 公路给人的方向

这次影片是版本画面对照，不能用来验证订油步骤。00:19.52 同一方向的草地和围栏并列，00:32.98 看得出路沿、地面接缝和投影的差别。00:46.44 木棚在两幅画面里都保留大轮廓，01:26.82 路边电线杆一路指到远处。02:07.21 和 02:34.13 是不同车的近景。

[站外顶棚](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1149620/ss_94aa6330dab81dc306e55166f002c8840c4408de.1920x1080.jpg?t=1796920624)、[夜间门牌](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1149620/ss_1e70a6346a33237ad8c5e72ce820ea133eb05d0b.1920x1080.jpg?t=1796920624)和[洗车棚](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1149620/ss_12a84e32f0a195efccdc4ab76e7af308b939e0f1.1920x1080.jpg?t=1796920624)分别从路上、远处和走近后帮人辨认用途。随着服务增加，玩家要重新安排先去哪一处。雾港可让夜雨里的燕子铁箱靠檐口和门边余光被认出。别把补货做成重复碰撞判定，也不要用遍地发亮的任务图标盖住货箱。

## 一箱只收一次运费

**实机**　[整箱清单](../../../game/ui/handset.gd)输入七瓶和十二瓶，货款从 63 G 变为 108 G，运费仍为 50 G。[数量测试](../../../game/tests/count_entry.gd)的 `cart-space` 里其他货已占十五件，第二页的面包填十份会被拦下，九份正好装满。整行删掉回到还有货的一页，没有付款。

**现行实现**　开始改数就显示这一行的总上限。先移出该行，再比较其余货占用、商号配额和委托缺口。这里的九份已含原有一份，最多再加八份。当前用例同时核对上限、退格、改数和收笔时不穿透付款，单跑结果见[复查表](../复查表.md#如何核查结果)。还需让初次订货的人试着改旧行，看能否分清本行总数与另加件数。

## 取证范围

[官网](https://gasstationsimulatorthegame.com/)和[Steam 发行页](https://store.steampowered.com/app/1149620/)可查玩法与配图。按[参考录像流程](../../reference-video.md)核对商店影片《Gas Station Simulator Revamp Update》的本地无声画面流，161.53 秒，9692 帧，SHA-256 前十二位 `ff1bbd860756`。时间码指抽帧位置，未试听或操作原作。
