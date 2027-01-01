# Coffee Talk｜同一块柜面，什么时候该让人说话

## 柜台有没有跟着换位置

00:18.57 三个人隔着杯子坐在一排，正在说话的人的名字跟在对白旁边。00:26.15 画面给一位客人和右侧配料，00:33.73 已能看做好的杯子与几个去向，00:41.31 转成杯口俯视。抽帧中不同杯子的配方没有连续证明，不能说前一位客人就收到了后一杯。

[三人同框](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/914800/ss_fb39356fdb31c360f81598801f6398fcf83a6324.1920x1080.jpg?t=1789739649)先让人看谁在等谁。[挑配料](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/914800/ss_c4253cfc283c92b932286b187ab342e4580bb055.1920x1080.jpg?t=1789739649)有重置和制作，[成杯](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/914800/ss_ec29b075105ed4b4432c8f97fba8d695b4aa00a9.1920x1080.jpg?t=1789739649)能丢掉、拉花或递出，[杯口](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/914800/ss_f0dd19b6d6ddd5649417d0cf4a367b3d39aabe0d.1920x1080.jpg?t=1789739649)有取消。三种返回的对象各异，取消拉花和把整杯丢掉不能混称为撤销。片中也没交代丢掉后会否退还原料。

## 一间店可以装下几条街的故事

00:48.89 给城市天际线，01:04.05 和 01:11.63 只靠报纸、咖啡、烟灰缸交代一天里的停顿。发行页说明递出什么会改变故事。门外的人来来去去，屋内的座位和视线维持方向。雾港可让货物、找零和谁坐在窗边说明关系。多人站在一起时，不必复制两份相同对白，也不能让一句尚未答应的闲聊变成定金合同。

## 九号铺实际的切镜

**已核**　[柜台测试](../../../game/tests/counter_growth_ui.gd)先看到客人报加价，再切到[卖货台](../../../game/ui/sale_grid.gd)。`shift-dialog` 到 `shift-large` 能追同一位来客。选货阶段退回，对方还在，原件和现金都没变。另据[手填件数](../../review/手填件数.md)，编辑中失焦回到已摆好的数量，确认出售才进账。

**待核**　挑一位回头客，再让另一位排在后面。检查谁先盯住递出的货、谁接话，以及拒绝后下一句有没有错认前一位。[代买人演出](../../../game/tests/crew_performance.gd)另查了开口者、声部、口型长度、转头、失焦与重听，尚不能据此判定表情和换气自然。

## 取证范围

[官网](http://coffeetalk.info/)和[Steam 发行页](https://store.steampowered.com/app/914800/)可查玩法与配图。按[参考录像流程](../../reference-video.md)核对商店影片《Announcement Trailer》的本地无声画面流，90.96 秒，2726 帧，SHA-256 前十二位 `50cfa131ddae`。时间码指抽帧位置，未试听或操作原作。
