# Good Pizza, Great Pizza｜听清客人最后那半句话

## 接单先留一次追问

[柜前说话的客人](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/770810/045a5d2830feb3a2ccbf7730c3538b0e237280b2/ss_045a5d2830feb3a2ccbf7730c3538b0e237280b2.1920x1080.jpg?t=1797451512)提到哥哥讨厌某种口味，紧接着又给自己要了一份。两句里的人称比反复出现的原料名更重要。下面可以接下，也可以追问。[交货后](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/770810/7986e746b02e25070d412a033a7a6eeb881a066b/ss_7986e746b02e25070d412a033a7a6eeb881a066b.1920x1080.jpg?t=1797451512)客人的话已经变成评价，画面里的成品就是她评价的对象。能再问一句，并不能证明做错的饼能无损重来。

00:03.63 烤盘手柄朝向玩家，面团在左，右边是滚轮。00:08.63 镜头回到柜外，客人头顶冒心。00:16.13 放着少量洋葱圈，00:18.63 画面换成铺满多种馅料的饼。两张画面的配料量直观可比，不能当成同一张订单的连续投料。

## 这一章到底改了哪一步

[三种工作台的并排实图](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/770810/4cd91ad971dfdd7306b16d0a34159bd39b4552fa/ss_4cd91ad971dfdd7306b16d0a34159bd39b4552fa.1920x1080.jpg?t=1797451512)把备料、炉口和装盒按先后摆好，[菜园](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/770810/f6af04eafaa533548b9b50e0e7b87f3e0f27b4e0/ss_f6af04eafaa533548b9b50e0e7b87f3e0f27b4e0.1920x1080.jpg?t=1797451512)另管原料。影片 00:11.13 有同行登门，00:23.63 至 00:26.13 同一扇落地窗前添了桌椅。章节可以换对手和设备，手上仍在做一份具体的饭。雾港可把新冲突放在“这批货到底替谁买”，不必让每个客人出一道猜词题，也别用限时点按催玩家读完。

## 九号铺的代买

**可复查**　[代买来客](../../../game/tests/counter_growth_ui.gd)的 `_visit_shift` 以九包修理包开门，顾客先说要买修理包，凑齐两包多付 12 G，选择后才切到柜面。摆两包还能退回原对话，钱没动，九包都在。再进能挑一包，也能改件数。[手填实测](../../../game/tests/count_entry.gd)另查过缩量后究竟退回哪两包。[两位代买人的演出](../../../game/tests/crew_performance.gd)也查了报数量时伸手、提到天车道才看向窗外、选货时停声，返回后可主动重听。

**待测**　追问后再退回，能否分清顾客受哪一班人所托、何时试车、眼下有没有答应。先填五包再改卖三包，客人回应和收据都该照实际成交来。

## 取证范围

[官网](http://www.goodpizzagreatpizza.com)和[Steam 发行页](https://store.steampowered.com/app/770810/)可查玩法与配图。按[参考录像流程](../../reference-video.md)核对商店影片《Trailer dynamic》的本地无声画面流，30.00 秒，900 帧，SHA-256 前十二位 `706b8701374b`。时间码指抽帧位置，未试听或操作原作。
