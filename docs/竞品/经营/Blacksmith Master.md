# Blacksmith Master｜打出第一件，再决定哪些活交给工位

## 料在哪一道工序

[砧上的红铁](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2292800/dc985c8c9657f47a584988b88254ce606feb1196/ss_dc985c8c9657f47a584988b88254ce606feb1196.1920x1080.jpg?t=1797516247)、[炉口出来的坯](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2292800/917743bbaaa26dea806dc8e65a6ee8d3b6e1a59b/ss_917743bbaaa26dea806dc8e65a6ee8d3b6e1a59b.1920x1080.jpg?t=1797516247)、[磨轮旁的刀](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2292800/73e82172d7ffee8901b1b2cf78637a0dff998c59/ss_73e82172d7ffee8901b1b2cf78637a0dff998c59.1920x1080.jpg?t=1797516247)分别用亮度、工具和手势告诉玩家哪一步正受力。00:02.60 两人面前各有铁砧和水桶，00:19.91 镜头里只剩一块红铁最亮。00:31.44 矿坑里红绿格与当前选择同框，00:37.21 回到铺里看工位。00:42.98 贸易路线页有启用项与升级选项。

[布置页](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2292800/b82a312426e088759391aad5dd56b9e684986bac/ss_b82a312426e088759391aad5dd56b9e684986bac.1920x1080.jpg?t=1797516247)的可放格围着现有家具，旁边列可添的设备。选工位和给一条贸易线升级各有代价。图片能看预览与选择，无法判定已购工位或已烧掉的材料如何退还。01:00.29 出现顾客和桌上成品，没有证据说那就是 00:19.91 的同一块铁。

## 采料、锻造与出柜

官方把矿井、林场、冶炼、加工、陈列分别交给对应职工。店铺可以向上扩建，[矿区](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2292800/1b574dd5ec01f9aeb34a6f9ba4fbb54e6facd9a7/ss_1b574dd5ec01f9aeb34a6f9ba4fbb54e6facd9a7.1920x1080.jpg?t=1797516247)则给人手和设备另一处去向。雾港适合先让老雷亲手交接一批货，再让机器接管重复批次。玩家决定带哪一件夜探货回来，这一环不交给后台雇工。

## 把九件目标放回炉前

**实测**　[投料回归](../../../game/tests/production_ui.gd)中，设备能并做三批面包。原件少一份时，台面停在五份，补上才做六件。隔夜托盘领到六件，打开[补货牌](../../../game/ui/stock_slip.gd)填九件，`production-auto-three-large` 给出本次做六件、六份谷物、储能一点。把一份谷物临时留用，旧单不扣料，可用五份只能做四件。

**再看**　让新玩家分开指出补到几件、今晚做几件、做完手头还够几份料。单料时可在用量旁对出本柜可用份数，多料时先防止长名和件数碰在一起。已核计算，还欠可读性复查。

## 取证范围

[Steam 发行页](https://store.steampowered.com/app/2292800/)可查玩法与配图。按[参考录像流程](../../reference-video.md)核对商店影片《1.0 Launch Trailer》的本地无声画面流，69.23 秒，4154 帧，SHA-256 前十二位 `3a60798ec066`。时间码指抽帧位置，未试听或操作原作。
