# TCG Card Shop Simulator｜开过的那包，还能当作原来那包卖吗

## 同一件货的三种距离

先看[整架卡包](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/3070070/ss_0d9a0f1633a9aaf57aa6244b9bef8cd4d1b3bbfe.1920x1080.jpg?t=1793152078)的排面和价签。镜头进到[拆包结果](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/3070070/afca7f365bb6c9590a0b2d7038d78296d9497e1f/ss_afca7f365bb6c9590a0b2d7038d78296d9497e1f.1920x1080.jpg?t=1793152078)时，卡面并排给总值。到了[一张卡的近景](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/3070070/277018a212651833a34dc1246d5a79f43634d9ab/ss_277018a212651833a34dc1246d5a79f43634d9ab.1920x1080.jpg?t=1793152078)，其余卡退到暗处，只给这一张的图和价。发行页明确区分卖卡包、拆包后留作收藏和卖单卡三种去向。

00:17.82 顾客、纸袋和收银屏都在台面附近。00:25.10 空箱在下，柜上商品朝向客人。00:32.37 一张卡移到视线中央，00:46.92 翻开的册页里每张卡有固定格位。00:54.20 奖品设置显示候选库存、翻页和当前所选，右上能关页。关页是否撤销刚选的奖品未见实证，拆过的包能否还原也不能从剪辑下结论。

## 店铺走位也是用途提示

[坐下来对局的人](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/3070070/ss_3f2209fd8ff2a2eabdaf76764769505a8031297c.1920x1080.jpg?t=1793152078)和[柜台陈列的单卡](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/3070070/b0d2200e01a96a6e699dac98564bac109ca55186/ss_b0d2200e01a96a6e699dac98564bac109ca55186.1920x1080.jpg?t=1793152078)把空间分成逛货、看单件、占桌使用三处。扩大店铺时多摆一张桌会挤掉一种展示机会。雾港可让常卖品靠主柜，暂留的稀罕货另摆在灯下。没必要让普通修理包也放大旋转或按彩星分贵贱。

## 老雷手挑的两包

**已核**　[卖货台](../../../game/ui/sale_grid.gd)核对用料、货色和留用。[批量选货](../../../game/tests/count_entry.gd)先手选两包，填五包再改三包，原来两件的编号还在。另一组九包里一包留用、一包料不同，没挑样品时拒绝代选，挑对样品后最多带走七包。

**现行实现与待测**　旧图上五个勾很难分清哪两包必须亲手拿回。卖货台现在区分“手挑”和“按数补上”。当前用例检查翻包后选法仍在，缩量只退补入的货，改为留用会打断旧报价。当前脚本在 `countsolo` 单跑通过。还需关掉文字说明，请第一次接客的玩家只看记号指出那两包手挑货。

## 取证范围

[Steam 发行页](https://store.steampowered.com/app/3070070/)可查玩法与配图。按[参考录像流程](../../reference-video.md)核对商店影片《TCG Card Shop Simulator 1.0 Full Release Trailer》的本地无声画面流，87.30 秒，5238 帧，SHA-256 前十二位 `38f414bd54b3`。时间码指抽帧位置，未试听或操作原作。
